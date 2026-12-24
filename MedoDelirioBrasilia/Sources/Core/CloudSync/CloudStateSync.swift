//
//  CloudStateSync.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 09/10/26.
//

import Foundation
import os

private let logger = os.Logger(subsystem: "com.rafaelschmitt.MedoDelirioBrasilia", category: "CloudStateSync")

/// Keeps episode progress, played state and favorites, and the sound and song
/// favorites, in step across the user's devices through iCloud key-value storage.
///
/// Each kind of state lives under one key as a `[id: record]` dictionary. A sync
/// reads the cloud copy, merges it with everything this device knows (newer record
/// wins per episode), applies what the other devices changed, and writes the merged
/// result back only if it differs. Pushing the full merged state, rather than just the
/// latest change, means an entry lost to two devices writing at once comes back with
/// the next push from either.
///
/// The store syncs on its own schedule, usually within seconds to minutes. That's
/// enough for picking up on the iPad where the iPhone left off.
@MainActor
final class CloudStateSync {

    nonisolated static let progressKey = "episodeProgress.v1"
    nonisolated static let playedKey = "episodePlayed.v1"
    nonisolated static let favoriteKey = "episodeFavorite.v1"
    nonisolated static let contentFavoriteKey = "contentFavorite.v1"

    /// Keeps the progress payload well under the store's 1 MB limit. Positions beyond
    /// this stay on the device that has them; they just stop syncing.
    nonisolated static let maxLiveProgressRecords = 300
    /// About twice the catalog, which only had some 1,500 sounds and songs in 2026, so
    /// in practice every favorite syncs. A bound all the same, since the store's 1 MB is
    /// shared with the episode state.
    nonisolated static let maxLiveContentFavoriteRecords = 3000
    /// How long a clearing or unmarking is remembered. A device that comes back after
    /// longer than this can bring an old position back, which is an acceptable miss.
    nonisolated static let tombstoneLifetime: TimeInterval = 60 * 24 * 60 * 60
    /// The cloud keeps tombstones a day past their local lifetime. Without the margin,
    /// a device whose clock runs behind would keep pushing back one that another device
    /// had just dropped.
    nonisolated static let cloudTombstoneGrace: TimeInterval = 24 * 60 * 60

    private let progressStore: EpisodeProgressStore
    private let playedStore: EpisodePlayedStore
    private let favoriteStore: EpisodeFavoritesStore
    private let contentFavoriteStore: ContentFavoritesSyncStore
    private let favoritesBackup: FavoritesBackupStore
    private let deviceRegistry: CloudDeviceRegistry?
    private let cloudStore: CloudKeyValueStore
    private let isEnabled: () -> Bool
    private let now: () -> Date

    /// The episode loaded in the player keeps its own position: a remote update never
    /// moves it. Its next save is newer anyway and wins on the other devices.
    var isEpisodeActive: (String) -> Bool = { _ in false }

    private var externalChangeObserver: NSObjectProtocol?
    private var isSyncScheduled = false

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = .sortedKeys
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()

    init(
        progressStore: EpisodeProgressStore,
        playedStore: EpisodePlayedStore,
        favoriteStore: EpisodeFavoritesStore,
        contentFavoriteStore: ContentFavoritesSyncStore,
        favoritesBackup: FavoritesBackupStore,
        deviceRegistry: CloudDeviceRegistry? = nil,
        cloudStore: CloudKeyValueStore = NSUbiquitousKeyValueStore.default,
        isEnabled: @escaping () -> Bool = { UserSettings().getEnableICloudSync() },
        now: @escaping () -> Date = Date.init
    ) {
        self.progressStore = progressStore
        self.playedStore = playedStore
        self.favoriteStore = favoriteStore
        self.contentFavoriteStore = contentFavoriteStore
        self.favoritesBackup = favoritesBackup
        self.deviceRegistry = deviceRegistry
        self.cloudStore = cloudStore
        self.isEnabled = isEnabled
        self.now = now
    }

    // MARK: - Lifecycle

    /// Starts listening for changes from other devices and runs a first sync.
    func start() {
        guard externalChangeObserver == nil else { return }

        // The stores aren't main-actor types, but every caller that changes them is on
        // the main thread (views and the player).
        progressStore.onLocalChange = { [weak self] in
            MainActor.assumeIsolated { self?.requestSync() }
        }
        playedStore.onLocalChange = { [weak self] in
            MainActor.assumeIsolated { self?.requestSync() }
        }
        favoriteStore.onLocalChange = { [weak self] in
            MainActor.assumeIsolated { self?.requestSync() }
        }
        // Posted on the main queue, by `ContentRepository` and backup restores.
        contentFavoriteStore.onLocalChange = { [weak self] in
            MainActor.assumeIsolated { self?.requestSync() }
        }

        externalChangeObserver = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: cloudStore,
            queue: .main
        ) { [weak self] notification in
            let reason = notification.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int
            MainActor.assumeIsolated {
                self?.handleExternalChange(reason: reason)
            }
        }

        cloudStore.synchronize()
        sync()
    }

    /// Syncs once the current burst of changes is done, so finishing an episode (which
    /// clears progress and marks it played) pushes once instead of twice.
    func requestSync() {
        guard !isSyncScheduled else { return }
        isSyncScheduled = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isSyncScheduled = false
            self.sync()
        }
    }

    func handleExternalChange(reason: Int?) {
        switch reason {
        case NSUbiquitousKeyValueStoreQuotaViolationChange:
            logger.error("iCloud key-value quota exceeded; episode state and favorites may stop syncing.")
        case NSUbiquitousKeyValueStoreAccountChange:
            logger.info("iCloud account changed; merging local episode state and favorites into the new account.")
        default:
            break
        }
        sync()
    }

    // MARK: - Sync

    func sync() {
        guard isEnabled() else { return }
        deviceRegistry?.checkIn()
        let date = now()
        skippingOnFailedRead(Self.progressKey) {
            try syncProgress(now: date)
        }
        skippingOnFailedRead(Self.playedKey) {
            syncMarks(
                key: Self.playedKey,
                local: try playedStore.syncRecords(),
                apply: playedStore.applyRemote,
                pruneLocalTombstones: playedStore.pruneTombstones,
                now: date
            )
        }
        skippingOnFailedRead(Self.favoriteKey) {
            syncMarks(
                key: Self.favoriteKey,
                local: try favoriteStore.syncRecords(),
                apply: favoriteStore.applyRemote,
                pruneLocalTombstones: favoriteStore.pruneTombstones,
                now: date
            )
        }
        skippingOnFailedRead(Self.contentFavoriteKey) {
            // Before anything from the cloud can touch them.
            let contentFavorites = try contentFavoriteStore.favoriteDates()
            favoritesBackup.backUpBeforeSync(favorites: contentFavorites)
            syncMarks(
                key: Self.contentFavoriteKey,
                local: try contentFavoriteStore.syncRecords(),
                apply: contentFavoriteStore.applyRemote,
                pruneLocalTombstones: contentFavoriteStore.pruneTombstones,
                maxLiveRecords: Self.maxLiveContentFavoriteRecords,
                didApply: contentFavoriteStore.didApplyRemoteChanges,
                now: date
            )
        }
    }

    /// Runs one kind of state's sync, leaving both this device and iCloud as they were if
    /// what's stored here can't be read. The other kinds still sync, and the next sync
    /// tries this one again.
    private func skippingOnFailedRead(_ key: String, _ syncState: () throws -> Void) {
        do {
            try syncState()
        } catch {
            logger.error("Skipped syncing \(key, privacy: .public), couldn't read the local copy: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func syncProgress(now date: Date) throws {
        let remote: [String: EpisodeProgressRecord] = read(Self.progressKey)
        let result = try Self.merge(local: progressStore.syncRecords(), remote: remote)
        let horizon = date.addingTimeInterval(-Self.tombstoneLifetime)

        for (id, record) in result.toApply where !isEpisodeActive(id) {
            // Already past its lifetime here; applying it would just recreate a
            // tombstone that the pruning below deletes again.
            if record.isCleared && record.updatedAt < horizon { continue }
            progressStore.applyRemote(record, episodeID: id)
        }
        progressStore.pruneTombstones(olderThan: horizon)

        let pruned = Self.pruneProgress(result.merged, now: date)
        if pruned != remote {
            write(pruned, forKey: Self.progressKey)
        }
    }

    /// Played and favorite marks sync the same way; only the key and the store differ.
    ///
    /// - Parameters:
    ///   - maxLiveRecords: keeps only the most recent marks in the cloud, when set.
    ///   - didApply: called once after taking in at least one remote record.
    private func syncMarks<Record: CloudMarkRecord>(
        key: String,
        local: [String: Record],
        apply: (Record, String) -> Void,
        pruneLocalTombstones: (Date) -> Void,
        maxLiveRecords: Int? = nil,
        didApply: () -> Void = {},
        now date: Date
    ) {
        let remote: [String: Record] = read(key)
        let result = Self.merge(local: local, remote: remote)
        let horizon = date.addingTimeInterval(-Self.tombstoneLifetime)

        var appliedCount = 0
        for (id, record) in result.toApply {
            // Same reasoning as expired clearings in `syncProgress`.
            if !record.isMarked && record.updatedAt < horizon { continue }
            apply(record, id)
            appliedCount += 1
        }
        pruneLocalTombstones(horizon)
        if appliedCount > 0 {
            didApply()
        }

        let pruned = Self.pruneMarks(result.merged, maxLiveRecords: maxLiveRecords, now: date)
        if pruned != remote {
            write(pruned, forKey: key)
        }
    }

    // MARK: - Merge

    struct MergeResult<Record: CloudSyncRecord> {
        /// What the cloud should hold: the newer copy of every episode on either side.
        var merged: [String: Record]
        /// Remote records newer than (or missing from) this device's copy.
        var toApply: [String: Record]
    }

    /// Picks the newer record per episode. When both copies are within the timestamp
    /// slack, the cloud's copy stays, so a sync that changed nothing writes nothing.
    nonisolated static func merge<Record: CloudSyncRecord>(
        local: [String: Record],
        remote: [String: Record]
    ) -> MergeResult<Record> {
        var merged = remote
        var toApply = [String: Record]()

        for (id, localRecord) in local {
            guard let remoteRecord = remote[id] else {
                merged[id] = localRecord
                continue
            }
            if localRecord.isNewer(than: remoteRecord) {
                merged[id] = localRecord
            } else if remoteRecord.isNewer(than: localRecord) {
                toApply[id] = remoteRecord
            }
        }
        for (id, remoteRecord) in remote where local[id] == nil {
            toApply[id] = remoteRecord
        }

        return MergeResult(merged: merged, toApply: toApply)
    }

    // MARK: - Pruning

    /// Keeps the most recent positions up to the cap, and clearings until they expire.
    /// Ties sort by ID so every device prunes to the same result.
    nonisolated static func pruneProgress(
        _ records: [String: EpisodeProgressRecord],
        now date: Date
    ) -> [String: EpisodeProgressRecord] {
        let expiry = date.addingTimeInterval(-(tombstoneLifetime + cloudTombstoneGrace))

        let live = records
            .filter { !$0.value.isCleared }
            .sorted { lhs, rhs in
                lhs.value.updatedAt != rhs.value.updatedAt
                    ? lhs.value.updatedAt > rhs.value.updatedAt
                    : lhs.key < rhs.key
            }
            .prefix(maxLiveProgressRecords)
        let cleared = records.filter { $0.value.isCleared && $0.value.updatedAt >= expiry }

        var pruned = cleared
        for (id, record) in live {
            pruned[id] = record
        }
        return pruned
    }

    /// Keeps every mark (a few hundred episodes is only tens of KB), or the most recent
    /// `maxLiveRecords` of them, and unmarkings until they expire. Ties sort by ID so
    /// every device prunes to the same result.
    nonisolated static func pruneMarks<Record: CloudMarkRecord>(
        _ records: [String: Record],
        maxLiveRecords: Int? = nil,
        now date: Date
    ) -> [String: Record] {
        let expiry = date.addingTimeInterval(-(tombstoneLifetime + cloudTombstoneGrace))
        let unmarked = records.filter { !$0.value.isMarked && $0.value.updatedAt >= expiry }
        var marked = records.filter { $0.value.isMarked }

        if let maxLiveRecords, marked.count > maxLiveRecords {
            logger.info("\(marked.count) marks are over the cap of \(maxLiveRecords); the oldest stay on their devices.")
            let kept = marked
                .sorted { lhs, rhs in
                    lhs.value.updatedAt != rhs.value.updatedAt
                        ? lhs.value.updatedAt > rhs.value.updatedAt
                        : lhs.key < rhs.key
                }
                .prefix(maxLiveRecords)
            marked = Dictionary(uniqueKeysWithValues: kept.map { ($0.key, $0.value) })
        }

        return unmarked.merging(marked) { _, live in live }
    }

    // MARK: - Encoding

    /// Missing or unreadable data reads as empty, so the next write replaces it with
    /// this device's state instead of failing forever.
    /// What a key holds in iCloud right now, as this device last received it. For
    /// Diagnostics, which compares it with what's stored here.
    static func cloudRecords<Record: CloudSyncRecord>(
        forKey key: String,
        in cloudStore: CloudKeyValueStore = NSUbiquitousKeyValueStore.default
    ) -> [String: Record]? {
        guard let data = cloudStore.data(forKey: key) else { return nil }
        return try? decoder.decode([String: Record].self, from: data)
    }

    private func read<Record: CloudSyncRecord>(_ key: String) -> [String: Record] {
        guard let data = cloudStore.data(forKey: key) else { return [:] }
        do {
            return try Self.decoder.decode([String: Record].self, from: data)
        } catch {
            logger.error("Couldn't decode \(key, privacy: .public) from iCloud: \(error.localizedDescription, privacy: .public)")
            return [:]
        }
    }

    private func write<Record: CloudSyncRecord>(_ records: [String: Record], forKey key: String) {
        do {
            let data = try Self.encoder.encode(records)
            cloudStore.setData(data, forKey: key)
            logger.debug("Pushed \(records.count) records (\(data.count) bytes) to \(key, privacy: .public).")
        } catch {
            logger.error("Couldn't encode \(key, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }
}

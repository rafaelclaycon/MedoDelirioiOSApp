//
//  ContentUpdateService.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 03/05/23.
//

import Foundation
import Observation
import os

/// Timings for each phase of a sync, in the Xcode console: filter on the ContentSync
/// category. `logger` (the in-app sync log) is a different thing, hence the name.
private let consoleLog = os.Logger(subsystem: "com.rafaelschmitt.MedoDelirioBrasilia", category: "ContentSync")

private func seconds(since start: ContinuousClock.Instant) -> String {
    let duration = start.duration(to: .now)
    let value = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    return String(format: "%.2f s", value)
}

protocol ContentUpdateServiceProtocol {

    /// Returns `true` if any updates (local or remote) were processed.
    func update() async -> Bool
}

/// A service that updates local content to stay in sync with their versions on the server.
@Observable
@MainActor
class ContentUpdateService: ContentUpdateServiceProtocol {

    /// Single instance shared between the UI and background execution (silent pushes,
    /// scheduled refreshes) so concurrent updates can't process the same events twice.
    static let shared = ContentUpdateService(
        apiClient: APIClient.shared,
        database: LocalDatabase.shared,
        fileManager: ContentFileManager(),
        appMemory: AppPersistentMemory.shared,
        logger: Logger.shared
    )

    /// Number of events past which an update is worth showing progress for, in the
    /// in-app banner and outside the app.
    static let longUpdateThreshold: Int = 10

    // MARK: - Public Properties

    public var processedUpdateNumber: Int = 0
    public var totalUpdateCount: Int = 0
    public var isUpdating: Bool = false
    public var updateStartTime: Date? = nil
    public var lastUpdateStatus: ContentUpdateStatus = .updating

    /// Called once per run, as soon as the event count is known to be large. Lets the
    /// app layer ask the system to keep the update alive past backgrounding without
    /// this service knowing anything about background tasks.
    public var onLongUpdateDetected: (() -> Void)?

    /// Whether the previous run stopped before processing everything — the user ended the
    /// background continuation, or the system expired it. The UI uses this to resume
    /// promptly on return instead of waiting out the usual update-throttling windows.
    public private(set) var lastRunWasInterrupted: Bool = false

    /// When the last run big enough for the banner got through everything. Set in the same
    /// step that turns `isUpdating` off, so the banner turns into its done state without a
    /// frame of nothing in between.
    public private(set) var longUpdateFinishedAt: Date?

    public var estimatedSecondsRemaining: TimeInterval? {
        guard let start = updateStartTime,
              processedUpdateNumber > 0,
              totalUpdateCount > 0,
              processedUpdateNumber < totalUpdateCount else { return nil }

        let elapsed = Date().timeIntervalSince(start)
        let progress = Double(processedUpdateNumber) / Double(totalUpdateCount)
        let totalEstimated = elapsed / progress
        return totalEstimated - elapsed
    }

    // MARK: - Internal Properties

    private var localUnsuccessfulUpdates: [UpdateEvent]?
    private var serverUpdates: [UpdateEvent]?
    private var didReportLongUpdate: Bool = false
    private var isCancellationRequested: Bool = false

    // MARK: - Dependencies

    private let apiClient: APIClientProtocol
    private let localDatabase: LocalDatabaseProtocol
    private let fileManager: ContentFileManagerProtocol
    private let appMemory: AppPersistentMemoryProtocol
    private let logger: LoggerProtocol

    // MARK: - Initializer

    init(
        apiClient: APIClientProtocol,
        database: LocalDatabaseProtocol,
        fileManager: ContentFileManagerProtocol,
        appMemory: AppPersistentMemoryProtocol,
        logger: LoggerProtocol
    ) {
        self.apiClient = apiClient
        self.localDatabase = database
        self.fileManager = fileManager
        self.appMemory = appMemory
        self.logger = logger
    }
}

// MARK: - Public Functions

extension ContentUpdateService {

    /// Asks the in-flight run to stop at the next event boundary. Everything processed so
    /// far keeps its success mark; the rest stays queued for a later run. No-op when idle.
    public func cancelCurrentUpdate() {
        guard isUpdating else { return }
        isCancellationRequested = true
    }

    /// Performs the content update operation with the server.
    @discardableResult
    public func update() async -> Bool {
        guard !isUpdating else { return false }
        isUpdating = true

        // The service outlives any single run, so progress starts from scratch each time.
        processedUpdateNumber = 0
        totalUpdateCount = 0
        updateStartTime = nil
        didReportLongUpdate = false
        isCancellationRequested = false
        lastRunWasInterrupted = false
        longUpdateFinishedAt = nil

        // Deliberately unstructured. The content list starts updates from a SwiftUI
        // `.task`, which SwiftUI cancels as soon as that view goes away — switching tabs
        // included. A sync has to outlive the view that happened to kick it off, so it
        // ends only when `cancelCurrentUpdate()` asks it to.
        let run = Task {
            await self.performUpdate()
        }
        return await run.value
    }

    private func performUpdate() async -> Bool {
        let start = ContinuousClock.now
        consoleLog.notice("Sync started")
        defer {
            appMemory.setLastUpdateAttempt(to: Date.now.iso8601withFractionalSeconds)
            consoleLog.notice("Sync ended after \(seconds(since: start), privacy: .public): \(self.lastUpdateStatus.description, privacy: .public), \(self.processedUpdateNumber) of \(self.totalUpdateCount) items processed")
        }

        do {
            let didHaveAnyLocalUpdates = try await retryLocal()

            var didHaveAnyRemoteUpdates: Bool
            var didFinishSnapshot = true
            switch try await syncFromSnapshotIfNeeded() {
            case .notNeeded:
                didHaveAnyRemoteUpdates = try await syncDataWithServer()
            case .completed(let didChangeContent):
                let didHaveEvents = try await syncDataWithServer()
                didHaveAnyRemoteUpdates = didChangeContent || didHaveEvents
            case .incomplete(let didChangeContent):
                // No cursor was saved, so asking for events now would replay every one since
                // 2023. The next run applies the snapshot again, skipping what's done.
                didHaveAnyRemoteUpdates = didChangeContent
                didFinishSnapshot = false
            }

            // After the events, so the lists are never older than the sounds they go to.
            if didFinishSnapshot, await refreshSoundAuthorsIfNeeded() {
                didHaveAnyRemoteUpdates = true
            }

            lastRunWasInterrupted = isCancellationRequested
            if didReportLongUpdate, didFinishSnapshot, !isCancellationRequested {
                longUpdateFinishedAt = Date.now
            }

            if didHaveAnyLocalUpdates || didHaveAnyRemoteUpdates {
                logger.updateSuccess("Atualização concluída com sucesso.")
            } else {
                logger.updateSuccess("Atualização concluída com sucesso, porém não existem novidades.")
            }

            lastUpdateStatus = .done
            isUpdating = false
            updateStartTime = nil
            return didHaveAnyLocalUpdates || didHaveAnyRemoteUpdates
        } catch is CancellationError {
            lastRunWasInterrupted = true
            lastUpdateStatus = .done
            isUpdating = false
            updateStartTime = nil
            return false
        } catch APIClientError.errorFetchingUpdateEvents(let errorMessage) {
            logger.updateError(errorMessage)
            lastUpdateStatus = .updateError
            isUpdating = false
            updateStartTime = nil
            return true // Error counts as "something happened" - show toast
        } catch ContentUpdateError.emptySnapshot {
            logger.updateError("O servidor enviou uma lista de conteúdos sem nenhum som. Nada foi alterado.")
            lastUpdateStatus = .updateError
            isUpdating = false
            updateStartTime = nil
            return true
        } catch ContentUpdateError.errorInsertingUpdateEvent(let updateEventId) {
            logger.updateError("Erro ao tentar inserir UpdateEvent no banco de dados.", updateEventId: updateEventId)
            lastUpdateStatus = .updateError
            isUpdating = false
            updateStartTime = nil
            return true
        } catch {
            logger.updateError(error.localizedDescription)
            lastUpdateStatus = .updateError
            isUpdating = false
            updateStartTime = nil
            return true
        }
    }
}

// MARK: - Internal Functions - Manipulating Updates

extension ContentUpdateService {

    private func getUpdates(from updateDateToConsider: String) async throws -> [UpdateEvent] {
        return try await apiClient.fetchUpdateEvents(from: updateDateToConsider)
    }

    private func retryLocal() async throws -> Bool {
        let localResult = try await retrieveUnsuccessfulLocalUpdates()
        guard localResult > 0 else { return false }

        // Counted before processing so the banner can show while we work through them.
        totalUpdateCount += localResult
        if updateStartTime == nil {
            updateStartTime = Date()
        }
        reportLongUpdateIfNeeded()

        try await syncUnsuccessful()
        return true
    }

    private func syncDataWithServer() async throws -> Bool {
        let result = try await retrieveServerUpdates()
        if result > 0 {
            let start = ContinuousClock.now
            try await serverSync()
            consoleLog.notice("Processed \(result) events in \(seconds(since: start), privacy: .public)")
        }
        return result > 0
    }

    private func retrieveServerUpdates() async throws -> Int {
        let lastUpdateDate = syncCursor()
        let start = ContinuousClock.now
        // The server only sorts dated requests; a first sync ("all") comes back unordered.
        serverUpdates = try await getUpdates(from: lastUpdateDate).sorted { $0.dateTime < $1.dateTime }
        consoleLog.notice("Fetched \(self.serverUpdates?.count ?? 0) events since \(lastUpdateDate, privacy: .public) in \(seconds(since: start), privacy: .public)")

        // Added to whatever the local retry phase already queued, so progress
        // reflects every event this run will process.
        let count = serverUpdates?.count ?? 0
        if count > 0 {
            totalUpdateCount += count
            if updateStartTime == nil {
                updateStartTime = Date()
            }
            reportLongUpdateIfNeeded()
        }

        if var serverUpdates = serverUpdates {
            for i in serverUpdates.indices {
                do {
                    if try !localDatabase.exists(withId: serverUpdates[i].id) {
                        serverUpdates[i].didSucceed = false
                        try localDatabase.insert(updateEvent: serverUpdates[i])
                    }
                } catch {
                    throw ContentUpdateError.errorInsertingUpdateEvent(updateEventId: serverUpdates[i].id.uuidString)
                }
            }
        }
        return count
    }

    private func reportLongUpdateIfNeeded() {
        guard !didReportLongUpdate, totalUpdateCount >= Self.longUpdateThreshold else { return }
        didReportLongUpdate = true
        onLongUpdateDetected?()
    }

    private func retrieveUnsuccessfulLocalUpdates() async throws -> Int {
        // Replayed in server order: a deletion must never run before the creation it undoes.
        localUnsuccessfulUpdates = try localDatabase.unsuccessfulUpdates().sorted { $0.dateTime < $1.dateTime }
        return localUnsuccessfulUpdates?.count ?? 0
    }

    private func serverSync() async throws {
        guard let serverUpdates = serverUpdates, !serverUpdates.isEmpty else { return }

        for update in serverUpdates {
            guard !isCancellationRequested else { break }
            await process(updateEvent: update)
            processedUpdateNumber += 1
        }
    }

    private func syncUnsuccessful() async throws {
        guard let localUnsuccessfulUpdates = localUnsuccessfulUpdates, !localUnsuccessfulUpdates.isEmpty else { return }

        for update in localUnsuccessfulUpdates {
            guard !isCancellationRequested else { break }
            await process(updateEvent: update)
            processedUpdateNumber += 1
        }
    }

    private func process(updateEvent: UpdateEvent) async {
        if updateEvent.eventType != .deleted, isSupersededByDeletion(updateEvent) {
            settle(
                updateEvent,
                reason: "\(updateEvent.mediaType.description) \(updateEvent.contentId) foi removide depois deste evento, ignorando."
            )
            return
        }

        switch updateEvent.eventType {
        case .created:
            await createResource(for: updateEvent)

        case .metadataUpdated:
            await updateResource(for: updateEvent)

        case .fileUpdated:
            if [MediaType.author, MediaType.musicGenre].contains(updateEvent.mediaType) {
                logger.updateError(
                    "Evento do tipo 'arquivo atualizado' recebido para o \(updateEvent.mediaType.description) \(updateEvent.contentId), porém esse tipo de evento não é válido para esse tipo de mídia.",
                    updateEventId: updateEvent.id.uuidString
                )
            } else {
                await updateResourceFile(for: updateEvent)
            }

        case .deleted:
            await deleteResource(for: updateEvent)
        }
    }
}

// MARK: - Internal Functions - Stale Events

extension ContentUpdateService {

    /// A creation or update that failed and is retried after its content was deleted would
    /// otherwise bring the content back, since the deletion already ran and won't run again.
    private func isSupersededByDeletion(_ updateEvent: UpdateEvent) -> Bool {
        (try? localDatabase.hasDeletionEvent(forContentId: updateEvent.contentId, after: updateEvent.dateTime)) ?? false
    }

    /// Marks an event that no longer applies as succeeded so it stops being retried.
    private func settle(_ updateEvent: UpdateEvent, reason: String) {
        do {
            try localDatabase.markAsSucceeded(updateEventId: updateEvent.id)
            logger.updateSuccess(reason, updateEventId: updateEvent.id.uuidString)
        } catch {
            logger.updateError(
                "Erro ao tentar ignorar evento de \(updateEvent.mediaType.description) - \(updateEvent.contentId): \(error.localizedDescription)",
                updateEventId: updateEvent.id.uuidString
            )
        }
    }

    private func settleAsGoneFromServer(_ updateEvent: UpdateEvent) {
        settle(
            updateEvent,
            reason: "\(updateEvent.mediaType.description) \(updateEvent.contentId) não existe mais no servidor, ignorando."
        )
    }
}

// MARK: - Internal Functions - Processing Updates

extension ContentUpdateService {

    private func createResource(for updateEvent: UpdateEvent) async {
        do {
            guard try !resourceAlreadyExists(updateEvent) else {
                try localDatabase.markAsSucceeded(updateEventId: updateEvent.id)
                let message = "\(updateEvent.mediaType.description) - \(updateEvent.contentId) já existe, marcando evento como bem sucedido."
                logger.updateError(message, updateEventId: updateEvent.id.uuidString)
                return
            }

            // The file goes first: a row saved without its file would count as "already exists"
            // on retry, leaving content that can't play.
            switch updateEvent.mediaType {
            case .sound:
                let sound = try await apiClient.sound(updateEvent.contentId)
                try await fileManager.downloadSound(withId: updateEvent.contentId)
                try localDatabase.insert(sound: sound)
            case .author:
                try localDatabase.insert(author: try await apiClient.author(updateEvent.contentId))
            case .song:
                let song = try await apiClient.song(updateEvent.contentId)
                try await fileManager.downloadSong(withId: updateEvent.contentId)
                try localDatabase.insert(song: song)
            case .musicGenre:
                try localDatabase.insert(genre: try await apiClient.musicGenre(updateEvent.contentId))
            }

            try localDatabase.markAsSucceeded(updateEventId: updateEvent.id)
            logger.updateSuccess(
                "\(updateEvent.mediaType.description) \(updateEvent.contentId) criade com sucesso.",
                updateEventId: updateEvent.id.uuidString
            )
        } catch APIClientError.resourceNotFound {
            settleAsGoneFromServer(updateEvent)
        } catch {
            logger.updateError(
                "Erro ao tentar criar \(updateEvent.mediaType.description) - \(updateEvent.contentId): \(error.localizedDescription)",
                updateEventId: updateEvent.id.uuidString
            )
        }
    }

    private func resourceAlreadyExists(_ updateEvent: UpdateEvent) throws -> Bool {
        switch updateEvent.mediaType {
        case .sound, .song:
            return try localDatabase.contentExists(withId: updateEvent.contentId)
        case .author:
            return try localDatabase.author(withId: updateEvent.contentId) != nil
        case .musicGenre:
            return try localDatabase.musicGenre(withId: updateEvent.contentId) != nil
        }
    }

    private func updateResource(for updateEvent: UpdateEvent) async {
        do {
            switch updateEvent.mediaType {
            case .sound:
                try localDatabase.update(sound: try await apiClient.sound(updateEvent.contentId))
            case .author:
                try localDatabase.update(author: try await apiClient.author(updateEvent.contentId))
            case .song:
                try localDatabase.update(song: try await apiClient.song(updateEvent.contentId))
            case .musicGenre:
                try localDatabase.update(genre: try await apiClient.musicGenre(updateEvent.contentId))
            }

            try localDatabase.markAsSucceeded(updateEventId: updateEvent.id)
            logger.updateSuccess(
                "Dados de \(updateEvent.mediaType.description) \(updateEvent.contentId) atualizados com sucesso.",
                updateEventId: updateEvent.id.uuidString
            )
        } catch APIClientError.resourceNotFound {
            settleAsGoneFromServer(updateEvent)
        } catch {
            logger.updateError(
                "Erro ao tentar atualizar dados de \(updateEvent.mediaType.description) - \(updateEvent.contentId): \(error.localizedDescription)",
                updateEventId: updateEvent.id.uuidString
            )
        }
    }

    private func updateResourceFile(for updateEvent: UpdateEvent) async {
        guard [MediaType.sound, MediaType.song].contains(updateEvent.mediaType) else { return }
        do {
            if updateEvent.mediaType == .sound {
                try await fileManager.downloadSound(withId: updateEvent.contentId)
                try localDatabase.setIsFromServer(to: true, onSoundId: updateEvent.contentId)
            } else {
                try await fileManager.downloadSong(withId: updateEvent.contentId)
                try localDatabase.setIsFromServer(to: true, onSongId: updateEvent.contentId)
            }
            try localDatabase.markAsSucceeded(updateEventId: updateEvent.id)
            logger.updateSuccess("Arquivo de \(updateEvent.mediaType.description) \(updateEvent.contentId) atualizado.", updateEventId: updateEvent.id.uuidString)
        } catch {
            logger.updateError(
                "Erro ao tentar atualizar arquivo de \(updateEvent.mediaType.description) - \(updateEvent.contentId): \(error.localizedDescription)",
                updateEventId: updateEvent.id.uuidString
            )
        }
    }

    private func deleteResource(for updateEvent: UpdateEvent) async {
        do {
            switch updateEvent.mediaType {
            case .sound:
                try localDatabase.delete(soundId: updateEvent.contentId)
                try fileManager.removeSoundFile(id: updateEvent.contentId)
            case .author:
                try localDatabase.delete(authorId: updateEvent.contentId)
            case .song:
                try localDatabase.delete(songId: updateEvent.contentId)
                try fileManager.removeSongFile(id: updateEvent.contentId)
            case .musicGenre:
                try localDatabase.delete(genreId: updateEvent.contentId)
            }

            try localDatabase.markAsSucceeded(updateEventId: updateEvent.id)
            logger.updateSuccess(
                "\(updateEvent.mediaType.description) \(updateEvent.contentId) removide com sucesso.",
                updateEventId: updateEvent.id.uuidString
            )
        } catch {
            logger.updateError(
                "Erro ao tentar remover \(updateEvent.mediaType.description) - \(updateEvent.contentId): \(error.localizedDescription)",
                updateEventId: updateEvent.id.uuidString
            )
        }
    }
}

// MARK: - One-Time Refresh of Sound Authors

extension ContentUpdateService {

    /// How long to wait before downloading the snapshot again after a try that didn't work.
    static let soundAuthorsRetryInterval: TimeInterval = 24 * 60 * 60

    /// Gives the sounds already on the device their `authorIds`. Older versions of the app
    /// settled the events that brought co-authors without saving them, and settled events
    /// don't come back. Changes nothing else, and never fails the sync it runs in.
    ///
    /// Returns `true` if it gave any sound a co-author.
    private func refreshSoundAuthorsIfNeeded() async -> Bool {
        guard !isCancellationRequested, !appMemory.hasRefreshedSoundAuthors() else {
            return false
        }
        if let lastAttempt = appMemory.lastSoundAuthorsRefreshAttempt() {
            // A date in the future means the clock was wrong back then, so it doesn't count.
            let elapsed = Date.now.timeIntervalSince(lastAttempt)
            guard elapsed < 0 || elapsed >= Self.soundAuthorsRetryInterval else {
                return false
            }
        }

        // Saved before the request, so being killed halfway also waits for the next try.
        appMemory.lastSoundAuthorsRefreshAttempt(.now)
        do {
            let snapshot = try await apiClient.contentSnapshot()
            let localIds = try localDatabase.localContentIds().sounds
            var didAddCoAuthors = false
            try localDatabase.performInTransaction {
                for sound in snapshot.sounds where localIds.contains(sound.id) {
                    guard let authorIds = sound.authorIds else { continue }
                    try localDatabase.update(authorIds: authorIds, onSoundId: sound.id)
                    didAddCoAuthors = didAddCoAuthors || authorIds.count > 1
                }
            }
            noteSoundAuthors(in: snapshot)
            consoleLog.notice("Sound authors refresh: done \(self.appMemory.hasRefreshedSoundAuthors()), co-authors found \(didAddCoAuthors)")
            return didAddCoAuthors
        } catch {
            consoleLog.error("Sound authors refresh failed, tries again in a day: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// Ends the one-time refresh once a snapshot that has the lists was saved. One without
    /// them came from an older server, so it only counts as a try.
    private func noteSoundAuthors(in snapshot: ContentSnapshot) {
        if !snapshot.sounds.isEmpty, snapshot.sounds.allSatisfy({ $0.authorIds != nil }) {
            appMemory.hasRefreshedSoundAuthors(true)
        } else {
            appMemory.lastSoundAuthorsRefreshAttempt(.now)
        }
    }
}

// MARK: - First Sync From a Snapshot

extension ContentUpdateService {

    enum SnapshotSyncResult: Equatable {
        /// The device has synced before, or the server has no snapshot: sync from events.
        case notNeeded
        /// Everything applied and the cursor saved: continue with the events after it.
        case completed(didChangeContent: Bool)
        /// Some files failed or the run was cancelled. No cursor is saved, so the next run
        /// applies the snapshot again; what's already on the device is skipped.
        case incomplete(didChangeContent: Bool)
    }

    /// How many files a first sync downloads at once.
    static let concurrentDownloads = 4

    private enum FileDownload {
        case newSound(Sound)
        case newSong(Song)
        /// Content whose bundled file was replaced on the server.
        case replacedSound(id: String)
        case replacedSong(id: String)
    }

    private struct SnapshotChanges {
        var newSounds = [Sound]()
        var newSongs = [Song]()
        var deletedSoundIds = [String]()
        var deletedSongIds = [String]()
        var otherInsertsAndDeletes = 0
    }

    /// Where to ask for events from: the newest stored event, or the snapshot's cursor when
    /// that is newer. "all" only before the first sync.
    private func syncCursor() -> String {
        let lastEventDate = localDatabase.dateTimeOfLastUpdate()
        guard let snapshotCursor = appMemory.contentSyncCursor() else {
            return lastEventDate
        }
        guard lastEventDate != "all" else {
            return snapshotCursor
        }
        return max(lastEventDate, snapshotCursor)
    }

    /// Replaces the first sync's replay of every event since 2023 (over a thousand requests,
    /// one at a time) with one request for the snapshot, plus the files the device is missing.
    private func syncFromSnapshotIfNeeded() async throws -> SnapshotSyncResult {
        guard syncCursor() == "all" else {
            return .notNeeded
        }

        consoleLog.notice("First sync: asking for the snapshot")
        var start = ContinuousClock.now
        let snapshot: ContentSnapshot
        do {
            snapshot = try await apiClient.contentSnapshot()
        } catch APIClientError.resourceNotFound {
            consoleLog.notice("No snapshot on this server (404): replaying every event instead")
            appMemory.lastSoundAuthorsRefreshAttempt(.now)
            return .notNeeded
        }
        consoleLog.notice("Snapshot: \(snapshot.sounds.count) sounds, \(snapshot.authors.count) authors, \(snapshot.songs.count) songs, \(snapshot.musicGenres.count) genres, cursor \(snapshot.cursor ?? "none", privacy: .public), in \(seconds(since: start), privacy: .public)")
        guard !snapshot.sounds.isEmpty else {
            throw ContentUpdateError.emptySnapshot
        }

        start = ContinuousClock.now
        let changes = try applyMetadata(of: snapshot, over: try localDatabase.localContentIds())
        consoleLog.notice("Saved the snapshot in \(seconds(since: start), privacy: .public): \(changes.newSounds.count) new sounds and \(changes.newSongs.count) new songs waiting for files, \(changes.deletedSoundIds.count) sounds and \(changes.deletedSongIds.count) songs deleted, \(changes.otherInsertsAndDeletes) authors and genres added or deleted")

        for id in changes.deletedSoundIds {
            try? fileManager.removeSoundFile(id: id)
        }
        for id in changes.deletedSongIds {
            try? fileManager.removeSongFile(id: id)
        }

        let downloads = try filesToDownload(for: snapshot, changes: changes)
        consoleLog.notice("Downloading \(downloads.count) files, \(Self.concurrentDownloads) at a time")
        start = ContinuousClock.now
        let (succeeded, failed, missing) = await download(downloads)
        consoleLog.notice("Downloaded \(succeeded) files in \(seconds(since: start), privacy: .public), \(missing.count) missing on the server, \(failed) failed or not started")

        let didChangeContent = succeeded > 0
            || !changes.deletedSoundIds.isEmpty
            || !changes.deletedSongIds.isEmpty
            || changes.otherInsertsAndDeletes > 0

        guard failed == 0, !isCancellationRequested else {
            logger.updateError("Sincronização inicial incompleta: \(failed) de \(downloads.count) arquivos não baixados. Continua na próxima atualização.")
            return .incomplete(didChangeContent: didChangeContent)
        }

        // Stored only now: a stored event ends the snapshot's own retries, which the other
        // failures above still need.
        try queueRetries(for: missing, at: snapshot.cursor ?? Date.now.iso8601withFractionalSeconds)

        if let cursor = snapshot.cursor {
            appMemory.setContentSyncCursor(cursor)
        }
        noteSoundAuthors(in: snapshot)
        logger.updateSuccess("Sincronização inicial concluída: \(succeeded) arquivos baixados, \(changes.deletedSoundIds.count + changes.deletedSongIds.count) removidos.")
        return .completed(didChangeContent: didChangeContent)
    }

    /// Brings every row in line with the snapshot in one transaction: updates what the device
    /// has, adds authors and genres it doesn't, and deletes what the server no longer lists.
    /// New sounds and songs wait for their files, like in `createResource(for:)`.
    private func applyMetadata(of snapshot: ContentSnapshot, over local: LocalContentIds) throws -> SnapshotChanges {
        var changes = SnapshotChanges()

        try localDatabase.performInTransaction {
            for genre in snapshot.musicGenres {
                if local.musicGenres.contains(genre.id) {
                    try localDatabase.update(genre: genre)
                } else {
                    try localDatabase.insert(genre: genre)
                    changes.otherInsertsAndDeletes += 1
                }
            }
            for id in local.musicGenres.subtracting(snapshot.musicGenres.map(\.id)) {
                try localDatabase.delete(genreId: id)
                changes.otherInsertsAndDeletes += 1
            }

            for author in snapshot.authors {
                if local.authors.contains(author.id) {
                    try localDatabase.update(author: author)
                } else {
                    try localDatabase.insert(author: author)
                    changes.otherInsertsAndDeletes += 1
                }
            }
            for id in local.authors.subtracting(snapshot.authors.map(\.id)) {
                try localDatabase.delete(authorId: id)
                changes.otherInsertsAndDeletes += 1
            }

            for sound in snapshot.sounds {
                if local.sounds.contains(sound.id) {
                    try localDatabase.update(sound: sound)
                } else {
                    changes.newSounds.append(sound)
                }
            }
            for id in local.sounds.subtracting(snapshot.sounds.map(\.id)) {
                try localDatabase.delete(soundId: id)
                changes.deletedSoundIds.append(id)
            }

            for song in snapshot.songs {
                if local.songs.contains(song.id) {
                    try localDatabase.update(song: song)
                } else {
                    changes.newSongs.append(song)
                }
            }
            for id in local.songs.subtracting(snapshot.songs.map(\.id)) {
                try localDatabase.delete(songId: id)
                changes.deletedSongIds.append(id)
            }
        }

        return changes
    }

    private func filesToDownload(for snapshot: ContentSnapshot, changes: SnapshotChanges) throws -> [FileDownload] {
        var downloads = changes.newSounds.map(FileDownload.newSound) + changes.newSongs.map(FileDownload.newSong)

        // Only a copy from the app bundle can be out of date: on a first sync, any file the
        // device downloaded came from an earlier run of this same snapshot.
        let replacedIds = snapshot.replacedFileIds ?? []
        if !replacedIds.isEmpty {
            downloads += try localDatabase.sounds(withIds: replacedIds)
                .filter { $0.isFromServer != true }
                .map { FileDownload.replacedSound(id: $0.id) }
            downloads += try localDatabase.songs(withIds: replacedIds)
                .filter { $0.isFromServer != true }
                .map { FileDownload.replacedSong(id: $0.id) }
        }
        return downloads
    }

    /// Downloads `concurrentDownloads` files at a time, saving each row once its file is in.
    /// A file the server answers 404 for comes back in `missing` instead of failing: one botched
    /// upload must not keep every new install from finishing its snapshot.
    private func download(_ downloads: [FileDownload]) async -> (succeeded: Int, failed: Int, missing: [FileDownload]) {
        guard !downloads.isEmpty else {
            return (0, 0, [])
        }

        totalUpdateCount += downloads.count
        if updateStartTime == nil {
            updateStartTime = Date()
        }
        reportLongUpdateIfNeeded()

        var succeeded = 0
        var failed = 0
        var missing = [FileDownload]()
        var nextIndex = 0

        // Children report an index, not the download itself, so nothing they return has to
        // be Sendable. They run on the main actor but spend their time awaiting the network.
        await withTaskGroup(of: (Int, Error?).self) { group in
            while nextIndex < min(Self.concurrentDownloads, downloads.count) {
                let index = nextIndex
                group.addTask { @MainActor in (index, await self.fetchFile(for: downloads[index])) }
                nextIndex += 1
            }

            while let (index, error) = await group.next() {
                do {
                    if let error {
                        throw error
                    }
                    try save(downloads[index])
                    succeeded += 1
                } catch FileError.downloadFailed(404) {
                    missing.append(downloads[index])
                    let what = describe(downloads[index])
                    logger.updateError("O arquivo de \(what) não está no servidor. Tenta de novo nas próximas atualizações.")
                    consoleLog.error("Missing on the server (404), retried in later syncs: \(what, privacy: .public)")
                } catch {
                    failed += 1
                    let what = describe(downloads[index])
                    logger.updateError("Erro ao baixar \(what): \(error.localizedDescription)")
                    consoleLog.error("Download failed for \(what, privacy: .public): \(error.localizedDescription, privacy: .public)")
                }
                processedUpdateNumber += 1
                if (succeeded + failed + missing.count) % 50 == 0 {
                    consoleLog.notice("… \(succeeded + failed + missing.count) of \(downloads.count) files")
                }

                if !isCancellationRequested, nextIndex < downloads.count {
                    let index = nextIndex
                    group.addTask { @MainActor in (index, await self.fetchFile(for: downloads[index])) }
                    nextIndex += 1
                }
            }
        }

        // Cancelled before starting some: they count as not downloaded.
        failed += downloads.count - nextIndex
        return (succeeded, failed, missing)
    }

    /// Stores a failed event for each file the server didn't have, which `retryLocal()` tries
    /// again on every sync, as the old event sync did with a creation whose file was missing.
    /// Dated at the cursor, so a deletion published later still supersedes it.
    private func queueRetries(for missing: [FileDownload], at dateTime: String) throws {
        guard !missing.isEmpty else {
            return
        }
        try localDatabase.performInTransaction {
            for download in missing {
                let (contentId, mediaType, eventType): (String, MediaType, EventType) = switch download {
                case .newSound(let sound): (sound.id, .sound, .created)
                case .newSong(let song): (song.id, .song, .created)
                case .replacedSound(let id): (id, .sound, .fileUpdated)
                case .replacedSong(let id): (id, .song, .fileUpdated)
                }
                try localDatabase.insert(updateEvent: UpdateEvent(
                    contentId: contentId,
                    dateTime: dateTime,
                    mediaType: mediaType,
                    eventType: eventType,
                    didSucceed: false
                ))
            }
        }
    }

    private func fetchFile(for download: FileDownload) async -> Error? {
        do {
            switch download {
            case .newSound(let sound):
                try await fileManager.downloadSound(withId: sound.id)
            case .replacedSound(let id):
                try await fileManager.downloadSound(withId: id)
            case .newSong(let song):
                try await fileManager.downloadSong(withId: song.id)
            case .replacedSong(let id):
                try await fileManager.downloadSong(withId: id)
            }
            return nil
        } catch {
            return error
        }
    }

    private func save(_ download: FileDownload) throws {
        switch download {
        case .newSound(let sound):
            try localDatabase.insert(sound: sound)
        case .newSong(let song):
            try localDatabase.insert(song: song)
        case .replacedSound(let id):
            try localDatabase.setIsFromServer(to: true, onSoundId: id)
        case .replacedSong(let id):
            try localDatabase.setIsFromServer(to: true, onSongId: id)
        }
    }

    private func describe(_ download: FileDownload) -> String {
        switch download {
        case .newSound(let sound): "o som \(sound.id)"
        case .newSong(let song): "a música \(song.id)"
        case .replacedSound(let id): "o arquivo novo do som \(id)"
        case .replacedSong(let id): "o arquivo novo da música \(id)"
        }
    }
}

//
//  ContentUpdateServiceSnapshotTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

/// A first sync from `v4/content-snapshot` instead of replaying every event.
@MainActor
struct ContentUpdateServiceSnapshotTests {

    private let service: ContentUpdateService
    private let apiClient = FakeAPIClient()
    private let localDatabase = FakeLocalDatabase()
    private let fileManager = FakeContentFileManager()
    private let appMemory = FakeAppPersistentMemory()
    private let logger = FakeLoggerService()

    private static let cursor = "2026-12-01T10:00:00.000Z"

    init() {
        appMemory.hasAllowedContentUpdate(true)
        service = ContentUpdateService(
            apiClient: apiClient,
            database: localDatabase,
            fileManager: fileManager,
            appMemory: appMemory,
            logger: logger
        )
    }

    private func snapshot(
        cursor: String? = Self.cursor,
        sounds: [String] = ["SOUND"],
        authors: [String] = [],
        songs: [String] = [],
        musicGenres: [String] = [],
        replacedFileIds: [String]? = nil
    ) -> ContentSnapshot {
        ContentSnapshot(
            cursor: cursor,
            sounds: sounds.map { Sound(id: $0, title: $0, isFromServer: true) },
            authors: authors.map { Author(id: $0, name: $0) },
            songs: songs.map { Song(id: $0, title: $0, genreId: "GENRE", genreName: nil, isFromServer: true) },
            musicGenres: musicGenres.map { MusicGenre(id: $0, symbol: "🎶", name: $0, isHidden: false) },
            replacedFileIds: replacedFileIds
        )
    }

    // MARK: - When it runs

    @Test
    func update_whenServerHasNoSnapshot_shouldSyncFromAllEvents() async {
        await service.update()

        #expect(apiClient.contentSnapshotCalls == 1)
        #expect(apiClient.fetchUpdateEventsDates == ["all"])
        #expect(appMemory.contentSyncCursorValue == nil)
        #expect(service.lastUpdateStatus == .done)
    }

    @Test
    func update_afterASnapshotSync_shouldContinueFromTheCursorWithoutASnapshot() async {
        appMemory.hasRefreshedSoundAuthorsValue = true
        appMemory.contentSyncCursorValue = Self.cursor

        await service.update()

        #expect(apiClient.contentSnapshotCalls == 0)
        #expect(apiClient.fetchUpdateEventsDates == [Self.cursor])
    }

    @Test
    func update_withAStoredEventNewerThanTheCursor_shouldContinueFromTheEvent() async {
        appMemory.hasRefreshedSoundAuthorsValue = true
        appMemory.contentSyncCursorValue = "2026-12-01T10:00:00Z"
        localDatabase.localUpdates = [
            UpdateEvent(contentId: "SOUND", dateTime: "2026-12-05T10:00:00Z", mediaType: .sound, eventType: .created, didSucceed: true)
        ]

        await service.update()

        #expect(apiClient.contentSnapshotCalls == 0)
        #expect(apiClient.fetchUpdateEventsDates == ["2026-12-05T10:00:00Z"])
    }

    @Test
    func update_withStoredEventsAndNoCursor_shouldNotFetchTheSnapshot() async {
        appMemory.hasRefreshedSoundAuthorsValue = true
        localDatabase.localUpdates = [
            UpdateEvent(contentId: "SOUND", dateTime: "2026-12-05T10:00:00Z", mediaType: .sound, eventType: .created, didSucceed: true)
        ]

        await service.update()

        #expect(apiClient.contentSnapshotCalls == 0)
        #expect(apiClient.fetchUpdateEventsDates == ["2026-12-05T10:00:00Z"])
    }

    // MARK: - Applying it

    @Test
    func update_onFirstSync_shouldApplyTheSnapshotAndContinueFromItsCursor() async {
        localDatabase.localContentIdsValue = LocalContentIds(
            sounds: ["BUNDLED", "GONE"],
            authors: ["AUTHOR", "GONE-AUTHOR"],
            songs: ["GONE-SONG"],
            musicGenres: ["GENRE"]
        )
        apiClient.contentSnapshotResult = .success(snapshot(
            sounds: ["BUNDLED", "NEW"],
            authors: ["AUTHOR", "NEW-AUTHOR"],
            songs: ["NEW-SONG"],
            musicGenres: ["GENRE", "NEW-GENRE"]
        ))

        let didUpdate = await service.update()

        #expect(didUpdate)
        #expect(service.lastUpdateStatus == .done)
        #expect(localDatabase.transactionCount == 1)

        #expect(localDatabase.updatedSoundIds == ["BUNDLED"])
        #expect(fileManager.downloadedSoundIds == ["NEW"])
        #expect(localDatabase.insertedSoundIds == ["NEW"])
        #expect(localDatabase.deletedSoundIds == ["GONE"])
        #expect(fileManager.removedSoundFileIds == ["GONE"])

        #expect(fileManager.downloadedSongIds == ["NEW-SONG"])
        #expect(localDatabase.insertedSongIds == ["NEW-SONG"])
        #expect(localDatabase.deletedSongIds == ["GONE-SONG"])
        #expect(fileManager.removedSongFileIds == ["GONE-SONG"])

        #expect(localDatabase.updatedAuthorIds == ["AUTHOR"])
        #expect(localDatabase.insertedAuthorIds == ["NEW-AUTHOR"])
        #expect(localDatabase.deletedAuthorIds == ["GONE-AUTHOR"])

        #expect(localDatabase.updatedGenreIds == ["GENRE"])
        #expect(localDatabase.insertedGenreIds == ["NEW-GENRE"])
        #expect(localDatabase.deletedGenreIds.isEmpty)

        #expect(appMemory.contentSyncCursorValue == Self.cursor)
        #expect(apiClient.fetchUpdateEventsDates == [Self.cursor])
    }

    @Test
    func update_whenNothingChanged_shouldReportNoUpdates() async {
        localDatabase.localContentIdsValue = LocalContentIds(sounds: ["SOUND"])
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ["SOUND"]))

        let didUpdate = await service.update()

        #expect(!didUpdate)
        #expect(fileManager.downloadedSoundIds.isEmpty)
        #expect(appMemory.contentSyncCursorValue == Self.cursor)
    }

    @Test
    func update_whenASnapshotHasNoSounds_shouldChangeNothing() async {
        localDatabase.localContentIdsValue = LocalContentIds(sounds: ["SOUND"], authors: ["AUTHOR"])
        apiClient.contentSnapshotResult = .success(snapshot(sounds: [], authors: []))

        await service.update()

        #expect(service.lastUpdateStatus == .updateError)
        #expect(localDatabase.transactionCount == 0)
        #expect(localDatabase.deletedSoundIds.isEmpty)
        #expect(localDatabase.deletedAuthorIds.isEmpty)
        #expect(appMemory.contentSyncCursorValue == nil)
        #expect(apiClient.fetchUpdateEventsDates.isEmpty)
    }

    @Test
    func update_whenTheSnapshotRequestFails_shouldNotFallBackToAllEvents() async {
        apiClient.contentSnapshotResult = .failure(URLError(.notConnectedToInternet))

        await service.update()

        #expect(service.lastUpdateStatus == .updateError)
        #expect(apiClient.fetchUpdateEventsDates.isEmpty)
    }

    // MARK: - Files

    @Test
    func update_whenADownloadFails_shouldRetryTheSnapshotNextTime() async {
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ["OK", "FAILS"]))
        fileManager.failingDownloadIds = ["FAILS"]

        await service.update()

        #expect(localDatabase.insertedSoundIds == ["OK"])
        #expect(appMemory.contentSyncCursorValue == nil)
        #expect(apiClient.fetchUpdateEventsDates.isEmpty)

        // The second run finds "OK" on the device and only downloads what's missing.
        localDatabase.localContentIdsValue = LocalContentIds(sounds: ["OK"])
        fileManager.failingDownloadIds = []
        fileManager.downloadedSoundIds = []

        await service.update()

        #expect(apiClient.contentSnapshotCalls == 2)
        #expect(fileManager.downloadedSoundIds == ["FAILS"])
        #expect(localDatabase.insertedSoundIds == ["OK", "FAILS"])
        #expect(appMemory.contentSyncCursorValue == Self.cursor)
        #expect(apiClient.fetchUpdateEventsDates == [Self.cursor])
    }

    @Test
    func update_whenAnMP3IsMissingOnTheServer_shouldSkipItAndStillFinish() async throws {
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ["OK", "MISSING"]))
        fileManager.missingOnServerIds = ["MISSING"]

        await service.update()

        #expect(service.lastUpdateStatus == .done)
        #expect(localDatabase.insertedSoundIds == ["OK"])
        #expect(appMemory.contentSyncCursorValue == Self.cursor)
        #expect(apiClient.fetchUpdateEventsDates == [Self.cursor])

        let retry = try #require(localDatabase.insertedUpdateEvents.first)
        #expect(localDatabase.insertedUpdateEvents.count == 1)
        #expect(retry.contentId == "MISSING")
        #expect(retry.mediaType == .sound)
        #expect(retry.eventType == .created)
        #expect(retry.didSucceed == false)
        #expect(retry.dateTime == Self.cursor)
    }

    @Test
    func update_afterSkippingAMissingMP3_shouldAddItOnceTheFileIsUploaded() async {
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ["OK", "MISSING"]))
        fileManager.missingOnServerIds = ["MISSING"]
        await service.update()

        // The file is uploaded; the next sync retries the stored event instead of the snapshot.
        localDatabase.localUpdates = localDatabase.insertedUpdateEvents
        fileManager.missingOnServerIds = []
        apiClient.sound = Sound(id: "MISSING", title: "MISSING", isFromServer: true)

        await service.update()

        #expect(apiClient.contentSnapshotCalls == 1)
        #expect(localDatabase.insertedSoundIds == ["OK", "MISSING"])
        #expect(localDatabase.localUpdates.allSatisfy { $0.didSucceed == true })
    }

    @Test
    func update_whenAReplacedFileIsMissingOnTheServer_shouldKeepTheBundledCopyAndRetry() async throws {
        localDatabase.localContentIdsValue = LocalContentIds(sounds: ["BUNDLED"])
        localDatabase.sounds = [Sound(id: "BUNDLED", title: "", isFromServer: nil)]
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ["BUNDLED"], replacedFileIds: ["BUNDLED"]))
        fileManager.missingOnServerIds = ["BUNDLED"]

        await service.update()

        #expect(localDatabase.soundIdsSetAsFromServer.isEmpty)
        #expect(localDatabase.deletedSoundIds.isEmpty)
        #expect(appMemory.contentSyncCursorValue == Self.cursor)
        let retry = try #require(localDatabase.insertedUpdateEvents.first)
        #expect(retry.contentId == "BUNDLED")
        #expect(retry.eventType == .fileUpdated)
    }

    @Test
    func update_whenAnotherDownloadFails_shouldNotStoreRetriesForMissingFiles() async {
        // The snapshot runs again next time and tries both again; a stored event would stop it.
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ["MISSING", "FAILS"]))
        fileManager.missingOnServerIds = ["MISSING"]
        fileManager.failingDownloadIds = ["FAILS"]

        await service.update()

        #expect(localDatabase.insertedUpdateEvents.isEmpty)
        #expect(appMemory.contentSyncCursorValue == nil)
        #expect(apiClient.fetchUpdateEventsDates.isEmpty)
    }

    @Test
    func update_shouldDownloadSeveralFilesAtOnce() async {
        let ids = (1...10).map { "SOUND-\($0)" }
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ids))
        fileManager.downloadDelay = .milliseconds(20)

        await service.update()

        #expect(fileManager.maxConcurrentDownloads == ContentUpdateService.concurrentDownloads)
        #expect(Set(localDatabase.insertedSoundIds) == Set(ids))
        #expect(service.totalUpdateCount == ids.count)
        #expect(service.processedUpdateNumber == ids.count)
    }

    // MARK: - Banner's done state

    @Test
    func update_whenALongSnapshotSyncFinishes_shouldMarkTheFinish() async {
        let ids = (1...ContentUpdateService.longUpdateThreshold).map { "SOUND-\($0)" }
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ids))

        await service.update()

        #expect(service.longUpdateFinishedAt != nil)
        #expect(!service.isUpdating)
    }

    @Test
    func update_whenTheSyncIsShort_shouldNotMarkAFinish() async {
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ["SOUND"]))

        await service.update()

        #expect(service.longUpdateFinishedAt == nil)
    }

    @Test
    func update_whenALongSnapshotSyncHasFailedDownloads_shouldNotMarkAFinish() async {
        let ids = (1...ContentUpdateService.longUpdateThreshold).map { "SOUND-\($0)" }
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ids))
        fileManager.failingDownloadIds = ["SOUND-1"]

        await service.update()

        #expect(service.longUpdateFinishedAt == nil)
    }

    @Test
    func update_whenTheNextRunStarts_shouldClearTheLastFinish() async {
        let ids = (1...ContentUpdateService.longUpdateThreshold).map { "SOUND-\($0)" }
        apiClient.contentSnapshotResult = .success(snapshot(sounds: ids))
        await service.update()
        #expect(service.longUpdateFinishedAt != nil)

        await service.update()

        #expect(service.longUpdateFinishedAt == nil)
    }

    @Test
    func update_shouldDownloadReplacedFilesOnlyForBundledCopies() async {
        localDatabase.localContentIdsValue = LocalContentIds(sounds: ["BUNDLED", "DOWNLOADED"], songs: ["BUNDLED-SONG"])
        localDatabase.sounds = [
            Sound(id: "BUNDLED", title: "", isFromServer: nil),
            Sound(id: "DOWNLOADED", title: "", isFromServer: true),
        ]
        localDatabase.songs = [Song(id: "BUNDLED-SONG", title: "", genreId: "GENRE", genreName: nil, isFromServer: false)]
        apiClient.contentSnapshotResult = .success(snapshot(
            sounds: ["BUNDLED", "DOWNLOADED"],
            songs: ["BUNDLED-SONG"],
            replacedFileIds: ["BUNDLED", "DOWNLOADED", "BUNDLED-SONG"]
        ))

        await service.update()

        #expect(fileManager.downloadedSoundIds == ["BUNDLED"])
        #expect(localDatabase.soundIdsSetAsFromServer == ["BUNDLED"])
        #expect(fileManager.downloadedSongIds == ["BUNDLED-SONG"])
        #expect(localDatabase.songIdsSetAsFromServer == ["BUNDLED-SONG"])
        #expect(localDatabase.insertedSoundIds.isEmpty)
    }

    // MARK: - Decoding

    @Test
    func contentSnapshot_decodesTheServerJSON() throws {
        let json = """
        {
          "cursor": "2026-12-01T10:00:00.000Z",
          "sounds": [{"id": "S", "title": "Som", "authorId": "A", "description": "", "filename": "s.mp3",
                      "dateAdded": "2026-10-01T12:34:56Z", "duration": 2.5, "isOffensive": false, "isFromServer": true}],
          "authors": [{"id": "A", "name": "Fulano", "isHidden": false}],
          "songs": [{"id": "M", "title": "Música", "description": "", "genreId": "G", "duration": 120,
                     "filename": "m.mp3", "dateAdded": "2026-10-01T12:34:56Z", "isOffensive": false, "isFromServer": true}],
          "musicGenres": [{"id": "G", "symbol": "🎶", "name": "Pagode", "isHidden": false}]
        }
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601

        let snapshot = try decoder.decode(ContentSnapshot.self, from: Data(json.utf8))

        #expect(snapshot.cursor == "2026-12-01T10:00:00.000Z")
        #expect(snapshot.sounds.map(\.id) == ["S"])
        #expect(snapshot.authors.map(\.id) == ["A"])
        #expect(snapshot.songs.map(\.id) == ["M"])
        #expect(snapshot.musicGenres.map(\.id) == ["G"])
        // A server from before `replacedFileIds` leaves it out.
        #expect(snapshot.replacedFileIds == nil)
    }
}

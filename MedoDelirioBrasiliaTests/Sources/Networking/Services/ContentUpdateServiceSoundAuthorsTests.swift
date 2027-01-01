//
//  ContentUpdateServiceSoundAuthorsTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 01/01/27.
//

import Foundation
import Testing
@testable import MedoDelirio

/// The one-time refresh that gives sounds already on the device their co-authors.
@MainActor
struct ContentUpdateServiceSoundAuthorsTests {

    private let apiClient = FakeAPIClient()
    private let localDatabase = FakeLocalDatabase()
    private let fileManager = FakeContentFileManager()
    private let appMemory = FakeAppPersistentMemory()
    private let service: ContentUpdateService

    private static let cursor = "2026-12-01T10:00:00.000Z"

    /// An install that has synced before, with two sounds.
    init() {
        appMemory.hasAllowedContentUpdate(true)
        appMemory.contentSyncCursorValue = Self.cursor
        localDatabase.localContentIdsValue = LocalContentIds(sounds: ["ONE", "TWO", "GONE"], authors: ["A"])
        service = ContentUpdateService(
            apiClient: apiClient,
            database: localDatabase,
            fileManager: fileManager,
            appMemory: appMemory,
            logger: FakeLoggerService()
        )
    }

    private func snapshot(_ authorIds: [String: [String]?]) -> ContentSnapshot {
        ContentSnapshot(
            cursor: "2027-01-01T10:00:00.000Z",
            sounds: authorIds.map { Sound(id: $0.key, title: $0.key, authorId: "A", authorIds: $0.value, isFromServer: true) },
            authors: [Author(id: "A", name: "A"), Author(id: "NEW-AUTHOR", name: "B")],
            songs: [],
            musicGenres: [],
            replacedFileIds: ["ONE"]
        )
    }

    // MARK: - Success

    @Test
    func refresh_shouldOnlyUpdateTheListsOfSoundsOnTheDevice() async {
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": ["A", "B"], "TWO": ["A"], "NOT-HERE": ["A", "B"]]))

        let didUpdate = await service.update()

        #expect(didUpdate)
        #expect(service.lastUpdateStatus == .done)
        #expect(localDatabase.authorIdsBySoundId == ["ONE": ["A", "B"], "TWO": ["A"]])
        #expect(localDatabase.transactionCount == 1)
        #expect(appMemory.hasRefreshedSoundAuthorsValue)

        #expect(localDatabase.insertedSoundIds.isEmpty)
        #expect(localDatabase.updatedSoundIds.isEmpty)
        #expect(localDatabase.deletedSoundIds.isEmpty)
        #expect(localDatabase.insertedAuthorIds.isEmpty)
        #expect(localDatabase.deletedAuthorIds.isEmpty)
        #expect(fileManager.downloadedSoundIds.isEmpty)
        #expect(appMemory.contentSyncCursorValue == Self.cursor)
        #expect(apiClient.fetchUpdateEventsDates == [Self.cursor])
    }

    @Test
    func refresh_shouldRunOncePerInstall() async {
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": ["A", "B"]]))

        await service.update()
        appMemory.lastSoundAuthorsRefreshAttemptValue = .distantPast
        await service.update()

        #expect(apiClient.contentSnapshotCalls == 1)
    }

    @Test
    func refresh_withoutAnyCoAuthor_shouldFinishWithoutReportingNews() async {
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": ["A"], "TWO": ["A"]]))

        let didUpdate = await service.update()

        #expect(!didUpdate)
        #expect(appMemory.hasRefreshedSoundAuthorsValue)
    }

    @Test
    func refresh_shouldReachARealDatabase() async throws {
        let database = LocalDatabase(filepath: ":memory:")
        try database.migrateIfNeeded()
        try database.insert(author: Author(id: "A", name: "Lula"))
        try database.insert(author: Author(id: "B", name: "Dilma"))
        try database.insert(sound: Sound(id: "ONE", title: "Título daqui", authorId: "A", isFromServer: true))
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": ["A", "B"], "NOT-HERE": ["A"]]))
        let service = ContentUpdateService(
            apiClient: apiClient, database: database, fileManager: fileManager, appMemory: appMemory, logger: FakeLoggerService()
        )

        await service.update()

        let sounds = try database.sounds(allowSensitive: true)
        #expect(sounds.map(\.title) == ["Título daqui"])
        #expect(sounds.map(\.subtitle) == ["Lula e Dilma"])
        #expect(try database.localContentIds().authors == ["A", "B"])
    }

    // MARK: - Failure

    @Test
    func refresh_whenTheRequestFails_shouldNotFailTheSyncAndWaitToRetry() async {
        apiClient.contentSnapshotResult = .failure(URLError(.timedOut))

        let didUpdate = await service.update()
        #expect(!didUpdate)
        #expect(service.lastUpdateStatus == .done)
        #expect(!appMemory.hasRefreshedSoundAuthorsValue)

        // Right after, it doesn't ask again.
        await service.update()
        #expect(apiClient.contentSnapshotCalls == 1)

        // A day later it does, and finishes.
        appMemory.lastSoundAuthorsRefreshAttemptValue = .now - ContentUpdateService.soundAuthorsRetryInterval
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": ["A", "B"]]))
        await service.update()
        #expect(apiClient.contentSnapshotCalls == 2)
        #expect(localDatabase.authorIdsBySoundId == ["ONE": ["A", "B"]])
        #expect(appMemory.hasRefreshedSoundAuthorsValue)
    }

    @Test
    func refresh_whenSavingFails_shouldNotBeMarkedAsDone() async {
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": ["A", "B"]]))
        localDatabase.errorToThrowOnUpdateAuthorIds = CustomSQLiteError.queryError(message: "disk I/O error")

        await service.update()

        #expect(service.lastUpdateStatus == .done)
        #expect(!appMemory.hasRefreshedSoundAuthorsValue)
    }

    @Test
    func refresh_afterTheClockWentBack_shouldNotWaitForTheFutureDate() async {
        appMemory.lastSoundAuthorsRefreshAttemptValue = .now + 365 * 24 * 60 * 60
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": ["A"]]))

        await service.update()

        #expect(appMemory.hasRefreshedSoundAuthorsValue)
    }

    // MARK: - Server Without the Field

    @Test
    func refresh_whenTheServerDoesNotSendTheField_shouldChangeNothingAndTryAgainLater() async {
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": nil, "TWO": nil]))

        let didUpdate = await service.update()
        await service.update()

        #expect(!didUpdate)
        #expect(service.lastUpdateStatus == .done)
        #expect(localDatabase.authorIdsBySoundId.isEmpty)
        #expect(!appMemory.hasRefreshedSoundAuthorsValue)
        #expect(apiClient.contentSnapshotCalls == 1)
    }

    @Test
    func refresh_whenTheServerHasNoSnapshot_shouldNotFailTheSync() async {
        await service.update()

        #expect(service.lastUpdateStatus == .done)
        #expect(!appMemory.hasRefreshedSoundAuthorsValue)
    }

    // MARK: - First Sync

    @Test
    func firstSync_fromASnapshotWithTheField_shouldNotNeedTheRefresh() async {
        appMemory.contentSyncCursorValue = nil
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": ["A", "B"], "NEW": ["A", "B"]]))

        await service.update()
        await service.update()

        #expect(appMemory.hasRefreshedSoundAuthorsValue)
        #expect(apiClient.contentSnapshotCalls == 1)
        #expect(localDatabase.updatedSounds.map(\.authorIds) == [["A", "B"]])
        #expect(localDatabase.insertedSoundIds == ["NEW"])
    }

    @Test
    func firstSync_fromASnapshotWithoutTheField_shouldRefreshLater() async {
        appMemory.contentSyncCursorValue = nil
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": nil]))

        await service.update()
        #expect(!appMemory.hasRefreshedSoundAuthorsValue)
        #expect(apiClient.contentSnapshotCalls == 1)

        appMemory.lastSoundAuthorsRefreshAttemptValue = .distantPast
        apiClient.contentSnapshotResult = .success(snapshot(["ONE": ["A", "B"]]))
        await service.update()
        #expect(appMemory.hasRefreshedSoundAuthorsValue)
        #expect(localDatabase.authorIdsBySoundId == ["ONE": ["A", "B"]])
    }

    @Test
    func firstSync_thatDidNotFinish_shouldNotCountAsRefreshed() async {
        appMemory.contentSyncCursorValue = nil
        apiClient.contentSnapshotResult = .success(snapshot(["NEW": ["A", "B"]]))
        fileManager.failingDownloadIds = ["NEW"]

        await service.update()

        #expect(!appMemory.hasRefreshedSoundAuthorsValue)
        #expect(apiClient.contentSnapshotCalls == 1)
    }

    // MARK: - Memory

    @Test
    func appMemory_shouldKeepTheFlagAndTheDate() throws {
        let suite = "SoundAuthorsTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let sut = AppPersistentMemory(userDefaults: defaults)
        #expect(!sut.hasRefreshedSoundAuthors())
        #expect(sut.lastSoundAuthorsRefreshAttempt() == nil)

        let date = Date(timeIntervalSince1970: 1_800_000_000)
        sut.hasRefreshedSoundAuthors(true)
        sut.lastSoundAuthorsRefreshAttempt(date)

        #expect(sut.hasRefreshedSoundAuthors())
        #expect(sut.lastSoundAuthorsRefreshAttempt() == date)
    }
}

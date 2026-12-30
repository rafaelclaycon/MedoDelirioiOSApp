@testable import MedoDelirio
import Testing
import Foundation

struct PodiumTests {

    let apiClientStub: FakeAPIClient
    let databaseStub: FakeLocalDatabase
    let sut: Podium

    init() {
        let apiClient = FakeAPIClient()
        apiClient.serverPath = "https://example.com/api/"
        let database = FakeLocalDatabase()
        apiClientStub = apiClient
        databaseStub = database
        sut = Podium(database: database, apiClient: apiClient)
    }

    @Test func `No pending stats returns nothing to send`() async {
        let result = await sut.sendShareCountStatsToServer()

        #expect(result == .noStatsToSend)
        #expect(databaseStub.markedShareLogIds.isEmpty)
        #expect(apiClientStub.shareCountStatsPosted.isEmpty)
    }

    @Test func `All posts succeeding marks every successful log as sent`() async {
        databaseStub.pendingShareStats = [
            PendingShareCountStat(
                localLogId: "log-1",
                payload: ServerShareCountStat(installId: "i", contentId: "a", contentType: ContentType.sound.rawValue, shareCount: 1, dateTime: "2026-01-01T00:00:00.000Z")
            ),
            PendingShareCountStat(
                localLogId: "log-2",
                payload: ServerShareCountStat(installId: "i", contentId: "b", contentType: ContentType.song.rawValue, shareCount: 1, dateTime: "2026-01-01T00:00:01.000Z")
            )
        ]
        databaseStub.bundleIdLogs = [ServerShareBundleIdLog(bundleId: "com.test.app", count: 2)]

        let result = await sut.sendShareCountStatsToServer()

        #expect(result == .successful)
        #expect(Set(databaseStub.markedShareLogIds) == Set(["log-1", "log-2"]))
        #expect(apiClientStub.shareCountStatsPosted.count == 2)
        #expect(apiClientStub.postedBundleIdLogs.count == 1)
    }

    @Test func `Some posts failing marks only the successful logs`() async {
        databaseStub.pendingShareStats = [
            PendingShareCountStat(
                localLogId: "log-1",
                payload: ServerShareCountStat(installId: "i", contentId: "a", contentType: ContentType.sound.rawValue, shareCount: 1, dateTime: "2026-01-01T00:00:00.000Z")
            ),
            PendingShareCountStat(
                localLogId: "log-2",
                payload: ServerShareCountStat(installId: "i", contentId: "b", contentType: ContentType.song.rawValue, shareCount: 1, dateTime: "2026-01-01T00:00:01.000Z")
            )
        ]
        apiClientStub.failShareCountPostAtIndexes = [1]

        let result = await sut.sendShareCountStatsToServer()

        guard case .failed = result else {
            Issue.record("Expected failed result for partial send failure.")
            return
        }
        #expect(databaseStub.markedShareLogIds == ["log-1"])
        #expect(apiClientStub.shareCountStatsPosted.count == 1)
        #expect(apiClientStub.postedBundleIdLogs.isEmpty)
    }

    @Test func `A failed bundle post still keeps the marked share logs`() async {
        databaseStub.pendingShareStats = [
            PendingShareCountStat(
                localLogId: "log-1",
                payload: ServerShareCountStat(installId: "i", contentId: "a", contentType: ContentType.sound.rawValue, shareCount: 1, dateTime: "2026-01-01T00:00:00.000Z")
            )
        ]
        databaseStub.bundleIdLogs = [ServerShareBundleIdLog(bundleId: "com.test.app", count: 1)]
        apiClientStub.shouldFailBundleIdPost = true

        let result = await sut.sendShareCountStatsToServer()

        guard case .failed = result else {
            Issue.record("Expected failed result for bundle-id send failure.")
            return
        }
        #expect(databaseStub.markedShareLogIds == ["log-1"])
        #expect(apiClientStub.shareCountStatsPosted.count == 1)
    }

    @Test func `An unavailable server keeps the shares pending`() async {
        databaseStub.pendingShareStats = ["log-1", "log-2", "log-3"].map {
            PendingShareCountStat(
                localLogId: $0,
                payload: ServerShareCountStat(installId: "i", contentId: "a", contentType: 0, shareCount: 1, dateTime: "2026-01-01T00:00:00.000Z")
            )
        }
        apiClientStub.shareCountPostError = URLError(.notConnectedToInternet)

        let result = await sut.sendShareCountStatsToServer()

        guard case .failed = result else {
            Issue.record("Expected failed result without a connection.")
            return
        }
        #expect(databaseStub.markedShareLogIds.isEmpty)
        #expect(apiClientStub.shareCountPostCalls == 1) // Should stop at the first connection error.
    }

    /// The server tells old and new versions apart by whether the ID is there.
    @Test func `ServerShareCountStat only includes the id when it has one`() throws {
        var stat = ServerShareCountStat(installId: "i", contentId: "a", contentType: 0, shareCount: 1, dateTime: "d")
        #expect(!String(decoding: try JSONEncoder().encode(stat), as: UTF8.self).contains("\"id\""))
        stat.id = "X"
        #expect(String(decoding: try JSONEncoder().encode(stat), as: UTF8.self).contains("\"id\":\"X\""))
    }

    @Test func `Content type share mapping maps song and sound`() {
        #expect(ContentType.shareType(for: .song) == .song)
        #expect(ContentType.shareType(for: .sound) == .sound)
    }

    @Test func `Content type video share mapping maps song and sound`() {
        #expect(ContentType.videoShareType(for: .song) == .videoFromSong)
        #expect(ContentType.videoShareType(for: .sound) == .videoFromSound)
    }
}

//
//  FakeAPIClient.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 20/06/22.
//

import Foundation

class FakeAPIClient: APIClientProtocol {

    var serverPath: String

    var serverShouldBeUnavailable = false
    var fetchUpdateEventsResult: ContentUpdateResult = .nothingToUpdate

    var updateEvents = [UpdateEvent]()
    var shareCountStatsPosted = [ServerShareCountStat]()
    var shareCountPostError: Error?
    var failShareCountPostAtIndexes = Set<Int>()
    var shareCountPostCalls = 0
    var postedUsageMetrics = [UsageMetric]()
    var postedBundleIdLogs = [ServerShareBundleIdLog]()
    var shouldFailBundleIdPost = false
    var postedPlayLogBatches = [ServerPlayLogBatch]()
    var postedPlayLogBatchURLs = [URL]()
    var failPlayLogBatchPostAtIndexes = Set<Int>()
    private var playLogBatchPostCalls = 0

    /// One entry per POST call, so tests can tell how many times each endpoint was hit.
    var postedUserFolderLogs: [[UserFolderLog]] = []
    var postedUserFolderContentLogs: [[UserFolderContentLog]] = []
    var postedUserFolderLogURLs: [URL] = []
    var postedUserFolderContentLogURLs: [URL] = []

    var sound: Sound?
    var song: Song?
    var author: Author?
    var musicGenre: MusicGenre?

    /// JSON that `get(from:)` decodes, by full URL.
    var getResponses: [String: Data] = [:]
    /// Errors that `get(from:)` throws, by full URL. Checked before `getResponses`.
    var getErrors: [String: Error] = [:]

    init() {
        serverPath = ""
    }

    func get<T>(from url: URL) async throws -> T where T : Decodable, T : Encodable {
        if let error = getErrors[url.absoluteString] {
            throw error
        }
        if let data = getResponses[url.absoluteString] {
            return try JSONDecoder().decode(T.self, from: data)
        }
        return T.self as! T
    }

    func serverIsAvailable() async -> Bool {
        return !serverShouldBeUnavailable
    }

    func post(shareCountStat: ServerShareCountStat) async throws {
        if let shareCountPostError {
            shareCountPostCalls += 1
            throw shareCountPostError
        }
        if failShareCountPostAtIndexes.contains(shareCountPostCalls) {
            shareCountPostCalls += 1
            throw APIClientError.unexpectedStatusCode
        }
        shareCountStatsPosted.append(shareCountStat)
        shareCountPostCalls += 1
    }

    func post(clientDeviceInfo: ClientDeviceInfo) async throws {
        //
    }

    /// The dates `fetchUpdateEvents(from:)` was called with, in order.
    var fetchUpdateEventsDates = [String]()

    /// What `contentSnapshot()` returns. Nil answers like a server without the route, so
    /// tests that don't set it sync from `all`, as before.
    var contentSnapshotResult: Result<ContentSnapshot, Error>?
    var contentSnapshotCalls = 0

    func contentSnapshot() async throws -> ContentSnapshot {
        contentSnapshotCalls += 1
        guard let contentSnapshotResult else {
            throw APIClientError.resourceNotFound
        }
        return try contentSnapshotResult.get()
    }

    func fetchUpdateEvents(from lastDate: String) async throws -> [MedoDelirio.UpdateEvent] {
        fetchUpdateEventsDates.append(lastDate)
        switch fetchUpdateEventsResult {
        default:
            return updateEvents
        }
    }

    func post<T>(to url: URL, body: T) async throws where T : Encodable {
        if let metric = body as? UsageMetric {
            postedUsageMetrics.append(metric)
        }
        if let log = body as? ServerShareBundleIdLog {
            if shouldFailBundleIdPost {
                throw APIClientError.unexpectedStatusCode
            }
            postedBundleIdLogs.append(log)
        }
        if let batch = body as? ServerPlayLogBatch {
            defer { playLogBatchPostCalls += 1 }
            if failPlayLogBatchPostAtIndexes.contains(playLogBatchPostCalls) {
                throw APIClientError.unexpectedStatusCode
            }
            postedPlayLogBatches.append(batch)
            postedPlayLogBatchURLs.append(url)
        }
        // Gate on the endpoint, not just the element type: an empty array casts
        // successfully to any array type, so a type check alone would misattribute
        // an empty folder-logs POST as a content-logs POST.
        if url.absoluteString.hasSuffix("v1/user-folder-logs"), let logs = body as? [UserFolderLog] {
            postedUserFolderLogs.append(logs)
            postedUserFolderLogURLs.append(url)
        }
        if url.absoluteString.hasSuffix("v1/user-folder-content-logs"), let logs = body as? [UserFolderContentLog] {
            postedUserFolderContentLogs.append(logs)
            postedUserFolderContentLogURLs.append(url)
        }
    }

    func getString(from url: URL) async throws -> String? {
        nil
    }

    func displayAskForMoneyView(appVersion: String) async -> Bool {
        false
    }

    func getDonorNames() async -> [Donor]? {
        nil
    }

    func getReactionsStats() async throws -> [TopChartReaction] {
        []
    }

    func getShareCountStats(
        for contentType: TrendsContentType,
        in timeInterval: TrendsTimeInterval
    ) async throws -> [TopChartItem] {
        []
    }

    func getPlayCountStats(
        for contentType: TrendsContentType,
        in timeInterval: TrendsTimeInterval
    ) async throws -> [TopPlayedItem] {
        []
    }

    func getEpisodePlayStats(
        in timeInterval: TrendsTimeInterval
    ) async throws -> [TopEpisodeItem] {
        []
    }

    func top3Reactions() async throws -> [Reaction] {
        []
    }

    func moneyInfo() async throws -> [MoneyInfo] {
        []
    }

    func sound(_ id: String) async throws -> Sound {
        guard let sound else { throw APIClientError.resourceNotFound }
        return sound
    }

    func song(_ id: String) async throws -> Song {
        guard let song else { throw APIClientError.resourceNotFound }
        return song
    }

    func author(_ id: String) async throws -> Author {
        author!
    }

    func musicGenre(_ id: String) async throws -> MusicGenre {
        musicGenre!
    }
}

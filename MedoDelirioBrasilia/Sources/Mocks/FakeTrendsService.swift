//
//  FakeTrendsService.swift
//  MedoDelirioBrasilia
//
//  Created by Claude on 30/12/26.
//

import Foundation

@MainActor
final class FakeTrendsService: TrendsServiceProtocol {

    // Seeded results
    var shareCountResults: [TopChartItem] = []
    var playCountResults: [TopChartItem] = []
    var episodeResults: [TopChartItem] = []
    var reactionResults: [TopChartReaction] = []
    var top3ContentResult: [AnyEquatableMedoContent] = []
    var top3ReactionsResult: [Reaction] = []
    var top10Result: [TopChartItem]?

    // Error hooks
    var shareCountError: Error?
    var playCountError: Error?
    var episodeError: Error?
    var reactionsError: Error?

    /// Runs when a share ranking is asked for, before answering.
    var onShareCountStats: () async -> Void = {}

    // Captured calls
    var shareCountCalls: [(contentType: TrendsContentType, timeInterval: TrendsTimeInterval)] = []
    var playCountCalls: [(contentType: TrendsContentType, timeInterval: TrendsTimeInterval)] = []
    var episodeCalls: [TrendsTimeInterval] = []
    var reactionsCallCount = 0
    var sendUserTrendsCallCount = 0

    // MARK: - Receiving

    func shareCountStats(
        for contentType: TrendsContentType,
        in timeInterval: TrendsTimeInterval
    ) async throws -> [TopChartItem] {
        shareCountCalls.append((contentType, timeInterval))
        // Settled before the hook, which may ask for another ranking.
        let results = shareCountResults
        await onShareCountStats()
        if let shareCountError { throw shareCountError }
        return results
    }

    func playCountStats(
        for contentType: TrendsContentType,
        in timeInterval: TrendsTimeInterval
    ) async throws -> [TopChartItem] {
        playCountCalls.append((contentType, timeInterval))
        if let playCountError { throw playCountError }
        return playCountResults
    }

    func episodePlayStats(in timeInterval: TrendsTimeInterval) async throws -> [TopChartItem] {
        episodeCalls.append(timeInterval)
        if let episodeError { throw episodeError }
        return episodeResults
    }

    func top3Content() async throws -> [AnyEquatableMedoContent] {
        top3ContentResult
    }

    func top3Reactions() async throws -> [Reaction] {
        top3ReactionsResult
    }

    func reactionsStats() async throws -> [TopChartReaction] {
        reactionsCallCount += 1
        if let reactionsError { throw reactionsError }
        return reactionResults
    }

    func top10SoundsSharedByTheUser() -> [TopChartItem]? {
        top10Result
    }

    // MARK: - Sending

    func sendUserPersonalTrendsToServerIfEnabled() async {
        sendUserTrendsCallCount += 1
    }
}

//
//  MostSharedByAudienceViewModelTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

@MainActor
struct MostSharedByAudienceViewModelTests {

    // MARK: - Helpers

    @MainActor
    private final class EmptyTrendsService: TrendsServiceProtocol {

        func shareCountStats(for contentType: TrendsContentType, in timeInterval: TrendsTimeInterval) async throws -> [TopChartItem] { [] }
        func playCountStats(for contentType: TrendsContentType, in timeInterval: TrendsTimeInterval) async throws -> [TopChartItem] { [] }
        func episodePlayStats(in timeInterval: TrendsTimeInterval) async throws -> [TopChartItem] { [] }
        func top3Content() async throws -> [AnyEquatableMedoContent] { [] }
        func top3Reactions() async throws -> [Reaction] { [] }
        func reactionsStats() async throws -> [TopChartReaction] { [] }
        func top10SoundsSharedByTheUser() -> [TopChartItem]? { nil }
        func sendUserPersonalTrendsToServerIfEnabled() async {}
    }

    private func makeSUT() -> MostSharedByAudienceView.ViewModel {
        MostSharedByAudienceView.ViewModel(
            trendsService: EmptyTrendsService(),
            apiClient: FakeAPIClient(),
            sendPendingShares: {}
        )
    }

    // MARK: - Pull to refresh

    @Test
    func onPullToRefresh_whenPulledAgainRightAway_shouldAskToWaitLessThanAMinute() async {
        let sut = makeSUT()
        var messages: [String] = []
        sut.displayToast = { messages.append($0) }

        await sut.onPullToRefreshLists()
        await sut.onPullToRefreshLists()

        #expect(messages.count == 1)
        #expect(messages.first?.contains("minuto") == false)
        #expect(messages.first?.contains("segundo") == true)
    }
}

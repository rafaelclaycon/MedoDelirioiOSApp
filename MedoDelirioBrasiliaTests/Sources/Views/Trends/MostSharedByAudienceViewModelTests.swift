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

    private func makeSUT(
        content: [AnyEquatableMedoContent] = [],
        userSettings: FakeUserSettings = FakeUserSettings()
    ) -> MostSharedByAudienceView.ViewModel {
        let contentRepository = FakeContentRepository()
        contentRepository.content = content
        return MostSharedByAudienceView.ViewModel(
            trendsService: EmptyTrendsService(),
            contentRepository: contentRepository,
            userSettings: userSettings,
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

    // MARK: - Going to content

    private let sensitive = AnyEquatableMedoContent(Sound(id: "sensitive", title: "A", isOffensive: true))
    private let regular = AnyEquatableMedoContent(Sound(id: "regular", title: "B", isOffensive: false))

    @Test
    func onContentSelected_whenSensitiveContentIsHidden_shouldAskInsteadOfNavigating() {
        let sut = makeSUT(content: [sensitive, regular])
        var opened: [String] = []

        sut.onContentSelected("sensitive") { opened.append($0) }

        #expect(opened.isEmpty)
        #expect(sut.showHiddenContentAlert)
        #expect(sut.hiddenContent?.id == "sensitive")
    }

    @Test
    func onContentSelected_whenSensitiveContentIsShown_shouldNavigate() {
        let userSettings = FakeUserSettings()
        userSettings.showExplicitContent = true
        let sut = makeSUT(content: [sensitive], userSettings: userSettings)
        var opened: [String] = []

        sut.onContentSelected("sensitive") { opened.append($0) }

        #expect(opened == ["sensitive"])
        #expect(!sut.showHiddenContentAlert)
    }

    @Test(arguments: ["regular", "unknown"])
    func onContentSelected_whenNotSensitive_shouldNavigate(contentId: String) {
        let sut = makeSUT(content: [sensitive, regular])
        var opened: [String] = []

        sut.onContentSelected(contentId) { opened.append($0) }

        #expect(opened == [contentId])
        #expect(!sut.showHiddenContentAlert)
    }

    @Test
    func onShowSensitiveContentConfirmed_shouldTurnTheSettingOnBeforeNavigating() {
        let userSettings = FakeUserSettings()
        let sut = makeSUT(content: [sensitive], userSettings: userSettings)
        var opened: [String] = []
        var wasOnWhenNavigating = false

        sut.onShowSensitiveContentConfirmed(sensitive) {
            opened.append($0)
            wasOnWhenNavigating = userSettings.showExplicitContent
        }

        #expect(opened == ["sensitive"])
        #expect(wasOnWhenNavigating)
    }
}

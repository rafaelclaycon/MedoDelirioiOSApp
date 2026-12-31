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

    private enum TestError: Error { case boom }

    private func makeSUT(
        trendsService: FakeTrendsService = FakeTrendsService(),
        apiClient: FakeAPIClient = FakeAPIClient(),
        content: [AnyEquatableMedoContent] = [],
        userSettings: FakeUserSettings = FakeUserSettings(),
        sendPendingShares: @escaping () async -> Void = {}
    ) -> MostSharedByAudienceView.ViewModel {
        let contentRepository = FakeContentRepository()
        contentRepository.content = content
        return MostSharedByAudienceView.ViewModel(
            trendsService: trendsService,
            contentRepository: contentRepository,
            userSettings: userSettings,
            apiClient: apiClient,
            sendPendingShares: sendPendingShares
        )
    }

    private func item(_ id: String, _ name: String = "Som") -> TopChartItem {
        TopChartItem(
            id: id,
            rankNumber: "1",
            contentId: id,
            contentName: name,
            contentAuthorId: "a1",
            contentAuthorName: "Autor",
            shareCount: 10
        )
    }

    private func reaction(_ id: String) -> TopChartReaction {
        TopChartReaction(id: id, position: "1", reaction: .greetingsMock, description: "d")
    }

    // MARK: - Loading everything

    @Test
    func onPullToRefresh_whenServerAvailable_loadsAllFourLists() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("s1")]
        service.episodeResults = [item("e1")]
        service.reactionResults = [reaction("r1")]
        let sut = makeSUT(trendsService: service)

        await sut.onPullToRefreshLists()

        #expect(sut.soundsState == .loaded([item("s1")]))
        #expect(sut.songsState == .loaded([item("s1")]))
        #expect(sut.episodesState == .loaded([item("e1")]))
        #expect(sut.reactionsState == .loaded([reaction("r1")]))
    }

    @Test
    func onPullToRefresh_callsSendPendingSharesOnce() async {
        var sharesSent = 0
        let sut = makeSUT(sendPendingShares: { sharesSent += 1 })

        await sut.onPullToRefreshLists()

        #expect(sharesSent == 1)
    }

    @Test
    func loadAll_whenServerUnavailable_setsErrorStatesAndShowsAlert() async {
        let service = FakeTrendsService()
        let apiClient = FakeAPIClient()
        apiClient.serverShouldBeUnavailable = true
        var sharesSent = 0
        let sut = makeSUT(trendsService: service, apiClient: apiClient, sendPendingShares: { sharesSent += 1 })

        await sut.onPullToRefreshLists()

        #expect(sut.soundsState == .error(""))
        #expect(sut.songsState == .error(""))
        #expect(sut.episodesState == .error(""))
        #expect(sut.showAlert)
        #expect(sut.alertTitle == "Servidor Indisponível")
        // The rankings are never requested and pending shares are never flushed.
        #expect(service.shareCountCalls.isEmpty)
        #expect(sharesSent == 0)
    }

    // MARK: - View appeared

    @Test
    func onViewAppeared_whenStillLoading_loadsAllAndDonatesActivity() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("s1")]
        let sut = makeSUT(trendsService: service)

        await sut.onViewAppeared()

        #expect(sut.soundsState == .loaded([item("s1")]))
        #expect(sut.currentActivity != nil)
    }

    @Test
    func onViewAppeared_whenAlreadyLoadedAndFresh_doesNotReload() async {
        let service = FakeTrendsService()
        let sut = makeSUT(trendsService: service)
        sut.soundsState = .loaded([])
        sut.soundsLastCheckDate = .now

        await sut.onViewAppeared()

        #expect(service.shareCountCalls.isEmpty)
    }

    @Test
    func onViewAppeared_whenLoadedButStale_reloads() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("fresh")]
        let sut = makeSUT(trendsService: service)
        sut.soundsState = .loaded([])
        sut.soundsLastCheckDate = Date(timeIntervalSince1970: 0)

        await sut.onViewAppeared()

        #expect(sut.soundsState == .loaded([item("fresh")]))
    }

    // MARK: - Scene phase

    @Test
    func onScenePhaseChanged_whenInactive_doesNotReload() async {
        let service = FakeTrendsService()
        let sut = makeSUT(trendsService: service)

        await sut.onScenePhaseChanged(isNewPhaseActive: false)

        #expect(service.shareCountCalls.isEmpty)
    }

    @Test
    func onScenePhaseChanged_whenActiveAndStale_reloads() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("s1")]
        let sut = makeSUT(trendsService: service)
        sut.soundsLastCheckDate = Date(timeIntervalSince1970: 0)

        await sut.onScenePhaseChanged(isNewPhaseActive: true)

        #expect(sut.soundsState == .loaded([item("s1")]))
    }

    @Test
    func onScenePhaseChanged_whenActiveButFresh_doesNotReload() async {
        let service = FakeTrendsService()
        let sut = makeSUT(trendsService: service)
        sut.soundsLastCheckDate = .now

        await sut.onScenePhaseChanged(isNewPhaseActive: true)

        #expect(service.shareCountCalls.isEmpty)
    }

    // MARK: - Sounds list

    @Test
    func onSoundsRetry_whenSuccessful_loadsAndMarksCheckedJustNow() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("s1")]
        let sut = makeSUT(trendsService: service)

        await sut.onSoundsRetrySelected()

        #expect(sut.soundsState == .loaded([item("s1")]))
        #expect(sut.soundsLastCheckString.contains("agora mesmo"))
    }

    @Test
    func onSoundsRetry_whenItFails_setsErrorState() async {
        let service = FakeTrendsService()
        service.shareCountError = TestError.boom
        let sut = makeSUT(trendsService: service)

        await sut.onSoundsRetrySelected()

        guard case .error = sut.soundsState else {
            Issue.record("Expected an error state, got \(sut.soundsState)")
            return
        }
    }

    @Test
    func onSoundsRetry_whenMetricIsPlays_usesPlayCountStats() async {
        let service = FakeTrendsService()
        service.playCountResults = [item("p1")]
        let sut = makeSUT(trendsService: service)
        sut.soundsMetric = .plays

        await sut.onSoundsRetrySelected()

        #expect(sut.soundsState == .loaded([item("p1")]))
        #expect(!service.playCountCalls.isEmpty)
        #expect(service.shareCountCalls.isEmpty)
    }

    // MARK: - Songs list

    @Test
    func onSongsRetry_whenSuccessful_loads() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("song1")]
        let sut = makeSUT(trendsService: service)

        await sut.onSongsRetrySelected()

        #expect(sut.songsState == .loaded([item("song1")]))
    }

    @Test
    func onSongsRetry_whenItFails_setsErrorState() async {
        let service = FakeTrendsService()
        service.shareCountError = TestError.boom
        let sut = makeSUT(trendsService: service)

        await sut.onSongsRetrySelected()

        guard case .error = sut.songsState else {
            Issue.record("Expected an error state, got \(sut.songsState)")
            return
        }
    }

    // MARK: - Episodes list

    @Test
    func onEpisodesRetry_whenSuccessful_loads() async {
        let service = FakeTrendsService()
        service.episodeResults = [item("e1")]
        let sut = makeSUT(trendsService: service)

        await sut.onEpisodesRetrySelected()

        #expect(sut.episodesState == .loaded([item("e1")]))
        #expect(service.episodeCalls.count == 1)
    }

    @Test
    func onEpisodesRetry_whenItFails_setsErrorState() async {
        let service = FakeTrendsService()
        service.episodeError = TestError.boom
        let sut = makeSUT(trendsService: service)

        await sut.onEpisodesRetrySelected()

        guard case .error = sut.episodesState else {
            Issue.record("Expected an error state, got \(sut.episodesState)")
            return
        }
    }

    // MARK: - Reactions grid

    @Test
    func onReloadPopularReactions_whenSuccessful_loads() async {
        let service = FakeTrendsService()
        service.reactionResults = [reaction("r1"), reaction("r2")]
        let sut = makeSUT(trendsService: service)

        await sut.onReloadPopularReactionsSelected()

        #expect(sut.reactionsState == .loaded([reaction("r1"), reaction("r2")]))
    }

    @Test
    func onReloadPopularReactions_whenItFails_setsErrorState() async {
        let service = FakeTrendsService()
        service.reactionsError = TestError.boom
        let sut = makeSUT(trendsService: service)

        await sut.onReloadPopularReactionsSelected()

        guard case .error = sut.reactionsState else {
            Issue.record("Expected an error state, got \(sut.reactionsState)")
            return
        }
    }

    // MARK: - Metric changes

    @Test
    func onSoundsMetricChanged_whenMetricAvailableForInterval_reloadsList() async {
        let service = FakeTrendsService()
        let sut = makeSUT(trendsService: service)
        sut.soundsMetric = .shares // always available
        let intervalBefore = sut.soundsTimeInterval

        await sut.onSoundsMetricChanged()

        #expect(!service.shareCountCalls.isEmpty)
        #expect(sut.soundsTimeInterval == intervalBefore)
    }

    @Test
    func onSoundsMetricChanged_whenMetricUnavailableForInterval_switchesToFallbackWithoutLoading() async {
        let service = FakeTrendsService()
        let sut = makeSUT(trendsService: service)
        sut.soundsMetric = .plays
        sut.soundsTimeInterval = .last24Hours // plays never ranks the last 24 hours

        await sut.onSoundsMetricChanged()

        #expect(sut.soundsTimeInterval == TrendsMetric.plays.fallbackInterval())
        #expect(service.shareCountCalls.isEmpty)
        #expect(service.playCountCalls.isEmpty)
    }

    @Test
    func onSongsMetricChanged_whenMetricAvailableForInterval_reloadsList() async {
        let service = FakeTrendsService()
        let sut = makeSUT(trendsService: service)
        sut.songsMetric = .shares

        await sut.onSongsMetricChanged()

        #expect(!service.shareCountCalls.isEmpty)
    }

    @Test
    func onSongsMetricChanged_whenMetricUnavailableForInterval_switchesToFallbackWithoutLoading() async {
        let service = FakeTrendsService()
        let sut = makeSUT(trendsService: service)
        sut.songsMetric = .plays
        sut.songsTimeInterval = .last24Hours

        await sut.onSongsMetricChanged()

        #expect(sut.songsTimeInterval == TrendsMetric.plays.fallbackInterval())
        #expect(service.shareCountCalls.isEmpty)
        #expect(service.playCountCalls.isEmpty)
    }

    // MARK: - Time interval changes

    @Test
    func onSoundsSelectedTimeIntervalChanged_loadsSoundsList() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("s1")]
        let sut = makeSUT(trendsService: service)

        await sut.onSoundsSelectedTimeIntervalChanged(newTimeInterval: .lastWeek)

        #expect(sut.soundsState == .loaded([item("s1")]))
    }

    @Test
    func onSongsSelectedTimeIntervalChanged_loadsSongsList() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("song1")]
        let sut = makeSUT(trendsService: service)

        await sut.onSongsSelectedTimeIntervalChanged(newTimeInterval: .lastMonth)

        #expect(sut.songsState == .loaded([item("song1")]))
    }

    @Test
    func onEpisodesSelectedTimeIntervalChanged_loadsEpisodesList() async {
        let service = FakeTrendsService()
        service.episodeResults = [item("e1")]
        let sut = makeSUT(trendsService: service)

        await sut.onEpisodesSelectedTimeIntervalChanged()

        #expect(sut.episodesState == .loaded([item("e1")]))
    }

    // MARK: - Reloading over a ranking already on screen

    @Test
    func onSoundsSelectedTimeIntervalChanged_whenAlreadyLoaded_keepsTheOldRankingMeanwhile() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("new")]
        let sut = makeSUT(trendsService: service)
        sut.soundsState = .loaded([item("old")])

        var stateMeanwhile: LoadingState<[TopChartItem]>?
        var wasReloading = false
        service.onShareCountStats = {
            stateMeanwhile = sut.soundsState
            wasReloading = sut.isReloadingSounds
        }
        await sut.onSoundsSelectedTimeIntervalChanged(newTimeInterval: .lastWeek)

        #expect(stateMeanwhile == .loaded([item("old")]))
        #expect(wasReloading)
        #expect(sut.soundsState == .loaded([item("new")]))
        #expect(!sut.isReloadingSounds)
    }

    @Test
    func onSoundsSelectedTimeIntervalChanged_whenItFails_stopsReloading() async {
        let service = FakeTrendsService()
        service.shareCountError = TestError.boom
        let sut = makeSUT(trendsService: service)
        sut.soundsState = .loaded([item("old")])

        await sut.onSoundsSelectedTimeIntervalChanged(newTimeInterval: .lastWeek)

        guard case .error = sut.soundsState else {
            Issue.record("Expected an error state, got \(sut.soundsState)")
            return
        }
        #expect(!sut.isReloadingSounds)
    }

    /// Someone picks another period while the first is still loading: the slow answer is for a
    /// period no longer selected, and must not replace the right one.
    @Test
    func onSoundsSelectedTimeIntervalChanged_whenAnotherPeriodIsPickedMeanwhile_ignoresTheLateAnswer() async {
        let service = FakeTrendsService()
        service.shareCountResults = [item("late")]
        let sut = makeSUT(trendsService: service)
        sut.soundsState = .loaded([item("old")])
        sut.soundsTimeInterval = .lastWeek

        service.onShareCountStats = {
            service.onShareCountStats = {}
            service.shareCountResults = [item("wanted")]
            sut.soundsTimeInterval = .lastMonth
            await sut.onSoundsSelectedTimeIntervalChanged(newTimeInterval: .lastMonth)
        }
        await sut.onSoundsSelectedTimeIntervalChanged(newTimeInterval: .lastWeek)

        #expect(service.shareCountCalls.map(\.timeInterval) == [.lastWeek, .lastMonth])
        #expect(sut.soundsState == .loaded([item("wanted")]))
        #expect(!sut.isReloadingSounds)
    }

    // MARK: - Last check strings

    @Test
    func onLastCheckStringUpdatingTimerFired_whenNeverChecked_marksAllUnavailable() {
        let sut = makeSUT()

        sut.onLastCheckStringUpdatingTimerFired()

        #expect(sut.soundsLastCheckString.hasSuffix("indisponível"))
        #expect(sut.songsLastCheckString.hasSuffix("indisponível"))
        #expect(sut.episodesLastCheckString.hasSuffix("indisponível"))
        #expect(sut.reactionsLastCheckString.hasSuffix("indisponível"))
    }

    // MARK: - Pull to refresh throttle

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

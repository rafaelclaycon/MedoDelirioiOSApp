//
//  ReactionsViewModelTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 17/11/24.
//

import Testing
@testable import MedoDelirio

@MainActor
struct ReactionsViewModelTests {

    // MARK: - Helpers

    private struct TestError: Error {}

    private func makeSUT(
        repository: FakeReactionRepository = FakeReactionRepository(),
        analytics: FakeAnalyticsService = FakeAnalyticsService()
    ) -> ReactionsView.ViewModel {
        ReactionsView.ViewModel(reactionRepository: repository, analyticsService: analytics)
    }

    private func reaction(_ id: String) -> Reaction {
        Reaction(id: id, title: "Reaction \(id)", image: "")
    }

    // MARK: - loadReactions

    @Test func onViewLoaded_withNoPinned_loadsAnEmptyPinnedGroup() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a")]
        let sut = makeSUT(repository: repo)

        await sut.onViewLoaded()

        guard case .loaded(let group) = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(group.pinned.isEmpty)
        #expect(group.regular.map(\.id) == ["a"])
    }

    @Test func loadReactions_splitsPinnedOutOfRegular() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a"), reaction("b"), reaction("c")]
        repo.pinnedToReturn = [reaction("b")]
        let sut = makeSUT(repository: repo)

        await sut.onViewLoaded()

        guard case .loaded(let group) = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(group.pinned.map(\.id) == ["b"])
        #expect(group.regular.map(\.id) == ["a", "c"])
    }

    @Test func loadReactions_onFailure_setsErrorAndReportsIt() async {
        let repo = FakeReactionRepository()
        repo.allReactionsError = TestError()
        let analytics = FakeAnalyticsService()
        let sut = makeSUT(repository: repo, analytics: analytics)

        await sut.onViewLoaded()

        guard case .error = sut.state else {
            Issue.record("Expected an error state")
            return
        }
        #expect(analytics.sentEvents.contains { $0.action.hasPrefix("hadIssueLoadingReactions") })
    }

    @Test func onTryAgainSelected_afterAFailure_canRecoverToLoaded() async {
        let repo = FakeReactionRepository()
        repo.allReactionsError = TestError()
        let sut = makeSUT(repository: repo)
        await sut.onViewLoaded()

        repo.allReactionsError = nil
        repo.reactions = [reaction("a")]
        await sut.onTryAgainSelected()

        guard case .loaded(let group) = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(group.regular.map(\.id) == ["a"])
    }

    /// Going back to `.loading` during a pull made iOS cancel it, and the screen showed an error.
    @Test func onPullToRefresh_keepsReactionsOnScreenUntilTheNewOnesArrive() async {
        let repo = FakeReactionRepository()
        let sut = makeSUT(repository: repo)
        await sut.onViewLoaded()

        var wasLoadedMeanwhile = false
        repo.onAllReactions = {
            if case .loaded = sut.state { wasLoadedMeanwhile = true }
        }
        repo.reactions = [reaction("new")]
        await sut.onPullToRefresh()

        #expect(wasLoadedMeanwhile)
        guard case .loaded(let group) = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(group.regular.map(\.id) == ["new"])
    }

    // MARK: - Pinning

    @Test func onPinReactionSelected_onSuccess_movesItToPinnedAndReports() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a")]
        let analytics = FakeAnalyticsService()
        let sut = makeSUT(repository: repo, analytics: analytics)
        await sut.onViewLoaded()

        await sut.onPinReactionSelected(reaction: reaction("a"))

        #expect(repo.didCallSavePin)
        guard case .loaded(let group) = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(group.pinned.map(\.id) == ["a"])
        #expect(group.pinned.first?.type == .pinnedExisting)
        #expect(group.regular.isEmpty)
        #expect(analytics.sentEvents.contains { $0.action.hasPrefix("pinnedReaction") })
    }

    @Test func onPinReactionSelected_onFailure_showsTheAlert() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a")]
        repo.savePinError = TestError()
        let sut = makeSUT(repository: repo)
        await sut.onViewLoaded()

        await sut.onPinReactionSelected(reaction: reaction("a"))

        #expect(sut.showIssueSavingPinAlert)
    }

    @Test func onUnpinReactionSelected_onSuccess_removesAndReports() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a")]
        let analytics = FakeAnalyticsService()
        let sut = makeSUT(repository: repo, analytics: analytics)
        await sut.onViewLoaded()

        await sut.onUnpinReactionSelected(reaction: reaction("a"))

        #expect(repo.didCallRemovePin)
        #expect(repo.removedPinId == "a")
        #expect(analytics.sentEvents.contains { $0.action.hasPrefix("unpinnedReaction") })
        guard case .loaded = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
    }

    @Test func onUnpinReactionSelected_putsItBackInTheServersOrder() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a"), reaction("b"), reaction("c"), reaction("d")]
        repo.pinnedToReturn = [reaction("d"), reaction("b")]
        let sut = makeSUT(repository: repo)
        await sut.onViewLoaded()

        await sut.onUnpinReactionSelected(reaction: reaction("b"))

        guard case .loaded(let group) = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(group.pinned.map(\.id) == ["d"])
        #expect(group.regular.map(\.id) == ["a", "b", "c"])
    }

    /// It used to reload everything, which showed an error offline even though the unpin worked.
    @Test func onUnpinReactionSelected_whenOffline_keepsTheReactionsOnScreen() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a"), reaction("b")]
        repo.pinnedToReturn = [reaction("a")]
        let sut = makeSUT(repository: repo)
        await sut.onViewLoaded()

        repo.didCallAllReactions = false
        repo.allReactionsError = TestError()
        await sut.onUnpinReactionSelected(reaction: reaction("a"))

        #expect(repo.didCallAllReactions == false)
        guard case .loaded(let group) = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(group.pinned.isEmpty)
        #expect(group.regular.map(\.id) == ["a", "b"])
    }

    @Test func onUnpinReactionSelected_whenGoneFromTheServer_justLeavesThePins() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a")]
        repo.pinnedToReturn = [reaction("gone")]
        let sut = makeSUT(repository: repo)
        await sut.onViewLoaded()

        await sut.onUnpinReactionSelected(reaction: reaction("gone"))

        guard case .loaded(let group) = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(group.pinned.isEmpty)
        #expect(group.regular.map(\.id) == ["a"])
    }

    @Test func onUnpinReactionSelected_onFailure_showsTheAlert() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a")]
        repo.removePinError = TestError()
        let sut = makeSUT(repository: repo)
        await sut.onViewLoaded()

        await sut.onUnpinReactionSelected(reaction: reaction("a"))

        #expect(sut.showIssueRemovingPinAlert)
    }

    // MARK: - Opening from the Trends tab

    @Test func onUserTappedReactionInTrends_whenLoadedAndFound_opensIt() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a"), reaction("b")]
        let sut = makeSUT(repository: repo)
        await sut.onViewLoaded()

        var opened: Reaction?
        sut.onUserTappedReactionInTrendsTab("b") { opened = $0 }

        #expect(opened?.id == "b")
        #expect(sut.showIssueOpeningReaction == false)
    }

    @Test func onUserTappedReactionInTrends_whenLoadedButMissing_showsTheIssue() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a")]
        let sut = makeSUT(repository: repo)
        await sut.onViewLoaded()

        var opened: Reaction?
        sut.onUserTappedReactionInTrendsTab("missing") { opened = $0 }

        #expect(opened == nil)
        #expect(sut.showIssueOpeningReaction)
    }

    @Test func onUserTappedReactionInTrends_whenNotLoaded_stashesTheIdForLater() {
        let sut = makeSUT() // still .loading

        var opened: Reaction?
        sut.onUserTappedReactionInTrendsTab("later") { opened = $0 }

        #expect(opened == nil)
        #expect(sut.reactionIdToOpenAfterLoading == "later")
    }

    @Test func loadReactions_withAStashedId_opensThatReactionOnceLoaded() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a"), reaction("target")]
        let sut = makeSUT(repository: repo)
        sut.onUserTappedReactionInTrendsTab("target") { _ in } // stashes while loading

        await sut.onViewLoaded()

        #expect(sut.reactionToOpen?.id == "target")
        #expect(sut.reactionIdToOpenAfterLoading.isEmpty)
    }

    @Test func loadReactions_withAStashedIdThatIsMissing_showsTheIssue() async {
        let repo = FakeReactionRepository()
        repo.reactions = [reaction("a")]
        let sut = makeSUT(repository: repo)
        sut.onUserTappedReactionInTrendsTab("ghost") { _ in }

        await sut.onViewLoaded()

        #expect(sut.reactionToOpen == nil)
        #expect(sut.showIssueOpeningReaction)
        #expect(sut.reactionIdToOpenAfterLoading.isEmpty)
    }
}

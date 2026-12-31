//
//  ReactionsView+ViewModel.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 28/06/22.
//

import SwiftUI

extension ReactionsView {

    @MainActor
    @Observable
    class ViewModel {

        var state: LoadingState<ReactionGroup> = .loading
        var showHowReactionsWorkSheet: Bool = false
        var showAddStuffSheet: Bool = false

        var showIssueSavingPinAlert: Bool = false
        var showIssueRemovingPinAlert: Bool = false
        var showIssueOpeningReaction: Bool = false

        /// For navigating from Trends
        var reactionIdToOpenAfterLoading = ""
        var reactionToOpen: Reaction? = nil

        /// Every reaction in the server's order, so an unpinned one goes back to its place.
        private var serverReactions: [Reaction] = []

        private var currentActivity: NSUserActivity?

        private let reactionRepository: ReactionRepositoryProtocol
        private let analyticsService: AnalyticsServiceProtocol

        // MARK: - Initializer

        init(
            reactionRepository: ReactionRepositoryProtocol,
            analyticsService: AnalyticsServiceProtocol = AnalyticsService()
        ) {
            self.reactionRepository = reactionRepository
            self.analyticsService = analyticsService
        }
    }
}

// MARK: - User Actions

extension ReactionsView.ViewModel {

    public func onViewLoaded() async {
        await loadReactions()
        donateActivity()
    }

    public func onTryAgainSelected() async {
        await loadReactions()
    }

    /// The reactions stay on screen meanwhile. Going back to `.loading` rebuilds the screen,
    /// and iOS then cancels the refresh.
    public func onPullToRefresh() async {
        await loadReactions(showsLoading: false)
    }

    public func onPinReactionSelected(reaction: Reaction) async {
        do {
            try reactionRepository.savePin(reaction: reaction)
            addToPinned(reaction: reaction)

            await analyticsService.send(
                originatingScreen: "ReactionsView",
                action: "pinnedReaction(\(reaction.title))"
            )
        } catch {
            showIssueSavingPinAlert = true
        }
    }

    public func onUnpinReactionSelected(reaction: Reaction) async {
        do {
            try reactionRepository.removePin(reactionId: reaction.id)
            removeFromPinned(reactionId: reaction.id)

            await analyticsService.send(
                originatingScreen: "ReactionsView",
                action: "unpinnedReaction(\(reaction.title))"
            )
        } catch {
            showIssueRemovingPinAlert = true
        }
    }

    public func onUserTappedReactionInTrendsTab(
        _ reactionId: String,
        _ openAction: (Reaction) -> Void
    ) {
        guard case .loaded(let reactionGroup) = state else {
            reactionIdToOpenAfterLoading = reactionId
            return
        }
        guard let reaction = reactionGroup.regular.first(where: { $0.id == reactionId }) else {
            showIssueOpeningReaction = true
            return
        }
        openAction(reaction)
    }
}

// MARK: - Internal Functions

extension ReactionsView.ViewModel {

    private func loadReactions(showsLoading: Bool = true) async {
        if showsLoading {
            state = .loading
        }

        do {
            let serverReactions = try await reactionRepository.allReactions()
            let pinned = try await reactionRepository.pinnedReactions(serverReactions)

            self.serverReactions = serverReactions
            state = .loaded(.init(pinned: pinned, regular: regularReactions(excluding: pinned)))

            checkIfNeedsToOpenReaction()
        } catch {
            state = .error(error.localizedDescription)

            await analyticsService.send(
                originatingScreen: "ReactionsView",
                action: "hadIssueLoadingReactions(\(error.localizedDescription))"
            )
        }
    }

    private func addToPinned(reaction: Reaction) {
        if case .loaded(let group) = state {
            var updatedGroup = group
            var updatedReaction = reaction
            updatedReaction.type = .pinnedExisting
            updatedGroup.pinned.append(updatedReaction)
            updatedGroup.regular.removeAll(where: { $0.id == reaction.id })
            state = .loaded(updatedGroup)
        }
    }

    private func removeFromPinned(reactionId: String) {
        guard case .loaded(let group) = state else { return }
        let pinned = group.pinned.filter { $0.id != reactionId }
        state = .loaded(.init(pinned: pinned, regular: regularReactions(excluding: pinned)))
    }

    private func regularReactions(excluding pinned: [Reaction]) -> [Reaction] {
        let pinnedIds = Set(pinned.map(\.id))
        return serverReactions.filter { !pinnedIds.contains($0.id) }
    }

    private func donateActivity() {
        currentActivity = UserActivityWaiter.getDonatableActivity(
            withType: Shared.ActivityTypes.viewReactions,
            andTitle: "Ver Reações",
            persistentIdentifier: Shared.ActivityTypes.viewReactions
        )
        currentActivity?.becomeCurrent()
    }

    private func checkIfNeedsToOpenReaction() {
        if !reactionIdToOpenAfterLoading.isEmpty {
            if case .loaded(let group) = state {
                guard let reaction = group.regular.first(where: { $0.id == reactionIdToOpenAfterLoading }) else {
                    showIssueOpeningReaction = true
                    reactionIdToOpenAfterLoading = ""
                    return
                }
                reactionToOpen = reaction
            }
            reactionIdToOpenAfterLoading = ""
        }
    }
}

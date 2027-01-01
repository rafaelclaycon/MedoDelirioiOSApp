//
//  FirstFolderOfferView+ViewModel.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 31/12/26.
//

import SwiftUI

extension FirstFolderOfferView {

    @MainActor
    @Observable
    final class ViewModel {

        /// Nil while there's nothing to offer.
        private(set) var offer: FirstFolderOffer?
        /// The folder being put together, which presents the sheet.
        var draft: FirstFolderDraft?

        private var reactions: [ReactionSoundIds]?
        private var hasReportedView = false

        private let folderRepository: UserFolderRepositoryProtocol
        private let reactionRepository: ReactionRepositoryProtocol
        private let analyticsService: AnalyticsServiceProtocol
        private let appMemory: AppPersistentMemory
        private let isICloudBannerShowing: () -> Bool
        private let isForced: () -> Bool
        private let reactionsTimeLimit: Duration

        init(
            folderRepository: UserFolderRepositoryProtocol,
            reactionRepository: ReactionRepositoryProtocol = ReactionRepository(),
            analyticsService: AnalyticsServiceProtocol = AnalyticsService(),
            appMemory: AppPersistentMemory = .shared,
            isICloudBannerShowing: @escaping () -> Bool = { FavoritesICloudSyncBanner.shouldShow },
            isForced: @escaping () -> Bool = { FeatureFlag.isEnabled(.alwaysShowFirstFolderOffer) },
            reactionsTimeLimit: Duration = .seconds(3)
        ) {
            self.folderRepository = folderRepository
            self.reactionRepository = reactionRepository
            self.analyticsService = analyticsService
            self.appMemory = appMemory
            self.isICloudBannerShowing = isICloudBannerShowing
            self.isForced = isForced
            self.reactionsTimeLimit = reactionsTimeLimit
        }
    }
}

// MARK: - User Actions

extension FirstFolderOfferView.ViewModel {

    func onFavoritesShown(_ favoriteIds: [String]) async {
        guard await canOffer(favoriteCount: favoriteIds.count) else {
            offer = nil
            return
        }

        let reactions = await loadReactions()
        // Left Favoritas, or the favorites changed, while waiting for the server.
        guard !Task.isCancelled else { return }
        let newOffer = FirstFolderOffer(favoriteIds: favoriteIds, reactions: reactions)
        withAnimation {
            offer = newOffer
        }

        guard !hasReportedView else { return }
        hasReportedView = true
        await report("didView", kindName)
    }

    func onThemeAccepted() async {
        guard case .themed(let theme, let contentIds) = offer?.kind else { return }
        draft = FirstFolderDraft(folder: theme.suggestion.makeFolder(), contentIds: contentIds, startsSelected: true)
        await report("didAccept", kindName)
    }

    func onSuggestionPicked(_ suggestion: FolderSuggestion, favoriteIds: [String]) async {
        draft = FirstFolderDraft(folder: suggestion.makeFolder(), contentIds: favoriteIds, startsSelected: false)
        await report("didAccept", kindName)
    }

    func onDismissed() async {
        let kindName = kindName
        appMemory.setHasDismissedFirstFolderOffer(to: true)
        withAnimation {
            offer = nil
        }
        await report("didDismiss", kindName)
    }

    /// Also counts as an answer to the offer, so it doesn't come back if the folder is deleted.
    func onFolderCreated() async {
        let kindName = kindName
        appMemory.setHasDismissedFirstFolderOffer(to: true)
        offer = nil
        await report("didCreateFolder", kindName)
    }
}

// MARK: - Internal Functions

extension FirstFolderOfferView.ViewModel {

    private func canOffer(favoriteCount: Int) async -> Bool {
        if isForced() { return favoriteCount > 0 }

        guard
            favoriteCount >= FirstFolderOffer.minimumFavorites,
            !appMemory.hasDismissedFirstFolderOffer(),
            !isICloudBannerShowing(),
            let folders = try? await folderRepository.allFolders()
        else { return false }
        return folders.isEmpty
    }

    /// Empty when the server fails or takes too long, which leads to the simple offer.
    private func loadReactions() async -> [ReactionSoundIds] {
        if let reactions { return reactions }

        let request = Task { try? await reactionRepository.reactionSoundIds() }
        let timeLimit = Task {
            try? await Task.sleep(for: reactionsTimeLimit)
            request.cancel()
        }
        let result = await request.value
        timeLimit.cancel()

        reactions = result
        return result ?? []
    }

    /// Which kind of offer it is, but never the theme: it's the folder's name, and those
    /// don't go in events.
    private var kindName: String {
        switch offer?.kind {
        case .themed: "ThemedOffer"
        case .simple, nil: "SimpleOffer"
        }
    }

    private func report(_ action: String, _ kindName: String) async {
        await analyticsService.send(originatingScreen: "FirstFolderOffer", action: action + kindName)
    }
}

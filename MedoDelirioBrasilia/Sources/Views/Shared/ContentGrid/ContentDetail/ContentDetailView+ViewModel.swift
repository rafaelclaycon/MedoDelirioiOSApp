//
//  ContentDetailView+ViewModel.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 23/11/24.
//

import SwiftUI

extension ContentDetailView {

    @MainActor
    @Observable
    final class ViewModel {

        internal let content: AnyEquatableMedoContent
        private let openAuthorDetailsAction: (Author) -> Void
        internal let authorId: String?
        private let openReactionAction: (Reaction) -> Void
        private let reactionId: String?
        private let dismissAction: () -> Void
        private let apiClient: APIClientProtocol
        private let database: LocalDatabaseProtocol

        /// Whether the author's name opens the one author. Not on that author's own page.
        var canOpenAuthor: Bool {
            content.type == .sound && content.authors.count <= 1 && content.authorId != authorId
        }

        /// Who to offer when there are several authors, minus the one whose page this is on.
        /// Empty when there's only one.
        var authorsToChooseFrom: [ContentAuthor] {
            guard content.authors.count > 1 else { return [] }
            return content.authors.filter { $0.id != authorId }
        }

        var isPlaying: Bool = false
        var soundStatistics: ContentStatisticsState<ContentShareCountStats> = .loading
        var reactionsState: LoadingState<[Reaction]> = .loading

        var toast: Toast?

        // Alerts
        var alertTitle: String = ""
        var alertMessage: String = ""
        var showAlert: Bool = false

        // MARK: - Initializer

        init(
            content: AnyEquatableMedoContent,
            openAuthorDetailsAction: @escaping (Author) -> Void,
            authorId: String?,
            openReactionAction: @escaping (Reaction) -> Void,
            reactionId: String?,
            dismissAction: @escaping () -> Void,
            apiClient: APIClientProtocol = APIClient.shared,
            database: LocalDatabaseProtocol = LocalDatabase.shared
        ) {
            self.content = content
            self.openAuthorDetailsAction = openAuthorDetailsAction
            self.authorId = authorId
            self.openReactionAction = openReactionAction
            self.reactionId = reactionId
            self.dismissAction = dismissAction
            self.apiClient = apiClient
            self.database = database
        }
    }
}

// MARK: - User Actions

extension ContentDetailView.ViewModel {

    func onViewLoaded() async {
        await loadStatistics()
        await loadReactions()
    }

    func onPlaySoundSelected() {
        play(content)
    }

    func onAuthorSelected() {
        onAuthorSelected(withId: content.authorId)
    }

    func onAuthorSelected(withId id: String) {
        guard
            !id.isEmpty,
            let author = try? database.author(withId: id)
        else { return }
        openAuthorDetailsAction(author)
    }

    func onEditAuthorSelected() async {
        await Mailman.openDefaultEmailApp(
            subject: String(format: Shared.suggestOtherAuthorNameEmailSubject, content.title),
            body: String(format: Shared.suggestOtherAuthorNameEmailBody, content.subtitle, content.id)
        )
    }

    func onRetryLoadStatisticsSelected() async {
        await loadStatistics()
    }

    func onReactionSelected(reaction: Reaction) {
        if reaction.id == reactionId {
            dismissAction()
        } else {
            openReactionAction(reaction)
        }
    }

    func onSuggestAddToReactionSelected() async {
        await Mailman.openDefaultEmailApp(
            subject: String(format: "Sugestão Para Adicionar '%@' a Uma Reação", content.title),
            body: String(format: "As Reações expressam emoções, acontecimentos ou personalidades. Qual o nome da Reação nova ou existente na qual você acha que esse conteúdo se encaixa?")
        )
    }

    func onRetryLoadReactionsSelected() async {
        await loadReactions()
    }

    func onSoundIdSelected() {
        UIPasteboard.general.string = content.id
        toast = Toast(
            message: "ID do som copiado com sucesso!",
            type: .success
        )
    }
}

// MARK: - Internal Functions

extension ContentDetailView.ViewModel {

    private func play(_ content: AnyEquatableMedoContent) {
        do {
            let url = try content.fileURL()

            isPlaying = true

            AudioPlayer.shared = AudioPlayer(url: url, update: { state in
                if state?.activity == .stopped {
                    self.isPlaying = false
                }
            })

            AudioPlayer.shared?.togglePlay()

            if AudioPlayer.shared != nil {
                Logger.shared.logPlayed(content)
            }
        } catch {
            if content.isFromServer ?? false {
                showServerSoundNotAvailableAlert()
            } else {
                showUnableToGetSoundAlert()
            }
        }
    }

    private func loadStatistics() async {
        soundStatistics = .loading
        let url = URL(string: apiClient.serverPath + "v3/sound-share-count-stats-for/\(content.id)")!
        do {
            let stats: ContentShareCountStats = try await apiClient.get(from: url)
            soundStatistics = .loaded(stats)
        } catch APIClientError.resourceNotFound {
            soundStatistics = .noDataYet
        } catch {
            debugPrint(error.localizedDescription)
            soundStatistics = .error(error.localizedDescription)
        }
    }

    private func loadReactions() async {
        reactionsState = .loading
        let url = URL(string: apiClient.serverPath + "v4/reactions-for-sound/\(content.id)")!
        do {
            var reactions: [ReactionDTO] = try await apiClient.get(from: url)
            reactions.sort(by: { $0.position < $1.position })
            reactionsState = .loaded(reactions.map { Reaction(dto: $0, type: .regular) })
        } catch {
            debugPrint(error.localizedDescription)
            reactionsState = .error(error.localizedDescription)
        }
    }

    private func showUnableToGetSoundAlert() {
        HapticFeedback.error()
        alertTitle = Shared.contentNotFoundAlertTitle(content.title)
        alertMessage = Shared.contentNotFoundAlertMessage
        showAlert = true
    }

    private func showServerSoundNotAvailableAlert() {
        HapticFeedback.error()
        alertTitle = Shared.contentNotFoundAlertTitle(content.title)
        alertMessage = Shared.serverContentNotAvailableMessage
        showAlert = true
    }
}

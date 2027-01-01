//
//  FirstFolderOfferView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 31/12/26.
//

import SwiftUI

/// Offers a first folder, made from favorites, to people who have many of those and no folders.
/// Draws nothing for everyone else.
struct FirstFolderOfferView: View {

    @State private var viewModel: ViewModel
    @State private var createdFolder: UserFolder?

    private let favorites: [AnyEquatableMedoContent]
    private let folderRepository: UserFolderRepositoryProtocol
    private let onFolderCreated: (UserFolder) -> Void

    private var favoriteIds: [String] {
        favorites.map(\.id)
    }

    init(
        favorites: [AnyEquatableMedoContent],
        folderRepository: UserFolderRepositoryProtocol,
        onFolderCreated: @escaping (UserFolder) -> Void
    ) {
        self._viewModel = State(initialValue: ViewModel(folderRepository: folderRepository))
        self.favorites = favorites
        self.folderRepository = folderRepository
        self.onFolderCreated = onFolderCreated
    }

    var body: some View {
        // A stack, so there's something to run the task on before there's an offer.
        VStack(spacing: 0) {
            if let offer = viewModel.offer {
                Card(
                    offer: offer,
                    acceptThemeAction: { Task { await viewModel.onThemeAccepted() } },
                    pickSuggestionAction: { suggestion in
                        Task { await viewModel.onSuggestionPicked(suggestion, favoriteIds: favoriteIds) }
                    },
                    dismissAction: { Task { await viewModel.onDismissed() } }
                )
                .padding(.top, .spacing(.xxxSmall))
                .padding(.bottom, .spacing(.small))
                .transition(.opacity)
            }
        }
        .task(id: favoriteIds) {
            await viewModel.onFavoritesShown(favoriteIds)
        }
        // Waits for the sheet to go away, since what comes next may replace this screen.
        .sheet(item: $viewModel.draft, onDismiss: finishIfCreated) { draft in
            FirstFolderSheet(
                draft: draft,
                favorites: favorites,
                folderRepository: folderRepository,
                onCreated: { createdFolder = $0 }
            )
        }
    }

    private func finishIfCreated() {
        guard let folder = createdFolder else { return }
        createdFolder = nil
        Task { await viewModel.onFolderCreated() }
        onFolderCreated(folder)
    }
}

// MARK: - Subviews

extension FirstFolderOfferView {

    struct Card: View {

        let offer: FirstFolderOffer
        let acceptThemeAction: () -> Void
        let pickSuggestionAction: (FolderSuggestion) -> Void
        let dismissAction: () -> Void

        private var tint: Color {
            switch offer.kind {
            case .themed(let theme, _): theme.suggestion.backgroundColor.toPastelColor()
            case .simple: .pastelPurple
            }
        }

        var body: some View {
            Group {
                switch offer.kind {
                case .themed(let theme, let contentIds):
                    ThemedContent(theme: theme, matchCount: contentIds.count, acceptAction: acceptThemeAction)
                case .simple:
                    SimpleContent(favoriteCount: offer.favoriteCount, pickAction: pickSuggestionAction)
                }
            }
            .padding(.spacing(.medium))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tint.opacity(0.28), in: .rect(cornerRadius: 20, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Button(action: dismissAction) {
                    Image(systemName: "xmark")
                        .font(.footnote.bold())
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fechar")
            }
        }
    }

    private struct ThemedContent: View {

        let theme: FolderTheme
        let matchCount: Int
        let acceptAction: () -> Void

        @Environment(\.dynamicTypeSize) private var dynamicTypeSize

        private var layout: AnyLayout {
            dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: .spacing(.small)))
                : AnyLayout(HStackLayout(spacing: .spacing(.medium)))
        }

        var body: some View {
            layout {
                FolderView.FolderIcon(
                    color: theme.suggestion.backgroundColor.toPastelColor(),
                    emoji: theme.suggestion.symbol,
                    contentCount: matchCount,
                    scale: 0.62
                )
                .frame(width: 118)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: .spacing(.xxSmall)) {
                    Text("\(matchCount) favoritas \(theme.headlineEnding)")
                        .font(.headline)
                        .padding(.trailing, .spacing(.large))

                    Text("Que tal uma pasta só pra elas?")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Button("Montar Pasta", action: acceptAction)
                        .font(.subheadline.bold())
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(.primary)
                        .padding(.top, .spacing(.xxxSmall))
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private struct SimpleContent: View {

        let favoriteCount: Int
        let pickAction: (FolderSuggestion) -> Void

        var body: some View {
            VStack(alignment: .leading, spacing: .spacing(.small)) {
                VStack(alignment: .leading, spacing: .spacing(.xxxSmall)) {
                    Text("\(favoriteCount) favoritas e contando")
                        .font(.headline)

                    Text("Separe as que você mais usa. Comece por uma destas:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.trailing, .spacing(.large))
                .fixedSize(horizontal: false, vertical: true)

                HStack(alignment: .top, spacing: .spacing(.small)) {
                    ForEach(FolderSuggestion.firstFolderOffer) { suggestion in
                        Button {
                            pickAction(suggestion)
                        } label: {
                            VStack(spacing: .spacing(.xxSmall)) {
                                FolderView.FolderIcon(
                                    color: suggestion.backgroundColor.toPastelColor(),
                                    emoji: suggestion.symbol,
                                    contentCount: 0,
                                    scale: 0.5
                                )

                                Text(suggestion.name)
                                    .font(.footnote.weight(.semibold))
                                    .multilineTextAlignment(.center)
                                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: 120)
                        .accessibilityLabel("Criar pasta \(suggestion.name)")
                    }
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    let theme = FolderTheme(reactionTitle: "deboche")!
    let ids = (1...18).map(String.init)

    VStack(spacing: .spacing(.medium)) {
        FirstFolderOfferView.Card(
            offer: FirstFolderOffer(
                favoriteIds: ids,
                reactions: [ReactionSoundIds(reactionId: "A", title: theme.suggestion.name, soundIds: Array(ids.prefix(6)))]
            ),
            acceptThemeAction: {},
            pickSuggestionAction: { _ in },
            dismissAction: {}
        )
        FirstFolderOfferView.Card(
            offer: FirstFolderOffer(favoriteIds: ids, reactions: []),
            acceptThemeAction: {},
            pickSuggestionAction: { _ in },
            dismissAction: {}
        )
    }
    .padding()
}

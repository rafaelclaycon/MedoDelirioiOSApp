//
//  AuthorsCoverFlow.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/12/26.
//

import SwiftUI

/// The authors as covers, in place of `AuthorsGrid`. iPad only.
struct AuthorsCoverFlow: View {

    let viewModel: AuthorsGrid.ViewModel
    let containerWidth: CGFloat
    let contentRepository: ContentRepositoryProtocol

    /// Plays the sounds on the back of the covers. Made once the screen shows up, since it
    /// reads the database.
    @State private var playable: PlayableContentState?
    @State private var toast: Toast?

    @Environment(\.push) private var push
    @Environment(\.horizontalSizeClass) private var hSizeClass

    var body: some View {
        ZStack {
            switch viewModel.state {
            case .loading:
                BasicLoadingView(text: "Carregando Autores...")

            case .loaded(let authors):
                CoverFlowView(
                    items: authors,
                    accessibilityLabel: { "\($0.name), \($0.coverFlowSoundCount)" },
                    cover: { AuthorCover(id: $0.id, name: $0.name, photo: $0.photo) },
                    caption: { AuthorCoverCaption(name: $0.name, soundCount: $0.coverFlowSoundCount) },
                    back: { author, close in
                        if let playable {
                            AuthorCoverBack(
                                author: author,
                                contentRepository: contentRepository,
                                playable: playable,
                                toast: $toast,
                                onOpen: { push(GeneralNavigationDestination.authorDetail(author)) },
                                onClose: close
                            )
                        }
                    }
                )
                // A new order starts over from its first author.
                .id(viewModel.sortOption)

            case .error(let errorMessage):
                Text("Erro ao carregar os Autores. Informe o desenvolvedor.\n\nDetalhes: \(errorMessage)")
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: viewModel.sortOption) {
            viewModel.onAuthorSortingChanged()
        }
        .topToast($toast)
        .onAppear {
            if playable == nil {
                playable = PlayableContentState(
                    contentRepository: contentRepository,
                    contentFileManager: ContentFileManager(),
                    analyticsService: AnalyticsService(),
                    screen: .authorsCoverFlow,
                    toast: $toast
                )
            }
            viewModel.onViewAppeared(viewWidth: containerWidth, horizontalSizeClass: hSizeClass)
        }
    }
}

private extension Author {

    var coverFlowSoundCount: String {
        Self.coverFlowSoundCount(soundCount ?? 0)
    }

    static func coverFlowSoundCount(_ count: Int) -> String {
        count == 1 ? "1 som" : "\(count) sons"
    }
}

// MARK: - Subviews

private struct AuthorCover: View {

    let id: String
    let name: String
    let photo: String?

    var body: some View {
        // Under the photo, for the many authors without one and while it loads.
        CoverFlowSleeve(title: name, tint: .sleeve(forID: id))
            .overlay {
                if let photo, !photo.isEmpty {
                    CoverFlowImage(url: URL(string: photo))
                }
            }
    }
}

private struct AuthorCoverCaption: View {

    let name: String
    let soundCount: String

    var body: some View {
        VStack(spacing: .spacing(.xxxSmall)) {
            Text(name)
                .font(.title2)
                .bold()
                .foregroundStyle(.white)

            Text(soundCount)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .accessibilityHidden(true)
    }
}

// MARK: - Back

/// The author's sounds, to play right there.
private struct AuthorCoverBack: View {

    let author: Author
    let contentRepository: ContentRepositoryProtocol
    let playable: PlayableContentState
    @Binding var toast: Toast?
    let onOpen: () -> Void
    let onClose: () -> Void

    @State private var sounds: [AnyEquatableMedoContent] = []
    @State private var hasLoaded = false

    var body: some View {
        CoverFlowBack(
            title: author.name,
            subtitle: hasLoaded ? Author.coverFlowSoundCount(sounds.count) : " ",
            openTitle: "Ver Autor",
            onOpen: onOpen,
            onClose: onClose
        ) {
        } content: {
            if hasLoaded, sounds.isEmpty {
                NoSoundsView()
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(sounds.enumerated(), id: \.element.id) { index, sound in
                            CoverFlowTrackRow(
                                number: index + 1,
                                detail: sound.duration.minuteSecondFormattedPretty,
                                status: playable.nowPlayingKeeper.contains(sound.id) ? .playing : .idle,
                                action: { playOrStop(sound) }
                            ) {
                                TitleText(sound.title)
                            }
                        }
                    }
                }
            }
        }
        .playableContentUI(state: playable, toast: $toast)
        .onAppear(perform: load)
    }

    /// The same sounds, in the same order, as the author's own screen.
    private func load() {
        sounds = (try? contentRepository.content(
            by: author.id,
            UserSettings().getShowExplicitContent(),
            .dateAddedDescending
        )) ?? []
        hasLoaded = true
    }

    private func playOrStop(_ sound: AnyEquatableMedoContent) {
        if playable.nowPlayingKeeper.contains(sound.id) {
            playable.stopPlayback()
        } else {
            playable.play(sound)
        }
    }
}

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
                    onOpen: { push(GeneralNavigationDestination.authorDetail($0)) },
                    cover: { AuthorCover(id: $0.id, name: $0.name, photo: $0.photo) },
                    caption: { AuthorCoverCaption(name: $0.name, soundCount: $0.coverFlowSoundCount) }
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
        .onAppear {
            viewModel.onViewAppeared(viewWidth: containerWidth, horizontalSizeClass: hSizeClass)
        }
    }
}

private extension Author {

    var coverFlowSoundCount: String {
        soundCount == 1 ? "1 som" : "\(soundCount ?? 0) sons"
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

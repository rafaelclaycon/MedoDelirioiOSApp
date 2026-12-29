//
//  NoFoldersView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 21/11/22.
//

import SwiftUI

/// Shown while the user has no folders. Offers a few ready-made ideas, laid out like the real grid.
struct NoFoldersView: View {

    let columns: [GridItem]
    let onFolderPicked: (UserFolder) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: .spacing(.large)) {
            Header()

            LazyVGrid(columns: columns, spacing: .spacing(.small)) {
                ForEach(FolderSuggestion.all) { suggestion in
                    SuggestionButton(suggestion: suggestion) {
                        onFolderPicked(suggestion.makeFolder())
                    }
                }

                Button {
                    onFolderPicked(UserFolder.newFolder())
                } label: {
                    CreateFolderCell()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Criar pasta do zero")
            }
        }
        .padding(.top, .spacing(.small))
    }
}

// MARK: - Subviews

extension NoFoldersView {

    struct Header: View {

        var body: some View {
            VStack(alignment: .leading, spacing: .spacing(.xxSmall)) {
                Text("Comece por uma destas")
                    .font(.title3)
                    .bold()
                    .accessibilityAddTraits(.isHeader)

                Text("Pastas deixam seus conteúdos favoritos à mão. Escolha uma, mude o que quiser e salve.")
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    struct SuggestionButton: View {

        let suggestion: FolderSuggestion
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                FolderView(folder: suggestion.makeFolder())
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Criar pasta \(suggestion.name)")
        }
    }
}

// MARK: - Preview

#Preview {
    ScrollView {
        NoFoldersView(
            columns: Array(repeating: GridItem(.flexible(), spacing: .spacing(.medium)), count: 2),
            onFolderPicked: { _ in }
        )
        .padding(.horizontal, .spacing(.medium))
    }
}

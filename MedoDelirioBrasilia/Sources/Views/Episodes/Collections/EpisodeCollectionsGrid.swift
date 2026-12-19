//
//  EpisodeCollectionsGrid.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 18/12/26.
//

import SwiftUI

/// What the Episodes screen shows under the Coleções chip: the featured collection big,
/// then the rest in a grid.
struct EpisodeCollectionsGrid: View {

    let collections: [EpisodeCollection]
    var featuredID: String?

    @Environment(\.push) private var push
    @Environment(\.horizontalSizeClass) private var hSizeClass

    /// One column on iPhone, two or three on iPad.
    private static let cardMinimumWidth: CGFloat = 300
    private static let spacing: CGFloat = 16

    private var featured: EpisodeCollection? {
        collections.first { $0.id == featuredID }
    }

    private var others: [EpisodeCollection] {
        collections.filter { $0.id != featuredID }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Self.spacing) {
                if let featured {
                    card(for: featured, isFeatured: true)
                }

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: Self.cardMinimumWidth), spacing: Self.spacing)],
                    spacing: Self.spacing
                ) {
                    ForEach(others) { collection in
                        card(for: collection, isFeatured: false)
                    }
                }
            }

            Text("As coleções e os episódios que as compõem são escolhas editoriais do criador do app, não dos apresentadores nem de qualquer outra pessoa envolvida com o podcast.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, .spacing(.xLarge))
        }
        .contentMargins(.horizontal, hSizeClass == .regular ? 16 + .spacing(.large) : 16, for: .scrollContent)
        .contentMargins(.vertical, .spacing(.medium), for: .scrollContent)
    }

    private func card(for collection: EpisodeCollection, isFeatured: Bool) -> some View {
        Button {
            push(GeneralNavigationDestination.episodeCollection(collection))
        } label: {
            EpisodeCollectionCard(collection: collection, isFeatured: isFeatured)
        }
        .buttonStyle(.plain)
    }
}

/// A collection as a poster: its recolored photo, or just its color, with the text at the
/// bottom in the collection's light tone.
struct EpisodeCollectionCard: View {

    let collection: EpisodeCollection
    var isFeatured = false

    @Environment(\.horizontalSizeClass) private var hSizeClass

    private var minHeight: CGFloat {
        // Tall enough that some of the photo shows above the text.
        guard isFeatured else { return hSizeClass == .regular ? 240 : 210 }
        return hSizeClass == .regular ? 320 : 260
    }

    private var caption: String {
        let details = "\(collection.kind.displayName) · \(collection.episodeIds.count) episódios"
        return isFeatured ? "Em destaque · \(details)" : details
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .spacing(.xSmall)) {
            Spacer(minLength: 0)

            Text(caption)
                .font(.caption)
                .fontWeight(.semibold)
                .textCase(.uppercase)
                .opacity(0.85)

            Text(collection.title)
                .font(isFeatured ? .largeTitle : .title2)
                .fontDesign(.serif)
                .lineLimit(2)

            Text(collection.description)
                .font(isFeatured ? .body : .subheadline)
                .opacity(0.85)
                .lineLimit(isFeatured ? 3 : 2)
                .frame(maxWidth: isFeatured ? 560 : nil, alignment: .leading)
        }
        .foregroundStyle(collection.tint.light)
        .multilineTextAlignment(.leading)
        .padding(isFeatured ? .spacing(.large) : .spacing(.medium))
        // Fills the grid row, so cards side by side share a height.
        .frame(maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity, alignment: .bottomLeading)
        .background {
            EpisodeCollectionArtwork(tint: collection.tint, imageURL: collection.imageURL)
        }
        .clipShape(EpisodeCardStyle.shape)
        .contentShape(.interaction, EpisodeCardStyle.shape)
        .contentShape(.hoverEffect, EpisodeCardStyle.shape)
        .hoverEffect(.lift)
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        EpisodeCollectionsGrid(
            collections: EpisodeCollection.drafts,
            featuredID: EpisodeCollection.featuredDraftID
        )
        .navigationTitle("Episódios")
    }
}

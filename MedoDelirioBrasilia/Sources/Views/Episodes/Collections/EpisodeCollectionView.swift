//
//  EpisodeCollectionView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 18/12/26.
//

import SwiftUI

/// One collection: what it's about, then its episodes in the collection's own order, which
/// for an arc is the order the story happened.
struct EpisodeCollectionView: View {

    let collection: EpisodeCollection

    @Environment(EpisodeFavoritesStore.self) private var favoritesStore
    @Environment(EpisodeProgressStore.self) private var progressStore
    @Environment(EpisodePlayedStore.self) private var playedStore
    @Environment(EpisodeBookmarkStore.self) private var bookmarkStore
    @Environment(EpisodePopularityStore.self) private var popularityStore
    @Environment(EpisodeSummaryStore.self) private var summaryStore
    @Environment(EpisodeHighlightStore.self) private var highlightStore
    @Environment(\.push) private var push
    @Environment(\.horizontalSizeClass) private var hSizeClass

    /// Episodes the local database doesn't have yet, like before the first feed sync, are left out.
    @State private var episodes: [PodcastEpisode] = []

    private var horizontalRowInset: CGFloat {
        hSizeClass == .regular ? 16 + .spacing(.large) : 16
    }

    var body: some View {
        List {
            header
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(
                    top: .spacing(.small),
                    leading: horizontalRowInset,
                    bottom: .spacing(.medium),
                    trailing: horizontalRowInset
                ))

            ForEach(episodes) { episode in
                EpisodesView.EpisodeRow(
                    episode: episode,
                    summary: summaryStore.summary(for: episode.id),
                    isFavorite: favoritesStore.isFavorite(episode.id),
                    bookmarkCount: bookmarkStore.bookmarks(for: episode.id).count,
                    progress: progressStore.progress(for: episode.id),
                    isPlayed: playedStore.isPlayed(episode.id),
                    weeklyListeners: popularityStore.weeklyListeners(for: episode.id),
                    highlight: highlightStore.highlight(for: episode.id)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    push(GeneralNavigationDestination.episodeDetail(episode))
                }
                .listRowInsets(EdgeInsets(
                    top: 6,
                    leading: horizontalRowInset,
                    bottom: 6,
                    trailing: horizontalRowInset
                ))
            }
        }
        .listStyle(.plain)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            episodes = collection.episodeIds.compactMap { try? LocalDatabase.shared.podcastEpisode(id: $0) }
        }
    }

    /// The collection's card grown up: the same recolored photo and tones as on the grid, with
    /// the whole description, and the photo's credit under it.
    private var header: some View {
        VStack(alignment: .leading, spacing: .spacing(.xSmall)) {
            VStack(alignment: .leading, spacing: .spacing(.small)) {
                Spacer(minLength: 0)

                Text(subtitle)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .textCase(.uppercase)
                    .opacity(0.85)

                Text(collection.title)
                    .font(.largeTitle)
                    .fontDesign(.serif)

                Text(collection.description)
                    .font(.body)
                    .opacity(0.85)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            .foregroundStyle(collection.tint.light)
            .padding(.spacing(.large))
            .frame(maxWidth: .infinity, minHeight: headerMinHeight, alignment: .bottomLeading)
            .background {
                EpisodeCollectionArtwork(tint: collection.tint, imageURL: collection.imageURL)
            }
            .clipShape(EpisodeCardStyle.shape)

            if let attributionText = collection.attributionText {
                photoCredit(attributionText)
                    .padding(.horizontal, .spacing(.xSmall))
            }
        }
    }

    private var headerMinHeight: CGFloat {
        hSizeClass == .regular ? 360 : 300
    }

    /// The photo licenses ask for credit, and most for a link to the license too, which the
    /// photo's page on Commons has.
    @ViewBuilder
    private func photoCredit(_ text: String) -> some View {
        let label = Text("Foto: \(text)")
            .font(.caption2)
            .foregroundStyle(.secondary)

        if let url = collection.attributionURL {
            Link(destination: url) { label }
                .buttonStyle(.plain)
        } else {
            label
        }
    }

    /// "Arco · 9 episódios · 10h 25min". The length only counts episodes that are here.
    private var subtitle: String {
        var parts = [collection.kind.displayName, "\(collection.episodeIds.count) episódios"]
        let totalDuration = episodes.compactMap(\.duration).reduce(0, +)
        if totalDuration > 0 {
            parts.append(formatCompactDuration(totalDuration))
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        EpisodeCollectionView(collection: EpisodeCollection.drafts[1])
    }
    .environment(EpisodePlayer())
    .environment(EpisodeFavoritesStore())
    .environment(EpisodeProgressStore())
    .environment(EpisodePlayedStore())
    .environment(EpisodeBookmarkStore())
    .environment(EpisodePopularityStore())
    .environment(EpisodeSummaryStore())
    .environment(EpisodeHighlightStore())
}

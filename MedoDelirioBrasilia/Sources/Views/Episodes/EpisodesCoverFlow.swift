//
//  EpisodesCoverFlow.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/12/26.
//

import SwiftUI

/// The episodes as covers, in place of the list or grid. iPad only.
struct EpisodesCoverFlow: View {

    let episodes: [PodcastEpisode]
    /// See `EpisodeCover.repeatedArtwork(in:)`.
    let repeatedArtwork: Set<URL>

    @Environment(\.push) private var push

    var body: some View {
        CoverFlowView(
            items: episodes,
            accessibilityLabel: { "\($0.title), \($0.formattedDate)" },
            onOpen: { push($0) },
            cover: { episode in
                EpisodeCover(
                    title: episode.title,
                    date: episode.pubDate,
                    tint: .sleeve(forID: episode.id),
                    artworkURL: episode.imageURL.flatMap { repeatedArtwork.contains($0) ? nil : $0 }
                )
            },
            caption: { EpisodeCoverCaption(episode: $0) }
        )
    }
}

// MARK: - Cover

/// An episode's own artwork or, for the ones that only have the podcast's, a sleeve with the
/// title on it.
struct EpisodeCover: View {

    let title: String
    let date: Date
    let tint: EpisodeCollection.Tint
    let artworkURL: URL?

    var body: some View {
        // The sleeve stays under the artwork, for while it loads and for when it can't.
        CoverFlowSleeve(
            title: title,
            titleDesign: .serif,
            header: "MEDO E DELÍRIO\nEM BRASÍLIA",
            footer: date.formatted(.dateTime.day().month(.abbreviated).year()),
            tint: tint
        )
        .overlay {
            if let artworkURL {
                CoverFlowImage(url: artworkURL)
            }
        }
    }

    /// The artworks that say nothing about the episode. Nearly every episode comes with the
    /// podcast's own, which would make a row of identical covers. A two-parter sharing one
    /// still counts as having its own.
    static func repeatedArtwork(in episodes: [PodcastEpisode]) -> Set<URL> {
        let counts = episodes.reduce(into: [URL: Int]()) { counts, episode in
            if let url = episode.imageURL {
                counts[url, default: 0] += 1
            }
        }
        return Set(counts.filter { $0.value > 5 }.keys)
    }
}

// MARK: - Caption

private struct EpisodeCoverCaption: View {

    let episode: PodcastEpisode

    private var details: String {
        guard let duration = episode.duration else { return episode.formattedDate }
        return "\(episode.formattedDate) · \(formatCompactDuration(duration))"
    }

    var body: some View {
        HStack(spacing: .spacing(.large)) {
            VStack(alignment: .leading, spacing: .spacing(.xxxSmall)) {
                Text(episode.title)
                    .font(.title2)
                    .fontDesign(.serif)
                    .foregroundStyle(.white)
                    .lineLimit(2)

                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .accessibilityHidden(true)

            EpisodeRowPlaybackControls(episode: episode)
        }
        .frame(maxWidth: 560)
        // Room for two lines, so the covers don't move when a title is shorter.
        .frame(height: 84)
    }
}

// MARK: - Preview

#Preview {
    EpisodesCoverFlow(episodes: PodcastEpisode.mocks, repeatedArtwork: [])
        .coverFlowStage(isActive: true)
        .environment(EpisodePlayer())
}

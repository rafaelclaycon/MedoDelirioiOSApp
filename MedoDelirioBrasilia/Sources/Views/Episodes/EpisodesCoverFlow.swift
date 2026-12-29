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
            cover: { episode in
                EpisodeCover(
                    title: episode.title,
                    date: episode.pubDate,
                    tint: .sleeve(forID: episode.id),
                    artworkURL: episode.imageURL.flatMap { repeatedArtwork.contains($0) ? nil : $0 }
                )
            },
            caption: { EpisodeCoverCaption(episode: $0) },
            back: { episode, close in
                EpisodeCoverBack(episode: episode, onOpen: { push(episode) }, onClose: close)
            }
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

private extension PodcastEpisode {

    var coverFlowDetails: String {
        guard let duration else { return formattedDate }
        return "\(formattedDate) · \(formatCompactDuration(duration))"
    }
}

// MARK: - Caption

private struct EpisodeCoverCaption: View {

    let episode: PodcastEpisode

    var body: some View {
        HStack(spacing: .spacing(.large)) {
            VStack(alignment: .leading, spacing: .spacing(.xxxSmall)) {
                Text(episode.title)
                    .font(.title2)
                    .fontDesign(.serif)
                    .foregroundStyle(.white)
                    .lineLimit(2)

                Text(episode.coverFlowDetails)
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

// MARK: - Back

/// The episode's chapters, to play from any of them. The many episodes without chapters get
/// their description instead, like liner notes.
private struct EpisodeCoverBack: View {

    let episode: PodcastEpisode
    let onOpen: () -> Void
    let onClose: () -> Void

    @State private var chapterProvider = ChapterProvider()
    /// The chapter tapped while the episode is still downloading or getting ready.
    @State private var pendingChapterID: EpisodeChapter.ID?

    @Environment(EpisodePlayer.self) private var player

    var body: some View {
        CoverFlowBack(
            title: episode.title,
            subtitle: episode.coverFlowDetails,
            openTitle: "Ver Episódio",
            onOpen: onOpen,
            onClose: onClose
        ) {
            EpisodeRowPlaybackControls(episode: episode)
        } content: {
            if case .loaded(let chapters) = chapterProvider.state {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(chapters.enumerated(), id: \.element.id) { index, chapter in
                            CoverFlowTrackRow(
                                number: index + 1,
                                detail: length(ofChapterAt: index, in: chapters),
                                status: status(of: chapter),
                                action: { play(chapter) }
                            ) {
                                Text(chapter.title)
                            }
                        }
                    }
                }
            } else {
                ScrollView {
                    Text(episode.descriptionAttributedString ?? "Este episódio não tem descrição.")
                        .tint(.green)
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.spacing(.large))
                }
            }
        }
        .background {
            if player.isCurrentEpisode(episode) {
                CurrentChapterTracker(player: player, chapterProvider: chapterProvider)
            }
        }
        .onAppear(perform: loadChapters)
        .onReceive(NotificationCenter.default.publisher(for: ChapterDownloadService.chaptersDidUpdate)) { _ in
            loadChapters()
        }
    }

    private func loadChapters() {
        guard ChapterPreferences.isEnabled else { return }
        chapterProvider.load(episodeId: episode.id)
        if player.isCurrentEpisode(episode) {
            chapterProvider.update(currentTime: player.currentTime)
        }
    }

    private func length(ofChapterAt index: Int, in chapters: [EpisodeChapter]) -> String {
        guard let end = chapterProvider.end(ofChapterAt: index, episodeDuration: episode.duration ?? 0) else { return "" }
        return formatCompactDuration(end - chapters[index].start)
    }

    private func status(of chapter: EpisodeChapter) -> CoverFlowTrackRow<Text>.Status {
        if pendingChapterID == chapter.id { return .loading }
        guard player.isCurrentEpisode(episode), player.isPlaying else { return .idle }
        return chapterProvider.currentChapter?.id == chapter.id ? .playing : .idle
    }

    private func play(_ chapter: EpisodeChapter) {
        guard pendingChapterID == nil else { return }

        pendingChapterID = chapter.id
        Task {
            await player.play(episode: episode, from: chapter.start)
            pendingChapterID = nil
        }
    }
}

/// Reads the player's time, which changes several times a second, apart from the list, which
/// only needs to know when the chapter changes.
private struct CurrentChapterTracker: View {

    let player: EpisodePlayer
    let chapterProvider: ChapterProvider

    var body: some View {
        Color.clear
            .onChange(of: player.currentTime) {
                chapterProvider.update(currentTime: player.currentTime)
            }
    }
}

// MARK: - Preview

#Preview {
    EpisodesCoverFlow(episodes: PodcastEpisode.mocks, repeatedArtwork: [])
        .coverFlowStage(isActive: true)
        .environment(EpisodePlayer())
}

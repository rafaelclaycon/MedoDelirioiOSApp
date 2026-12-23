//
//  EpisodeDetailView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 17/02/26.
//

import SwiftUI

struct EpisodeDetailView: View {

    let episode: PodcastEpisode
    @Environment(EpisodePlayer.self) private var episodePlayer
    @Environment(EpisodeFavoritesStore.self) private var favoritesStore
    @Environment(EpisodeProgressStore.self) private var progressStore
    @Environment(EpisodePlayedStore.self) private var playedStore
    @Environment(EpisodeBookmarkStore.self) private var bookmarkStore
    @Environment(EpisodePopularityStore.self) private var popularityStore

    @AppStorage(FeatureFlag.episodeCollections.rawValue) private var isCollectionsEnabled = false

    @State private var editingBookmark: EpisodeBookmark?
    @State private var bookmarksSortAscending: Bool = true
    @State private var showDeleteConfirmation: Bool = false
    @State private var chapterProvider = ChapterProvider()
    @State private var pendingChapterID: Int?
    @State private var showSupportSheet: Bool = false
    @AppStorage(ChapterPreferences.coverageStartKey)
    private var chapterCoverageStartRaw: String = ChapterPreferences.defaultCoverageStart
    /// Set when there's room for two panes (unfolded iPhone Duo in landscape, a wide iPad
    /// or Mac window): chapters and bookmarks get the trailing one.
    @State private var paneSplit: PaneSplit?
    @State private var splitTab: SplitTab = .chapters

    enum SplitTab {
        case chapters, bookmarks

        var title: String {
            switch self {
            case .chapters: "Capítulos"
            case .bookmarks: "Marcadores"
            }
        }
    }

    /// The share preview's image, loaded when the screen appears so sharing is instant.
    @State private var shareImage: Image?

    private var isPlayed: Bool {
        playedStore.isPlayed(episode.id)
    }

    private var episodeProgress: EpisodeProgressStore.EpisodeProgress? {
        progressStore.progress(for: episode.id)
    }

    private var hasProgress: Bool {
        guard let episodeProgress else { return false }
        return episodeProgress.currentTime > 0 && episodeProgress.duration > 0
    }

    private var downloadedFileSize: String? {
        let fileURL = EpisodePlayer.localFileURL(for: episode)
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let bytes = attrs[.size] as? Int64, bytes > 0 else {
            return nil
        }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private var showsChaptersEmptyState: Bool {
        guard case .notAvailable(_, let showsCoverageNotice) = chapterProvider.state else { return false }
        return showsCoverageNotice
    }

    /// Whether there is anything to put in the chapters pane: the list or its empty state.
    private var hasChaptersContent: Bool {
        loadedChapters != nil || showsChaptersEmptyState
    }

    /// Every episode from the coverage start on gets chapters, generated a while after
    /// it comes out. One without them yet is waiting for them, not left out.
    private var chaptersAreOnTheWay: Bool {
        let coverageStart = ChapterPreferences.coverageDate(from: chapterCoverageStartRaw)
            ?? ChapterPreferences.coverageStart
        return episode.pubDate >= coverageStart
    }

    private var loadedChapters: [EpisodeChapter]? {
        guard case .loaded(let chapters) = chapterProvider.state else { return nil }
        return chapters
    }

    var body: some View {
        layout
            .onPaneSplitChange { paneSplit = $0 }
            .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingBookmark) { bookmark in
            BookmarkEditView(bookmark: bookmark)
        }
        .toolbar {
            if let shareURL {
                ToolbarItem(placement: .topBarTrailing) {
                    LinkShareButton(
                        url: shareURL,
                        title: episode.title,
                        image: shareImage,
                        placeholderSymbol: "radio",
                        accessibilityLabel: "Compartilhar episódio",
                        onShared: { [id = episode.id] in
                            Task { await AnalyticsService().send(originatingScreen: "EpisodeDetail", action: "didShareLink(\(id))") }
                        }
                    )
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    favoritesStore.toggle(episode.id)
                } label: {
                    Image(systemName: favoritesStore.isFavorite(episode.id) ? "star.fill" : "star")
                        .foregroundStyle(favoritesStore.isFavorite(episode.id) ? .yellow : .primary)
                }
                .accessibilityLabel(favoritesStore.isFavorite(episode.id) ? "Remover dos favoritos" : "Adicionar aos favoritos")
            }
        }
        .alert("Apagar Download", isPresented: $showDeleteConfirmation) {
            Button("Apagar", role: .destructive) {
                try? FileManager.default.removeItem(at: EpisodePlayer.localFileURL(for: episode))
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("O arquivo local deste episódio será removido. Você poderá baixá-lo novamente.")
        }
        .sheet(isPresented: $showSupportSheet) {
            StandaloneSupportView(context: .episodeChapters)
        }
        .background(EpisodeDetailPlayerAlerts(player: episodePlayer))
        .task(id: episode.id) {
            shareImage = await LinkShareButton.loadImage(from: episode.imageURL)
        }
        .task {
            // Detail can be reached without passing through the list (search, deep links).
            await popularityStore.loadIfNeeded()
        }
        .onAppear {
            if ChapterPreferences.isEnabled {
                chapterProvider.load(episodeId: episode.id)
            }
            Task {
                await AnalyticsService().send(originatingScreen: "EpisodeDetail", action: "didViewEpisode(\(episode.title))")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: ChapterDownloadService.chaptersDidUpdate)) { _ in
            if ChapterPreferences.isEnabled {
                chapterProvider.load(episodeId: episode.id)
            }
        }
    }

    // MARK: - Layout

    @ViewBuilder
    private var layout: some View {
        if let paneSplit {
            splitLayout(paneSplit)
        } else {
            standardLayout
        }
    }

    private var standardLayout: some View {
        ScrollView {
            detailColumn(includesTrailingSections: true)
        }
    }

    /// The details in one pane and, in the other, chapters and bookmarks behind the same
    /// pill tabs as Now Playing, each side scrolling on its own.
    private func splitLayout(_ split: PaneSplit) -> some View {
        SplitPanes(split) {
            ScrollView {
                detailColumn(includesTrailingSections: false)
            }
        } secondary: {
            VStack(spacing: 0) {
                if splitTabs.count > 1 {
                    splitTabPicker
                        .padding(.horizontal, .spacing(.medium))
                        .padding(.vertical, .spacing(.small))
                }

                ScrollView {
                    Group {
                        switch effectiveSplitTab {
                        case .chapters: chaptersPane
                        case .bookmarks: bookmarksPane
                        }
                    }
                    .padding(.horizontal, .spacing(.medium))
                    .padding(.vertical, .spacing(.small))
                }
            }
        }
    }

    /// Chapters only get a tab when there's something to show for them.
    private var splitTabs: [SplitTab] {
        hasChaptersContent ? [.chapters, .bookmarks] : [.bookmarks]
    }

    private var effectiveSplitTab: SplitTab {
        splitTabs.contains(splitTab) ? splitTab : .bookmarks
    }

    private var splitTabPicker: some View {
        HStack(spacing: .spacing(.xSmall)) {
            ForEach(splitTabs, id: \.self) { tab in
                EpisodePillTab(title: tab.title, isSelected: effectiveSplitTab == tab) {
                    splitTab = tab
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy(duration: 0.2), value: splitTab)
    }

    private func detailColumn(includesTrailingSections: Bool) -> some View {
        VStack(alignment: .leading, spacing: .spacing(.medium)) {
            header

            Divider()

            EpisodeDescriptionView(episode: episode)

            if includesTrailingSections {
                chaptersSection

                bookmarkSection
            }
        }
        .padding(.horizontal, .spacing(.medium))
        .padding(.vertical, .spacing(.small))
    }

    // MARK: - Share

    private var shareURL: URL? {
        URL(string: APIConfig.baseLinkURL + "episodio/\(episode.id)")
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: .spacing(.small)) {
            // Date and title read as one unit, closer than the rest of the header.
            VStack(alignment: .leading, spacing: .spacing(.xSmall)) {
                HStack(spacing: .spacing(.xxxSmall)) {
                    Text(episode.formattedDate)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)

                    if CommandLine.arguments.contains("-SHOW_MORE_DEV_OPTIONS") {
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text(episode.id)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }

                    if favoritesStore.isFavorite(episode.id) {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                    }
                }

                Text(episode.title)
                    .font(.title)
                    .fontDesign(.serif)
            }

            HStack(spacing: .spacing(.medium)) {
                EpisodeDetailPlaybackControls(episode: episode, hasProgress: hasProgress)

                if isPlayed {
                    Image(systemName: "checkmark")
                        .font(.subheadline)
                        .foregroundStyle(.secondary.opacity(0.5))
                } else if hasProgress, let episodeProgress {
                    Text(Self.formatTimeRemaining(episodeProgress.duration - episodeProgress.currentTime))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else if let formattedDuration = episode.formattedDuration {
                    Text(formattedDuration)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if let fileSize = downloadedFileSize {
                    Text("·")
                        .foregroundStyle(.secondary)

                    Text(fileSize)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if isPlayed {
                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Image(systemName: "trash")
                                .font(.subheadline)
                        }
                        .accessibilityLabel("Apagar download")
                    }
                }
            }
            .padding(.top, .spacing(.xxxSmall))

            if hasProgress, let episodeProgress {
                ProgressView(value: episodeProgress.currentTime, total: episodeProgress.duration)
                    .tint(.primary)
            }

            if let weeklyListeners = popularityStore.weeklyListeners(for: episode.id) {
                WeeklyListenersButton(count: weeklyListeners)
                    .padding(.top, .spacing(.xxxSmall))
                    .fadeInOnAppear()
            }

            ForEach(collections) { collection in
                EpisodeCollectionLink(collection: collection)
            }
        }
    }

    /// The collections this episode is part of, to read it alongside the rest of its story.
    private var collections: [EpisodeCollection] {
        guard isCollectionsEnabled else { return [] }
        return EpisodeCollection.drafts.filter { $0.episodeIds.contains(episode.id) }
    }

    private static func formatTimeRemaining(_ remaining: TimeInterval) -> String {
        let totalMinutes = Int(max(remaining, 0)) / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60

        if hours > 0 && minutes > 0 {
            return "\(hours) hr \(minutes) min restantes"
        } else if hours > 0 {
            return "\(hours) hr restantes"
        } else if minutes > 0 {
            return "\(minutes) min restantes"
        } else {
            return "< 1 min restante"
        }
    }

    // MARK: - Chapters

    @ViewBuilder
    private var chaptersSection: some View {
        if hasChaptersContent {
            Divider()

            chaptersPane
        }
    }

    @ViewBuilder
    private var chaptersPane: some View {
        if let chapters = loadedChapters {
            chaptersList(chapters)
        } else if showsChaptersEmptyState {
            if chaptersAreOnTheWay {
                chaptersOnTheWayState
            } else {
                chaptersEmptyState
            }
        }
    }

    /// The list reloads when a sync brings new chapters (`chaptersDidUpdate`), so these
    /// replace this message on their own.
    private var chaptersOnTheWayState: some View {
        VStack(alignment: .leading, spacing: .spacing(.small)) {
            Text("Capítulos")
                .font(.headline)

            Label {
                Text("Os capítulos deste episódio ainda estão sendo preparados. Eles aparecem aqui assim que ficarem prontos. Gerar capítulos custa dinheiro, então apoie o app para que eles continuem chegando.")
            } icon: {
                Image(systemName: "hourglass")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            supportAppButton
                .padding(.top, .spacing(.xSmall))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Chapters are generated with a paid service, so coverage grows with support.
    private var chaptersEmptyState: some View {
        VStack(alignment: .leading, spacing: .spacing(.small)) {
            Text("Capítulos")
                .font(.headline)

            Text("Gerar capítulos custa dinheiro, por isso eles só existem para alguns episódios. Apoie o app para que mais episódios ganhem capítulos.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            supportAppButton
                .padding(.top, .spacing(.xSmall))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Nothing in the version under App Review; see `DonationGate`.
    @ViewBuilder
    private var supportAppButton: some View {
        if DonationGate.shared.isAllowed {
            Button {
                showSupportSheet = true
            } label: {
                Label("Apoiar o app", systemImage: "heart.fill")
            }
            .buttonStyle(.bordered)
        }
    }

    private func chaptersList(_ chapters: [EpisodeChapter]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Capítulos")
                .font(.headline)
                .padding(.bottom, .spacing(.small))

            ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                detailChapterRow(number: index + 1, chapter: chapter, length: chapterLength(at: index, in: chapters))

                if index < chapters.count - 1 {
                    Divider()
                }
            }
        }
    }

    /// How long a chapter runs — the gap to the next one, or to the end of the
    /// episode for the last chapter. Returns nil when the episode duration isn't
    /// known, so the row simply omits the length.
    private func chapterLength(at index: Int, in chapters: [EpisodeChapter]) -> TimeInterval? {
        let end: TimeInterval
        if index < chapters.count - 1 {
            end = chapters[index + 1].start
        } else {
            guard let duration = episode.duration, duration > 0 else { return nil }
            end = duration
        }

        let length = end - chapters[index].start
        return length > 0 ? length : nil
    }

    private func detailChapterRow(number: Int, chapter: EpisodeChapter, length: TimeInterval?) -> some View {
        // `isPendingRow` is driven solely by local state set synchronously on tap,
        // not by `episodePlayer`'s busy flags — those live on a separate
        // `@Observable` object and can update a render late relative to `@State`,
        // which previously left every row showing neither the spinner nor a
        // resolved idle state. Blocking other rows only needs to know *something*
        // is in flight, which `pendingChapterID != nil` already tells us.
        let isPendingRow = pendingChapterID == chapter.id
        let isBlocked = pendingChapterID != nil && !isPendingRow

        return Button {
            guard pendingChapterID == nil else { return }
            pendingChapterID = chapter.id
            Task {
                await episodePlayer.play(episode: episode)
                episodePlayer.seek(to: chapter.start)
                if pendingChapterID == chapter.id {
                    pendingChapterID = nil
                }
                await AnalyticsService().send(originatingScreen: "EpisodeDetail", action: "didTapChapter(\(chapter.id), \(chapter.title))")
            }
        } label: {
            HStack(alignment: .center, spacing: .spacing(.medium)) {
                chapterLeadingIndicator(number: number, isPendingRow: isPendingRow)

                Text(chapter.title)
                    .font(.body)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let length {
                    Text(Self.formattedChapterLength(length))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.vertical, .spacing(.small))
            .contentShape(Rectangle())
            .opacity(isBlocked ? 0.4 : 1)
        }
        .buttonStyle(.plain)
        .disabled(isBlocked)
        .accessibilityLabel("Capítulo \(number): \(chapter.title), começa em \(chapter.formattedStart)")
    }

    @ViewBuilder
    private func chapterLeadingIndicator(number: Int, isPendingRow: Bool) -> some View {
        if isPendingRow && episodePlayer.isDownloading(episode) {
            ProgressView(value: episodePlayer.downloadProgress[episode.id] ?? 0)
                .progressViewStyle(.circular)
                .tint(.primary)
                .frame(width: 28, alignment: .leading)
        } else if isPendingRow && (episodePlayer.isPreparing(episode) || !episodePlayer.isCurrentEpisode(episode)) {
            // Covers the preparing phase and the gap between tap and the
            // player's flags updating — an in-flight row always shows *some*
            // indicator rather than briefly looking untapped.
            ProgressView()
                .frame(width: 28, alignment: .leading)
        } else {
            Text("\(number)")
                .font(.subheadline)
                .fontWeight(.medium)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .leading)
        }
    }

    /// Rounded to the nearest minute — chapter lengths are a glanceable signal of
    /// pacing, not something worth reading to the second.
    private static func formattedChapterLength(_ length: TimeInterval) -> String {
        let minutes = Int((length / 60).rounded())
        return minutes < 1 ? "<1 min" : "\(minutes) min"
    }

    // MARK: - Bookmarks

    private var episodeBookmarks: [EpisodeBookmark] {
        bookmarkStore.bookmarks(for: episode.id)
    }

    private var sortedBookmarks: [EpisodeBookmark] {
        let bookmarks = episodeBookmarks
        return bookmarksSortAscending
            ? bookmarks.sorted { $0.timestamp < $1.timestamp }
            : bookmarks.sorted { $0.timestamp > $1.timestamp }
    }

    @ViewBuilder
    private var bookmarkSection: some View {
        if !sortedBookmarks.isEmpty {
            Divider()

            bookmarksPane
        }
    }

    /// The bookmarks list with its own heading, or a short note when there are none
    /// (the split layout shows this pane even then; the standard one skips the section).
    @ViewBuilder
    private var bookmarksPane: some View {
        let bookmarks = sortedBookmarks
        if bookmarks.isEmpty {
            Text("Você ainda não marcou nada neste episódio.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Meus Marcadores")
                        .font(.headline)

                    Spacer()

                    Button {
                        bookmarksSortAscending.toggle()
                    } label: {
                        Image(systemName: bookmarksSortAscending ? "arrow.up" : "arrow.down")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.rubyRed)
                    }
                    .accessibilityLabel("Ordenar marcadores")
                }
                .padding(.bottom, .spacing(.small))

                ForEach(Array(bookmarks.enumerated()), id: \.element.id) { index, bookmark in
                    detailBookmarkRow(bookmark)

                    if index < bookmarks.count - 1 {
                        Divider()
                    }
                }
            }
        }
    }

    private func detailBookmarkRow(_ bookmark: EpisodeBookmark) -> some View {
        HStack(spacing: .spacing(.small)) {
            Image(systemName: "bookmark.fill")
                .foregroundStyle(Color.rubyRed)
                .font(.body)

            Text(bookmark.formattedTimestamp)
                .font(.body)
                .monospacedDigit()
                .foregroundStyle(Color.rubyRed)

            Text(bookmark.title ?? "Sem título")
                .font(.body)
                .foregroundStyle(bookmark.title != nil ? .primary : .secondary)
                .lineLimit(1)

            Spacer()

            Button {
                Task {
                    await episodePlayer.play(episode: episode)
                    episodePlayer.seek(to: bookmark.timestamp)
                }
            } label: {
                Image(systemName: "play.fill")
                    .font(.body)
                    .foregroundStyle(Color.rubyRed)
                    .padding(.spacing(.xxxSmall))
            }
            .if_iOS26GlassElsePlain()
            .accessibilityLabel("Reproduzir a partir do marcador")
        }
        .padding(.vertical, .spacing(.small))
        .contentShape(Rectangle())
        .onTapGesture {
            editingBookmark = bookmark
        }
        .contextMenu {
            Button(role: .destructive) {
                withAnimation {
                    bookmarkStore.delete(id: bookmark.id, episodeId: bookmark.episodeId)
                }
            } label: {
                Label("Excluir", systemImage: "trash")
            }
        }
    }
}

private struct EpisodeDetailPlaybackControls: View {
    @Environment(EpisodePlayer.self) private var episodePlayer

    let episode: PodcastEpisode
    /// Saved progress, which may come from another device before the episode is downloaded here.
    let hasProgress: Bool

    private var isThisEpisodePlaying: Bool {
        episodePlayer.isCurrentEpisode(episode) && episodePlayer.isPlaying
    }

    private var playButtonTitle: String {
        if isThisEpisodePlaying { return "Pausar" }
        return hasProgress ? "Continuar" : "Ouvir"
    }

    var body: some View {
        if episodePlayer.isDownloading(episode) {
            downloadProgressIndicator
        } else {
            Button {
                Task {
                    await episodePlayer.play(episode: episode)
                }
            } label: {
                Label(
                    playButtonTitle,
                    systemImage: isThisEpisodePlaying ? "pause.fill" : "play.fill"
                )
                .font(.subheadline)
                .fontWeight(.semibold)
            }
            .if_iOS26GlassElseBorderedProminent()
        }
    }

    private var downloadProgressIndicator: some View {
        let progress = episodePlayer.downloadProgress[episode.id] ?? 0

        return VStack(spacing: .spacing(.xxxSmall)) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.2), lineWidth: 3)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.primary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                Button {
                    episodePlayer.cancelDownload()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancelar download")
            }
            .frame(width: 32, height: 32)

            Text("\(Int(progress * 100))%")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}

private struct EpisodeDetailPlayerAlerts: View {
    let player: EpisodePlayer

    var body: some View {
        Color.clear
            .alert(
                "Download Grande",
                isPresented: Binding(
                    get: { player.pendingCellularDownload != nil },
                    set: { _ in }
                )
            ) {
                Button("Baixar Mesmo Assim") {
                    Task { await player.confirmCellularDownload() }
                }
                Button("Cancelar", role: .cancel) {
                    player.dismissCellularDownload()
                }
            } message: {
                Text("Você está usando dados móveis e este episódio tem aproximadamente \(player.pendingDownloadSizeMB) MB. Deseja continuar com o download?")
            }
            .alert("Erro", isPresented: Binding(
                get: { player.playerError != nil },
                set: { if !$0 { player.playerError = nil } }
            )) {
                Button("OK") { player.playerError = nil }
            } message: {
                Text(player.playerError ?? "")
            }
    }
}

// MARK: - Weekly Listeners

/// The count only covers this app, so it opens an explanation instead of standing
/// on its own — otherwise it reads as the episode's total audience.
private struct WeeklyListenersButton: View {

    let count: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showInfo = false

    private var fitsOneLine: Bool { dynamicTypeSize <= .large }

    var body: some View {
        Button {
            showInfo = true
        } label: {
            HStack(spacing: .spacing(.xxxSmall)) {
                Image(systemName: "flame.fill")
                // A few points too long for most iPhones, and wrapping leaves half the
                // row empty, so it tightens to one line. Larger text sizes still wrap.
                Text("\(count) pessoas ouviram no app na última semana")
                    .lineLimit(fitsOneLine ? 1 : nil)
                    .allowsTightening(fitsOneLine)
                    .minimumScaleFactor(fitsOneLine ? 0.65 : 1)
                Image(systemName: "info.circle")
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundStyle(.orange)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Mostra de onde vem esse número")
        .alert("Ouvintes no App", isPresented: $showInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Quantas pessoas deram play neste episódio pelo app Medo e Delírio nos últimos 7 dias.\n\nQuem ouviu no Spotify, Apple Podcasts ou em outras plataformas não entra nessa conta, então o público real é bem maior.")
        }
    }
}

// MARK: - Collection Link

private struct EpisodeCollectionLink: View {

    let collection: EpisodeCollection

    @Environment(\.push) private var push

    var body: some View {
        Button {
            push(GeneralNavigationDestination.episodeCollection(collection))
        } label: {
            HStack(spacing: .spacing(.xxxSmall)) {
                Image(systemName: "books.vertical.fill")
                    .foregroundStyle(.secondary)
                Text(collection.title)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
            .fontWeight(.medium)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Coleção \(collection.title)")
    }
}

// MARK: - Liquid Glass Helper

private extension View {

    @ViewBuilder
    func if_iOS26GlassElseBorderedProminent() -> some View {
        self.buttonStyle(.glass)
    }

    @ViewBuilder
    func if_iOS26GlassElsePlain() -> some View {
        self.buttonStyle(.glass)
    }
}

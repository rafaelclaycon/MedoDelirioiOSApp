//
//  MainView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 19/05/22.
//

import LinkPresentation
import os
import SwiftUI

private let logger = os.Logger(subsystem: "com.rafaelschmitt.MedoDelirioBrasilia", category: "MainView")

struct MainView: View {

    @Environment(\.scenePhase) private var scenePhase
    @State private var visitReporter = VisitReporter()
    @Environment(\.horizontalSizeClass) private var hSizeClass
    @Environment(TranscriptDownloadService.self) private var transcriptDownloadService
    @Environment(ChapterDownloadService.self) private var chapterDownloadService
    @Environment(DeepLinkHandler.self) private var deepLinkHandler

    private var tabSelection: Binding<PhoneTab>
    private var padSelection: Binding<PadScreen?>

    @State private var soundsPath = NavigationPath()
    @State private var favoritesPath = NavigationPath()
    @State private var reactionsPath = NavigationPath()
    @State private var authorsPath = NavigationPath()
    @State private var searchTabPath = NavigationPath()
    @State private var foldersPath = NavigationPath()
    @State private var episodesPath = NavigationPath()
    @State private var youPath = NavigationPath()
    @State private var trendsPath = NavigationPath()

    @State private var isShowingSettingsSheet: Bool = false
    @State private var isShowingSupportSheet: Bool = false
    @State private var settingsHelper = SettingsHelper()
    @State private var folderForEditing: UserFolder?
    @State private var updateFolderList: Bool = false
    @State private var currentContentListMode: ContentGridMode = .regular
    @State private var toast: Toast?
    @State private var episodesToast: Toast?
    @State private var floatingOptions: FloatingContentOptions?

    @State private var subviewToOpen: MainViewModalToOpen = .onboarding
    @State private var showingModalView: Bool = false
    @State private var showElectionResults: Bool = false

    // iPad
    @State private var sidebarSelection: SidebarTab = .sounds
    @State private var sidebarFoldersViewModel: SidebarFoldersViewModel
    @State private var authorSortOption: Int = 0
    @State private var authorSortAction: AuthorSortOption = .nameAscending

    // Trends
    @State private var soundIdToGoToFromTrends: String = ""
    @State private var trendsHelper = TrendsHelper()

    // Content Update
    @State private var syncValues = SyncValues()

    // Deep link error
    @State private var showDeepLinkError: Bool = false
    @State private var deepLinkErrorTitle: String = ""
    @State private var deepLinkErrorMessage: String = ""

    // Episodes
    @State private var episodePlayer = EpisodePlayer()
    @State private var episodeFavoritesStore = EpisodeFavoritesStore()
    @State private var episodeProgressStore = EpisodeProgressStore()
    @State private var episodePlayedStore = EpisodePlayedStore()
    @State private var episodeBookmarkStore = EpisodeBookmarkStore()
    @State private var episodeListenStore = EpisodeListenStore()
    @State private var episodesBadgeStore = EpisodesBadgeStore()
    @State private var episodePopularityStore = EpisodePopularityStore()
    @State private var episodeSummaryStore: EpisodeSummaryStore
    @State private var episodeHighlightStore = EpisodeHighlightStore()
    /// Created on first appear, since it needs the stores above.
    @State private var cloudStateSync: CloudStateSync?
    @State private var profileStore = ProfileStore()
    @State private var showNowPlaying = false
    /// Set once the Now Playing bar's share preview is ready; the share sheet shows,
    /// anchored to the bar, while it's non-nil.
    @State private var accessoryShareMetadata: LPLinkMetadata?
    @Namespace private var nowPlayingTransition

    /// Sidebar layout on iPad at regular width, tab bar otherwise — so it switches live
    /// when an iPad enters or leaves Split View. Published to the subtree as
    /// `\.usesSidebarLayout`; the navigation paths are shared `@State`, so pushed screens
    /// survive the switch.
    ///
    /// The idiom check is deliberate: `.sidebarAdaptable` only draws a sidebar on iPad. On
    /// iPhone — including an unfolded iPhone Duo at regular width — it falls back to a
    /// bottom tab bar holding every iPad tab, so the Duo keeps the iPhone layout and gets
    /// its extra room through the size-class-driven grids instead.
    private var usesSidebarLayout: Bool {
        hSizeClass == .regular && UIDevice.deviceType != .iPhone
    }

    /// Now Playing goes full screen whenever the window is wide, whatever the navigation:
    /// at regular width a sheet shrinks to a centered card, on an unfolded iPhone Duo as
    /// much as on iPad. Folding while it's open switches style, so it re-presents.
    private var presentsNowPlayingFullScreen: Bool {
        hSizeClass == .regular
    }

    @State private var contentRepository: ContentRepository
    private let trendsService = TrendsService.shared
    @State private var reactionRepository = ReactionRepository()
    @State private var searchService: SearchService

    private let userFolderRepository: UserFolderRepositoryProtocol

    init(
        tabSelection: Binding<PhoneTab>,
        padSelection: Binding<PadScreen?>,
        contentRepository: ContentRepository,
        userFolderRepository: UserFolderRepositoryProtocol = UserFolderRepository(database: LocalDatabase.shared)
    ) {
        self.tabSelection = tabSelection
        self.padSelection = padSelection
        self.userFolderRepository = userFolderRepository
        self._contentRepository = State(initialValue: contentRepository)
        self._sidebarFoldersViewModel = State(initialValue: SidebarFoldersViewModel(userFolderRepository: userFolderRepository))

        let episodeSummaryStore = EpisodeSummaryStore()
        self._episodeSummaryStore = State(initialValue: episodeSummaryStore)

        self._searchService = State(initialValue:
            SearchService(
                contentRepository: contentRepository,
                authorService: AuthorService(database: LocalDatabase.shared),
                appMemory: AppPersistentMemory.shared,
                userFolderRepository: userFolderRepository,
                userSettings: UserSettings(),
                reactionRepository: ReactionRepository(),
                episodeSummary: { episodeSummaryStore.summary(for: $0) }
            )
        )
    }

    // MARK: - View Body

    var body: some View {
        ZStack {
            if !usesSidebarLayout {
                TabView(selection: tabSelection) {
                    Tab(Shared.TabInfo.name(.sounds), systemImage: Shared.TabInfo.symbol(.sounds), value: .sounds) {
                        NavigationStack(path: $soundsPath) {
                            MainContentView(
                                viewModel: MainContentViewModel(
                                    currentViewMode: .all,
                                    contentSortOption: UserSettings().mainSoundListSoundSortOption(),
                                    authorSortOption: UserSettings().authorSortOption(),
                                    currentContentListMode: $currentContentListMode,
                                    toast: $toast,
                                    floatingOptions: $floatingOptions,
                                    syncValues: syncValues,
                                    contentRepository: contentRepository,
                                    analyticsService: AnalyticsService()
                                ),
                                currentContentListMode: $currentContentListMode,
                                toast: $toast,
                                floatingOptions: $floatingOptions,
                                openSettingsAction: {
                                    isShowingSettingsSheet.toggle()
                                },
                                contentRepository: contentRepository,
                                userFolderRepository: userFolderRepository,
                                bannerRepository: BannerRepository(),
                                analyticsService: AnalyticsService()
                            )
                            .environment(trendsHelper)
                            .environment(settingsHelper)
                            .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                                GeneralRouter(destination: screen, contentRepository: contentRepository)
                            }
                        }
                        .tag(PhoneTab.sounds)
                        .environment(\.push, PushAction { soundsPath.append($0) })
                    }

                    Tab(Shared.TabInfo.name(PhoneTab.reactions), systemImage: Shared.TabInfo.symbol(PhoneTab.reactions), value: .reactions) {
                        NavigationStack(path: $reactionsPath) {
                            ReactionsView(
                                goToFolders: {
                                    selectTab(.sounds, soundsMode: .folders)
                                }
                            )
                            .environment(trendsHelper)
                            .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                                GeneralRouter(destination: screen, contentRepository: contentRepository)
                            }
                        }
                        .tag(PhoneTab.reactions)
                        .environment(\.push, PushAction { reactionsPath.append($0) })
                    }

                    Tab("Episódios", systemImage: "radio", value: .episodes) {
                        episodesTab
                            .tag(PhoneTab.episodes)
                    }
                    .badge(episodesBadgeText)

                    Tab(Shared.TabInfo.name(PhoneTab.you), systemImage: Shared.TabInfo.symbol(PhoneTab.you), value: .you) {
                        youTab
                    }

                    let searchNavStack = NavigationStack(path: $searchTabPath) {
                        StandaloneSearchView(
                            searchService: searchService,
                            trendsService: trendsService,
                            contentRepository: contentRepository,
                            userFolderRepository: userFolderRepository,
                            analyticsService: AnalyticsService()
                        )
                        .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                            GeneralRouter(destination: screen, contentRepository: contentRepository)
                        }
                        .navigationDestination(for: SearchNavigationDestination.self) { screen in
                            switch screen {
                            case .trends:
                                TrendsView(
                                    audienceViewModel: MostSharedByAudienceView.ViewModel(trendsService: trendsService, contentRepository: contentRepository),
                                    tabSelection: tabSelection,
                                    activePadScreen: .constant(.trends)
                                )
                                .environment(trendsHelper)
                                .environment(settingsHelper)
                            }
                        }
                    }
                    .environment(\.push, PushAction { searchTabPath.append($0) })

                    // The `.prominent` tab role is an iOS 27 SDK symbol, so it only
                    // compiles with the Xcode that bundles that SDK.
                    #if compiler(>=6.4)
                    if #available(iOS 27.0, *) {
                        Tab("Buscar", systemImage: "magnifyingglass", value: .search, role: .prominent) {
                            searchNavStack
                        }
                    } else {
                        Tab(value: .search, role: .search) {
                            searchNavStack
                        }
                    }
                    #else
                    Tab(value: .search, role: .search) {
                        searchNavStack
                    }
                    #endif
                }
                .if_tabViewBottomAccessory(
                    isEnabled: episodePlayer.currentEpisode != nil
                ) {
                    NowPlayingAccessoryView(
                        episode: episodePlayer.currentEpisode,
                        player: episodePlayer,
                        onShare: { shareCurrentEpisode() },
                        onGoToEpisode: { goToCurrentEpisode() }
                    )
                    .shareSheet(item: $accessoryShareMetadata) { [LinkMetadataItemSource(metadata: $0)] }
                    .onTapGesture {
                        showNowPlaying = true
                    }
                    .matchedTransitionSource(id: "nowPlaying", in: nowPlayingTransition)
                }
                .tabBarMinimizeBehavior(.onScrollDown)
            } else {
                sidebarLayout
            }
        }
        .environment(\.usesSidebarLayout, usesSidebarLayout)
        .environment(transcriptDownloadService)
        .environment(syncValues)
        .environment(episodePlayer)
        .environment(episodeFavoritesStore)
        .environment(episodeProgressStore)
        .environment(episodePlayedStore)
        .environment(episodeBookmarkStore)
        .environment(episodeListenStore)
        .environment(episodesBadgeStore)
        .environment(episodePopularityStore)
        .environment(episodeSummaryStore)
        .environment(episodeHighlightStore)
        .environment(profileStore)
        // Siri Suggestions. Attached here, on the shared ancestor, so they fire on
        // every device path (both iPhone TabView variants and iPad).
        .onContinueUserActivity(Shared.ActivityTypes.playAndShareSounds) { _ in
            selectTab(.sounds, soundsMode: .all)
        }
        .onContinueUserActivity(Shared.ActivityTypes.viewFavorites) { _ in
            selectTab(.sounds, soundsMode: .favorites)
        }
        .onContinueUserActivity(Shared.ActivityTypes.viewCollections) { _ in
            selectTab(.sounds, soundsMode: .folders)
        }
        .onContinueUserActivity(Shared.ActivityTypes.viewAuthors) { _ in
            selectTab(.sounds, soundsMode: .authors)
        }
        .onContinueUserActivity(Shared.ActivityTypes.viewReactions) { _ in
            selectTab(.reactions)
        }
        .onContinueUserActivity(Shared.ActivityTypes.viewReaction) { activity in
            guard let reactionId = activity.userInfo?["reactionId"] as? String else { return }
            handleDeepLink(.reaction(id: reactionId))
        }
        // Handoff from another device playing an episode.
        .onContinueUserActivity(Shared.ActivityTypes.continueEpisode) { activity in
            continueHandedOffEpisode(activity)
        }
        .onContinueUserActivity(Shared.ActivityTypes.viewLast24HoursTopChart) { _ in
            goToTrends(timeInterval: .last24Hours)
        }
        .onContinueUserActivity(Shared.ActivityTypes.viewLastWeekTopChart) { _ in
            goToTrends(timeInterval: .lastWeek)
        }
        .onContinueUserActivity(Shared.ActivityTypes.viewLastMonthTopChart) { _ in
            goToTrends(timeInterval: .lastMonth)
        }
        .onContinueUserActivity(Shared.ActivityTypes.viewAllTimeTopChart) { _ in
            goToTrends(timeInterval: .allTime)
        }
        .onChange(of: tabSelection.wrappedValue) { _, newTab in
            Breadcrumbs.leave("Tab: \(newTab)")
            if newTab == .episodes {
                episodesBadgeStore.markAsVisited()
            }
            exitContentSelectionMode()
        }
        .onChange(of: sidebarSelection) { _, newSelection in
            Breadcrumbs.leave("Sidebar: \(newSelection)")
            exitContentSelectionMode()
        }
        .onChange(of: episodePlayer.pendingRemoteBookmark) { _, isPending in
            guard isPending else { return }
            showNowPlaying = true
        }
        .onChange(of: episodePlayer.dismissNowPlaying) { _, shouldDismiss in
            guard shouldDismiss else { return }
            showNowPlaying = false
            episodePlayer.dismissNowPlaying = false
        }
        .onChange(of: deepLinkHandler.pendingDeepLink) { _, deepLink in
            guard let deepLink else { return }
            handleDeepLink(deepLink)
        }
        .onReceive(NotificationCenter.default.publisher(for: .didTapPush)) { _ in
            openPendingPush()
        }
        // Pesquisar's "Ver Episódios".
        .onReceive(NotificationCenter.default.publisher(for: .navigateToTab)) { notification in
            guard let tab = notification.userInfo?[NavigateToTabKey.phoneTab] as? PhoneTab else { return }
            selectTab(tab)
        }
        .alert(deepLinkErrorTitle, isPresented: $showDeepLinkError) {
            Button("OK") { }
        } message: {
            Text(deepLinkErrorMessage)
        }
        .onAppear {
            openPendingPush()
            episodePlayer.setSceneActive(scenePhase == .active)
            if scenePhase == .active { visitReporter.appBecameActive() }
            episodePlayer.progressStore = episodeProgressStore
            episodePlayer.bookmarkStore = episodeBookmarkStore
            episodePlayer.listenStore = episodeListenStore
            episodePlayer.playedStore = episodePlayedStore
            episodePlayer.analyticsService = AnalyticsService()
            episodePlayer.chapterDownloadService = chapterDownloadService
            episodeBookmarkStore.analyticsService = AnalyticsService()
            startCloudStateSyncIfNeeded()
            profileStore.start()
            Task {
                await DonationGate.shared.refresh()
            }
            logger.debug("MainView appeared")
            Task { await TrendsUploader.plays.sendNow() }
            Task { await TrendsUploader.shares.sendNow() }
            displayOnboardingIfNeeded()

            Task {
//                if AppPersistentMemory.shared.hasAllowedContentUpdate() {
//                    await contentUpdateService.update()
//                }
                await sendFolderResearchChanges()
            }

            Task {
                try? await EpisodesService.shared.syncEpisodes()
                episodesBadgeStore.recompute()
            }

            if tabSelection.wrappedValue == .episodes {
                episodesBadgeStore.markAsVisited()
            }

            Task {
                await transcriptDownloadService.syncNewTranscriptsIfNeeded()
            }

            // Not gated on any opt-in: the whole catalog's chapters are a couple
            // hundred KB, so every user gets them.
            Task {
                await chapterDownloadService.syncIfNeeded()
            }
        }
        .task {
            await episodeSummaryStore.load()
        }
        .onReceive(NotificationCenter.default.publisher(for: ChapterDownloadService.chaptersDidUpdate)) { _ in
            Task {
                await episodeSummaryStore.load()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            episodePlayer.setSceneActive(newPhase == .active)
            if newPhase == .active {
                visitReporter.appBecameActive()
            } else if newPhase == .background {
                visitReporter.appEnteredBackground()
            }
            // Coming back picks up what other devices changed meanwhile (and anything
            // missed while sync was off in Settings). Leaving sends what changed here,
            // right away rather than scheduled, while the app still gets to run.
            if newPhase == .active {
                cloudStateSync?.requestSync()
                profileStore.sync()
                Task { await TrendsUploader.plays.sendNow() }
                Task { await TrendsUploader.shares.sendNow() }
                Task {
                    await DonationGate.shared.refresh()
                }
            } else if newPhase == .background {
                cloudStateSync?.sync()
                TrendsUploader.plays.appDidEnterBackground()
                TrendsUploader.shares.appDidEnterBackground()
            }
            if newPhase == .active {
                episodesBadgeStore.recompute()

                // `onAppear` above only runs once per launch, which used to mean an app
                // kept in the background for days never saw newly generated chapters.
                Task {
                    await chapterDownloadService.syncIfNeeded(
                        minimumInterval: ChapterDownloadService.minimumCheckInterval
                    )
                }

                // Same reasoning for transcripts, which are likewise generated hours
                // after an episode goes out.
                Task {
                    await transcriptDownloadService.syncNewTranscriptsIfNeeded(
                        minimumInterval: TranscriptDownloadService.minimumCheckInterval
                    )
                }
            }
        }
        .sheet(isPresented: $showingModalView) {
            switch subviewToOpen {
            case .settings:
                SettingsView(apiClient: APIClient.shared)
                    .environment(settingsHelper)
                    .environment(transcriptDownloadService)
                    .environment(episodePopularityStore)
                    .environment(episodeSummaryStore)

            case .onboarding:
                OnboardingView()
                    .interactiveDismissDisabled(!usesSidebarLayout)

            case .retrospective, .whatsNew:
                EmptyView()
            }
        }
        .sheet(item: $folderForEditing) { folder in
            FolderInfoEditingView(
                folder: folder,
                folderRepository: userFolderRepository,
                dismissSheet: {
                    folderForEditing = nil
                    updateFolderList = true
                }
            )
        }
        // Could be removed in the future, but for now using `showingModalView` bugs out on iPad. Shows Onboarding most of the time.
        .sheet(isPresented: $isShowingSettingsSheet) {
            SettingsView(apiClient: APIClient.shared)
                .environment(settingsHelper)
                .environment(transcriptDownloadService)
                .environment(episodePopularityStore)
                .environment(episodeSummaryStore)
        }
        .sheet(isPresented: $isShowingSupportSheet) {
            StandaloneSupportView()
        }
        .sheet(isPresented: $showElectionResults) {
            ElectionResultsView()
        }
        .sheetOrFullScreenCover(isPresented: $showNowPlaying, fullScreen: presentsNowPlayingFullScreen) {
            NowPlayingView(isFullScreen: presentsNowPlayingFullScreen)
                .environment(episodePlayer)
                .environment(episodeSummaryStore)
                .environment(episodeBookmarkStore)
                .environment(transcriptDownloadService)
                .environment(episodeFavoritesStore)
                // Sheet only: zooming into a full-screen cover flashes the background
                // mid-transition (seen on an unfolded iPhone Duo, and on iPad before).
                .if_zoomNavigationTransition(
                    sourceID: "nowPlaying",
                    in: nowPlayingTransition,
                    isEnabled: !presentsNowPlayingFullScreen
                )
        }
        .sheet(isPresented: $episodePlayer.showSupportPrompt, onDismiss: {
            let memory = AppPersistentMemory.shared
            memory.setHasSeenEpisodeSupportPrompt(true)
            memory.setLastSupportPromptDate(Date())
        }) {
            // One screen only: the pitch and the donate buttons together,
            // instead of the old explainer-prompt-then-support two-step.
            StandaloneSupportView(context: .episodeCompleted)
                .onAppear {
                    Task {
                        await AnalyticsService().send(
                            originatingScreen: "SupportPrompt",
                            action: "support_sheet_shown(trigger=episodes)"
                        )
                    }
                }
        }
    }

    // MARK: - Computed

    /// Sidebar layout on iPad and Mac at regular width; see `usesSidebarLayout`.
    /// Its own property because inline it pushed `body` past what the type
    /// checker can handle.
    private var sidebarLayout: some View {
        TabView(selection: $sidebarSelection) {
            Tab(Shared.TabInfo.name(.allSounds), systemImage: Shared.TabInfo.symbol(.allSounds), value: .sounds) {
                NavigationStack(path: $soundsPath) {
                    MainContentView(
                        viewModel: MainContentViewModel(
                            currentViewMode: .all,
                            contentSortOption: UserSettings().mainSoundListSoundSortOption(),
                            authorSortOption: UserSettings().authorSortOption(),
                            currentContentListMode: $currentContentListMode,
                            toast: $toast,
                            floatingOptions: $floatingOptions,
                            syncValues: syncValues,
                            contentRepository: contentRepository,
                            analyticsService: AnalyticsService()
                        ),
                        currentContentListMode: $currentContentListMode,
                        toast: $toast,
                        floatingOptions: $floatingOptions,
                        openSettingsAction: {},
                        contentRepository: contentRepository,
                        userFolderRepository: userFolderRepository,
                        bannerRepository: BannerRepository(),
                        analyticsService: AnalyticsService()
                    )
                    .environment(trendsHelper)
                    .environment(settingsHelper)
                    .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                        GeneralRouter(destination: screen, contentRepository: contentRepository)
                    }
                }
                .environment(\.push, PushAction { soundsPath.append($0) })
            }

            Tab(Shared.TabInfo.name(.favorites), systemImage: Shared.TabInfo.symbol(.favorites), value: .favorites) {
                NavigationStack(path: $favoritesPath) {
                    StandaloneFavoritesView(
                        viewModel: StandaloneFavoritesViewModel(
                            contentSortOption: UserSettings().mainSoundListSoundSortOption(),
                            toast: $toast,
                            floatingOptions: $floatingOptions,
                            contentRepository: contentRepository
                        ),
                        currentContentListMode: $currentContentListMode,
                        openSettingsAction: {},
                        contentRepository: contentRepository,
                        userFolderRepository: userFolderRepository,
                        onFolderCreated: { updateFolderList = true }
                    )
                    .environment(trendsHelper)
                    .environment(settingsHelper)
                    .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                        GeneralRouter(destination: screen, contentRepository: contentRepository)
                    }
                }
                .environment(\.push, PushAction { favoritesPath.append($0) })
            }

            Tab(Shared.TabInfo.name(PadScreen.reactions), systemImage: Shared.TabInfo.symbol(PadScreen.reactions), value: .reactions) {
                NavigationStack(path: $reactionsPath) {
                    ReactionsView(
                        goToFolders: {
                            selectTab(.sounds, soundsMode: .folders)
                        }
                    )
                    .environment(trendsHelper)
                    .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                        GeneralRouter(destination: screen, contentRepository: contentRepository)
                    }
                }
                .environment(\.push, PushAction { reactionsPath.append($0) })
            }

            Tab(Shared.TabInfo.name(.groupedByAuthor), systemImage: Shared.TabInfo.symbol(.groupedByAuthor), value: .authors) {
                NavigationStack(path: $authorsPath) {
                    StandaloneAuthorsView(contentRepository: contentRepository)
                        .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                            GeneralRouter(destination: screen, contentRepository: contentRepository)
                        }
                }
                .environment(\.push, PushAction { authorsPath.append($0) })
            }

            Tab("Episódios", systemImage: "radio", value: .episodes) {
                episodesTab
            }
            .badge(episodesBadgeText)

            // The user and everyone else: Você, plus Tendências without going through
            // Pesquisar.
            TabSection("Ouvintes") {
                Tab(Shared.TabInfo.name(PhoneTab.you), systemImage: Shared.TabInfo.symbol(PhoneTab.you), value: SidebarTab.you) {
                    youTab
                }

                Tab(Shared.TabInfo.name(PadScreen.trends), systemImage: Shared.TabInfo.symbol(PadScreen.trends), value: SidebarTab.trends) {
                    NavigationStack(path: $trendsPath) {
                        TrendsView(
                            audienceViewModel: MostSharedByAudienceView.ViewModel(trendsService: trendsService, contentRepository: contentRepository),
                            tabSelection: tabSelection,
                            activePadScreen: trendsSidebarScreen
                        )
                        .environment(trendsHelper)
                        .environment(settingsHelper)
                        .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                            GeneralRouter(destination: screen, contentRepository: contentRepository)
                        }
                    }
                    .environment(\.push, PushAction { trendsPath.append($0) })
                }
            }

            TabSection("Minhas Pastas") {
                Tab(Shared.TabInfo.name(.allFolders), systemImage: Shared.TabInfo.symbol(.allFolders), value: SidebarTab.allFolders) {
                    NavigationStack(path: $foldersPath) {
                        StandaloneFolderGridView(
                            folderForEditing: $folderForEditing,
                            updateFolderList: $updateFolderList,
                            contentRepository: contentRepository
                        )
                        .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                            GeneralRouter(destination: screen, contentRepository: contentRepository)
                        }
                    }
                    .environment(\.push, PushAction { foldersPath.append($0) })
                }

                switch sidebarFoldersViewModel.state {
                case .loading:
                    Tab(value: SidebarTab.folderStatus) {
                        EmptyView()
                    } label: {
                        ProgressView()
                    }

                case .loaded(let folders):
                    ForEach(folders) { folder in
                        Tab(value: SidebarTab.folder(id: folder.id)) {
                            NavigationStack {
                                FolderDetailView(
                                    viewModel: FolderDetailViewModel(
                                        folder: folder,
                                        contentRepository: contentRepository
                                    ),
                                    folder: folder,
                                    currentContentListMode: $currentContentListMode,
                                    toast: $toast,
                                    floatingOptions: $floatingOptions,
                                    contentRepository: contentRepository
                                )
                            }
                        } label: {
                            Text("\(folder.symbol)   \(folder.name)")
                                .padding()
                        }
                    }

                case .error(_):
                    Tab(value: SidebarTab.folderStatus) {
                        EmptyView()
                    } label: {
                        Text("Erro carregando as pastas.")
                    }
                }
            }
            .sectionActions {
                Button {
                    folderForEditing = UserFolder.newFolder()
                } label: {
                    Label("Nova Pasta", systemImage: "plus")
                        .foregroundColor(.accentColor)
                }
            }

            Tab(value: .search, role: .search) {
                NavigationStack(path: $searchTabPath) {
                    StandaloneSearchView(
                        searchService: searchService,
                        trendsService: trendsService,
                        contentRepository: contentRepository,
                        userFolderRepository: userFolderRepository,
                        analyticsService: AnalyticsService()
                    )
                    .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                        GeneralRouter(destination: screen, contentRepository: contentRepository)
                    }
                    .navigationDestination(for: SearchNavigationDestination.self) { screen in
                        switch screen {
                        case .trends:
                            TrendsView(
                                audienceViewModel: MostSharedByAudienceView.ViewModel(trendsService: trendsService, contentRepository: contentRepository),
                                tabSelection: tabSelection,
                                activePadScreen: trendsSidebarScreen
                            )
                            .environment(trendsHelper)
                            .environment(settingsHelper)
                        }
                    }
                }
                .environment(\.push, PushAction { searchTabPath.append($0) })
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .if_tabViewBottomAccessory(
            isEnabled: episodePlayer.currentEpisode != nil
        ) {
            // No `matchedTransitionSource` here: in the sidebar layout Now
            // Playing presents full screen and the zoom morph from a
            // bottom-bar accessory misbehaves, so this layout uses the
            // standard animation (see `if_zoomNavigationTransition`).
            NowPlayingAccessoryView(
                episode: episodePlayer.currentEpisode,
                player: episodePlayer,
                onShare: { shareCurrentEpisode() },
                onGoToEpisode: { goToCurrentEpisode() }
            )
            .shareSheet(item: $accessoryShareMetadata) { [LinkMetadataItemSource(metadata: $0)] }
            .onTapGesture {
                showNowPlaying = true
            }
            .frame(maxWidth: 700)
        }
        .tabViewSidebarHeader {
            HStack {
                Text("Medo e Delírio")
                    .font(.title)
                    .bold()

                Spacer()
            }
        }
        .tabViewSidebarFooter {
            HStack {
                Button {
                    isShowingSettingsSheet.toggle()
                } label: {
                    Label("Configurações", systemImage: "gearshape")
                }

                Spacer()
            }
            .padding(.top, 30)
        }
        .onAppear {
            Task {
                await sidebarFoldersViewModel.onViewAppeared()
            }
        }
        // The sidebar folder list is driven by sidebarFoldersViewModel, which
        // otherwise only loads in .onAppear. Folder create/edit/delete all flip
        // updateFolderList, so reload the sidebar here too, and reset the flag
        // from this always-alive view: the Todas as Pastas grid resets it only
        // while it's on screen, so a change made from another tab would leave it
        // stuck true and the next change wouldn't re-trigger any reload.
        .onChange(of: updateFolderList) {
            if updateFolderList {
                Task {
                    await sidebarFoldersViewModel.onFoldersChanged()
                    updateFolderList = false
                }
            }
        }
    }

    /// The Episodes tab's content, shared by the tab bar and the sidebar.
    private var episodesTab: some View {
        NavigationStack(path: $episodesPath) {
            EpisodesView()
                .navigationDestination(for: PodcastEpisode.self) { episode in
                    EpisodeDetailView(episode: episode)
                }
                // Collections, and the episodes opened from them.
                .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                    GeneralRouter(destination: screen, contentRepository: contentRepository)
                }
        }
        // Episode toasts that start outside Episodes, like a handoff.
        .topToast($episodesToast)
        .environment(\.push, PushAction { episodesPath.append($0) })
    }

    /// The Você tab's content, shared by the tab bar and the sidebar.
    private var youTab: some View {
        NavigationStack(path: $youPath) {
            YouView(openSettingsAction: {
                isShowingSettingsSheet.toggle()
            })
            .navigationDestination(for: GeneralNavigationDestination.self) { screen in
                GeneralRouter(destination: screen, contentRepository: contentRepository)
            }
        }
        .environment(\.push, PushAction { youPath.append($0) })
    }

    private var episodesBadgeText: Text? {
        switch episodesBadgeStore.badge {
        case .none:
            return nil
        case .count(let n):
            return Text("\(n)")
        }
    }

    // MARK: - Functions

    /// Prepares the share preview for the currently playing episode; setting it shows the
    /// share sheet anchored to the Now Playing bar (`.shareSheet`, not a SwiftUI `.sheet`:
    /// the bar's share menu appears at regular width, where a `UIActivityViewController`
    /// embedded in a sheet renders blank or jumps).
    private func shareCurrentEpisode() {
        guard let episode = episodePlayer.currentEpisode else { return }
        guard let shareURL = URL(string: APIConfig.baseLinkURL + "episodio/\(episode.id)") else { return }
        Task { await AnalyticsService().send(originatingScreen: "NowPlayingAccessory", action: "didTapShare(\(episode.id))") }

        Task { @MainActor in
            let meta = LPLinkMetadata()
            meta.url = shareURL
            meta.title = episode.title

            if let imageURL = episode.imageURL,
               let (data, _) = try? await URLSession.shared.data(from: imageURL),
               let image = UIImage(data: data) {
                meta.imageProvider = NSItemProvider(object: image)
            }

            accessoryShareMetadata = meta
        }
    }

    /// Navigates to the currently playing episode's detail screen on the Episodes tab.
    private func goToCurrentEpisode() {
        guard let episode = episodePlayer.currentEpisode else { return }
        selectTab(.episodes)
        episodesPath.append(episode)
    }

    /// Routes a Trends top-chart Siri Suggestion or a weekly sounds push to the
    /// Trends screen (its own sidebar item, or under the Search tab on the tab bar),
    /// carrying the requested ranking via `TrendsHelper` for the view to apply.
    private func goToTrends(timeInterval: TrendsTimeInterval, soundsMetric: TrendsMetric = .shares) {
        trendsHelper.soundsMetricToGoTo = soundsMetric
        trendsHelper.timeIntervalToGoTo = timeInterval
        if usesSidebarLayout {
            sidebarSelection = .trends
            return
        }
        selectTab(.search)
        if searchTabPath.isEmpty {
            searchTabPath.append(SearchNavigationDestination.trends)
        }
    }

    /// Goes where the last tapped push leads, if `MainView` hasn't been there yet.
    private func openPendingPush() {
        switch PendingPushDestination.take() {
        case .episodes:
            selectTab(.episodes)
        case .reactions:
            selectTab(.reactions)
        case .weeklySounds(let metric):
            // One Trends screen only: another one already open would take the request.
            searchTabPath = NavigationPath()
            goToTrends(timeInterval: .lastWeek, soundsMetric: metric)
        case nil:
            break
        }
    }

    private func handleDeepLink(_ deepLink: DeepLink) {
        deepLinkHandler.pendingDeepLink = nil

        switch deepLink {
        case .reaction(let id):
            selectTab(.reactions)
            Task {
                do {
                    let reaction = try await reactionRepository.reaction(id)
                    reactionsPath.append(GeneralNavigationDestination.reactionDetail(reaction))
                } catch {
                    deepLinkErrorTitle = "Opa! 😅"
                    deepLinkErrorMessage = "Essa reação sumiu! Deve ter ido pra alguma CPI sem avisar. Tente novamente mais tarde."
                    showDeepLinkError = true
                }
            }

        case .episode(let id):
            selectTab(.episodes)
            do {
                guard let episode = try LocalDatabase.shared.podcastEpisode(id: id) else {
                    deepLinkErrorTitle = "Opa! 😅"
                    deepLinkErrorMessage = "Esse episódio saiu correndo e não conseguimos encontrá-lo. Tente novamente mais tarde."
                    showDeepLinkError = true
                    return
                }
                episodesPath.append(episode)
            } catch {
                deepLinkErrorTitle = "Opa! 😅"
                deepLinkErrorMessage = "Esse episódio saiu correndo e não conseguimos encontrá-lo. Tente novamente mais tarde."
                showDeepLinkError = true
            }

        case .electionResults:
            showElectionResults = true
        }
    }

    /// Goes to a tab in whichever layout is showing. Both selections move, so the right
    /// tab is still selected if the window changes layout afterwards.
    ///
    /// On the tab bar, `soundsMode` picks the section inside Vírgulas. The sidebar has
    /// its own item for each section, and its Vírgulas list would otherwise switch to
    /// that section too and stay there.
    private func selectTab(_ tab: PhoneTab, soundsMode: ContentModeOption? = nil) {
        tabSelection.wrappedValue = tab
        if let sidebarTab = SidebarTab(tab, soundsMode: soundsMode) {
            sidebarSelection = sidebarTab
        }
        if let soundsMode, !usesSidebarLayout {
            trendsHelper.contentModeToGoTo = soundsMode
        }
    }

    /// Ends content multi-select when the active tab changes. The list mode and
    /// floating options are shared across every content screen, so without this
    /// a selection started on one tab leaks to the next, where Cancel can't fully
    /// clear it (a stuck bottom bar, or a stuck Cancelar/title). Each screen's view
    /// model clears its own selectionKeeper the next time it enters selection.
    private func exitContentSelectionMode() {
        guard currentContentListMode != .regular || floatingOptions != nil else { return }
        currentContentListMode = .regular
        floatingOptions = nil
    }

    /// Trends sends you to a sound or a reaction by setting a `PadScreen`; this turns
    /// that into a sidebar selection. It reads as Trends, where it's shown.
    private var trendsSidebarScreen: Binding<PadScreen?> {
        Binding(
            get: { .trends },
            set: { screen in
                guard let screen, let sidebarTab = SidebarTab(screen) else { return }
                sidebarSelection = sidebarTab
            }
        )
    }

    private func continueHandedOffEpisode(_ activity: NSUserActivity) {
        guard let payload = EpisodeHandoffPayload(userInfo: activity.userInfo) else {
            logger.error("[Handoff] couldn't read the handed-off episode: \(String(describing: activity.userInfo), privacy: .public)")
            return
        }
        logger.info("[Handoff] continuing \(payload.episodeID, privacy: .public) at \(Int(payload.position))s")

        let continuation = EpisodeHandoffContinuation.resolve(
            payload,
            loadedEpisodeID: episodePlayer.currentEpisode?.id
        ) { id in
            try? LocalDatabase.shared.podcastEpisode(id: id)
        }

        switch continuation {
        case .resume(let position):
            selectTab(.episodes)
            episodePlayer.seek(to: position)
            if !episodePlayer.isPlaying {
                episodePlayer.togglePlayPause()
            }
            showNowPlaying = true

        case .start(let episode, let position):
            // Saved first so the player resumes there, including after a download or
            // the cellular prompt.
            episodeProgressStore.save(episodeID: episode.id, currentTime: position, duration: payload.duration)

            selectTab(.episodes)
            let isDownloaded = FileManager.default.fileExists(atPath: EpisodePlayer.localFileURL(for: episode).path)
            if !isDownloaded {
                // The episode screen shows the download's progress; the toast says why
                // nothing is playing yet. Now Playing opens once the download is done.
                episodesPath.append(episode)
                episodesToast = Toast(message: "Baixando o episódio pra continuar daqui…", type: .wait)
            }

            Task {
                await episodePlayer.play(episode: episode)
                guard episodePlayer.isCurrentEpisode(episode) else { return }
                // On a cold launch the handoff can arrive before `onAppear` hands the
                // player its progress store, so the saved position may have been missed.
                episodePlayer.seek(to: position)
                showNowPlaying = true
            }

        case .episodeNotFound:
            deepLinkErrorTitle = "Opa! 😅"
            deepLinkErrorMessage = "Esse episódio ainda não chegou neste aparelho. Abra Episódios, puxe a lista para baixo para atualizar e tente de novo."
            showDeepLinkError = true
        }
    }

    private func startCloudStateSyncIfNeeded() {
        guard cloudStateSync == nil else { return }
        let sync = CloudStateSync(
            progressStore: episodeProgressStore,
            playedStore: episodePlayedStore,
            favoriteStore: episodeFavoritesStore,
            contentFavoriteStore: ContentFavoritesSyncStore(),
            favoritesBackup: FavoritesBackupStore(),
            deviceRegistry: CloudDeviceRegistry()
        )
        let player = episodePlayer
        sync.isEpisodeActive = { [weak player] episodeID in
            player?.currentEpisode?.id == episodeID
        }
        episodePlayer.cloudSync = sync
        cloudStateSync = sync
        sync.start()
    }

    private func displayOnboardingIfNeeded() {
        if !AppPersistentMemory.shared.hasShownNotificationsOnboarding() {
            subviewToOpen = .onboarding
            showingModalView = true
        }
    }

    private func sendFolderResearchChanges() async {
        do {
            let provider = FolderResearchProvider(
                userSettings: UserSettings(),
                appMemory: AppPersistentMemory.shared,
                localDatabase: LocalDatabase.shared,
                repository: FolderResearchRepository()
            )
            try await provider.sendChanges()
        } catch {
            await AnalyticsService().send(
                originatingScreen: "MainView",
                action: "issueSendingFolderResearchChanges(\(error.localizedDescription))"
            )
        }
    }
}

// MARK: - Preview

#Preview {
    MainView(
        tabSelection: .constant(.sounds),
        padSelection: .constant(.allSounds),
        contentRepository: ContentRepository(database: LocalDatabase.shared)
    )
    .environment(EpisodePlayer())
    .environment(TranscriptDownloadService())
    .environment(ChapterDownloadService())
}

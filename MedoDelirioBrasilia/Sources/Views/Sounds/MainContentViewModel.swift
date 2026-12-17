//
//  MainContentViewModel.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 14/04/24.
//

import SwiftUI

@MainActor
@Observable
final class MainContentViewModel {

    var state: LoadingState<[AnyEquatableMedoContent]> = .loading

    var currentViewMode: ContentModeOption
    var contentSortOption: Int
    var authorSortOption: Int

    private var currentActivity: NSUserActivity?

    // MARK: - Stored Properties

    public var currentContentListMode: Binding<ContentGridMode>
    public var toast: Binding<Toast?>
    public var floatingOptions: Binding<FloatingContentOptions?>
    private let contentRepository: ContentRepositoryProtocol
    private let analyticsService: AnalyticsServiceProtocol

    // MARK: - Computed Properties

    private var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    // MARK: - Content Update

    var contentUpdateService = ContentUpdateService.shared
    private let syncValues: SyncValues

    /// How long the banner's done state stays up before the banner goes away.
    static let longUpdateFinishDuration: Duration = .seconds(2.5)

    /// The finish whose done state already went away, so it doesn't come back.
    private var dismissedLongUpdateFinish: Date?

    /// Stays up until the run ends, past the last file, so the banner never drops out
    /// while the run saves and checks for newer events.
    private var isLongUpdateRunning: Bool {
        contentUpdateService.isUpdating &&
        contentUpdateService.totalUpdateCount >= ContentUpdateService.longUpdateThreshold
    }

    /// Right after a long run gets through everything. Not for one that ended while the app
    /// was away: coming back later shouldn't greet anyone with a finish they didn't watch.
    var isShowingLongUpdateFinish: Bool {
        guard
            !contentUpdateService.isUpdating,
            let finishedAt = contentUpdateService.longUpdateFinishedAt,
            finishedAt != dismissedLongUpdateFinish,
            Date.now.timeIntervalSince(finishedAt) < 5
        else { return false }
        return true
    }

    var displayLongUpdateBanner: Bool {
        isLongUpdateRunning || isShowingLongUpdateFinish
    }

    // MARK: - Initializer

    init(
        currentViewMode: ContentModeOption,
        contentSortOption: Int,
        authorSortOption: Int,
        currentContentListMode: Binding<ContentGridMode>,
        toast: Binding<Toast?>,
        floatingOptions: Binding<FloatingContentOptions?>,
        syncValues: SyncValues,
        contentRepository: ContentRepositoryProtocol,
        analyticsService: AnalyticsServiceProtocol
    ) {
        self.currentViewMode = currentViewMode
        self.contentSortOption = contentSortOption
        self.authorSortOption = authorSortOption
        self.currentContentListMode = currentContentListMode
        self.toast = toast
        self.floatingOptions = floatingOptions
        self.syncValues = syncValues
        self.contentRepository = contentRepository
        self.analyticsService = analyticsService
    }
}

// MARK: - User Actions

extension MainContentViewModel {

    public func onViewDidAppear() async {
        loadContent()
        donateActivity()
        let didUpdate = await contentUpdateService.update()
        loadContent(clearCache: didUpdate)
        
        // Always update sync status to stop the spinner
        syncValues.syncStatus = contentUpdateService.lastUpdateStatus
        
        // Only show toast if there were actual updates, and the banner isn't already saying so.
        if didUpdate, !isShowingLongUpdateFinish {
            let message = syncValues.syncStatus.description
            toast.wrappedValue = Toast(message: message, type: syncValues.syncStatus == .done ? .success : .warning)
        }
    }

    public func onSelectedViewModeChanged() async {
        loadContent()
        donateActivity()
        await fireAnalytics()
    }

    public func onContentSortOptionChanged() {
        loadContent()
    }

    public func onExplicitContentSettingChanged() {
        loadContent()
    }

    public func onContentUpdateRequested() async {
        await updateContent(lastAttempt: AppPersistentMemory.shared.getLastUpdateAttempt())
    }

    public func onScenePhaseChanged(newPhase: ScenePhase) async {
        if newPhase == .active {
            if BackgroundContentSync.consumePendingRefresh() {
                loadContent(clearCache: true)
            }
            if contentUpdateService.lastRunWasInterrupted {
                await resumeInterruptedUpdate()
            } else {
                await warmOpenContentUpdate()
            }
        }
    }

    /// Lets the done state sit for a moment, then fades the banner away.
    public func onLongUpdateFinishShown() async {
        guard let finishedAt = contentUpdateService.longUpdateFinishedAt else { return }
        try? await Task.sleep(for: Self.longUpdateFinishDuration)
        withAnimation(.easeOut(duration: 0.4)) {
            dismissedLongUpdateFinish = finishedAt
        }
    }

    public func onFavoritesChanged() {
        loadContent()
    }

    /// Another device's change arrived, or a backup was restored. Only the Favorites
    /// list shows something different.
    public func onFavoritesChangedExternally() {
        guard currentViewMode == .favorites else { return }
        loadContent()
    }

    /// Donates a Siri Suggestion for the active mode. Folders and Authors modes
    /// donate from their own embedded view models, so only `.all` and `.favorites`
    /// are handled here.
    private func donateActivity() {
        let activityType: String
        let title: String
        switch currentViewMode {
        case .all:
            activityType = Shared.ActivityTypes.playAndShareSounds
            title = "Ver e compartilhar vírgulas"
        case .favorites:
            activityType = Shared.ActivityTypes.viewFavorites
            title = "Ver vírgulas favoritas"
        default:
            return
        }
        currentActivity = UserActivityWaiter.getDonatableActivity(
            withType: activityType,
            andTitle: title,
            persistentIdentifier: activityType
        )
        currentActivity?.becomeCurrent()
    }
}

// MARK: - Internal Functions

extension MainContentViewModel {

    private func loadContent(clearCache: Bool = false) {
        state = .loading

        if clearCache {
            contentRepository.clearCache()
        }

        do {
            let allowSensitive = UserSettings().getShowExplicitContent()
            let sort = SoundSortOption(rawValue: contentSortOption) ?? .dateAddedDescending
            if currentViewMode == .all {
                state = .loaded(try contentRepository.allContent(allowSensitive, sort))
            } else if currentViewMode == .favorites {
                state = .loaded(try contentRepository.favorites(allowSensitive, sort))
            } else if currentViewMode == .songs {
                state = .loaded(try contentRepository.songs(allowSensitive, sort))
            }
        } catch {
            state = .error(error.localizedDescription)
            debugPrint(error)
        }
    }

    private func updateContent(lastAttempt: String) async {
        guard
            CommandLine.arguments.contains("-IGNORE_CONTENT_UPDATE_WAIT") ||
            lastAttempt == "" ||
            (lastAttempt.iso8601withFractionalSeconds?.minutesPassed(1) ?? false)
        else {
            if syncValues.syncStatus == .updating {
                syncValues.syncStatus = .done
            }
            let message = String(format: Shared.Sync.waitMessage, lastAttempt.timeUntil(addingMinutes: 1))
            toast.wrappedValue = Toast(message: message, type: .wait)
            return
        }

        await contentUpdateService.update()
        
        // Always update sync status and show toast for explicit refresh requests, unless the
        // banner's Pronto is already saying so.
        syncValues.syncStatus = contentUpdateService.lastUpdateStatus
        guard !isShowingLongUpdateFinish else { return }
        let message = syncValues.syncStatus.description
        toast.wrappedValue = Toast(message: message, type: syncValues.syncStatus == .done ? .success : .warning)
    }

    /// Warm open means the app was reopened before it left memory.
    private func warmOpenContentUpdate() async {
        guard !isRunningUnitTests else { return }

        let lastUpdateAttempt = AppPersistentMemory.shared.getLastUpdateAttempt()
        guard
            syncValues.syncStatus != .updating,
            let date = lastUpdateAttempt.iso8601withFractionalSeconds,
            date.minutesPassed(60)
        else { return }

        await updateContent(lastAttempt: lastUpdateAttempt)
    }

    /// Picks an interrupted run back up as soon as the app is visible again, skipping the
    /// warm-open time gates — the user (or system) stopped a background continuation
    /// midway, so the remaining events shouldn't wait out a throttling window.
    private func resumeInterruptedUpdate() async {
        let didUpdate = await contentUpdateService.update()
        loadContent(clearCache: didUpdate)
        syncValues.syncStatus = contentUpdateService.lastUpdateStatus
    }

    private func fireAnalytics() async {
        let screen = "MainContentView"
        if currentViewMode == .favorites {
            await analyticsService.send(originatingScreen: screen, action: "didViewFavoritesTab")
        } else if currentViewMode == .songs {
            await analyticsService.send(originatingScreen: screen, action: "didViewSongsTab")
        } else if currentViewMode == .folders {
            await analyticsService.send(originatingScreen: screen, action: "didViewFoldersTab")
        } else if currentViewMode == .authors {
            await analyticsService.send(originatingScreen: screen, action: "didViewAuthorsTab")
        }
    }
}

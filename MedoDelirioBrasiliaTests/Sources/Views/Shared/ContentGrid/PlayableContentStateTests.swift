//
//  PlayableContentStateTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 04/01/26.
//

import Testing
@testable import MedoDelirio
import SwiftUI

struct PlayableContentStateTests {

    @Test func loadFavorites_whenRepositoryHasFavorites_shouldPopulateFavoritesKeeper() async throws {
        let repo = FakeContentRepository()
        repo.fakeFavorites = [
            Favorite(contentId: "sound-1", dateAdded: Date()),
            Favorite(contentId: "sound-2", dateAdded: Date())
        ]

        let sut = await PlayableContentState(
            contentRepository: repo,
            contentFileManager: FakeContentFileManager(),
            analyticsService: FakeAnalyticsService(),
            screen: .mainContentView,
            toast: .constant(nil)
        )

        #expect(await sut.favoritesKeeper.count == 2)
        #expect(await sut.favoritesKeeper.contains("sound-1"))
        #expect(await sut.favoritesKeeper.contains("sound-2"))
    }

    @Test func toggleFavorite_whenNotFavorited_shouldAddToFavorites() async throws {
        let repo = FakeContentRepository()

        let sut = await PlayableContentState(
            contentRepository: repo,
            contentFileManager: FakeContentFileManager(),
            analyticsService: FakeAnalyticsService(),
            screen: .mainContentView,
            toast: .constant(nil)
        )

        await sut.toggleFavorite("sound-1")

        #expect(await sut.favoritesKeeper.contains("sound-1"))
    }

    @Test func toggleFavorite_whenAlreadyFavorited_shouldRemoveFromFavorites() async throws {
        let repo = FakeContentRepository()
        repo.fakeFavorites = [Favorite(contentId: "sound-1", dateAdded: Date())]

        let sut = await PlayableContentState(
            contentRepository: repo,
            contentFileManager: FakeContentFileManager(),
            analyticsService: FakeAnalyticsService(),
            screen: .mainContentView,
            toast: .constant(nil)
        )

        await sut.toggleFavorite("sound-1")

        #expect(await sut.favoritesKeeper.contains("sound-1") == false)
    }

    @Test func openShareAsVideoModal_shouldSetActiveSheet() async throws {
        let sut = await PlayableContentState(
            contentRepository: FakeContentRepository(),
            contentFileManager: FakeContentFileManager(),
            analyticsService: FakeAnalyticsService(),
            screen: .mainContentView,
            toast: .constant(nil)
        )

        let content = AnyEquatableMedoContent(Sound(title: "Test Sound"))
        await sut.openShareAsVideoModal(for: content)

        let activeSheet = await sut.activeSheet
        #expect(activeSheet != nil)
        if case .shareAsVideo(let sheetContent) = activeSheet {
            #expect(sheetContent.id == content.id)
        } else {
            Issue.record("Expected shareAsVideo sheet")
        }
    }

    @Test func addToFolder_shouldSetActiveSheetAndSelectedContent() async throws {
        let sut = await PlayableContentState(
            contentRepository: FakeContentRepository(),
            contentFileManager: FakeContentFileManager(),
            analyticsService: FakeAnalyticsService(),
            screen: .mainContentView,
            toast: .constant(nil)
        )

        let content = AnyEquatableMedoContent(Sound(title: "Test Sound"))
        await sut.addToFolder(content)

        let selectedMultiple = await sut.selectedContentMultiple
        #expect(selectedMultiple?.count == 1)
        #expect(selectedMultiple?.first?.id == content.id)

        let activeSheet = await sut.activeSheet
        if case .addToFolder(let contents) = activeSheet {
            #expect(contents.count == 1)
        } else {
            Issue.record("Expected addToFolder sheet")
        }
    }

    @Test func showDetails_shouldSetActiveSheetAndSelectedContent() async throws {
        let sut = await PlayableContentState(
            contentRepository: FakeContentRepository(),
            contentFileManager: FakeContentFileManager(),
            analyticsService: FakeAnalyticsService(),
            screen: .mainContentView,
            toast: .constant(nil)
        )

        let content = AnyEquatableMedoContent(Sound(title: "Test Sound"))
        await sut.showDetails(for: content)

        let selected = await sut.selectedContent
        #expect(selected?.id == content.id)

        let activeSheet = await sut.activeSheet
        if case .contentDetail(let sheetContent) = activeSheet {
            #expect(sheetContent.id == content.id)
        } else {
            Issue.record("Expected contentDetail sheet")
        }
    }

    // MARK: - Usage events

    @MainActor
    private func makeSUT(
        favorites: [Favorite] = [], analytics: FakeAnalyticsService
    ) -> PlayableContentState {
        let repo = FakeContentRepository()
        repo.fakeFavorites = favorites
        return PlayableContentState(
            contentRepository: repo,
            contentFileManager: FakeContentFileManager(),
            analyticsService: analytics,
            screen: .mainContentView,
            toast: .constant(nil)
        )
    }

    /// Events go out in their own task.
    @MainActor
    private func letTasksRun() async {
        for _ in 0..<20 { await Task.yield() }
    }

    @MainActor
    @Test func toggleFavorite_whenAdding_shouldSendAnEventWithoutTheSound() async {
        let analytics = FakeAnalyticsService()

        makeSUT(analytics: analytics).toggleFavorite("sound-1")
        await letTasksRun()

        #expect(analytics.sentEvents.map(\.action) == ["didAddSoundToFavorites"])
        #expect(analytics.sentEvents.map(\.originatingScreen) == ["MainContentView"])
    }

    @MainActor
    @Test func toggleFavorite_whenRemovingOrPartOfSelection_shouldNotSendAnEvent() async {
        let analytics = FakeAnalyticsService()
        let sut = makeSUT(favorites: [Favorite(contentId: "sound-1", dateAdded: Date())], analytics: analytics)

        sut.toggleFavorite("sound-1")
        sut.toggleFavorite("sound-2", isPartOfSelection: true)
        await letTasksRun()

        #expect(sut.favoritesKeeper == ["sound-2"])
        #expect(analytics.sentEvents.isEmpty)
    }

    @MainActor
    @Test(arguments: [
        (["1"], WordPluralization.singular, "didAddSoundToFolder"),
        (["1", "2", "3"], WordPluralization.plural, "didAddManySoundsToFolder(3)"),
    ])
    func addedToFolder_shouldSendAnEventWithoutTheFoldersName(
        ids: [String], pluralization: WordPluralization, action: String
    ) async {
        let analytics = FakeAnalyticsService()
        let sut = makeSUT(analytics: analytics)
        sut.selectedContentMultiple = ids.map { AnyEquatableMedoContent(Sound(id: $0, title: $0)) }

        await sut.onAddedContentToFolderSuccessfully(folderName: "🎉 Festa", pluralization: pluralization)

        #expect(analytics.sentEvents.map(\.action) == [action])
        #expect(analytics.sentEvents.map(\.originatingScreen) == ["MainContentView"])
    }

    // MARK: - Helpers (sheets, author, share, redownload)

    @MainActor
    private final class ToastBox {
        var toast: Toast?
        var binding: Binding<Toast?> {
            Binding(get: { self.toast }, set: { self.toast = $0 })
        }
    }

    @MainActor
    private func makeState(
        repo: FakeContentRepository = FakeContentRepository(),
        fileManager: FakeContentFileManager = FakeContentFileManager(),
        analytics: FakeAnalyticsService = FakeAnalyticsService(),
        toast: Binding<Toast?> = .constant(nil)
    ) -> PlayableContentState {
        PlayableContentState(
            contentRepository: repo,
            contentFileManager: fileManager,
            analyticsService: analytics,
            screen: .mainContentView,
            toast: toast
        )
    }

    // MARK: - showAuthor

    @MainActor
    @Test func showAuthor_whenFound_setsAuthorToOpen() {
        let repo = FakeContentRepository()
        repo.authorToReturn = Author(id: "a1", name: "Autor")
        let sut = makeState(repo: repo)

        sut.showAuthor(withId: "a1")

        #expect(sut.authorToOpen?.id == "a1")
    }

    @MainActor
    @Test func showAuthor_whenNotFound_leavesAuthorToOpenNil() {
        let sut = makeState() // fake returns no author

        sut.showAuthor(withId: "missing")

        #expect(sut.authorToOpen == nil)
    }

    // MARK: - typeForShareAsVideo

    @MainActor
    @Test func typeForShareAsVideo_withNoSelection_isVideoFromSound() {
        #expect(makeState().typeForShareAsVideo() == .videoFromSound)
    }

    @MainActor
    @Test func typeForShareAsVideo_withSoundSelected_isVideoFromSound() {
        let sut = makeState()
        sut.selectedContent = AnyEquatableMedoContent(Sound(id: "s", title: "Som"))

        #expect(sut.typeForShareAsVideo() == .videoFromSound)
    }

    @MainActor
    @Test func typeForShareAsVideo_withSongSelected_isVideoFromSong() {
        let sut = makeState()
        sut.selectedContent = AnyEquatableMedoContent(Song(id: "s", title: "Música", genreId: "g1", genreName: "Genre"))

        #expect(sut.typeForShareAsVideo() == .videoFromSong)
    }

    // MARK: - shareRequest(for:)

    @MainActor
    @Test func shareRequest_yieldsPendingShareOnlyForTheMatchingContent() {
        let sut = makeState()
        sut.pendingShare = ShareRequest(items: [], onComplete: { _, _ in })
        sut.pendingShareContentId = "match"

        #expect(sut.shareRequest(for: "match").wrappedValue != nil)
        #expect(sut.shareRequest(for: "other").wrappedValue == nil)
    }

    @MainActor
    @Test func shareRequest_settingNilClearsThePendingShare() {
        let sut = makeState()
        sut.pendingShare = ShareRequest(items: [], onComplete: { _, _ in })
        sut.pendingShareContentId = "match"

        sut.shareRequest(for: "match").wrappedValue = nil

        #expect(sut.pendingShare == nil)
        #expect(sut.pendingShareContentId == nil)
    }

    // MARK: - onDidExitShareAsVideoSheet

    @MainActor
    @Test func onDidExitShareAsVideoSheet_withNoResult_doesNothing() {
        let box = ToastBox()
        let sut = makeState(toast: box.binding) // default result has an empty filepath

        sut.onDidExitShareAsVideoSheet()

        #expect(box.toast == nil)
    }

    @MainActor
    @Test func onDidExitShareAsVideoSheet_afterSavingAsVideo_showsToastAndResetsResult() {
        let box = ToastBox()
        let sut = makeState(toast: box.binding)
        sut.shareAsVideoResult = ShareAsVideoResult(
            videoFilepath: "/tmp/video.mp4",
            contentId: "c1",
            exportMethod: .saveAsVideo
        )

        sut.onDidExitShareAsVideoSheet()

        #expect(box.toast != nil)
        #expect(sut.shareAsVideoResult.videoFilepath.isEmpty) // reset to avoid reprocessing
    }

    // MARK: - Redownload

    @MainActor
    @Test func redownloadContent_onSuccess_downloadsAndShowsToast() async {
        let box = ToastBox()
        let fileManager = FakeContentFileManager()
        let sut = makeState(fileManager: fileManager, toast: box.binding)

        sut.redownloadContent(withId: "s1", ofType: .sound)
        await letTasksRun()

        #expect(fileManager.downloadedSoundIds == ["s1"])
        #expect(box.toast != nil)
        #expect(sut.alertState == nil)
    }

    @MainActor
    @Test func redownloadContent_whenDownloadFails_showsTheErrorAlert() async {
        let box = ToastBox()
        let fileManager = FakeContentFileManager()
        fileManager.failingDownloadIds = ["s1"]
        let sut = makeState(fileManager: fileManager, toast: box.binding)

        sut.redownloadContent(withId: "s1", ofType: .sound)
        await letTasksRun()

        #expect(box.toast == nil)
        #expect(sut.alertState?.id == PlayableContentAlert.unableToRedownloadContent.id)
    }
}

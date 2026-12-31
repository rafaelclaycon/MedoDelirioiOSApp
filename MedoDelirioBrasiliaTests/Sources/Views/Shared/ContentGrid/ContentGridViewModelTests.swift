//
//  ContentGridViewModelTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 16/04/25.
//

import Testing
@testable import MedoDelirio
import SwiftUI

struct ContentGridViewModelTests {

    @Test func whenMultiSelectModeSelected_shouldEnterIt() async throws {
        var listModeValue: ContentGridMode = .regular
        let listMode = Binding<ContentGridMode>(
            get: { listModeValue },
            set: { listModeValue = $0 }
        )

        let sut = await ContentGridViewModel(
            contentRepository: FakeContentRepository(),
            userFolderRepository: FakeUserFolderRepository(),
            contentFileManager: FakeContentFileManager(),
            screen: .mainContentView,
            menuOptions: [],
            currentListMode: listMode,
            toast: .constant(nil),
            floatingOptions: .constant(nil),
            analyticsService: FakeAnalyticsService()
        )

        await sut.onEnterMultiSelectModeSelected(loadedContent: [], isFavoritesOnlyView: false)

        #expect(listModeValue == .selection)
        #expect(await sut.currentListMode.wrappedValue == .selection)
    }

    @Test func playable_shouldProvideAccessToFavoritesKeeper() async throws {
        var listModeValue: ContentGridMode = .regular
        let listMode = Binding<ContentGridMode>(
            get: { listModeValue },
            set: { listModeValue = $0 }
        )

        let sut = await ContentGridViewModel(
            contentRepository: FakeContentRepository(),
            userFolderRepository: FakeUserFolderRepository(),
            contentFileManager: FakeContentFileManager(),
            screen: .mainContentView,
            menuOptions: [],
            currentListMode: listMode,
            toast: .constant(nil),
            floatingOptions: .constant(nil),
            analyticsService: FakeAnalyticsService()
        )

        // Verify favoritesKeeper is accessible via composition
        #expect(await sut.favoritesKeeper.isEmpty)
        #expect(await sut.playable.favoritesKeeper.isEmpty)
    }

    @MainActor
    @Test func removingManyFromFolder_shouldNotSendTheFoldersName() async throws {
        let analytics = FakeAnalyticsService()
        let sut = ContentGridViewModel(
            contentRepository: FakeContentRepository(),
            userFolderRepository: FakeUserFolderRepository(),
            contentFileManager: FakeContentFileManager(),
            screen: .folderDetailView,
            menuOptions: [],
            currentListMode: .constant(.selection),
            toast: .constant(nil),
            floatingOptions: .constant(nil),
            refreshAction: {},
            insideFolder: UserFolder(symbol: "🎉", name: "Festa", backgroundColor: "pastelBabyBlue"),
            analyticsService: analytics
        )
        sut.selectionKeeper = ["1", "2"]

        await sut.onRemoveMultipleContentSelected()

        #expect(analytics.sentEvents.map(\.originatingScreen) == ["FolderDetailView"])
        #expect(analytics.sentEvents.map(\.action) == ["didRemoveManySoundsFromFolder(2)"])
    }

    // MARK: - Test Harness

    /// Reference box so `Binding`s the view model mutates stay observable from the test.
    @MainActor
    private final class Harness {
        let content = FakeContentRepository()
        let folders = FakeUserFolderRepository()
        let analytics = FakeAnalyticsService()

        var listMode: ContentGridMode = .regular
        var toast: Toast?
        var floating: FloatingContentOptions?
        var refreshCount = 0

        var listModeBinding: Binding<ContentGridMode> {
            Binding(get: { self.listMode }, set: { self.listMode = $0 })
        }
        var toastBinding: Binding<Toast?> {
            Binding(get: { self.toast }, set: { self.toast = $0 })
        }
        var floatingBinding: Binding<FloatingContentOptions?> {
            Binding(get: { self.floating }, set: { self.floating = $0 })
        }
    }

    private struct TestError: Error {}

    @MainActor
    private func makeSUT(
        _ harness: Harness,
        screen: ContentGridScreen = .mainContentView,
        initialMode: ContentGridMode = .regular,
        folder: UserFolder? = nil,
        withRefreshAction: Bool = false
    ) -> ContentGridViewModel {
        harness.listMode = initialMode
        return ContentGridViewModel(
            contentRepository: harness.content,
            userFolderRepository: harness.folders,
            contentFileManager: FakeContentFileManager(),
            screen: screen,
            menuOptions: [],
            currentListMode: harness.listModeBinding,
            toast: harness.toastBinding,
            floatingOptions: harness.floatingBinding,
            refreshAction: withRefreshAction ? { harness.refreshCount += 1 } : nil,
            insideFolder: folder,
            analyticsService: harness.analytics
        )
    }

    private func sound(_ id: String) -> AnyEquatableMedoContent {
        AnyEquatableMedoContent(Sound(id: id, title: "Sound \(id)"))
    }

    // MARK: - Selection Toggling

    @MainActor
    @Test func onContentSelected_inSelectionMode_selectsAnUnselectedItem() {
        let h = Harness()
        let sut = makeSUT(h, initialMode: .selection)

        sut.onContentSelected(sound("a"), loadedContent: [])

        #expect(sut.selectionKeeper == ["a"])
    }

    @MainActor
    @Test func onContentSelected_inSelectionMode_deselectsAnAlreadySelectedItem() {
        let h = Harness()
        let sut = makeSUT(h, initialMode: .selection)
        sut.selectionKeeper = ["a"]

        sut.onContentSelected(sound("a"), loadedContent: [])

        #expect(sut.selectionKeeper.isEmpty)
    }

    // MARK: - allSelectedAreFavorites

    @MainActor
    @Test func allSelectedAreFavorites_isFalseWhenNothingSelected() {
        let h = Harness()
        let sut = makeSUT(h)
        sut.favoritesKeeper = ["a", "b"]

        #expect(sut.allSelectedAreFavorites() == false)
    }

    @MainActor
    @Test func allSelectedAreFavorites_isTrueWhenEverySelectedItemIsAFavorite() {
        let h = Harness()
        let sut = makeSUT(h)
        sut.favoritesKeeper = ["a", "b", "c"]
        sut.selectionKeeper = ["a", "b"]

        #expect(sut.allSelectedAreFavorites() == true)
    }

    @MainActor
    @Test func allSelectedAreFavorites_isFalseWhenASelectedItemIsNotAFavorite() {
        let h = Harness()
        let sut = makeSUT(h)
        sut.favoritesKeeper = ["a"]
        sut.selectionKeeper = ["a", "b"]

        #expect(sut.allSelectedAreFavorites() == false)
    }

    // MARK: - Enter / Exit Multi-Select

    @MainActor
    @Test func onEnterMultiSelectMode_hidesTabBarAndInstallsDisabledFloatingOptions() {
        let h = Harness()
        let sut = makeSUT(h, initialMode: .regular)

        sut.onEnterMultiSelectModeSelected(loadedContent: [], isFavoritesOnlyView: false)

        #expect(sut.tabBarVisibility == .hidden)
        #expect(h.floating != nil)
        #expect(h.floating?.areButtonsEnabled == false)
        #expect(h.listMode == .selection)
    }

    @MainActor
    @Test func onEnterMultiSelectMode_clearsAStaleSelectionKeeper() {
        let h = Harness()
        let sut = makeSUT(h, initialMode: .regular)
        // Selection can be exited from outside this view model (e.g. ending
        // multi-select on a tab change), which bypasses stopSelecting and would
        // otherwise leave these items behind. Entering again must start clean.
        sut.selectionKeeper = ["a", "b"]

        sut.onEnterMultiSelectModeSelected(loadedContent: [], isFavoritesOnlyView: false)

        #expect(sut.selectionKeeper.isEmpty)
        #expect(h.listMode == .selection)
    }

    @MainActor
    @Test func onExitMultiSelectMode_clearsSelectionAndFloatingOptions() {
        let h = Harness()
        let sut = makeSUT(h, initialMode: .regular)
        sut.onEnterMultiSelectModeSelected(loadedContent: [], isFavoritesOnlyView: false)
        sut.selectionKeeper = ["a", "b"]

        sut.onExitMultiSelectModeSelected()

        #expect(h.listMode == .regular)
        #expect(sut.selectionKeeper.isEmpty)
        #expect(h.floating == nil)
        #expect(sut.tabBarVisibility == .automatic)
    }

    @MainActor
    @Test func onItemSelectionChanged_enablesButtonsOnlyWhenSomethingIsSelected() {
        let h = Harness()
        let sut = makeSUT(h, initialMode: .regular)
        sut.onEnterMultiSelectModeSelected(loadedContent: [], isFavoritesOnlyView: false)

        sut.onItemSelectionChanged()
        #expect(h.floating?.areButtonsEnabled == false)

        sut.selectionKeeper = ["a"]
        sut.onItemSelectionChanged()
        #expect(h.floating?.areButtonsEnabled == true)
    }

    // MARK: - Add / Remove From Folder (UI state)

    @MainActor
    @Test func onAddManyToFolder_opensTheAddToFolderSheetWithTheSelectedContent() {
        let h = Harness()
        let sut = makeSUT(h, initialMode: .selection)
        let loaded = [sound("a"), sound("b"), sound("c")]
        sut.selectionKeeper = ["a", "c"]

        sut.onAddRemoveManyFromFolderSelected(.add, loadedContent: loaded)

        #expect(sut.selectedContentMultiple?.map(\.id) == ["a", "c"])
        guard case .addToFolder(let sheetContent) = sut.activeSheet else {
            Issue.record("Expected the add-to-folder sheet to be active")
            return
        }
        #expect(sheetContent.map(\.id) == ["a", "c"])
    }

    @MainActor
    @Test func onRemoveManyFromFolder_showsTheRemoveMultipleConfirmationAlert() {
        let h = Harness()
        let sut = makeSUT(h, initialMode: .selection)
        sut.selectionKeeper = ["a"]

        sut.onAddRemoveManyFromFolderSelected(.remove, loadedContent: [sound("a")])

        #expect(sut.showAlert)
        #expect(sut.alertType == .removeMultipleContent)
    }

    @MainActor
    @Test func removeFromFolder_selectsTheContentAndShowsTheSingleRemovalAlert() {
        let h = Harness()
        let sut = makeSUT(h)

        sut.removeFromFolder(sound("a"))

        #expect(sut.selectedContentSingle?.id == "a")
        #expect(sut.showAlert)
        #expect(sut.alertType == .removeSingleContent)
    }

    // MARK: - Single Content Removal (repository + refresh)

    @MainActor
    @Test func onRemoveSingleContent_onSuccess_deletesUpdatesHashAndRefreshes() async {
        let h = Harness()
        let sut = makeSUT(h, screen: .folderDetailView, folder: .mockA, withRefreshAction: true)
        sut.selectedContentSingle = sound("a")

        sut.onRemoveSingleContentSelected()

        #expect(h.folders.didCallDeleteUserContent)
        #expect(h.folders.didCallUpdate) // folder hash refreshed for sync
        #expect(h.refreshCount == 1)
        #expect(sut.showAlert == false)
    }

    @MainActor
    @Test func onRemoveSingleContent_whenDeleteFails_showsTheErrorAlert() async {
        let h = Harness()
        h.folders.deleteUserContentError = TestError()
        let sut = makeSUT(h, screen: .folderDetailView, folder: .mockA, withRefreshAction: true)
        sut.selectedContentSingle = sound("a")

        sut.onRemoveSingleContentSelected()

        #expect(sut.showAlert)
        #expect(sut.alertType == .issueRemovingContentFromFolder)
        #expect(h.refreshCount == 0)
    }

    // MARK: - Multiple Content Removal (state)

    @MainActor
    @Test func onRemoveMultipleContent_onSuccess_clearsSelectionAndRefreshes() async {
        let h = Harness()
        let sut = makeSUT(h, screen: .folderDetailView, folder: .mockA, withRefreshAction: true)
        sut.selectionKeeper = ["a", "b"]

        await sut.onRemoveMultipleContentSelected()

        #expect(h.folders.didCallDeleteUserContent)
        #expect(h.folders.didCallUpdate)
        #expect(sut.selectionKeeper.isEmpty)
        #expect(h.refreshCount == 1)
        #expect(h.listMode == .regular)
    }

    @MainActor
    @Test func onRemoveMultipleContent_whenDeleteFails_showsTheErrorAlert() async {
        let h = Harness()
        h.folders.deleteUserContentError = TestError()
        let sut = makeSUT(h, screen: .folderDetailView, folder: .mockA, withRefreshAction: true)
        sut.selectionKeeper = ["a", "b"]

        await sut.onRemoveMultipleContentSelected()

        #expect(sut.showAlert)
        #expect(sut.alertType == .issueRemovingContentFromFolder)
    }

    // MARK: - Added To Folder Feedback

    @MainActor
    @Test func onAddedContentToFolder_singular_setsToastAndSendsSingularAnalytics() async {
        let h = Harness()
        let sut = makeSUT(h, screen: .mainContentView, initialMode: .selection)
        sut.selectionKeeper = ["a"]

        await sut.onAddedContentToFolderSuccessfully(folderName: "Festa", pluralization: .singular)

        #expect(h.toast != nil)
        #expect(h.toast?.type == .success)
        #expect(h.analytics.sentEvents.map(\.action) == ["didAddSoundToFolder"])
        #expect(h.listMode == .regular) // exited selection mode
    }

    @MainActor
    @Test func onAddedContentToFolder_plural_sendsPluralAnalyticsWithCount() async {
        let h = Harness()
        let sut = makeSUT(h, screen: .mainContentView, initialMode: .selection)
        sut.selectionKeeper = ["a", "b", "c"]

        await sut.onAddedContentToFolderSuccessfully(folderName: "Festa", pluralization: .plural)

        #expect(h.analytics.sentEvents.map(\.action) == ["didAddManySoundsToFolder(3)"])
    }

    // MARK: - Favorites (many)

    @MainActor
    @Test func onAddRemoveManyFromFavorites_whenNoneAreFavorites_addsAndSendsAddAnalytics() async {
        let h = Harness()
        let sut = makeSUT(h, screen: .mainContentView, initialMode: .selection)
        sut.selectionKeeper = ["a", "b"]

        await sut.onAddRemoveManyFromFavoritesSelected(isFavoritesOnlyView: false)

        #expect(h.analytics.sentEvents.map(\.action) == ["didAddManySoundsToFavorites(2)"])
        #expect(h.listMode == .regular)
    }

    @MainActor
    @Test func onAddRemoveManyFromFavorites_inFavoritesOnlyView_removesAndRefreshes() async {
        let h = Harness()
        let sut = makeSUT(h, screen: .mainContentView, initialMode: .selection, withRefreshAction: true)
        sut.favoritesKeeper = ["a", "b"]
        sut.selectionKeeper = ["a", "b"]

        await sut.onAddRemoveManyFromFavoritesSelected(isFavoritesOnlyView: true)

        #expect(h.analytics.sentEvents.map(\.action) == ["didRemoveManySoundsFromFavorites(2)"])
        #expect(h.refreshCount == 1)
        #expect(h.listMode == .regular)
    }

    @MainActor
    @Test func onAddRemoveManyFromFavorites_withMixedSelection_keepsAlreadyFavoritedAndAddsTheRest() async throws {
        let h = Harness()
        h.content.fakeFavorites = [Favorite(contentId: "a", dateAdded: Date())]
        let sut = makeSUT(h, screen: .mainContentView, initialMode: .selection)
        sut.favoritesKeeper = ["a"] // "a" is already a favorite, "b" is not.
        sut.selectionKeeper = ["a", "b"]

        await sut.onAddRemoveManyFromFavoritesSelected(isFavoritesOnlyView: false)

        // The add path must favorite "b" without toggling "a" back off.
        #expect(sut.favoritesKeeper == ["a", "b"])
        #expect(Set(try h.content.favorites().map(\.contentId)) == ["a", "b"])
        #expect(h.analytics.sentEvents.map(\.action) == ["didAddManySoundsToFavorites(2)"])
        #expect(h.listMode == .regular)
    }
}

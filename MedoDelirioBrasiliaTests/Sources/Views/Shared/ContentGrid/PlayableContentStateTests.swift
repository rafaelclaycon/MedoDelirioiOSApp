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
}

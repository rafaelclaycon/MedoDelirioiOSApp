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
}

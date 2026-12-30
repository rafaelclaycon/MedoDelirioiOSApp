//
//  FolderGridViewModelTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

@MainActor
struct FolderGridViewModelTests {

    // MARK: - Helpers

    private enum TestError: Error { case boom }

    private func makeSUT(
        folderRepository: FakeUserFolderRepository = FakeUserFolderRepository(),
        userSettings: FakeUserSettings = FakeUserSettings(),
        appMemory: FakeAppPersistentMemory = FakeAppPersistentMemory()
    ) -> FolderGridViewModel {
        FolderGridViewModel(
            userFolderRepository: folderRepository,
            userSettings: userSettings,
            appMemory: appMemory
        )
    }

    private func folder(_ id: String, created: Date?) -> UserFolder {
        UserFolder(
            id: id,
            symbol: "😎",
            name: id,
            backgroundColor: "pastelBabyBlue",
            creationDate: created
        )
    }

    private func loadedIDs(_ sut: FolderGridViewModel) -> [String]? {
        guard case .loaded(let folders) = sut.state else { return nil }
        return folders.map(\.id)
    }

    // MARK: - Loading

    @Test
    func onReload_whenSuccessful_sortsNewestFirstWithUndatedLast() async {
        let repo = FakeUserFolderRepository()
        let old = folder("old", created: Date(timeIntervalSince1970: 1_000))
        let new = folder("new", created: Date(timeIntervalSince1970: 9_000))
        let undated = folder("undated", created: nil)
        repo.foldersToReturn = [old, undated, new]
        let sut = makeSUT(folderRepository: repo)

        await sut.onReloadRequested()

        #expect(loadedIDs(sut) == ["new", "old", "undated"])
    }

    @Test
    func onReload_whenRepositoryThrows_setsErrorState() async {
        let repo = FakeUserFolderRepository()
        repo.allFoldersError = TestError.boom
        let sut = makeSUT(folderRepository: repo)

        await sut.onReloadRequested()

        guard case .error = sut.state else {
            Issue.record("Expected an error state, got \(sut.state)")
            return
        }
    }

    // MARK: - Folder research banner

    @Test
    func onViewAppeared_whenAlreadyJoinedResearch_hidesBanner() async {
        let userSettings = FakeUserSettings()
        userSettings.hasJoinedFolderResearch = true
        let appMemory = FakeAppPersistentMemory()
        appMemory.hasDismissedJoinFolderResearchBanner = nil // would otherwise show
        let sut = makeSUT(userSettings: userSettings, appMemory: appMemory)

        await sut.onViewAppeared()

        #expect(!sut.displayJoinFolderResearchBanner)
    }

    @Test
    func onViewAppeared_whenNotJoinedAndBannerDismissed_hidesBanner() async {
        let appMemory = FakeAppPersistentMemory()
        appMemory.hasDismissedJoinFolderResearchBanner = true
        let sut = makeSUT(appMemory: appMemory)

        await sut.onViewAppeared()

        #expect(!sut.displayJoinFolderResearchBanner)
    }

    @Test
    func onViewAppeared_whenNotJoinedAndBannerNotDismissed_showsBanner() async {
        let appMemory = FakeAppPersistentMemory()
        appMemory.hasDismissedJoinFolderResearchBanner = false
        let sut = makeSUT(appMemory: appMemory)

        await sut.onViewAppeared()

        #expect(sut.displayJoinFolderResearchBanner)
    }

    @Test
    func onViewAppeared_whenNotJoinedAndNeverSawBanner_showsBanner() async {
        let appMemory = FakeAppPersistentMemory()
        appMemory.hasDismissedJoinFolderResearchBanner = nil
        let sut = makeSUT(appMemory: appMemory)

        await sut.onViewAppeared()

        #expect(sut.displayJoinFolderResearchBanner)
    }

    // MARK: - Appearing

    @Test
    func onViewAppeared_loadsContentAndDonatesActivity() async {
        let repo = FakeUserFolderRepository()
        repo.foldersToReturn = [folder("a", created: nil)]
        let sut = makeSUT(folderRepository: repo)

        await sut.onViewAppeared()

        #expect(loadedIDs(sut) == ["a"])
        #expect(repo.didCallAllFolders)
        #expect(sut.currentActivity != nil)
    }
}

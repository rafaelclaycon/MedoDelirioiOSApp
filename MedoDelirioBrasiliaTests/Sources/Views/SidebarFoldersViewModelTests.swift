//
//  SidebarFoldersViewModelTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

@MainActor
struct SidebarFoldersViewModelTests {

    // MARK: - Helpers

    private enum TestError: Error { case boom }

    private func makeSUT(
        repository: FakeUserFolderRepository = FakeUserFolderRepository()
    ) -> SidebarFoldersViewModel {
        SidebarFoldersViewModel(userFolderRepository: repository)
    }

    private func folder(_ id: String) -> UserFolder {
        UserFolder(id: id, symbol: "😎", name: id, backgroundColor: "pastelBabyBlue")
    }

    private func loadedIDs(_ sut: SidebarFoldersViewModel) -> [String]? {
        guard case .loaded(let folders) = sut.state else { return nil }
        return folders.map(\.id)
    }

    // MARK: - Loading

    @Test
    func onViewAppeared_whenSuccessful_loadsFoldersInRepositoryOrder() async {
        let repo = FakeUserFolderRepository()
        repo.foldersToReturn = [folder("a"), folder("b"), folder("c")]
        let sut = makeSUT(repository: repo)

        await sut.onViewAppeared()

        #expect(loadedIDs(sut) == ["a", "b", "c"])
    }

    @Test
    func onViewAppeared_whenRepositoryThrows_setsErrorState() async {
        let repo = FakeUserFolderRepository()
        repo.allFoldersError = TestError.boom
        let sut = makeSUT(repository: repo)

        await sut.onViewAppeared()

        guard case .error = sut.state else {
            Issue.record("Expected an error state, got \(sut.state)")
            return
        }
    }

    // MARK: - Reloading

    @Test
    func onFoldersChanged_reloadsContent() async {
        let repo = FakeUserFolderRepository()
        repo.foldersToReturn = [folder("a")]
        let sut = makeSUT(repository: repo)
        await sut.onViewAppeared()
        #expect(loadedIDs(sut) == ["a"])

        repo.foldersToReturn = [folder("a"), folder("b")]
        await sut.onFoldersChanged()

        #expect(loadedIDs(sut) == ["a", "b"])
    }
}

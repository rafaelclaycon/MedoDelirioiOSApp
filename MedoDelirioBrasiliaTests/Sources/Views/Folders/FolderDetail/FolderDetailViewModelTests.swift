//
//  FolderDetailViewModelTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

@MainActor
struct FolderDetailViewModelTests {

    // MARK: - Helpers

    private enum TestError: Error { case boom }

    private func makeSUT(
        folderId: String = "f1",
        repository: FakeContentRepository = FakeContentRepository()
    ) -> FolderDetailViewModel {
        let folder = UserFolder(
            id: folderId,
            symbol: "😎",
            name: "Favoritas",
            backgroundColor: "pastelBabyBlue"
        )
        return FolderDetailViewModel(folder: folder, contentRepository: repository)
    }

    private func sound(_ id: String) -> AnyEquatableMedoContent {
        AnyEquatableMedoContent(Sound(id: id, title: id))
    }

    private func loadedIDs(_ sut: FolderDetailViewModel) -> [String]? {
        guard case .loaded(let content) = sut.state else { return nil }
        return content.map(\.id)
    }

    // MARK: - Loading

    @Test
    func onViewAppeared_whenSuccessful_setsLoadedState() {
        let repo = FakeContentRepository()
        repo.folderContent = [sound("a"), sound("b")]
        let sut = makeSUT(repository: repo)

        sut.onViewAppeared()

        #expect(loadedIDs(sut) == ["a", "b"])
    }

    @Test
    func onViewAppeared_whenRepositoryThrows_setsErrorState() {
        let repo = FakeContentRepository()
        repo.folderContentError = TestError.boom
        let sut = makeSUT(repository: repo)

        sut.onViewAppeared()

        guard case .error = sut.state else {
            Issue.record("Expected an error state, got \(sut.state)")
            return
        }
    }

    @Test
    func loadContent_passesTheFolderIdAndSortToRepository() {
        let repo = FakeContentRepository()
        let sut = makeSUT(folderId: "folder-42", repository: repo)
        sut.contentSortOption = FolderSoundSortOption.titleAscending.rawValue

        sut.onContentSortOptionChanged()

        #expect(repo.lastFolderContentCall?.folderId == "folder-42")
        #expect(repo.lastFolderContentCall?.sortOrder == .titleAscending)
    }

    @Test
    func loadContent_whenSortRawValueIsInvalid_fallsBackToDateAddedDescending() {
        let repo = FakeContentRepository()
        let sut = makeSUT(repository: repo)
        sut.contentSortOption = 999

        sut.onViewAppeared()

        #expect(repo.lastFolderContentCall?.sortOrder == .dateAddedDescending)
    }

    // MARK: - Content count

    @Test
    func contentCount_whenNotLoaded_isZero() {
        let sut = makeSUT()

        #expect(sut.contentCount == 0)
        #expect(sut.contentCountText == "0 ITENS")
    }

    @Test
    func contentCountText_whenOneItem_isSingular() {
        let repo = FakeContentRepository()
        repo.folderContent = [sound("a")]
        let sut = makeSUT(repository: repo)

        sut.onViewAppeared()

        #expect(sut.contentCount == 1)
        #expect(sut.contentCountText == "1 ITEM")
    }

    @Test
    func contentCountText_whenManyItems_isPlural() {
        let repo = FakeContentRepository()
        repo.folderContent = [sound("a"), sound("b"), sound("c")]
        let sut = makeSUT(repository: repo)

        sut.onViewAppeared()

        #expect(sut.contentCountText == "3 ITENS")
    }

    // MARK: - Reload entry points

    @Test
    func onPulledToRefresh_reloadsContent() {
        let repo = FakeContentRepository()
        repo.folderContent = [sound("a")]
        let sut = makeSUT(repository: repo)
        sut.onViewAppeared()
        #expect(loadedIDs(sut) == ["a"])

        repo.folderContent = [sound("a"), sound("b")]
        sut.onPulledToRefresh()

        #expect(loadedIDs(sut) == ["a", "b"])
    }

    @Test
    func onContentWasRemovedFromFolder_reloadsContent() {
        let repo = FakeContentRepository()
        repo.folderContent = [sound("a"), sound("b")]
        let sut = makeSUT(repository: repo)
        sut.onViewAppeared()
        #expect(sut.contentCount == 2)

        repo.folderContent = [sound("a")]
        sut.onContentWasRemovedFromFolder()

        #expect(loadedIDs(sut) == ["a"])
    }
}

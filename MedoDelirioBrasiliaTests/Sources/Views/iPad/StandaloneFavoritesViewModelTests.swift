//
//  StandaloneFavoritesViewModelTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import SwiftUI
import Testing
@testable import MedoDelirio

@MainActor
struct StandaloneFavoritesViewModelTests {

    // MARK: - Helpers

    private enum TestError: Error { case boom }

    private func makeSUT(
        contentSortOption: Int = SoundSortOption.dateAddedDescending.rawValue,
        repository: FakeContentRepository = FakeContentRepository()
    ) -> StandaloneFavoritesViewModel {
        StandaloneFavoritesViewModel(
            contentSortOption: contentSortOption,
            toast: .constant(nil),
            floatingOptions: .constant(nil),
            contentRepository: repository
        )
    }

    private func sound(_ id: String) -> AnyEquatableMedoContent {
        AnyEquatableMedoContent(Sound(id: id, title: id))
    }

    private func loadedIDs(_ sut: StandaloneFavoritesViewModel) -> [String]? {
        guard case .loaded(let content) = sut.state else { return nil }
        return content.map(\.id)
    }

    // MARK: - Loading

    @Test
    func onViewDidAppear_whenSuccessful_setsLoadedState() {
        let repo = FakeContentRepository()
        repo.favoritesContent = [sound("a"), sound("b")]
        let sut = makeSUT(repository: repo)

        sut.onViewDidAppear()

        #expect(loadedIDs(sut) == ["a", "b"])
    }

    @Test
    func onViewDidAppear_whenRepositoryThrows_setsErrorState() {
        let repo = FakeContentRepository()
        repo.listContentError = TestError.boom
        let sut = makeSUT(repository: repo)

        sut.onViewDidAppear()

        guard case .error = sut.state else {
            Issue.record("Expected an error state, got \(sut.state)")
            return
        }
    }

    @Test
    func loadContent_passesSortDerivedFromRawValue() {
        let repo = FakeContentRepository()
        let sut = makeSUT(contentSortOption: SoundSortOption.titleAscending.rawValue, repository: repo)

        sut.onContentSortOptionChanged()

        #expect(repo.lastFavoritesCall?.sortOrder == .titleAscending)
    }

    @Test
    func loadContent_whenSortRawValueIsInvalid_fallsBackToDateAddedDescending() {
        let repo = FakeContentRepository()
        let sut = makeSUT(contentSortOption: 999, repository: repo)

        sut.onViewDidAppear()

        #expect(repo.lastFavoritesCall?.sortOrder == .dateAddedDescending)
    }

    // MARK: - Reload entry points

    @Test
    func onFavoriteRemoved_reloadsContent() {
        let repo = FakeContentRepository()
        repo.favoritesContent = [sound("a")]
        let sut = makeSUT(repository: repo)
        sut.onViewDidAppear()
        #expect(loadedIDs(sut) == ["a"])

        repo.favoritesContent = [sound("a"), sound("b")]
        sut.onFavoriteRemoved()

        #expect(loadedIDs(sut) == ["a", "b"])
    }

    @Test
    func onFavoritesChangedExternally_reloadsContent() {
        let repo = FakeContentRepository()
        repo.favoritesContent = [sound("a"), sound("b")]
        let sut = makeSUT(repository: repo)
        sut.onViewDidAppear()
        #expect(loadedIDs(sut) == ["a", "b"])

        repo.favoritesContent = [sound("a")]
        sut.onFavoritesChangedExternally()

        #expect(loadedIDs(sut) == ["a"])
    }

    @Test
    func onExplicitContentSettingChanged_reloadsContent() {
        let repo = FakeContentRepository()
        repo.favoritesContent = [sound("a")]
        let sut = makeSUT(repository: repo)
        sut.onViewDidAppear()
        #expect(loadedIDs(sut) == ["a"])

        repo.favoritesContent = []
        sut.onExplicitContentSettingChanged()

        #expect(loadedIDs(sut) == [])
    }
}

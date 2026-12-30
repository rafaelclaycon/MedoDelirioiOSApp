//
//  MainContentViewModelTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 30/12/26.
//

import Testing
@testable import MedoDelirio
import SwiftUI

@MainActor
struct MainContentViewModelTests {

    // MARK: - Helpers

    private struct TestError: Error {}

    private func makeSUT(
        mode: ContentModeOption,
        repo: FakeContentRepository = FakeContentRepository()
    ) -> MainContentViewModel {
        MainContentViewModel(
            currentViewMode: mode,
            contentSortOption: 1,
            authorSortOption: 0,
            currentContentListMode: .constant(.regular),
            toast: .constant(nil),
            floatingOptions: .constant(nil),
            syncValues: SyncValues(),
            contentRepository: repo,
            analyticsService: FakeAnalyticsService()
        )
    }

    private func sound(_ id: String) -> AnyEquatableMedoContent {
        AnyEquatableMedoContent(Sound(id: id, title: "Sound \(id)"))
    }

    private func loadedIds(_ sut: MainContentViewModel) -> [String]? {
        guard case .loaded(let content) = sut.state else { return nil }
        return content.map(\.id)
    }

    // MARK: - loadContent per mode

    @Test func sortChange_inAllMode_loadsAllContent() {
        let repo = FakeContentRepository()
        repo.content = [sound("a"), sound("b")]
        let sut = makeSUT(mode: .all, repo: repo)

        sut.onContentSortOptionChanged()

        #expect(loadedIds(sut) == ["a", "b"])
    }

    @Test func sortChange_inFavoritesMode_loadsFavoritesContent() {
        let repo = FakeContentRepository()
        repo.content = [sound("a")]              // should NOT be used
        repo.favoritesContent = [sound("f1")]
        let sut = makeSUT(mode: .favorites, repo: repo)

        sut.onContentSortOptionChanged()

        #expect(loadedIds(sut) == ["f1"])
    }

    @Test func sortChange_inSongsMode_loadsSongs() {
        let repo = FakeContentRepository()
        repo.songsContent = [sound("s1"), sound("s2")]
        let sut = makeSUT(mode: .songs, repo: repo)

        sut.onContentSortOptionChanged()

        #expect(loadedIds(sut) == ["s1", "s2"])
    }

    @Test func loadContent_whenRepositoryThrows_setsErrorState() {
        let repo = FakeContentRepository()
        repo.listContentError = TestError()
        let sut = makeSUT(mode: .all, repo: repo)

        sut.onContentSortOptionChanged()

        guard case .error = sut.state else {
            Issue.record("Expected an error state")
            return
        }
    }

    // MARK: - Reload entry points

    @Test func onExplicitContentSettingChanged_reloadsContent() {
        let repo = FakeContentRepository()
        repo.content = [sound("a")]
        let sut = makeSUT(mode: .all, repo: repo)

        sut.onExplicitContentSettingChanged()

        #expect(loadedIds(sut) == ["a"])
    }

    @Test func onFavoritesChanged_reloadsContent() {
        let repo = FakeContentRepository()
        repo.favoritesContent = [sound("f1")]
        let sut = makeSUT(mode: .favorites, repo: repo)

        sut.onFavoritesChanged()

        #expect(loadedIds(sut) == ["f1"])
    }

    // MARK: - External favorites change (only the favorites list cares)

    @Test func onFavoritesChangedExternally_inFavoritesMode_reloads() {
        let repo = FakeContentRepository()
        repo.favoritesContent = [sound("f1")]
        let sut = makeSUT(mode: .favorites, repo: repo)

        sut.onFavoritesChangedExternally()

        #expect(loadedIds(sut) == ["f1"])
    }

    @Test func onFavoritesChangedExternally_inOtherMode_doesNotReload() {
        let repo = FakeContentRepository()
        repo.content = [sound("a")]
        let sut = makeSUT(mode: .all, repo: repo) // starts in .loading, never loaded

        sut.onFavoritesChangedExternally()

        #expect(sut.state == .loading) // guard returned early, no reload
    }
}

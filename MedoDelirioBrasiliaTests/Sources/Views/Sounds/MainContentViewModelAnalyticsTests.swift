//
//  MainContentViewModelAnalyticsTests.swift
//  MedoDelirioBrasiliaTests
//

import Testing
@testable import MedoDelirio
import SwiftUI

@MainActor
struct MainContentViewModelAnalyticsTests {

    @Test(arguments: [
        (ContentModeOption.all, "didViewSoundsTab"),
        (.favorites, "didViewFavoritesTab"),
        (.songs, "didViewSongsTab"),
        (.folders, "didViewFoldersTab"),
        (.authors, "didViewAuthorsTab"),
    ])
    func everySection_isReportedWhenShown(mode: ContentModeOption, action: String) async {
        let analytics = FakeAnalyticsService()
        let sut = MainContentViewModel(
            currentViewMode: mode,
            contentSortOption: 1,
            authorSortOption: 0,
            currentContentListMode: .constant(.regular),
            toast: .constant(nil),
            floatingOptions: .constant(nil),
            syncValues: SyncValues(),
            contentRepository: FakeContentRepository(),
            analyticsService: analytics
        )

        await sut.onViewShown()

        #expect(analytics.sentEvents.map(\.action) == [action])
    }
}

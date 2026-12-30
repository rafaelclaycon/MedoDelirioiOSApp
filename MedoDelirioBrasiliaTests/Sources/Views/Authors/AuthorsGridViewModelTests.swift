//
//  AuthorsGridViewModelTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import SwiftUI
import Testing
@testable import MedoDelirio

@MainActor
struct AuthorsGridViewModelTests {

    // MARK: - Helpers

    private enum TestError: Error { case boom }

    private func makeSUT(
        authorService: FakeAuthorService = FakeAuthorService(),
        userSettings: FakeUserSettings = FakeUserSettings(),
        sortOption: Int = AuthorSortOption.nameAscending.rawValue
    ) -> AuthorsGrid.ViewModel {
        AuthorsGrid.ViewModel(
            authorService: authorService,
            userSettings: userSettings,
            sortOption: sortOption
        )
    }

    // MARK: - Loading

    @Test
    func loadContent_whenSuccessful_setsLoadedState() {
        let service = FakeAuthorService()
        service.authorsToReturn = [.bozo, .omarAziz]
        let sut = makeSUT(authorService: service)

        sut.loadContent()

        #expect(sut.state == .loaded([.bozo, .omarAziz]))
    }

    @Test
    func loadContent_whenServiceThrows_setsErrorState() {
        let service = FakeAuthorService()
        service.allAuthorsError = TestError.boom
        let sut = makeSUT(authorService: service)

        sut.loadContent()

        guard case .error = sut.state else {
            Issue.record("Expected an error state, got \(sut.state)")
            return
        }
    }

    @Test
    func loadContent_passesSortOptionDerivedFromRawValue() {
        let service = FakeAuthorService()
        let sut = makeSUT(authorService: service, sortOption: AuthorSortOption.soundCountDescending.rawValue)

        sut.loadContent()

        #expect(service.receivedSortOrder == .soundCountDescending)
    }

    @Test
    func loadContent_whenSortRawValueIsInvalid_fallsBackToNameAscending() {
        let service = FakeAuthorService()
        let sut = makeSUT(authorService: service, sortOption: 999)

        sut.loadContent()

        #expect(service.receivedSortOrder == .nameAscending)
    }

    // MARK: - Sorting

    @Test
    func onAuthorSortingChanged_reloadsAndPersistsSortOption() {
        let service = FakeAuthorService()
        let userSettings = FakeUserSettings()
        let sut = makeSUT(
            authorService: service,
            userSettings: userSettings,
            sortOption: AuthorSortOption.soundCountAscending.rawValue
        )

        sut.onAuthorSortingChanged()

        #expect(service.allAuthorsCallCount == 1)
        #expect(userSettings.savedAuthorSortOption == AuthorSortOption.soundCountAscending.rawValue)
    }

    @Test
    func onAuthorSortingChangedExternally_updatesSortOptionWithoutReloading() {
        let service = FakeAuthorService()
        let sut = makeSUT(authorService: service)

        sut.onAuthorSortingChangedExternally(AuthorSortOption.descriptionLengthDescending.rawValue)

        #expect(sut.sortOption == AuthorSortOption.descriptionLengthDescending.rawValue)
        #expect(service.allAuthorsCallCount == 0)
    }

    // MARK: - Appearance and layout

    @Test
    func onViewAppeared_loadsContentSetsColumnsAndDonatesActivity() {
        let service = FakeAuthorService()
        service.authorsToReturn = [.bozo]
        let sut = makeSUT(authorService: service)

        sut.onViewAppeared(viewWidth: 390, horizontalSizeClass: .compact)

        #expect(sut.state == .loaded([.bozo]))
        #expect(!sut.columns.isEmpty)
        #expect(sut.currentActivity != nil)
    }

    @Test
    func onContainerWidthChanged_updatesColumns() {
        let sut = makeSUT()
        #expect(sut.columns.isEmpty)

        sut.onContainerWidthChanged(newWidth: 800, horizontalSizeClass: .regular)

        #expect(!sut.columns.isEmpty)
    }
}

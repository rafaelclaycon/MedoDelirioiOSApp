//
//  AuthorChoiceTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 01/01/27.
//

import SwiftUI
import Testing
@testable import MedoDelirio

/// Opening an author from a sound that has more than one.
@MainActor
struct AuthorChoiceTests {

    private let alone = AnyEquatableMedoContent(Sound(id: "S", title: "Som", authorId: "A", authorName: "Lula"))
    private let together = AnyEquatableMedoContent(Sound(
        id: "S", title: "Som", authorId: "A", authorName: "Lula", authorIds: ["A", "B"],
        coAuthors: [ContentAuthor(id: "B", name: "Dilma")]
    ))

    // MARK: - Context Menu

    @Test
    func viewAuthor_withOneAuthor_shouldHaveNoSubmenu() {
        #expect(ContextMenuOption.viewAuthor.submenu(alone).isEmpty)
    }

    @Test
    func viewAuthor_withSeveral_shouldOfferEachAndOpenTheChosenOne() throws {
        let submenu = ContextMenuOption.viewAuthor.submenu(together)
        #expect(submenu.map { $0.title(false) } == ["Lula", "Dilma"])

        let repository = FakeContentRepository()
        repository.authorToReturn = Author(id: "B", name: "Dilma")
        let viewModel = ContentGridViewModel(
            contentRepository: repository,
            userFolderRepository: FakeUserFolderRepository(),
            contentFileManager: FakeContentFileManager(),
            screen: .mainContentView,
            menuOptions: [.detailsOptions()],
            currentListMode: .constant(.regular),
            toast: .constant(nil),
            floatingOptions: .constant(nil),
            analyticsService: FakeAnalyticsService()
        )
        let dilma = try #require(submenu.last)
        dilma.action(viewModel, ContextMenuPassthroughData(selectedContent: together, loadedContent: [], isFavoritesOnlyView: false))

        #expect(repository.lastAuthorId == "B")
        #expect(viewModel.authorToOpen?.id == "B")
    }

    @Test
    func otherOptions_shouldHaveNoSubmenu() {
        #expect(ContextMenuOption.viewDetails.submenu(together).isEmpty)
        #expect(ContextMenuOption.shareContent.submenu(together).isEmpty)
    }

    // MARK: - Details

    private func details(
        _ content: AnyEquatableMedoContent,
        onPageOf authorId: String? = nil,
        database: LocalDatabaseProtocol = FakeLocalDatabase(),
        openAuthor: @escaping (Author) -> Void = { _ in }
    ) -> ContentDetailView.ViewModel {
        ContentDetailView.ViewModel(
            content: content,
            openAuthorDetailsAction: openAuthor,
            authorId: authorId,
            openReactionAction: { _ in },
            reactionId: nil,
            dismissAction: {},
            apiClient: FakeAPIClient(),
            database: database
        )
    }

    @Test
    func details_withOneAuthor_shouldOpenItExceptOnItsOwnPage() {
        #expect(details(alone).canOpenAuthor)
        #expect(details(alone).authorsToChooseFrom.isEmpty)
        #expect(!details(alone, onPageOf: "A").canOpenAuthor)
        #expect(details(alone, onPageOf: "A").authorsToChooseFrom.isEmpty)
    }

    @Test
    func details_ofASong_shouldOpenNoAuthor() {
        let song = AnyEquatableMedoContent(Song(title: "Música", genreId: "G", genreName: "Pagode"))
        #expect(!details(song).canOpenAuthor)
        #expect(details(song).authorsToChooseFrom.isEmpty)
    }

    @Test
    func details_withSeveralAuthors_shouldOfferAllButThePageItIsOn() {
        #expect(details(together).authorsToChooseFrom.map(\.id) == ["A", "B"])
        #expect(details(together, onPageOf: "A").authorsToChooseFrom.map(\.id) == ["B"])
        #expect(details(together, onPageOf: "B").authorsToChooseFrom.map(\.id) == ["A"])
        #expect(!details(together).canOpenAuthor)
    }

    @Test
    func details_choosingAnAuthor_shouldOpenThatOne() throws {
        let database = LocalDatabase(filepath: ":memory:")
        try database.migrateIfNeeded()
        try database.insert(author: Author(id: "A", name: "Lula"))
        try database.insert(author: Author(id: "B", name: "Dilma"))
        var opened = [String]()
        let sut = details(together, database: database, openAuthor: { opened.append($0.id) })

        sut.onAuthorSelected(withId: "B")
        sut.onAuthorSelected()

        #expect(opened == ["B", "A"])
    }
}

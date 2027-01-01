//
//  FirstFolderOfferTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 31/12/26.
//

import Testing
import Foundation
@testable import MedoDelirio

// MARK: - Which offer

struct FirstFolderOfferTests {

    private let favorites = (1...20).map { "SOUND-\($0)" }

    private func reaction(_ title: String, _ soundIds: [String]) -> ReactionSoundIds {
        ReactionSoundIds(reactionId: title, title: title, soundIds: soundIds)
    }

    private func theme(of offer: FirstFolderOffer) -> (name: String, contentIds: [String])? {
        guard case .themed(let theme, let contentIds) = offer.kind else { return nil }
        return (theme.suggestion.name, contentIds)
    }

    @Test("Goes with the theme most favorites have, whatever the case of the ids")
    func biggestTheme() throws {
        let offer = FirstFolderOffer(favoriteIds: favorites, reactions: [
            reaction("choque", Array(favorites.prefix(4))),
            reaction("deboche", favorites.prefix(6).map { $0.lowercased() } + ["NOT-A-FAVORITE"]),
            reaction("boteco", Array(favorites.prefix(5)))
        ])

        let theme = try #require(theme(of: offer))
        #expect(theme.name == "Deboche")
        #expect(theme.contentIds == Array(favorites.prefix(6)))
        #expect(offer.favoriteCount == 20)
    }

    @Test("The first theme wins a tie")
    func tie() throws {
        let offer = FirstFolderOffer(favoriteIds: favorites, reactions: [
            reaction("choque", Array(favorites.prefix(4))),
            reaction("deboche", Array(favorites.suffix(4)))
        ])

        #expect(theme(of: offer)?.name == "Choque")
    }

    @Test("Too few favorites in common leads to the simple offer")
    func tooFewMatches() {
        let offer = FirstFolderOffer(favoriteIds: favorites, reactions: [reaction("deboche", Array(favorites.prefix(3)))])

        #expect(offer.kind == .simple)
    }

    @Test("Skips the reaction that is never offered, even when it has the most favorites")
    func neverOffered() {
        let offer = FirstFolderOffer(favoriteIds: favorites, reactions: [
            reaction("LGBT+", favorites),
            reaction("deboche", Array(favorites.prefix(4)))
        ])

        #expect(theme(of: offer)?.name == "Deboche")
    }

    @Test("Every theme makes a folder that can be saved", arguments: [
        "É TETRA!!!", "entusiasmo", "provocação", "o cara", "flavinho desmaio", "discordando", "comunista", "deboche",
        "clássicos", "boteco", "PRESO", "trump", "anistia", "choque", "bozo", "frustração & desânimo", "saudações",
        "virais", "concordando", "sérios", "inglês duvidoso", "ácidos", "sarcásticos", "surpresa", "gringos", "pandemia",
        "vai dar namoro", "jingles", "com palavrões", "lemas", "uma reação nova com um nome bem comprido"
    ])
    func themesAreValid(title: String) throws {
        let theme = try #require(FolderTheme(reactionTitle: title))

        #expect(theme.suggestion.symbol.isSingleEmoji)
        #expect((1...Shared.Folders.maxNameLength).contains(theme.suggestion.name.count))
        #expect(FolderColorFactory.getColors().contains { $0.id == theme.suggestion.backgroundColor })
    }

    @Test("The simple offer has its three folders")
    func simpleSuggestions() {
        #expect(FolderSuggestion.firstFolderOffer.count == 3)
    }
}

// MARK: - Who sees it

@MainActor
struct FirstFolderOfferViewModelTests {

    private let favorites = (1...15).map { "SOUND-\($0)" }
    private let folders = FakeUserFolderRepository()
    private let reactions = FakeReactionRepository()
    private let analytics = FakeAnalyticsService()
    private let memory = AppPersistentMemory(userDefaults: UserDefaults(suiteName: "FirstFolderOffer-\(UUID().uuidString)")!)

    private func makeSUT(
        isICloudBannerShowing: Bool = false,
        isForced: Bool = false,
        reactionsTimeLimit: Duration = .seconds(3)
    ) -> FirstFolderOfferView.ViewModel {
        FirstFolderOfferView.ViewModel(
            folderRepository: folders,
            reactionRepository: reactions,
            analyticsService: analytics,
            appMemory: memory,
            isICloudBannerShowing: { isICloudBannerShowing },
            isForced: { isForced },
            reactionsTimeLimit: reactionsTimeLimit
        )
    }

    private func setTheme() {
        reactions.soundIdsToReturn = [
            ReactionSoundIds(reactionId: "A", title: "deboche", soundIds: Array(favorites.prefix(5)))
        ]
    }

    @Test("Enough favorites and no folders get an offer, reported once and without the theme's name")
    func offers() async {
        setTheme()
        let sut = makeSUT()

        await sut.onFavoritesShown(favorites)
        await sut.onFavoritesShown(favorites + ["SOUND-16"])

        #expect(sut.offer?.favoriteCount == 16)
        #expect(analytics.sentEvents.map(\.action) == ["didViewThemedOffer"])
        #expect(reactions.reactionSoundIdsCallCount == 1)
    }

    @Test("Too few favorites, and nobody asks the server")
    func tooFewFavorites() async {
        let sut = makeSUT()

        await sut.onFavoritesShown(Array(favorites.dropLast()))

        #expect(sut.offer == nil)
        #expect(reactions.reactionSoundIdsCallCount == 0)
    }

    @Test("Someone with a folder doesn't get an offer")
    func hasFolders() async {
        folders.foldersToReturn = [.mockA]
        let sut = makeSUT()

        await sut.onFavoritesShown(favorites)

        #expect(sut.offer == nil)
    }

    @Test("Not on top of the iCloud banner")
    func iCloudBanner() async {
        let sut = makeSUT(isICloudBannerShowing: true)

        await sut.onFavoritesShown(favorites)

        #expect(sut.offer == nil)
    }

    @Test("Closing it is for good")
    func dismissed() async {
        let sut = makeSUT()
        await sut.onFavoritesShown(favorites)
        await sut.onDismissed()
        #expect(sut.offer == nil)

        let later = makeSUT()
        await later.onFavoritesShown(favorites)

        #expect(later.offer == nil)
        #expect(analytics.sentEvents.map(\.action) == ["didViewSimpleOffer", "didDismissSimpleOffer"])
    }

    @Test("A server error leads to the simple offer")
    func serverError() async {
        setTheme()
        reactions.reactionSoundIdsError = URLError(.badServerResponse)
        let sut = makeSUT()

        await sut.onFavoritesShown(favorites)

        #expect(sut.offer?.kind == .simple)
    }

    @Test("So does a server that takes too long")
    func slowServer() async {
        setTheme()
        reactions.reactionSoundIdsDelay = .seconds(30)
        let sut = makeSUT(reactionsTimeLimit: .milliseconds(20))

        await sut.onFavoritesShown(favorites)

        #expect(sut.offer?.kind == .simple)
    }

    @Test("Accepting the theme starts with its favorites selected")
    func acceptTheme() async throws {
        setTheme()
        let sut = makeSUT()
        await sut.onFavoritesShown(favorites)

        await sut.onThemeAccepted()

        let draft = try #require(sut.draft)
        #expect(draft.folder.name == "Deboche")
        #expect(draft.contentIds == Array(favorites.prefix(5)))
        #expect(draft.startsSelected)
    }

    @Test("Creating the folder ends the offer, even if the folder is deleted later")
    func created() async {
        let sut = makeSUT()
        await sut.onFavoritesShown(favorites)
        await sut.onSuggestionPicked(FolderSuggestion.all[0], favoriteIds: favorites)
        #expect(sut.draft?.startsSelected == false)

        await sut.onFolderCreated()

        #expect(sut.offer == nil)
        #expect(memory.hasDismissedFirstFolderOffer())
        #expect(analytics.sentEvents.last?.action == "didCreateFolderSimpleOffer")
    }

    @Test("Dev Options shows it no matter what")
    func forced() async {
        folders.foldersToReturn = [.mockA]
        memory.setHasDismissedFirstFolderOffer(to: true)
        let sut = makeSUT(isICloudBannerShowing: true, isForced: true)

        await sut.onFavoritesShown(["SOUND-1"])

        #expect(sut.offer != nil)
    }
}

// MARK: - Putting it together

@MainActor
struct FirstFolderSheetViewModelTests {

    private let favorites = (1...6).map { AnyEquatableMedoContent(Sound(id: "SOUND-\($0)", title: "Som \($0)")) }

    private func makeSUT(
        startsSelected: Bool = true,
        repository: UserFolderRepositoryProtocol = FakeUserFolderRepository()
    ) -> FirstFolderSheet.ViewModel {
        FirstFolderSheet.ViewModel(
            draft: FirstFolderDraft(
                folder: FolderSuggestion.all[0].makeFolder(),
                contentIds: ["SOUND-4", "SOUND-2", "SOUND-1"],
                startsSelected: startsSelected
            ),
            favorites: favorites,
            folderRepository: repository
        )
    }

    @Test("Creates a real folder with only what's selected inside")
    func creates() async throws {
        let database = FakeLocalDatabase()
        let repository = UserFolderRepository(database: database)
        let sut = makeSUT(repository: repository)
        #expect(sut.options.map(\.id) == ["SOUND-1", "SOUND-2", "SOUND-4"])

        sut.onItemTapped("SOUND-2")
        sut.folder.name = "  Minha Pasta "
        let folder = try #require(sut.onCreateSelected())

        #expect(folder.name == "Minha Pasta")
        #expect(try await repository.allFolders().map(\.id) == [folder.id])
        #expect(try repository.contentExistsInsideUserFolder(withId: folder.id, contentId: "SOUND-1"))
        #expect(try repository.contentExistsInsideUserFolder(withId: folder.id, contentId: "SOUND-4"))
        #expect(try !repository.contentExistsInsideUserFolder(withId: folder.id, contentId: "SOUND-2"))
    }

    @Test("Needs a name and something selected")
    func requirements() {
        let sut = makeSUT(startsSelected: false)
        #expect(!sut.canCreate)
        #expect(sut.onCreateSelected() == nil)

        sut.onItemTapped("SOUND-1")
        #expect(sut.canCreate)
        #expect(sut.createButtonTitle == "Criar com 1 Favorita")

        sut.folder.name = "   "
        #expect(!sut.canCreate)
    }

    @Test("Names stop at the same length as in the folder editor")
    func nameLimit() {
        let sut = makeSUT()

        sut.folder.name = String(repeating: "a", count: 40)
        sut.onNameChanged()

        #expect(sut.folder.name.count == Shared.Folders.maxNameLength)
    }

    @Test("A failure leaves no half-made folder behind")
    func failure() {
        let repository = FakeUserFolderRepository()
        repository.insertError = URLError(.unknown)
        let sut = makeSUT(repository: repository)

        #expect(sut.onCreateSelected() == nil)
        #expect(sut.showSavingError)
        #expect(repository.deletedFolderIds == repository.addedFolders.map(\.id))
        #expect(repository.deletedFolderIds.count == 1)
    }
}

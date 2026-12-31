//
//  UserFolderRepositoryTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 30/12/26.
//

import Testing
import Foundation
@testable import MedoDelirio

struct UserFolderRepositoryTests {

    // MARK: - Helpers

    private func makeSUT(
        folders: [UserFolder] = [],
        folderContents: [UserFolderContent] = []
    ) -> (UserFolderRepository, FakeLocalDatabase) {
        let db = FakeLocalDatabase()
        db.folders = folders
        db.contentInsideFolder = folderContents
        let sut = UserFolderRepository(database: db)
        return (sut, db)
    }

    private func folder(
        id: String = UUID().uuidString,
        symbol: String = "🎉",
        name: String,
        color: String = "pastelBabyBlue",
        changeHash: String = ""
    ) -> UserFolder {
        UserFolder(id: id, symbol: symbol, name: name, backgroundColor: color, changeHash: changeHash)
    }

    // MARK: - allFolders

    @Test("allFolders returns everything in the database")
    func allFolders_returnsSeeded() async throws {
        let (sut, _) = makeSUT(folders: [
            folder(id: "a", name: "A"),
            folder(id: "b", name: "B")
        ])

        let result = try await sut.allFolders()

        #expect(Set(result.map(\.id)) == ["a", "b"])
    }

    // MARK: - Matching by name

    @Test("folders(matchingName:) matches a case- and diacritic-insensitive substring")
    func matchingName_isCaseAndDiacriticInsensitive() {
        let (sut, _) = makeSUT(folders: [
            folder(id: "sj", name: "São João"),
            folder(id: "f", name: "Festa")
        ])

        #expect(sut.folders(matchingName: "sao joao")?.map(\.id) == ["sj"])
    }

    @Test("folders(matchingName:) returns an empty array when nothing matches")
    func matchingName_emptyWhenNoMatch() {
        let (sut, _) = makeSUT(folders: [folder(id: "f", name: "Festa")])

        #expect(sut.folders(matchingName: "zzzzz")?.isEmpty == true)
    }

    // MARK: - Changes made elsewhere

    // Most screens make their own repository, so search's one never hears about their changes.

    @Test("Searching finds a folder added through another repository")
    func matching_seesFolderAddedElsewhere() throws {
        let (sut, db) = makeSUT()

        try UserFolderRepository(database: db).add(folder(id: "f", name: "Festa"))

        #expect(sut.folders(matchingName: "festa")?.map(\.id) == ["f"])
        #expect(sut.folders(fuzzyMatchingName: "festa")?.map(\.item.id) == ["f"])
    }

    @Test("Searching returns the folder's current item count")
    func matching_returnsCurrentContentCount() {
        let (sut, db) = makeSUT(folders: [folder(id: "f", name: "Festa")])

        db.folders[0].contentCount = 2

        #expect(sut.folders(matchingName: "festa")?.first?.contentCount == 2)
        #expect(sut.folders(fuzzyMatchingName: "festa")?.first?.item.contentCount == 2)
    }

    // MARK: - Fuzzy matching

    @Test("folders(fuzzyMatchingName:) returns the folders above the score threshold")
    func fuzzyMatchingName_returnsMatches() {
        let (sut, _) = makeSUT(folders: [
            folder(id: "f1", name: "Festa Junina"),
            folder(id: "f2", name: "Festa de Ano Novo"),
            folder(id: "x", name: "Churrasco")
        ])

        let result = sut.folders(fuzzyMatchingName: "festa")

        #expect(result != nil)
        #expect(Set(result?.map { $0.item.id } ?? []) == ["f1", "f2"])
    }

    @Test("folders(fuzzyMatchingName:) returns nil when nothing scores high enough")
    func fuzzyMatchingName_nilWhenNoMatch() {
        let (sut, _) = makeSUT(folders: [folder(id: "f", name: "Festa")])

        #expect(sut.folders(fuzzyMatchingName: "zzzqwkx") == nil)
    }

    @Test("fuzzy results are sorted by score, highest first")
    func fuzzyMatchingName_sortedByScoreDescending() {
        let (sut, _) = makeSUT(folders: [
            folder(id: "exact", name: "Festa"),
            folder(id: "partial", name: "Festa Junina de São João")
        ])

        let result = sut.folders(fuzzyMatchingName: "festa")

        // Scores must be in non-increasing order.
        let scores = result?.map(\.score) ?? []
        #expect(scores == scores.sorted(by: >))
        // The exact match should not score below the longer, partial one.
        #expect(result?.first?.item.id == "exact")
    }

    // MARK: - add

    @Test("add persists the folder with a computed change hash")
    func add_persistsWithChangeHash() async throws {
        let (sut, _) = makeSUT()
        let newFolder = folder(id: "f1", symbol: "🎉", name: "Festa")

        try sut.add(newFolder)

        let stored = try await sut.allFolders().first { $0.id == "f1" }
        #expect(stored != nil)
        #expect(stored?.changeHash?.isEmpty == false)
        #expect(stored?.changeHash == FolderResearchProvider.hash(newFolder.folderHash([])))
    }

    @Test("a folder added becomes findable by name")
    func add_makesFolderFindableByName() throws {
        let (sut, _) = makeSUT()

        try sut.add(folder(id: "f1", name: "Festa Nova"))

        #expect(sut.folders(matchingName: "festa")?.map(\.id) == ["f1"])
    }

    // MARK: - update

    @Test("update recomputes the change hash from the folder's current contents")
    func update_recomputesChangeHashFromContents() async throws {
        let existing = folder(id: "f1", name: "Festa")
        let (sut, _) = makeSUT(
            folders: [existing],
            folderContents: [UserFolderContent(userFolderId: "f1", contentId: "c1")]
        )

        try sut.update(existing)

        let stored = try await sut.allFolders().first { $0.id == "f1" }
        #expect(stored?.changeHash == existing.folderHash(["c1"]))
    }

    // MARK: - delete

    @Test("delete removes the folder")
    func delete_removesFolder() async throws {
        let (sut, _) = makeSUT(folders: [
            folder(id: "f1", name: "A"),
            folder(id: "f2", name: "B")
        ])

        try sut.delete("f1")

        let remaining = try await sut.allFolders().map(\.id)
        #expect(remaining == ["f2"])
    }

    // MARK: - Folder content

    @Test("contentExistsInsideUserFolder reflects the database")
    func contentExists_reflectsDatabase() throws {
        let (sut, _) = makeSUT(
            folders: [folder(id: "f1", name: "F")],
            folderContents: [UserFolderContent(userFolderId: "f1", contentId: "c1")]
        )

        #expect(try sut.contentExistsInsideUserFolder(withId: "f1", contentId: "c1"))
        #expect(try sut.contentExistsInsideUserFolder(withId: "f1", contentId: "c2") == false)
    }

    @Test("inserting content into a folder makes it exist there")
    func insertContent_thenExists() throws {
        let (sut, _) = makeSUT(folders: [folder(id: "f1", name: "F")])

        try sut.insert(contentId: "c1", intoUserFolder: "f1")

        #expect(try sut.contentExistsInsideUserFolder(withId: "f1", contentId: "c1"))
    }

    @Test("deleting content from a folder removes it")
    func deleteContent_thenGone() throws {
        let (sut, _) = makeSUT(
            folders: [folder(id: "f1", name: "F")],
            folderContents: [UserFolderContent(userFolderId: "f1", contentId: "c1")]
        )

        try sut.deleteUserContentFromFolder(withId: "f1", contentId: "c1")

        #expect(try sut.contentExistsInsideUserFolder(withId: "f1", contentId: "c1") == false)
    }

    // MARK: - addHashToExistingFolders (one-time migration)

    @Test("addHashToExistingFolders gives every folder a non-empty change hash")
    func addHashToExistingFolders_populatesHashes() async throws {
        let (sut, _) = makeSUT(folders: [
            folder(id: "f1", name: "A", changeHash: ""),
            folder(id: "f2", name: "B", changeHash: "")
        ])

        try sut.addHashToExistingFolders()

        let all = try await sut.allFolders()
        #expect(all.count == 2)
        #expect(all.allSatisfy { ($0.changeHash?.isEmpty == false) })
    }
}

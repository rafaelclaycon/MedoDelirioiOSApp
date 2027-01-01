//
//  SoundAuthorsDatabaseTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 01/01/27.
//

import Foundation
import SQLiteMigrationManager
import Testing
@testable import MedoDelirio

/// Sounds with more than one author, on a real in-memory database.
struct SoundAuthorsDatabaseTests {

    private func makeDatabase(authors: [String] = ["A", "B", "C"]) throws -> LocalDatabase {
        let database = LocalDatabase(filepath: ":memory:")
        try database.migrateIfNeeded()
        for id in authors {
            try database.insert(author: Author(id: id, name: "Autor \(id)"))
        }
        return database
    }

    // MARK: - Migration

    @Test
    func migration_fromAPopulatedDatabase_shouldKeepTheSoundsAndAcceptLists() throws {
        let database = LocalDatabase(filepath: ":memory:")
        let migrations = LocalDatabase.migrations()
        #expect(migrations.last is AddAuthorIdsFieldToSoundTable)

        database.migrationManager = SQLiteMigrationManager(db: database.db, migrations: Array(migrations.dropLast()))
        try database.migrateIfNeeded()
        try database.insert(author: Author(id: "A", name: "Autor A"))
        try database.insert(author: Author(id: "B", name: "Autor B"))
        try database.db.run("""
            INSERT INTO sound (id, title, authorId, description, filename, dateAdded, duration, isOffensive, isFromServer)
            VALUES ('S', 'Som', 'A', 'descrição', 's.mp3', '2026-10-01T12:34:56.000', 2.5, 0, 1)
            """)

        database.migrationManager = SQLiteMigrationManager(db: database.db, migrations: migrations)
        #expect(database.needsMigration)
        try database.migrateIfNeeded()
        #expect(!database.needsMigration)

        let migrated = try #require(try database.sound(withId: "S"))
        #expect(migrated.title == "Som")
        #expect(migrated.description == "descrição")
        #expect(migrated.duration == 2.5)
        #expect(migrated.isFromServer == true)
        #expect(migrated.authorIds == nil)
        #expect(migrated.subtitle == "Autor A")

        try database.update(authorIds: ["A", "B"], onSoundId: "S")
        #expect(try database.sound(withId: "S")?.subtitle == "Autor A e Autor B")
    }

    // MARK: - Writing and Reading

    @Test
    func insert_shouldKeepTheListInOrder() throws {
        let database = try makeDatabase()
        try database.insert(sound: Sound(id: "S", title: "Som", authorId: "C", authorIds: ["C", "A", "B"]))

        let sound = try #require(try database.sound(withId: "S"))
        #expect(sound.authorIds == ["C", "A", "B"])
        #expect(sound.authors.map(\.id) == ["C", "A", "B"])
        #expect(sound.subtitle == "Autor C, Autor A e Autor B")
    }

    @Test
    func insert_withoutAList_shouldReadAsOneAuthor() throws {
        let database = try makeDatabase()
        try database.insert(sound: Sound(id: "S", title: "Som", authorId: "A"))

        let sound = try #require(try database.sound(withId: "S"))
        #expect(sound.authorIds == nil)
        #expect(sound.authors.map(\.id) == ["A"])
        #expect(sound.subtitle == "Autor A")
    }

    @Test
    func update_shouldReplaceTheList() throws {
        let database = try makeDatabase()
        try database.insert(sound: Sound(id: "S", title: "Som", authorId: "A", authorIds: ["A"]))

        try database.update(sound: Sound(id: "S", title: "Novo", authorId: "B", authorIds: ["B", "A"]))
        #expect(try database.sound(withId: "S")?.subtitle == "Autor B e Autor A")

        try database.update(sound: Sound(id: "S", title: "Novo", authorId: "B", authorIds: ["B"]))
        #expect(try database.sound(withId: "S")?.authorIds == ["B"])
        #expect(try database.sound(withId: "S")?.subtitle == "Autor B")
    }

    @Test
    func update_withoutAList_shouldKeepTheStoredOne() throws {
        let database = try makeDatabase()
        try database.insert(sound: Sound(id: "S", title: "Som", authorId: "A", authorIds: ["A", "B"]))

        try database.update(sound: Sound(id: "S", title: "Novo título", authorId: "A"))

        let sound = try #require(try database.sound(withId: "S"))
        #expect(sound.title == "Novo título")
        #expect(sound.authorIds == ["A", "B"])
    }

    @Test
    func updateAuthorIds_shouldChangeNothingElse() throws {
        let database = try makeDatabase()
        try database.insert(sound: Sound(id: "S", title: "Som", authorId: "A", description: "d", duration: 3, isFromServer: true))
        let before = try #require(try database.sound(withId: "S"))

        try database.update(authorIds: ["A", "C"], onSoundId: "S")
        try database.update(authorIds: ["A"], onSoundId: "NOT-HERE")

        var after = try #require(try database.sound(withId: "S"))
        #expect(after.authorIds == ["A", "C"])
        after.authorIds = nil
        after.coAuthors = []
        #expect(after == before)
        #expect(try database.soundCount() == 1)
    }

    @Test
    func everyRead_shouldIncludeTheCoAuthors() throws {
        let database = try makeDatabase()
        try database.insert(sound: Sound(id: "S", title: "Som", authorId: "A", authorIds: ["A", "B"], description: "achado"))

        let expected = "Autor A e Autor B"
        #expect(try database.sounds(allowSensitive: false).map(\.subtitle) == [expected])
        #expect(try database.sounds(withIds: ["S"]).map(\.subtitle) == [expected])
        #expect(try database.sounds(matchingDescription: "achado").map(\.subtitle) == [expected])
        #expect(try database.randomSound(includeOffensive: false)?.subtitle == expected)
        #expect(try database.content(withIds: ["S"]).map(\.subtitle) == [expected])
    }

    // MARK: - Missing Authors

    @Test
    func aDeletedCoAuthor_shouldBeSkipped() throws {
        let database = try makeDatabase()
        try database.insert(sound: Sound(id: "S", title: "Som", authorId: "A", authorIds: ["A", "B", "C"]))

        try database.delete(authorId: "B")
        #expect(try database.sound(withId: "S")?.subtitle == "Autor A e Autor C")

        try database.delete(authorId: "C")
        let sound = try #require(try database.sound(withId: "S"))
        #expect(sound.subtitle == "Autor A")
        #expect(sound.authors.count == 1)
        #expect(sound.authorIds == ["A", "B", "C"])
    }

    @Test
    func aSoundWithoutItsPrimaryAuthor_shouldStayHiddenAndUncounted() throws {
        let database = try makeDatabase(authors: ["B"])
        try database.insert(sound: Sound(id: "S", title: "Som", authorId: "A", authorIds: ["A", "B"]))

        #expect(try database.sounds(allowSensitive: true).isEmpty)
        #expect(try database.allAuthors().map(\.soundCount) == [0])
    }

    // MARK: - Author Pages

    @Test
    func soundCount_shouldIncludeCoAuthorsOncePerSound() throws {
        let database = try makeDatabase(authors: ["A", "B", "C", "D"])
        try database.insert(sound: Sound(id: "1", title: "", authorId: "A", authorIds: ["A", "B"]))
        try database.insert(sound: Sound(id: "2", title: "", authorId: "B", authorIds: ["B", "A", "B"]))
        try database.insert(sound: Sound(id: "3", title: "", authorId: "A"))
        try database.insert(sound: Sound(id: "4", title: "", authorId: "C", authorIds: ["C"]))

        let counts = Dictionary(uniqueKeysWithValues: try database.allAuthors().map { ($0.id, $0.soundCount) })
        #expect(counts == ["A": 3, "B": 2, "C": 1, "D": 0])
    }

    @Test
    func contentByAuthor_shouldMatchTheCountForEveryAuthor() throws {
        let database = try makeDatabase(authors: ["A", "B", "C", "D"])
        try database.insert(sound: Sound(id: "1", title: "1", authorId: "A", authorIds: ["A", "B"]))
        try database.insert(sound: Sound(id: "2", title: "2", authorId: "B", authorIds: ["B", "A", "B"]))
        try database.insert(sound: Sound(id: "3", title: "3", authorId: "A"))
        let repository = ContentRepository(database: database)

        #expect(try repository.content(by: "A", true, .titleAscending).map(\.id) == ["1", "2", "3"])
        #expect(try repository.content(by: "B", true, .titleAscending).map(\.id) == ["1", "2"])
        for author in try database.allAuthors() {
            #expect(try repository.content(by: author.id, true, .titleAscending).count == author.soundCount)
        }
    }

    // MARK: - Left Alone

    @Test
    func topAuthor_shouldStillCreditOnlyThePrimaryAuthor() throws {
        let database = try makeDatabase()
        try database.insert(sound: Sound(id: "S", title: "Som", authorId: "A", authorIds: ["A", "B"]))
        try database.insert(userShareLog: UserShareLog(
            installId: "install", contentId: "S", contentType: ContentType.sound.rawValue, dateTime: .now,
            destination: ShareDestination.whatsApp.rawValue, destinationBundleId: ""
        ))

        let top = try #require(try database.getTopSoundsSharedByTheUser(5).first)
        #expect(top.contentAuthorId == "A")
        #expect(top.contentAuthorName == "Autor A")
    }
}

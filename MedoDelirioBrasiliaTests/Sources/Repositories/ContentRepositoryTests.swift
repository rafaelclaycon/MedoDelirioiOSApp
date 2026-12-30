//
//  ContentRepositoryTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 30/12/26.
//

import Testing
import Foundation
@testable import MedoDelirio

struct ContentRepositoryTests {

    // MARK: - Helpers

    private func makeSUT(
        sounds: [Sound] = [],
        songs: [Song] = [],
        favorites: [String: Date] = [:],
        folderContents: [UserFolderContent] = []
    ) -> (ContentRepository, FakeLocalDatabase) {
        let db = FakeLocalDatabase()
        db.sounds = sounds
        db.songs = songs
        db.favoriteDates = favorites
        db.contentInsideFolder = folderContents
        return (ContentRepository(database: db), db)
    }

    private func sound(
        id: String = UUID().uuidString,
        title: String = "Title",
        author: String = "Author",
        authorId: String = "author-1",
        description: String = "",
        duration: Double = 0,
        isOffensive: Bool = false,
        dateAdded: Date = Date()
    ) -> Sound {
        Sound(
            id: id,
            title: title,
            authorId: authorId,
            authorName: author,
            description: description,
            dateAdded: dateAdded,
            duration: duration,
            isOffensive: isOffensive
        )
    }

    private func song(
        id: String = UUID().uuidString,
        title: String = "Song",
        description: String = "",
        duration: Double = 0,
        isOffensive: Bool = false
    ) -> Song {
        Song(
            id: id,
            title: title,
            description: description,
            genreId: "genre-1",
            genreName: "Genre",
            duration: duration,
            isOffensive: isOffensive
        )
    }

    // MARK: - Sensitive content filter (safety invariant)

    @Test("allContent EXCLUDES offensive content when allowSensitive is false")
    func allContent_whenNotAllowingSensitive_excludesOffensive() throws {
        let (sut, _) = makeSUT(sounds: [
            sound(id: "clean", title: "Clean", isOffensive: false),
            sound(id: "rude", title: "Rude", isOffensive: true)
        ])

        let result = try sut.allContent(false, .titleAscending)

        #expect(result.map(\.id) == ["clean"])
    }

    @Test("allContent INCLUDES offensive content when allowSensitive is true")
    func allContent_whenAllowingSensitive_includesOffensive() throws {
        let (sut, _) = makeSUT(sounds: [
            sound(id: "clean", title: "Clean", isOffensive: false),
            sound(id: "rude", title: "Rude", isOffensive: true)
        ])

        let result = try sut.allContent(true, .titleAscending)

        #expect(Set(result.map(\.id)) == ["clean", "rude"])
    }

    @Test("songs EXCLUDES offensive songs when allowSensitive is false")
    func songs_whenNotAllowingSensitive_excludesOffensive() throws {
        let (sut, _) = makeSUT(songs: [
            song(id: "clean", title: "Clean", isOffensive: false),
            song(id: "rude", title: "Rude", isOffensive: true)
        ])

        let result = try sut.songs(false, .titleAscending)

        #expect(result.map(\.id) == ["clean"])
    }

    @Test("content(by:) EXCLUDES offensive content when allowSensitive is false")
    func contentByAuthor_whenNotAllowingSensitive_excludesOffensive() throws {
        let (sut, _) = makeSUT(sounds: [
            sound(id: "clean", authorId: "a1", isOffensive: false),
            sound(id: "rude", authorId: "a1", isOffensive: true)
        ])

        let result = try sut.content(by: "a1", false, .titleAscending)

        #expect(result.map(\.id) == ["clean"])
    }

    @Test("favorites EXCLUDES an offensive sound even when it is favorited and allowSensitive is false")
    func favorites_whenNotAllowingSensitive_excludesOffensiveFavorite() throws {
        let (sut, _) = makeSUT(
            sounds: [
                sound(id: "clean", isOffensive: false),
                sound(id: "rude", isOffensive: true)
            ],
            favorites: ["clean": Date(), "rude": Date()]
        )

        let result = try sut.favorites(false, .titleAscending)

        #expect(result.map(\.id) == ["clean"])
    }

    @Test("sounds(matchingTitle:) EXCLUDES offensive matches when allowSensitive is false")
    func matchingTitle_whenNotAllowingSensitive_excludesOffensive() throws {
        let (sut, _) = makeSUT(sounds: [
            sound(id: "clean", title: "Risada boa", isOffensive: false),
            sound(id: "rude", title: "Risada feia", isOffensive: true)
        ])

        let result = sut.sounds(matchingTitle: "risada", false)

        #expect(result.map(\.id) == ["clean"])
    }

    // MARK: - Type filtering

    @Test("allContent returns both sounds and songs")
    func allContent_returnsSoundsAndSongs() throws {
        let (sut, _) = makeSUT(
            sounds: [sound(id: "s1")],
            songs: [song(id: "m1")]
        )

        let result = try sut.allContent(true, .titleAscending)

        #expect(Set(result.map(\.id)) == ["s1", "m1"])
    }

    @Test("songs returns only songs, never sounds")
    func songs_returnsOnlySongs() throws {
        let (sut, _) = makeSUT(
            sounds: [sound(id: "s1")],
            songs: [song(id: "m1")]
        )

        let result = try sut.songs(true, .titleAscending)

        #expect(result.map(\.id) == ["m1"])
        #expect(result.allSatisfy { $0.type == .song })
    }

    @Test("content(by:) returns only the given author's content")
    func contentByAuthor_filtersByAuthor() throws {
        let (sut, _) = makeSUT(sounds: [
            sound(id: "a", authorId: "author-1"),
            sound(id: "b", authorId: "author-2"),
            sound(id: "c", authorId: "author-1")
        ])

        let result = try sut.content(by: "author-1", true, .titleAscending)

        #expect(Set(result.map(\.id)) == ["a", "c"])
    }

    // MARK: - Sorting

    @Test("titleAscending sorts ignoring diacritics")
    func sort_titleAscending_ignoresDiacritics() throws {
        // Raw unicode would order the accented "Á" (U+00C1) after "B"/"D";
        // diacritic-insensitive sorting must put "Ácido" first.
        let (sut, _) = makeSUT(sounds: [
            sound(id: "d", title: "Dado"),
            sound(id: "a", title: "Ácido"),
            sound(id: "b", title: "Bola")
        ])

        let result = try sut.allContent(true, .titleAscending)

        #expect(result.map(\.title) == ["Ácido", "Bola", "Dado"])
    }

    @Test("authorNameAscending sorts by author, ignoring diacritics")
    func sort_authorNameAscending() throws {
        let (sut, _) = makeSUT(sounds: [
            sound(id: "z", author: "Zé"),
            sound(id: "a", author: "Ana"),
            sound(id: "b", author: "Bia")
        ])

        let result = try sut.allContent(true, .authorNameAscending)

        #expect(result.map(\.id) == ["a", "b", "z"])
    }

    @Test("dateAddedDescending puts the newest content first")
    func sort_dateAddedDescending() throws {
        let day1 = Date(timeIntervalSince1970: 1_000)
        let day2 = Date(timeIntervalSince1970: 2_000)
        let day3 = Date(timeIntervalSince1970: 3_000)
        let (sut, _) = makeSUT(sounds: [
            sound(id: "oldest", dateAdded: day1),
            sound(id: "newest", dateAdded: day3),
            sound(id: "middle", dateAdded: day2)
        ])

        let result = try sut.allContent(true, .dateAddedDescending)

        #expect(result.map(\.id) == ["newest", "middle", "oldest"])
    }

    @Test("shortestFirst and longestFirst sort by duration")
    func sort_byDuration() throws {
        let sounds = [
            sound(id: "mid", duration: 3),
            sound(id: "short", duration: 1),
            sound(id: "long", duration: 5)
        ]
        let (shortSUT, _) = makeSUT(sounds: sounds)
        let (longSUT, _) = makeSUT(sounds: sounds)

        #expect(try shortSUT.allContent(true, .shortestFirst).map(\.id) == ["short", "mid", "long"])
        #expect(try longSUT.allContent(true, .longestFirst).map(\.id) == ["long", "mid", "short"])
    }

    @Test("longestTitleFirst and shortestTitleFirst sort by title length")
    func sort_byTitleLength() throws {
        let sounds = [
            sound(id: "mid", title: "abc"),
            sound(id: "short", title: "ab"),
            sound(id: "long", title: "abcd")
        ]
        let (longSUT, _) = makeSUT(sounds: sounds)
        let (shortSUT, _) = makeSUT(sounds: sounds)

        #expect(try longSUT.allContent(true, .longestTitleFirst).map(\.id) == ["long", "mid", "short"])
        #expect(try shortSUT.allContent(true, .shortestTitleFirst).map(\.id) == ["short", "mid", "long"])
    }

    // MARK: - Matching

    @Test("sounds(matchingTitle:) matches a case- and diacritic-insensitive substring")
    func matchingTitle_isCaseAndDiacriticInsensitive() throws {
        let (sut, _) = makeSUT(sounds: [
            sound(id: "match", title: "Água com Gás"),
            sound(id: "miss", title: "Suco de Laranja")
        ])

        let result = sut.sounds(matchingTitle: "agua", true)

        #expect(result.map(\.id) == ["match"])
    }

    @Test("sounds(matchingDescription:) matches the description but skips items whose title already matches")
    func matchingDescription_skipsTitleMatches() throws {
        let (sut, _) = makeSUT(sounds: [
            sound(id: "descOnly", title: "Alegria", description: "discurso de campanha eleitoral"),
            sound(id: "titleToo", title: "Campanha nacional", description: "algo sobre campanha")
        ])

        let result = sut.sounds(matchingDescription: "campanha", true)

        // "titleToo" is excluded because its title also contains the term.
        #expect(result.map(\.id) == ["descOnly"])
    }

    @Test("matching results come back sorted by title ascending")
    func matching_resultsAreTitleSorted() throws {
        let (sut, _) = makeSUT(sounds: [
            sound(id: "z", title: "Zinho risada"),
            sound(id: "a", title: "Ana risada")
        ])

        let result = sut.sounds(matchingTitle: "risada", true)

        #expect(result.map(\.id) == ["a", "z"])
    }

    // MARK: - Folders

    @Test("content(in:) returns only the folder's content, with the folder's dateAdded")
    func contentInFolder_filtersAndUsesFolderDate() throws {
        let folderDate = Date(timeIntervalSince1970: 9_999)
        let (sut, _) = makeSUT(
            sounds: [
                sound(id: "in", title: "Inside", dateAdded: Date(timeIntervalSince1970: 1)),
                sound(id: "out", title: "Outside")
            ],
            folderContents: [
                UserFolderContent(userFolderId: "f1", contentId: "in", dateAdded: folderDate)
            ]
        )

        let result = try sut.content(in: "f1", true, .titleAscending)

        #expect(result.map(\.id) == ["in"])
        // dateAdded is overridden with the date the content was added to the folder.
        #expect(result.first?.dateAdded == folderDate)
    }

    @Test("content(in:) excludes offensive content when allowSensitive is false")
    func contentInFolder_whenNotAllowingSensitive_excludesOffensive() throws {
        let (sut, _) = makeSUT(
            sounds: [
                sound(id: "clean", isOffensive: false),
                sound(id: "rude", isOffensive: true)
            ],
            folderContents: [
                UserFolderContent(userFolderId: "f1", contentId: "clean"),
                UserFolderContent(userFolderId: "f1", contentId: "rude")
            ]
        )

        let result = try sut.content(in: "f1", false, .titleAscending)

        #expect(result.map(\.id) == ["clean"])
    }

    // MARK: - Favorites CRUD

    @Test("favoriteExists reflects the database")
    func favoriteExists_reflectsDatabase() throws {
        let (sut, _) = makeSUT(favorites: ["fav": Date()])

        #expect(try sut.favoriteExists("fav"))
        #expect(try sut.favoriteExists("missing") == false)
    }

    @Test("insert(favorite:) persists the favorite and clears any tombstone")
    func insertFavorite_persistsAndClearsTombstone() throws {
        let (sut, db) = makeSUT()
        db.favoriteTombstones = ["x": Date()]

        try sut.insert(favorite: Favorite(contentId: "x"))

        #expect(try sut.favoriteExists("x"))
        #expect(db.favoriteTombstones["x"] == nil)
    }

    @Test("deleteFavorite removes the favorite and records a tombstone")
    func deleteFavorite_removesAndRecordsTombstone() throws {
        let (sut, db) = makeSUT(favorites: ["x": Date()])

        try sut.deleteFavorite("x")

        #expect(try sut.favoriteExists("x") == false)
        #expect(db.favoriteTombstones["x"] != nil)
    }

    @Test("favorites() returns the stored favorites")
    func favorites_returnsStored() throws {
        let (sut, _) = makeSUT(favorites: ["a": Date(), "b": Date()])

        let result = try sut.favorites()

        #expect(Set(result.map(\.contentId)) == ["a", "b"])
    }

    // MARK: - Cache

    @Test("content is cached after first load until clearCache() is called")
    func clearCache_reloadsContent() throws {
        let (sut, db) = makeSUT(sounds: [sound(id: "a", title: "A")])

        #expect(try sut.allContent(true, .titleAscending).map(\.id) == ["a"])

        // Add more content directly to the database.
        db.sounds.append(sound(id: "b", title: "B"))

        // Still cached, so the new content is not visible yet.
        #expect(try sut.allContent(true, .titleAscending).map(\.id) == ["a"])

        sut.clearCache()

        // After clearing, the new content is loaded.
        #expect(try sut.allContent(true, .titleAscending).map(\.id) == ["a", "b"])
    }

    // MARK: - Empty state

    @Test("queries return empty when there is no content")
    func emptyDatabase_returnsEmpty() throws {
        let (sut, _) = makeSUT()

        #expect(try sut.allContent(true, .titleAscending).isEmpty)
        #expect(try sut.songs(true, .titleAscending).isEmpty)
        #expect(sut.sounds(matchingTitle: "anything", true).isEmpty)
    }
}

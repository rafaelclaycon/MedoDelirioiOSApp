//
//  SoundAuthorsTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 01/01/27.
//

import Foundation
import Testing
@testable import MedoDelirio

struct SoundAuthorsTests {

    private func sound(names: [String]) -> Sound {
        Sound(
            id: "sound",
            title: "Som",
            authorId: "A0",
            authorName: names.first,
            authorIds: names.indices.map { "A\($0)" },
            coAuthors: names.enumerated().dropFirst().map { ContentAuthor(id: "A\($0.offset)", name: $0.element) }
        )
    }

    // MARK: - Names

    @Test(arguments: [
        (["Lula"], "Lula"),
        (["Lula", "Dilma"], "Lula e Dilma"),
        (["Lula", "Dilma", "Haddad"], "Lula, Dilma e Haddad"),
        (["Lula", "Dilma", "Haddad", "Boulos"], "Lula, Dilma, Haddad e Boulos")
    ])
    func subtitle_shouldJoinTheNamesInPortuguese(names: [String], expected: String) {
        let sound = sound(names: names)
        #expect(sound.subtitle == expected)
        #expect(AnyEquatableMedoContent(sound).subtitle == expected)
    }

    @Test
    func subtitle_withoutNames_shouldBeEmpty() {
        #expect(Sound(title: "Som").subtitle == "")
        #expect([String]().joinedAsPortugueseList == "")
    }

    @Test
    func authors_shouldComeThroughTheWrapperInOrder() {
        let content = AnyEquatableMedoContent(sound(names: ["Lula", "Dilma"]))
        #expect(content.authors == [ContentAuthor(id: "A0", name: "Lula"), ContentAuthor(id: "A1", name: "Dilma")])
    }

    @Test
    func authors_ofASong_shouldBeEmpty() {
        let song = Song(title: "Música", genreId: "G", genreName: "Pagode")
        #expect(AnyEquatableMedoContent(song).authors.isEmpty)
    }

    // MARK: - Color

    @Test
    func primaryColor_shouldNotChangeWhenASoundGainsACoAuthor() {
        for name in ["Lula", "Dilma", "Soraya Thronicke", "Jair Bolsonaro"] {
            let alone = sound(names: [name])
            let together = sound(names: [name, "Filósofo da CEAGESP"])
            #expect(together.primaryColor == alone.primaryColor)
            #expect(AnyEquatableMedoContent(together).primaryColor == alone.primaryColor)
        }
    }

    /// The values the app showed before sounds could have more than one author.
    @Test
    func primaryColor_shouldBeTheSameAsBefore() {
        #expect(sound(names: ["A"]).primaryColor == .red)
        #expect(sound(names: ["F"]).primaryColor == .blue)
        #expect(AnyEquatableMedoContent(sound(names: ["K"])).primaryColor == .indigo)
        #expect(Song(title: "Música", genreId: "G", genreName: "B").primaryColor == .orange)
    }

    // MARK: - Ids

    @Test
    func allAuthorIds_shouldFallBackToThePrimaryAuthor() {
        #expect(Sound(title: "", authorId: "A").allAuthorIds == ["A"])
        #expect(Sound(title: "", authorId: "A", authorIds: []).allAuthorIds == ["A"])
        #expect(Sound(title: "", authorId: "A", authorIds: ["A"]).allAuthorIds == ["A"])
    }

    @Test
    func allAuthorIds_shouldKeepTheOrderWithoutRepeats() {
        #expect(Sound(title: "", authorId: "B", authorIds: ["B", "A", "B", "C"]).allAuthorIds == ["B", "A", "C"])
    }

    @Test
    func allAuthorIds_whenTheListIsFromBeforeThePrimaryChanged_shouldIgnoreIt() {
        #expect(Sound(title: "", authorId: "C", authorIds: ["A", "B"]).allAuthorIds == ["C"])
    }

    // MARK: - Decoding

    @Test
    func decoding_shouldReadTheListAndAcceptItsAbsence() throws {
        func decode(_ extra: String) throws -> Sound {
            let json = """
            {"id": "S", "title": "Som", "authorId": "A", "description": "", "filename": "s.mp3",
             "dateAdded": "2026-10-01T12:34:56Z", "duration": 2.5, "isOffensive": false\(extra)}
            """
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(Sound.self, from: Data(json.utf8))
        }
        #expect(try decode(#", "authorIds": ["A", "B"]"#).authorIds == ["A", "B"])
        #expect(try decode("").authorIds == nil)
    }

    @Test
    func bundledSounds_shouldStillDecode() throws {
        let sounds: [Sound] = try Bundle.main.decodeJSON("sound_data.json")
        #expect(!sounds.isEmpty)
        #expect(sounds.allSatisfy { $0.authorIds == nil })
    }
}

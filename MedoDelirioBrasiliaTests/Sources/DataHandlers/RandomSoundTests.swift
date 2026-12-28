//
//  RandomSoundTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 28/12/26.
//

import Testing
@testable import MedoDelirio

struct RandomSoundTests {

    private func database(withSoundThatIsOffensive isOffensive: Bool) throws -> LocalDatabase {
        let database = LocalDatabase(filepath: ":memory:")
        try database.migrateIfNeeded()
        try database.insert(author: Author(id: "author", name: "Autor"))
        try database.insert(sound: Sound(id: "sound", title: "Som", authorId: "author", isOffensive: isOffensive))
        return database
    }

    @Test(arguments: [true, false])
    func randomSound_whenSensitiveContentIsOn_shouldPickAnySound(isOffensive: Bool) throws {
        let database = try database(withSoundThatIsOffensive: isOffensive)
        #expect(try database.randomSound(includeOffensive: true)?.id == "sound")
    }

    @Test
    func randomSound_whenSensitiveContentIsOff_shouldPickSoundThatIsNotOffensive() throws {
        let database = try database(withSoundThatIsOffensive: false)
        #expect(try database.randomSound(includeOffensive: false)?.id == "sound")
    }

    @Test
    func randomSound_whenSensitiveContentIsOff_shouldNeverPickOffensiveSound() throws {
        let database = try database(withSoundThatIsOffensive: true)
        #expect(try database.randomSound(includeOffensive: false) == nil)
    }
}

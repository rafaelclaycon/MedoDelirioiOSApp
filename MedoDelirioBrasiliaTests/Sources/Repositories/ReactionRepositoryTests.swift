//
//  ReactionRepositoryTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 30/12/26.
//

import Testing
import Foundation
@testable import MedoDelirio

struct ReactionRepositoryTests {

    // MARK: - Helpers

    private func makeSUT(
        pinned: [Reaction] = []
    ) -> (ReactionRepository, FakeAPIClient, FakeLocalDatabase) {
        let api = FakeAPIClient()
        let db = FakeLocalDatabase()
        db.pinnedReactionsStore = pinned
        let sut = ReactionRepository(apiClient: api, database: db)
        return (sut, api, db)
    }

    private func json<T: Encodable>(_ value: T) throws -> Data {
        try JSONEncoder().encode(value)
    }

    private func reaction(
        id: String = UUID().uuidString,
        title: String = "Reaction",
        position: Int = 0,
        image: String = "image.png",
        type: ReactionType = .regular
    ) -> Reaction {
        Reaction(id: id, title: title, position: position, image: image, type: type)
    }

    // MARK: - allReactions (network + decode + sort)

    @Test("allReactions decodes the server response and sorts by position")
    func allReactions_decodesAndSortsByPosition() async throws {
        let (sut, api, _) = makeSUT()
        let dtos = [
            reaction(id: "b", title: "B", position: 2).dto,
            reaction(id: "a", title: "A", position: 1).dto,
            reaction(id: "c", title: "C", position: 3).dto
        ]
        api.getResponses["v4/reactions"] = try json(dtos)

        let result = try await sut.allReactions()

        #expect(result.map(\.id) == ["a", "b", "c"])
        #expect(result.allSatisfy { $0.type == .regular })
    }

    @Test("allReactions returns empty when the server returns an empty list")
    func allReactions_emptyWhenServerEmpty() async throws {
        let (sut, api, _) = makeSUT()
        api.getResponses["v4/reactions"] = try json([ReactionDTO]())

        #expect(try await sut.allReactions().isEmpty)
    }

    // MARK: - reactionSoundIds

    @Test("reactionSoundIds decodes the server's response and keeps its order")
    func reactionSoundIds_decodes() async throws {
        let (sut, api, _) = makeSUT()
        api.getResponses["v4/reaction-sound-ids"] = Data(#"[{"reactionId":"B","title":"deboche","soundIds":["1","2"]},{"reactionId":"A","title":"choque","soundIds":["3"]}]"#.utf8)

        #expect(try await sut.reactionSoundIds() == [
            ReactionSoundIds(reactionId: "B", title: "deboche", soundIds: ["1", "2"]),
            ReactionSoundIds(reactionId: "A", title: "choque", soundIds: ["3"])
        ])
    }

    // MARK: - reaction(id)

    @Test("reaction(_:) decodes a single reaction as regular")
    func reaction_decodesSingle() async throws {
        let (sut, api, _) = makeSUT()
        api.getResponses["v4/reaction/r1"] = try json(reaction(id: "r1", title: "Hello").dto)

        let result = try await sut.reaction("r1")

        #expect(result.id == "r1")
        #expect(result.title == "Hello")
        #expect(result.type == .regular)
    }

    // MARK: - reactionContent (network + sort)

    @Test("reactionContent decodes and sorts the sounds by position")
    func reactionContent_decodesAndSortsByPosition() async throws {
        let (sut, api, _) = makeSUT()
        let contents = [
            ReactionContent(soundId: "s2", dateAdded: "2024-01-02", position: 2),
            ReactionContent(soundId: "s1", dateAdded: "2024-01-01", position: 1),
            ReactionContent(soundId: "s3", dateAdded: "2024-01-03", position: 3)
        ]
        api.getResponses["v4/reaction-sounds/r1"] = try json(contents)

        let result = try await sut.reactionContent(reactionId: "r1")

        #expect(result.map(\.soundId) == ["s1", "s2", "s3"])
    }

    // MARK: - pinnedReactions (merge logic)

    @Test("pinnedReactions marks a still-existing pin as .pinnedExisting with server data but the pinned position")
    func pinnedReactions_whenStillOnServer_usesServerDataKeepsPosition() async throws {
        let pinned = reaction(id: "r1", title: "Old Title", position: 5, image: "old.png")
        let server = Reaction(
            id: "r1",
            title: "New Title",
            position: 99,
            image: "new.png",
            lastUpdate: "2024",
            type: .regular,
            attributionText: "by Someone",
            attributionURL: URL(string: "https://example.com")
        )
        let (sut, _, _) = makeSUT(pinned: [pinned])

        let result = try await sut.pinnedReactions([server])

        #expect(result.count == 1)
        let merged = try #require(result.first)
        #expect(merged.type == .pinnedExisting)
        #expect(merged.title == "New Title")          // taken from the server
        #expect(merged.image == "new.png")            // taken from the server
        #expect(merged.attributionText == "by Someone")
        #expect(merged.position == 5)                 // kept from the local pin
    }

    @Test("pinnedReactions marks a pin no longer on the server as .pinnedRemoved with no image")
    func pinnedReactions_whenRemovedFromServer_marksRemoved() async throws {
        let pinned = reaction(id: "gone", title: "Gone", position: 3, image: "g.png")
        let (sut, _, _) = makeSUT(pinned: [pinned])

        let result = try await sut.pinnedReactions([]) // not present on the server

        #expect(result.count == 1)
        let removed = try #require(result.first)
        #expect(removed.type == .pinnedRemoved)
        #expect(removed.image == "")
        #expect(removed.title == "Gone")
        #expect(removed.position == 3)
    }

    @Test("pinnedReactions handles a mix of existing and removed pins, preserving order")
    func pinnedReactions_mixedExistingAndRemoved() async throws {
        let (sut, _, _) = makeSUT(pinned: [
            reaction(id: "keep", title: "Keep", position: 1),
            reaction(id: "gone", title: "Gone", position: 2)
        ])
        let server = [reaction(id: "keep", title: "Keep (server)", position: 50)]

        let result = try await sut.pinnedReactions(server)

        #expect(result.map(\.id) == ["keep", "gone"])
        #expect(result.map(\.type) == [.pinnedExisting, .pinnedRemoved])
    }

    @Test("pinnedReactions returns empty when nothing is pinned")
    func pinnedReactions_emptyWhenNoPins() async throws {
        let (sut, _, _) = makeSUT(pinned: [])

        let result = try await sut.pinnedReactions([reaction(id: "r1", title: "R")])

        #expect(result.isEmpty)
    }

    // MARK: - savePin / removePin

    @Test("savePin inserts the reaction into the database")
    func savePin_insertsIntoDatabase() throws {
        let (sut, _, db) = makeSUT()

        try sut.savePin(reaction: reaction(id: "r1", title: "Pin me"))

        #expect(try db.pinnedReactions().map(\.id) == ["r1"])
    }

    @Test("removePin deletes the reaction from the database")
    func removePin_deletesFromDatabase() throws {
        let (sut, _, db) = makeSUT(pinned: [reaction(id: "r1", title: "Pinned")])

        try sut.removePin(reactionId: "r1")

        #expect(try db.pinnedReactions().isEmpty)
        #expect(db.didCallDeletePinnedReaction)
    }
}

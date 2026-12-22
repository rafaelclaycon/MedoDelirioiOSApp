//
//  SearchTrackerTests.swift
//  MedoDelirioBrasiliaTests
//

import Testing
import Foundation
@testable import MedoDelirio

@MainActor
struct SearchTrackerTests {

    @MainActor
    private final class Server {
        var isEnabled = true
        var searches = [ServerSearch]()
        var terms: [String] { searches.map(\.text) }
    }

    private let server = Server()

    private func makeTracker(minimumTime: Duration = .zero) -> SearchTracker {
        let server = server
        return SearchTracker(minimumTime: minimumTime, isEnabled: { server.isEnabled }, send: { server.searches.append($0) })
    }

    private func type(_ texts: String..., mode: SearchMode = .virgulas, foundResults: Bool = true, in sut: SearchTracker) {
        for text in texts {
            sut.searchChanged(to: text, mode: mode)
            if !text.isEmpty { sut.resultsShown(for: text, mode: mode, foundResults: foundResults) }
        }
    }

    /// Lets the tasks that send run.
    private func settle() async throws {
        try await Task.sleep(for: .milliseconds(50))
    }

    @Test
    func typingOneSearch_sendsOnlyTheWholeTerm_onLeaving() async throws {
        let sut = makeTracker()
        type("b", "bo", "bolso", "Bolsonaro", in: sut)
        try await settle()
        #expect(server.searches.isEmpty)

        sut.finish()
        try await settle()
        #expect(server.terms == ["bolsonaro"])
        let search = try #require(server.searches.first)
        #expect(search.mode == "virgulas")
        #expect(search.foundResults)
        #expect(search.installId == AppPersistentMemory.shared.customInstallId)
    }

    @Test
    func erasing_sendsWhatWasTyped_notWhatWasLeft() async throws {
        let sut = makeTracker()
        type("lula", "lul", "lu", "", "tá ok", in: sut)
        sut.finish()
        try await settle()
        #expect(server.terms == ["lula", "ta ok"])
    }

    @Test
    func anotherSearch_sendsThePreviousOne() async throws {
        let sut = makeTracker()
        type("lula", "bolsonaro", in: sut)
        try await settle()
        #expect(server.terms == ["lula"])
    }

    @Test
    func theSameTermInTheOtherMode_isAnotherSearch() async throws {
        let sut = makeTracker()
        type("lula", in: sut)
        type("lula", mode: .episodios, foundResults: false, in: sut)
        sut.finish()
        try await settle()
        #expect(server.searches.map(\.mode) == ["virgulas", "episodios"])
        #expect(server.searches.map(\.foundResults) == [true, false])
    }

    @Test
    func resultsThatBarelyShowed_dontCount() async throws {
        let sut = makeTracker(minimumTime: .seconds(60))
        type("lula", "bolsonaro", in: sut)
        sut.finish()
        try await settle()
        #expect(server.searches.isEmpty)
    }

    @Test
    func playingAResult_sendsTheSearchRightAway_andOnlyOnce() async throws {
        let sut = makeTracker(minimumTime: .seconds(60))
        type("bolso", "bolsonaro", in: sut)
        sut.resultPlayed()
        try await settle()
        #expect(server.terms == ["bolsonaro"])

        sut.resultPlayed()
        sut.finish()
        try await settle()
        #expect(server.terms == ["bolsonaro"])
    }

    @Test
    func playingWithoutASearch_sendsNothing() async throws {
        let sut = makeTracker()
        sut.resultPlayed()
        try await settle()
        #expect(server.searches.isEmpty)
    }

    @Test
    func withUsageDataOff_nothingIsSent() async throws {
        let sut = makeTracker()
        server.isEnabled = false
        type("lula", "bolsonaro", in: sut)
        sut.finish()
        try await settle()
        #expect(server.searches.isEmpty)
    }

    @Test(arguments: [
        "a", "fulano@exemplo.com", "(51) 99999-0000", "123.456.789-09", "https://exemplo.com",
        String(repeating: "a", count: 61),
    ])
    func whatMayBePersonal_isNeverSent(text: String) async throws {
        let sut = makeTracker()
        type(text, in: sut)
        sut.finish()
        try await settle()
        #expect(server.searches.isEmpty)
    }
}

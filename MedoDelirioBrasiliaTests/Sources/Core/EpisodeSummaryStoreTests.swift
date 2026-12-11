//
//  EpisodeSummaryStoreTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 11/12/26.
//

import Testing
import Foundation
@testable import MedoDelirio

@MainActor
struct EpisodeSummaryStoreTests {

    private let defaults: UserDefaults
    private let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "EpisodeSummaryStoreTests-\(UUID().uuidString)"))
    }

    private func write(_ json: String) throws {
        try Data(json.utf8).write(to: fileURL)
    }

    @Test
    func load_readsTheSummariesOfTheEpisodesThatHaveOne() async throws {
        try write(#"""
        {"version": 1, "episodes": {
            "ep-1": {"chapters": [{"start": 0, "title": "Abertura"}], "summary": {"source": "api", "text": "  Um resumo. "}},
            "ep-2": {"chapters": [{"start": 0, "title": "Abertura"}]}
        }}
        """#)
        let sut = EpisodeSummaryStore(defaults: defaults)

        await sut.load(from: fileURL)

        #expect(sut.summary(for: "ep-1") == "Um resumo.")
        #expect(sut.summary(for: "ep-2") == nil)
        #expect(sut.hasSummaries)
    }

    @Test(arguments: [#""um texto solto""#, #"{"text": "  "}"#, "{}", "null", "[1]"])
    func load_withABadSummary_treatsTheEpisodeAsHavingNone(_ summary: String) async throws {
        try write(#"{"episodes": {"ep-1": {"summary": \#(summary)}, "ep-2": {"summary": {"text": "Bom"}}}}"#)
        let sut = EpisodeSummaryStore(defaults: defaults)

        await sut.load(from: fileURL)

        #expect(sut.summary(for: "ep-1") == nil)
        #expect(sut.summary(for: "ep-2") == "Bom")
    }

    @Test
    func load_withAnUnreadableFile_keepsWhatItHad() async throws {
        try write("isso não é json")
        let sut = EpisodeSummaryStore(summaries: ["ep-1": "Um resumo."], defaults: defaults)

        await sut.load(from: fileURL)

        #expect(sut.summary(for: "ep-1") == "Um resumo.")
    }

    @Test
    func load_afterTheFileIsDeleted_forgetsTheSummaries() async {
        let sut = EpisodeSummaryStore(summaries: ["ep-1": "Um resumo."], defaults: defaults)

        await sut.load(from: fileURL)

        #expect(sut.hasSummaries == false)
    }

    @Test
    func disabling_hidesSummariesAndIsRemembered() {
        let sut = EpisodeSummaryStore(summaries: ["ep-1": "Um resumo."], defaults: defaults)

        sut.isEnabled = false

        #expect(sut.summary(for: "ep-1") == nil)
        #expect(sut.hasSummaries, "Settings still needs to offer the switch back")
        #expect(EpisodeSummaryStore(defaults: defaults).isEnabled == false)
    }

    @Test
    func chaptersStillDecode_whenTheEpisodeHasASummary() throws {
        let json = #"{"version": 1, "episodes": {"ep-1": {"chapters": [{"start": 0, "title": "Abertura"}], "summary": {"text": "Um resumo."}}}}"#

        let file = try JSONDecoder().decode(EpisodeChaptersFile.self, from: Data(json.utf8))

        #expect(file.episodes["ep-1"]?.chapters.count == 1)
    }
}

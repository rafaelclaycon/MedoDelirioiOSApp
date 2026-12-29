//
//  EpisodeCoverTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 28/12/26.
//

import Foundation
import Testing
@testable import MedoDelirio

@MainActor
struct EpisodeCoverTests {

    private func episode(_ id: Int, artwork: String?) -> PodcastEpisode {
        PodcastEpisode(
            id: "\(id)",
            title: "Episódio \(id)",
            pubDate: Date(timeIntervalSince1970: Double(id) * 86_400),
            audioURL: URL(string: "https://example.com/\(id).mp3")!,
            description: nil,
            imageURL: artwork.flatMap { URL(string: $0) },
            duration: nil,
            explicit: false
        )
    }

    @Test("Only the podcast's own artwork counts as repeated, not one shared by a two-parter")
    func test_repeatedArtwork() {
        let podcastArtwork = "https://example.com/podcast.jpg"
        let episodes = (0..<20).map { episode($0, artwork: podcastArtwork) } + [
            episode(20, artwork: "https://example.com/part.jpg"),
            episode(21, artwork: "https://example.com/part.jpg"),
            episode(22, artwork: "https://example.com/special.jpg"),
            episode(23, artwork: nil)
        ]

        #expect(EpisodeCover.repeatedArtwork(in: episodes) == [URL(string: podcastArtwork)!])
    }

    @Test("An episode always gets the same color, and neighbors vary")
    func test_tint() {
        #expect(EpisodeCollection.Tint.sleeve(forID: "69980761") == .sleeve(forID: "69980761"))

        let tints = Set((0..<100).map { EpisodeCollection.Tint.sleeve(forID: "\(69_980_000 + $0)") })
        #expect(tints.count == EpisodeCollection.Tint.allCases.count)
    }
}

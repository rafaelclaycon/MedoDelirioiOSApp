//
//  EpisodePlayerTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 28/12/26.
//

import Foundation
import Testing
@testable import MedoDelirio

@MainActor
@Suite(.serialized)
struct EpisodePlayerTests {

    private let episode = PodcastEpisode(
        id: "test-\(UUID().uuidString)",
        title: "Silêncio",
        pubDate: .now,
        audioURL: URL(string: "https://example.com/silence.mp3")!,
        description: nil,
        imageURL: nil,
        duration: 60,
        explicit: false
    )

    /// Runs `body` with the episode already downloaded, as a minute of silence.
    private func withDownloadedEpisode(_ body: (EpisodePlayer) async throws -> Void) async throws {
        let url = EpisodePlayer.localFileURL(for: episode)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.silence(seconds: 60).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let player = EpisodePlayer()
        defer { player.stop() }
        try await body(player)
    }

    /// An MP3 made of empty frames. It has to be a real MP3: downloads are saved as `.mp3`,
    /// and the player goes by the extension.
    private static func silence(seconds: Int) -> Data {
        // MPEG-1 Layer III, 32 kbps, 44.1 kHz, mono: 104 bytes and 1,152 samples per frame.
        let frame = Data([0xFF, 0xFB, 0x10, 0xC0]) + Data(count: 100)
        let frameCount = seconds * 44_100 / 1_152
        return (0..<frameCount).reduce(into: Data(capacity: frameCount * frame.count)) { data, _ in
            data.append(frame)
        }
    }

    @Test("Playing from a time starts an episode there")
    func test_playFrom_startsThere() async throws {
        try await withDownloadedEpisode { player in
            await player.play(episode: episode, from: 20)

            #expect(player.isPlaying)
            #expect(abs(player.currentTime - 20) < 2)
        }
    }

    @Test("Playing from a time doesn't pause an episode that's already playing")
    func test_playFrom_whilePlaying_keepsPlaying() async throws {
        try await withDownloadedEpisode { player in
            await player.play(episode: episode)
            try #require(player.isPlaying)

            await player.play(episode: episode, from: 30)

            #expect(player.isPlaying)
            #expect(abs(player.currentTime - 30) < 2)
        }
    }

    @Test("Playing from a time resumes a paused episode")
    func test_playFrom_whilePaused_resumes() async throws {
        try await withDownloadedEpisode { player in
            await player.play(episode: episode)
            player.togglePlayPause()
            try #require(!player.isPlaying)

            await player.play(episode: episode, from: 40)

            #expect(player.isPlaying)
            #expect(abs(player.currentTime - 40) < 2)
        }
    }
}

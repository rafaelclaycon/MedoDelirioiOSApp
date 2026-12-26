//
//  AudioPlayerTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 25/12/26.
//

import AVFoundation
import Testing
@testable import MedoDelirio

@MainActor
@Suite(.serialized)
final class AudioPlayerTests {

    /// Stands in for the audio session, getting ready only when the test says so.
    @MainActor
    private final class FakeSession {
        private(set) var activations = 0
        private var waiting: [CheckedContinuation<Void, Error>] = []

        func activate() async throws {
            activations += 1
            try await withCheckedThrowingContinuation { waiting.append($0) }
        }

        func finish(throwing error: Error? = nil) {
            let continuations = waiting
            waiting = []
            for continuation in continuations {
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
        }
    }

    private struct SomeError: Error {}

    private let session = FakeSession()
    private let url: URL
    private var updates: [AudioPlayer.Activity?] = []

    init() throws {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
        try Self.writeSilence(to: url, seconds: 5)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    private func makePlayer() throws -> AudioPlayer {
        let player = AudioPlayer(
            url: url,
            activateSession: { [session] in try await session.activate() },
            update: { [weak self] state in self?.updates.append(state?.activity) }
        )
        return try #require(player)
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<1000 where !condition() {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(condition())
    }

    @Test
    func play_shouldCountAsPlaying_whileSessionGetsReady() async throws {
        let player = try makePlayer()

        player.togglePlay()

        #expect(player.isPlaying)
        #expect(player.activity == .playing)
        #expect(!player.isPaused)

        try await waitUntil { session.activations == 1 }
        #expect(player.state.currentTime == 0)

        session.finish()
        try await waitUntil { player.state.currentTime > 0 }
        #expect(player.activity == .playing)
        player.cancel()
    }

    @Test
    func secondTap_whileSessionGetsReady_shouldNotPlay() async throws {
        let player = try makePlayer()
        player.togglePlay()
        try await waitUntil { session.activations == 1 }

        player.togglePlay()
        session.finish()
        try await Task.sleep(for: .milliseconds(150))

        #expect(!player.isPlaying)
        #expect(player.state.currentTime == 0)
        // A "stopped" here would make a playlist jump to the next sound.
        #expect(updates.isEmpty)
    }

    @Test
    func thirdTap_shouldPlay_evenIfSecondCalledOffTheFirst() async throws {
        let player = try makePlayer()
        player.togglePlay()
        player.togglePlay()
        player.togglePlay()
        #expect(player.isPlaying)

        try await waitUntil { session.activations >= 1 }
        try await Task.sleep(for: .milliseconds(50))
        session.finish()

        try await waitUntil { player.state.currentTime > 0 }
        player.cancel()
    }

    @Test
    func cancel_whileSessionGetsReady_shouldNotPlay() async throws {
        let player = try makePlayer()
        player.togglePlay()
        try await waitUntil { session.activations == 1 }

        player.cancel()
        session.finish()
        try await Task.sleep(for: .milliseconds(150))

        #expect(!player.isPlaying)
        #expect(player.state.currentTime == 0)
    }

    @Test
    func play_whenSessionFails_shouldReportStopped() async throws {
        let player = try makePlayer()
        player.togglePlay()
        try await waitUntil { session.activations == 1 }

        session.finish(throwing: SomeError())
        try await waitUntil { !updates.isEmpty }

        #expect(updates == [.stopped])
        #expect(!player.isPlaying)
    }

    @Test
    func togglingWhilePlaying_shouldPauseAndResume() async throws {
        let player = try makePlayer()
        player.togglePlay()
        try await waitUntil { session.activations == 1 }
        session.finish()
        try await waitUntil { player.state.currentTime > 0 }

        player.togglePlay()
        #expect(player.isPaused)
        #expect(updates.last == .some(.paused))
        let pausedAt = player.state.currentTime

        player.togglePlay()
        try await waitUntil { session.activations == 2 }
        session.finish()
        try await waitUntil { player.state.currentTime > pausedAt }
        player.cancel()
        // Not right away: the pause waits its turn if sound was only just starting.
        try await waitUntil { !player.isPlaying }
    }

    @Test
    func finishing_shouldReportStopped_onTheMainThread() async throws {
        try Self.writeSilence(to: url, seconds: 0.2)
        var stoppedOnMainThread: Bool?
        let player = AudioPlayer(url: url, activateSession: {}, update: { state in
            if state?.activity == .stopped { stoppedOnMainThread = Thread.isMainThread }
        })
        try #require(player != nil)

        player?.togglePlay()

        try await waitUntil { stoppedOnMainThread != nil }
        #expect(stoppedOnMainThread == true)
    }

    // MARK: - Audio Session

    /// Records where each call lands.
    private final class SpyPlayer: AVAudioPlayer, @unchecked Sendable {
        nonisolated(unsafe) var calls: [String] = []

        private func log(_ name: String) {
            calls.append(Thread.isMainThread ? "\(name) on main" : name)
        }

        override func play() -> Bool { log("play"); return true }
        override func prepareToPlay() -> Bool { log("prepare"); return true }
        override func pause() { log("pause") }
    }

    @Test
    func audioSession_shouldRunInOrder_awayFromTheMainThread() async throws {
        let spy = try SpyPlayer(contentsOf: url)

        await AudioSession.prepareToPlay(spy)
        let firstPlay = Task { await AudioSession.play(spy) }
        await firstPlay.value
        AudioSession.pause(spy)
        await AudioSession.play(spy)

        #expect(spy.calls == ["prepare", "play", "pause", "play"])
    }

    private static func writeSilence(to url: URL, seconds: Double) throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1))
        let frames = AVAudioFrameCount(44_100 * seconds)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
    }
}

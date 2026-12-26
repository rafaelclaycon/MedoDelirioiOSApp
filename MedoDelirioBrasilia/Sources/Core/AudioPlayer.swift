//
//  AudioPlayer.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 19/05/22.
//

import AVFoundation
import Foundation

/// A class that manages audio playback using `AVAudioPlayer` with additional state management and updates.
///
/// This class supports toggling playback, tracking playback progress, and notifying about state changes.
/// It is designed to be used as a singleton with the `shared` property.
///
/// - Note: Sound starts in the background. Until it does, the player already counts as playing.
final class AudioPlayer: NSObject, AVAudioPlayerDelegate {

    enum Activity {
        case stopped
        case playing
        case paused
    }

    struct State {
        var currentTime: TimeInterval
        var duration: TimeInterval
        var activity: Activity
    }

    private var audioPlayer: AVAudioPlayer
    private var timer: Timer?
    private var update: (State?) -> Void
    private let activateSession: () async throws -> Void
    /// Set from the moment playing is asked for until sound starts.
    private var startTask: Task<Void, Never>?

    static var shared: AudioPlayer?

    init?(
        url: URL,
        activateSession: @escaping () async throws -> Void = { try await AudioSession.activate() },
        update: @escaping (State?) -> Void
    ) {
        if let player = try? AVAudioPlayer(contentsOf: url) {
            audioPlayer = player
            self.activateSession = activateSession
            self.update = update
        } else {
            return nil
        }

        super.init()

        audioPlayer.delegate = self
    }

    func togglePlay() {
        if isPlaying {
            stop()
        } else {
            start()
        }
    }

    private func start() {
        startTask = Task { @MainActor [weak self, activateSession, audioPlayer] in
            let isSessionActive = (try? await activateSession()) != nil
            guard !Task.isCancelled else { return }
            if isSessionActive {
                await AudioSession.play(audioPlayer)
            }
            guard let self, !Task.isCancelled else { return }
            startTask = nil

            guard isSessionActive else {
                notify()
                return
            }

            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                guard let s = self else { return }
                s.notify()
            }
        }
    }

    /// Returns whether there was a start to call off.
    private func cancelStart() -> Bool {
        guard let startTask else { return false }
        startTask.cancel()
        self.startTask = nil
        AudioSession.pause(audioPlayer)
        return true
    }

    var state: AudioPlayer.State {
        State(currentTime: audioPlayer.currentTime, duration: audioPlayer.duration, activity: activity)
    }

    func notify() {
        update(state)
    }

    func setProgress(_ time: TimeInterval) {
        audioPlayer.currentTime = time
        notify()
    }

    func audioPlayerDidFinishPlaying(_: AVAudioPlayer, successfully flag: Bool) {
        // Not promised to be on the main thread, now that playing starts away from it.
        DispatchQueue.main.async { [weak self] in
            self?.playbackDidFinish(successfully: flag)
        }
    }

    private func playbackDidFinish(successfully flag: Bool) {
        timer?.invalidate()
        timer = nil
        if flag {
            notify()
        } else {
            update(nil)
        }
    }

    var duration: TimeInterval {
        audioPlayer.duration
    }

    var activity: Activity {
        isPlaying ? .playing : isPaused ? .paused : .stopped
    }
    
    var isPlaying: Bool {
        startTask != nil || audioPlayer.isPlaying
    }

    var isPaused: Bool {
        !isPlaying && audioPlayer.currentTime > 0
    }
    
    func stop() {
        // Barely anything was heard, and saying it stopped would make a playlist move on.
        guard !cancelStart() else { return }
        audioPlayer.pause()
        timer?.invalidate()
        timer = nil
        notify()
    }

    func cancel() {
        timer?.invalidate()
        guard !cancelStart() else { return }
        audioPlayer.stop()
    }
    
    func prepareToPlay() {
        Task { @MainActor [activateSession, audioPlayer] in
            guard (try? await activateSession()) != nil else { return }
            await AudioSession.prepareToPlay(audioPlayer)
        }
    }

    deinit {
        cancel()
    }
}

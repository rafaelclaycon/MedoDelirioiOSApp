//
//  AudioSession.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 25/12/26.
//

import AVFoundation

/// Turns the app's audio session on and off, and starts players, away from the main thread.
///
/// All of it blocks until the system is done and would freeze the screen meanwhile. That
/// includes `AVAudioPlayer`'s own `play()` and `prepareToPlay()`, which turn the session on
/// by themselves on an iPhone, even when it's already on.
///
/// Calls run one at a time, in the order they were made, so a pause right after a play
/// always wins, and turning the session off for one player can't undo turning it on for
/// the next.
enum AudioSession {

    private static let queue = DispatchQueue(label: "AudioSession", qos: .userInitiated)

    // On the main actor so they join the queue the moment they're called, keeping the order.

    /// Returns once sound can be played. Audible even with the silent switch on.
    @MainActor
    static func activate(options: AVAudioSession.CategoryOptions = []) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                continuation.resume(with: Result {
                    let session = AVAudioSession.sharedInstance()
                    try session.setCategory(.playback, mode: .default, options: options)
                    try session.setActive(true)
                })
            }
        }
    }

    /// Returns once the player has started.
    @MainActor
    static func play(_ player: AVAudioPlayer) async {
        await withCheckedContinuation { continuation in
            queue.async {
                player.play()
                continuation.resume()
            }
        }
    }

    @MainActor
    static func prepareToPlay(_ player: AVAudioPlayer) async {
        await withCheckedContinuation { continuation in
            queue.async {
                player.prepareToPlay()
                continuation.resume()
            }
        }
    }

    /// For a player that may still be starting. One known to be playing can be paused directly.
    static func pause(_ player: AVAudioPlayer) {
        queue.async {
            player.pause()
        }
    }

    /// Lets other apps know they can resume what they were playing.
    static func deactivate() {
        queue.async {
            // Fails if the session was never active, which is fine.
            try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        }
    }
}

//
//  TrendsUploader.swift
//  MedoDelirioBrasilia
//

import UIKit

/// Sends plays and shares to the server a few seconds after they happen.
///
/// Both are saved locally first (see `Logger`) and stay pending until the server takes
/// them, so a failed upload loses nothing: the next one, a launch or a return to the app
/// tries again. The server ignores IDs it already has.
@MainActor
final class TrendsUploader {

    static let plays = TrendsUploader(
        isEnabled: isSharingEnabled,
        send: { _ = await Podium.shared.sendPlayLogsToServer() }
    )

    /// Apart from `plays`, so trouble with one never holds up the other.
    static let shares = TrendsUploader(
        isEnabled: isSharingEnabled,
        send: { _ = await Podium.shared.sendShareCountStatsToServer() }
    )

    private static func isSharingEnabled() -> Bool {
        UserSettings().getEnableTrends() && UserSettings().getEnableShareUserPersonalTrends()
    }

    /// Long enough for someone tapping through sounds to cost one request instead of
    /// several, short enough to still count as "now".
    static let delay: Duration = .seconds(5)

    private let delay: Duration
    private let isEnabled: @MainActor () -> Bool
    private let send: () async -> Void

    private var scheduled: Task<Void, Never>?
    private var isSending = false
    /// Asked to send during an upload, which may have already read what was pending.
    private var shouldSendAgain = false

    init(
        delay: Duration = TrendsUploader.delay,
        isEnabled: @escaping @MainActor () -> Bool,
        send: @escaping () async -> Void
    ) {
        self.delay = delay
        self.isEnabled = isEnabled
        self.send = send
    }

    /// Counts from the first play or share, not the last: the ones that follow ride along,
    /// and someone who never stops tapping doesn't hold the upload back.
    func somethingWasLogged() {
        guard scheduled == nil, isEnabled() else { return }
        scheduled = Task { [delay] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            // `sendNow` cancels whatever is scheduled, and this very task would take the
            // request down with it.
            scheduled = nil
            await sendNow()
        }
    }

    /// Leaving the app: sends what's waiting while there's still time to.
    func appDidEnterBackground() {
        guard scheduled != nil else { return }
        Task { await sendNow() }
    }

    /// Sends whatever is pending, one upload at a time.
    func sendNow() async {
        scheduled?.cancel()
        scheduled = nil

        // Checked here too, since the setting can change while an upload waits.
        guard isEnabled() else { return }
        guard !isSending else {
            shouldSendAgain = true
            return
        }

        isSending = true
        let extraTime = ExtraTime(taskName: "EnvioDeTendencias")
        repeat {
            shouldSendAgain = false
            await send()
        } while shouldSendAgain
        extraTime.end()
        isSending = false
    }
}

/// Keeps the app running for a moment if the user leaves in the middle of an upload.
@MainActor
final class ExtraTime {

    private var id = UIBackgroundTaskIdentifier.invalid

    init(taskName: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: taskName) { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

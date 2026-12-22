//
//  SearchTracker.swift
//  MedoDelirioBrasilia
//

import Foundation

/// Decides when a search is finished and sends it once.
///
/// Results change as people type, so most of what the search field goes through isn't a
/// search. One counts when its results stayed on screen for a moment, and it's sent when
/// the person moves on: starts another search, clears the field, plays a result or leaves
/// the screen.
/// Someone who pauses at "bolso" and goes on to "bolsonaro" searched once, for "bolsonaro".
@MainActor
final class SearchTracker {

    private let minimumTime: Duration
    private let isEnabled: () -> Bool
    private let send: (ServerSearch) async -> Void

    private var onScreen: (search: ServerSearch, since: ContinuousClock.Instant)?
    private var pending: ServerSearch?

    init(
        minimumTime: Duration = .seconds(1.5),
        isEnabled: @escaping () -> Bool = { UsageData.isEnabled },
        send: @escaping (ServerSearch) async -> Void = SearchTracker.post
    ) {
        self.minimumTime = minimumTime
        self.isEnabled = isEnabled
        self.send = send
    }

    /// The text or the mode changed, before there are results for it.
    func searchChanged(to text: String, mode: SearchMode) {
        keepWhatWasOnScreen()
        guard let pending else { return }

        let new = SearchTerm.normalize(text)
        let isSameSearch = pending.mode == mode.serverName && !new.isEmpty
            && (new.hasPrefix(pending.text) || pending.text.hasPrefix(new))
        if !isSameSearch { sendPending() }
    }

    /// Everything the search found is on screen.
    func resultsShown(for text: String, mode: SearchMode, foundResults: Bool) {
        guard let term = SearchTerm.clean(text) else { return }
        let search = ServerSearch(
            installId: AppPersistentMemory.shared.customInstallId,
            text: term,
            mode: mode.serverName,
            foundResults: foundResults,
            dateTime: Date.now.iso8601withFractionalSeconds
        )
        onScreen = (search, .now)
    }

    /// The person played something they found, so that was the search, however quick.
    func resultPlayed() {
        if let onScreen { pending = onScreen.search }
        onScreen = nil
        sendPending()
    }

    /// The person left the search.
    func finish() {
        keepWhatWasOnScreen()
        sendPending()
    }

    private func keepWhatWasOnScreen() {
        defer { onScreen = nil }
        guard let onScreen, ContinuousClock.now - onScreen.since >= minimumTime else { return }
        // Erasing what was typed isn't a search for what's left.
        if let pending, pending.mode == onScreen.search.mode,
           pending.text != onScreen.search.text, pending.text.hasPrefix(onScreen.search.text) { return }
        pending = onScreen.search
    }

    private func sendPending() {
        guard let search = pending else { return }
        pending = nil
        guard isEnabled() else { return }
        Task { await send(search) }
    }

    /// Best effort: one that fails is lost, which is better than keeping a list of searches
    /// on the device to try again.
    private static func post(_ search: ServerSearch) async {
        guard let url = URL(string: APIClient.shared.serverPath + "v4/searches") else { return }
        try? await APIClient.shared.post(to: url, body: search)
    }
}

private extension SearchMode {

    var serverName: String {
        switch self {
        case .virgulas: "virgulas"
        case .episodios: "episodios"
        }
    }
}

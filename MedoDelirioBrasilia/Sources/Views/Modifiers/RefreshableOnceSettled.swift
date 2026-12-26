//
//  RefreshableOnceSettled.swift
//  MedoDelirioBrasilia
//

import SwiftUI

extension View {

    /// `refreshable` for scroll views whose refresh can be quick. iOS leaves the page stuck
    /// low when a refresh ends while the page is still sliding back after the finger lifts,
    /// so this one only ends once the page has stopped moving.
    func refreshableOnceSettled(action: @escaping @MainActor () async -> Void) -> some View {
        modifier(RefreshableOnceSettled(action: action))
    }
}

private struct RefreshableOnceSettled: ViewModifier {

    let action: @MainActor () async -> Void

    @State private var scroll = ScrollActivity()

    func body(content: Content) -> some View {
        content
            .refreshable {
                await action()
                await scroll.waitUntilSettled()
            }
            .onScrollPhaseChange { _, newPhase in
                scroll.isMoving = newPhase.isScrolling
            }
    }
}

/// A class so that a scroll doesn't make the view update.
@MainActor
final class ScrollActivity {

    var isMoving = false

    /// Also returns when the refresh is cancelled, like when the screen goes away.
    func waitUntilSettled() async {
        while isMoving {
            do {
                try await Task.sleep(for: .milliseconds(50))
            } catch {
                return
            }
        }
    }
}

//
//  VisitReporter.swift
//  MedoDelirioBrasilia
//

import Foundation

/// Reports when someone opens the app and when they leave it, once each per visit.
///
/// Control center and alerts also make the scene inactive and active again, but only going
/// to the background ends a visit. Locking the phone and switching apps both count.
@MainActor
final class VisitReporter {

    private let analyticsService: AnalyticsServiceProtocol
    private var isVisiting = false

    init(analyticsService: AnalyticsServiceProtocol = AnalyticsService()) {
        self.analyticsService = analyticsService
    }

    @discardableResult
    func appBecameActive() -> Task<Void, Never>? {
        guard !isVisiting else { return nil }
        isVisiting = true
        return Task { await analyticsService.send(originatingScreen: "MainView", action: "didOpenApp") }
    }

    /// The system suspends the app moments after this, so it asks for time to send first.
    @discardableResult
    func appEnteredBackground() -> Task<Void, Never>? {
        guard isVisiting else { return nil }
        isVisiting = false
        let extraTime = ExtraTime(taskName: "EnvioDeSaidaDoApp")
        return Task {
            await analyticsService.send(originatingScreen: "MainView", action: "didLeaveApp")
            extraTime.end()
        }
    }
}

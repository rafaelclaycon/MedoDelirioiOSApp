//
//  LongUpdateBannerTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

/// The banner's time line shows up only for waits worth planning around.
struct LongUpdateBannerTests {

    @Test
    func timeRemaining_underAMinute_shouldShowNothing() {
        #expect(LongUpdateBanner.timeRemainingText(secondsRemaining: 45, completed: 200, total: 359) == nil)
    }

    @Test
    func timeRemaining_overAMinute_shouldRoundUpToWholeMinutes() {
        #expect(LongUpdateBanner.timeRemainingText(secondsRemaining: 95, completed: 80, total: 359) == "Cerca de 2 minutos restantes")
    }

    @Test
    func timeRemaining_beforeATenthIsDone_shouldWaitForTheEstimateToSettle() {
        #expect(LongUpdateBanner.timeRemainingText(secondsRemaining: 600, completed: 10, total: 359) == nil)
    }

    @Test
    func timeRemaining_withoutAnEstimate_shouldShowNothing() {
        #expect(LongUpdateBanner.timeRemainingText(secondsRemaining: nil, completed: 200, total: 359) == nil)
    }
}

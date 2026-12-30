//
//  DoubleExtensionTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

struct DoubleExtensionTests {

    @Test(arguments: [0.0, 0.5, 0.99])
    func minuteSecondFormattedPretty_belowOneSecond_showsLessThanOneSecond(value: Double) {
        #expect(value.minuteSecondFormattedPretty == "< 1 s")
    }

    @Test func minuteSecondFormattedPretty_atOrAboveOneSecond_matchesPlainFormatting() {
        let value = 65.0
        #expect(value.minuteSecondFormattedPretty == value.minuteSecondFormatted)
    }

    @Test func minuteSecondFormatted_usesColonSeparatedMinutesAndSeconds() {
        // The exact digits come from DateComponentsFormatter, which is OS/locale
        // specific, so assert the shape rather than a literal string.
        let formatted = 65.0.minuteSecondFormatted
        #expect(!formatted.isEmpty)
        #expect(formatted.contains(":"))
    }
}

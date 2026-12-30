//
//  TimeIntervalExtensionTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

struct TimeIntervalExtensionTests {

    @Test(arguments: [
        (TimeInterval(0), "0:00"),
        (TimeInterval(5), "0:05"),
        (TimeInterval(59), "0:59"),
        (TimeInterval(60), "1:00"),
        (TimeInterval(65), "1:05"),
        (TimeInterval(600), "10:00"),
        (TimeInterval(3600), "1:00:00"),
        (TimeInterval(3661), "1:01:01"),
    ])
    func asPlaybackTime_formatsMinutesAndHours(value: TimeInterval, expected: String) {
        #expect(value.asPlaybackTime == expected)
    }

    @Test func asPlaybackTime_truncatesFractionalSeconds() {
        #expect(TimeInterval(59.9).asPlaybackTime == "0:59")
    }

    @Test func asPlaybackTime_clampsNegativeValuesToZero() {
        #expect(TimeInterval(-5).asPlaybackTime == "0:00")
    }
}

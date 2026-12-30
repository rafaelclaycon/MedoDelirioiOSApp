//
//  DateExtensionTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 11/10/22.
//

@testable import MedoDelirio
import Testing
import Foundation

struct DateExtensionTests {

    @Test func `One minute has passed a day earlier`() {
        var dayComponent = DateComponents()
        dayComponent.day = -1
        let calendar = Calendar.current
        let originalDate = calendar.date(byAdding: dayComponent, to: .now)!

        #expect(originalDate.minutesPassed(1))
    }

    @Test func `One minute has passed a week earlier`() {
        var dayComponent = DateComponents()
        dayComponent.day = -7
        let calendar = Calendar.current
        let originalDate = calendar.date(byAdding: dayComponent, to: .now)!

        #expect(originalDate.minutesPassed(1))
    }

    @Test func `One minute has passed five minutes earlier`() {
        var dayComponent = DateComponents()
        dayComponent.minute = -5

        let originalDate = Calendar.current.date(byAdding: dayComponent, to: .now)!

        #expect(originalDate.minutesPassed(1))
    }

    @Test func `One minute has not passed after half a minute`() {
        var dayComponent = DateComponents()
        dayComponent.second = -30

        let originalDate = Calendar.current.date(byAdding: dayComponent, to: .now)!

        #expect(!originalDate.minutesPassed(1))
    }

    @Test func `One minute has passed exactly one minute earlier`() {
        var dayComponent = DateComponents()
        dayComponent.minute = -1

        let originalDate = Calendar.current.date(byAdding: dayComponent, to: .now)!

        #expect(originalDate.minutesPassed(1))
    }

    @Test func `dateAsString going back seven days`() {
        let isoDate = "2022-10-12T10:17:00+0000"

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX") // set locale to reliable US_POSIX
        dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        let date = dateFormatter.date(from: isoDate)!

        #expect(Date.dateAsString(addingDays: -7, referenceDate: date) == "2022-10-05")
    }

    @Test func `dateAsString going back thirty days`() {
        let isoDate = "2022-10-12T10:17:00+0000"

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX") // set locale to reliable US_POSIX
        dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        let date = dateFormatter.date(from: isoDate)!

        #expect(Date.dateAsString(addingDays: -30, referenceDate: date) == "2022-09-12")
    }

    @Test func `Sixty minutes have not passed after five minutes`() {
        var dayComponent = DateComponents()
        dayComponent.minute = -5

        let originalDate = Calendar.current.date(byAdding: dayComponent, to: .now)!

        #expect(!originalDate.minutesPassed(60))
    }

    @Test func `Sixty minutes have passed a week earlier`() {
        var dayComponent = DateComponents()
        dayComponent.day = -7
        let calendar = Calendar.current
        let originalDate = calendar.date(byAdding: dayComponent, to: .now)!

        #expect(originalDate.minutesPassed(60))
    }

    @Test func `Sixty minutes have passed exactly one hour earlier`() {
        var dayComponent = DateComponents()
        dayComponent.hour = -1
        let calendar = Calendar.current
        let originalDate = calendar.date(byAdding: dayComponent, to: .now)!

        #expect(originalDate.minutesPassed(60))
    }
}

//
//  VisitReporterTests.swift
//  MedoDelirioBrasiliaTests
//

import Testing
@testable import MedoDelirio

@MainActor
struct VisitReporterTests {

    private let analytics = FakeAnalyticsService()

    @Test("Opening and leaving are reported once each per visit")
    func eachVisitIsReported() async {
        let sut = VisitReporter(analyticsService: analytics)

        await sut.appBecameActive()?.value
        await sut.appEnteredBackground()?.value
        await sut.appBecameActive()?.value
        await sut.appEnteredBackground()?.value

        #expect(analytics.sentEvents.map(\.action) == ["didOpenApp", "didLeaveApp", "didOpenApp", "didLeaveApp"])
        #expect(analytics.sentEvents.allSatisfy { $0.originatingScreen == "MainView" })
    }

    @Test("Becoming active again without leaving, as after control center, isn't an opening")
    func interruptionsAreNotOpenings() async {
        let sut = VisitReporter(analyticsService: analytics)

        await sut.appBecameActive()?.value
        await sut.appBecameActive()?.value

        #expect(analytics.sentEvents.map(\.action) == ["didOpenApp"])
    }

    @Test("The system running the app in the background isn't someone leaving")
    func backgroundLaunchIsNotAnExit() async {
        let sut = VisitReporter(analyticsService: analytics)

        await sut.appEnteredBackground()?.value

        #expect(analytics.sentEvents.isEmpty)
    }
}

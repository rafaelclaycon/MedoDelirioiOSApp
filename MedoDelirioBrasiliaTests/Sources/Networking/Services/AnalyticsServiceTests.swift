//
//  AnalyticsServiceTests.swift
//  MedoDelirioBrasiliaTests
//

import Testing
import Foundation
@testable import MedoDelirio

struct AnalyticsServiceTests {

    @Test(arguments: [true, false])
    func events_areOnlySentWithUsageDataOn(isEnabled: Bool) async {
        let apiClient = FakeAPIClient()
        apiClient.serverPath = "https://example.com/api/"
        let sut = AnalyticsService(apiClient: apiClient, isEnabled: { isEnabled })

        await sut.send(originatingScreen: "Test", action: "didTest")
        await sut.send(currentScreen: "Test", folderName: "Pasta", action: "didTest")

        #expect(apiClient.postedUsageMetrics.count == (isEnabled ? 2 : 0))
    }

    @Test
    func usageData_isOnUntilTurnedOff() throws {
        let defaults = try #require(UserDefaults(suiteName: "AnalyticsServiceTests"))
        defer { defaults.removePersistentDomain(forName: "AnalyticsServiceTests") }
        let settings = UserSettings(userDefaults: defaults)

        #expect(settings.getEnableUsageData())
        settings.setEnableUsageData(to: false)
        #expect(!settings.getEnableUsageData())
    }
}

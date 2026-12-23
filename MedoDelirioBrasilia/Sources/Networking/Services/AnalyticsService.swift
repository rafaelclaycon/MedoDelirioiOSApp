//
//  Analytics.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 26/11/23.
//

import UIKit

protocol AnalyticsServiceProtocol {

    func send(originatingScreen: String, action: String) async
}

final class AnalyticsService: AnalyticsServiceProtocol {

    private let apiClient: APIClientProtocol
    private let isEnabled: () -> Bool

    // MARK: - Initializer

    init(
        apiClient: APIClientProtocol = APIClient.shared,
        isEnabled: @escaping () -> Bool = { UsageData.isEnabled }
    ) {
        self.apiClient = apiClient
        self.isEnabled = isEnabled
    }

    /// Every event is also left as a crash breadcrumb (`Breadcrumbs`), which only goes
    /// anywhere as part of a crash report. With usage data off, that's all that happens.
    ///
    /// Never put a folder's name in an event: people name their own folders, and the privacy
    /// policy says the names stay on the device.
    func send(
        originatingScreen: String = "",
        action: String
    ) async {
        Breadcrumbs.leave(originatingScreen.isEmpty ? action : "\(originatingScreen): \(action)")
        guard isEnabled() else { return }
        do {
            let usageMetric = await UsageMetric(
                customInstallId: AppPersistentMemory.shared.customInstallId,
                originatingScreen: originatingScreen,
                destinationScreen: action,
                systemName: UIDevice.current.systemName,
                isiOSAppOnMac: ProcessInfo.processInfo.isiOSAppOnMac,
                appVersion: Versioneer.appVersion,
                dateTime: Date.now.iso8601withFractionalSeconds,
                currentTimeZone: TimeZone.current.abbreviation() ?? ""
            )
            let url = URL(string: apiClient.serverPath + "v2/usage-metric")!
            try await apiClient.post(to: url, body: usageMetric)
        } catch {
            print("Error sending analytics: \(error.localizedDescription)")
        }
    }
}

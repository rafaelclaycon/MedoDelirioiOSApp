//
//  UsageData.swift
//  MedoDelirioBrasilia
//

import FirebaseAnalytics
import FirebaseCore
import Foundation

/// "Enviar dados de uso" in Settings > Privacidade: the events in `AnalyticsService`, what
/// people search for and Firebase Analytics.
///
/// Plays and shares have their own switch, in Tendências. Crash reports and the daily
/// signal that counts installs don't depend on either. That signal also says whether this
/// is on, which is how the admin knows how many people turned it off.
enum UsageData {

    static var isEnabled: Bool {
        UserSettings().getEnableUsageData()
    }

    static func setEnabled(_ isEnabled: Bool) {
        UserSettings().setEnableUsageData(to: isEnabled)
        // Firebase remembers this across launches.
        guard FirebaseApp.app() != nil else { return }
        Analytics.setAnalyticsCollectionEnabled(isEnabled)
    }
}

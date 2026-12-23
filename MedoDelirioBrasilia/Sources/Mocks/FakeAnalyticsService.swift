//
//  FakeAnalyticsService.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 16/04/25.
//

import Foundation

final class FakeAnalyticsService: AnalyticsServiceProtocol {

    var didCallSendOriginatingScreen = false
    var sentEvents: [(originatingScreen: String, action: String)] = []

    func send(originatingScreen: String, action: String) async {
        didCallSendOriginatingScreen = true
        sentEvents.append((originatingScreen, action))
    }
}

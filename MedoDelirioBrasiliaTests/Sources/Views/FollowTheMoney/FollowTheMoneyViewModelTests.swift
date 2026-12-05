//
//  FollowTheMoneyViewModelTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 05/12/26.
//

import Testing
import Foundation
@testable import MedoDelirio

/// The "Eu doei" and "Tô fora da estreia" buttons: what they remember on the device and what
/// happens when the server can't be reached.
@MainActor
struct FollowTheMoneyViewModelTests {

    private final class FakePledgeService: PledgeServiceProtocol {

        var shouldFail = false
        private(set) var pledged: Set<PledgeKind> = []

        func counts() async throws -> PledgeCounts {
            if shouldFail { throw URLError(.notConnectedToInternet) }
            return current
        }

        func pledge(_ kind: PledgeKind) async throws -> PledgeCounts {
            if shouldFail { throw URLError(.notConnectedToInternet) }
            pledged.insert(kind)
            return current
        }

        func withdraw(_ kind: PledgeKind) async throws -> PledgeCounts {
            if shouldFail { throw URLError(.notConnectedToInternet) }
            pledged.remove(kind)
            return current
        }

        private var current: PledgeCounts {
            PledgeCounts(
                donated: pledged.contains(.donated) ? 11 : 10,
                skippingPremiere: pledged.contains(.skippingPremiere) ? 21 : 20,
                people: pledged.isEmpty ? 25 : 26
            )
        }
    }

    private func makeDefaults() -> UserDefaults {
        let name = "FollowTheMoneyViewModelTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test
    func toggle_pledgesThenWithdraws_andUpdatesTheCounter() async {
        let service = FakePledgeService()
        let viewModel = FollowTheMoneyView.ViewModel(service: service, userDefaults: makeDefaults())

        await viewModel.toggle(.skippingPremiere)
        #expect(viewModel.isPledged(.skippingPremiere))
        #expect(viewModel.counts == PledgeCounts(donated: 10, skippingPremiere: 21, people: 26))

        await viewModel.toggle(.skippingPremiere)
        #expect(!viewModel.isPledged(.skippingPremiere))
        #expect(viewModel.counts == PledgeCounts(donated: 10, skippingPremiere: 20, people: 25))
    }

    @Test
    func toggle_isRememberedOnTheDevice() async {
        let defaults = makeDefaults()
        let viewModel = FollowTheMoneyView.ViewModel(service: FakePledgeService(), userDefaults: defaults)

        await viewModel.toggle(.donated)

        let reopened = FollowTheMoneyView.ViewModel(service: FakePledgeService(), userDefaults: defaults)
        #expect(reopened.isPledged(.donated))
        #expect(!reopened.isPledged(.skippingPremiere))
    }

    @Test
    func toggle_whenTheServerFails_putsTheButtonBack() async {
        let defaults = makeDefaults()
        let service = FakePledgeService()
        service.shouldFail = true
        let viewModel = FollowTheMoneyView.ViewModel(service: service, userDefaults: defaults)

        await viewModel.toggle(.donated)

        #expect(!viewModel.isPledged(.donated))
        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.workingKind == nil)
        #expect(!FollowTheMoneyView.ViewModel(service: service, userDefaults: defaults).isPledged(.donated))
    }

    @Test
    func loadCounts_whenTheServerFails_keepsTheLastNumber() async {
        let service = FakePledgeService()
        let viewModel = FollowTheMoneyView.ViewModel(service: service, userDefaults: makeDefaults())

        await viewModel.loadCounts()
        service.shouldFail = true
        await viewModel.loadCounts()

        #expect(viewModel.counts == PledgeCounts(donated: 10, skippingPremiere: 20, people: 25))
    }
}

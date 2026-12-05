//
//  FollowTheMoneyView+ViewModel.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 05/12/26.
//

import Foundation

extension FollowTheMoneyView {

    /// The two buttons and the public counter. What this install pressed is kept on the
    /// device too, so the buttons show it before the server answers, and offline.
    @MainActor
    @Observable
    final class ViewModel {

        private(set) var counts: PledgeCounts?
        private(set) var pledged: Set<PledgeKind>
        /// The button whose request is on its way.
        private(set) var workingKind: PledgeKind?
        private(set) var errorMessage: String?

        @ObservationIgnored private let service: PledgeServiceProtocol
        @ObservationIgnored private let userDefaults: UserDefaults

        static let pledgesKey = "followTheMoneyPledges"

        init(
            service: PledgeServiceProtocol = PledgeService(),
            userDefaults: UserDefaults = .standard
        ) {
            self.service = service
            self.userDefaults = userDefaults
            let stored = userDefaults.stringArray(forKey: Self.pledgesKey) ?? []
            self.pledged = Set(stored.compactMap(PledgeKind.init(rawValue:)))
        }

        func isPledged(_ kind: PledgeKind) -> Bool {
            pledged.contains(kind)
        }

        /// Keeps the last number when the request fails: no counter beats a wrong one.
        func loadCounts() async {
            guard let counts = try? await service.counts() else { return }
            self.counts = counts
        }

        /// Presses or takes back a button. Shown as done right away, and put back if the
        /// server can't be reached.
        func toggle(_ kind: PledgeKind) async {
            guard workingKind == nil else { return }
            workingKind = kind
            errorMessage = nil
            defer { workingKind = nil }

            let wasPledged = pledged.contains(kind)
            setPledged(kind, !wasPledged)
            do {
                counts = wasPledged ? try await service.withdraw(kind) : try await service.pledge(kind)
                sendAnalytics(wasPledged ? "didWithdraw_\(kind.rawValue)" : "didPledge_\(kind.rawValue)")
            } catch {
                setPledged(kind, wasPledged)
                errorMessage = "Não deu pra registrar agora. Tenta de novo daqui a pouco?"
            }
        }

        func sendAnalytics(_ action: String) {
            Task {
                await AnalyticsService().send(originatingScreen: "FollowTheMoney", action: action)
            }
        }

        // MARK: - Private

        private func setPledged(_ kind: PledgeKind, _ isPledged: Bool) {
            if isPledged {
                pledged.insert(kind)
            } else {
                pledged.remove(kind)
            }
            userDefaults.set(pledged.map(\.rawValue).sorted(), forKey: Self.pledgesKey)
        }
    }
}

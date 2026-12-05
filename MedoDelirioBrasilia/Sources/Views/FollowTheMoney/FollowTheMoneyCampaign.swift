//
//  FollowTheMoneyCampaign.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 05/12/26.
//

import Foundation

/// What the server says about the "Siga o dinheiro" campaign for this version
/// (`GET v4/follow-the-money`).
struct FollowTheMoneyCampaign: Codable, Equatable {

    let show: Bool
    /// The organization's donation page. Nil while none is chosen, which hides the ask.
    let donationURL: String?
    /// "ANTRA".
    let donationOrganization: String?
}

/// The public counter. An install counts once per kind, and once in `people` however many
/// buttons it pressed.
struct PledgeCounts: Codable, Equatable {

    let donated: Int
    let skippingPremiere: Int
    let people: Int
}

enum PledgeKind: String, Codable, CaseIterable {
    case donated
    case skippingPremiere
}

protocol PledgeServiceProtocol {

    func counts() async throws -> PledgeCounts
    func pledge(_ kind: PledgeKind) async throws -> PledgeCounts
    func withdraw(_ kind: PledgeKind) async throws -> PledgeCounts
}

/// Talks to `v4/follow-the-money/pledge(s)`. Every call answers with the counter as it now
/// stands.
final class PledgeService: PledgeServiceProtocol {

    private let serverPath: String
    private let installId: String
    private let appVersion: String

    init(
        serverPath: String = APIConfig.apiURL,
        installId: String = AppPersistentMemory.shared.customInstallId,
        appVersion: String = Versioneer.appVersion
    ) {
        self.serverPath = serverPath
        self.installId = installId
        self.appVersion = appVersion
    }

    func counts() async throws -> PledgeCounts {
        try await send(URLRequest(url: try url("v4/follow-the-money/pledges")))
    }

    func pledge(_ kind: PledgeKind) async throws -> PledgeCounts {
        var request = URLRequest(url: try url("v4/follow-the-money/pledge"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(
            PledgeRequest(installId: installId, kind: kind, appVersion: appVersion)
        )
        return try await send(request)
    }

    func withdraw(_ kind: PledgeKind) async throws -> PledgeCounts {
        var request = URLRequest(url: try url("v4/follow-the-money/pledge/\(installId)/\(kind.rawValue)"))
        request.httpMethod = "DELETE"
        return try await send(request)
    }

    // MARK: - Private

    private struct PledgeRequest: Encodable {
        let installId: String
        let kind: PledgeKind
        let appVersion: String
    }

    private func url(_ path: String) throws -> URL {
        guard let url = URL(string: serverPath + path) else {
            throw APIClientError.unableToCreateUrlFor(path)
        }
        return url
    }

    private func send(_ request: URLRequest) async throws -> PledgeCounts {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIClientError.responseWasNotAnHTTPURLResponse
        }
        guard httpResponse.statusCode == 200 else {
            throw APIClientError.unexpectedStatusCode
        }
        return try JSONDecoder().decode(PledgeCounts.self, from: data)
    }
}

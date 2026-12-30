//
//  BannerRepositoryTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 30/12/26.
//

import Testing
import Foundation
@testable import MedoDelirio

struct BannerRepositoryTests {

    // MARK: - Helpers

    private func makeSUT(
        appVersion: String = "1.0"
    ) -> (BannerRepository, FakeAPIClient) {
        let api = FakeAPIClient()
        let sut = BannerRepository(apiClient: api, currentAppVersion: appVersion)
        return (sut, api)
    }

    private func json<T: Encodable>(_ value: T) throws -> Data {
        try JSONEncoder().encode(value)
    }

    private let anyError = APIClientError.unexpectedStatusCode

    // MARK: - dynamicBanner

    @Test("dynamicBanner returns the decoded banner on success")
    func dynamicBanner_decodesOnSuccess() async throws {
        let (sut, api) = makeSUT()
        let banner = DynamicBannerData(symbol: "star", title: "Hello", text: ["line"], buttons: [])
        api.getResponses["v4/dynamic-banner"] = try json(banner)

        let result = await sut.dynamicBanner()

        #expect(result?.title == "Hello")
        #expect(result?.symbol == "star")
    }

    @Test("dynamicBanner returns nil when the request fails")
    func dynamicBanner_nilOnError() async {
        let (sut, api) = makeSUT()
        api.getErrors["v4/dynamic-banner"] = anyError

        #expect(await sut.dynamicBanner() == nil)
    }

    // MARK: - showAnniversaryBanner (enabled gate + version exclusion)

    @Test("showAnniversaryBanner is false when the banner is disabled")
    func anniversary_falseWhenDisabled() async throws {
        let (sut, api) = makeSUT(appVersion: "1.0")
        api.getResponses["v4/anniversary-banner"] = try json(
            AnniversaryBannerData(enabled: false, excludedVersion: "9.9")
        )

        #expect(await sut.showAnniversaryBanner() == false)
    }

    @Test("showAnniversaryBanner is true when enabled and this version is not excluded")
    func anniversary_trueWhenEnabledAndNotExcluded() async throws {
        let (sut, api) = makeSUT(appVersion: "1.0")
        api.getResponses["v4/anniversary-banner"] = try json(
            AnniversaryBannerData(enabled: true, excludedVersion: "2.0")
        )

        #expect(await sut.showAnniversaryBanner() == true)
    }

    @Test("showAnniversaryBanner is false when enabled but this version is the excluded one")
    func anniversary_falseWhenThisVersionExcluded() async throws {
        let (sut, api) = makeSUT(appVersion: "1.0")
        api.getResponses["v4/anniversary-banner"] = try json(
            AnniversaryBannerData(enabled: true, excludedVersion: "1.0")
        )

        #expect(await sut.showAnniversaryBanner() == false)
    }

    @Test("showAnniversaryBanner is false when the request fails")
    func anniversary_falseOnError() async {
        let (sut, api) = makeSUT()
        api.getErrors["v4/anniversary-banner"] = anyError

        #expect(await sut.showAnniversaryBanner() == false)
    }

    // MARK: - showRetroBanner (passes appVersion as a query item)

    @Test("showRetroBanner returns the server's show flag")
    func retro_returnsServerFlag() async {
        let (sut, api) = makeSUT(appVersion: "1.0")
        api.getResponses["v4/retro-banner?appVersion=1.0"] = Data(#"{"show":true}"#.utf8)

        #expect(await sut.showRetroBanner() == true)

        api.getResponses["v4/retro-banner?appVersion=1.0"] = Data(#"{"show":false}"#.utf8)
        #expect(await sut.showRetroBanner() == false)
    }

    @Test("showRetroBanner returns nil when the request fails")
    func retro_nilOnError() async {
        let (sut, api) = makeSUT(appVersion: "1.0")
        api.getErrors["v4/retro-banner?appVersion=1.0"] = anyError

        #expect(await sut.showRetroBanner() == nil)
    }

    // MARK: - followTheMoneyCampaign

    @Test("followTheMoneyCampaign returns the decoded campaign on success")
    func followTheMoney_decodesOnSuccess() async throws {
        let (sut, api) = makeSUT(appVersion: "1.0")
        let campaign = FollowTheMoneyCampaign(
            show: true,
            donationURL: "https://example.org/donate",
            donationOrganization: "ANTRA"
        )
        api.getResponses["v4/follow-the-money?appVersion=1.0"] = try json(campaign)

        #expect(await sut.followTheMoneyCampaign() == campaign)
    }

    @Test("followTheMoneyCampaign returns nil when the request fails")
    func followTheMoney_nilOnError() async {
        let (sut, api) = makeSUT(appVersion: "1.0")
        api.getErrors["v4/follow-the-money?appVersion=1.0"] = anyError

        #expect(await sut.followTheMoneyCampaign() == nil)
    }
}

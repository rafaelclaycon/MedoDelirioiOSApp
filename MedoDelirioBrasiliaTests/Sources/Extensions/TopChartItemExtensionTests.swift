//
//  TopChartItemExtensionTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

struct TopChartItemExtensionTests {

    private func item(_ id: String) -> TopChartItem {
        TopChartItem(
            id: id,
            rankNumber: "",
            contentId: id,
            contentName: id,
            contentAuthorId: "a",
            contentAuthorName: "Autor",
            shareCount: 1
        )
    }

    @Test func ranked_whenEmpty_returnsEmpty() {
        #expect([TopChartItem]().ranked.isEmpty)
    }

    @Test func ranked_assignsOneBasedRankNumbersInOrder() {
        let result = [item("a"), item("b"), item("c")].ranked

        #expect(result.map(\.rankNumber) == ["1", "2", "3"])
    }

    @Test func ranked_preservesOrderAndOtherFields() {
        let result = [item("first"), item("second")].ranked

        #expect(result.map(\.contentId) == ["first", "second"])
        #expect(result.first?.contentName == "first")
        #expect(result.first?.shareCount == 1)
    }
}

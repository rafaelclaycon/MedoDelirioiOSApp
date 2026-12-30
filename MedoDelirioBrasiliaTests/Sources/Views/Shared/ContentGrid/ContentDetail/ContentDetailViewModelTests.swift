//
//  ContentDetailViewModelTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 30/12/26.
//

import Testing
@testable import MedoDelirio
import Foundation
import SwiftUI

@MainActor
struct ContentDetailViewModelTests {

    // MARK: - Helpers

    private struct TestError: Error {}

    private func makeSUT(
        content: AnyEquatableMedoContent = AnyEquatableMedoContent(Sound(id: "c1", title: "Som")),
        reactionId: String? = nil,
        apiClient: FakeAPIClient = FakeAPIClient(),
        openAuthor: @escaping (Author) -> Void = { _ in },
        openReaction: @escaping (Reaction) -> Void = { _ in },
        dismiss: @escaping () -> Void = {}
    ) -> ContentDetailView.ViewModel {
        ContentDetailView.ViewModel(
            content: content,
            openAuthorDetailsAction: openAuthor,
            authorId: nil,
            openReactionAction: openReaction,
            reactionId: reactionId,
            dismissAction: dismiss,
            apiClient: apiClient
        )
    }

    private func json<T: Encodable>(_ value: T) throws -> Data {
        try JSONEncoder().encode(value)
    }

    private let statsURL = "v3/sound-share-count-stats-for/c1"
    private let reactionsURL = "v4/reactions-for-sound/c1"

    // MARK: - loadStatistics

    @Test func loadStatistics_onSuccess_setsLoadedWithTheStats() async throws {
        let api = FakeAPIClient()
        let stats = ContentShareCountStats(totalShareCount: 12, lastWeekShareCount: 3, topMonth: "Março", topYear: "2026")
        api.getResponses[statsURL] = try json(stats)
        let sut = makeSUT(apiClient: api)

        await sut.onRetryLoadStatisticsSelected()

        #expect(sut.soundStatistics == .loaded(stats))
    }

    @Test func loadStatistics_whenNotFound_setsNoDataYet() async {
        let api = FakeAPIClient()
        api.getErrors[statsURL] = APIClientError.resourceNotFound
        let sut = makeSUT(apiClient: api)

        await sut.onRetryLoadStatisticsSelected()

        #expect(sut.soundStatistics == .noDataYet)
    }

    @Test func loadStatistics_onGenericFailure_setsError() async {
        let api = FakeAPIClient()
        api.getErrors[statsURL] = TestError()
        let sut = makeSUT(apiClient: api)

        await sut.onRetryLoadStatisticsSelected()

        guard case .error = sut.soundStatistics else {
            Issue.record("Expected an error state")
            return
        }
    }

    // MARK: - loadReactions

    @Test func loadReactions_onSuccess_setsLoadedSortedByPosition() async throws {
        let api = FakeAPIClient()
        let dtos = [
            Reaction(id: "b", title: "B", position: 2, image: "").dto,
            Reaction(id: "a", title: "A", position: 1, image: "").dto
        ]
        api.getResponses[reactionsURL] = try json(dtos)
        let sut = makeSUT(apiClient: api)

        await sut.onRetryLoadReactionsSelected()

        guard case .loaded(let reactions) = sut.reactionsState else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(reactions.map(\.id) == ["a", "b"])
        #expect(reactions.allSatisfy { $0.type == .regular })
    }

    @Test func loadReactions_onFailure_setsError() async {
        let api = FakeAPIClient()
        api.getErrors[reactionsURL] = TestError()
        let sut = makeSUT(apiClient: api)

        await sut.onRetryLoadReactionsSelected()

        guard case .error = sut.reactionsState else {
            Issue.record("Expected an error state")
            return
        }
    }

    // MARK: - onReactionSelected

    @Test func onReactionSelected_whenTheCurrentReaction_dismisses() {
        var dismissed = false
        var opened: Reaction?
        let sut = makeSUT(
            reactionId: "r1",
            openReaction: { opened = $0 },
            dismiss: { dismissed = true }
        )

        sut.onReactionSelected(reaction: Reaction(id: "r1", title: "R", image: ""))

        #expect(dismissed)
        #expect(opened == nil)
    }

    @Test func onReactionSelected_whenADifferentReaction_opensIt() {
        var dismissed = false
        var opened: Reaction?
        let sut = makeSUT(
            reactionId: "r1",
            openReaction: { opened = $0 },
            dismiss: { dismissed = true }
        )

        sut.onReactionSelected(reaction: Reaction(id: "r2", title: "Other", image: ""))

        #expect(opened?.id == "r2")
        #expect(dismissed == false)
    }

    // MARK: - Misc actions

    @Test func onSoundIdSelected_showsASuccessToast() {
        let sut = makeSUT()

        sut.onSoundIdSelected()

        #expect(sut.toast != nil)
    }

    @Test func onAuthorSelected_withEmptyAuthorId_doesNotOpenAuthor() {
        var opened = false
        let sut = makeSUT(
            content: AnyEquatableMedoContent(Sound(id: "c1", title: "Som", authorId: "")),
            openAuthor: { _ in opened = true }
        )

        sut.onAuthorSelected()

        #expect(opened == false)
    }
}

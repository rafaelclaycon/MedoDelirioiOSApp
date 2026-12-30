//
//  ReactionDetailViewModelTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 30/12/26.
//

import Testing
@testable import MedoDelirio
import SwiftUI

@MainActor
struct ReactionDetailViewModelTests {

    // MARK: - Helpers

    private struct TestError: Error {}

    private func makeSUT(
        reaction: Reaction = Reaction(id: "r1", title: "Risada", image: "img"),
        service: FakeReactionService = FakeReactionService(),
        analytics: FakeAnalyticsService = FakeAnalyticsService()
    ) -> ReactionDetailViewModel {
        ReactionDetailViewModel(
            reaction: reaction,
            toast: .constant(nil),
            floatingOptions: .constant(nil),
            contentRepository: FakeContentRepository(),
            reactionService: service,
            analyticsService: analytics
        )
    }

    private func sound(_ id: String) -> AnyEquatableMedoContent {
        AnyEquatableMedoContent(Sound(id: id, title: "Sound \(id)"))
    }

    // MARK: - subtitle

    @Test func subtitle_whenLoading_showsLoadingText() {
        let sut = makeSUT() // starts in .loading

        #expect(sut.subtitle == "Carregando...")
    }

    @Test func subtitle_whenLoadedAndEmpty_showsEmptyReactionText() {
        let sut = makeSUT()
        sut.state = .loaded([])

        #expect(sut.subtitle.contains("Reação vazia"))
    }

    @Test func subtitle_whenLoadedWithOneItem_usesSingular() {
        let sut = makeSUT()
        sut.state = .loaded([sound("a")])

        #expect(sut.subtitle.contains("1 item"))
        #expect(!sut.subtitle.contains("itens"))
    }

    @Test func subtitle_whenLoadedWithManyItems_usesPluralCount() {
        let sut = makeSUT()
        sut.state = .loaded([sound("a"), sound("b"), sound("c")])

        #expect(sut.subtitle.contains("3 itens"))
    }

    // MARK: - errorMessage

    @Test func errorMessage_whenError_returnsTheMessage() {
        let sut = makeSUT()
        sut.state = .error("Algo deu errado")

        #expect(sut.errorMessage == "Algo deu errado")
    }

    @Test func errorMessage_whenNotError_isEmpty() {
        let sut = makeSUT() // .loading

        #expect(sut.errorMessage.isEmpty)
    }

    // MARK: - Loading content

    @Test func onViewLoaded_onSuccess_loadsContentAndRefreshesReactionFields() async {
        let service = FakeReactionService()
        service.reactionToReturn = Reaction(
            id: "r1",
            title: "Risada",
            position: 0,
            image: "img",
            lastUpdate: "2024-01-01T00:00:00Z",
            type: .regular,
            attributionText: "Atribuição",
            attributionURL: URL(string: "https://example.com")
        )
        service.contentToReturn = [sound("a"), sound("b")]
        let sut = makeSUT(service: service)

        await sut.onViewLoaded()

        guard case .loaded(let content) = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
        #expect(content.count == 2)
        #expect(sut.reaction.attributionText == "Atribuição")
        #expect(sut.reaction.attributionURL == URL(string: "https://example.com"))
        #expect(sut.reactionNoLongerExists == false)
    }

    @Test func onViewLoaded_whenReactionNotFound_flagsItNoLongerExists() async {
        let service = FakeReactionService()
        service.reactionError = APIClientError.resourceNotFound
        let sut = makeSUT(service: service)

        await sut.onViewLoaded()

        #expect(sut.reactionNoLongerExists)
        guard case .error(let message) = sut.state else {
            Issue.record("Expected an error state")
            return
        }
        #expect(message.isEmpty) // no visible message; the view shows a "removed" state instead
    }

    @Test func onViewLoaded_whenReactionFetchFailsGenerically_setsErrorAndReportsAnalytics() async {
        let service = FakeReactionService()
        service.reactionError = TestError()
        let analytics = FakeAnalyticsService()
        let sut = makeSUT(service: service, analytics: analytics)

        await sut.onViewLoaded()

        guard case .error = sut.state else {
            Issue.record("Expected an error state")
            return
        }
        #expect(sut.reactionNoLongerExists == false) // generic failure, not a removal
        #expect(analytics.sentEvents.count == 1)
        #expect(analytics.sentEvents.first?.originatingScreen == "ReactionDetailView")
        #expect(analytics.sentEvents.first?.action.contains("hadIssueWithReaction") == true)
        #expect(analytics.sentEvents.first?.action.contains("Risada") == true)
    }

    @Test func onViewLoaded_whenContentFetchFails_setsErrorAndReportsAnalytics() async {
        let service = FakeReactionService()
        service.contentError = TestError() // the reaction loads, its content does not
        let analytics = FakeAnalyticsService()
        let sut = makeSUT(service: service, analytics: analytics)

        await sut.onViewLoaded()

        guard case .error = sut.state else {
            Issue.record("Expected an error state")
            return
        }
        #expect(analytics.sentEvents.map(\.action).filter { $0.contains("hadIssueWithReaction") }.count == 1)
    }

    @Test func onContentSortingChanged_fetchesContentWithTheCurrentSortOption() async {
        let service = FakeReactionService()
        service.contentToReturn = [sound("a")]
        let sut = makeSUT(service: service)
        sut.contentSortOption = ReactionSoundSortOption.dateAddedAscending.rawValue

        await sut.onContentSortingChanged()

        #expect(service.lastSortOrder == .dateAddedAscending)
        guard case .loaded = sut.state else {
            Issue.record("Expected a loaded state")
            return
        }
    }
}

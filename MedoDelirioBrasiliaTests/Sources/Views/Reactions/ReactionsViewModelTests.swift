//
//  ReactionsViewModelTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 17/11/24.
//

import XCTest
@testable import MedoDelirio

final class ReactionsViewModelTests: XCTestCase {

    private var sut: ReactionsView.ViewModel!

    private var reactionRepository: FakeReactionRepository!

    override func tearDownWithError() throws {
        sut = nil
        reactionRepository = nil
    }

    @MainActor
    func test_whenNoPinnedReactions_shouldDisplayNothing() async throws {
        reactionRepository = FakeReactionRepository()
        sut = .init(reactionRepository: reactionRepository)

        await sut.onViewLoaded()

        if case .loaded(let reactionGroup) = sut.state {
            XCTAssertTrue(reactionGroup.pinned.isEmpty, "Pinned reactions should be empty.")
        } else {
            XCTFail("state should be .loaded.")
        }
    }

    /// Going back to `.loading` during a pull made iOS cancel it, and the screen showed an error.
    @MainActor
    func test_onPullToRefresh_shouldKeepReactionsOnScreenUntilTheNewOnesArrive() async throws {
        reactionRepository = FakeReactionRepository()
        let viewModel = ReactionsView.ViewModel(reactionRepository: reactionRepository)
        await viewModel.onViewLoaded()

        var wasLoadedMeanwhile = false
        reactionRepository.onAllReactions = {
            if case .loaded = viewModel.state { wasLoadedMeanwhile = true }
        }
        reactionRepository.reactions = [Reaction(id: "new", title: "", image: "")]
        await viewModel.onPullToRefresh()

        XCTAssertTrue(wasLoadedMeanwhile)
        guard case .loaded(let group) = viewModel.state else {
            return XCTFail("state should be .loaded.")
        }
        XCTAssertEqual(group.regular.map(\.id), ["new"])
    }
}

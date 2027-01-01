//
//  FakeReactionRepository.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 17/11/24.
//

import Foundation

final class FakeReactionRepository: ReactionRepositoryProtocol {

    var didCallAllReactions = false
    var didCallReaction = false
    var didCallReactionSounds = false
    var didCallPinnedReactions = false
    var didCallSavePin = false
    var didCallRemovePin = false

    var reactions: [Reaction] = []
    /// What `reactionSoundIds()` answers with, after `reactionSoundIdsDelay`.
    var soundIdsToReturn: [ReactionSoundIds] = []
    var reactionSoundIdsDelay: Duration = .zero
    var reactionSoundIdsCallCount = 0
    /// What `pinnedReactions(_:)` answers with.
    var pinnedToReturn: [Reaction] = []
    /// Runs when all reactions are asked for, before answering.
    var onAllReactions: () -> Void = {}

    // Error hooks: when set, the matching method throws instead of succeeding.
    var allReactionsError: Error?
    var reactionSoundIdsError: Error?
    var savePinError: Error?
    var removePinError: Error?

    // Captured arguments.
    var savedPin: Reaction?
    var removedPinId: String?

    func allReactions() async throws -> [Reaction] {
        didCallAllReactions = true
        onAllReactions()
        if let allReactionsError { throw allReactionsError }
        return reactions
    }

    func reaction(_ reactionId: String) async throws -> Reaction {
        didCallReaction = true
        return Reaction(id: reactionId, title: "Test Reaction", image: "https://example.com/image.jpg")
    }

    func reactionContent(reactionId: String) async throws -> [ReactionContent] {
        didCallReactionSounds = true
        return []
    }

    func reactionSoundIds() async throws -> [ReactionSoundIds] {
        reactionSoundIdsCallCount += 1
        try await Task.sleep(for: reactionSoundIdsDelay)
        if let reactionSoundIdsError { throw reactionSoundIdsError }
        return soundIdsToReturn
    }

    func pinnedReactions(_ serverReactions: [Reaction]) async throws -> [Reaction] {
        didCallPinnedReactions = true
        return pinnedToReturn
    }

    func savePin(reaction: Reaction) throws {
        didCallSavePin = true
        savedPin = reaction
        if let savePinError { throw savePinError }
    }

    func removePin(reactionId: String) throws {
        didCallRemovePin = true
        removedPinId = reactionId
        if let removePinError { throw removePinError }
    }
}

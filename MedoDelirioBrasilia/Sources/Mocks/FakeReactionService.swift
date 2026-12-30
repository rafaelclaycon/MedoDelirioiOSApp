//
//  FakeReactionService.swift
//  MedoDelirioBrasilia
//
//  Created by Claude on 30/12/26.
//

import Foundation

final class FakeReactionService: ReactionServiceProtocol {

    var reactionToReturn: Reaction?
    var reactionError: Error?

    var contentToReturn: [AnyEquatableMedoContent] = []
    var contentError: Error?

    private(set) var lastAllowSensitive: Bool?
    private(set) var lastSortOrder: ReactionSoundSortOption?
    private(set) var reactionCallCount = 0
    private(set) var reactionContentCallCount = 0

    func reaction(_ reactionId: String) async throws -> Reaction {
        reactionCallCount += 1
        if let reactionError { throw reactionError }
        return reactionToReturn ?? Reaction(id: reactionId, title: "", image: "")
    }

    func reactionContent(
        for reactionId: String,
        _ allowSensitive: Bool,
        _ sortOrder: ReactionSoundSortOption
    ) async throws -> [AnyEquatableMedoContent] {
        reactionContentCallCount += 1
        lastAllowSensitive = allowSensitive
        lastSortOrder = sortOrder
        if let contentError { throw contentError }
        return contentToReturn
    }
}

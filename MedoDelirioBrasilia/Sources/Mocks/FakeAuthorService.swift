//
//  FakeAuthorService.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 26/04/25.
//

import Foundation

class FakeAuthorService: AuthorServiceProtocol {

    var authorsToReturn: [Author] = [.bozo, .omarAziz]
    var allAuthorsError: Error?

    /// The sort order the last `allAuthors(_:)` call received, and how many calls there were.
    var receivedSortOrder: AuthorSortOption?
    var allAuthorsCallCount = 0

    func allAuthors(_ sortOrder: AuthorSortOption) throws -> [Author] {
        allAuthorsCallCount += 1
        receivedSortOrder = sortOrder
        if let allAuthorsError { throw allAuthorsError }
        return authorsToReturn
    }

    func authors(matchingName name: String) -> [Author]? {
        nil
    }

    func authors(fuzzyMatchingName name: String) -> [ScoredItem<Author>]? {
        nil
    }
}

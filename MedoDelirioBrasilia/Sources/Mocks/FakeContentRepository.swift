//
//  FakeContentRepository.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 15/04/25.
//

import Foundation

final class FakeContentRepository: ContentRepositoryProtocol {

    var content: [AnyEquatableMedoContent] = []
    var favoritesContent: [AnyEquatableMedoContent] = []
    var songsContent: [AnyEquatableMedoContent] = []
    /// When set, allContent/favorites/songs throw it instead of returning.
    var listContentError: Error?
    var fakeFavorites: [Favorite] = []
    private var insertedFavorites: [Favorite] = []
    private var deletedFavoriteIds: Set<String> = []

    /// Content returned from `content(by:_:_:)`. When `contentByAuthorError` is set, that method throws instead.
    var contentByAuthor: [AnyEquatableMedoContent] = []
    var contentByAuthorError: Error?
    private(set) var lastContentByAuthorCall: (authorId: String, allowSensitive: Bool, sortOrder: SoundSortOption)?

    /// Content returned from `content(in:_:_:)`. When `folderContentError` is set, that method throws instead.
    var folderContent: [AnyEquatableMedoContent] = []
    var folderContentError: Error?
    private(set) var lastFolderContentCall: (folderId: String, allowSensitive: Bool, sortOrder: FolderSoundSortOption)?

    func allContent(_ allowSensitive: Bool, _ sortOrder: SoundSortOption) throws -> [AnyEquatableMedoContent] {
        if let listContentError { throw listContentError }
        return content
    }

    /// The arguments the last `favorites(_:_:)` call received.
    private(set) var lastFavoritesCall: (allowSensitive: Bool, sortOrder: SoundSortOption)?

    func favorites(_ allowSensitive: Bool, _ sortOrder: SoundSortOption) throws -> [AnyEquatableMedoContent] {
        lastFavoritesCall = (allowSensitive, sortOrder)
        if let listContentError { throw listContentError }
        return favoritesContent
    }

    func songs(_ allowSensitive: Bool, _ sortOrder: SoundSortOption) throws -> [AnyEquatableMedoContent] {
        if let listContentError { throw listContentError }
        return songsContent
    }
    
    func content(by authorId: String, _ allowSensitive: Bool, _ sortOrder: SoundSortOption) throws -> [AnyEquatableMedoContent] {
        lastContentByAuthorCall = (authorId, allowSensitive, sortOrder)
        if let contentByAuthorError {
            throw contentByAuthorError
        }
        return contentByAuthor
    }
    
    func content(in folderId: String, _ allowSensitive: Bool, _ sortOrder: FolderSoundSortOption) throws -> [AnyEquatableMedoContent] {
        lastFolderContentCall = (folderId, allowSensitive, sortOrder)
        if let folderContentError { throw folderContentError }
        return folderContent
    }

    func content(withIds contentIds: [String]) throws -> [AnyEquatableMedoContent] {
        content.filter { contentIds.contains($0.id) }
    }

    func sounds(matchingTitle title: String, _ allowSensitive: Bool) -> [AnyEquatableMedoContent] {
        []
    }

    func sounds(matchingDescription description: String, _ allowSensitive: Bool) -> [AnyEquatableMedoContent] {
        []
    }

    func sounds(fuzzyMatchingTitle title: String, _ allowSensitive: Bool) -> [ScoredItem<AnyEquatableMedoContent>] {
        []
    }

    func sounds(fuzzyMatchingDescription description: String, _ allowSensitive: Bool) -> [ScoredItem<AnyEquatableMedoContent>] {
        []
    }

    func randomSound(_ allowSensitive: Bool) -> Sound? {
        nil
    }

    // Favorite

    func favorites() throws -> [Favorite] {
        let existingIds = Set(fakeFavorites.map { $0.contentId })
        let all = fakeFavorites + insertedFavorites.filter { !existingIds.contains($0.contentId) }
        return all.filter { !deletedFavoriteIds.contains($0.contentId) }
    }

    func favoriteExists(_ contentId: String) throws -> Bool {
        let allFavorites = try favorites()
        return allFavorites.contains { $0.contentId == contentId }
    }

    func insert(favorite: Favorite) throws {
        insertedFavorites.append(favorite)
    }

    func deleteFavorite(_ contentId: String) throws {
        deletedFavoriteIds.insert(contentId)
    }

    // Song

    func songs(matchingTitle title: String, _ allowSensitive: Bool) -> [AnyEquatableMedoContent] {
        []
    }

    func songs(matchingDescription description: String, _ allowSensitive: Bool) -> [AnyEquatableMedoContent] {
        []
    }

    func songs(fuzzyMatchingTitle title: String, _ allowSensitive: Bool) -> [ScoredItem<AnyEquatableMedoContent>] {
        []
    }

    func songs(fuzzyMatchingDescription description: String, _ allowSensitive: Bool) -> [ScoredItem<AnyEquatableMedoContent>] {
        []
    }

    // Author

    /// Returned by `author(withId:)`; defaults to nil so lookups miss unless a test sets it.
    var authorToReturn: Author?
    private(set) var lastAuthorId: String?

    func author(withId authorId: String) throws -> Author? {
        lastAuthorId = authorId
        return authorToReturn
    }

    func clearCache() {
        //
    }
}

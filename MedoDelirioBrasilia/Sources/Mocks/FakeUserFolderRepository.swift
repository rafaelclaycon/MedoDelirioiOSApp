//
//  FakeUserFolderRepository.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 16/04/25.
//

import Foundation

final class FakeUserFolderRepository: UserFolderRepositoryProtocol {

    var didCallAllFolders: Bool = false
    var didCallAdd: Bool = false
    var didCallInsert: Bool = false
    var didCallContentExistsInside: Bool = false
    var didCallUpdate: Bool = false
    var didCallDeleteUserContent: Bool = false
    var didCallAddHashToExistingFolder: Bool = false

    var contents: [String] = []
    var addedFolders: [UserFolder] = []
    var deletedFolderIds: [String] = []

    /// Folders that `allFolders()` returns.
    var foldersToReturn: [UserFolder] = []

    /// Set to make the matching write throw, so error paths can be exercised.
    var deleteUserContentError: Error?
    var updateError: Error?
    var insertError: Error?
    var allFoldersError: Error?

    func allFolders() throws -> [UserFolder] {
        didCallAllFolders = true
        if let allFoldersError { throw allFoldersError }
        return foldersToReturn
    }

    func folders(matchingName name: String) -> [UserFolder]? {
        nil
    }

    func folders(fuzzyMatchingName name: String) -> [ScoredItem<UserFolder>]? {
        nil
    }

    func add(_ userFolder: UserFolder) throws {
        didCallAdd = true
        addedFolders.append(userFolder)
    }

    func insert(contentId: String, intoUserFolder userFolderId: String) throws {
        didCallInsert = true
        if let insertError { throw insertError }
        contents.append(contentId)
    }

    func contentExistsInsideUserFolder(withId folderId: String, contentId: String) throws -> Bool {
        didCallContentExistsInside = true
        return contents.contains(contentId)
    }

    func update(_ userFolder: UserFolder) throws {
        didCallUpdate = true
        if let updateError { throw updateError }
    }

    func deleteUserContentFromFolder(withId folderId: String, contentId: String) throws {
        didCallDeleteUserContent = true
        if let deleteUserContentError { throw deleteUserContentError }
    }

    func addHashToExistingFolders() throws {
        didCallAddHashToExistingFolder = true
    }

    func delete(_ folderId: String) throws {
        deletedFolderIds.append(folderId)
    }
}

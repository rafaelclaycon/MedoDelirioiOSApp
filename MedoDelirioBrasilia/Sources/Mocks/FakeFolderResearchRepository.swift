//
//  FakeFolderResearchRepository.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 02/11/24.
//

import Foundation

final class FakeFolderResearchRepository: FolderResearchRepositoryProtocol {

    var didCallAdd = false

    var foldersContent: ([UserFolder], [UserFolderContent]?)?

    /// Every add call in order, so tests can verify consecutive sends.
    private(set) var addCallCount = 0
    private(set) var addedFoldersPerCall: [[UserFolder]] = []
    private(set) var addedContentPerCall: [[UserFolderContent]?] = []
    private(set) var installIdsPerCall: [String] = []

    func add(
        folders: [UserFolder],
        content: [UserFolderContent]?,
        installId: String
    ) async throws {
        foldersContent = (folders, content)
        didCallAdd = true
        addCallCount += 1
        addedFoldersPerCall.append(folders)
        addedContentPerCall.append(content)
        installIdsPerCall.append(installId)
    }
}

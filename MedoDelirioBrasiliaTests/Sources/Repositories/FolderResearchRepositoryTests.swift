//
//  FolderResearchRepositoryTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 30/12/26.
//

import Testing
import Foundation
@testable import MedoDelirio

struct FolderResearchRepositoryTests {

    // MARK: - Helpers

    private func makeSUT() -> (FolderResearchRepository, FakeAPIClient) {
        let api = FakeAPIClient()
        let sut = FolderResearchRepository(apiClient: api)
        return (sut, api)
    }

    private func folder(
        id: String,
        symbol: String = "🎉",
        name: String = "Folder",
        color: String = "pastelBabyBlue"
    ) -> UserFolder {
        UserFolder(id: id, symbol: symbol, name: name, backgroundColor: color)
    }

    // MARK: - Folder logs

    @Test("add posts one folder log per folder, carrying the install id and folder fields")
    func add_postsAFolderLogPerFolder() async throws {
        let (sut, api) = makeSUT()
        let folders = [
            folder(id: "f1", symbol: "🎉", name: "Festa", color: "blue"),
            folder(id: "f2", symbol: "🎈", name: "Aniversário", color: "red")
        ]

        try await sut.add(folders: folders, content: nil, installId: "install-1")

        #expect(api.postedUserFolderLogs.count == 1) // one POST call
        let logs = try #require(api.postedUserFolderLogs.first)
        #expect(logs.map(\.folderId) == ["f1", "f2"])
        #expect(logs.allSatisfy { $0.installId == "install-1" })
        #expect(logs.first?.folderName == "Festa")
        #expect(logs.first?.folderSymbol == "🎉")
        #expect(logs.first?.backgroundColor == "blue")
        #expect(api.postedUserFolderLogURLs == [URL(string: "v1/user-folder-logs")!])
    }

    @Test("add posts no content logs when content is nil")
    func add_whenContentNil_postsNoContentLogs() async throws {
        let (sut, api) = makeSUT()

        try await sut.add(folders: [folder(id: "f1")], content: nil, installId: "i")

        #expect(api.postedUserFolderContentLogs.isEmpty)
    }

    // MARK: - Content logs

    @Test("add posts content logs tied to the matching folder log")
    func add_postsContentLogsLinkedToFolderLog() async throws {
        let (sut, api) = makeSUT()
        let folders = [folder(id: "f1")]
        let content = [UserFolderContent(userFolderId: "f1", contentId: "c1")]

        try await sut.add(folders: folders, content: content, installId: "i")

        let folderLog = try #require(api.postedUserFolderLogs.first?.first { $0.folderId == "f1" })
        #expect(api.postedUserFolderContentLogs.count == 1)
        let contentLogs = try #require(api.postedUserFolderContentLogs.first)
        #expect(contentLogs.count == 1)
        #expect(contentLogs.first?.contentId == "c1")
        // The content log references the folder LOG's id, not the folder id.
        #expect(contentLogs.first?.userFolderLogId == folderLog.id)
        #expect(api.postedUserFolderContentLogURLs == [URL(string: "v1/user-folder-content-logs")!])
    }

    @Test("add drops content whose folder is not among the posted folders")
    func add_dropsContentForUnknownFolder() async throws {
        let (sut, api) = makeSUT()
        let folders = [folder(id: "f1")]
        let content = [
            UserFolderContent(userFolderId: "f1", contentId: "c1"),
            UserFolderContent(userFolderId: "ghost", contentId: "c2") // no such folder
        ]

        try await sut.add(folders: folders, content: content, installId: "i")

        let contentLogs = try #require(api.postedUserFolderContentLogs.first)
        #expect(contentLogs.map(\.contentId) == ["c1"]) // c2 dropped
    }

    @Test("add still posts the content endpoint (empty) when content is an empty array")
    func add_whenContentEmptyArray_postsEmptyContentLogs() async throws {
        let (sut, api) = makeSUT()

        try await sut.add(folders: [folder(id: "f1")], content: [], installId: "i")

        #expect(api.postedUserFolderContentLogs.count == 1)
        #expect(api.postedUserFolderContentLogs.first?.isEmpty == true)
    }

    // MARK: - Edge cases

    @Test("add posts an empty folder-log batch when there are no folders")
    func add_withNoFolders_postsEmptyFolderLogs() async throws {
        let (sut, api) = makeSUT()

        try await sut.add(folders: [], content: nil, installId: "i")

        #expect(api.postedUserFolderLogs.count == 1)
        #expect(api.postedUserFolderLogs.first?.isEmpty == true)
        #expect(api.postedUserFolderContentLogs.isEmpty)
    }
}

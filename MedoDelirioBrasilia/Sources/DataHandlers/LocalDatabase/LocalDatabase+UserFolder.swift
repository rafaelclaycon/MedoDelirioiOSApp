//
//  LocalDatabase+UserFolder.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/06/22.
//

import Foundation
import SQLite

private typealias Expression = SQLite.Expression

extension LocalDatabase {

    func insert(_ newFolder: UserFolder) throws {
        try db.run(userFolder.insert(newFolder))
    }
    
    func getFolder(withId folderId: String) throws -> UserFolder {
        var queriedFolders = [UserFolder]()
        
        let id = Expression<String>("id")
        let query = userFolder.filter(id == folderId)

        let rows = try db.prepareRowIterator(query)
        while let queriedFolder = try rows.failableNext() {
            queriedFolders.append(try queriedFolder.decode())
        }
        if queriedFolders.count == 0 {
            throw LocalDatabaseError.folderNotFound
        } else if queriedFolders.count > 1 {
            throw LocalDatabaseError.internalError
        } else {
            return queriedFolders.first!
        }
    }
    
    func update(_ folder: UserFolder) throws {
        let id = Expression<String>("id")
        let symbol = Expression<String>("symbol")
        let name = Expression<String>("name")
        let background_color = Expression<String>("backgroundColor")
        let change_hash = Expression<String?>("changeHash")

        try db.run(
            userFolder
                .filter(id == folder.id)
                .update(
                    symbol <- folder.symbol,
                    name <- folder.name,
                    background_color <- folder.backgroundColor,
                    change_hash <- folder.changeHash
                )
        )
    }
    
    func allFolders() throws -> [UserFolder] {
        let creationDate = Expression<String>("creationDate")
        let sortedQuery = try db.prepareRowIterator(userFolder.order(creationDate.asc))

        let folders = try sortedQuery.map { queriedFolder in
            try queriedFolder.decode() as UserFolder
        }
        return try folders.map { basicFolder in
            var copy = basicFolder
            copy.contentCount = try contentIdsInside(userFolder: basicFolder.id).count
            return copy
        }
    }
    
    func insert(contentId: String, intoUserFolder userFolderId: String) throws {
        let folderContent = UserFolderContent(userFolderId: userFolderId, contentId: contentId, dateAdded: .now)
        let insert = try userFolderContent.insert(folderContent)
        try db.run(insert)
    }
    
    func contentIdsInside(userFolder userFolderId: String) throws -> [String] {
        var queriedIds = [String]()
        let user_folder_id = Expression<String>("userFolderId")
        let content_id = Expression<String>("contentId")

        let rows = try db.prepareRowIterator(
            userFolderContent
                .select(content_id)
                .where(user_folder_id == userFolderId)
        )
        while let row = try rows.failableNext() {
            queriedIds.append(row[content_id])
        }
        return queriedIds
    }
    
    func contentsInside(userFolder userFolderId: String) throws -> [UserFolderContent] {
        var queriedContents = [UserFolderContent]()
        let user_folder_id = Expression<String>("userFolderId")
        
        let rows = try db.prepareRowIterator(userFolderContent.where(user_folder_id == userFolderId))
        while let queriedContent = try rows.failableNext() {
            queriedContents.append(try queriedContent.decode())
        }
        
        return queriedContents
    }
    
    func deleteUserFolder(withId folderId: String) throws {
        let folder_id_on_folder_content_table = Expression<String>("userFolderId")
        let allFolderContent = userFolderContent.filter(folder_id_on_folder_content_table == folderId)
        try db.run(allFolderContent.delete())
        
        let folder_id_on_folder_table = Expression<String>("id")
        let folder = userFolder.filter(folder_id_on_folder_table == folderId)
        if try db.run(folder.delete()) == 0 {
            throw LocalDatabaseError.folderNotFound
        }
    }
    
    func hasAnyUserFolder() throws -> Bool {
        return try db.scalar(userFolder.count) > 0
    }
    
    func update(userSortPreference: Int, forFolderId userFolderId: String) throws {
        let id = Expression<String>("id")
        let user_sort_preference = Expression<Int?>("userSortPreference")
        
        let folder = userFolder.filter(id == userFolderId)
        let update = folder.update(user_sort_preference <- userSortPreference)
        try db.run(update)
    }

    func folderHashes() throws -> [String: String] {
        var folderHashes = [String: String]()
        let id = Expression<String>("id")
        let changeHash = Expression<String>("changeHash")
        let rows = try db.prepareRowIterator(userFolder.select(id, changeHash))
        while let row = try rows.failableNext() {
            folderHashes[row[id]] = row[changeHash]
        }
        return folderHashes
    }

    func folders(withIds folderIds: [String]) throws -> [UserFolder] {
        var folders = [UserFolder]()
        let id = Expression<String>("id")
        let query = userFolder.filter(folderIds.contains(id))

        let rows = try db.prepareRowIterator(query)
        while let row = try rows.failableNext() {
            folders.append(try row.decode())
        }
        return folders
    }
}

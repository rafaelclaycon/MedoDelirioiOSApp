//
//  LocalDatabase+ContentSnapshot.swift
//  MedoDelirioBrasilia
//

import Foundation
import SQLite

private typealias Expression = SQLite.Expression

extension LocalDatabase {

    func localContentIds() throws -> LocalContentIds {
        let id = Expression<String>("id")
        func ids(in table: Table) throws -> Set<String> {
            Set(try db.prepareRowIterator(table.select(id)).map { $0[id] })
        }
        return LocalContentIds(
            sounds: try ids(in: soundTable),
            authors: try ids(in: author),
            songs: try ids(in: songTable),
            musicGenres: try ids(in: musicGenreTable)
        )
    }

    func performInTransaction(_ block: () throws -> Void) throws {
        try db.transaction {
            try block()
        }
    }
}

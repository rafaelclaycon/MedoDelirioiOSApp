//
//  AddAuthorIdsFieldToSoundTable.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 01/01/27.
//

import Foundation
import SQLiteMigrationManager
import SQLite

private typealias Expression = SQLite.Expression

/// Every author of a sound, primary first, as a JSON list of ids. Nil for the sounds already
/// on the device until `ContentUpdateService` fetches the lists once.
struct AddAuthorIdsFieldToSoundTable: Migration {

    var version: Int64 = 2027_01_01_12_00_00

    private var sound = Table("sound")

    func migrateDatabase(_ db: Connection) throws {
        let authorIds = Expression<String?>("authorIds")
        try db.run(sound.addColumn(authorIds))
    }
}

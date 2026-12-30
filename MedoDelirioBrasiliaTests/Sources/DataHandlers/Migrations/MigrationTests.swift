//
//  MigrationTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
import SQLite
import SQLiteMigrationManager
@testable import MedoDelirio

struct MigrationTests {

    // MARK: - Helpers

    private func makeConnection() throws -> Connection {
        try Connection(.inMemory)
    }

    private func tableExists(_ name: String, in db: Connection) throws -> Bool {
        let count = try db.scalar(
            "SELECT count(*) FROM sqlite_master WHERE type = 'table' AND name = ?",
            name
        ) as? Int64
        return (count ?? 0) > 0
    }

    private func columns(of table: String, in db: Connection) throws -> Set<String> {
        var names: Set<String> = []
        for row in try db.prepare("PRAGMA table_info(\(table))") {
            if let name = row[1] as? String {
                names.insert(name)
            }
        }
        return names
    }

    // MARK: - AddSyncTables

    @Test func addSyncTables_createsAllFourTables() throws {
        let db = try makeConnection()

        try AddSyncTables().migrateDatabase(db)

        #expect(try tableExists("sound", in: db))
        #expect(try tableExists("author", in: db))
        #expect(try tableExists("updateEvent", in: db))
        #expect(try tableExists("syncLog", in: db))
    }

    @Test func addSyncTables_soundTableHasExpectedColumns() throws {
        let db = try makeConnection()

        try AddSyncTables().migrateDatabase(db)

        let expected: Set<String> = [
            "id", "title", "authorId", "description", "filename",
            "dateAdded", "duration", "isOffensive", "isFromServer"
        ]
        #expect(try columns(of: "sound", in: db) == expected)
    }

    @Test func addSyncTables_syncLogTableHasExpectedColumns() throws {
        let db = try makeConnection()

        try AddSyncTables().migrateDatabase(db)

        let expected: Set<String> = [
            "id", "logType", "description", "dateTime", "installId",
            "systemName", "systemVersion", "isiOSAppOnMac", "appVersion",
            "currentTimeZone", "updateEventId"
        ]
        #expect(try columns(of: "syncLog", in: db) == expected)
    }

    // MARK: - AddSongAndMusicGenreTables

    @Test func addSongAndMusicGenreTables_createsBothTables() throws {
        let db = try makeConnection()

        try AddSongAndMusicGenreTables().migrateDatabase(db)

        #expect(try tableExists("song", in: db))
        #expect(try tableExists("musicGenre", in: db))
    }

    @Test func addSongAndMusicGenreTables_tablesHaveExpectedColumns() throws {
        let db = try makeConnection()

        try AddSongAndMusicGenreTables().migrateDatabase(db)

        #expect(try columns(of: "song", in: db) == [
            "id", "title", "description", "genreId", "duration",
            "filename", "dateAdded", "isOffensive", "isFromServer"
        ])
        #expect(try columns(of: "musicGenre", in: db) == [
            "id", "symbol", "name", "isHidden"
        ])
    }

    // MARK: - AddEpisodeStateTables

    @Test func addEpisodeStateTables_createsThreeTables() throws {
        let db = try makeConnection()

        try AddEpisodeStateTables().migrateDatabase(db)

        #expect(try tableExists("episodeFavorite", in: db))
        #expect(try tableExists("episodePlayed", in: db))
        #expect(try tableExists("episodeProgress", in: db))
    }

    @Test func addEpisodeStateTables_progressTableHasExpectedColumns() throws {
        let db = try makeConnection()

        try AddEpisodeStateTables().migrateDatabase(db)

        #expect(try columns(of: "episodeProgress", in: db) == [
            "episodeId", "currentTime", "duration", "updatedAt"
        ])
    }

    // MARK: - Idempotency

    @Test func runningAMigrationTwiceDoesNotThrow() throws {
        let db = try makeConnection()

        try AddSyncTables().migrateDatabase(db)
        // The tables use `ifNotExists`, so a second run must be a no-op.
        try AddSyncTables().migrateDatabase(db)

        #expect(try tableExists("sound", in: db))
    }

    // MARK: - Version integrity

    @Test func migrationVersions_areUniqueAndStrictlyIncreasing() {
        let versions = LocalDatabase.migrations().map(\.version)

        #expect(versions == versions.sorted())
        #expect(Set(versions).count == versions.count)
    }
}

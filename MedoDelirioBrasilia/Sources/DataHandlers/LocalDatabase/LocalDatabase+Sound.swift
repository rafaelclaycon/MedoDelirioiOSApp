//
//  LocalDatabase+Sound.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/04/23.
//

import Foundation
import SQLite

private typealias Expression = SQLite.Expression

private enum SoundColumns {
    static let id = Expression<String>("id")
    static let title = Expression<String>("title")
    static let authorId = Expression<String>("authorId")
    static let authorIds = Expression<String?>("authorIds")
    static let description = Expression<String>("description")
    static let filename = Expression<String>("filename")
    static let dateAdded = Expression<String?>("dateAdded")
    static let duration = Expression<Double>("duration")
    static let isOffensive = Expression<Bool>("isOffensive")
    static let isFromServer = Expression<Bool?>("isFromServer")
}

extension LocalDatabase {

    func soundCount() throws -> Int {
        try db.scalar(soundTable.count)
    }

    func insert(sound newSound: Sound) throws {
        let insert = try soundTable.insert(newSound)
        try db.run(insert)
    }

    func sounds(
        allowSensitive: Bool
    ) throws -> [Sound] {
        let authorId = Expression<String>("authorId")
        let authorTableId = Expression<String>("id")
        let authorName = Expression<String>("name")
        let isOffensive = Expression<Bool>("isOffensive")

        var query = soundTable
            .select(soundTable[*], author[authorName])
            .join(author, on: soundTable[authorId] == author[authorTableId])

        if !allowSensitive {
            query = query.filter(isOffensive == false)
        }

        return try sounds(from: query)
    }

    func sound(withId soundId: String) throws -> Sound? {
        let authorId = Expression<String>("authorId")
        let authorTableId = Expression<String>("id")
        let authorName = Expression<String>("name")
        let id = Expression<String>("id")

        let query = soundTable
            .select(soundTable[*], author[authorName])
            .join(author, on: soundTable[authorId] == author[authorTableId])
            .filter(soundTable[id] == soundId)

        return try sounds(from: query).first
    }

    func sounds(withIds soundIds: [String]) throws -> [Sound] {
        let authorId = Expression<String>("authorId")
        let authorTableId = Expression<String>("id")
        let authorName = Expression<String>("name")
        let id = Expression<String>("id")

        let query = soundTable
            .select(soundTable[*], author[authorName])
            .join(author, on: soundTable[authorId] == author[authorTableId])
            .filter(soundIds.contains(soundTable[id]))

        var queriedSounds = [String: Sound]()
        for sound in try sounds(from: query) {
            queriedSounds[sound.id] = sound
        }

        var orderedSounds = [Sound]()
        for soundId in soundIds {
            if let sound = queriedSounds[soundId] {
                orderedSounds.append(sound)
            }
        }

        return orderedSounds
    }

    func allSounds(
        forAuthor authorId: String,
        isSensitiveContentAllowed: Bool
    ) throws -> [Sound] {
        let soundAuthorId = Expression<String>("authorId")
        let authorTableId = Expression<String>("id")
        let authorName = Expression<String>("name")
        let isOffensive = Expression<Bool>("isOffensive")

        var query = soundTable
            .select(soundTable[*], author[authorName])
            .join(author, on: soundTable[soundAuthorId] == author[authorTableId])
            .filter(soundAuthorId == authorId)

        if !isSensitiveContentAllowed {
            query = query.filter(isOffensive == false)
        }

        return try sounds(from: query)
    }

//    func update(sound updatedSound: Sound) throws {
//        let id = Expression<String>("id")
//        let filter = sound.filter(id == updatedSound.id)
//        let update = try filter.update(updatedSound)
//        try db.run(update)
//    }

    func update(sound updatedSound: Sound) throws {
        let id = Expression<String>("id")
        let query = soundTable.filter(id == updatedSound.id)
        var setters = [
            Expression<String>("title") <- updatedSound.title,
            Expression<String>("authorId") <- updatedSound.authorId,
            Expression<String>("description") <- updatedSound.description,
            Expression<Double>("duration") <- updatedSound.duration,
            Expression<Bool>("isOffensive") <- updatedSound.isOffensive
        ]
        // Nil means the server didn't send the list, not that there are no co-authors.
        if let authorIds = updatedSound.authorIds {
            setters.append(SoundColumns.authorIds <- try storedText(forAuthorIds: authorIds))
        }

        try db.run(query.update(setters))
    }

    func update(authorIds: [String], onSoundId soundId: String) throws {
        let query = soundTable.filter(SoundColumns.id == soundId)
        try db.run(query.update(SoundColumns.authorIds <- try storedText(forAuthorIds: authorIds)))
    }

    /// How many sounds each author has, as primary or co-author. Leaves out sounds whose
    /// primary author isn't on this device, which aren't shown anywhere.
    func soundCountsByAuthor() throws -> [String: Int] {
        let authorId = Expression<String>("id")
        let localAuthorIds = Set(try db.prepareRowIterator(author.select(authorId)).map { $0[authorId] })

        var counts = [String: Int]()
        let rows = try db.prepareRowIterator(soundTable.select(SoundColumns.authorId, SoundColumns.authorIds))
        while let row = try rows.failableNext() {
            let primary = row[SoundColumns.authorId]
            guard localAuthorIds.contains(primary) else { continue }
            let list = authorIds(fromStoredText: row[SoundColumns.authorIds])
            for id in Sound.allAuthorIds(primary: primary, list: list) {
                counts[id, default: 0] += 1
            }
        }
        return counts
    }

    func delete(soundId: String) throws {
        let id = Expression<String>("id")
        let deleteQuery = soundTable.filter(id == soundId).delete()
        try db.run(deleteQuery)
    }

    func setIsFromServer(to value: Bool, onSoundId soundId: String) throws {
        let id = Expression<String>("id")
        let query = soundTable.filter(id == soundId)
        let updateQuery = query.update(
            Expression<Bool>("isFromServer") <- value
        )
        try db.run(updateQuery)
    }

    /// Any sound when `includeOffensive` is on, not only the offensive ones.
    func randomSound(
        includeOffensive: Bool
    ) throws -> Sound? {
        let authorId = Expression<String>("authorId")
        let authorTableId = Expression<String>("id")
        let authorName = Expression<String>("name")
        let isOffensive = Expression<Bool>("isOffensive")

        var query = soundTable
            .select(soundTable[*], author[authorName])
            .join(author, on: soundTable[authorId] == author[authorTableId])
            .order(Expression<Void>(literal: "RANDOM()"))
            .limit(1)

        if !includeOffensive {
            query = query.filter(soundTable[isOffensive] == false)
        }

        return try sounds(from: query).first
    }

    func contentExists(withId contentId: String) throws -> Bool {
        let soundId = Expression<String>("id")
        let soundQuery = soundTable.filter(soundId == contentId)
        let soundCount = try db.scalar(soundQuery.count)

        let songId = Expression<String>("id")
        let songQuery = songTable.filter(songId == contentId)
        let songCount = try db.scalar(songQuery.count)

        return soundCount > 0 || songCount > 0
    }
}

// MARK: - Search

extension LocalDatabase {

    func sounds(matchingDescription searchText: String) throws -> [Sound] {
        let authorId = Expression<String>("authorId")
        let authorTableId = Expression<String>("id")
        let authorName = Expression<String>("name")
        let description = Expression<String>("description")

        let query = soundTable
            .select(soundTable[*], author[authorName])
            .join(author, on: soundTable[authorId] == author[authorTableId])
            .filter(soundTable[description].like("%\(searchText)%"))

        return try sounds(from: query)
    }
}

private extension LocalDatabase {

    /// Runs a query that selects every sound column plus the primary author's name.
    func sounds(from query: Table) throws -> [Sound] {
        let authorName = Expression<String>("name")
        var queriedSounds = [Sound]()
        // Read once, and only if some sound has more than one author.
        var namesById: [String: String]?

        let rows = try db.prepareRowIterator(query)
        while let row = try rows.failableNext() {
            var sound = try sound(from: row, authorName: row[author[authorName]])
            let coAuthorIds = sound.allAuthorIds.dropFirst()
            if !coAuthorIds.isEmpty {
                let names = try namesById ?? authorNamesById()
                namesById = names
                sound.coAuthors = coAuthorIds.compactMap { id in
                    names[id].map { ContentAuthor(id: id, name: $0) }
                }
            }
            queriedSounds.append(sound)
        }
        return queriedSounds
    }

    func authorNamesById() throws -> [String: String] {
        let id = Expression<String>("id")
        let name = Expression<String>("name")
        var names = [String: String]()
        let rows = try db.prepareRowIterator(author.select(id, name))
        while let row = try rows.failableNext() {
            names[row[id]] = row[name]
        }
        return names
    }

    func sound(from row: Row, authorName: String) throws -> Sound {
        Sound(
            id: row[SoundColumns.id],
            title: row[SoundColumns.title],
            authorId: row[SoundColumns.authorId],
            authorName: authorName,
            authorIds: authorIds(fromStoredText: row[SoundColumns.authorIds]),
            description: row[SoundColumns.description],
            filename: row[SoundColumns.filename],
            dateAdded: parseLocalDatabaseDate(row[SoundColumns.dateAdded]),
            duration: row[SoundColumns.duration],
            isOffensive: row[SoundColumns.isOffensive],
            isFromServer: try row.get(SoundColumns.isFromServer)
        )
    }

    /// The same JSON text SQLite.swift's encoder writes for a list in `insert(sound:)`.
    func storedText(forAuthorIds authorIds: [String]) throws -> String {
        String(decoding: try JSONEncoder().encode(authorIds), as: UTF8.self)
    }

    func authorIds(fromStoredText text: String?) -> [String]? {
        guard let text else { return nil }
        return try? JSONDecoder().decode([String].self, from: Data(text.utf8))
    }
}

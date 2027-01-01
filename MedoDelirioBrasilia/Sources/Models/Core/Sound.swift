//
//  Sound.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 19/05/22.
//

import Foundation

struct Sound: Hashable, Codable, Identifiable, MedoContentProtocol {

    let id: String
    let title: String
    /// The primary author.
    let authorId: String
    var authorName: String?
    /// Every author, primary first. Nil when it came from somewhere without the list: the
    /// bundled data, an older server or a row not refreshed yet. Read `allAuthorIds` instead.
    var authorIds: [String]?
    /// The authors after the primary one that exist on this device. Filled in by `LocalDatabase`.
    var coAuthors: [ContentAuthor] = []
    let description: String
    let filename: String
    var dateAdded: Date?
    let duration: Double
    let isOffensive: Bool
    var isFromServer: Bool?

    /// Leaves out `coAuthors`, which is neither sent by the server nor a column in the database.
    private enum CodingKeys: String, CodingKey {
        case id, title, authorId, authorName, authorIds, description, filename
        case dateAdded, duration, isOffensive, isFromServer
    }

    init(
        id: String = UUID().uuidString,
        title: String,
        authorId: String = UUID().uuidString,
        authorName: String? = nil,
        authorIds: [String]? = nil,
        coAuthors: [ContentAuthor] = [],
        description: String = "",
        filename: String = "",
        dateAdded: Date? = Date(),
        duration: Double = 0,
        isOffensive: Bool = false,
        isFromServer: Bool? = false
    ) {
        self.id = id
        self.title = title
        self.authorId = authorId
        self.authorName = authorName
        self.authorIds = authorIds
        self.coAuthors = coAuthors
        self.description = description
        self.filename = filename
        self.dateAdded = dateAdded
        self.duration = duration
        self.isOffensive = isOffensive
        self.isFromServer = isFromServer
    }

    /// The names of all authors, as in "A, B e C".
    var subtitle: String {
        authors.map(\.name).joinedAsPortugueseList
    }

    /// The authors that exist on this device, primary first. Empty until the sound is read
    /// from the database, which is where the names come from.
    var authors: [ContentAuthor] {
        guard let authorName else { return [] }
        return [ContentAuthor(id: authorId, name: authorName)] + coAuthors
    }

    /// The primary author's name alone, so gaining a co-author doesn't change the color.
    var colorSeed: String {
        authorName ?? ""
    }

    /// Ids of every author, primary first and without repeats, whether or not they exist on
    /// this device.
    var allAuthorIds: [String] {
        Self.allAuthorIds(primary: authorId, list: authorIds)
    }

    /// The server always puts the primary author first, so a list that starts with someone
    /// else is from before the primary author changed, and only `primary` can be trusted.
    static func allAuthorIds(primary: String, list: [String]?) -> [String] {
        guard let list, list.first == primary else { return [primary] }
        var seen = Set<String>()
        return list.filter { seen.insert($0).inserted }
    }

    var type: MediaType {
        .sound
    }

    func fileURL() throws -> URL {
        if isFromServer ?? false {
            let documentsUrl = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let fileUrl = documentsUrl.appendingPathComponent("\(InternalFolderNames.downloadedSounds)\(id).mp3")
            guard FileManager().fileExists(atPath: fileUrl.path) else {
                throw SoundError.fileNotFound(title: self.title)
            }
            return fileUrl
        } else {
            guard let path = Bundle.main.path(forResource: self.filename, ofType: nil) else {
                throw SoundError.fileNotFound(title: self.title)
            }
            return URL(fileURLWithPath: path)
        }
    }
}

enum SoundError: Error, LocalizedError {

    case fileNotFound(title: String)

    var errorDescription: String? {
        switch self {
        case .fileNotFound(let soundTitle):
            return "O arquivo do som \"\(soundTitle)\" não foi encontrado."
        }
    }
}

extension Sound {

    static let sampleSounds = [
        Sound(title: "Alegria", authorName: "Fábio Porchat"),
        Sound(title: "Maravilhoso!", authorName: "Milton Cunha"),
        Sound(title: "Cadê os machos?", authorName: "Michelle Bolsonaro"),
        Sound(title: "Popcorn and ice cream sellers", authorName: "Jair Bolsonaro"),
        Sound(title: "O que é que é dura?", authorName: "Jair Bolsonaro"),
        Sound(title: "Lixo, arrombado", authorName: "Soraya Thronicke")
    ]

    static let sampleBolsoA = Sound(
        title: "Kamala Érris",
        authorName: "Omar Aziz",
        description: "é aí que entra o bolso no que eu dou o exemplo"
    )

    static let sampleBolsoB = Sound(
        title: "Mexicano Família",
        authorName: "Eduardo Bolsonaro",
        description: "uncle ben's como era de se esperar essa linha bolso que tu"
    )
}

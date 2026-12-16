//
//  ContentSnapshot.swift
//  MedoDelirioBrasilia
//

import Foundation

/// Every published sound, author, song and genre on the server, from `v4/content-snapshot`.
/// A first sync applies it instead of replaying every `UpdateEvent` since 2023, then asks
/// for the events after `cursor`.
struct ContentSnapshot: Codable {

    /// The `dateTime` of the newest event the snapshot includes. Nil when the server has no
    /// events at all.
    let cursor: String?
    let sounds: [Sound]
    let authors: [Author]
    let songs: [Song]
    let musicGenres: [MusicGenre]
    /// Sounds and songs whose file was replaced on the server after they were added. A bundled
    /// copy of one of these is out of date and has to be downloaded. Optional so a snapshot
    /// from a server without the field still decodes.
    let replacedFileIds: [String]?
}

/// The ids of the content stored on the device, to compare with a `ContentSnapshot`.
struct LocalContentIds: Equatable {
    var sounds: Set<String> = []
    var authors: Set<String> = []
    var songs: Set<String> = []
    var musicGenres: Set<String> = []
}

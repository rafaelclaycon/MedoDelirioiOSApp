//
//  FakeContentFileManager.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/05/25.
//

import Foundation

final class FakeContentFileManager: ContentFileManagerProtocol {

    var didCallDownloadSound: Bool = false
    var didCallDownloadSong: Bool = false
    var didCallRemoveSoundFile: Bool = false
    var didCallRemoveSongFile: Bool = false

    var downloadedSoundIds = [String]()
    var downloadedSongIds = [String]()
    var removedSoundFileIds = [String]()
    var removedSongFileIds = [String]()

    /// Downloads of these ids throw.
    var failingDownloadIds = Set<String>()
    /// Downloads of these ids get a 404, as for a file missing on the server.
    var missingOnServerIds = Set<String>()
    /// How long each download takes, so tests can see several run at once.
    var downloadDelay: Duration = .zero
    private var activeDownloads = 0
    private(set) var maxConcurrentDownloads = 0

    /// The download methods aren't isolated, so concurrent downloads call them from several
    /// threads at once. Everything they change goes through this lock.
    private let lock = NSLock()

    func downloadSound(withId contentId: String) async throws {
        lock.withLock { didCallDownloadSound = true }
        try await download(contentId)
        lock.withLock { downloadedSoundIds.append(contentId) }
    }

    func downloadSong(withId contentId: String) async throws {
        lock.withLock { didCallDownloadSong = true }
        try await download(contentId)
        lock.withLock { downloadedSongIds.append(contentId) }
    }

    func removeSoundFile(id: String) throws {
        didCallRemoveSoundFile = true
        removedSoundFileIds.append(id)
    }

    func removeSongFile(id: String) throws {
        didCallRemoveSongFile = true
        removedSongFileIds.append(id)
    }

    private func download(_ contentId: String) async throws {
        let (delay, fails, missing) = lock.withLock {
            activeDownloads += 1
            maxConcurrentDownloads = max(maxConcurrentDownloads, activeDownloads)
            return (downloadDelay, failingDownloadIds.contains(contentId), missingOnServerIds.contains(contentId))
        }
        defer { lock.withLock { activeDownloads -= 1 } }
        if delay > .zero {
            try await Task.sleep(for: delay)
        }
        if fails {
            throw URLError(.timedOut)
        }
        if missing {
            throw FileError.downloadFailed(404)
        }
    }
}

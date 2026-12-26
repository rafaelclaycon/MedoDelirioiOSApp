//
//  CustomPhotoAlbumTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 25/12/26.
//

import Photos
import Testing
import UIKit
@testable import MedoDelirio

struct CustomPhotoAlbumTests {

    private final class FakeLibrary: PhotoLibraryProtocol {

        /// What the person answers when asked.
        var answers: [PHAccessLevel: PHAuthorizationStatus] = [:]
        /// What was decided before; levels missing here were never asked about.
        var statuses: [PHAccessLevel: PHAuthorizationStatus] = [:]
        var albumError: Error?
        var saveError: Error?

        private(set) var asked: [PHAccessLevel] = []
        private(set) var savedToAlbums: [String] = []
        private(set) var savedOutsideAlbum = 0

        func authorizationStatus(for accessLevel: PHAccessLevel) -> PHAuthorizationStatus {
            statuses[accessLevel] ?? .notDetermined
        }

        func requestAuthorization(for accessLevel: PHAccessLevel) async -> PHAuthorizationStatus {
            asked.append(accessLevel)
            return answers[accessLevel] ?? .denied
        }

        func save(_ item: PhotoAlbumItem) async throws {
            if let saveError { throw saveError }
            savedOutsideAlbum += 1
        }

        func save(_ item: PhotoAlbumItem, toAlbumNamed albumName: String) async throws {
            if let albumError { throw albumError }
            savedToAlbums.append(albumName)
        }
    }

    private struct SomeError: Error {}

    private let library = FakeLibrary()
    private var album: CustomPhotoAlbum { CustomPhotoAlbum(library: library) }
    private let item = PhotoAlbumItem.image(UIImage())

    @Test
    func save_whenFullAccessWasGiven_shouldUseAlbumWithoutAsking() async throws {
        library.statuses = [.readWrite: .authorized]

        try await album.save(item)

        #expect(library.savedToAlbums == ["Medo e Delírio"])
        #expect(library.savedOutsideAlbum == 0)
        #expect(library.asked.isEmpty)
    }

    @Test
    func save_whenNeverAsked_shouldAskAndUseAlbum() async throws {
        library.answers = [.readWrite: .authorized]

        try await album.save(item)

        #expect(library.asked == [.readWrite])
        #expect(library.savedToAlbums.count == 1)
    }

    @Test
    func save_whenAccessIsLimited_shouldSaveOutsideAlbum() async throws {
        library.answers = [.readWrite: .limited]

        try await album.save(item)

        #expect(library.savedToAlbums.isEmpty)
        #expect(library.savedOutsideAlbum == 1)
        #expect(library.asked == [.readWrite])
    }

    @Test
    func save_whenAlbumFails_shouldStillSaveOnce() async throws {
        library.statuses = [.readWrite: .authorized]
        library.albumError = SomeError()

        try await album.save(item)

        #expect(library.savedOutsideAlbum == 1)
    }

    @Test
    func save_whenOnlyAddingIsAllowed_shouldSaveOutsideAlbum() async throws {
        library.answers = [.readWrite: .denied, .addOnly: .authorized]

        try await album.save(item)

        #expect(library.asked == [.readWrite, .addOnly])
        #expect(library.savedOutsideAlbum == 1)
    }

    @Test
    func save_whenEverythingIsDenied_shouldThrow() async {
        library.statuses = [.readWrite: .denied, .addOnly: .denied]

        await #expect(throws: CustomPhotoAlbumError.accessDenied) {
            try await album.save(item)
        }
        #expect(library.asked.isEmpty)
        #expect(library.savedOutsideAlbum == 0)
    }

    @Test
    func save_whenSavingFails_shouldThrow() async {
        library.statuses = [.readWrite: .limited]
        library.saveError = SomeError()

        await #expect(throws: SomeError.self) {
            try await album.save(item)
        }
    }

    // MARK: - Share Sheet

    @Test @MainActor
    func saveOption_shouldAppearOnlyForPicturesAndVideos() {
        let video = URL(fileURLWithPath: "/tmp/video.mov")
        let clip = URL(fileURLWithPath: "/tmp/clip.mp4")
        let sound = URL(fileURLWithPath: "/tmp/sound.mp3")
        let link = URL(string: "https://example.com/video.mp4")!

        #expect(SaveToAlbumActivity().canPerform(withActivityItems: [UIImage()]))
        #expect(SaveToAlbumActivity().canPerform(withActivityItems: [video]))
        #expect(SaveToAlbumActivity().canPerform(withActivityItems: [clip]))
        #expect(!SaveToAlbumActivity().canPerform(withActivityItems: [sound]))
        #expect(!SaveToAlbumActivity().canPerform(withActivityItems: [link]))
        #expect(!SaveToAlbumActivity().canPerform(withActivityItems: [video, sound]))
        #expect(!SaveToAlbumActivity().canPerform(withActivityItems: []))
    }

    @Test @MainActor
    func saveOption_shouldBeNamedAfterWhatItSaves() {
        let activity = SaveToAlbumActivity()

        _ = activity.canPerform(withActivityItems: [URL(fileURLWithPath: "/tmp/video.mov")])
        #expect(activity.activityTitle == "Salvar Vídeo")

        _ = activity.canPerform(withActivityItems: [UIImage()])
        #expect(activity.activityTitle == "Salvar Imagem")
    }
}

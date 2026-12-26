//
//  CustomPhotoAlbum.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 20/10/22.
//

import Photos
import UIKit

/// Something the app made that can be saved to Photos.
enum PhotoAlbumItem {
    case image(UIImage)
    case video(URL)
}

/// The parts of Photos that `CustomPhotoAlbum` needs, so tests don't touch the real library.
protocol PhotoLibraryProtocol {
    func authorizationStatus(for accessLevel: PHAccessLevel) -> PHAuthorizationStatus
    func requestAuthorization(for accessLevel: PHAccessLevel) async -> PHAuthorizationStatus
    func save(_ item: PhotoAlbumItem) async throws
    /// Creates the album if there isn't one yet.
    func save(_ item: PhotoAlbumItem, toAlbumNamed albumName: String) async throws
}

/// Saves what the app exports to an album of its own in Photos.
///
/// Finding and creating albums takes full access to the library. With anything less the
/// item is still saved, just not in the album.
struct CustomPhotoAlbum {

    static let albumName = "Medo e Delírio"
    static let shared = CustomPhotoAlbum()

    private let library: PhotoLibraryProtocol

    init(library: PhotoLibraryProtocol = SystemPhotoLibrary()) {
        self.library = library
    }

    func save(_ item: PhotoAlbumItem) async throws {
        var access = library.authorizationStatus(for: .readWrite)
        if access == .notDetermined {
            access = await library.requestAuthorization(for: .readWrite)
        }

        switch access {
        case .authorized:
            do {
                try await library.save(item, toAlbumNamed: Self.albumName)
            } catch {
                // Nothing was saved: Photos applies a set of changes whole or not at all.
                try await library.save(item)
            }

        case .limited:
            try await library.save(item)

        default:
            // Someone who won't open their library may still let the app add to it.
            guard await canAddToLibrary() else {
                throw CustomPhotoAlbumError.accessDenied
            }
            try await library.save(item)
        }
    }

    private func canAddToLibrary() async -> Bool {
        var access = library.authorizationStatus(for: .addOnly)
        if access == .notDetermined {
            access = await library.requestAuthorization(for: .addOnly)
        }
        return access == .authorized || access == .limited
    }
}

enum CustomPhotoAlbumError: Error, LocalizedError {

    case accessDenied
    case unreadableFile

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            "O app não tem permissão para salvar nas suas fotos. Você pode mudar isso nos Ajustes do sistema."
        case .unreadableFile:
            "Não foi possível ler o arquivo para salvar nas suas fotos."
        }
    }
}

// MARK: - System Library

struct SystemPhotoLibrary: PhotoLibraryProtocol {

    func authorizationStatus(for accessLevel: PHAccessLevel) -> PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: accessLevel)
    }

    func requestAuthorization(for accessLevel: PHAccessLevel) async -> PHAuthorizationStatus {
        await PHPhotoLibrary.requestAuthorization(for: accessLevel)
    }

    func save(_ item: PhotoAlbumItem) async throws {
        try checkFile(of: item)
        try await PHPhotoLibrary.shared().performChanges {
            _ = Self.creationRequest(for: item)
        }
    }

    func save(_ item: PhotoAlbumItem, toAlbumNamed albumName: String) async throws {
        try checkFile(of: item)
        let album = existingAlbum(named: albumName)
        try await PHPhotoLibrary.shared().performChanges {
            guard let asset = Self.creationRequest(for: item)?.placeholderForCreatedAsset else { return }
            let albumRequest = album.flatMap { PHAssetCollectionChangeRequest(for: $0) }
                ?? PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: albumName)
            albumRequest.addAssets([asset] as NSArray)
        }
    }

    private static func creationRequest(for item: PhotoAlbumItem) -> PHAssetChangeRequest? {
        switch item {
        case .image(let image):
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        case .video(let url):
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
    }

    /// So a missing file is reported instead of looking like it was saved.
    private func checkFile(of item: PhotoAlbumItem) throws {
        if case .video(let url) = item, !FileManager.default.isReadableFile(atPath: url.path) {
            throw CustomPhotoAlbumError.unreadableFile
        }
    }

    private func existingAlbum(named albumName: String) -> PHAssetCollection? {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "title = %@", albumName)
        return PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: options).firstObject
    }
}

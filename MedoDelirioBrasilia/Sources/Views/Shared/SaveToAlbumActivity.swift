//
//  SaveToAlbumActivity.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 25/12/26.
//

import UIKit
import UniformTypeIdentifiers

/// The share sheet's "Salvar Imagem" and "Salvar Vídeo", but into the app's album: the
/// system's own option can't be pointed at an album.
final class SaveToAlbumActivity: UIActivity {

    static let type = UIActivity.ActivityType("com.rafaelschmitt.MedoDelirioBrasilia.saveToAlbum")

    /// Why the last save failed, for whoever presented the sheet to show.
    private(set) var error: Error?

    private var items: [PhotoAlbumItem] = []

    override class var activityCategory: UIActivity.Category { .action }
    override var activityType: UIActivity.ActivityType? { Self.type }
    override var activityImage: UIImage? { UIImage(systemName: "square.and.arrow.down") }

    override var activityTitle: String? {
        if case .video = items.first { "Salvar Vídeo" } else { "Salvar Imagem" }
    }

    override func canPerform(withActivityItems activityItems: [Any]) -> Bool {
        // Kept so the title can tell a video from an image before the option is picked.
        items = activityItems.compactMap(Self.albumItem)
        return !items.isEmpty && items.count == activityItems.count
    }

    override func prepare(withActivityItems activityItems: [Any]) {
        items = activityItems.compactMap(Self.albumItem)
    }

    override func perform() {
        let items = items
        Task { @MainActor in
            do {
                for item in items {
                    try await CustomPhotoAlbum.shared.save(item)
                }
                activityDidFinish(true)
            } catch {
                self.error = error
                activityDidFinish(false)
            }
        }
    }

    static func albumItem(from activityItem: Any) -> PhotoAlbumItem? {
        if let image = activityItem as? UIImage {
            return .image(image)
        }
        if let url = activityItem as? URL, url.isFileURL,
           UTType(filenameExtension: url.pathExtension)?.conforms(to: .movie) == true {
            return .video(url)
        }
        return nil
    }
}

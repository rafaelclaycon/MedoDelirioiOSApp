//
//  LinkShareButton.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 26/09/26.
//

import CoreTransferable
import SwiftUI
import UIKit

/// A share button for a link, with the preview the share sheet shows at its top.
///
/// Use it for share buttons in a toolbar. It's a plain `ShareLink`, so the toolbar keeps
/// it a native bar button and the system anchors the share sheet to it, including the
/// Liquid Glass morph into a popover at regular width. `.shareSheet(item:)` puts a UIKit
/// view inside the item, which turned it into a custom-view item that glitched on the
/// unfolded iPhone Duo (the sheet grew from an orb; the button jumped as its label
/// changed). Outside toolbars `.shareSheet(item:)` is fine, and it can also hand apps
/// like Messages our own link preview, which `ShareLink` can't.
///
/// The preview image is loaded ahead of time (`loadImage(from:)`, from the screen's
/// `.task`), so tapping shares straight away. Until it arrives the preview uses
/// `placeholderSymbol`; the button stays the same view either way, so the toolbar
/// never rebuilds it.
///
/// `onShared` runs once a share completes: a destination (Messages, Copiar, …) was picked
/// and took the link. Opening the sheet, or closing it without picking one, doesn't count.
/// `ShareLink` has no callback for that, so `ShareLinkObserver` listens to its sheet.
///
/// `@MainActor` is spelled out because the one `View` implies makes the compiler forget,
/// in Swift 5 mode, that `onShared` is `@Sendable`, and warn about it.
@MainActor
struct LinkShareButton: View {

    let url: URL
    let title: String
    let image: Image?
    var placeholderSymbol: String = "link"
    var accessibilityLabel: LocalizedStringKey = "Compartilhar"
    var onShared: @Sendable () -> Void = {}

    var body: some View {
        ShareLink(
            item: SharedLink(url: url, onShared: onShared),
            preview: SharePreview(title, image: image ?? Image(systemName: placeholderSymbol))
        ) {
            Label(accessibilityLabel, systemImage: "square.and.arrow.up")
        }
    }

    /// Downloads the preview image, or nil when there's none or it fails to load.
    static func loadImage(from url: URL?) async -> Image? {
        guard let url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let uiImage = UIImage(data: data) else {
            return nil
        }
        return Image(uiImage: uiImage)
    }
}

/// The URL to share, which also tells `ShareLinkObserver` when to look for the sheet.
///
/// The system asks for the URL when the button appears, when the sheet opens and when a
/// destination is picked. So being asked for it doesn't mean it was shared.
struct SharedLink: Transferable {

    let url: URL
    let onShared: @Sendable () -> Void

    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { link in
            Task { @MainActor in
                ShareLinkObserver.shared.lookForSheet(onShared: link.onShared)
            }
            return link.url
        }
    }
}

/// Finds the share sheet a toolbar `ShareLink` presents and listens for its result.
@MainActor
final class ShareLinkObserver {

    static let shared = ShareLinkObserver()

    private var search: Task<Void, Never>?
    private weak var observedSheet: UIActivityViewController?

    /// Looks for the sheet for a few seconds, since it's presented just after the system
    /// asks for the link. A newer search replaces the previous one: the last link asked
    /// for is the one being shared.
    func lookForSheet(onShared: @escaping @Sendable () -> Void) {
        search?.cancel()
        search = Task {
            for _ in 0..<60 {
                if let sheet = Self.presentedSheet() {
                    observe(sheet, onShared: onShared)
                    return
                }
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
            }
        }
    }

    /// Runs `onShared` when `sheet` completes a share, keeping the handler SwiftUI set.
    func observe(_ sheet: UIActivityViewController, onShared: @escaping @Sendable () -> Void) {
        guard sheet !== observedSheet else { return }
        observedSheet = sheet

        let originalHandler = sheet.completionWithItemsHandler
        sheet.completionWithItemsHandler = { activityType, completed, items, error in
            originalHandler?(activityType, completed, items, error)
            if completed, activityType != nil {
                onShared()
            }
        }
    }

    /// The share sheet on screen, if it came from a toolbar button. The ones from
    /// `.shareSheet(item:)` point at a view instead, and report their own result.
    private static func presentedSheet() -> UIActivityViewController? {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)

        for window in windows {
            var controller = window.rootViewController
            while let presented = controller?.presentedViewController {
                controller = presented
            }
            if let sheet = controller as? UIActivityViewController,
               sheet.popoverPresentationController?.sourceItem is UIBarButtonItem {
                return sheet
            }
        }
        return nil
    }
}

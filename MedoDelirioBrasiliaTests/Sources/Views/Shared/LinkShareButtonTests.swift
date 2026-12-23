//
//  LinkShareButtonTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 23/12/26.
//

import CoreTransferable
import Synchronization
import Testing
import UIKit
@testable import MedoDelirio

@MainActor
struct LinkShareButtonTests {

    private final class Counter: Sendable {
        private let value = Mutex(0)
        var count: Int { value.withLock { $0 } }
        func increment() { value.withLock { $0 += 1 } }
    }

    private let url = URL(string: "https://example.com/episodio/1")!
    private let shares = Counter()

    private func makeSheet() -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    @Test("The system asking for the link isn't a share")
    func exportingTheLinkDoesNotCount() async throws {
        let link = SharedLink(url: url, onShared: { [shares] in shares.increment() })

        let data = try await link.exported(as: .url)
        try await Task.sleep(for: .milliseconds(200))

        #expect(!data.isEmpty)
        #expect(shares.count == 0)
    }

    @Test("Picking a destination counts once, however often the sheet is observed")
    func completedShareCountsOnce() {
        let observer = ShareLinkObserver()
        let sheet = makeSheet()
        observer.observe(sheet, onShared: { [shares] in shares.increment() })
        observer.observe(sheet, onShared: { [shares] in shares.increment() })

        sheet.completionWithItemsHandler?(.copyToPasteboard, true, nil, nil)

        #expect(shares.count == 1)
    }

    @Test("Closing the sheet, or giving up on a destination, doesn't count")
    func cancelledShareDoesNotCount() {
        let sheet = makeSheet()
        ShareLinkObserver().observe(sheet, onShared: { [shares] in shares.increment() })

        sheet.completionWithItemsHandler?(nil, false, nil, nil)
        sheet.completionWithItemsHandler?(.message, false, nil, nil)

        #expect(shares.count == 0)
    }

    @Test("The handler SwiftUI set still runs")
    func originalHandlerStillRuns() {
        let sheet = makeSheet()
        let original = Counter()
        sheet.completionWithItemsHandler = { _, _, _, _ in original.increment() }
        ShareLinkObserver().observe(sheet, onShared: { [shares] in shares.increment() })

        sheet.completionWithItemsHandler?(.copyToPasteboard, true, nil, nil)

        #expect(original.count == 1)
        #expect(shares.count == 1)
    }
}

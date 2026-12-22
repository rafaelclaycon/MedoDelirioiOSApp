//
//  TrendsUploaderTests.swift
//  MedoDelirioBrasiliaTests
//

import Testing
import Foundation
@testable import MedoDelirio

@MainActor
struct TrendsUploaderTests {

    /// Counts uploads, and can hold one open until told to let it finish.
    @MainActor
    private final class Server {
        var isEnabled = true
        var uploads = 0
        /// A request made from a cancelled task fails right away.
        var sawCancelledTask = false
        var holdsUploads = false
        private var held: CheckedContinuation<Void, Never>?

        func upload() async {
            uploads += 1
            if Task.isCancelled { sawCancelledTask = true }
            guard holdsUploads else { return }
            await withCheckedContinuation { held = $0 }
        }

        func finishUpload() {
            holdsUploads = false
            held?.resume()
            held = nil
        }
    }

    private let server = Server()

    private func makeUploader(delay: Duration) -> TrendsUploader {
        let server = server
        return TrendsUploader(delay: delay, isEnabled: { server.isEnabled }, send: { await server.upload() })
    }

    /// Waits for `condition`, for up to 5 seconds.
    private func wait(until condition: () -> Bool) async throws {
        for _ in 0..<500 where !condition() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(condition())
    }

    @Test
    func playsCloseTogether_shareOneUpload() async throws {
        let sut = makeUploader(delay: .milliseconds(100))

        for _ in 0..<5 { sut.somethingWasLogged() }
        #expect(server.uploads == 0)

        try await wait { server.uploads > 0 }
        try await Task.sleep(for: .milliseconds(250))
        #expect(server.uploads == 1)
        #expect(!server.sawCancelledTask)
    }

    @Test
    func aPlayAfterAnUpload_isUploadedToo() async throws {
        let sut = makeUploader(delay: .milliseconds(10))

        sut.somethingWasLogged()
        try await wait { server.uploads == 1 }
        sut.somethingWasLogged()
        try await wait { server.uploads == 2 }
    }

    @Test
    func leavingTheApp_sendsWithoutWaiting_andOnlyOnce() async throws {
        let sut = makeUploader(delay: .milliseconds(300))

        sut.somethingWasLogged()
        sut.appDidEnterBackground()
        try await wait { server.uploads == 1 }

        try await Task.sleep(for: .milliseconds(450))
        #expect(server.uploads == 1)
        #expect(!server.sawCancelledTask)
    }

    @Test
    func leavingTheApp_withNothingWaiting_sendsNothing() async throws {
        let sut = makeUploader(delay: .seconds(60))

        sut.appDidEnterBackground()
        try await Task.sleep(for: .milliseconds(100))
        #expect(server.uploads == 0)
    }

    @Test
    func askingDuringAnUpload_runsOneMoreAfterIt() async throws {
        let sut = makeUploader(delay: .seconds(60))
        server.holdsUploads = true

        let first = Task { await sut.sendNow() }
        try await wait { server.uploads == 1 }
        await sut.sendNow()
        await sut.sendNow()
        #expect(server.uploads == 1)

        server.finishUpload()
        await first.value
        #expect(server.uploads == 2)
    }

    @Test
    func withSharingOff_nothingIsSent() async throws {
        let sut = makeUploader(delay: .milliseconds(50))
        server.isEnabled = false

        sut.somethingWasLogged()
        await sut.sendNow()
        #expect(server.uploads == 0)

        // Turned off while an upload waits.
        server.isEnabled = true
        sut.somethingWasLogged()
        server.isEnabled = false
        try await Task.sleep(for: .milliseconds(200))
        #expect(server.uploads == 0)
    }
}

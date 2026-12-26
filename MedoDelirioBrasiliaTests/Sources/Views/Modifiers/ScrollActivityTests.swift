//
//  ScrollActivityTests.swift
//  MedoDelirioBrasiliaTests
//

import Testing
@testable import MedoDelirio

@MainActor
struct ScrollActivityTests {

    @Test
    func waitUntilSettled_whileThePageMoves_shouldWaitForItToStop() async throws {
        let sut = ScrollActivity()
        sut.isMoving = true
        var didFinish = false

        let wait = Task {
            await sut.waitUntilSettled()
            didFinish = true
        }
        try await Task.sleep(for: .milliseconds(200))
        #expect(!didFinish)

        sut.isMoving = false
        await wait.value
        #expect(didFinish)
    }

    @Test(.timeLimit(.minutes(1)))
    func waitUntilSettled_whenCancelled_shouldReturn() async {
        let sut = ScrollActivity()
        sut.isMoving = true

        let wait = Task { await sut.waitUntilSettled() }
        wait.cancel()

        await wait.value
    }
}

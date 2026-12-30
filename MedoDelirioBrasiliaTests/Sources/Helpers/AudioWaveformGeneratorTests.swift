//
//  AudioWaveformGeneratorTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 01/08/26.
//

import AVFoundation
import Testing
@testable import MedoDelirio

struct AudioWaveformGeneratorTests {

    /// Token whose bundle is the test bundle, so fixtures can be located from a struct suite.
    private final class BundleToken {}

    /// A stereo, 48 kHz MP3 — the same shape as the podcast episodes Share Clip
    /// reads. Reading it into a mono buffer used to fail with
    /// `com.apple.coreaudio.avfaudio error -50`, which broke the Criar Clipe screen.
    private var stereoFileURL: URL {
        Bundle(for: BundleToken.self)
            .url(forResource: "A9AFA060-B5E9-4A76-9E8C-12DB5DED51C5", withExtension: "mp3")!
    }

    @Test func `A stereo file returns normalised bars`() async throws {
        let file = try AVAudioFile(forReading: stereoFileURL)
        #expect(file.processingFormat.channelCount == 2) // Fixture is expected to be stereo.

        let barCount = 200
        let bars = try await AudioWaveformGenerator.generate(from: stereoFileURL, barCount: barCount)

        #expect(bars.count == barCount)
        let peak = try #require(bars.max())
        #expect(abs(peak - 1) < 0.0001) // Bars should be normalised to a peak of 1.
        #expect(bars.allSatisfy { $0 >= 0 && $0 <= 1 })
        #expect(bars.contains { $0 > 0 }) // A file with audio should not produce an all-silent waveform.
    }

    /// More bars than frames leaves nothing to average per bar, which should
    /// degrade to silence instead of dividing by zero.
    @Test func `More bars than frames returns silence`() async throws {
        let file = try AVAudioFile(forReading: stereoFileURL)
        let barCount = Int(file.length) + 1

        let bars = try await AudioWaveformGenerator.generate(from: stereoFileURL, barCount: barCount)

        #expect(bars.count == barCount)
        #expect(bars.allSatisfy { $0 == 0 })
    }
}

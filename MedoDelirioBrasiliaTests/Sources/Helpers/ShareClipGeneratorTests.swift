//
//  ShareClipGeneratorTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 25/12/26.
//

import AVFoundation
import Testing
import UIKit
@testable import MedoDelirio

/// Serialized because every test exports a real video.
@Suite(.serialized)
struct ShareClipGeneratorTests {

    /// `AVVideoCompositionCoreAnimationTool`, which draws the progress and transcript over
    /// the clip, crashes the app in the Simulator, where Xcode Cloud runs these tests.
    /// It works on an iPhone and on a Mac.
    private static let canExportClips: Bool = {
        #if targetEnvironment(simulator)
        false
        #else
        true
        #endif
    }()

    // MARK: - Helpers

    private let clipStart: TimeInterval = 1
    private let clipDuration: TimeInterval = 4

    private func episode(title: String) -> PodcastEpisode {
        PodcastEpisode(
            id: "share-clip-test",
            title: title,
            pubDate: Date(timeIntervalSince1970: 1_700_000_000),
            audioURL: URL(string: "https://example.com/share-clip-test.mp3")!,
            description: nil,
            imageURL: nil,
            duration: nil,
            explicit: false
        )
    }

    /// Writes a 6-second tone to a temporary file.
    private func makeAudioFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("share-clip-test-\(UUID().uuidString).caf")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1))
        let frameCount = AVAudioFrameCount(6 * format.sampleRate)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount))
        buffer.frameLength = frameCount
        let samples = try #require(buffer.floatChannelData)[0]
        for i in 0..<Int(frameCount) {
            samples[i] = 0.3 * Float(sin(2 * Double.pi * 440 * Double(i) / format.sampleRate))
        }
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        return url
    }

    private func generateClip(title: String, transcriptCues: [SRTCue] = []) async throws -> URL {
        let audioURL = try makeAudioFile()
        defer { try? FileManager.default.removeItem(at: audioURL) }
        return try await ShareClipGenerator.generate(
            config: .init(
                episode: episode(title: title),
                audioFileURL: audioURL,
                clipStart: clipStart,
                clipEnd: clipStart + clipDuration,
                transcriptCues: transcriptCues
            )
        )
    }

    private func frame(of url: URL, at seconds: TimeInterval) async throws -> CGImage {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        return try await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600)).image
    }

    /// RGBA bytes of a region, given in the video's top-left coordinates.
    private func pixels(of image: CGImage, in rect: CGRect) throws -> [UInt8] {
        let region = try #require(image.cropping(to: rect.integral))
        var bytes = [UInt8](repeating: 0, count: region.width * region.height * 4)
        let context = try #require(CGContext(
            data: &bytes,
            width: region.width,
            height: region.height,
            bitsPerComponent: 8,
            bytesPerRow: region.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(region, in: CGRect(x: 0, y: 0, width: region.width, height: region.height))
        return bytes
    }

    /// Whether the progress track is filled (orange) at a fraction of its width.
    private func isTrackFilled(in image: CGImage, at fraction: CGFloat) throws -> Bool {
        let track = ShareClipVideoLayout(videoSize: ShareClipGenerator.videoSize).trackFrame
        let point = CGRect(x: track.minX + track.width * fraction, y: track.midY, width: 1, height: 1)
        let rgba = try pixels(of: image, in: point)
        return Int(rgba[0]) - Int(rgba[2]) > 100
    }

    private func brightPixelCount(in image: CGImage, rect: CGRect) throws -> Int {
        let bytes = try pixels(of: image, in: rect)
        return stride(from: 0, to: bytes.count, by: 4).count { bytes[$0] > 200 && bytes[$0 + 2] > 200 }
    }

    // MARK: - Tests

    @Test(.enabled(if: canExportClips, "Exporting a clip crashes in the Simulator"))
    func generate_whenAudioIsValid_shouldExportPictureAndSoundWithClipLength() async throws {
        let url = try await generateClip(title: "Clip length")
        defer { try? FileManager.default.removeItem(at: url) }

        let asset = AVURLAsset(url: url)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        let videoTrack = try #require(videoTracks.first)

        #expect(videoTracks.count == 1)
        #expect(audioTracks.count == 1)
        #expect(try await videoTrack.load(.naturalSize) == ShareClipGenerator.videoSize)
        #expect(abs(try await asset.load(.duration).seconds - clipDuration) < 0.1)
    }

    @Test(.enabled(if: canExportClips, "Exporting a clip crashes in the Simulator"))
    func generate_shouldFillProgressTrackAsClipPlays() async throws {
        let url = try await generateClip(title: "Progress")
        defer { try? FileManager.default.removeItem(at: url) }

        let start = try await frame(of: url, at: 0.2)
        #expect(try !isTrackFilled(in: start, at: 0.25))

        let middle = try await frame(of: url, at: clipDuration / 2)
        #expect(try isTrackFilled(in: middle, at: 0.25))
        #expect(try !isTrackFilled(in: middle, at: 0.75))

        let end = try await frame(of: url, at: clipDuration - 0.2)
        #expect(try isTrackFilled(in: end, at: 0.75))
    }

    @Test(.enabled(if: canExportClips, "Exporting a clip crashes in the Simulator"))
    func generate_whenThereAreCues_shouldShowEachOnlyDuringItsTime() async throws {
        // From 1 to 3 seconds into the clip.
        let cue = SRTCue(index: 1, startTime: clipStart + 1, endTime: clipStart + 3, text: "Uma frase da transcrição")
        let url = try await generateClip(title: "Transcript", transcriptCues: [cue])
        defer { try? FileManager.default.removeItem(at: url) }
        let slot = ShareClipVideoLayout(videoSize: ShareClipGenerator.videoSize, includesTranscript: true).transcriptFrame

        let before = try await frame(of: url, at: 0.5)
        let during = try await frame(of: url, at: 2)
        let after = try await frame(of: url, at: 3.5)

        #expect(try brightPixelCount(in: before, rect: slot) == 0)
        #expect(try brightPixelCount(in: during, rect: slot) > 500)
        #expect(try brightPixelCount(in: after, rect: slot) == 0)
    }

    @Test
    func generate_whenAudioCannotBeRead_shouldThrowAudioTrimFailed() async throws {
        let unreadableAudio = FileManager.default.temporaryDirectory
            .appendingPathComponent("unreadable-\(UUID().uuidString).mp3")
        try Data("not audio".utf8).write(to: unreadableAudio)
        defer { try? FileManager.default.removeItem(at: unreadableAudio) }

        await #expect(throws: ShareClipError.audioTrimFailed) {
            try await ShareClipGenerator.generate(
                config: .init(
                    episode: episode(title: "Unreadable"),
                    audioFileURL: unreadableAudio,
                    clipStart: 0,
                    clipEnd: 1
                )
            )
        }
    }
}

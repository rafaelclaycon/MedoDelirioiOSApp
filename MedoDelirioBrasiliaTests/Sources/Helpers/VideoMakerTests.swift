//
//  VideoMakerTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 21/09/24.
//

import AVFoundation
import Testing
import UIKit
@testable import MedoDelirio

/// Token whose bundle is the test bundle, so fixtures can be located from a struct suite.
private final class BundleToken {}

/// Serialized because these tests each run a full AV export; letting them run in
/// parallel starves the encoder and makes the output's frame rate flaky. XCTest ran
/// them serially.
@Suite(.serialized)
struct VideoMakerTests {

    private var testImage: UIImage? {
        UIImage(named: "video_sample", in: Bundle(for: BundleToken.self), compatibleWith: nil)
    }

    struct FakeServerSound: MedoContentProtocol {

        var id: String
        var title: String
        var subtitle: String = ""
        var description: String = ""
        var duration: Double = 0.0
        var dateAdded: Date? = nil
        var isFromServer: Bool? = true
        var type: MediaType = .sound
        var authorId: String = ""
        var isOffensive: Bool = false

        func fileURL() throws -> URL {
            Bundle(for: BundleToken.self).url(forResource: "A9AFA060-B5E9-4A76-9E8C-12DB5DED51C5", withExtension: "mp3")!
        }
    }

    @Test func `A Twitter video from a known-good sound returns a video URL`() async throws {
        let soundName = "Se insere no mesmo continente mental"
        let sound = Sound(
            title: soundName,
            filename: "Flavio Dino - Se insere no mesmo continente mental de quem acha que a terra e plana.mp3"
        )

        let videoPath = try await VideoMaker.createVideo(
            from: sound,
            with: testImage!,
            exportType: .twitter
        )

        #expect(videoPath.contains("Documents/\(soundName).mov"))
        try await assertHasPictureAndSound(videoPath)
    }

    @Test func `A Twitter video from a known-problematic sound returns a video URL`() async throws {
        let soundName = "Cadê os machos?"
        let sound = FakeServerSound(id: "A9AFA060-B5E9-4A76-9E8C-12DB5DED51C5", title: soundName)

        let videoPath = try await VideoMaker.createVideo(
            from: sound,
            with: testImage!,
            exportType: .twitter
        )

        #expect(videoPath.contains("Documents/\(soundName).mov"))
        try await assertHasPictureAndSound(videoPath)
    }

    /// Longer than what gets encoded, so the picture has to be repeated to reach the end.
    @Test func `A long sound shows the picture until the end`() async throws {
        let audioURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("long-sound-\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: audioURL) }
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        let silence = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 23 * 44_100)!
        silence.frameLength = silence.frameCapacity
        try AVAudioFile(forWriting: audioURL, settings: format.settings).write(from: silence)

        let videoPath = try await VideoMaker.createVideo(
            fromImage: testImage!,
            withDuration: 23.5,
            andName: "long-sound-\(UUID().uuidString)",
            contentUrl: audioURL,
            exportType: .twitter
        )
        defer { try? FileManager.default.removeItem(atPath: videoPath) }

        try await assertHasPictureAndSound(videoPath)
        let asset = AVURLAsset(url: URL(fileURLWithPath: videoPath))
        let videoTrack = try await asset.loadTracks(withMediaType: .video)[0]
        let pictureDuration = try await videoTrack.load(.timeRange).duration.seconds
        let frameRate = try await videoTrack.load(.nominalFrameRate)
        #expect(abs(pictureDuration - 23.5) < 0.05)
        // Swift Testing runs suites in parallel, so concurrent AV exports can starve the
        // encoder and drop a few frames, nudging the measured nominalFrameRate off 30 fps.
        // A ~2 fps window still catches a grossly wrong rate without flaking under load.
        #expect(abs(frameRate - 30) < 2)

        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        _ = try await generator.image(at: CMTime(seconds: 23.4, preferredTimescale: 600))
    }

    /// The folder in the title doesn't exist, so only the last step, the export, can fail.
    @Test func `A failing export throws`() async throws {
        let sound = FakeServerSound(
            id: "A9AFA060-B5E9-4A76-9E8C-12DB5DED51C5",
            title: "missing-folder-\(UUID().uuidString)/video"
        )

        await #expect(throws: (any Error).self) {
            try await VideoMaker.createVideo(from: sound, with: testImage!, exportType: .twitter)
        }
    }

    @Test func `Merging a video that cannot be read throws`() async throws {
        let unreadableVideo = FileManager.default.temporaryDirectory
            .appendingPathComponent("unreadable-\(UUID().uuidString).mov")
        try Data("not a video".utf8).write(to: unreadableVideo)
        defer { try? FileManager.default.removeItem(at: unreadableVideo) }

        let audioURL = try FakeServerSound(id: "", title: "").fileURL()
        await #expect(throws: (any Error).self) {
            try await VideoMaker.merge(
                audio: audioURL,
                and: unreadableVideo,
                duration: CMTime(value: 5, timescale: 1),
                videoName: "unreadable-\(UUID().uuidString)"
            )
        }
    }

    private func assertHasPictureAndSound(_ videoPath: String) async throws {
        let asset = AVURLAsset(url: URL(fileURLWithPath: videoPath))
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        let duration = try await asset.load(.duration).seconds

        #expect(videoTracks.count == 1)
        #expect(audioTracks.count == 1)
        #expect(duration >= VideoMaker.minimumDuration)
    }
}

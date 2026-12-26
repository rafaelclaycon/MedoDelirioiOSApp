//
//  VideoMakerTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 21/09/24.
//

import AVFoundation
import XCTest
@testable import MedoDelirio

final class VideoMakerTests: XCTestCase {

    private var testImage: UIImage? {
        UIImage(named: "video_sample", in: Bundle(for: type(of: self)), compatibleWith: nil)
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
            Bundle(for: VideoMakerTests.self).url(forResource: "A9AFA060-B5E9-4A76-9E8C-12DB5DED51C5", withExtension: "mp3")!
        }
    }

    func testCreateVideo_whenTwitterVideoWithKnownToWorkSound_shouldReturnVideoURL() async throws {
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

        XCTAssertTrue(videoPath.contains("Documents/\(soundName).mov"))
        try await assertHasPictureAndSound(videoPath)
    }

    func testCreateVideo_whenTwitterVideoWithKnownProblematicSound_shouldReturnVideoURL() async throws {
        let soundName = "Cadê os machos?"
        let sound = FakeServerSound(id: "A9AFA060-B5E9-4A76-9E8C-12DB5DED51C5", title: soundName)

        let videoPath = try await VideoMaker.createVideo(
            from: sound,
            with: testImage!,
            exportType: .twitter
        )

        XCTAssertTrue(videoPath.contains("Documents/\(soundName).mov"))
        try await assertHasPictureAndSound(videoPath)
    }

    /// Longer than what gets encoded, so the picture has to be repeated to reach the end.
    func testCreateVideo_whenSoundIsLong_shouldShowPictureUntilTheEnd() async throws {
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
        XCTAssertEqual(pictureDuration, 23.5, accuracy: 0.05)
        XCTAssertEqual(frameRate, 30, accuracy: 0.1)

        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        _ = try await generator.image(at: CMTime(seconds: 23.4, preferredTimescale: 600))
    }

    /// The folder in the title doesn't exist, so only the last step, the export, can fail.
    func testCreateVideo_whenExportFails_shouldThrow() async throws {
        let sound = FakeServerSound(
            id: "A9AFA060-B5E9-4A76-9E8C-12DB5DED51C5",
            title: "missing-folder-\(UUID().uuidString)/video"
        )

        do {
            let videoPath = try await VideoMaker.createVideo(from: sound, with: testImage!, exportType: .twitter)
            XCTFail("Should have thrown, but returned \(videoPath)")
        } catch {}
    }

    func testMerge_whenVideoCannotBeRead_shouldThrow() async throws {
        let unreadableVideo = FileManager.default.temporaryDirectory
            .appendingPathComponent("unreadable-\(UUID().uuidString).mov")
        try Data("not a video".utf8).write(to: unreadableVideo)
        defer { try? FileManager.default.removeItem(at: unreadableVideo) }

        do {
            let url = try await VideoMaker.merge(
                audio: FakeServerSound(id: "", title: "").fileURL(),
                and: unreadableVideo,
                duration: CMTime(value: 5, timescale: 1),
                videoName: "unreadable-\(UUID().uuidString)"
            )
            XCTFail("Should have thrown, but returned \(url)")
        } catch {}
    }

    private func assertHasPictureAndSound(
        _ videoPath: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let asset = AVURLAsset(url: URL(fileURLWithPath: videoPath))
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        let duration = try await asset.load(.duration).seconds

        XCTAssertEqual(videoTracks.count, 1, file: file, line: line)
        XCTAssertEqual(audioTracks.count, 1, file: file, line: line)
        XCTAssertGreaterThanOrEqual(duration, VideoMaker.minimumDuration, file: file, line: line)
    }

//    func testCreateVideo_whenTwitterVideoWithKnownToWorkSound_shouldReturnVideoURL() async throws {
//        let soundName = "Se insere no mesmo continente mental"
//        let sound = Sound(
//            title: soundName,
//            filename: "Flavio Dino - Se insere no mesmo continente mental de quem acha que a terra e plana.mp3"
//        )
//
//        let videoPath = try await VideoMaker.createVideo(
//            from: sound,
//            with: testImage!,
//            exportType: .twitter
//        )
//
//        XCTAssertTrue(videoPath?.contains("Documents/\(soundName).mov") ?? false)
//    }
//
//    func testCreateVideo_whenTwitterVideoWithKnownProblematicSound_shouldReturnVideoURL() async throws {
//        let soundName = "Cadê os machos?"
//        let sound = Sound(
//            title: soundName,
//            filename: "Flavio Dino - Se insere no mesmo continente mental de quem acha que a terra e plana.mp3"
//        )
//
//        let videoPath = try await VideoMaker.createVideo(
//            from: sound,
//            with: testImage!,
//            exportType: .twitter
//        )
//
//        XCTAssertTrue(videoPath?.contains("Documents/\(soundName).mov") ?? false)
//    }
}

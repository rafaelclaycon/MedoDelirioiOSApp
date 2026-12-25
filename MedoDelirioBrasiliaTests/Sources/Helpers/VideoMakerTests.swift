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

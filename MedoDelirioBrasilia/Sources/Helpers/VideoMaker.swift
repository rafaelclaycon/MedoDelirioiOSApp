import UIKit
import AVFoundation

class VideoMaker {

    /// The shortest a generated video can be, in seconds. Sounds shorter than this
    /// are padded with a frozen frame so they don't loop frantically on platforms
    /// like X and so viewers have time to read the content in an Instagram Story.
    static let minimumDuration: CGFloat = 5.0

    /// A little breathing room added to the end of every video so the last frame
    /// doesn't cut the instant the sound finishes — even for sounds already longer
    /// than `minimumDuration`.
    static let endTail: CGFloat = 0.5

    static func createVideo(
        from content: any MedoContentProtocol,
        with sourceImage: UIImage,
        exportType: IntendedVideoDestination
    ) async throws -> String {
        let contentUrl = try content.fileURL()

        guard let audioDuration = VideoMaker.getAudioFileDuration(fileURL: contentUrl) else {
            throw VideoMakerError.couldNotObtainAudioDuration
        }

        let videoDuration = max(audioDuration, minimumDuration) + endTail

        return try await VideoMaker.createVideo(
            fromImage: sourceImage,
            withDuration: videoDuration,
            andName: content.title,
            contentUrl: contentUrl,
            exportType: exportType
        )
    }

    static func getAudioFileDuration(fileURL: URL) -> CGFloat? {
        do {
            let audioPlayer = try AVAudioPlayer(contentsOf: fileURL)
            return CGFloat(audioPlayer.duration)
        } catch {
            assertionFailure("Failed creating audio player: \(error).")
            return nil
        }
    }
    
    /// Puts the sound over the silent video and exports the result to the app's Documents folder.
    ///
    /// Throws when either file can't be read or the export fails, so a returned URL always
    /// points to a finished video.
    static func merge(
        audio audioUrl: URL,
        and videoUrl: URL,
        videoName: String
    ) async throws -> URL {
        let videoAsset = AVURLAsset(url: videoUrl)
        let audioAsset = AVURLAsset(url: audioUrl)
        let composition = AVMutableComposition()

        guard
            let sourceVideoTrack = try await videoAsset.loadTracks(withMediaType: .video).first,
            let sourceAudioTrack = try await audioAsset.loadTracks(withMediaType: .audio).first,
            let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
            let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        else {
            throw VideoMakerError.failedToMergeSoundAndVideo
        }

        let videoDuration = try await sourceVideoTrack.load(.timeRange).duration
        try videoTrack.insertTimeRange(
            CMTimeRange(start: .zero, duration: videoDuration),
            of: sourceVideoTrack,
            at: .zero
        )

        // Play the sound exactly once at the start, then hold on the frozen
        // frame in silence for the rest of the (padded) video. We never loop
        // the audio — looping would just recreate the frantic repetition that
        // padding the video is meant to avoid.
        let audioDuration = CMTimeMinimum(
            try await sourceAudioTrack.load(.timeRange).duration,
            videoDuration
        )
        try audioTrack.insertTimeRange(
            CMTimeRange(start: .zero, duration: audioDuration),
            of: sourceAudioTrack,
            at: .zero
        )

        videoTrack.preferredTransform = try await sourceVideoTrack.load(.preferredTransform)

        guard
            let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
            let exportSession = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality)
        else {
            throw VideoMakerError.failedToMergeSoundAndVideo
        }

        let outputURL = documentsURL.appendingPathComponent("\(videoName).mov")
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        exportSession.shouldOptimizeForNetworkUse = true
        try await exportSession.export(to: outputURL, as: .mp4)

        return outputURL
    }

    /// Creates the video in the app's Documents folder and returns the path to the file.
    static func createVideo(
        fromImage image: UIImage,
        withDuration duration: CGFloat,
        andName videoName: String,
        contentUrl: URL,
        exportType: IntendedVideoDestination
    ) async throws -> String {
        guard let staticImage = CIImage(image: image) else {
            throw VideoMakerError.invalidImage
        }
        
        var pixelBuffer: CVPixelBuffer?
        
        let attrs = [kCVPixelBufferCGImageCompatibilityKey: kCFBooleanTrue,
             kCVPixelBufferCGBitmapContextCompatibilityKey: kCFBooleanTrue] as CFDictionary
        
        let width: Int = Int(staticImage.extent.size.width)
        let height: Int = Int(staticImage.extent.size.height)
        
        CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attrs,
            &pixelBuffer
        )

        let context = CIContext()
        
        context.render(staticImage, to: pixelBuffer!)
        
        // Kept apart from the final video, which can have the same name.
        let silentVideoURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("silent_video_\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: silentVideoURL) }

        let assetwriter = try AVAssetWriter(outputURL: silentVideoURL, fileType: .mov)

        var videoWidth: Int = 0
        var videoHeight: Int = 0
        
        if exportType == IntendedVideoDestination.twitter {
            videoWidth = 1000
            videoHeight = 1000
        } else {
            videoWidth = 1080
            videoHeight = 1920
        }
        
        let assetWriterSettings = [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: videoWidth, AVVideoHeightKey: videoHeight] as [String: Any]
        let assetWriterInput = AVAssetWriterInput(mediaType: .video, outputSettings: assetWriterSettings)
        let assetWriterAdaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: assetWriterInput, sourcePixelBufferAttributes: nil)
        
        assetwriter.add(assetWriterInput)
        
        assetwriter.startWriting()
        assetwriter.startSession(atSourceTime: CMTime.zero)
        
        let framesPerSecond = 30.0
        
        let totalFrames = duration * framesPerSecond
        var frameCount = 0.0
        while frameCount < totalFrames {
            // A writer that failed never becomes ready again, so this would loop forever.
            guard assetwriter.status == .writing else {
                throw assetwriter.error ?? VideoMakerError.failedToCreateVideo
            }
            if assetWriterInput.isReadyForMoreMediaData {
                let frameTime = CMTimeMake(value: Int64(frameCount), timescale: Int32(framesPerSecond))
                assetWriterAdaptor.append(pixelBuffer!, withPresentationTime: frameTime)
                frameCount+=1
            }
        }

        assetWriterInput.markAsFinished()
        await assetwriter.finishWriting()

        pixelBuffer = nil

        guard assetwriter.status == .completed else {
            throw assetwriter.error ?? VideoMakerError.failedToCreateVideo
        }

        return try await merge(
            audio: contentUrl,
            and: silentVideoURL,
            videoName: videoName
        ).path
    }
}

enum VideoMakerError: Error, LocalizedError {

    case invalidImage
    case invalidURL
    case soundFilepathIsEmpty
    case unableToFindSoundFile
    case failedToCreateVideo
    case failedToMergeSoundAndVideo
    case couldNotObtainAudioDuration
    case unableToFindVideoFile
    case unknownError

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "A imagem passada para a criação do vídeo é inválida."
        case .invalidURL:
            return "A URL criada para localizar o vídeo gerado é inválida."
        case .soundFilepathIsEmpty:
            return "O caminho do arquivo de som está vazio."
        case .unableToFindSoundFile:
            return "Não foi possível encontrar o arquivo do som."
        case .failedToCreateVideo:
            return "Falha ao criar o vídeo a partir da imagem."
        case .failedToMergeSoundAndVideo:
            return "Falha ao tentar unir o som ao vídeo."
        case .couldNotObtainAudioDuration:
            return "Não foi possível obter a duração do som."
        case .unableToFindVideoFile:
            return "Não foi possível localizar o arquivo do vídeo gerado."
        case .unknownError:
            return "Erro desconhecido."
        }
    }
}

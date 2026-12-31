//
//  TranscriptProvider.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 21/03/26.
//

import Foundation

enum TranscriptState: Equatable {

    case idle
    case notAvailable(reason: String, isComingSoon: Bool = false)
    case loaded(cues: [SRTCue])
}

@Observable
final class TranscriptProvider {

    // MARK: - Observable State

    private(set) var state: TranscriptState = .idle
    private(set) var previousCue: SRTCue?
    private(set) var currentCue: SRTCue?
    private(set) var nextCue: SRTCue?
    /// True while playback sits in a stretch with no spoken line long enough to read as
    /// a pause: an intro, music, or silence. Lets the view show a placeholder instead of
    /// blank space. Brief gaps between consecutive lines stay below the threshold.
    private(set) var isInSilentGap: Bool = false

    // MARK: - Private

    @ObservationIgnored private var cues: [SRTCue] = []
    @ObservationIgnored private var lastRegion: Region?

    /// A gap shorter than this reads as the ordinary space between two lines, not a
    /// pause worth marking.
    private static let silentGapThreshold: TimeInterval = 4

    /// What part of the transcript playback is in, so `update` can skip redundant work
    /// without collapsing every gap into one (different gaps show different things).
    private enum Region: Equatable {
        case cue(Int)
        case gap(nextIndex: Int?)
    }

    // MARK: - Loading

    func load(episodeId: String?, pubDate: Date? = nil) {
        cues = []
        lastRegion = nil
        previousCue = nil
        currentCue = nil
        nextCue = nil
        isInSilentGap = false

        guard let episodeId, !episodeId.isEmpty else {
            state = .notAvailable(reason: "Nenhum episódio selecionado.")
            return
        }

        guard let fileURL = Self.findSRTFile(for: episodeId) else {
            if let pubDate, Self.isRecent(pubDate) {
                state = .notAvailable(
                    reason: "Transcrição a caminho! Episódios recentes podem levar algumas horas.",
                    isComingSoon: true
                )
            } else {
                state = .notAvailable(reason: "Transcrição não encontrada para esse episódio.")
            }
            return
        }

        guard let content = try? String(contentsOf: fileURL, encoding: .utf8) else {
            state = .notAvailable(reason: "Não foi possível ler o arquivo de transcrição.")
            return
        }

        let parsed = SRTParser.parse(content)
        guard !parsed.isEmpty else {
            state = .notAvailable(reason: "Arquivo SRT vazio ou inválido.")
            return
        }

        cues = parsed
        state = .loaded(cues: parsed)
    }

    // MARK: - Time Update

    /// Call this with the current playback time to update the active cues.
    func update(currentTime: TimeInterval) {
        guard !cues.isEmpty else { return }

        if let index = findCueIndex(for: currentTime) {
            guard lastRegion != .cue(index) else { return }
            lastRegion = .cue(index)

            previousCue = index > 0 ? cues[index - 1] : nil
            currentCue = cues[index]
            nextCue = index < cues.count - 1 ? cues[index + 1] : nil
            // An empty or whitespace-only cue is itself a non-spoken stretch.
            isInSilentGap = cues[index].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        } else {
            let upcomingIndex = cues.firstIndex { $0.startTime > currentTime }
            guard lastRegion != .gap(nextIndex: upcomingIndex) else { return }
            lastRegion = .gap(nextIndex: upcomingIndex)

            previousCue = nil
            currentCue = nil
            nextCue = upcomingIndex.map { cues[$0] }

            // The silent span runs from the previous line's end (or the episode start) to
            // the next line's start (or the end, once there are no more lines).
            let gapStart = upcomingIndex.map { $0 > 0 ? cues[$0 - 1].endTime : 0 } ?? (cues.last?.endTime ?? 0)
            let gapEnd = upcomingIndex.map { cues[$0].startTime } ?? .infinity
            isInSilentGap = gapEnd - gapStart >= Self.silentGapThreshold
        }
    }

    // MARK: - Binary Search

    /// Returns the index of the cue active at `time`, or nil if between cues.
    private func findCueIndex(for time: TimeInterval) -> Int? {
        var low = 0
        var high = cues.count - 1

        while low <= high {
            let mid = (low + high) / 2
            let cue = cues[mid]

            if time < cue.startTime {
                high = mid - 1
            } else if time > cue.endTime {
                low = mid + 1
            } else {
                return mid
            }
        }

        return nil
    }

    // MARK: - Helpers

    private static func isRecent(_ date: Date) -> Bool {
        let daysSincePublished = Calendar.current.dateComponents([.day], from: date, to: .now).day ?? 0
        return daysSincePublished < 5
    }

    // MARK: - File Path

    /// Finds an SRT file whose name starts with the episode ID.
    /// Matches `{episodeId}.srt`, `{episodeId}-anything.srt`, etc.
    static func findSRTFile(for episodeId: String) -> URL? {
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let transcriptsDir = documentsURL.appendingPathComponent(InternalFolderNames.transcripts)

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: transcriptsDir,
            includingPropertiesForKeys: nil
        ) else {
            return nil
        }

        let prefix = episodeId
        return contents.first { url in
            guard url.pathExtension.lowercased() == "srt" else { return false }
            let stem = url.deletingPathExtension().lastPathComponent
            guard stem.hasPrefix(prefix) else { return false }
            if stem.count == prefix.count { return true }
            let charAfter = stem[stem.index(stem.startIndex, offsetBy: prefix.count)]
            return charAfter == "-" || charAfter == "_" || charAfter == "."
        }
    }
}

// MARK: - Mocks

extension TranscriptProvider {

    static func mockLoaded() -> TranscriptProvider {
        let provider = TranscriptProvider()
        let mockCues: [SRTCue] = [
            SRTCue(index: 1, startTime: 0, endTime: 4, text: "Boa noite, boa noite."),
            SRTCue(index: 2, startTime: 4, endTime: 8, text: "Hoje o assunto é sério, gente."),
            SRTCue(index: 3, startTime: 8, endTime: 12, text: "Vamos lá que o bagulho tá doido."),
        ]
        provider.cues = mockCues
        provider.state = .loaded(cues: mockCues)
        provider.previousCue = mockCues[0]
        provider.currentCue = mockCues[1]
        provider.nextCue = mockCues[2]
        return provider
    }

    /// Thirty lines, five seconds each, from 9:40, so a preview player at 10:20 (620 s)
    /// lands in the middle of them.
    static func mockLoadedFullTranscript() -> TranscriptProvider {
        let provider = TranscriptProvider()
        let sentences = [
            "Boa noite, boa noite.",
            "Hoje o assunto é sério, gente.",
            "Vamos lá que o bagulho tá doido.",
            "E aí o cara chegou lá na sessão e falou assim, olha, eu não vou aceitar.",
            "Aí o outro respondeu na mesma hora, no microfone aberto pra todo mundo ouvir.",
            "O plenário inteiro ficou naquele burburinho."
        ]
        let mockCues = (0..<30).map { index in
            SRTCue(
                index: index + 1,
                startTime: 580 + Double(index) * 5,
                endTime: 585 + Double(index) * 5,
                text: sentences[index % sentences.count]
            )
        }
        provider.cues = mockCues
        provider.state = .loaded(cues: mockCues)
        provider.update(currentTime: 620)
        return provider
    }

    /// Two lines with a long silent stretch between them (10 s to 20 s). Updated to 15 s,
    /// so it sits in the gap: no current line, the music-note placeholder showing.
    static func mockLoadedInSilentGap() -> TranscriptProvider {
        let provider = TranscriptProvider()
        let mockCues: [SRTCue] = [
            SRTCue(index: 1, startTime: 0, endTime: 10, text: "Primeira fala, antes da pausa."),
            SRTCue(index: 2, startTime: 20, endTime: 24, text: "Voltamos depois da música."),
        ]
        provider.cues = mockCues
        provider.state = .loaded(cues: mockCues)
        provider.update(currentTime: 15)
        return provider
    }

    /// Loaded with a lead-in (0–10), a long gap (12–30), a short gap (33–34) and an outro
    /// (after 36), but no `update` yet, so a test can drive time itself.
    static func mockLoadedGapped() -> TranscriptProvider {
        let provider = TranscriptProvider()
        let mockCues: [SRTCue] = [
            SRTCue(index: 1, startTime: 10, endTime: 12, text: "Antes da pausa."),
            SRTCue(index: 2, startTime: 30, endTime: 33, text: "Depois da pausa."),
            SRTCue(index: 3, startTime: 34, endTime: 36, text: "E seguimos."),
        ]
        provider.cues = mockCues
        provider.state = .loaded(cues: mockCues)
        return provider
    }

    static func mockLoadedLongLines() -> TranscriptProvider {
        let provider = TranscriptProvider()
        let mockCues: [SRTCue] = [
            SRTCue(index: 1, startTime: 0, endTime: 6, text: "E aí o cara chegou lá na sessão do Congresso e falou assim: \"Olha, eu não vou aceitar essa situação de jeito nenhum, porque isso aqui é um absurdo completo.\""),
            SRTCue(index: 2, startTime: 6, endTime: 14, text: "Aí o outro respondeu na mesma hora, no microfone aberto pra todo mundo ouvir: \"O senhor está completamente equivocado, e eu tenho aqui os documentos que provam exatamente o contrário do que o senhor está dizendo nesta tribuna.\""),
            SRTCue(index: 3, startTime: 14, endTime: 20, text: "E o plenário inteiro ficou naquele burburinho, todo mundo falando ao mesmo tempo, ninguém se entendendo, e o presidente da mesa tentando colocar ordem naquela bagunça toda que não tinha mais jeito nenhum."),
        ]
        provider.cues = mockCues
        provider.state = .loaded(cues: mockCues)
        provider.previousCue = mockCues[0]
        provider.currentCue = mockCues[1]
        provider.nextCue = mockCues[2]
        return provider
    }
}

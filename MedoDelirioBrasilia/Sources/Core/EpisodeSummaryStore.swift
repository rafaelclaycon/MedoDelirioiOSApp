//
//  EpisodeSummaryStore.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 11/12/26.
//

import Foundation

/// AI-generated summaries of what each episode is about, shown in place of the podcast's
/// own description, which is mostly ads.
///
/// They travel inside `chapters.json`, but hiding chapters doesn't hide them: each has its
/// own switch in Settings. An episode without a summary falls back to its description.
@MainActor
@Observable
final class EpisodeSummaryStore {

    static let hiddenKey = "episodeSummariesHidden"

    /// Summary text by episode id.
    private var summaries: [String: String]
    @ObservationIgnored private let defaults: UserDefaults

    var isEnabled: Bool {
        didSet { defaults.set(!isEnabled, forKey: Self.hiddenKey) }
    }

    /// Whether any episode has a summary, enabled or not.
    var hasSummaries: Bool {
        !summaries.isEmpty
    }

    init(summaries: [String: String] = [:], defaults: UserDefaults = .standard) {
        self.summaries = summaries
        self.defaults = defaults
        self.isEnabled = !defaults.bool(forKey: Self.hiddenKey)
    }

    func summary(for episodeId: String) -> String? {
        isEnabled ? summaries[episodeId] : nil
    }

    /// Reads the summaries off the main actor. A file that can't be decoded leaves the
    /// current ones in place.
    func load(from url: URL = ChapterDownloadService.chaptersFileURL()) async {
        let loaded = await Task.detached { Self.summaries(inFileAt: url) }.value
        guard let loaded, loaded != summaries else { return }
        summaries = loaded
    }

    private nonisolated static func summaries(inFileAt url: URL) -> [String: String]? {
        guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
        guard
            let data = try? Data(contentsOf: url),
            let file = try? JSONDecoder().decode(SummariesFile.self, from: data)
        else {
            return nil
        }

        return file.episodes.compactMapValues { entry in
            let text = entry.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return text.isEmpty ? nil : text
        }
    }
}

// MARK: - On-Disk Format

extension EpisodeSummaryStore {

    /// The part of `chapters.json` that holds summaries. Decoded apart from
    /// `EpisodeChaptersFile` so a bad summary can never cost anyone their chapters.
    private nonisolated struct SummariesFile: Decodable {

        let episodes: [String: Entry]

        struct Entry: Decodable {

            let text: String?

            private enum CodingKeys: CodingKey {
                case summary
            }

            private struct Summary: Decodable {
                let text: String
            }

            /// A malformed summary reads as no summary instead of failing the whole file.
            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                text = (try? container.decode(Summary.self, forKey: .summary))?.text
            }
        }
    }
}

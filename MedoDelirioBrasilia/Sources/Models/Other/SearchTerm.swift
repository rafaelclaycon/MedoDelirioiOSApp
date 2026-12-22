//
//  SearchTerm.swift
//  MedoDelirioBrasilia
//

import Foundation

/// What someone typed in the search, ready to be counted. The server has the same rules
/// (`SearchTerm`), but what may be personal should never leave the device.
enum SearchTerm {

    private static let lengths = 2...60
    /// Phone numbers and CPFs have more digits than this. Dates and years don't.
    private static let maxDigits = 6

    /// Lowercase, without accents or extra spaces.
    static func normalize(_ text: String) -> String {
        text
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    /// `nil` for what isn't sent: too short, too long to be a search, or possibly personal.
    static func clean(_ text: String) -> String? {
        let term = normalize(text)
        guard
            lengths.contains(term.count),
            !term.contains("@"),
            !term.contains("://"),
            term.filter(\.isNumber).count <= maxDigits
        else { return nil }
        return term
    }
}

/// Sent to the server. Goal: know what people look for, and what they don't find.
///
/// The server forgets who searched after a day, and keeps only the day's total for the term.
struct ServerSearch: Hashable, Codable {

    var installId: String
    var text: String
    /// "virgulas" or "episodios".
    var mode: String
    var foundResults: Bool
    /// When the results showed up.
    var dateTime: String
}

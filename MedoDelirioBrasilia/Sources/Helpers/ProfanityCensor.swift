//
//  ProfanityCensor.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/12/26.
//

import Foundation

/// Hides the swearing in a title and keeps the rest: "Que m****".
///
/// It goes by the words and not by `isOffensive`, since most flagged titles have no swearing
/// in them and a few unflagged ones do.
enum ProfanityCensor {

    /// Each swear word becomes its first letter and asterisks. An emoji has no first letter
    /// to keep, so it becomes asterisks alone.
    static func censored(_ text: String) -> String {
        replacingProfanity(in: text) { word in
            guard word.count > 1 else { return "***" }
            return word.prefix(1) + String(repeating: "*", count: word.count - 1)
        }
    }

    /// For VoiceOver, which would read the asterisks one by one.
    static func spoken(_ text: String) -> String {
        replacingProfanity(in: text) { _ in "palavrão" }
    }

    // MARK: - Word List

    /// Whole words. Ones that are mostly innocent, like "rola" and "saco", stay out.
    private static let words: Set<String> = normalized([
        "porra", "porras",
        "puta", "putas", "puto", "putos", "putão", "putona",
        "cu", "cus", "cuzão", "cuzões", "cuzinho",
        "pau", "paus", "pica", "picas",
        "bosta", "bostas", "bostinha", "bostão",
        "caga", "cagar", "cagada", "cagado", "cagando", "cagão", "cagou", "caguei",
        "carai", "caraio", "cacete", "boquete",
        "viado", "viados", "viadinho", "viadão", "viadagem",
        "fdp", "krl", "pqp", "tnc", "tmnc", "vsf", "vtnc", "vtmnc",
        "shit", "bullshit"
    ])

    /// Anything that starts with these.
    private static let prefixes: Set<String> = normalized([
        "caralh", "merd", "fod", "fude", "fudi", "bucet", "piroc", "piroq", "punhet", "xoxot", "xerec",
        "putari", "puteir", "putinh", "arrombad", "fuck", "pussy"
    ])

    /// Innocent words made of the ones above.
    private static let exceptions: Set<String> = normalized(["pica-pau", "pica-paus"])

    /// Emoji that stand in for a swear word in titles.
    private static let emoji: Set<Character> = ["🍆"]

    // MARK: - Matching

    private static func replacingProfanity(in text: String, with replacement: (String) -> String) -> String {
        var result = ""
        var chunk = ""

        func flush() {
            guard !chunk.isEmpty else { return }
            if exceptions.contains(normalized(chunk)) {
                result += chunk
            } else {
                result += chunk
                    .components(separatedBy: "-")
                    .map { isProfanity($0) ? replacement($0) : $0 }
                    .joined(separator: "-")
            }
            chunk = ""
        }

        for character in text {
            if character.isLetter || character.isNumber || character == "@" || character == "-" {
                chunk.append(character)
            } else {
                flush()
                if emoji.contains(character) {
                    result += replacement(String(character))
                } else {
                    result.append(character)
                }
            }
        }
        flush()
        return result
    }

    private static func isProfanity(_ word: String) -> Bool {
        guard word.contains(where: \.isLetter) else { return false }
        let word = normalized(word)
        return words.contains(word) || prefixes.contains { word.hasPrefix($0) }
    }

    /// Lowercase, without accents, disguises ("b0st@") or stretched letters ("porrrrra").
    private static func normalized(_ word: String) -> String {
        var result = ""
        for character in word.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) {
            let letter = disguises[character] ?? character
            if letter != result.last {
                result.append(letter)
            }
        }
        return result
    }

    private static func normalized(_ words: [String]) -> Set<String> {
        Set(words.map { normalized($0) })
    }

    private static let disguises: [Character: Character] = ["@": "a", "4": "a", "3": "e", "1": "l", "0": "o"]
}

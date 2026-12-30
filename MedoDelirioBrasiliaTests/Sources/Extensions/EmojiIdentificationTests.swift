//
//  EmojiIdentificationTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

struct EmojiIdentificationTests {

    // MARK: - Character

    @Test func character_simpleEmoji_isEmoji() {
        #expect(Character("😀").isEmoji)
    }

    @Test func character_letter_isNotEmoji() {
        #expect(!Character("a").isEmoji)
    }

    @Test func character_lowCodepointSymbolWithEmojiProperty_isNotEmoji() {
        // '©' has the emoji Unicode property but sits below the 0x238C cutoff,
        // so it must not count as an emoji here.
        #expect(!Character("©").isEmoji)
    }

    @Test func character_zwjSequence_isCombinedEmoji() {
        #expect(Character("👨‍👩‍👧").isEmoji)
    }

    // MARK: - String

    @Test func isSingleEmoji_trueForOneEmoji() {
        #expect("😀".isSingleEmoji)
    }

    @Test func isSingleEmoji_trueForOneCombinedEmoji() {
        #expect("👨‍👩‍👧".isSingleEmoji)
    }

    @Test func isSingleEmoji_falseForLetter() {
        #expect(!"a".isSingleEmoji)
    }

    @Test func isSingleEmoji_falseForEmojiPlusText() {
        #expect(!"😀x".isSingleEmoji)
    }

    @Test func containsEmoji_trueWhenEmojiPresent() {
        #expect("hello 😀 world".containsEmoji)
    }

    @Test func containsEmoji_falseForPlainText() {
        #expect(!"hello world".containsEmoji)
    }
}

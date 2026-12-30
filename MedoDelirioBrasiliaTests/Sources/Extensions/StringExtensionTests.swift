//
//  StringExtensionTests.swift
//  MedoDelirioBrasiliaTests
//

import Foundation
import Testing
@testable import MedoDelirio

struct StringExtensionTests {

    // MARK: - strippingHTML

    @Test func strippingHTML_removesTagsDecodesEntitiesAndTrims() {
        let input = "  <p>Olá &amp; bem-vindo!</p>  "
        #expect(input.strippingHTML() == "Olá & bem-vindo!")
    }

    @Test func strippingHTML_convertsBreakVariantsToNewlines() {
        let input = "Line1<br>Line2<br/>Line3<br />Line4"
        #expect(input.strippingHTML() == "Line1\nLine2\nLine3\nLine4")
    }

    @Test func strippingHTML_collapsesThreeOrMoreNewlinesToTwo() {
        let input = "a<br><br><br><br>b"
        #expect(input.strippingHTML() == "a\n\nb")
    }

    // MARK: - strippingTagsAndDecodingEntities

    @Test func strippingTagsAndDecodingEntities_keepsSurroundingWhitespace() {
        let input = "  <b>Hi</b> &gt; there "
        #expect(input.strippingTagsAndDecodingEntities() == "  Hi > there ")
    }

    // MARK: - withoutDiacritics

    @Test func withoutDiacritics_removesAccents() {
        #expect("ação José".withoutDiacritics() == "acao Jose")
    }

    // MARK: - normalizedForSearch

    @Test func normalizedForSearch_lowercasesFoldsStripsPunctuationAndCollapsesSpaces() {
        #expect("Ôlá,  Mündo! 42".normalizedForSearch() == "ola mundo 42")
    }

    @Test func normalizedForSearch_trimsAndCollapsesSurroundingWhitespace() {
        #expect("  foo   bar  ".normalizedForSearch() == "foo bar")
    }

    // MARK: - formattedDate

    @Test func formattedDate_whenInputIsNotADate_returnsInvalidMessage() {
        #expect("not a date".formattedDate == "Formato de data inválido")
    }
}

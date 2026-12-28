//
//  ProfanityCensorTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 28/12/26.
//

import SwiftUI
import Testing
@testable import MedoDelirio

struct ProfanityCensorTests {

    @Test(arguments: [
        ("Bom dia é o caralho, parceiro", "Bom dia é o c******, parceiro"),
        ("O cu dilatado", "O c* dilatado"),
        ("Tomar no CU, rapaz", "Tomar no C*, rapaz"),
        ("Foda-se", "F***-se"),
        ("Mas que FDP", "Mas que F**"),
        ("Milei, lambe-bota puxa-saco do caralho", "Milei, lambe-bota puxa-saco do c******")
    ])
    func censored_whenTitleHasSwearing_shouldKeepFirstLetterAndTheRestOfTheTitle(title: String, expected: String) {
        #expect(ProfanityCensor.censored(title) == expected)
    }

    @Test(arguments: [
        ("Pra carrralho", "Pra c********"),
        ("Porrrrra", "P*******"),
        ("SEU INGRATO DO C@R@LH0", "SEU INGRATO DO C******"),
        ("um b0st@", "um b****"),
        ("fod@-se!", "f***-se!")
    ])
    func censored_whenSwearingIsStretchedOrDisguised_shouldStillCatchIt(title: String, expected: String) {
        #expect(ProfanityCensor.censored(title) == expected)
    }

    @Test(arguments: [
        "Boston Medical Group",
        "Ih, a porrada tá lambrando ainda",
        "Pica-Pau",
        "Vai rolar a festa",
        "Generais fazendo *****",
        "Dias 1.274 e 1.275 | 27 e 28/06/22",
        "- Oi -- tudo bem? 🦎",
        ""
    ])
    func censored_whenTitleHasNoSwearing_shouldNotChangeIt(title: String) {
        #expect(ProfanityCensor.censored(title) == title)
    }

    @Test(arguments: [
        ("Ai que dor no meu 🍆", "Ai que dor no meu ***"),
        ("Vocês não sabem como eu ficava feliz... 🍆😳", "Vocês não sabem como eu ficava feliz... ***😳")
    ])
    func censored_whenTitleHasEggplant_shouldHideItAndKeepOtherEmoji(title: String, expected: String) {
        #expect(ProfanityCensor.censored(title) == expected)
    }

    @Test
    func spoken_shouldSayThereIsASwearWordInsteadOfAsterisks() {
        #expect(ProfanityCensor.spoken("Que merda hein") == "Que palavrão hein")
    }

    @Test
    func highlightDetail_whenCensored_shouldStillColorTheName() throws {
        let highlight = MonthlyHighlight(
            kind: .soundOfTheWeek,
            week: DateInterval(start: .now, duration: 1),
            headline: "",
            detail: "Você tocou Que merda hein, de Fulano, 5 vezes.",
            emphasized: ["Que merda hein", "Fulano"],
            artwork: .sound(authorPhoto: nil),
            dateLabel: ""
        )

        let text = highlight.detailText(nameColor: .red, censored: true)

        #expect(String(text.characters) == "Você tocou Que m**** hein, de Fulano, 5 vezes.")
        let name = try #require(text.range(of: "Que m**** hein"))
        #expect(text[name].foregroundColor == .red)
    }
}

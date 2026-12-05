//
//  FollowTheMoneyContent.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 05/12/26.
//

import Foundation

/// The parts of the campaign screen still being written. A section whose content is missing
/// isn't shown, so the screen works with whatever is ready.
struct FollowTheMoneyContent {

    struct Opening {
        let text: String
        let signature: String
    }

    struct Testimonial {
        let quote: String
        let name: String
        /// "mulher trans, 29 anos, Recife".
        let description: String
    }

    struct Pick: Identifiable {
        var id: String { title }
        let title: String
        /// "Série, Netflix".
        let detail: String
        let why: String
    }

    /// Ora Thiago's text, in the podcast's voice.
    let opening: Opening?
    /// The center of the campaign: a Brazilian trans person.
    let testimonial: Testimonial?
    /// What to watch over Christmas instead, preferably by trans or allied authors.
    let christmasPicks: [Pick]

    /// What ships. Fill in as the texts arrive.
    static let current = FollowTheMoneyContent(
        opening: nil,
        testimonial: nil,
        christmasPicks: []
    )

    /// Stand-in texts for previews only, to see the whole screen.
    static let sample = FollowTheMoneyContent(
        opening: Opening(
            text: "Texto de abertura do Ora Thiago, no tom do podcast.",
            signature: "Ora Thiago"
        ),
        testimonial: Testimonial(
            quote: "Depoimento de uma pessoa trans brasileira.",
            name: "Nome",
            description: "descrição, idade, cidade"
        ),
        christmasPicks: [
            Pick(title: "Título", detail: "Série, plataforma", why: "Por que vale a pena."),
            Pick(title: "Outro título", detail: "Filme, plataforma", why: "Por que vale a pena.")
        ]
    )
}

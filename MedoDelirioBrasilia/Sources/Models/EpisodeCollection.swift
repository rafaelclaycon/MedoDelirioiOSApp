//
//  EpisodeCollection.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 18/12/26.
//

import Foundation

/// A themed set of episodes, like Reactions are for sounds. Drafted with AI from the feed's
/// titles and summaries, then edited and approved by hand.
struct EpisodeCollection: Hashable, Codable, Identifiable {

    let id: String
    let kind: Kind
    let title: String
    let description: String
    /// In the order the collection plays out, which isn't always publication order.
    let episodeIds: [String]
    /// Recolors the photo, so photos from anywhere look like one set. Without a photo, the
    /// card is this color alone.
    let tint: Tint
    var imageURL: URL? = nil
    /// Photo credit, shown like a Reaction's.
    var attributionText: String? = nil
    var attributionURL: URL? = nil

    enum Kind: String, Codable {
        /// Where a new listener could start.
        case gateway
        /// A story told across several episodes, in order.
        case arc
        /// A recurring kind of episode, not a story.
        case format

        var displayName: String {
            switch self {
            case .gateway: "Porta de entrada"
            case .arc: "Arco"
            case .format: "Formato"
            }
        }
    }

    /// The pair of colors a collection's photo is recolored to: its shadows take the dark
    /// one and its highlights the light one. Text on the card uses the light one.
    enum Tint: String, Codable, CaseIterable {
        case red, coral, amber, brasil, green, teal, blue, indigo, purple, pink, slate
    }
}

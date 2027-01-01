//
//  ReactionSoundIds.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 31/12/26.
//

import Foundation

/// A reaction and the ids of its sounds, as the server sends them all in one go.
struct ReactionSoundIds: Hashable, Codable {

    let reactionId: String
    let title: String
    let soundIds: [String]
}

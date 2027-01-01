//
//  FirstFolderOffer.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 31/12/26.
//

import Foundation

/// What to offer in Favoritas to someone who has plenty of favorites and no folders yet.
struct FirstFolderOffer: Equatable {

    enum Kind: Equatable {
        /// Some of the favorites have something in common. The ids are those favorites.
        case themed(FolderTheme, contentIds: [String])
        /// Nothing in common that we know of, so ready-made folders to fill by hand.
        case simple
    }

    let kind: Kind
    let favoriteCount: Int

    /// Fewer than this are easy to look through without folders.
    static let minimumFavorites = 15
    /// Fewer than this don't make much of a folder.
    static let minimumMatches = 4

    /// Goes with the theme that has the most favorites. Between equals, the first, which is
    /// the order the reactions are shown in.
    init(favoriteIds: [String], reactions: [ReactionSoundIds]) {
        var best: (theme: FolderTheme, contentIds: [String])?

        for reaction in reactions {
            let soundIds = Set(reaction.soundIds.map { $0.uppercased() })
            let matches = favoriteIds.filter { soundIds.contains($0.uppercased()) }
            guard
                matches.count >= Self.minimumMatches,
                matches.count > best?.contentIds.count ?? 0,
                let theme = FolderTheme(reactionTitle: reaction.title)
            else { continue }
            best = (theme, matches)
        }

        self.kind = best.map { .themed($0.theme, contentIds: $0.contentIds) } ?? .simple
        self.favoriteCount = favoriteIds.count
    }
}

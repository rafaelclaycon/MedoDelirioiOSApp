//
//  EpisodeFilterOption.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 18/02/26.
//

import Foundation

enum EpisodeFilterOption: CaseIterable, FilterOption {

    case all, favorites, bookmarked, collections

    var id: String { displayName }

    var displayName: String {
        switch self {
        case .all: "Todos"
        case .favorites: "Favoritos"
        case .bookmarked: "Com Marcadores"
        case .collections: "Coleções"
        }
    }

    var symbol: String {
        switch self {
        case .all:
            "rectangle.stack.fill"
        case .favorites:
            "star.fill"
        case .bookmarked:
            "bookmark.fill"
        case .collections:
            "books.vertical.fill"
        }
    }
}

//
//  FolderSuggestion.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 29/12/26.
//

import Foundation

/// A ready-made folder idea shown while the user has no folders yet.
struct FolderSuggestion: Identifiable, Hashable {

    let symbol: String
    let name: String
    let backgroundColor: String

    var id: String { name }

    /// A new folder with its own id, filled in and ready for the creation sheet. Nothing is saved here.
    func makeFolder() -> UserFolder {
        UserFolder.newFolder(symbol: symbol, name: name, backgroundColor: backgroundColor)
    }
}

extension FolderSuggestion {

    /// The ones in the offer of a first folder, which only has room for a few.
    static let firstFolderOffer: [FolderSuggestion] = ["Grupo da Família", "Uso Diário", "Para Xingar"]
        .compactMap { name in all.first { $0.name == name } }

    static let all: [FolderSuggestion] = [
        FolderSuggestion(symbol: "🤡", name: "Uso Diário", backgroundColor: "pastelPurple"),
        FolderSuggestion(symbol: "😡", name: "Para Xingar", backgroundColor: "pastelOrange"),
        FolderSuggestion(symbol: "👵", name: "Grupo da Família", backgroundColor: "pastelBrightGreen"),
        FolderSuggestion(symbol: "🌞", name: "Bom Dia", backgroundColor: "pastelYellow"),
        FolderSuggestion(symbol: "✋", name: "Fim de Papo", backgroundColor: "pastelBabyBlue")
    ]
}

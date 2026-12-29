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

    static let all: [FolderSuggestion] = [
        FolderSuggestion(symbol: "🤡", name: "Uso Diário", backgroundColor: "pastelPurple"),
        FolderSuggestion(symbol: "😡", name: "Para Xingar", backgroundColor: "pastelOrange"),
        FolderSuggestion(symbol: "👵", name: "Grupo da Família", backgroundColor: "pastelBrightGreen"),
        FolderSuggestion(symbol: "🌞", name: "Bom Dia", backgroundColor: "pastelYellow"),
        FolderSuggestion(symbol: "✋", name: "Fim de Papo", backgroundColor: "pastelBabyBlue")
    ]
}

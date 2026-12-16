//
//  ContentUpdateEnums.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 03/05/23.
//

import Foundation

enum MediaType: Int, Codable, CustomStringConvertible {

    case sound, author, song, musicGenre

    var description: String {
        switch self {
        case .sound:
            "Som"
        case .author:
            "Autor"
        case .song:
            "Música"
        case .musicGenre:
            "Gênero Musical"
        }
    }
}

enum EventType: Int, Codable {
    case created, metadataUpdated, fileUpdated, deleted
}

enum ContentUpdateResult {
    case nothingToUpdate, updated
}

enum ContentUpdateError: Error {

    case errorInsertingUpdateEvent(updateEventId: String)
    case updateError
    /// A snapshot without a single sound can't be right, and applying it would delete every
    /// sound on the device.
    case emptySnapshot
}

enum ContentUpdateStatus: CustomStringConvertible {

    case updating, done, updateError

    var description: String {
        switch self {
        case .updating:
            return "Atualizando..."
        case .done:
            return "Você tem as últimas novidades."
        case .updateError:
            return "Não foi possível obter as últimas novidades."
        /*case .pendingFirstUpdate:
            return "Primeira atualização ainda não autorizada."*/
        }
    }
}

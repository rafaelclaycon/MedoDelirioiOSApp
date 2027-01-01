//
//  ContentAuthor.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 01/01/27.
//

import Foundation

/// One of the authors of a piece of content, with just enough to show and open them.
struct ContentAuthor: Hashable, Identifiable {

    let id: String
    let name: String
}

extension Collection where Element == String {

    /// "A", "A e B", "A, B e C": Portuguese list formatting, no Oxford comma.
    var joinedAsPortugueseList: String {
        guard count > 1, let last = suffix(1).first else { return first ?? "" }
        return dropLast().joined(separator: ", ") + " e " + last
    }
}

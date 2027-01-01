//
//  FolderTheme.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 31/12/26.
//

import Foundation

/// Something a few favorites have in common, and the folder it makes. Comes from a reaction.
struct FolderTheme: Hashable {

    let suggestion: FolderSuggestion
    /// Ends "6 favoritas ..." on the card.
    let headlineEnding: String
}

extension FolderTheme {

    /// Nil for a reaction that isn't offered as a folder.
    init?(reactionTitle: String) {
        let key = Self.key(for: reactionTitle)
        guard !key.isEmpty, !Self.neverOffered.contains(key) else { return nil }
        self = Self.known[key] ?? Self.fallback(title: reactionTitle.trimmingCharacters(in: .whitespaces))
    }

    /// The app guessing this about someone, on a screen others may see, wouldn't be welcome.
    private static let neverOffered: Set<String> = [key(for: "lgbt+")]

    /// Reactions come from the server, so the ones here are only those that got a look and a
    /// sentence of their own. New ones work too, with the fallback.
    private static let known: [String: FolderTheme] = {
        let themes: [(reaction: String, symbol: String, name: String, color: String, ending: String)] = [
            ("é tetra!!!", "🏆", "É Tetra!", "pastelYellow", "pra comemorar"),
            ("entusiasmo", "🤩", "Entusiasmo", "pastelYellow", "cheias de entusiasmo"),
            ("provocação", "😈", "Provocação", "pastelPurple", "com cara de provocação"),
            ("discordando", "🙅", "Discordando", "pastelRed", "pra discordar"),
            ("concordando", "👍", "Concordando", "pastelBrightGreen", "pra concordar"),
            ("deboche", "😏", "Deboche", "pastelPink", "com cara de deboche"),
            ("clássicos", "📼", "Clássicos", "pastelBeige", "que são clássicos"),
            ("boteco", "🍻", "Boteco", "pastelOrange", "com cara de boteco"),
            ("choque", "😱", "Choque", "pastelRoyalBlue", "pra quando faltam palavras"),
            ("frustração & desânimo", "😮‍💨", "Frustração", "pastelGray", "pra dias difíceis"),
            ("saudações", "👋", "Saudações", "pastelBabyBlue", "pra chegar chegando"),
            ("inglês duvidoso", "💂", "Inglês Duvidoso", "pastelRoyalBlue", "em inglês duvidoso"),
            ("ácidos", "🍋", "Ácidos", "pastelYellow", "bem ácidas"),
            ("sarcásticos", "🙃", "Sarcásticos", "pastelPurple", "cheias de sarcasmo"),
            ("surpresa", "😮", "Surpresa", "pastelOrange", "com cara de surpresa"),
            ("vai dar namoro", "💘", "Vai Dar Namoro", "pastelPink", "do Vai Dar Namoro"),
            ("jingles", "🎶", "Jingles", "pastelMutedGreen", "com cara de jingle"),
            ("com palavrões", "🤬", "Com Palavrões", "pastelRed", "com palavrões")
        ]
        return Dictionary(uniqueKeysWithValues: themes.map { theme in
            (
                key(for: theme.reaction),
                FolderTheme(
                    suggestion: FolderSuggestion(symbol: theme.symbol, name: theme.name, backgroundColor: theme.color),
                    headlineEnding: theme.ending
                )
            )
        })
    }()

    private static func fallback(title: String) -> FolderTheme {
        let name = title.prefix(1).uppercased() + title.dropFirst()
        return FolderTheme(
            suggestion: FolderSuggestion(
                symbol: "💬",
                name: String(name.prefix(Shared.Folders.maxNameLength)),
                backgroundColor: Shared.Folders.defaultFolderColor
            ),
            headlineEnding: "que combinam com “\(title)”"
        )
    }

    private static func key(for title: String) -> String {
        title
            .trimmingCharacters(in: .whitespaces)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
    }
}

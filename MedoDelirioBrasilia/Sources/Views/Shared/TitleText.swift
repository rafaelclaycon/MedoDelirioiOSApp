//
//  TitleText.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/12/26.
//

import SwiftUI

/// A title with its swearing censored while "Exibir conteúdo sensível" is off. It follows
/// the setting, so screens already open change with it.
struct TitleText: View {

    let title: String

    @AppStorage(UserSettings.showExplicitContentKey) private var showExplicitContent = false

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(verbatim: showExplicitContent ? title : ProfanityCensor.censored(title))
            .accessibilityLabel(Text(verbatim: showExplicitContent ? title : ProfanityCensor.spoken(title)))
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: .spacing(.medium)) {
        TitleText("Que merda, caramba, poxa vida")
        TitleText("Boston Medical Group")
    }
}

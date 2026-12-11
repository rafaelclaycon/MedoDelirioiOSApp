//
//  EpisodeDescriptionView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 11/12/26.
//

import SwiftUI

/// What an episode is about: its AI-generated summary with the podcast's description
/// tucked away below it, or just the description when there is no summary.
struct EpisodeDescriptionView: View {

    let episode: PodcastEpisode

    @Environment(EpisodeSummaryStore.self) private var summaryStore
    @State private var showsOriginal = false

    var body: some View {
        if let summary = summaryStore.summary(for: episode.id) {
            VStack(alignment: .leading, spacing: .spacing(.small)) {
                Text(summary)
                    .font(.subheadline)

                Text("Resumo gerado por IA. Pode conter erros.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if let original = episode.descriptionAttributedString {
                    DisclosureGroup(isExpanded: $showsOriginal) {
                        Text(original)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, .spacing(.xSmall))
                    } label: {
                        Text("Descrição original")
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if let original = episode.descriptionAttributedString {
            Text(original)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Preview

#Preview("Com resumo") {
    EpisodeDescriptionView(episode: .mockRecent)
        .environment(EpisodeSummaryStore(summaries: [
            PodcastEpisode.mockRecent.id: "O governo tenta retomar a narrativa nas redes depois de uma semana de crise. Também: a reação do Congresso e o que dizem as pesquisas."
        ]))
        .padding()
}

#Preview("Sem resumo") {
    EpisodeDescriptionView(episode: .mockRecent)
        .environment(EpisodeSummaryStore())
        .padding()
}

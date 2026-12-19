//
//  EpisodeCollectionArtwork.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 18/12/26.
//

import SwiftUI
import Kingfisher

/// A collection's background: its photo recolored in the collection's two tones, or just
/// the dark tone with a glow of the light one while there's no photo. Either way the bottom
/// stays dark enough for the light text on top.
struct EpisodeCollectionArtwork: View {

    let tint: EpisodeCollection.Tint
    let imageURL: URL?

    var body: some View {
        ZStack {
            tint.dark

            if let imageURL {
                // The duotone: the light tone shows through wherever the photo is bright, over
                // the dark tone. Black stays dark, white turns light, and the rest mixes.
                // Highlights stop short of the full light tone, which is kept for the text.
                tint.light
                    .opacity(0.8)
                    .mask {
                        KFImage(imageURL)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                            // A little extra contrast, so dull press photos still read as two
                            // strong tones.
                            .contrast(1.25)
                            .luminanceToAlpha()
                    }
            } else {
                RadialGradient(
                    colors: [tint.light.opacity(0.45), .clear],
                    center: .topTrailing,
                    startRadius: 0,
                    endRadius: 420
                )
            }

            // The text sits on the bottom half, so the photo fades into the dark tone there.
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.15),
                    .init(color: tint.dark.opacity(0.85), location: 0.55),
                    .init(color: tint.dark.opacity(0.95), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }
}

extension EpisodeCollection.Tint {

    /// What the photo's shadows become, and the card's base.
    var dark: Color {
        switch self {
        case .red: Color(red: 0.36, green: 0.06, blue: 0.08)
        case .coral: Color(red: 0.36, green: 0.12, blue: 0.05)
        case .amber: Color(red: 0.30, green: 0.17, blue: 0.01)
        case .brasil: Color(red: 0.00, green: 0.25, blue: 0.12)
        case .green: Color(red: 0.10, green: 0.22, blue: 0.03)
        case .teal: Color(red: 0.02, green: 0.22, blue: 0.19)
        case .blue: Color(red: 0.02, green: 0.17, blue: 0.34)
        case .indigo: Color(red: 0.11, green: 0.10, blue: 0.38)
        case .purple: Color(red: 0.24, green: 0.06, blue: 0.32)
        case .pink: Color(red: 0.32, green: 0.07, blue: 0.17)
        case .slate: Color(red: 0.12, green: 0.16, blue: 0.21)
        }
    }

    /// What the photo's highlights become, and the color of the card's text.
    var light: Color {
        switch self {
        case .red: Color(red: 1.00, green: 0.79, blue: 0.76)
        case .coral: Color(red: 1.00, green: 0.83, blue: 0.72)
        case .amber: Color(red: 1.00, green: 0.88, blue: 0.54)
        case .brasil: Color(red: 1.00, green: 0.87, blue: 0.31)
        case .green: Color(red: 0.80, green: 0.92, blue: 0.62)
        case .teal: Color(red: 0.66, green: 0.94, blue: 0.84)
        case .blue: Color(red: 0.72, green: 0.86, blue: 1.00)
        case .indigo: Color(red: 0.79, green: 0.78, blue: 1.00)
        case .purple: Color(red: 0.92, green: 0.76, blue: 1.00)
        case .pink: Color(red: 1.00, green: 0.77, blue: 0.85)
        case .slate: Color(red: 0.83, green: 0.88, blue: 0.93)
        }
    }
}

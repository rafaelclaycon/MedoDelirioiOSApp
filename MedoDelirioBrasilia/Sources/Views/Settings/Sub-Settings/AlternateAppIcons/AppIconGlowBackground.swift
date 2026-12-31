//
//  AppIconGlowBackground.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 31/12/26.
//

import SwiftUI

/// The chosen icon's colors drifting slowly at the top of the screen and fading into the
/// usual grouped background, so the text stays easy to read. Still with Reduce Motion.
struct AppIconGlowBackground: View {

    /// Nine colors, for a 3 by 3 mesh.
    let colors: [Color]

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground)

            // A new mesh for each icon, fading over the last one. Animating the colors of a
            // single mesh would be cut short by the drift, which redraws it on every frame.
            ZStack {
                DriftingMesh(colors: colors)
                    .id(colors)
                    .transition(.opacity)
            }
            .frame(height: 440)
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black.opacity(0.85), location: 0.4),
                        .init(color: .black.opacity(0.35), location: 0.68),
                        .init(color: .black.opacity(0.08), location: 0.88),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .opacity(colorScheme == .dark ? 0.55 : 0.7)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Mesh

private struct DriftingMesh: View {

    let colors: [Color]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            // Clock time, so two meshes fading into each other move as one.
            mesh(at: reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate)
        }
    }

    /// The corners stay put and the other points wander, each at its own pace. A full sway
    /// takes about 10 to 14 seconds.
    private func mesh(at time: TimeInterval) -> some View {
        let drift = { (speed: Double, phase: Double, amount: Double) in
            Float(sin(time * speed + phase) * amount)
        }

        return MeshGradient(
            width: 3,
            height: 3,
            points: [
                [0, 0], [0.5 + drift(0.55, 0, 0.2), 0], [1, 0],
                [0, 0.5 + drift(0.5, 1, 0.18)],
                [0.5 + drift(0.6, 2, 0.24), 0.45 + drift(0.52, 3, 0.18)],
                [1, 0.5 + drift(0.45, 4, 0.18)],
                [0, 1], [0.5 + drift(0.58, 5, 0.2), 1], [1, 1]
            ],
            colors: colors
        )
    }
}

// MARK: - Colors

extension Icon {

    /// Picked from the icon's own art.
    var glowColors: [Color] {
        let green = Color(red: 0.00, green: 0.87, blue: 0.25)
        let yellow = Color(red: 1.00, green: 0.93, blue: 0.00)
        let cream = Color(red: 0.93, green: 0.89, blue: 0.83)
        let red = Color(red: 0.93, green: 0.11, blue: 0.24)
        let orange = Color(red: 1.00, green: 0.55, blue: 0.05)
        let teal = Color(red: 0.10, green: 0.74, blue: 0.62)
        let blue = Color(red: 0.08, green: 0.45, blue: 0.73)
        let purple = Color(red: 0.38, green: 0.17, blue: 0.55)

        return switch self {
        case .primary:
            [green, green, yellow, green, yellow, green, yellow, green, green]
        case .odioNojo:
            [red, cream, red, cream, red, cream, red, cream, red]
        case .bomDiaBoaTarde:
            [orange, orange, yellow, teal, teal, green, blue, blue, teal]
        case .medoDelicia:
            [yellow, orange, yellow, yellow, yellow, orange, orange, yellow, yellow]
        case .lgbt:
            [purple, blue, green, blue, green, yellow, yellow, orange, red]
        case .birthday:
            [yellow, orange, green, orange, yellow, green, green, yellow, orange]
        }
    }
}

// MARK: - Preview

#Preview {
    AppIconGlowBackground(colors: Icon.lgbt.glowColors)
}

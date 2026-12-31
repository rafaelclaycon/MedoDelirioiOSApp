//
//  AppIconHeroView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 31/12/26.
//

import SwiftUI

/// The icon in use, large, with its name and a line about it. Hops when the icon changes.
struct AppIconHeroView: View {

    let icon: Icon

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let iconSize: CGFloat = 156

    var body: some View {
        VStack(spacing: .spacing(.xLarge)) {
            ZStack {
                IconImage(icon: icon, size: iconSize)
                    .id(icon)
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
            }
            .shadow(color: .black.opacity(0.25), radius: 20, y: 12)
            .keyframeAnimator(initialValue: Hop(), trigger: icon) { [reduceMotion] content, hop in
                content
                    .scaleEffect(reduceMotion ? 1 : hop.scale)
                    .rotationEffect(.degrees(reduceMotion ? 0 : hop.angle))
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    CubicKeyframe(0.86, duration: 0.14)
                    SpringKeyframe(1, duration: 0.6, spring: .bouncy(extraBounce: 0.15))
                }
                KeyframeTrack(\.angle) {
                    CubicKeyframe(-5, duration: 0.14)
                    SpringKeyframe(0, duration: 0.6, spring: .bouncy(extraBounce: 0.15))
                }
            }

            // Every icon's text is laid out, so the grid below stays put when one with a
            // longer name or line is chosen.
            ZStack(alignment: .top) {
                ForEach(Icon.selectable) { option in
                    AppIconHeroText(name: option.marketingName, tagline: option.tagline)
                        .opacity(option == icon ? 1 : 0)
                        .accessibilityHidden(option != icon)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Subviews

private struct AppIconHeroText: View {

    let name: String
    let tagline: String

    var body: some View {
        VStack(spacing: .spacing(.xxSmall)) {
            Text(name)
                .font(.title2)
                .bold()

            Text(tagline)
                .font(.subheadline)
                .foregroundStyle(.primary.opacity(0.75))
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

private struct Hop {

    var scale: CGFloat = 1
    var angle: Double = 0
}

// MARK: - Preview

#Preview {
    AppIconHeroView(icon: .primary)
        .padding()
}

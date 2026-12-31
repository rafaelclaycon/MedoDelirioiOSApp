//
//  AppIconView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 24/08/22.
//

import SwiftUI

/// One of the choices in the icon grid: the icon with its name below, ringed when in use.
struct AppIconView: View {

    let icon: Icon
    let isSelected: Bool

    private let iconSize: CGFloat = 80
    private let ringGap: CGFloat = 5

    var body: some View {
        VStack(spacing: .spacing(.small)) {
            IconImage(icon: icon, size: iconSize)
                .padding(ringGap)
                .overlay {
                    RoundedRectangle(
                        cornerRadius: IconImage.cornerRadius(for: iconSize) + ringGap,
                        style: .continuous
                    )
                    .strokeBorder(Color.green, lineWidth: 3)
                    .scaleEffect(isSelected ? 1 : 0.9)
                    .opacity(isSelected ? 1 : 0)
                }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .green)
                        .background(Color(.systemGroupedBackground), in: Circle().inset(by: -2))
                        .offset(x: 6, y: 6)
                        .scaleEffect(isSelected ? 1 : 0.4)
                        .opacity(isSelected ? 1 : 0)
                        .accessibilityHidden(true)
                }

            Text(icon.shortName)
                .font(.footnote)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(icon.marketingName)
    }
}

// MARK: - Previews

#Preview {
    HStack(alignment: .top) {
        AppIconView(icon: .primary, isSelected: true)
        AppIconView(icon: .medoDelicia, isSelected: false)
    }
    .padding()
}

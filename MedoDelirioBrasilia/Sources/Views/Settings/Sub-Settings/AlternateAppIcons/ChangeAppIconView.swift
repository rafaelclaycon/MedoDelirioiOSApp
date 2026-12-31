//
//  ChangeAppIconView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 24/08/22.
//

import SwiftUI

struct ChangeAppIconView: View {

    private let model = AppIcon()

    @State private var selectedIcon: Icon

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init() {
        _selectedIcon = State(initialValue: model.appIcon)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: .spacing(.xxLarge)) {
                AppIconHeroView(icon: selectedIcon)

                AppIconGrid(selectedIcon: selectedIcon, onSelect: select)
            }
            .padding(.horizontal, .spacing(.large))
            .padding(.vertical, .spacing(.xLarge))
            // Three columns at most, so five icons never leave one alone on its row.
            .frame(maxWidth: 440)
            .frame(maxWidth: .infinity)
        }
        .background {
            AppIconGlowBackground(colors: selectedIcon.glowColors)
        }
        .navigationTitle("Ícone do app")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: selectedIcon)
        .task {
            await AnalyticsService().send(
                originatingScreen: "ChangeAppIconView",
                action: "didViewAlternateIconsView"
            )
        }
    }

    private func select(_ icon: Icon) {
        model.setAlternateAppIcon(icon: icon)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.5)) {
            selectedIcon = icon
        }
    }
}

// MARK: - Grid

private struct AppIconGrid: View {

    let selectedIcon: Icon
    let onSelect: (Icon) -> Void

    /// Grows with the text, so large type gets fewer, wider columns.
    @ScaledMetric(relativeTo: .footnote) private var minimumColumnWidth: CGFloat = 96

    var body: some View {
        LazyVGrid(
            columns: [
                GridItem(
                    .adaptive(minimum: minimumColumnWidth),
                    spacing: .spacing(.medium),
                    alignment: .top
                )
            ],
            spacing: .spacing(.xLarge)
        ) {
            ForEach(Icon.selectable) { icon in
                Button {
                    onSelect(icon)
                } label: {
                    AppIconView(icon: icon, isSelected: icon == selectedIcon)
                }
                .buttonStyle(AppIconButtonStyle())
                .accessibilityAddTraits(icon == selectedIcon ? .isSelected : [])
            }
        }
    }
}

/// Shrinks the icon under the finger, like on the Home Screen.
private struct AppIconButtonStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        ChangeAppIconView()
    }
}

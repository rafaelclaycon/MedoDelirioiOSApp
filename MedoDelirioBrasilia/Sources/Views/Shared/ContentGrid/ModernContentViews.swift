//
//  ModernContentViews.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 03/06/26.
//

import Combine
import SwiftUI

private let shapeCornerRadius: CGFloat = 18

// MARK: - Reusable Views

struct ModernContent {

    private struct MainText: View {

        let title: String
        let subtitle: String
        var duration: Double?
        let color: Color
        let isSong: Bool
        let isPlaying: Bool
        var hasSeveralAuthors: Bool = false

        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize

        /// A second line keeps the other authors from being cut off. With larger text, two lines
        /// of title and two of names don't fit in a button.
        private var subtitleLineLimit: Int {
            hasSeveralAuthors && dynamicTypeSize <= .xLarge ? 2 : 1
        }

        private var lowerPartColor: Color {
            colorScheme == .dark ? color : color.mix(with: .black, by: isPlaying ? 0.7 : 0.5)
        }

        var body: some View {
            HStack {
                VStack(alignment: .leading, spacing: .spacing(.small)) {
                    TitleText(title)
                        .fontDesign(.rounded)
                        .font(.body)
                        .lineLimit(2)
                        .foregroundStyle(.primary)

                    HStack(spacing: 10) {
                        if isSong {
                            Image(systemName: "music.quarternote.3")
                                .foregroundStyle(lowerPartColor)
                                .symbolEffect(.bounce.up.byLayer, options: .repeat(.continuous), isActive: isPlaying)
                        }

                        Group {
                            Text(subtitle.uppercased())
                                .lineLimit(subtitleLineLimit)

                            if let duration {
                                Text(isPlaying ? duration.minuteSecondFormatted : duration.minuteSecondFormattedPretty)
                                    .lineLimit(1)
                                    .layoutPriority(1)
                            }
                        }
                        .fontDesign(.monospaced)
                        .foregroundStyle(lowerPartColor)
                        .font(.caption)
                        .bold()
                    }
                }

                Spacer()
            }
            .padding(.leading, .spacing(.medium))
        }
    }

    private struct SimplestBackground: View {

        let color: Color
        let cornerRadius: CGFloat
        let isFavorite: Bool
        var isSelected: Bool = false
        var isPlaying: Bool = false

        @Environment(\.colorScheme) private var colorScheme

        private var fill: AnyShapeStyle {
            guard colorScheme != .dark else {
                return AnyShapeStyle(color.opacity(0.33))
            }
            return isPlaying
                // The shadow along the top edge makes the button look pressed.
                ? AnyShapeStyle(bottomLight(from: 0.42, to: 0.12).shadow(.inner(color: .black.opacity(0.35), radius: 5, y: 3)))
                : AnyShapeStyle(bottomLight(from: 0.78, to: 0.48))
        }

        /// Light mode's look: light coming from the bottom center, given as how much white goes into
        /// the color there and at the top. It fades over the button's full height but only half of it
        /// fits sideways, so the bottom corners end up halfway between the two.
        private func bottomLight(from bottomWhite: Double, to topWhite: Double) -> EllipticalGradient {
            EllipticalGradient(
                colors: [color.mix(with: .white, by: bottomWhite), color.mix(with: .white, by: topWhite)],
                center: .bottom,
                startRadiusFraction: 0,
                endRadiusFraction: 1
            )
        }

        var body: some View {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(fill)
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .stroke(
                            isSelected ? .blue : isFavorite ? Color.red.opacity(0.7) : color,
                            lineWidth: isSelected ? 3 : isFavorite ? 2 : 1
                        )
                        .animation(.snappy(duration: 0.2), value: isSelected)
                }
        }
    }

    private struct FavoriteOverlay: View {
        var body: some View {
            Image(systemName: "heart.fill")
                .resizable()
                .scaledToFit()
                .frame(height: 20)
                .foregroundColor(.red)
                .padding(.trailing, .spacing(.xSmall))
                .padding(.bottom, .spacing(.xSmall))
        }
    }
}

// MARK: - Specific Views

extension ModernContent {

    /// The main incarnation of sounds and songs in the app.
    struct Button: View {

        let content: any MedoContentProtocol

        var showNewTag: Bool = true
        let favorites: Set<String>
        let highlighted: Set<String>
        let nowPlaying: Set<String>
        let selectedItems: Set<String>
        @Binding var currentContentListMode: ContentGridMode // This needs to be a Binding to keep Selection working.

        @State private var timeRemaining: Double = 0

        @Environment(\.colorScheme) private var colorScheme

        enum Mode {
            case regular, playing, upForSelection, selected
        }

        // MARK: - Computed Properties

        private var currentMode: Mode {
            if currentContentListMode == .selection {
                return selectedItems.contains(content.id) ? .selected : .upForSelection
            } else {
                return nowPlaying.contains(content.id) ? .playing : .regular
            }
        }

        private var isSelecting: Bool {
            currentMode == .upForSelection || currentMode == .selected
        }

        private var isFavorite: Bool {
            favorites.contains(content.id)
        }

        /// In light mode, buttons already look pressed from their fill while playing.
        private var needsPressedOverlay: Bool {
            currentMode == .playing && colorScheme == .dark
        }

        private var subtitle: String {
            if currentMode == .playing {
                return timeRemaining.minuteSecondFormatted
            } else {
                return content.subtitle
            }
        }

        private var isNew: Bool {
            guard showNewTag else { return false }
            return Date.isDateWithinLast7Days(content.dateAdded)
        }

        // MARK: - Static Properties

        private let itemHeight: CGFloat = 100
        private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
        private let unselectedForegroundColor: Color = .gray
        private let favoriteGradient = LinearGradient(gradient: Gradient(colors: [.red]), startPoint: .topLeading, endPoint: .bottomTrailing)

        // MARK: - View Body

        var body: some View {
            ZStack {
                SimplestBackground(
                    color: content.primaryColor,
                    cornerRadius: shapeCornerRadius,
                    isFavorite: isFavorite,
                    isSelected: currentMode == .selected,
                    isPlaying: currentMode == .playing
                )
                .frame(height: itemHeight)

                MainText(
                    title: content.title,
                    subtitle: subtitle,
                    color: content.primaryColor,
                    isSong: content.type == .song,
                    isPlaying: currentMode == .playing,
                    hasSeveralAuthors: content.authors.count > 1
                )
                .onReceive(timer) { time in
                    guard currentMode == .playing else { return }
                    if timeRemaining > 0 {
                        timeRemaining -= 1
                    }
                }

                if isNew, !isFavorite, currentMode == .regular {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            ZStack {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(.yellow)
                                    .frame(width: 50, height: 20)

                                Text("NOVA")
                                    .foregroundColor(.black)
                                    .font(.footnote)
                                    .bold()
                                    .opacity(0.7)
                            }
                            .padding(.trailing, 10)
                            .padding(.bottom, 10)
                        }
                    }
                    .frame(height: itemHeight)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                ZStack {
                    if isSelecting {
                        RoundCheckbox(
                            selected: .constant(currentMode == .selected),
                            color: content.primaryColor
                        )
                        .padding(.trailing, 10)
                        .padding(.bottom, 10)
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                    }
                }
                .animation(.snappy(duration: 0.25), value: isSelecting)
            }
            .overlay(alignment: .bottomTrailing) {
                if isFavorite, currentMode == .regular {
                    FavoriteOverlay()
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
            }
            .overlay {
                if needsPressedOverlay {
                    // Inner shadow: dark top edge fading to clear, with a faint
                    // bottom highlight — the classic physical "pressed button" look.
                    RoundedRectangle(cornerRadius: shapeCornerRadius, style: .continuous)
                        .fill(LinearGradient(
                            colors: [
                                Color.black.opacity(0.28),
                                Color.clear,
                                Color.white.opacity(0.07)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                        .allowsHitTesting(false)
                }
            }
            .scaleEffect(currentMode == .playing ? 0.96 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: currentMode == .playing)
            .modifier(AttentionShake(isHighlighted: highlighted.contains(content.id)))
            .onAppear {
                if currentMode != .playing {
                    timeRemaining = content.duration
                }
            }
            .onChange(of: currentMode) {
                if currentMode != .playing {
                    timeRemaining = content.duration
                }
            }
        }

    }

    /// A preview shown when a user holds on a content for a couple of seconds to see more options.
    /// It is more complete than the regular content view.
    struct MenuPreview: View {

        let content: any MedoContentProtocol
        let isFavorite: Bool

        var body: some View {
            MainText(
                title: content.title,
                subtitle: content.subtitle,
                duration: content.duration,
                color: content.primaryColor,
                isSong: content.type == .song,
                isPlaying: false,
                hasSeveralAuthors: content.authors.count > 1
            )
            .frame(width: 300)
            .padding(.vertical, .spacing(.xLarge))
            .background {
                SimplestBackground(
                    color: content.primaryColor,
                    cornerRadius: shapeCornerRadius,
                    isFavorite: isFavorite
                )
            }
            .overlay(alignment: .bottomTrailing) {
                if isFavorite {
                    FavoriteOverlay()
                }
            }
        }
    }

    /// A view that intends to show off this content.
    /// Used for the Get Info context menu option.
    struct ShowOff: View {

        let content: any MedoContentProtocol
        let isPlaying: Bool
        let playAction: () -> Void

        @State private var samples: [Float] = []

        private static let barWidth: CGFloat = 3
        private static let barSpacing: CGFloat = 2
        private static let step: CGFloat = barWidth + barSpacing
        private static let waveHeight: CGFloat = 80

        var body: some View {
            VStack(spacing: .spacing(.large)) {
                Group {
                    if isPlaying {
                        TimelineView(.animation) { timeline in
                            waveCanvas(phase: timeline.date.timeIntervalSinceReferenceDate)
                        }
                    } else {
                        waveCanvas(phase: 0)
                    }
                }
                .frame(height: Self.waveHeight)

                GlassButton(symbol: "play.fill", title: "Tocar", color: .black) {
                    playAction()
                }
            }
            .task {
                guard let url = try? content.fileURL() else { return }
                let barCount = Int(260 / Self.step)
                samples = (try? await AudioWaveformGenerator.generate(from: url, barCount: barCount)) ?? []
            }
        }

        private func waveCanvas(phase: Double) -> some View {
            Canvas { context, size in
                let barCount = Int(size.width / Self.step)
                guard barCount > 0 else { return }
                let color = content.primaryColor

                for i in 0..<barCount {
                    let base: CGFloat
                    if samples.isEmpty {
                        let s = Double(i)
                        base = CGFloat(0.2 + 0.7 * abs(sin(s * 0.7 + 0.5) * cos(s * 0.3 + 1.1)))
                    } else {
                        let mappedIndex = Int(Double(i) / Double(barCount) * Double(samples.count))
                        base = CGFloat(samples[min(mappedIndex, samples.count - 1)])
                    }

                    let amplitude: CGFloat
                    if isPlaying {
                        let wave = sin(Double(i) * 0.45 + phase * 5.0)
                        let boost = CGFloat(0.6 + 0.4 * (wave * 0.5 + 0.5))
                        amplitude = max(base * boost, 0.06)
                    } else {
                        amplitude = max(base, 0.06)
                    }

                    let barHeight = amplitude * size.height
                    let x = CGFloat(i) * Self.step
                    let y = (size.height - barHeight) / 2
                    let rect = CGRect(x: x, y: y, width: Self.barWidth, height: barHeight)
                    let path = Path(roundedRect: rect, cornerRadius: 1.5)

                    let opacity = isPlaying ? (0.55 + 0.45 * Double(amplitude / size.height)) : 0.75
                    context.fill(path, with: .color(color.opacity(opacity)))
                }
            }
        }
    }
}



// MARK: - Attention Shake

/// Makes a button grow and shake once when it gets highlighted, then settle back.
/// With Reduce Motion on, it only grows a little.
private struct AttentionShake: ViewModifier {

    let isHighlighted: Bool

    @State private var shakeCount = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Pose {
        var scale: CGFloat = 1
        var angle: Double = 0
    }

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: Pose(), trigger: shakeCount) { button, pose in
                button
                    .scaleEffect(pose.scale)
                    .rotationEffect(.degrees(pose.angle))
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    CubicKeyframe(reduceMotion ? 1.04 : 1.16, duration: 0.2)
                    LinearKeyframe(reduceMotion ? 1.04 : 1.16, duration: 0.5)
                    SpringKeyframe(1, duration: 0.4, spring: .bouncy)
                }
                KeyframeTrack(\.angle) {
                    let angle: Double = reduceMotion ? 0 : 2.5
                    LinearKeyframe(0, duration: 0.15)
                    CubicKeyframe(-angle, duration: 0.07)
                    CubicKeyframe(angle, duration: 0.1)
                    CubicKeyframe(-angle, duration: 0.1)
                    CubicKeyframe(angle, duration: 0.1)
                    CubicKeyframe(-angle * 0.5, duration: 0.1)
                    CubicKeyframe(0, duration: 0.1)
                }
            }
            // `initial` covers a button the grid only creates once it's already highlighted.
            .onChange(of: isHighlighted, initial: true) {
                if isHighlighted {
                    shakeCount += 1
                }
            }
    }
}

// MARK: - Previews

#Preview("Playing") {
    VStack(spacing: .spacing(.medium)) {
        ModernContent.Button(
            content: Sound(
                id: "ABC",
                title: "A gente vai cansando",
                authorName: "F",   // teal
                duration: 120
            ),
            favorites: Set<String>(),
            highlighted: Set<String>(),
            nowPlaying: Set<String>(["ABC"]),
            selectedItems: Set<String>(),
            currentContentListMode: .constant(.regular)
        )
        ModernContent.Button(
            content: Sound(
                id: "DEF",
                title: "Às vezes o ódio é a única emoção possível",
                authorName: "K",   // indigo
                duration: 45
            ),
            favorites: Set<String>(),
            highlighted: Set<String>(),
            nowPlaying: Set<String>(["DEF"]),
            selectedItems: Set<String>(),
            currentContentListMode: .constant(.regular)
        )
    }
    .padding()
    .frame(width: 220)
}

#Preview("All Colors") {
    // Each authorName is a single letter A–M, which hashes to a distinct
    // palette index (0–12), guaranteeing every color is represented.
    let sounds: [Sound] = [
        Sound(title: "Red",    authorName: "A", duration: 2),
        Sound(title: "Orange", authorName: "B", duration: 2),
        Sound(title: "Yellow", authorName: "C", duration: 2),
        Sound(title: "Green",  authorName: "D", duration: 2),
        Sound(title: "Teal",   authorName: "E", duration: 2),
        Sound(title: "Blue",   authorName: "F", duration: 2),
        Sound(title: "Purple", authorName: "G", duration: 2),
        Sound(title: "Brown",  authorName: "H", duration: 2),
        Sound(title: "Pink",   authorName: "I", duration: 2),
        Sound(title: "Cyan",   authorName: "J", duration: 2),
        Sound(title: "Indigo", authorName: "K", duration: 2),
        Sound(title: "Mint",   authorName: "L", duration: 2),
        Sound(title: "Gray",   authorName: "M", duration: 2),
    ]

    ScrollView {
        VStack(spacing: .spacing(.medium)) {
            ForEach(sounds) { sound in
                ModernContent.Button(
                    content: sound,
                    favorites: Set<String>(),
                    highlighted: Set<String>(),
                    nowPlaying: Set<String>(),
                    selectedItems: Set<String>(),
                    currentContentListMode: .constant(.regular)
                )
            }
        }
        .padding(.horizontal)
    }
    .frame(width: 220)
}

#Preview("Regular") {
    VStack(spacing: 15) {
        HStack(spacing: 15) {
            ModernContent.Button(
                content: Sound(
                    id: "ABC",
                    title: "A gente vai cansando",
                    authorName: "Filósofo da CEAGESP",
                    dateAdded: .now - 1_000_000, // 11.6 days
                    duration: 2
                ),
                favorites: Set<String>(),
                highlighted: Set<String>(),
                nowPlaying: Set<String>(),
                selectedItems: Set<String>(),
                currentContentListMode: .constant(.regular)
            )

            ModernContent.Button(
                content: Sound(
                    id: "DEF",
                    title: "Às vezes o ódio é a única emoção possível",
                    authorName: "Soraya Thronicke",
                    dateAdded: .now - 1_000_000, // 11.6 days
                    duration: 2
                ),
                favorites: Set<String>(),
                highlighted: Set<String>(),
                nowPlaying: Set<String>(),
                selectedItems: Set<String>(),
                currentContentListMode: .constant(.regular)
            )
        }

        ModernContent.Button(
            content: Sound(
                id: "DEF",
                title: "É simples assim, um manda e o outro obedece",
                authorName: "Soraya Thronicke",
                dateAdded: .now - 1_000_000, // 11.6 days
                duration: 2
            ),
            favorites: Set<String>(),
            highlighted: Set<String>(),
            nowPlaying: Set<String>(),
            selectedItems: Set<String>(),
            currentContentListMode: .constant(.regular)
        )
    }
    .padding()
}

#Preview("Favorite") {
    VStack(spacing: 15) {
        HStack(spacing: 15) {
            ModernContent.Button(
                content: Sound(
                    id: "ABC",
                    title: "A gente vai cansando",
                    authorName: "G",
                    duration: 2
                ),
                favorites: Set<String>(arrayLiteral: "ABC"),
                highlighted: Set<String>(),
                nowPlaying: Set<String>(),
                selectedItems: Set<String>(),
                currentContentListMode: .constant(.regular)
            )

            ModernContent.Button(
                content: Sound(
                    id: "DEF",
                    title: "A gente vai cansando",
                    authorName: "H",
                    duration: 2
                ),
                favorites: Set<String>(arrayLiteral: "DEF"),
                highlighted: Set<String>(),
                nowPlaying: Set<String>(),
                selectedItems: Set<String>(),
                currentContentListMode: .constant(.regular)
            )
        }
    }
    .padding()
}

#Preview("Playing") {
    VStack(spacing: 15) {
        HStack(spacing: 15) {
            ModernContent.Button(
                content: Sound(
                    id: "ABC",
                    title: "A gente vai cansando",
                    authorName: "Filósofo da CEAGESP",
                    duration: 2
                ),
                favorites: Set<String>(arrayLiteral: "ABC"),
                highlighted: Set<String>(),
                nowPlaying: Set<String>(arrayLiteral: "ABC"),
                selectedItems: Set<String>(),
                currentContentListMode: .constant(.regular)
            )

            ModernContent.Button(
                content: Sound(
                    id: "DEF",
                    title: "A gente vai cansando",
                    authorName: "Soraya Thronicke",
                    duration: 2
                ),
                favorites: Set<String>(),
                highlighted: Set<String>(),
                nowPlaying: Set<String>(arrayLiteral: "DEF"),
                selectedItems: Set<String>(),
                currentContentListMode: .constant(.regular)
            )
        }

        ModernContent.Button(
            content: Sound(
                id: "DEF",
                title: "A gente vai cansando",
                authorName: "Soraya Thronicke",
                duration: 2
            ),
            favorites: Set<String>(),
            highlighted: Set<String>(),
            nowPlaying: Set<String>(arrayLiteral: "DEF"),
            selectedItems: Set<String>(),
            currentContentListMode: .constant(.regular)
        )
    }
    .padding()
}

#Preview("New Tag") {
    ModernContent.Button(
        content: Sound(
            id: "ABC",
            title: "A decisão não cabe a gente, cabe ao TSE",
            authorName: "Paulo Sérgio Nogueira",
            duration: 2
        ),
        favorites: Set<String>(),
        highlighted: Set<String>(),
        nowPlaying: Set<String>(),
        selectedItems: Set<String>(),
        currentContentListMode: .constant(.regular)
    )
    .padding()
}

#Preview("Highlighted") {
    @Previewable @State var highlighted = Set<String>()

    VStack(spacing: .spacing(.xLarge)) {
        ModernContent.Button(
            content: Sound(
                id: "JKL",
                title: "Bom dia",
                authorName: "Hamilton Mourão",
                duration: 2
            ),
            favorites: Set<String>(),
            highlighted: highlighted,
            nowPlaying: Set<String>(),
            selectedItems: Set<String>(),
            currentContentListMode: .constant(.regular)
        )
        .frame(width: 180)

        Button("Highlight") {
            highlighted = highlighted.isEmpty ? ["JKL"] : []
        }
    }
    .padding()
}

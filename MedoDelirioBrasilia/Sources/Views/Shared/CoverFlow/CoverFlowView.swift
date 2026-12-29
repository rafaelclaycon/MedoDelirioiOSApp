//
//  CoverFlowView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/12/26.
//

import SwiftUI

/// Covers side by side in 3D, with the selected one facing the front, like the iPod had for
/// albums. Swipe, tap a cover on the side, drag the scrubber or use the arrow keys to browse.
/// Tapping the center cover opens it.
///
/// Meant for a black background, see `coverFlowStage(isActive:)`.
struct CoverFlowView<Item: Identifiable, Cover: View, Caption: View>: View {

    let items: [Item]
    let accessibilityLabel: (Item) -> String
    let onOpen: (Item) -> Void
    @ViewBuilder let cover: (Item) -> Cover
    @ViewBuilder let caption: (Item) -> Caption

    /// The cover at the center. Follows the scrolling, whatever caused it.
    @State private var index = 0
    @State private var scrollPosition = ScrollPosition(idType: Item.ID.self)
    @FocusState private var isFocused: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - View Body

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: .spacing(.large)) {
                Spacer(minLength: 0)

                CoverFlowStage(
                    items: items,
                    centerIndex: $index,
                    scrollPosition: $scrollPosition,
                    layout: CoverFlowLayout(fitting: geometry.size, turnsCovers: !reduceMotion),
                    width: geometry.size.width,
                    onTap: { tappedIndex in
                        if tappedIndex == index {
                            onOpen(items[tappedIndex])
                        } else {
                            select(tappedIndex)
                        }
                    },
                    cover: cover
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(items.indices.contains(index) ? accessibilityLabel(items[index]) : "")
                .accessibilityValue("\(index + 1) de \(items.count)")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { open(index) }
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: select(index + 1)
                    case .decrement: select(index - 1)
                    @unknown default: break
                    }
                }

                if items.indices.contains(index) {
                    caption(items[index])
                        .padding(.horizontal, .spacing(.xLarge))
                }

                if items.count > 1 {
                    CoverFlowScrubber(index: index, count: items.count) { newIndex in
                        scrollPosition.scrollTo(id: items[newIndex].id, anchor: .center)
                    }
                    .frame(maxWidth: 420)
                    .padding(.horizontal, .spacing(.xLarge))
                }

                Spacer(minLength: 0)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) {
            select(index - 1)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            select(index + 1)
            return .handled
        }
        .onKeyPress(.return) {
            open(index)
            return .handled
        }
        .onAppear {
            isFocused = true
        }
        // A filter or a sync can change the items: stays on the same one if it's still there.
        .onChange(of: items.map(\.id)) { oldIDs, newIDs in
            guard !newIDs.isEmpty else { return }
            let isAtStart = index == 0
            let currentID = oldIDs.indices.contains(index) ? oldIDs[index] : nil
            index = isAtStart ? 0 : newIDs.firstIndex { $0 == currentID } ?? 0
            scrollPosition.scrollTo(id: newIDs[index], anchor: .center)
        }
    }

    // MARK: - Actions

    private func select(_ index: Int) {
        guard items.indices.contains(index) else { return }
        withAnimation(.smooth) {
            scrollPosition.scrollTo(id: items[index].id, anchor: .center)
        }
    }

    private func open(_ index: Int) {
        guard items.indices.contains(index) else { return }
        onOpen(items[index])
    }
}

// MARK: - Stage

/// The covers themselves. An ordinary horizontal scroll view underneath, so flicks,
/// trackpads and snapping feel like everywhere else. The 3D is only drawn on top.
private struct CoverFlowStage<Item: Identifiable, Cover: View>: View {

    let items: [Item]
    @Binding var centerIndex: Int
    @Binding var scrollPosition: ScrollPosition
    let layout: CoverFlowLayout
    let width: CGFloat
    let onTap: (Int) -> Void
    let cover: (Item) -> Cover

    private let coordinateSpaceName = "coverFlowStage"

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(items.enumerated(), id: \.element.id) { index, item in
                    ReflectedCover(side: layout.side) {
                        cover(item)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        onTap(index)
                    }
                    .visualEffect { [layout, width, coordinateSpaceName] content, proxy in
                        // Measured against the stage and not the scroll view, whose bounds
                        // also run under the sidebar.
                        let midX = proxy.frame(in: .named(coordinateSpaceName)).midX
                        let placement = layout.placement(distance: midX - width / 2)

                        // Turns around the middle of the cover, not counting the reflection.
                        let anchor = UnitPoint(x: 0.5, y: 0.5 / (1 + CoverFlowLayout.reflectionRatio))

                        return content
                            .scaleEffect(placement.scale, anchor: anchor)
                            .rotation3DEffect(
                                .degrees(placement.degrees),
                                axis: (x: 0, y: 1, z: 0),
                                anchor: anchor,
                                perspective: 0.6
                            )
                            .offset(x: placement.xOffset)
                    }
                    .frame(width: layout.slotWidth)
                    // The closer to the center, the further to the front.
                    .zIndex(-Double(abs(index - centerIndex)))
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, layout.horizontalMargin(containerWidth: width), for: .scrollContent)
        .scrollTargetBehavior(.viewAligned(limitBehavior: .never))
        .scrollPosition($scrollPosition, anchor: .center)
        .onScrollGeometryChange(for: ScrollState.self) { [slotWidth = layout.slotWidth] geometry in
            ScrollState(
                index: Int(((geometry.contentOffset.x + geometry.contentInsets.leading) / slotWidth).rounded()),
                slotWidth: slotWidth,
                containerWidth: geometry.containerSize.width
            )
        } action: { old, new in
            if old.slotWidth == new.slotWidth, old.containerWidth == new.containerWidth {
                centerIndex = min(max(new.index, 0), max(items.count - 1, 0))
            } else if items.indices.contains(centerIndex) {
                // Rotated or resized: the same offset is now another cover.
                scrollPosition.scrollTo(id: items[centerIndex].id, anchor: .center)
            }
        }
        .scrollIndicators(.never)
        // Turned covers are a bit taller than the stage at their outer edge.
        .scrollClipDisabled()
        .frame(width: width, height: layout.stageHeight)
        .coordinateSpace(.named(coordinateSpaceName))
    }
}

private struct ScrollState: Equatable {
    let index: Int
    let slotWidth: CGFloat
    let containerWidth: CGFloat
}

/// A cover and its reflection on the floor.
private struct ReflectedCover<Cover: View>: View {

    let side: CGFloat
    @ViewBuilder let cover: Cover

    var body: some View {
        VStack(spacing: 0) {
            square

            square
                .scaleEffect(y: -1)
                .frame(height: side * CoverFlowLayout.reflectionRatio, alignment: .top)
                .clipped()
                // Covered in black instead of see-through, so the reflections behind this
                // one don't show, just like the covers behind it don't.
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.6), location: 0),
                            .init(color: .black, location: 0.95)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    // Past the edges, or they show as bright hairlines once turned.
                    .padding([.horizontal, .bottom], -1)
                }
                .allowsHitTesting(false)
        }
    }

    private var square: some View {
        cover
            .frame(width: side, height: side)
            .clipped()
    }
}

// MARK: - Scrubber

/// Gets across hundreds of covers in one drag.
private struct CoverFlowScrubber: View {

    let index: Int
    let count: Int
    let onScrub: (Int) -> Void

    /// Where the finger is, so the thumb follows it instead of jumping between covers.
    @State private var position: Double = 0
    @State private var isEditing = false

    var body: some View {
        Slider(value: value, in: 0...Double(max(count - 1, 1))) { isEditing in
            self.isEditing = isEditing
        }
        .tint(.white)
        // The covers themselves are adjustable with VoiceOver.
        .accessibilityHidden(true)
    }

    /// Only the listener's own dragging goes through `set`. Reacting to changes in the value
    /// instead would also catch the covers scrolling, and pull them back.
    private var value: Binding<Double> {
        Binding {
            isEditing ? position : Double(index)
        } set: { newValue in
            position = newValue

            let newIndex = min(max(Int(newValue.rounded()), 0), count - 1)
            if newIndex != index {
                onScrub(newIndex)
            }
        }
    }
}

// MARK: - Screen

/// The toolbar button that goes in and out of cover flow.
struct CoverFlowToggle: View {

    @Binding var isOn: Bool
    /// What the screen looks like without it, for the button that goes back.
    let regularSymbol: String

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            if isOn {
                Image(systemName: regularSymbol)
            } else {
                CoverFlowIcon()
            }
        }
        .accessibilityLabel(isOn ? "Sair do modo de capas" : "Ver em modo de capas")
    }
}

/// A cover facing the front between two turned ones. No SF Symbol looks like it.
private struct CoverFlowIcon: View {

    @ScaledMetric(relativeTo: .body) private var height = 17

    var body: some View {
        Image(size: CGSize(width: height * 1.6, height: height)) { context in
            let lineWidth = height * 0.1
            let style = StrokeStyle(lineWidth: lineWidth, lineJoin: .round)
            let width = height * 1.6
            let coverSide = height * 0.78
            let coverMinX = (width - coverSide) / 2
            let coverMinY = (height - coverSide) / 2
            let sideWidth = coverMinX - lineWidth * 2

            let cover = CGRect(x: coverMinX, y: coverMinY, width: coverSide, height: coverSide)
            context.stroke(Path(roundedRect: cover, cornerRadius: height * 0.1), with: .color(.black), style: style)

            // The outer edge is the closer one, so the taller one.
            let left = Path { path in
                path.move(to: CGPoint(x: lineWidth / 2, y: height * 0.12))
                path.addLine(to: CGPoint(x: sideWidth, y: height * 0.24))
                path.addLine(to: CGPoint(x: sideWidth, y: height * 0.76))
                path.addLine(to: CGPoint(x: lineWidth / 2, y: height * 0.88))
                path.closeSubpath()
            }
            context.stroke(left, with: .color(.black), style: style)
            context.stroke(
                left.applying(CGAffineTransform(translationX: width, y: 0).scaledBy(x: -1, y: 1)),
                with: .color(.black),
                style: style
            )
        }
        .renderingMode(.template)
    }
}

extension View {

    /// Turns a screen black for `CoverFlowView`, navigation bar included, in light mode too.
    func coverFlowStage(isActive: Bool) -> some View {
        modifier(CoverFlowStageModifier(isActive: isActive))
    }
}

private struct CoverFlowStageModifier: ViewModifier {

    let isActive: Bool

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .environment(\.colorScheme, isActive ? .dark : colorScheme)
            .background(isActive ? Color.black : Color.clear)
            .toolbarColorScheme(isActive ? .dark : nil, for: .navigationBar)
            .navigationBarTitleDisplayMode(isActive ? .inline : .automatic)
    }
}

// MARK: - Preview

#Preview {
    struct Album: Identifiable {
        let id: Int
    }

    return CoverFlowView(
        items: (0..<40).map(Album.init),
        accessibilityLabel: { "Capa \($0.id)" },
        onOpen: { _ in },
        cover: { album in
            Color(hue: Double(album.id) / 40, saturation: 0.7, brightness: 0.8)
        },
        caption: { album in
            Text("Capa \(album.id)")
        }
    )
    .coverFlowStage(isActive: true)
}

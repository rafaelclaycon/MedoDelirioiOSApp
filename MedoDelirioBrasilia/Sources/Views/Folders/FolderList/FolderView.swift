//
//  FolderView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 28/06/22.
//

import SwiftUI

struct FolderView: View {

    let folder: UserFolder

    @State var height: CGFloat = 90

    var body: some View {
        VStack(spacing: .spacing(.xSmall)) {
            FolderIcon(
                color: folder.backgroundColor.toPastelColor(),
                emoji: folder.symbol,
                contentCount: folder.contentCount ?? 0,
                scale: 0.85
            )

            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    Text(folder.name)
                        .font(.headline)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                }
                
                Spacer()
            }
            .padding(.leading, .spacing(.medium))
        }
    }
}

// MARK: - Subviews

extension FolderView {

    struct FolderIcon: View {

        let color: Color
        let emoji: String
        /// Decides how many papers stick out: none, one, or two for anything more.
        let contentCount: Int
        /// Scales every fixed dimension below. Kept at 1 for `FolderInfoEditingView`'s
        /// preview, which sizes this view by its own explicit `.frame(width:)`; the
        /// grid card is the only caller that wants a smaller icon.
        var scale: CGFloat = 1

        private var backShape: FolderBackShape { .standard(scale: scale) }
        private var flapShape: RoundedRectangle { RoundedRectangle(cornerRadius: 22 * scale, style: .continuous) }
        private var backColor: Color { color.deepened(by: 0.06, saturation: 1.9) }

        var body: some View {
            inside
                .overlay(alignment: .bottom) { flap }
                .padding(.horizontal, 3 * scale)
        }

        /// The back and the papers, which the flap covers from the middle down.
        private var inside: some View {
            backShape
                .fill(backColor)
                .overlay(alignment: .top) {
                    if contentCount > 0 {
                        PapersView(
                            hasSecondSheet: contentCount > 1,
                            tint: color.mix(with: .white, by: 0.6),
                            scale: scale
                        )
                    }
                }
                .clipShape(backShape)
                .frame(height: 150 * scale)
        }

        /// Frosted: you can make out the papers through it.
        private var flap: some View {
            Color.clear
                .frame(height: 110 * scale)
                // The inside again, blurred, lined up with the sharp one behind it. A material
                // would pick up the screen's background too, and look gray in dark mode.
                .overlay(alignment: .bottom) {
                    inside
                        .blur(radius: 9 * scale)
                        .background(backColor)
                }
                .overlay { color.mix(with: .white, by: 0.3).opacity(0.62) }
                .clipShape(flapShape)
                .overlay { flapShape.strokeBorder(.white.opacity(0.45), lineWidth: 1) }
                .overlay {
                    Text(emoji)
                        .font(.system(size: 50 * scale))
                }
        }
    }

    /// The sheets peeking out from behind the flap, for folders with something in them.
    private struct PapersView: View {

        let hasSecondSheet: Bool
        /// The color of the sheet at the back. The one in front is white.
        let tint: Color
        let scale: CGFloat

        private var sheet: RoundedRectangle { RoundedRectangle(cornerRadius: 13 * scale, style: .continuous) }

        var body: some View {
            ZStack(alignment: .top) {
                if hasSecondSheet {
                    sheet
                        .fill(tint)
                        .padding(.horizontal, 22 * scale)
                }

                sheet
                    .fill(.white)
                    .padding(.horizontal, 13 * scale)
                    // Alone, it sits a little higher, or too little of it would show.
                    .offset(y: (hasSecondSheet ? 7 : 5) * scale)
            }
            .frame(height: 80 * scale)
            .padding(.top, 24 * scale)
        }
    }
}

private extension Color {

    /// Darker without going gray, which is what mixing in black does to a pastel.
    func deepened(by amount: Double, saturation: Double) -> Color {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return Color(hue: h, saturation: min(1, s * saturation), brightness: max(0, b - amount), opacity: a)
    }
}

/// The macOS Finder folder silhouette: a tab on the top-left whose right edge
/// drops into the body's top edge as a smooth "hill" — a slope, not a notch —
/// rather than the tab and body being two independently rounded rectangles.
///
/// Every corner uses `addQuadCurve` with the *sharp* corner point as the control
/// point, not `addArc`. That reads as a plain rounded corner and sidesteps
/// `addArc`'s clockwise/angle bookkeeping entirely — there are six corners and
/// curves here, and a wrong sign on any one of them self-intersects the path.
struct FolderBackShape: Shape {

    var tabWidth: CGFloat
    var tabHeight: CGFloat
    var hillRun: CGFloat
    var tabCornerRadius: CGFloat
    var bodyCornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height

        var path = Path()
        path.move(to: CGPoint(x: tabCornerRadius, y: 0))
        path.addLine(to: CGPoint(x: tabWidth, y: 0))

        // The hill. Tangent-flat at both ends (each control point shares its
        // endpoint's y) so it reads as one continuous slope rather than a kink.
        path.addCurve(
            to: CGPoint(x: tabWidth + hillRun, y: tabHeight),
            control1: CGPoint(x: tabWidth + hillRun * 0.5, y: 0),
            control2: CGPoint(x: tabWidth + hillRun * 0.5, y: tabHeight)
        )

        path.addLine(to: CGPoint(x: w - bodyCornerRadius, y: tabHeight))
        path.addQuadCurve(
            to: CGPoint(x: w, y: tabHeight + bodyCornerRadius),
            control: CGPoint(x: w, y: tabHeight)
        )
        path.addLine(to: CGPoint(x: w, y: h - bodyCornerRadius))
        path.addQuadCurve(
            to: CGPoint(x: w - bodyCornerRadius, y: h),
            control: CGPoint(x: w, y: h)
        )
        path.addLine(to: CGPoint(x: bodyCornerRadius, y: h))
        path.addQuadCurve(
            to: CGPoint(x: 0, y: h - bodyCornerRadius),
            control: CGPoint(x: 0, y: h)
        )
        path.addLine(to: CGPoint(x: 0, y: tabCornerRadius))
        path.addQuadCurve(
            to: CGPoint(x: tabCornerRadius, y: 0),
            control: CGPoint(x: 0, y: 0)
        )
        path.closeSubpath()
        return path
    }
}

extension FolderBackShape {

    /// The folder every screen draws. The numbers are for a folder 150 points tall.
    static func standard(scale: CGFloat) -> FolderBackShape {
        FolderBackShape(
            tabWidth: 62 * scale,
            tabHeight: 18 * scale,
            hillRun: 30 * scale,
            tabCornerRadius: 17 * scale,
            bodyCornerRadius: 24 * scale
        )
    }
}

// MARK: - Preview

#Preview {
    let columns = [
        GridItem(.flexible(), spacing: 22),
        GridItem(.flexible(), spacing: 22)
    ]

    let folders = [
        UserFolder(
            symbol: "🤡",
            name: "Uso diario",
            backgroundColor: "pastelPurple",
            contentCount: 3
        ),
        UserFolder(
            symbol: "😅",
            name: "Meh",
            backgroundColor: "pastelPurple",
            contentCount: 3
        ),
        UserFolder(
            symbol: "🏙️",
            name: "Política",
            backgroundColor: "pastelPurple",
            contentCount: 0
        ),
        UserFolder(
            symbol: "🙅🏿‍♂️",
            name: "Anti-Racista",
            backgroundColor: "pastelRoyalBlue",
            contentCount: 3
        ),
        UserFolder(
            symbol: "✋",
            name: "Espera!",
            backgroundColor: "pastelPurple",
            contentCount: 3
        ),
        UserFolder(
            symbol: "🔥",
            name: "Queima!",
            backgroundColor: "pastelPurple",
            contentCount: 3
        )
    ]

    return LazyVGrid(columns: columns) {
        ForEach(folders) { folder in
            FolderView(folder: folder)
                .padding(.vertical, 6)
        }
    }
    .padding(.horizontal, .spacing(.medium))
}

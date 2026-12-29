//
//  CoverFlowFlip.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/12/26.
//

import SwiftUI

/// The center cover turning around to show its back, like the iPod's did for an album's
/// tracks. Starts right over the cover it replaces, grows as it turns, and goes back the
/// same way once `isOpen` is false.
struct CoverFlowFlip<Front: View, Back: View>: View {

    let isOpen: Bool
    let coverSide: CGFloat
    let coverCenter: CGPoint
    let containerSize: CGSize
    /// Called when it's back over the cover, for whoever shows it to take it away.
    let onClosed: () -> Void
    @ViewBuilder let front: Front
    @ViewBuilder let back: Back

    /// 0 is the cover in its place, 1 is the back facing the front.
    @State private var progress: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var backSide: CGFloat {
        CoverFlowLayout.backSide(fitting: containerSize)
    }

    var body: some View {
        let growth = backSide / coverSide

        ZStack {
            front
                .frame(width: coverSide, height: coverSide)
                .clipped()
                .scaleEffect(1 + (growth - 1) * progress)
                .modifier(FlipFace(
                    degrees: reduceMotion ? 0 : 180 * progress,
                    opacity: reduceMotion ? 1 - progress : 1
                ))
                .accessibilityHidden(true)

            back
                .frame(width: backSide, height: backSide)
                .scaleEffect(1 / growth + (1 - 1 / growth) * progress)
                .modifier(FlipFace(
                    degrees: reduceMotion ? 0 : 180 * progress - 180,
                    opacity: reduceMotion ? progress : 1
                ))
                .allowsHitTesting(isOpen)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
        }
        .position(
            x: coverCenter.x + (containerSize.width / 2 - coverCenter.x) * progress,
            y: coverCenter.y + (containerSize.height / 2 - coverCenter.y) * progress
        )
        .onAppear {
            withAnimation(.smooth(duration: 0.6)) {
                progress = 1
            }
        }
        .onChange(of: isOpen) {
            guard !isOpen else { return }
            withAnimation(.smooth(duration: 0.5)) {
                progress = 0
            } completion: {
                onClosed()
            }
        }
    }
}

/// One side of the card, gone while it faces away.
@Animatable
private struct FlipFace: ViewModifier {

    var degrees: Double
    var opacity: Double

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(degrees), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .opacity(abs(degrees) < 90 ? opacity : 0)
    }
}

// MARK: - Back

/// What the back of a cover looks like: a header, and a list of tracks or some text below it.
struct CoverFlowBack<Accessory: View, Content: View>: View {

    let title: String
    let subtitle: String
    let openTitle: String
    let onOpen: () -> Void
    let onClose: () -> Void
    @ViewBuilder let accessory: Accessory
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: .spacing(.medium)) {
                Button("Voltar para a capa", systemImage: "arrow.uturn.backward", action: onClose)
                    .labelStyle(.iconOnly)
                    .font(.title3)

                VStack(alignment: .leading, spacing: .spacing(.nano)) {
                    Text(title)
                        .font(.headline)
                        .lineLimit(2)

                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                accessory

                Button(openTitle, action: onOpen)
                    .font(.subheadline)
                    .buttonStyle(.bordered)
            }
            .tint(.white)
            .padding(.horizontal, .spacing(.medium))
            .padding(.vertical, .spacing(.small))
            .background {
                LinearGradient(
                    colors: [Color(white: 0.30), Color(white: 0.18)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(.white)
        .background(Color(white: 0.09))
        .clipped()
        .overlay {
            Rectangle()
                .strokeBorder(.white.opacity(0.18), lineWidth: 1)
        }
    }
}

/// A numbered line on the back of a cover.
struct CoverFlowTrackRow<Title: View>: View {

    enum Status {
        case idle, loading, playing
    }

    let number: Int
    let detail: String
    let status: Status
    let action: () -> Void
    @ViewBuilder let title: Title

    var body: some View {
        Button(action: action) {
            HStack(spacing: .spacing(.small)) {
                leadingIndicator
                    .frame(width: 34, alignment: .trailing)

                title
                    .fontWeight(status == .playing ? .semibold : .regular)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(detail)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, .spacing(.small))
            .padding(.horizontal, .spacing(.medium))
            // Striped, like the iPod's.
            .background(.white.opacity(number.isMultiple(of: 2) ? 0.06 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(status == .playing ? .isSelected : [])
    }

    @ViewBuilder
    private var leadingIndicator: some View {
        switch status {
        case .idle:
            Text("\(number)")
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        case .loading:
            ProgressView()
                .controlSize(.small)
        case .playing:
            Image(systemName: "speaker.wave.2.fill")
                .font(.subheadline)
                .foregroundStyle(.green)
        }
    }
}

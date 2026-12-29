//
//  CoverFlowLayout.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/12/26.
//

import SwiftUI

/// Where each cover goes in `CoverFlowView`, from how far it is from the center.
///
/// The covers scroll in evenly spaced slots, much narrower than a cover. The center cover
/// faces the front, and the ones next to it turn and move away to make room for it.
nonisolated struct CoverFlowLayout: Equatable, Sendable {

    /// The side of the center cover, a square.
    let side: CGFloat
    var turnsCovers: Bool = true

    static let reflectionRatio: CGFloat = 0.35

    private static let maximumSide: CGFloat = 460
    private static let minimumSide: CGFloat = 120
    /// What the caption and the scrubber take below the covers.
    private static let heightBelowCovers: CGFloat = 170

    init(side: CGFloat, turnsCovers: Bool = true) {
        self.side = side
        self.turnsCovers = turnsCovers
    }

    /// The largest covers that leave room for the caption, and for covers on both sides.
    init(fitting size: CGSize, turnsCovers: Bool = true) {
        let heightLimit = (size.height - Self.heightBelowCovers) / (1 + Self.reflectionRatio)
        let side = min(heightLimit, size.width * 0.45, Self.maximumSide)
        self.init(side: max(side, Self.minimumSide).rounded(), turnsCovers: turnsCovers)
    }

    /// Distance between one cover and the next in the scroll view.
    var slotWidth: CGFloat { (side * 0.26).rounded() }

    var stageHeight: CGFloat { side * (1 + Self.reflectionRatio) }

    /// The side of a cover turned around, which grows to fit a list. A square like the cover,
    /// so it doesn't change shape as it turns.
    static func backSide(fitting size: CGSize) -> CGFloat {
        let margin: CGFloat = .spacing(.medium)
        return max(min(size.width - 2 * margin, size.height - 2 * margin, 580), minimumSide)
    }

    /// Puts the first and the last covers at the center when scrolled all the way.
    func horizontalMargin(containerWidth: CGFloat) -> CGFloat {
        max((containerWidth - slotWidth) / 2, 0)
    }

    struct Placement: Equatable {
        let xOffset: CGFloat
        let degrees: Double
        let scale: CGFloat
    }

    /// - Parameter distance: From the center of the stage to the center of the cover's slot,
    ///   in points. Negative on the left.
    func placement(distance: CGFloat) -> Placement {
        // 0 at the center, 1 or -1 from the next slot on.
        let turn = min(max(distance / slotWidth, -1), 1)

        return Placement(
            xOffset: turn * side * 0.42,
            degrees: turnsCovers ? -68 * turn : 0,
            scale: 1 - 0.18 * abs(turn)
        )
    }
}

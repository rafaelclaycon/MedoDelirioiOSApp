//
//  CoverFlowLayoutTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 28/12/26.
//

import Foundation
import Testing
@testable import MedoDelirio

struct CoverFlowLayoutTests {

    private let layout = CoverFlowLayout(side: 400)

    @Test("The center cover faces the front at full size")
    func test_center() {
        #expect(layout.placement(distance: 0) == .init(xOffset: 0, degrees: 0, scale: 1))
    }

    @Test("Covers on the left mirror the ones on the right")
    func test_mirrored() {
        let left = layout.placement(distance: -layout.slotWidth * 2)
        let right = layout.placement(distance: layout.slotWidth * 2)

        #expect(left.degrees == -right.degrees)
        #expect(left.xOffset == -right.xOffset)
        #expect(left.scale == right.scale)
        #expect(right.xOffset > 0)
    }

    @Test("Covers stop turning past the first neighbor")
    func test_sideCoversLookTheSame() {
        #expect(layout.placement(distance: layout.slotWidth) == layout.placement(distance: layout.slotWidth * 9))
    }

    @Test("With Reduce Motion, covers don't turn")
    func test_reduceMotion() {
        let flat = CoverFlowLayout(side: 400, turnsCovers: false)
        #expect(flat.placement(distance: 1_000).degrees == 0)
    }

    @Test("Covers leave room for the caption, on any window", arguments: [
        CGSize(width: 1_194, height: 760),
        CGSize(width: 834, height: 1_050),
        CGSize(width: 700, height: 420)
    ])
    func test_fitting(size: CGSize) {
        let layout = CoverFlowLayout(fitting: size)
        #expect(layout.stageHeight < size.height - 100)
        #expect(layout.side <= size.width / 2)
    }

    @Test("The back of a cover is never smaller than the cover and stays inside the window", arguments: [
        CGSize(width: 1_194, height: 760),
        CGSize(width: 834, height: 1_050),
        CGSize(width: 700, height: 420)
    ])
    func test_backSide(size: CGSize) {
        let backSide = CoverFlowLayout.backSide(fitting: size)
        #expect(backSide >= CoverFlowLayout(fitting: size).side)
        #expect(backSide < min(size.width, size.height))
    }
}

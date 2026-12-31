//
//  TranscriptProviderTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 31/12/26.
//

import Testing
import Foundation
@testable import MedoDelirio

struct TranscriptProviderTests {

    // MARK: - Inside a cue

    @Test
    func update_whileInsideACue_setsThatCueAndNoSilentGap() {
        let sut = TranscriptProvider.mockLoadedGapped()

        sut.update(currentTime: 11)

        #expect(sut.currentCue?.index == 1)
        #expect(sut.isInSilentGap == false)
    }

    // MARK: - Long gap

    @Test
    func update_whileInALongGap_hasNoCurrentCueAndReportsSilentGap() {
        let sut = TranscriptProvider.mockLoadedGapped()

        // 20 s sits in the 12–30 gap (18 s, above the threshold).
        sut.update(currentTime: 20)

        #expect(sut.currentCue == nil)
        #expect(sut.previousCue == nil)
        #expect(sut.nextCue?.index == 2)
        #expect(sut.isInSilentGap == true)
    }

    // MARK: - Short gap

    @Test
    func update_whileInAShortGap_doesNotReportSilentGap() {
        let sut = TranscriptProvider.mockLoadedGapped()

        // 33.5 s sits in the 33–34 gap (1 s, below the threshold): just the space
        // between two lines, not a pause worth marking.
        sut.update(currentTime: 33.5)

        #expect(sut.currentCue == nil)
        #expect(sut.isInSilentGap == false)
    }

    // MARK: - Lead-in and outro

    @Test
    func update_beforeTheFirstCue_reportsSilentGap() {
        let sut = TranscriptProvider.mockLoadedGapped()

        // 5 s is before the first line at 10 s (a 10 s lead-in).
        sut.update(currentTime: 5)

        #expect(sut.currentCue == nil)
        #expect(sut.nextCue?.index == 1)
        #expect(sut.isInSilentGap == true)
    }

    @Test
    func update_afterTheLastCue_reportsSilentGapWithNoNextCue() {
        let sut = TranscriptProvider.mockLoadedGapped()

        sut.update(currentTime: 40)

        #expect(sut.currentCue == nil)
        #expect(sut.nextCue == nil)
        #expect(sut.isInSilentGap == true)
    }

    // MARK: - Moving between regions

    @Test
    func update_fromALongGapIntoACue_clearsTheSilentGap() {
        let sut = TranscriptProvider.mockLoadedGapped()

        sut.update(currentTime: 20)
        #expect(sut.isInSilentGap == true)

        sut.update(currentTime: 31)

        #expect(sut.currentCue?.index == 2)
        #expect(sut.isInSilentGap == false)
    }

    @Test
    func update_seekingFromOneGapStraightToAnother_recomputesTheSilentGap() {
        let sut = TranscriptProvider.mockLoadedGapped()

        // Long gap, then a seek straight into the short gap: both have no current cue,
        // so a dedup keyed only on "no cue" would wrongly keep the silent-gap flag.
        sut.update(currentTime: 20)
        #expect(sut.isInSilentGap == true)

        sut.update(currentTime: 33.5)

        #expect(sut.currentCue == nil)
        #expect(sut.isInSilentGap == false)
    }
}

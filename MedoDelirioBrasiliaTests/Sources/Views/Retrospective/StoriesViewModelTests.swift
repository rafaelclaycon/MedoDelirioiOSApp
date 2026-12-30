//
//  StoriesViewModelTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Claude on 30/12/26.
//

import Testing
@testable import MedoDelirio
import Foundation

@MainActor
struct StoriesViewModelTests {

    // MARK: - Helpers

    private func makeSUT(
        database: FakeLocalDatabase = FakeLocalDatabase(),
        year: Int = 2026
    ) -> StoriesView.ViewModel {
        StoriesView.ViewModel(database: database, year: year, calendar: .current)
    }

    private func date(year: Int, month: Int, day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func topChartItem(_ name: String) -> TopChartItem {
        TopChartItem(rankNumber: "1", contentName: name)
    }

    private func listenLog(
        episodeId: String,
        day: Int,
        seconds: Double,
        completed: Bool
    ) -> EpisodeListenLog {
        let start = date(year: 2026, month: 3, day: day)
        return EpisodeListenLog(
            episodeId: episodeId,
            startedAt: start,
            endedAt: start.addingTimeInterval(seconds),
            durationListened: seconds,
            didComplete: completed
        )
    }

    // MARK: - Computed properties

    @Test func hasEpisodes_reflectsTheSixtySecondThreshold() {
        let sut = makeSUT()

        sut.secondsListened = 59
        #expect(sut.hasEpisodes == false)

        sut.secondsListened = 60
        #expect(sut.hasEpisodes == true)
    }

    @Test func formattedListening_atOrAboveTenHours_usesWholeHours() {
        let sut = makeSUT()
        sut.secondsListened = 42 * 3600

        let formatted = sut.formattedListening
        #expect(formatted.value == "42")
        #expect(formatted.unit == "horas")
    }

    @Test func formattedListening_underTenHours_usesTheCompactDurationWithNoUnit() {
        let sut = makeSUT()
        sut.secondsListened = 3 * 3600 + 20 * 60

        let formatted = sut.formattedListening
        #expect(formatted.unit == "")
        #expect(formatted.value == MonthlyStats.formattedDuration(sut.secondsListened))
    }

    @Test func sharesPerWeek_clampsToAtLeastOneWeek() {
        // A future year: no time has elapsed, so weeks clamps to 1 and the rate equals the count.
        let sut = makeSUT(year: 2099)
        sut.totalShareCount = 7

        #expect(sut.sharesPerWeek == 7)
    }

    @Test func topSound_isBoundsSafe() {
        let sut = makeSUT()
        sut.topSounds = [topChartItem("A"), topChartItem("B")]

        #expect(sut.topSound(at: 0)?.contentName == "A")
        #expect(sut.topSound(at: 1)?.contentName == "B")
        #expect(sut.topSound(at: 2) == nil)
    }

    // MARK: - analyticsString

    @Test func analyticsString_withNoData_reportsTheEmptyMarkers() {
        let sut = makeSUT()

        let result = sut.analyticsString()

        #expect(result.contains("no-author"))
        #expect(result.contains("no-episodes"))
        #expect(result.contains("0 compart"))
    }

    @Test func analyticsString_withData_includesRankingAuthorAndEpisode() {
        let sut = makeSUT()
        sut.topSounds = [topChartItem("Primeiro"), topChartItem("Segundo")]
        sut.topAuthor = TopAuthorItem(authorId: "a1", authorName: "Autor", authorPhoto: "photo.jpg", shareCount: 10)
        sut.totalShareCount = 12
        sut.mostCommonShareDay = "Segunda"

        let result = sut.analyticsString()

        #expect(result.contains("1 Primeiro"))
        #expect(result.contains("2 Segundo"))
        #expect(result.contains("Autor"))
        #expect(result.contains("12 compart"))
        #expect(result.contains("Segunda"))
    }

    // MARK: - hasSomethingToShow

    @Test func hasSomethingToShow_withSharedSounds_isTrue() {
        let db = FakeLocalDatabase()
        db.shareDates = [date(year: 2026, month: 6, day: 15)]
        db.topSharedSounds = [topChartItem("A")]

        #expect(StoriesView.ViewModel.hasSomethingToShow(year: 2026, database: db, calendar: .current))
    }

    @Test func hasSomethingToShow_withOnlyEnoughListening_isTrue() {
        let db = FakeLocalDatabase()
        db.episodeListenLogs = [listenLog(episodeId: "e1", day: 2, seconds: 90, completed: true)]

        #expect(StoriesView.ViewModel.hasSomethingToShow(year: 2026, database: db, calendar: .current))
    }

    @Test func hasSomethingToShow_withNothing_isFalse() {
        let db = FakeLocalDatabase()

        #expect(StoriesView.ViewModel.hasSomethingToShow(year: 2026, database: db, calendar: .current) == false)
    }

    // MARK: - loadData / buildStories

    @Test func loadData_withNothing_buildsOnlyIntroAndShare() async {
        let sut = makeSUT()

        await sut.loadData()

        #expect(sut.isLoading == false)
        #expect(sut.stories.map(\.id) == ["intro", "share"])
        #expect(sut.totalShareCount == 0)
    }

    @Test func loadData_withSharesAndSounds_loadsStatsAndBuildsTheExpectedPages() async {
        let db = FakeLocalDatabase()
        db.shareDates = [
            date(year: 2026, month: 2, day: 2),
            date(year: 2026, month: 2, day: 9),
            date(year: 2026, month: 3, day: 1)
        ]
        db.topSharedSounds = [topChartItem("A"), topChartItem("B")]
        db.topSharedAuthor = TopAuthorItem(authorId: "a1", authorName: "Autor", authorPhoto: nil, shareCount: 5)
        let sut = makeSUT(database: db)

        await sut.loadData()

        #expect(sut.totalShareCount == 3)
        #expect(sut.totalUniqueSoundsShared == 2)
        #expect(sut.topSounds.count == 2)
        #expect(sut.topAuthor != nil)
        // intro, shares, topAuthor, then the sound countdown reversed (2 before 1), habits, share.
        #expect(sut.stories.map(\.id) == ["intro", "shares", "topAuthor", "topSound2", "topSound1", "habits", "share"])
    }

    @Test func loadData_withListeningLogs_computesEpisodeStatsAndShowsListeningPage() async {
        let db = FakeLocalDatabase()
        db.episodeListenLogs = [
            listenLog(episodeId: "e1", day: 4, seconds: 40, completed: true),
            listenLog(episodeId: "e2", day: 5, seconds: 50, completed: false)
        ]
        let sut = makeSUT(database: db)

        await sut.loadData()

        #expect(sut.secondsListened == 90)
        #expect(sut.listeningDays == 2)
        #expect(sut.episodesFinished == 1) // only e1 completed
        #expect(sut.hasEpisodes)
        #expect(sut.stories.map(\.id).contains("listening"))
    }
}

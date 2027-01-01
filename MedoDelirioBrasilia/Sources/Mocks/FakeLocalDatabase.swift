//
//  FakeLocalDatabase.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 02/02/23.
//

import Foundation

enum CustomSQLiteError: Error {

    case databaseError(message: String)
    case queryError(message: String)
}

class FakeLocalDatabase: LocalDatabaseProtocol {

    /// The reads iCloud sync depends on.
    enum SyncRead: CaseIterable {
        case allFavoriteDates
        case allFavoriteTombstones
        case allEpisodeFavoriteDates
        case allEpisodeFavoriteTombstones
        case allEpisodePlayedDates
        case allEpisodePlayedTombstones
        case allEpisodeProgress
        case allEpisodeProgressTombstones
    }

    /// Reads that throw, as when SQLite fails partway through the rows.
    var failingSyncReads = Set<SyncRead>()

    private func throwIfFailing(_ read: SyncRead) throws {
        guard failingSyncReads.contains(read) else { return }
        throw CustomSQLiteError.queryError(message: "disk I/O error")
    }

    var folders = [UserFolder]()
    var contentInsideFolder = [UserFolderContent]()
    var localUpdates = [UpdateEvent]()
    var errorToThrowOnInsertUpdateEvent: CustomSQLiteError? = nil

    var didCallInsertSound = false
    var didCallUpdateSound = false
    var didCallDeleteSound = false
    var didCallSetIsFromServerOnSoundId = false

    var didCallInsertAuthor = false
    var didCallUpdateAuthor = false
    var didCallDeleteAuthor = false

    var didCallInsertSong = false
    var didCallUpdateSong = false
    var didCallDeleteSong = false
    var didCallSetIsFromServerOnSongId = false

    var didCallInsertGenre = false
    var didCallUpdateGenre = false
    var didCallDeleteGenre = false

    var didCallInsertUpdateEvent = false
    var didCallMarkAsSucceeded = false
    var didCallUnsuccessfulUpdates = false

    var didCallInsertSyncLog = false

    var topSharedSounds: [TopChartItem] = []
    var topSharedAuthor: TopAuthorItem?
    var shareDates: [Date] = []
    var shareEvents: [PersonalSoundEvent] = []
    var playEvents: [PersonalSoundEvent] = []
    var numberOfTimesInsertUpdateEventWasCalled = 0

    var sounds = [Sound]()
    var songs = [Song]()

    // Content writes by id, and what the content snapshot reads.
    var localContentIdsValue = LocalContentIds()
    var transactionCount = 0
    var insertedUpdateEvents = [UpdateEvent]()
    var insertedSoundIds = [String]()
    var updatedSoundIds = [String]()
    var updatedSounds = [Sound]()
    /// What `update(authorIds:onSoundId:)` wrote, by sound id.
    var authorIdsBySoundId = [String: [String]]()
    var errorToThrowOnUpdateAuthorIds: Error?
    var deletedSoundIds = [String]()
    var soundIdsSetAsFromServer = [String]()
    var insertedAuthorIds = [String]()
    var updatedAuthorIds = [String]()
    var deletedAuthorIds = [String]()
    var insertedSongIds = [String]()
    var updatedSongIds = [String]()
    var deletedSongIds = [String]()
    var songIdsSetAsFromServer = [String]()
    var insertedGenreIds = [String]()
    var updatedGenreIds = [String]()
    var deletedGenreIds = [String]()
    var pendingShareStats = [PendingShareCountStat]()
    var bundleIdLogs = [ServerShareBundleIdLog]()
    var markedShareLogIds = [String]()

    var didCallDeletePinnedReaction = false

    // Content

    func content(withIds contentIds: [String]) throws -> [AnyEquatableMedoContent] {
        []
    }

    // Favorite

    var favoriteDates: [String: Date] = [:]
    var favoriteTombstones: [String: Date] = [:]

    func isFavorite(contentId: String) throws -> Bool {
        favoriteDates[contentId] != nil
    }

    func insert(favorite newFavorite: Favorite) throws {
        favoriteDates[newFavorite.contentId] = newFavorite.dateAdded
    }

    func favorites() throws -> [Favorite] {
        favoriteDates.map { Favorite(contentId: $0.key, dateAdded: $0.value) }
    }

    func deleteFavorite(withId contentId: String) throws {
        favoriteDates.removeValue(forKey: contentId)
    }

    func allFavoriteDates() throws -> [String: Date] {
        try throwIfFailing(.allFavoriteDates)
        return favoriteDates
    }
    func upsertFavorite(contentId: String, dateAdded: Date) throws {
        favoriteDates[contentId] = dateAdded
    }
    func allFavoriteTombstones() throws -> [String: Date] {
        try throwIfFailing(.allFavoriteTombstones)
        return favoriteTombstones
    }
    func upsertFavoriteTombstone(contentId: String, unfavoritedAt: Date) throws {
        favoriteTombstones[contentId] = unfavoritedAt
    }
    func deleteFavoriteTombstone(contentId: String) throws {
        favoriteTombstones.removeValue(forKey: contentId)
    }
    func deleteFavoriteTombstones(olderThan date: Date) throws {
        favoriteTombstones = favoriteTombstones.filter { $0.value >= date }
    }

    // Sound

    func insert(sound newSound: Sound) throws {
        didCallInsertSound = true
        if sounds.contains(where: { $0.id == newSound.id }) {
            throw CustomSQLiteError.databaseError(message: "A operação não pôde ser concluída. (SQLite.Result erro 0.)")
        }
        insertedSoundIds.append(newSound.id)
    }

    func update(sound updatedSound: Sound) throws {
        didCallUpdateSound = true
        updatedSoundIds.append(updatedSound.id)
        updatedSounds.append(updatedSound)
    }

    func update(authorIds: [String], onSoundId soundId: String) throws {
        if let errorToThrowOnUpdateAuthorIds { throw errorToThrowOnUpdateAuthorIds }
        authorIdsBySoundId[soundId] = authorIds
    }

    func delete(soundId: String) throws {
        didCallDeleteSound = true
        deletedSoundIds.append(soundId)
    }

    func setIsFromServer(to value: Bool, onSoundId soundId: String) throws {
        didCallSetIsFromServerOnSoundId = true
        soundIdsSetAsFromServer.append(soundId)
    }

    func sounds(withIds soundIds: [String]) throws -> [Sound] {
        sounds.filter { soundIds.contains($0.id) }
    }

    func sounds(allowSensitive: Bool) throws -> [Sound] {
        allowSensitive ? sounds : sounds.filter { !$0.isOffensive }
    }

    func contentExists(withId contentId: String) throws -> Bool {
        sounds.contains(where: { $0.id == contentId })
    }

    func sounds(matchingDescription searchText: String) throws -> [Sound] {
        []
    }

    // Author

    func allAuthors() throws -> [Author] {
        []
    }

    func insert(author newAuthor: Author) throws {
        didCallInsertAuthor = true
        insertedAuthorIds.append(newAuthor.id)
    }

    func update(author updatedAuthor: Author) throws {
        didCallUpdateAuthor = true
        updatedAuthorIds.append(updatedAuthor.id)
    }

    func delete(authorId: String) throws {
        didCallDeleteAuthor = true
        deletedAuthorIds.append(authorId)
    }

    func author(withId authorId: String) throws -> Author? {
        nil
    }

    // UserFolder

    func allFolders() throws -> [UserFolder] {
        folders
    }

    func contentsInside(userFolder userFolderId: String) throws -> [UserFolderContent] {
        contentInsideFolder.filter { $0.userFolderId == userFolderId }
    }

    func contentExistsInsideUserFolder(withId folderId: String, contentId: String) throws -> Bool {
        contentInsideFolder.contains(where: { $0.contentId == contentId })
    }

    func insert(contentId: String, intoUserFolder userFolderId: String) throws {
        contentInsideFolder.append(UserFolderContent(userFolderId: userFolderId, contentId: contentId))
    }

    func contentIdsInside(userFolder userFolderId: String) throws -> [String] {
        contentInsideFolder.compactMap {
            guard $0.userFolderId == userFolderId else { return nil }
            return $0.contentId
        }
    }

    func folderHashes() throws -> [String: String] {
        Dictionary(uniqueKeysWithValues: folders.map { ($0.id, $0.changeHash ?? "") })
    }

    func folders(withIds folderIds: [String]) throws -> [UserFolder] {
        folders.filter { folderIds.contains($0.id) }
    }

    func update(userSortPreference: Int, forFolderId userFolderId: String) throws {
        //
    }

    func insert(_ userFolder: UserFolder) throws {
        folders.append(userFolder)
    }

    func update(_ userFolder: UserFolder) throws {
        if let index = folders.firstIndex(where: { $0.id == userFolder.id }) {
            folders[index] = userFolder
        }
    }

    func deleteUserFolder(withId folderId: String) throws {
        folders.removeAll { $0.id == folderId }
        contentInsideFolder.removeAll { $0.userFolderId == folderId }
    }

    func deleteUserContentFromFolder(withId folderId: String, contentId: String) throws {
        contentInsideFolder.removeAll { $0.userFolderId == folderId && $0.contentId == contentId }
    }

    // Song

    func insert(song newSong: Song) throws {
        didCallInsertSong = true
        insertedSongIds.append(newSong.id)
    }

    func update(song updatedSong: Song) throws {
        didCallUpdateSong = true
        updatedSongIds.append(updatedSong.id)
    }

    func delete(songId: String) throws {
        didCallDeleteSong = true
        deletedSongIds.append(songId)
    }

    func setIsFromServer(to value: Bool, onSongId songId: String) throws {
        didCallSetIsFromServerOnSongId = true
        songIdsSetAsFromServer.append(songId)
    }

    func songs(withIds songIds: [String]) throws -> [Song] {
        songs.filter { songIds.contains($0.id) }
    }

    func songs(allowSensitive: Bool) throws -> [Song] {
        allowSensitive ? songs : songs.filter { !$0.isOffensive }
    }

    // MusicGenre

    func insert(genre newGenre: MusicGenre) throws {
        didCallInsertGenre = true
        insertedGenreIds.append(newGenre.id)
    }

    func update(genre updatedGenre: MusicGenre) throws {
        didCallUpdateGenre = true
        updatedGenreIds.append(updatedGenre.id)
    }

    func delete(genreId: String) throws {
        didCallDeleteGenre = true
        deletedGenreIds.append(genreId)
    }

    func musicGenre(withId genreId: String) throws -> MusicGenre? {
        nil
    }

    // UpdateEvent

    func insert(updateEvent newUpdateEvent: UpdateEvent) throws {
        didCallInsertUpdateEvent = true
        numberOfTimesInsertUpdateEventWasCalled += 1
        if let error = errorToThrowOnInsertUpdateEvent {
            throw error
        }
        insertedUpdateEvents.append(newUpdateEvent)
    }

    func markAsSucceeded(updateEventId: UUID) throws {
        didCallMarkAsSucceeded = true
        for i in stride(from: 0, to: localUpdates.count, by: 1) {
            if localUpdates[i].id == updateEventId {
                localUpdates[i].didSucceed = true
            }
        }
    }

    func unsuccessfulUpdates() throws -> [UpdateEvent] {
        didCallUnsuccessfulUpdates = true
        return localUpdates.filter { $0.didSucceed == false }
    }

    func exists(withId updateEventId: UUID) -> Bool {
        return localUpdates.contains(where: { $0.id == updateEventId })
    }

    func hasDeletionEvent(forContentId contentId: String, after dateTime: String) throws -> Bool {
        localUpdates.contains { $0.contentId == contentId && $0.eventType == .deleted && $0.dateTime > dateTime }
    }

    func dateTimeOfLastUpdate() -> String {
        let dateFormatter = ISO8601DateFormatter()
        let dateArray = localUpdates.compactMap { dateFormatter.date(from: $0.dateTime) }

        if let latestDate = dateArray.max() {
            return dateFormatter.string(from: latestDate)
        } else {
            return "all"
        }
    }

    // ContentSnapshot

    func localContentIds() throws -> LocalContentIds {
        localContentIdsValue
    }

    func performInTransaction(_ block: () throws -> Void) throws {
        transactionCount += 1
        try block()
    }

    // SyncLog

    func insert(syncLog newSyncLog: SyncLog) {
        didCallInsertSyncLog = true
    }

    // Personal Top Chart

    func getTopSoundsSharedByTheUser(_ limit: Int) throws -> [TopChartItem] {
        return topSharedSounds
    }

    // Personal stats in a date range. For the Retrospectiva's totals, shares are kept as
    // dates and the rankings come back for any range with one of them; Seu Mês reads the
    // events.

    func topSoundsSharedByTheUser(in interval: DateInterval, limit: Int) throws -> [TopChartItem] {
        try shareDates(in: interval).isEmpty ? [] : Array(topSharedSounds.prefix(limit))
    }

    func topAuthorSharedByTheUser(in interval: DateInterval) throws -> TopAuthorItem? {
        try shareDates(in: interval).isEmpty ? nil : topSharedAuthor
    }

    func shareDates(in interval: DateInterval) throws -> [Date] {
        shareDates.filter { $0 >= interval.start && $0 < interval.end }
    }

    func sharedSoundsCount(in interval: DateInterval) -> Int {
        ((try? shareDates(in: interval)) ?? []).isEmpty ? 0 : topSharedSounds.count
    }

    func soundShareEvents(in interval: DateInterval) throws -> [PersonalSoundEvent] {
        shareEvents.filter { $0.date >= interval.start && $0.date < interval.end }
    }

    func soundPlayEvents(in interval: DateInterval) throws -> [PersonalSoundEvent] {
        playEvents.filter { $0.date >= interval.start && $0.date < interval.end }
    }

    // Pinned Reactions

    var pinnedReactionsStore: [Reaction] = []

    func insert(_ pinnedReaction: Reaction) throws {
        pinnedReactionsStore.append(pinnedReaction)
    }

    func pinnedReactions() throws -> [Reaction] {
        pinnedReactionsStore
    }

    func delete(reactionId: String) throws {
        didCallDeletePinnedReaction = true
        pinnedReactionsStore.removeAll { $0.id == reactionId }
    }

    // Episode Favorite

    var episodeFavorites: [String: Date] = [:]
    var episodeFavoriteTombstones: [String: Date] = [:]

    func allEpisodeFavoriteIDs() throws -> Set<String> { Set(episodeFavorites.keys) }
    func allEpisodeFavoriteDates() throws -> [String: Date] {
        try throwIfFailing(.allEpisodeFavoriteDates)
        return episodeFavorites
    }
    func insertEpisodeFavorite(episodeId: String, dateAdded: Date) throws {
        episodeFavorites[episodeId] = dateAdded
    }
    func deleteEpisodeFavorite(episodeId: String) throws {
        episodeFavorites.removeValue(forKey: episodeId)
    }
    func allEpisodeFavoriteTombstones() throws -> [String: Date] {
        try throwIfFailing(.allEpisodeFavoriteTombstones)
        return episodeFavoriteTombstones
    }
    func upsertEpisodeFavoriteTombstone(episodeId: String, unfavoritedAt: Date) throws {
        episodeFavoriteTombstones[episodeId] = unfavoritedAt
    }
    func deleteEpisodeFavoriteTombstone(episodeId: String) throws {
        episodeFavoriteTombstones.removeValue(forKey: episodeId)
    }
    func deleteEpisodeFavoriteTombstones(olderThan date: Date) throws {
        episodeFavoriteTombstones = episodeFavoriteTombstones.filter { $0.value >= date }
    }

    // Episode Played

    var episodePlayed: [String: Date] = [:]
    var episodePlayedTombstones: [String: Date] = [:]

    func allEpisodePlayedIDs() throws -> Set<String> { Set(episodePlayed.keys) }
    func allEpisodePlayedDates() throws -> [String: Date] {
        try throwIfFailing(.allEpisodePlayedDates)
        return episodePlayed
    }
    func insertEpisodePlayed(episodeId: String, dateMarked: Date) throws {
        episodePlayed[episodeId] = dateMarked
    }
    func deleteEpisodePlayed(episodeId: String) throws {
        episodePlayed.removeValue(forKey: episodeId)
    }
    func allEpisodePlayedTombstones() throws -> [String: Date] {
        try throwIfFailing(.allEpisodePlayedTombstones)
        return episodePlayedTombstones
    }
    func upsertEpisodePlayedTombstone(episodeId: String, unmarkedAt: Date) throws {
        episodePlayedTombstones[episodeId] = unmarkedAt
    }
    func deleteEpisodePlayedTombstone(episodeId: String) throws {
        episodePlayedTombstones.removeValue(forKey: episodeId)
    }
    func deleteEpisodePlayedTombstones(olderThan date: Date) throws {
        episodePlayedTombstones = episodePlayedTombstones.filter { $0.value >= date }
    }

    // Episode Progress

    var episodeProgress: [String: (currentTime: Double, duration: Double, updatedAt: Date)] = [:]
    var episodeProgressTombstones: [String: Date] = [:]

    func allEpisodeProgress() throws -> [String: (currentTime: Double, duration: Double, updatedAt: Date)] {
        try throwIfFailing(.allEpisodeProgress)
        return episodeProgress
    }
    func upsertEpisodeProgress(episodeId: String, currentTime: Double, duration: Double, updatedAt: Date) throws {
        episodeProgress[episodeId] = (currentTime, duration, updatedAt)
    }
    func deleteEpisodeProgress(episodeId: String) throws {
        episodeProgress.removeValue(forKey: episodeId)
    }
    func allEpisodeProgressTombstones() throws -> [String: Date] {
        try throwIfFailing(.allEpisodeProgressTombstones)
        return episodeProgressTombstones
    }
    func upsertEpisodeProgressTombstone(episodeId: String, clearedAt: Date) throws {
        episodeProgressTombstones[episodeId] = clearedAt
    }
    func deleteEpisodeProgressTombstone(episodeId: String) throws {
        episodeProgressTombstones.removeValue(forKey: episodeId)
    }
    func deleteEpisodeProgressTombstones(olderThan date: Date) throws {
        episodeProgressTombstones = episodeProgressTombstones.filter { $0.value >= date }
    }

    // Podcast Episode Cache

    var podcastEpisodes: [PodcastEpisode] = []

    func allPodcastEpisodes() throws -> [PodcastEpisode] { podcastEpisodes }
    func podcastEpisode(id: String) throws -> PodcastEpisode? {
        podcastEpisodes.first { $0.id == id }
    }
    func upsertPodcastEpisodes(_ episodes: [PodcastEpisode]) throws {
        for episode in episodes {
            if let index = podcastEpisodes.firstIndex(where: { $0.id == episode.id }) {
                podcastEpisodes[index] = episode
            } else {
                podcastEpisodes.append(episode)
            }
        }
    }

    // Episode Bookmark

    var bookmarks: [EpisodeBookmark] = []

    func allBookmarks(forEpisodeId episodeId: String) throws -> [EpisodeBookmark] {
        bookmarks.filter { $0.episodeId == episodeId }
    }
    func allBookmarkedEpisodeIDs() throws -> Set<String> {
        Set(bookmarks.map { $0.episodeId })
    }
    func allBookmarkDates() throws -> [Date] {
        bookmarks.map { $0.createdAt }
    }
    func insertBookmark(_ bookmark: EpisodeBookmark) throws {
        bookmarks.append(bookmark)
    }
    func updateBookmark(_ bookmark: EpisodeBookmark) throws {
        if let index = bookmarks.firstIndex(where: { $0.id == bookmark.id }) {
            bookmarks[index] = bookmark
        }
    }
    func deleteBookmark(id: String) throws {
        bookmarks.removeAll { $0.id == id }
    }

    // Episode Listen Log

    var episodeListenLogs: [EpisodeListenLog] = []

    func insertEpisodeListenLog(_ log: EpisodeListenLog) throws {
        episodeListenLogs.append(log)
    }

    func allEpisodeListenLogs() throws -> [EpisodeListenLog] {
        episodeListenLogs
    }

    func episodeListenLogs(forEpisodeId episodeId: String) throws -> [EpisodeListenLog] {
        episodeListenLogs.filter { $0.episodeId == episodeId }
    }

    func allListenDates() throws -> [Date] {
        episodeListenLogs.map(\.startedAt)
    }

    func deleteAllEpisodeListenLogs() throws {
        episodeListenLogs.removeAll()
    }

    func markAllUserShareLogsAsSentToServer() throws {
        //
    }

    func pendingShareStatsNotSentToServer() throws -> [PendingShareCountStat] {
        pendingShareStats
    }

    func getUniqueBundleIdsThatWereSharedTo() throws -> [ServerShareBundleIdLog] {
        bundleIdLogs
    }

    func markUserShareLogsAsSent(logIds: [String]) throws {
        markedShareLogIds.append(contentsOf: logIds)
    }

    func clearAudienceSharingStatisticTable() throws {
        //
    }

    // MARK: - User Play Log

    var playLogs = [UserPlayLog]()
    var shouldFailMarkingPlayLogsAsSent = false

    func insert(userPlayLog newLog: UserPlayLog) throws {
        playLogs.append(newLog)
    }

    func pendingPlayLogsNotSentToServer(limit: Int) throws -> [UserPlayLog] {
        Array(
            playLogs
                .filter { !$0.sentToServer }
                .sorted { $0.dateTime < $1.dateTime }
                .prefix(limit)
        )
    }

    func markUserPlayLogsAsSent(logIds: [String]) throws {
        if shouldFailMarkingPlayLogsAsSent {
            throw NSError(domain: "FakeLocalDatabase", code: 1)
        }
        let ids = Set(logIds)
        for index in playLogs.indices where ids.contains(playLogs[index].id) {
            playLogs[index].sentToServer = true
        }
    }

    // MARK: - Profile

    var earliestActivity: Date?

    func earliestActivityDate() throws -> Date? {
        earliestActivity
    }

    // MARK: - Game Result

    var gameResults = [GameResult]()

    func insert(gameResult result: GameResult) throws {
        gameResults.append(result)
    }

    func gameResults(forKind gameKind: String) throws -> [GameResult] {
        gameResults
            .filter { $0.gameKind == gameKind }
            .sorted { $0.finishedAt > $1.finishedAt }
    }
}

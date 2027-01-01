import Foundation
import SQLite
import SQLiteMigrationManager

internal protocol LocalDatabaseProtocol {

    // Content
    func content(withIds contentIds: [String]) throws -> [AnyEquatableMedoContent]
    func contentExists(withId contentId: String) throws -> Bool

    // Favorite
    func isFavorite(contentId: String) throws -> Bool
    func insert(favorite newFavorite: Favorite) throws
    func favorites() throws -> [Favorite]
    func deleteFavorite(withId contentId: String) throws
    func allFavoriteDates() throws -> [String: Date]
    func upsertFavorite(contentId: String, dateAdded: Date) throws
    func allFavoriteTombstones() throws -> [String: Date]
    func upsertFavoriteTombstone(contentId: String, unfavoritedAt: Date) throws
    func deleteFavoriteTombstone(contentId: String) throws
    func deleteFavoriteTombstones(olderThan date: Date) throws

    // Sound
    func insert(sound newSound: Sound) throws
    /// Keeps the stored `authorIds` when `updatedSound` has none.
    func update(sound updatedSound: Sound) throws
    func update(authorIds: [String], onSoundId soundId: String) throws
    func delete(soundId: String) throws
    func setIsFromServer(to value: Bool, onSoundId soundId: String) throws
    func sounds(matchingDescription searchText: String) throws -> [Sound]
    func sounds(withIds soundIds: [String]) throws -> [Sound]
    func sounds(allowSensitive: Bool) throws -> [Sound]

    // Author
    func allAuthors() throws -> [Author]
    func insert(author newAuthor: Author) throws
    func update(author updatedAuthor: Author) throws
    func delete(authorId: String) throws
    func author(withId authorId: String) throws -> Author?

    // UserFolder
    func allFolders() throws -> [UserFolder]
    func contentsInside(userFolder userFolderId: String) throws -> [UserFolderContent]
    func contentExistsInsideUserFolder(withId folderId: String, contentId: String) throws -> Bool
    func insert(contentId: String, intoUserFolder userFolderId: String) throws
    func contentIdsInside(userFolder userFolderId: String) throws -> [String]
    func folderHashes() throws -> [String: String]
    func folders(withIds folderIds: [String]) throws -> [UserFolder]
    func update(userSortPreference: Int, forFolderId userFolderId: String) throws
    func insert(_ userFolder: UserFolder) throws
    func update(_ userFolder: UserFolder) throws
    func deleteUserFolder(withId folderId: String) throws
    func deleteUserContentFromFolder(withId folderId: String, contentId: String) throws

    // Song
    func insert(song newSong: Song) throws
    func update(song updatedSong: Song) throws
    func delete(songId: String) throws
    func setIsFromServer(to value: Bool, onSongId songId: String) throws
    func songs(withIds songIds: [String]) throws -> [Song]
    func songs(allowSensitive: Bool) throws -> [Song]

    // MusicGenre
    func insert(genre newGenre: MusicGenre) throws
    func update(genre updatedGenre: MusicGenre) throws
    func delete(genreId: String) throws
    func musicGenre(withId genreId: String) throws -> MusicGenre?

    // UpdateEvent
    func insert(updateEvent newUpdateEvent: UpdateEvent) throws
    func markAsSucceeded(updateEventId: UUID) throws
    func unsuccessfulUpdates() throws -> [UpdateEvent]
    func exists(withId updateEventId: UUID) throws -> Bool
    func dateTimeOfLastUpdate() -> String

    // ContentSnapshot
    func localContentIds() throws -> LocalContentIds
    /// Runs `block` in one SQLite transaction: thousands of writes take a fraction of a second
    /// instead of one disk sync each, and a failure leaves nothing half applied.
    func performInTransaction(_ block: () throws -> Void) throws
    func hasDeletionEvent(forContentId contentId: String, after dateTime: String) throws -> Bool

    // SyncLog
    func insert(syncLog newSyncLog: SyncLog)

    // Personal Top Chart
    func getTopSoundsSharedByTheUser(_ limit: Int) throws -> [TopChartItem]

    // Personal stats in a date range (Seu Mês, Retrospectiva)
    func topSoundsSharedByTheUser(in interval: DateInterval, limit: Int) throws -> [TopChartItem]
    func topAuthorSharedByTheUser(in interval: DateInterval) throws -> TopAuthorItem?
    func shareDates(in interval: DateInterval) throws -> [Date]
    func sharedSoundsCount(in interval: DateInterval) -> Int
    func soundShareEvents(in interval: DateInterval) throws -> [PersonalSoundEvent]
    func soundPlayEvents(in interval: DateInterval) throws -> [PersonalSoundEvent]

    // Pinned Reactions
    func insert(_ pinnedReaction: Reaction) throws
    func pinnedReactions() throws -> [Reaction]
    func delete(reactionId: String) throws

    // Episode Favorite
    func allEpisodeFavoriteIDs() throws -> Set<String>
    func allEpisodeFavoriteDates() throws -> [String: Date]
    func insertEpisodeFavorite(episodeId: String, dateAdded: Date) throws
    func deleteEpisodeFavorite(episodeId: String) throws
    func allEpisodeFavoriteTombstones() throws -> [String: Date]
    func upsertEpisodeFavoriteTombstone(episodeId: String, unfavoritedAt: Date) throws
    func deleteEpisodeFavoriteTombstone(episodeId: String) throws
    func deleteEpisodeFavoriteTombstones(olderThan date: Date) throws

    // Episode Played
    func allEpisodePlayedIDs() throws -> Set<String>
    func allEpisodePlayedDates() throws -> [String: Date]
    func insertEpisodePlayed(episodeId: String, dateMarked: Date) throws
    func deleteEpisodePlayed(episodeId: String) throws
    func allEpisodePlayedTombstones() throws -> [String: Date]
    func upsertEpisodePlayedTombstone(episodeId: String, unmarkedAt: Date) throws
    func deleteEpisodePlayedTombstone(episodeId: String) throws
    func deleteEpisodePlayedTombstones(olderThan date: Date) throws

    // Episode Progress
    func allEpisodeProgress() throws -> [String: (currentTime: Double, duration: Double, updatedAt: Date)]
    func upsertEpisodeProgress(episodeId: String, currentTime: Double, duration: Double, updatedAt: Date) throws
    func deleteEpisodeProgress(episodeId: String) throws
    func allEpisodeProgressTombstones() throws -> [String: Date]
    func upsertEpisodeProgressTombstone(episodeId: String, clearedAt: Date) throws
    func deleteEpisodeProgressTombstone(episodeId: String) throws
    func deleteEpisodeProgressTombstones(olderThan date: Date) throws

    // Episode Bookmark
    func allBookmarks(forEpisodeId episodeId: String) throws -> [EpisodeBookmark]
    func allBookmarkedEpisodeIDs() throws -> Set<String>
    func allBookmarkDates() throws -> [Date]
    func insertBookmark(_ bookmark: EpisodeBookmark) throws
    func updateBookmark(_ bookmark: EpisodeBookmark) throws
    func deleteBookmark(id: String) throws

    // Podcast Episode Cache
    func allPodcastEpisodes() throws -> [PodcastEpisode]
    func podcastEpisode(id: String) throws -> PodcastEpisode?
    func upsertPodcastEpisodes(_ episodes: [PodcastEpisode]) throws

    // Episode Listen Log
    func insertEpisodeListenLog(_ log: EpisodeListenLog) throws
    func allEpisodeListenLogs() throws -> [EpisodeListenLog]
    func episodeListenLogs(forEpisodeId episodeId: String) throws -> [EpisodeListenLog]
    func allListenDates() throws -> [Date]
    func deleteAllEpisodeListenLogs() throws

    func pendingShareStatsNotSentToServer() throws -> [PendingShareCountStat]
    func getUniqueBundleIdsThatWereSharedTo() throws -> [ServerShareBundleIdLog]
    func markUserShareLogsAsSent(logIds: [String]) throws
    func markAllUserShareLogsAsSentToServer() throws
    func clearAudienceSharingStatisticTable() throws

    // User Play Log
    func insert(userPlayLog newLog: UserPlayLog) throws
    func pendingPlayLogsNotSentToServer(limit: Int) throws -> [UserPlayLog]
    func markUserPlayLogsAsSent(logIds: [String]) throws

    // Profile
    func earliestActivityDate() throws -> Date?

    // Game Result
    func insert(gameResult result: GameResult) throws
    func gameResults(forKind gameKind: String) throws -> [GameResult]
}

extension LocalDatabaseProtocol {

    func insertEpisodeFavorite(episodeId: String) throws {
        try insertEpisodeFavorite(episodeId: episodeId, dateAdded: Date())
    }

    func insertEpisodePlayed(episodeId: String) throws {
        try insertEpisodePlayed(episodeId: episodeId, dateMarked: Date())
    }

    func upsertEpisodeProgress(episodeId: String, currentTime: Double, duration: Double) throws {
        try upsertEpisodeProgress(episodeId: episodeId, currentTime: currentTime, duration: duration, updatedAt: Date())
    }
}

class LocalDatabase: LocalDatabaseProtocol {

    var db: Connection
    var migrationManager: SQLiteMigrationManager
    
    var favorite = Table("favorite")
    var favoriteTombstoneTable = Table("favoriteTombstone")
    var userShareLog = Table("userShareLog")
    var audienceSharingStatistic = Table("audienceSharingStatistic")
    var networkCallLog = Table("networkCallLog")
    var userFolder = Table("userFolder")
    var userFolderContent = Table("userFolderContent")
    var soundTable = Table("sound")
    var author = Table("author")
    var updateEventTable = Table("updateEvent")
    var syncLogTable = Table("syncLog")
    let songTable = Table("song")
    var musicGenreTable = Table("musicGenre")
    var pinnedReactionTable = Table("pinnedReaction")
    var episodeFavoriteTable = Table("episodeFavorite")
    var episodePlayedTable = Table("episodePlayed")
    var episodeProgressTable = Table("episodeProgress")
    var episodePlayedTombstoneTable = Table("episodePlayedTombstone")
    var episodeFavoriteTombstoneTable = Table("episodeFavoriteTombstone")
    var episodeProgressTombstoneTable = Table("episodeProgressTombstone")
    var podcastEpisodeTable = Table("podcastEpisode")
    var episodeBookmarkTable = Table("episodeBookmark")
    var episodeListenLogTable = Table("episodeListenLog")
    var userPlayLogTable = Table("userPlayLog")
    var gameResultTable = Table("gameResult")

    static let shared = LocalDatabase()
    
    // MARK: - Setup
    
    /// Tests pass ":memory:" to stay away from the app's own database.
    init(filepath: String = LocalDatabase.databaseFilepath()) {
        do {
            db = try Connection(filepath)
        } catch {
            fatalError(error.localizedDescription)
        }

        self.migrationManager = SQLiteMigrationManager(db: self.db, migrations: LocalDatabase.migrations())
    }
    
    func migrateIfNeeded() throws {
        if !migrationManager.hasMigrationsTable() {
            try migrationManager.createMigrationsTable()
        }

        if migrationManager.needsMigration() {
            try migrationManager.migrateDatabase()
        }
    }

}

extension LocalDatabase {

    static func databaseFilepath() -> String {
        let path = NSSearchPathForDirectoriesInDomains(
            .documentDirectory, .userDomainMask, true
        ).first!
        return "\(path)/medo_db.sqlite3"
    }

    static func migrations() -> [Migration] {
        return [
            InitialMigration(),
            AddNetworkCallLogTable(),
            AddUserFolderTables(),
            RemoveFavoriteLogTable(),
            AddAudienceSharingStatisticTable(),
            AddRankingTypeToAudienceSharingStatisticTable(),
            AddDateAndVersionToUserFolderTables(),
            AddSyncTables(),
            AddSongAndMusicGenreTables(),
            AddExternalLinksFieldToAuthorTable(),
            AddChangeHashFieldToUserFolderTable(),
            AddPinnedReactionTable(),
            AddEpisodeStateTables(),
            AddPodcastEpisodeTable(),
            AddEpisodeBookmarkTable(),
            AddEpisodeListenLogTable(),
            CleanUpSlashEpisodeId(),
            AddUserPlayLogTable(),
            AddEpisodeSyncTombstoneTables(),
            AddEpisodeFavoriteTombstoneTable(),
            AddFavoriteTombstoneTable(),
            AddGameResultTable(),
            AddFeaturedRankFieldToAuthorTable(),
            AddAuthorIdsFieldToSoundTable()
        ]
    }

    var needsMigration: Bool {
        return migrationManager.needsMigration()
    }
}

extension LocalDatabase: CustomStringConvertible {

    var description: String {
        return "Database:\n" +
        "url: \(LocalDatabase.databaseFilepath())\n" +
        "migration state:\n" +
        "  hasMigrationsTable() \(migrationManager.hasMigrationsTable())\n" +
        "  currentVersion()     \(migrationManager.currentVersion())\n" +
        "  originVersion()      \(migrationManager.originVersion())\n" +
        "  appliedVersions()    \(migrationManager.appliedVersions())\n" +
        "  pendingMigrations()  \(migrationManager.pendingMigrations())\n" +
        "  needsMigration()     \(migrationManager.needsMigration())"
    }

}

// MARK: - Date Parsing

private let localDatabaseDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    return formatter
}()

extension LocalDatabase {

    func parseLocalDatabaseDate(_ value: String?) -> Date? {
        guard let value else { return nil }
        return localDatabaseDateFormatter.date(from: value)
    }
}

enum LocalDatabaseError: Error {

    case favoriteNotFound
    case folderNotFound
    case folderContentNotFound
    case internalError
    case authorNotFound
    case songNotFound
    case musicGenreNotFound
    case pinnedReactionNotFound
    case episodeProgressNotFound
}

extension LocalDatabaseError: LocalizedError {

    public var errorDescription: String? {
        switch self {
        case .favoriteNotFound:
            return NSLocalizedString("O Favorito solicitado não foi encontrado no banco de dados.", comment: "Favorito Não Encontrado")
        case .folderNotFound:
            return NSLocalizedString("A Pasta solicitada não foi encontrada no banco de dados.", comment: "Pasta Não Encontrada")
        case .folderContentNotFound:
            return NSLocalizedString("O Conteúdo de Pasta solicitado não foi encontrado no banco de dados.", comment: "Conteúdo de Pasta Não Encontrado")
        case .internalError:
            return NSLocalizedString("Ocorreu um erro interno.", comment: "Erro Interno")
        case .authorNotFound:
            return NSLocalizedString("O Autor solicitado não foi encontrado no banco de dados.", comment: "Autor Não Encontrado")
        case .songNotFound:
            return NSLocalizedString("A Música solicitada não foi encontrada no bando de dados.", comment: "")
        case .musicGenreNotFound:
            return NSLocalizedString("O Gênero Musical solicitado não foi encontrado no banco de dados.", comment: "")
        case .pinnedReactionNotFound:
            return NSLocalizedString("A Reação Fixada solicitada não foi encontrada no banco de dados.", comment: "")
        case .episodeProgressNotFound:
            return NSLocalizedString("O progresso do episódio solicitado não foi encontrado no banco de dados.", comment: "")
        }
    }
}

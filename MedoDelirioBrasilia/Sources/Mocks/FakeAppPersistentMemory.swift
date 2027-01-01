//
//  FakeAppPersistentMemory.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 25/05/25.
//

import Foundation

final class FakeAppPersistentMemory: AppPersistentMemoryProtocol {

    var customInstallId: String = ""

    var lastUpdateAttempt: String?
    var allowedContentUpdate: Bool = false

    var folderResearchHashValue: [String: String]? = nil
    var hasSentFolderResearchInfo = false
    var lastFolderResearchSyncDateTimeValue: Date? = nil
    var hasDismissedJoinFolderResearchBanner: Bool? = nil

    func hasAllowedContentUpdate() -> Bool {
        allowedContentUpdate
    }

    func hasAllowedContentUpdate(_ newValue: Bool) {
        allowedContentUpdate = newValue
    }

    func setLastUpdateAttempt(to newValue: String) {
        lastUpdateAttempt = newValue
    }

    var contentSyncCursorValue: String?

    func contentSyncCursor() -> String? {
        contentSyncCursorValue
    }

    func setContentSyncCursor(_ newValue: String) {
        contentSyncCursorValue = newValue
    }

    var hasRefreshedSoundAuthorsValue = false
    var lastSoundAuthorsRefreshAttemptValue: Date?

    func hasRefreshedSoundAuthors() -> Bool {
        hasRefreshedSoundAuthorsValue
    }

    func hasRefreshedSoundAuthors(_ newValue: Bool) {
        hasRefreshedSoundAuthorsValue = newValue
    }

    func lastSoundAuthorsRefreshAttempt() -> Date? {
        lastSoundAuthorsRefreshAttemptValue
    }

    func lastSoundAuthorsRefreshAttempt(_ date: Date) {
        lastSoundAuthorsRefreshAttemptValue = date
    }
    
    private var internalRecentSearches: [String] = []

    func folderResearchHashes() -> [String : String]? {
        return folderResearchHashValue
    }
    
    func folderResearchHashes(_ hashes: [String : String]) {
        folderResearchHashValue = hashes
    }
    
    func getHasSentFolderResearchInfo() -> Bool {
        return hasSentFolderResearchInfo
    }
    
    func setHasSentFolderResearchInfo(to newValue: Bool) {
        hasSentFolderResearchInfo = newValue
    }
    
    func getHasDismissedJoinFolderResearchBanner() -> Bool? {
        hasDismissedJoinFolderResearchBanner
    }
    
    func lastFolderResearchSyncDateTime() -> Date? {
        lastFolderResearchSyncDateTimeValue
    }
    
    func lastFolderResearchSyncDateTime(_ dateTime: Date) {
        lastFolderResearchSyncDateTimeValue = dateTime
    }
    
    func hasSeenVersion9WhatsNewScreen() -> Bool {
        return false
    }
    
    func hasSeenVersion9WhatsNewScreen(_ newValue: Bool) {
        //
    }

    func saveRecentSearches(_ searchTerms: [String]) {
        internalRecentSearches = searchTerms
    }

    func recentSearches() -> [String]? {
        internalRecentSearches
    }
}

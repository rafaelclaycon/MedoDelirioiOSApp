//
//  FirstFolderSheet+ViewModel.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 31/12/26.
//

import Foundation

/// A folder that isn't saved yet, and the favorites that could go in it.
struct FirstFolderDraft: Identifiable {

    let folder: UserFolder
    let contentIds: [String]
    /// On when the favorites were picked for the folder, off when it's up to the person.
    let startsSelected: Bool

    var id: String { folder.id }
}

extension FirstFolderSheet {

    @MainActor
    @Observable
    final class ViewModel {

        var folder: UserFolder
        var showSavingError = false
        private(set) var selectedIds: Set<String>

        /// In the order Favoritas shows them.
        let options: [AnyEquatableMedoContent]
        let startsSelected: Bool

        private let folderRepository: UserFolderRepositoryProtocol

        init(
            draft: FirstFolderDraft,
            favorites: [AnyEquatableMedoContent],
            folderRepository: UserFolderRepositoryProtocol
        ) {
            let candidateIds = Set(draft.contentIds)
            self.folder = draft.folder
            self.options = favorites.filter { candidateIds.contains($0.id) }
            self.startsSelected = draft.startsSelected
            self.selectedIds = draft.startsSelected ? candidateIds : []
            self.folderRepository = folderRepository
        }

        private var selection: [AnyEquatableMedoContent] {
            options.filter { selectedIds.contains($0.id) }
        }

        var selectedCount: Int {
            selection.count
        }

        var canCreate: Bool {
            selectedCount > 0 && !trimmedName.isEmpty
        }

        var createButtonTitle: String {
            switch selectedCount {
            case 0: "Escolha as Favoritas"
            case 1: "Criar com 1 Favorita"
            default: "Criar com \(selectedCount) Favoritas"
            }
        }

        private var trimmedName: String {
            folder.name.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}

// MARK: - User Actions

extension FirstFolderSheet.ViewModel {

    func onItemTapped(_ id: String) {
        if selectedIds.contains(id) {
            selectedIds.remove(id)
        } else {
            selectedIds.insert(id)
        }
    }

    func onNameChanged() {
        if folder.name.count > Shared.Folders.maxNameLength {
            folder.name = String(folder.name.prefix(Shared.Folders.maxNameLength))
        }
    }

    /// The saved folder, or nil when it couldn't be saved, with an error to show.
    func onCreateSelected() -> UserFolder? {
        guard canCreate else { return nil }
        var newFolder = folder
        newFolder.name = trimmedName

        do {
            try folderRepository.add(newFolder)
            for item in selection {
                try folderRepository.insert(contentId: item.id, intoUserFolder: newFolder.id)
            }
            // Its hash covers what's inside, so it has to be worked out again.
            try folderRepository.update(newFolder)
            return newFolder
        } catch {
            debugPrint(error)
            // Half a folder would be in the way of trying again.
            try? folderRepository.delete(newFolder.id)
            showSavingError = true
            return nil
        }
    }
}

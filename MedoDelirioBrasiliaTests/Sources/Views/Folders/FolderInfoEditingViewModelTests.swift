//
//  FolderInfoEditingViewModelTests.swift
//  MedoDelirioBrasiliaTests
//
//  Created by Rafael Schmitt on 29/12/26.
//

import Testing
@testable import MedoDelirio

@MainActor
struct FolderInfoEditingViewModelTests {

    private func makeSUT(
        folder: UserFolder,
        repository: FakeUserFolderRepository = FakeUserFolderRepository()
    ) -> FolderInfoEditingView.ViewModel {
        FolderInfoEditingView.ViewModel(folder: folder, folderRepository: repository, dismissSheet: {})
    }

    @Test("A blank new folder can't be saved yet")
    func blankFolder() {
        let sut = makeSUT(folder: .newFolder())

        #expect(!sut.isEditing)
        #expect(sut.saveCreateButtonIsDisabled)
    }

    @Test("Every suggestion is ready to save, and saving creates it", arguments: FolderSuggestion.all)
    func suggestionIsCreated(suggestion: FolderSuggestion) {
        let repository = FakeUserFolderRepository()
        let sut = makeSUT(folder: suggestion.makeFolder(), repository: repository)

        #expect(!sut.isEditing)
        #expect(!sut.saveCreateButtonIsDisabled)
        #expect(suggestion.name.count <= 25)
        #expect(FolderColorFactory.getColors().contains { $0.id == suggestion.backgroundColor })

        sut.onSaveSelected()

        #expect(!sut.showAlert)
        #expect(repository.didCallAdd)
        #expect(!repository.didCallUpdate)
    }

    @Test("A saved folder is updated, with or without a hash", arguments: ["abc123", nil])
    func savedFolderIsUpdated(changeHash: String?) {
        let repository = FakeUserFolderRepository()
        var folder = UserFolder.mockA
        folder.changeHash = changeHash
        let sut = makeSUT(folder: folder, repository: repository)

        #expect(sut.isEditing)

        sut.onSaveSelected()

        #expect(repository.didCallUpdate)
        #expect(!repository.didCallAdd)
    }

    @Test("Picking the same suggestion twice makes two different folders")
    func suggestionIdsAreUnique() throws {
        let suggestion = try #require(FolderSuggestion.all.first)

        #expect(suggestion.makeFolder().id != suggestion.makeFolder().id)
    }
}

//
//  StandaloneAuthorsView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 12/04/25.
//

import SwiftUI

struct StandaloneAuthorsView: View {

    let contentRepository: ContentRepositoryProtocol

    @State private var authorSortOption: Int = UserSettings().authorSortOption()
    @State private var authorGridViewModel: AuthorsGrid.ViewModel = AuthorsGrid.ViewModel(
        authorService: AuthorService(database: LocalDatabase.shared),
        userSettings: UserSettings(),
        sortOption: UserSettings().authorSortOption()
    )
    @State private var isCoverFlowOn = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if isCoverFlowOn {
                    AuthorsCoverFlow(
                        viewModel: authorGridViewModel,
                        containerWidth: geometry.size.width,
                        contentRepository: contentRepository
                    )
                } else {
                    ScrollView {
                        AuthorsGrid(
                            viewModel: authorGridViewModel,
                            containerWidth: geometry.size.width
                        )
                        .padding(.horizontal, .spacing(.medium))
                    }
                }
            }
            .navigationTitle(Text("Autores"))
            .coverFlowStage(isActive: isCoverFlowOn)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    CoverFlowToggle(isOn: $isCoverFlowOn, regularSymbol: "square.grid.2x2")
                }

                AuthorToolbarOptionsView(
                    authorSortOption: $authorSortOption,
                    onSortingChangedAction: {
                        authorGridViewModel.onAuthorSortingChangedExternally(authorSortOption)
                    }
                )
            }
        }
    }
}

#Preview {
    StandaloneAuthorsView(contentRepository: FakeContentRepository())
}

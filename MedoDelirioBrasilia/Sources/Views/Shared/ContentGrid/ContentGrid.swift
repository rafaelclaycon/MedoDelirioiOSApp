//
//  ContentGrid.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 13/04/24.
//

import SwiftUI
import UIKit

/// A generic view that displays a list of sounds with customizable states for loading, empty, and error conditions.
///
/// `ContentGrid` supports various customization options, including multi-selection, and conditional UI elements like
/// sound counts, explicit content warnings, and more. It relies on `ContentGridViewModel` to manage its data and state.
///
/// - Parameters:
///   - authorId: The author's ID when `ContentGrid` is inside `AuthorDetailView`. This is used to avoid reopening the same author more than once when a user taps the author's name in `ContentDetailView`.
///   - LoadingView: A view shown when data is loading.
///   - EmptyStateView: A view displayed when there are no sounds to show.
///   - ErrorView: A view displayed when data loading fails.
struct ContentGrid<
    LoadingView: View,
    EmptyStateView: View,
    ErrorView: View
>: View {

    // MARK: - Dependencies

    private var state: LoadingState<[AnyEquatableMedoContent]>
    @State private var viewModel: ContentGridViewModel
    private var toast: Binding<Toast?>
    private let showNewTag: Bool
    private let isFavoritesOnlyView: Bool
    private let authorId: String?
    private let reactionId: String?
    private let containerSize: CGSize
    private let scrollViewProxy: ScrollViewProxy?

    @ViewBuilder private let loadingView: LoadingView
    @ViewBuilder private let emptyStateView: EmptyStateView
    @ViewBuilder private let errorView: ErrorView

    // MARK: - Stored Properties

    @State private var columns: [GridItem] = []
    private let phoneItemSpacing: CGFloat = 9
    private let padItemSpacing: CGFloat = 14
    @State private var showMultiSelectButtons: Bool = false
    @State private var multiSelectButtonsEnabled: Bool = false
    @State private var allSelectedAreFavorites: Bool = false

    // MARK: - Environment

    @Environment(\.sizeCategory) private var sizeCategory
    @Environment(\.horizontalSizeClass) private var hSizeClass
    @Environment(\.push) private var push

    // MARK: - Initializer

    init(
        state: LoadingState<[AnyEquatableMedoContent]>,
        viewModel: ContentGridViewModel,
        toast: Binding<Toast?>,

        showNewTag: Bool = true,
        isFavoritesOnlyView: Bool = false,
        authorId: String? = nil,
        reactionId: String? = nil,
        containerSize: CGSize,
        scrollViewProxy: ScrollViewProxy? = nil,

        loadingView: LoadingView,
        emptyStateView: EmptyStateView,
        errorView: ErrorView
    ) {
        self.state = state
        self.viewModel = viewModel
        self.toast = toast
        self.showNewTag = showNewTag
        self.isFavoritesOnlyView = isFavoritesOnlyView
        self.authorId = authorId
        self.reactionId = reactionId
        self.containerSize = containerSize
        self.scrollViewProxy = scrollViewProxy
        self.loadingView = loadingView
        self.emptyStateView = emptyStateView
        self.errorView = errorView
    }

    // MARK: - View Body

    var body: some View {
        switch state {
        case .loading:
            loadingView

        case .loaded(let loadedContent):
            if loadedContent.isEmpty {
                emptyStateView
            } else {
                LazyVGrid(columns: columns, spacing: hSizeClass != .regular ? phoneItemSpacing : padItemSpacing) {
                    ForEach(loadedContent) { content in
                        ModernContent.Button(
                            content: content,
                            showNewTag: showNewTag,
                            favorites: viewModel.favoritesKeeper,
                            highlighted: viewModel.highlightKeeper,
                            nowPlaying: viewModel.nowPlayingKeeper,
                            selectedItems: viewModel.selectionKeeper,
                            currentContentListMode: viewModel.currentListMode
                        )
                        .contentShape(
                            [.contextMenuPreview, .dragPreview],
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .onTapGesture {
                            viewModel.onContentSelected(content, loadedContent: loadedContent)
                        }
                        .draggable(viewModel.playable.dragItem(for: content))
                        .shareSheet(request: viewModel.playable.shareRequest(for: content.id))
                        .contextMenu {
                            if viewModel.currentListMode.wrappedValue != .selection {
                                contextMenuOptionsView(
                                    content: content,
                                    menuOptions: viewModel.menuOptions,
                                    favorites: viewModel.favoritesKeeper,
                                    loadedContent: loadedContent
                                )
                            }
                        } preview: {
                            ModernContent.MenuPreview(
                                content: content,
                                isFavorite: viewModel.favoritesKeeper.contains(content.id)
                            )
                        }
                        // Keeps a highlighted button above its neighbors while it grows.
                        .zIndex(viewModel.highlightKeeper.contains(content.id) ? 1 : 0)
                        // Seen when it leaves Favorites or a folder, as the others close the gap.
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                // Grid-specific alerts (folder operations). Uses the
                // title/isPresented/actions/message form, not the older
                // isPresented-returning-Alert(...) form it deprecated — that form
                // stopped presenting reliably on iOS 26, the same regression already
                // hit and fixed for tab-bar visibility elsewhere in this app.
                .alert(
                    viewModel.alertTitle,
                    isPresented: $viewModel.showAlert,
                    actions: {
                        switch viewModel.alertType {
                        case .issueExportingManySounds, .issueRemovingContentFromFolder:
                            Button("OK") {}

                        case .removeSingleContent:
                            Button("Remover", role: .destructive) {
                                viewModel.onRemoveSingleContentSelected()
                            }
                            Button("Cancelar", role: .cancel) {}

                        case .removeMultipleContent:
                            Button("Remover", role: .destructive) {
                                Task { await viewModel.onRemoveMultipleContentSelected() }
                            }
                            Button("Cancelar", role: .cancel) {}
                        }
                    },
                    message: {
                        Text(viewModel.alertMessage)
                    }
                )
                // Playable content UI (alerts for content not found, sheets for share/detail)
                .playableContentUI(
                    state: viewModel.playable,
                    toast: toast,
                    authorId: authorId,
                    reactionId: reactionId,
                    onAuthorSelected: { author in
                        push(GeneralNavigationDestination.authorDetail(author))
                    },
                    onReactionSelected: { reaction in
                        push(GeneralNavigationDestination.reactionDetail(reaction))
                    }
                )
                .onChange(of: viewModel.activeSheet) {
                    if viewModel.activeSheet != nil {
                        if case .addToFolder = viewModel.activeSheet {
                            // Dismiss keyboard when Add to Folder sheet is presented
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        }
                    }
                }
                .onChange(of: containerSize.width) {
                    updateGridLayout()
                }
                .onChange(of: sizeCategory) {
                    updateGridLayout()
                }
                .onChange(of: viewModel.selectionKeeper.count) {
                    viewModel.onItemSelectionChanged()
                }
                .onChange(of: viewModel.scrollTo) {
                    if !viewModel.scrollTo.isEmpty {
                        withAnimation {
                            scrollViewProxy?.scrollTo(viewModel.scrollTo, anchor: .center)
                        }
                    }
                }
                .onAppear {
                    viewModel.onViewAppeared()
                    updateGridLayout()
                }
            }

        case .error(_):
            errorView
        }
    }

    // MARK: - Subviews

    @MainActor @ViewBuilder
    private func contextMenuOptionsView(
        content: AnyEquatableMedoContent,
        menuOptions: [ContextMenuSection],
        favorites: Set<String>,
        loadedContent: [AnyEquatableMedoContent]
    ) -> some View {
        ForEach(menuOptions, id: \.title) { section in
            Section {
                ForEach(section.options(content)) { option in
                    if option.appliesTo.contains(content.type) {
                        let isFavorite = favorites.contains(content.id)
                        let submenu = option.submenu(content)
                        if submenu.isEmpty {
                            optionRow(
                                option: option,
                                isFavorite: isFavorite,
                                content: content,
                                loadedContent: loadedContent
                            )
                        } else {
                            Menu {
                                ForEach(submenu) { suboption in
                                    optionRow(
                                        option: suboption,
                                        isFavorite: isFavorite,
                                        content: content,
                                        loadedContent: loadedContent
                                    )
                                }
                            } label: {
                                Label(option.title(isFavorite), systemImage: option.symbol(isFavorite))
                            }
                        }
                    }
                }
            }
        }
    }

    @MainActor
    @ViewBuilder
    private func optionRow(
        option: ContextMenuOption,
        isFavorite: Bool,
        content: AnyEquatableMedoContent,
        loadedContent: [AnyEquatableMedoContent]
    ) -> some View {
        let optionTitle = option.title(isFavorite)

        Button {
            option.action(
                viewModel,
                ContextMenuPassthroughData(
                    selectedContent: content,
                    loadedContent: loadedContent,
                    isFavoritesOnlyView: isFavoritesOnlyView
                )
            )
        } label: {
            Label(optionTitle, systemImage: option.symbol(isFavorite))
        }
    }

    // MARK: - Functions

    private func updateGridLayout() {
        columns = GridHelper.adaptableColumns(
            gridWidth: containerSize.width,
            sizeCategory: sizeCategory,
            spacing: hSizeClass != .regular ? phoneItemSpacing : padItemSpacing
        )
    }
}

// MARK: - Preview

#Preview {
    ContentGrid(
        state: .loading,
        viewModel: ContentGridViewModel(
            contentRepository: FakeContentRepository(),
            userFolderRepository: UserFolderRepository(database: LocalDatabase()),
            contentFileManager: ContentFileManager(),
            screen: .mainContentView,
            menuOptions: [.sharingOptions()],
            currentListMode: .constant(.regular),
            toast: .constant(nil),
            floatingOptions: .constant(nil),
            analyticsService: AnalyticsService()
        ),
        toast: .constant(nil),
        containerSize: CGSize(width: 390, height: 1200),
        loadingView: BasicLoadingView(text: "Carregando Conteúdos..."),
        emptyStateView: Text("No Sounds to Display"),
        errorView: Text("Error")
    )
    .padding(.horizontal, .spacing(.medium))
}

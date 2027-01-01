//
//  FirstFolderSheet.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 31/12/26.
//

import SwiftUI

/// Where a first folder gets its name and favorites, before it's created.
struct FirstFolderSheet: View {

    @State private var viewModel: ViewModel

    private let onCreated: (UserFolder) -> Void

    @Environment(\.dismiss) private var dismiss

    init(
        draft: FirstFolderDraft,
        favorites: [AnyEquatableMedoContent],
        folderRepository: UserFolderRepositoryProtocol,
        onCreated: @escaping (UserFolder) -> Void
    ) {
        self._viewModel = State(initialValue: ViewModel(
            draft: draft,
            favorites: favorites,
            folderRepository: folderRepository
        ))
        self.onCreated = onCreated
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    FolderHeader(folder: $viewModel.folder, selectedCount: viewModel.selectedCount)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }

                Section {
                    ForEach(viewModel.options) { item in
                        FavoriteRow(
                            title: item.title,
                            subtitle: item.subtitle,
                            isSelected: viewModel.selectedIds.contains(item.id),
                            action: { viewModel.onItemTapped(item.id) }
                        )
                    }
                } header: {
                    Text(viewModel.startsSelected ? "Suas favoritas que combinam" : "Escolha entre suas favoritas")
                } footer: {
                    Text("Elas continuam nas Favoritas.")
                }
            }
            .onChange(of: viewModel.folder.name) {
                viewModel.onNameChanged()
            }
            .navigationTitle("Nova Pasta")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CloseButton {
                        dismiss()
                    }
                }
            }
            .safeAreaBar(edge: .bottom) {
                Button {
                    guard let folder = viewModel.onCreateSelected() else { return }
                    onCreated(folder)
                    dismiss()
                } label: {
                    Text(viewModel.createButtonTitle)
                        .bold()
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .tint(.accentColor)
                .disabled(!viewModel.canCreate)
                .padding(.horizontal, .spacing(.large))
                .padding(.bottom, .spacing(.xSmall))
            }
            .alert("Não Foi Possível Criar a Pasta", isPresented: $viewModel.showSavingError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Tente novamente. Se o erro persistir, por favor, envie um e-mail para o desenvolvedor.")
            }
        }
    }
}

// MARK: - Subviews

extension FirstFolderSheet {

    private struct FolderHeader: View {

        @Binding var folder: UserFolder
        let selectedCount: Int

        @FocusState private var isNameFocused: Bool

        private static let namePlaceholder = "Nome da pasta"

        var body: some View {
            VStack(spacing: .spacing(.small)) {
                FolderView.FolderIcon(
                    color: folder.backgroundColor.toPastelColor(),
                    emoji: folder.symbol,
                    contentCount: selectedCount,
                    scale: 0.85
                )
                .frame(width: 165)
                .accessibilityHidden(true)

                HStack(spacing: .spacing(.xxSmall)) {
                    // As wide as the name, so the pencil sits right next to it. The field alone
                    // never gets narrower than its placeholder.
                    Text(folder.name.isEmpty ? Self.namePlaceholder : folder.name)
                        .lineLimit(1)
                        .padding(.horizontal, .spacing(.xxxSmall))
                        .hidden()
                        .overlay {
                            TextField(Self.namePlaceholder, text: $folder.name)
                                .multilineTextAlignment(.center)
                                .submitLabel(.done)
                                .focused($isNameFocused)
                        }
                        .font(.title2.bold())
                        // The longest names would no longer fit.
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)

                    Button {
                        isNameFocused = true
                    } label: {
                        Image(systemName: "pencil")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Mudar o nome da pasta")
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private struct FavoriteRow: View {

        let title: String
        let subtitle: String
        let isSelected: Bool
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                HStack(spacing: .spacing(.small)) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .contentTransition(.symbolEffect(.replace))

                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(2)

                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }
}

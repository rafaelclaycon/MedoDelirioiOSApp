//
//  CreateFolderCell.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 26/01/23.
//

import SwiftUI

/// The outline of a folder that doesn't exist yet. Same size and silhouette as `FolderView`,
/// so it lines up with the folders next to it.
struct CreateFolderCell: View {

    /// Matches the scale `FolderView` uses for its icon.
    private let scale: CGFloat = 0.85

    var body: some View {
        VStack(spacing: .spacing(.xSmall)) {
            FolderBackShape(
                tabWidth: 64 * scale,
                tabHeight: 20 * scale,
                hillRun: 30 * scale,
                tabCornerRadius: 16 * scale,
                bodyCornerRadius: 20 * scale
            )
            .stroke(.secondary, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [7, 6]))
            .padding(1)
            .frame(height: 150 * scale)
            .overlay {
                Image(systemName: "plus")
                    .font(.system(size: 34 * scale, weight: .semibold))
                    .foregroundStyle(.secondary)
                    // Centers it on the folder's body, below the tab.
                    .offset(y: 10 * scale)
            }
            .padding(.horizontal, .spacing(.nano))

            Text("Do Zero")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, .spacing(.medium))
        }
        .contentShape(.rect)
    }
}

// MARK: - Preview

#Preview {
    CreateFolderCell()
        .frame(width: 180)
}

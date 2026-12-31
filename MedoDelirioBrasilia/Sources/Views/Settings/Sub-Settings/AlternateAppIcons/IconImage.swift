//
//  IconImage.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 24/08/22.
//

import SwiftUI

/// An app icon drawn as it looks on the Home Screen. Decorative: whoever shows it also
/// shows its name.
struct IconImage: View {

    let icon: Icon
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(
            cornerRadius: Self.cornerRadius(for: size),
            style: .continuous
        )

        Image(decorative: icon.imageNameForInsideTheApp)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(shape)
            .overlay {
                // The Liquid Glass one already has its own lit edge.
                shape.strokeBorder(.gray.opacity(icon == .primary ? 0 : 0.35), lineWidth: 1)
            }
    }

    /// The Home Screen's corner proportion, measured from an Icon Composer export.
    static func cornerRadius(for size: CGFloat) -> CGFloat {
        size * 0.26
    }
}

#Preview {
    IconImage(icon: .odioNojo, size: 80)
}

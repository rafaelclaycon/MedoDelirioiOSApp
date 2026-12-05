//
//  TransFlag.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 05/12/26.
//

import SwiftUI

/// The transgender pride flag: five stripes, blue, pink, white, pink, blue. Drawn rather than an
/// emoji, which some systems show as a white flag with a symbol.
struct TransFlag: View {

    var cornerRadius: CGFloat = 4

    static let blue = Color(red: 91 / 255, green: 206 / 255, blue: 250 / 255)
    static let pink = Color(red: 245 / 255, green: 169 / 255, blue: 184 / 255)

    private let stripes: [Color] = [blue, pink, .white, pink, blue]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(stripes.indices, id: \.self) { index in
                stripes[index]
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(.black.opacity(0.12), lineWidth: 0.5)
        }
        .aspectRatio(5 / 3, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Bandeira trans")
    }
}

#Preview {
    VStack(spacing: 20) {
        TransFlag()
            .frame(width: 40)
        TransFlag(cornerRadius: 10)
            .frame(width: 200)
    }
    .padding()
}

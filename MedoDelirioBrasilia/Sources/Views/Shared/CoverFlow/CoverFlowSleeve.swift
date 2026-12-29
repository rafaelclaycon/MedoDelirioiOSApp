//
//  CoverFlowSleeve.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/12/26.
//

import SwiftUI

/// A made-up cover for something without a picture of its own: its name in large type, over
/// one of the collections' color pairs.
struct CoverFlowSleeve: View {

    let title: String
    var titleDesign: Font.Design = .default
    var header: String?
    var footer: String?
    let tint: EpisodeCollection.Tint

    var body: some View {
        // Everything is relative to the cover, like print on a real one: no Dynamic Type,
        // since the caption below the covers repeats the text.
        GeometryReader { geometry in
            let side = geometry.size.width

            VStack(alignment: .leading, spacing: 0) {
                if let header {
                    Text(header)
                        .font(.system(size: side * 0.042, weight: .heavy))
                        .kerning(side * 0.004)
                        .opacity(0.8)
                }

                Spacer(minLength: side * 0.04)

                Text(title)
                    .font(.system(size: side * 0.115, weight: .bold, design: titleDesign))
                    .minimumScaleFactor(0.45)
                    .lineLimit(6)

                if let footer {
                    Text(footer)
                        .font(.system(size: side * 0.045, weight: .medium))
                        .opacity(0.8)
                        .padding(.top, side * 0.04)
                }
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(tint.light)
            .padding(side * 0.08)
            .frame(width: side, height: geometry.size.height, alignment: .leading)
        }
        .background {
            EpisodeCollectionArtwork(tint: tint, imageURL: nil)
        }
    }
}

extension EpisodeCollection.Tint {

    /// Always the same color for the same id. (`hashValue` changes on every launch.)
    static func sleeve(forID id: String) -> Self {
        let hash = id.utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
        return allCases[Int(hash % UInt32(allCases.count))]
    }
}

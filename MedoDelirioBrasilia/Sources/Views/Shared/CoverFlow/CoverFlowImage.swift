//
//  CoverFlowImage.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 28/12/26.
//

import SwiftUI
import Kingfisher

/// A remote photo filling a cover. Loads it at about the size it's drawn, since a flick goes
/// by dozens of covers and the originals can be huge.
struct CoverFlowImage: View {

    let url: URL?

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        KFImage(url)
            .downsampling(size: CGSize(width: 480, height: 480))
            .scaleFactor(displayScale)
            .cancelOnDisappear(true)
            .fade(duration: 0.2)
            .resizable()
            .scaledToFill()
            // Fills without growing past the cover, whatever the photo's shape.
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .clipped()
    }
}

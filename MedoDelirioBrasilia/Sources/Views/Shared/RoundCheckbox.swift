//
//  RoundCheckbox.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 13/02/23.
//

import SwiftUI

struct RoundCheckbox: View {
    
    @Binding var selected: Bool
    var color: Color = .gray

    @Environment(\.colorScheme) var colorScheme
    
    private let circleSize: CGFloat = 28.0
    
    var body: some View {
        ZStack {
            if selected {
                ZStack {
                    Circle()
                        .fill(.blue)

                    Image(systemName: "checkmark")
                        .foregroundColor(.white)
                        .font(.system(size: 15).bold())
                }
                .frame(width: circleSize, height: circleSize)
                .transition(.scale(scale: 0.4).combined(with: .opacity))
            } else {
                Circle()
                    .stroke(colorScheme == .dark ? .white : color.darkened(by: 0.5), lineWidth: 1.7)
                    .frame(width: circleSize, height: circleSize)
                    .opacity(colorScheme == .dark ? 1.0 : 0.7)
            }
        }
        .animation(.bouncy(duration: 0.3), value: selected)
        .onTapGesture {
            selected.toggle()
        }
    }

}

#Preview {
    VStack(spacing: .spacing(.xLarge)) {
        // Unchecked
        RoundCheckbox(selected: .constant(false))

        // Checked
        RoundCheckbox(selected: .constant(true))
    }
}

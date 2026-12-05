//
//  FollowTheMoneyBannerView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 05/12/26.
//

import SwiftUI

/// Opens the "Siga o dinheiro" campaign against the Harry Potter series' premiere. Shown on
/// Vírgulas while the server allows it, until closed.
struct FollowTheMoneyBannerView: View {

    let openAction: () -> Void
    let dismissAction: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: .spacing(.medium)) {
            Button(action: openAction) {
                HStack(alignment: .center, spacing: .spacing(.medium)) {
                    Text("Seu play em Hogwarts paga o advogado de quem?")
                        .bold()
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)

                    TransFlag()
                        .frame(width: 40)
                        .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Abre a campanha Siga o Dinheiro")

            Button(action: dismissAction) {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.all, .spacing(.xxSmall))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fechar")
        }
        .padding(.horizontal, .spacing(.medium))
        .padding(.vertical, .spacing(.medium))
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "E91E8C"), Color(hex: "F472B6")],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        }
    }
}

#Preview {
    FollowTheMoneyBannerView(openAction: {}, dismissAction: {})
        .padding()
}

//
//  FollowTheMoneyView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 05/12/26.
//

import SwiftUI

/// The "Siga o dinheiro" campaign: how watching the Harry Potter series pays for lawsuits
/// against trans rights, and what to do instead. Speaks to the fan who didn't know about the
/// fund, so it never shames whoever watches or predicts the series will flop.
struct FollowTheMoneyView: View {

    let campaign: FollowTheMoneyCampaign
    var content: FollowTheMoneyContent = .current

    @State private var viewModel = ViewModel()

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    /// The donation ask stays out of the version under review, like every other ask for money,
    /// and out of every version until an organization is chosen.
    private var donationURL: URL? {
        guard
            DonationGate.shared.isAllowed,
            let link = campaign.donationURL,
            let url = URL(string: link)
        else {
            return nil
        }
        return url
    }

    private var organizationName: String? {
        guard let name = campaign.donationOrganization, !name.isEmpty else { return nil }
        return name
    }

    // MARK: - View Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: .spacing(.xxLarge)) {
                    header

                    if let opening = content.opening {
                        openingView(opening)
                    }

                    moneyTrail

                    if let testimonial = content.testimonial {
                        testimonialView(testimonial)
                    }

                    askView

                    if !content.christmasPicks.isEmpty {
                        christmasPicksView
                    }

                    objectionsView
                }
                .padding(.horizontal, .spacing(.large))
                .padding(.bottom, .spacing(.xxLarge))
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar", systemImage: "xmark") {
                        dismiss()
                    }
                }
            }
            .task {
                await viewModel.loadCounts()
            }
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: .spacing(.medium)) {
            TransFlag(cornerRadius: 6)
                .frame(width: 64)

            Text("Siga o dinheiro")
                .font(.largeTitle)
                .bold()

            Text("A série nova de Harry Potter estreia em breve. Antes do play, vale saber pra onde vai uma parte desse dinheiro.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func openingView(_ opening: FollowTheMoneyContent.Opening) -> some View {
        VStack(alignment: .leading, spacing: .spacing(.small)) {
            Text(opening.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(opening.signature)
                .font(.callout)
                .bold()
                .foregroundStyle(.secondary)
        }
    }

    private var moneyTrail: some View {
        VStack(alignment: .leading, spacing: .spacing(.large)) {
            MoneyTrailStep(
                number: 1,
                systemImage: "play.fill",
                title: "Você dá o play",
                text: "Cada visualização da série gera royalties pra J.K. Rowling, dona da obra."
            )
            MoneyTrailStep(
                number: 2,
                systemImage: "sterlingsign",
                title: "Ela reinveste",
                text: "Em 2024, doou £70 mil ao grupo que levou à Suprema Corte britânica o caso sobre a definição legal de \"mulher\". Em 2025, criou um fundo só pra bancar processos desse tipo."
            )
            MoneyTrailStep(
                number: 3,
                systemImage: "building.columns.fill",
                title: "O alvo são pessoas trans",
                text: "Em 2026, ofereceu esse fundo pra custear ações de grupos que a Anistia Internacional do Reino Unido chamou de \"anti-direitos\".",
                isLast: true
            )

            Text("A crítica não é à obra, nem a quem trabalha na série. É sobre pra onde vão os royalties.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func testimonialView(_ testimonial: FollowTheMoneyContent.Testimonial) -> some View {
        VStack(alignment: .leading, spacing: .spacing(.medium)) {
            Text(testimonial.quote)
                .font(.title3)
                .fontDesign(.serif)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: .spacing(.xxxSmall)) {
                Text(testimonial.name)
                    .bold()
                Text(testimonial.description)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.all, .spacing(.large))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(TransFlag.pink.opacity(0.25))
        }
    }

    private var askView: some View {
        VStack(alignment: .leading, spacing: .spacing(.medium)) {
            Text("O pedido")
                .font(.title2)
                .bold()

            Text("A gente não tá pedindo pra você nunca assistir. É só ficar de fora na semana de estreia.")
                .fixedSize(horizontal: false, vertical: true)

            if let donationURL {
                Text("E, se puder, mandar o valor de um mês de HBO Max pra \(organizationName ?? "quem defende pessoas trans no Brasil"). Assim seu dinheiro vai pro outro lado.")
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    viewModel.sendAnalytics("didTapDonate")
                    openURL(donationURL)
                } label: {
                    Label(organizationName.map { "Doar para \($0)" } ?? "Doar", systemImage: "heart.fill")
                        .bold()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, .spacing(.xSmall))
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: "E91E8C"))
            }

            // Stacked: side by side, "Tô fora da estreia" wraps and the two end up uneven.
            VStack(spacing: .spacing(.small)) {
                if donationURL != nil {
                    pledgeButton(.donated, title: "Eu doei")
                }
                pledgeButton(.skippingPremiere, title: "Tô fora da estreia")
            }

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            if let counter = counterText {
                Text(counter)
                    .font(.callout)
                    .bold()
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                    .animation(.default, value: viewModel.counts)
            }
        }
    }

    private var christmasPicksView: some View {
        VStack(alignment: .leading, spacing: .spacing(.medium)) {
            Text("O que ver no Natal")
                .font(.title2)
                .bold()

            ForEach(content.christmasPicks) { pick in
                VStack(alignment: .leading, spacing: .spacing(.xxxSmall)) {
                    Text(pick.title)
                        .bold()
                    Text(pick.detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Text(pick.why)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var objectionsView: some View {
        VStack(alignment: .leading, spacing: .spacing(.medium)) {
            Text("Mas e...")
                .font(.title2)
                .bold()

            Objection(
                question: "Não dá pra separar a obra da autora?",
                answer: "Dava, se ela não estivesse viva e reinvestindo os royalties em processos contra pessoas trans."
            )
            Objection(
                question: "Ela já é bilionária, meu play não muda nada.",
                answer: "Por isso o centro da campanha é a doação. Em vez de tirar um pouquinho de quem já tem muito, seu dinheiro vai inteiro pro outro lado."
            )
            Objection(
                question: "E o elenco, que não tem culpa?",
                answer: "Não tem mesmo. A crítica é sobre pra onde vão os royalties, não sobre quem trabalha na série."
            )
        }
    }

    // MARK: - Pieces

    private func pledgeButton(_ kind: PledgeKind, title: String) -> some View {
        let isPledged = viewModel.isPledged(kind)
        return Button {
            Task { await viewModel.toggle(kind) }
        } label: {
            Label(title, systemImage: isPledged ? "checkmark.circle.fill" : "circle")
                .bold()
                .frame(maxWidth: .infinity)
                .padding(.vertical, .spacing(.xSmall))
        }
        .buttonStyle(.bordered)
        .tint(isPledged ? TransFlag.blue : .secondary)
        .disabled(viewModel.workingKind != nil)
        .accessibilityAddTraits(isPledged ? .isSelected : [])
    }

    /// Hidden until somebody has pressed a button, and while the server hasn't answered.
    private var counterText: String? {
        guard let counts = viewModel.counts, counts.people > 0 else { return nil }
        var text = counts.people == 1 ? "1 pessoa já topou" : "\(counts.people.formatted()) pessoas já toparam"
        if donationURL != nil, counts.donated > 0 {
            text += counts.donated == 1 ? ", 1 já doou" : ", \(counts.donated.formatted()) já doaram"
        }
        return text + "."
    }
}

// MARK: - Subviews

private struct MoneyTrailStep: View {

    let number: Int
    let systemImage: String
    let title: String
    let text: String
    var isLast: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: .spacing(.medium)) {
            Image(systemName: systemImage)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background {
                    Circle()
                        .fill(isLast ? Color(hex: "E91E8C") : TransFlag.blue)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: .spacing(.xxxSmall)) {
                Text(title)
                    .font(.headline)
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Passo \(number). \(title). \(text)")
    }
}

private struct Objection: View {

    let question: String
    let answer: String

    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            Text(answer)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, .spacing(.xSmall))
        } label: {
            Text(question)
                .bold()
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
        }
        // Otherwise the question takes the app's green accent, like a link.
        .tint(.primary)
        .padding(.all, .spacing(.medium))
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        }
    }
}

// MARK: - Preview

#Preview("Com tudo") {
    FollowTheMoneyView(
        campaign: FollowTheMoneyCampaign(show: true, donationURL: "https://example.org", donationOrganization: "ANTRA"),
        content: .sample
    )
}

#Preview("Só o que está pronto") {
    FollowTheMoneyView(
        campaign: FollowTheMoneyCampaign(show: true, donationURL: nil, donationOrganization: nil)
    )
}

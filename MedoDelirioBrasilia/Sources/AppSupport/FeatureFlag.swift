//
//  FeatureFlag.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 17/02/26.
//

import Foundation

enum FeatureFlag: String, CaseIterable {

    case snowLeopard = "featureFlag_snowLeopard"
    case retrospective = "featureFlag_retrospective"
    case alwaysShowEpisodeInvitation = "featureFlag_alwaysShowEpisodeInvitation"
    case followTheMoney = "featureFlag_followTheMoney"

    var displayName: String {
        switch self {
        case .snowLeopard:
            return "Snow Leopard"
        case .retrospective:
            return "Retrospectiva 2026"
        case .alwaysShowEpisodeInvitation:
            return "Convite para Episódios sempre visível"
        case .followTheMoney:
            return "Siga o Dinheiro"
        }
    }

    var description: String {
        switch self {
        case .snowLeopard:
            return "Destaque de episódio popular na tela de sugestões de busca."
        case .retrospective:
            return "Mostra o banner da Retrospectiva no topo de Vírgulas mesmo com o servidor desligado, sem dados no ano ou depois de fechado."
        case .alwaysShowEpisodeInvitation:
            return "Mostra o convite para ouvir um episódio em Vírgulas, Suas Tendências e Seu Mês mesmo para quem já ouviu ou fechou o card."
        case .followTheMoney:
            return "Mostra o banner da campanha Siga o Dinheiro em Vírgulas mesmo com o servidor desligado ou depois de fechado."
        }
    }

    static func isEnabled(_ flag: FeatureFlag) -> Bool {
        UserDefaults.standard.bool(forKey: flag.rawValue)
    }

    static func setEnabled(_ flag: FeatureFlag, to value: Bool) {
        UserDefaults.standard.set(value, forKey: flag.rawValue)
    }
}

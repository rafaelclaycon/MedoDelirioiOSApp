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
    case alwaysShowFirstFolderOffer = "featureFlag_alwaysShowFirstFolderOffer"
    case followTheMoney = "featureFlag_followTheMoney"
    case episodeCollections = "featureFlag_episodeCollections"

    var displayName: String {
        switch self {
        case .snowLeopard:
            return "Snow Leopard"
        case .retrospective:
            return "Retrospectiva 2026"
        case .alwaysShowEpisodeInvitation:
            return "Convite para Episódios sempre visível"
        case .alwaysShowFirstFolderOffer:
            return "Oferta da primeira Pasta sempre visível"
        case .followTheMoney:
            return "Siga o Dinheiro"
        case .episodeCollections:
            return "Coleções de Episódios"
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
        case .alwaysShowFirstFolderOffer:
            return "Mostra em Favoritas a oferta de montar uma Pasta mesmo para quem já tem Pastas, tem poucas favoritas ou fechou o card."
        case .followTheMoney:
            return "Mostra o banner da campanha Siga o Dinheiro em Vírgulas. Desligada, o banner não aparece para ninguém."
        case .episodeCollections:
            return "Mostra o chip Coleções em Episódios e, na tela de um episódio, as coleções de que ele faz parte."
        }
    }

    static func isEnabled(_ flag: FeatureFlag) -> Bool {
        UserDefaults.standard.bool(forKey: flag.rawValue)
    }

    static func setEnabled(_ flag: FeatureFlag, to value: Bool) {
        UserDefaults.standard.set(value, forKey: flag.rawValue)
    }
}

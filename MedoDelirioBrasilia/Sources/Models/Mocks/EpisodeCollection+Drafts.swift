//
//  EpisodeCollection+Drafts.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 18/12/26.
//

import Foundation

extension EpisodeCollection {

    /// The first AI draft of collections, not yet edited. Photos are freely licensed ones from
    /// Wikimedia Commons, loaded from there for now. Stands in for the server until collections
    /// come from the API, like Reactions do.
    static let drafts: [EpisodeCollection] = [
        EpisodeCollection(
            id: "draft-1",
            kind: .gateway,
            title: "Clássicos escolhidos pela casa",
            description: "Episódios marcantes que o próprio podcast escolheu republicar: a reunião ministerial, Pazuello na CPI, o 7 de setembro e mais.",
            episodeIds: ["58157368", "58218276", "58256745", "58267403", "58267405", "58291478", "58319944"],
            tint: .amber,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/6/64/Fachada_do_Pal%C3%A1cio_do_Planalto_-_49727772326.jpg/1280px-Fachada_do_Pal%C3%A1cio_do_Planalto_-_49727772326.jpg"),
            attributionText: "Agência Senado, via Wikimedia Commons (CC BY 2.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:Fachada_do_Pal%C3%A1cio_do_Planalto_-_49727772326.jpg")
        ),
        EpisodeCollection(
            id: "draft-2",
            kind: .arc,
            title: "Moro sai, a reunião vaza",
            description: "De abril a maio de 2020: a saída de Moro, as acusações a Bolsonaro e a divulgação da reunião ministerial de 22 de abril.",
            episodeIds: ["42462728", "42462763", "42462724", "42462735", "42462725", "42462720", "42462747", "42462761", "42462717"],
            tint: .indigo,
            imageURL: URL(string: "https://upload.wikimedia.org/wikipedia/commons/1/10/S%C3%A9rgio_Moro_e_Jair_Bolsonaro_%28cropped%29.jpg"),
            attributionText: "Marcos Corrêa/PR, via Wikimedia Commons (CC BY 2.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:S%C3%A9rgio_Moro_e_Jair_Bolsonaro_(cropped).jpg")
        ),
        EpisodeCollection(
            id: "draft-3",
            kind: .arc,
            title: "Pandemia em números e frases",
            description: "Os marcos da Covid no Brasil, do 'E daí?' aos 700 mil mortos, na ordem em que aconteceram.",
            episodeIds: ["42462774", "42462743", "42462742", "42462739", "42462626", "42916376", "43744207", "43971404", "44279402", "44579279", "45405116", "46967394", "53447875"],
            tint: .teal,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/6/68/16.06.21_Vacina_Shopping_Patteo_%2851252131869%29.jpg/1280px-16.06.21_Vacina_Shopping_Patteo_%2851252131869%29.jpg"),
            attributionText: "Prefeitura de Olinda, via Wikimedia Commons (CC BY 2.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:16.06.21_Vacina_Shopping_Patteo_(51252131869).jpg")
        ),
        EpisodeCollection(
            id: "draft-4",
            kind: .arc,
            title: "CPI da Pandemia",
            description: "Os depoimentos que marcaram a CPI de 2021: Wajngarten, Barra Torres, Pazuello, Covaxin e Prevent Senior.",
            episodeIds: ["44550810", "44781529", "44802397", "44824783", "44960237", "45015779", "45038932", "45503221", "46766856", "46783607"],
            tint: .slate,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/3/35/CPIPANDEMIA_-_presidente%2C_vice-presidente_e_relator.jpg/1280px-CPIPANDEMIA_-_presidente%2C_vice-presidente_e_relator.jpg"),
            attributionText: "Agência Senado, via Wikimedia Commons (CC BY 2.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:CPIPANDEMIA_-_presidente,_vice-presidente_e_relator.jpg")
        ),
        EpisodeCollection(
            id: "draft-5",
            kind: .arc,
            title: "O 7 de setembro de 2021",
            description: "A série sobre as manifestações golpistas de 7 de setembro de 2021, contada em seis partes.",
            episodeIds: ["46439239", "46452760", "46469580", "49553149", "49602393", "50135618"],
            tint: .coral,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/2/27/Protesto_Fortaleza_7_de_Setembro_de_2021.jpg/1280px-Protesto_Fortaleza_7_de_Setembro_de_2021.jpg"),
            attributionText: "Abc1234dbex, via Wikimedia Commons (CC BY-SA 4.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:Protesto_Fortaleza_7_de_Setembro_de_2021.jpg")
        ),
        EpisodeCollection(
            id: "draft-6",
            kind: .arc,
            title: "Eleição de 2022",
            description: "Da entrevista de Bolsonaro no JN à vitória de Lula e aos primeiros movimentos golpistas depois do resultado.",
            episodeIds: ["51012026", "51076266", "51195586", "51433274", "51460816", "51615689", "51701593", "51724832", "51772095", "51948672", "51998053"],
            tint: .brasil,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1f/Brazilian_DRE_voting_machine_for_2022_elections.jpg/960px-Brazilian_DRE_voting_machine_for_2022_elections.jpg"),
            attributionText: "Tribunal Superior Eleitoral, via Wikimedia Commons (domínio público)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:Brazilian_DRE_voting_machine_for_2022_elections.jpg")
        ),
        EpisodeCollection(
            id: "draft-7",
            kind: .arc,
            title: "8 de janeiro",
            description: "O ataque às sedes dos Três Poderes em 2023, a série em quatro partes e o relatório final da CPI.",
            episodeIds: ["52375231", "52419804", "52438536", "52467343", "52490980", "57427059"],
            tint: .red,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f9/Invas%C3%A3o_do_pr%C3%A9dio_do_Congresso_Nacional_%2852616413319%29.jpg/1280px-Invas%C3%A3o_do_pr%C3%A9dio_do_Congresso_Nacional_%2852616413319%29.jpg"),
            attributionText: "Agência Senado, via Wikimedia Commons (CC BY 2.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:Invas%C3%A3o_do_pr%C3%A9dio_do_Congresso_Nacional_(52616413319).jpg")
        ),
        EpisodeCollection(
            id: "draft-8",
            kind: .arc,
            title: "O julgamento do golpe",
            description: "De 2025: a denúncia da PGR, os depoimentos, os interrogatórios e os votos no STF sobre a trama golpista.",
            episodeIds: ["64609365", "65199053", "65323195", "65355020", "66428673", "66501248", "66713263", "66751491", "66840626", "67655454", "67707809", "67828501", "67887147", "68094298", "68187872"],
            tint: .purple,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/1/16/Julgamentos_da_A%C3%A7%C3%A3o_Penal_2668_%282025-09-09_manh%C3%A3%29_54775924277_f65ac008da.jpg/1280px-Julgamentos_da_A%C3%A7%C3%A3o_Penal_2668_%282025-09-09_manh%C3%A3%29_54775924277_f65ac008da.jpg"),
            attributionText: "Luiz Silveira/STF, via Wikimedia Commons",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:Julgamentos_da_A%C3%A7%C3%A3o_Penal_2668_(2025-09-09_manh%C3%A3)_54775924277_f65ac008da.jpg")
        ),
        EpisodeCollection(
            id: "draft-9",
            kind: .arc,
            title: "Eleição de 2026",
            description: "A candidatura de Flávio Bolsonaro, os dois turnos, a vitória de Lula e a fuga para Miami.",
            episodeIds: ["73267402", "73330321", "73535309", "73877805", "74852662", "75632878", "75799066", "75832053", "75913795", "75947155", "76074798", "76093741", "76181501"],
            tint: .brasil,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b0/25.10.2026_-_Lula_%C3%A9_reeleito_Presidente_do_Brasil_-_55612500374.jpg/1280px-25.10.2026_-_Lula_%C3%A9_reeleito_Presidente_do_Brasil_-_55612500374.jpg"),
            attributionText: "Ricardo Stuckert, via Wikimedia Commons (CC BY-SA 4.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:25.10.2026_-_Lula_%C3%A9_reeleito_Presidente_do_Brasil_-_55612500374.jpg")
        ),
        EpisodeCollection(
            id: "draft-10",
            kind: .format,
            title: "Medo e Delírio pelo mundo",
            description: "Episódios sobre política internacional, sobretudo os EUA de Trump, com trechos em inglês traduzidos.",
            episodeIds: ["42462697", "42853167", "48005841", "63856517", "64495741", "64983623", "65508789", "65545714", "66951151", "68055347", "69133068"],
            tint: .blue,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/1/17/Bolsonaro_with_US_President_Donald_Trump_in_White_House%2C_19_March_2019.jpg/1280px-Bolsonaro_with_US_President_Donald_Trump_in_White_House%2C_19_March_2019.jpg"),
            attributionText: "Isac Nóbrega/PR, via Wikimedia Commons (CC BY 2.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:Bolsonaro_with_US_President_Donald_Trump_in_White_House,_19_March_2019.jpg")
        ),
        EpisodeCollection(
            id: "draft-11",
            kind: .format,
            title: "Medo, Delírio e Músicas",
            description: "A série musical do podcast, com as vírgulas sonoras e paródias reunidas em edições especiais.",
            episodeIds: ["49497414", "49629325", "53598170", "53598306", "61132925", "63427882", "63427935", "69009211", "69888672", "72072910"],
            tint: .pink,
            imageURL: URL(string: "https://upload.wikimedia.org/wikipedia/commons/e/e6/Studio_microphone_with_pop-shield_crop.jpg"),
            attributionText: "Galak76, via Wikimedia Commons (CC BY-SA 3.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:Studio_microphone_with_pop-shield_crop.jpg")
        ),
        EpisodeCollection(
            id: "draft-12",
            kind: .format,
            title: "Especiais e bastidores",
            description: "Perguntas dos ouvintes, compilações e edições extraordinárias que fogem do noticiário diário.",
            episodeIds: ["42462621", "42713749", "45333205", "52309929", "52317380", "61132855", "72215247", "77097540"],
            tint: .green,
            imageURL: URL(string: "https://thumb.wikimedia.org/wikipedia/commons/thumb/6/60/Microphone_in_SPNN_Podcast_studio.jpg/1280px-Microphone_in_SPNN_Podcast_studio.jpg"),
            attributionText: "Myotus, via Wikimedia Commons (CC BY 4.0)",
            attributionURL: URL(string: "https://commons.wikimedia.org/wiki/File:Microphone_in_SPNN_Podcast_studio.jpg")
        ),
    ]

    /// The collection shown big above the rest. Picked by hand on the server later, like the
    /// highlighted episode is.
    static let featuredDraftID = "draft-9"
}

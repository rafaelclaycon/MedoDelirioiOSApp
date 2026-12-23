//
//  PrivacySettingsView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 24/10/22.
//

import SwiftUI

struct PrivacySettingsView: View {

    @State private var isUsageDataEnabled = UsageData.isEnabled

    var body: some View {
        Form {
            Section {
                Toggle("Enviar dados de uso", isOn: $isUsageDataEnabled)
                    .onChange(of: isUsageDataEnabled) { _, newValue in
                        UsageData.setEnabled(newValue)
                    }
            } footer: {
                Text("As telas que você abre, o que você faz nelas e o que você busca. Ajuda a decidir o que melhorar no app. O que você busca fica ligado ao ID desta instalação por cerca de 24 horas. Depois, sobra só o total de cada termo, sem o ID.\n\nO que você toca e compartilha tem opção própria, em Tendências. Relatórios de falhas e um sinal diário com o modelo do aparelho, as versões do sistema e do app e se esta opção está ligada são enviados mesmo com ela desligada.")
            }

            Section {
                NavigationLink(destination: TrendsSettingsView()) {
                    Label("Tendências", systemImage: "chart.line.uptrend.xyaxis")
                }
                
                NavigationLink(
                    destination: FolderResearchSettingsView()
                ) {
                    Label {
                        Text("Pesquisa Sobre as Pastas")
                    } icon: {
                        Image(systemName: "folder")
                            .foregroundColor(.blue)
                    }
                }
            }

            Section {
                Button {
                    OpenUtility.open(link: "https://site.medodelirioios.com/#politica-de-privacidade")
                } label: {
                    Label("Política de Privacidade", systemImage: "doc.text")
                }
            } footer: {
                Text("Inclui detalhes sobre o uso de IA para gerar transcrições, capítulos e resumos dos episódios.")
            }
        }
        .navigationTitle("Privacidade")
        .navigationBarTitleDisplayMode(.inline)
    }

}

struct PrivacySettingsView_Previews: PreviewProvider {

    static var previews: some View {
        PrivacySettingsView()
    }

}

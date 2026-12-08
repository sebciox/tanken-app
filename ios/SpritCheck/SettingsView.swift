import SwiftUI

struct SettingsView: View {
    @Environment(StationsViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var showKey = false

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            Form {
                Section {
                    HStack {
                        Group {
                            if showKey {
                                TextField("API-Schlüssel", text: $model.apiKey)
                            } else {
                                SecureField("API-Schlüssel", text: $model.apiKey)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                        Button { showKey.toggle() } label: {
                            Image(systemName: showKey ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.borderless)
                    }
                    Link("Kostenlosen Schlüssel beantragen",
                         destination: URL(string: "https://onboarding.tankerkoenig.de")!)
                } header: {
                    Text("Tankerkönig")
                } footer: {
                    Text("Alle Tankstellen in Deutschland müssen ihre Preise an die Markttransparenzstelle (Bundeskartellamt) melden. Tankerkönig stellt diese Daten frei zur Verfügung. Der Schlüssel liegt nur im Schlüsselbund dieses iPhones.")
                }

                Section("Suche") {
                    VStack(alignment: .leading) {
                        Text("Umkreis: \(Int(model.radiusKm)) km")
                        Slider(value: $model.radiusKm, in: 1...25, step: 1)
                    }
                    Toggle("Nur geöffnete Tankstellen", isOn: $model.onlyOpen)
                }

                Section {
                    Toggle("Standort vor dem Senden runden", isOn: $model.roundCoordinates)
                } header: {
                    Text("Datenschutz")
                } footer: {
                    Text("""
                    Wenn aktiv, wird dein Standort nur auf ca. 1 km genau an Tankerkönig übertragen. Die Entfernungen berechnet die App lokal.

                    Die App enthält keine Werbung, kein Tracking und keine Analyse-SDKs. Sie spricht nur mit:
                    • Tankerkönig (Preise)
                    • tile.openstreetmap.org (Kartenbilder)
                    • nominatim.openstreetmap.org (nur bei Ortssuche)
                    Der Standort wird nur abgefragt, wenn du auf den Standort-Knopf tippst, und nicht gespeichert.
                    """)
                }

                Section("Quellen & Lizenzen") {
                    Link("Preisdaten: MTS-K / Tankerkönig, CC BY 4.0",
                         destination: URL(string: "https://creativecommons.tankerkoenig.de")!)
                    Link("Karte & Ortssuche: © OpenStreetMap-Mitwirkende (ODbL)",
                         destination: URL(string: "https://www.openstreetmap.org/copyright")!)
                }
            }
            .navigationTitle("Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}

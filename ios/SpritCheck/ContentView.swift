import SwiftUI

struct ContentView: View {
    @Environment(StationsViewModel.self) private var model
    @Environment(\.openURL) private var openURL

    @State private var showMap = false
    @State private var showSettings = false
    @State private var query = ""
    @State private var routeTarget: Station?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                controls
                Divider()
                content
                footer
            }
            .navigationTitle("SpritCheck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Einstellungen")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showMap.toggle() } label: {
                        Image(systemName: showMap ? "list.bullet" : "map")
                    }
                    .accessibilityLabel(showMap ? "Liste" : "Karte")
                }
            }
            .sheet(isPresented: $showSettings, onDismiss: { Task { await model.refresh() } }) {
                SettingsView()
            }
            .confirmationDialog(routeTarget?.displayName ?? "", isPresented: Binding(
                get: { routeTarget != nil }, set: { if !$0 { routeTarget = nil } }
            ), titleVisibility: .visible) {
                if let s = routeTarget {
                    Button("Route in Apple Karten") {
                        openURL(URL(string: "https://maps.apple.com/?daddr=\(s.lat),\(s.lng)&dirflg=d")!)
                    }
                    Button("Auf OpenStreetMap ansehen") {
                        openURL(URL(string: "https://www.openstreetmap.org/?mlat=\(s.lat)&mlon=\(s.lng)#map=18/\(s.lat)/\(s.lng)")!)
                    }
                }
            } message: {
                Text(routeTarget?.address ?? "")
            }
            .onAppear { if model.apiKey.isEmpty { showSettings = true } }
        }
    }

    // MARK: - Bedienelemente

    private var controls: some View {
        @Bindable var model = model
        return VStack(spacing: 10) {
            Picker("Sorte", selection: $model.fuel) {
                ForEach(FuelType.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            HStack {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("PLZ, Ort oder Adresse", text: $query)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit { Task { await model.search(address: query) } }
                }
                .padding(8)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))

                Button {
                    query = ""
                    Task { await model.useCurrentLocation() }
                } label: {
                    Image(systemName: "location.fill")
                        .padding(10)
                        .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityLabel("Aktuellen Standort verwenden")
            }

            if model.center != nil {
                HStack {
                    Text(model.centerLabel).lineLimit(1)
                    Spacer()
                    Text("\(Int(model.radiusKm)) km")
                    if let date = model.lastUpdate {
                        Text("· \(date.formatted(date: .omitted, time: .shortened))")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding()
    }

    @ViewBuilder
    private var content: some View {
        ZStack(alignment: .top) {
            if model.apiKey.isEmpty {
                ContentUnavailableView {
                    Label("API-Schlüssel fehlt", systemImage: "key")
                } description: {
                    Text("Die Preise kommen von der Markttransparenzstelle über Tankerkönig. Dafür brauchst du einen kostenlosen Schlüssel.")
                } actions: {
                    Button("Einstellungen öffnen") { showSettings = true }
                        .buttonStyle(.borderedProminent)
                }
            } else if model.center == nil {
                ContentUnavailableView {
                    Label("Wo bist du?", systemImage: "fuelpump")
                } description: {
                    Text("Tippe auf den Standort-Knopf oder gib oben eine PLZ bzw. einen Ort ein.")
                } actions: {
                    Button("Standort verwenden") { Task { await model.useCurrentLocation() } }
                        .buttonStyle(.borderedProminent)
                }
            } else if showMap {
                OSMMapView(
                    stations: model.visibleStations,
                    center: model.center,
                    radiusKm: model.radiusKm,
                    fuel: model.fuel,
                    cheapest: model.cheapestPrice,
                    onSelect: { routeTarget = $0 }
                )
                .overlay(alignment: .bottomTrailing) {
                    Link("© OpenStreetMap-Mitwirkende", destination: URL(string: "https://www.openstreetmap.org/copyright")!)
                        .font(.caption2)
                        .padding(4)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 4))
                        .padding(6)
                }
            } else {
                stationList
            }

            if let error = model.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.white)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(Color.red.opacity(0.9), in: RoundedRectangle(cornerRadius: 10))
                    .padding()
                    .onTapGesture { model.errorMessage = nil }
            }

            if model.isLoading {
                ProgressView().padding().background(.thinMaterial, in: Circle()).padding(.top, 40)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var stationList: some View {
        List(model.visibleStations) { station in
            Button { routeTarget = station } label: {
                StationRow(
                    station: station,
                    fuel: model.fuel,
                    isCheapest: station.isOpen && station.price(for: model.fuel) != nil
                        && station.price(for: model.fuel) == model.cheapestPrice
                )
            }
            .buttonStyle(.plain)
        }
        .listStyle(.plain)
        .refreshable { await model.refresh(force: true) }
        .overlay {
            if model.visibleStations.isEmpty && !model.isLoading && model.errorMessage == nil {
                ContentUnavailableView("Keine Tankstellen", systemImage: "fuelpump.slash",
                                       description: Text("Vergrößere den Radius in den Einstellungen."))
            }
        }
    }

    private var footer: some View {
        Text("Preise: MTS-K via Tankerkönig (CC BY 4.0) · Karte: OpenStreetMap")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(6)
    }
}

struct StationRow: View {
    let station: Station
    let fuel: FuelType
    let isCheapest: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            PriceView(price: station.price(for: fuel), highlight: isCheapest)
                .frame(width: 90, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                Text(station.displayName).font(.headline).lineLimit(1)
                Text(station.address).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                HStack(spacing: 6) {
                    if let d = station.distanceKm {
                        Text(d < 1 ? "\(Int(d * 1000)) m" : String(format: "%.1f km", d).replacingOccurrences(of: ".", with: ","))
                    }
                    Text(station.isOpen ? "geöffnet" : "geschlossen")
                        .foregroundStyle(station.isOpen ? .green : .red)
                }
                .font(.caption)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

struct PriceView: View {
    let price: Double?
    let highlight: Bool

    var body: some View {
        if let price {
            let parts = PriceFormat.parts(price)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(parts.main).font(.title2.bold().monospacedDigit())
                Text(parts.tenth).font(.caption.bold().monospacedDigit()).baselineOffset(9)
                Text("€").font(.caption).foregroundStyle(.secondary)
            }
            .foregroundStyle(highlight ? .green : .primary)
        } else {
            Text("–").font(.title2).foregroundStyle(.secondary)
        }
    }
}

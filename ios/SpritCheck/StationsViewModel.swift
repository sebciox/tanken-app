import Foundation
import CoreLocation
import Observation

@MainActor
@Observable
final class StationsViewModel {
    private let defaults = UserDefaults.standard

    var fuel: FuelType { didSet { defaults.set(fuel.rawValue, forKey: "fuel") } }
    var radiusKm: Double { didSet { defaults.set(radiusKm, forKey: "radius") } }
    var onlyOpen: Bool { didSet { defaults.set(onlyOpen, forKey: "onlyOpen") } }
    /// Koordinaten vor dem Senden auf ca. 1 km runden.
    var roundCoordinates: Bool { didSet { defaults.set(roundCoordinates, forKey: "roundCoordinates") } }
    var apiKey: String { didSet { Keychain.save(apiKey.trimmingCharacters(in: .whitespacesAndNewlines)) } }

    var stations: [Station] = []
    var center: CLLocationCoordinate2D?
    var centerLabel = ""
    var isLoading = false
    var errorMessage: String?
    var lastUpdate: Date?

    @ObservationIgnored private let locationProvider = LocationProvider()
    @ObservationIgnored private var lastRequestKey: String?

    init() {
        fuel = FuelType(rawValue: defaults.string(forKey: "fuel") ?? "") ?? .e10
        let r = defaults.double(forKey: "radius")
        radiusKm = r > 0 ? r : 5
        onlyOpen = defaults.object(forKey: "onlyOpen") as? Bool ?? true
        roundCoordinates = defaults.object(forKey: "roundCoordinates") as? Bool ?? true
        apiKey = Keychain.load()
    }

    /// Gefiltert und nach Preis der gewählten Sorte sortiert (ohne Preis ans Ende).
    var visibleStations: [Station] {
        stations
            .filter { !onlyOpen || $0.isOpen }
            .sorted { a, b in
                switch (a.price(for: fuel), b.price(for: fuel)) {
                case let (pa?, pb?) where pa != pb: return pa < pb
                case (_?, nil): return true
                case (nil, _?): return false
                default: return (a.distanceKm ?? 0) < (b.distanceKm ?? 0)
                }
            }
    }

    var cheapestPrice: Double? {
        visibleStations.compactMap { $0.isOpen ? $0.price(for: fuel) : nil }.min()
    }

    func useCurrentLocation() async {
        errorMessage = nil
        do {
            let location = try await locationProvider.currentLocation()
            center = location.coordinate
            centerLabel = "Aktueller Standort"
            await refresh(force: true)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func search(address: String) async {
        let query = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            let (coordinate, label) = try await NominatimGeocoder().search(query)
            center = coordinate
            centerLabel = label
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        await refresh(force: true)
    }

    func refresh(force: Bool = false) async {
        guard let center else { return }
        var lat = center.latitude
        var lng = center.longitude
        if roundCoordinates {
            lat = (lat * 100).rounded() / 100   // ~1 km Genauigkeit
            lng = (lng * 100).rounded() / 100
        }
        // Tankerkönig bittet darum, nicht unnötig oft abzufragen: identische Anfragen 2 Minuten cachen.
        let key = "\(lat),\(lng),\(radiusKm)"
        if !force, key == lastRequestKey, let lastUpdate, Date().timeIntervalSince(lastUpdate) < 120 {
            return
        }

        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            // Bei gerundeten Koordinaten etwas größeren Radius anfragen, damit nichts fehlt.
            let requestRadius = roundCoordinates ? radiusKm + 1 : radiusKm
            var result = try await TankerkoenigClient(apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines))
                .stations(latitude: lat, longitude: lng, radiusKm: requestRadius)
            // Entfernung lokal vom echten Standort berechnen – der verlässt das Gerät nicht.
            let origin = CLLocation(latitude: center.latitude, longitude: center.longitude)
            for i in result.indices {
                let d = origin.distance(from: CLLocation(latitude: result[i].lat, longitude: result[i].lng)) / 1000
                result[i].distanceKm = d
            }
            stations = result.filter { ($0.distanceKm ?? 0) <= radiusKm }
            lastRequestKey = key
            lastUpdate = Date()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

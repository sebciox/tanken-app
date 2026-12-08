import Foundation
import CoreLocation

enum AppError: LocalizedError {
    case missingKey
    case server(String)
    case badResponse
    case notFound
    case locationDenied
    case locationBusy

    var errorDescription: String? {
        switch self {
        case .missingKey: return "Bitte zuerst einen Tankerkönig-API-Schlüssel in den Einstellungen eintragen."
        case .server(let msg): return "Tankerkönig meldet: \(msg)"
        case .badResponse: return "Der Server hat unerwartet geantwortet."
        case .notFound: return "Ort nicht gefunden."
        case .locationDenied: return "Kein Zugriff auf den Standort. Du kannst ihn in den iOS-Einstellungen erlauben oder einen Ort eintippen."
        case .locationBusy: return "Standort wird bereits ermittelt."
        }
    }
}

/// Gemeinsame URLSession ohne Cookies und ohne Cache – es bleibt nichts liegen.
enum Net {
    static let userAgent = "SpritCheck-iOS/1.0 (private, non-commercial)"

    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    static func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw AppError.badResponse
        }
        return data
    }
}

/// Spritpreise aus der Markttransparenzstelle für Kraftstoffe (MTS-K) über die freie Tankerkönig-API.
struct TankerkoenigClient {
    let apiKey: String

    private struct ListResponse: Decodable {
        let ok: Bool
        let message: String?
        let stations: [Station]?
    }

    func stations(latitude: Double, longitude: Double, radiusKm: Double) async throws -> [Station] {
        guard !apiKey.isEmpty else { throw AppError.missingKey }
        var comps = URLComponents(string: "https://creativecommons.tankerkoenig.de/json/list.php")!
        comps.queryItems = [
            URLQueryItem(name: "lat", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "lng", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "rad", value: String(format: "%.1f", min(max(radiusKm, 1), 25))),
            URLQueryItem(name: "sort", value: "dist"),
            URLQueryItem(name: "type", value: "all"),
            URLQueryItem(name: "apikey", value: apiKey),
        ]
        let data = try await Net.get(comps.url!)
        let decoded = try JSONDecoder().decode(ListResponse.self, from: data)
        guard decoded.ok else { throw AppError.server(decoded.message ?? "Unbekannter Fehler") }
        return decoded.stations ?? []
    }
}

/// Adresssuche über Nominatim (OpenStreetMap) statt über Apple/Google.
struct NominatimGeocoder {
    private struct Place: Decodable {
        let lat: String
        let lon: String
        let display_name: String
    }

    func search(_ query: String) async throws -> (CLLocationCoordinate2D, String) {
        var comps = URLComponents(string: "https://nominatim.openstreetmap.org/search")!
        comps.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "format", value: "jsonv2"),
            URLQueryItem(name: "limit", value: "1"),
            URLQueryItem(name: "countrycodes", value: "de"),
            URLQueryItem(name: "accept-language", value: "de"),
        ]
        let data = try await Net.get(comps.url!)
        let places = try JSONDecoder().decode([Place].self, from: data)
        guard let first = places.first, let lat = Double(first.lat), let lon = Double(first.lon) else {
            throw AppError.notFound
        }
        let label = first.display_name.split(separator: ",").prefix(3).joined(separator: ",")
        return (CLLocationCoordinate2D(latitude: lat, longitude: lon), label)
    }
}

/// Fragt den Standort genau einmal ab – kein Tracking im Hintergrund.
@MainActor
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation, Error>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func currentLocation() async throws -> CLLocation {
        guard continuation == nil else { throw AppError.locationBusy }
        return try await withCheckedThrowingContinuation { cont in
            continuation = cont
            handleAuthorization()
        }
    }

    private func handleAuthorization() {
        guard continuation != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            finish(.failure(AppError.locationDenied))
        default:
            manager.requestLocation()
        }
    }

    private func finish(_ result: Result<CLLocation, Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.handleAuthorization() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in self.finish(.success(location)) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(.failure(error)) }
    }
}

/// Speichert den API-Schlüssel im iOS-Schlüsselbund (nur auf diesem Gerät).
enum Keychain {
    private static let service = "SpritCheck"
    private static let account = "tankerkoenig-api-key"

    private static var baseQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    static func load() -> String {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    static func save(_ value: String) {
        SecItemDelete(baseQuery as CFDictionary)
        guard !value.isEmpty else { return }
        var query = baseQuery
        query[kSecValueData as String] = Data(value.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(query as CFDictionary, nil)
    }
}

import Foundation
import CoreLocation

enum FuelType: String, CaseIterable, Identifiable {
    case e5, e10, diesel

    var id: String { rawValue }

    var label: String {
        switch self {
        case .e5: return "Super E5"
        case .e10: return "Super E10"
        case .diesel: return "Diesel"
        }
    }
}

/// Eine Tankstelle, wie sie die Tankerkönig-API (Daten der Markttransparenzstelle) liefert.
struct Station: Identifiable, Decodable, Hashable {
    let id: String
    let name: String
    let brand: String
    let street: String
    let houseNumber: String
    let postCode: String
    let place: String
    let lat: Double
    let lng: Double
    let isOpen: Bool
    let e5: Double?
    let e10: Double?
    let diesel: Double?
    /// Entfernung in km – wird lokal vom echten Standort aus berechnet.
    var distanceKm: Double?

    enum CodingKeys: String, CodingKey {
        case id, name, brand, street, houseNumber, postCode, place, lat, lng, isOpen, e5, e10, diesel, dist
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        brand = ((try? c.decode(String.self, forKey: .brand)) ?? "").trimmingCharacters(in: .whitespaces)
        street = (try? c.decode(String.self, forKey: .street)) ?? ""
        houseNumber = ((try? c.decode(String.self, forKey: .houseNumber)) ?? "").trimmingCharacters(in: .whitespaces)
        if let plz = try? c.decode(Int.self, forKey: .postCode) {
            postCode = String(format: "%05d", plz)
        } else {
            postCode = (try? c.decode(String.self, forKey: .postCode)) ?? ""
        }
        place = (try? c.decode(String.self, forKey: .place)) ?? ""
        lat = try c.decode(Double.self, forKey: .lat)
        lng = try c.decode(Double.self, forKey: .lng)
        isOpen = (try? c.decode(Bool.self, forKey: .isOpen)) ?? false
        // Preise können `null` oder `false` sein, wenn die Sorte nicht angeboten wird.
        e5 = Station.price(c, .e5)
        e10 = Station.price(c, .e10)
        diesel = Station.price(c, .diesel)
        distanceKm = try? c.decode(Double.self, forKey: .dist)
    }

    private static func price(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> Double? {
        guard let value = try? c.decode(Double.self, forKey: key), value > 0 else { return nil }
        return value
    }

    func price(for fuel: FuelType) -> Double? {
        switch fuel {
        case .e5: return e5
        case .e10: return e10
        case .diesel: return diesel
        }
    }

    var displayName: String {
        brand.isEmpty ? name : brand
    }

    var address: String {
        let streetLine = [street.capitalized, houseNumber].filter { !$0.isEmpty }.joined(separator: " ")
        let placeLine = [postCode, place.capitalized].filter { !$0.isEmpty }.joined(separator: " ")
        return [streetLine, placeLine].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }
}

enum PriceFormat {
    /// Teilt 1.739 in ("1,73", "9") – wie an der Preistafel.
    static func parts(_ price: Double) -> (main: String, tenth: String) {
        let s = String(format: "%.3f", price).replacingOccurrences(of: ".", with: ",")
        return (String(s.dropLast()), String(s.suffix(1)))
    }

    static func short(_ price: Double?) -> String {
        guard let price else { return "–" }
        let p = parts(price)
        return p.main + p.tenth
    }
}

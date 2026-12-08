import SwiftUI
import MapKit

/// Karte mit OpenStreetMap-Kacheln (statt Apple-Kartenmaterial).
struct OSMMapView: UIViewRepresentable {
    let stations: [Station]
    let center: CLLocationCoordinate2D?
    let radiusKm: Double
    let fuel: FuelType
    let cheapest: Double?
    let onSelect: (Station) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.addOverlay(OSMTileOverlay(), level: .aboveLabels)
        map.showsUserLocation = false
        map.isPitchEnabled = false
        map.isRotateEnabled = false
        map.register(PriceAnnotationView.self, forAnnotationViewWithReuseIdentifier: PriceAnnotationView.reuseID)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self

        // Mittelpunkt + Umkreis
        if let center {
            let centerKey = "\(center.latitude),\(center.longitude),\(radiusKm)"
            if centerKey != coordinator.lastCenterKey {
                coordinator.lastCenterKey = centerKey
                map.removeOverlays(map.overlays.filter { $0 is MKCircle })
                map.addOverlay(MKCircle(center: center, radius: radiusKm * 1000), level: .aboveLabels)
                map.removeAnnotations(map.annotations.filter { $0 is CenterAnnotation })
                map.addAnnotation(CenterAnnotation(coordinate: center))
                let meters = radiusKm * 2000 * 1.15
                map.setRegion(MKCoordinateRegion(center: center, latitudinalMeters: meters, longitudinalMeters: meters),
                              animated: false)
            }
        }

        // Preis-Markierungen
        let stationKey = fuel.rawValue + stations.map { "\($0.id)\($0.price(for: fuel) ?? 0)" }.joined()
        if stationKey != coordinator.lastStationKey {
            coordinator.lastStationKey = stationKey
            map.removeAnnotations(map.annotations.filter { $0 is StationAnnotation })
            map.addAnnotations(stations.map { station in
                let price = station.price(for: fuel)
                return StationAnnotation(
                    station: station,
                    priceText: PriceFormat.short(price),
                    isCheapest: station.isOpen && price != nil && price == cheapest
                )
            })
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: OSMMapView
        var lastCenterKey: String?
        var lastStationKey: String?

        init(parent: OSMMapView) { self.parent = parent }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tiles = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tiles)
            }
            if let circle = overlay as? MKCircle {
                let r = MKCircleRenderer(circle: circle)
                r.strokeColor = UIColor.systemBlue.withAlphaComponent(0.6)
                r.fillColor = UIColor.systemBlue.withAlphaComponent(0.05)
                r.lineWidth = 1.5
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if let a = annotation as? StationAnnotation {
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: PriceAnnotationView.reuseID, for: a)
                (view as? PriceAnnotationView)?.configure(with: a)
                return view
            }
            if annotation is CenterAnnotation {
                let view = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: "center")
                view.markerTintColor = .systemRed
                view.glyphImage = UIImage(systemName: "mappin")
                view.displayPriority = .required
                return view
            }
            return nil
        }

        func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView,
                     calloutAccessoryControlTapped control: UIControl) {
            if let a = view.annotation as? StationAnnotation {
                parent.onSelect(a.station)
            }
        }
    }
}

final class OSMTileOverlay: MKTileOverlay {
    /// Kacheln werden lokal gecacht – schont die OSM-Server (Tile Usage Policy).
    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(memoryCapacity: 20 * 1024 * 1024, diskCapacity: 150 * 1024 * 1024)
        config.requestCachePolicy = .useProtocolCachePolicy
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        return URLSession(configuration: config)
    }()

    init() {
        super.init(urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png")
        canReplaceMapContent = true
        maximumZ = 19
    }

    override func loadTile(at path: MKTileOverlayPath, result: @escaping (Data?, Error?) -> Void) {
        var request = URLRequest(url: url(forTilePath: path))
        request.setValue(Net.userAgent, forHTTPHeaderField: "User-Agent")
        Self.session.dataTask(with: request) { data, _, error in
            result(data, error)
        }.resume()
    }
}

final class CenterAnnotation: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    let title: String? = "Suchmittelpunkt"
    init(coordinate: CLLocationCoordinate2D) { self.coordinate = coordinate }
}

final class StationAnnotation: NSObject, MKAnnotation {
    let station: Station
    let priceText: String
    let isCheapest: Bool

    init(station: Station, priceText: String, isCheapest: Bool) {
        self.station = station
        self.priceText = priceText
        self.isCheapest = isCheapest
    }

    var coordinate: CLLocationCoordinate2D { station.coordinate }
    var title: String? { "\(station.displayName) – \(priceText) €" }
    var subtitle: String? { station.address }
}

final class PriceAnnotationView: MKAnnotationView {
    static let reuseID = "price"
    private let label = UILabel()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        label.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
        label.textAlignment = .center
        label.textColor = .white
        label.layer.cornerRadius = 8
        label.layer.masksToBounds = true
        addSubview(label)
        canShowCallout = true
        rightCalloutAccessoryView = UIButton(type: .detailDisclosure)
        collisionMode = .rectangle
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    func configure(with a: StationAnnotation) {
        annotation = a
        label.text = a.priceText
        label.backgroundColor = a.isCheapest ? .systemGreen
            : (a.station.isOpen ? .systemBlue : .systemGray)
        label.sizeToFit()
        let size = CGSize(width: label.bounds.width + 14, height: 24)
        label.frame = CGRect(origin: .zero, size: size)
        bounds = CGRect(origin: .zero, size: size)
        centerOffset = CGPoint(x: 0, y: -size.height / 2)
        displayPriority = a.isCheapest ? .required : .defaultHigh
        zPriority = a.isCheapest ? .max : .defaultUnselected
    }
}

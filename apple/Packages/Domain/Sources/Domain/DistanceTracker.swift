import Foundation

/// Un point GPS. `t` = instant de la mesure (secondes, horloge monotone ou date de référence).
public struct LocationSample: Sendable, Equatable {
    public var t: TimeInterval
    public var latitude: Double
    public var longitude: Double
    /// Précision horizontale en mètres (plus c'est petit, mieux c'est).
    public var accuracy: Double

    public init(t: TimeInterval, latitude: Double, longitude: Double, accuracy: Double) {
        self.t = t
        self.latitude = latitude
        self.longitude = longitude
        self.accuracy = accuracy
    }

    /// Distance à vol d'oiseau (haversine) en mètres.
    public func distance(to other: LocationSample) -> Double {
        let r = 6_371_000.0
        let p1 = latitude * .pi / 180, p2 = other.latitude * .pi / 180
        let dp = p2 - p1
        let dl = (other.longitude - longitude) * .pi / 180
        let a = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
        return 2 * r * asin(min(1, sqrt(a)))
    }
}

/// Cumule la distance parcourue à partir de points GPS et calcule la vitesse réelle.
/// Les points imprécis ou aberrants (saut > 12 m/s ≈ 43 km/h) sont ignorés.
public struct DistanceTracker: Sendable {
    public static let maxAccuracy = 30.0
    public static let maxSpeedMS = 12.0
    /// En dessous (≈ 2,9 km/h), c'est de la dérive GPS à l'arrêt : on n'ajoute pas de distance.
    public static let minSpeedMS = 0.8
    /// Fenêtre de lissage de la vitesse instantanée (secondes).
    public static let speedWindow: TimeInterval = 10

    public private(set) var distanceMeters: Double = 0
    private var last: LocationSample?
    private var window: [(t: TimeInterval, d: Double)] = []

    public init() {}

    public mutating func add(_ sample: LocationSample) {
        guard sample.accuracy >= 0, sample.accuracy <= Self.maxAccuracy else { return }
        guard let previous = last else { last = sample; return }
        let dt = sample.t - previous.t
        guard dt > 0 else { return }
        let d = previous.distance(to: sample)
        // Saut aberrant : on garde le point précédent comme référence.
        guard d / dt <= Self.maxSpeedMS else { return }
        last = sample
        if d / dt >= Self.minSpeedMS { distanceMeters += d }
        window.append((sample.t, distanceMeters))
        window.removeAll { sample.t - $0.t > Self.speedWindow }
    }

    /// Vitesse réelle lissée en km/h (`nil` tant qu'il n'y a pas assez de points).
    public var currentSpeedKmh: Double? {
        guard let first = window.first, let lastPoint = window.last, lastPoint.t - first.t >= 2 else { return nil }
        return (lastPoint.d - first.d) / (lastPoint.t - first.t) * 3.6
    }

    /// Repart de zéro (début d'un nouveau bloc).
    public mutating func reset() { self = DistanceTracker() }
}

/// Source de position (GPS). Implémentée dans Platform.
@MainActor
public protocol LocationSource: AnyObject {
    /// Dernier point reçu.
    var latest: LocationSample? { get }
    /// `false` si l'utilisateur a refusé l'accès à la position.
    var isAuthorized: Bool { get }
    func start()
    func stop()
}

public enum PaceFormat {
    /// 270 s/km → « 4:30 ».
    public static func pace(secondsPerKm: TimeInterval) -> String {
        guard secondsPerKm.isFinite, secondsPerKm > 0 else { return "--:--" }
        let total = Int(secondsPerKm.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// 14.23 → « 14,2 » (virgule française).
    public static func speed(kmh: Double) -> String {
        String(format: "%.1f", kmh).replacingOccurrences(of: ".", with: ",")
    }
}

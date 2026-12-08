import Foundation
import Domain
#if canImport(CoreLocation)
import CoreLocation

/// GPS de l'iPhone (autorisation « quand l'app est active »).
@MainActor
public final class CoreLocationSource: NSObject, LocationSource, CLLocationManagerDelegate {
    public private(set) var latest: LocationSample?
    public var isAuthorized: Bool {
        switch manager.authorizationStatus {
        case .denied, .restricted: false
        default: true
        }
    }

    private let manager = CLLocationManager()

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .fitness
        manager.distanceFilter = kCLDistanceFilterNone
    }

    public func start() {
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        manager.startUpdatingLocation()
    }

    public func stop() {
        manager.stopUpdatingLocation()
        latest = nil
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let samples = locations.map {
            LocationSample(t: $0.timestamp.timeIntervalSinceReferenceDate, latitude: $0.coordinate.latitude,
                           longitude: $0.coordinate.longitude, accuracy: $0.horizontalAccuracy)
        }
        Task { @MainActor in if let last = samples.last { self.latest = last } }
    }
}
#endif

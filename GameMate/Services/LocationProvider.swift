import Foundation
import CoreLocation
import Combine

final class LocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var location: CLLocation?
    @Published var placeName: String?
    @Published var errorMessage: String?
    @Published var isRequesting = false

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var lastGeocodedLocation: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        authorizationStatus = manager.authorizationStatus
    }

    func request() {
        guard !isRequesting else { return }

        switch manager.authorizationStatus {
        case .notDetermined:
            errorMessage = nil
            isRequesting = true
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            errorMessage = nil
            isRequesting = true
            manager.requestLocation()
        case .denied, .restricted:
            isRequesting = false
            errorMessage = "定位权限被拒绝，可在系统设置中开启，或手动选择城市"
        @unknown default:
            isRequesting = false
            break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            if isRequesting {
                errorMessage = nil
                manager.requestLocation()
            }
        } else if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            isRequesting = false
            errorMessage = "定位权限被拒绝，可在系统设置中开启，或手动选择城市"
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        isRequesting = false
        errorMessage = nil
        guard let latest = locations.last else { return }
        location = latest
        resolvePlaceName(for: latest)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        isRequesting = false
        errorMessage = "定位失败：\(FriendlyError.text(error))"
    }

    private func resolvePlaceName(for target: CLLocation) {
        if let lastGeocodedLocation,
           placeName != nil,
           target.distance(from: lastGeocodedLocation) < 1000 {
            return
        }

        geocoder.cancelGeocode()
        let locale = Locale(identifier: "zh_CN")
        geocoder.reverseGeocodeLocation(target, preferredLocale: locale) { [weak self] placemarks, _ in
            guard let self, let placemark = placemarks?.first else { return }
            let formatted = Self.formatPlaceName(
                locality: placemark.locality,
                subLocality: placemark.subLocality,
                administrativeArea: placemark.administrativeArea
            )
            guard let formatted else { return }
            DispatchQueue.main.async {
                self.lastGeocodedLocation = target
                self.placeName = formatted
            }
        }
    }

    static func formatPlaceName(
        locality: String?,
        subLocality: String?,
        administrativeArea: String?
    ) -> String? {
        let city = (locality ?? administrativeArea)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let district = subLocality?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !city.isEmpty && !district.isEmpty && district != city {
            return "\(city) · \(district)"
        }
        if !city.isEmpty {
            return city
        }
        if !district.isEmpty {
            return district
        }
        return nil
    }
}

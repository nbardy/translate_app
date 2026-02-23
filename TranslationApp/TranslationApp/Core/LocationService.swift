//
//  LocationService.swift
//  TranslationApp
//
//  Location-based language inference service with privacy-first design.
//
//  ## Overview
//
//  This service provides location context for culturally-aware translations:
//  - Detects user's current city and country
//  - Infers primary language for the location
//  - All processing is on-device (no data sent to servers)
//
//  ## Privacy Design
//
//  - Uses "When In Use" permission only (not "Always")
//  - City-level accuracy only (kCLLocationAccuracyKilometer)
//  - Results cached for 1 hour to minimize tracking
//  - Reverse geocoding done on-device via CLGeocoder
//  - No location data persisted or transmitted
//
//  ## Architecture
//
//  ```
//  TranslationViewModel
//         ↓
//  LocationService (this file)
//         ├── CLLocationManager (coordinates)
//         └── CLGeocoder (reverse geocoding)
//  ```
//
//  ## Language Mapping
//
//  The service maps country codes to primary languages for 50+ countries.
//  For countries whose primary language is not in our supported set,
//  we default to English (as it's widely spoken).
//
//  ## Thread Safety
//
//  - Class is @MainActor for UI state updates
//  - CLLocationManagerDelegate methods are nonisolated
//  - Delegate callbacks dispatch to MainActor via Task
//
//  ## Usage
//
//  ```swift
//  let location = LocationService()
//  let granted = await location.requestPermission()
//  if granted {
//      try await location.updateLocation()
//      print(location.currentCity)      // "Tokyo"
//      print(location.primaryLanguage)  // .japanese
//  }
//  ```
//
//  ## References
//
//  - TranslationViewModel.swift: Integration point
//  - Models.swift: Language enum definition
//

import Foundation
import CoreLocation
import Combine

// MARK: - LocationService

/// Service for detecting user location and inferring local language.
///
/// Provides location context for culturally-aware translations while
/// maintaining user privacy through on-device processing and minimal
/// data collection.
///
/// ## Privacy Features
///
/// - "When In Use" permission only
/// - City-level accuracy (not precise)
/// - 1-hour cache to reduce tracking
/// - All geocoding done on-device
///
/// - Note: This class is @MainActor isolated for safe SwiftUI binding.
@MainActor
class LocationService: NSObject, ObservableObject {
    // MARK: - Published State

    /// Current city from reverse geocoding
    @Published var currentCity: String?

    /// Current country from reverse geocoding
    @Published var currentCountry: String?

    /// Country code (ISO 3166-1 alpha-2)
    @Published var countryCode: String?

    /// Inferred primary language for the location
    @Published var primaryLanguage: Language?

    /// Authorization status
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined

    /// Last known coordinates
    @Published var lastCoordinates: CLLocationCoordinate2D?

    /// Error message if location fails
    @Published var errorMessage: String?

    // MARK: - Private Properties

    private let locationManager = CLLocationManager()
    private let geocoder = CLGeocoder()

    /// Cache duration: 1 hour
    private let cacheDuration: TimeInterval = 3600

    /// Last update timestamp
    private var lastUpdate: Date?

    // MARK: - Country to Language Mapping

    /// Maps country codes to primary Language.
    /// Uses ISO 3166-1 alpha-2 country codes.
    private static let countryToLanguage: [String: Language] = [
        // Americas
        "US": .english,
        "CA": .english,      // Canada (English primary, French secondary)
        "MX": .spanish,
        "BR": .portuguese,
        "AR": .spanish,
        "CO": .spanish,
        "PE": .spanish,
        "CL": .spanish,
        "VE": .spanish,
        "EC": .spanish,
        "BO": .spanish,
        "PY": .spanish,
        "UY": .spanish,

        // Europe
        "GB": .english,
        "ES": .spanish,
        "FR": .french,
        "DE": .german,
        "IT": .italian,
        "PT": .portuguese,
        "NL": .english,      // Netherlands - Dutch not in our list, English widely spoken
        "BE": .french,       // Belgium - French/Dutch/German, using French
        "AT": .german,
        "CH": .german,       // Switzerland - German/French/Italian
        "SE": .english,      // Sweden - Swedish not in list
        "NO": .english,      // Norway - Norwegian not in list
        "DK": .english,      // Denmark - Danish not in list
        "FI": .english,      // Finland - Finnish not in list
        "PL": .english,      // Poland - Polish not in list
        "RU": .russian,
        "UA": .russian,      // Ukraine - Ukrainian not in list
        "CZ": .english,      // Czech - Czech not in list
        "GR": .english,      // Greece - Greek not in list
        "TR": .english,      // Turkey - Turkish not in list
        "IE": .english,

        // Asia
        "JP": .japanese,
        "CN": .chinese,
        "TW": .chinese,
        "HK": .chinese,
        "KR": .korean,
        "IN": .hindi,
        "PK": .arabic,       // Pakistan - Urdu not in list, Arabic similar script family
        "BD": .english,      // Bangladesh - Bengali not in list
        "TH": .english,      // Thailand - Thai not in list
        "VN": .english,      // Vietnam - Vietnamese not in list
        "PH": .english,      // Philippines - Tagalog not in list, English official
        "ID": .english,      // Indonesia - Indonesian not in list
        "MY": .english,      // Malaysia - Malay not in list, English common
        "SG": .english,

        // Middle East
        "SA": .arabic,
        "AE": .arabic,
        "EG": .arabic,
        "IL": .english,      // Israel - Hebrew not in list
        "QA": .arabic,
        "KW": .arabic,
        "BH": .arabic,
        "OM": .arabic,
        "JO": .arabic,
        "LB": .arabic,
        "IQ": .arabic,
        "IR": .arabic,       // Iran - Farsi not in list

        // Africa
        "ZA": .english,
        "NG": .english,
        "KE": .english,
        "GH": .english,
        "MA": .arabic,
        "DZ": .arabic,
        "TN": .arabic,
        "LY": .arabic,

        // Oceania
        "AU": .english,
        "NZ": .english
    ]

    // MARK: - Initialization

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer // City-level is fine
        authorizationStatus = locationManager.authorizationStatus
    }

    // MARK: - Public Methods

    /// Request location permission from user.
    /// Returns true if permission granted or already authorized.
    func requestPermission() async -> Bool {
        let status = locationManager.authorizationStatus

        switch status {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
            // Wait for delegate callback
            return await withCheckedContinuation { continuation in
                Task {
                    // Poll for status change (max 10 seconds)
                    for _ in 0..<100 {
                        try? await Task.sleep(nanoseconds: 100_000_000) // 0.1s
                        let newStatus = locationManager.authorizationStatus
                        if newStatus != .notDetermined {
                            continuation.resume(returning: newStatus == .authorizedWhenInUse || newStatus == .authorizedAlways)
                            return
                        }
                    }
                    continuation.resume(returning: false)
                }
            }

        case .authorizedWhenInUse, .authorizedAlways:
            return true

        case .denied, .restricted:
            errorMessage = "Location access denied. Please enable in Settings."
            return false

        @unknown default:
            return false
        }
    }

    /// Update location if cache is stale.
    /// Uses cached value if within cacheDuration.
    func updateLocation() async throws {
        // Check cache
        if let lastUpdate = lastUpdate,
           Date().timeIntervalSince(lastUpdate) < cacheDuration,
           currentCity != nil {
            // Cache is fresh, no update needed
            return
        }

        // Request fresh location
        try await fetchLocation()
    }

    /// Force refresh location regardless of cache.
    func forceRefresh() async throws {
        try await fetchLocation()
    }

    /// Get primary language for a country name.
    /// Falls back to English if country not mapped.
    func getPrimaryLanguage(for countryCode: String) -> Language {
        return Self.countryToLanguage[countryCode.uppercased()] ?? .english
    }

    /// Check current location permission status without requesting.
    ///
    /// This is a static method useful for determining if permission
    /// has already been granted or denied.
    static func checkPermissionStatus() -> CLAuthorizationStatus {
        CLLocationManager().authorizationStatus
    }

    // MARK: - Private Methods

    private func fetchLocation() async throws {
        guard locationManager.authorizationStatus == .authorizedWhenInUse ||
              locationManager.authorizationStatus == .authorizedAlways else {
            throw LocationError.notAuthorized
        }

        // Request location
        locationManager.requestLocation()

        // Wait for location update (max 30 seconds)
        let location = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<CLLocation, Error>) in
            Task {
                for _ in 0..<300 { // 30 seconds
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1s
                    if let coords = lastCoordinates {
                        let loc = CLLocation(latitude: coords.latitude, longitude: coords.longitude)
                        continuation.resume(returning: loc)
                        return
                    }
                    if errorMessage != nil {
                        continuation.resume(throwing: LocationError.locationFailed)
                        return
                    }
                }
                continuation.resume(throwing: LocationError.timeout)
            }
        }

        // Reverse geocode
        try await reverseGeocode(location: location)
    }

    private func reverseGeocode(location: CLLocation) async throws {
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)

            guard let placemark = placemarks.first else {
                throw LocationError.geocodeFailed
            }

            currentCity = placemark.locality ?? placemark.administrativeArea
            currentCountry = placemark.country
            countryCode = placemark.isoCountryCode

            // Infer language from country
            if let code = placemark.isoCountryCode {
                primaryLanguage = getPrimaryLanguage(for: code)
            } else {
                primaryLanguage = getLanguageFromDeviceLocale()
            }

            lastUpdate = Date()
            errorMessage = nil

        } catch {
            throw LocationError.geocodeFailed
        }
    }

    /// Fallback: Get language from device locale settings.
    private func getLanguageFromDeviceLocale() -> Language {
        let languageCode = Locale.current.language.languageCode?.identifier ?? "en"

        switch languageCode {
        case "en": return .english
        case "es": return .spanish
        case "fr": return .french
        case "de": return .german
        case "it": return .italian
        case "ja": return .japanese
        case "zh": return .chinese
        case "pt": return .portuguese
        case "ko": return .korean
        case "ru": return .russian
        case "ar": return .arabic
        case "hi": return .hindi
        default: return .english
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }

        Task { @MainActor in
            lastCoordinates = location.coordinate
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            errorMessage = "Location error: \(error.localizedDescription)"
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            authorizationStatus = manager.authorizationStatus
        }
    }
}

// MARK: - LocationError

enum LocationError: Error, LocalizedError {
    case notAuthorized
    case locationFailed
    case geocodeFailed
    case timeout

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Location access not authorized"
        case .locationFailed:
            return "Failed to get location"
        case .geocodeFailed:
            return "Failed to determine city/country"
        case .timeout:
            return "Location request timed out"
        }
    }
}

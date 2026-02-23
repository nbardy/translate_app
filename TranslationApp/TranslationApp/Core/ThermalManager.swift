//
//  ThermalManager.swift
//  TranslationApp
//
//  Monitors device thermal state and handles throttling gracefully.
//
//  ## Overview
//
//  This class monitors ProcessInfo.thermalState and provides:
//  - Real-time thermal state notifications
//  - Recommended context size based on thermal conditions
//  - Pause signals for critical thermal states
//
//  ## Thermal States
//
//  - `.nominal`: Normal operation
//  - `.fair`: Slightly elevated temperature
//  - `.serious`: High temperature, reduce workload
//  - `.critical`: Very high, system will throttle CPU/GPU
//
//  ## Integration
//
//  TranslateGemmaRunner checks `shouldPauseTranslation` before inference.
//  TranslationViewModel observes thermal state for UI warnings.
//
//  ## References
//
//  - ENGINEERING_PLAN.md:365-368 (thermal throttling mitigation)
//  - TranslateGemmaRunner.swift: Translation inference integration
//

import Foundation
import Combine

// MARK: - ThermalManager

/// Monitors device thermal state and provides adaptive translation recommendations.
///
/// Observes ProcessInfo.thermalState changes and notifies listeners.
/// Provides context size recommendations and pause guidance based on temperature.
///
/// - Note: This is a singleton. Access via `ThermalManager.shared`.
final class ThermalManager: ObservableObject {
    // MARK: - Singleton

    /// Shared singleton instance.
    static let shared = ThermalManager()

    // MARK: - Published State

    /// Current device thermal state.
    @Published private(set) var thermalState: ProcessInfo.ThermalState = .nominal

    /// Whether translation should be paused due to thermal conditions.
    ///
    /// Returns `true` when thermal state is `.critical`.
    @Published private(set) var isThrottled: Bool = false

    // MARK: - Private Properties

    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization

    private init() {
        // Observe thermal state changes
        NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)
            .sink { [weak self] _ in
                self?.updateThermalState()
            }
            .store(in: &cancellables)

        // Check initial state
        updateThermalState()
    }

    // MARK: - Thermal State Monitoring

    /// Update thermal state and notify listeners.
    ///
    /// Called whenever ProcessInfo.thermalStateDidChangeNotification is posted.
    /// Updates both published properties and posts notification.
    private func updateThermalState() {
        let newState = ProcessInfo.processInfo.thermalState
        let wasThrottled = isThrottled

        thermalState = newState
        isThrottled = newState == .serious || newState == .critical

        // Log thermal state changes
        if wasThrottled != isThrottled {
            print("🌡️ [ThermalManager] Thermal state changed: \(formatThermalState(newState))")
        }

        // Post notification for listeners
        NotificationCenter.default.post(
            name: .thermalStateChanged,
            object: nil,
            userInfo: ["state": newState]
        )
    }

    // MARK: - Recommendations

    /// Recommended context size based on current thermal state.
    ///
    /// Returns a context size that balances quality with thermal safety.
    /// Reduces context when device is hot to minimize CPU load.
    ///
    /// - Returns: Recommended context size for current thermal conditions
    var recommendedContextSize: ContextSize {
        switch thermalState {
        case .nominal, .fair:
            // Normal conditions - use device's default
            return DeviceCapabilities.recommendedContextSize
        case .serious:
            // High temperature - reduce to balanced
            return .balanced
        case .critical:
            // Critical temperature - use minimum (fast)
            return .fast
        @unknown default:
            return .balanced
        }
    }

    /// Whether translation should be paused.
    ///
    /// Returns `true` only at critical thermal state to protect device.
    /// At `.serious` state, translation continues but with reduced workload.
    ///
    /// - Returns: `true` if translation should pause, `false` otherwise
    var shouldPauseTranslation: Bool {
        thermalState == .critical
    }

    // MARK: - Helpers

    /// Format thermal state for logging.
    ///
    /// - Parameter state: The thermal state to format
    /// - Returns: Human-readable string representation
    private func formatThermalState(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal:
            return "nominal (normal operation)"
        case .fair:
            return "fair (slightly elevated)"
        case .serious:
            return "serious (high, reduce workload)"
        case .critical:
            return "critical (pause translation)"
        @unknown default:
            return "unknown"
        }
    }
}

// MARK: - Notifications

extension Notification.Name {
    /// Posted when device thermal state changes.
    ///
    /// User info includes "state" key with ProcessInfo.ThermalState value.
    /// Listeners can use this to update UI thermal indicators.
    static let thermalStateChanged = Notification.Name("thermalStateChanged")
}

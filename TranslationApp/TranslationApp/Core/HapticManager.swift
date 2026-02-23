//
//  HapticManager.swift
//  TranslationApp
//
//  Centralized haptic feedback management for tactile UI interactions.
//
//  ## Overview
//
//  Provides haptic feedback throughout the app for a premium, tactile feel.
//  Uses UIKit's feedback generators for broad iOS version support.
//
//  ## Haptic Types
//
//  - **Button tap**: Medium impact for primary actions (SPEAK button)
//  - **Success**: Notification feedback for completed translations
//  - **Selection**: Light selection feedback for list items, pickers
//  - **Light impact**: Subtle feedback for secondary actions (TTS start)
//
//  ## Usage
//
//  ```swift
//  // In any view
//  HapticManager.shared.buttonTap()
//
//  // Or with prepare for immediate response
//  HapticManager.shared.prepare()
//  // ... later
//  HapticManager.shared.buttonTap()
//  ```
//
//  ## Platform Support
//
//  - iPhone: Full haptic support
//  - iPad: Limited (no Taptic Engine on most models)
//  - Mac Catalyst: No-op
//
//  ## References
//
//  - MASTER_DESIGN.md:653 (haptic feedback requirement)
//  - Apple HIG: Haptics
//

import UIKit

// MARK: - HapticManager

/// Centralized manager for haptic feedback throughout the app.
///
/// Provides semantic haptic methods matching UI interactions:
/// - `buttonTap()` for primary button presses
/// - `success()` for completed actions
/// - `selection()` for selection changes
/// - `lightTap()` for subtle feedback
///
/// Generators are pre-created for performance. Call `prepare()`
/// before time-sensitive haptics for immediate response.
final class HapticManager {

    /// Shared singleton instance.
    static let shared = HapticManager()

    // MARK: - Generators

    private let impactLight = UIImpactFeedbackGenerator(style: .light)
    private let impactMedium = UIImpactFeedbackGenerator(style: .medium)
    private let impactHeavy = UIImpactFeedbackGenerator(style: .heavy)
    private let selectionGenerator = UISelectionFeedbackGenerator()
    private let notificationGenerator = UINotificationFeedbackGenerator()

    // MARK: - Initialization

    private init() {
        // Pre-warm generators
        prepare()
    }

    // MARK: - Preparation

    /// Prepare haptic generators for immediate response.
    ///
    /// Call this before user actions where haptic timing is critical.
    /// The system keeps generators in a ready state for a short time.
    func prepare() {
        impactLight.prepare()
        impactMedium.prepare()
        impactHeavy.prepare()
        selectionGenerator.prepare()
        notificationGenerator.prepare()
    }

    // MARK: - Haptic Actions

    /// Medium impact for primary button taps.
    ///
    /// Use for:
    /// - SPEAK button tap
    /// - Play translation button
    /// - Primary action buttons
    func buttonTap() {
        impactMedium.impactOccurred()
    }

    /// Success notification for completed actions.
    ///
    /// Use for:
    /// - Translation complete
    /// - Copy to clipboard success
    /// - Download complete
    func success() {
        notificationGenerator.notificationOccurred(.success)
    }

    /// Error notification for failed actions.
    ///
    /// Use for:
    /// - Translation failed
    /// - Network error
    /// - Model load failure
    func error() {
        notificationGenerator.notificationOccurred(.error)
    }

    /// Warning notification.
    ///
    /// Use for:
    /// - Low storage warning
    /// - Permission denied
    func warning() {
        notificationGenerator.notificationOccurred(.warning)
    }

    /// Selection feedback for picker/list interactions.
    ///
    /// Use for:
    /// - Language selection
    /// - History item tap
    /// - List row selection
    func selection() {
        selectionGenerator.selectionChanged()
    }

    /// Light impact for subtle feedback.
    ///
    /// Use for:
    /// - TTS playback start
    /// - Recording start
    /// - Minor state changes
    func lightTap() {
        impactLight.impactOccurred()
    }

    /// Heavy impact for significant events.
    ///
    /// Use sparingly for:
    /// - Download complete
    /// - Long-press activation
    func heavyTap() {
        impactHeavy.impactOccurred()
    }

    /// Soft impact with custom intensity.
    ///
    /// - Parameter intensity: 0.0 (silent) to 1.0 (full)
    func softTap(intensity: CGFloat = 0.5) {
        impactLight.impactOccurred(intensity: intensity)
    }
}

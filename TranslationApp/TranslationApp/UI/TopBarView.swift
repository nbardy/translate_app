//
//  TopBarView.swift
//  TranslationApp
//
//  Top navigation bar with history and language selection.
//
//  ## Design
//
//  The top bar provides quick access to:
//  - History (left): Shows past translations
//  - Language selection (right): Change target language
//
//  ## Layout
//
//  ```
//  ┌───────────────────────────────────────────┐
//  │  [🕐]                        [🇪🇸]         │
//  │  History                      ES          │
//  └───────────────────────────────────────────┘
//  ```
//
//  ## Components
//
//  - HistoryBobble: Circular button with clock icon (56pt)
//  - LanguageFlagBobble: Flag with glow animation (72pt)
//
//  ## References
//
//  - ContentView.swift: Parent view
//  - HistoryView.swift: History modal
//  - LanguageSelectionView.swift: Language picker modal
//

import SwiftUI

// MARK: - TopBarView

/// Top bar with history button (left) and language flag (right).
///
/// Provides navigation to history and language selection modals.
/// Optionally shows current location context for culturally-aware translations.
struct TopBarView: View {
    /// Callback when history button is tapped.
    let onHistoryTapped: () -> Void

    /// Callback when language button is tapped.
    let onLanguageTapped: () -> Void

    /// Currently selected target language (displayed on right).
    let selectedLanguage: Language

    /// Current location context (optional, shown if available).
    var locationContext: String? = nil

    @State private var showSettings = false

    var body: some View {
        HStack {
            // History button (top-left)
            HistoryBobble(onTap: onHistoryTapped)

            Spacer()

            // Location context indicator (center, if available)
            if let location = locationContext {
                LocationContextIndicator(location: location)
            }

            Spacer()

            // Settings button (top-center-right)
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .foregroundColor(.primary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            .accessibilityHint("Double tap to open settings")

            // Language flag button (top-right)
            LanguageFlagBobble(
                language: selectedLanguage,
                onTap: onLanguageTapped
            )
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
    }
}

// MARK: - LocationContextIndicator

/// Shows current location context for culturally-aware translations.
///
/// Displays the user's city/country with a location pin icon.
/// This helps users understand that translations are contextual.
struct LocationContextIndicator: View {
    let location: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "location.fill")
                .font(.caption2)
                .foregroundColor(.secondary)

            Text(location)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(.tertiarySystemBackground))
        .cornerRadius(8)
    }
}

// MARK: - HistoryBobble

/// Circular history button with clock icon.
///
/// Features:
/// - 56pt circular button
/// - Clock icon (SF Symbol)
/// - Subtle shadow
struct HistoryBobble: View {
    /// Callback when button is tapped.
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(Color(.tertiarySystemBackground))
                    .frame(width: 56, height: 56)
                    .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)

                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 24))
                    .foregroundColor(.primary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("History")
        .accessibilityHint("Double tap to view past translations")
    }
}

// MARK: - LanguageFlagBobble

/// Language flag button with glow animation.
///
/// Features:
/// - 72pt circular button with flag emoji
/// - Language code label below
/// - Continuous glow animation to draw attention
///
/// Animation:
/// - Scale: 1.0 → 1.1 (1.5s cycle)
/// - Opacity: 0 → 0.5 (breathing effect)
struct LanguageFlagBobble: View {
    /// The language to display (provides flag and code).
    let language: Language

    /// Callback when button is tapped.
    let onTap: () -> Void

    /// Animation state for glow effect.
    @State private var isGlowing = false

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                ZStack {
                    // Glow effect
                    Circle()
                        .fill(Color.accentColor.opacity(0.2))
                        .frame(width: 80, height: 80)
                        .scaleEffect(isGlowing ? 1.1 : 1.0)
                        .opacity(isGlowing ? 0.5 : 0)

                    // Flag circle
                    Circle()
                        .fill(Color(.tertiarySystemBackground))
                        .frame(width: 72, height: 72)
                        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)

                    // Flag emoji
                    Text(language.flag)
                        .font(.system(size: 36))
                }

                // Language code
                Text(language.code.uppercased())
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Current language: \(language.name)")
        .accessibilityHint("Double tap to change target language")
        .onAppear {
            withAnimation(
                Animation.easeInOut(duration: 1.5)
                    .repeatForever(autoreverses: true)
            ) {
                isGlowing = true
            }
        }
    }
}

#Preview("With Location") {
    VStack {
        TopBarView(
            onHistoryTapped: {},
            onLanguageTapped: {},
            selectedLanguage: Language.spanish,
            locationContext: "Tokyo, Japan"
        )
        Spacer()
    }
    .padding()
}

#Preview("Without Location") {
    VStack {
        TopBarView(
            onHistoryTapped: {},
            onLanguageTapped: {},
            selectedLanguage: Language.japanese
        )
        Spacer()
    }
    .padding()
}

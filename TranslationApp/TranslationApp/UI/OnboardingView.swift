//
//  OnboardingView.swift
//  TranslationApp
//
//  First-time user onboarding flow with permissions requests.
//
//  ## Overview
//
//  OnboardingView guides new users through the app's key features
//  and requests necessary permissions (microphone, location).
//
//  - Shows on first launch only (tracked by hasCompletedOnboarding)
//  - 4 information + permission screens with tab navigation
//  - Users can skip to main app at any time
//  - Smooth transitions between screens
//
//  ## Screens
//
//  1. Welcome: App introduction
//  2. Voice Translation: Explain voice-first UX
//  3. Location Context: Explain culturally-aware translations
//  4. Permissions: Request mic + location
//

import SwiftUI
import AVFoundation

// MARK: - OnboardingView

/// First-time user onboarding flow with permission requests.
///
/// Shows on first app launch to explain core features and request
/// necessary permissions. Can be skipped by user.
struct OnboardingView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var currentPage = 0

    let onComplete: () -> Void

    var body: some View {
        TabView(selection: $currentPage) {
            WelcomePage()
                .tag(0)

            VoiceTranslationPage()
                .tag(1)

            LocationContextPage()
                .tag(2)

            PermissionsPage(onComplete: completeOnboarding)
                .tag(3)
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        .overlay(alignment: .topTrailing) {
            Button {
                completeOnboarding()
            } label: {
                Text("Skip")
                    .foregroundColor(.secondary)
                    .fontWeight(.medium)
            }
            .padding()
            .accessibilityLabel("Skip onboarding")
            .accessibilityHint("Go directly to the main app")
        }
    }

    private func completeOnboarding() {
        hasCompletedOnboarding = true
        onComplete()
    }
}

// MARK: - WelcomePage

/// Welcome screen introducing the app.
struct WelcomePage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Icon
            Image(systemName: "globe")
                .font(.system(size: 80))
                .foregroundStyle(.blue.gradient)
                .accessibilityLabel("Globe icon")

            // Title
            Text("Welcome to Translate")
                .font(.largeTitle)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)

            // Description
            Text("Speak naturally and get instant translations in any language")
                .font(.title3)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
            Spacer()

            // Page indicator text
            Text("Swipe to continue →")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.bottom, 40)
        }
        .padding()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - VoiceTranslationPage

/// Voice-first translation explanation screen.
struct VoiceTranslationPage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Icon
            Image(systemName: "mic.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green.gradient)
                .accessibilityLabel("Microphone icon")

            // Title
            Text("Just Tap and Speak")
                .font(.largeTitle)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)

            // Description
            Text("No typing needed. Tap the SPEAK button, say your message, and hear the translation instantly.")
                .font(.title3)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
            Spacer()

            // Page indicator text
            Text("Swipe to continue →")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.bottom, 40)
        }
        .padding()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - LocationContextPage

/// Location-aware translation explanation screen.
struct LocationContextPage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Icon
            Image(systemName: "location.fill")
                .font(.system(size: 80))
                .foregroundStyle(.orange.gradient)
                .accessibilityLabel("Location icon")

            // Title
            Text("Smart Translations")
                .font(.largeTitle)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)

            // Description
            Text("We use your location to provide culturally-aware translations with local expressions and idioms.")
                .font(.title3)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
            Spacer()

            // Page indicator text
            Text("Swipe to continue →")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.bottom, 40)
        }
        .padding()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - PermissionsPage

/// Permission request screen.
///
/// Requests microphone and location permissions with clear explanations.
struct PermissionsPage: View {
    let onComplete: () -> Void

    @State private var micPermissionGranted = false
    @State private var locationPermissionGranted = false
    @State private var micPermissionDetermined = false
    @State private var locationPermissionDetermined = false

    var allPermissionsGranted: Bool {
        micPermissionGranted && locationPermissionGranted
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Title
            Text("One Last Thing")
                .font(.largeTitle)
                .fontWeight(.bold)

            // Subtitle
            Text("We need a couple of permissions to work our magic")
                .font(.title3)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            // Permission rows
            VStack(spacing: 12) {
                PermissionRow(
                    icon: "mic.fill",
                    title: "Microphone",
                    description: "To capture and recognize your voice",
                    isGranted: micPermissionGranted,
                    isDetermined: micPermissionDetermined
                ) {
                    requestMicPermission()
                }

                PermissionRow(
                    icon: "location.fill",
                    title: "Location",
                    description: "For context-aware translations",
                    isGranted: locationPermissionGranted,
                    isDetermined: locationPermissionDetermined
                ) {
                    requestLocationPermission()
                }
            }
            .padding()

            Spacer()

            // Get Started button
            Button {
                onComplete()
            } label: {
                Text("Get Started")
                    .frame(maxWidth: .infinity)
                    .font(.headline)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 40)
            .padding(.bottom, 40)
            .accessibilityLabel("Get started")
            .accessibilityHint("Close onboarding and start using the app")
        }
        .padding()
        .onAppear {
            checkMicPermission()
            checkLocationPermission()
        }
        .accessibilityElement(children: .combine)
    }

    private func checkMicPermission() {
        let status = AVAudioSession.sharedInstance().recordPermission
        switch status {
        case .granted:
            micPermissionGranted = true
            micPermissionDetermined = true
        case .denied:
            micPermissionDetermined = true
        case .undetermined:
            micPermissionDetermined = false
        @unknown default:
            break
        }
    }

    private func checkLocationPermission() {
        let status = LocationService.checkPermissionStatus()
        locationPermissionGranted = status == .authorizedWhenInUse
        locationPermissionDetermined = status != .notDetermined
    }

    private func requestMicPermission() {
        AVAudioSession.sharedInstance().requestRecordPermission { granted in
            DispatchQueue.main.async {
                micPermissionGranted = granted
                micPermissionDetermined = true
            }
        }
    }

    private func requestLocationPermission() {
        Task {
            let granted = await LocationService().requestPermission()
            await MainActor.run {
                locationPermissionGranted = granted
                locationPermissionDetermined = true
            }
        }
    }
}

// MARK: - PermissionRow

/// Individual permission request row.
///
/// Shows permission status and button to request if not yet granted.
struct PermissionRow: View {
    let icon: String
    let title: String
    let description: String
    let isGranted: Bool
    let isDetermined: Bool
    let onRequest: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Icon
            Image(systemName: icon)
                .font(.title2)
                .frame(width: 40)
                .foregroundColor(isGranted ? .green : .blue)

            // Text
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.semibold)
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            // Status
            if isGranted {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .accessibilityLabel("\(title) permission granted")
            } else if isDetermined {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.red)
                    .accessibilityLabel("\(title) permission denied")
            } else {
                Button(action: onRequest) {
                    Text("Allow")
                        .font(.caption)
                        .fontWeight(.semibold)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Allow \(title) permission")
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Previews

#Preview("Onboarding") {
    OnboardingView {
        print("Onboarding completed")
    }
}

#Preview("Welcome Page") {
    WelcomePage()
        .padding()
}

#Preview("Voice Translation Page") {
    VoiceTranslationPage()
        .padding()
}

#Preview("Location Context Page") {
    LocationContextPage()
        .padding()
}

#Preview("Permissions Page") {
    PermissionsPage {
        print("Onboarding completed")
    }
    .padding()
}

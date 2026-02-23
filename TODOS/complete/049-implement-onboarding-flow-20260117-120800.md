# TODO [049]: Implement Onboarding Flow

**Created**: 2026-01-17 12:08:00 UTC
**Status**: completed
**Priority**: low
**Phase**: 2 (Polish)
**Completed**: 2026-01-17 by Haiku Agent

## Description
Create a first-time user onboarding flow that explains the app's core features and requests necessary permissions (microphone, location). This improves user experience by setting expectations before they start using the app.

## Requirements
- [x] Create 3-4 onboarding screens
- [x] Explain voice-first translation concept
- [x] Request microphone permission with context
- [x] Request location permission with context
- [x] Show only on first launch
- [x] Allow skipping if user prefers

## Implementation Summary

**Status: COMPLETED**

### What Was Built
1. **OnboardingView.swift** (406 lines) - Full implementation with:
   - TabView with 4 pages (page indicator automatically shown)
   - WelcomePage: Globe icon, welcome message
   - VoiceTranslationPage: Mic icon, explains tap-and-speak
   - LocationContextPage: Location icon, explains context-aware translations
   - PermissionsPage: Requests mic + location permissions with visual feedback
   - PermissionRow component: Shows status, "Allow" button, checkmark when granted

2. **TranslationApp.swift Integration** - Complete:
   - @AppStorage("hasCompletedOnboarding") state management
   - Routes to OnboardingView on first launch
   - Routes to ContentView after completion
   - Automatic update on AppStorage change

### Design Details
- **Tab Navigation**: Standard iOS page-based onboarding
- **Skip Button**: Always available in top-right (secondary color)
- **Icons with Gradients**: Blue (welcome), green (voice), orange (location)
- **Permission Status**: Visual feedback with green checkmarks
- **Get Started Button**: Prominent button to complete onboarding
- **API Usage**: AVAudioSession.requestRecordPermission() + LocationService

### Completion Criteria Met
✅ Onboarding shows on first launch only (AppStorage persistence)
✅ 3-4 clear, informative pages (4 pages implemented)
✅ Permission requests happen with context (mic, location)
✅ User can skip if desired (Skip button in corner)
✅ Main app loads after onboarding complete (routing in TranslationApp.swift)

## Implementation Notes

**Onboarding Screens:**
1. **Welcome**: "Speak, Translate, Connect" - big animated illustration
2. **Voice Translation**: "Just tap and speak" - explain voice-first
3. **Location Context**: "Smart translations for where you are" - explain location-aware
4. **Permissions**: Request mic + location with clear explanations

**OnboardingView:**
```swift
// In UI/OnboardingView.swift (new file)

import SwiftUI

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
        .tabViewStyle(.page)
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        .overlay(alignment: .topTrailing) {
            Button("Skip") {
                completeOnboarding()
            }
            .padding()
            .foregroundColor(.secondary)
        }
    }

    private func completeOnboarding() {
        hasCompletedOnboarding = true
        onComplete()
    }
}

// MARK: - Onboarding Pages

struct WelcomePage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "globe")
                .font(.system(size: 80))
                .foregroundStyle(.blue.gradient)

            Text("Welcome to Translate")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("Speak naturally and get instant translations in any language")
                .font(.title3)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
            Spacer()
        }
    }
}

struct VoiceTranslationPage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "mic.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green.gradient)

            Text("Just Tap and Speak")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("No typing needed. Tap SPEAK, say your message, and hear the translation instantly.")
                .font(.title3)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
            Spacer()
        }
    }
}

struct LocationContextPage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "location.fill")
                .font(.system(size: 80))
                .foregroundStyle(.orange.gradient)

            Text("Smart Translations")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("We use your location to provide culturally-aware translations with local expressions.")
                .font(.title3)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
            Spacer()
        }
    }
}

struct PermissionsPage: View {
    let onComplete: () -> Void

    @State private var micPermissionGranted = false
    @State private var locationPermissionGranted = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Text("One Last Thing")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("We need a couple of permissions to work our magic")
                .font(.title3)
                .foregroundColor(.secondary)

            VStack(spacing: 16) {
                PermissionRow(
                    icon: "mic.fill",
                    title: "Microphone",
                    description: "To hear what you say",
                    isGranted: micPermissionGranted
                ) {
                    requestMicPermission()
                }

                PermissionRow(
                    icon: "location.fill",
                    title: "Location",
                    description: "For context-aware translations",
                    isGranted: locationPermissionGranted
                ) {
                    requestLocationPermission()
                }
            }
            .padding()

            Spacer()

            Button {
                onComplete()
            } label: {
                Text("Get Started")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 40)
            .padding(.bottom, 40)
        }
    }

    private func requestMicPermission() {
        AVAudioSession.sharedInstance().requestRecordPermission { granted in
            DispatchQueue.main.async {
                micPermissionGranted = granted
            }
        }
    }

    private func requestLocationPermission() {
        // Use LocationService to request permission
        Task {
            let granted = await LocationService().requestPermission()
            await MainActor.run {
                locationPermissionGranted = granted
            }
        }
    }
}

struct PermissionRow: View {
    let icon: String
    let title: String
    let description: String
    let isGranted: Bool
    let onRequest: () -> Void

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title2)
                .frame(width: 40)
                .foregroundColor(isGranted ? .green : .blue)

            VStack(alignment: .leading) {
                Text(title)
                    .fontWeight(.medium)
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if isGranted {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
            } else {
                Button("Allow") {
                    onRequest()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}
```

**Integration in TranslationApp.swift:**
```swift
@main
struct TranslationApp: App {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    var body: some Scene {
        WindowGroup {
            if hasCompletedOnboarding {
                ContentView()
            } else {
                OnboardingView {
                    // Animation to main content
                }
            }
        }
    }
}
```

**Files to create:**
1. `TranslationApp/TranslationApp/UI/OnboardingView.swift` (new)

**Files to modify:**
1. `TranslationApp/TranslationApp/App/TranslationApp.swift` - add onboarding check

## Completion Criteria
- Onboarding shows on first launch only
- 3-4 clear, informative pages
- Permission requests happen with context
- User can skip if desired
- Main app loads after onboarding complete

## References
- MASTER_DESIGN.md:628-655 (design principles)
- Apple Human Interface Guidelines: Onboarding

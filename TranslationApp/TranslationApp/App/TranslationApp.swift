import SwiftUI

@main
struct TranslationApp: App {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    /// Tracks if app was launched from widget (should start recording).
    @State private var shouldStartRecording = false

    var body: some Scene {
        WindowGroup {
            if hasCompletedOnboarding {
                ContentView()
                    .onOpenURL { url in
                        handleWidgetURL(url)
                    }
            } else {
                OnboardingView {
                    // Onboarding completion handled by AppStorage update
                }
            }
        }
    }

    /// Handle deep links from the widget.
    ///
    /// Widget uses `translate://speak` to launch directly into recording mode.
    private func handleWidgetURL(_ url: URL) {
        guard url.scheme == "translate" else { return }

        switch url.host {
        case "speak":
            // Widget wants to start translation - post notification
            NotificationCenter.default.post(
                name: .widgetDidRequestTranslation,
                object: nil
            )
        default:
            break
        }
    }
}

// MARK: - Widget Notification

extension Notification.Name {
    /// Posted when the widget launches the app for translation.
    static let widgetDidRequestTranslation = Notification.Name("widgetDidRequestTranslation")
}

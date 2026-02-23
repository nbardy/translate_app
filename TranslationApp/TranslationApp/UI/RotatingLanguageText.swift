//
//  RotatingLanguageText.swift
//  TranslationApp
//
//  Animated text showing "SPEAK" in different languages.
//
//  ## Design
//
//  Shows "SPEAK" translated into different languages, rotating
//  every 3 seconds with a fade animation. Serves as ambient
//  decoration and reinforces the multilingual nature of the app.
//
//  ## Animation Timing
//
//  - Cycle duration: 3 seconds per language
//  - Fade out: 0.4s ease-out
//  - Pause: 0.1s (at opacity 0)
//  - Fade in: 0.4s ease-in
//
//  ## Usage
//
//  ```swift
//  RotatingLanguageText(languages: [
//      .english, .spanish, .french, .japanese
//  ])
//  ```
//
//  ## References
//
//  - ContentView.swift: Parent view
//  - Models.swift: Language.speakWord translations
//

import SwiftUI

// MARK: - RotatingLanguageText

/// Rotating text showing "SPEAK" translated into different languages.
///
/// Changes every 3 seconds with a fade animation. Displays the
/// localized "speak" word in large text with the language name below.
struct RotatingLanguageText: View {
    /// Array of languages to cycle through.
    let languages: [Language]

    /// Current index in the languages array.
    @State private var currentIndex = 0

    /// Opacity for fade animation.
    @State private var opacity: Double = 1.0

    /// Timer that fires every 3 seconds to advance the language.
    private let timer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 4) {
            Text(languages.isEmpty ? "" : languages[currentIndex].speakWord)
                .font(.system(size: 48, weight: .light))
                .foregroundColor(.secondary)
                .opacity(opacity)
                .animation(.easeInOut(duration: 0.5), value: opacity)

            Text(languages.isEmpty ? "" : languages[currentIndex].name)
                .font(.caption)
                .foregroundColor(.secondary.opacity(0.7))
                .opacity(opacity)
        }
        .onReceive(timer) { _ in
            guard !languages.isEmpty else { return }

            // Fade out
            withAnimation(.easeOut(duration: 0.4)) {
                opacity = 0
            }

            // Change language and fade in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                currentIndex = (currentIndex + 1) % languages.count
                withAnimation(.easeIn(duration: 0.4)) {
                    opacity = 1.0
                }
            }
        }
    }
}

#Preview {
    VStack {
        Spacer()
        RotatingLanguageText(languages: [
            .english,
            .spanish,
            .french,
            .japanese,
            .german
        ])
        Spacer()
    }
}

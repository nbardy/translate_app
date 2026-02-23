//
//  TranslationCard.swift
//  TranslationApp
//
//  Translation result card displayed after speech is processed.
//
//  ## Design
//
//  The card slides up from the bottom of the screen containing:
//  - Input text (what the user said)
//  - Translated text (larger, accent color)
//  - Play button (TTS, with glow animation)
//  - Secondary actions (Copy, New)
//
//  ## Layout
//
//  ```
//  ┌─────────────────────────────────────┐
//  │ You said:                           │
//  │ [Input text]                        │
//  │ ────────────────────────────────────│
//  │ Translation:                        │
//  │ [Translated text]                   │
//  │                                     │
//  │     [🔊 Play Button]                │
//  │                                     │
//  │     [Copy]    [New]                 │
//  └─────────────────────────────────────┘
//  ```
//
//  ## References
//
//  - MASTER_DESIGN.md: Card layout specifications
//  - ContentView.swift: Card presentation animation
//

import SwiftUI

// MARK: - TranslationCard

/// Translation result card that slides up from the bottom after speech is processed.
///
/// Displays the input text, translated output, and action buttons for
/// playback, copying, and starting a new translation.
///
/// Features:
/// - Staggered fade-in animation for text elements
/// - Divider appears with text
/// - Play button pulsing glow (scale 1.0 → 1.1 every 1.5s)
///
/// Animation timing (per MASTER_DESIGN):
/// - Input text fades in: 200ms, starts immediately
/// - Divider appears: with input text
/// - Translated text fades in: 300ms, delayed by 100ms
struct TranslationCard: View {
    /// The user's spoken input text.
    let inputText: String

    /// The translated output text.
    let translatedText: String

    /// Detected source language (optional).
    let sourceLanguage: Language?

    /// Target translation language.
    let targetLanguage: Language

    /// Callback when the play (TTS) button is tapped.
    let onPlayTapped: () -> Void

    /// Callback when the copy button is tapped.
    let onCopyTapped: () -> Void

    /// Callback when the new input button is tapped.
    let onNewInputTapped: () -> Void

    /// Translation context warning status (idioms, cultural context, etc)
    let warningStatus: WarningCheckResult

    /// Whether the input section is visible.
    @State private var showInputText = false

    /// Whether to show the warning sheet.
    @State private var showWarningSheet = false

    /// Whether the translation section is visible.
    @State private var showTranslatedText = false

    /// Whether copy confirmation is shown.
    @State private var showCopyConfirmation = false

    var body: some View {
        VStack(spacing: 20) {
            // Input text (what user said) - fades in first
            VStack(alignment: .leading, spacing: 8) {
                // Source language label with flag
                HStack(spacing: 6) {
                    if let source = sourceLanguage {
                        Text(source.flag)
                            .font(.body)
                        Text(source.name.uppercased())
                            .font(.caption)
                            .fontWeight(.semibold)
                    } else {
                        Text("INPUT")
                            .font(.caption)
                            .fontWeight(.semibold)
                    }
                    Spacer()
                }
                .foregroundColor(.secondary)
                .opacity(showInputText ? 1 : 0)

                Text(inputText)
                    .font(.title2)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .opacity(showInputText ? 1 : 0)
            }

            // Divider appears with input text
            Rectangle()
                .fill(Color.secondary.opacity(0.2))
                .frame(height: 1)
                .opacity(showInputText ? 1 : 0)

            // Translated text (larger, emphasized) - fades in after input
            VStack(alignment: .leading, spacing: 8) {
                // Target language label with flag
                HStack(spacing: 6) {
                    Text(targetLanguage.flag)
                        .font(.body)
                    Text(targetLanguage.name.uppercased())
                        .font(.caption)
                        .fontWeight(.semibold)
                    Spacer()
                }
                .foregroundColor(.secondary)
                .opacity(showTranslatedText ? 1 : 0)

                HStack(alignment: .top, spacing: 12) {
                    Text(translatedText)
                        .font(.title)
                        .fontWeight(.regular)
                        .foregroundColor(.accentColor)
                        .multilineTextAlignment(.leading)

                    ContextIndicatorView(status: warningStatus) {
                        showWarningSheet = true
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(showTranslatedText ? 1 : 0)
            }

            // Play button with glow animation
            PlayButton(onTap: onPlayTapped)
                .padding(.vertical, 10)

            // Secondary action buttons
            HStack(spacing: 16) {
                // Copy button with confirmation feedback
                CopyButton(
                    text: translatedText,
                    showConfirmation: $showCopyConfirmation,
                    onCopy: onCopyTapped
                )

                // Share button
                ShareButton(inputText: inputText, translatedText: translatedText)

                // New input button
                SecondaryButton(
                    systemImage: "mic.fill",
                    label: "New",
                    action: onNewInputTapped
                )
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(.secondarySystemBackground))
                .shadow(color: .black.opacity(0.15), radius: 20, x: 0, y: -5)
        )
        .onAppear {
            // Input text fades in first (200ms)
            withAnimation(.easeOut(duration: 0.2)) {
                showInputText = true
            }
            // Translated text fades in after (300ms, with 100ms delay)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.easeOut(duration: 0.3)) {
                    showTranslatedText = true
                }
            }
        }
        .sheet(isPresented: $showWarningSheet) {
            ContextWarningSheet(status: warningStatus)
        }
    }
}

// MARK: - PlayButton

/// Glowing play button for text-to-speech playback.
///
/// Features:
/// - 64pt circular button with speaker icon
/// - Continuous glow animation (scale + fade)
/// - Press feedback (0.95 scale)
///
/// Animation:
/// - Scale oscillates 1.0 → 1.05
/// - Glow ring fades 0.5 → 0
struct PlayButton: View {
    /// Callback when button is tapped.
    let onTap: () -> Void

    /// Animation state for glow effect.
    @State private var isAnimating = false

    /// Press state for tap feedback.
    @State private var isPressing = false

    var body: some View {
        Button(action: {
            HapticManager.shared.buttonTap()
            withAnimation(.easeInOut(duration: 0.1)) {
                isPressing = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.easeInOut(duration: 0.1)) {
                    isPressing = false
                }
                onTap()
            }
        }) {
            ZStack {
                // Glow effect
                Circle()
                    .fill(Color.accentColor.opacity(0.3))
                    .frame(width: 80, height: 80)
                    .scaleEffect(isAnimating ? 1.2 : 1.0)
                    .opacity(isAnimating ? 0 : 0.5)

                // Main button
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 64, height: 64)
                    .overlay(
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundColor(.white)
                    )
                    .scaleEffect(isPressing ? 0.95 : (isAnimating ? 1.05 : 1.0))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Play translation")
        .accessibilityHint("Double tap to hear the translation spoken aloud")
        .onAppear {
            withAnimation(
                Animation.easeInOut(duration: 1.5)
                    .repeatForever(autoreverses: true)
            ) {
                isAnimating = true
            }
        }
    }
}

// MARK: - SecondaryButton

/// Secondary action button used for copy and new input actions.
///
/// Features:
/// - SF Symbol icon above text label
/// - Subdued secondary color
/// - Minimum 56x56pt touch target (Apple HIG + spec requirement)
struct SecondaryButton: View {
    /// SF Symbol name for the icon.
    let systemImage: String

    /// Button label text.
    let label: String

    /// Callback when button is tapped.
    let action: () -> Void

    var body: some View {
        Button(action: {
            HapticManager.shared.lightTap()
            action()
        }) {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 20))
                Text(label)
                    .font(.caption)
            }
            .foregroundColor(.secondary)
            .frame(minWidth: 56, minHeight: 56)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint("Double tap to \(label.lowercased())")
    }
}

// MARK: - CopyButton

/// Copy button with confirmation feedback.
///
/// Features:
/// - Copies text to clipboard on tap
/// - Shows "Copied" with checkmark icon for 2 seconds
/// - Haptic feedback on copy
/// - Minimum 56x56pt touch target
struct CopyButton: View {
    /// Text to copy to clipboard.
    let text: String

    /// Whether to show confirmation feedback.
    @Binding var showConfirmation: Bool

    /// Callback when copy is tapped (for custom logic).
    let onCopy: () -> Void

    var body: some View {
        Button(action: {
            HapticManager.shared.success()
            UIPasteboard.general.string = text
            showConfirmation = true
            onCopy()

            // Auto-dismiss confirmation after 2 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                showConfirmation = false
            }
        }) {
            VStack(spacing: 6) {
                Image(systemName: showConfirmation ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 20))
                Text(showConfirmation ? "Copied" : "Copy")
                    .font(.caption)
            }
            .foregroundColor(showConfirmation ? .green : .secondary)
            .frame(minWidth: 56, minHeight: 56)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Copy translation")
        .accessibilityHint("Double tap to copy the translation to clipboard")
    }
}

// MARK: - ShareButton

/// Share button that opens iOS share sheet.
///
/// Features:
/// - Opens native iOS share sheet
/// - Includes input and translated text
/// - Minimum 56x56pt touch target
struct ShareButton: View {
    /// The original input text.
    let inputText: String

    /// The translated text.
    let translatedText: String

    /// Formatted text for sharing.
    private var shareText: String {
        "\(inputText)\n\n\(translatedText)"
    }

    var body: some View {
        ShareLink(item: shareText) {
            VStack(spacing: 6) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 20))
                Text("Share")
                    .font(.caption)
            }
            .foregroundColor(.secondary)
            .frame(minWidth: 56, minHeight: 56)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Share translation")
        .accessibilityHint("Double tap to open share options")
    }
}

#Preview {
    VStack {
        Spacer()
        TranslationCard(
            inputText: "Hello, how are you?",
            translatedText: "Hola, \u{00BF}c\u{00F3}mo est\u{00E1}s?",
            sourceLanguage: .english,
            targetLanguage: .spanish,
            onPlayTapped: { print("Play tapped") },
            onCopyTapped: { print("Copy tapped") },
            onNewInputTapped: { print("New input tapped") },
            warningStatus: .ok
        )
    }
    .padding()
    .background(Color(.systemBackground))
}

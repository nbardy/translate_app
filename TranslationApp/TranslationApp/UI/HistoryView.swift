//
//  HistoryView.swift
//  TranslationApp
//
//  Translation history modal showing recent translation pairs.
//
//  ## Design
//
//  Shows recent translations with:
//  - Relative timestamp ("2 min ago")
//  - Source → target language flags
//  - Original text
//  - Translated text (with accent color bar)
//  - Play button for TTS replay
//
//  ## Layout
//
//  ```
//  ┌─────────────────────────────────────┐
//  │   🗑️   History              Done   │
//  ├─────────────────────────────────────┤
//  │ 2 min ago             🇺🇸 → 🇪🇸  🔊 │
//  │ Hello, how are you?                 │
//  │ │ Hola, ¿cómo estás?                │
//  ├─────────────────────────────────────┤
//  │ 5 min ago             🇺🇸 → 🇯🇵  🔊 │
//  │ Where is the train station?         │
//  │ │ 駅はどこですか？                    │
//  └─────────────────────────────────────┘
//  ```
//
//  ## Features
//
//  - Tap row: Display translation in main card
//  - Tap 🔊: Play translation via TTS
//  - Tap 🗑️: Clear all history
//  - History persisted to UserDefaults (max 50 items)
//
//  ## References
//
//  - TranslationViewModel.swift: History storage and TTS
//  - Models.swift: TranslationHistoryItem definition
//  - TopBarView.swift: Presents this modal
//

import SwiftUI

// MARK: - HistoryView

/// Translation history modal showing recent translation pairs.
///
/// Displays past translations with timestamps, language flags,
/// play button for TTS, and clear history option.
struct HistoryView: View {
    /// Array of history items (most recent first).
    let history: [TranslationHistoryItem]

    /// Callback when a history item is selected (displays in card).
    let onSelectItem: (TranslationHistoryItem) -> Void

    /// Callback when play button is tapped (speaks translation).
    let onPlayItem: (TranslationHistoryItem) -> Void

    /// Callback when clear history is tapped.
    let onClearHistory: () -> Void

    /// Callback to dismiss the modal.
    let onDismiss: () -> Void

    /// Show clear confirmation alert.
    @State private var showClearConfirmation = false

    var body: some View {
        NavigationView {
            Group {
                if history.isEmpty {
                    EmptyHistoryView()
                } else {
                    List(history) { item in
                        HistoryItemRow(
                            item: item,
                            onPlay: {
                                HapticManager.shared.lightTap()
                                onPlayItem(item)
                            }
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            HapticManager.shared.selection()
                            onSelectItem(item)
                            onDismiss()
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !history.isEmpty {
                        Button {
                            showClearConfirmation = true
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                        }
                        .accessibilityLabel("Delete all")
                        .accessibilityHint("Double tap to clear all translation history")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        onDismiss()
                    }
                }
            }
            .alert("Clear History?", isPresented: $showClearConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Clear", role: .destructive) {
                    onClearHistory()
                }
            } message: {
                Text("This will delete all \(history.count) translations from history.")
            }
        }
    }
}

// MARK: - EmptyHistoryView

/// Empty state displayed when no translations exist yet.
///
/// Shows a clock icon and helpful text encouraging the user
/// to make their first translation.
struct EmptyHistoryView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 48))
                .foregroundColor(.secondary.opacity(0.5))

            Text("No translations yet")
                .font(.title3)
                .foregroundColor(.secondary)

            Text("Your translation history will appear here")
                .font(.caption)
                .foregroundColor(.secondary.opacity(0.7))
        }
    }
}

// MARK: - HistoryItemRow

/// Individual history item row displaying a translation pair.
///
/// Layout:
/// - Row 1: Relative timestamp + language flags + play button
/// - Row 2: Original input text
/// - Row 3: Translated text with accent color bar
struct HistoryItemRow: View {
    /// The history item to display.
    let item: TranslationHistoryItem

    /// Callback when play button is tapped.
    let onPlay: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Timestamp and play button row
            HStack {
                Text(item.timestamp, style: .relative)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                Text("\(item.sourceLanguage.flag) \u{2192} \(item.targetLanguage.flag)")
                    .font(.caption)

                // Play button
                Button {
                    onPlay()
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.accentColor)
                        .padding(.leading, 8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Play \(item.targetLanguage.name) translation")
                .accessibilityHint("Double tap to hear the translation")
            }

            // Input text
            Text(item.inputText)
                .font(.body)
                .foregroundColor(.primary)
                .lineLimit(2)

            // Translation
            HStack {
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(width: 3)

                Text(item.translatedText)
                    .font(.body)
                    .foregroundColor(.accentColor)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 8)
        .accessibilityLabel("Translation from \(item.sourceLanguage.name) to \(item.targetLanguage.name)")
        .accessibilityValue("\(item.inputText) translates to \(item.translatedText)")
    }
}

#Preview {
    HistoryView(
        history: [
            TranslationHistoryItem(
                id: UUID(),
                timestamp: Date().addingTimeInterval(-120),
                inputText: "Hello, how are you?",
                translatedText: "Hola, \u{00BF}c\u{00F3}mo est\u{00E1}s?",
                sourceLanguage: .english,
                targetLanguage: .spanish
            ),
            TranslationHistoryItem(
                id: UUID(),
                timestamp: Date().addingTimeInterval(-300),
                inputText: "Where is the train station?",
                translatedText: "\u{99C5}\u{306F}\u{3069}\u{3053}\u{3067}\u{3059}\u{304B}\u{FF1F}",
                sourceLanguage: .english,
                targetLanguage: .japanese
            )
        ],
        onSelectItem: { _ in print("Selected") },
        onPlayItem: { _ in print("Play") },
        onClearHistory: { print("Clear") },
        onDismiss: {}
    )
}

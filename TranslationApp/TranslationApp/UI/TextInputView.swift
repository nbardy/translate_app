//
//  TextInputView.swift
//  TranslationApp
//
//  Text input fallback for when speech recognition is unavailable or
//  when users prefer typing over speaking.
//
//  ## Design Philosophy
//
//  This is a fallback, not the primary input method:
//  - Speech is the main input (SPEAK button)
//  - Text input is secondary (small keyboard icon)
//  - Keep it minimal and unobtrusive
//

import SwiftUI

// MARK: - TextInputView

/// Sheet view for text-based translation input.
///
/// Provides a simple text field for users who:
/// - Prefer typing over speaking
/// - Are in environments where speech isn't practical
/// - Need to translate clipboard content
struct TextInputView: View {
    // MARK: - Properties

    /// Binding to control sheet presentation.
    @Binding var isPresented: Bool

    /// Callback when user submits text for translation.
    let onSubmit: (String) -> Void

    /// The text being entered.
    @State private var inputText = ""

    /// Focus state for keyboard management.
    @FocusState private var isFocused: Bool

    // MARK: - Body

    var body: some View {
        VStack(spacing: 16) {
            // Header with title and cancel button
            headerView

            // Multi-line text input
            textInputField

            // Action buttons row
            buttonRow
        }
        .padding()
        .presentationDetents([.height(240)])
        .presentationDragIndicator(.visible)
        .onAppear {
            // Auto-focus the text field for immediate typing
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isFocused = true
            }
        }
    }

    // MARK: - View Components

    /// Header with title and cancel button.
    private var headerView: some View {
        HStack {
            Text("Type to Translate")
                .font(.headline)
            Spacer()
            Button("Cancel") {
                isPresented = false
            }
            .foregroundColor(.secondary)
        }
    }

    /// Multi-line text input field.
    private var textInputField: some View {
        TextField("Enter text to translate...", text: $inputText, axis: .vertical)
            .textFieldStyle(.roundedBorder)
            .lineLimit(3...6)
            .focused($isFocused)
            .submitLabel(.done)
            .onSubmit {
                submitText()
            }
    }

    /// Row of action buttons.
    private var buttonRow: some View {
        HStack(spacing: 12) {
            // Paste from clipboard button
            if UIPasteboard.general.hasStrings {
                Button {
                    pasteFromClipboard()
                } label: {
                    Image(systemName: "doc.on.clipboard")
                    Text("Paste")
                }
                .buttonStyle(.bordered)
            }

            Spacer()

            // Submit button
            Button {
                submitText()
            } label: {
                HStack {
                    Image(systemName: "arrow.right.circle.fill")
                    Text("Translate")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    // MARK: - Actions

    /// Submit the entered text for translation.
    private func submitText() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        HapticManager.shared.lightTap()
        onSubmit(trimmed)
        inputText = ""
        isPresented = false
    }

    /// Paste text from clipboard.
    private func pasteFromClipboard() {
        if let clipboardText = UIPasteboard.general.string {
            inputText = clipboardText
            HapticManager.shared.lightTap()
        }
    }
}

// MARK: - Preview

#Preview {
    Text("Main Content")
        .sheet(isPresented: .constant(true)) {
            TextInputView(isPresented: .constant(true)) { text in
                print("Translate: \(text)")
            }
        }
}

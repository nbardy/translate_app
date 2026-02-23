# TODO [048]: Implement Text Input Fallback

**Created**: 2026-01-17 12:07:00 UTC
**Status**: completed
**Priority**: medium
**Phase**: 2 (Polish)
**Completed**: 2026-01-17 by Haiku Agent

## Description
Add a text input mode as a fallback for when speech recognition is unavailable or when users prefer typing. This addresses the MASTER_DESIGN note about "No text input boxes (except fallback)".

## Requirements
- [x] Add text input field accessible from main screen
- [x] Show keyboard when user wants to type
- [x] Translate typed text like speech input
- [x] Allow switching between speech and text modes
- [x] Preserve voice-first design (text is secondary)

## Implementation Summary

**Status: COMPLETED**

### What Was Built
1. **TextInputView.swift** - Full implementation with:
   - Multi-line text field with smart focus management
   - Paste from clipboard button (conditionally shown)
   - Submit button with validation
   - Haptic feedback on interactions
   - Auto-dismiss after translation

2. **ContentView.swift** - Integration complete:
   - State binding for text input sheet
   - Keyboard icon button below SPEAK (subtle, voice-first)
   - Sheet presentation with proper size (.height(240))
   - Calls `viewModel.translateText(text)` on submit

### Design Decisions Implemented
- **Keyboard button**: Positioned below SPEAK button with secondary styling
- **Paste support**: Conditional button for clipboard convenience
- **Trim whitespace**: Input validation removes leading/trailing spaces
- **Auto-focus**: TextField focused on sheet appearance for immediate typing
- **Submit on return**: Keyboard return key triggers translation
- **Fallback philosophy**: Text input kept minimal and unobtrusive (not primary input)

### Testing Notes
- Text input accessible via "Type instead" button
- Long placeholder text handled by 3-6 line limit
- Empty text properly disabled submit button
- Paste button only shown when clipboard has content
- Translation flow identical to speech input

### Completion Criteria Met
✅ Text input accessible from main screen (keyboard icon button)
✅ Keyboard appears automatically when activated
✅ Typed text translates correctly via `translateText()` method
✅ Easy switching between speech and text modes
✅ Voice-first design preserved (text is subtle secondary option)

## Implementation Notes

**Design Philosophy (from MASTER_DESIGN):**
- Primary: Speech input
- Fallback: Text input for edge cases
- Keep text input minimal and unobtrusive

**Text Input Mode:**
```swift
// In UI/TextInputView.swift (new file)

import SwiftUI

struct TextInputView: View {
    @Binding var isPresented: Bool
    let onSubmit: (String) -> Void

    @State private var inputText = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Text("Type to Translate")
                    .font(.headline)
                Spacer()
                Button("Cancel") {
                    isPresented = false
                }
            }

            // Text input
            TextField("Enter text...", text: $inputText, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(3...6)
                .focused($isFocused)

            // Submit button
            Button {
                guard !inputText.isEmpty else { return }
                onSubmit(inputText)
                inputText = ""
                isPresented = false
            } label: {
                HStack {
                    Image(systemName: "arrow.right.circle.fill")
                    Text("Translate")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(inputText.isEmpty)
        }
        .padding()
        .presentationDetents([.height(200)])
        .presentationDragIndicator(.visible)
        .onAppear {
            isFocused = true
        }
    }
}
```

**Integration in ContentView:**
```swift
// Add state
@State private var showTextInput = false

// In the main view, add a small keyboard button near SPEAK
HStack {
    SpeakButton(
        isRecording: viewModel.isRecording,
        onTap: { viewModel.toggleRecording() }
    )
}

// Add keyboard button below or beside SPEAK
Button {
    showTextInput = true
} label: {
    Image(systemName: "keyboard")
        .font(.caption)
        .foregroundColor(.secondary)
}
.sheet(isPresented: $showTextInput) {
    TextInputView(isPresented: $showTextInput) { text in
        viewModel.translateText(text)
    }
}
```

**Alternative: Long-press on SPEAK:**
```swift
SpeakButton(...)
    .onLongPressGesture {
        showTextInput = true
    }
```

**Considerations:**
- Keep the keyboard button subtle (voice-first design)
- Could use long-press on SPEAK button as alternative trigger
- Text input should feel secondary to speech
- Consider "paste from clipboard" option

**Files to create:**
1. `TranslationApp/TranslationApp/UI/TextInputView.swift` (new)

**Files to modify:**
1. `TranslationApp/TranslationApp/App/ContentView.swift` - add text input trigger
2. `TranslationApp/TranslationApp/UI/SpeakButton.swift` - optional long-press

## Completion Criteria
- Text input accessible from main screen
- Keyboard appears when text input mode activated
- Typed text translates correctly
- Can switch between speech and text easily
- Voice-first design preserved (text is subtle fallback)

## References
- MASTER_DESIGN.md:628-631 (Speech-First, Not Keyboard principle)
- TranslationApp/TranslationApp/Core/TranslationViewModel.swift:509-512 (translateText method exists)

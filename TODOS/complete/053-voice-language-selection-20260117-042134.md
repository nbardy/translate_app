# TODO [053]: Implement Voice-Based Language Selection

**Created**: 2026-01-17 04:21:34 UTC
**Status**: ready
**Priority**: MEDIUM
**Phase**: 2 (Polish)

## Description
Add voice-based language selection as specified in MASTER_DESIGN. Users should be able to say "Chinese", "Spanish", "French" etc. to change the target language without tapping through a list.

## Requirements
- [ ] Add "Say a language" option to LanguageSelectionView
- [ ] Use WhisperRunner to capture language name
- [ ] Parse language name from transcription
- [ ] Match to supported language
- [ ] Provide feedback on selection
- [ ] Handle unrecognized language names gracefully

## Implementation Notes

**From MASTER_DESIGN (lines 139-158):**
> **Option A: Voice-based selection**
> - "Say the language you want"
> - User speaks: "Chinese" / "Mandarin" / "Spanish" / "French"
> - ASR recognizes language name
> - **Sets as target translation language**
> - **Visual feedback**: Flag updates, glow effect pulses to confirm

**Language Name Mapping:**
```swift
// In Core/SupportedLanguages.swift or similar

struct LanguageMatcher {
    static let languageAliases: [String: SupportedLanguage] = [
        // English names
        "chinese": .chineseSimplified,
        "mandarin": .chineseSimplified,
        "cantonese": .chineseTraditional,
        "spanish": .spanish,
        "french": .french,
        "german": .german,
        "japanese": .japanese,
        "korean": .korean,
        "italian": .italian,
        "portuguese": .portuguese,
        "russian": .russian,
        "arabic": .arabic,
        "hindi": .hindi,

        // Native names (for users saying their own language)
        "español": .spanish,
        "français": .french,
        "deutsch": .german,
        "日本語": .japanese,
        "한국어": .korean,
        "中文": .chineseSimplified,
        "العربية": .arabic,
        // ... more
    ]

    static func match(_ text: String) -> SupportedLanguage? {
        let normalized = text.lowercased().trimmingCharacters(in: .whitespaces)
        return languageAliases[normalized]
    }
}
```

**Voice Selection UI Flow:**
```swift
// In LanguageSelectionView.swift

struct VoiceLanguageSelector: View {
    @State private var isListening = false
    @State private var recognizedText = ""
    @State private var matchedLanguage: SupportedLanguage?
    @State private var showError = false

    let whisperRunner: WhisperRunner
    let onLanguageSelected: (SupportedLanguage) -> Void

    var body: some View {
        VStack(spacing: 16) {
            // Mic icon
            Image(systemName: isListening ? "mic.fill" : "mic")
                .font(.system(size: 48))
                .foregroundStyle(isListening ? .red : .blue)
                .scaleEffect(isListening ? 1.1 : 1.0)
                .animation(.easeInOut(duration: 0.3).repeatForever(), value: isListening)

            // Instruction
            Text(isListening ? "Listening..." : "Say a language name")
                .font(.headline)

            // Recognized text (if any)
            if !recognizedText.isEmpty {
                Text("\"\(recognizedText)\"")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // Tap to speak button
            Button {
                startListening()
            } label: {
                Text(isListening ? "Tap to stop" : "Tap to speak")
            }
            .buttonStyle(.bordered)
            .disabled(isListening && matchedLanguage != nil)
        }
        .padding()
        .alert("Language not found", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("We didn't recognize \"\(recognizedText)\". Try saying \"Spanish\" or \"French\".")
        }
    }

    private func startListening() {
        isListening = true

        Task {
            do {
                let result = try await whisperRunner.transcribe(duration: 3.0)
                recognizedText = result.text

                if let language = LanguageMatcher.match(result.text) {
                    matchedLanguage = language
                    onLanguageSelected(language)
                    HapticManager.shared.successTap()
                } else {
                    showError = true
                    HapticManager.shared.errorTap()
                }
            } catch {
                showError = true
            }

            isListening = false
        }
    }
}
```

**Integration:**
1. Add `VoiceLanguageSelector` at top of LanguageSelectionView
2. Show divider "or select from list"
3. Keep existing list below as fallback

**Files to create:**
1. `TranslationApp/TranslationApp/Core/LanguageMatcher.swift` (new)

**Files to modify:**
1. `TranslationApp/TranslationApp/UI/LanguageSelectionView.swift` - add voice option
2. `TranslationApp/TranslationApp/Core/WhisperRunner.swift` - add short duration mode if needed

## Completion Criteria
- User can tap mic in language selection
- Speaking "Spanish" sets Spanish as target
- Unrecognized names show helpful error
- Voice selection feels faster than scrolling
- Works for at least top 15 languages

## References
- MASTER_DESIGN.md:139-158 (Language Selection spec)
- TranslationApp/TranslationApp/UI/LanguageSelectionView.swift
- TranslationApp/TranslationApp/Core/WhisperRunner.swift

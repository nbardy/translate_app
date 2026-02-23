# TODO [056]: Show Detected Source Language

**Created**: 2026-01-17 04:21:34 UTC
**Status**: ready
**Priority**: MEDIUM
**Phase**: 2 (Polish)

## Description
Display the detected source language to users after speech recognition. When Whisper detects "English" or "Spanish", show this in the UI so users know their speech was understood correctly. This improves trust and helps catch language detection errors.

## Requirements
- [ ] Capture detected language from WhisperRunner
- [ ] Display language name/flag on TranslationCard
- [ ] Show language inline with input text
- [ ] Handle "unknown" language gracefully

## Implementation Notes

**Current Flow:**
1. User speaks
2. Whisper transcribes + detects language
3. TranslateGemma translates to target
4. UI shows input → output

**Enhanced Flow:**
1. User speaks
2. Whisper transcribes + detects language
3. **UI shows detected language** ← NEW
4. TranslateGemma translates to target
5. UI shows input → output with language labels

**WhisperRunner Update:**
The WhisperRunner likely already returns detected language. Verify and expose:

```swift
// In WhisperRunner.swift

struct WhisperResult {
    let text: String
    let detectedLanguage: String  // e.g., "en", "es", "ja"
    let confidence: Float?

    var languageDisplayName: String {
        Locale.current.localizedString(forLanguageCode: detectedLanguage)
            ?? detectedLanguage
    }
}
```

**TranslationCard Enhancement:**
```swift
// In TranslationCard.swift

struct TranslationCard: View {
    let inputText: String
    let translatedText: String
    let sourceLanguage: String?  // NEW: e.g., "English"
    let targetLanguage: String   // e.g., "Spanish"
    // ... existing props

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Input section with detected language
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    // Language label
                    if let source = sourceLanguage {
                        Text(source)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)
                    }

                    // Input text
                    Text(inputText)
                        .font(.title3)
                }
                Spacer()
            }

            Divider()

            // Output section with target language
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    // Target language label
                    Text(targetLanguage)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .textCase(.uppercase)

                    // Translated text
                    Text(translatedText)
                        .font(.title2)
                        .fontWeight(.medium)
                }
                Spacer()
            }

            // ... rest of card (buttons, etc.)
        }
    }
}
```

**Visual Layout:**
```
┌─────────────────────────────────────┐
│ ENGLISH                             │ ← Detected language
│ "Hello, how are you?"               │
│                                     │
│ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─  │
│                                     │
│ SPANISH                             │ ← Target language
│ "Hola, ¿cómo estás?"                │
│                                     │
│     [🔊 HEAR TRANSLATION 🔊]       │
│                                     │
│  [📋 COPY] [🎤 NEW]                 │
│                                     │
└─────────────────────────────────────┘
```

**TranslationViewModel Update:**
```swift
// Track detected language
@Published var detectedSourceLanguage: String?

func processTranscription(_ result: WhisperResult) {
    detectedSourceLanguage = result.languageDisplayName
    inputText = result.text
    // Continue with translation...
}
```

**Files to modify:**
1. `TranslationApp/TranslationApp/Core/WhisperRunner.swift` - verify language exposed
2. `TranslationApp/TranslationApp/Core/TranslationViewModel.swift` - track detected language
3. `TranslationApp/TranslationApp/UI/TranslationCard.swift` - display both languages

## Completion Criteria
- Detected source language displayed on TranslationCard
- Both source and target languages labeled
- Works for all supported languages
- "Unknown" handled gracefully (shows generic label)
- Improves user confidence in detection accuracy

## References
- MASTER_DESIGN.md:393-398 (Whisper language detection)
- TranslationApp/TranslationApp/Core/WhisperRunner.swift
- TranslationApp/TranslationApp/UI/TranslationCard.swift

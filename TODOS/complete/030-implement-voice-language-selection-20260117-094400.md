# TODO [030]: Implement Voice-Based Language Selection

**Created**: 2026-01-17 09:44:00 UTC
**Completed**: 2026-01-17
**Status**: complete
**Priority**: medium
**Phase**: 2 (Polish)

## Description
Implement the voice-based language selection feature. Users should be able to say a language name (e.g., "Spanish", "Japanese") and have the app recognize and select that language. The UI stub exists in `LanguageSelectionView.swift` but needs actual implementation.

## Requirements
- [x] Use WhisperRunner to capture and transcribe spoken language name
- [x] Implement language name matching (fuzzy matching for variations)
- [x] Support common variations: "Chinese"/"Mandarin", "German"/"Deutsch"
- [x] Provide visual feedback during listening
- [x] Handle errors gracefully (no match found, transcription failed)
- [ ] Test with multiple languages (requires device testing)

## Implementation Notes

**Current state:**
- `LanguageSelectionView.swift` has `VoiceLanguageInput` stub (lines 77-108)
- `isListening` state exists but button doesn't actually listen
- TODO comment on line 85: "Implement voice recognition for language name"

**Implementation approach:**
1. Add WhisperRunner dependency to LanguageSelectionView or its ViewModel
2. On button tap, start recording audio
3. Transcribe the audio using WhisperRunner
4. Match transcription to Language enum (fuzzy match)
5. If match found, call `onLanguageDetected(language)`
6. If no match, show error message

**Language matching:**
```swift
func matchLanguage(from transcription: String) -> Language? {
    let normalized = transcription.lowercased().trimmingCharacters(in: .whitespaces)

    // Direct name match
    if let lang = Language.all.first(where: {
        $0.name.lowercased() == normalized
    }) {
        return lang
    }

    // Native name match
    if let lang = Language.all.first(where: {
        $0.nativeName.lowercased() == normalized
    }) {
        return lang
    }

    // Fuzzy/partial match
    if let lang = Language.all.first(where: {
        $0.name.lowercased().contains(normalized) ||
        normalized.contains($0.name.lowercased())
    }) {
        return lang
    }

    return nil
}
```

## Completion Criteria
- User can tap mic button and speak a language name
- App transcribes and selects the correct language
- Visual feedback shows listening/processing state
- Error handling for no match or failed transcription
- Works with at least 10 different language names

## References
- TranslationApp/UI/LanguageSelectionView.swift (current stub)
- TranslationApp/Core/WhisperRunner.swift (transcription API)
- MASTER_DESIGN.md:671 (voice-based language selection requirement)

---

## Completion Notes

**Files Modified:**
- `TranslationApp/UI/LanguageSelectionView.swift` (~540 lines, complete rewrite of VoiceLanguageInput)

**Implementation Highlights:**

1. **State Machine**: Implemented VoiceInputState enum (idle, recording, processing, error)
   - Visual feedback changes based on state
   - Button disabled during processing

2. **Audio Recording**:
   - Uses AVAudioRecorder with 16kHz mono settings (Whisper format)
   - Auto-stops after 3 seconds (language names are short)
   - Temp file cleanup after processing

3. **WhisperRunner Integration**:
   - Lazy-loads Whisper model on first use
   - Async transcription with error handling
   - Falls back gracefully if Whisper not available

4. **Language Matching (matchLanguage function)**:
   - Exact name match (case-insensitive)
   - Native name match (e.g., "Español" → Spanish)
   - Common aliases (e.g., "Mandarin"/"Cantonese" → Chinese, "Deutsch" → German)
   - Partial/fuzzy matching

5. **Error Handling**:
   - Microphone unavailable
   - Recording failed
   - Transcription failed
   - No language match found (shows what was heard)

**Supported Aliases:**
- mandarin, cantonese, chinese mandarin → Chinese
- deutsch → German
- espanol, español → Spanish
- francais, français → French
- italiano → Italian
- portugues, português → Portuguese
- nihongo → Japanese
- hangugeo → Korean

**User Experience Flow:**
1. Tap mic → Recording starts (red border, "Listening...")
2. Speak language name → Auto-stops after 3 seconds
3. Processing → Shows spinner, "Processing..."
4. Match found → Language selected, modal dismissed
5. No match → Error shown with transcription text

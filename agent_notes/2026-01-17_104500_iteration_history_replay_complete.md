# Agent Note: TODO-034 History Replay Implementation

**Created:** 2026-01-17 10:45:00
**Topic:** implementation
**Related Task:** TODO-034

## What We Did

Implemented the complete history replay functionality for the translation app:

1. **Made models Codable for persistence**
   - Changed `Language.id` from `let id = UUID()` to computed property `var id: String { code }`
   - Added `CodingKeys` enum to Language for explicit encoding control
   - TranslationHistoryItem already conformed to Codable via synthesis

2. **Added persistence layer in TranslationViewModel**
   - Used UserDefaults with key "translationHistory"
   - Limited to 50 items maximum
   - Auto-save via `didSet` observer on `translationHistory`
   - Load on init with corruption handling (clears bad data)

3. **Enhanced HistoryView with new features**
   - Play button (speaker.wave.2.fill) on each history row
   - Clear all button (trash icon) in toolbar
   - Confirmation dialog before clearing

4. **TTS playback for history items**
   - `speakHistoryItem(_:)` method uses item's target language for voice
   - `replayHistoryItem(_:)` convenience method combines display + TTS

## What We Found

- Language needed special handling for Codable because computed `id` shouldn't be encoded
- Using `code` as the id (instead of UUID) provides stable identity across sessions
- The `didSet` observer pattern works well for auto-save but requires care to avoid infinite loops

## What Was Hard

- Ensuring the computed `id` property doesn't interfere with Codable synthesis
- Coordinating the callback chain from HistoryView through ContentView to TranslationViewModel

## What We Think

The implementation follows SwiftUI best practices:
- Single source of truth in ViewModel
- Callbacks for child-to-parent communication
- Automatic persistence without explicit save calls

Future improvements could include:
- Core Data for better scalability
- iCloud sync for cross-device history
- Search/filter in history list

## References

- `TranslationApp/Core/Models.swift:66-84` - Language Codable conformance
- `TranslationApp/Core/TranslationViewModel.swift:114-118` - History with didSet
- `TranslationApp/Core/TranslationViewModel.swift:553-565` - speakHistoryItem method
- `TranslationApp/Core/TranslationViewModel.swift:607-629` - Persistence methods
- `TranslationApp/UI/HistoryView.swift:54-122` - Updated HistoryView with callbacks

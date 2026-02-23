# TODO [034]: Implement History Replay Functionality

**Created**: 2026-01-17 09:48:00 UTC
**Completed**: 2026-01-17 10:45:00 UTC
**Status**: complete
**Priority**: medium
**Phase**: 2 (Polish)

## Description
Implement the ability to replay translations from history. When a user taps a history item, the translation should be spoken aloud using TTS, and the translation card should be displayed.

## Requirements
- [x] Tapping history item speaks the translation
- [x] History item also shows in main translation card
- [x] Add explicit "play" button to each history row
- [x] Implement persistent storage for history (UserDefaults)
- [x] Limit history to last 50 items
- [x] Add clear history option
- [x] History persists across app launches

## Implementation Summary

### 1. Made Language and TranslationHistoryItem Codable
**File:** `TranslationApp/Core/Models.swift`
- Changed `Language.id` from `let id = UUID()` to computed `var id: String { code }` for stable IDs across sessions
- Added `CodingKeys` enum to Language for proper encoding
- TranslationHistoryItem already had all required properties for Codable

### 2. Added History Persistence to TranslationViewModel
**File:** `TranslationApp/Core/TranslationViewModel.swift`
- Added `historyStorageKey` and `maxHistoryItems` constants
- Added `didSet` observer on `translationHistory` to auto-save
- Implemented `saveHistory()` - encodes to JSON and saves to UserDefaults
- Implemented `loadHistory()` - decodes from UserDefaults, handles corruption
- Called `loadHistory()` in init
- Added `speakHistoryItem(_:)` - TTS playback for history items
- Added `replayHistoryItem(_:)` - convenience method combining select + speak
- Added `clearHistory()` - removes all history items

### 3. Updated HistoryView with Play Button and Clear Option
**File:** `TranslationApp/UI/HistoryView.swift`
- Added `onPlayItem: (TranslationHistoryItem) -> Void` callback
- Added `onClearHistory: () -> Void` callback
- Added trash button in toolbar (leading position)
- Added confirmation alert for clear action
- Updated `HistoryItemRow` to include play button (speaker.wave.2.fill icon)

### 4. Connected New Callbacks in ContentView
**File:** `TranslationApp/App/ContentView.swift`
- Updated HistoryView sheet to pass `onPlayItem` callback
- Updated HistoryView sheet to pass `onClearHistory` callback

## Completion Criteria
- [x] Tapping history item speaks translation via TTS
- [x] History persists across app launches
- [x] Play button on each history row
- [x] Clear history option available
- [x] History limited to 50 most recent items
- [x] History item can be redisplayed in main card

## References
- TranslationApp/UI/HistoryView.swift
- TranslationApp/Core/Models.swift
- TranslationApp/Core/TranslationViewModel.swift
- TranslationApp/App/ContentView.swift
- MASTER_DESIGN.md:559 (history replay spec)

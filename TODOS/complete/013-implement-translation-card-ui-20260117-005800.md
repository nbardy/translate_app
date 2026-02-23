# TODO [013]: Implement Translation Card UI

**Created**: 2026-01-17 00:58:00 UTC
**Completed**: 2026-01-17 03:00:00 UTC
**Status**: complete
**Priority**: high
**Phase**: 3 (iOS Integration - UI)
**Depends On**: TODO-012

## Description
Implement the translation result card that slides up after speech is processed. Shows input text, translated text, and play button.

## Requirements
- [x] Create TranslationCard.swift component
- [x] Implement slide-up animation from bottom
- [x] Display input text (user's spoken words)
- [x] Display translated text (larger font)
- [x] Add glowing play button for TTS
- [x] Add secondary buttons (copy, new input, history)

## Execution Log

### Files Created

1. **TranslationCard.swift** (`TranslationApp/TranslationApp/UI/TranslationCard.swift`)
   - Main translation card component
   - PlayButton with glow animation
   - SecondaryButton for copy/new actions
   - Spring animation for slide-up

2. **SpeakButton.swift** (`TranslationApp/TranslationApp/UI/SpeakButton.swift`)
   - Main SPEAK button with pulse animation
   - Recording state indicator

3. **TopBarView.swift** (`TranslationApp/TranslationApp/UI/TopBarView.swift`)
   - History bobble (top-left)
   - Language flag bobble (top-right)

4. **RotatingLanguageText.swift** (`TranslationApp/TranslationApp/UI/RotatingLanguageText.swift`)
   - Rotating "SPEAK" translations
   - 3-second cycle with fade animation

5. **LanguageSelectionView.swift** (`TranslationApp/TranslationApp/UI/LanguageSelectionView.swift`)
   - Voice input for language selection
   - Visual list with search

6. **HistoryView.swift** (`TranslationApp/TranslationApp/UI/HistoryView.swift`)
   - Recent translation history
   - Tap to replay translation

### Animation Implementation

- **Card slide-up**: Uses `.transition(.move(edge: .bottom).combined(with: .opacity))`
- **Spring animation**: `.animation(.spring(dampingFraction: 0.7), value: isShowingResults)`
- **Play button glow**: 1.5s cycle with `repeatForever(autoreverses: true)`
- **SPEAK button pulse**: 2.0s cycle with scale 1.0 -> 1.08

## Completion Criteria
- [x] TranslationCard.swift compiles
- [x] Card slides up with animation
- [x] Input and translated text display correctly
- [x] Play button has glow animation
- [x] Copy button copies to clipboard
- [x] Card adapts to different text lengths

## References
- Design: `MASTER_DESIGN.md:83-96` (Card Layout)
- Animations: `MASTER_DESIGN.md:361-380` (Input Card Appearance)
- Typography: `MASTER_DESIGN.md:606-619` (Input/Translated text sizing)

# TODO [054]: Implement Share Translation Feature

**Created**: 2026-01-17 04:21:34 UTC
**Status**: ready
**Priority**: MEDIUM
**Phase**: 3 (Enhancement)

## Description
Add ability to share translations via iOS share sheet. Users should be able to share translated text to Messages, Notes, Mail, or other apps. This is a Phase 3 enhancement per MASTER_DESIGN.

## Requirements
- [ ] Add share button to TranslationCard
- [ ] Format translation for sharing
- [ ] Present iOS share sheet
- [ ] Include both original and translated text
- [ ] Support copy to clipboard (already exists, verify)

## Implementation Notes

**From MASTER_DESIGN Phase 3:**
> - Share translations via messaging

**Share Content Format:**
```
"Hello, how are you?" (English)
→
"Hola, ¿cómo estás?" (Spanish)

Translated with Translate app
```

**ShareSheet Implementation:**
```swift
// In TranslationCard.swift or separate ShareSheet.swift

import SwiftUI

struct ShareContent {
    let inputText: String
    let translatedText: String
    let sourceLanguage: String
    let targetLanguage: String

    var formattedText: String {
        """
        "\(inputText)" (\(sourceLanguage))
        →
        "\(translatedText)" (\(targetLanguage))

        Translated with Translate app
        """
    }
}

struct ShareButton: View {
    let content: ShareContent

    var body: some View {
        ShareLink(
            item: content.formattedText,
            preview: SharePreview(
                "Translation",
                image: Image(systemName: "globe")
            )
        ) {
            Label("Share", systemImage: "square.and.arrow.up")
        }
    }
}
```

**Alternative: UIActivityViewController (more control):**
```swift
func shareTranslation(_ content: ShareContent) {
    let items: [Any] = [content.formattedText]

    let activityVC = UIActivityViewController(
        activityItems: items,
        applicationActivities: nil
    )

    // Exclude certain share types if desired
    activityVC.excludedActivityTypes = [
        .assignToContact,
        .addToReadingList
    ]

    // Present
    if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
       let rootVC = windowScene.windows.first?.rootViewController {
        rootVC.present(activityVC, animated: true)
    }
}
```

**UI Placement (from MASTER_DESIGN card layout):**
```
┌─────────────────────────────────────┐
│ INPUT TEXT                          │
│ (What you said, in your language)   │
│                                     │
│ TRANSLATED TEXT                     │
│ (What it means, in target language) │
│                                     │
│     [🔊 HEAR TRANSLATION 🔊]       │
│                                     │
│  [📋 COPY] [↗️ SHARE] [🎤 NEW]     │  ← Add SHARE here
│                                     │
└─────────────────────────────────────┘
```

**Files to modify:**
1. `TranslationApp/TranslationApp/UI/TranslationCard.swift` - add share button
2. `TranslationApp/TranslationApp/Core/TranslationViewModel.swift` - add share method

## Completion Criteria
- Share button visible on TranslationCard
- Tapping opens iOS share sheet
- Shared content includes both input and translation
- Works with Messages, Notes, Mail, etc.
- Haptic feedback on share action

## References
- MASTER_DESIGN.md:683 (Phase 3: Share via messaging)
- TranslationApp/TranslationApp/UI/TranslationCard.swift (existing card)
- Apple: ShareLink documentation

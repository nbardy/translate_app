# TODO [040]: Implement Copy and Share Buttons

**Created**: 2026-01-17 09:54:00 UTC
**Status**: ready
**Priority**: low
**Phase**: 2 (Polish)

## Description
Add copy-to-clipboard and share functionality to the translation card. Users should be able to easily copy the translation text or share it via iOS share sheet.

## Requirements
- [ ] Add copy button to translation card
- [ ] Copy button copies translated text to clipboard
- [ ] Show brief confirmation when copied
- [ ] Add share button to translation card
- [ ] Share opens iOS share sheet with translation
- [ ] Include both input and output in shared content

## Implementation Notes

**Current card layout (from MASTER_DESIGN lines 84-96):**
```
│  [HISTORY BUTTON] [COPY] [NEW INPUT] │
```

**Copy implementation:**
```swift
struct CopyButton: View {
    let text: String
    @State private var showConfirmation = false

    var body: some View {
        Button(action: {
            UIPasteboard.general.string = text
            showConfirmation = true

            // Auto-dismiss
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                showConfirmation = false
            }
        }) {
            HStack(spacing: 4) {
                Image(systemName: showConfirmation ? "checkmark" : "doc.on.doc")
                Text(showConfirmation ? "Copied" : "Copy")
            }
            .foregroundColor(showConfirmation ? .green : .accentColor)
        }
    }
}
```

**Share implementation:**
```swift
struct ShareButton: View {
    let inputText: String
    let translatedText: String
    let sourceLanguage: Language
    let targetLanguage: Language

    var body: some View {
        ShareLink(item: shareText) {
            HStack(spacing: 4) {
                Image(systemName: "square.and.arrow.up")
                Text("Share")
            }
        }
    }

    var shareText: String {
        """
        \(sourceLanguage.flag) \(inputText)

        \(targetLanguage.flag) \(translatedText)

        Translated with [App Name]
        """
    }
}
```

**Alternative share (iOS 14 compatible):**
```swift
func shareTranslation() {
    let text = "\(inputText)\n\n\(translatedText)"
    let av = UIActivityViewController(
        activityItems: [text],
        applicationActivities: nil
    )

    if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
       let window = windowScene.windows.first {
        window.rootViewController?.present(av, animated: true)
    }
}
```

**Button layout in card:**
```swift
HStack(spacing: 16) {
    CopyButton(text: translation.output)
    ShareButton(
        inputText: translation.input,
        translatedText: translation.output,
        sourceLanguage: translation.source,
        targetLanguage: translation.target
    )
    Button("New") { onNewTranslation() }
}
```

## Completion Criteria
- Copy button copies translation to clipboard
- Visual confirmation shown when copied
- Share opens iOS share sheet
- Shared content includes input and translation
- Both buttons have appropriate icons
- Haptic feedback on action

## References
- TranslationApp/UI/TranslationCard.swift (current implementation)
- MASTER_DESIGN.md:84-96 (card layout spec)
- MASTER_DESIGN.md:682 (share translations via messaging)

---

## Execution Log

**Executed by**: Agent (verification)
**Date**: 2026-01-17 12:08:00

### Verification Results

Copy and Share buttons already fully implemented in TranslationCard.swift:

1. **CopyButton** (lines 281-316)
   - Copies to UIPasteboard.general
   - "Copied" confirmation with checkmark icon
   - Auto-dismiss after 2 seconds
   - Haptic feedback (HapticManager.shared.success())
   - Accessibility: label + hint
   - 56x56pt min touch target

2. **ShareButton** (lines 326-353)
   - Uses SwiftUI ShareLink
   - Combines inputText and translatedText
   - Accessibility: label + hint
   - 56x56pt min touch target

Both buttons integrated in TranslationCard HStack (line 125-142).

### Status

ALREADY COMPLETE - All requirements met.

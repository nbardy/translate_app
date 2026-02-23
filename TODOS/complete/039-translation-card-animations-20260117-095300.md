# TODO [039]: Implement Translation Card Slide Animations

**Created**: 2026-01-17 09:53:00 UTC
**Status**: ready
**Priority**: low
**Phase**: 2 (Polish)

## Description
Implement the slide-up animation for the translation card as specified in MASTER_DESIGN. The card should smoothly slide up from the bottom when a translation is received, with spring physics and proper timing.

## Requirements
- [ ] Card slides up from bottom with spring animation
- [ ] Scale fade effect (0.95 → 1.0)
- [ ] Drop shadow appears as card slides up
- [ ] Input text fades in (200ms)
- [ ] Translated text fades in (300ms, delayed)
- [ ] Play button has glow pulse animation

## Implementation Notes

**Animation spec from MASTER_DESIGN (lines 365-385):**
```
When translation received:
- Slide up from bottom: 300ms ease-out animation
- Scale fade: Start at scale 0.95, fade to 1.0
- Shadow: Drop shadow appears as card slides up

Text appearance within card:
- Input text: Fade in 200ms
- Divider: Subtle line appears
- Translated text: Fade in 300ms (slightly delayed for hierarchy)
```

**SwiftUI implementation:**
```swift
struct TranslationCard: View {
    let translation: Translation?
    @State private var isVisible = false
    @State private var showInput = false
    @State private var showTranslation = false

    var body: some View {
        if let translation = translation {
            VStack {
                // Input text
                Text(translation.input)
                    .opacity(showInput ? 1 : 0)

                Divider()

                // Translation
                Text(translation.output)
                    .opacity(showTranslation ? 1 : 0)

                // Play button with glow
                PlayButton()
            }
            .scaleEffect(isVisible ? 1.0 : 0.95)
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 100)
            .shadow(radius: isVisible ? 10 : 0)
            .onAppear {
                // Spring animation for card
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    isVisible = true
                }
                // Delayed input text
                withAnimation(.easeOut(duration: 0.2).delay(0.1)) {
                    showInput = true
                }
                // More delayed translation
                withAnimation(.easeOut(duration: 0.3).delay(0.2)) {
                    showTranslation = true
                }
            }
        }
    }
}
```

**Play button glow (from MASTER_DESIGN lines 374-385):**
```
When translation ready:
- Scale: 1.0 → 1.1 → 1.0 (continuous)
- Duration: 1.5 seconds per cycle
- Glow: More intense than SPEAK button
- Color: Accent color with glow effect
```

## Completion Criteria
- Card slides up smoothly from bottom
- Scale and opacity animate together
- Text elements appear with staggered timing
- Shadow appears as card rises
- Play button has pulsing glow
- Animation feels natural (60 FPS)

## References
- TranslationApp/UI/TranslationCard.swift (current implementation)
- MASTER_DESIGN.md:365-385 (animation spec)
- MASTER_DESIGN.md:374-385 (play button spec)

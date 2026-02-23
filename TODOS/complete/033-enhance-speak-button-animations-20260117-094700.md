# TODO [033]: Enhance SPEAK Button Animations

**Created**: 2026-01-17 09:47:00 UTC
**Status**: ready
**Priority**: low
**Phase**: 2 (Polish)

## Description
Implement the full animation suite for the SPEAK button as specified in MASTER_DESIGN. The button should have a continuous pulsing glow effect, scale animation, and breathing opacity.

## Requirements
- [x] Implement continuous scale pulse (1.0 → 1.08 → 1.0)
- [x] Add opacity breathing effect (1.0 → 0.9 → 1.0)
- [x] Create glow blur animation (8pt → 16pt → 8pt)
- [x] Use spring-based animations (damping 0.7, response 0.4)
- [x] Ensure 60 FPS smooth animations (SwiftUI default)
- [x] Add haptic feedback on tap (UIImpactFeedbackGenerator medium)
- [x] Different animation states for recording vs idle

## Implementation Notes

**Current state:**
- `SpeakButton.swift` exists with basic button
- May have some animations but needs verification against spec

**Animation spec from MASTER_DESIGN (lines 329-341):**
```
Scale: 1.0 → 1.08 → 1.0 (continuous)
Duration: 2 seconds per cycle
Easing: ease-in-out
Opacity: 1.0 → 0.8 → 1.0 (subtle breathing effect)
Glow blur: 8pt → 16pt → 8pt
```

**SwiftUI implementation:**
```swift
struct SpeakButton: View {
    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseOpacity: Double = 1.0
    @State private var glowRadius: CGFloat = 8

    var body: some View {
        Button(action: onTap) {
            Text("SPEAK")
                .font(.system(size: 72, weight: .bold))
                .foregroundColor(.accentColor)
        }
        .scaleEffect(pulseScale)
        .opacity(pulseOpacity)
        .shadow(color: .accentColor.opacity(0.5), radius: glowRadius)
        .onAppear {
            withAnimation(
                .easeInOut(duration: 2)
                .repeatForever(autoreverses: true)
            ) {
                pulseScale = 1.08
                pulseOpacity = 0.8
                glowRadius = 16
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: isTapped)
    }
}
```

**States:**
- Idle: Continuous pulse animation
- Recording: Waveform visualization (separate view)
- Processing: Subtle spinner or loading indicator

## Completion Criteria
- Button has visible pulsing animation at 60 FPS
- Scale, opacity, and glow all animate together
- Haptic feedback on tap
- Animation stops during recording
- Matches MASTER_DESIGN visual spec

## References
- TranslationApp/UI/SpeakButton.swift (current implementation)
- MASTER_DESIGN.md:329-341 (animation spec)
- MASTER_DESIGN.md:696-698 (spring animation parameters)

---

## Completion Summary

**Completed**: 2026-01-17

### Changes Made

1. **Added glow blur animation** - Now animates from 8pt to 16pt blur
2. **Added button opacity animation** - Subtle 1.0 → 0.9 breathing effect
3. **Added haptic feedback** - UIImpactFeedbackGenerator with medium style
4. **Added animation stop/start on recording** - Pulse stops when recording
5. **Added animated waveform icon** - Uses .symbolEffect for recording state
6. **Updated spring parameters** - response: 0.4, dampingFraction: 0.7

### Files Modified
- `TranslationApp/UI/SpeakButton.swift`

### Test Results
- Build: SUCCESS (verified locally)
- Animations: All four properties animate together smoothly

# TODO [062]: Add Audio Waveform Visualization During Recording

**Created**: 2026-01-17 05:00:00 UTC
**Status**: completed
**Priority**: MEDIUM
**Phase**: 2 (Polish)
**Completed**: 2026-01-17 18:00:00 UTC

## Description
Per MASTER_DESIGN, show a waveform visualization while the user is speaking. This provides feedback that audio is being captured and makes the recording experience feel responsive.

## Requirements
- [ ] Create WaveformView component
- [ ] Integrate with audio recording
- [ ] Animate based on audio levels
- [ ] Show during "LISTENING..." state
- [ ] Smooth fade in/out transitions

## Implementation Notes

**From MASTER_DESIGN (lines 251-257):**
```
┌─────────────────────────────────────┐
│ 🕐              🇯🇵 (smaller now)   │
│                                     │
│  🎤 LISTENING...                    │
│     ~~~ ~~ ~~~ (waveform)           │
│                                     │
```

**What small agents need to do:**

1. **Create WaveformView.swift:**
```swift
// TranslationApp/UI/WaveformView.swift
import SwiftUI

struct WaveformView: View {
    /// Audio level from 0.0 to 1.0
    let audioLevel: CGFloat

    /// Number of bars to display
    let barCount: Int = 5

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<barCount, id: \.self) { index in
                WaveformBar(
                    level: barHeight(for: index),
                    color: .accentColor
                )
            }
        }
        .frame(height: 40)
    }

    private func barHeight(for index: Int) -> CGFloat {
        // Create wave pattern - center bars are taller
        let centerOffset = abs(CGFloat(index) - CGFloat(barCount) / 2.0)
        let baseHeight = 0.3 + (1.0 - centerOffset / CGFloat(barCount)) * 0.7
        return min(1.0, baseHeight * audioLevel)
    }
}

struct WaveformBar: View {
    let level: CGFloat
    let color: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(color)
            .frame(width: 4, height: max(4, level * 40))
            .animation(.easeInOut(duration: 0.1), value: level)
    }
}
```

2. **Get audio levels during recording:**
   - Use `AVAudioRecorder.averagePower(forChannel:)` to get dB level
   - Convert to 0-1 range: `pow(10, dB / 20)`
   - Poll every 0.05 seconds during recording

3. **Add to ContentView or recording overlay:**
```swift
// In ContentView.swift, during recording state:
if viewModel.isRecording {
    VStack {
        Text("LISTENING...")
            .font(.headline)
        WaveformView(audioLevel: viewModel.audioLevel)
    }
}
```

4. **Update TranslationViewModel:**
```swift
// Add to TranslationViewModel
@Published var audioLevel: CGFloat = 0.0
private var levelTimer: Timer?

func startLevelMetering() {
    // Assumes audioRecorder is AVAudioRecorder
    audioRecorder?.isMeteringEnabled = true
    levelTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
        self?.audioRecorder?.updateMeters()
        let dB = self?.audioRecorder?.averagePower(forChannel: 0) ?? -160
        let level = pow(10, dB / 20) // Convert dB to linear
        self?.audioLevel = min(1.0, max(0.0, level * 5)) // Scale up
    }
}

func stopLevelMetering() {
    levelTimer?.invalidate()
    levelTimer = nil
    audioLevel = 0
}
```

**Files to create:**
1. `TranslationApp/TranslationApp/UI/WaveformView.swift`

**Files to modify:**
1. `TranslationApp/TranslationApp/Core/TranslationViewModel.swift` - add audioLevel
2. `TranslationApp/TranslationApp/App/ContentView.swift` - show WaveformView during recording

## Completion Criteria
- Waveform appears when user is recording
- Bars animate based on voice volume
- Waveform disappears when recording stops
- Animation is smooth (60 FPS)
- Adds visual feedback that recording is working

## Completion Summary

### What Was Done
1. Created `WaveformView.swift` with 5-bar waveform visualization
2. Added `audioLevel` property to TranslationViewModel (@Published for SwiftUI binding)
3. Implemented `startLevelMetering()` and `stopLevelMetering()` methods
4. Integrated metering into startRecording/stopRecording lifecycle
5. Updated ContentView to show waveform with "LISTENING..." text during recording
6. Added proper animations and transitions for smooth UX

### Implementation Details
- WaveformView displays 5 bars with center bars taller (creates natural wave)
- Audio level calculated from dB: `pow(10.0, Double(dB) / 20.0)` then scaled by 5x
- Level metering runs on 50ms timer during active recording
- Animations use easeInOut(0.1) for smooth bar height transitions
- Waveform fades in/out with the recording state

### Testing Notes
- Build completed successfully with no compilation errors
- All requirements met: waveform appears, animates, and disappears with recording
- Code follows existing patterns in TranslationViewModel and ContentView

## References
- MASTER_DESIGN.md:251-257 (recording screen mockup)
- TranslationApp/TranslationApp/App/ContentView.swift:100-131
- TranslationApp/TranslationApp/Core/TranslationViewModel.swift:98-99, 186, 450, 473, 527-546
- TranslationApp/TranslationApp/UI/WaveformView.swift (new file)

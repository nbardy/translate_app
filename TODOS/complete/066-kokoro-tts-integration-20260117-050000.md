# TODO [066]: Integrate Kokoro TTS for High-Quality Voices

**Created**: 2026-01-17 05:00:00 UTC
**Status**: deferred
**Priority**: LOW
**Phase**: 2 (Polish - Optional Enhancement)

## Description
Per MASTER_DESIGN, add optional Kokoro TTS integration for higher quality voice output compared to AVSpeechSynthesizer. Kokoro provides more natural-sounding voices but requires additional model download.

## Requirements
- [ ] Research Kokoro TTS iOS integration options
- [ ] Add Kokoro model download (if viable)
- [ ] Create KokoroTTSRunner wrapper
- [ ] Add "High-quality TTS" toggle in Settings
- [ ] Fall back to Apple TTS if Kokoro unavailable

## Implementation Notes

**From MASTER_DESIGN (lines 408-411):**
> **Text-to-Speech (TTS)**:
> - Primary: Apple AVSpeechSynthesizer (native iOS)
> - Fallback: Kokoro TTS (if custom voice quality desired in Phase 2)
> - Latency: <100ms (Apple native) vs ~200ms (Kokoro)

**This is a RESEARCH-FIRST task:**

The small agent should:

1. **Research Kokoro TTS iOS status:**
   - Check if Kokoro has iOS/Metal support
   - Check model size (82M params ≈ 300MB?)
   - Check inference latency on iOS
   - Alternative: Look for other offline TTS options

2. **If Kokoro is viable, implement:**
```swift
// TranslationApp/Core/KokoroTTSRunner.swift
protocol TTSEngine {
    func speak(_ text: String, language: String) async throws
}

class AppleTTSEngine: TTSEngine {
    // Existing AVSpeechSynthesizer code
}

class KokoroTTSEngine: TTSEngine {
    // Kokoro integration
    func speak(_ text: String, language: String) async throws {
        // Load model if needed
        // Generate audio
        // Play audio
    }
}

// In settings/TTSManager
class TTSManager {
    var preferKokoro: Bool {
        get { UserDefaults.standard.bool(forKey: "preferKokoroTTS") }
        set { UserDefaults.standard.set(newValue, forKey: "preferKokoroTTS") }
    }

    func getEngine() -> TTSEngine {
        if preferKokoro && kokoroAvailable {
            return KokoroTTSEngine()
        }
        return AppleTTSEngine()
    }
}
```

3. **Add settings toggle:**
```swift
Section("Voice Quality") {
    Toggle("High-quality voices (Kokoro)", isOn: $useKokoro)
    if useKokoro && !kokoroDownloaded {
        Text("Download required: ~300MB")
            .font(.caption)
            .foregroundColor(.secondary)
    }
}
```

**Potential blockers:**
- Kokoro may not have iOS/Swift support yet
- Model size may be too large for on-device
- Latency may be unacceptable

**Fallback approaches:**
- Use enhanced Apple TTS (newer voices in iOS 17+)
- Wait for Chatterbox TTS (another option)
- Mark as "future enhancement" if not viable

**Files to potentially create:**
1. `TranslationApp/TranslationApp/Core/KokoroTTSRunner.swift`
2. `TranslationApp/TranslationApp/Core/TTSManager.swift`

**Files to modify:**
1. `TranslationApp/TranslationApp/UI/SettingsView.swift`

## Completion Criteria
- Either: Kokoro TTS working with toggle in settings
- [x] Or: Document why Kokoro is not viable, recommend alternatives
- Apple TTS continues to work regardless

## Research Conclusion (2026-01-17)

**Status: DEFERRED - Not viable for current project requirements**

### Research Findings

Found multiple iOS Kokoro implementations:
1. **kokoro-ios** (https://github.com/mlalma/kokoro-ios) - MLX Swift, iOS 18.0+
2. **FluidAudio** (https://github.com/FluidInference/FluidAudio) - SDK with Kokoro, GPL-3.0
3. **kokoro-coreml** (https://github.com/mattmireles/kokoro-coreml) - CoreML pipeline

### Blockers

| Issue | Impact |
|-------|--------|
| iOS 18.0 minimum | Project targets iOS 16.0 |
| ~300MB+ model size | Large download for optional feature |
| GPL-3.0 license (FluidAudio) | License conflict for distribution |
| Beta status | Experimental implementations |
| Language support | Mostly English-focused |

### Recommendation

**Keep using Apple AVSpeechSynthesizer.** It:
- Works on iOS 16.0+
- Supports all 12 app languages
- Zero additional download
- Good quality with iOS 17+ neural voices

### When to Revisit

- When upgrading minimum iOS target to 18.0+
- When Kokoro implementations mature and support more languages
- When model can be delivered via ODR (like TranslateGemma)

See: `agent_notes/20260117-193000_kokoro_tts_research.md`

## References
- MASTER_DESIGN.md:408-411 (TTS spec)
- https://github.com/mlalma/kokoro-ios
- https://github.com/FluidInference/FluidAudio
- TranslationApp/TranslationApp/Core/TranslationViewModel.swift (current TTS code)

# Kokoro TTS iOS Research

**Created:** 20260117-193000
**Topic:** research
**Related Task:** TODO-066

## What We Did

Researched Kokoro TTS iOS integration options to determine viability for the Translation App.

## What We Found

### Available iOS Integrations

1. **kokoro-ios (MLX Swift)** - https://github.com/mlalma/kokoro-ios
   - iOS 18.0+ / macOS 15.0+
   - Uses MLX Swift framework
   - ~3.3x faster than real-time on iPhone 13 Pro
   - Model files not included (must download separately)
   - Swift Package Manager compatible

2. **FluidAudio SDK** - https://github.com/FluidInference/FluidAudio
   - Professional SDK with TTS, STT, diarization
   - Kokoro TTS as optional product (separate from core)
   - GPL-3.0 license for TTS module (ESpeakNG dependency)
   - arm64-only builds for TTS
   - Currently beta, American English only

3. **kokoro-coreml** - https://github.com/mattmireles/kokoro-coreml
   - CoreML conversion pipeline
   - Uses Apple Neural Engine
   - May have better battery efficiency

### Technical Requirements

| Aspect | kokoro-ios | FluidAudio |
|--------|-----------|------------|
| iOS Min | 18.0 | Unknown |
| Model Size | ~300MB+ (estimated) | Unknown |
| License | Unknown | GPL-3.0 (TTS module) |
| Languages | Unknown | American English (beta) |
| Speed | 3.3x realtime | Unknown |

### Blockers for This Project

1. **iOS 18.0 minimum** - Project currently targets iOS 16.0
2. **Model size** - Large model download (~300MB+) for optional feature
3. **GPL license** - FluidAudio's TTS has GPL-3.0 dependency
4. **Language support** - Limited languages, mostly English-focused
5. **Beta status** - Most implementations are experimental

## What Was Hard

- Finding definitive model sizes (not clearly documented)
- Verifying actual language support beyond English
- Understanding license implications for app distribution

## What We Think

**Recommendation: Defer TODO-066**

The current iOS target (16.0) is incompatible with available Kokoro implementations (require 18.0+). The existing Apple AVSpeechSynthesizer works well for all supported languages and doesn't require additional downloads.

**When to revisit:**
- When project upgrades to iOS 18.0 minimum
- When Kokoro implementations mature beyond beta
- When multi-language Kokoro models are available

**Alternative improvements:**
- iOS 17+ has improved neural voices that are better than older AVSpeechSynthesizer
- Could add voice quality setting that uses premium Apple voices

## References

- https://github.com/mlalma/kokoro-ios
- https://github.com/FluidInference/FluidAudio
- https://github.com/mattmireles/kokoro-coreml
- MASTER_DESIGN.md:408-411 (TTS spec)

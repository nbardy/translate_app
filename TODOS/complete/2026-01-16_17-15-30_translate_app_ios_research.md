# TODO: Offline Translation App iOS Research & MVP Planning

**Created**: 2026-01-16 17:15:30 UTC
**Status**: COMPLETED
**Completed**: 2026-01-17 00:45:00 UTC
**Priority**: High

## Description
Research and plan for building a fully offline translation app for iOS using TranslateGemma (translation), Whisper (speech-to-text), and Apple TTS (text-to-speech). This is a greenfield project combining recent 2025/2026 AI model releases into a practical mobile application.

This task involved:
1. Understanding the capabilities and constraints of each model
2. Designing the iOS architecture and pipeline
3. Creating an MVP development plan
4. Documenting model integration strategies
5. Planning performance optimizations

**Why This Matters**: Offline translation on mobile enables privacy-preserving, no-internet-required translation for travelers and international users. Recent open-source models (TranslateGemma, Whisper, Kokoro) make this feasible for the first time on consumer devices.

## Requirements
- [x] Research TranslateGemma 4B model capabilities (languages, size, quantization)
- [x] Research Whisper deployment on iOS (real-time performance, model sizes)
- [x] Evaluate TTS options (Apple built-in vs. Kokoro vs. Chatterbox)
- [x] Document complete iOS pipeline architecture
- [x] Calculate memory/storage requirements for target devices
- [x] Create MVP implementation roadmap
- [x] Identify performance bottlenecks and optimization strategies
- [x] Document model conversion & quantization approach

## Completion Summary

### Key Deliverables Produced:
1. **MASTER_DESIGN.md** - Complete product/UX specification (750+ lines)
   - Voice-first UI design with "SPEAK" button
   - Context-aware translation using geolocation
   - History, language selection, animation specs

2. **ENGINEERING_PLAN_COREML.md** - Full technical implementation plan
   - 7-phase development roadmap
   - Core ML quantization strategy (W4/W8/FP16)
   - ASR/TTS integration patterns
   - Go/no-go decision matrix

3. **agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md** - Model research
   - TranslateGemma 4B analysis
   - Whisper deployment options
   - TTS comparison (Apple vs Kokoro vs Chatterbox)

4. **agent_notes/2026-01-16_TECHNICAL_DETAILS.md** - Deep technical documentation
   - Core ML conversion details
   - Memory/performance calculations
   - Risk mitigation strategies

### Key Decisions Made:
- **Translation Model**: TranslateGemma 4B with W4 quantization (~2GB)
- **ASR**: Whisper V3 Turbo via whisper.cpp (~800MB)
- **TTS**: Apple AVSpeechSynthesizer (built-in, no additional size)
- **Runtime**: Core ML for ANE acceleration
- **Target Devices**: iPhone 14 Pro+ (6GB RAM minimum)

### Next Steps:
Project is ready for implementation. Create TODOs for Phase 0-1 execution.

## References
- Research: `agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md`
- Technical: `agent_notes/2026-01-16_TECHNICAL_DETAILS.md`
- Design: `MASTER_DESIGN.md`
- Engineering: `ENGINEERING_PLAN_COREML.md`

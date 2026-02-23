# Task Cleanup and Testing Setup

**Created:** 2026-01-17 17:00
**Topic:** cleanup, testing

## What We Did

Cleaned up the TODO backlog and added testing tasks before launching agents.

### Deleted Out-of-Scope Tasks

Removed 4 tasks that were NOT in MASTER_DESIGN.md:

1. **060-add-siri-shortcuts** - Not mentioned in any phase
2. **065-language-pair-favorites** - Not mentioned
3. **068-translation-confidence-display** - Confused with warning system (which IS in scope)
4. **069-quick-language-swap-button** - Not mentioned

### Kept In-Scope Tasks

These are explicitly in MASTER_DESIGN.md phases:

- 058-widget (Phase 3: "Widget support")
- 062-waveform-viz (mentioned in recording screen mockup)
- 066-kokoro-tts (Phase 2: "Kokoro TTS integration")
- 067-asr-noisy-audio (Phase 3: "Improved ASR accuracy")
- 070-offline-language-packs (Phase 3: "Offline language pack updates")
- 071-translation-context-warning (Phase 2: major feature)

### Added Testing Tasks

Created 3 testing tasks based on TESTING_PLAN.md:

1. **072-setup-unit-test-infrastructure** - Foundation for all testing
2. **073-test-whisper-with-audio-files** - ASR testing with injected audio
3. **074-test-translation-pipeline** - Full E2E integration tests

## Why

The agent was creating feature creep tasks (Siri shortcuts, favorites, etc.) that weren't in the spec. By cleaning these up before launching, we ensure the agent works on actual spec items.

Added testing tasks because TESTING_PLAN.md exists but no testing TODOs were created.

## Current TODO Count

- Before: 16 tasks
- After: 15 tasks (removed 4, added 3)

## References

- MASTER_DESIGN.md Phase 1-3 definitions (lines 828-853)
- TESTING_PLAN.md for testing strategy

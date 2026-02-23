# Agent Note: TODO Queue Cleanup and New Task Creation

**Created**: 2026-01-17 05:00:00
**Agent**: Claude Opus (LARGE)
**Topic**: Task Management / Planning
**Related Tasks**: Cleanup of 053, 054, 057; Creation of 061-070

## What We Did

### 1. Assessed Current State
- Found 10 tasks in ready/ queue
- Found TODO-020 (device testing) stuck in pending/ - blocked on physical device
- Identified 3 duplicate TODOs that were already completed

### 2. Removed Duplicate TODOs

**Removed:**
1. **TODO-053** (Voice Language Selection) - Already done as TODO-030
2. **TODO-054** (Share Translation Feature) - Already done as TODO-040
3. **TODO-057** (Calibration Dataset) - Already done as TODO-005

**Evidence:**
- `todos/complete/030-implement-voice-language-selection-*.md` - implemented VoiceLanguageInput
- `TranslationApp/UI/TranslationCard.swift` contains ShareButton (lines 318-353)
- `data/calibration_prompts.json` exists with 115 samples

### 3. Updated Blocked TODOs

**TODO-020** (Device Testing):
- Moved back to ready/ from pending/
- Added BLOCKED note explaining it requires physical iPhone
- Agents cannot execute this task - needs human with device access

**TODO-052** (TestFlight Archive):
- Updated dependencies: TODO-051 ✅, TODO-020 ⏳ BLOCKED
- Added note that Apple Developer account needed for upload

### 4. Created 10 New TODOs (061-070)

| TODO | Priority | Description |
|------|----------|-------------|
| 061 | MEDIUM | Add branded launch screen (LaunchScreen.storyboard) |
| 062 | MEDIUM | Audio waveform visualization during recording |
| 063 | HIGH | Model loading progress indicator |
| 064 | LOW | Auto-play TTS setting |
| 065 | MEDIUM | Favorite language pairs |
| 066 | LOW | Kokoro TTS integration (research-first) |
| 067 | MEDIUM | Improve ASR for noisy audio |
| 068 | LOW | Translation confidence indicator |
| 069 | MEDIUM | Quick language swap button |
| 070 | LOW | Offline language pack updates |

### 5. Current Queue Summary

**15 tasks in ready/** (down from 19 after cleanup):

**BLOCKED (2):**
- TODO-020: Device testing (needs physical iPhone)
- TODO-052: TestFlight (needs Developer account + TODO-020)

**HIGH Priority (2):**
- TODO-063: Model loading progress UI

**MEDIUM Priority (7):**
- TODO-055: Thermal throttling handling (was kept, not duplicate)
- TODO-056: Detected language display (was kept, not duplicate)
- TODO-061: Launch screen
- TODO-062: Audio waveform
- TODO-065: Language favorites
- TODO-067: Improve noisy audio ASR
- TODO-069: Quick language swap

**LOW Priority (4):**
- TODO-058: Widget
- TODO-059: Error recovery
- TODO-060: Siri shortcuts
- TODO-064: Auto-play TTS
- TODO-066: Kokoro TTS
- TODO-068: Confidence display
- TODO-070: Language packs

## What We Found

### Duplicate Detection Pattern
When creating new TODOs, always check:
1. `todos/complete/` for similar task names
2. Actual codebase for implemented features
3. ENGINEERING_PLAN for marked ✅ items

### Task Specification Quality
Small (Haiku) agents work better with:
- Explicit file paths to create/modify
- Code snippets showing expected implementation
- Clear completion criteria
- References to existing similar code

### Blocked Task Handling
Tasks requiring physical device or human credentials should:
1. Be marked as BLOCKED in metadata
2. Include agent note explaining blocker
3. Remain in ready/ for human pickup (not pending/)

## What We Think

### Next Priority for Small Agents
1. **TODO-063** (Model Loading Progress) - HIGH, improves UX
2. **TODO-062** (Audio Waveform) - MEDIUM, matches MASTER_DESIGN
3. **TODO-069** (Language Swap) - MEDIUM, useful feature

### Tasks Needing Human Intervention
1. TODO-020: Device testing (physical iPhone required)
2. TODO-052: TestFlight (Apple Developer account required)
3. TODO-066: Kokoro TTS (research viability first)

### Potential Future Batch
After current queue depletes:
- Localization support (UI strings in multiple languages)
- iPad layout optimization
- watchOS companion app
- Cloud backup of translation history

## References

- MASTER_DESIGN.md:668-683 (Phase 2/3 requirements)
- todos/complete/*.md (completed task patterns)
- TranslationApp/TranslationApp/UI/*.swift (current UI implementation)

# Batch TODO Creation: Phase 3 Enhancement and Polish

**Created:** 2026-01-17 12:00:00
**Topic:** planning | todo-creation | gap-analysis
**Related Task:** N/A (LARGE agent planning work)

## What We Did

Assessed the project state and identified gaps between ENGINEERING_PLAN.md, MASTER_DESIGN.md, and current implementation. Created 10 new TODOs to fill the ready queue.

## Gap Analysis Results

### Completed (Core Functionality)
- ✅ Phase 1: FP16 GGUF baseline conversion
- ✅ Phase 2: Quantization variants (Q8_0, Q4_K_M, Q4_0)
- ✅ Phase 3 (partial): iOS Swift integration (xcframeworks, runners)
- ✅ Phase 4: ASR Integration (Whisper)
- ✅ Phase 5: TTS Integration (AVSpeechSynthesizer)
- ✅ Core UI: SpeakButton, TranslationCard, LanguageSelection, History
- ✅ Location context injection
- ✅ Haptic feedback, Error handling UI

### Identified Gaps

| Gap | Priority | New TODO |
|-----|----------|----------|
| Prompt engineering for clean output | HIGH | TODO-041 |
| Device RAM detection for model selection | MEDIUM | TODO-042 |
| Context size management (512/1024/2048) | MEDIUM | TODO-043 |
| No Swift unit tests | HIGH | TODO-044 |
| Memory pressure handling | HIGH | TODO-045 |
| Local performance analytics | MEDIUM | TODO-046 |
| Settings screen | MEDIUM | TODO-047 |
| Text input fallback | MEDIUM | TODO-048 |
| Onboarding flow | LOW | TODO-049 |
| App Store assets | LOW | TODO-050 |

## TODOs Created

Created 10 new TODOs (041-050):

### High Priority
1. **TODO-041**: Prompt Engineering - Implement structured prompts and output post-processing to reduce verbose outputs from 35% to <10%
2. **TODO-044**: Swift Unit Tests - Add test target and tests for core components
3. **TODO-045**: Memory Pressure Handling - Handle low memory gracefully on 4GB devices

### Medium Priority
4. **TODO-042**: Device RAM Detection - Auto-select model variant based on available RAM
5. **TODO-043**: Context Size Management - Implement Fast/Balanced/Quality modes
6. **TODO-046**: Performance Analytics - Track latency, memory, success rates locally
7. **TODO-047**: Settings Screen - User configuration for model/context/languages
8. **TODO-048**: Text Input Fallback - Keyboard input for when speech fails

### Low Priority
9. **TODO-049**: Onboarding Flow - First-time user experience
10. **TODO-050**: App Store Assets - Icons, screenshots, descriptions

## Current Ready Queue State

Now have 14 TODOs in ready/:
- 4 existing (020, 038, 039, 040)
- 10 new (041-050)

### Priority Order for Small Agents
1. TODO-041 (prompt engineering) - HIGH, improves quality immediately
2. TODO-044 (unit tests) - HIGH, enables safer changes
3. TODO-045 (memory handling) - HIGH, critical for device compatibility
4. TODO-038 (accessibility) - MEDIUM, polish
5. TODO-042 (RAM detection) - MEDIUM, device optimization
6. TODO-043 (context size) - MEDIUM, Phase 7 work
7. TODO-047 (settings) - MEDIUM, user config
8. TODO-046 (analytics) - MEDIUM, debugging
9. TODO-048 (text input) - MEDIUM, fallback
10. TODO-039 (card animations) - LOW, polish
11. TODO-040 (copy/share) - LOW, polish
12. TODO-049 (onboarding) - LOW, polish
13. TODO-050 (App Store) - LOW, pre-launch
14. TODO-020 (device test) - BLOCKED, needs physical device

## Design Decisions

### Prompt Engineering (TODO-041)
- Added explicit "ONLY output the translation" instructions
- Implemented output post-processing to strip verbose prefixes
- Goal: 90%+ clean output rate (currently 65%)

### Memory Handling (TODO-045)
- Subscribe to iOS memory warnings via NotificationCenter
- Gracefully unload model on pressure
- Reload when memory recovers
- Critical for iPhone 13/SE 3 (4GB RAM)

### Model Selection (TODO-042)
- 8GB+ devices → Q8_0 (best quality)
- 6GB devices → Q4_K_M (balanced)
- 4GB devices → Q4_0 (aggressive)
- User can override in settings

### Context Size (TODO-043)
- Fast (512) → 4GB devices, ~250MB KV cache
- Balanced (1024) → 6GB devices, ~500MB KV cache
- Quality (2048) → 8GB devices, ~1GB KV cache

## What's Next

Small agents should:
1. Pick high-priority TODOs first (041, 044, 045)
2. Execute with explicit instructions provided
3. Test on simulator where possible
4. TODO-020 remains blocked until physical device available

## References

- ENGINEERING_PLAN.md (status assessment)
- MASTER_DESIGN.md (UI requirements)
- docs/quantization_comparison.md (device compatibility)
- docs/evaluation_report.md (quality metrics)
- todos/ready/*.md (all new TODOs)

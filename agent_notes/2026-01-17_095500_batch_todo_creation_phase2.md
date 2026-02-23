# Batch TODO Creation: Phase 2 Polish Features

**Created:** 2026-01-17 09:55:00
**Topic:** todo creation, phase 2, iteration planning
**Related Task:** None (proactive batch creation)

## What We Did

Assessed project state and created 11 new TODOs for Phase 2 (Polish) features as the ready/ queue was nearly empty.

## Project State Assessment

**Completed (29 TODOs):**
- Phase 0-5 code-complete
- Core pipeline working (ASR → Translation → TTS)
- iOS app structure with all components
- All quantization variants created
- Documentation (architecture, testing, bundling strategy)

**In Progress (2 TODOs by other agents):**
- TODO-027: Swift code documentation
- TODO-029: Comprehensive evaluation report

**Blocked (1 TODO):**
- TODO-020: Device testing (requires physical iOS device)

**Gap Identified:**
- ready/ folder had only 1 task (the blocked one)
- Per decision engine: create new TODOs when ready/ is near empty

## New TODOs Created

### High Priority
- **TODO-031**: Implement On-Demand Resources model download (deployment)

### Medium Priority
- **TODO-030**: Implement voice-based language selection
- **TODO-032**: Implement geolocation context for translation
- **TODO-034**: Implement history replay functionality
- **TODO-037**: Implement error handling UI
- **TODO-038**: Add accessibility support

### Low Priority
- **TODO-033**: Enhance SPEAK button animations
- **TODO-035**: Add haptic feedback throughout app
- **TODO-036**: Verify and polish dark mode support
- **TODO-039**: Translation card slide animations
- **TODO-040**: Implement copy and share buttons

## Rationale

These TODOs come from MASTER_DESIGN.md Phase 2 (Polish - Weeks 3-4):
- Full animation suite (pulse, fade, slide effects)
- Geolocation detection + context injection
- Voice-based language selection
- History panel replay functionality
- Refined UI components

Plus deployment preparation:
- ODR model bundling (from docs/model_bundling_strategy.md)
- Error handling for production readiness
- Accessibility for App Store compliance

## Next Steps

1. Agents pick up ready TODOs and execute
2. Device testing (TODO-020) remains blocked until hardware available
3. After Phase 2 complete, consider Phase 3 enhancements

## Files Created

- todos/ready/030-implement-voice-language-selection-20260117-094400.md
- todos/ready/031-implement-odr-model-download-20260117-094500.md
- todos/ready/032-implement-geolocation-context-20260117-094600.md
- todos/ready/033-enhance-speak-button-animations-20260117-094700.md
- todos/ready/034-implement-history-replay-20260117-094800.md
- todos/ready/035-add-haptic-feedback-20260117-094900.md
- todos/ready/036-implement-dark-mode-support-20260117-095000.md
- todos/ready/037-implement-error-handling-ui-20260117-095100.md
- todos/ready/038-add-accessibility-support-20260117-095200.md
- todos/ready/039-translation-card-animations-20260117-095300.md
- todos/ready/040-implement-copy-share-buttons-20260117-095400.md

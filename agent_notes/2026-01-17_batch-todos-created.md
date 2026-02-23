# Batch TODO Creation: MVP Implementation

**Created**: 2026-01-17 01:00:00 UTC
**Type**: batch-todos-created
**Related Tasks**: TODO-001 through TODO-015

## What We Did

Created 15 implementation TODOs based on ENGINEERING_PLAN_COREML.md phases:

### Phase 0: Environment Setup (2 tasks)
- **TODO-001**: Setup Python environment with uv
- **TODO-002**: Download TranslateGemma-4B weights

### Phase 0: Asset Preparation (1 task)
- **TODO-003**: Create calibration dataset (100+ prompts)

### Phase 1: FP16 Baseline (1 task)
- **TODO-004**: Core ML FP16 baseline conversion

### Phase 2: Quantization (3 tasks)
- **TODO-005**: W8 (INT8) quantized variant
- **TODO-006**: W4 (INT4) training-free variant
- **TODO-007**: W4 palettized variant (calibration-based)

### Phase 3: iOS Integration (4 tasks)
- **TODO-008**: Create iOS project structure
- **TODO-009**: Implement TranslateGemmaRunner.swift
- **TODO-012**: Implement main UI - SPEAK screen
- **TODO-013**: Implement translation card UI

### Phase 4: ASR (1 task)
- **TODO-010**: Implement WhisperRunner.swift

### Phase 5: TTS (1 task)
- **TODO-011**: Implement TTSManager.swift

### Phase 3: Services (1 task)
- **TODO-014**: Implement LocationService.swift

### Phase 6: Evaluation (1 task)
- **TODO-015**: Create evaluation harness

## What We Found

The project was in a good state with comprehensive design documentation but no executable TODOs. The previous research task was complete but not formally closed.

**State before:**
- todos/ready/: Empty
- todos/pending/: 1 task (marked complete but not moved)
- todos/complete/: Empty
- Git: Not initialized

**State after:**
- todos/ready/: 15 tasks
- todos/pending/: Empty
- todos/complete/: 1 task (research)
- Git: Initialized with initial commit

## What Was Hard

No major blockers. The engineering plan was well-structured for task extraction.

## What We Think

**Recommended execution order:**
1. TODO-001 (Python env) - Foundation for all ML work
2. TODO-002 (Download model) - Needs HF token, may take time
3. TODO-003 (Calibration data) - Can parallelize
4. TODO-004 (FP16 conversion) - Core milestone
5. TODO-005/006 (Quantization) - Can parallelize after 004
6. TODO-008 (iOS project) - Can start while waiting for model work
7. TODO-009/010/011 (Core components) - After iOS project
8. TODO-012/013/014 (UI) - After core components
9. TODO-015 (Evaluation) - After quantization variants ready

**Critical path:** 001 → 002 → 004 → 006 → 009 → 012 (Core ML translation demo)

**Parallel tracks:**
- ML conversion track: 001 → 002 → 004 → 005/006/007 → 015
- iOS UI track: 008 → 012 → 013 → 014
- ASR/TTS track: 010 → 011

## References
- Engineering plan: `ENGINEERING_PLAN_COREML.md`
- Design document: `MASTER_DESIGN.md`
- Research notes: `agent_notes/2026-01-16_*.md`

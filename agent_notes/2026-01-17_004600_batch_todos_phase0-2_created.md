# Batch TODOs Created: Phase 0-2 Implementation Tasks

**Created**: 2026-01-17 00:46:00 UTC
**Type**: batch-todos-created
**Related Tasks**: TODO-001 through TODO-012

## What We Did

Created 12 implementation TODOs covering Phase 0, Phase 1, and Phase 2 of the ENGINEERING_PLAN_COREML.md specification. This populates the empty todos/ready/ queue.

## Task Breakdown

### Phase 0: Environment Setup & Asset Prep (5 tasks)
| TODO | Title | Priority | Dependencies |
|------|-------|----------|--------------|
| 001 | Setup Python Environment with uv | high | None |
| 002 | Clone llama.cpp Repository | high | None |
| 003 | Download TranslateGemma-4B Weights | high | HF login |
| 004 | Download Whisper Model for ASR | high | TODO-001 |
| 005 | Create Calibration Dataset | medium | None |

### Phase 1: FP16 Core ML Baseline (3 tasks)
| TODO | Title | Priority | Dependencies |
|------|-------|----------|--------------|
| 006 | Create Single-Step PyTorch Model | high | TODO-001, 003 |
| 007 | Export FP16 Core ML Baseline | high | TODO-006 |
| 008 | Validate FP16 Translation Quality | high | TODO-007 |

### Phase 2: Quantization Variants (4 tasks)
| TODO | Title | Priority | Dependencies |
|------|-------|----------|--------------|
| 009 | Create INT8 (W8) Quantized Variant | medium | TODO-007 |
| 010 | Create INT4 (W4) Training-Free Variant | medium | TODO-007 |
| 011 | Create INT4 Palettized Variant | medium | TODO-005, 007 |
| 012 | Compare Variants and Go/No-Go | medium | TODO-008-011 |

## What We Found

- The project had no ENGINEERING_PLAN.md file - created symlink to ENGINEERING_PLAN_COREML.md
- todos/ready/ was empty - now populated with 12 tasks
- Previous research task was already in todos/complete/
- Git was not initialized - now initialized with .gitignore

## Recommended Execution Order

**Parallel batch 1** (can run simultaneously):
- TODO-001: Python environment setup
- TODO-002: Clone llama.cpp
- TODO-005: Create calibration dataset (can start now, refine later)

**Sequential after batch 1**:
- TODO-003: Download TranslateGemma (needs HF login)
- TODO-004: Download Whisper (needs Python env)

**Sequential Phase 1**:
- TODO-006 → TODO-007 → TODO-008

**Parallel Phase 2** (after FP16 baseline):
- TODO-009, TODO-010 can run in parallel
- TODO-011 needs calibration dataset
- TODO-012 compares all results

## What Was Hard

- The agent_drive.txt references "todos/" but the actual directory is "TODOS/" (macOS case-insensitive, but could cause issues on case-sensitive systems)
- Two separate directory structures exist: `complete/` vs `completed/`, `pending/` vs `in_process/` - using the ones specified in claude.md/agent_drive.txt

## What We Think

The project is now properly initialized for implementation work. The next agent iteration should:
1. Pick TODO-001 (highest priority, no dependencies)
2. Execute environment setup
3. Move to TODO-002 and TODO-003 in parallel if possible

Estimated completion: 12 tasks covering Phases 0-2. Phase 3+ (iOS integration) should be created after Phase 2 Go/No-Go decision.

## References
- ENGINEERING_PLAN_COREML.md (full engineering spec)
- MASTER_DESIGN.md (product design)
- agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md (model research)

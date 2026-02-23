# TODO [012]: Compare Quantization Variants and Go/No-Go Decision

**Created**: 2026-01-17 00:45:11 UTC
**Updated**: 2026-01-17 (revised for llama.cpp approach)
**Completed**: 2026-01-17 03:45:00 UTC
**Status**: complete
**Priority**: medium

## Description
Compare all GGUF quantized variants (F16, Q8_0, Q4_K_M, Q4_0) on quality, size, and performance metrics. Make go/no-go decision on which variant to ship for iOS.

## Requirements
- [x] Depends on: TODO-008, TODO-009, TODO-010, TODO-011
- [x] Run evaluation on all variants
- [x] Measure: latency, tokens/sec, model size
- [x] Evaluate translation quality on test prompts
- [x] Create comparison table
- [x] Document final recommendation

## Execution Log

### Variants Tested
| Model | Size | Status |
|-------|------|--------|
| F16 | 7.24 GB | ❌ Too large for GPU memory |
| Q8_0 | 3.85 GB | ✅ Reference baseline |
| Q4_K_M | 2.32 GB | ✅ Balanced |
| Q4_0 | 2.20 GB | ✅ Aggressive |

### Performance Results (Apple M4)
| Model | Generation (t/s) | Quality |
|-------|-----------------|---------|
| Q8_0 | 21.10 | Excellent |
| Q4_K_M | 32.32 | Good |
| Q4_0 | 36.38 | Acceptable |

### Key Findings
1. Smaller quantized models are **faster** due to reduced memory bandwidth
2. Q4 models show some output quality issues (verbose explanations, occasional repetition)
3. All variants exceed target performance requirements (>5 t/s, <500ms first token)

### Go/No-Go Decision

**VERDICT: GO ✅**

### Recommended Strategy

**MVP**: Ship **Q4_K_M** (2.32 GB)
- Good quality/size balance
- Fits most modern iPhones (≥6GB RAM)
- Single variant reduces complexity
- Can add Q8_0 for high-end devices in v1.1

**Future (v1.1)**: Multi-variant shipping
- Q8_0 for iPhone 15 Pro (8GB)
- Q4_K_M for iPhone 14/13 Pro (6GB)
- Q4_0 for older devices (4GB) if needed

## Completion Criteria
- [x] docs/quantization_comparison.md with full table
- [x] Clear recommendation: "Ship Q4_K_M for MVP"
- [x] All metrics documented for future reference
- [x] Decision made: Single variant MVP, multi-variant future

## References
- ENGINEERING_PLAN.md:166-170 (Phase 2 success criteria)
- ENGINEERING_PLAN.md:275-287 (Go/No-Go matrix)
- docs/quantization_comparison.md (full analysis)
- docs/baseline_metrics.json (Q8_0 detailed metrics)

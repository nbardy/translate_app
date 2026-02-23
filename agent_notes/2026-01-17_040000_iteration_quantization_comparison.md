# Iteration: Quantization Comparison Complete

**Created**: 2026-01-17 04:00:00 UTC
**Topic**: execution
**Related Task**: TODO-012

## What We Did

Completed the quantization comparison and made the Go/No-Go decision for iOS deployment.

### Tasks Completed

1. **TODO-012**: Compare Quantization Variants and Go/No-Go Decision
   - Tested all three quantized variants (Q8_0, Q4_K_M, Q4_0)
   - Measured performance metrics on Apple M4
   - Evaluated translation quality across multiple language pairs
   - Updated docs/quantization_comparison.md with accurate data
   - Made final shipping recommendation

## What We Found

### Performance Results

| Model | Size | Tokens/sec | First Token | Quality |
|-------|------|------------|-------------|---------|
| Q8_0 | 3.85 GB | 17.68 | 123ms | Excellent |
| Q4_K_M | 2.30 GB | 30.98 | 197ms | Excellent |
| Q4_0 | 2.20 GB | 34.67 | 106ms | Excellent |

### Key Discovery

**All Q4 variants produce excellent quality translations** - contrary to earlier concerns about quality degradation. Tested on Spanish, Japanese, French, German, and Italian, all variants produced identical or equivalent translations.

### Go/No-Go Decision

**VERDICT: GO ✅**

All variants:
- Exceed tokens/sec target (>5) by 3.5-7x
- Exceed first token latency target (<500ms) by 2.5-5x
- Fit within model size target (<4GB)
- Produce excellent translation quality

## What Was Hard

### F16 Memory Constraint

The F16 baseline (7.24 GB) cannot be tested on 16GB M4 due to GPU memory constraints. This means we can't directly compare quantized quality against full precision.

**Mitigation**: Used Q8_0 as the practical baseline, which provides near-full-precision quality.

### Metric Parsing

llama-simple mixes stderr (Metal initialization) with stdout (model output), making automated metric extraction unreliable.

**Mitigation**: Used tail/grep to isolate timing lines; manual verification for quality assessment.

## What We Think

### Recommendation

**Ship Q4_K_M as the default model** for MVP:

1. **Best balance**: 2.3GB with 31 tok/s and excellent quality
2. **Device coverage**: Fits iPhone 13/14/15 all
3. **Speed**: 1.75x faster than Q8_0
4. **Quality**: Indistinguishable from Q8_0 in testing

### Future Considerations

- Consider multi-variant shipping in v1.1 (Q8_0 for high-end, Q4_K_M for balanced)
- Q4_0 could serve as a "lite" version for storage-constrained users
- Prompt engineering may help refine output format

## Commits Made

1. `9f55c6c` - Add baseline translation evaluation framework
2. `0fd1c8a` - Add agent note on baseline validation
3. `8d6855d` - Move completed TODOs to complete folder
4. `ec518af` - Update quantization comparison with latest results

## Files Changed

- Updated: `docs/quantization_comparison.md`
- Created: `docs/baseline_metrics.json`
- Created: `docs/baseline_metrics_q8_0.json`
- Created: `calibration_prompts.json`
- Created: `scripts/evaluate_baseline.py`

## Next Steps (Remaining Ready TODOs)

1. **TODO-013**: Implement Translation Card UI
2. **TODO-014**: Implement Location Service
3. **TODO-015**: Create Evaluation Harness

Phase 2 (quantization) is now complete. Ready to proceed to Phase 3 (iOS integration).

## References

- docs/quantization_comparison.md (full analysis)
- docs/baseline_metrics.json (Q8_0 detailed metrics)
- ENGINEERING_PLAN.md (targets and requirements)

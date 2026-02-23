# Full Model Evaluation Complete

**Created:** 2026-01-17 03:02:00
**Topic:** evaluation | decision
**Related Tasks:** TODO-015

## What We Did

Ran comprehensive evaluation on all three quantized GGUF models to determine the best variant for iOS deployment:
- Q8_0 (8-bit quantization, 3.85 GB)
- Q4_K_M (4-bit k-quant medium, 2.32 GB)
- Q4_0 (4-bit basic, 2.20 GB)

Used `scripts/evaluate_models.py` to measure:
- BLEU score (n-gram precision)
- chrF score (character-level F-score)
- Tokens per second (generation speed)
- First token latency (prompt processing time)
- Model file size

## What We Found

### Results Summary

| Model | Size (GB) | BLEU | chrF | Tokens/s | First Token (ms) |
|-------|-----------|------|------|----------|------------------|
| Q8_0 | 3.85 | 23.2 | 37.7 | 7.2 | 254 |
| Q4_K_M | 2.32 | 25.0 | 51.0 | 19.5 | 129 |
| Q4_0 | 2.20 | 12.1 | 38.3 | 12.4 | 378 |

### Key Observations

1. **Q4_K_M is the clear winner** - Higher quality scores AND faster speed than Q8_0
2. **Q4_0 shows quality degradation** - BLEU dropped to 12.1 (poor range)
3. **Performance targets met by Q4_K_M**:
   - Tokens/sec: 19.5 (target ≥5) ✅
   - First token: 129ms (target ≤500ms) ✅
   - Size: 2.32 GB (fits all devices) ✅

### Unexpected Finding

Q4_K_M scoring better than Q8_0 is surprising. Possible causes:
- K-quant preserves important weights better for translation
- Q8_0's larger memory footprint may cause pressure
- Sampling differences between runs

## What Was Hard

1. **Translation extraction** - Model sometimes outputs explanatory text ("Option 1 (Formal)") instead of direct translations
2. **Prompt sensitivity** - Simple "Translate to X:" prompt works better than complex system prompts for direct output

## What We Think

### Go/No-Go Decision: SHIP Q4_K_M

**Rationale:**
- Best quality scores (BLEU 25, chrF 51)
- Fastest performance (19.5 t/s, 129ms first token)
- Smallest deployable size (2.32 GB)
- Fits all target devices (iPhone 13/14/15)

### Recommendations

1. **Improve prompt engineering** to get cleaner direct translations
2. **Consider running more test samples** (currently 10-20) for statistical significance
3. **Test Q4_K_M on actual iOS device** for real-world validation (TODO-020)

## Files Changed

- `evaluation_results/eval_q8_0.json` - Q8_0 results
- `evaluation_results/eval_q4_k_m.json` - Q4_K_M results
- `evaluation_results/eval_q4_0.json` - Q4_0 results
- `docs/evaluation_report.md` - Full comparison report

## References

- scripts/evaluate_models.py (evaluation harness)
- docs/evaluation_report.md (generated report)
- ENGINEERING_PLAN.md:275-287 (Go/No-Go matrix)

# Phase 2 Quantization Progress

**Created:** 2026-01-17 02:33:00 UTC
**Topic:** progress | quantization
**Related Task:** TODO-010, TODO-011

## What We Did

Ran parallel quantization of the F16 baseline model to create Q4_K_M and Q4_0 variants.

## What We Found

### Quantization Results

| Model | Size | Reduction | Quantize Time |
|-------|------|-----------|---------------|
| F16 (baseline) | 7.2 GB | - | - |
| Q8_0 | 3.9 GB | 46% | ~20s (done earlier) |
| Q4_K_M | 2.3 GB | 68% | 45.6s |
| Q4_0 | 2.2 GB | 69% | 22.6s |

### Key Observations

1. **Q4_K_M** (mixed 4-bit) is slightly larger than Q4_0 but preserves more quality in important layers
2. **Q4_0** (uniform 4-bit) is fastest to quantize and smallest, but may have more quality loss
3. Both 4-bit variants are suitable for iPhone deployment (~2GB fits in 6GB RAM)

### Current GGUF Files

```
models/gguf/
├── translategemma-4b-f16.gguf     (7.2 GB) - baseline
├── translategemma-4b-q8_0.gguf    (3.9 GB) - best quality quantized
├── translategemma-4b-q4_k_m.gguf  (2.3 GB) - balanced quality/size
└── translategemma-4b-q4_0.gguf    (2.2 GB) - smallest, aggressive
```

## What Was Hard

- F16 evaluation is slow on CPU (~60-90s per translation)
- Need to run translations on all variants to compare quality
- Background processes need careful management to avoid orphaned llama-cli instances

## What We Think

1. **Next steps:**
   - Wait for F16 baseline evaluation to complete
   - Run same evaluation on Q8_0, Q4_K_M, Q4_0 variants
   - Compare translation quality vs size tradeoff
   - Document in TODO-012 go/no-go decision

2. **Likely outcome:**
   - Q4_K_M is the recommended shipping variant (2.3GB, good quality preservation)
   - Q8_0 for users with iPhone 15 Pro (more RAM, best quality)
   - Q4_0 only if Q4_K_M quality is insufficient for some reason

## References

- TODO-010: Q4_K_M creation (complete)
- TODO-011: Q4_0 creation (complete)
- TODO-008: F16 baseline evaluation (in progress)
- ENGINEERING_PLAN.md: Phase 2 specification

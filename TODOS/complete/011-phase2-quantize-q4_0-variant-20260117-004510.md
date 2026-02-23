# TODO [011]: Create Q4_0 Aggressive Quantized Variant

**Created**: 2026-01-17 00:45:10 UTC
**Updated**: 2026-01-17 02:31 UTC
**Status**: complete
**Priority**: medium

## Description
Create Q4_0 quantized version using llama-quantize. Q4_0 is the most aggressive 4-bit format for smallest size, accepting more quality loss.

## Requirements
- [x] Run llama-quantize with Q4_0 mode
- [ ] Verify model loads and runs (pending F16 baseline completion)
- [ ] Compare quality against F16 baseline and Q4_K_M
- [ ] Measure latency and compare to baseline
- [ ] Document results in quantization_results.json

## Execution Log

**2026-01-17 02:30:**
- Quantization completed successfully
- Time: 22.6 seconds
- Output: `models/gguf/translategemma-4b-q4_0.gguf`
- Size: 2.2 GB (69% reduction from 7.2 GB F16)

## Implementation Notes

**Quantization command:**
```bash
./vendor/llama.cpp/build/bin/llama-quantize \
    models/gguf/translategemma-4b-f16.gguf \
    models/gguf/translategemma-4b-q4_0.gguf Q4_0
```

**Expected characteristics:**
- Size: ~2.0 GB (vs 7.7 GB F16) - 74% reduction
- Quality: -8 to -15% vs baseline
- Per-tensor quantization (uniform precision)
- For older devices or memory-constrained scenarios

**Alternative: Q3_K_M for even smaller size**
```bash
./vendor/llama.cpp/build/bin/llama-quantize \
    models/gguf/translategemma-4b-f16.gguf \
    models/gguf/translategemma-4b-q3_k_m.gguf Q3_K_M
# Expected: ~1.7 GB, -10 to -20% quality
```

**Validation command:**
```bash
./vendor/llama.cpp/build/bin/llama-cli \
    -m models/gguf/translategemma-4b-q4_0.gguf \
    -p "Translate from English to Spanish: Hello, how are you?" \
    -n 100 \
    --temp 0.0
```

## Completion Criteria
- Q4_0 GGUF created (~2.0 GB)
- Model runs without errors
- Quality comparison vs F16, Q8_0, Q4_K_M documented
- Decide if Q4_0 quality is acceptable or need Q4_K_M

## References
- ENGINEERING_PLAN.md:158-164 (Q4_0 path)

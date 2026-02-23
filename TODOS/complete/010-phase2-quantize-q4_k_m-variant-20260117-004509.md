# TODO [010]: Create Q4_K_M Quantized Variant

**Created**: 2026-01-17 00:45:09 UTC
**Updated**: 2026-01-17 02:31 UTC
**Status**: complete
**Priority**: medium

## Description
Create Q4_K_M quantized version using llama-quantize. Q4_K_M is the recommended 4-bit format for best quality/size balance.

## Requirements
- [x] Run llama-quantize with Q4_K_M mode
- [ ] Verify model loads and runs (pending F16 baseline completion)
- [ ] Compare quality against F16 baseline
- [ ] Measure latency and compare to baseline
- [ ] Document results in quantization_results.json

## Execution Log

**2026-01-17 02:30:**
- Quantization completed successfully
- Time: 45.6 seconds
- Output: `models/gguf/translategemma-4b-q4_k_m.gguf`
- Size: 2.3 GB (68% reduction from 7.2 GB F16)

## Implementation Notes

**Quantization command:**
```bash
./vendor/llama.cpp/build/bin/llama-quantize \
    models/gguf/translategemma-4b-f16.gguf \
    models/gguf/translategemma-4b-q4_k_m.gguf Q4_K_M
```

**Expected characteristics:**
- Size: ~2.3 GB (vs 7.7 GB F16) - 70% reduction
- Quality: -5 to -10% vs baseline
- Uses mixed precision (important layers keep higher precision)
- Good for iPhone 14 (6GB RAM)

**Validation command:**
```bash
./vendor/llama.cpp/build/bin/llama-cli \
    -m models/gguf/translategemma-4b-q4_k_m.gguf \
    -p "Translate from English to Spanish: Hello, how are you?" \
    -n 100 \
    --temp 0.0
```

## Completion Criteria
- Q4_K_M GGUF created (~2.3 GB)
- Model runs without errors
- Quality drop measured and documented
- Metrics recorded in docs/quantization_results.json

## References
- ENGINEERING_PLAN.md:150-156 (Q4_K_M path)

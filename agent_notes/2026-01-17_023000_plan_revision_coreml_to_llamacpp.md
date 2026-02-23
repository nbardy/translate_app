# Plan Revision: Core ML → llama.cpp/GGUF

**Created**: 2026-01-17 02:30:00 UTC
**Type**: decision
**Related Tasks**: TODO-007, TODO-008, TODO-009, TODO-010, TODO-011, TODO-012

## What We Did

Pivoted the entire model deployment strategy from direct Core ML conversion to llama.cpp with GGUF format.

## Why The Change

### Original Plan (Core ML)
1. Export PyTorch model to Core ML via coremltools
2. Quantize using coremltools quantization_utils
3. Deploy directly to iOS via Core ML framework

### What Blocked Us
When attempting to convert TranslateGemma-4B (Gemma3 architecture) to Core ML:

```
ERROR - converting 'new_ones' op (located at: 'model/model/56'):
PyTorch convert function for op 'new_ones' not implemented.
```

Root causes:
1. **`new_ones` / `new_zeros`**: Gemma3 uses dynamic tensor creation ops not supported by coremltools
2. **DynamicCache**: Complex KV cache pattern not directly traceable
3. **SDPA attention**: Scaled dot-product attention has tracing warnings

These are fundamental architecture issues, not configuration problems.

### New Plan (llama.cpp/GGUF)
1. Convert HuggingFace weights to GGUF format via llama.cpp tools
2. Quantize using llama-quantize (Q8_0, Q4_K_M, Q4_0)
3. Deploy to iOS via llama.cpp xcframework with Swift bindings

## What Changed

### Phase 1: Baseline
- **Before**: Core ML FP16 export via coremltools
- **After**: GGUF F16 conversion via convert_hf_to_gguf.py ✅ DONE

### Phase 2: Quantization
- **Before**: coremltools quantization_utils (linear INT4/INT8, palettization)
- **After**: llama-quantize (Q8_0, Q4_K_M, Q4_0)

### Phase 3: iOS Integration
- **Before**: Core ML Swift APIs (MLModel, MLComputeUnits)
- **After**: llama.cpp xcframework with C bridging header

### File Changes
- ENGINEERING_PLAN.md: Updated Phases 1-3, key decisions, risks
- TODO-007: Marked complete (GGUF conversion done)
- TODO-008-012: Rewritten for GGUF workflow

## Current State

### Files Created
```
models/gguf/
├── translategemma-4b-f16.gguf   (7.7 GB) - F16 baseline
└── translategemma-4b-q8_0.gguf  (4.1 GB) - Q8_0 quantized
```

### Next Steps
1. TODO-008: Validate F16 GGUF translation quality
2. TODO-009: Validate Q8_0 quality vs baseline
3. TODO-010: Create Q4_K_M variant (~2.3 GB)
4. TODO-011: Create Q4_0 variant (~2.0 GB)
5. TODO-012: Compare all variants, decide what to ship

## What Was Hard

- Discovering Core ML limitation required actual conversion attempt
- Research took time to identify llama.cpp as the correct alternative
- Had to update multiple files to maintain plan consistency

## What We Think

### Pros of llama.cpp Approach
1. **Proven**: llama.cpp has active Gemma support
2. **Flexible**: Many quantization options (Q8_0, Q6_K, Q5_K_M, Q4_K_M, Q4_0, etc.)
3. **iOS Ready**: Has build-xcframework.sh for iOS deployment
4. **Community**: Large community, frequent updates
5. **Optional ANE**: llama.cpp supports Metal acceleration

### Cons
1. **C Bridge**: Need Swift ↔ C bridging code
2. **Less Native**: Not as integrated as Core ML into iOS ecosystem
3. **Bundle Size**: llama.cpp framework adds some size

### Recommendation
Proceed with llama.cpp. The ecosystem is mature and the alternative (implementing custom Core ML ops) would be significantly more work.

## Lessons Learned

1. **Test early**: Should have attempted Core ML conversion before writing detailed conversion scripts
2. **Have fallback plan**: ENGINEERING_PLAN.md already mentioned llama.cpp as fallback - good planning
3. **Document blockers**: Research notes are valuable for future reference

## References

- agent_notes/2026-01-17_020500_coreml_conversion_research.md (detailed research)
- ENGINEERING_PLAN.md (updated plan)
- TODOS/complete/007-phase1-export-fp16-gguf-baseline-20260117-004506.md

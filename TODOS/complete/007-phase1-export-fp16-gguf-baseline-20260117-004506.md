# TODO [007]: Export FP16 GGUF Baseline Model

**Created**: 2026-01-17 00:45:06 UTC
**Status**: COMPLETED
**Completed**: 2026-01-17 02:30:00 UTC
**Priority**: high

## Description
Create FP16 baseline model for TranslateGemma-4B. Originally attempted Core ML conversion, but Gemma3 architecture is not compatible. **Pivoted to llama.cpp GGUF format.**

## Original Requirements (Core ML - NOT VIABLE)
- [x] Trace the PyTorch model with sample inputs
- [x] Attempt export to Core ML using coremltools
- [x] **BLOCKED**: `new_ones` op not supported by coremltools
- [x] **DECISION**: Pivot to llama.cpp GGUF approach

## Revised Requirements (GGUF - COMPLETED)
- [x] Clone llama.cpp to vendor/llama.cpp
- [x] Build llama.cpp with cmake
- [x] Convert HuggingFace weights to GGUF F16 format
- [x] Create Q8_0 quantized variant as bonus

## Execution Log

### Attempt 1: Direct coremltools conversion - FAILED
```bash
uv run python scripts/convert_to_coreml.py --context-size 512
```

**Result**: FAILED
```
ERROR - converting 'new_ones' op (located at: 'model/model/56'):
PyTorch convert function for op 'new_ones' not implemented.
```

### Root Cause
TranslateGemma-4B (Gemma3 architecture) uses operations not supported by coremltools:
1. `new_ones` / `new_zeros` - Dynamic tensor creation
2. DynamicCache - Complex KV cache management
3. SDPA attention - Warnings during tracing

### Pivot to llama.cpp GGUF - SUCCESS

**Step 1: Clone and build llama.cpp**
```bash
git clone https://github.com/ggml-org/llama.cpp vendor/llama.cpp
cd vendor/llama.cpp && cmake -B build && cmake --build build -j
```

**Step 2: Convert to GGUF F16**
```bash
python vendor/llama.cpp/convert_hf_to_gguf.py models/translategemma-4b-it \
    --outfile models/gguf/translategemma-4b-f16.gguf --outtype f16
```
Result: `models/gguf/translategemma-4b-f16.gguf` (7.7 GB)

**Step 3: Create Q8_0 variant**
```bash
./vendor/llama.cpp/build/bin/llama-quantize \
    models/gguf/translategemma-4b-f16.gguf \
    models/gguf/translategemma-4b-q8_0.gguf Q8_0
```
Result: `models/gguf/translategemma-4b-q8_0.gguf` (4.1 GB)

## Outputs

| File | Size | Format |
|------|------|--------|
| `models/gguf/translategemma-4b-f16.gguf` | 7.7 GB | F16 baseline |
| `models/gguf/translategemma-4b-q8_0.gguf` | 4.1 GB | Q8_0 quantized |

## Completion Criteria ✅
- ✅ GGUF F16 baseline file created
- ✅ Q8_0 quantized variant created
- ⏳ Validate model loads in llama-cli (next TODO)
- ⏳ Record baseline metrics (next TODO)

## Key Learnings
1. **Direct Core ML conversion is NOT viable** for Gemma3 architecture
2. **llama.cpp GGUF** is the correct approach for iOS deployment
3. Engineering plan updated to reflect this pivot
4. All subsequent quantization TODOs should use llama-quantize

## Impact on Plan
- ENGINEERING_PLAN.md updated with llama.cpp approach
- Phase 1 now uses GGUF instead of Core ML
- Phase 2 quantization uses llama-quantize
- Phase 3 iOS integration uses llama.cpp xcframework

## References
- agent_notes/2026-01-17_020500_coreml_conversion_research.md
- ENGINEERING_PLAN.md (updated)

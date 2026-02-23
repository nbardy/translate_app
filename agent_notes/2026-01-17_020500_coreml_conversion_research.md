# Research: Core ML Conversion for TranslateGemma-4B

**Created**: 2026-01-17 02:05:00 UTC
**Type**: research
**Related Tasks**: TODO-007, TODO-009, TODO-010, TODO-011

## What We Did

Attempted direct PyTorch to Core ML conversion for TranslateGemma-4B using coremltools.

## What We Found

### Direct Conversion Fails

The direct `torch.jit.trace` → `coremltools.convert` pipeline fails due to unsupported operations:

```
ERROR - converting 'new_ones' op (located at: 'model/model/56'):
PyTorch convert function for op 'new_ones' not implemented.
```

This is a known limitation when converting complex transformer models to Core ML.

### Why It Fails

1. **Dynamic Shapes**: Gemma3 uses dynamic tensor operations (`new_ones`, `new_zeros`) that don't have Core ML equivalents
2. **Complex Attention**: The SDPA (Scaled Dot-Product Attention) implementation has tracing warnings
3. **KV Cache**: The DynamicCache implementation is not directly traceable
4. **Custom Ops**: Gemma3 has architecture-specific operations not in coremltools

### Successful Parts

- PyTorch model loads correctly
- `torch.jit.trace` succeeds for basic forward pass
- Model architecture is accessible (34 layers, 4 KV heads, 256 head_dim)

## Alternative Approaches for iOS Deployment

### Option 1: llama.cpp with Core ML Backend (Recommended)

**Pros**:
- Proven on iOS
- Handles Gemma models
- Has Core ML/ANE acceleration option
- Active community support

**Cons**:
- Requires GGUF conversion
- Less control over inference loop

**Implementation**:
```bash
# In vendor/llama.cpp:
./convert_hf_to_gguf.py ./models/translategemma-4b-it
./llama-quantize model.gguf model-q4.gguf Q4_K_M
```

### Option 2: ONNX → Core ML Pipeline

**Pros**:
- More compatible export path
- Better handling of dynamic shapes

**Cons**:
- Two-step conversion
- May still fail on complex ops

**Implementation**:
```python
# Export to ONNX first
torch.onnx.export(model, inputs, "model.onnx", ...)
# Then convert to Core ML
ct.converters.onnx.convert(model="model.onnx", ...)
```

### Option 3: Apple's ml-gemma (If Available)

**Pros**:
- Official Apple implementation
- Optimized for ANE

**Cons**:
- May not support TranslateGemma variant
- Less flexibility

### Option 4: Custom Core ML Implementation

**Pros**:
- Full control
- Optimized for specific use case

**Cons**:
- High effort
- Requires deep Core ML expertise

## Recommendation

For this project, proceed with **Option 1: llama.cpp with Core ML/ANE backend**:

1. Already have vendor/llama.cpp cloned (TODO-002)
2. Proven to work with Gemma models
3. Has quantization support (Q4_K_M, Q8_0)
4. Swift bindings available

### Revised Phase 1 Plan

Instead of direct Core ML export:
1. Convert TranslateGemma to GGUF format using llama.cpp
2. Quantize to Q4_K_M or Q8_0
3. Use llama.cpp's Core ML backend for ANE acceleration
4. Wrap in Swift for iOS app

## What Was Hard

- coremltools has limited support for modern transformer ops
- Gemma3's DynamicCache is not trace-friendly
- Variable-length sequence handling requires special care

## What We Think

Direct Core ML conversion is not viable for TranslateGemma-4B with current tools. The llama.cpp approach is the most practical path to iOS deployment. This affects:
- TODO-007: Change approach to GGUF conversion
- TODO-008: Validate via llama.cpp instead of Core ML
- TODO-009/010/011: Quantization via llama-quantize instead of coremltools

## References

- coremltools issue tracker: Common ops not supported
- llama.cpp Gemma support: https://github.com/ggerganov/llama.cpp
- Apple's Core ML documentation on custom ops

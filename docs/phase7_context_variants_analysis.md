# Phase 7: Context Variant Analysis & Planning

**Created:** 2026-01-17
**Status:** Analysis Complete
**Related TODO:** TODO-023

---

## Executive Summary

This document analyzes how different context sizes affect TranslateGemma-4B performance on iOS devices. Key findings:

1. **Context is a runtime parameter** - No need to rebuild GGUF models for different contexts
2. **KV cache scales linearly with context** - Each context token adds ~17 KB to memory
3. **Recommendation**: Use context=1024 as default, context=512 for 4GB devices, context=2048 for power users

---

## Model Architecture Parameters

From the GGUF metadata analysis:

| Parameter | Value | Impact |
|-----------|-------|--------|
| Layers | 34 | KV cache per layer |
| Attention Heads | 8 | - |
| KV Heads | 4 | Memory efficiency (GQA) |
| Key Length | 256 | Bytes per K tensor |
| Value Length | 256 | Bytes per V tensor |
| Hidden Size | 2560 | - |
| Native Context | 131,072 | Max supported |
| Sliding Window | 1024 | Optimization for long contexts |

---

## Key Finding: Context is a Runtime Parameter

**Critical Discovery:** Context size is set at runtime via `-c N` flag in llama.cpp, NOT baked into the GGUF model.

```bash
# Same model, different contexts:
llama-cli -m model.gguf -c 512    # Uses 512 token context
llama-cli -m model.gguf -c 1024   # Uses 1024 token context
llama-cli -m model.gguf -c 2048   # Uses 2048 token context
```

**Implication:** We can ship a SINGLE GGUF file and adjust context at runtime based on device capabilities. No need for multiple model variants per context size.

---

## KV Cache Memory Formula

### Formula
```
KV Cache Size = 2 * n_layers * n_kv_heads * head_dim * context_length * dtype_size
```

### For TranslateGemma-4B (F16 KV cache):
```
KV Cache = 2 * 34 * 4 * 256 * context * 2 bytes (F16)
         = 139,264 * context bytes
         = 136 KB per context token
         = ~0.133 MB per context token
```

### Calculated KV Cache Sizes

| Context | KV Cache (F16) | KV Cache (Q8) | KV Cache (Q4) |
|---------|----------------|---------------|---------------|
| 512     | 68 MB          | 34 MB         | 17 MB         |
| 1024    | 136 MB         | 68 MB         | 34 MB         |
| 2048    | 272 MB         | 136 MB        | 68 MB         |
| 4096    | 544 MB         | 272 MB        | 136 MB        |

**Note:** llama.cpp supports quantized KV cache via `-ctk q8_0` and `-ctv q8_0` flags, which can halve or quarter KV memory at the cost of slight quality degradation.

---

## Total Memory Projections

### Memory Components
1. **Model Weights** - Fixed based on quantization
2. **KV Cache** - Scales with context (see above)
3. **Compute Buffers** - ~500 MB overhead
4. **App/OS Overhead** - ~500 MB

### Q4_K_M (MVP Model) Memory by Context

| Context | Model | KV Cache | Compute | Total | Target Device |
|---------|-------|----------|---------|-------|---------------|
| 512     | 2.3 GB | 68 MB   | 500 MB  | ~2.9 GB | iPhone 13 (4GB) |
| 1024    | 2.3 GB | 136 MB  | 500 MB  | ~3.0 GB | iPhone 14 (6GB) |
| 2048    | 2.3 GB | 272 MB  | 500 MB  | ~3.1 GB | iPhone 15 Pro (8GB) |

### Q8_0 (High Quality) Memory by Context

| Context | Model | KV Cache | Compute | Total | Target Device |
|---------|-------|----------|---------|-------|---------------|
| 512     | 3.85 GB | 68 MB  | 500 MB  | ~4.5 GB | iPhone 14 Pro (6GB) |
| 1024    | 3.85 GB | 136 MB | 500 MB  | ~4.5 GB | iPhone 15 Pro (8GB) |
| 2048    | 3.85 GB | 272 MB | 500 MB  | ~4.7 GB | iPhone 15 Pro (8GB) |

---

## Performance Scaling (Projected)

Based on M4 baseline data, extrapolated to iPhone hardware:

### Generation Speed (tokens/sec)

| Model | M4 Baseline | iPhone 15 Pro* | iPhone 14* | iPhone 13* |
|-------|-------------|----------------|------------|------------|
| Q8_0  | 24.2 t/s    | ~12-15 t/s     | ~8-10 t/s  | ~5-7 t/s   |
| Q4_K_M| 34.4 t/s    | ~17-20 t/s     | ~12-14 t/s | ~8-10 t/s  |
| Q4_0  | 36.1 t/s    | ~18-22 t/s     | ~13-15 t/s | ~9-11 t/s  |

*Projected based on ~0.5-0.6x M4 performance for A17, ~0.3-0.4x for A16, ~0.25-0.3x for A15

### Context Impact on Latency

Larger context increases:
1. **Prompt processing time** - Linear with input length
2. **First token latency** - Slight increase from KV cache setup
3. **Memory pressure** - May trigger swapping on constrained devices

| Context | First Token (M4) | First Token (iPhone, projected) |
|---------|------------------|--------------------------------|
| 512     | ~100 ms          | ~200-300 ms                    |
| 1024    | ~120 ms          | ~250-400 ms                    |
| 2048    | ~150 ms          | ~350-500 ms                    |

---

## Sliding Window Attention (SWA)

TranslateGemma uses **interleaved SWA** (see config.json `layer_types`):
- 29 layers use sliding_attention (window=1024)
- 5 layers use full_attention (global context)

**Implication:** The model naturally handles long contexts efficiently. Sliding attention layers only need to cache 1024 tokens, while full attention layers cache the full context.

This means our KV cache formula is an **upper bound**. Actual memory usage may be lower due to SWA optimization.

---

## Recommendations

### Default Settings per Device Tier

| Device Tier | RAM | Model | Context | Rationale |
|-------------|-----|-------|---------|-----------|
| **High** (iPhone 15 Pro) | 8 GB | Q8_0 | 1024 | Best quality, plenty of headroom |
| **Medium** (iPhone 14/14 Pro) | 6 GB | Q4_K_M | 1024 | Good balance |
| **Low** (iPhone 13/SE) | 4 GB | Q4_K_M | 512 | Memory constrained |

### Implementation Strategy

```swift
// Pseudo-code for device detection
func selectModelConfig() -> ModelConfig {
    let ram = ProcessInfo.processInfo.physicalMemory / (1024 * 1024 * 1024) // GB

    switch ram {
    case _ where ram >= 8:
        return ModelConfig(model: "q8_0", context: 1024)
    case _ where ram >= 6:
        return ModelConfig(model: "q4_k_m", context: 1024)
    default:
        return ModelConfig(model: "q4_k_m", context: 512)
    }
}
```

### Quantized KV Cache Option

For memory-constrained scenarios, consider:
```bash
# Reduce KV cache memory by 50%
-ctk q8_0 -ctv q8_0

# Or by 75% (more aggressive)
-ctk q4_0 -ctv q4_0
```

This can be exposed to users as a "Low Memory Mode" toggle.

---

## App Mode Configuration (Phase 7)

As specified in ENGINEERING_PLAN.md:

### Fast Mode (ctx=512)
- **Use case:** Quick translations, memory-constrained devices
- **Memory:** Lowest
- **Latency:** Fastest first token
- **Quality:** May truncate long conversations

### Balanced Mode (ctx=1024) - DEFAULT
- **Use case:** Normal translation tasks
- **Memory:** Moderate
- **Latency:** Good
- **Quality:** Handles typical conversation length

### Quality Mode (ctx=2048)
- **Use case:** Long documents, power users
- **Memory:** Highest
- **Latency:** Slower first token
- **Quality:** Best for long-form content

---

## Implementation Checklist

- [x] Research context as runtime parameter (CONFIRMED)
- [x] Calculate KV cache memory formulas
- [x] Create performance projections
- [x] Document device tier recommendations
- [ ] Implement device detection in Swift
- [ ] Add context selection UI
- [ ] Test on actual devices
- [ ] Validate memory projections

---

## Key Takeaways

1. **One GGUF, many contexts**: No need to ship multiple model files per context size
2. **KV cache is the variable**: ~136 KB per context token (F16), can be reduced with quantization
3. **Start with ctx=1024**: Safe default that works on most devices
4. **Dynamic adjustment**: Can reduce context if memory pressure detected
5. **SWA helps**: Model architecture already optimized for long contexts

---

## References

- ENGINEERING_PLAN.md:315-327 (Phase 7 specification)
- docs/quantization_comparison.md (baseline metrics)
- models/translategemma-4b-it/config.json (model architecture)
- vendor/llama.cpp/tools/cli/README.md (context parameters)

---

**Document Status:** Complete
**Next Action:** Implement device detection and context selection in TranslateGemmaRunner.swift

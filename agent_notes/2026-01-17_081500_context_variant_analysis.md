# Phase 7 Context Variant Analysis Complete

**Created:** 2026-01-17 08:15:00
**Topic:** research, documentation
**Related Task:** TODO-023

## What We Did

Completed TODO-023: Phase 7 Context Variant Analysis. This involved:
1. Researching how llama.cpp handles context size
2. Extracting model architecture parameters from GGUF metadata
3. Calculating KV cache memory formulas
4. Creating performance projections for iOS devices
5. Documenting recommendations in `docs/phase7_context_variants_analysis.md`

## What We Found

### Critical Discovery: Context is Runtime

The most important finding: **context size is a runtime parameter**, not baked into the model.

```bash
# Same GGUF, different contexts:
llama-cli -m model.gguf -c 512    # 512 token context
llama-cli -m model.gguf -c 2048   # 2048 token context
```

This means we can ship ONE model file and adjust context dynamically based on device capabilities. No need for multiple GGUF variants per context size.

### Model Architecture (from GGUF metadata)

```
Architecture: Gemma3
Layers: 34
Attention Heads: 8
KV Heads: 4 (GQA = 2x memory efficiency)
Head Dimension: 256
Native Context: 131,072
Sliding Window: 1024
```

### KV Cache Memory Formula

```
KV Cache = 2 * n_layers * n_kv_heads * head_dim * context * dtype_bytes
         = 2 * 34 * 4 * 256 * context * 2 (F16)
         = ~136 KB per context token
```

For ctx=1024: ~136 MB KV cache
For ctx=512: ~68 MB KV cache

### Total Memory by Device

| Device | RAM | Recommended Model | Context | Total Memory |
|--------|-----|-------------------|---------|--------------|
| iPhone 15 Pro | 8 GB | Q8_0 | 1024 | ~4.5 GB |
| iPhone 14 | 6 GB | Q4_K_M | 1024 | ~3.0 GB |
| iPhone 13 | 4 GB | Q4_K_M | 512 | ~2.9 GB |

## What Was Hard

### Metal Crash on macOS

During testing, llama-cli crashed with Metal errors:
```
ggml-metal-context.m:235: fatal error
```

This appears to be a known issue with certain Metal configurations. The crash prevented getting real-time memory readings, so memory projections are based on formula calculations rather than direct measurement.

### Verifying KV Cache Quantization

llama.cpp supports `-ctk q8_0` and `-ctv q8_0` for quantized KV cache, but couldn't verify actual memory savings due to the Metal crash. This should be tested on iOS devices.

## What We Think

### Recommendations

1. **Default to ctx=1024** - Safe for most modern iPhones, good balance
2. **Implement dynamic context** - Detect device RAM, adjust context automatically
3. **Consider KV cache quantization** - `-ctk q8_0` could save ~50% KV memory
4. **Ship single GGUF** - No need for context-specific model variants

### Implementation Path

```swift
func selectContext() -> Int {
    let ram = ProcessInfo.processInfo.physicalMemory / (1024 * 1024 * 1024)
    switch ram {
    case _ where ram >= 8: return 2048  // Quality mode
    case _ where ram >= 6: return 1024  // Balanced
    default: return 512                  // Low memory
    }
}
```

## References

- docs/phase7_context_variants_analysis.md (full analysis document)
- models/translategemma-4b-it/config.json (model architecture)
- vendor/llama.cpp/tools/cli/README.md (context parameters)
- docs/quantization_comparison.md (baseline performance data)

## Files Changed

- Created: `docs/phase7_context_variants_analysis.md`
- Moved: `todos/ready/023-*.md` → `todos/complete/023-*.md`

## Commit

```
70db2c2 [TODO-023] Complete Phase 7 context variant analysis
```

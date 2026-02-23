# TODO [023]: Phase 7 - Context Variant Analysis & Planning

**Created**: 2026-01-17 07:25:00 UTC
**Completed**: 2026-01-17 08:15:00 UTC
**Status**: complete
**Priority**: high
**Phase**: 7

## Description
Document and plan the multi-context variant strategy before implementation. Create an analysis of how different context sizes (512, 1024, 2048) affect performance, memory, and quality for each quantization variant.

## Requirements
- [x] Research how llama.cpp context size affects model behavior
- [x] Calculate memory footprint for each context size
- [x] Extrapolate latency from M4 baseline to iOS devices
- [x] Create performance projection matrix for iPhone 13/14/15
- [x] Document trade-offs (speed vs quality vs memory)
- [x] Recommend default context size per device tier
- [x] Create `docs/phase7_context_variants_analysis.md`

## Implementation Notes

**Context sizes defined in ENGINEERING_PLAN.md:**
- Fast (ctx=512): smallest memory, fastest
- Balanced (ctx=1024): default
- Quality (ctx=2048): max quality, higher latency

**Key considerations:**
- Q4_K_M at 2.3GB is the MVP variant
- Context affects KV cache size (proportional to context length)
- iPhone 13 has 4GB RAM, iPhone 15 Pro has 8GB
- We need to determine if context actually needs to be baked into model or is a runtime parameter

**Research questions:**
1. Is context a compile-time or runtime parameter in llama.cpp?
2. What's the memory overhead per context token?
3. Can we dynamically adjust context during app use?

## Completion Criteria
- Analysis document exists at `docs/phase7_context_variants_analysis.md`
- Memory calculations documented with formulas
- Performance projections for all device tiers
- Clear recommendation for MVP default settings

## References
- ENGINEERING_PLAN.md:315-327 (Phase 7 specification)
- vendor/llama.cpp/examples/main/README.md (context parameters)
- docs/quantization_comparison.md (existing M4 baseline)

---

## Execution Log

### Research Results

**Key Finding #1: Context is a RUNTIME parameter**
- Confirmed via llama.cpp CLI documentation: `-c, --ctx-size N`
- No need to rebuild GGUF models for different context sizes
- Single model file can serve all context configurations

**Key Finding #2: KV Cache Memory Formula**
```
KV Cache = 2 * n_layers * n_kv_heads * head_dim * context * dtype_size
         = 2 * 34 * 4 * 256 * context * 2 (for F16)
         = ~136 KB per context token
```

**Key Finding #3: TranslateGemma uses Sliding Window Attention**
- 29/34 layers use sliding attention (window=1024)
- 5/34 layers use full attention
- This reduces effective KV cache memory vs naive calculation

### Model Parameters Extracted
- Layers: 34
- Attention heads: 8
- KV heads: 4 (GQA = 2x memory efficiency)
- Head dimension: 256
- Native context: 131,072
- Sliding window: 1024

### Memory Projections Created
| Context | Model (Q4_K_M) | KV Cache | Total |
|---------|----------------|----------|-------|
| 512     | 2.3 GB         | ~68 MB   | ~2.9 GB |
| 1024    | 2.3 GB         | ~136 MB  | ~3.0 GB |
| 2048    | 2.3 GB         | ~272 MB  | ~3.1 GB |

### Device Recommendations
- iPhone 15 Pro (8GB): Q8_0 + ctx=1024
- iPhone 14 (6GB): Q4_K_M + ctx=1024
- iPhone 13 (4GB): Q4_K_M + ctx=512

### Output
- Created: `docs/phase7_context_variants_analysis.md`
- Contains: Full memory formulas, projections, recommendations

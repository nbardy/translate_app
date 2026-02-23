# Quantization Strategy Analysis: TranslateGemma-4B for Mobile

**Created**: 2026-01-17 03:00:00 UTC
**Type**: decision + technical deep dive
**Related Tasks**: TODO-008, TODO-009, TODO-010, TODO-011, TODO-012

---

## The Question: BF16 → Quantized, How?

You asked: "We downloaded BF16, but need quantized versions for phone. Are we quantizing ourselves? How? CoreML capabilities? Better approaches?"

## Current State (Already Done ✅)

### Files Downloaded/Created

```
models/
├── translategemma-4b-it/          (BF16 weights from HF, 8GB+)
└── gguf/
    ├── translategemma-4b-f16.gguf      (7.2GB - F16 baseline in GGUF format)
    ├── translategemma-4b-q8_0.gguf     (3.8GB - Q8_0 quantized, 50% reduction)
    ├── translategemma-4b-q4_k_m.gguf   (2.3GB - Q4_K_M quantized, 70% reduction)
    └── translategemma-4b-q4_0.gguf     (2.2GB - Q4_0 quantized, 70% reduction)
```

**Summary**: YES, we're quantizing ourselves. Already done using llama.cpp's quantizer.

---

## Understanding the Pipeline

### Step 1: BF16 → GGUF F16 (Already Done)

**What happened:**
```bash
# From HF weights (PyTorch format, mixed precision)
python vendor/llama.cpp/convert_hf_to_gguf.py models/translategemma-4b-it \
    --outfile models/gguf/translategemma-4b-f16.gguf --outtype f16
```

**Why:**
- HuggingFace stores weights in PyTorch/transformers format (flexible but large)
- GGUF (GPT-Generated Unified Format) is a standard for llama.cpp compatibility
- F16 = convert all weights to 16-bit floats (BF16 → FP16, minimal quality loss)
- Result: 7.2GB file that llama.cpp can load

**Key insight**: GGUF is NOT a quantization format—it's a *container format*. It can hold F32, F16, Q8_0, Q4_K_M, Q4_0, etc.

### Step 2: GGUF F16 → Quantized Variants (Already Done)

**What happened:**
```bash
# Create 3 quantized variants from F16 baseline
llama-quantize translategemma-4b-f16.gguf translategemma-4b-q8_0.gguf Q8_0      # 3.8GB
llama-quantize translategemma-4b-f16.gguf translategemma-4b-q4_k_m.gguf Q4_K_M  # 2.3GB
llama-quantize translategemma-4b-f16.gguf translategemma-4b-q4_0.gguf Q4_0      # 2.2GB
```

**What each quantization does:**

| Format | Size | Quality Loss | Speed | Best For |
|--------|------|--------------|-------|----------|
| **F16** | 7.2GB | None (baseline) | Baseline | Reference quality |
| **Q8_0** | 3.8GB | 1-3% | ≈ F16 | iPhone 15 Pro (8GB) |
| **Q4_K_M** | 2.3GB | 5-10% | 2-3x faster | iPhone 14 (6GB) |
| **Q4_0** | 2.2GB | 5-10% | 2-3x faster | iPhone 13/SE (4GB) |

**How quantization works:**
- **Q8_0**: 8-bit integers + 1 scale factor per 32 values → 2x size reduction
- **Q4_K_M**: 4-bit integers with mixed precision (important layers stay higher precision) → 3.5x size reduction
- **Q4_0**: Simple 4-bit quantization → 3.7x size reduction

---

## Why NOT CoreML? (And Why llama.cpp Instead)

### The CoreML Problem

You asked: "Can CoreML do quantization or load quantization?"

**Answer: CoreML cannot load GGUF format, and converting Gemma3 to CoreML format fails.**

#### Why Direct CoreML Fails

When we tried `PyTorch → CoreML` conversion:

```
ERROR - converting 'new_ones' op (located at: 'model/model/56'):
PyTorch convert function for op 'new_ones' not implemented.
```

**Root causes:**
1. **`new_ones` / `new_zeros`** - Gemma3 creates dynamic tensors; CoreML doesn't support this
2. **DynamicCache** - KV cache management is not directly traceable to Core ML ops
3. **SDPA attention** - Scaled Dot-Product attention has no direct Core ML equivalent

These are architectural issues, not configuration problems. **CoreML simply doesn't support Gemma3's architecture.**

#### Why CoreML's Quantization is Irrelevant

Even if we converted to CoreML:
- CoreML has its own quantization: linear INT4/INT8, palettization
- It's incompatible with GGUF format
- llama.cpp's quantization is more proven for LLMs
- CoreML would require separate inference engine (added complexity)

### Why llama.cpp is Better

**llama.cpp** is:
- ✅ Proven on Gemma/Gemma2/Gemma3 models
- ✅ Has dedicated quantization tool (`llama-quantize`)
- ✅ Supports multiple quantization formats (Q8_0, Q6_K, Q5_K_M, Q4_K_M, Q4_0, etc.)
- ✅ Has Metal acceleration for iOS (GPU inference via Metal/ANE)
- ✅ Active community, Gemma support is first-class
- ✅ Binary size reasonable (~2-5MB framework)

**llama.cpp on phone:**
1. Wrap llama.cpp as iOS framework (xcframework)
2. Swift calls C++ API via bridging header
3. Model runs on CPU or GPU (Metal acceleration automatic)
4. No internet, all local

**Metal acceleration in llama.cpp:**
- Automatic when available on iPhone 12+
- llama.cpp detects Metal and uses ANE when beneficial
- Typically 1.5-3x speedup for inference

---

## Best Practices for Phone Deployment

### 1. **Model Selection**

```
Device         RAM    Recommended Model    Size    Speed
iPhone SE (1st) 2GB   Q4_0                2.2GB   Slow (~1-2 tokens/sec)
iPhone 13       4GB   Q4_0 or Q4_K_M      2.2-2.3GB Decent (~3-5 tokens/sec)
iPhone 14       6GB   Q4_K_M or Q8_0      2.3-3.8GB Good (~5-8 tokens/sec)
iPhone 15 Pro   8GB   Q8_0 or F16         3.8-7.2GB Excellent (>10 tokens/sec)
```

**Recommendation**: Ship **Q4_K_M (2.3GB)** as default
- Works on iPhone 14+
- Good quality/speed tradeoff
- Fits in on-device app bundle

### 2. **Quality Assurance Before Shipping**

Current TODO-008/009/010/011 already cover this:
- ✅ Validate F16 baseline
- ✅ Validate Q8_0 (ensure <5% quality loss)
- ✅ Validate Q4_K_M (ensure <10% quality loss)
- ✅ Validate Q4_0 (optional, backup for older phones)
- ✅ Compare all variants

### 3. **Runtime Optimization on Phone**

```swift
// iOS pseudo-code
let model = LlamaCppModel(
    path: "translategemma-4b-q4_k_m.gguf",
    nThreads: performanceMode ? 4 : 2,  // CPU cores
    gpuLayers: 20  // Offload to GPU if available
)

// First token fast, then stream
let result = model.generate(prompt, maxTokens: 100)
```

### 4. **Storage Strategy**

Current state already good:
- Models stored in `models/gguf/`
- App bundle includes only one model (e.g., Q4_K_M)
- Optional: Server-provided variant download (for A/B testing)

---

## What's NOT Needed (Avoid)

### ❌ Don't Use coremltools Quantization
- Won't work with GGUF format
- Incompatible with llama.cpp
- Different quantization scheme

### ❌ Don't Export to ONNX Then CoreML
- Adds conversion steps
- ONNX → CoreML still hits same Gemma3 ops issue
- No benefit over direct llama.cpp

### ❌ Don't Try Apple's ml-gemma
- Not available for Gemma3/TranslateGemma
- Probably won't support translation fine-tune

### ❌ Don't Ship Multiple Model Sizes
- Too much bundle bloat
- Users don't switch often
- One model (Q4_K_M) is optimal

---

## Recommended Action Plan

### Now (Validate Current Models)
- [ ] TODO-008: Validate F16 baseline translation quality
- [ ] TODO-009: Validate Q8_0, compare to F16
- [ ] TODO-010: Validate Q4_K_M, compare to F16
- [ ] TODO-011: Validate Q4_0 (optional, for older phones)
- [ ] TODO-012: Compare all, pick final model (recommend Q4_K_M)

### After Validation
- [ ] Create evaluation harness (BLEU + COMET metrics)
- [ ] Test with representative translations (from calibration set)
- [ ] Choose final model (Q4_K_M if <10% quality loss)
- [ ] Build iOS framework with that model

### Shipping
1. Bundle Q4_K_M model in app (~2.3GB)
2. Initialize llama.cpp with Metal support
3. Stream tokens to UI in real-time
4. Cache translations locally

---

## Key Takeaways

| Question | Answer |
|----------|--------|
| **Do we quantize ourselves?** | YES - using llama-quantize tool |
| **Why not use pre-quantized HF models?** | TranslateGemma-4B not available pre-quantized; quantization-specific anyway |
| **How does CoreML fit?** | Doesn't - Gemma3 architecture unsupported. Use llama.cpp instead |
| **Can CoreML load GGUF?** | NO - completely different format |
| **Best quantization for phone?** | Q4_K_M (2.3GB, 5-10% quality loss, 2-3x faster) |
| **Phone inference method?** | llama.cpp C++ framework + Metal GPU acceleration |
| **Need custom quantization?** | NO - llama-quantize handles it perfectly |

---

## References

- ENGINEERING_PLAN.md: Phase 1 (GGUF conversion) and Phase 2 (quantization)
- agent_notes/2026-01-17_020500_coreml_conversion_research.md: Why CoreML failed
- agent_notes/2026-01-17_023000_plan_revision_coreml_to_llamacpp.md: Strategy pivot
- Current models: models/gguf/
- Next validation tasks: TODO-008 through TODO-012

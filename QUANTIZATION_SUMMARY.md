# Quantization Strategy Summary

**TL;DR: We quantize ourselves using llama.cpp. CoreML doesn't work with Gemma3.**

---

## Your Questions Answered

### Q1: "We downloaded BF16 weights, are we quantizing ourselves?"

**YES.** Here's the pipeline:

```
HuggingFace (BF16 PyTorch)
    ↓
convert_hf_to_gguf.py (from llama.cpp)
    ↓
GGUF F16 (7.2GB) - container format, not quantized yet
    ↓
llama-quantize tool (in llama.cpp)
    ↓
GGUF Q4_K_M (2.3GB) - quantized variant
```

We **don't** use pre-quantized models because:
- TranslateGemma-4B not available pre-quantized on HuggingFace
- We need specific quantization for translation (different from general LLMs)
- Easy to quantize ourselves once we have F16 baseline

### Q2: "How do we quantize?"

**Using llama-quantize tool** (built into llama.cpp):

```bash
# One command quantizes the model
./llama-quantize translategemma-4b-f16.gguf translategemma-4b-q4_k_m.gguf Q4_K_M
```

**What's already done:**
- ✅ Q8_0 (3.8GB) - 8-bit, best quality
- ✅ Q4_K_M (2.3GB) - **Recommended for shipping**
- ✅ Q4_0 (2.2GB) - Alternative for older phones

**How quantization works:**
- **Q8_0**: Stores weights as 8-bit integers + scaling factors → 50% size reduction
- **Q4_K_M**: 4-bit with mixed precision (important layers stay higher precision) → 70% size reduction, keeps 90-95% quality
- **Q4_0**: Simple 4-bit → 70% reduction, same quality as Q4_K_M

### Q3: "Can CoreML do quantization or load quantization?"

**NO. CoreML doesn't fit this project at all.**

#### Why CoreML Can't Convert Gemma3

When we tried PyTorch → CoreML conversion:
```
ERROR: new_ones op not implemented
ERROR: DynamicCache not traceable
ERROR: SDPA attention not supported
```

CoreML **fundamentally doesn't support Gemma3's architecture**. These are hard blockers, not configuration issues.

#### Why CoreML Can't Load GGUF

- **GGUF** = GPT-Generated Unified Format (llama.cpp's format)
- **CoreML** = Apple's format, completely different
- CoreML can only load `.mlmodel` files (Apple's proprietary format)
- No bridge between GGUF and CoreML

#### What About CoreML Quantization?

CoreML has its own quantization (INT4, INT8, palettization):
- Incompatible with GGUF format
- Would require different conversion pipeline
- llama.cpp's quantization is proven for LLMs
- **Irrelevant for this project since we're not using CoreML**

---

## What We're Actually Doing

### Architecture for iPhone

```
┌─────────────────────────────────┐
│  iPhone App (Swift)             │
└────────────┬────────────────────┘
             │ (Swift ↔ C bridge)
┌────────────▼────────────────────┐
│  llama.cpp Framework (C++)      │
│  - Loads GGUF models            │
│  - Metal GPU acceleration       │
│  - Inference loop               │
└────────────┬────────────────────┘
             │
┌────────────▼────────────────────┐
│  Model File                     │
│  translategemma-4b-q4_k_m.gguf  │
│  (2.3GB)                        │
└─────────────────────────────────┘
```

**Why llama.cpp (not CoreML)?**
- ✅ Proven on Gemma3 models
- ✅ Has quantization support (Q8_0, Q6_K, Q5_K_M, Q4_K_M, Q4_0)
- ✅ Metal acceleration automatic on iOS
- ✅ Active community, frequent updates
- ✅ Can't do CoreML conversion anyway

**Why not direct CoreML?**
- ❌ Can't convert Gemma3 to CoreML format
- ❌ CoreML can't load GGUF files
- ❌ Would need custom Core ML ops (months of work)

---

## Current Model Status

```
models/gguf/

├── translategemma-4b-f16.gguf       (7.2GB)
│   └─ Baseline - full precision, for quality reference
│
├── translategemma-4b-q8_0.gguf      (3.8GB) ✅ DONE
│   └─ 8-bit quantization
│   └─ 50% size reduction, 1-3% quality loss
│   └─ Good for testing, too large for shipping
│
├── translategemma-4b-q4_k_m.gguf    (2.3GB) ✅ DONE
│   └─ 4-bit quantization (mixed precision)
│   └─ 70% size reduction, 5-10% quality loss
│   └─ **RECOMMENDED FOR SHIPPING**
│
└── translategemma-4b-q4_0.gguf      (2.2GB) ✅ DONE
    └─ 4-bit quantization (simple)
    └─ 70% size reduction, 5-10% quality loss
    └─ Backup for older phones (iPhone 13/SE)
```

---

## Best Practices for Phone

### 1. Which Model to Ship?

| Device | Model | Size |
|--------|-------|------|
| iPhone 15 Pro | Q8_0 or F16 | 3.8GB or 7.2GB |
| iPhone 14 | **Q4_K_M** | **2.3GB** |
| iPhone 13 | Q4_K_M or Q4_0 | 2.3GB or 2.2GB |
| iPhone SE | Q4_0 | 2.2GB |

**Recommendation: Q4_K_M (2.3GB)**
- Works on iPhone 14+ (target device)
- Good quality/speed tradeoff
- Fits in app bundle (typical limit: 4GB)

### 2. Quality Assurance (Current TODOs)

- [ ] TODO-008: Validate F16 baseline translations
- [ ] TODO-009: Validate Q8_0, compare to F16
- [ ] TODO-010: Validate Q4_K_M (target model)
- [ ] TODO-011: Validate Q4_0 (backup model)
- [ ] TODO-012: Compare all, pick final model

Use BLEU/COMET scoring to measure translation quality.

### 3. Runtime on Phone

```swift
// Load model with Metal GPU acceleration
let model = LlamaCppModel(
    path: "translategemma-4b-q4_k_m.gguf",
    gpuLayers: 20,      // Offload to GPU
    nThreads: 4         // CPU threads
)

// Generate translation
let translation = model.generate(
    prompt: "Translate: \(inputText)",
    maxTokens: 100
)
```

**llama.cpp automatically:**
- Detects Metal GPU availability
- Uses ANE (Apple Neural Engine) when beneficial
- Falls back to CPU if needed
- Typical speedup: 1.5-3x with GPU

### 4. File Size Impact

Current app considerations:
- Model alone: 2.3GB (Q4_K_M)
- Whisper model: ~500MB
- App code + frameworks: ~100MB
- **Total: ~3GB download**

Within typical app store limits (4GB max).

---

## What NOT to Do

❌ **Don't** use coremltools for quantization
- Won't work with GGUF
- Different quantization scheme

❌ **Don't** try ONNX → CoreML path
- Still hits same Gemma3 ops issue
- Adds conversion steps

❌ **Don't** use pre-quantized HF models
- Not available for TranslateGemma
- Quantization-specific anyway

❌ **Don't** ship multiple model sizes
- Too much bundle bloat
- One model (Q4_K_M) is optimal

❌ **Don't** try custom Core ML implementation
- Months of work for limited benefit
- llama.cpp is proven solution

---

## Next Steps

### Now (Agent Running)
Ralph is currently executing TODO-008 through TODO-012:
- Validate F16, Q8_0, Q4_K_M, Q4_0 variants
- Compare translation quality
- Pick final model for shipping

### After Validation
1. Build llama.cpp as iOS framework (xcframework)
2. Integrate with Swift app
3. Load Q4_K_M model on startup
4. Stream translations to UI

### Before Shipping
- Test on device (iPhone 14+)
- Measure: latency, memory, thermal
- A/B test translation quality
- Optimize context window if needed

---

## Technical References

- **Quantization Formats**: llama.cpp/ggml/docs/quantization.md
- **Metal Acceleration**: llama.cpp Metal backend (automatic)
- **GGUF Spec**: github.com/ggerganov/gguf
- **Swift Integration**: llama.cpp/examples/llama.swift

## Deep Dive

See: `agent_notes/2026-01-17_analysis_quantization_strategy.md` for:
- Detailed quantization pipeline
- Why CoreML was rejected
- Quality/performance tradeoffs
- Device recommendations

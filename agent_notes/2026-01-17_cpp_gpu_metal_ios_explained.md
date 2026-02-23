# C++, GPU Access, and Metal on iOS: Complete Explanation

**Created**: 2026-01-17 03:30:00 UTC
**Type**: technical deep dive + architecture
**Related**: TranslateGemma iOS integration, llama.cpp framework

---

## Common Misconception: "Only CoreML Can Access GPU"

**False.** CoreML is just a wrapper. Here's what's really happening:

### The Truth About iOS GPU Access

**CoreML under the hood:**
```
Your Code (Swift)
    ↓ (calls)
CoreML Framework
    ↓ (calls internally)
Metal API (low-level GPU driver)
    ↓ (calls)
A17/M1/M2 GPU Hardware
```

**llama.cpp approach:**
```
Your Code (Swift)
    ↓ (calls via C bridge)
llama.cpp (C++)
    ↓ (calls directly)
Metal API (low-level GPU driver)
    ↓ (calls)
A17/M1/M2 GPU Hardware
```

**The difference:** CoreML adds an abstraction layer. llama.cpp talks to Metal directly.

**Performance impact:** Essentially the same. Both use Metal, so both get GPU acceleration.

---

## How C/C++ Runs on iOS

### The Bridge Problem

Swift cannot directly call C++. Here's why:
- Swift is high-level, designed for Objective-C interop
- C++ is compiled binary, with name mangling and complex types
- No direct language bridge

### Solution: C Wrapper Layer

**Step 1: Write C++ implementation**
```cpp
// llama.cpp/llama.hpp (C++)
class LlamaContext {
    std::vector<float> weights;
    std::string model_path;

public:
    LlamaContext(const char* path) : model_path(path) { ... }
    std::string generate(const std::string& prompt) { ... }
};
```

**Step 2: Create C wrapper**
```cpp
// llama.cpp/bridging.h (C interface to C++)
extern "C" {
    // Opaque pointer - Swift sees this as UnsafeMutableRawPointer
    typedef void* llama_context_t;

    llama_context_t llama_context_new(const char* model_path);
    const char* llama_generate(llama_context_t ctx, const char* prompt);
    void llama_context_free(llama_context_t ctx);
}
```

**Step 3: Implement C wrapper (C++)**
```cpp
// llama.cpp/bridging.cpp (C implementation calling C++)
extern "C" {
    llama_context_t llama_context_new(const char* model_path) {
        return new LlamaContext(model_path);  // C++ object in disguise
    }

    const char* llama_generate(llama_context_t ctx, const char* prompt) {
        LlamaContext* context = static_cast<LlamaContext*>(ctx);
        static std::string result;  // Static for C string return
        result = context->generate(prompt);
        return result.c_str();
    }

    void llama_context_free(llama_context_t ctx) {
        delete static_cast<LlamaContext*>(ctx);
    }
}
```

**Step 4: Call from Swift**
```swift
// TranslationApp/Core/LlamaContext.swift (Swift)
import Foundation

class LlamaContext {
    private var cContext: UnsafeMutableRawPointer?

    init(modelPath: String) {
        cContext = llama_context_new(modelPath)  // C function (wraps C++)
    }

    func generate(prompt: String) -> String {
        guard let ctx = cContext else { return "" }
        let result = llama_generate(ctx, prompt)
        return String(cString: result!)
    }

    deinit {
        if let ctx = cContext {
            llama_context_free(ctx)
        }
    }
}
```

### Build Process

```bash
# 1. Compile C++ to object files (CPU-independent)
clang++ -c llama.cpp -fPIC -std=c++17 -o llama.o

# 2. Compile C wrapper to object files
clang -c bridging.c -fPIC -o bridging.o

# 3. Link into framework for iOS ARM64
libtool -static llama.o bridging.o -o libllama.a

# 4. Bundle framework
# Create llama.xcframework with ARM64 iOS binary

# 5. Xcode links app with framework
# Swift app calls C functions → calls C++ → uses Metal
```

---

## Metal GPU Access from C++

### llama.cpp Metal Backend

llama.cpp has built-in Metal support:

```cpp
// llama.cpp/metal backend (simplified)
struct ggml_metal_context {
    id<MTLDevice> device;           // Metal device
    id<MTLCommandQueue> queue;      // Command queue
    id<MTLLibrary> library;         // Compiled shaders
};

// When generating tokens:
void llama_decode(llama_context* ctx) {
    // 1. Copy input tensors to GPU memory
    mtl_memcpy_to_gpu(ctx->gpu_memory, tensor_data);

    // 2. Submit Metal compute commands
    for (each layer) {
        mtl_run_matmul_shader(ctx->device, weights, input);  // GPU
    }

    // 3. Copy results back to CPU
    mtl_memcpy_from_gpu(cpu_memory, ctx->gpu_memory);
}
```

### ANE (Apple Neural Engine)

llama.cpp can optionally use ANE for specific operations:

```cpp
// llama.cpp can detect ANE availability
bool has_ane = ggml_metal_supports_ane();

if (has_ane && is_suitable_for_ane(operation)) {
    // Use ANE (10-100x faster for specific ops)
    run_with_ane(operation);
} else {
    // Fall back to Metal GPU
    run_with_metal(operation);
}
```

**ANE is specialized for:**
- Matrix multiplication (what LLMs do all day)
- Convolution (if you had vision models)
- Specific ML ops

**Performance on iPhone 14 with Q4_K_M:**
- CPU only: ~2-3 tokens/sec
- Metal GPU: ~5-8 tokens/sec
- With ANE: ~8-12 tokens/sec

### How Swift Initiates GPU

```swift
// Simple initialization
let context = LlamaContext(modelPath: "translategemma-4b-q4_k_m.gguf")

// Under the hood:
// 1. C function called
// 2. C++ LlamaContext constructor
// 3. llama_init_metal() detects Metal + ANE
// 4. GPU memory allocated (MLCommandBuffer)
// 5. Metal shaders loaded
// 6. Ready for inference
```

---

## Comparison Table: GPU Access Methods

| Method | Language | Control Level | Performance | Flexibility |
|--------|----------|---|---|---|
| **CoreML** | Swift | High-level API | Excellent | Limited to Apple models |
| **Metal Direct** | Swift + Objective-C | Low-level GPU | Excellent | Full control, complex |
| **Metal via C++** (llama.cpp) | Swift + C + C++ | Medium (abstracted) | Excellent | Any model, good abstraction |
| **Accelerate Framework** | Swift/C | Medium | Good | Limited to specific ops |
| **SIMD (Vectorization)** | Swift | High-level | Good | CPU-only, no GPU |

---

## Why llama.cpp Uses Metal (Not CoreML)

### The llama.cpp Design Philosophy

llama.cpp is **inference engine first, Apple-specific second**:

1. **Cross-platform**: Works on Mac, Linux, Windows, iOS, Android
2. **Portable**: Same codebase, different builds
3. **Optimized**: Handwritten kernels for each platform
4. **Flexible**: Supports any model format

### Why CoreML Doesn't Fit

1. **Apple-specific**: Only on macOS/iOS
2. **Model conversion required**: PyTorch → CoreML (fails for Gemma3)
3. **Opaque optimization**: Less control over inference
4. **Gemma3 incompatible**: Can't convert `new_ones`, `DynamicCache`

### Why Metal Is Perfect

1. **Cross-platform**: Metal on iOS, macOS; CUDA on NVIDIA, etc.
2. **Low-level**: llama.cpp implements exactly what it needs
3. **Proven**: llama.cpp has optimized Metal kernels
4. **Flexible**: Works with GGUF models directly

---

## Architecture Diagram

```
┌─────────────────────────────────────────────┐
│ SwiftUI / UIKit (Your App UI)               │
│ TranslationViewController                   │
└──────────────────┬──────────────────────────┘
                   │ (Swift calls C function)
                   ↓
┌──────────────────────────────────────────────────┐
│ Bridging Layer (C Header)                        │
│ - llama_context_new()                            │
│ - llama_generate()                               │
│ - llama_context_free()                           │
└──────────────────┬───────────────────────────────┘
                   │ (calls C++)
                   ↓
┌──────────────────────────────────────────────────┐
│ llama.cpp C++ Implementation                     │
│ - Model loading (GGUF format)                    │
│ - Tokenization                                   │
│ - KV cache management                            │
│ - Inference loop (token generation)              │
└──────────────────┬───────────────────────────────┘
                   │ (calls Metal API)
                   ↓
┌──────────────────────────────────────────────────┐
│ Metal GPU Driver                                 │
│ - Dispatch compute commands                      │
│ - GPU memory management                          │
│ - Shader execution                               │
│ - Optional ANE offload                           │
└──────────────────┬───────────────────────────────┘
                   │
                   ↓
┌──────────────────────────────────────────────────┐
│ Apple Silicon (A17 / M1 / M2 / M3)               │
│ - GPU cores (run Metal shaders)                  │
│ - ANE (Apple Neural Engine)                      │
│ - CPU cores (fallback, other work)               │
└──────────────────────────────────────────────────┘
```

---

## Key Takeaways

1. **C/C++ on iOS**: Possible via compiled frameworks + C bridging layer
2. **GPU Access**: CoreML is wrapper; llama.cpp accesses Metal directly
3. **Performance**: Essentially identical (both use Metal/ANE)
4. **Flexibility**: llama.cpp beats CoreML (supports Gemma3, more control)
5. **Build process**: Compile C/C++ → create xcframework → link with Xcode → Swift calls C functions

---

## References

- llama.cpp Metal backend: https://github.com/ggerganov/llama.cpp/tree/master/ggml/src/ggml-metal
- Metal documentation: https://developer.apple.com/metal/
- ANE (Neural Engine): https://apple.fandom.com/wiki/Apple_Neural_Engine
- Objective-C bridging: https://developer.apple.com/documentation/swift/importing_objective_c_into_swift

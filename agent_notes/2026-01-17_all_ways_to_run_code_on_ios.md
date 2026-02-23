# Complete Guide: All Ways to Run Code on iOS (Not Just Swift/ObjC)

**Created**: 2026-01-17 03:35:00 UTC
**Type**: technical reference
**Related**: iOS app architecture decisions

---

## Overview

You can run way more than just Swift on iOS. Here's the complete spectrum:

| Language/Runtime | Primary Use | Performance | Complexity | iOS Support |
|------------------|-------------|-------------|-----------|---|
| **Swift** | UI + app logic | Excellent | Low | Native ✅ |
| **Objective-C** | Legacy code | Excellent | Medium | Native ✅ |
| **C/C++** | Performance-critical | Excellent | Medium | Via frameworks ✅ |
| **Rust** | Systems code, safety | Excellent | High | Via FFI ✅ |
| **Python** | Data processing | Good | Medium | Limited (PythonKit) ⚠️ |
| **WebAssembly** | Portable code | Good | Medium | Via frameworks ✅ |
| **JavaScript** | Dynamic code | Fair | Low | Limited (JSCore) ⚠️ |
| **Java/Kotlin** | Android code | N/A | N/A | Not supported ❌ |
| **C#/.NET** | Cross-platform | N/A | N/A | Not supported ❌ |

---

## 1. Swift (Native, Recommended for UI)

**What it is:** Apple's modern language, first-class iOS support

```swift
import UIKit

class TranslationViewController: UIViewController {
    @IBOutlet weak var translateButton: UIButton!

    @IBAction func translate(_ sender: UIButton) {
        let result = llama_generate(context, "Translate to Spanish: Hello")
        updateUI(with: result)
    }
}
```

**Pros:**
- ✅ Native, full framework access
- ✅ Safe, modern syntax
- ✅ Excellent performance
- ✅ Easy to learn

**Cons:**
- ❌ Can't do C++ directly (need C bridge)
- ❌ iOS-only

**Best for:** UI, app logic, integration layer

---

## 2. Objective-C (Legacy, Still Supported)

**What it is:** Apple's old language, still fully supported

```objc
// Objective-C
@interface LlamaWrapper : NSObject
- (NSString *)generateWithPrompt:(NSString *)prompt;
@end

@implementation LlamaWrapper
- (NSString *)generateWithPrompt:(NSString *)prompt {
    const char* result = llama_generate(context, [prompt UTF8String]);
    return [NSString stringWithUTF8String:result];
}
@end
```

**Pros:**
- ✅ Can call C functions directly
- ✅ Full framework access
- ✅ Can bridge to C++

**Cons:**
- ❌ Verbose syntax (older style)
- ❌ Most new projects use Swift

**Best for:** Interfacing with C libraries, legacy code

---

## 3. C/C++ (Performance-Critical, What We Use)

**What it is:** Compiled languages for speed and control

**Two approaches:**

### Approach A: Framework (Static Library)
```bash
# Compile C/C++ to static library
clang++ -c llama.cpp -o llama.o
ar rcs libllama.a llama.o

# Create xcframework with bridging header
xcodebuild -create-xcframework \
    -library libllama.a \
    -headers bridging.h \
    -output llama.xcframework

# Link in Xcode
# File → Add Files → llama.xcframework
```

**From Swift:**
```swift
// bridging-header.h (in Xcode project)
#import "bridging.h"

// Swift code
let result = llama_generate(context, "Translate: Hello")
```

### Approach B: System Frameworks (Accelerate)
```swift
import Accelerate

// Use system C-based frameworks
vDSP_mmul(matrixA, 1, matrixB, 1, result, 1, m, n, k)
```

**Pros:**
- ✅ Excellent performance
- ✅ Can use existing C/C++ libraries
- ✅ Full hardware control (Metal, SIMD)

**Cons:**
- ❌ More complex build process
- ❌ Need bridging layer

**Best for:** ML inference (llama.cpp), performance-critical algorithms, existing libraries

**This is what we use for llama.cpp!**

---

## 4. Rust (Safety + Performance)

**What it is:** Modern systems language with memory safety

```rust
// Rust code compiled to iOS
#[no_mangle]
pub extern "C" fn rust_generate(prompt: *const c_char) -> *const c_char {
    let prompt_str = unsafe { CStr::from_ptr(prompt).to_str().unwrap() };
    let result = generate_translation(prompt_str);
    CString::new(result).unwrap().into_raw()
}
```

**Build for iOS:**
```bash
# Add iOS target
rustup target add aarch64-apple-ios

# Build for iOS
cargo build --target aarch64-apple-ios --release

# Create xcframework (similar to C++)
```

**From Swift:**
```swift
// Swift calls Rust via C FFI
let result = rust_generate("Hello")
```

**Pros:**
- ✅ Memory safety (no buffer overflows)
- ✅ Excellent performance
- ✅ Growing iOS support

**Cons:**
- ❌ Steeper learning curve
- ❌ Smaller ecosystem than C++

**Best for:** Secure, memory-critical code (parsing, validation)

---

## 5. Python (Limited, Via PythonKit)

**What it is:** Interpreted language, limited iOS support

**Option A: PythonKit (Experimental)**
```python
# Python code
def translate(text):
    return llama_generate(text, target_lang="es")
```

```swift
// Swift imports and runs Python
import PythonKit

let py = Python.import("translate_module")
let result = py.translate("Hello")
```

**Option B: Execute Python via subprocess**
```bash
# Can't do this on iOS (no subprocess)
```

**Pros:**
- ✅ Easy to write
- ✅ Good for data processing

**Cons:**
- ❌ Slow (interpreted)
- ❌ Large runtime (~100MB)
- ❌ Limited iOS support
- ❌ Not reliable for production

**Best for:** Development/testing, NOT production

---

## 6. WebAssembly (Via Frameworks)

**What it is:** Portable binary format, runs in browsers or standalone

```bash
# Compile C/C++ to WebAssembly
emscripten llama.cpp -o llama.wasm

# Can run in iOS via:
# - WebKit (Safari engine)
# - WASM frameworks (wasmtime, wasmer)
```

**From Swift:**
```swift
import WebKit

// Load WASM in WebView
webView.load(URLRequest(url: URL(string: "app.html")!))

// JavaScript/WASM in WebView
let result = await window.wasm_generate("Hello")
```

**Pros:**
- ✅ Portable code
- ✅ Can run in web too

**Cons:**
- ❌ Performance overhead
- ❌ Complex setup
- ❌ Slower than native C++

**Best for:** Prototyping, web-first projects

---

## 7. JavaScript (Via JavaScriptCore)

**What it is:** Apple's built-in JavaScript engine

```swift
import JavaScriptCore

let context = JSContext()
context.evaluateScript("function generate(text) { return 'translated: ' + text; }")

let generateFunc = context.objectForKeyedSubscript("generate")
let result = generateFunc?.call(withArguments: ["Hello"])
```

**Pros:**
- ✅ Built-in, no runtime needed
- ✅ Good for dynamic code

**Cons:**
- ❌ Limited performance
- ❌ Can't call low-level APIs
- ❌ Mostly for UI logic

**Best for:** Dynamic UI scripting, NOT heavy computation

---

## 8. System Frameworks (C-Based)

iOS has many system frameworks written in C:

```swift
// Vision (image processing)
import Vision
let request = VNDetectFacesRequest()

// Core ML (Apple's ML framework)
import CoreML
let model = try MLModel(contentsOf: modelURL)

// Accelerate (Math/DSP - this is C!)
import Accelerate
vDSP_sve(input, 1, &result, vDSP_Length(input.count))

// Metal (GPU)
import Metal
let device = MTLCreateSystemDefaultDevice()
```

**Pros:**
- ✅ Optimized by Apple
- ✅ Easy integration

**Cons:**
- ❌ Limited to Apple's offerings
- ❌ Can't customize

**Best for:** Standard operations (vision, ML, math)

---

## 9. Java/Kotlin (Cross-Platform, NOT on iOS)

**Can you run Java on iOS?**
- ❌ NO. Apple prohibits JVM on iOS (licensing, security)
- ❌ Some workarounds exist (GraalVM, but unreliable)

**Best for:** Android only

---

## 10. C#/.NET (Cross-Platform, NOT on iOS)

**Can you run C# on iOS?**
- ❌ NOT officially. Xamarin tried, deprecated by Microsoft
- ❌ Could theoretically compile C# to native code, but unsupported

**Best for:** Android, Windows, web

---

## Architecture Decision: Mixed-Language Apps

For TranslateGemma, here's the optimal stack:

```
┌─────────────────────────────┐
│ SwiftUI (UI Layer)          │
│ 100% Swift, easy to write   │
└──────────┬──────────────────┘
           │ (calls C functions)
           ↓
┌─────────────────────────────┐
│ Objective-C Bridging        │
│ Wraps C for Swift           │
└──────────┬──────────────────┘
           │ (calls C++)
           ↓
┌─────────────────────────────┐
│ llama.cpp (C++)             │
│ ML inference, GPU           │
└─────────────────────────────┘
```

**Why this stack?**
1. **Swift UI** - Native, modern, safe
2. **Objective-C bridge** - Easy C/C++ interop
3. **llama.cpp (C++)** - Performance, GPU access, proven

**Why NOT mixed approaches?**
- ❌ Python - too slow for inference
- ❌ JavaScript - no GPU access
- ❌ WebAssembly - performance overhead
- ❌ Rust - overkill for this use case

---

## Comparison: Compiled vs. Interpreted

| Type | Build | Startup | Runtime | Memory | GPU Access |
|------|-------|---------|---------|--------|-----------|
| **Native (Swift)** | Fast | Fast | Direct | Low | ✅ Yes |
| **C/C++ Framework** | Fast | Fast | Direct | Low | ✅ Yes |
| **Python** | Medium | Slow | Interpreted | High | ❌ No (direct) |
| **JavaScript** | Medium | Medium | Interpreted | High | ❌ No |
| **WebAssembly** | Fast | Medium | VM | Medium | ⚠️ Limited |

---

## Summary: Which Language for What?

| Task | Best Language | Why |
|------|---------------|-----|
| **UI / Navigation** | Swift | Native, modern, safe |
| **ML Inference** | C++ (llama.cpp) | Performance, GPU access |
| **Image Processing** | Swift + Vision framework | Built-in, optimized |
| **Audio Processing** | Swift + AVFoundation | Built-in, optimized |
| **Data Parsing** | Swift or Rust | Safe, fast |
| **Prototyping** | Swift + Python | Fast iteration |
| **Encrypted Storage** | Swift + CryptoKit | Built-in security |

---

## Key Insight

**iOS isn't limited to Swift/ObjC - you can use any compiled language via FFI (Foreign Function Interface).**

The pattern:
1. Write performance code in C/C++/Rust
2. Compile to native iOS binary
3. Create C wrapper (Rust/C++ → C)
4. Use Swift to call C functions
5. Integrate with UI

This is what all production iOS apps with ML inference do (including Apple's own apps).

---

## References

- Apple's framework documentation
- llama.cpp iOS examples
- Rust FFI: https://doc.rust-lang.org/nomicon/ffi.html
- Metal documentation

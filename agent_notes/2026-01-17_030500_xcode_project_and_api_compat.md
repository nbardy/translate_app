# Xcode Project Generation and API Compatibility Issues

**Created:** 2026-01-17 03:05:00
**Topic:** implementation | blocker
**Related Task:** TODO-020

## What We Did

1. **Generated Xcode project using XcodeGen**
   - Created `project.yml` configuration
   - Fixed library paths to point to correct xcframework location
   - Successfully generated `TranslationApp.xcodeproj`

2. **Fixed missing header files**
   - `ggml-opt.h` was missing from xcframework
   - Copied from `vendor/llama.cpp/ggml/include/ggml-opt.h`

3. **Attempted simulator build**
   - Bridging header now compiles successfully
   - Swift code fails with API compatibility errors

## What We Found

### Build Issues

The LlamaContext.swift has API mismatches with current llama.cpp version:

1. **Type mismatches:**
   - `contextParams.n_threads` expects `Int32`, code uses `UInt32`
   - `contextParams.n_threads_batch` same issue
   - `sampler` is `UnsafeMutablePointer<llama_sampler>`, not `OpaquePointer`

2. **Missing functions:**
   - `llama_kv_cache_clear` - not in scope
   - `llama_batch_add` - not in C API, should be Swift helper function
   - `llama_batch_clear` - not in C API, should be Swift helper function

3. **Reference code from llama.cpp:**

   The llama.swiftui example shows correct patterns:
   ```swift
   // Sampler type
   private var sampling: UnsafeMutablePointer<llama_sampler>

   // Context params
   ctx_params.n_threads = Int32(n_threads)
   ctx_params.n_threads_batch = Int32(n_threads)

   // Batch helpers are Swift functions, not C API
   func llama_batch_clear(_ batch: inout llama_batch) {
       batch.n_tokens = 0
   }

   func llama_batch_add(_ batch: inout llama_batch, _ id: llama_token, _ pos: llama_pos, _ seq_ids: [llama_seq_id], _ logits: Bool) {
       // Implementation...
   }
   ```

## What Was Hard

- The llama.cpp C API has evolved and our Swift wrapper was written for an older version
- The batch helper functions need to be free functions, not extension methods
- Type inference between Swift and C is fragile

## What We Think

**Next Steps to Fix:**

1. Update `LlamaContext.swift` to use correct types:
   - Change `sampler` from `OpaquePointer?` to `UnsafeMutablePointer<llama_sampler>?`
   - Change `UInt32(numThreads)` to `Int32(numThreads)`

2. Add batch helper functions as free functions:
   ```swift
   func llama_batch_clear(_ batch: inout llama_batch) {
       batch.n_tokens = 0
   }

   func llama_batch_add(_ batch: inout llama_batch, _ id: llama_token, _ pos: llama_pos, _ seq_ids: [llama_seq_id], _ logits: Bool) {
       // ...
   }
   ```

3. Check if `llama_kv_cache_clear` is available or has been renamed

**Estimated effort:** 30-60 minutes to align API

## What We Accomplished This Iteration

- ✅ TODO-014: LocationService.swift verified (already existed)
- ✅ TODO-015: Evaluation harness verified (already existed)
- ✅ Xcode project generated successfully
- ⏳ Build blocked by API compatibility issues

## Files Modified

- `TranslationApp/project.yml` - Updated framework paths
- `TranslationApp/Frameworks/llama.xcframework/ios-arm64/Headers/ggml-opt.h` - Added missing header
- `TranslationApp/TranslationApp.xcodeproj/` - Generated

## References

- llama.cpp Swift example: `vendor/llama.cpp/examples/llama.swiftui/`
- LlamaContext.swift:69-70 (type errors)
- LlamaContext.swift:87,111,116,119 (sampler type errors)
- LlamaContext.swift:196,204,243,244 (missing functions)

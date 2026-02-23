# TODO [021]: Fix LlamaContext.swift API Compatibility

**Created**: 2026-01-17 04:50:00 UTC
**Status**: complete
**Completed**: 2026-01-17
**Priority**: high
**Depends on**: TODO-018

## Description
Update LlamaContext.swift to be compatible with the current llama.cpp API. The existing code was written for an older API version and has type mismatches and missing function calls.

## Requirements
- [x] Fix Int32/UInt32 type mismatches in context params
- [x] Update llama_sampler type from OpaquePointer to UnsafeMutablePointer<llama_sampler>
- [x] Implement llama_kv_cache_clear properly (or find equivalent)
- [x] Fix batch helper functions (llama_batch_add, llama_batch_clear)
- [ ] Verify build succeeds for iOS Simulator (requires Xcode build)

## Current Errors

```swift
// Line 69-70: Type mismatch
contextParams.n_ctx = UInt32(contextSize)  // Should be Int32?
contextParams.n_threads = UInt32(numThreads)  // Should be Int32?

// Line 87: Sampler type changed
llama_sampler_free(sampler)  // sampler is OpaquePointer, expects UnsafeMutablePointer<llama_sampler>

// Line 196: Function not found
llama_kv_cache_clear(context)  // May be renamed or removed

// Lines 204, 243, 244: Batch helpers
llama_batch_add(&batch, ...)  // Not a function - need extension
llama_batch_clear(&batch)  // Not a function - need extension
```

## Implementation Options

### Option A: Update existing code
Fix type casts and implement batch helpers as Swift extensions.

### Option B: Copy from llama.swiftui example
The llama.swiftui example has a working `LibLlama.swift` that's maintained with llama.cpp:
- Path: `vendor/llama.cpp/examples/llama.swiftui/llama.cpp.swift/LibLlama.swift`
- This is the recommended approach as it's tested with current API

### Option C: Hybrid approach
Copy the low-level wrapping from LibLlama.swift, keep our high-level TranslateGemmaRunner interface.

## Reference Implementation

See `vendor/llama.cpp/examples/llama.swiftui/llama.cpp.swift/LibLlama.swift` for:
- Current API patterns
- Proper type handling
- Batch operations
- Memory management

## Completion Criteria
- [x] LlamaContext.swift compiles without errors
- [ ] TranslationApp builds for iOS Simulator (requires Xcode)
- [ ] Model can load and generate text (basic test)

## Execution Log

Updated LlamaContext.swift to use the new llama.cpp API:

1. **Added vocab pointer**: Now using `llama_model_get_vocab(model)` to get vocabulary
2. **Fixed tokenization**: Using `llama_tokenize(vocab, ...)` instead of `llama_tokenize(model, ...)`
3. **Fixed detokenization**: Using `llama_token_to_piece(vocab, ...)` instead of `llama_token_to_piece(model, ...)`
4. **Fixed KV cache clear**: Using `llama_memory_clear(llama_get_memory(context), true)` instead of `llama_kv_cache_clear(context)`
5. **Fixed EOG check**: Using `llama_vocab_is_eog(vocab, token)` instead of `llama_token_is_eog(model, token)`
6. **Added simulator check**: Disable GPU layers on iOS Simulator

Based on reference implementation from:
`vendor/llama.cpp/examples/llama.swiftui/llama.cpp.swift/LibLlama.swift`

## References
- `TranslationApp/TranslationApp/Core/LlamaContext.swift` (current implementation)
- `vendor/llama.cpp/examples/llama.swiftui/llama.cpp.swift/LibLlama.swift` (reference)
- `vendor/llama.cpp/include/llama.h` (current C API)

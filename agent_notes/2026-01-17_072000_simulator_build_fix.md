# Iteration: iOS Simulator Build Fix

**Created:** 2026-01-17 07:20:00
**Topic:** build fix, framework headers, xcframework

## What We Did

Fixed critical build issues preventing the iOS app from building for the simulator.

## Problems Found

### 1. ggml.h Header Collision
- whisper.h includes `ggml.h` (whisper's version)
- whisper.h also includes `ggml-cpu.h` which wasn't in whisper.xcframework headers
- Compiler found llama's `ggml-cpu.h` instead → pulled in llama's `ggml-alloc.h` → llama's `ggml.h`
- Result: Redefinition errors for enums like `GGML_TYPE_Q3_K`, `GGML_TYPE_Q4_K`, etc.

### 2. Architecture Mismatch
- Both xcframeworks only had `ios-arm64` (device) slices
- Simulator builds require `ios-arm64_x86_64-simulator` slices
- Linker error: "building for 'iOS-simulator', but linking in object file built for 'iOS'"

### 3. Missing Libraries
- llama-combined was missing `libggml-blas.a` → undefined `_ggml_backend_blas_reg`
- whisper-combined was missing `libwhisper.coreml.a` → undefined `_whisper_coreml_*` symbols

## Solution Applied

### Header Collision Fix
```bash
# Copy whisper's own ggml headers to its xcframework
cp vendor/whisper.cpp/ggml/include/ggml-cpu.h TranslationApp/Frameworks/whisper.xcframework/ios-arm64/Headers/
cp vendor/whisper.cpp/ggml/include/ggml-alloc.h TranslationApp/Frameworks/whisper.xcframework/ios-arm64/Headers/
```

### Simulator Slices
Created combined static libs for simulator:
```bash
# llama-combined for simulator (with BLAS)
libtool -static -o libllama-combined.a \
    libllama.a libggml.a libggml-base.a libggml-cpu.a \
    libggml-metal.a libggml-blas.a libcommon.a

# whisper-combined for simulator (with CoreML)
libtool -static -o libwhisper_combined.a \
    libwhisper.a libwhisper.coreml.a libggml.a libggml-base.a \
    libggml-cpu.a libggml-metal.a
```

### SDK-Conditional Build Settings
Updated project.yml to use SDK-conditional library search paths:
```yaml
configs:
  Debug:
    "LIBRARY_SEARCH_PATHS[sdk=iphoneos*]":
      - "$(PROJECT_DIR)/Frameworks/llama.xcframework/ios-arm64"
    "LIBRARY_SEARCH_PATHS[sdk=iphonesimulator*]":
      - "$(PROJECT_DIR)/Frameworks/llama.xcframework/ios-arm64_x86_64-simulator"
```

## Files Changed

- `TranslationApp/Frameworks/llama.xcframework/Info.plist` - Added simulator slice
- `TranslationApp/Frameworks/llama.xcframework/ios-arm64_x86_64-simulator/` - New simulator lib
- `TranslationApp/Frameworks/whisper.xcframework/ios-arm64/Headers/ggml-*.h` - Missing headers
- `TranslationApp/Frameworks/whisper.xcframework/ios-arm64_x86_64-simulator/` - New simulator lib
- `TranslationApp/project.yml` - SDK-conditional paths, CoreML framework

## Key Learnings

1. **xcframework with static libs**: When using static libraries in xcframeworks, you must:
   - Include ALL dependent libraries (blas, coreml, etc.)
   - Include ALL headers that transitive includes might need
   - Use SDK-conditional paths in Xcode to select the right slice

2. **ggml header collision**: Both llama.cpp and whisper.cpp include ggml internally.
   When using both, isolate their headers carefully. The WhisperWrapper.m approach
   (compile separately with only whisper headers) works but requires complete headers.

3. **libtool for combining**: Use `libtool -static` to combine multiple static libs.
   Warnings about duplicate symbols are OK as long as they're identical.

## Verification

```bash
xcodebuild -project TranslationApp.xcodeproj -scheme TranslationApp \
    -destination 'platform=iOS Simulator,name=iPhone 16' \
    CODE_SIGNING_ALLOWED=NO build
# BUILD SUCCEEDED
```

## Remaining Work

- TODO-020: Device testing still requires physical iOS device + development team
- The app is now code-complete and builds for both simulator and device

## References

- `TranslationApp/project.yml:52-68` - SDK-conditional library paths
- `TranslationApp/Frameworks/llama.xcframework/Info.plist` - xcframework structure
- `vendor/whisper.cpp/ggml/include/` - Source of missing headers

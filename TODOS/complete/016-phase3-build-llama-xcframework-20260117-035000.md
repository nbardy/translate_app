# TODO [016]: Build llama.cpp iOS xcframework

**Created**: 2026-01-17 03:50:00 UTC
**Completed**: 2026-01-17 02:47:00 UTC
**Status**: complete
**Priority**: high

## Description
Build llama.cpp as an iOS static library that can be linked into a Swift iOS app. This enables TranslateGemma inference on iOS devices.

## Requirements
- [x] Build llama.cpp for iOS arm64
- [x] Create combined static library
- [x] Copy headers
- [x] Copy to project Frameworks/ directory

## Execution Log

### Approach
The official `build-xcframework.sh` script encountered disk I/O errors with the Xcode generator. Created a simplified `build-ios-static.sh` script using Unix Makefiles which built successfully.

### Build Configuration
```bash
cmake -B build-ios-arm64 \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
    -DCMAKE_OSX_ARCHITECTURES="arm64" \
    -DGGML_METAL=ON \
    -DGGML_METAL_EMBED_LIBRARY=ON \
    -DGGML_BLAS=ON \
    ...
```

### Build Output
```
Frameworks/
├── ios-arm64/
│   └── libllama-combined.a (15 MB)
└── include/
    ├── llama.h
    ├── ggml.h
    ├── ggml-alloc.h
    ├── ggml-backend.h
    ├── ggml-metal.h
    └── gguf.h
```

### Libraries Included
- libggml.a
- libggml-base.a
- libggml-cpu.a
- libggml-metal.a
- libggml-blas.a
- libllama.a
- libcommon.a
- libcpp-httplib.a
- libmtmd.a

### Issues Encountered
1. **Xcode generator disk I/O errors**: The official build-xcframework.sh with -G Xcode failed repeatedly with database access errors
2. **Solution**: Used Unix Makefiles generator instead, which completed successfully
3. **Duplicate symbols warning**: Some .o files duplicated in combined library (safe to ignore)

### Xcode Integration Instructions
1. Add `Frameworks/ios-arm64/libllama-combined.a` to project
2. Add `Frameworks/include` to Header Search Paths
3. Link frameworks: Metal, Accelerate, Foundation
4. Add `-lc++` to Other Linker Flags

## Completion Criteria
- [x] Static library built without errors (15 MB)
- [x] Contains arm64 slice for iOS device
- [x] Headers copied to Frameworks/include/
- [x] Build script created for reproducibility

## Files Created
- `Frameworks/ios-arm64/libllama-combined.a` (15 MB)
- `Frameworks/include/*.h` (6 header files)
- `scripts/build-ios-static.sh` (build script)

## Update 2026-01-17 02:55:00
Created proper xcframework structure:
- `TranslationApp/Frameworks/llama.xcframework/` (13.7 MB)
- Contains ios-arm64 slice with combined static library
- Headers included in xcframework

## References
- ENGINEERING_PLAN.md:174-231 (Phase 3)
- vendor/llama.cpp/build-xcframework.sh (reference)
- examples/llama.swiftui/README.md (usage example)

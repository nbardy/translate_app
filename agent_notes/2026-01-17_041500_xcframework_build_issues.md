# xcframework Build Issues

**Created**: 2026-01-17 04:15:00 UTC
**Topic**: blocker
**Related Task**: TODO-016

## What We Tried

Attempted to build llama.cpp iOS xcframework using the official `build-xcframework.sh` script.

### Attempt 1: Build from vendor/llama.cpp
```bash
cd vendor/llama.cpp
./build-xcframework.sh
```

**Result**: Failed with disk I/O errors
```
error: accessing build database ".../build-ios-sim/build/XCBuildData/build.db": disk I/O error
```

### Attempt 2: Retry after cleanup
```bash
rm -rf build-ios-sim build-ios-device ...
./build-xcframework.sh
```

**Result**: Same disk I/O error

### Attempt 3: Build in /tmp directory
```bash
cp -r vendor/llama.cpp /tmp/llama-build
cd /tmp/llama-build
./build-xcframework.sh
```

**Result**: cmake terminated early
```
fatal: not a git repository
Terminated: 15
```

## Error Analysis

### Primary Error: Disk I/O
```
error: unable to rename temporary '...ggml-threading-0deed8b9.o.tmp'
  to output file '...ggml-threading.o': 'No such file or directory'
error: accessing build database "...build.db": disk I/O error
```

### Possible Causes

1. **File system permissions**: Build directory may have permission issues
2. **Concurrent access**: Something may be locking build files (Spotlight, Time Machine)
3. **Xcode caching**: Xcode's derived data may be corrupted
4. **Disk space**: Though 123GB available should be sufficient
5. **Path length**: Long paths in build directory

### Attempted Mitigations
- Clean build directories before retry
- Build in /tmp (shorter path)
- None successful

## Recommended Manual Steps

### Option 1: Clean Xcode Environment
```bash
# Close Xcode
killall Xcode

# Clear Xcode derived data
rm -rf ~/Library/Developer/Xcode/DerivedData/*

# Retry build
cd vendor/llama.cpp
./build-xcframework.sh
```

### Option 2: Use Homebrew llama.cpp
```bash
# Install via Homebrew (may have pre-built frameworks)
brew install llama.cpp
```

### Option 3: Build Manually for iOS Only
```bash
cd vendor/llama.cpp

# iOS device only (skip simulator, visionOS, tvOS)
cmake -B build-ios-device -G Xcode \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_SYSROOT=iphoneos \
    -DCMAKE_OSX_ARCHITECTURES="arm64" \
    -DGGML_METAL=ON \
    -DLLAMA_BUILD_EXAMPLES=OFF \
    -S .

cmake --build build-ios-device --config Release
```

### Option 4: Use Pre-built xcframework
Check llama.cpp releases for pre-built xcframeworks:
https://github.com/ggml-org/llama.cpp/releases

## Impact

- **Blocked**: iOS integration (Phase 3) cannot proceed without xcframework
- **Workaround**: Can continue with macOS testing using existing build

## Files Reference

- `vendor/llama.cpp/build-xcframework.sh` - Official build script
- `.bg_xcframework_build.log` - Build attempt 1 log
- `.bg_xcframework_build2.log` - Build attempt 2 log
- `/tmp/xcframework-build.log` - Build attempt 3 log

## Next Steps

1. **Manual intervention required**: User should try Option 1 (clean Xcode environment)
2. **If successful**: Copy xcframework to `TranslationApp/Frameworks/`
3. **If still failing**: Consider Option 4 (pre-built frameworks)

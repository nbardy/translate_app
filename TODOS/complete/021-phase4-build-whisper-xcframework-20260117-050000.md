# TODO [021]: Build Whisper.cpp xcframework for iOS

**Created**: 2026-01-17 05:00:00 UTC
**Status**: ready
**Priority**: high
**Depends on**: None (can run in parallel with device testing)

## Description
Build whisper.cpp as an xcframework for iOS integration. This enables on-device speech recognition for the translation app.

## Requirements
- [ ] Clone whisper.cpp repository
- [ ] Build for iOS arm64 using cmake
- [ ] Create xcframework with proper headers
- [ ] Test that framework loads in Xcode project
- [ ] Download whisper-small or whisper-base model (ggml format)

## Implementation Notes

**Build whisper.cpp:**
```bash
git clone https://github.com/ggml-org/whisper.cpp vendor/whisper.cpp
cd vendor/whisper.cpp

# Build for iOS
mkdir build-ios && cd build-ios
cmake .. \
    -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
    -DBUILD_SHARED_LIBS=OFF \
    -DWHISPER_METAL=ON

cmake --build . --config Release
```

**Model download:**
```bash
# Small model (~466 MB, good balance)
./models/download-ggml-model.sh small

# Or base model (~148 MB, faster but lower quality)
./models/download-ggml-model.sh base
```

**Model comparison:**
| Model | Size | WER (English) | Speed |
|-------|------|---------------|-------|
| tiny | 77 MB | ~10% | Fastest |
| base | 148 MB | ~6% | Fast |
| small | 466 MB | ~4% | Balanced |
| medium | 1.5 GB | ~3% | Slow |

Recommend **small** for production, **base** for testing.

## Completion Criteria
- whisper.xcframework created in Frameworks/
- Can be linked from Xcode project
- Whisper model file available (ggml format)
- Test transcription works on macOS (validate build)

## References
- https://github.com/ggml-org/whisper.cpp
- ENGINEERING_PLAN.md:237-252 (Phase 4)

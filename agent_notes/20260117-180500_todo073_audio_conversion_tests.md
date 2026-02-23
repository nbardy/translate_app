# TODO-073: Audio Conversion Tests

**Created:** 20260117-180500
**Topic:** testing / implementation
**Related Task:** TODO-073

## What We Did

Completed TODO-073 by creating AudioConversionTests.swift that tests the audio format conversion pipeline used by WhisperRunner.

**Files created:**
- `TranslationApp/TranslationAppTests/AudioConversionTests.swift`

**Tests added:**
1. `testCanLoadTestAudioFixtures` - Verifies test audio files are bundled
2. `testAudioFileCanBeOpened` - Tests AVAudioFile can read the fixtures
3. `testAudioFileDuration` - Validates audio clip length
4. `testConvertAudioTo16kHzMono` - Tests format conversion to whisper.cpp requirements
5. `testConvertedSamplesAreNormalized` - Verifies float32 samples are in [-1, 1]
6. `testAllFixtureFilesConvertSuccessfully` - Tests all fixtures convert without error

## What We Found

### Xcode Project Pitfall

The `xcode_tools add-file` command adds files to the **main app target** by default, not the test target. Test files (with XCTest imports) must be manually moved in the project.pbxproj:

1. Move the build file entry from the app's Sources phase to the test target's Sources phase
2. Move the file reference from root group to TranslationAppTests group
3. Update the file reference path if needed

### Test Scope Realization

Full ASR integration tests (actual whisper.cpp inference) require:
- The whisper model file (`ggml-base.bin`, ~140MB) to be bundled
- Currently no model is bundled with the app
- Model must be downloaded/provided at runtime

What **is** testable without the model:
- Audio file loading via AVAudioFile
- Format conversion (any format → 16kHz mono float32)
- Sample range validation

This is documented in TESTING_PLAN.md as "Audio file -> ASR" being fully automatable, but that requires the model.

## What Was Hard

1. **Xcode project editing** - The xcode_tools CLI adds files to wrong target
2. **Build cache issues** - Had to clean DerivedData to get correct build results
3. **Discovering missing code** - Found WaveformView was referenced but not in project (separate issue)

## What We Think

The audio conversion pipeline is now well-tested. Full ASR integration tests should be a separate TODO that:
1. Bundles a small whisper model (ggml-tiny.bin, ~75MB)
2. Uses fuzzy matching (WER < 0.3) not exact string equality
3. Runs only when model is available (skip otherwise)

## References

- `TranslationApp/TranslationAppTests/AudioConversionTests.swift`
- `TranslationApp/TranslationAppTests/Fixtures/Audio/`
- `TESTING_PLAN.md` - Integration test architecture
- `TranslationApp/TranslationApp/Core/WhisperRunner.swift:396-443` - Audio conversion code

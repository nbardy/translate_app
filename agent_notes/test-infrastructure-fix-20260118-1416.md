# Test Infrastructure Fix - Audio Fixtures

**Created:** 2026-01-18 14:16
**Topic:** testing, infrastructure, xcodegen
**Related Task:** None (maintenance)

## What We Did

Fixed test infrastructure issues that were causing 15-23 test failures due to missing audio fixtures in the test bundle.

## What We Found

### Root Cause
The audio fixture files (`hello_english.wav`, `numbers_english.wav`, `station_english.wav`) existed in the repo at `TranslationAppTests/Fixtures/Audio/` but were not being copied into the test bundle at runtime.

### Issues Fixed

1. **project.yml resource configuration** - Changed from:
   ```yaml
   resources:
     - path: TranslationAppTests/Fixtures
       buildPhase: resources
       createIntermediateGroups: true
   ```
   To:
   ```yaml
   sources:
     - path: TranslationAppTests/Fixtures
       type: folder
       buildPhase: resources
   ```
   The `type: folder` directive ensures the entire Fixtures directory is copied as a folder resource.

2. **Fixture file location** - Moved `.wav` files from `Fixtures/Audio/` to `Fixtures/` root, as the `Bundle.url(forResource:)` API doesn't search subdirectories by default.

3. **Test helper methods** - Added `getAudioFixture(named:)` helper to all test files that need fixtures:
   ```swift
   private func getAudioFixture(named: String) -> URL? {
       let bundle = Bundle(for: Self.self)
       let possiblePaths = [
           bundle.url(forResource: named, withExtension: "wav", subdirectory: "Fixtures"),
           bundle.url(forResource: named, withExtension: "wav"),
       ]
       for path in possiblePaths {
           if let url = path, FileManager.default.fileExists(atPath: url.path) {
               return url
           }
       }
       return nil
   }
   ```

4. **Invalid SF Symbol** - Fixed `globe.badge.wave.2` → `globe` in OnboardingView.swift (symbol doesn't exist in current iOS).

## What Was Hard

- xcodegen's resource copying behavior is subtle. The `resources:` section with `buildPhase: resources` doesn't always work as expected. Using `type: folder` in the `sources:` section was the solution.
- The disk I/O errors from the xcode_tools runner were misleading - the actual issue was fixture paths, not disk problems.

## What We Think

### Test Fixture Best Practices for This Project

1. **Use `type: folder` for test resources** in project.yml
2. **Place fixtures at Fixtures/ root**, not in subdirectories
3. **Use helper methods** that check multiple paths for robustness
4. **Regenerate project** with `xcodegen generate` after changing resources

### Remaining Work

The test infrastructure is now working. All 128 tests pass. The project is blocked only by:
- DEVELOPMENT_TEAM not set (required for device builds and TestFlight)

## References
- TranslationApp/project.yml (lines 116-134)
- TranslationAppTests/Tests/WhisperRunnerTests.swift
- TranslationAppTests/AudioConversionTests.swift
- TranslationAppTests/Tests/TranslationPipelineIntegrationTests.swift

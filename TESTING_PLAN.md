# Testing Plan: iOS Translation App

This document summarizes the testing strategy for the iOS translation app that uses:
- **Whisper** (ASR) via `whisper.cpp` / `whisper.xcframework`
- **TranslateGemma** (translation) via `llama.cpp` / `llama.xcframework` with GGUF models
- **AVSpeechSynthesizer** (TTS) - Apple's built-in

**Note:** This project uses C++ libraries (whisper.cpp, llama.cpp) compiled as xcframeworks, NOT CoreML.

---

## Executive Summary

### What Can Be Fully Automated (Human Out of Loop)

The following tests can run entirely in CI/CD without human intervention:

- **llama.cpp/GGUF Model Inference**: Unit tests with mock and real inputs run in simulator
- **Audio File Processing**: Inject .wav/.m4a files to test the full ASR pipeline
- **Translation Pipeline**: Text-in, text-out - pure functions, fully testable
- **TTS Generation**: Create audio files programmatically, verify output exists
- **Full E2E Pipeline**: audio.wav -> Whisper transcription -> TranslateGemma translation -> TTS output.wav
- **UI Flows**: XCUITest or Maestro on iOS Simulator (headless)
- **Audio Format Conversion**: Test 48kHz->16kHz, stereo->mono conversions
- **Silence Detection & Trimming**: Pure audio processing functions

### What Requires Human/Device Testing

These features cannot be automated and require physical device testing:

- **Real Microphone Capture**: iOS 17 simulator has broken audio input
- **Real-Time Performance**: Neural Engine (ANE) not available in simulator
- **Thermal Throttling Behavior**: Only occurs on physical devices
- **Memory Pressure**: iOS jetsam behavior differs from simulator
- **Background Audio**: Some modes require device testing

### Overall Confidence Level

| Test Category | Automation Coverage | Confidence |
|--------------|---------------------|------------|
| Model Loading & Inference | 95% | High |
| Audio File -> ASR | 100% | High |
| Translation Quality | 85% | Medium-High (ML variability) |
| TTS Output | 90% | High |
| UI Flows | 95% | High |
| Real-Time Audio | 0% (device only) | Requires Manual QA |
| Performance/Battery | 10% | Requires Device Testing |

---

## Testing Architecture

For detailed documentation on each testing area, see:

- `/agent_notes/ios-simulator-testing-capabilities-20260117.md` - What works in simulator vs device
- `/agent_notes/ios-test-automation-tooling-20260117.md` - CLI tools, XCUITest, Maestro, fastlane
- `/agent_notes/ml-audio-testing-strategies-20260117.md` - Dependency injection, mocking, golden files

### Key Architectural Principle: Dependency Injection

All ML and audio services are abstracted behind protocols:

```swift
protocol ASRServiceProtocol { ... }
protocol TranslationServiceProtocol { ... }
protocol TTSServiceProtocol { ... }
protocol AudioRecorderProtocol { ... }
```

This allows swapping real implementations for mocks in tests.

### Separation of Concerns

- **Audio Capture Layer**: Hardware-dependent, thin, minimal testing
- **Audio Processing Layer**: Pure functions, fully unit testable
- **ML Inference Layer**: Testable with file inputs and mock data

---

## Automated Test Matrix

| Test Type | Automation Level | How | Notes |
|-----------|------------------|-----|-------|
| llama.cpp/GGUF inference | Full | Unit tests with mock input | Works in simulator on CPU/GPU |
| Audio file -> ASR | Full | Inject .wav files via `WhisperRunner.transcribe(audioURL:)` | No real mic needed |
| Translation pipeline | Full | Text in -> text out | Pure function, deterministic with temp=0 |
| TTS output | Full | Generate audio files, verify programmatically | AVSpeechSynthesizer works in sim |
| Full E2E pipeline | Full | audio.wav -> transcription -> translation -> output.wav | All mockable |
| UI flows | Full | XCUITest or Maestro | Runs headlessly in simulator |
| Audio format conversion | Full | Unit tests with mock buffers | Pure computation |
| Silence detection | Full | Unit tests with synthetic audio | Pure computation |
| Model loading/unloading | Full | Unit tests | Memory usage verifiable |
| Real mic capture | Device only | Requires physical device | iOS 17 simulator broken |
| Camera | Device only | No simulator support | Hardware required |
| Neural Engine perf | Device only | ANE not in simulator | Profile on device |

---

## Recommended Test Suites

### 1. Unit Tests (xcodebuild test)

**What to test:**
- Audio processing functions (format conversion, RMS calculation, silence detection)
- Model output parsing (removing verbose prefixes, cleaning translations)
- Protocol conformance of mock implementations
- Error handling paths

**How to run:**
```bash
xcodebuild test \
    -scheme TranslationApp \
    -sdk iphonesimulator \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -only-testing:TranslationAppTests
```

**CI integration:**
```yaml
# GitHub Actions
- name: Run Unit Tests
  run: |
    xcodebuild test \
      -scheme TranslationApp \
      -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
      -resultBundlePath TestResults.xcresult \
      -enableCodeCoverage YES
```

### 2. Integration Tests (Audio File Injection)

**Test fixtures needed:**
```
TestResources/
  audio/
    hello-english.wav          # Known phrase "Hello" in English
    hola-spanish.wav           # Known phrase "Hola" in Spanish
    greeting-french.wav        # French greeting
    noisy-speech-en.wav        # Speech with background noise
    silence.wav                # Pure silence for edge cases
  fixtures/
    asr-test-fixtures.json     # Maps audio files to expected transcriptions
    translation-golden.json    # Golden file mappings for translations
```

**Expected outputs (golden files):**
```
GoldenFiles/
  hello-en-to-es.golden        # Expected Spanish translation of "Hello"
  thank-you-en-to-fr.golden    # Expected French translation
  ...
```

**How to run:**
```bash
# Custom integration test script
./scripts/run_integration_tests.sh
```

**Integration test script (`scripts/run_integration_tests.sh`):**
```bash
#!/bin/bash
set -e

SCHEME="TranslationApp"
DESTINATION="platform=iOS Simulator,name=iPhone 15 Pro"
RESULTS_DIR="./test-results"

mkdir -p "$RESULTS_DIR"

# Boot simulator
xcrun simctl boot "iPhone 15 Pro" 2>/dev/null || true

# Grant permissions
xcrun simctl privacy booted grant all com.example.translationapp

# Run integration tests
xcodebuild test \
    -scheme "$SCHEME" \
    -destination "$DESTINATION" \
    -only-testing:TranslationAppIntegrationTests \
    -resultBundlePath "$RESULTS_DIR/IntegrationTests.xcresult"

# Generate report
xcrun xccov view --report "$RESULTS_DIR/IntegrationTests.xcresult"
```

### 3. UI Tests (Maestro or XCUITest)

**Key flows to test:**

1. **Recording Flow**: Tap record -> wait -> tap stop -> see transcription
2. **Translation Flow**: Enter text -> select languages -> tap translate -> see result
3. **TTS Playback**: Tap speak button -> verify audio plays (check UI state)
4. **Language Selection**: Open picker -> select language -> verify selection persists
5. **Error Handling**: Network off -> attempt translation -> see error message

**Maestro flow example (`flows/translation_flow.yaml`):**
```yaml
appId: com.example.translationapp
---
- launchApp:
    clearState: true
- tapOn: "Source Language"
- tapOn: "English"
- tapOn: "Target Language"
- tapOn: "Spanish"
- tapOn:
    id: "inputTextField"
- inputText: "Hello, how are you?"
- tapOn:
    id: "translateButton"
- assertVisible:
    text: "Hola"
    timeout: 10000
- takeScreenshot: "translation_result"
```

**How to run headlessly:**
```bash
# Install Maestro
curl -Ls "https://get.maestro.mobile.dev" | bash

# Build and install app
xcodebuild build \
    -scheme TranslationApp \
    -sdk iphonesimulator \
    -derivedDataPath ./DerivedData

xcrun simctl install booted ./DerivedData/Build/Products/Debug-iphonesimulator/TranslationApp.app

# Run Maestro flows
maestro test flows/
```

**XCUITest alternative:**
```bash
xcodebuild test \
    -scheme TranslationAppUITests \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
    -resultBundlePath UITestResults.xcresult
```

### 4. Device-Only Tests (Manual Checklist)

These tests must be performed on a physical device by a human tester.

**Pre-Release Device Testing Checklist:**

- [ ] **Real Microphone Recording**
  - [ ] Record speech in quiet environment
  - [ ] Record speech with background noise
  - [ ] Verify transcription accuracy

- [ ] **Performance Under Load**
  - [ ] Run 10 consecutive translations
  - [ ] Monitor thermal state (no excessive heat)
  - [ ] Check battery drain over 30 min session

- [ ] **Memory Behavior**
  - [ ] Use app for 15+ minutes
  - [ ] Switch between apps multiple times
  - [ ] Verify no crashes from memory pressure

- [ ] **Neural Engine Utilization**
  - [ ] Profile with Instruments -> Core ML
  - [ ] Verify ANE is being used (not just CPU)
  - [ ] Check inference latency matches expectations

- [ ] **Background Audio**
  - [ ] Start TTS playback
  - [ ] Lock phone, verify audio continues
  - [ ] Answer call, verify audio resumes after

---

## CI/CD Pipeline

A complete workflow the autonomous agent can run:

```bash
#!/bin/bash
# ci_pipeline.sh - Full CI pipeline for translation app
set -e

echo "=== Translation App CI Pipeline ==="

# Configuration
SCHEME="TranslationApp"
WORKSPACE="TranslationApp.xcworkspace"
DEVICE="iPhone 15 Pro"
RESULTS_DIR="./ci-results"

rm -rf "$RESULTS_DIR"
mkdir -p "$RESULTS_DIR"

# Step 1: Build
echo ""
echo "=== Building ==="
xcodebuild build-for-testing \
    -workspace "$WORKSPACE" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath ./DerivedData \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO

# Step 2: Unit Tests
echo ""
echo "=== Running Unit Tests ==="
xcodebuild test-without-building \
    -workspace "$WORKSPACE" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath ./DerivedData \
    -resultBundlePath "$RESULTS_DIR/UnitTests.xcresult" \
    -only-testing:TranslationAppTests \
    -enableCodeCoverage YES

# Step 3: Integration Tests
echo ""
echo "=== Running Integration Tests ==="
xcodebuild test-without-building \
    -workspace "$WORKSPACE" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath ./DerivedData \
    -resultBundlePath "$RESULTS_DIR/IntegrationTests.xcresult" \
    -only-testing:TranslationAppIntegrationTests

# Step 4: UI Tests (Maestro)
echo ""
echo "=== Running UI Tests ==="
xcrun simctl install booted ./DerivedData/Build/Products/Debug-iphonesimulator/TranslationApp.app
maestro test flows/ --output "$RESULTS_DIR/maestro"

# Step 5: Generate Reports
echo ""
echo "=== Generating Reports ==="
xcrun xccov view --report --json "$RESULTS_DIR/UnitTests.xcresult" > "$RESULTS_DIR/coverage.json"

echo ""
echo "=== Pipeline Complete ==="
echo "Results saved to: $RESULTS_DIR"
```

**GitHub Actions workflow (`.github/workflows/test.yml`):**

```yaml
name: iOS Tests

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  test:
    runs-on: macos-14

    steps:
      - uses: actions/checkout@v4

      - name: Select Xcode
        run: sudo xcode-select -s /Applications/Xcode_15.2.app

      - name: Cache DerivedData
        uses: actions/cache@v4
        with:
          path: DerivedData
          key: ${{ runner.os }}-derived-${{ hashFiles('**/*.pbxproj') }}

      - name: Build
        run: |
          xcodebuild build-for-testing \
            -scheme TranslationApp \
            -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
            -derivedDataPath DerivedData \
            CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO

      - name: Unit Tests
        run: |
          xcodebuild test-without-building \
            -scheme TranslationApp \
            -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
            -derivedDataPath DerivedData \
            -resultBundlePath UnitTests.xcresult \
            -only-testing:TranslationAppTests

      - name: Integration Tests
        run: |
          xcodebuild test-without-building \
            -scheme TranslationApp \
            -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
            -derivedDataPath DerivedData \
            -resultBundlePath IntegrationTests.xcresult \
            -only-testing:TranslationAppIntegrationTests

      - name: Install Maestro
        run: curl -Ls "https://get.maestro.mobile.dev" | bash

      - name: UI Tests
        run: |
          xcrun simctl install booted ./DerivedData/Build/Products/Debug-iphonesimulator/TranslationApp.app
          ~/.maestro/bin/maestro test flows/

      - name: Upload Results
        if: always()
        uses: actions/upload-artifact@v4
        with:
          name: test-results
          path: |
            UnitTests.xcresult
            IntegrationTests.xcresult
```

---

## Agentic Testing Notes

### What the Autonomous Agent CAN Run

The agent can execute these tests automatically without human intervention:

| Test Type | Command | Fully Autonomous |
|-----------|---------|------------------|
| Build | `xcodebuild build -scheme TranslationApp -sdk iphonesimulator` | Yes |
| Unit Tests | `xcodebuild test -only-testing:TranslationAppTests ...` | Yes |
| Integration Tests | `xcodebuild test -only-testing:TranslationAppIntegrationTests ...` | Yes |
| UI Tests (Maestro) | `maestro test flows/` | Yes |
| UI Tests (XCUITest) | `xcodebuild test -only-testing:TranslationAppUITests ...` | Yes |
| Coverage Report | `xcrun xccov view --report TestResults.xcresult` | Yes |
| Lint/Format | `swiftlint`, `swift-format` | Yes |

### What Requires Human Intervention

| Test Type | Why | Alternative |
|-----------|-----|-------------|
| Real microphone testing | Hardware required, iOS 17 sim broken | Test with audio files |
| Neural Engine profiling | ANE not in simulator | Accept CPU/GPU perf in CI |
| Thermal testing | No throttling in simulator | Manual device testing pre-release |
| Memory pressure | Jetsam differs from simulator | Monitor in CI, verify on device |
| Real-world audio quality | Acoustic environment varies | Curate diverse test audio files |

### Limitations to Be Honest About

1. **ML Output Variability**: Even with temperature=0, quantized models may produce slightly different outputs. Tests use fuzzy matching (WER < 0.3) rather than exact string equality.

2. **Simulator Performance Not Representative**: Tests passing in simulator does NOT guarantee acceptable performance on device. Always profile on real hardware before release.

3. **Audio Input Broken in iOS 17 Simulator**: Any test requiring real microphone input must be run on device or use file injection.

4. **No Neural Engine Testing**: The simulator runs on Mac GPU, not the iOS Neural Engine. Real ANE behavior must be tested on device.

5. **Golden File Drift**: ML model updates may cause golden files to become stale. Regenerate golden files when models are updated intentionally.

---

## Quick Reference

**Run all automated tests:**
```bash
./scripts/ci_pipeline.sh
```

**Run just unit tests:**
```bash
xcodebuild test -scheme TranslationApp -sdk iphonesimulator \
    -destination 'platform=iOS Simulator,name=iPhone 15' \
    -only-testing:TranslationAppTests
```

**Run just integration tests:**
```bash
xcodebuild test -scheme TranslationApp -sdk iphonesimulator \
    -destination 'platform=iOS Simulator,name=iPhone 15' \
    -only-testing:TranslationAppIntegrationTests
```

**Run Maestro UI tests:**
```bash
maestro test flows/
```

**Generate coverage report:**
```bash
xcrun xccov view --report TestResults.xcresult
```

**Grant permissions before tests:**
```bash
xcrun simctl privacy booted grant all com.example.translationapp
```

---

## References

- [iOS Simulator Capabilities](./agent_notes/ios-simulator-testing-capabilities-20260117.md)
- [Test Automation Tooling](./agent_notes/ios-test-automation-tooling-20260117.md)
- [ML/Audio Testing Strategies](./agent_notes/ml-audio-testing-strategies-20260117.md)
- [Apple XCTest Documentation](https://developer.apple.com/documentation/xctest)
- [Maestro Documentation](https://docs.maestro.dev/)

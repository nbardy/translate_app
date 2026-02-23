# Translation App Unit Tests

## Overview

This directory contains unit tests for the TranslationApp, including mocks for ML pipeline components.

## Directory Structure

```
TranslationAppTests/
├── Mocks/                          # Mock implementations for testing
│   ├── MockTranslateGemmaRunner.swift   # Mock translation service
│   ├── MockWhisperRunner.swift          # Mock ASR service
│   └── MockWarningCheckRunner.swift     # Mock context warning service
├── Tests/                          # Test files
│   ├── WhisperRunnerTests.swift         # ASR tests
│   ├── TranslateGemmaRunnerTests.swift  # Translation tests
│   ├── WarningCheckRunnerTests.swift    # Warning detection tests
│   └── [existing tests]
├── Fixtures/                       # Test data
│   ├── Audio/                      # Test audio files (when added)
│   └── Expected/                   # Golden output files (when added)
└── README.md                       # This file
```

## Using the Mocks

### MockTranslateGemmaRunner

Mock for testing translation functionality:

```swift
import XCTest
@testable import TranslationApp

class TranslationTests: XCTestCase {
    var translator: MockTranslateGemmaRunner!

    override func setUp() {
        super.setUp()
        translator = MockTranslateGemmaRunner()
    }

    func testTranslation() async throws {
        // Configure mock
        translator.setMockTranslation("Hola", for: "Hello")

        // Use mock
        let result = try await translator.translate(
            text: "Hello",
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Verify
        XCTAssertEqual(result, "Hola")
        XCTAssertEqual(translator.translateCallCount, 1)
    }
}
```

### MockWhisperRunner

Mock for testing speech-to-text:

```swift
var whisper = MockWhisperRunner()

// Configure mock response
whisper.setMockTranscription("Hello, world!")
whisper.setMockLanguageCode("en")

// Configure error scenario
whisper.shouldSucceed = false  // Will throw error on next call

// Track calls
let transcription = try await whisper.transcribe(audioURL: testAudioURL)
XCTAssertEqual(whisper.transcribeCallCount, 1)
```

### MockWarningCheckRunner

Mock for testing context warning detection:

```swift
var warningChecker = MockWarningCheckRunner()

// Configure OK response
warningChecker.setMockOK()

// Configure warning with explanation
warningChecker.setMockWarning(explanation: "This is an idiom")

// Configure failed state
warningChecker.setMockFailed()

// Check calls were tracked
XCTAssertEqual(warningChecker.checkCallCount, 1)
XCTAssertEqual(warningChecker.lastSourceLanguage, "en")
```

## Running Tests

### Via Xcode

1. Open `TranslationApp.xcodeproj`
2. Select Product → Test (or ⌘U)
3. Select tests to run from the Test navigator

### Via Command Line

```bash
# Run all tests
xcodebuild test -scheme TranslationApp -sdk iphonesimulator

# Run specific test class
xcodebuild test -scheme TranslationApp -sdk iphonesimulator \
  -only-testing TranslationAppTests/TranslateGemmaRunnerTests

# Run with verbose output
xcodebuild test -scheme TranslationApp -sdk iphonesimulator -verbose
```

## Test Categories

### Existing Tests

- `OutputParsingTests`: Tests for model output parsing
- `LanguageTests`: Tests for language handling
- `MemoryManagerTests`: Tests for memory management
- `TranslationHistoryTests`: Tests for history persistence
- `HapticManagerTests`: Tests for haptic feedback

### New Tests (This Session)

- `WhisperRunnerTests`: Tests for ASR mock with configurable transcriptions
- `TranslateGemmaRunnerTests`: Tests for translation mock with token streaming
- `WarningCheckRunnerTests`: Tests for context warning detection mock

## Adding Test Audio

To add real audio test files:

1. Create `TranslationAppTests/Fixtures/Audio/` if not exists
2. Add `.wav` or `.m4a` files named by test scenario:
   - `hello_en.wav` - English "hello" for testing
   - `spanish_intro.m4a` - Spanish introduction

3. Reference in tests:
   ```swift
   let audioURL = Bundle(for: type(of: self)).url(
       forResource: "hello_en",
       withExtension: "wav"
   )!
   ```

## Mock Capabilities

Each mock includes:

- **Configurable responses**: Set return values for different inputs
- **Call tracking**: Monitor which methods were called and with what parameters
- **Error simulation**: Inject errors to test failure paths
- **State reset**: `reset()` method clears all state between tests
- **Token streaming**: `onToken` callback support for streaming tests

## Best Practices

1. **Reset state**: Always call `reset()` in `tearDown()`
2. **Verify calls**: Use `callCount` and `lastParameter` properties
3. **Test error paths**: Use `shouldSucceed = false` or set `*Error` property
4. **Async/await**: All mock methods support Swift concurrency
5. **Documentation**: Add comments explaining what each test verifies

## Future Enhancements

- [ ] Add real test audio files to Fixtures/Audio/
- [ ] Add golden output files for comparison testing
- [ ] Integration tests combining multiple services
- [ ] Performance benchmarking tests
- [ ] End-to-end translation pipeline tests

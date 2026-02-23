# Testing Strategies for iOS Apps with ML Models and Audio Input

**Created:** 2026-01-17
**Topic:** Testing / Architecture / ML / Audio
**Related Task:** None (Research Document)

---

## Executive Summary

Testing iOS applications that combine machine learning models with audio input presents unique challenges. Unlike traditional software where inputs and outputs are deterministic, ML+audio apps deal with probabilistic outputs, real-time processing, and hardware dependencies that make conventional testing approaches insufficient.

This document provides comprehensive strategies for testing a translation app that uses:
- **Whisper** (speech-to-text / ASR)
- **TranslateGemma** (translation model via llama.cpp/GGUF)
- **Text-to-speech** output (AVSpeechSynthesizer)

The goal is to enable automated testing without human interaction while maintaining high confidence in app quality.

---

## 1. The Testing Challenge

### 1.1 Why ML + Audio Apps Are Hard to Test

Traditional software testing assumes deterministic behavior: given input X, the system always produces output Y. ML+audio applications violate this assumption in multiple ways:

**Non-Determinism in ML Models:**
- Same input can produce slightly different outputs across runs
- Temperature/sampling parameters introduce randomness
- Model quantization affects precision and reproducibility
- GPU vs CPU execution paths may yield different results

**Audio Signal Variability:**
- Microphone hardware differences
- Background noise levels
- Speaker distance and volume
- Acoustic environment (echo, reverb)
- Sample rate and format conversions

**Timing Dependencies:**
- Real-time audio streaming requires precise timing
- Model inference latency varies with device load
- Audio buffer underruns can corrupt data
- Race conditions in audio callback handlers

### 1.2 The "Human in the Loop" Problem

Most audio applications are tested manually:
1. Developer speaks into microphone
2. Visually verifies transcription
3. Checks translation quality subjectively
4. Listens to TTS output

This approach:
- Does not scale to CI/CD pipelines
- Produces inconsistent results (human variation)
- Cannot catch regressions automatically
- Is slow and expensive

**The Solution:** Replace human audio input with programmatic audio injection, and replace human judgment with automated quality metrics.

### 1.3 Determinism Challenges with ML

Even "deterministic" ML inference has challenges:

```swift
// These can all affect output:
// 1. Random seed initialization
// 2. Floating point precision (Float16 vs Float32)
// 3. Parallelism (thread scheduling affects accumulation order)
// 4. Hardware (Metal vs CPU, different GPU architectures)
```

**Strategies for Reproducibility:**
- Set fixed random seeds where possible
- Use temperature=0 for deterministic sampling
- Pin specific model versions and quantization levels
- Accept "close enough" matching rather than exact equality
- Use semantic similarity rather than string equality

### 1.4 Real-Time Audio Processing Complexity

Audio processing involves multiple layers:

```
Hardware Microphone
       |
AVAudioEngine / AVAudioSession
       |
Audio Format Conversion (48kHz -> 16kHz)
       |
Buffer Management (circular buffers, callbacks)
       |
ML Model Input (Float32 arrays)
       |
Inference
       |
Post-processing
```

Each layer can introduce bugs that are hard to reproduce without real audio hardware.

---

## 2. Architecture for Testability

### 2.1 Dependency Injection Patterns

The key to testable ML+audio code is dependency injection. Instead of creating dependencies internally, accept them as parameters:

```swift
// BAD: Hard dependency, untestable
class TranslationViewModel {
    private let whisper = WhisperRunner()  // Created internally
    private let translator = TranslateGemmaRunner()

    func translate(audioURL: URL) async throws -> String {
        let text = try await whisper.transcribe(audioURL: audioURL)
        return try await translator.translate(text: text, ...)
    }
}

// GOOD: Injectable dependencies, testable
class TranslationViewModel {
    private let asrService: ASRServiceProtocol
    private let translationService: TranslationServiceProtocol

    init(
        asrService: ASRServiceProtocol = WhisperRunner(),
        translationService: TranslationServiceProtocol = TranslateGemmaRunner()
    ) {
        self.asrService = asrService
        self.translationService = translationService
    }

    func translate(audioURL: URL) async throws -> String {
        let text = try await asrService.transcribe(audioURL: audioURL)
        return try await translationService.translate(text: text, ...)
    }
}
```

### 2.2 Protocol-Based Abstraction of Audio/ML Services

Define protocols for every external dependency:

```swift
// MARK: - ASR Service Protocol

/// Protocol for speech-to-text services.
/// Allows swapping Whisper for mocks in tests.
protocol ASRServiceProtocol {
    /// Whether the model is loaded and ready
    var isLoaded: Bool { get }

    /// Load the ASR model
    func loadModel() async throws

    /// Transcribe audio from a file URL
    func transcribe(audioURL: URL) async throws -> TranscriptionResult

    /// Transcribe audio from raw samples (16kHz mono Float32)
    func transcribe(samples: [Float]) async throws -> TranscriptionResult

    /// Transcribe audio from a PCM buffer
    func transcribe(buffer: AVAudioPCMBuffer) async throws -> TranscriptionResult

    /// Unload the model and free resources
    func unload()
}

// MARK: - Translation Service Protocol

/// Protocol for translation services.
/// Allows swapping TranslateGemma for mocks in tests.
protocol TranslationServiceProtocol {
    /// Whether the model is loaded
    var isModelLoaded: Bool { get }

    /// Load the translation model
    func loadModel() async throws

    /// Translate text between languages
    func translate(
        text: String,
        sourceLanguage: String,
        targetLanguage: String,
        onToken: ((String) -> Bool)?
    ) async throws -> String

    /// Update location context for culturally-aware translation
    func updateLocation(city: String?, country: String?)

    /// Unload the model
    func unloadModel()
}

// MARK: - TTS Service Protocol

/// Protocol for text-to-speech services.
protocol TTSServiceProtocol {
    /// Speak the given text in the specified language
    func speak(text: String, language: String)

    /// Stop any current speech
    func stop()

    /// Whether speech is currently playing
    var isSpeaking: Bool { get }
}

// MARK: - Audio Recorder Protocol

/// Protocol for audio recording.
/// Allows injecting pre-recorded audio in tests.
protocol AudioRecorderProtocol {
    /// Start recording to the specified URL
    func startRecording(to url: URL) throws

    /// Stop recording and return the URL
    func stopRecording() -> URL?

    /// Whether currently recording
    var isRecording: Bool { get }
}
```

### 2.3 Repository Pattern for Model Access

Separate model loading/management from model usage:

```swift
/// Repository for managing ML model files.
/// Handles discovery, loading, and caching of model files.
protocol ModelRepositoryProtocol {
    /// Find the path to a model file
    func findModelPath(named: String) throws -> String

    /// Check if a model is available (downloaded/bundled)
    func isModelAvailable(named: String) -> Bool

    /// Get the URL for a model (may trigger ODR download)
    func getModelURL(named: String) async throws -> URL

    /// Preload a model into memory
    func preloadModel(named: String) async throws

    /// Release a preloaded model
    func releaseModel(named: String)
}

/// Concrete implementation
class ModelRepository: ModelRepositoryProtocol {
    private let fileManager = FileManager.default
    private let bundle: Bundle
    private let documentsDirectory: URL

    init(bundle: Bundle = .main) {
        self.bundle = bundle
        self.documentsDirectory = fileManager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first!
    }

    func findModelPath(named name: String) throws -> String {
        // Check bundle first
        if let path = bundle.path(forResource: name, ofType: nil) {
            return path
        }

        // Check documents directory
        let documentsPath = documentsDirectory
            .appendingPathComponent("Models/\(name)")
            .path

        if fileManager.fileExists(atPath: documentsPath) {
            return documentsPath
        }

        throw ModelError.notFound(name)
    }

    // ... other implementations
}

/// Mock for testing
class MockModelRepository: ModelRepositoryProtocol {
    var mockPaths: [String: String] = [:]
    var availableModels: Set<String> = []

    func findModelPath(named name: String) throws -> String {
        guard let path = mockPaths[name] else {
            throw ModelError.notFound(name)
        }
        return path
    }

    func isModelAvailable(named name: String) -> Bool {
        availableModels.contains(name)
    }

    // ... other mock implementations
}
```

### 2.4 Separating Audio Capture from Audio Processing

The critical architectural insight is to separate:
1. **Audio Capture**: Hardware-dependent, hard to test
2. **Audio Processing**: Pure computation, easy to test

```swift
// MARK: - Audio Capture Layer (Hard to Test)

/// Captures audio from the microphone.
/// This layer is thin and mostly untestable without hardware.
class MicrophoneCapture {
    private let audioEngine = AVAudioEngine()
    private var audioBuffer: AVAudioPCMBuffer?

    func startCapture(onBuffer: @escaping (AVAudioPCMBuffer) -> Void) throws {
        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        inputNode.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, time in
            onBuffer(buffer)
        }

        try audioEngine.start()
    }

    func stopCapture() {
        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()
    }
}

// MARK: - Audio Processing Layer (Easy to Test)

/// Processes audio buffers - no hardware dependency.
/// All methods are pure functions that can be unit tested.
class AudioProcessor {

    /// Convert audio buffer to 16kHz mono Float32 samples.
    /// This is a pure function - same input always produces same output.
    func convertTo16kHzMono(_ buffer: AVAudioPCMBuffer) throws -> [Float] {
        let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        )!

        guard let converter = AVAudioConverter(
            from: buffer.format,
            to: targetFormat
        ) else {
            throw AudioError.conversionFailed
        }

        let ratio = 16000.0 / buffer.format.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(buffer.frameLength) * ratio)
        let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: targetFormat,
            frameCapacity: outputFrameCount
        )!

        var error: NSError?
        converter.convert(to: outputBuffer, error: &error) { _, outStatus in
            outStatus.pointee = .haveData
            return buffer
        }

        if let error = error {
            throw error
        }

        guard let floatData = outputBuffer.floatChannelData else {
            throw AudioError.noData
        }

        return Array(UnsafeBufferPointer(
            start: floatData[0],
            count: Int(outputBuffer.frameLength)
        ))
    }

    /// Detect audio level (RMS) from samples.
    func calculateRMS(_ samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        let sumOfSquares = samples.reduce(0) { $0 + $1 * $1 }
        return sqrt(sumOfSquares / Float(samples.count))
    }

    /// Detect silence in audio.
    func isSilence(_ samples: [Float], threshold: Float = 0.01) -> Bool {
        calculateRMS(samples) < threshold
    }

    /// Trim silence from beginning and end of samples.
    func trimSilence(_ samples: [Float], threshold: Float = 0.01) -> [Float] {
        let windowSize = 1600  // 100ms at 16kHz

        // Find start (first non-silent window)
        var startIndex = 0
        for i in stride(from: 0, to: samples.count - windowSize, by: windowSize) {
            let window = Array(samples[i..<(i + windowSize)])
            if !isSilence(window, threshold: threshold) {
                startIndex = max(0, i - windowSize)  // Include a bit before
                break
            }
        }

        // Find end (last non-silent window)
        var endIndex = samples.count
        for i in stride(from: samples.count - windowSize, through: 0, by: -windowSize) {
            let window = Array(samples[i..<min(i + windowSize, samples.count)])
            if !isSilence(window, threshold: threshold) {
                endIndex = min(samples.count, i + 2 * windowSize)  // Include a bit after
                break
            }
        }

        guard startIndex < endIndex else { return [] }
        return Array(samples[startIndex..<endIndex])
    }
}
```

### 2.5 Complete Testable Architecture

Putting it all together:

```swift
/// The main view model with fully injectable dependencies.
@MainActor
class TranslationViewModel: ObservableObject {
    // MARK: - Dependencies (Injectable)

    private let asrService: ASRServiceProtocol
    private let translationService: TranslationServiceProtocol
    private let ttsService: TTSServiceProtocol
    private let audioProcessor: AudioProcessor
    private let modelRepository: ModelRepositoryProtocol

    // MARK: - Published State

    @Published var isRecording = false
    @Published var isTranslating = false
    @Published var inputText = ""
    @Published var translatedText = ""

    // MARK: - Initialization

    init(
        asrService: ASRServiceProtocol? = nil,
        translationService: TranslationServiceProtocol? = nil,
        ttsService: TTSServiceProtocol? = nil,
        audioProcessor: AudioProcessor = AudioProcessor(),
        modelRepository: ModelRepositoryProtocol? = nil
    ) {
        // Use provided dependencies or create defaults
        self.asrService = asrService ?? WhisperRunner()
        self.translationService = translationService ?? TranslateGemmaRunner()
        self.ttsService = ttsService ?? AppleTTSService()
        self.audioProcessor = audioProcessor
        self.modelRepository = modelRepository ?? ModelRepository()
    }

    // MARK: - Actions

    func processAudio(from url: URL) async throws {
        // This method can be fully unit tested with mock services
        let transcription = try await asrService.transcribe(audioURL: url)
        inputText = transcription.text

        translatedText = try await translationService.translate(
            text: transcription.text,
            sourceLanguage: transcription.detectedLanguage,
            targetLanguage: "es",
            onToken: nil
        )
    }
}
```

---

## 3. Testing CoreML Models

### 3.1 Unit Testing Model Inference

While our app uses llama.cpp/GGUF rather than CoreML for translation, the principles apply. Here's how to test model inference:

```swift
import XCTest
@testable import TranslationApp

class ModelInferenceTests: XCTestCase {

    var runner: TranslateGemmaRunner!

    override func setUp() async throws {
        runner = TranslateGemmaRunner()
        // Load model once for all tests (expensive operation)
        try await runner.loadModel()
    }

    override func tearDown() {
        runner.unloadModel()
        runner = nil
    }

    func testBasicTranslation() async throws {
        let result = try await runner.translate(
            text: "Hello",
            sourceLanguage: "en",
            targetLanguage: "es",
            onToken: nil
        )

        // Don't check exact string - model output varies
        // Instead, check semantic properties
        XCTAssertFalse(result.isEmpty, "Translation should not be empty")
        XCTAssertFalse(result.contains("Hello"), "Should be translated, not echoed")

        // Check it contains expected Spanish characters or words
        let spanishIndicators = ["hola", "ola", "saludos"]
        let lowercased = result.lowercased()
        let containsSpanish = spanishIndicators.contains { lowercased.contains($0) }
        XCTAssertTrue(containsSpanish, "Should contain Spanish greeting")
    }

    func testOutputIsNotVerbose() async throws {
        let result = try await runner.translate(
            text: "Thank you",
            sourceLanguage: "en",
            targetLanguage: "fr",
            onToken: nil
        )

        // Verify output parsing removed verbose prefixes
        XCTAssertFalse(result.hasPrefix("Option 1"))
        XCTAssertFalse(result.hasPrefix("Translation:"))
        XCTAssertFalse(result.contains("<end_of_turn>"))
    }

    func testTranslationLength() async throws {
        let input = "How are you doing today?"
        let result = try await runner.translate(
            text: input,
            sourceLanguage: "en",
            targetLanguage: "de",
            onToken: nil
        )

        // Translation should be roughly similar length (within 3x)
        XCTAssertLessThan(result.count, input.count * 3)
        XCTAssertGreaterThan(result.count, input.count / 3)
    }
}
```

### 3.2 Loading Models in Test Bundles

For tests that need real model inference, you need to include models in the test bundle:

```swift
class ModelLoadingTests: XCTestCase {

    func testModelLoadsFromBundle() async throws {
        let runner = TranslateGemmaRunner()

        // Should not throw
        try await runner.loadModel()

        XCTAssertTrue(runner.isModelLoaded)
    }

    func testModelLoadsFromCustomPath() async throws {
        // Get path from test bundle
        let bundle = Bundle(for: type(of: self))
        guard let modelPath = bundle.path(
            forResource: "test-model",
            ofType: "gguf"
        ) else {
            throw XCTSkip("Test model not available in bundle")
        }

        let runner = TranslateGemmaRunner()
        try await runner.loadModel(at: URL(fileURLWithPath: modelPath))

        XCTAssertTrue(runner.isModelLoaded)
    }

    func testModelNotFoundError() async {
        let runner = TranslateGemmaRunner(modelName: "nonexistent-model.gguf")

        do {
            try await runner.loadModel()
            XCTFail("Should have thrown modelNotFound error")
        } catch let error as LlamaError {
            if case .modelNotFound = error {
                // Expected
            } else {
                XCTFail("Wrong error type: \(error)")
            }
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }
}
```

### 3.3 Mock Inputs for ML Models

For llama.cpp models, inputs are tokenized text. For audio models like Whisper, inputs are audio samples:

```swift
/// Factory for creating test audio data.
class TestAudioFactory {

    /// Create silence (all zeros)
    static func silence(durationSeconds: Double, sampleRate: Int = 16000) -> [Float] {
        let sampleCount = Int(durationSeconds * Double(sampleRate))
        return [Float](repeating: 0, count: sampleCount)
    }

    /// Create a sine wave tone
    static func sineWave(
        frequency: Double,
        durationSeconds: Double,
        amplitude: Float = 0.5,
        sampleRate: Int = 16000
    ) -> [Float] {
        let sampleCount = Int(durationSeconds * Double(sampleRate))
        var samples = [Float](repeating: 0, count: sampleCount)

        for i in 0..<sampleCount {
            let t = Double(i) / Double(sampleRate)
            samples[i] = amplitude * Float(sin(2.0 * .pi * frequency * t))
        }

        return samples
    }

    /// Create white noise
    static func whiteNoise(
        durationSeconds: Double,
        amplitude: Float = 0.1,
        sampleRate: Int = 16000
    ) -> [Float] {
        let sampleCount = Int(durationSeconds * Double(sampleRate))
        return (0..<sampleCount).map { _ in
            Float.random(in: -amplitude...amplitude)
        }
    }

    /// Create an AVAudioPCMBuffer from samples
    static func createBuffer(
        from samples: [Float],
        sampleRate: Double = 16000
    ) -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 1,
            interleaved: false
        )!

        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: AVAudioFrameCount(samples.count)
        ) else {
            return nil
        }

        buffer.frameLength = AVAudioFrameCount(samples.count)

        if let channelData = buffer.floatChannelData {
            for (index, sample) in samples.enumerated() {
                channelData[0][index] = sample
            }
        }

        return buffer
    }
}
```

### 3.4 Verifying Output Shapes and Ranges

For model outputs, verify structural properties:

```swift
class OutputValidationTests: XCTestCase {

    func testTranscriptionResultStructure() async throws {
        let whisper = WhisperRunner()
        try await whisper.loadModel()

        // Load test audio file
        let bundle = Bundle(for: type(of: self))
        let audioURL = bundle.url(forResource: "test-hello", withExtension: "wav")!

        let result = try await whisper.transcribe(audioURL: audioURL)

        // Verify result structure
        XCTAssertFalse(result.text.isEmpty)
        XCTAssertFalse(result.detectedLanguage.isEmpty)
        XCTAssertEqual(result.detectedLanguage.count, 2, "Should be ISO 639-1 code")
        XCTAssertGreaterThan(result.durationSeconds, 0)
        XCTAssertLessThanOrEqual(result.confidence, 1.0)
        XCTAssertGreaterThanOrEqual(result.confidence, 0.0)
    }

    func testTranslationOutputCleanliness() async throws {
        // Test the output parsing logic directly
        let testCases: [(input: String, shouldNotContain: [String])] = [
            ("Option 1: Hola", ["Option"]),
            ("Translation: Bonjour", ["Translation:"]),
            ("Hello<end_of_turn>", ["<end_of_turn>"]),
            ("\"Quoted text\"", []),  // Quotes should be removed
        ]

        for testCase in testCases {
            let parsed = TranslateGemmaRunner.parseOutputForTesting(testCase.input)

            for forbidden in testCase.shouldNotContain {
                XCTAssertFalse(
                    parsed.contains(forbidden),
                    "Parsed '\(parsed)' should not contain '\(forbidden)'"
                )
            }
        }
    }
}
```

### 3.5 Performance Benchmarking Models

Use XCTest's performance testing:

```swift
class ModelPerformanceTests: XCTestCase {

    var runner: TranslateGemmaRunner!

    override func setUp() async throws {
        runner = TranslateGemmaRunner()
        try await runner.loadModel()
    }

    func testTranslationPerformance() {
        let input = "Hello, how are you today?"

        measure {
            let expectation = self.expectation(description: "Translation")

            Task {
                _ = try? await runner.translate(
                    text: input,
                    sourceLanguage: "en",
                    targetLanguage: "es",
                    onToken: nil
                )
                expectation.fulfill()
            }

            wait(for: [expectation], timeout: 10.0)
        }
    }

    func testModelLoadingPerformance() {
        measure {
            let expectation = self.expectation(description: "Model Load")
            let newRunner = TranslateGemmaRunner()

            Task {
                try? await newRunner.loadModel()
                newRunner.unloadModel()
                expectation.fulfill()
            }

            wait(for: [expectation], timeout: 30.0)
        }
    }
}
```

### 3.6 Memory Testing

Models are large - test memory behavior:

```swift
class ModelMemoryTests: XCTestCase {

    func testModelMemoryUsage() async throws {
        let initialMemory = getAppMemoryUsageMB()

        let runner = TranslateGemmaRunner()
        try await runner.loadModel()

        let loadedMemory = getAppMemoryUsageMB()
        let modelMemoryUsage = loadedMemory - initialMemory

        // TranslateGemma Q4_K_M should be ~2.5GB
        XCTAssertGreaterThan(modelMemoryUsage, 2000, "Model should use ~2GB+")
        XCTAssertLessThan(modelMemoryUsage, 4000, "Model should not exceed 4GB")

        runner.unloadModel()

        // Allow time for memory to be freed
        try await Task.sleep(nanoseconds: 500_000_000)

        let freedMemory = getAppMemoryUsageMB()
        let memoryReclaimed = loadedMemory - freedMemory

        // Should reclaim most memory
        XCTAssertGreaterThan(memoryReclaimed, modelMemoryUsage * 0.8)
    }

    func testMultipleLoadUnloadCycles() async throws {
        let runner = TranslateGemmaRunner()

        for cycle in 1...3 {
            let beforeLoad = getAppMemoryUsageMB()

            try await runner.loadModel()
            runner.unloadModel()

            try await Task.sleep(nanoseconds: 500_000_000)

            let afterUnload = getAppMemoryUsageMB()

            // Memory should not leak significantly
            let leak = afterUnload - beforeLoad
            XCTAssertLessThan(
                leak, 100,
                "Memory leak detected in cycle \(cycle): \(leak)MB"
            )
        }
    }

    // Helper to get current memory usage
    private func getAppMemoryUsageMB() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<mach_task_basic_info>.size
        ) / 4

        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }

        guard result == KERN_SUCCESS else { return 0 }
        return Double(info.resident_size) / 1_000_000
    }
}
```

---

## 4. Testing Speech-to-Text (ASR)

### 4.1 Using Pre-Recorded Audio Files as Input

The most reliable way to test ASR is with pre-recorded audio files:

```swift
class ASRFileInputTests: XCTestCase {

    var whisper: WhisperRunner!
    var testBundle: Bundle!

    override func setUp() async throws {
        whisper = WhisperRunner()
        try await whisper.loadModel()
        testBundle = Bundle(for: type(of: self))
    }

    /// Test with a known audio file
    func testTranscribeHelloEnglish() async throws {
        guard let url = testBundle.url(
            forResource: "hello-english",
            withExtension: "wav"
        ) else {
            throw XCTSkip("Test audio file not found")
        }

        let result = try await whisper.transcribe(audioURL: url)

        // Check transcription contains expected content
        let normalized = result.text.lowercased().trimmingCharacters(in: .whitespaces)
        XCTAssertTrue(
            normalized.contains("hello"),
            "Expected 'hello' in transcription: \(result.text)"
        )

        // Check language detection
        XCTAssertEqual(result.detectedLanguage, "en")
    }

    /// Test with Spanish audio
    func testTranscribeSpanish() async throws {
        guard let url = testBundle.url(
            forResource: "hola-spanish",
            withExtension: "wav"
        ) else {
            throw XCTSkip("Test audio file not found")
        }

        let result = try await whisper.transcribe(audioURL: url)

        XCTAssertEqual(result.detectedLanguage, "es")
        XCTAssertTrue(result.text.lowercased().contains("hola"))
    }

    /// Test with different audio formats
    func testDifferentAudioFormats() async throws {
        let formats = ["wav", "m4a", "mp3"]

        for format in formats {
            guard let url = testBundle.url(
                forResource: "test-audio",
                withExtension: format
            ) else {
                continue  // Skip if format not available
            }

            do {
                let result = try await whisper.transcribe(audioURL: url)
                XCTAssertFalse(result.text.isEmpty, "Format \(format) should produce output")
            } catch {
                XCTFail("Format \(format) failed: \(error)")
            }
        }
    }
}
```

### 4.2 Creating Test Fixtures (Known Audio -> Known Text)

Build a test fixture system:

```swift
/// A test fixture pairing audio with expected transcription.
struct ASRTestFixture: Codable {
    let audioFileName: String
    let expectedText: String
    let language: String
    let tolerance: Double  // Acceptable word error rate

    /// Variations that are acceptable (synonyms, minor differences)
    let acceptableVariations: [String]
}

/// Loads test fixtures from JSON
class ASRTestFixtureLoader {

    static func loadFixtures(from bundle: Bundle) -> [ASRTestFixture] {
        guard let url = bundle.url(
            forResource: "asr-test-fixtures",
            withExtension: "json"
        ),
        let data = try? Data(contentsOf: url),
        let fixtures = try? JSONDecoder().decode([ASRTestFixture].self, from: data)
        else {
            return []
        }
        return fixtures
    }
}

// Example fixtures JSON:
/*
[
    {
        "audioFileName": "hello-world-en.wav",
        "expectedText": "Hello world",
        "language": "en",
        "tolerance": 0.1,
        "acceptableVariations": ["Hello, world", "Hello World"]
    },
    {
        "audioFileName": "gracias-es.wav",
        "expectedText": "Gracias",
        "language": "es",
        "tolerance": 0.1,
        "acceptableVariations": ["gracias", "Gracias."]
    }
]
*/

class ASRFixtureTests: XCTestCase {

    var whisper: WhisperRunner!
    var fixtures: [ASRTestFixture]!
    var testBundle: Bundle!

    override func setUp() async throws {
        whisper = WhisperRunner()
        try await whisper.loadModel()
        testBundle = Bundle(for: type(of: self))
        fixtures = ASRTestFixtureLoader.loadFixtures(from: testBundle)
    }

    func testAllFixtures() async throws {
        for fixture in fixtures {
            guard let url = testBundle.url(
                forResource: fixture.audioFileName.replacingOccurrences(of: ".wav", with: ""),
                withExtension: "wav"
            ) else {
                XCTFail("Missing audio file: \(fixture.audioFileName)")
                continue
            }

            let result = try await whisper.transcribe(audioURL: url)

            // Check if matches expected or any variation
            let normalized = result.text.lowercased()
                .trimmingCharacters(in: .punctuationCharacters)
                .trimmingCharacters(in: .whitespaces)

            let expectedNormalized = fixture.expectedText.lowercased()
                .trimmingCharacters(in: .punctuationCharacters)
                .trimmingCharacters(in: .whitespaces)

            let allAcceptable = [fixture.expectedText] + fixture.acceptableVariations
            let isAcceptable = allAcceptable.contains { variation in
                let variationNormalized = variation.lowercased()
                    .trimmingCharacters(in: .punctuationCharacters)
                    .trimmingCharacters(in: .whitespaces)
                return normalized == variationNormalized ||
                       normalized.contains(variationNormalized) ||
                       variationNormalized.contains(normalized)
            }

            XCTAssertTrue(
                isAcceptable,
                "Fixture \(fixture.audioFileName): got '\(result.text)', expected '\(fixture.expectedText)'"
            )

            // Check language
            XCTAssertEqual(
                result.detectedLanguage,
                fixture.language,
                "Fixture \(fixture.audioFileName): wrong language detected"
            )
        }
    }
}
```

### 4.3 Word Error Rate (WER) Measurement

Implement WER for more nuanced accuracy testing:

```swift
/// Calculates Word Error Rate between reference and hypothesis.
struct WERCalculator {

    /// Calculate WER using Levenshtein distance on words.
    /// Returns value between 0 (perfect) and 1+ (more errors than words)
    static func calculate(reference: String, hypothesis: String) -> Double {
        let refWords = tokenize(reference)
        let hypWords = tokenize(hypothesis)

        guard !refWords.isEmpty else {
            return hypWords.isEmpty ? 0 : 1
        }

        let distance = levenshteinDistance(refWords, hypWords)
        return Double(distance) / Double(refWords.count)
    }

    private static func tokenize(_ text: String) -> [String] {
        text.lowercased()
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .map { $0.trimmingCharacters(in: .punctuationCharacters) }
    }

    private static func levenshteinDistance(_ s1: [String], _ s2: [String]) -> Int {
        let m = s1.count
        let n = s2.count

        var matrix = [[Int]](repeating: [Int](repeating: 0, count: n + 1), count: m + 1)

        for i in 0...m { matrix[i][0] = i }
        for j in 0...n { matrix[0][j] = j }

        for i in 1...m {
            for j in 1...n {
                if s1[i-1] == s2[j-1] {
                    matrix[i][j] = matrix[i-1][j-1]
                } else {
                    matrix[i][j] = min(
                        matrix[i-1][j] + 1,      // deletion
                        matrix[i][j-1] + 1,      // insertion
                        matrix[i-1][j-1] + 1     // substitution
                    )
                }
            }
        }

        return matrix[m][n]
    }
}

class WERTests: XCTestCase {

    func testPerfectMatch() {
        let wer = WERCalculator.calculate(
            reference: "hello world",
            hypothesis: "hello world"
        )
        XCTAssertEqual(wer, 0)
    }

    func testSingleSubstitution() {
        let wer = WERCalculator.calculate(
            reference: "hello world",
            hypothesis: "hello earth"
        )
        XCTAssertEqual(wer, 0.5)  // 1 error / 2 words
    }

    func testASRQuality() async throws {
        let whisper = WhisperRunner()
        try await whisper.loadModel()

        // Known test cases with expected transcriptions
        let testCases: [(audio: String, expected: String, maxWER: Double)] = [
            ("clear-speech-en.wav", "The quick brown fox jumps over the lazy dog", 0.1),
            ("noisy-speech-en.wav", "Hello how are you", 0.3),  // Allow more error for noisy
        ]

        let bundle = Bundle(for: type(of: self))

        for testCase in testCases {
            guard let url = bundle.url(
                forResource: testCase.audio.replacingOccurrences(of: ".wav", with: ""),
                withExtension: "wav"
            ) else {
                continue
            }

            let result = try await whisper.transcribe(audioURL: url)
            let wer = WERCalculator.calculate(
                reference: testCase.expected,
                hypothesis: result.text
            )

            XCTAssertLessThanOrEqual(
                wer,
                testCase.maxWER,
                "WER too high for \(testCase.audio): \(wer) > \(testCase.maxWER)"
            )
        }
    }
}
```

### 4.4 Testing Different Languages and Accents

```swift
class MultiLanguageASRTests: XCTestCase {

    var whisper: WhisperRunner!

    override func setUp() async throws {
        whisper = WhisperRunner()
        try await whisper.loadModel()
    }

    func testLanguageDetection() async throws {
        let testCases: [(file: String, expectedLang: String)] = [
            ("english-sample", "en"),
            ("spanish-sample", "es"),
            ("french-sample", "fr"),
            ("german-sample", "de"),
            ("japanese-sample", "ja"),
            ("chinese-sample", "zh"),
        ]

        let bundle = Bundle(for: type(of: self))

        for testCase in testCases {
            guard let url = bundle.url(
                forResource: testCase.file,
                withExtension: "wav"
            ) else {
                print("Skipping \(testCase.file) - not found")
                continue
            }

            let result = try await whisper.transcribe(audioURL: url)
            XCTAssertEqual(
                result.detectedLanguage,
                testCase.expectedLang,
                "Wrong language for \(testCase.file): got \(result.detectedLanguage)"
            )
        }
    }

    func testAccentedEnglish() async throws {
        // Test with various English accents
        let accents = [
            "american-english",
            "british-english",
            "australian-english",
            "indian-english",
        ]

        let bundle = Bundle(for: type(of: self))
        let expectedPhrase = "hello how are you"

        for accent in accents {
            guard let url = bundle.url(
                forResource: accent,
                withExtension: "wav"
            ) else {
                continue
            }

            let result = try await whisper.transcribe(audioURL: url)

            // All should be detected as English
            XCTAssertEqual(result.detectedLanguage, "en")

            // All should produce similar transcription
            let wer = WERCalculator.calculate(
                reference: expectedPhrase,
                hypothesis: result.text
            )
            XCTAssertLessThan(
                wer, 0.5,
                "\(accent) transcription too different: \(result.text)"
            )
        }
    }
}
```

---

## 5. Testing Audio Pipelines

### 5.1 Mock Audio Buffers

Create audio buffers programmatically for testing:

```swift
/// Creates mock AVAudioPCMBuffer for testing.
class MockAudioBufferFactory {

    /// Create a buffer with specific samples
    static func createBuffer(
        samples: [Float],
        sampleRate: Double = 16000,
        channels: AVAudioChannelCount = 1
    ) -> AVAudioPCMBuffer {
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: channels,
            interleaved: false
        )!

        let buffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: AVAudioFrameCount(samples.count)
        )!

        buffer.frameLength = AVAudioFrameCount(samples.count)

        if let channelData = buffer.floatChannelData {
            for channel in 0..<Int(channels) {
                for (index, sample) in samples.enumerated() {
                    channelData[channel][index] = sample
                }
            }
        }

        return buffer
    }

    /// Create a buffer at a different sample rate (for conversion testing)
    static func create48kHzBuffer(durationSeconds: Double) -> AVAudioPCMBuffer {
        let sampleRate: Double = 48000
        let sampleCount = Int(durationSeconds * sampleRate)

        // Create a 440Hz tone
        var samples = [Float](repeating: 0, count: sampleCount)
        for i in 0..<sampleCount {
            let t = Double(i) / sampleRate
            samples[i] = 0.5 * Float(sin(2.0 * .pi * 440.0 * t))
        }

        return createBuffer(samples: samples, sampleRate: sampleRate)
    }

    /// Create stereo buffer
    static func createStereoBuffer(durationSeconds: Double) -> AVAudioPCMBuffer {
        let sampleRate: Double = 44100
        let sampleCount = Int(durationSeconds * sampleRate)

        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 2,
            interleaved: false
        )!

        let buffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: AVAudioFrameCount(sampleCount)
        )!

        buffer.frameLength = AVAudioFrameCount(sampleCount)

        if let channelData = buffer.floatChannelData {
            for i in 0..<sampleCount {
                let t = Double(i) / sampleRate
                // Left channel: 440Hz
                channelData[0][i] = 0.5 * Float(sin(2.0 * .pi * 440.0 * t))
                // Right channel: 880Hz
                channelData[1][i] = 0.5 * Float(sin(2.0 * .pi * 880.0 * t))
            }
        }

        return buffer
    }
}
```

### 5.2 Testing Audio Format Conversion

```swift
class AudioFormatConversionTests: XCTestCase {

    let processor = AudioProcessor()

    func testConvert48kTo16k() throws {
        let input = MockAudioBufferFactory.create48kHzBuffer(durationSeconds: 1.0)

        let output = try processor.convertTo16kHzMono(input)

        // 1 second at 16kHz = 16000 samples
        // Allow some tolerance for resampling
        XCTAssertEqual(output.count, 16000, accuracy: 100)
    }

    func testConvertStereoToMono() throws {
        let stereo = MockAudioBufferFactory.createStereoBuffer(durationSeconds: 0.5)

        let mono = try processor.convertTo16kHzMono(stereo)

        // Should produce mono output
        // 0.5 seconds at 16kHz = 8000 samples
        XCTAssertEqual(mono.count, 8000, accuracy: 100)
    }

    func test16kMonoPassthrough() throws {
        // Already in correct format - should pass through efficiently
        let samples = TestAudioFactory.sineWave(
            frequency: 440,
            durationSeconds: 0.5,
            sampleRate: 16000
        )
        let input = MockAudioBufferFactory.createBuffer(
            samples: samples,
            sampleRate: 16000
        )

        let output = try processor.convertTo16kHzMono(input)

        XCTAssertEqual(output.count, samples.count)

        // Values should be identical (or very close)
        for (i, sample) in output.enumerated() {
            XCTAssertEqual(sample, samples[i], accuracy: 0.0001)
        }
    }

    func testEmptyBufferHandling() throws {
        let emptyBuffer = MockAudioBufferFactory.createBuffer(
            samples: [],
            sampleRate: 16000
        )

        let output = try processor.convertTo16kHzMono(emptyBuffer)
        XCTAssertTrue(output.isEmpty)
    }
}
```

### 5.3 Testing Audio Level Detection

```swift
class AudioLevelTests: XCTestCase {

    let processor = AudioProcessor()

    func testRMSOfSilence() {
        let silence = TestAudioFactory.silence(durationSeconds: 1.0)
        let rms = processor.calculateRMS(silence)
        XCTAssertEqual(rms, 0)
    }

    func testRMSOfTone() {
        // A sine wave with amplitude A has RMS of A/sqrt(2)
        let amplitude: Float = 0.5
        let tone = TestAudioFactory.sineWave(
            frequency: 440,
            durationSeconds: 1.0,
            amplitude: amplitude
        )

        let rms = processor.calculateRMS(tone)
        let expectedRMS = amplitude / sqrt(2)

        XCTAssertEqual(rms, expectedRMS, accuracy: 0.01)
    }

    func testSilenceDetection() {
        let silence = TestAudioFactory.silence(durationSeconds: 1.0)
        XCTAssertTrue(processor.isSilence(silence))

        let quietNoise = TestAudioFactory.whiteNoise(
            durationSeconds: 1.0,
            amplitude: 0.005
        )
        XCTAssertTrue(processor.isSilence(quietNoise, threshold: 0.01))

        let loudNoise = TestAudioFactory.whiteNoise(
            durationSeconds: 1.0,
            amplitude: 0.1
        )
        XCTAssertFalse(processor.isSilence(loudNoise, threshold: 0.01))
    }

    func testSilenceTrimming() {
        // Create audio with silence at start and end
        let silence = TestAudioFactory.silence(durationSeconds: 0.5)
        let speech = TestAudioFactory.sineWave(
            frequency: 440,
            durationSeconds: 1.0,
            amplitude: 0.5
        )

        let combined = silence + speech + silence
        let trimmed = processor.trimSilence(combined)

        // Trimmed should be close to speech length
        XCTAssertLessThan(trimmed.count, combined.count)
        XCTAssertGreaterThan(trimmed.count, speech.count * 80 / 100)  // Allow some padding
    }
}
```

### 5.4 Using Audio Files as Mock Microphone Input

Create an audio file injector for integration tests:

```swift
/// Injects pre-recorded audio into the processing pipeline.
/// Simulates microphone input without requiring hardware.
class AudioFileInjector {

    /// Load audio file and return as samples
    static func loadAudioFile(url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)

        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        )!

        guard let converter = AVAudioConverter(
            from: file.processingFormat,
            to: format
        ) else {
            throw AudioError.conversionFailed
        }

        let frameCount = AVAudioFrameCount(file.length)
        let inputBuffer = AVAudioPCMBuffer(
            pcmFormat: file.processingFormat,
            frameCapacity: frameCount
        )!
        try file.read(into: inputBuffer)

        let ratio = 16000.0 / file.processingFormat.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(frameCount) * ratio)
        let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: outputFrameCount
        )!

        var error: NSError?
        converter.convert(to: outputBuffer, error: &error) { _, outStatus in
            outStatus.pointee = .haveData
            return inputBuffer
        }

        if let error = error { throw error }

        guard let channelData = outputBuffer.floatChannelData else {
            throw AudioError.noData
        }

        return Array(UnsafeBufferPointer(
            start: channelData[0],
            count: Int(outputBuffer.frameLength)
        ))
    }

    /// Simulate real-time streaming by chunking audio
    static func streamAudioFile(
        url: URL,
        chunkDuration: TimeInterval = 0.5,
        onChunk: ([Float]) -> Void
    ) throws {
        let samples = try loadAudioFile(url: url)
        let samplesPerChunk = Int(chunkDuration * 16000)

        var offset = 0
        while offset < samples.count {
            let endIndex = min(offset + samplesPerChunk, samples.count)
            let chunk = Array(samples[offset..<endIndex])
            onChunk(chunk)
            offset = endIndex
        }
    }
}

// Integration test using file injection
class AudioPipelineIntegrationTests: XCTestCase {

    func testFullPipelineWithFileInput() async throws {
        let bundle = Bundle(for: type(of: self))
        guard let audioURL = bundle.url(
            forResource: "test-greeting",
            withExtension: "wav"
        ) else {
            throw XCTSkip("Test audio not available")
        }

        // Load samples from file
        let samples = try AudioFileInjector.loadAudioFile(url: audioURL)

        // Create and configure whisper
        let whisper = WhisperRunner()
        try await whisper.loadModel()

        // Process directly with samples (bypassing microphone)
        let result = try await whisper.transcribe(samples: samples)

        XCTAssertFalse(result.text.isEmpty)
        print("Transcribed: \(result.text)")
    }
}
```

---

## 6. Integration Testing Patterns

### 6.1 End-to-End Pipeline Test

Test the complete flow: audio -> ASR -> translation -> TTS

```swift
class EndToEndPipelineTests: XCTestCase {

    func testCompleteTranslationPipeline() async throws {
        // Setup
        let bundle = Bundle(for: type(of: self))
        guard let audioURL = bundle.url(
            forResource: "hello-how-are-you-en",
            withExtension: "wav"
        ) else {
            throw XCTSkip("Test audio not available")
        }

        // Step 1: ASR (Audio -> Text)
        let whisper = WhisperRunner()
        try await whisper.loadModel()

        let transcription = try await whisper.transcribe(audioURL: audioURL)

        XCTAssertEqual(transcription.detectedLanguage, "en")
        XCTAssertTrue(
            transcription.text.lowercased().contains("hello"),
            "Should transcribe greeting"
        )

        // Step 2: Translation (Text -> Translated Text)
        let translator = TranslateGemmaRunner()
        try await translator.loadModel()

        let translation = try await translator.translate(
            text: transcription.text,
            sourceLanguage: "en",
            targetLanguage: "es",
            onToken: nil
        )

        XCTAssertFalse(translation.isEmpty)
        XCTAssertFalse(translation.lowercased().contains("hello"))  // Should be Spanish

        // Step 3: TTS availability (we can't easily test audio output)
        let voice = AVSpeechSynthesisVoice(language: "es")
        XCTAssertNotNil(voice, "Spanish TTS voice should be available")

        // Full pipeline completed
        print("Pipeline result:")
        print("  Input audio: \(audioURL.lastPathComponent)")
        print("  Transcription: \(transcription.text)")
        print("  Translation: \(translation)")
    }

    func testPipelineWithLocationContext() async throws {
        let translator = TranslateGemmaRunner()
        try await translator.loadModel()

        // Set location context
        translator.updateLocation(city: "Tokyo", country: "Japan")

        let input = "Where is the train station?"
        let translation = try await translator.translate(
            text: input,
            sourceLanguage: "en",
            targetLanguage: "ja",
            onToken: nil
        )

        // Should produce Japanese output
        XCTAssertFalse(translation.isEmpty)

        // Check it contains Japanese characters
        let containsJapanese = translation.unicodeScalars.contains {
            ($0.value >= 0x3040 && $0.value <= 0x309F) ||  // Hiragana
            ($0.value >= 0x30A0 && $0.value <= 0x30FF) ||  // Katakana
            ($0.value >= 0x4E00 && $0.value <= 0x9FAF)     // Kanji
        }
        XCTAssertTrue(containsJapanese, "Translation should be in Japanese")
    }
}
```

### 6.2 Golden File Testing

Compare outputs against known-good reference files:

```swift
/// Manages golden files for regression testing.
class GoldenFileManager {
    let goldenDirectory: URL
    let testBundle: Bundle

    init(testBundle: Bundle = Bundle(for: GoldenFileManager.self)) {
        self.testBundle = testBundle
        self.goldenDirectory = testBundle.bundleURL
            .appendingPathComponent("GoldenFiles")
    }

    /// Load expected output for a test case
    func loadGolden(named name: String) throws -> String {
        let url = goldenDirectory.appendingPathComponent("\(name).golden")
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// Check if output matches golden file (with tolerance)
    func matches(
        output: String,
        goldenName: String,
        tolerance: Double = 0.1
    ) throws -> Bool {
        let golden = try loadGolden(named: goldenName)

        // Normalize both strings
        let normalizedOutput = normalize(output)
        let normalizedGolden = normalize(golden)

        // Calculate similarity
        let wer = WERCalculator.calculate(
            reference: normalizedGolden,
            hypothesis: normalizedOutput
        )

        return wer <= tolerance
    }

    private func normalize(_ text: String) -> String {
        text.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }

    /// Update golden file (for regenerating after intentional changes)
    func updateGolden(named name: String, content: String) throws {
        let url = goldenDirectory.appendingPathComponent("\(name).golden")
        try content.write(to: url, atomically: true, encoding: .utf8)
    }
}

class GoldenFileTests: XCTestCase {

    var goldenManager: GoldenFileManager!
    var translator: TranslateGemmaRunner!

    override func setUp() async throws {
        goldenManager = GoldenFileManager()
        translator = TranslateGemmaRunner()
        try await translator.loadModel()
    }

    func testTranslationMatchesGolden() async throws {
        let testCases = [
            "hello-en-to-es",
            "thank-you-en-to-fr",
            "goodbye-en-to-de",
        ]

        for testCase in testCases {
            // Parse test case name
            let components = testCase.split(separator: "-")
            guard components.count >= 4 else { continue }

            let phrase = String(components[0])
            let sourceLang = String(components[1])
            let targetLang = String(components[3])

            // Get input text (could also be from fixture file)
            let inputMap = ["hello": "Hello", "thank": "Thank you", "goodbye": "Goodbye"]
            guard let input = inputMap[phrase] else { continue }

            // Translate
            let output = try await translator.translate(
                text: input,
                sourceLanguage: sourceLang,
                targetLanguage: targetLang,
                onToken: nil
            )

            // Compare to golden
            do {
                let matches = try goldenManager.matches(
                    output: output,
                    goldenName: testCase,
                    tolerance: 0.3  // ML outputs vary, allow 30% difference
                )
                XCTAssertTrue(matches, "Output doesn't match golden for \(testCase)")
            } catch {
                // Golden file doesn't exist yet - create it
                print("Creating golden file for \(testCase): \(output)")
                // In CI, this would fail; locally, might auto-generate
            }
        }
    }
}
```

### 6.3 Regression Testing Strategy

```swift
/// Tracks test results over time for regression detection.
struct RegressionTestResult: Codable {
    let testName: String
    let timestamp: Date
    let passed: Bool
    let wer: Double?
    let latencyMs: Double?
    let notes: String?
}

class RegressionTracker {
    private let storageURL: URL
    private var results: [RegressionTestResult] = []

    init() {
        let documentsPath = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first!
        storageURL = documentsPath.appendingPathComponent("regression-results.json")
        loadResults()
    }

    func record(_ result: RegressionTestResult) {
        results.append(result)
        saveResults()
    }

    func getHistory(for testName: String, limit: Int = 10) -> [RegressionTestResult] {
        results
            .filter { $0.testName == testName }
            .suffix(limit)
            .reversed()
            .map { $0 }
    }

    func detectRegression(for testName: String, currentWER: Double) -> Bool {
        let history = getHistory(for: testName, limit: 5)
        guard history.count >= 3 else { return false }

        let avgHistoricalWER = history.compactMap { $0.wer }.reduce(0, +) /
            Double(history.compactMap { $0.wer }.count)

        // Regression if current WER is >50% worse than average
        return currentWER > avgHistoricalWER * 1.5
    }

    private func loadResults() {
        guard let data = try? Data(contentsOf: storageURL),
              let loaded = try? JSONDecoder().decode([RegressionTestResult].self, from: data)
        else { return }
        results = loaded
    }

    private func saveResults() {
        guard let data = try? JSONEncoder().encode(results) else { return }
        try? data.write(to: storageURL)
    }
}
```

---

## 7. Mocking and Stubbing Strategies

### 7.1 Complete Protocol Implementations

```swift
// MARK: - Mock ASR Service

/// Mock ASR service for testing without Whisper model.
class MockASRService: ASRServiceProtocol {

    // Configuration
    var mockTranscription = "Hello world"
    var mockLanguage = "en"
    var mockDuration = 2.0
    var shouldFail = false
    var failureError: Error = WhisperError.transcriptionFailed
    var transcribeDelay: TimeInterval = 0

    // State tracking
    private(set) var transcribeCallCount = 0
    private(set) var lastTranscribedURL: URL?
    private(set) var lastTranscribedSamples: [Float]?

    var isLoaded: Bool = true

    func loadModel() async throws {
        // No-op for mock
    }

    func transcribe(audioURL: URL) async throws -> TranscriptionResult {
        transcribeCallCount += 1
        lastTranscribedURL = audioURL

        if transcribeDelay > 0 {
            try await Task.sleep(nanoseconds: UInt64(transcribeDelay * 1_000_000_000))
        }

        if shouldFail {
            throw failureError
        }

        return TranscriptionResult(
            text: mockTranscription,
            detectedLanguage: mockLanguage,
            durationSeconds: mockDuration,
            confidence: 1.0
        )
    }

    func transcribe(samples: [Float]) async throws -> TranscriptionResult {
        transcribeCallCount += 1
        lastTranscribedSamples = samples

        if shouldFail {
            throw failureError
        }

        return TranscriptionResult(
            text: mockTranscription,
            detectedLanguage: mockLanguage,
            durationSeconds: Double(samples.count) / 16000.0,
            confidence: 1.0
        )
    }

    func transcribe(buffer: AVAudioPCMBuffer) async throws -> TranscriptionResult {
        transcribeCallCount += 1

        if shouldFail {
            throw failureError
        }

        return TranscriptionResult(
            text: mockTranscription,
            detectedLanguage: mockLanguage,
            durationSeconds: Double(buffer.frameLength) / buffer.format.sampleRate,
            confidence: 1.0
        )
    }

    func unload() {
        isLoaded = false
    }
}

// MARK: - Mock Translation Service

/// Mock translation service for testing without TranslateGemma model.
class MockTranslationService: TranslationServiceProtocol {

    // Configuration
    var mockTranslations: [String: String] = [:]  // input -> output mapping
    var defaultTranslation = "[TRANSLATED]"
    var shouldFail = false
    var failureError: Error = LlamaError.generationFailed("Mock failure")
    var translateDelay: TimeInterval = 0
    var simulateStreaming = false

    // State tracking
    private(set) var translateCallCount = 0
    private(set) var lastInput: String?
    private(set) var lastSourceLang: String?
    private(set) var lastTargetLang: String?
    private(set) var currentCity: String?
    private(set) var currentCountry: String?

    var isModelLoaded: Bool = true

    func loadModel() async throws {
        // No-op for mock
    }

    func translate(
        text: String,
        sourceLanguage: String,
        targetLanguage: String,
        onToken: ((String) -> Bool)?
    ) async throws -> String {
        translateCallCount += 1
        lastInput = text
        lastSourceLang = sourceLanguage
        lastTargetLang = targetLanguage

        if translateDelay > 0 {
            try await Task.sleep(nanoseconds: UInt64(translateDelay * 1_000_000_000))
        }

        if shouldFail {
            throw failureError
        }

        let result = mockTranslations[text] ?? defaultTranslation

        // Simulate streaming if requested
        if simulateStreaming, let onToken = onToken {
            for word in result.split(separator: " ") {
                let shouldContinue = onToken(String(word) + " ")
                if !shouldContinue { break }
                try await Task.sleep(nanoseconds: 50_000_000)  // 50ms per token
            }
        }

        return result
    }

    func updateLocation(city: String?, country: String?) {
        currentCity = city
        currentCountry = country
    }

    func unloadModel() {
        isModelLoaded = false
    }
}

// MARK: - Mock TTS Service

/// Mock TTS service for testing without audio output.
class MockTTSService: TTSServiceProtocol {

    private(set) var speakCallCount = 0
    private(set) var lastSpokenText: String?
    private(set) var lastSpokenLanguage: String?
    private(set) var stopCallCount = 0

    var isSpeaking: Bool = false
    var speakDuration: TimeInterval = 1.0

    func speak(text: String, language: String) {
        speakCallCount += 1
        lastSpokenText = text
        lastSpokenLanguage = language
        isSpeaking = true

        // Simulate speech duration
        DispatchQueue.main.asyncAfter(deadline: .now() + speakDuration) {
            self.isSpeaking = false
        }
    }

    func stop() {
        stopCallCount += 1
        isSpeaking = false
    }
}
```

### 7.2 Recording Mode for Capturing Real Outputs

```swift
/// Records real service outputs for later replay in tests.
class RecordingASRService: ASRServiceProtocol {

    private let realService: ASRServiceProtocol
    private var recordings: [String: TranscriptionResult] = [:]
    private let recordingsURL: URL

    var isLoaded: Bool { realService.isLoaded }

    init(realService: ASRServiceProtocol) {
        self.realService = realService

        let documentsPath = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first!
        recordingsURL = documentsPath.appendingPathComponent("asr-recordings.json")
        loadRecordings()
    }

    func loadModel() async throws {
        try await realService.loadModel()
    }

    func transcribe(audioURL: URL) async throws -> TranscriptionResult {
        let key = audioURL.lastPathComponent

        // Check if we have a recording
        if let recorded = recordings[key] {
            print("Using recorded transcription for: \(key)")
            return recorded
        }

        // Call real service and record result
        let result = try await realService.transcribe(audioURL: audioURL)
        recordings[key] = result
        saveRecordings()
        print("Recorded transcription for: \(key)")

        return result
    }

    func transcribe(samples: [Float]) async throws -> TranscriptionResult {
        try await realService.transcribe(samples: samples)
    }

    func transcribe(buffer: AVAudioPCMBuffer) async throws -> TranscriptionResult {
        try await realService.transcribe(buffer: buffer)
    }

    func unload() {
        realService.unload()
    }

    private func loadRecordings() {
        // Load from JSON...
    }

    private func saveRecordings() {
        // Save to JSON...
    }
}
```

### 7.3 Fake Implementations with Realistic Behavior

```swift
/// Fake ASR that produces realistic-looking transcriptions based on audio properties.
class FakeASRService: ASRServiceProtocol {

    var isLoaded: Bool = true

    // Vocabulary for generating fake transcriptions
    private let englishPhrases = [
        "Hello how are you",
        "Thank you very much",
        "Where is the train station",
        "I would like to order food",
        "Can you help me please",
    ]

    func loadModel() async throws {
        // Simulate load time
        try await Task.sleep(nanoseconds: 500_000_000)
        isLoaded = true
    }

    func transcribe(audioURL: URL) async throws -> TranscriptionResult {
        // Analyze audio file to determine fake output
        let samples = try AudioFileInjector.loadAudioFile(url: audioURL)
        return generateFakeResult(from: samples)
    }

    func transcribe(samples: [Float]) async throws -> TranscriptionResult {
        return generateFakeResult(from: samples)
    }

    func transcribe(buffer: AVAudioPCMBuffer) async throws -> TranscriptionResult {
        guard let channelData = buffer.floatChannelData else {
            throw WhisperError.audioFormatError
        }
        let samples = Array(UnsafeBufferPointer(
            start: channelData[0],
            count: Int(buffer.frameLength)
        ))
        return generateFakeResult(from: samples)
    }

    func unload() {
        isLoaded = false
    }

    private func generateFakeResult(from samples: [Float]) -> TranscriptionResult {
        let processor = AudioProcessor()

        // If mostly silence, return empty
        if processor.isSilence(samples) {
            return TranscriptionResult(
                text: "",
                detectedLanguage: "en",
                durationSeconds: Double(samples.count) / 16000.0,
                confidence: 0.1
            )
        }

        // Use audio duration to pick phrase length
        let duration = Double(samples.count) / 16000.0
        let phraseIndex = min(Int(duration), englishPhrases.count - 1)

        return TranscriptionResult(
            text: englishPhrases[phraseIndex],
            detectedLanguage: "en",
            durationSeconds: duration,
            confidence: 0.9
        )
    }
}
```

---

## 8. Test Data Management

### 8.1 Creating Audio Test Fixtures

Use command-line tools to create test audio:

```bash
# Generate speech audio using macOS say command
say -o hello-en.aiff "Hello, how are you?"
afconvert -f WAVE -d LEI16@16000 hello-en.aiff hello-en.wav

# Generate Spanish audio
say -v Monica -o hola-es.aiff "Hola, como estas?"
afconvert -f WAVE -d LEI16@16000 hola-es.aiff hola-es.wav

# Generate silence
sox -n -r 16000 -c 1 silence-1s.wav trim 0.0 1.0

# Generate tone
sox -n -r 16000 -c 1 tone-440hz.wav synth 1.0 sine 440

# Add noise to existing audio
sox clean-audio.wav noisy-audio.wav synth whitenoise vol 0.1 &&
sox -m clean-audio.wav noisy-audio.wav combined.wav
```

### 8.2 Organizing Test Assets

Recommended directory structure:

```
TranslationAppTests/
├── Resources/
│   ├── Audio/
│   │   ├── English/
│   │   │   ├── hello-clear.wav
│   │   │   ├── hello-noisy.wav
│   │   │   └── hello-accented.wav
│   │   ├── Spanish/
│   │   │   ├── hola-clear.wav
│   │   │   └── gracias.wav
│   │   └── Synthetic/
│   │       ├── silence-1s.wav
│   │       ├── tone-440hz.wav
│   │       └── white-noise.wav
│   ├── Fixtures/
│   │   ├── asr-test-fixtures.json
│   │   └── translation-test-fixtures.json
│   ├── GoldenFiles/
│   │   ├── hello-en-to-es.golden
│   │   └── thank-you-en-to-fr.golden
│   └── Models/
│       └── test-model-tiny.gguf  (small model for tests)
```

### 8.3 Audio File Format Considerations

| Format | Pros | Cons | Use Case |
|--------|------|------|----------|
| WAV | Uncompressed, fast to load | Large files | Primary test format |
| M4A | Small files, good quality | Requires decoding | Storage efficiency |
| MP3 | Very small, universal | Lossy compression | Real-world format testing |

**Recommendation:** Use WAV at 16kHz mono for all test fixtures. This matches Whisper's expected input format and avoids conversion overhead in tests.

```swift
/// Validates audio file format for testing.
class AudioFileValidator {

    static func validate(url: URL) throws -> AudioFileInfo {
        let file = try AVAudioFile(forReading: url)

        return AudioFileInfo(
            url: url,
            format: file.processingFormat,
            duration: Double(file.length) / file.processingFormat.sampleRate,
            sampleRate: file.processingFormat.sampleRate,
            channels: file.processingFormat.channelCount,
            isOptimalForWhisper: file.processingFormat.sampleRate == 16000 &&
                                  file.processingFormat.channelCount == 1
        )
    }
}

struct AudioFileInfo {
    let url: URL
    let format: AVAudioFormat
    let duration: TimeInterval
    let sampleRate: Double
    let channels: AVAudioChannelCount
    let isOptimalForWhisper: Bool
}
```

---

## 9. Simulator vs Device Testing Strategy

### 9.1 What to Test Where

| Test Type | Simulator | Device |
|-----------|-----------|--------|
| Unit tests (logic) | Yes | Optional |
| Audio processing | Yes | Yes |
| Model inference | Limited | Required |
| Real microphone input | No | Required |
| Performance benchmarks | No | Required |
| Memory pressure handling | Limited | Required |
| Thermal throttling | No | Required |

### 9.2 Simulator Limitations

The iOS Simulator cannot:
- Access real microphone hardware
- Provide accurate performance metrics
- Run Metal GPU code identically to device
- Simulate thermal throttling
- Accurately measure memory pressure

```swift
class SimulatorAwareTests: XCTestCase {

    var isRunningOnSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    func testRequiresDevice() throws {
        #if targetEnvironment(simulator)
        throw XCTSkip("This test requires a real device")
        #endif

        // Device-only test code...
    }

    func testPerformanceOnDevice() throws {
        guard !isRunningOnSimulator else {
            throw XCTSkip("Performance tests not meaningful on simulator")
        }

        measure {
            // Performance test...
        }
    }
}
```

### 9.3 CI Pipeline Design

```yaml
# Example GitHub Actions workflow
name: iOS Tests

on: [push, pull_request]

jobs:
  unit-tests:
    runs-on: macos-14
    steps:
      - uses: actions/checkout@v4

      - name: Select Xcode
        run: sudo xcode-select -s /Applications/Xcode_15.2.app

      - name: Cache models
        uses: actions/cache@v4
        with:
          path: |
            ~/Library/Caches/TranslationApp/Models
          key: models-${{ hashFiles('**/model-versions.json') }}

      - name: Run Unit Tests (Simulator)
        run: |
          xcodebuild test \
            -project TranslationApp.xcodeproj \
            -scheme TranslationApp \
            -destination 'platform=iOS Simulator,name=iPhone 15' \
            -only-testing:TranslationAppTests/UnitTests

  integration-tests:
    runs-on: macos-14
    needs: unit-tests
    steps:
      - uses: actions/checkout@v4

      - name: Download Test Models
        run: ./scripts/download-test-models.sh

      - name: Run Integration Tests (Simulator)
        run: |
          xcodebuild test \
            -project TranslationApp.xcodeproj \
            -scheme TranslationApp \
            -destination 'platform=iOS Simulator,name=iPhone 15' \
            -only-testing:TranslationAppTests/IntegrationTests \
            -skip-testing:TranslationAppTests/IntegrationTests/DeviceOnlyTests
```

### 9.4 When Device Testing Is Unavoidable

Some tests absolutely require real hardware:

1. **Real microphone input testing** - User acceptance testing
2. **Performance regression testing** - Must measure on target device
3. **Thermal behavior testing** - Simulator doesn't simulate heat
4. **Memory pressure testing** - Accurate limits only on device
5. **Background audio testing** - Audio session behavior differs

Consider using device farms (Firebase Test Lab, AWS Device Farm) for automated device testing.

---

## 10. Continuous Integration Setup

### 10.1 GitHub Actions Workflow

```yaml
name: Translation App CI

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

env:
  XCODE_VERSION: '15.2'

jobs:
  build-and-test:
    runs-on: macos-14
    timeout-minutes: 60

    steps:
      - name: Checkout
        uses: actions/checkout@v4
        with:
          lfs: true  # For large model files

      - name: Select Xcode
        run: sudo xcode-select -s /Applications/Xcode_${{ env.XCODE_VERSION }}.app

      - name: Cache DerivedData
        uses: actions/cache@v4
        with:
          path: ~/Library/Developer/Xcode/DerivedData
          key: deriveddata-${{ runner.os }}-${{ hashFiles('**/*.swift', '**/*.xcodeproj/**') }}
          restore-keys: |
            deriveddata-${{ runner.os }}-

      - name: Cache ML Models
        uses: actions/cache@v4
        with:
          path: TestModels/
          key: test-models-v1

      - name: Download Test Models
        run: |
          if [ ! -f "TestModels/whisper-tiny.bin" ]; then
            mkdir -p TestModels
            curl -L -o TestModels/whisper-tiny.bin \
              "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny.bin"
          fi

      - name: Build
        run: |
          xcodebuild build-for-testing \
            -project TranslationApp.xcodeproj \
            -scheme TranslationApp \
            -destination 'platform=iOS Simulator,name=iPhone 15'

      - name: Run Unit Tests
        run: |
          xcodebuild test-without-building \
            -project TranslationApp.xcodeproj \
            -scheme TranslationApp \
            -destination 'platform=iOS Simulator,name=iPhone 15' \
            -only-testing:TranslationAppTests/UnitTests \
            -resultBundlePath TestResults/unit-tests.xcresult

      - name: Run Integration Tests
        run: |
          xcodebuild test-without-building \
            -project TranslationApp.xcodeproj \
            -scheme TranslationApp \
            -destination 'platform=iOS Simulator,name=iPhone 15' \
            -only-testing:TranslationAppTests/IntegrationTests \
            -resultBundlePath TestResults/integration-tests.xcresult
        continue-on-error: true  # ML tests may be flaky

      - name: Upload Test Results
        uses: actions/upload-artifact@v4
        if: always()
        with:
          name: test-results
          path: TestResults/

      - name: Parse Test Results
        if: always()
        run: |
          xcrun xcresulttool get --format json \
            --path TestResults/unit-tests.xcresult \
            > test-summary.json
```

### 10.2 Caching ML Models in CI

Models are large and slow to download. Use caching:

```yaml
- name: Cache ML Models
  id: model-cache
  uses: actions/cache@v4
  with:
    path: |
      TestModels/
      ~/.cache/huggingface/
    key: ml-models-${{ hashFiles('scripts/download-models.sh') }}
    restore-keys: |
      ml-models-

- name: Download Models if Not Cached
  if: steps.model-cache.outputs.cache-hit != 'true'
  run: ./scripts/download-models.sh
```

### 10.3 Test Parallelization Strategies

```swift
// Split tests into parallel-safe groups
class ParallelSafeTests: XCTestCase {
    // These tests don't share state and can run in parallel
}

class SequentialModelTests: XCTestCase {
    // These tests share a model and must run sequentially

    static var sharedModel: TranslateGemmaRunner?

    override class func setUp() {
        super.setUp()
        // Load model once for all tests in this class
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            sharedModel = TranslateGemmaRunner()
            try? await sharedModel?.loadModel()
            semaphore.signal()
        }
        semaphore.wait()
    }

    override class func tearDown() {
        sharedModel?.unloadModel()
        sharedModel = nil
        super.tearDown()
    }
}
```

### 10.4 Handling Flaky Tests

ML tests can be flaky due to non-determinism:

```swift
/// Retry wrapper for flaky ML tests
func withRetry<T>(
    maxAttempts: Int = 3,
    operation: () async throws -> T
) async throws -> T {
    var lastError: Error?

    for attempt in 1...maxAttempts {
        do {
            return try await operation()
        } catch {
            lastError = error
            print("Attempt \(attempt) failed: \(error)")

            if attempt < maxAttempts {
                try await Task.sleep(nanoseconds: UInt64(attempt * 1_000_000_000))
            }
        }
    }

    throw lastError!
}

// Usage in tests
func testFlakyMLOperation() async throws {
    let result = try await withRetry {
        try await translator.translate(text: "Hello", ...)
    }
    XCTAssertFalse(result.isEmpty)
}
```

---

## 11. Real Example: Testing a Translation Pipeline

### 11.1 Complete Test Suite Structure

```swift
// MARK: - Test Suite Organization

/// Tests organized by component and integration level
///
/// TranslationAppTests/
/// ├── UnitTests/
/// │   ├── AudioProcessorTests.swift
/// │   ├── OutputParsingTests.swift
/// │   ├── WERCalculatorTests.swift
/// │   └── LanguageTests.swift
/// ├── ComponentTests/
/// │   ├── WhisperRunnerTests.swift
/// │   ├── TranslateGemmaRunnerTests.swift
/// │   └── LocationServiceTests.swift
/// ├── IntegrationTests/
/// │   ├── ASRIntegrationTests.swift
/// │   ├── TranslationIntegrationTests.swift
/// │   └── PipelineIntegrationTests.swift
/// └── E2ETests/
///     └── FullPipelineTests.swift
```

### 11.2 Stage 1: Testing Whisper (Audio -> Text)

```swift
class WhisperStageTests: XCTestCase {

    var whisper: WhisperRunner!
    var testBundle: Bundle!

    override func setUp() async throws {
        testBundle = Bundle(for: type(of: self))
        whisper = WhisperRunner()

        // Use tiny model for faster tests
        let modelPath = testBundle.path(forResource: "ggml-tiny", ofType: "bin")!
        try await whisper.loadModel(at: modelPath)
    }

    override func tearDown() {
        whisper.unload()
    }

    // MARK: - Unit Tests (No Model Required)

    func testAudioFormatConversionUnit() throws {
        let samples48k = TestAudioFactory.sineWave(
            frequency: 440,
            durationSeconds: 1.0,
            sampleRate: 48000
        )
        let buffer = MockAudioBufferFactory.createBuffer(
            samples: samples48k,
            sampleRate: 48000
        )

        // Test the conversion function directly
        let processor = AudioProcessor()
        let samples16k = try processor.convertTo16kHzMono(buffer)

        XCTAssertEqual(samples16k.count, 16000, accuracy: 100)
    }

    // MARK: - Component Tests (Model Required)

    func testTranscribeEnglishAudio() async throws {
        let audioURL = testBundle.url(
            forResource: "hello-english",
            withExtension: "wav"
        )!

        let result = try await whisper.transcribe(audioURL: audioURL)

        XCTAssertEqual(result.detectedLanguage, "en")
        XCTAssertTrue(
            result.text.lowercased().contains("hello"),
            "Should transcribe 'hello', got: \(result.text)"
        )
    }

    func testTranscribeSilence() async throws {
        let silence = TestAudioFactory.silence(durationSeconds: 2.0)

        let result = try await whisper.transcribe(samples: silence)

        // Silence should produce empty or minimal transcription
        XCTAssertTrue(
            result.text.trimmingCharacters(in: .whitespaces).isEmpty ||
            result.text.count < 5,
            "Silence should not produce significant transcription"
        )
    }

    func testTranscribeFromBuffer() async throws {
        let audioURL = testBundle.url(
            forResource: "thank-you",
            withExtension: "wav"
        )!

        // Load as buffer instead of URL
        let samples = try AudioFileInjector.loadAudioFile(url: audioURL)
        let buffer = MockAudioBufferFactory.createBuffer(samples: samples)

        let result = try await whisper.transcribe(buffer: buffer)

        XCTAssertTrue(
            result.text.lowercased().contains("thank"),
            "Should transcribe 'thank you'"
        )
    }

    // MARK: - Error Handling

    func testTranscribeWithoutLoadingModel() async {
        let unloadedWhisper = WhisperRunner()

        do {
            _ = try await unloadedWhisper.transcribe(samples: [0.0])
            XCTFail("Should throw notLoaded error")
        } catch let error as WhisperError {
            XCTAssertEqual(error, WhisperError.notLoaded)
        } catch {
            XCTFail("Wrong error type")
        }
    }

    func testTranscribeEmptyAudio() async throws {
        do {
            _ = try await whisper.transcribe(samples: [])
            XCTFail("Should throw noAudioData error")
        } catch let error as WhisperError {
            XCTAssertEqual(error, WhisperError.noAudioData)
        }
    }
}
```

### 11.3 Stage 2: Testing TranslateGemma (Text -> Translated Text)

```swift
class TranslateGemmaStageTests: XCTestCase {

    var translator: TranslateGemmaRunner!

    override func setUp() async throws {
        translator = TranslateGemmaRunner()
        try await translator.loadModel()
    }

    override func tearDown() {
        translator.unloadModel()
    }

    // MARK: - Basic Translation Tests

    func testEnglishToSpanish() async throws {
        let result = try await translator.translate(
            text: "Hello",
            sourceLanguage: "en",
            targetLanguage: "es",
            onToken: nil
        )

        XCTAssertFalse(result.isEmpty)
        XCTAssertFalse(result.contains("Hello"))  // Should be translated

        // Check for common Spanish greetings
        let expectedTerms = ["hola", "saludos", "buenos"]
        let lowercased = result.lowercased()
        let containsExpected = expectedTerms.contains { lowercased.contains($0) }
        XCTAssertTrue(containsExpected, "Expected Spanish greeting, got: \(result)")
    }

    func testPreservesNumbers() async throws {
        let result = try await translator.translate(
            text: "I have 5 apples",
            sourceLanguage: "en",
            targetLanguage: "es",
            onToken: nil
        )

        XCTAssertTrue(result.contains("5"), "Should preserve number")
    }

    func testHandlesEmoji() async throws {
        let result = try await translator.translate(
            text: "I love you! ❤️",
            sourceLanguage: "en",
            targetLanguage: "fr",
            onToken: nil
        )

        // Should produce output (emoji handling may vary)
        XCTAssertFalse(result.isEmpty)
    }

    // MARK: - Output Quality Tests

    func testOutputIsClean() async throws {
        let result = try await translator.translate(
            text: "Good morning",
            sourceLanguage: "en",
            targetLanguage: "de",
            onToken: nil
        )

        // Should not contain verbose markers
        XCTAssertFalse(result.contains("Option 1"))
        XCTAssertFalse(result.contains("Translation:"))
        XCTAssertFalse(result.contains("<end_of_turn>"))
        XCTAssertFalse(result.hasPrefix("\""))
    }

    func testStreamingOutput() async throws {
        var tokens: [String] = []

        let result = try await translator.translate(
            text: "Hello world",
            sourceLanguage: "en",
            targetLanguage: "es",
            onToken: { token in
                tokens.append(token)
                return true  // Continue
            }
        )

        XCTAssertGreaterThan(tokens.count, 0, "Should receive streaming tokens")
        XCTAssertFalse(result.isEmpty)
    }

    func testEarlyStopping() async throws {
        var tokenCount = 0
        let maxTokens = 3

        _ = try await translator.translate(
            text: "This is a longer sentence that should produce many tokens",
            sourceLanguage: "en",
            targetLanguage: "es",
            onToken: { token in
                tokenCount += 1
                return tokenCount < maxTokens  // Stop after N tokens
            }
        )

        XCTAssertEqual(tokenCount, maxTokens)
    }

    // MARK: - Location Context Tests

    func testLocationContext() async throws {
        translator.updateLocation(city: "Tokyo", country: "Japan")

        let result = try await translator.translate(
            text: "Where is the train station?",
            sourceLanguage: "en",
            targetLanguage: "ja",
            onToken: nil
        )

        // Should produce Japanese output
        let containsJapanese = result.unicodeScalars.contains {
            $0.value >= 0x3040 && $0.value <= 0x9FAF
        }
        XCTAssertTrue(containsJapanese, "Should translate to Japanese")
    }

    // MARK: - Performance Tests

    func testTranslationLatency() {
        measure {
            let expectation = self.expectation(description: "Translation")

            Task {
                _ = try? await self.translator.translate(
                    text: "Hello",
                    sourceLanguage: "en",
                    targetLanguage: "es",
                    onToken: nil
                )
                expectation.fulfill()
            }

            wait(for: [expectation], timeout: 10.0)
        }
    }
}
```

### 11.4 Stage 3: Testing TTS (Translated Text -> Audio)

```swift
class TTSStageTests: XCTestCase {

    // MARK: - Voice Availability Tests

    func testVoiceAvailabilityForSupportedLanguages() {
        let languages = ["en", "es", "fr", "de", "ja", "zh", "it", "pt"]

        for lang in languages {
            let voice = AVSpeechSynthesisVoice(language: lang)
            XCTAssertNotNil(voice, "Voice should be available for \(lang)")
        }
    }

    func testAllVoicesForLanguage() {
        let englishVoices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.starts(with: "en") }

        XCTAssertGreaterThan(englishVoices.count, 0)
        print("Available English voices: \(englishVoices.map { $0.name })")
    }

    // MARK: - Synthesis Tests (Using Mock)

    func testTTSServiceCalled() {
        let mockTTS = MockTTSService()

        mockTTS.speak(text: "Hola", language: "es")

        XCTAssertEqual(mockTTS.speakCallCount, 1)
        XCTAssertEqual(mockTTS.lastSpokenText, "Hola")
        XCTAssertEqual(mockTTS.lastSpokenLanguage, "es")
    }

    func testTTSStop() {
        let mockTTS = MockTTSService()

        mockTTS.speak(text: "Long text...", language: "en")
        XCTAssertTrue(mockTTS.isSpeaking)

        mockTTS.stop()
        XCTAssertFalse(mockTTS.isSpeaking)
        XCTAssertEqual(mockTTS.stopCallCount, 1)
    }

    // MARK: - Integration with Real TTS

    func testRealTTSSynthesis() {
        // This test just verifies TTS doesn't crash
        // Actual audio output can't be verified programmatically

        let synthesizer = AVSpeechSynthesizer()
        let utterance = AVSpeechUtterance(string: "Test")
        utterance.voice = AVSpeechSynthesisVoice(language: "en")
        utterance.volume = 0  // Silent - don't play audio in tests

        // Should not crash
        synthesizer.speak(utterance)

        // Give it a moment to start
        let expectation = self.expectation(description: "TTS")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }
}
```

### 11.5 Full Pipeline Integration Test

```swift
class FullPipelineTests: XCTestCase {

    var viewModel: TranslationViewModel!
    var mockASR: MockASRService!
    var mockTranslation: MockTranslationService!
    var mockTTS: MockTTSService!

    override func setUp() {
        mockASR = MockASRService()
        mockTranslation = MockTranslationService()
        mockTTS = MockTTSService()

        // Configure mocks
        mockASR.mockTranscription = "Hello, how are you?"
        mockASR.mockLanguage = "en"
        mockTranslation.mockTranslations = [
            "Hello, how are you?": "Hola, como estas?"
        ]
    }

    @MainActor
    func testFullPipelineWithMocks() async throws {
        // Create view model with injected mocks
        viewModel = TranslationViewModel(
            asrService: mockASR,
            translationService: mockTranslation,
            ttsService: mockTTS
        )

        // Create a test audio file
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-audio.wav")
        try createTestWavFile(at: tempURL)

        // Process the audio
        try await viewModel.processAudio(from: tempURL)

        // Verify ASR was called
        XCTAssertEqual(mockASR.transcribeCallCount, 1)
        XCTAssertEqual(mockASR.lastTranscribedURL, tempURL)

        // Verify transcription result
        XCTAssertEqual(viewModel.inputText, "Hello, how are you?")

        // Verify translation was called
        XCTAssertEqual(mockTranslation.translateCallCount, 1)
        XCTAssertEqual(mockTranslation.lastInput, "Hello, how are you?")

        // Verify translation result
        XCTAssertEqual(viewModel.translatedText, "Hola, como estas?")

        // Speak the translation
        viewModel.speakTranslation()

        // Verify TTS was called
        XCTAssertEqual(mockTTS.speakCallCount, 1)
        XCTAssertEqual(mockTTS.lastSpokenText, "Hola, como estas?")

        // Cleanup
        try? FileManager.default.removeItem(at: tempURL)
    }

    @MainActor
    func testPipelineWithRealModels() async throws {
        // Skip if models not available
        guard isModelAvailable() else {
            throw XCTSkip("ML models not available for integration test")
        }

        viewModel = TranslationViewModel()

        // Wait for models to load
        try await waitForModelsToLoad()

        // Use pre-recorded test audio
        let testBundle = Bundle(for: type(of: self))
        guard let audioURL = testBundle.url(
            forResource: "hello-how-are-you",
            withExtension: "wav"
        ) else {
            throw XCTSkip("Test audio not available")
        }

        // Process
        try await viewModel.processAudio(from: audioURL)

        // Verify something was transcribed
        XCTAssertFalse(viewModel.inputText.isEmpty, "Should transcribe audio")

        // Verify something was translated
        XCTAssertFalse(viewModel.translatedText.isEmpty, "Should translate text")

        // Translations shouldn't match input (unless same language)
        if viewModel.sourceLanguage != viewModel.targetLanguage {
            XCTAssertNotEqual(
                viewModel.inputText.lowercased(),
                viewModel.translatedText.lowercased()
            )
        }
    }

    @MainActor
    func testPipelineErrorHandling() async throws {
        mockASR.shouldFail = true
        mockASR.failureError = WhisperError.transcriptionFailed

        viewModel = TranslationViewModel(
            asrService: mockASR,
            translationService: mockTranslation,
            ttsService: mockTTS
        )

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test.wav")
        try createTestWavFile(at: tempURL)

        // Should handle error gracefully
        do {
            try await viewModel.processAudio(from: tempURL)
            // If using fallback, may not throw
        } catch {
            // Error is expected
            XCTAssertTrue(error is WhisperError)
        }

        try? FileManager.default.removeItem(at: tempURL)
    }

    // MARK: - Helpers

    private func createTestWavFile(at url: URL) throws {
        let samples = TestAudioFactory.sineWave(
            frequency: 440,
            durationSeconds: 1.0
        )

        // Write as WAV file
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        )!

        let buffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: AVAudioFrameCount(samples.count)
        )!
        buffer.frameLength = AVAudioFrameCount(samples.count)

        if let channelData = buffer.floatChannelData {
            for (i, sample) in samples.enumerated() {
                channelData[0][i] = sample
            }
        }

        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
    }

    private func isModelAvailable() -> Bool {
        let bundle = Bundle.main
        return bundle.path(forResource: "ggml-base", ofType: "bin") != nil ||
               FileManager.default.fileExists(
                   atPath: FileManager.default.urls(
                       for: .documentDirectory,
                       in: .userDomainMask
                   ).first!.appendingPathComponent("ggml-base.bin").path
               )
    }

    @MainActor
    private func waitForModelsToLoad() async throws {
        // Wait up to 30 seconds for models to load
        for _ in 0..<60 {
            if viewModel.isSpeechRecognitionAvailable &&
               viewModel.isTranslationAvailable {
                return
            }
            try await Task.sleep(nanoseconds: 500_000_000)
        }
        throw XCTSkip("Models did not load in time")
    }
}
```

---

## 12. Summary and Best Practices

### 12.1 Key Takeaways

1. **Architect for Testability**: Use dependency injection and protocols from the start. It's much harder to add testability later.

2. **Separate Concerns**: Keep audio capture separate from audio processing. The processing layer is easy to test; the capture layer requires real hardware.

3. **Use Pre-Recorded Audio**: Build a library of test audio files covering different languages, accents, noise levels, and edge cases.

4. **Accept Non-Determinism**: ML outputs vary. Use semantic similarity, WER metrics, and acceptable ranges rather than exact string matching.

5. **Mock Aggressively**: Create comprehensive mock implementations that can simulate errors, delays, and various outputs.

6. **Test at Multiple Levels**: Unit tests for logic, component tests for each service, integration tests for combinations, and E2E tests for the full pipeline.

7. **Cache Models in CI**: ML models are large and slow to download. Cache them between CI runs.

8. **Handle Flakiness**: Wrap flaky ML tests with retry logic and set appropriate timeouts.

9. **Know Your Limits**: Some tests (real microphone, thermal behavior) require actual hardware. Plan your test strategy accordingly.

### 12.2 Testing Checklist

- [ ] All service dependencies are injectable
- [ ] Protocols defined for ASR, Translation, TTS services
- [ ] Mock implementations available for all protocols
- [ ] Test audio fixtures created and organized
- [ ] Audio format conversion tests passing
- [ ] Model loading/unloading tests passing
- [ ] Output parsing tests passing (for verbose model output)
- [ ] WER metrics implemented for ASR quality
- [ ] Golden file comparison set up for regression testing
- [ ] CI pipeline configured with model caching
- [ ] Performance benchmarks established on target device
- [ ] Memory usage tests for model lifecycle
- [ ] Error handling tested for all failure modes

### 12.3 Further Reading

- [Apple: Testing Tips for Xcode](https://developer.apple.com/documentation/xcode/testing-your-apps-in-xcode)
- [AVFoundation Programming Guide](https://developer.apple.com/library/archive/documentation/AudioVideo/Conceptual/AVFoundationPG/Articles/00_Introduction.html)
- [Whisper.cpp Repository](https://github.com/ggerganov/whisper.cpp)
- [llama.cpp Repository](https://github.com/ggerganov/llama.cpp)
- [XCTest Documentation](https://developer.apple.com/documentation/xctest)

---

## References

- `/Users/nicholasbardy/git/translate_app/TranslationApp/TranslationApp/Core/WhisperRunner.swift` - Existing Whisper integration
- `/Users/nicholasbardy/git/translate_app/TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift` - Existing translation integration
- `/Users/nicholasbardy/git/translate_app/TranslationApp/TranslationAppTests/OutputParsingTests.swift` - Example of output parsing tests
- `/Users/nicholasbardy/git/translate_app/TranslationApp/TranslationAppTests/MemoryManagerTests.swift` - Example of memory testing
- `/Users/nicholasbardy/git/translate_app/MASTER_DESIGN.md` - Project architecture and design

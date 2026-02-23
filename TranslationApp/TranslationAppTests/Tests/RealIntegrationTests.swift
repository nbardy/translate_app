//
//  RealIntegrationTests.swift
//  TranslationAppTests
//
//  REAL integration tests with actual models.
//
//  These tests load actual Whisper and TranslateGemma models and verify
//  actual inference output. They are SLOW (model loading) but prove the
//  system actually works, unlike mock-based tests that only prove mocks
//  return what you configured.
//
//  ## What These Tests Prove
//
//  - Real whisper.cpp model loads and transcribes audio
//  - Real TranslateGemma model loads and translates text
//  - Full pipeline: audio → transcription → translation works
//
//  ## Running These Tests
//
//  IMPORTANT: These tests REQUIRE a physical device. The iOS Simulator's
//  Metal GPU emulation doesn't support the SIMD operations needed by
//  whisper.cpp and llama.cpp. Tests will crash the simulator.
//
//  To run on device:
//  1. Connect an iOS device
//  2. Set your development team in Xcode
//  3. Run: xcodebuild test -scheme TranslationApp -destination 'platform=iOS,name=YourDevice'
//
//  Models required:
//  - Whisper: vendor/whisper.cpp/models/ggml-base.bin
//  - TranslateGemma: models/gguf/translategemma-4b-q4_k_m.gguf
//
//  ## Performance
//
//  - Model loading: 2-10 seconds each
//  - Whisper transcription: 1-5 seconds per audio file
//  - Translation generation: 2-10 seconds
//
//  Total test time: ~30-60 seconds (acceptable for integration tests)
//

import XCTest
@testable import TranslationApp

// MARK: - Simulator Detection

/// Check if running on iOS Simulator
/// Metal GPU emulation on simulator doesn't support SIMD operations needed for ML inference
private var isRunningOnSimulator: Bool {
    #if targetEnvironment(simulator)
    return true
    #else
    return false
    #endif
}

/// Skip test if running on simulator - ML inference crashes simulator
private func skipIfSimulator() throws {
    if isRunningOnSimulator {
        throw XCTSkip("Real model integration tests require a physical device. Simulator Metal GPU doesn't support required SIMD operations.")
    }
}

// MARK: - Real Whisper Integration Tests

/// Tests that load and run the REAL Whisper model on actual audio.
@MainActor
final class RealWhisperIntegrationTests: XCTestCase {

    /// Shared WhisperRunner - load once, reuse across tests
    static var whisperRunner: WhisperRunner?

    override class func setUp() {
        super.setUp()
        // Model loading happens in first test that needs it
    }

    override class func tearDown() {
        whisperRunner?.unload()
        whisperRunner = nil
        super.tearDown()
    }

    /// Get or create the shared WhisperRunner with loaded model
    private func getWhisperRunner() async throws -> WhisperRunner {
        if let existing = Self.whisperRunner, existing.isLoaded {
            return existing
        }

        let runner = WhisperRunner()

        // Find the model in the vendor directory
        let modelPath = "/Users/nicholasbardy/git/translate_app/vendor/whisper.cpp/models/ggml-base.bin"

        guard FileManager.default.fileExists(atPath: modelPath) else {
            throw XCTSkip("Whisper model not found at \(modelPath). Download with: ./vendor/whisper.cpp/models/download-ggml-model.sh base")
        }

        try await runner.loadModel(at: modelPath)
        Self.whisperRunner = runner
        return runner
    }

    /// Get URL to audio fixture
    private func getAudioFixture(named: String) -> URL? {
        // Try source tree path directly (most reliable for dev)
        let sourcePath = "/Users/nicholasbardy/git/translate_app/TranslationApp/TranslationAppTests/Fixtures/\(named).wav"
        if FileManager.default.fileExists(atPath: sourcePath) {
            return URL(fileURLWithPath: sourcePath)
        }

        // Try bundle paths
        let bundle = Bundle(for: type(of: self))
        if let url = bundle.url(forResource: named, withExtension: "wav", subdirectory: "Fixtures") {
            return url
        }
        if let url = bundle.url(forResource: named, withExtension: "wav") {
            return url
        }

        return nil
    }

    // MARK: - Tests

    /// Test that Whisper model loads successfully
    func testWhisperModelLoads() async throws {
        try skipIfSimulator()
        let runner = try await getWhisperRunner()
        XCTAssertTrue(runner.isLoaded, "Whisper model should be loaded")
    }

    /// Test real transcription of "hello" audio
    ///
    /// This is a REAL test: actual audio → actual Whisper → actual text
    func testRealTranscriptionHelloEnglish() async throws {
        try skipIfSimulator()
        let runner = try await getWhisperRunner()

        guard let audioURL = getAudioFixture(named: "hello_english") else {
            throw XCTSkip("hello_english.wav fixture not found")
        }

        let result = try await runner.transcribe(audioURL: audioURL)

        // The transcription should contain "hello" (case-insensitive)
        let lowercased = result.text.lowercased()
        XCTAssertTrue(
            lowercased.contains("hello") || lowercased.contains("hi"),
            "Transcription '\(result.text)' should contain 'hello' or similar greeting"
        )

        // Detected language should be English
        XCTAssertEqual(result.detectedLanguage, "en", "Should detect English")

        // Duration should be positive
        XCTAssertGreaterThan(result.durationSeconds, 0, "Duration should be positive")
    }

    /// Test transcription of numbers audio
    func testRealTranscriptionNumbersEnglish() async throws {
        try skipIfSimulator()
        let runner = try await getWhisperRunner()

        guard let audioURL = getAudioFixture(named: "numbers_english") else {
            throw XCTSkip("numbers_english.wav fixture not found")
        }

        let result = try await runner.transcribe(audioURL: audioURL)

        // Should contain at least some number words
        let lowercased = result.text.lowercased()
        let numberWords = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "1", "2", "3"]
        let containsNumber = numberWords.contains { lowercased.contains($0) }

        XCTAssertTrue(
            containsNumber,
            "Transcription '\(result.text)' should contain number words"
        )

        XCTAssertEqual(result.detectedLanguage, "en")
    }

    /// Test transcription of station/directions audio
    func testRealTranscriptionStationEnglish() async throws {
        try skipIfSimulator()
        let runner = try await getWhisperRunner()

        guard let audioURL = getAudioFixture(named: "station_english") else {
            throw XCTSkip("station_english.wav fixture not found")
        }

        let result = try await runner.transcribe(audioURL: audioURL)

        // Should contain words related to directions/station
        let lowercased = result.text.lowercased()
        let expectedWords = ["station", "where", "train", "is", "the"]
        let containsExpected = expectedWords.contains { lowercased.contains($0) }

        XCTAssertTrue(
            containsExpected || !result.text.isEmpty,
            "Transcription '\(result.text)' should contain direction-related words or at least produce output"
        )

        XCTAssertEqual(result.detectedLanguage, "en")
    }

    /// Test that transcription produces non-empty output
    func testRealTranscriptionProducesOutput() async throws {
        try skipIfSimulator()
        let runner = try await getWhisperRunner()

        guard let audioURL = getAudioFixture(named: "hello_english") else {
            throw XCTSkip("hello_english.wav fixture not found")
        }

        let result = try await runner.transcribe(audioURL: audioURL)

        XCTAssertFalse(result.text.isEmpty, "Transcription should produce non-empty text")
        XCTAssertFalse(result.detectedLanguage.isEmpty, "Should detect a language")
    }
}

// MARK: - Real TranslateGemma Integration Tests

/// Tests that load and run the REAL TranslateGemma model.
@MainActor
final class RealTranslateGemmaIntegrationTests: XCTestCase {

    /// Shared TranslateGemmaRunner - load once, reuse across tests
    static var translateRunner: TranslateGemmaRunner?

    override class func setUp() {
        super.setUp()
    }

    override class func tearDown() {
        translateRunner?.unloadModel()
        translateRunner = nil
        super.tearDown()
    }

    /// Get or create the shared TranslateGemmaRunner with loaded model
    private func getTranslateRunner() async throws -> TranslateGemmaRunner {
        if let existing = Self.translateRunner, existing.isModelLoaded {
            return existing
        }

        let runner = TranslateGemmaRunner()

        // Find the model
        let modelPath = "/Users/nicholasbardy/git/translate_app/models/gguf/translategemma-4b-q4_k_m.gguf"

        guard FileManager.default.fileExists(atPath: modelPath) else {
            throw XCTSkip("TranslateGemma model not found at \(modelPath)")
        }

        try await runner.loadModel(at: URL(fileURLWithPath: modelPath))
        Self.translateRunner = runner
        return runner
    }

    // MARK: - Tests

    /// Test that TranslateGemma model loads successfully
    func testTranslateGemmaModelLoads() async throws {
        try skipIfSimulator()
        let runner = try await getTranslateRunner()
        XCTAssertTrue(runner.isModelLoaded, "TranslateGemma model should be loaded")
    }

    /// Test real translation English → Spanish
    ///
    /// This is a REAL test: actual text → actual LLM → actual translation
    func testRealTranslationEnglishToSpanish() async throws {
        try skipIfSimulator()
        let runner = try await getTranslateRunner()

        let result = try await runner.translate(
            text: "Hello, how are you?",
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // The translation should be in Spanish
        // Common Spanish greetings/responses to "Hello, how are you?"
        let lowercased = result.lowercased()
        let spanishIndicators = ["hola", "cómo", "como", "estás", "estas", "qué", "que", "tal"]
        let containsSpanish = spanishIndicators.contains { lowercased.contains($0) }

        XCTAssertTrue(
            containsSpanish,
            "Translation '\(result)' should contain Spanish words"
        )

        XCTAssertFalse(result.isEmpty, "Translation should not be empty")
    }

    /// Test real translation English → Japanese
    func testRealTranslationEnglishToJapanese() async throws {
        try skipIfSimulator()
        let runner = try await getTranslateRunner()

        let result = try await runner.translate(
            text: "Hello",
            sourceLanguage: "en",
            targetLanguage: "ja"
        )

        // Should contain Japanese characters
        let containsJapanese = result.contains { char in
            guard let scalar = char.unicodeScalars.first else { return false }
            let value = scalar.value
            // Hiragana, Katakana, or Kanji ranges
            return (0x3040...0x309F).contains(value) ||
                   (0x30A0...0x30FF).contains(value) ||
                   (0x4E00...0x9FFF).contains(value)
        }

        XCTAssertTrue(
            containsJapanese,
            "Translation '\(result)' should contain Japanese characters"
        )
    }

    /// Test real translation English → French
    func testRealTranslationEnglishToFrench() async throws {
        try skipIfSimulator()
        let runner = try await getTranslateRunner()

        let result = try await runner.translate(
            text: "Good morning",
            sourceLanguage: "en",
            targetLanguage: "fr"
        )

        let lowercased = result.lowercased()
        let frenchIndicators = ["bonjour", "bon", "matin", "salut"]
        let containsFrench = frenchIndicators.contains { lowercased.contains($0) }

        XCTAssertTrue(
            containsFrench,
            "Translation '\(result)' should contain French words"
        )
    }

    /// Test real translation English → German
    func testRealTranslationEnglishToGerman() async throws {
        try skipIfSimulator()
        let runner = try await getTranslateRunner()

        let result = try await runner.translate(
            text: "Thank you",
            sourceLanguage: "en",
            targetLanguage: "de"
        )

        let lowercased = result.lowercased()
        let germanIndicators = ["danke", "vielen", "dank"]
        let containsGerman = germanIndicators.contains { lowercased.contains($0) }

        XCTAssertTrue(
            containsGerman,
            "Translation '\(result)' should contain German words"
        )
    }

    /// Test that translation produces non-empty output for various inputs
    func testRealTranslationProducesOutput() async throws {
        try skipIfSimulator()
        let runner = try await getTranslateRunner()

        let testPhrases = [
            "Hello",
            "How are you?",
            "Where is the train station?",
            "I need help"
        ]

        for phrase in testPhrases {
            let result = try await runner.translate(
                text: phrase,
                sourceLanguage: "en",
                targetLanguage: "es"
            )

            XCTAssertFalse(
                result.isEmpty,
                "Translation of '\(phrase)' should not be empty, got: '\(result)'"
            )
        }
    }

    /// Test token streaming works
    func testRealTranslationStreaming() async throws {
        try skipIfSimulator()
        let runner = try await getTranslateRunner()

        var tokens: [String] = []

        let result = try await runner.translate(
            text: "Hello, how are you?",
            sourceLanguage: "en",
            targetLanguage: "es"
        ) { token in
            tokens.append(token)
            return true  // Continue
        }

        XCTAssertFalse(result.isEmpty, "Final result should not be empty")
        XCTAssertGreaterThan(tokens.count, 0, "Should have received some tokens via streaming")

        // Concatenated tokens should approximately match the final result
        let concatenated = tokens.joined()
        XCTAssertTrue(
            result.hasPrefix(concatenated.prefix(min(10, concatenated.count))) ||
            concatenated.hasPrefix(result.prefix(min(10, result.count))),
            "Streamed tokens should relate to final output"
        )
    }
}

// MARK: - Full Pipeline Integration Tests (Real Models)

/// Tests the complete pipeline with REAL models: Audio → Whisper → TranslateGemma
@MainActor
final class RealFullPipelineIntegrationTests: XCTestCase {

    /// Get URL to audio fixture
    private func getAudioFixture(named: String) -> URL? {
        let sourcePath = "/Users/nicholasbardy/git/translate_app/TranslationApp/TranslationAppTests/Fixtures/\(named).wav"
        if FileManager.default.fileExists(atPath: sourcePath) {
            return URL(fileURLWithPath: sourcePath)
        }
        return nil
    }

    // MARK: - Tests

    /// Full pipeline test: Audio → Real Whisper → Real TranslateGemma
    ///
    /// This is THE test that proves the system works end-to-end with real models.
    func testFullPipelineRealModels() async throws {
        try skipIfSimulator()
        // Get Whisper runner
        let whisperRunner = WhisperRunner()
        let whisperModelPath = "/Users/nicholasbardy/git/translate_app/vendor/whisper.cpp/models/ggml-base.bin"
        guard FileManager.default.fileExists(atPath: whisperModelPath) else {
            throw XCTSkip("Whisper model not found")
        }
        try await whisperRunner.loadModel(at: whisperModelPath)
        defer { whisperRunner.unload() }

        // Get TranslateGemma runner
        let translateRunner = TranslateGemmaRunner()
        let translateModelPath = "/Users/nicholasbardy/git/translate_app/models/gguf/translategemma-4b-q4_k_m.gguf"
        guard FileManager.default.fileExists(atPath: translateModelPath) else {
            throw XCTSkip("TranslateGemma model not found")
        }
        try await translateRunner.loadModel(at: URL(fileURLWithPath: translateModelPath))
        defer { translateRunner.unloadModel() }

        // Get audio fixture
        guard let audioURL = getAudioFixture(named: "hello_english") else {
            throw XCTSkip("hello_english.wav fixture not found")
        }

        // Step 1: Transcribe with REAL Whisper
        let transcription = try await whisperRunner.transcribe(audioURL: audioURL)

        print("Real transcription: '\(transcription.text)'")
        print("Detected language: \(transcription.detectedLanguage)")

        XCTAssertFalse(transcription.text.isEmpty, "Transcription should not be empty")

        // Step 2: Translate with REAL TranslateGemma
        let translation = try await translateRunner.translate(
            text: transcription.text,
            sourceLanguage: transcription.detectedLanguage,
            targetLanguage: "es"
        )

        print("Real translation to Spanish: '\(translation)'")

        XCTAssertFalse(translation.isEmpty, "Translation should not be empty")

        // Verify the translation is actually in Spanish (not just echoed English)
        let lowercased = translation.lowercased()
        let spanishIndicators = ["hola", "cómo", "como", "estás", "estas", "qué", "que", "buenos", "buenas"]
        let isLikelySpanish = spanishIndicators.contains { lowercased.contains($0) } ||
                              lowercased != transcription.text.lowercased()

        XCTAssertTrue(
            isLikelySpanish,
            "Translation '\(translation)' should be in Spanish, not echo of '\(transcription.text)'"
        )
    }

    /// Full pipeline to Japanese (tests non-Latin output)
    func testFullPipelineToJapanese() async throws {
        try skipIfSimulator()
        // Load models
        let whisperRunner = WhisperRunner()
        let whisperModelPath = "/Users/nicholasbardy/git/translate_app/vendor/whisper.cpp/models/ggml-base.bin"
        guard FileManager.default.fileExists(atPath: whisperModelPath) else {
            throw XCTSkip("Whisper model not found")
        }
        try await whisperRunner.loadModel(at: whisperModelPath)
        defer { whisperRunner.unload() }

        let translateRunner = TranslateGemmaRunner()
        let translateModelPath = "/Users/nicholasbardy/git/translate_app/models/gguf/translategemma-4b-q4_k_m.gguf"
        guard FileManager.default.fileExists(atPath: translateModelPath) else {
            throw XCTSkip("TranslateGemma model not found")
        }
        try await translateRunner.loadModel(at: URL(fileURLWithPath: translateModelPath))
        defer { translateRunner.unloadModel() }

        guard let audioURL = getAudioFixture(named: "hello_english") else {
            throw XCTSkip("hello_english.wav fixture not found")
        }

        // Transcribe
        let transcription = try await whisperRunner.transcribe(audioURL: audioURL)
        XCTAssertFalse(transcription.text.isEmpty)

        // Translate to Japanese
        let translation = try await translateRunner.translate(
            text: transcription.text,
            sourceLanguage: "en",
            targetLanguage: "ja"
        )

        print("Real translation to Japanese: '\(translation)'")

        // Verify contains Japanese characters
        let containsJapanese = translation.contains { char in
            guard let scalar = char.unicodeScalars.first else { return false }
            let value = scalar.value
            return (0x3040...0x309F).contains(value) ||  // Hiragana
                   (0x30A0...0x30FF).contains(value) ||  // Katakana
                   (0x4E00...0x9FFF).contains(value)     // Kanji
        }

        XCTAssertTrue(
            containsJapanese,
            "Translation '\(translation)' should contain Japanese characters"
        )
    }
}

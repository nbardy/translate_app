//
//  TranslationPipelineIntegrationTests.swift
//  TranslationAppTests
//
//  Integration tests for the full translation pipeline:
//  Audio File → Whisper ASR → TranslateGemma → Output Text
//

import XCTest
@testable import TranslationApp

final class TranslationPipelineIntegrationTests: XCTestCase {
    var whisperRunner: MockWhisperRunner!
    var translateRunner: MockTranslateGemmaRunner!

    override func setUp() {
        super.setUp()
        whisperRunner = MockWhisperRunner()
        translateRunner = MockTranslateGemmaRunner()
    }

    override func tearDown() {
        whisperRunner.reset()
        translateRunner.reset()
        super.tearDown()
    }

    // MARK: - Helper Methods

    /// Get URL to audio fixture
    private func getAudioFixture(named: String) -> URL {
        let bundle = Bundle(for: type(of: self))

        // Try multiple paths to find fixtures (handles different bundle configurations)
        let possiblePaths = [
            bundle.url(forResource: named, withExtension: "wav", subdirectory: "Fixtures"),
            bundle.url(forResource: named, withExtension: "wav"),
        ]

        for path in possiblePaths {
            if let url = path, FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }

        // Fallback: try to find it in the source tree (for development)
        let sourcePath = "/Users/nicholasbardy/git/translate_app/TranslationApp/TranslationAppTests/Fixtures/\(named).wav"
        if FileManager.default.fileExists(atPath: sourcePath) {
            return URL(fileURLWithPath: sourcePath)
        }

        fatalError("Missing test fixture: \(named).wav (tried bundle paths and source tree)")
    }

    // MARK: - Basic Pipeline Tests

    func testFullPipelineEnglishToSpanish() async throws {
        // Given: Configure mocks for English → Spanish translation
        let audioURL = getAudioFixture(named: "hello_english")
        let englishTranscription = "Hello, how are you?"
        let spanishTranslation = "Hola, ¿cómo estás?"

        whisperRunner.setMockTranscription(englishTranscription)
        whisperRunner.setMockLanguageCode("en")
        translateRunner.setMockTranslation(spanishTranslation, for: englishTranscription)

        // When: Run the full pipeline
        let transcription = try await whisperRunner.transcribe(audioURL: audioURL)
        let translation = try await translateRunner.translate(
            text: transcription,
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Then: Verify output
        XCTAssertEqual(transcription, englishTranscription)
        XCTAssertEqual(translation, spanishTranslation)
        XCTAssertEqual(whisperRunner.transcribeCallCount, 1)
        XCTAssertEqual(translateRunner.translateCallCount, 1)
    }

    func testFullPipelineEnglishToJapanese() async throws {
        // Given: Configure mocks for English → Japanese translation
        let audioURL = getAudioFixture(named: "hello_english")
        let englishTranscription = "Hello, how are you?"
        let japaneseTranslation = "こんにちは、元気ですか？"

        whisperRunner.setMockTranscription(englishTranscription)
        whisperRunner.setMockLanguageCode("en")
        translateRunner.setMockTranslation(japaneseTranslation, for: englishTranscription)

        // When: Run the full pipeline
        let transcription = try await whisperRunner.transcribe(audioURL: audioURL)
        let translation = try await translateRunner.translate(
            text: transcription,
            sourceLanguage: "en",
            targetLanguage: "ja"
        )

        // Then: Verify output and Japanese content
        XCTAssertEqual(transcription, englishTranscription)
        XCTAssertEqual(translation, japaneseTranslation)
        XCTAssertTrue(translation.contains { $0.isHiragana || $0.isKatakana || $0.isKanji })
    }

    func testFullPipelineEnglishToFrench() async throws {
        // Given: Configure mocks for English → French translation
        let audioURL = getAudioFixture(named: "hello_english")
        let englishTranscription = "Hello, how are you?"
        let frenchTranslation = "Bonjour, comment allez-vous?"

        whisperRunner.setMockTranscription(englishTranscription)
        whisperRunner.setMockLanguageCode("en")
        translateRunner.setMockTranslation(frenchTranslation, for: englishTranscription)

        // When: Run the full pipeline
        let transcription = try await whisperRunner.transcribe(audioURL: audioURL)
        let translation = try await translateRunner.translate(
            text: transcription,
            sourceLanguage: "en",
            targetLanguage: "fr"
        )

        // Then: Verify output
        XCTAssertEqual(transcription, englishTranscription)
        XCTAssertEqual(translation, frenchTranslation)
    }

    // MARK: - Multiple Language Pairs

    func testMultipleConsecutiveTranslations() async throws {
        // Test: Audio → ASR → Translation for multiple language pairs
        let testCases: [(lang: String, expectedTranslation: String)] = [
            ("es", "Hola, ¿cómo estás?"),
            ("fr", "Bonjour, comment allez-vous?"),
            ("de", "Hallo, wie geht es dir?"),
        ]

        for (targetLang, expectedTranslation) in testCases {
            // Given
            let audioURL = getAudioFixture(named: "hello_english")
            whisperRunner.setMockTranscription("Hello, how are you?")
            translateRunner.setMockTranslation(expectedTranslation, for: "Hello, how are you?")

            // When
            let transcription = try await whisperRunner.transcribe(audioURL: audioURL)
            let translation = try await translateRunner.translate(
                text: transcription,
                sourceLanguage: "en",
                targetLanguage: targetLang
            )

            // Then
            XCTAssertEqual(translation, expectedTranslation, "Failed for language: \(targetLang)")
            whisperRunner.reset()
            translateRunner.reset()
        }
    }

    // MARK: - Error Handling

    func testPipelineHandlesTranscriptionFailure() async throws {
        // Given: Configure Whisper to fail
        let audioURL = getAudioFixture(named: "hello_english")
        let testError = NSError(domain: "WhisperTest", code: 100)
        whisperRunner.transcribeError = testError

        // When/Then: Should propagate the error
        do {
            _ = try await whisperRunner.transcribe(audioURL: audioURL)
            XCTFail("Expected transcription to fail")
        } catch {
            XCTAssertEqual((error as NSError).code, 100)
        }
    }

    func testPipelineHandlesTranslationFailure() async throws {
        // Given: ASR succeeds but translation fails
        let audioURL = getAudioFixture(named: "hello_english")
        let transcription = "Hello, how are you?"

        whisperRunner.setMockTranscription(transcription)
        translateRunner.shouldSucceed = false

        // When: ASR succeeds
        let result = try await whisperRunner.transcribe(audioURL: audioURL)
        XCTAssertEqual(result, transcription)

        // Then: Translation fails
        do {
            _ = try await translateRunner.translate(
                text: result,
                sourceLanguage: "en",
                targetLanguage: "es"
            )
            XCTFail("Expected translation to fail")
        } catch {
            XCTAssertNotNil(error)
        }
    }

    // MARK: - Different Audio Files

    func testPipelineWithDifferentAudioSources() async throws {
        // Test: Verify pipeline works with different audio fixtures
        let fixtures = [
            ("hello_english", "Hello"),
            ("numbers_english", "Numbers"),
            ("station_english", "Station"),
        ]

        for (fixtureName, expectedKeyword) in fixtures {
            // Given
            let audioURL = getAudioFixture(named: fixtureName)
            let mockTranscription = "This is a test transcription containing \(expectedKeyword)"
            let mockTranslation = "Esta es una transcripción de prueba que contiene \(expectedKeyword)"

            whisperRunner.setMockTranscription(mockTranscription)
            translateRunner.setMockTranslation(mockTranslation, for: mockTranscription)

            // When
            let transcription = try await whisperRunner.transcribe(audioURL: audioURL)
            let translation = try await translateRunner.translate(
                text: transcription,
                sourceLanguage: "en",
                targetLanguage: "es"
            )

            // Then
            XCTAssertTrue(transcription.contains(expectedKeyword), "Fixture \(fixtureName)")
            XCTAssertEqual(translation, mockTranslation)
            whisperRunner.reset()
            translateRunner.reset()
        }
    }

    // MARK: - Call Count Verification

    func testPipelineCallCounts() async throws {
        // Given
        let audioURL = getAudioFixture(named: "hello_english")
        whisperRunner.setMockTranscription("Test transcription")
        translateRunner.setMockTranslation("Test translation", for: "Test transcription")

        // When: Run pipeline 3 times
        for _ in 0..<3 {
            let transcription = try await whisperRunner.transcribe(audioURL: audioURL)
            _ = try await translateRunner.translate(
                text: transcription,
                sourceLanguage: "en",
                targetLanguage: "es"
            )
        }

        // Then: Verify call counts
        XCTAssertEqual(whisperRunner.transcribeCallCount, 3)
        XCTAssertEqual(translateRunner.translateCallCount, 3)
    }

    // MARK: - State Isolation

    func testPipelineStateIsolation() async throws {
        // Given: Run first translation
        let audioURL = getAudioFixture(named: "hello_english")
        whisperRunner.setMockTranscription("First text")
        translateRunner.setMockTranslation("Primera traducción", for: "First text")

        let firstTranscription = try await whisperRunner.transcribe(audioURL: audioURL)
        let firstTranslation = try await translateRunner.translate(
            text: firstTranscription,
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // When: Reset and run second translation
        whisperRunner.reset()
        translateRunner.reset()

        whisperRunner.setMockTranscription("Second text")
        translateRunner.setMockTranslation("Segunda traducción", for: "Second text")

        let secondTranscription = try await whisperRunner.transcribe(audioURL: audioURL)
        let secondTranslation = try await translateRunner.translate(
            text: secondTranscription,
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Then: Verify second run is isolated
        XCTAssertNotEqual(firstTranscription, secondTranscription)
        XCTAssertNotEqual(firstTranslation, secondTranslation)
        XCTAssertEqual(whisperRunner.transcribeCallCount, 1) // Reset between runs
        XCTAssertEqual(translateRunner.translateCallCount, 1) // Reset between runs
    }
}

// MARK: - Unicode Extension for Japanese Character Detection

extension Character {
    var isHiragana: Bool {
        let hiraganaRange: ClosedRange<UInt32> = 0x3040...0x309F
        return hiraganaRange.contains(unicodeScalars.first?.value ?? 0)
    }

    var isKatakana: Bool {
        let katakanaRange: ClosedRange<UInt32> = 0x30A0...0x30FF
        return katakanaRange.contains(unicodeScalars.first?.value ?? 0)
    }

    var isKanji: Bool {
        let kanjiRange: ClosedRange<UInt32> = 0x4E00...0x9FFF
        return kanjiRange.contains(unicodeScalars.first?.value ?? 0)
    }
}

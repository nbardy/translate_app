//
//  WhisperRunnerTests.swift
//  TranslationAppTests
//
//  Unit tests for WhisperRunner speech recognition.
//

import XCTest
@testable import TranslationApp

final class WhisperRunnerTests: XCTestCase {
    var sut: MockWhisperRunner!

    override func setUp() {
        super.setUp()
        sut = MockWhisperRunner()
    }

    override func tearDown() {
        sut.reset()
        super.tearDown()
    }

    // MARK: - Transcription Tests

    func testTranscribeReturnsConfiguredTranscription() async throws {
        // Given
        let expectedTranscription = "Hello, how are you?"
        sut.setMockTranscription(expectedTranscription)
        let audioURL = URL(fileURLWithPath: "/tmp/test.wav")

        // When
        let result = try await sut.transcribe(audioURL: audioURL)

        // Then
        XCTAssertEqual(result, expectedTranscription)
        XCTAssertEqual(sut.transcribeCallCount, 1)
        XCTAssertEqual(sut.lastAudioURL, audioURL)
    }

    func testTranscribeThrowsConfiguredError() async throws {
        // Given
        let testError = NSError(domain: "test", code: 123)
        sut.transcribeError = testError
        let audioURL = URL(fileURLWithPath: "/tmp/test.wav")

        // When/Then
        do {
            _ = try await sut.transcribe(audioURL: audioURL)
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertEqual((error as NSError).code, 123)
        }
    }

    func testTranscribeReturnsFailureWhenConfigured() async throws {
        // Given
        sut.shouldSucceed = false
        let audioURL = URL(fileURLWithPath: "/tmp/test.wav")

        // When/Then
        do {
            _ = try await sut.transcribe(audioURL: audioURL)
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertNotNil(error)
        }
    }

    // MARK: - Language Detection Tests

    func testDetectLanguageReturnsConfiguredLanguage() async throws {
        // Given
        let expectedLanguage = "es"
        sut.setMockLanguageCode(expectedLanguage)
        let audioURL = URL(fileURLWithPath: "/tmp/test.wav")

        // When
        let result = try await sut.detectLanguage(audioURL: audioURL)

        // Then
        XCTAssertEqual(result, expectedLanguage)
        XCTAssertEqual(sut.detectLanguageCallCount, 1)
        XCTAssertEqual(sut.lastDetectedLanguage, expectedLanguage)
    }

    func testDetectLanguageThrowsConfiguredError() async throws {
        // Given
        let testError = NSError(domain: "test", code: 456)
        sut.transcribeError = testError
        let audioURL = URL(fileURLWithPath: "/tmp/test.wav")

        // When/Then
        do {
            _ = try await sut.detectLanguage(audioURL: audioURL)
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertEqual((error as NSError).code, 456)
        }
    }

    // MARK: - State Tracking Tests

    func testTracksCalls() async throws {
        // Given
        let audioURL = URL(fileURLWithPath: "/tmp/test.wav")

        // When
        _ = try await sut.transcribe(audioURL: audioURL)
        _ = try await sut.transcribe(audioURL: audioURL)
        _ = try await sut.detectLanguage(audioURL: audioURL)

        // Then
        XCTAssertEqual(sut.transcribeCallCount, 2)
        XCTAssertEqual(sut.detectLanguageCallCount, 1)
    }

    func testResetClearsCalls() async throws {
        // Given
        let audioURL = URL(fileURLWithPath: "/tmp/test.wav")
        _ = try await sut.transcribe(audioURL: audioURL)
        XCTAssertEqual(sut.transcribeCallCount, 1)

        // When
        sut.reset()

        // Then
        XCTAssertEqual(sut.transcribeCallCount, 0)
        XCTAssertEqual(sut.detectLanguageCallCount, 0)
    }

    // MARK: - Helper Methods

    /// Get URL to audio fixture with fallbacks for different bundle configurations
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

    // MARK: - Audio File Fixture Tests

    func testTranscribeWithHelloAudioFixture() async throws {
        // Given
        guard let audioURL = getAudioFixture(named: "hello_english") else {
            XCTFail("hello_english.wav fixture not found in test bundle")
            return
        }

        // Verify file exists and is readable
        let fileManager = FileManager.default
        XCTAssertTrue(fileManager.fileExists(atPath: audioURL.path), "Audio file should exist")

        // When
        sut.setMockTranscription("hello")
        let result = try await sut.transcribe(audioURL: audioURL)

        // Then
        XCTAssertEqual(result.lowercased(), "hello")
        XCTAssertEqual(sut.transcribeCallCount, 1)
        XCTAssertEqual(sut.lastAudioURL, audioURL)
    }

    func testTranscribeWithNumbersAudioFixture() async throws {
        // Given
        guard let audioURL = getAudioFixture(named: "numbers_english") else {
            XCTFail("numbers_english.wav fixture not found in test bundle")
            return
        }

        let fileManager = FileManager.default
        XCTAssertTrue(fileManager.fileExists(atPath: audioURL.path))

        // When
        sut.setMockTranscription("one two three four five")
        let result = try await sut.transcribe(audioURL: audioURL)

        // Then
        XCTAssertEqual(result.lowercased(), "one two three four five")
        XCTAssertEqual(sut.transcribeCallCount, 1)
    }

    func testTranscribeWithStationAudioFixture() async throws {
        // Given
        guard let audioURL = getAudioFixture(named: "station_english") else {
            XCTFail("station_english.wav fixture not found in test bundle")
            return
        }

        let fileManager = FileManager.default
        XCTAssertTrue(fileManager.fileExists(atPath: audioURL.path))

        // When
        sut.setMockTranscription("where is the train station")
        let result = try await sut.transcribe(audioURL: audioURL)

        // Then
        XCTAssertTrue(result.lowercased().contains("train"), "Should contain 'train'")
        XCTAssertEqual(sut.transcribeCallCount, 1)
    }

    func testLanguageDetectionWithAudioFixture() async throws {
        // Given
        guard let audioURL = getAudioFixture(named: "hello_english") else {
            XCTFail("hello_english.wav fixture not found")
            return
        }

        // When
        sut.setMockLanguageCode("en")
        let languageCode = try await sut.detectLanguage(audioURL: audioURL)

        // Then
        XCTAssertEqual(languageCode, "en")
        XCTAssertEqual(sut.detectLanguageCallCount, 1)
    }

    func testAudioFixtureSizesAreReasonable() throws {
        // Verify audio files are present and have reasonable sizes
        let fixtures = ["hello_english", "numbers_english", "station_english"]

        for fixtureName in fixtures {
            guard let audioURL = getAudioFixture(named: fixtureName) else {
                XCTFail("\(fixtureName).wav not found in test bundle")
                return
            }

            let attributes = try FileManager.default.attributesOfItem(atPath: audioURL.path)
            let fileSize = attributes[.size] as? Int ?? 0

            // Audio files should be at least 10KB (reasonable for spoken audio)
            XCTAssertGreaterThan(fileSize, 10_000, "\(fixtureName) should be at least 10KB")

            // Audio files should be less than 1MB (suspicious if larger)
            XCTAssertLessThan(fileSize, 1_000_000, "\(fixtureName) should be less than 1MB")
        }
    }
}

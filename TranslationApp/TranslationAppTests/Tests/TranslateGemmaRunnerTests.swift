//
//  TranslateGemmaRunnerTests.swift
//  TranslationAppTests
//
//  Unit tests for TranslateGemmaRunner translation.
//

import XCTest
@testable import TranslationApp

final class TranslateGemmaRunnerTests: XCTestCase {
    var sut: MockTranslateGemmaRunner!

    override func setUp() {
        super.setUp()
        sut = MockTranslateGemmaRunner()
    }

    override func tearDown() {
        sut.reset()
        super.tearDown()
    }

    // MARK: - Translation Tests

    func testTranslateReturnsConfiguredTranslation() async throws {
        // Given
        let sourceText = "Hello, how are you?"
        let expectedTranslation = "Hola, ¿cómo estás?"
        sut.setMockTranslation(expectedTranslation, for: sourceText)

        // When
        let result = try await sut.translate(
            text: sourceText,
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Then
        XCTAssertEqual(result, expectedTranslation)
        XCTAssertEqual(sut.translateCallCount, 1)
        XCTAssertEqual(sut.lastTranslatedText, sourceText)
        XCTAssertEqual(sut.lastSourceLanguage, "en")
        XCTAssertEqual(sut.lastTargetLanguage, "es")
    }

    func testTranslateThrowsConfiguredError() async throws {
        // Given
        let testError = NSError(domain: "test", code: 789)
        sut.translateError = testError

        // When/Then
        do {
            _ = try await sut.translate(
                text: "test",
                sourceLanguage: "en",
                targetLanguage: "es"
            )
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertEqual((error as NSError).code, 789)
        }
    }

    func testTranslateReturnsFailureWhenConfigured() async throws {
        // Given
        sut.shouldSucceed = false

        // When/Then
        do {
            _ = try await sut.translate(
                text: "test",
                sourceLanguage: "en",
                targetLanguage: "es"
            )
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertNotNil(error)
        }
    }

    func testTranslateReturnsFallbackForUnconfiguredText() async throws {
        // Given
        let sourceText = "Unconfigured text"

        // When
        let result = try await sut.translate(
            text: sourceText,
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Then
        XCTAssertTrue(result.contains("Mock translation"))
        XCTAssertTrue(result.contains(sourceText))
    }

    // MARK: - Token Streaming Tests

    func testTranslateCallsOnTokenCallback() async throws {
        // Given
        let sourceText = "Hi"
        let translation = "Hola"
        sut.setMockTranslation(translation, for: sourceText)
        var receivedTokens: [String] = []

        // When
        _ = try await sut.translate(
            text: sourceText,
            sourceLanguage: "en",
            targetLanguage: "es",
            onToken: { token in
                receivedTokens.append(token)
                return true
            }
        )

        // Then
        XCTAssertEqual(receivedTokens.joined(), translation)
    }

    func testTranslateStopsOnTokenCallbackReturnsFalse() async throws {
        // Given
        let sourceText = "Hello"
        let translation = "Hola"
        sut.setMockTranslation(translation, for: sourceText)
        var tokenCount = 0

        // When
        _ = try await sut.translate(
            text: sourceText,
            sourceLanguage: "en",
            targetLanguage: "es",
            onToken: { token in
                tokenCount += 1
                return tokenCount < 2  // Stop after first token
            }
        )

        // Then
        XCTAssertLessThanOrEqual(tokenCount, 2)
    }

    // MARK: - State Tracking Tests

    func testTracksMultipleTranslations() async throws {
        // When
        _ = try await sut.translate(text: "Hello", sourceLanguage: "en", targetLanguage: "es")
        _ = try await sut.translate(text: "Hi", sourceLanguage: "en", targetLanguage: "fr")
        _ = try await sut.translate(text: "Hey", sourceLanguage: "en", targetLanguage: "de")

        // Then
        XCTAssertEqual(sut.translateCallCount, 3)
        XCTAssertEqual(sut.lastTranslatedText, "Hey")
        XCTAssertEqual(sut.lastTargetLanguage, "de")
    }

    func testResetClearsState() async throws {
        // Given
        _ = try await sut.translate(text: "test", sourceLanguage: "en", targetLanguage: "es")
        XCTAssertEqual(sut.translateCallCount, 1)

        // When
        sut.reset()

        // Then
        XCTAssertEqual(sut.translateCallCount, 0)
        XCTAssertNil(sut.lastTranslatedText)
        XCTAssertNil(sut.lastSourceLanguage)
    }
}

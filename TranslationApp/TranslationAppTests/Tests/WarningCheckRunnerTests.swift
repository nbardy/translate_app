//
//  WarningCheckRunnerTests.swift
//  TranslationAppTests
//
//  Unit tests for WarningCheckRunner context warning detection.
//

import XCTest
@testable import TranslationApp

final class WarningCheckRunnerTests: XCTestCase {
    var sut: MockWarningCheckRunner!

    override func setUp() {
        super.setUp()
        sut = MockWarningCheckRunner()
    }

    override func tearDown() {
        sut.reset()
        super.tearDown()
    }

    // MARK: - OK Status Tests

    func testCheckReturnsOKStatus() async {
        // Given
        sut.setMockOK()

        // When
        let result = await sut.checkTranslation(
            sourceText: "Hello",
            translatedText: "Hola",
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Then
        if case .ok = result {
            XCTAssertTrue(true)
        } else {
            XCTFail("Expected .ok status")
        }
        XCTAssertEqual(sut.checkCallCount, 1)
    }

    // MARK: - Warning Status Tests

    func testCheckReturnsWarningWithExplanation() async {
        // Given
        let explanation = "This is an idiom meaning 'good luck'"
        sut.setMockWarning(explanation: explanation)

        // When
        let result = await sut.checkTranslation(
            sourceText: "Break a leg!",
            translatedText: "¡Rómpete una pierna!",
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Then
        if case .warning(let returnedExplanation) = result {
            XCTAssertEqual(returnedExplanation, explanation)
        } else {
            XCTFail("Expected .warning status")
        }
    }

    // MARK: - Failed Status Tests

    func testCheckReturnsFailedStatus() async {
        // Given
        sut.setMockFailed()

        // When
        let result = await sut.checkTranslation(
            sourceText: "test",
            translatedText: "test",
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Then
        if case .failed = result {
            XCTAssertTrue(true)
        } else {
            XCTFail("Expected .failed status")
        }
    }

    func testCheckReturnsFailedWhenErrorConfigured() async {
        // Given
        sut.checkError = NSError(domain: "test", code: 999)

        // When
        let result = await sut.checkTranslation(
            sourceText: "test",
            translatedText: "test",
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Then
        if case .failed = result {
            XCTAssertTrue(true)
        } else {
            XCTFail("Expected .failed status")
        }
    }

    // MARK: - Parameter Tracking Tests

    func testTracksSentParameters() async {
        // When
        _ = await sut.checkTranslation(
            sourceText: "Hello",
            translatedText: "Hola",
            sourceLanguage: "en",
            targetLanguage: "es"
        )

        // Then
        XCTAssertEqual(sut.lastSourceText, "Hello")
        XCTAssertEqual(sut.lastTranslatedText, "Hola")
        XCTAssertEqual(sut.lastSourceLanguage, "en")
        XCTAssertEqual(sut.lastTargetLanguage, "es")
    }

    // MARK: - Call Count Tests

    func testTracksMultipleCalls() async {
        // When
        _ = await sut.checkTranslation(
            sourceText: "test1",
            translatedText: "test1",
            sourceLanguage: "en",
            targetLanguage: "es"
        )
        _ = await sut.checkTranslation(
            sourceText: "test2",
            translatedText: "test2",
            sourceLanguage: "en",
            targetLanguage: "fr"
        )

        // Then
        XCTAssertEqual(sut.checkCallCount, 2)
        XCTAssertEqual(sut.lastSourceLanguage, "en")
        XCTAssertEqual(sut.lastTargetLanguage, "fr")
    }

    func testResetClearsState() async {
        // Given
        _ = await sut.checkTranslation(
            sourceText: "test",
            translatedText: "test",
            sourceLanguage: "en",
            targetLanguage: "es"
        )
        XCTAssertEqual(sut.checkCallCount, 1)

        // When
        sut.reset()

        // Then
        XCTAssertEqual(sut.checkCallCount, 0)
        XCTAssertNil(sut.lastSourceText)
        XCTAssertNil(sut.lastSourceLanguage)
    }
}

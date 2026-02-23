//
//  MockWarningCheckRunner.swift
//  TranslationAppTests
//
//  Mock implementation of WarningCheckRunner for testing.
//

import Foundation
@testable import TranslationApp

/// Mock WarningCheckRunner for unit testing.
///
/// Allows configurable warning responses for testing
/// without requiring actual LLM inference.
final class MockWarningCheckRunner {
    // MARK: - Configuration

    /// Warning status to return from checkTranslation()
    var mockWarningStatus: WarningCheckResult = .ok

    /// Error to throw from checkTranslation() if set
    var checkError: Error?

    /// Whether check should succeed
    var shouldSucceed = true

    // MARK: - Call tracking

    /// Count of checkTranslation() calls
    var checkCallCount = 0

    /// Last source text that was checked
    var lastSourceText: String?

    /// Last translated text that was checked
    var lastTranslatedText: String?

    /// Last source language used
    var lastSourceLanguage: String?

    /// Last target language used
    var lastTargetLanguage: String?

    // MARK: - Public Methods

    /// Reset all state to defaults
    func reset() {
        mockWarningStatus = .ok
        checkError = nil
        shouldSucceed = true
        checkCallCount = 0
        lastSourceText = nil
        lastTranslatedText = nil
        lastSourceLanguage = nil
        lastTargetLanguage = nil
    }

    /// Set mock warning status
    func setMockWarning(explanation: String) {
        mockWarningStatus = .warning(explanation: explanation)
    }

    /// Set mock status to OK
    func setMockOK() {
        mockWarningStatus = .ok
    }

    /// Set mock status to failed
    func setMockFailed() {
        mockWarningStatus = .failed
    }
}

// MARK: - Simulated checkTranslation() method

extension MockWarningCheckRunner {
    /// Simulate translation context warning check
    func checkTranslation(
        sourceText: String,
        translatedText: String,
        sourceLanguage: String,
        targetLanguage: String
    ) async -> WarningCheckResult {
        checkCallCount += 1
        lastSourceText = sourceText
        lastTranslatedText = translatedText
        lastSourceLanguage = sourceLanguage
        lastTargetLanguage = targetLanguage

        // If error configured, would normally throw but this
        // method doesn't throw, so we return failed instead
        if checkError != nil {
            return .failed
        }

        // If shouldn't succeed, return failed
        if !shouldSucceed {
            return .failed
        }

        return mockWarningStatus
    }
}

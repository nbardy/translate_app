//
//  MockTranslateGemmaRunner.swift
//  TranslationAppTests
//
//  Mock implementation of TranslateGemmaRunner for testing.
//

import Foundation
@testable import TranslationApp

/// Mock TranslateGemmaRunner for unit testing.
///
/// Allows configurable responses for translation testing without
/// requiring actual model loading.
final class MockTranslateGemmaRunner {
    // MARK: - Configuration

    /// Translations to return from translate()
    var mockTranslations: [String: String] = [:]

    /// Whether model is considered loaded
    var isModelLoaded = true

    /// Error to throw from translate() if set
    var translateError: Error?

    /// Whether translate() should succeed
    var shouldSucceed = true

    // MARK: - Call tracking

    /// Count of translate() calls
    var translateCallCount = 0

    /// Last text that was translated
    var lastTranslatedText: String?

    /// Last source language used
    var lastSourceLanguage: String?

    /// Last target language used
    var lastTargetLanguage: String?

    // MARK: - Public Methods

    /// Reset all state to defaults
    func reset() {
        mockTranslations.removeAll()
        isModelLoaded = true
        translateError = nil
        shouldSucceed = true
        translateCallCount = 0
        lastTranslatedText = nil
        lastSourceLanguage = nil
        lastTargetLanguage = nil
    }

    /// Configure a mock translation
    func setMockTranslation(_ translation: String, for text: String) {
        mockTranslations[text] = translation
    }

    /// Get a mock translation
    func getMockTranslation(_ text: String) -> String? {
        mockTranslations[text]
    }
}

// MARK: - Simulated translate() method

extension MockTranslateGemmaRunner {
    /// Simulate translation
    func translate(
        text: String,
        sourceLanguage: String,
        targetLanguage: String,
        onToken: ((String) -> Bool)? = nil
    ) async throws -> String {
        translateCallCount += 1
        lastTranslatedText = text
        lastSourceLanguage = sourceLanguage
        lastTargetLanguage = targetLanguage

        // If error configured, throw it
        if let error = translateError {
            throw error
        }

        // If shouldn't succeed, throw generic error
        if !shouldSucceed {
            throw NSError(domain: "MockTranslateGemmaRunner", code: -1, userInfo: nil)
        }

        // Return mock translation if configured
        if let mockedTranslation = getMockTranslation(text) {
            // Simulate token streaming if callback provided
            if let onToken = onToken {
                for char in mockedTranslation {
                    if !onToken(String(char)) {
                        break  // Caller requested stop
                    }
                    // Simulate small delay for token delivery
                    try await Task.sleep(nanoseconds: 1000)
                }
            }
            return mockedTranslation
        }

        // Default fallback
        return "[Mock translation for: \(text)]"
    }
}

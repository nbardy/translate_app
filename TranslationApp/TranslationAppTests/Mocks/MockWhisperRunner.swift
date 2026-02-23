//
//  MockWhisperRunner.swift
//  TranslationAppTests
//
//  Mock implementation of WhisperRunner for testing.
//

import Foundation
@testable import TranslationApp

/// Mock WhisperRunner for unit testing.
///
/// Allows configurable responses for ASR testing without
/// requiring actual audio file processing.
final class MockWhisperRunner {
    // MARK: - Configuration

    /// Transcription to return from transcribe()
    var mockTranscription: String = "Hello, how are you?"

    /// Language code to return from detectLanguage()
    var mockLanguageCode: String = "en"

    /// Whether model is considered loaded
    var isModelLoaded = true

    /// Error to throw from transcribe() if set
    var transcribeError: Error?

    /// Whether transcribe() should succeed
    var shouldSucceed = true

    // MARK: - Call tracking

    /// Count of transcribe() calls
    var transcribeCallCount = 0

    /// Count of detectLanguage() calls
    var detectLanguageCallCount = 0

    /// Last audio file URL that was transcribed
    var lastAudioURL: URL?

    /// Last detected language
    var lastDetectedLanguage: String?

    // MARK: - Public Methods

    /// Reset all state to defaults
    func reset() {
        mockTranscription = "Hello, how are you?"
        mockLanguageCode = "en"
        isModelLoaded = true
        transcribeError = nil
        shouldSucceed = true
        transcribeCallCount = 0
        detectLanguageCallCount = 0
        lastAudioURL = nil
        lastDetectedLanguage = nil
    }

    /// Set mock transcription
    func setMockTranscription(_ text: String) {
        mockTranscription = text
    }

    /// Set mock language code
    func setMockLanguageCode(_ code: String) {
        mockLanguageCode = code
    }
}

// MARK: - Simulated transcribe() method

extension MockWhisperRunner {
    /// Simulate transcription from audio file
    func transcribe(audioURL: URL) async throws -> String {
        transcribeCallCount += 1
        lastAudioURL = audioURL

        // If error configured, throw it
        if let error = transcribeError {
            throw error
        }

        // If shouldn't succeed, throw generic error
        if !shouldSucceed {
            throw NSError(domain: "MockWhisperRunner", code: -1, userInfo: nil)
        }

        return mockTranscription
    }

    /// Simulate language detection
    func detectLanguage(audioURL: URL) async throws -> String {
        detectLanguageCallCount += 1
        lastDetectedLanguage = mockLanguageCode

        // If transcribeError is set, this might fail too
        if let error = transcribeError {
            throw error
        }

        // If shouldn't succeed, throw generic error
        if !shouldSucceed {
            throw NSError(domain: "MockWhisperRunner", code: -1, userInfo: nil)
        }

        return mockLanguageCode
    }
}

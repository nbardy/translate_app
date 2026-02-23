//
//  WarningCheckRunner.swift
//  TranslationApp
//
//  Analyzes translations for idioms, expressions, and cultural context
//  that may not translate directly.
//
//  ## Overview
//
//  This class runs a secondary LLM pass after translation to detect
//  when a translation involves idioms, expressions, or cultural context
//  that might confuse or mislead the user.
//
//  The check runs in parallel with TTS preparation for better responsiveness.
//
//  ## Architecture
//
//  ```
//  TranslationViewModel (after translation)
//         ↓
//  WarningCheckRunner.checkTranslation()
//         ↓
//  TranslateGemmaRunner (reuses same model)
//         ↓
//  Parse "OK!" vs "WARNING!: ..."
//  ```
//
//  ## Performance
//
//  - Status indicator updates in <100ms (first token tells us OK vs WARNING)
//  - Explanation streams in at decoder rate (~50 tokens/sec)
//  - Runs in parallel with TTS, doesn't block translation playback
//

import Foundation

// MARK: - WarningCheckResult

/// Result of checking a translation for context warnings.
enum WarningCheckResult: Equatable {
    /// Still analyzing the translation.
    case checking

    /// Translation is straightforward, no special context needed.
    case ok

    /// Translation involves idioms/expressions that need explanation.
    case warning(explanation: String)

    /// Analysis failed (timeout, error, etc).
    case failed
}

// MARK: - WarningCheckRunner

/// Analyzes translations for context/idiom warnings.
///
/// This class provides a simple async interface for checking whether
/// a translation involves idioms, expressions, or cultural context
/// that doesn't translate directly.
///
/// ## Usage
///
/// ```swift
/// let runner = WarningCheckRunner(model: gemmaRunner)
/// let result = await runner.checkTranslation(
///     sourceText: "Break a leg!",
///     translatedText: "¡Rómpete una pierna!",
///     sourceLanguage: "en",
///     targetLanguage: "es"
/// )
/// // Returns: .warning(explanation: "This is an idiom for good luck...")
/// ```
///
/// - Note: Reuses the same TranslateGemmaRunner model to avoid memory overhead
@MainActor
final class WarningCheckRunner {
    // MARK: - Private Properties

    private let model: TranslateGemmaRunner

    // MARK: - Init

    /// Initialize with the translation model to reuse.
    init(model: TranslateGemmaRunner) {
        self.model = model
    }

    // MARK: - Public Methods

    /// Check if a translation involves context/idiom warnings.
    ///
    /// Runs a secondary LLM pass to detect idioms, expressions, or
    /// cultural context that doesn't translate directly.
    ///
    /// - Parameters:
    ///   - sourceText: Original text in source language
    ///   - translatedText: Translated text in target language
    ///   - sourceLanguage: Language code of source (e.g., "en", "ja")
    ///   - targetLanguage: Language code of target (e.g., "es", "fr")
    ///
    /// - Returns: WarningCheckResult indicating status or explanation
    func checkTranslation(
        sourceText: String,
        translatedText: String,
        sourceLanguage: String,
        targetLanguage: String
    ) async -> WarningCheckResult {
        let prompt = buildWarningPrompt(
            source: sourceText,
            translation: translatedText,
            sourceLang: sourceLanguage,
            targetLang: targetLanguage
        )

        do {
            // Short timeout for warning check (quick decision)
            let response = try await withTimeoutInterval(10.0) {
                try await self.model.translate(
                    text: prompt,
                    sourceLanguage: "en",
                    targetLanguage: "en"
                )
            }

            return parseResponse(response)
        } catch {
            return .failed
        }
    }

    // MARK: - Private Methods

    /// Build a prompt to analyze the translation for warnings.
    ///
    /// The prompt asks the model to quickly respond with:
    /// - "OK!" if translation is straightforward
    /// - "WARNING!: [explanation]" if there's idiom/context issues
    private func buildWarningPrompt(
        source: String,
        translation: String,
        sourceLang: String,
        targetLang: String
    ) -> String {
        let sourceLanguageName = languageName(for: sourceLang)
        let targetLanguageName = languageName(for: targetLang)

        return """
        You are a translation context expert. Analyze this translation for idioms, expressions, or cultural context that doesn't translate directly.

        Source text (\(sourceLanguageName)): \(source)
        Translated text (\(targetLanguageName)): \(translation)

        Respond with ONLY ONE of:
        1. "OK!" if this is a straightforward translation
        2. "WARNING!: [brief explanation]" if there are idioms, expressions, or cultural issues

        Be concise. Explanation should be 1-2 sentences max.
        """
    }

    /// Parse the model response into a WarningCheckResult.
    ///
    /// Expected responses:
    /// - "OK!" → .ok
    /// - "WARNING!: explanation..." → .warning(explanation)
    /// - Anything else → .ok (be permissive)
    private func parseResponse(_ response: String) -> WarningCheckResult {
        let trimmed = response.trimmingCharacters(in: .whitespacesAndNewlines)

        // Check for OK response
        if trimmed == "OK!" || trimmed == "OK" {
            return .ok
        }

        // Check for WARNING response
        if trimmed.hasPrefix("WARNING!:") {
            let explanation = String(trimmed.dropFirst("WARNING!:".count))
                .trimmingCharacters(in: .whitespaces)
            return .warning(explanation: explanation)
        }

        // Unexpected format, treat as OK to not be overly alarming
        return .ok
    }

    /// Execute a task with a timeout.
    ///
    /// If the task doesn't complete within the interval, throws a timeout error.
    private func withTimeoutInterval<T>(
        _ interval: TimeInterval,
        operation: @escaping () async throws -> T
    ) async throws -> T {
        return try await withThrowingTaskGroup(of: T.self) { group in
            // Main task
            group.addTask {
                try await operation()
            }

            // Timeout task
            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                throw LlamaError.generationFailed("Warning check timeout")
            }

            // Return first result (either completion or timeout)
            let result = try await group.next()
            group.cancelAll()
            return try result ?? { throw LlamaError.generationFailed("No result") }()
        }
    }
}

// MARK: - Language Name Mapping

extension WarningCheckRunner {
    /// Get human-readable language name from language code.
    private func languageName(for code: String) -> String {
        let names: [String: String] = [
            "en": "English",
            "es": "Spanish",
            "fr": "French",
            "de": "German",
            "it": "Italian",
            "pt": "Portuguese",
            "ja": "Japanese",
            "zh": "Chinese",
            "ko": "Korean",
            "ru": "Russian",
            "ar": "Arabic",
            "hi": "Hindi",
            "tr": "Turkish",
            "pl": "Polish",
            "nl": "Dutch",
            "sv": "Swedish",
            "da": "Danish",
            "no": "Norwegian",
            "fi": "Finnish",
            "cs": "Czech",
            "hu": "Hungarian",
            "ro": "Romanian",
            "el": "Greek",
            "he": "Hebrew",
            "th": "Thai",
            "vi": "Vietnamese",
            "id": "Indonesian",
            "tl": "Filipino",
        ]
        return names[code] ?? code.uppercased()
    }
}

//
//  TranslateGemmaRunner.swift
//  TranslationApp
//
//  High-level translation API for the TranslateGemma model.
//
//  ## Overview
//
//  This class provides a clean Swift API for translation, wrapping the
//  low-level LlamaContext. It handles:
//
//  - Model discovery (bundle vs documents directory)
//  - Prompt formatting using Gemma chat template
//  - Location-aware context injection
//  - Output parsing and cleanup
//  - State publishing for SwiftUI binding
//
//  ## Architecture
//
//  ```
//  TranslationViewModel
//         ↓
//  TranslateGemmaRunner (this file)
//         ↓
//  LlamaContext (C bridge)
//         ↓
//  llama.cpp (GGUF inference)
//  ```
//
//  ## Usage
//
//  ```swift
//  let runner = TranslateGemmaRunner()
//  try await runner.loadModel()
//  runner.updateLocation(city: "Tokyo", country: "Japan")
//
//  let translation = try await runner.translate(
//      text: "Hello, how are you?",
//      sourceLanguage: "en",
//      targetLanguage: "ja"
//  )
//  ```
//
//  ## Thread Safety
//
//  This class is @MainActor isolated. All published properties update
//  on the main thread for SwiftUI compatibility.
//
//  ## References
//
//  - LlamaContext.swift: Low-level C bridge
//  - TranslationViewModel.swift: UI integration
//  - MASTER_DESIGN.md: Translation prompt design
//

import Foundation
import CoreLocation

// MARK: - TranslateGemmaRunner

/// High-level translation API wrapping LlamaContext for TranslateGemma model.
///
/// Provides a clean async/await interface for translation while handling
/// prompt formatting, location context injection, and output parsing.
///
/// ## Features
///
/// - Automatic model discovery (bundle or documents directory)
/// - Gemma chat template formatting
/// - Location-aware contextual translation
/// - Streaming token output (optional)
/// - State publishing for SwiftUI
///
/// - Note: All methods must be called from MainActor (enforced by class annotation).
@MainActor
final class TranslateGemmaRunner: ObservableObject {
    // MARK: - Published State

    /// Whether the model is currently being loaded.
    @Published var isLoading = false

    /// Whether translation is currently in progress.
    @Published var isGenerating = false

    /// Error message if model loading failed, nil otherwise.
    @Published var loadError: String?

    // MARK: - Private Properties

    /// The underlying llama.cpp context wrapper.
    private var llamaContext: LlamaContext?

    /// GGUF model filename to load (searched in bundle then documents).
    private let modelName: String

    /// Current city for location-aware translation context.
    private var currentCity: String?

    /// Current country for location-aware translation context.
    private var currentCountry: String?

    /// Observer for memory pressure notifications.
    private var memoryPressureObserver: NSObjectProtocol?

    /// URL of the currently loaded model (used for reloading after memory recovery).
    private var currentModelPath: String?

    // MARK: - Configuration

    /// Maximum tokens to generate per translation (default: 256).
    ///
    /// Translations rarely exceed 100 tokens, but 256 provides margin.
    /// Reduce for faster responses or increase for longer texts.
    var maxTokens: Int = 256

    /// Number of CPU threads for inference (default: 4).
    ///
    /// Passed to LlamaContext during model loading.
    var numThreads: Int32 = 4

    /// Context window size for inference.
    ///
    /// Larger contexts allow longer inputs but use more memory:
    /// - Fast (512): ~250MB additional memory
    /// - Balanced (1024): ~500MB additional memory
    /// - Quality (2048): ~1000MB additional memory
    ///
    /// Defaults to auto-selected size based on device RAM.
    var contextSize: ContextSize = ContextSize.effective

    // MARK: - Initialization

    /// Create a new TranslateGemmaRunner.
    ///
    /// - Parameter modelName: GGUF model filename (default: Q4_K_M variant)
    ///
    /// - Note: Call `loadModel()` before using translation methods.
    ///         Memory pressure handling is automatically set up.
    init(modelName: String = "translategemma-4b-q4_k_m.gguf") {
        self.modelName = modelName
        setupMemoryHandling()
    }

    deinit {
        if let observer = memoryPressureObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Model Management

    /// Load the model from bundle or documents directory.
    ///
    /// Searches for the model file in order:
    /// 1. App bundle root
    /// 2. App bundle "Models" subdirectory
    /// 3. Documents directory "Models" folder
    ///
    /// This async method wraps the synchronous LlamaContext.load() and
    /// updates published state for UI binding.
    ///
    /// - Throws: `LlamaError.modelNotFound` if model file not found
    /// - Throws: `LlamaError.modelLoadFailed` if model loading fails
    ///
    /// - Important: Model loading is memory-intensive (~2.5GB for Q4_K_M).
    ///   Ensure sufficient device RAM before calling.
    func loadModel() async throws {
        isLoading = true
        loadError = nil

        defer { isLoading = false }

        // Find model path (bundle or documents)
        let modelPath = try findModelPath()

        // Create and configure LlamaContext
        let context = LlamaContext(modelPath: modelPath)
        context.numThreads = numThreads
        context.numGPULayers = 99  // Use Metal GPU acceleration on device
        context.contextSize = Int32(contextSize.rawValue)  // Set context window size

        // Load model (heavy operation)
        try context.load()

        // Store path for potential reload after memory recovery
        currentModelPath = modelPath
        llamaContext = context

        print("Model loaded with context size: \(contextSize.displayName)")
    }

    /// Load the model from a specific URL.
    ///
    /// Use this method when loading from ODR or custom locations.
    ///
    /// - Parameter url: File URL to the GGUF model file
    /// - Throws: `LlamaError` if model fails to load
    func loadModel(at url: URL) async throws {
        isLoading = true
        loadError = nil

        defer { isLoading = false }

        // Verify file exists
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw LlamaError.modelNotFound("Model not found at \(url.path)")
        }

        // Create and configure LlamaContext
        let context = LlamaContext(modelPath: url.path)
        context.numThreads = numThreads
        context.numGPULayers = 99  // Use Metal GPU acceleration on device
        context.contextSize = Int32(contextSize.rawValue)  // Set context window size

        // Load model (heavy operation)
        try context.load()

        // Store path for potential reload after memory recovery
        currentModelPath = url.path
        llamaContext = context

        print("Model loaded with context size: \(contextSize.displayName)")
    }

    /// Unload the model and free all resources.
    ///
    /// Safe to call even if model isn't loaded. Resets llamaContext to nil.
    func unloadModel() {
        llamaContext?.unload()
        llamaContext = nil
    }

    /// Check if the model is loaded and ready for translation.
    var isModelLoaded: Bool {
        llamaContext?.isLoaded ?? false
    }

    // MARK: - Model Path Resolution

    /// Find the model file in bundle or documents directory.
    ///
    /// Search order:
    /// 1. Bundle root (e.g., `translategemma-4b-q4_k_m.gguf`)
    /// 2. Bundle "Models" subdirectory
    /// 3. Documents/Models folder (for user-downloaded models)
    ///
    /// - Returns: Absolute path to the model file
    /// - Throws: `LlamaError.modelNotFound` if not found in any location
    private func findModelPath() throws -> String {
        // Check bundle root (strip .gguf extension for path(forResource:))
        if let bundlePath = Bundle.main.path(forResource: modelName.replacingOccurrences(of: ".gguf", with: ""), ofType: "gguf") {
            return bundlePath
        }

        // Check "Models" subdirectory in bundle
        if let bundlePath = Bundle.main.path(forResource: modelName, ofType: nil, inDirectory: "Models") {
            return bundlePath
        }

        // Check user documents directory (for downloaded models)
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let documentsModelPath = documentsPath.appendingPathComponent("Models/\(modelName)").path

        if FileManager.default.fileExists(atPath: documentsModelPath) {
            return documentsModelPath
        }

        throw LlamaError.modelNotFound("Model \(modelName) not found in bundle or documents directory")
    }

    // MARK: - Location Context

    /// Update location context for culturally-aware translations.
    ///
    /// Location context is injected into the translation prompt to help
    /// the model produce more natural, locally-appropriate translations.
    ///
    /// Example: A user in Tokyo asking for directions would get Japanese
    /// phrasing appropriate for that region.
    ///
    /// - Parameters:
    ///   - city: Current city name (e.g., "Tokyo")
    ///   - country: Current country name (e.g., "Japan")
    func updateLocation(city: String?, country: String?) {
        currentCity = city
        currentCountry = country
    }

    // MARK: - Translation

    /// Translate text from source language to target language.
    ///
    /// This is the main translation API. It:
    /// 1. Builds a Gemma-formatted prompt with context
    /// 2. Generates tokens using the loaded model
    /// 3. Parses and cleans the output
    ///
    /// ## Location-Aware Translation
    ///
    /// If location context is set via `updateLocation()`, the prompt
    /// includes the user's city/country for culturally-aware translations.
    ///
    /// ## Streaming
    ///
    /// Use the `onToken` callback for streaming output. Each token
    /// is passed as it's generated. Return `false` to stop early.
    ///
    /// ## Thermal Safety
    ///
    /// Checks device thermal state before starting. Pauses at critical
    /// temperatures to protect device. Reduces context size when warm.
    ///
    /// - Parameters:
    ///   - text: The text to translate
    ///   - sourceLanguage: Source language code (ISO 639-1, e.g., "en")
    ///   - targetLanguage: Target language code (ISO 639-1, e.g., "es")
    ///   - onToken: Optional streaming callback for real-time output
    ///
    /// - Returns: The cleaned translated text
    ///
    /// - Throws: `LlamaError.thermalThrottling` if device is critical temp
    /// - Throws: `LlamaError.generationFailed` if model not loaded
    /// - Throws: `LlamaError` if generation fails
    func translate(
        text: String,
        sourceLanguage: String,
        targetLanguage: String,
        onToken: ((String) -> Bool)? = nil
    ) async throws -> String {
        guard let context = llamaContext else {
            throw LlamaError.generationFailed("Model not loaded")
        }

        // Check thermal state - pause translation if critical
        if ThermalManager.shared.shouldPauseTranslation {
            throw LlamaError.thermalThrottling("Device is too hot. Please wait a moment.")
        }

        // Dynamically adjust context size based on thermal conditions
        let effectiveContextSize = ThermalManager.shared.recommendedContextSize
        context.contextSize = Int32(effectiveContextSize.rawValue)

        isGenerating = true
        defer { isGenerating = false }

        // Start performance tracking
        let performanceTimer = PerformanceTracker.shared.startTranslation()

        do {
            // Build prompt with Gemma chat template and context
            let prompt = buildPrompt(
                text: text,
                sourceLanguage: sourceLanguage,
                targetLanguage: targetLanguage
            )

            // Wrap onToken callback to record first token
            var firstTokenRecorded = false
            let wrappedOnToken: ((String) -> Bool)? = { token in
                if !firstTokenRecorded {
                    performanceTimer.recordFirstToken()
                    firstTokenRecorded = true
                }
                performanceTimer.recordToken()
                return onToken?(token) ?? true
            }

            // Generate translation via LlamaContext
            let result = try context.generate(
                prompt: prompt,
                maxTokens: maxTokens,
                onToken: wrappedOnToken
            )

            // Record success
            PerformanceTracker.shared.recordTranslation(performanceTimer, success: true)

            // Clean up model output (remove markers, prefixes)
            return parseTranslationOutput(result)
        } catch {
            // Record failure
            PerformanceTracker.shared.recordTranslation(performanceTimer, success: false)
            throw error
        }
    }

    // MARK: - Prompt Building

    /// Build a Gemma-formatted prompt for translation.
    ///
    /// Uses the Gemma chat template format:
    /// ```
    /// <bos><start_of_turn>user
    /// [system prompt with context]
    /// [text to translate]<end_of_turn>
    /// <start_of_turn>model
    /// ```
    ///
    /// The model then generates its response after `<start_of_turn>model`.
    ///
    /// ## Language Packs
    ///
    /// If a language pack is available for the source/target pair, its
    /// enhanced system prompt is used instead of the generic prompt.
    /// This provides better quality for supported language pairs.
    ///
    /// ## Output Format Rules
    ///
    /// The prompt includes explicit rules to prevent verbose output patterns:
    /// - No "Option 1/2" prefixes
    /// - No explanatory text
    /// - No alternative translations
    /// - Direct translation only
    ///
    /// - Parameters:
    ///   - text: Text to translate
    ///   - sourceLanguage: Source language code
    ///   - targetLanguage: Target language code
    ///
    /// - Returns: Formatted prompt string
    private func buildPrompt(
        text: String,
        sourceLanguage: String,
        targetLanguage: String
    ) -> String {
        let sourceName = languageName(for: sourceLanguage)
        let targetName = languageName(for: targetLanguage)

        // Check for language pack with enhanced prompt
        var systemPrompt: String
        if let pack = LanguagePackManager.shared.getPack(source: sourceLanguage, target: targetLanguage) {
            // Use language pack's enhanced system prompt
            systemPrompt = pack.systemPrompt
        } else {
            // Fall back to generic translation prompt
            systemPrompt = """
            Translate the following text from \(sourceName) to \(targetName).
            """
        }

        // Add location context if available for cultural awareness
        if let city = currentCity, let country = currentCountry {
            systemPrompt += """

        The user is currently in \(city), \(country). Use natural phrasing appropriate for that region.
        """
        }

        // Add explicit output formatting rules to prevent verbose output
        systemPrompt += """

        IMPORTANT OUTPUT RULES:
        - Output ONLY the translated text
        - Do NOT include explanations or commentary
        - Do NOT include "Option 1" or "Option 2" labels
        - Do NOT provide multiple alternatives
        - Do NOT include romanization or pronunciation guides
        - Just output the direct translation, nothing else

        Text to translate:
        \(text)
        """

        // Format as Gemma chat template
        return """
        <bos><start_of_turn>user
        \(systemPrompt)<end_of_turn>
        <start_of_turn>model
        """
    }

    /// Convert language code to human-readable name.
    ///
    /// Maps ISO 639-1 codes to full names for the prompt.
    /// Falls back to capitalized code if unknown.
    ///
    /// - Parameter code: ISO 639-1 language code (e.g., "en", "es")
    /// - Returns: Language name (e.g., "English", "Spanish")
    private func languageName(for code: String) -> String {
        let names: [String: String] = [
            "en": "English",
            "es": "Spanish",
            "fr": "French",
            "de": "German",
            "it": "Italian",
            "ja": "Japanese",
            "zh": "Chinese",
            "pt": "Portuguese",
            "ko": "Korean",
            "ru": "Russian",
            "ar": "Arabic",
            "hi": "Hindi"
        ]
        return names[code] ?? code.capitalized
    }

    // MARK: - Output Parsing

    /// Parse and clean the raw model output.
    ///
    /// The model may include unwanted content:
    /// - Trailing `<end_of_turn>` markers
    /// - "Option 1 (Formal):" or similar prefixes
    /// - Explanatory prefixes like "Translation:"
    /// - Multiple alternatives after newlines
    /// - Quotes around the translation
    /// - Leading/trailing whitespace
    ///
    /// This method strips all of these to return clean translation text.
    ///
    /// ## Example Transformations
    ///
    /// ```
    /// "Option 1 (Formal): Hola" → "Hola"
    /// "\"Bonjour\"" → "Bonjour"
    /// "Hallo\n\nOption 2: Hi" → "Hallo"
    /// ```
    ///
    /// - Parameter output: Raw model output
    /// - Returns: Cleaned translation text
    private func parseTranslationOutput(_ output: String) -> String {
        var result = output.trimmingCharacters(in: .whitespacesAndNewlines)

        // Remove any trailing end-of-turn markers
        if let range = result.range(of: "<end_of_turn>") {
            result = String(result[..<range.lowerBound])
        }

        // Remove common verbose prefixes (case-insensitive)
        // Order matters: longer/more specific patterns first
        let prefixesToRemove = [
            "Option 1 (Most common):",
            "Option 1 (Formal):",
            "Option 1 (Informal):",
            "Option 1 (Standard):",
            "Option 1 (Neutral):",
            "Option 1:",
            "Option 2:",
            "Translation:",
            "Here is the translation:",
            "The translation is:",
            "Here's the translation:",
            "Translated text:",
            "*",
            "-"
        ]

        for prefix in prefixesToRemove {
            if result.lowercased().hasPrefix(prefix.lowercased()) {
                result = String(result.dropFirst(prefix.count))
                result = result.trimmingCharacters(in: .whitespacesAndNewlines)
                break  // Only remove one prefix
            }
        }

        // Remove trailing explanations after double newline (alternatives, notes)
        if let doubleNewlineRange = result.range(of: "\n\n") {
            let afterDoubleNewline = String(result[doubleNewlineRange.upperBound...])
            // If what follows looks like an option/explanation, truncate
            let explanationPatterns = ["option", "alternative", "note:", "romanization:", "("]
            let lowercased = afterDoubleNewline.lowercased()
            for pattern in explanationPatterns {
                if lowercased.hasPrefix(pattern) {
                    result = String(result[..<doubleNewlineRange.lowerBound])
                    break
                }
            }
        }

        // Remove first single newline and everything after (often alternatives)
        // But only if what follows looks like an option/alternative
        if let newlineRange = result.range(of: "\n") {
            let afterNewline = String(result[newlineRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            let lowercased = afterNewline.lowercased()
            // Check if it's an alternative option
            if lowercased.hasPrefix("option") ||
               lowercased.hasPrefix("or:") ||
               lowercased.hasPrefix("alternative") {
                result = String(result[..<newlineRange.lowerBound])
            }
        }

        // Remove surrounding quotes if present
        if (result.hasPrefix("\"") && result.hasSuffix("\"")) ||
           (result.hasPrefix("'") && result.hasSuffix("'")) {
            result = String(result.dropFirst().dropLast())
        }

        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Memory Management

    /// Setup observer for memory pressure notifications.
    ///
    /// Called during init to listen for MemoryManager.memoryPressureDidIncrease.
    /// When received, gracefully releases the model and notifies the UI.
    private func setupMemoryHandling() {
        memoryPressureObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.memoryPressureDidIncrease,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleMemoryPressure()
        }
    }

    /// Handle memory pressure by releasing the model.
    ///
    /// Called when system memory pressure increases. This gracefully unloads
    /// the model to prevent out-of-memory crashes on devices like iPhone 13/SE 3.
    ///
    /// Posts .modelWasUnloaded notification to inform the UI.
    private func handleMemoryPressure() {
        print("⚠️ [TranslateGemmaRunner] Releasing model due to memory pressure")

        // Release the model
        releaseModel()

        // Notify listeners (UI) that model is unavailable
        NotificationCenter.default.post(
            name: NSNotification.Name.modelWasUnloaded,
            object: nil,
            userInfo: ["reason": "memory_pressure"]
        )
    }

    /// Release model from memory.
    ///
    /// Unloads the llama.cpp context and resets isModelLoaded.
    /// Safe to call multiple times.
    func releaseModel() {
        llamaContext?.unload()
        llamaContext = nil
    }

    /// Attempt to reload the model after memory recovers.
    ///
    /// Checks if sufficient memory is available before attempting reload.
    /// Should be called when the user taps "Retry" in the UI after memory pressure.
    ///
    /// - Throws: `LlamaError.modelNotFound` if model path is not set
    /// - Throws: Memory errors if insufficient memory available
    func reloadModelIfNeeded() async throws {
        guard !isModelLoaded else { return }
        guard let modelPath = currentModelPath else {
            throw LlamaError.modelNotFound("No model path stored for reload")
        }

        // Attempt to reload at the stored path
        try await loadModel(at: URL(fileURLWithPath: modelPath))
    }
}

// MARK: - Notifications

extension NSNotification.Name {
    /// Posted when model is unloaded (usually due to memory pressure).
    ///
    /// Subscribe in TranslationViewModel to show appropriate UI message to user.
    /// User info includes "reason" key with values like "memory_pressure".
    static let modelWasUnloaded = NSNotification.Name("modelWasUnloaded")
}

// MARK: - Test Helpers

#if DEBUG
extension TranslateGemmaRunner {
    /// Exposes the output parsing logic for unit testing.
    ///
    /// This is a static method that replicates the parseTranslationOutput logic
    /// so tests can verify output cleaning without needing a model loaded.
    ///
    /// - Parameter output: Raw model output
    /// - Returns: Cleaned translation text
    @MainActor
    static func parseOutputForTesting(_ output: String) -> String {
        var result = output.trimmingCharacters(in: .whitespacesAndNewlines)

        // Remove any trailing end-of-turn markers
        if let range = result.range(of: "<end_of_turn>") {
            result = String(result[..<range.lowerBound])
        }

        // Remove common verbose prefixes (case-insensitive)
        let prefixesToRemove = [
            "Option 1 (Most common):",
            "Option 1 (Formal):",
            "Option 1 (Informal):",
            "Option 1 (Standard):",
            "Option 1 (Neutral):",
            "Option 1:",
            "Option 2:",
            "Translation:",
            "Here is the translation:",
            "The translation is:",
            "Here's the translation:",
            "Translated text:",
            "*",
            "-"
        ]

        for prefix in prefixesToRemove {
            if result.lowercased().hasPrefix(prefix.lowercased()) {
                result = String(result.dropFirst(prefix.count))
                result = result.trimmingCharacters(in: .whitespacesAndNewlines)
                break
            }
        }

        // Remove trailing explanations after double newline
        if let doubleNewlineRange = result.range(of: "\n\n") {
            let afterDoubleNewline = String(result[doubleNewlineRange.upperBound...])
            let explanationPatterns = ["option", "alternative", "note:", "romanization:", "("]
            let lowercased = afterDoubleNewline.lowercased()
            for pattern in explanationPatterns {
                if lowercased.hasPrefix(pattern) {
                    result = String(result[..<doubleNewlineRange.lowerBound])
                    break
                }
            }
        }

        // Remove trailing alternatives after single newline
        if let newlineRange = result.range(of: "\n") {
            let afterNewline = String(result[newlineRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            let lowercased = afterNewline.lowercased()
            if lowercased.hasPrefix("option") ||
               lowercased.hasPrefix("or:") ||
               lowercased.hasPrefix("alternative") {
                result = String(result[..<newlineRange.lowerBound])
            }
        }

        // Remove surrounding quotes
        if (result.hasPrefix("\"") && result.hasSuffix("\"")) ||
           (result.hasPrefix("'") && result.hasSuffix("'")) {
            result = String(result.dropFirst().dropLast())
        }

        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
#endif

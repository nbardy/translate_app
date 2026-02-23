//
//  TranslationViewModel.swift
//  TranslationApp
//
//  Main view model coordinating the translation app user flow.
//
//  ## Overview
//
//  This view model orchestrates the entire translation flow:
//  1. Speech recording via AVAudioRecorder
//  2. Speech-to-text via WhisperRunner
//  3. Translation via TranslateGemmaRunner
//  4. Text-to-speech via AVSpeechSynthesizer
//  5. Location context via LocationService
//
//  ## Architecture
//
//  ```
//  ContentView (SwiftUI)
//       ↓
//  TranslationViewModel (this file)
//       ├── ModelResourceManager (ODR model management)
//       ├── WhisperRunner (ASR)
//       ├── TranslateGemmaRunner (translation)
//       ├── LocationService (context)
//       └── AVSpeechSynthesizer (TTS)
//  ```
//
//  ## State Management
//
//  All published properties are @MainActor isolated for safe SwiftUI binding.
//  State updates trigger UI refreshes automatically via @Published.
//
//  Key states:
//  - `isRecording`: Audio capture active
//  - `isTranslating`: Model inference in progress
//  - `isShowingResults`: Translation complete, showing result card
//
//  ## Thread Safety
//
//  - All UI state is @MainActor
//  - Model inference runs on background threads via Task.detached
//  - Combine pipelines use .receive(on: DispatchQueue.main)
//
//  ## Fallback Behavior
//
//  If models fail to load, the app provides placeholder translations
//  for UI testing. Check `isTranslationAvailable` and `isSpeechRecognitionAvailable`
//  to know which features are active.
//
//  ## References
//
//  - ContentView.swift: Main UI
//  - TranslateGemmaRunner.swift: Translation inference
//  - WhisperRunner.swift: Speech recognition
//  - LocationService.swift: Geolocation context
//

import SwiftUI
import Combine
import AVFoundation

// MARK: - TranslationViewModel

/// Main view model for the translation app.
///
/// Coordinates the complete translation workflow: speech capture,
/// transcription, translation, and text-to-speech playback.
///
/// ## Initialization
///
/// On init, the view model automatically:
/// - Sets up the audio session for recording and playback
/// - Begins loading the TranslateGemma model (~2.3GB)
/// - Begins loading the Whisper model (~150MB)
/// - Requests location permission and starts location updates
///
/// ## Usage
///
/// ```swift
/// @StateObject var viewModel = TranslationViewModel()
///
/// Button("Record") {
///     viewModel.toggleRecording()
/// }
///
/// Text(viewModel.translatedText)
/// ```
///
/// - Note: This class is @MainActor isolated. All property access is thread-safe.
@MainActor
class TranslationViewModel: ObservableObject {
    // MARK: - Published State

    /// Currently recording speech input
    @Published var isRecording = false

    /// Audio level during recording (0.0 to 1.0) for waveform visualization
    @Published var audioLevel: CGFloat = 0.0

    /// Showing translation results
    @Published var isShowingResults = false

    /// The user's spoken input text
    @Published var inputText = ""

    /// The translated output text
    @Published var translatedText = ""

    /// Translation context warning status (idioms, cultural context, etc)
    @Published var warningStatus: WarningCheckResult = .checking

    /// Selected target language for translation
    @Published var targetLanguage: Language = .spanish

    /// Detected source language
    @Published var sourceLanguage: Language = .english

    /// Translation history (persisted to UserDefaults)
    @Published var translationHistory: [TranslationHistoryItem] = [] {
        didSet {
            saveHistory()
        }
    }

    // MARK: - History Persistence Constants

    /// UserDefaults key for history storage.
    private static let historyStorageKey = "translationHistory"

    /// Maximum number of history items to retain.
    private static let maxHistoryItems = 50

    /// Show language selection sheet
    @Published var showLanguageSelection = false

    /// Show history sheet
    @Published var showHistory = false

    /// Show first launch view for model download
    @Published var showFirstLaunch = false

    /// Current location context for translations
    @Published var currentCity: String?
    @Published var currentCountry: String?

    /// Model resource manager for ODR handling
    @Published var resourceManager = ModelResourceManager()

    /// Device thermal state
    @Published var deviceThermalState: ProcessInfo.ThermalState = .nominal

    /// Languages to display in rotating text
    var displayLanguages: [Language] {
        // Prioritize target language, then common languages
        var languages = [targetLanguage]
        for lang in [Language.english, .spanish, .french, .japanese, .german, .chinese] {
            if lang.code != targetLanguage.code && !languages.contains(lang) {
                languages.append(lang)
            }
            if languages.count >= 6 { break }
        }
        return languages
    }

    // MARK: - Private Properties

    private let speechSynthesizer = AVSpeechSynthesizer()
    private let locationService = LocationService()
    private var cancellables = Set<AnyCancellable>()

    /// TranslateGemma runner for real translations
    private var translationRunner: TranslateGemmaRunner?

    /// Warning check runner for context/idiom detection
    private var warningCheckRunner: WarningCheckRunner?

    /// Whisper runner for speech recognition
    private let whisperRunner = WhisperRunner()

    /// Audio recorder for capturing speech
    private var audioRecorder: AVAudioRecorder?
    private var recordingURL: URL?

    /// Timer for updating audio level during recording
    private var levelMeteringTimer: Timer?

    /// Track model loading state
    @Published var isModelLoading = false
    @Published var modelLoadError: String?
    @Published var isTranslating = false
    @Published var isWhisperLoaded = false
    @Published var whisperLoadError: String?

    // MARK: - Error State

    /// Current error to display in the UI.
    ///
    /// Set via `showError(_:autoDismiss:)`. Auto-dismisses after the
    /// specified duration unless dismissed manually.
    @Published var currentError: AppError?

    /// Timer for auto-dismissing errors.
    private var errorDismissTask: Task<Void, Never>?

    /// Retry manager for automatic retry with exponential backoff.
    private let retryManager = RetryManager()

    /// Whether an automatic retry is in progress.
    @Published var isRetrying = false

    /// Current retry attempt string (e.g., "2/3") for UI display.
    @Published var retryAttemptString: String?

    // MARK: - Initialization

    init() {
        setupAudioSession()
        setupLocationObservers()
        setupMemoryObservers()
        setupThermalObservers()
        setupWidgetObservers()
        initializeLocation()
        loadHistory()  // Load persisted history
        syncTargetLanguageToWidget()  // Sync initial language to widget
        checkModelAvailabilityAndInitialize()
    }

    /// Check model availability via ODR and initialize runners
    private func checkModelAvailabilityAndInitialize() {
        // Check if models are available
        resourceManager.checkModelAvailability()

        // Always initialize Whisper (bundled)
        initializeWhisperRunner()

        // Check if translation model needs download
        Task {
            // Wait a moment for ODR check to complete
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s

            if resourceManager.translationModelAvailable {
                // Model cached, load it
                initializeTranslationRunner()
            } else {
                // Show first-launch view to prompt download
                showFirstLaunch = true
            }
        }
    }

    /// Called when user completes first launch flow (downloaded or skipped)
    func completeFirstLaunch() {
        showFirstLaunch = false

        // If model was downloaded, initialize the runner
        if resourceManager.translationModelAvailable {
            initializeTranslationRunner()
        }
    }

    // MARK: - Model Initialization

    /// Initialize the TranslateGemma runner and load the model
    private func initializeTranslationRunner() {
        Task {
            isModelLoading = true
            modelLoadError = nil

            // Check if model is available via resource manager
            guard resourceManager.translationModelAvailable,
                  let modelURL = resourceManager.translationModelURL else {
                print("Translation model not available - waiting for ODR download")
                isModelLoading = false
                return
            }

            do {
                let runner = TranslateGemmaRunner()
                try await runner.loadModel(at: modelURL)

                // Update runner with current location context
                runner.updateLocation(city: currentCity, country: currentCountry)

                translationRunner = runner
                warningCheckRunner = WarningCheckRunner(model: runner)
                print("TranslateGemma model loaded successfully from: \(modelURL.path)")
            } catch {
                print("Failed to load TranslateGemma model: \(error)")
                modelLoadError = error.localizedDescription
                // Model loading is optional - app can still work with placeholders
            }

            isModelLoading = false
        }
    }

    /// Initialize the Whisper runner for speech recognition
    private func initializeWhisperRunner() {
        Task {
            do {
                try await whisperRunner.loadModel()
                isWhisperLoaded = true
                print("Whisper model loaded successfully")
            } catch {
                print("Failed to load Whisper model: \(error)")
                whisperLoadError = error.localizedDescription
                // Whisper loading is optional - app can still work with manual text input
            }
        }
    }

    /// Check if real translation is available
    var isTranslationAvailable: Bool {
        translationRunner?.isModelLoaded ?? false
    }

    /// Check if speech recognition is available
    var isSpeechRecognitionAvailable: Bool {
        whisperRunner.isLoaded
    }

    /// Retry loading the translation model after a failure
    func retryModelLoading() {
        modelLoadError = nil
        initializeTranslationRunner()
    }

    private func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Failed to set up audio session: \(error)")
        }
    }

    private func setupLocationObservers() {
        // Observe location changes
        locationService.$currentCity
            .receive(on: DispatchQueue.main)
            .sink { [weak self] city in
                self?.currentCity = city
                self?.translationRunner?.updateLocation(city: city, country: self?.currentCountry)
            }
            .store(in: &cancellables)

        locationService.$currentCountry
            .receive(on: DispatchQueue.main)
            .sink { [weak self] country in
                self?.currentCountry = country
                self?.translationRunner?.updateLocation(city: self?.currentCity, country: country)
            }
            .store(in: &cancellables)

        // Auto-set target language based on location
        locationService.$primaryLanguage
            .receive(on: DispatchQueue.main)
            .compactMap { $0 }
            .sink { [weak self] language in
                // Only auto-set if user hasn't manually selected
                // and the detected language is different from source
                if let self = self, language.code != self.sourceLanguage.code {
                    self.targetLanguage = language
                }
            }
            .store(in: &cancellables)
    }

    /// Setup memory pressure observer to handle model unloading.
    ///
    /// Listens for .modelWasUnloaded notifications from TranslateGemmaRunner
    /// when system memory pressure increases. Shows error to user with retry option.
    private func setupMemoryObservers() {
        NotificationCenter.default.addObserver(
            forName: NSNotification.Name.modelWasUnloaded,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let reason = notification.userInfo?["reason"] as? String,
                  reason == "memory_pressure" else { return }

            // Show error to user
            self?.showError(.modelUnloaded(
                reason: "Memory full. Tap 'Reload Model' to continue."
            ))
        }
    }

    /// Setup thermal state observer to monitor device temperature.
    ///
    /// Observes ThermalManager for thermal state changes and updates
    /// the published deviceThermalState for UI binding.
    private func setupThermalObservers() {
        // Observe thermal manager state changes
        ThermalManager.shared.$thermalState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.deviceThermalState = state
            }
            .store(in: &cancellables)

        // Also observe via notification for logging
        NotificationCenter.default.addObserver(
            forName: .thermalStateChanged,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let state = notification.userInfo?["state"] as? ProcessInfo.ThermalState else {
                return
            }
            // Log significant thermal changes
            if state == .serious || state == .critical {
                print("🌡️ [TranslationViewModel] Device thermal state: \(state)")
            }
        }
    }

    private func initializeLocation() {
        Task {
            let granted = await locationService.requestPermission()
            if granted {
                try? await locationService.updateLocation()
            }
        }
    }

    /// Get location context string for translation prompts
    var locationContext: String? {
        guard let city = currentCity, let country = currentCountry else {
            return nil
        }
        return "\(city), \(country)"
    }

    // MARK: - Widget Integration

    /// Setup observers for widget-related notifications.
    private func setupWidgetObservers() {
        // Listen for widget launch requests
        NotificationCenter.default.addObserver(
            forName: .widgetDidRequestTranslation,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // Start recording when app is opened from widget
            Task { @MainActor in
                guard let self = self else { return }
                // Small delay to let UI settle
                try? await Task.sleep(nanoseconds: 300_000_000) // 0.3s
                if !self.isRecording && !self.isShowingResults {
                    self.toggleRecording()
                }
            }
        }

        // Sync target language to widget when it changes
        $targetLanguage
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncTargetLanguageToWidget()
            }
            .store(in: &cancellables)
    }

    /// Sync the current target language to shared storage for the widget.
    private func syncTargetLanguageToWidget() {
        targetLanguage.saveAsTargetLanguage()
    }

    // MARK: - Recording Actions

    /// Toggle recording state
    func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        // Set up recording URL in temp directory
        let tempDir = FileManager.default.temporaryDirectory
        recordingURL = tempDir.appendingPathComponent("whisper_recording_\(UUID().uuidString).wav")

        // Configure audio settings for Whisper (16kHz mono)
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ]

        do {
            audioRecorder = try AVAudioRecorder(url: recordingURL!, settings: settings)
            audioRecorder?.isMeteringEnabled = true
            audioRecorder?.record()
            isRecording = true
            startLevelMetering()
            print("Started recording to: \(recordingURL!.path)")
        } catch {
            print("Failed to start recording: \(error)")
            isRecording = false
            // Check if it's a permission error
            let errorDesc = error.localizedDescription.lowercased()
            if errorDesc.contains("permission") || errorDesc.contains("denied") {
                showError(.permissionDenied(type: "Microphone"))
            } else {
                showError(.transcriptionFailed(reason: "Could not access microphone"))
            }
        }
    }

    private func stopRecording() {
        guard let recorder = audioRecorder, recorder.isRecording else {
            isRecording = false
            return
        }

        recorder.stop()
        isRecording = false
        stopLevelMetering()

        guard let url = recordingURL else {
            print("No recording URL available")
            return
        }

        // Transcribe the recorded audio
        Task {
            await transcribeRecording(url: url)
        }
    }

    /// Transcribe recorded audio using Whisper
    private func transcribeRecording(url: URL) async {
        guard whisperRunner.isLoaded else {
            print("Whisper not loaded, using placeholder")
            inputText = "Hello, how are you?"
            performTranslation()
            cleanupRecording(url: url)
            return
        }

        do {
            let result = try await whisperRunner.transcribe(audioURL: url)
            inputText = result.text

            // Update detected source language if available
            if let detectedLang = Language.fromCode(result.detectedLanguage) {
                sourceLanguage = detectedLang
            }

            print("Transcribed: '\(result.text)' (language: \(result.detectedLanguage))")

            if !inputText.isEmpty {
                performTranslation()
            }
        } catch {
            print("Transcription failed: \(error)")
            showError(.transcriptionFailed(reason: "Please try speaking more clearly"))
            // Fall back to placeholder for demo purposes
            inputText = "Hello, how are you?"
            performTranslation()
        }

        cleanupRecording(url: url)
    }

    /// Clean up temporary recording file
    private func cleanupRecording(url: URL) {
        try? FileManager.default.removeItem(at: url)
        recordingURL = nil
    }

    /// Start updating audio level for waveform visualization
    private func startLevelMetering() {
        levelMeteringTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self = self, let recorder = self.audioRecorder else { return }
            recorder.updateMeters()
            let dB = recorder.averagePower(forChannel: 0)
            // Convert dB to linear: dB = 20 * log10(power)
            // So: power = 10^(dB/20)
            let level = pow(10.0, Double(dB) / 20.0)
            // Scale up for visual effect (multiply by 5) and clamp to 0-1
            self.audioLevel = CGFloat(min(1.0, max(0.0, level * 5.0)))
        }
    }

    /// Stop updating audio level for waveform visualization
    private func stopLevelMetering() {
        levelMeteringTimer?.invalidate()
        levelMeteringTimer = nil
        audioLevel = 0.0
    }

    /// Perform translation using real model or fallback to placeholder.
    /// Includes automatic retry with exponential backoff for transient errors.
    private func performTranslation() {
        guard !inputText.isEmpty else { return }

        Task {
            let errorId = "translation_\(inputText.hashValue)"

            isTranslating = true
            defer {
                isTranslating = false
                isRetrying = false
                retryAttemptString = nil
            }

            // Try real translation first (with retry for automatic-recovery errors)
            if let runner = translationRunner, runner.isModelLoaded {
                while retryManager.shouldRetry(for: errorId) {
                    do {
                        translatedText = try await runner.translate(
                            text: inputText,
                            sourceLanguage: sourceLanguage.code,
                            targetLanguage: targetLanguage.code
                        )

                        // Success - reset retry state
                        retryManager.resetAttempts(for: errorId)

                        // Run warning check in parallel with TTS preparation
                        if let checker = warningCheckRunner {
                            Task {
                                await runWarningCheck(
                                    sourceText: inputText,
                                    translatedText: translatedText,
                                    sourceLanguage: sourceLanguage,
                                    targetLanguage: targetLanguage,
                                    checker: checker
                                )
                            }
                        }

                        withAnimation {
                            isShowingResults = true
                        }
                        HapticManager.shared.success()
                        addToHistory()

                        // Auto-play translation if enabled
                        if UserDefaults.standard.bool(forKey: "autoPlayTranslation") {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                self.speakTranslation()
                            }
                        }

                        return
                    } catch let error as LlamaError {
                        print("Translation error: \(error)")

                        // Handle thermal throttling (no retry)
                        if case .thermalThrottling(let reason) = error {
                            showError(.thermalThrottling(reason: reason), autoDismiss: 5)
                            break // Exit retry loop, fall through to placeholder
                        }

                        // Check if this error supports automatic retry
                        let appError = AppError.translationFailed(reason: "Please try again")
                        if appError.recovery == .automatic && retryManager.shouldRetry(for: errorId) {
                            retryManager.recordAttempt(for: errorId)
                            isRetrying = true
                            retryAttemptString = retryManager.attemptString(for: errorId)

                            // Wait with exponential backoff
                            let delay = retryManager.delay(for: errorId)
                            print("Retrying translation in \(delay)s (attempt \(retryAttemptString ?? "?"))")
                            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                            continue // Retry
                        }

                        // No more retries or not automatic recovery
                        showError(appError)
                        break // Exit retry loop
                    } catch {
                        print("Translation error: \(error)")
                        showError(.translationFailed(reason: "Please try again"))
                        break // Exit retry loop
                    }
                }
            }

            // Fallback to placeholder translations
            fallbackToPlaceholderTranslation()
        }
    }

    /// Fallback placeholder translations for when model is unavailable
    private func fallbackToPlaceholderTranslation() {
        // Placeholder translations for UI testing
        let translations: [String: String] = [
            "es": "Hola, \u{00BF}c\u{00F3}mo est\u{00E1}s?",
            "fr": "Bonjour, comment allez-vous?",
            "de": "Hallo, wie geht es dir?",
            "ja": "\u{3053}\u{3093}\u{306B}\u{3061}\u{306F}\u{3001}\u{304A}\u{5143}\u{6C17}\u{3067}\u{3059}\u{304B}\u{FF1F}",
            "it": "Ciao, come stai?",
            "zh": "\u{4F60}\u{597D}\u{FF0C}\u{4F60}\u{600E}\u{4E48}\u{6837}\u{FF1F}",
            "pt": "Ol\u{00E1}, como voc\u{00EA} est\u{00E1}?",
            "ko": "\u{C548}\u{B155}\u{D558}\u{C138}\u{C694}, \u{C5B4}\u{B5BB}\u{AC8C} \u{C9C0}\u{B0B4}\u{C138}\u{C694}?"
        ]

        translatedText = translations[targetLanguage.code] ?? "[Translation unavailable - model not loaded]"

        withAnimation {
            isShowingResults = true
        }
        HapticManager.shared.success()
        addToHistory()

        // Auto-play translation if enabled
        if UserDefaults.standard.bool(forKey: "autoPlayTranslation") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.speakTranslation()
            }
        }
    }

    /// Run context warning check on a translation.
    ///
    /// Analyzes translation for idioms, expressions, or cultural context
    /// that may not translate directly. Updates warningStatus with the result.
    private func runWarningCheck(
        sourceText: String,
        translatedText: String,
        sourceLanguage: Language,
        targetLanguage: Language,
        checker: WarningCheckRunner
    ) async {
        warningStatus = .checking

        let result = await checker.checkTranslation(
            sourceText: sourceText,
            translatedText: translatedText,
            sourceLanguage: sourceLanguage.code,
            targetLanguage: targetLanguage.code
        )

        await MainActor.run {
            warningStatus = result
        }
    }

    /// Public method to translate arbitrary text (for testing or direct input)
    func translateText(_ text: String) {
        inputText = text
        performTranslation()
    }

    // MARK: - Translation Actions

    /// Speak the translated text using TTS
    func speakTranslation() {
        HapticManager.shared.lightTap()

        let utterance = AVSpeechUtterance(string: translatedText)

        // Set language for TTS
        if let voice = AVSpeechSynthesisVoice(language: targetLanguage.code) {
            utterance.voice = voice
        }

        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1.0

        speechSynthesizer.speak(utterance)
    }

    /// Copy translated text to clipboard
    func copyToClipboard() {
        UIPasteboard.general.string = translatedText
    }

    /// Start a new translation input
    func startNewInput() {
        withAnimation {
            isShowingResults = false
            inputText = ""
            translatedText = ""
        }
    }

    /// Select an item from history and display it.
    ///
    /// Restores the translation to the main card view.
    /// Call `speakHistoryItem` separately to trigger TTS.
    func selectHistoryItem(_ item: TranslationHistoryItem) {
        inputText = item.inputText
        translatedText = item.translatedText
        targetLanguage = item.targetLanguage
        sourceLanguage = item.sourceLanguage

        withAnimation {
            isShowingResults = true
        }
    }

    /// Play a history item's translation using TTS.
    ///
    /// - Parameter item: The history item to speak
    func speakHistoryItem(_ item: TranslationHistoryItem) {
        let utterance = AVSpeechUtterance(string: item.translatedText)

        // Set language for TTS
        if let voice = AVSpeechSynthesisVoice(language: item.targetLanguage.code) {
            utterance.voice = voice
        }

        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1.0

        speechSynthesizer.speak(utterance)
    }

    /// Select and speak a history item (convenience method).
    ///
    /// Combines selectHistoryItem and speakHistoryItem for one-tap replay.
    func replayHistoryItem(_ item: TranslationHistoryItem) {
        selectHistoryItem(item)
        speakHistoryItem(item)
    }

    // MARK: - History Management

    /// Add the current translation to history.
    private func addToHistory() {
        let item = TranslationHistoryItem(
            id: UUID(),
            timestamp: Date(),
            inputText: inputText,
            translatedText: translatedText,
            sourceLanguage: sourceLanguage,
            targetLanguage: targetLanguage
        )

        // Add to beginning (most recent first)
        translationHistory.insert(item, at: 0)

        // Keep only last N items
        if translationHistory.count > Self.maxHistoryItems {
            translationHistory.removeLast()
        }
        // Note: saveHistory() is called automatically via didSet
    }

    /// Clear all translation history.
    func clearHistory() {
        translationHistory.removeAll()
        // Note: saveHistory() is called automatically via didSet
    }

    // MARK: - History Persistence

    /// Save history to UserDefaults.
    private func saveHistory() {
        do {
            let encoded = try JSONEncoder().encode(translationHistory)
            UserDefaults.standard.set(encoded, forKey: Self.historyStorageKey)
        } catch {
            print("Failed to save history: \(error)")
        }
    }

    /// Load history from UserDefaults.
    private func loadHistory() {
        guard let data = UserDefaults.standard.data(forKey: Self.historyStorageKey) else {
            return
        }

        do {
            translationHistory = try JSONDecoder().decode([TranslationHistoryItem].self, from: data)
        } catch {
            print("Failed to load history: \(error)")
            // Clear corrupted data
            UserDefaults.standard.removeObject(forKey: Self.historyStorageKey)
        }
    }

    // MARK: - Error Handling

    /// Show an error to the user with optional auto-dismiss.
    ///
    /// - Parameters:
    ///   - error: The error to display
    ///   - autoDismiss: Optional duration in seconds before auto-dismissing (default: 5)
    func showError(_ error: AppError, autoDismiss: TimeInterval? = 5) {
        // Cancel any existing dismiss task
        errorDismissTask?.cancel()

        // Show the error with haptic feedback
        HapticManager.shared.error()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            currentError = error
        }

        // Set up auto-dismiss if requested
        if let delay = autoDismiss {
            errorDismissTask = Task {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    if self.currentError == error {
                        self.dismissError()
                    }
                }
            }
        }

        // Log the error for debugging
        print("Error displayed: \(error.errorDescription ?? "Unknown error")")
    }

    /// Dismiss the current error.
    func dismissError() {
        errorDismissTask?.cancel()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            currentError = nil
        }
    }

    /// Retry the last failed action.
    ///
    /// Called when user taps Retry on an error banner.
    /// Attempts to redo the last action based on the current error.
    func retryLastAction() {
        guard let error = currentError else { return }

        // Dismiss the error first
        dismissError()

        // Retry based on error type
        switch error {
        case .transcriptionFailed:
            // Retry would require user to record again
            // Just dismiss and let them tap SPEAK button
            break

        case .translationFailed:
            // Retry translation with current input
            if !inputText.isEmpty {
                performTranslation()
            }

        case .downloadFailed:
            // Retry model download
            Task {
                do {
                    try await resourceManager.downloadTranslationModel()
                } catch {
                    showError(.downloadFailed(reason: error.localizedDescription))
                }
            }

        case .ttsFailed:
            // Retry TTS playback
            speakTranslation()

        default:
            break
        }
    }
}

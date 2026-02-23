//
//  LanguageSelectionView.swift
//  TranslationApp
//
//  Language selection modal with search and voice input.
//
//  ## Design
//
//  The modal provides multiple ways to select a language:
//  1. Voice input (say a language name) - uses WhisperRunner
//  2. Search by name or code
//  3. Visual list with flags and names
//
//  ## Layout
//
//  ```
//  ┌─────────────────────────────────────┐
//  │           Select Language       Done│
//  ├─────────────────────────────────────┤
//  │     [🎤 Say a language name]        │
//  ├─────────────────────────────────────┤
//  │   🔍 Search languages               │
//  ├─────────────────────────────────────┤
//  │ 🇺🇸 English                    ✓    │
//  │ 🇪🇸 Spanish                          │
//  │ 🇫🇷 French                           │
//  │ ...                                 │
//  └─────────────────────────────────────┘
//  ```
//
//  ## Voice Language Selection
//
//  The voice input feature:
//  1. Records audio when user taps the mic button
//  2. Transcribes using WhisperRunner
//  3. Matches transcription to Language enum (fuzzy match)
//  4. Selects the language if found
//
//  Supports variations like:
//  - "Spanish" / "Español"
//  - "Chinese" / "Mandarin"
//  - "German" / "Deutsch"
//
//  ## Components
//
//  - VoiceLanguageInput: Voice-based language selection
//  - LanguageRow: Individual language item in the list
//
//  ## References
//
//  - Models.swift: Language.all array
//  - TopBarView.swift: Presents this modal
//  - WhisperRunner.swift: Speech transcription
//

import SwiftUI
import AVFoundation

// MARK: - LanguageSelectionView

/// Language selection modal with search and voice input.
///
/// Allows the user to select a target language via:
/// - Voice input (say a language name)
/// - Text search
/// - Visual list selection
struct LanguageSelectionView: View {
    /// Currently selected language (binding to update parent).
    @Binding var selectedLanguage: Language

    /// Callback to dismiss the modal.
    let onDismiss: () -> Void

    /// Search query for filtering languages.
    @State private var searchText = ""

    /// Whether voice input is active.
    @State private var isListeningForVoice = false

    /// Languages filtered by search query.
    private var filteredLanguages: [Language] {
        if searchText.isEmpty {
            return Language.all
        }
        return Language.all.filter { language in
            language.name.localizedCaseInsensitiveContains(searchText) ||
            language.code.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Voice input section
                VoiceLanguageInput(
                    isListening: $isListeningForVoice,
                    onLanguageDetected: { language in
                        selectedLanguage = language
                        onDismiss()
                    }
                )
                .padding()

                Divider()

                // Search bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search languages", text: $searchText)
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(10)
                .padding()

                // Language list
                List(filteredLanguages) { language in
                    LanguageRow(
                        language: language,
                        isSelected: language.code == selectedLanguage.code
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        HapticManager.shared.selection()
                        selectedLanguage = language
                        onDismiss()
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("Select Language")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        onDismiss()
                    }
                }
            }
        }
    }
}

// MARK: - VoiceLanguageInput

/// Voice input button for language selection.
///
/// Uses WhisperRunner to transcribe spoken language names and match them
/// to supported languages. Supports fuzzy matching for variations like
/// "Mandarin" → Chinese or "Deutsch" → German.
///
/// ## Usage Flow
///
/// 1. User taps the mic button
/// 2. Recording starts (visual feedback: red border, "Listening...")
/// 3. User speaks a language name
/// 4. After brief pause, transcription begins
/// 5. Result is matched to Language enum
/// 6. If found: language selected and modal dismissed
/// 7. If not found: error message shown
struct VoiceLanguageInput: View {
    /// Whether voice input is active.
    @Binding var isListening: Bool

    /// Callback when a language is detected.
    let onLanguageDetected: (Language) -> Void

    /// Whisper runner for transcription.
    @StateObject private var whisperRunner = WhisperRunner()

    /// Audio recorder for capturing speech.
    @State private var audioRecorder: AVAudioRecorder?
    @State private var recordingURL: URL?

    /// Current state of voice input.
    @State private var voiceState: VoiceInputState = .idle

    /// Error message to display.
    @State private var errorMessage: String?

    /// Possible states for voice input.
    enum VoiceInputState: Equatable {
        case idle
        case recording
        case processing
        case error(String)
    }

    var body: some View {
        VStack(spacing: 12) {
            Button(action: toggleRecording) {
                HStack {
                    Group {
                        switch voiceState {
                        case .idle:
                            Image(systemName: "mic")
                        case .recording:
                            Image(systemName: "mic.fill")
                        case .processing:
                            ProgressView()
                                .scaleEffect(0.8)
                        case .error:
                            Image(systemName: "exclamationmark.triangle")
                        }
                    }
                    .font(.title2)
                    .frame(width: 24)

                    Text(statusText)
                        .font(.body)
                }
                .foregroundColor(statusColor)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(statusColor, lineWidth: 2)
                )
            }
            .buttonStyle(.plain)
            .disabled(voiceState == .processing)
            .accessibilityLabel("Voice language selection")
            .accessibilityHint(accessibilityHintForVoiceState)

            // Help text or error message
            if let error = errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
            } else {
                Text("e.g., \"Spanish\", \"Japanese\", \"French\"")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .task {
            await loadWhisperIfNeeded()
        }
    }

    // MARK: - Computed Properties

    private var statusText: String {
        switch voiceState {
        case .idle:
            return "Say a language name"
        case .recording:
            return "Listening..."
        case .processing:
            return "Processing..."
        case .error:
            return "Try again"
        }
    }

    private var statusColor: Color {
        switch voiceState {
        case .idle:
            return .accentColor
        case .recording:
            return .red
        case .processing:
            return .orange
        case .error:
            return .red
        }
    }

    private var accessibilityHintForVoiceState: String {
        switch voiceState {
        case .idle:
            return "Double tap to start speaking a language name"
        case .recording:
            return "Say a language name now"
        case .processing:
            return "Processing your voice input"
        case .error:
            return "Try again to select a language by voice"
        }
    }

    // MARK: - Actions

    /// Load Whisper model if not already loaded.
    private func loadWhisperIfNeeded() async {
        if !whisperRunner.isLoaded {
            do {
                try await whisperRunner.loadModel()
            } catch {
                print("VoiceLanguageInput: Failed to load Whisper: \(error)")
            }
        }
    }

    /// Toggle recording state.
    private func toggleRecording() {
        errorMessage = nil

        switch voiceState {
        case .idle, .error:
            startRecording()
        case .recording:
            stopRecording()
        case .processing:
            break  // Ignore taps while processing
        }
    }

    /// Start recording audio.
    private func startRecording() {
        // Set up audio session
        do {
            try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            errorMessage = "Microphone unavailable"
            voiceState = .error("Microphone unavailable")
            return
        }

        // Create recording URL in temp directory
        let tempDir = FileManager.default.temporaryDirectory
        recordingURL = tempDir.appendingPathComponent("language_voice_\(UUID().uuidString).wav")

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
            audioRecorder?.record()
            voiceState = .recording
            isListening = true

            // Auto-stop after 3 seconds (typical language name is short)
            Task {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                if voiceState == .recording {
                    stopRecording()
                }
            }
        } catch {
            errorMessage = "Recording failed"
            voiceState = .error("Recording failed")
        }
    }

    /// Stop recording and process the audio.
    private func stopRecording() {
        guard let recorder = audioRecorder, recorder.isRecording else {
            voiceState = .idle
            isListening = false
            return
        }

        recorder.stop()
        isListening = false
        voiceState = .processing

        guard let url = recordingURL else {
            voiceState = .error("No recording")
            errorMessage = "No recording available"
            return
        }

        // Transcribe the recording
        Task {
            await processRecording(url: url)
        }
    }

    /// Transcribe recording and match to language.
    private func processRecording(url: URL) async {
        // Check if Whisper is loaded
        guard whisperRunner.isLoaded else {
            await MainActor.run {
                voiceState = .error("Whisper not ready")
                errorMessage = "Speech recognition not available"
            }
            cleanup(url: url)
            return
        }

        do {
            let result = try await whisperRunner.transcribe(audioURL: url)
            let transcription = result.text

            print("VoiceLanguageInput: Transcribed '\(transcription)'")

            // Match transcription to language
            if let language = matchLanguage(from: transcription) {
                await MainActor.run {
                    voiceState = .idle
                    onLanguageDetected(language)
                }
            } else {
                await MainActor.run {
                    voiceState = .error("Not recognized")
                    errorMessage = "Couldn't match '\(transcription)' to a language"
                }
            }
        } catch {
            print("VoiceLanguageInput: Transcription failed: \(error)")
            await MainActor.run {
                voiceState = .error("Transcription failed")
                errorMessage = "Couldn't understand speech. Try again."
            }
        }

        cleanup(url: url)
    }

    /// Clean up temporary recording file.
    private func cleanup(url: URL) {
        try? FileManager.default.removeItem(at: url)
        recordingURL = nil
        audioRecorder = nil
    }

    // MARK: - Language Matching

    /// Match transcription to a supported language.
    ///
    /// Uses multiple matching strategies:
    /// 1. Exact name match (case-insensitive)
    /// 2. Native name match
    /// 3. Common aliases (Mandarin → Chinese, etc.)
    /// 4. Partial/fuzzy match
    ///
    /// - Parameter transcription: The transcribed text
    /// - Returns: Matched language or nil
    private func matchLanguage(from transcription: String) -> Language? {
        let normalized = transcription
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: .punctuationCharacters)

        guard !normalized.isEmpty else { return nil }

        // Exact name match
        if let lang = Language.all.first(where: {
            $0.name.lowercased() == normalized
        }) {
            return lang
        }

        // Native name match
        if let lang = Language.all.first(where: {
            $0.nativeName.lowercased() == normalized
        }) {
            return lang
        }

        // Common aliases
        let aliases: [String: String] = [
            "mandarin": "zh",
            "cantonese": "zh",
            "chinese mandarin": "zh",
            "deutsch": "de",
            "espanol": "es",
            "español": "es",
            "francais": "fr",
            "français": "fr",
            "italiano": "it",
            "portugues": "pt",
            "português": "pt",
            "nihongo": "ja",
            "hangugeo": "ko",
            "hindi language": "hi",
            "arabic language": "ar",
            "russian language": "ru"
        ]

        if let code = aliases[normalized], let lang = Language.fromCode(code) {
            return lang
        }

        // Partial match (language name contains transcription or vice versa)
        if let lang = Language.all.first(where: {
            $0.name.lowercased().contains(normalized) ||
            normalized.contains($0.name.lowercased())
        }) {
            return lang
        }

        // Partial match on native name
        if let lang = Language.all.first(where: {
            $0.nativeName.lowercased().contains(normalized) ||
            normalized.contains($0.nativeName.lowercased())
        }) {
            return lang
        }

        return nil
    }
}

// MARK: - LanguageRow

/// Individual language row in the selection list.
///
/// Displays:
/// - Flag emoji (36pt)
/// - Language name (English)
/// - Native name (local script)
/// - Checkmark if selected
struct LanguageRow: View {
    /// The language to display.
    let language: Language

    /// Whether this language is currently selected.
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 16) {
            Text(language.flag)
                .font(.title)

            VStack(alignment: .leading, spacing: 2) {
                Text(language.name)
                    .font(.body)
                    .fontWeight(isSelected ? .semibold : .regular)

                Text(language.nativeName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.accentColor)
            }
        }
        .padding(.vertical, 4)
        .accessibilityLabel("\(language.name), \(language.nativeName)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint(isSelected ? "Selected" : "Double tap to select this language")
    }
}

#Preview {
    LanguageSelectionView(
        selectedLanguage: .constant(.spanish),
        onDismiss: {}
    )
}

//
//  WhisperRunner.swift
//  TranslationApp
//
//  High-level Swift API for whisper.cpp speech recognition.
//
//  ## Overview
//
//  This file provides a clean async/await Swift interface for speech-to-text
//  transcription using whisper.cpp. It handles:
//
//  - Model loading from bundle or documents directory
//  - Audio format conversion (any format → 16kHz mono float32)
//  - Background thread execution for transcription
//  - Language detection from spoken audio
//
//  ## Architecture
//
//  ```
//  TranslationViewModel
//         ↓
//  WhisperRunner (this file)
//         ↓
//  WhisperContext (Objective-C bridge)
//         ↓
//  whisper.cpp (ggml inference)
//  ```
//
//  ## Audio Requirements
//
//  whisper.cpp requires audio in a specific format:
//  - Sample rate: 16kHz (16000 Hz)
//  - Channels: Mono (1 channel)
//  - Format: Float32 PCM
//
//  This class automatically converts other formats using AVAudioConverter.
//
//  ## Thread Safety
//
//  - Class is @MainActor for UI state updates
//  - Transcription runs on background thread via Task.detached
//  - Context is accessed only from background thread during transcription
//
//  ## Memory Considerations
//
//  - Base model (~150MB) loaded into memory
//  - Audio samples held temporarily during transcription
//  - Call `unload()` to free resources when not needed
//
//  ## References
//
//  - WhisperWrapper.h/.m: Objective-C bridge to whisper.cpp
//  - TranslationViewModel.swift: Integration with app flow
//  - ENGINEERING_PLAN.md: Phase 4 ASR integration
//

import Foundation
import AVFoundation

// MARK: - TranscriptionResult

/// Result returned from speech transcription.
///
/// Contains the transcribed text along with metadata about the audio.
struct TranscriptionResult {
    /// The transcribed text from the audio.
    let text: String

    /// ISO 639-1 language code detected from the audio (e.g., "en", "es").
    let detectedLanguage: String

    /// Duration of the audio in seconds.
    let durationSeconds: Double

    /// Confidence score (0-1). Currently always 1.0 as whisper.cpp
    /// doesn't expose per-segment confidence.
    let confidence: Float
}

/// Error types for whisper operations
enum WhisperError: Error, LocalizedError {
    case modelNotFound(path: String)
    case modelLoadFailed
    case transcriptionFailed
    case audioFormatError
    case noAudioData
    case notLoaded

    var errorDescription: String? {
        switch self {
        case .modelNotFound(let path):
            return "Whisper model not found at: \(path)"
        case .modelLoadFailed:
            return "Failed to load whisper model"
        case .transcriptionFailed:
            return "Transcription failed"
        case .audioFormatError:
            return "Audio format error - expected 16kHz mono"
        case .noAudioData:
            return "No audio data to transcribe"
        case .notLoaded:
            return "Whisper model not loaded"
        }
    }
}

/// Swift runner for whisper.cpp speech-to-text transcription.
///
/// Provides a simplified async/await interface for speech recognition while
/// handling audio format conversion and background thread execution.
///
/// ## Features
///
/// - Automatic model discovery (bundle or documents)
/// - Audio format conversion (any format → 16kHz mono)
/// - Background transcription to avoid UI blocking
/// - Language auto-detection
/// - Progress tracking for model loading
///
/// ## Usage
///
/// ```swift
/// let whisper = WhisperRunner()
/// try await whisper.loadModel()
///
/// // From file URL
/// let result = try await whisper.transcribe(audioURL: url)
/// print(result.text)
/// print(result.detectedLanguage)
///
/// // From raw samples (must be 16kHz mono float32)
/// let result = try await whisper.transcribe(samples: floatArray)
///
/// // From AVAudioPCMBuffer (auto-converted)
/// let result = try await whisper.transcribe(buffer: pcmBuffer)
/// ```
///
/// - Note: This class is @MainActor isolated for SwiftUI compatibility.
@MainActor
final class WhisperRunner: ObservableObject {

    // MARK: - Published State

    /// Whether the whisper model is loaded and ready for transcription.
    @Published private(set) var isLoaded = false

    /// Whether transcription is currently in progress.
    @Published private(set) var isTranscribing = false

    /// Model loading progress (0.0 to 1.0).
    @Published private(set) var loadProgress: Float = 0

    // MARK: - Private Properties

    /// The underlying whisper.cpp context (Objective-C wrapper).
    private var context: WhisperContext?

    /// Model filename without extension (searches for .bin file).
    private let modelFileName = "ggml-base"

    /// Model file extension.
    private let modelExtension = "bin"

    // MARK: - Initialization

    /// Create a new WhisperRunner instance.
    ///
    /// The model is not loaded at init time. Call `loadModel()` before using.
    init() {}

    // MARK: - Model Loading

    /// Load the whisper model from bundle or documents directory.
    ///
    /// Searches for the model in order:
    /// 1. App bundle (for bundled models)
    /// 2. Documents directory (for downloaded models)
    ///
    /// Model loading runs on a background thread to avoid blocking the UI.
    /// Progress is reported via `loadProgress` property.
    ///
    /// - Throws: `WhisperError.modelNotFound` if model file not found
    /// - Throws: `WhisperError.modelLoadFailed` if loading fails
    func loadModel() async throws {
        guard !isLoaded else { return }

        loadProgress = 0.1

        // Try bundle first, then documents directory
        let modelPath = try findModelPath()

        loadProgress = 0.3

        // Load model on background thread
        let loadedContext = try await Task.detached(priority: .userInitiated) { [modelPath] in
            return WhisperContext(modelPath: modelPath)
        }.value

        guard let ctx = loadedContext, ctx.isValid else {
            throw WhisperError.modelLoadFailed
        }

        self.context = ctx
        self.isLoaded = true
        self.loadProgress = 1.0

        print("WhisperRunner: Model loaded successfully")
    }

    /// Load the whisper model from a specific file path.
    ///
    /// Use this when you have a known path to the model file,
    /// such as a user-selected file or a downloaded model.
    ///
    /// - Parameter path: Absolute path to the .bin model file
    /// - Throws: `WhisperError.modelNotFound` if file doesn't exist
    /// - Throws: `WhisperError.modelLoadFailed` if loading fails
    func loadModel(at path: String) async throws {
        guard !isLoaded else { return }

        loadProgress = 0.1

        guard FileManager.default.fileExists(atPath: path) else {
            throw WhisperError.modelNotFound(path: path)
        }

        loadProgress = 0.3

        let loadedContext = try await Task.detached(priority: .userInitiated) { [path] in
            return WhisperContext(modelPath: path)
        }.value

        guard let ctx = loadedContext, ctx.isValid else {
            throw WhisperError.modelLoadFailed
        }

        self.context = ctx
        self.isLoaded = true
        self.loadProgress = 1.0

        print("WhisperRunner: Model loaded from \(path)")
    }

    /// Find the model file in bundle or documents directory.
    ///
    /// - Returns: Absolute path to the model file
    /// - Throws: `WhisperError.modelNotFound` if not found in any location
    private func findModelPath() throws -> String {
        // Check bundle
        if let bundlePath = Bundle.main.path(forResource: modelFileName, ofType: modelExtension) {
            return bundlePath
        }

        // Check documents directory
        let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let documentsPath = documentsDir.appendingPathComponent("\(modelFileName).\(modelExtension)").path

        if FileManager.default.fileExists(atPath: documentsPath) {
            return documentsPath
        }

        throw WhisperError.modelNotFound(path: "\(modelFileName).\(modelExtension)")
    }

    // MARK: - Transcription

    /// Transcribe audio from a file URL.
    ///
    /// Automatically converts the audio to 16kHz mono float32 format
    /// required by whisper.cpp. Supports any format that AVAudioFile can read.
    ///
    /// - Parameters:
    ///   - audioURL: URL to the audio file (WAV, M4A, MP3, etc.)
    ///   - language: Optional ISO 639-1 language hint (nil = auto-detect)
    ///
    /// - Returns: TranscriptionResult with text and detected language
    /// - Throws: `WhisperError.notLoaded` if model not loaded
    /// - Throws: `WhisperError.audioFormatError` if conversion fails
    /// - Throws: `WhisperError.transcriptionFailed` if transcription fails
    func transcribe(audioURL: URL, language: String? = nil) async throws -> TranscriptionResult {
        guard isLoaded, let context = context else {
            throw WhisperError.notLoaded
        }

        isTranscribing = true
        defer { isTranscribing = false }

        // Convert audio to 16kHz mono float32
        let samples = try await convertAudioToSamples(url: audioURL)

        guard !samples.isEmpty else {
            throw WhisperError.noAudioData
        }

        return try await transcribeSamples(samples, language: language)
    }

    /// Transcribe raw audio samples.
    ///
    /// Use this when you already have audio in the correct format.
    ///
    /// - Parameters:
    ///   - samples: Array of float32 samples (MUST be 16kHz mono)
    ///   - language: Optional ISO 639-1 language hint (nil = auto-detect)
    ///
    /// - Returns: TranscriptionResult with text and detected language
    /// - Throws: `WhisperError.notLoaded` if model not loaded
    /// - Throws: `WhisperError.noAudioData` if samples array is empty
    /// - Throws: `WhisperError.transcriptionFailed` if transcription fails
    ///
    /// - Important: Samples MUST be 16kHz mono float32. No conversion is performed.
    func transcribe(samples: [Float], language: String? = nil) async throws -> TranscriptionResult {
        guard isLoaded, let context = context else {
            throw WhisperError.notLoaded
        }

        isTranscribing = true
        defer { isTranscribing = false }

        guard !samples.isEmpty else {
            throw WhisperError.noAudioData
        }

        return try await transcribeSamples(samples, language: language)
    }

    /// Transcribe audio from an AVAudioPCMBuffer.
    ///
    /// Ideal for real-time recording scenarios where you have a buffer
    /// from AVAudioRecorder or AVAudioEngine. Automatically converts
    /// to 16kHz mono if needed.
    ///
    /// - Parameters:
    ///   - buffer: PCM audio buffer (any sample rate/channels, will be converted)
    ///   - language: Optional ISO 639-1 language hint (nil = auto-detect)
    ///
    /// - Returns: TranscriptionResult with text and detected language
    /// - Throws: `WhisperError.notLoaded` if model not loaded
    /// - Throws: `WhisperError.audioFormatError` if conversion fails
    func transcribe(buffer: AVAudioPCMBuffer, language: String? = nil) async throws -> TranscriptionResult {
        guard isLoaded else {
            throw WhisperError.notLoaded
        }

        isTranscribing = true
        defer { isTranscribing = false }

        let samples = try convertBufferToSamples(buffer)

        guard !samples.isEmpty else {
            throw WhisperError.noAudioData
        }

        return try await transcribeSamples(samples, language: language)
    }

    // MARK: - Private Methods

    /// Internal transcription using whisper.cpp via Objective-C wrapper.
    ///
    /// Runs on a background thread to avoid blocking the UI.
    /// The Objective-C wrapper handles the C API calls.
    private func transcribeSamples(_ samples: [Float], language: String?) async throws -> TranscriptionResult {
        guard let context = context else {
            throw WhisperError.notLoaded
        }

        // Run transcription on background thread
        let result = try await Task.detached(priority: .userInitiated) { [samples, language] in
            return samples.withUnsafeBufferPointer { ptr -> WhisperTranscriptionResult? in
                guard let baseAddress = ptr.baseAddress else { return nil }
                return context.transcribeSamples(baseAddress, count: samples.count, language: language)
            }
        }.value

        guard let transcription = result else {
            throw WhisperError.transcriptionFailed
        }

        return TranscriptionResult(
            text: transcription.text,
            detectedLanguage: transcription.language,
            durationSeconds: transcription.duration,
            confidence: 1.0  // whisper.cpp doesn't expose confidence directly
        )
    }

    /// Convert audio file to 16kHz mono float32 samples.
    ///
    /// Uses AVAudioConverter for high-quality resampling. Handles
    /// any input format that AVAudioFile can read (WAV, M4A, MP3, etc.).
    ///
    /// - Parameter url: URL to the audio file
    /// - Returns: Array of float32 samples at 16kHz mono
    /// - Throws: `WhisperError.audioFormatError` if conversion fails
    private func convertAudioToSamples(url: URL) async throws -> [Float] {
        let file = try AVAudioFile(forReading: url)

        // Target format: 16kHz mono float32
        let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        )!

        guard let converter = AVAudioConverter(from: file.processingFormat, to: targetFormat) else {
            throw WhisperError.audioFormatError
        }

        let frameCount = AVAudioFrameCount(file.length)
        let inputBuffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount)!
        try file.read(into: inputBuffer)

        // Calculate output frame count for resampling
        let ratio = 16000.0 / file.processingFormat.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(frameCount) * ratio)
        let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outputFrameCount)!

        var error: NSError?
        let inputBlock: AVAudioConverterInputBlock = { inNumPackets, outStatus in
            outStatus.pointee = .haveData
            return inputBuffer
        }

        converter.convert(to: outputBuffer, error: &error, withInputFrom: inputBlock)

        if let error = error {
            throw error
        }

        // Convert buffer to array
        guard let floatChannelData = outputBuffer.floatChannelData else {
            throw WhisperError.audioFormatError
        }

        let samples = Array(UnsafeBufferPointer(
            start: floatChannelData[0],
            count: Int(outputBuffer.frameLength)
        ))

        return samples
    }

    /// Convert AVAudioPCMBuffer to 16kHz mono float32 samples.
    ///
    /// If the buffer is already in the correct format, returns data directly.
    /// Otherwise uses AVAudioConverter for resampling and channel mixing.
    ///
    /// - Parameter buffer: Input PCM buffer (any format)
    /// - Returns: Array of float32 samples at 16kHz mono
    /// - Throws: `WhisperError.audioFormatError` if conversion fails
    private func convertBufferToSamples(_ buffer: AVAudioPCMBuffer) throws -> [Float] {
        // If already 16kHz mono float32, use directly
        if buffer.format.sampleRate == 16000 &&
           buffer.format.channelCount == 1 &&
           buffer.format.commonFormat == .pcmFormatFloat32 {
            guard let floatChannelData = buffer.floatChannelData else {
                throw WhisperError.audioFormatError
            }
            return Array(UnsafeBufferPointer(
                start: floatChannelData[0],
                count: Int(buffer.frameLength)
            ))
        }

        // Otherwise, need to convert
        let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        )!

        guard let converter = AVAudioConverter(from: buffer.format, to: targetFormat) else {
            throw WhisperError.audioFormatError
        }

        let ratio = 16000.0 / buffer.format.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(buffer.frameLength) * ratio)
        let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outputFrameCount)!

        var error: NSError?
        let inputBlock: AVAudioConverterInputBlock = { inNumPackets, outStatus in
            outStatus.pointee = .haveData
            return buffer
        }

        converter.convert(to: outputBuffer, error: &error, withInputFrom: inputBlock)

        if let error = error {
            throw error
        }

        guard let floatChannelData = outputBuffer.floatChannelData else {
            throw WhisperError.audioFormatError
        }

        return Array(UnsafeBufferPointer(
            start: floatChannelData[0],
            count: Int(outputBuffer.frameLength)
        ))
    }

    // MARK: - Cleanup

    /// Unload the model and free all resources.
    ///
    /// Frees the whisper context memory. After calling this, the runner
    /// cannot be used for transcription until `loadModel()` is called again.
    func unload() {
        context = nil
        isLoaded = false
        loadProgress = 0
    }
}

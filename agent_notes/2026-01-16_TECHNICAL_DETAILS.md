# Technical Implementation Details - Offline Mobile Translation App

**Document Type**: Technical Architecture & Implementation Specification
**Version**: 1.0
**Created**: 2026-01-16
**Status**: Implementation Ready
**Companion Document**: `MASTER_DESIGN.md`

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Pipeline Architecture](#2-pipeline-architecture)
3. [Model Orchestration Layer](#3-model-orchestration-layer)
4. [Async Queue System](#4-async-queue-system)
5. [State Management & Reactive UI](#5-state-management--reactive-ui)
6. [Core Data Types & Protocols](#6-core-data-types--protocols)
7. [Function Specifications](#7-function-specifications)
8. [Memory Management Strategy](#8-memory-management-strategy)
9. [Error Handling & Recovery](#9-error-handling--recovery)
10. [Performance Optimization](#10-performance-optimization)
11. [Testing Strategy](#11-testing-strategy)
12. [Implementation Checklist](#12-implementation-checklist)

---

## 1. Architecture Overview

### 1.1 System Components

The app consists of four major subsystems that communicate through well-defined interfaces:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           iOS Application Layer                              │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌─────────────────────┐     ┌─────────────────────┐     ┌───────────────┐ │
│  │    UI Layer         │────▶│  State Container    │◀────│ Location Svc  │ │
│  │  (SwiftUI Views)    │     │  (Observable)       │     │ (CLLocation)  │ │
│  └─────────────────────┘     └──────────┬──────────┘     └───────────────┘ │
│                                         │                                    │
│                              ┌──────────▼──────────┐                        │
│                              │  Pipeline Coordinator│                        │
│                              │  (Async Orchestrator)│                        │
│                              └──────────┬──────────┘                        │
│                                         │                                    │
│         ┌───────────────────────────────┼───────────────────────────────┐   │
│         │                               │                               │   │
│  ┌──────▼──────┐              ┌─────────▼─────────┐           ┌────────▼┐  │
│  │ ASR Pipeline │              │ Translation Pipeline│         │TTS Pipe │  │
│  │ (Whisper)   │              │ (TranslateGemma)   │           │(AVSpeech)│  │
│  └──────┬──────┘              └─────────┬─────────┘           └────────┬┘  │
│         │                               │                               │   │
│  ┌──────▼──────┐              ┌─────────▼─────────┐           ┌────────▼┐  │
│  │ Audio Capture│              │ Model Runtime     │           │Audio Out│  │
│  │ (AVAudio)   │              │ (CoreML/GGML)     │           │(AVAudio)│  │
│  └─────────────┘              └───────────────────┘           └─────────┘  │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 1.2 Core Design Principles

**Principle 1: Pipeline-Based Processing**
- All ML operations flow through discrete pipeline stages
- Each stage has clear input/output contracts
- Stages can be independently tested and swapped

**Principle 2: Reactive State Management**
- Single source of truth for all UI state
- State changes drive UI updates automatically
- No imperative UI manipulation

**Principle 3: Async-First Architecture**
- All model inference runs on background queues
- UI thread never blocked by ML operations
- Cancellation support throughout

**Principle 4: Graceful Degradation**
- Every operation has fallback behavior
- Partial results displayed when available
- Errors don't crash the app

---

## 2. Pipeline Architecture

### 2.1 The Translation Pipeline

The core translation flow consists of three serial stages with parallel streaming potential:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        TRANSLATION PIPELINE                                  │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│   STAGE 1: ASR           STAGE 2: TRANSLATION        STAGE 3: TTS          │
│   ═════════════          ══════════════════════      ═════════════          │
│                                                                              │
│   ┌─────────────┐        ┌─────────────────────┐     ┌─────────────┐       │
│   │ Audio Input │───────▶│ Text + Language ID  │────▶│ Translated  │       │
│   │ (chunks)    │        │ + Location Context  │     │ Text        │       │
│   └─────────────┘        └─────────────────────┘     └─────────────┘       │
│          │                        │                         │               │
│          ▼                        ▼                         ▼               │
│   ┌─────────────┐        ┌─────────────────────┐     ┌─────────────┐       │
│   │ Whisper V3  │        │ TranslateGemma 4B   │     │ AVSpeech    │       │
│   │ Turbo       │        │ (quantized int4)    │     │ Synthesizer │       │
│   └─────────────┘        └─────────────────────┘     └─────────────┘       │
│          │                        │                         │               │
│          ▼                        ▼                         ▼               │
│   ┌─────────────┐        ┌─────────────────────┐     ┌─────────────┐       │
│   │ ASRResult   │        │ TranslationResult   │     │ AudioBuffer │       │
│   │ {text,      │        │ {translated,        │     │ (ready to   │       │
│   │  language,  │        │  sourceLanguage,    │     │  play)      │       │
│   │  confidence,│        │  targetLanguage,    │     └─────────────┘       │
│   │  segments}  │        │  contextUsed}       │                           │
│   └─────────────┘        └─────────────────────┘                           │
│                                                                              │
│   TIMING:                                                                    │
│   ~100-300ms              ~200-500ms                   ~50-100ms            │
│   (per 30s audio)         (per chunk)                  (synthesis)          │
│                                                                              │
│   TOTAL LATENCY: 350-900ms from speech end to translation ready            │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 2.2 Pipeline Stage Definitions

```swift
/// A pipeline stage that transforms Input to Output asynchronously
protocol PipelineStage<Input, Output> {
    associatedtype Input
    associatedtype Output

    /// Process input and produce output
    func process(_ input: Input) async throws -> Output

    /// Cancel any in-progress processing
    func cancel()

    /// Current processing state
    var state: PipelineStageState { get }

    /// Progress updates (0.0-1.0)
    var progress: AsyncStream<Double> { get }
}

enum PipelineStageState {
    case idle
    case loading          // Model loading into memory
    case ready            // Model loaded, ready for input
    case processing       // Currently processing input
    case blocked(reason: BlockedReason)  // Waiting for dependency
    case failed(Error)    // Stage failed
}

enum BlockedReason {
    case waitingForPreviousStage
    case waitingForModel
    case waitingForUserInput
    case memoryPressure
}
```

### 2.3 Pipeline Coordinator

The coordinator manages the full pipeline lifecycle:

```swift
/// Coordinates the ASR → Translation → TTS pipeline
@MainActor
final class TranslationPipelineCoordinator: ObservableObject {

    // MARK: - Published State (drives UI)

    @Published private(set) var pipelineState: PipelineState = .idle
    @Published private(set) var currentASRResult: ASRResult?
    @Published private(set) var currentTranslation: TranslationResult?
    @Published private(set) var isAudioReady: Bool = false

    // MARK: - Pipeline Stages

    private let asrStage: ASRPipelineStage
    private let translationStage: TranslationPipelineStage
    private let ttsStage: TTSPipelineStage

    // MARK: - Queue Management

    private let pipelineQueue = DispatchQueue(
        label: "com.translateapp.pipeline",
        qos: .userInitiated,
        attributes: .concurrent
    )

    private var currentTask: Task<Void, Never>?

    // MARK: - Pipeline Execution

    /// Start processing audio through the full pipeline
    func processAudio(_ audioBuffer: AVAudioPCMBuffer) {
        // Cancel any existing pipeline
        currentTask?.cancel()

        currentTask = Task { [weak self] in
            guard let self = self else { return }

            await self.updateState(.processing(.asr))

            do {
                // Stage 1: ASR
                let asrResult = try await self.asrStage.process(audioBuffer)
                await self.updateASRResult(asrResult)

                // Check for cancellation
                try Task.checkCancellation()

                await self.updateState(.processing(.translation))

                // Stage 2: Translation
                let translationInput = TranslationInput(
                    text: asrResult.text,
                    sourceLanguage: asrResult.detectedLanguage,
                    targetLanguage: self.targetLanguage,
                    locationContext: self.locationContext
                )

                let translationResult = try await self.translationStage.process(translationInput)
                await self.updateTranslation(translationResult)

                // Check for cancellation
                try Task.checkCancellation()

                await self.updateState(.processing(.tts))

                // Stage 3: TTS (prepare audio, don't play yet)
                try await self.ttsStage.prepare(translationResult.translatedText)
                await self.setAudioReady(true)

                await self.updateState(.completed)

            } catch is CancellationError {
                await self.updateState(.cancelled)
            } catch {
                await self.updateState(.failed(error))
            }
        }
    }

    /// Play the prepared translation audio
    func playTranslation() async throws {
        guard isAudioReady else {
            throw PipelineError.audioNotReady
        }

        try await ttsStage.play()
    }

    /// Cancel all pipeline processing
    func cancel() {
        currentTask?.cancel()
        asrStage.cancel()
        translationStage.cancel()
        ttsStage.cancel()
    }
}
```

### 2.4 Pipeline State Machine

```swift
enum PipelineState: Equatable {
    case idle
    case recording                      // User is speaking
    case processing(ProcessingStage)    // Pipeline running
    case completed                      // All stages done
    case cancelled                      // User cancelled
    case failed(PipelineError)          // Error occurred

    enum ProcessingStage: Equatable {
        case asr           // Speech → Text
        case translation   // Text → Translated Text
        case tts           // Text → Audio
    }
}

// State transitions visualized:
//
//  ┌───────┐    tap speak    ┌───────────┐
//  │ idle  │ ───────────────▶│ recording │
//  └───────┘                 └─────┬─────┘
//      ▲                           │
//      │                     release / pause detected
//      │                           │
//      │                           ▼
//      │                  ┌────────────────────┐
//      │                  │ processing(.asr)   │
//      │                  └─────────┬──────────┘
//      │                            │
//      │                            ▼
//      │                  ┌────────────────────────┐
//      │                  │ processing(.translation)│
//      │                  └─────────┬──────────────┘
//      │                            │
//      │                            ▼
//      │                  ┌────────────────────┐
//      │                  │ processing(.tts)   │
//      │                  └─────────┬──────────┘
//      │                            │
//      │                            ▼
//      │                  ┌───────────────────┐
//      │                  │    completed      │
//      │                  └─────────┬─────────┘
//      │                            │
//      └────────────────────────────┘
//                    new input / timeout
```

---

## 3. Model Orchestration Layer

### 3.1 Model Lifecycle Management

Models have significant memory footprints and must be managed carefully:

```swift
/// Manages ML model lifecycle (loading, unloading, memory pressure)
actor ModelOrchestrator {

    // MARK: - Model Registry

    private var loadedModels: [ModelType: any MLModel] = [:]
    private var modelLoadTasks: [ModelType: Task<any MLModel, Error>] = [:]

    // MARK: - Memory Budget

    /// Maximum memory allowed for all models (e.g., 4GB)
    private let memoryBudget: UInt64 = 4 * 1024 * 1024 * 1024

    /// Current memory used by loaded models
    private var currentMemoryUsage: UInt64 = 0

    // MARK: - Model Types & Sizes

    enum ModelType: Hashable {
        case whisperTurbo    // ~800MB
        case translateGemma  // ~2GB
        case kokoroTTS       // ~350MB (optional)

        var estimatedMemory: UInt64 {
            switch self {
            case .whisperTurbo: return 800 * 1024 * 1024
            case .translateGemma: return 2 * 1024 * 1024 * 1024
            case .kokoroTTS: return 350 * 1024 * 1024
            }
        }

        var loadPriority: Int {
            switch self {
            case .whisperTurbo: return 1    // Load first
            case .translateGemma: return 2  // Load second
            case .kokoroTTS: return 3       // Load last (optional)
            }
        }
    }

    // MARK: - Model Loading

    /// Ensure a model is loaded and ready for inference
    func ensureLoaded(_ modelType: ModelType) async throws -> any MLModel {
        // Return if already loaded
        if let model = loadedModels[modelType] {
            return model
        }

        // Return existing load task if in progress
        if let existingTask = modelLoadTasks[modelType] {
            return try await existingTask.value
        }

        // Check memory budget
        try await ensureMemoryAvailable(for: modelType)

        // Start loading
        let loadTask = Task<any MLModel, Error> {
            let model = try await loadModel(modelType)
            return model
        }

        modelLoadTasks[modelType] = loadTask

        do {
            let model = try await loadTask.value
            loadedModels[modelType] = model
            currentMemoryUsage += modelType.estimatedMemory
            modelLoadTasks[modelType] = nil
            return model
        } catch {
            modelLoadTasks[modelType] = nil
            throw error
        }
    }

    /// Unload a model to free memory
    func unload(_ modelType: ModelType) async {
        guard loadedModels[modelType] != nil else { return }

        loadedModels[modelType] = nil
        currentMemoryUsage -= modelType.estimatedMemory

        // Force GC
        autoreleasepool { }
    }

    /// Unload models to make room for a new one
    private func ensureMemoryAvailable(for modelType: ModelType) async throws {
        let requiredMemory = modelType.estimatedMemory
        let availableMemory = memoryBudget - currentMemoryUsage

        if availableMemory >= requiredMemory {
            return
        }

        // Need to unload something - pick lowest priority loaded model
        let sortedLoaded = loadedModels.keys.sorted { $0.loadPriority > $1.loadPriority }

        for unloadCandidate in sortedLoaded {
            if unloadCandidate == modelType { continue }

            await unload(unloadCandidate)

            let newAvailable = memoryBudget - currentMemoryUsage
            if newAvailable >= requiredMemory {
                return
            }
        }

        throw ModelError.insufficientMemory(
            required: requiredMemory,
            available: memoryBudget - currentMemoryUsage
        )
    }

    // MARK: - Preloading Strategy

    /// Preload models in priority order (call on app launch)
    func preloadModels() async {
        for modelType in [ModelType.whisperTurbo, .translateGemma] {
            do {
                _ = try await ensureLoaded(modelType)
            } catch {
                // Log but don't fail - models will load on demand
                Logger.models.error("Failed to preload \(modelType): \(error)")
            }
        }
    }
}
```

### 3.2 Model Inference Wrappers

```swift
/// ASR model wrapper for Whisper V3 Turbo
final class WhisperASRModel: MLModel {

    private var whisperContext: WhisperContext?
    private let inferenceQueue = DispatchQueue(label: "whisper.inference", qos: .userInitiated)

    func load() async throws {
        // Load GGML model from bundle
        guard let modelPath = Bundle.main.path(forResource: "whisper-v3-turbo", ofType: "bin") else {
            throw ModelError.modelNotFound("whisper-v3-turbo.bin")
        }

        try await withCheckedThrowingContinuation { continuation in
            inferenceQueue.async {
                do {
                    let context = try WhisperContext(modelPath: modelPath)
                    self.whisperContext = context
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func transcribe(_ audio: AVAudioPCMBuffer) async throws -> ASRResult {
        guard let context = whisperContext else {
            throw ModelError.modelNotLoaded
        }

        return try await withCheckedThrowingContinuation { continuation in
            inferenceQueue.async {
                do {
                    let result = try context.transcribe(audio)

                    let asrResult = ASRResult(
                        text: result.text,
                        detectedLanguage: result.language,
                        confidence: result.confidence,
                        segments: result.segments.map { segment in
                            ASRSegment(
                                text: segment.text,
                                startTime: segment.start,
                                endTime: segment.end
                            )
                        }
                    )

                    continuation.resume(returning: asrResult)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}

/// Translation model wrapper for TranslateGemma 4B
final class TranslateGemmaModel: MLModel {

    private var llamaContext: LlamaContext?
    private let inferenceQueue = DispatchQueue(label: "translategemma.inference", qos: .userInitiated)

    func load() async throws {
        guard let modelPath = Bundle.main.path(forResource: "translategemma-4b-int4", ofType: "gguf") else {
            throw ModelError.modelNotFound("translategemma-4b-int4.gguf")
        }

        try await withCheckedThrowingContinuation { continuation in
            inferenceQueue.async {
                do {
                    let params = LlamaModelParams()
                    params.nGpuLayers = 32  // Use ANE/GPU
                    params.useMmap = true

                    let context = try LlamaContext(modelPath: modelPath, params: params)
                    self.llamaContext = context
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func translate(_ input: TranslationInput) async throws -> TranslationResult {
        guard let context = llamaContext else {
            throw ModelError.modelNotLoaded
        }

        // Build prompt with location context
        let prompt = buildTranslationPrompt(input)

        return try await withCheckedThrowingContinuation { continuation in
            inferenceQueue.async {
                do {
                    let output = try context.generate(
                        prompt: prompt,
                        maxTokens: 256,
                        temperature: 0.3,  // Lower = more deterministic
                        stopSequences: ["\n\n", "</translation>"]
                    )

                    let result = TranslationResult(
                        originalText: input.text,
                        translatedText: output.trimmingCharacters(in: .whitespacesAndNewlines),
                        sourceLanguage: input.sourceLanguage,
                        targetLanguage: input.targetLanguage,
                        contextUsed: input.locationContext != nil
                    )

                    continuation.resume(returning: result)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func buildTranslationPrompt(_ input: TranslationInput) -> String {
        var prompt = """
        You are a professional \(input.sourceLanguage.displayName) → \(input.targetLanguage.displayName) translator.

        """

        if let context = input.locationContext {
            prompt += """
            CONTEXT:
            - User's current location: \(context.city), \(context.country)
            - Cultural context: \(context.culturalNote ?? "Standard")

            """
        }

        prompt += """
        Your goal:
        1. Accurately convey meaning and nuances of the original text
        2. Adapt phrasing to sound natural in \(input.targetLanguage.displayName)
        3. Consider cultural sensitivities and local expressions
        4. Produce ONLY the translation without commentary

        Translate the following:
        \(input.text)

        Translation:
        """

        return prompt
    }
}
```

### 3.3 Model Loading States for UI

```swift
/// Observable model loading state for UI feedback
@MainActor
final class ModelLoadingState: ObservableObject {

    @Published var whisperState: ModelState = .notLoaded
    @Published var translateGemmaState: ModelState = .notLoaded
    @Published var overallProgress: Double = 0.0

    enum ModelState: Equatable {
        case notLoaded
        case loading(progress: Double)
        case loaded
        case failed(String)

        var isReady: Bool {
            if case .loaded = self { return true }
            return false
        }
    }

    var allModelsReady: Bool {
        whisperState.isReady && translateGemmaState.isReady
    }

    var currentLoadingModel: String? {
        if case .loading = whisperState { return "Speech Recognition" }
        if case .loading = translateGemmaState { return "Translation" }
        return nil
    }
}
```

---

## 4. Async Queue System

### 4.1 Queue Architecture

```swift
/// Queue configuration for different operation types
enum OperationQueue {
    /// High-priority queue for real-time audio processing
    static let audioCapture = DispatchQueue(
        label: "com.translateapp.audio.capture",
        qos: .userInteractive
    )

    /// User-initiated queue for model inference
    static let modelInference = DispatchQueue(
        label: "com.translateapp.model.inference",
        qos: .userInitiated,
        attributes: .concurrent
    )

    /// Background queue for model loading
    static let modelLoading = DispatchQueue(
        label: "com.translateapp.model.loading",
        qos: .utility
    )

    /// Background queue for persistence
    static let persistence = DispatchQueue(
        label: "com.translateapp.persistence",
        qos: .background
    )
}
```

### 4.2 Task Queue for Pipeline Operations

```swift
/// Priority-based task queue for pipeline operations
actor PipelineTaskQueue {

    struct PipelineTask: Identifiable {
        let id: UUID
        let priority: Priority
        let operation: @Sendable () async throws -> Void
        let createdAt: Date

        enum Priority: Int, Comparable {
            case low = 0
            case normal = 1
            case high = 2
            case realtime = 3

            static func < (lhs: Priority, rhs: Priority) -> Bool {
                lhs.rawValue < rhs.rawValue
            }
        }
    }

    private var pendingTasks: [PipelineTask] = []
    private var runningTasks: [UUID: Task<Void, Error>] = [:]
    private let maxConcurrentTasks: Int

    init(maxConcurrentTasks: Int = 2) {
        self.maxConcurrentTasks = maxConcurrentTasks
    }

    /// Enqueue a task for execution
    func enqueue(
        priority: PipelineTask.Priority = .normal,
        operation: @escaping @Sendable () async throws -> Void
    ) -> UUID {
        let task = PipelineTask(
            id: UUID(),
            priority: priority,
            operation: operation,
            createdAt: Date()
        )

        pendingTasks.append(task)
        pendingTasks.sort { $0.priority > $1.priority }

        processQueue()

        return task.id
    }

    /// Cancel a specific task
    func cancel(_ taskId: UUID) {
        pendingTasks.removeAll { $0.id == taskId }
        runningTasks[taskId]?.cancel()
        runningTasks[taskId] = nil
    }

    /// Cancel all tasks
    func cancelAll() {
        pendingTasks.removeAll()
        for (_, task) in runningTasks {
            task.cancel()
        }
        runningTasks.removeAll()
    }

    /// Process pending tasks up to concurrency limit
    private func processQueue() {
        while runningTasks.count < maxConcurrentTasks, let nextTask = pendingTasks.first {
            pendingTasks.removeFirst()

            let task = Task<Void, Error> {
                try await nextTask.operation()
            }

            runningTasks[nextTask.id] = task

            Task {
                _ = try? await task.value
                await removeCompletedTask(nextTask.id)
            }
        }
    }

    private func removeCompletedTask(_ id: UUID) {
        runningTasks[id] = nil
        processQueue()
    }
}
```

### 4.3 Blocked/Waiting State Tracking

```swift
/// Tracks what operations are blocked and why
@MainActor
final class BlockedOperationsTracker: ObservableObject {

    @Published private(set) var blockedOperations: [BlockedOperation] = []

    struct BlockedOperation: Identifiable {
        let id: UUID
        let operation: String
        let reason: BlockedReason
        let blockedSince: Date
        let estimatedWait: TimeInterval?

        enum BlockedReason {
            case modelLoading(modelName: String, progress: Double)
            case memoryPressure(currentUsage: UInt64, required: UInt64)
            case waitingForPreviousStage(stageName: String)
            case userInputRequired(prompt: String)
            case audioPermissionDenied
            case locationPermissionDenied
        }
    }

    func markBlocked(
        operation: String,
        reason: BlockedOperation.BlockedReason,
        estimatedWait: TimeInterval? = nil
    ) -> UUID {
        let blocked = BlockedOperation(
            id: UUID(),
            operation: operation,
            reason: reason,
            blockedSince: Date(),
            estimatedWait: estimatedWait
        )

        blockedOperations.append(blocked)
        return blocked.id
    }

    func markUnblocked(_ id: UUID) {
        blockedOperations.removeAll { $0.id == id }
    }

    func clearAll() {
        blockedOperations.removeAll()
    }

    // For UI display
    var hasBlockedOperations: Bool {
        !blockedOperations.isEmpty
    }

    var primaryBlockedReason: String? {
        guard let first = blockedOperations.first else { return nil }

        switch first.reason {
        case .modelLoading(let name, let progress):
            return "Loading \(name)... \(Int(progress * 100))%"
        case .memoryPressure:
            return "Freeing memory..."
        case .waitingForPreviousStage(let stage):
            return "Waiting for \(stage)..."
        case .userInputRequired(let prompt):
            return prompt
        case .audioPermissionDenied:
            return "Microphone access required"
        case .locationPermissionDenied:
            return "Location access required for context"
        }
    }
}
```

---

## 5. State Management & Reactive UI

### 5.1 App State Container

```swift
/// Central state container - single source of truth
@MainActor
final class AppState: ObservableObject {

    // MARK: - Pipeline State

    @Published private(set) var pipelineState: PipelineState = .idle
    @Published private(set) var currentResult: TranslationDisplayResult?
    @Published private(set) var isPlaying: Bool = false

    // MARK: - Language State

    @Published var sourceLanguage: Language = .autoDetect
    @Published var targetLanguage: Language = .japanese

    // MARK: - Location State

    @Published private(set) var locationContext: LocationContext?
    @Published private(set) var locationStatus: LocationStatus = .unknown

    // MARK: - Model State

    @Published private(set) var modelLoadingState: ModelLoadingState
    @Published private(set) var blockedOperations: BlockedOperationsTracker

    // MARK: - History State

    @Published private(set) var translationHistory: [TranslationHistoryItem] = []
    @Published var isHistoryPanelOpen: Bool = false

    // MARK: - UI State

    @Published var showLanguageSelector: Bool = false
    @Published var showSettings: Bool = false
    @Published private(set) var animationState: AnimationState = .idle

    // MARK: - Computed Properties (for UI binding)

    var isRecording: Bool {
        if case .recording = pipelineState { return true }
        return false
    }

    var isProcessing: Bool {
        if case .processing = pipelineState { return true }
        return false
    }

    var hasResult: Bool {
        currentResult != nil
    }

    var canPlayAudio: Bool {
        guard let result = currentResult else { return false }
        return result.audioReady && !isPlaying
    }

    var targetLanguageFlag: String {
        targetLanguage.flagEmoji
    }

    // MARK: - State Updates (called by coordinators)

    func updatePipelineState(_ state: PipelineState) {
        withAnimation(.easeInOut(duration: 0.3)) {
            self.pipelineState = state
            self.animationState = state.toAnimationState
        }
    }

    func setASRResult(_ asr: ASRResult) {
        withAnimation(.easeInOut(duration: 0.3)) {
            self.currentResult = TranslationDisplayResult(
                inputText: asr.text,
                inputLanguage: asr.detectedLanguage,
                translatedText: nil,
                outputLanguage: targetLanguage,
                audioReady: false
            )
        }
    }

    func setTranslationResult(_ translation: TranslationResult) {
        withAnimation(.easeInOut(duration: 0.3)) {
            self.currentResult?.translatedText = translation.translatedText
        }
    }

    func setAudioReady(_ ready: Bool) {
        withAnimation(.easeInOut(duration: 0.2)) {
            self.currentResult?.audioReady = ready
        }
    }

    func clearResult() {
        withAnimation(.easeInOut(duration: 0.3)) {
            self.currentResult = nil
            self.pipelineState = .idle
            self.animationState = .idle
        }
    }
}

// MARK: - Display Result Model

struct TranslationDisplayResult: Identifiable {
    let id = UUID()
    let inputText: String
    let inputLanguage: Language
    var translatedText: String?
    let outputLanguage: Language
    var audioReady: Bool

    var hasTranslation: Bool {
        translatedText != nil
    }
}
```

### 5.2 Animation State Machine

```swift
/// Controls UI animations based on pipeline state
enum AnimationState {
    case idle                    // Pulsing "SPEAK" button
    case recording               // Waveform visualization
    case processingASR           // Processing indicator (stage 1)
    case processingTranslation   // Processing indicator (stage 2)
    case processingTTS           // Processing indicator (stage 3)
    case resultReady             // Card slide up, play button pulse
    case playing                 // Audio playback visualization
    case error                   // Error state animation
}

extension PipelineState {
    var toAnimationState: AnimationState {
        switch self {
        case .idle: return .idle
        case .recording: return .recording
        case .processing(let stage):
            switch stage {
            case .asr: return .processingASR
            case .translation: return .processingTranslation
            case .tts: return .processingTTS
            }
        case .completed: return .resultReady
        case .cancelled: return .idle
        case .failed: return .error
        }
    }
}
```

### 5.3 Declarative UI Components

```swift
// MARK: - Main Screen View

struct MainScreenView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var pipelineCoordinator: TranslationPipelineCoordinator

    var body: some View {
        ZStack {
            // Background
            BackgroundView()

            VStack {
                // Top bar with history and language
                TopBarView()

                Spacer()

                // Main content area - changes based on state
                MainContentView()

                Spacer()
            }

            // Bottom card overlay - appears when result ready
            if appState.hasResult {
                TranslationResultCard()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

// MARK: - Main Content (Reactive to State)

struct MainContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        switch appState.animationState {
        case .idle:
            SpeakButtonView()
                .transition(.scale.combined(with: .opacity))

        case .recording:
            RecordingWaveformView()
                .transition(.scale.combined(with: .opacity))

        case .processingASR, .processingTranslation, .processingTTS:
            ProcessingIndicatorView(stage: appState.animationState)
                .transition(.scale.combined(with: .opacity))

        case .resultReady, .playing:
            EmptyView() // Content shown in result card

        case .error:
            ErrorStateView()
                .transition(.scale.combined(with: .opacity))
        }
    }
}

// MARK: - Speak Button (Idle State)

struct SpeakButtonView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var pipelineCoordinator: TranslationPipelineCoordinator

    @State private var isPulsing = false
    @State private var rotatingLanguageIndex = 0

    let rotatingLanguages: [Language] = [.english, .spanish, .japanese, .french, .mandarin, .german, .italian, .korean]

    var body: some View {
        VStack(spacing: 24) {
            // Main SPEAK button with pulse animation
            Button(action: startRecording) {
                Text("SPEAK")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundColor(.accentColor)
                    .scaleEffect(isPulsing ? 1.08 : 1.0)
                    .shadow(color: .accentColor.opacity(0.3), radius: isPulsing ? 16 : 8)
            }
            .buttonStyle(.plain)
            .onAppear {
                withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }

            // Rotating language text
            Text(rotatingLanguages[rotatingLanguageIndex].translationOf("SPEAK"))
                .font(.system(size: 48, weight: .light))
                .foregroundColor(.secondary)
                .animation(.easeInOut(duration: 0.5), value: rotatingLanguageIndex)
                .onAppear {
                    Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
                        withAnimation {
                            rotatingLanguageIndex = (rotatingLanguageIndex + 1) % rotatingLanguages.count
                        }
                    }
                }
        }
    }

    private func startRecording() {
        pipelineCoordinator.startRecording()
    }
}

// MARK: - Translation Result Card

struct TranslationResultCard: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var pipelineCoordinator: TranslationPipelineCoordinator

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(alignment: .leading, spacing: 20) {
                // Input text section
                if let result = appState.currentResult {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(result.inputLanguage.flagEmoji)
                            Text(result.inputLanguage.displayName)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Text(result.inputText)
                            .font(.system(size: 24, weight: .medium))
                    }

                    Divider()

                    // Translation section (appears when ready)
                    if let translatedText = result.translatedText {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(result.outputLanguage.flagEmoji)
                                Text(result.outputLanguage.displayName)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Text(translatedText)
                                .font(.system(size: 28, weight: .regular))
                        }
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    } else {
                        // Loading indicator for translation
                        HStack {
                            ProgressView()
                            Text("Translating...")
                                .foregroundColor(.secondary)
                        }
                    }

                    // Play button (appears when audio ready)
                    if result.audioReady {
                        PlayTranslationButton()
                            .transition(.scale.combined(with: .opacity))
                    }

                    // Action buttons
                    HStack(spacing: 16) {
                        ActionButton(icon: "doc.on.doc", label: "Copy") {
                            copyToClipboard()
                        }

                        ActionButton(icon: "mic", label: "New") {
                            appState.clearResult()
                        }

                        ActionButton(icon: "clock", label: "History") {
                            appState.isHistoryPanelOpen = true
                        }
                    }
                }
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(.systemBackground))
                    .shadow(radius: 10)
            )
        }
    }
}

// MARK: - Play Translation Button

struct PlayTranslationButton: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var pipelineCoordinator: TranslationPipelineCoordinator

    @State private var isPulsing = false

    var body: some View {
        Button(action: playTranslation) {
            HStack {
                Image(systemName: appState.isPlaying ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                    .font(.title2)
                Text(appState.isPlaying ? "Playing..." : "Hear Translation")
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.accentColor)
                    .scaleEffect(isPulsing ? 1.05 : 1.0)
                    .shadow(color: .accentColor.opacity(0.4), radius: isPulsing ? 12 : 6)
            )
            .foregroundColor(.white)
        }
        .buttonStyle(.plain)
        .disabled(appState.isPlaying)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }

    private func playTranslation() {
        Task {
            try await pipelineCoordinator.playTranslation()
        }
    }
}
```

### 5.4 Reactive Data Flow

```swift
/// Data flow pattern using Combine for reactive updates
extension TranslationPipelineCoordinator {

    /// Stream of pipeline events for observers
    var pipelineEvents: AnyPublisher<PipelineEvent, Never> {
        pipelineEventSubject.eraseToAnyPublisher()
    }

    private let pipelineEventSubject = PassthroughSubject<PipelineEvent, Never>()

    enum PipelineEvent {
        case started
        case asrCompleted(ASRResult)
        case translationCompleted(TranslationResult)
        case audioReady
        case playbackStarted
        case playbackEnded
        case cancelled
        case failed(Error)
    }

    /// Emit events as pipeline progresses
    private func emitEvent(_ event: PipelineEvent) {
        pipelineEventSubject.send(event)
    }
}

/// View model that reacts to pipeline events
@MainActor
final class TranslationViewModel: ObservableObject {

    @Published var displayState: DisplayState = .empty

    private var cancellables = Set<AnyCancellable>()
    private let pipelineCoordinator: TranslationPipelineCoordinator

    init(pipelineCoordinator: TranslationPipelineCoordinator) {
        self.pipelineCoordinator = pipelineCoordinator

        // Subscribe to pipeline events
        pipelineCoordinator.pipelineEvents
            .receive(on: DispatchQueue.main)
            .sink { [weak self] event in
                self?.handlePipelineEvent(event)
            }
            .store(in: &cancellables)
    }

    private func handlePipelineEvent(_ event: TranslationPipelineCoordinator.PipelineEvent) {
        switch event {
        case .started:
            displayState = .recording

        case .asrCompleted(let result):
            displayState = .showingInput(result.text, result.detectedLanguage)

        case .translationCompleted(let result):
            displayState = .showingTranslation(
                input: result.originalText,
                translation: result.translatedText,
                inputLang: result.sourceLanguage,
                outputLang: result.targetLanguage
            )

        case .audioReady:
            if case .showingTranslation(let input, let translation, let inLang, let outLang) = displayState {
                displayState = .readyToPlay(
                    input: input,
                    translation: translation,
                    inputLang: inLang,
                    outputLang: outLang
                )
            }

        case .playbackStarted:
            // Transition to playing state
            break

        case .playbackEnded:
            // Return to ready state
            break

        case .cancelled:
            displayState = .empty

        case .failed(let error):
            displayState = .error(error.localizedDescription)
        }
    }

    enum DisplayState {
        case empty
        case recording
        case showingInput(String, Language)
        case showingTranslation(input: String, translation: String, inputLang: Language, outputLang: Language)
        case readyToPlay(input: String, translation: String, inputLang: Language, outputLang: Language)
        case playing(input: String, translation: String, inputLang: Language, outputLang: Language)
        case error(String)
    }
}
```

---

## 6. Core Data Types & Protocols

### 6.1 Language Types

```swift
/// Represents a language for translation
enum Language: String, CaseIterable, Codable, Identifiable {
    case autoDetect = "auto"
    case english = "en"
    case spanish = "es"
    case french = "fr"
    case german = "de"
    case italian = "it"
    case portuguese = "pt"
    case japanese = "ja"
    case korean = "ko"
    case mandarin = "zh"
    case cantonese = "yue"
    case arabic = "ar"
    case hindi = "hi"
    case russian = "ru"
    case dutch = "nl"
    case swedish = "sv"
    case polish = "pl"
    case turkish = "tr"
    case thai = "th"
    case vietnamese = "vi"
    case indonesian = "id"
    // ... additional languages

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .autoDetect: return "Auto-detect"
        case .english: return "English"
        case .spanish: return "Spanish"
        case .french: return "French"
        case .german: return "German"
        case .italian: return "Italian"
        case .portuguese: return "Portuguese"
        case .japanese: return "Japanese"
        case .korean: return "Korean"
        case .mandarin: return "Chinese (Simplified)"
        case .cantonese: return "Cantonese"
        case .arabic: return "Arabic"
        case .hindi: return "Hindi"
        case .russian: return "Russian"
        case .dutch: return "Dutch"
        case .swedish: return "Swedish"
        case .polish: return "Polish"
        case .turkish: return "Turkish"
        case .thai: return "Thai"
        case .vietnamese: return "Vietnamese"
        case .indonesian: return "Indonesian"
        }
    }

    var flagEmoji: String {
        switch self {
        case .autoDetect: return "🌍"
        case .english: return "🇬🇧"
        case .spanish: return "🇪🇸"
        case .french: return "🇫🇷"
        case .german: return "🇩🇪"
        case .italian: return "🇮🇹"
        case .portuguese: return "🇵🇹"
        case .japanese: return "🇯🇵"
        case .korean: return "🇰🇷"
        case .mandarin: return "🇨🇳"
        case .cantonese: return "🇭🇰"
        case .arabic: return "🇸🇦"
        case .hindi: return "🇮🇳"
        case .russian: return "🇷🇺"
        case .dutch: return "🇳🇱"
        case .swedish: return "🇸🇪"
        case .polish: return "🇵🇱"
        case .turkish: return "🇹🇷"
        case .thai: return "🇹🇭"
        case .vietnamese: return "🇻🇳"
        case .indonesian: return "🇮🇩"
        }
    }

    /// Returns "SPEAK" translated to this language
    func translationOf(_ word: String) -> String {
        guard word == "SPEAK" else { return word }
        switch self {
        case .spanish: return "HABLA"
        case .french: return "PARLE"
        case .german: return "SPRICH"
        case .italian: return "PARLA"
        case .portuguese: return "FALE"
        case .japanese: return "話して"
        case .korean: return "말해"
        case .mandarin: return "说话"
        case .arabic: return "تحدث"
        case .hindi: return "बोलो"
        case .russian: return "ГОВОРИ"
        default: return "SPEAK"
        }
    }

    /// Voice identifier for AVSpeechSynthesis
    var voiceIdentifier: String? {
        // Apple's voice identifiers vary by iOS version
        // Return nil to use default voice for language
        nil
    }

    /// BCP 47 language tag for TTS
    var bcp47Tag: String {
        switch self {
        case .autoDetect: return "en-US"
        case .english: return "en-US"
        case .spanish: return "es-ES"
        case .french: return "fr-FR"
        case .german: return "de-DE"
        case .italian: return "it-IT"
        case .portuguese: return "pt-BR"
        case .japanese: return "ja-JP"
        case .korean: return "ko-KR"
        case .mandarin: return "zh-CN"
        case .cantonese: return "zh-HK"
        case .arabic: return "ar-SA"
        case .hindi: return "hi-IN"
        case .russian: return "ru-RU"
        case .dutch: return "nl-NL"
        case .swedish: return "sv-SE"
        case .polish: return "pl-PL"
        case .turkish: return "tr-TR"
        case .thai: return "th-TH"
        case .vietnamese: return "vi-VN"
        case .indonesian: return "id-ID"
        }
    }
}
```

### 6.2 Result Types

```swift
/// Result from ASR stage
struct ASRResult: Equatable, Sendable {
    let text: String
    let detectedLanguage: Language
    let confidence: Double  // 0.0-1.0
    let segments: [ASRSegment]
    let processingTime: TimeInterval
}

struct ASRSegment: Equatable, Sendable {
    let text: String
    let startTime: TimeInterval
    let endTime: TimeInterval
}

/// Input to translation stage
struct TranslationInput: Equatable, Sendable {
    let text: String
    let sourceLanguage: Language
    let targetLanguage: Language
    let locationContext: LocationContext?
}

/// Result from translation stage
struct TranslationResult: Equatable, Sendable {
    let originalText: String
    let translatedText: String
    let sourceLanguage: Language
    let targetLanguage: Language
    let contextUsed: Bool
    let processingTime: TimeInterval
}

/// Location context for contextual translation
struct LocationContext: Equatable, Codable, Sendable {
    let city: String
    let country: String
    let countryCode: String
    let primaryLanguage: Language
    let culturalNote: String?
    let lastUpdated: Date

    static func from(placemark: CLPlacemark) -> LocationContext? {
        guard let city = placemark.locality,
              let country = placemark.country,
              let countryCode = placemark.isoCountryCode else {
            return nil
        }

        return LocationContext(
            city: city,
            country: country,
            countryCode: countryCode,
            primaryLanguage: Language.primaryLanguage(for: countryCode),
            culturalNote: CulturalContext.note(for: countryCode),
            lastUpdated: Date()
        )
    }
}

/// History item for translation history
struct TranslationHistoryItem: Identifiable, Codable {
    let id: UUID
    let inputText: String
    let translatedText: String
    let inputLanguage: Language
    let outputLanguage: Language
    let timestamp: Date
    let locationCity: String?
}
```

### 6.3 Error Types

```swift
/// Errors that can occur in the pipeline
enum PipelineError: LocalizedError {
    // ASR Errors
    case audioPermissionDenied
    case audioSessionFailed(underlying: Error)
    case asrModelNotLoaded
    case asrFailed(underlying: Error)
    case noSpeechDetected

    // Translation Errors
    case translationModelNotLoaded
    case translationFailed(underlying: Error)
    case unsupportedLanguagePair(source: Language, target: Language)

    // TTS Errors
    case ttsNotAvailable
    case ttsFailed(underlying: Error)
    case audioNotReady

    // General Errors
    case cancelled
    case memoryPressure
    case timeout(stage: String, duration: TimeInterval)

    var errorDescription: String? {
        switch self {
        case .audioPermissionDenied:
            return "Microphone access is required for speech recognition"
        case .audioSessionFailed(let error):
            return "Audio session error: \(error.localizedDescription)"
        case .asrModelNotLoaded:
            return "Speech recognition model is loading..."
        case .asrFailed(let error):
            return "Speech recognition failed: \(error.localizedDescription)"
        case .noSpeechDetected:
            return "No speech detected. Please try again."
        case .translationModelNotLoaded:
            return "Translation model is loading..."
        case .translationFailed(let error):
            return "Translation failed: \(error.localizedDescription)"
        case .unsupportedLanguagePair(let source, let target):
            return "Translation from \(source.displayName) to \(target.displayName) is not supported"
        case .ttsNotAvailable:
            return "Text-to-speech is not available"
        case .ttsFailed(let error):
            return "Audio playback failed: \(error.localizedDescription)"
        case .audioNotReady:
            return "Audio is still being prepared"
        case .cancelled:
            return "Operation was cancelled"
        case .memoryPressure:
            return "Device memory is low. Please close other apps."
        case .timeout(let stage, let duration):
            return "\(stage) timed out after \(Int(duration))s"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .audioPermissionDenied:
            return "Go to Settings > Privacy > Microphone to enable access"
        case .noSpeechDetected:
            return "Tap the button and speak clearly"
        case .memoryPressure:
            return "Try closing background apps and retry"
        default:
            return "Please try again"
        }
    }
}

/// Model-specific errors
enum ModelError: LocalizedError {
    case modelNotFound(String)
    case modelNotLoaded
    case loadFailed(underlying: Error)
    case inferenceFailed(underlying: Error)
    case insufficientMemory(required: UInt64, available: UInt64)

    var errorDescription: String? {
        switch self {
        case .modelNotFound(let name):
            return "Model file not found: \(name)"
        case .modelNotLoaded:
            return "Model is not loaded"
        case .loadFailed(let error):
            return "Failed to load model: \(error.localizedDescription)"
        case .inferenceFailed(let error):
            return "Model inference failed: \(error.localizedDescription)"
        case .insufficientMemory(let required, let available):
            let reqMB = required / (1024 * 1024)
            let availMB = available / (1024 * 1024)
            return "Insufficient memory: need \(reqMB)MB, have \(availMB)MB"
        }
    }
}
```

---

## 7. Function Specifications

### 7.1 Audio Capture Functions

```swift
/// Audio capture and processing service
final class AudioCaptureService {

    // MARK: - Configuration

    struct Configuration {
        let sampleRate: Double = 16000.0  // Whisper expects 16kHz
        let channelCount: Int = 1          // Mono
        let bitDepth: Int = 16
        let bufferDuration: TimeInterval = 0.1  // 100ms chunks
    }

    // MARK: - Public Interface

    /// Start capturing audio from microphone
    /// - Returns: AsyncStream of audio buffers
    func startCapture() async throws -> AsyncStream<AVAudioPCMBuffer>

    /// Stop audio capture
    func stopCapture()

    /// Get current audio level (for visualization)
    /// - Returns: RMS level 0.0-1.0
    var currentLevel: Float { get }

    /// Check microphone permission status
    static func checkPermission() async -> PermissionStatus

    /// Request microphone permission
    static func requestPermission() async -> Bool

    // MARK: - Implementation

    func startCapture() async throws -> AsyncStream<AVAudioPCMBuffer> {
        // Check permission
        guard await Self.checkPermission() == .authorized else {
            throw PipelineError.audioPermissionDenied
        }

        // Configure audio session
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)

        // Create audio engine
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: configuration.sampleRate,
            channels: AVAudioChannelCount(configuration.channelCount),
            interleaved: false
        )!

        // Return async stream of buffers
        return AsyncStream { continuation in
            inputNode.installTap(
                onBus: 0,
                bufferSize: AVAudioFrameCount(configuration.sampleRate * configuration.bufferDuration),
                format: format
            ) { buffer, time in
                continuation.yield(buffer)
            }

            do {
                try engine.start()
            } catch {
                continuation.finish()
            }

            continuation.onTermination = { _ in
                inputNode.removeTap(onBus: 0)
                engine.stop()
            }
        }
    }
}
```

### 7.2 ASR Pipeline Functions

```swift
/// ASR pipeline stage using Whisper
final class ASRPipelineStage: PipelineStage {
    typealias Input = AVAudioPCMBuffer
    typealias Output = ASRResult

    // MARK: - Public Interface

    /// Process audio buffer and return transcription
    func process(_ input: AVAudioPCMBuffer) async throws -> ASRResult

    /// Cancel current processing
    func cancel()

    /// Current processing state
    var state: PipelineStageState { get }

    /// Progress stream (0.0-1.0)
    var progress: AsyncStream<Double> { get }

    // MARK: - Configuration

    struct Configuration {
        let language: Language?  // nil = auto-detect
        let task: Task = .transcribe  // vs .translate
        let beamSize: Int = 5
        let bestOf: Int = 5
        let patience: Double = 1.0
        let lengthPenalty: Double = 1.0

        enum Task {
            case transcribe  // Keep original language
            case translate   // Translate to English
        }
    }

    // MARK: - Implementation Details

    /// Accumulate audio chunks until pause detected
    func accumulateAudio(_ buffer: AVAudioPCMBuffer) -> Bool {
        // Add to internal buffer
        // Return true if silence detected (end of utterance)
    }

    /// Run Whisper inference on accumulated audio
    private func runInference(_ audio: [Float]) async throws -> WhisperOutput {
        // Ensure model loaded
        let model = try await modelOrchestrator.ensureLoaded(.whisperTurbo)

        // Run inference
        return try await (model as! WhisperASRModel).transcribe(audio)
    }
}
```

### 7.3 Translation Pipeline Functions

```swift
/// Translation pipeline stage using TranslateGemma
final class TranslationPipelineStage: PipelineStage {
    typealias Input = TranslationInput
    typealias Output = TranslationResult

    // MARK: - Public Interface

    /// Translate input text
    func process(_ input: TranslationInput) async throws -> TranslationResult

    /// Cancel current processing
    func cancel()

    /// Current processing state
    var state: PipelineStageState { get }

    /// Progress stream (0.0-1.0) - token generation progress
    var progress: AsyncStream<Double> { get }

    // MARK: - Configuration

    struct Configuration {
        let maxOutputTokens: Int = 256
        let temperature: Double = 0.3
        let topP: Double = 0.9
        let includeLocationContext: Bool = true
    }

    // MARK: - Prompt Building

    /// Build system prompt with location context
    func buildPrompt(
        sourceLanguage: Language,
        targetLanguage: Language,
        locationContext: LocationContext?,
        inputText: String
    ) -> String {
        var prompt = """
        You are a professional \(sourceLanguage.displayName) → \(targetLanguage.displayName) translator.

        """

        if let context = locationContext, configuration.includeLocationContext {
            prompt += """
            CONTEXT:
            - User's current location: \(context.city), \(context.country)
            - Local language: \(context.primaryLanguage.displayName)
            \(context.culturalNote.map { "- Cultural note: \($0)" } ?? "")

            """
        }

        prompt += """
        Your goal:
        1. Accurately convey meaning and nuances of the original text
        2. Adapt phrasing to sound natural in \(targetLanguage.displayName)
        3. Consider cultural sensitivities and local expressions
        4. Produce ONLY the translation without commentary

        Translate:
        \(inputText)

        Translation:
        """

        return prompt
    }
}
```

### 7.4 TTS Pipeline Functions

```swift
/// TTS pipeline stage using AVSpeechSynthesizer
final class TTSPipelineStage: PipelineStage {
    typealias Input = TTSInput
    typealias Output = Void

    struct TTSInput {
        let text: String
        let language: Language
        let rate: Float  // 0.0-1.0, default 0.5
        let pitch: Float // 0.5-2.0, default 1.0
    }

    // MARK: - Public Interface

    /// Prepare audio for playback (synthesize but don't play)
    func prepare(_ input: TTSInput) async throws

    /// Play prepared audio
    func play() async throws

    /// Stop playback
    func stop()

    /// Cancel current processing
    func cancel()

    /// Current processing state
    var state: PipelineStageState { get }

    /// Playback progress (0.0-1.0)
    var playbackProgress: AsyncStream<Double> { get }

    // MARK: - Implementation

    private let synthesizer = AVSpeechSynthesizer()
    private var preparedUtterance: AVSpeechUtterance?

    func prepare(_ input: TTSInput) async throws {
        let utterance = AVSpeechUtterance(string: input.text)
        utterance.rate = input.rate
        utterance.pitchMultiplier = input.pitch

        // Select voice for language
        if let voice = AVSpeechSynthesisVoice(language: input.language.bcp47Tag) {
            utterance.voice = voice
        } else {
            // Fallback to any voice for language
            let voices = AVSpeechSynthesisVoice.speechVoices()
            if let fallbackVoice = voices.first(where: { $0.language.starts(with: input.language.rawValue) }) {
                utterance.voice = fallbackVoice
            }
        }

        preparedUtterance = utterance
    }

    func play() async throws {
        guard let utterance = preparedUtterance else {
            throw PipelineError.audioNotReady
        }

        return try await withCheckedThrowingContinuation { continuation in
            synthesizer.speak(utterance)
            // Use delegate to track completion
        }
    }
}
```

### 7.5 Location Service Functions

```swift
/// Location service for geolocation context
final class LocationService: NSObject, ObservableObject {

    @Published private(set) var currentContext: LocationContext?
    @Published private(set) var status: LocationStatus = .unknown

    enum LocationStatus {
        case unknown
        case denied
        case restricted
        case authorized
        case loading
        case error(String)
    }

    // MARK: - Public Interface

    /// Request location permission
    func requestPermission() async -> Bool

    /// Get current location context
    func getCurrentContext() async throws -> LocationContext

    /// Start monitoring location changes
    func startMonitoring()

    /// Stop monitoring
    func stopMonitoring()

    // MARK: - Implementation

    private let locationManager = CLLocationManager()
    private let geocoder = CLGeocoder()

    func getCurrentContext() async throws -> LocationContext {
        status = .loading

        // Get current location
        let location = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<CLLocation, Error>) in
            // Use location manager delegate
        }

        // Reverse geocode
        let placemarks = try await geocoder.reverseGeocodeLocation(location)

        guard let placemark = placemarks.first,
              let context = LocationContext.from(placemark: placemark) else {
            throw LocationError.geocodingFailed
        }

        self.currentContext = context
        self.status = .authorized

        return context
    }
}
```

### 7.6 History Service Functions

```swift
/// Manages translation history persistence
actor HistoryService {

    // MARK: - Public Interface

    /// Add a translation to history
    func addTranslation(_ result: TranslationResult, location: LocationContext?) async

    /// Get recent history items
    func getHistory(limit: Int = 50) async -> [TranslationHistoryItem]

    /// Clear all history
    func clearHistory() async

    /// Delete specific item
    func deleteItem(_ id: UUID) async

    /// Search history
    func search(_ query: String) async -> [TranslationHistoryItem]

    // MARK: - Storage

    private let storage: HistoryStorage
    private let maxHistoryItems = 500

    func addTranslation(_ result: TranslationResult, location: LocationContext?) async {
        let item = TranslationHistoryItem(
            id: UUID(),
            inputText: result.originalText,
            translatedText: result.translatedText,
            inputLanguage: result.sourceLanguage,
            outputLanguage: result.targetLanguage,
            timestamp: Date(),
            locationCity: location?.city
        )

        await storage.insert(item)

        // Prune old items
        await storage.pruneOldItems(keepCount: maxHistoryItems)
    }
}
```

---

## 8. Memory Management Strategy

### 8.1 Memory Budget Allocation

```
┌─────────────────────────────────────────────────────────────────┐
│                    MEMORY BUDGET (4GB)                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌─────────────────────────┐  2.0 GB                            │
│  │   TranslateGemma 4B     │  50% of budget                     │
│  │   (quantized int4)      │                                    │
│  └─────────────────────────┘                                    │
│                                                                  │
│  ┌─────────────────────────┐  0.8 GB                            │
│  │   Whisper V3 Turbo      │  20% of budget                     │
│  │   (quantized)           │                                    │
│  └─────────────────────────┘                                    │
│                                                                  │
│  ┌─────────────────────────┐  0.5 GB                            │
│  │   Audio Buffers         │  12.5% of budget                   │
│  │   (capture + playback)  │                                    │
│  └─────────────────────────┘                                    │
│                                                                  │
│  ┌─────────────────────────┐  0.3 GB                            │
│  │   UI + App Code         │  7.5% of budget                    │
│  │   (views, state, etc.)  │                                    │
│  └─────────────────────────┘                                    │
│                                                                  │
│  ┌─────────────────────────┐  0.4 GB                            │
│  │   Headroom / Overflow   │  10% of budget                     │
│  │   (for spikes)          │                                    │
│  └─────────────────────────┘                                    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 8.2 Memory Pressure Handling

```swift
/// Monitors and responds to memory pressure
final class MemoryPressureHandler {

    private let modelOrchestrator: ModelOrchestrator

    init(modelOrchestrator: ModelOrchestrator) {
        self.modelOrchestrator = modelOrchestrator

        // Listen for memory warnings
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )
    }

    @objc private func handleMemoryWarning() {
        Task {
            // Log memory state
            let memoryUsage = getMemoryUsage()
            Logger.memory.warning("Memory warning: \(memoryUsage.used / 1024 / 1024)MB used")

            // Unload non-critical models
            await modelOrchestrator.unload(.kokoroTTS)

            // Clear caches
            URLCache.shared.removeAllCachedResponses()

            // Force autoreleasepool drain
            autoreleasepool { }

            // If still critical, unload translation model (will reload on demand)
            let newUsage = getMemoryUsage()
            if newUsage.percentUsed > 0.9 {
                await modelOrchestrator.unload(.translateGemma)
            }
        }
    }

    private func getMemoryUsage() -> (used: UInt64, total: UInt64, percentUsed: Double) {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4

        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return (0, 0, 0)
        }

        let used = info.resident_size
        let total = ProcessInfo.processInfo.physicalMemory
        let percent = Double(used) / Double(total)

        return (used, total, percent)
    }
}
```

### 8.3 Audio Buffer Management

```swift
/// Manages audio buffers with ring buffer pattern
final class AudioBufferManager {

    private let bufferCount: Int
    private let bufferSize: AVAudioFrameCount
    private var buffers: [AVAudioPCMBuffer]
    private var currentIndex: Int = 0

    init(bufferCount: Int = 3, secondsPerBuffer: Double = 30.0, sampleRate: Double = 16000.0) {
        self.bufferCount = bufferCount
        self.bufferSize = AVAudioFrameCount(secondsPerBuffer * sampleRate)

        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 1,
            interleaved: false
        )!

        self.buffers = (0..<bufferCount).map { _ in
            AVAudioPCMBuffer(pcmFormat: format, frameCapacity: bufferSize)!
        }
    }

    /// Get next available buffer (ring buffer pattern)
    func getNextBuffer() -> AVAudioPCMBuffer {
        let buffer = buffers[currentIndex]
        buffer.frameLength = 0  // Reset
        currentIndex = (currentIndex + 1) % bufferCount
        return buffer
    }

    /// Release all buffers
    func releaseAll() {
        buffers.removeAll()
    }
}
```

---

## 9. Error Handling & Recovery

### 9.1 Error Recovery Strategies

```swift
/// Coordinates error recovery across the app
@MainActor
final class ErrorRecoveryCoordinator: ObservableObject {

    @Published var currentError: RecoverableError?
    @Published var isRecovering: Bool = false

    struct RecoverableError: Identifiable {
        let id = UUID()
        let error: Error
        let recoveryOptions: [RecoveryOption]
        let timestamp: Date

        enum RecoveryOption {
            case retry
            case useOfflineMode
            case skipStep
            case cancel
            case requestPermission
            case openSettings
        }
    }

    func handleError(_ error: Error, in stage: String) {
        let recoveryOptions = determineRecoveryOptions(for: error, stage: stage)

        currentError = RecoverableError(
            error: error,
            recoveryOptions: recoveryOptions,
            timestamp: Date()
        )

        // Auto-recover for certain errors
        if let autoRecovery = getAutoRecoveryAction(for: error) {
            Task {
                isRecovering = true
                await executeRecovery(autoRecovery)
                isRecovering = false
            }
        }
    }

    private func determineRecoveryOptions(for error: Error, stage: String) -> [RecoverableError.RecoveryOption] {
        switch error {
        case PipelineError.audioPermissionDenied:
            return [.requestPermission, .openSettings, .cancel]

        case PipelineError.asrModelNotLoaded, PipelineError.translationModelNotLoaded:
            return [.retry, .cancel]

        case PipelineError.noSpeechDetected:
            return [.retry, .cancel]

        case ModelError.insufficientMemory:
            return [.retry, .cancel]

        case is CancellationError:
            return []  // No recovery needed

        default:
            return [.retry, .cancel]
        }
    }

    func executeRecovery(_ option: RecoverableError.RecoveryOption) async {
        switch option {
        case .retry:
            // Re-attempt the failed operation
            break

        case .useOfflineMode:
            // Switch to degraded offline mode
            break

        case .skipStep:
            // Skip current step and continue pipeline
            break

        case .cancel:
            // Cancel entire operation
            break

        case .requestPermission:
            // Request the needed permission
            break

        case .openSettings:
            // Open iOS settings
            if let url = URL(string: UIApplication.openSettingsURLString) {
                await UIApplication.shared.open(url)
            }
        }

        currentError = nil
    }
}
```

### 9.2 Graceful Degradation Paths

```swift
/// Defines fallback behavior when components fail
enum DegradationPath {
    /// When TranslateGemma fails, fall back to simpler translation
    case translationFallback

    /// When Whisper fails, use Apple's Speech Recognition
    case asrFallback

    /// When TTS fails, show text only
    case ttsDisabled

    /// When location unavailable, skip context
    case noLocationContext
}

extension TranslationPipelineCoordinator {

    /// Attempt operation with fallback on failure
    func withFallback<T>(
        primary: () async throws -> T,
        fallback: () async throws -> T,
        degradation: DegradationPath
    ) async throws -> T {
        do {
            return try await primary()
        } catch {
            Logger.pipeline.warning("Primary failed, using fallback: \(degradation)")

            // Notify user of degraded mode
            await notifyDegradedMode(degradation)

            return try await fallback()
        }
    }

    private func notifyDegradedMode(_ path: DegradationPath) async {
        // Show non-intrusive notification
        let message: String
        switch path {
        case .translationFallback:
            message = "Using simplified translation"
        case .asrFallback:
            message = "Using system speech recognition"
        case .ttsDisabled:
            message = "Audio playback unavailable"
        case .noLocationContext:
            message = "Location context unavailable"
        }

        // Update UI state
        // Show toast or banner
    }
}
```

---

## 10. Performance Optimization

### 10.1 Performance Targets

| Metric | Target | Measurement Point |
|--------|--------|-------------------|
| Speech-to-text latency | < 300ms | End of speech → text displayed |
| Translation latency | < 500ms | Text received → translation displayed |
| TTS preparation | < 100ms | Translation ready → audio ready |
| Total pipeline | < 1s | End of speech → play button active |
| UI frame rate | 60 FPS | During all animations |
| Model load time | < 5s | App launch → ready state |
| Memory footprint | < 3.5GB | Steady state operation |

### 10.2 Optimization Techniques

```swift
/// Performance optimizations applied throughout the app
enum PerformanceOptimization {

    // MARK: - Model Optimization

    /// Use int4 quantization for TranslateGemma
    static let translateGemmaQuantization = "int4"

    /// Enable Metal acceleration for inference
    static let useMetalAcceleration = true

    /// Number of GPU layers for llama.cpp
    static let gpuLayers = 32

    /// Use memory mapping for model files
    static let useMmap = true

    // MARK: - Audio Optimization

    /// Audio sample rate (Whisper native)
    static let audioSampleRate: Double = 16000

    /// Audio buffer duration for real-time processing
    static let audioBufferDuration: TimeInterval = 0.1

    /// Voice Activity Detection threshold
    static let vadThreshold: Float = 0.01

    // MARK: - UI Optimization

    /// Maximum animations concurrent
    static let maxConcurrentAnimations = 3

    /// Debounce interval for state updates
    static let stateUpdateDebounce: TimeInterval = 0.016  // 60 FPS

    /// Use lazy loading for history list
    static let historyLazyLoadThreshold = 20
}

/// Profiler for measuring pipeline performance
final class PipelineProfiler {

    struct Measurement {
        let stage: String
        let startTime: CFAbsoluteTime
        var endTime: CFAbsoluteTime?

        var duration: TimeInterval? {
            guard let end = endTime else { return nil }
            return end - startTime
        }
    }

    private var measurements: [String: Measurement] = [:]

    func startMeasuring(_ stage: String) {
        measurements[stage] = Measurement(stage: stage, startTime: CFAbsoluteTimeGetCurrent())
    }

    func stopMeasuring(_ stage: String) {
        measurements[stage]?.endTime = CFAbsoluteTimeGetCurrent()

        if let measurement = measurements[stage], let duration = measurement.duration {
            Logger.performance.info("\(stage): \(String(format: "%.2f", duration * 1000))ms")
        }
    }

    func generateReport() -> PipelinePerformanceReport {
        PipelinePerformanceReport(
            asrDuration: measurements["asr"]?.duration,
            translationDuration: measurements["translation"]?.duration,
            ttsDuration: measurements["tts"]?.duration,
            totalDuration: measurements["total"]?.duration
        )
    }
}
```

### 10.3 Caching Strategy

```swift
/// Caches for frequently accessed data
actor CacheManager {

    // MARK: - Translation Cache

    /// Cache recent translations to avoid re-translating identical text
    private var translationCache: LRUCache<TranslationCacheKey, TranslationResult>

    struct TranslationCacheKey: Hashable {
        let text: String
        let sourceLanguage: Language
        let targetLanguage: Language
        let locationCity: String?
    }

    func cachedTranslation(for key: TranslationCacheKey) -> TranslationResult? {
        translationCache.get(key)
    }

    func cacheTranslation(_ result: TranslationResult, for key: TranslationCacheKey) {
        translationCache.set(key, value: result)
    }

    // MARK: - Location Cache

    /// Cache reverse geocoding results
    private var locationCache: [CLLocationCoordinate2D: LocationContext]

    func cachedLocation(for coordinate: CLLocationCoordinate2D) -> LocationContext? {
        // Use approximate matching (within 1km)
        locationCache.first { cachedCoord, _ in
            cachedCoord.distance(to: coordinate) < 1000
        }?.value
    }

    // MARK: - Voice Cache

    /// Cache available TTS voices
    private var availableVoices: [Language: [AVSpeechSynthesisVoice]]?

    func getVoices(for language: Language) -> [AVSpeechSynthesisVoice] {
        if availableVoices == nil {
            availableVoices = Dictionary(grouping: AVSpeechSynthesisVoice.speechVoices()) { voice in
                Language(rawValue: String(voice.language.prefix(2))) ?? .english
            }
        }
        return availableVoices?[language] ?? []
    }
}

/// Simple LRU cache implementation
final class LRUCache<Key: Hashable, Value> {
    private let maxSize: Int
    private var cache: [Key: Value] = [:]
    private var accessOrder: [Key] = []

    init(maxSize: Int = 100) {
        self.maxSize = maxSize
    }

    func get(_ key: Key) -> Value? {
        guard let value = cache[key] else { return nil }

        // Move to end (most recently used)
        accessOrder.removeAll { $0 == key }
        accessOrder.append(key)

        return value
    }

    func set(_ key: Key, value: Value) {
        cache[key] = value
        accessOrder.removeAll { $0 == key }
        accessOrder.append(key)

        // Evict if over capacity
        while cache.count > maxSize {
            if let oldest = accessOrder.first {
                cache.removeValue(forKey: oldest)
                accessOrder.removeFirst()
            }
        }
    }
}
```

---

## 11. Testing Strategy

### 11.1 Unit Tests

```swift
/// Unit tests for core components
class TranslationPipelineTests: XCTestCase {

    // MARK: - ASR Tests

    func testASRDetectsLanguage() async throws {
        let asrStage = ASRPipelineStage(model: MockWhisperModel())
        let audioBuffer = loadTestAudio("spanish_greeting.wav")

        let result = try await asrStage.process(audioBuffer)

        XCTAssertEqual(result.detectedLanguage, .spanish)
        XCTAssertGreaterThan(result.confidence, 0.8)
    }

    func testASRHandlesNoSpeech() async throws {
        let asrStage = ASRPipelineStage(model: MockWhisperModel())
        let silentAudio = generateSilentAudio(duration: 3.0)

        do {
            _ = try await asrStage.process(silentAudio)
            XCTFail("Should throw noSpeechDetected")
        } catch PipelineError.noSpeechDetected {
            // Expected
        }
    }

    // MARK: - Translation Tests

    func testTranslationWithContext() async throws {
        let translationStage = TranslationPipelineStage(model: MockTranslateGemmaModel())

        let input = TranslationInput(
            text: "Where is a good restaurant?",
            sourceLanguage: .english,
            targetLanguage: .japanese,
            locationContext: LocationContext(
                city: "Tokyo",
                country: "Japan",
                countryCode: "JP",
                primaryLanguage: .japanese,
                culturalNote: "Formal Japanese context",
                lastUpdated: Date()
            )
        )

        let result = try await translationStage.process(input)

        XCTAssertFalse(result.translatedText.isEmpty)
        XCTAssertTrue(result.contextUsed)
    }

    func testTranslationCancellation() async throws {
        let translationStage = TranslationPipelineStage(model: SlowMockModel())

        let task = Task {
            try await translationStage.process(simpleInput)
        }

        // Cancel after 100ms
        try await Task.sleep(nanoseconds: 100_000_000)
        task.cancel()

        do {
            _ = try await task.value
            XCTFail("Should be cancelled")
        } catch is CancellationError {
            // Expected
        }
    }

    // MARK: - Pipeline Integration Tests

    func testFullPipelineFlow() async throws {
        let coordinator = TranslationPipelineCoordinator(
            asrStage: MockASRStage(),
            translationStage: MockTranslationStage(),
            ttsStage: MockTTSStage()
        )

        let audioBuffer = loadTestAudio("english_question.wav")

        var states: [PipelineState] = []
        let cancellable = coordinator.$pipelineState.sink { state in
            states.append(state)
        }

        coordinator.processAudio(audioBuffer)

        // Wait for completion
        try await Task.sleep(nanoseconds: 2_000_000_000)

        XCTAssertTrue(states.contains(.processing(.asr)))
        XCTAssertTrue(states.contains(.processing(.translation)))
        XCTAssertTrue(states.contains(.processing(.tts)))
        XCTAssertTrue(states.contains(.completed))

        cancellable.cancel()
    }
}
```

### 11.2 UI Tests

```swift
/// UI tests for critical user flows
class TranslationAppUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUp() {
        app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()
    }

    func testSpeakButtonTapStartsRecording() {
        let speakButton = app.buttons["SPEAK"]
        XCTAssertTrue(speakButton.exists)

        speakButton.tap()

        // Should show recording UI
        let recordingIndicator = app.staticTexts["LISTENING..."]
        XCTAssertTrue(recordingIndicator.waitForExistence(timeout: 2))
    }

    func testTranslationResultCardAppears() {
        // Trigger mock translation
        app.buttons["Mock Translate"].tap()

        // Result card should appear
        let resultCard = app.otherElements["TranslationResultCard"]
        XCTAssertTrue(resultCard.waitForExistence(timeout: 3))

        // Should have play button
        let playButton = app.buttons["Hear Translation"]
        XCTAssertTrue(playButton.exists)
    }

    func testLanguageSelection() {
        let flagButton = app.buttons["LanguageFlag"]
        flagButton.tap()

        // Language selector should appear
        let languageSelector = app.sheets["Select Language"]
        XCTAssertTrue(languageSelector.waitForExistence(timeout: 2))

        // Select Japanese
        app.buttons["Japanese"].tap()

        // Flag should update
        XCTAssertTrue(flagButton.label.contains("🇯🇵"))
    }

    func testHistoryPanelOpens() {
        let historyButton = app.buttons["History"]
        historyButton.tap()

        let historyPanel = app.sheets["Translation History"]
        XCTAssertTrue(historyPanel.waitForExistence(timeout: 2))
    }
}
```

### 11.3 Performance Tests

```swift
/// Performance benchmarks
class TranslationPerformanceTests: XCTestCase {

    func testASRLatency() {
        measure(metrics: [XCTClockMetric()]) {
            let asrStage = ASRPipelineStage(model: loadRealWhisperModel())
            let audio = loadTestAudio("short_phrase.wav")

            let expectation = expectation(description: "ASR complete")

            Task {
                _ = try await asrStage.process(audio)
                expectation.fulfill()
            }

            wait(for: [expectation], timeout: 5)
        }
    }

    func testTranslationLatency() {
        measure(metrics: [XCTClockMetric()]) {
            let translationStage = TranslationPipelineStage(model: loadRealTranslateGemmaModel())
            let input = TranslationInput(
                text: "Hello, how are you today?",
                sourceLanguage: .english,
                targetLanguage: .japanese,
                locationContext: nil
            )

            let expectation = expectation(description: "Translation complete")

            Task {
                _ = try await translationStage.process(input)
                expectation.fulfill()
            }

            wait(for: [expectation], timeout: 5)
        }
    }

    func testMemoryUnderLoad() {
        // Measure memory during repeated translations
        let metrics: [XCTMetric] = [XCTMemoryMetric()]

        measure(metrics: metrics) {
            for _ in 0..<10 {
                // Simulate full translation cycle
                autoreleasepool {
                    performTranslationCycle()
                }
            }
        }
    }
}
```

---

## 12. Implementation Checklist

### Phase 1: Core Pipeline (MVP)

- [ ] **Project Setup**
  - [ ] Create Xcode project with SwiftUI
  - [ ] Configure Info.plist (microphone, location permissions)
  - [ ] Add whisper.cpp and llama.cpp as Swift packages
  - [ ] Set up folder structure

- [ ] **Model Integration**
  - [ ] Download and bundle Whisper V3 Turbo GGUF
  - [ ] Download and bundle TranslateGemma 4B int4 GGUF
  - [ ] Implement WhisperASRModel wrapper
  - [ ] Implement TranslateGemmaModel wrapper
  - [ ] Implement ModelOrchestrator

- [ ] **Audio Pipeline**
  - [ ] Implement AudioCaptureService
  - [ ] Implement voice activity detection
  - [ ] Implement audio buffer management
  - [ ] Test microphone capture

- [ ] **ASR Pipeline**
  - [ ] Implement ASRPipelineStage
  - [ ] Add language detection
  - [ ] Add segmentation support
  - [ ] Test with sample audio

- [ ] **Translation Pipeline**
  - [ ] Implement TranslationPipelineStage
  - [ ] Add prompt building with context
  - [ ] Test translation quality

- [ ] **TTS Pipeline**
  - [ ] Implement TTSPipelineStage
  - [ ] Configure AVSpeechSynthesizer
  - [ ] Test voice output

- [ ] **UI Implementation**
  - [ ] Main screen with SPEAK button
  - [ ] Recording state UI
  - [ ] Translation result card
  - [ ] Play button
  - [ ] Basic animations

### Phase 2: Polish & Features

- [ ] **Location Service**
  - [ ] Implement LocationService
  - [ ] Add reverse geocoding
  - [ ] Integrate location context into prompts

- [ ] **Language Selection**
  - [ ] Language selector UI
  - [ ] Voice-based language selection
  - [ ] Flag display and updates

- [ ] **History Feature**
  - [ ] Implement HistoryService
  - [ ] History panel UI
  - [ ] Replay from history

- [ ] **Animations**
  - [ ] SPEAK button pulse animation
  - [ ] Language rotation animation
  - [ ] Card slide-up animation
  - [ ] Play button glow

- [ ] **Error Handling**
  - [ ] Implement ErrorRecoveryCoordinator
  - [ ] Error UI display
  - [ ] Recovery actions

### Phase 3: Optimization

- [ ] **Performance**
  - [ ] Profile memory usage
  - [ ] Optimize model loading
  - [ ] Implement caching
  - [ ] Meet latency targets

- [ ] **Testing**
  - [ ] Unit tests for all components
  - [ ] UI tests for critical flows
  - [ ] Performance benchmarks

- [ ] **Polish**
  - [ ] Dark mode support
  - [ ] Accessibility (VoiceOver)
  - [ ] Haptic feedback
  - [ ] App icon and launch screen

---

## Appendix A: File Structure

```
TranslateApp/
├── App/
│   ├── TranslateApp.swift          # App entry point
│   └── AppDelegate.swift           # App lifecycle
│
├── Core/
│   ├── Pipeline/
│   │   ├── TranslationPipelineCoordinator.swift
│   │   ├── ASRPipelineStage.swift
│   │   ├── TranslationPipelineStage.swift
│   │   ├── TTSPipelineStage.swift
│   │   └── PipelineTypes.swift
│   │
│   ├── Models/
│   │   ├── ModelOrchestrator.swift
│   │   ├── WhisperASRModel.swift
│   │   ├── TranslateGemmaModel.swift
│   │   └── ModelTypes.swift
│   │
│   ├── Services/
│   │   ├── AudioCaptureService.swift
│   │   ├── LocationService.swift
│   │   └── HistoryService.swift
│   │
│   └── Types/
│       ├── Language.swift
│       ├── Results.swift
│       └── Errors.swift
│
├── State/
│   ├── AppState.swift
│   ├── ModelLoadingState.swift
│   └── BlockedOperationsTracker.swift
│
├── UI/
│   ├── Screens/
│   │   └── MainScreenView.swift
│   │
│   ├── Components/
│   │   ├── SpeakButtonView.swift
│   │   ├── TranslationResultCard.swift
│   │   ├── RecordingWaveformView.swift
│   │   ├── ProcessingIndicatorView.swift
│   │   ├── LanguageSelectorView.swift
│   │   ├── HistoryPanelView.swift
│   │   └── TopBarView.swift
│   │
│   └── Styles/
│       ├── AnimationStyles.swift
│       └── ColorStyles.swift
│
├── Utilities/
│   ├── CacheManager.swift
│   ├── PipelineProfiler.swift
│   ├── MemoryPressureHandler.swift
│   └── Logger.swift
│
├── Resources/
│   ├── Models/
│   │   ├── whisper-v3-turbo.bin
│   │   └── translategemma-4b-int4.gguf
│   │
│   └── Assets.xcassets/
│
└── Tests/
    ├── CoreTests/
    ├── UITests/
    └── PerformanceTests/
```

---

## Appendix B: Dependencies

```swift
// Package.swift or SPM dependencies

dependencies: [
    // Whisper inference
    .package(url: "https://github.com/ggerganov/whisper.cpp", from: "1.6.0"),

    // LLM inference (for TranslateGemma)
    .package(url: "https://github.com/ggerganov/llama.cpp", from: "3.0.0"),
]
```

---

## Appendix C: Quick Reference

### State Flow Diagram

```
┌─────────┐  tap   ┌───────────┐  stop   ┌─────────────┐
│  idle   │───────▶│ recording │────────▶│ processing  │
└─────────┘        └───────────┘         │   (ASR)     │
     ▲                                   └──────┬──────┘
     │                                          │
     │                                          ▼
     │                                   ┌─────────────┐
     │                                   │ processing  │
     │                                   │(translation)│
     │                                   └──────┬──────┘
     │                                          │
     │                                          ▼
     │                                   ┌─────────────┐
     │                                   │ processing  │
     │                                   │   (TTS)     │
     │                                   └──────┬──────┘
     │                                          │
     │                                          ▼
     │         new input              ┌─────────────────┐
     └────────────────────────────────│   completed     │
                                      └─────────────────┘
```

### Key Latency Budget

| Stage | Budget | Measured |
|-------|--------|----------|
| ASR | 300ms | TBD |
| Translation | 500ms | TBD |
| TTS Prep | 100ms | TBD |
| UI Update | 16ms | TBD |
| **Total** | **916ms** | TBD |

---

**Document Status**: Complete and ready for implementation
**Last Updated**: 2026-01-16
**Author**: Claude Code Agent
**Review Status**: Awaiting human review

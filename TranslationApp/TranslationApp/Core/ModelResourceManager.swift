//
//  ModelResourceManager.swift
//  TranslationApp
//
//  Manages On-Demand Resources (ODR) for AI model distribution.
//
//  ## Overview
//
//  This manager handles the hybrid model bundling strategy:
//  - Whisper model (~148 MB): Bundled in app
//  - Translation model (~2.32 GB): Downloaded via ODR
//
//  Using ODR keeps the App Store download under 200 MB while
//  providing the full 2.5 GB of AI models after first launch.
//
//  ## Architecture
//
//  ```
//  TranslationViewModel
//         ↓
//  ModelResourceManager (this file)
//         ├── Bundle.main (whisper: bundled)
//         └── NSBundleResourceRequest (translation: ODR)
//  ```
//
//  ## Apple On-Demand Resources
//
//  ODR is Apple's system for hosting large assets:
//  - Assets tagged in Xcode Asset Catalog
//  - Apple hosts the assets (free, no CDN needed)
//  - Downloaded on demand when app requests
//  - Can be evicted by iOS under storage pressure
//
//  ## Usage
//
//  ```swift
//  let manager = ModelResourceManager()
//
//  // Whisper always available
//  let whisperURL = manager.whisperModelURL
//
//  // Translation may need download
//  if !manager.translationModelAvailable {
//      try await manager.downloadTranslationModel()
//  }
//  let translationURL = manager.translationModelURL
//  ```
//
//  ## References
//
//  - docs/model_bundling_strategy.md: Full strategy documentation
//  - Apple: On-Demand Resources Guide
//  - ENGINEERING_PLAN.md: Model sizes and targets
//

import Foundation

// MARK: - ModelResourceManager

/// Manages AI model resources with On-Demand Resource support.
///
/// Provides a unified interface for accessing AI models regardless of
/// whether they're bundled in the app or downloaded via ODR.
///
/// ## Thread Safety
///
/// This class is @MainActor isolated for safe UI binding. Download
/// operations run on background threads but update state on main.
///
/// - Note: Call `checkModelAvailability()` early (e.g., app launch)
///   to determine if download is needed before user starts translating.
@MainActor
final class ModelResourceManager: ObservableObject {

    // MARK: - Published State

    /// Whether the translation model is available for use.
    ///
    /// `true` if:
    /// - Model is in the app bundle (bundled deployment)
    /// - Model has been downloaded via ODR and is cached
    ///
    /// `false` if model needs to be downloaded first.
    @Published private(set) var translationModelAvailable = false

    /// Download progress as a fraction (0.0 to 1.0).
    ///
    /// Updated during ODR download. Use with `ProgressView`.
    @Published private(set) var downloadProgress: Double = 0.0

    /// Current download state.
    @Published private(set) var downloadState: DownloadState = .notStarted

    /// Most recent download error, if any.
    @Published private(set) var downloadError: Error?

    /// Whether the Whisper model is available.
    ///
    /// Should always be `true` since Whisper is bundled.
    @Published private(set) var whisperModelAvailable = false

    // MARK: - Download State

    /// Represents the current state of model download.
    enum DownloadState: Equatable {
        case notStarted
        case checking
        case downloading
        case completed
        case failed(String)

        var isDownloading: Bool {
            if case .downloading = self { return true }
            return false
        }
    }

    // MARK: - Configuration

    /// Currently selected model variant.
    ///
    /// Uses DeviceCapabilities to auto-select the best variant for this device,
    /// or respects user's manual override from settings.
    @Published var selectedVariant: ModelVariant {
        didSet {
            // When variant changes, re-check availability
            checkModelAvailability()
        }
    }

    /// Whisper model filename (bundled).
    private let whisperModelName = "ggml-base.bin"

    /// ODR tag for the current variant.
    private var translationModelTag: String {
        selectedVariant.odrTag
    }

    /// Expected model filename for the current variant.
    private var translationModelName: String {
        selectedVariant.modelFileName
    }

    // MARK: - Private Properties

    /// Active ODR request (kept alive during download).
    private var resourceRequest: NSBundleResourceRequest?

    /// Progress observation token.
    private var progressObservation: NSKeyValueObservation?

    // MARK: - Initialization

    init() {
        // Initialize variant from user preference or auto-detect
        self.selectedVariant = ModelVariant.effective

        // Check bundled whisper availability immediately
        whisperModelAvailable = whisperModelURL != nil
    }

    // MARK: - Model URLs

    /// URL to the bundled Whisper model.
    ///
    /// Whisper is always bundled with the app (~148 MB) so speech
    /// recognition works immediately after install.
    ///
    /// - Returns: URL if found, nil otherwise (indicates bundle issue)
    var whisperModelURL: URL? {
        // Check bundle root
        if let path = Bundle.main.path(forResource: whisperModelName.replacingOccurrences(of: ".bin", with: ""), ofType: "bin") {
            return URL(fileURLWithPath: path)
        }

        // Check Models subdirectory
        if let path = Bundle.main.path(forResource: whisperModelName, ofType: nil, inDirectory: "Models") {
            return URL(fileURLWithPath: path)
        }

        return nil
    }

    /// URL to the translation model (if available).
    ///
    /// Returns nil if:
    /// - Model hasn't been downloaded yet
    /// - ODR asset was evicted by iOS
    /// - Bundle doesn't contain the model
    ///
    /// Always check `translationModelAvailable` before using.
    var translationModelURL: URL? {
        guard translationModelAvailable else { return nil }

        // Check bundle root
        if let path = Bundle.main.path(forResource: translationModelName.replacingOccurrences(of: ".gguf", with: ""), ofType: "gguf") {
            return URL(fileURLWithPath: path)
        }

        // Check Models subdirectory (ODR assets typically go here)
        if let path = Bundle.main.path(forResource: translationModelName, ofType: nil, inDirectory: "Models") {
            return URL(fileURLWithPath: path)
        }

        // Check Documents directory (for manual downloads)
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let documentsModelPath = documentsPath.appendingPathComponent("Models/\(translationModelName)")

        if FileManager.default.fileExists(atPath: documentsModelPath.path) {
            return documentsModelPath
        }

        return nil
    }

    // MARK: - Model Availability

    /// Check if the translation model is already available.
    ///
    /// Call this early (e.g., app launch) to determine if the user
    /// needs to download the translation model before using the app.
    ///
    /// This method:
    /// 1. Checks if model is bundled (for bundled deployments)
    /// 2. Checks if ODR asset is cached
    /// 3. Updates `translationModelAvailable` state
    ///
    /// - Note: This is a quick, non-blocking check. It doesn't download anything.
    func checkModelAvailability() {
        downloadState = .checking

        // First check if model is directly in bundle (for bundled builds)
        if translationModelURL != nil {
            translationModelAvailable = true
            downloadState = .completed
            return
        }

        // Check ODR cache
        let tags: Set<String> = [translationModelTag]
        let request = NSBundleResourceRequest(tags: tags)

        request.conditionallyBeginAccessingResources { [weak self] available in
            Task { @MainActor in
                self?.translationModelAvailable = available
                self?.downloadState = available ? .completed : .notStarted

                if available {
                    // Keep the request alive to prevent eviction during session
                    self?.resourceRequest = request
                }
            }
        }
    }

    // MARK: - Download

    /// Download the translation model via On-Demand Resources.
    ///
    /// This method:
    /// 1. Creates an ODR request for the translation-model tag
    /// 2. Sets high priority for user-initiated download
    /// 3. Monitors and publishes progress
    /// 4. Updates availability state on completion
    ///
    /// ## Progress Monitoring
    ///
    /// Observe `downloadProgress` for UI updates:
    /// ```swift
    /// ProgressView(value: manager.downloadProgress)
    ///     .progressViewStyle(.linear)
    /// ```
    ///
    /// ## Error Handling
    ///
    /// On failure, `downloadError` is set and `downloadState` becomes `.failed`.
    /// Call this method again to retry.
    ///
    /// - Throws: `ModelResourceError` if download fails
    func downloadTranslationModel() async throws {
        // Don't restart if already downloading
        guard !downloadState.isDownloading else {
            return
        }

        downloadState = .downloading
        downloadProgress = 0.0
        downloadError = nil

        let tags: Set<String> = [translationModelTag]
        let request = NSBundleResourceRequest(tags: tags)

        // Set high priority for user-initiated download
        request.loadingPriority = NSBundleResourceRequestLoadingPriorityUrgent

        // Store request to keep it alive
        resourceRequest = request

        // Observe progress
        progressObservation = request.progress.observe(\.fractionCompleted) { [weak self] progress, _ in
            Task { @MainActor in
                self?.downloadProgress = progress.fractionCompleted
            }
        }

        defer {
            progressObservation?.invalidate()
            progressObservation = nil
        }

        do {
            // This blocks until download completes or fails
            try await request.beginAccessingResources()

            // Success
            translationModelAvailable = true
            downloadProgress = 1.0
            downloadState = .completed

        } catch {
            downloadError = error
            downloadState = .failed(error.localizedDescription)
            resourceRequest = nil

            throw ModelResourceError.downloadFailed(underlying: error)
        }
    }

    /// Cancel an in-progress download.
    ///
    /// Safe to call even if not downloading.
    func cancelDownload() {
        resourceRequest?.progress.cancel()
        downloadState = .notStarted
        downloadProgress = 0.0
    }

    // MARK: - Resource Management

    /// Release ODR resources when no longer needed.
    ///
    /// Call this when:
    /// - App enters background (optional, reduces memory)
    /// - User explicitly requests to free space
    ///
    /// After calling this:
    /// - `translationModelAvailable` becomes `false`
    /// - iOS may reclaim the disk space
    /// - Next translation attempt will require re-download
    ///
    /// - Warning: Don't call this while translation is in progress.
    func releaseResources() {
        resourceRequest?.endAccessingResources()
        resourceRequest = nil
        translationModelAvailable = false
        downloadState = .notStarted
    }

    /// Get human-readable size string for the translation model.
    var translationModelSizeString: String {
        selectedVariant.fileSize
    }

    /// Get human-readable size string for the whisper model.
    var whisperModelSizeString: String {
        "148 MB"
    }

    // MARK: - Variant Management

    /// Change the selected model variant.
    ///
    /// This will:
    /// 1. Release current ODR resources
    /// 2. Update the selected variant
    /// 3. Save user preference
    /// 4. Check if new variant is available
    ///
    /// - Parameter variant: The new variant to use
    func selectVariant(_ variant: ModelVariant) {
        guard variant != selectedVariant else { return }

        // Release current resources before switching
        releaseResources()

        // Save user preference
        ModelVariant.setUserSelected(variant)

        // This triggers didSet which calls checkModelAvailability()
        selectedVariant = variant
    }

    /// Reset to auto-selected variant based on device capabilities.
    ///
    /// Clears any user override and returns to DeviceCapabilities recommendation.
    func resetToAutoVariant() {
        // Clear user preference
        ModelVariant.setUserSelected(nil)

        // Release current resources
        releaseResources()

        // Update to recommended variant
        selectedVariant = DeviceCapabilities.recommendedModelVariant
    }

    /// Device memory information for UI display.
    var deviceMemoryDescription: String {
        DeviceCapabilities.physicalMemoryDescription
    }

    /// Recommended variant for this device.
    var recommendedVariant: ModelVariant {
        DeviceCapabilities.recommendedModelVariant
    }

    /// Whether the device meets minimum requirements.
    var deviceMeetsRequirements: Bool {
        DeviceCapabilities.meetsMinimumRequirements
    }
}

// MARK: - Errors

/// Errors specific to model resource management.
enum ModelResourceError: Error, LocalizedError {
    case modelNotFound(name: String)
    case downloadFailed(underlying: Error)
    case downloadCancelled

    var errorDescription: String? {
        switch self {
        case .modelNotFound(let name):
            return "Model '\(name)' not found in bundle or downloads"
        case .downloadFailed(let underlying):
            return "Download failed: \(underlying.localizedDescription)"
        case .downloadCancelled:
            return "Download was cancelled"
        }
    }
}

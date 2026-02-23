//
//  DeviceCapabilities.swift
//  TranslationApp
//
//  Device capability detection for automatic model variant selection.
//
//  ## Overview
//
//  This file provides device capability detection to automatically select
//  the most appropriate model variant based on available RAM:
//
//  - 8+ GB RAM: Q8_0 (best quality)
//  - 6+ GB RAM: Q4_K_M (balanced)
//  - 4+ GB RAM: Q4_0 (fast/low memory)
//  - <4 GB: Not supported
//
//  ## Device Matrix
//
//  | Device           | RAM   | Auto-Selected |
//  |------------------|-------|---------------|
//  | iPhone 15 Pro    | 8 GB  | Q8_0          |
//  | iPhone 15        | 6 GB  | Q4_K_M        |
//  | iPhone 14 Pro    | 6 GB  | Q4_K_M        |
//  | iPhone 13        | 4 GB  | Q4_0          |
//  | iPhone SE (3rd)  | 4 GB  | Q4_0          |
//
//  ## References
//
//  - ModelResourceManager.swift: Uses DeviceCapabilities for variant selection
//  - TranslationViewModel.swift: Uses selected variant for model loading
//  - docs/quantization_comparison.md: Quantization details
//

import Foundation

// MARK: - DeviceCapabilities

/// Utility struct for detecting device capabilities and recommending model variants.
///
/// Uses `ProcessInfo.processInfo.physicalMemory` to detect available RAM
/// and recommend the most appropriate model quantization variant.
///
/// ## Usage
///
/// ```swift
/// // Check minimum requirements
/// guard DeviceCapabilities.meetsMinimumRequirements else {
///     showInsufficientMemoryError()
///     return
/// }
///
/// // Get recommended variant
/// let variant = DeviceCapabilities.recommendedModelVariant
/// print("Using \(variant.displayName) for this device")
/// ```
struct DeviceCapabilities {
    // MARK: - Memory Detection

    /// Physical memory in bytes.
    ///
    /// Uses ProcessInfo.processInfo.physicalMemory which returns the
    /// total physical RAM installed on the device.
    static var physicalMemory: UInt64 {
        ProcessInfo.processInfo.physicalMemory
    }

    /// Physical memory in gigabytes.
    ///
    /// Calculated as: physicalMemory / 1024^3
    static var physicalMemoryGB: Double {
        Double(physicalMemory) / 1_073_741_824.0
    }

    /// Formatted string for display (e.g., "6.0 GB").
    static var physicalMemoryDescription: String {
        String(format: "%.1f GB", physicalMemoryGB)
    }

    // MARK: - Model Selection

    /// Recommended model variant based on device capabilities.
    ///
    /// Selection criteria:
    /// - 8+ GB: Q8_0 (best quality, ~4GB model size)
    /// - 6+ GB: Q4_K_M (balanced, ~2.3GB model size)
    /// - 4+ GB: Q4_0 (fast, ~2.2GB model size)
    ///
    /// The threshold is set conservatively to leave headroom for:
    /// - iOS overhead (~1-2GB)
    /// - App working memory (~500MB)
    /// - Other background processes
    static var recommendedModelVariant: ModelVariant {
        let memoryGB = physicalMemoryGB

        if memoryGB >= 8.0 {
            return .q8_0  // Best quality for high-end devices (iPhone 15 Pro, etc.)
        } else if memoryGB >= 6.0 {
            return .q4_k_m  // Balanced for most modern devices
        } else {
            return .q4_0  // Aggressive compression for older/budget devices
        }
    }

    /// Whether the device meets minimum requirements (4GB RAM).
    ///
    /// The translation model requires at minimum:
    /// - ~2.2GB for Q4_0 model
    /// - ~1GB iOS overhead
    /// - ~0.5GB app overhead
    ///
    /// Devices with less than 4GB RAM will likely experience crashes.
    static var meetsMinimumRequirements: Bool {
        physicalMemoryGB >= 4.0
    }

    /// Maximum safe memory usage for model in megabytes.
    ///
    /// Calculated as ~60% of physical RAM to leave headroom for iOS and app.
    /// This is a conservative estimate; actual limits vary by device state.
    static var maxSafeModelMemoryMB: Int {
        Int(physicalMemoryGB * 1024 * 0.6)
    }

    // MARK: - Context Size Selection

    /// Recommended context size based on device RAM.
    ///
    /// Selection criteria:
    /// - 8+ GB: Quality (2048 tokens) - full context for long translations
    /// - 6+ GB: Balanced (1024 tokens) - good for most translations
    /// - 4+ GB: Fast (512 tokens) - minimize memory on constrained devices
    ///
    /// Context size affects:
    /// - Memory usage (~250MB to ~1GB additional)
    /// - Maximum input length
    /// - Translation quality for long text
    static var recommendedContextSize: ContextSize {
        let memoryGB = physicalMemoryGB

        if memoryGB >= 8.0 {
            return .quality  // Full context for 8GB+ devices
        } else if memoryGB >= 6.0 {
            return .balanced  // Standard context for 6GB devices
        } else {
            return .fast  // Minimal context for 4GB devices
        }
    }
}

// MARK: - ContextSize

/// Context window sizes for the translation model.
///
/// Larger context sizes allow for:
/// - Longer input text
/// - Better handling of context in translations
/// - Higher quality for complex sentences
///
/// But use more memory:
/// - Fast (512): ~250MB additional
/// - Balanced (1024): ~500MB additional
/// - Quality (2048): ~1000MB additional
///
/// ## Device Recommendations
///
/// | Device RAM | Recommended Context |
/// |------------|---------------------|
/// | 8+ GB      | Quality (2048)      |
/// | 6 GB       | Balanced (1024)     |
/// | 4 GB       | Fast (512)          |
enum ContextSize: Int, Codable, CaseIterable, Identifiable {
    case fast = 512
    case balanced = 1024
    case quality = 2048

    var id: Int { rawValue }

    // MARK: - Display Properties

    /// Human-readable name for UI display.
    var displayName: String {
        switch self {
        case .fast:
            return "Fast (512)"
        case .balanced:
            return "Balanced (1024)"
        case .quality:
            return "Quality (2048)"
        }
    }

    /// Short description for settings UI.
    var description: String {
        switch self {
        case .fast:
            return "Minimal memory, shorter inputs"
        case .balanced:
            return "Good balance of speed and quality"
        case .quality:
            return "Best quality for long translations"
        }
    }

    /// Estimated additional memory usage in MB.
    ///
    /// This is in addition to the model's base memory footprint.
    var estimatedMemoryMB: Int {
        switch self {
        case .fast:
            return 250
        case .balanced:
            return 500
        case .quality:
            return 1000
        }
    }

    /// Recommended batch size for this context.
    ///
    /// Batch size should not exceed context size.
    var recommendedBatchSize: Int {
        min(512, rawValue)
    }

    // MARK: - Capability Requirements

    /// Minimum RAM required for this context size in GB.
    var minimumRAMGB: Double {
        switch self {
        case .fast:
            return 4.0
        case .balanced:
            return 6.0
        case .quality:
            return 8.0
        }
    }

    /// Whether the current device can use this context size.
    var isAvailableOnDevice: Bool {
        DeviceCapabilities.physicalMemoryGB >= minimumRAMGB
    }
}

// MARK: - ContextSize UserDefaults Integration

extension ContextSize {
    /// Key for storing user's selected context size in UserDefaults.
    private static let userDefaultsKey = "selectedContextSize"

    /// Get user's selected context size (or nil for auto-selection).
    static var userSelected: ContextSize? {
        let rawValue = UserDefaults.standard.integer(forKey: userDefaultsKey)
        // integer returns 0 if not set; valid context sizes are all > 0
        guard rawValue > 0, let size = ContextSize(rawValue: rawValue) else {
            return nil
        }
        return size
    }

    /// Set user's selected context size.
    ///
    /// Pass nil to clear selection and return to auto-selection.
    static func setUserSelected(_ size: ContextSize?) {
        if let size = size {
            UserDefaults.standard.set(size.rawValue, forKey: userDefaultsKey)
        } else {
            UserDefaults.standard.removeObject(forKey: userDefaultsKey)
        }
    }

    /// Effective context size: user selection or auto-recommended.
    static var effective: ContextSize {
        userSelected ?? DeviceCapabilities.recommendedContextSize
    }
}

// MARK: - ModelVariant

/// Quantization variants for the TranslateGemma model.
///
/// Each variant represents a different quality/size tradeoff:
/// - Q8_0: Highest quality, largest size (~4GB)
/// - Q4_K_M: Balanced quality/size (~2.3GB)
/// - Q4_0: Smallest size, faster, lowest quality (~2.2GB)
///
/// ## Quality Comparison (from evaluation)
///
/// | Variant | BLEU Score | Model Size | Inference Speed |
/// |---------|------------|------------|-----------------|
/// | Q8_0    | 45.8       | 3.85 GB    | 23 tok/s        |
/// | Q4_K_M  | 43.8       | 2.32 GB    | 28 tok/s        |
/// | Q4_0    | 42.2       | 2.20 GB    | 32 tok/s        |
enum ModelVariant: String, Codable, CaseIterable, Identifiable {
    case q8_0 = "q8_0"
    case q4_k_m = "q4_k_m"
    case q4_0 = "q4_0"

    var id: String { rawValue }

    // MARK: - Display Properties

    /// Human-readable name for UI display.
    var displayName: String {
        switch self {
        case .q8_0:
            return "High Quality (Q8)"
        case .q4_k_m:
            return "Balanced (Q4K)"
        case .q4_0:
            return "Fast (Q4)"
        }
    }

    /// Short description for settings UI.
    var description: String {
        switch self {
        case .q8_0:
            return "Best translation quality, requires 8GB+ RAM"
        case .q4_k_m:
            return "Good quality with smaller footprint"
        case .q4_0:
            return "Fastest inference, works on all devices"
        }
    }

    /// File size for download progress display.
    var fileSize: String {
        switch self {
        case .q8_0:
            return "3.85 GB"
        case .q4_k_m:
            return "2.32 GB"
        case .q4_0:
            return "2.20 GB"
        }
    }

    /// Approximate file size in bytes.
    var fileSizeBytes: Int64 {
        switch self {
        case .q8_0:
            return 3_850_000_000
        case .q4_k_m:
            return 2_320_000_000
        case .q4_0:
            return 2_200_000_000
        }
    }

    // MARK: - File Properties

    /// GGUF model filename.
    var modelFileName: String {
        switch self {
        case .q8_0:
            return "translategemma-4b-q8_0.gguf"
        case .q4_k_m:
            return "translategemma-4b-q4_k_m.gguf"
        case .q4_0:
            return "translategemma-4b-q4_0.gguf"
        }
    }

    /// On-Demand Resources tag for this variant.
    ///
    /// Used when downloading model via ODR system.
    var odrTag: String {
        switch self {
        case .q8_0:
            return "model-q8"
        case .q4_k_m:
            return "model-q4k"
        case .q4_0:
            return "model-q4"
        }
    }

    // MARK: - Capability Requirements

    /// Minimum RAM required for this variant in GB.
    var minimumRAMGB: Double {
        switch self {
        case .q8_0:
            return 8.0
        case .q4_k_m:
            return 6.0
        case .q4_0:
            return 4.0
        }
    }

    /// Whether the current device can run this variant.
    var isAvailableOnDevice: Bool {
        DeviceCapabilities.physicalMemoryGB >= minimumRAMGB
    }
}

// MARK: - UserDefaults Integration

extension ModelVariant {
    /// Key for storing user's selected variant in UserDefaults.
    private static let userDefaultsKey = "selectedModelVariant"

    /// Get user's selected variant (or nil for auto-selection).
    ///
    /// Returns nil if user hasn't made a selection, indicating
    /// the app should use DeviceCapabilities.recommendedModelVariant.
    static var userSelected: ModelVariant? {
        guard let rawValue = UserDefaults.standard.string(forKey: userDefaultsKey),
              let variant = ModelVariant(rawValue: rawValue) else {
            return nil
        }
        return variant
    }

    /// Set user's selected variant.
    ///
    /// Pass nil to clear selection and return to auto-selection.
    static func setUserSelected(_ variant: ModelVariant?) {
        if let variant = variant {
            UserDefaults.standard.set(variant.rawValue, forKey: userDefaultsKey)
        } else {
            UserDefaults.standard.removeObject(forKey: userDefaultsKey)
        }
    }

    /// Effective variant: user selection or auto-recommended.
    ///
    /// Use this throughout the app to get the variant to use.
    static var effective: ModelVariant {
        userSelected ?? DeviceCapabilities.recommendedModelVariant
    }
}

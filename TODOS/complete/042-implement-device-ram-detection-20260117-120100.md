# TODO [042]: Implement Device RAM Detection and Model Selection

**Created**: 2026-01-17 12:01:00 UTC
**Status**: complete
**Priority**: medium
**Phase**: 3 (Enhancement)

## Description
Detect device RAM and automatically select the appropriate quantization variant. High-end devices (8GB) should use Q8_0 for best quality, while lower-RAM devices should use Q4_K_M or Q4_0.

## Requirements
- [x] Detect physical memory using ProcessInfo
- [x] Create model selection logic based on RAM
- [x] Update ModelResourceManager to handle multiple variants
- [x] Store user's quality preference (optional override)
- [x] Display current model variant in settings/debug info

---

## Execution Log

**Executed by**: Agent
**Date**: 2026-01-17 12:20:00 UTC

### Changes Made

**1. Created `DeviceCapabilities.swift` (new file)**

Provides device capability detection:
- `physicalMemory`: Total RAM in bytes
- `physicalMemoryGB`: Total RAM in GB
- `physicalMemoryDescription`: Formatted string (e.g., "6.0 GB")
- `recommendedModelVariant`: Auto-selects based on RAM
- `meetsMinimumRequirements`: Checks 4GB minimum

Selection logic:
- 8+ GB RAM → Q8_0 (best quality)
- 6+ GB RAM → Q4_K_M (balanced)
- 4+ GB RAM → Q4_0 (fast)
- <4 GB → Not supported

**2. Created `ModelVariant` enum**

Represents quantization variants:
- `q8_0`: High Quality (3.85 GB)
- `q4_k_m`: Balanced (2.32 GB)
- `q4_0`: Fast (2.20 GB)

Properties:
- `displayName`, `description`: For UI
- `fileSize`, `fileSizeBytes`: For download progress
- `modelFileName`: GGUF filename
- `odrTag`: ODR resource tag
- `minimumRAMGB`: RAM requirements
- `isAvailableOnDevice`: Checks device compatibility

UserDefaults integration:
- `userSelected`: Get user's manual override
- `setUserSelected(_:)`: Save user preference
- `effective`: Returns user selection or auto-recommended

**3. Updated `ModelResourceManager.swift`**

- Added `selectedVariant: ModelVariant` published property
- Changed model tag/filename to use variant properties
- Added `selectVariant(_:)` for manual selection
- Added `resetToAutoVariant()` to clear override
- Added device info properties for UI display

### Build Status

BUILD SUCCEEDED (xcodegen regenerated project)

### Device Matrix

| Device           | RAM   | Auto-Selected |
|------------------|-------|---------------|
| iPhone 15 Pro    | 8 GB  | Q8_0          |
| iPhone 15        | 6 GB  | Q4_K_M        |
| iPhone 14 Pro    | 6 GB  | Q4_K_M        |
| iPhone 13        | 4 GB  | Q4_0          |
| iPhone SE (3rd)  | 4 GB  | Q4_0          |

## References
- TranslationApp/TranslationApp/Core/DeviceCapabilities.swift (created)
- TranslationApp/TranslationApp/Core/ModelResourceManager.swift (modified)

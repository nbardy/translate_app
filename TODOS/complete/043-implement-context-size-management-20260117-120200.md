# TODO [043]: Implement Context Size Management

**Created**: 2026-01-17 12:02:00 UTC
**Status**: complete
**Priority**: medium
**Phase**: 7 (Multi-Context)

## Description
Implement the three context modes specified in ENGINEERING_PLAN Phase 7: Fast (512 tokens), Balanced (1024 tokens), and Quality (2048 tokens). Context size affects memory usage, speed, and translation quality for long inputs.

## Requirements
- [x] Add context size enum to Core
- [x] Update LlamaContext to accept context size parameter
- [x] Auto-select context size based on device RAM
- [x] Allow user override in settings
- [ ] Display current mode indicator in UI (requires TODO-047 Settings Screen)

---

## Execution Log

**Executed by**: Agent
**Date**: 2026-01-17 12:25:00 UTC

### Changes Made

**1. Added `ContextSize` enum to DeviceCapabilities.swift**

Three context modes:
- `fast` (512 tokens): ~250MB additional memory, minimal footprint
- `balanced` (1024 tokens): ~500MB additional memory, default
- `quality` (2048 tokens): ~1000MB additional memory, best quality

Properties:
- `displayName`, `description`: For UI display
- `estimatedMemoryMB`: Memory impact
- `recommendedBatchSize`: Optimal batch size
- `minimumRAMGB`, `isAvailableOnDevice`: Capability requirements

**2. Added auto-selection to DeviceCapabilities**

Selection logic based on RAM:
- 8+ GB RAM → Quality (2048)
- 6+ GB RAM → Balanced (1024)
- 4+ GB RAM → Fast (512)

**3. Added UserDefaults integration for ContextSize**

- `userSelected`: Get user's manual override
- `setUserSelected(_:)`: Save user preference
- `effective`: Returns user selection or auto-recommended

**4. Updated TranslateGemmaRunner**

- Added `contextSize: ContextSize` property (default: auto-selected)
- Modified `loadModel()` methods to set `context.contextSize`
- Added logging of context size on model load

### Build Status

BUILD SUCCEEDED

### Notes

LlamaContext already had a `contextSize: Int32` property. The update connects
the new ContextSize enum to this existing property.

UI display requires the Settings Screen (TODO-047) to be implemented.

## References
- TranslationApp/TranslationApp/Core/DeviceCapabilities.swift (modified)
- TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift (modified)
- TranslationApp/TranslationApp/Core/LlamaContext.swift (contextSize property at line 170)

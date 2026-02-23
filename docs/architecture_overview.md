# TranslationApp Architecture Overview

**Created:** 2026-01-17
**Status:** Complete
**Related TODO:** TODO-024

---

## Executive Summary

TranslationApp is an offline-first iOS translation app powered by:
- **TranslateGemma-4B** (via llama.cpp) for translation
- **Whisper** (via whisper.cpp) for speech recognition
- **AVSpeechSynthesizer** for text-to-speech

All ML inference runs locally on-device with no network dependency.

---

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        iOS App (SwiftUI)                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌──────────────┐    ┌─────────────────────────────────────┐   │
│  │   UI Layer   │◄───│     TranslationViewModel.swift      │   │
│  │ ContentView  │    │   - State management (recording,     │   │
│  │   .swift     │    │     translation, TTS)                │   │
│  └──────────────┘    │   - Coordinates all runners          │   │
│                      └──────────────┬──────────────────────┘   │
│                                     │                           │
│           ┌─────────────────────────┼─────────────────────────┐│
│           │                         │                         ││
│           ▼                         ▼                         ▼│
│  ┌─────────────────┐   ┌─────────────────┐   ┌──────────────┐ │
│  │ WhisperRunner   │   │TranslateGemma   │   │ AVSpeech     │ │
│  │    .swift       │   │  Runner.swift   │   │ Synthesizer  │ │
│  │ (Speech-to-Text)│   │ (Translation)   │   │ (Text-to-    │ │
│  └────────┬────────┘   └────────┬────────┘   │  Speech)     │ │
│           │                     │            └──────────────┘ │
│           ▼                     ▼                             │
│  ┌─────────────────┐   ┌─────────────────┐                    │
│  │ WhisperWrapper  │   │  LlamaContext   │                    │
│  │    .h/.m        │   │    .swift       │                    │
│  │ (Obj-C Bridge)  │   │ (C API Bridge)  │                    │
│  └────────┬────────┘   └────────┬────────┘                    │
│           │                     │                             │
└───────────┼─────────────────────┼─────────────────────────────┘
            │                     │
            ▼                     ▼
   ┌─────────────────┐   ┌─────────────────┐
   │ whisper.cpp     │   │   llama.cpp     │
   │ (xcframework)   │   │ (xcframework)   │
   │ - whisper.h     │   │ - llama.h       │
   │ - ggml (own)    │   │ - ggml (own)    │
   └─────────────────┘   └─────────────────┘
```

---

## Component Responsibilities

### UI Layer

| File | Responsibility |
|------|----------------|
| `ContentView.swift` | Main app UI with recording button and results display |
| `TranslationViewModel.swift` | Central state coordinator for all app logic |

### Core Layer

| File | Responsibility | Lines |
|------|----------------|-------|
| `LlamaContext.swift` | Direct C bridge to llama.cpp | ~326 |
| `TranslateGemmaRunner.swift` | High-level translation API with prompt engineering | ~227 |
| `WhisperWrapper.h/.m` | Objective-C wrapper for whisper.cpp | ~122 |
| `WhisperRunner.swift` | High-level speech recognition API | ~333 |
| `LocationService.swift` | GPS location for culturally-aware translations | ~350 |
| `Models.swift` | Data models (Language, TranslationHistoryItem) | ~95 |

### Bridge Headers

| File | Purpose |
|------|---------|
| `LlamaBridge.h` | Swift↔C bridge for llama.cpp and WhisperWrapper |
| `WhisperBridge.h` | Imports for Objective-C compilation |

---

## Data Flow

### Complete Translation Flow

```
User speaks
     │
     ▼
┌─────────────────────────────────────────────────────────────────┐
│ 1. AUDIO CAPTURE (AVAudioRecorder)                              │
│    Format: 16kHz mono WAV                                       │
│    Location: Temp directory                                     │
└──────────────────────────────────┬──────────────────────────────┘
                                   │
                                   ▼
┌─────────────────────────────────────────────────────────────────┐
│ 2. SPEECH RECOGNITION (WhisperRunner → WhisperWrapper)          │
│    Input: Audio file URL                                        │
│    Process: Convert to float32 → whisper_full()                 │
│    Output: TranscriptionResult { text, language, duration }     │
└──────────────────────────────────┬──────────────────────────────┘
                                   │
                                   ▼
┌─────────────────────────────────────────────────────────────────┐
│ 3. TRANSLATION (TranslateGemmaRunner → LlamaContext)            │
│    Input: text + source_lang + target_lang + location           │
│    Prompt: Gemma chat template with context                     │
│    Process: tokenize → decode → sample → detokenize             │
│    Output: Translated text string                               │
└──────────────────────────────────┬──────────────────────────────┘
                                   │
                                   ▼
┌─────────────────────────────────────────────────────────────────┐
│ 4. TEXT-TO-SPEECH (AVSpeechSynthesizer)                         │
│    Input: Translated text + target language code                │
│    Process: System TTS with language-appropriate voice          │
│    Output: Audio playback                                       │
└─────────────────────────────────────────────────────────────────┘
```

### Translation Prompt Format

```
<bos><start_of_turn>user
You are a professional English to Spanish translator.
CONTEXT:
- User's current location: Tokyo, Japan
- Translate with awareness of local culture and natural phrasing
Translate the following text naturally. Produce ONLY the translation.

Hello, how are you?<end_of_turn>
<start_of_turn>model
```

---

## C Bridging Patterns

### Pattern 1: Direct Swift↔C (LlamaContext)

llama.cpp exposes a clean C API that Swift can call directly through the bridging header.

```swift
// LlamaContext.swift
import Foundation  // llama.h imported via LlamaBridge.h

class LlamaContext {
    private var model: OpaquePointer?    // llama_model *
    private var context: OpaquePointer?  // llama_context *

    func load() throws {
        model = llama_model_load_from_file(modelPath, modelParams)
        context = llama_init_from_model(model, contextParams)
    }
}
```

**Why this works:** llama.h uses C-compatible types (`OpaquePointer`, `Int32`, `UnsafePointer`).

### Pattern 2: Objective-C Wrapper (WhisperWrapper)

whisper.cpp also has a C API, but we use an Objective-C wrapper to isolate header conflicts.

```
Swift Layer             Objective-C Layer           C Layer
────────────           ─────────────────          ────────
WhisperRunner.swift    WhisperWrapper.m           whisper.cpp
       │                      │
       │  calls               │  includes
       ▼                      ▼
  WhisperContext     →   #include "whisper.h"
  (ObjC class)                │
                              ▼
                         whisper_init()
                         whisper_full()
```

**Why this is needed:** Both llama.cpp and whisper.cpp include `ggml.h` internally. If Swift compiled both headers directly, there would be redefinition errors for types like `ggml_type`.

---

## Header Conflict Solution

### The Problem

```
LlamaBridge.h
     │
     ├── #include <llama.h>
     │        │
     │        └── internally includes ggml.h (llama's version)
     │
     └── #include "WhisperWrapper.h"
              │
              └── WhisperWrapper.m includes whisper.h
                       │
                       └── internally includes ggml.h (whisper's version)

💥 Redefinition error: GGML_TYPE_Q3_K, GGML_TYPE_Q4_K, etc.
```

### The Solution

```
LlamaBridge.h
     │
     ├── #include <llama.h>    ← llama's ggml types
     │
     └── #import "WhisperWrapper.h"  ← Objective-C interface ONLY
              │
              └── Just @interface declarations (no whisper.h)

WhisperWrapper.m (compiled separately)
     │
     └── #include "whisper.h"  ← whisper's ggml types
         (never seen by Swift)
```

**Key insight:** Objective-C's `@interface` can be declared without implementation headers. Swift sees only the clean Objective-C interface, not the underlying C dependencies.

---

## Memory Management

### Model Lifecycle

```swift
// LlamaContext lifecycle
init()          → Context created (no memory allocated)
load()          → Model loaded into memory (~2-4 GB)
generate(...)   → KV cache allocated (~50-200 MB based on context)
unload()        → All memory freed
deinit          → Calls unload() automatically
```

### Memory Ownership

| Component | Owner | Freed By |
|-----------|-------|----------|
| llama_model | LlamaContext | `llama_model_free()` in unload() |
| llama_context | LlamaContext | `llama_free()` in unload() |
| llama_sampler | LlamaContext | `llama_sampler_free()` in unload() |
| whisper_context | WhisperWrapper | `whisper_free()` in dealloc |

### KV Cache Management

```swift
// Clear KV cache before each generation
if let memory = llama_get_memory(context) {
    llama_memory_clear(memory, true)
}
```

The KV cache is automatically managed by llama.cpp but should be cleared between independent generations to prevent context bleed.

---

## State Flow

### TranslationViewModel State

```
┌─────────────────────────────────────────────────────┐
│              TranslationViewModel                   │
├─────────────────────────────────────────────────────┤
│ Recording State:                                    │
│   isRecording: Bool                                 │
│   audioRecorder: AVAudioRecorder?                   │
│   recordingURL: URL?                                │
├─────────────────────────────────────────────────────┤
│ Model State:                                        │
│   isModelLoading: Bool                              │
│   modelLoadError: String?                           │
│   isWhisperLoaded: Bool                             │
│   translationRunner: TranslateGemmaRunner?          │
│   whisperRunner: WhisperRunner                      │
├─────────────────────────────────────────────────────┤
│ Translation State:                                  │
│   inputText: String                                 │
│   translatedText: String                            │
│   sourceLanguage: Language                          │
│   targetLanguage: Language                          │
│   isTranslating: Bool                               │
├─────────────────────────────────────────────────────┤
│ UI State:                                           │
│   isShowingResults: Bool                            │
│   showLanguageSelection: Bool                       │
│   showHistory: Bool                                 │
│   translationHistory: [TranslationHistoryItem]      │
├─────────────────────────────────────────────────────┤
│ Location Context:                                   │
│   currentCity: String?                              │
│   currentCountry: String?                           │
└─────────────────────────────────────────────────────┘
```

### State Transitions

```
IDLE → toggleRecording() → RECORDING
                              │
                              ▼ stopRecording()
                          TRANSCRIBING
                              │
                              ▼ transcribeRecording()
                          TRANSLATING
                              │
                              ▼ performTranslation()
                          SHOWING_RESULTS
                              │
                              ▼ startNewInput()
                            IDLE
```

---

## Error Handling Patterns

### Graceful Degradation

```swift
// Model loading is optional - app works without it
do {
    try await runner.loadModel()
    translationRunner = runner
} catch {
    print("Failed to load TranslateGemma model: \(error)")
    modelLoadError = error.localizedDescription
    // App continues with placeholder translations
}
```

### Error Types

| Module | Error Enum | Errors |
|--------|------------|--------|
| LlamaContext | `LlamaError` | modelNotFound, modelLoadFailed, contextCreationFailed, tokenizationFailed, generationFailed |
| WhisperRunner | `WhisperError` | modelNotFound, modelLoadFailed, transcriptionFailed, audioFormatError, noAudioData, notLoaded |

### Fallback Chain

```
Real Translation
      │
      ├── Success → Show translation
      │
      └── Failure → Placeholder Translation
                         │
                         └── Hardcoded translations by language code
```

---

## xcframework Structure

### llama.xcframework

```
llama.xcframework/
├── Info.plist
├── ios-arm64/
│   ├── Headers/
│   │   ├── llama.h
│   │   ├── ggml.h
│   │   └── ...
│   └── libllama-combined.a
└── ios-arm64_x86_64-simulator/
    ├── Headers/
    │   └── (same)
    └── libllama-combined.a

Combined lib includes:
- libllama.a
- libggml.a, libggml-base.a, libggml-cpu.a, libggml-metal.a
- libggml-blas.a
- libcommon.a
```

### whisper.xcframework

```
whisper.xcframework/
├── Info.plist
├── ios-arm64/
│   ├── Headers/
│   │   ├── whisper.h
│   │   ├── ggml.h          ← whisper's version
│   │   ├── ggml-cpu.h      ← must be present
│   │   └── ggml-alloc.h    ← must be present
│   └── libwhisper_combined.a
└── ios-arm64_x86_64-simulator/
    └── (same structure)

Combined lib includes:
- libwhisper.a
- libwhisper.coreml.a       ← CoreML encoder support
- libggml.a, libggml-base.a, libggml-cpu.a, libggml-metal.a
```

---

## Build Configuration

### SDK-Conditional Library Paths (project.yml)

```yaml
configs:
  Debug:
    "LIBRARY_SEARCH_PATHS[sdk=iphoneos*]":
      - "$(PROJECT_DIR)/Frameworks/llama.xcframework/ios-arm64"
      - "$(PROJECT_DIR)/Frameworks/whisper.xcframework/ios-arm64"
    "LIBRARY_SEARCH_PATHS[sdk=iphonesimulator*]":
      - "$(PROJECT_DIR)/Frameworks/llama.xcframework/ios-arm64_x86_64-simulator"
      - "$(PROJECT_DIR)/Frameworks/whisper.xcframework/ios-arm64_x86_64-simulator"
```

This allows the same project to build for both device and simulator by selecting the appropriate library slice.

---

## References

- `TranslationApp/TranslationApp/Core/` - All core Swift files
- `agent_notes/2026-01-17_072000_simulator_build_fix.md` - Header conflict solution
- `MASTER_DESIGN.md` - Original design document
- `ENGINEERING_PLAN.md` - Implementation phases

---

**Document Status:** Complete
**Next Action:** Use this as reference for new contributors and debugging

# TODO [024]: Create Architecture Documentation

**Created**: 2026-01-17 07:26:00 UTC
**Completed**: 2026-01-17 08:45:00 UTC
**Status**: complete
**Priority**: medium
**Phase**: documentation

## Description
Create comprehensive architecture documentation explaining how the iOS translation app integrates llama.cpp and whisper.cpp via C bridges, and how data flows through the system.

## Requirements
- [x] Create `docs/architecture_overview.md`
- [x] Document component responsibilities (runners, wrappers, ViewModel)
- [x] Explain C bridging patterns (LlamaBridge.h, WhisperWrapper)
- [x] Describe memory management strategy
- [x] Document state flow through the app
- [x] Explain error handling patterns
- [x] Include ASCII diagrams of data flow

## Implementation Notes

**Key components to document:**
1. **LlamaContext.swift** - Direct C bridge to llama.cpp
2. **TranslateGemmaRunner.swift** - High-level translation API
3. **WhisperWrapper.m** - Objective-C wrapper avoiding header conflicts
4. **WhisperRunner.swift** - High-level ASR API
5. **TranslationViewModel.swift** - Main app state coordinator

**Data flow:**
```
Audio → WhisperRunner → Transcription
         ↓
TranslationViewModel → TranslateGemmaRunner → Translation
         ↓
AVSpeechSynthesizer ← TTS
```

**Header conflict solution to document:**
- Why whisper uses Obj-C wrapper (ggml.h conflicts with llama.cpp)
- How SDK-conditional paths work for device vs simulator

## Completion Criteria
- `docs/architecture_overview.md` exists and is comprehensive
- All major components documented with responsibilities
- Data flow diagram included
- Memory management patterns explained
- Header conflict solution documented

## References
- TranslationApp/TranslationApp/Core/*.swift (source files)
- agent_notes/2026-01-17_072000_simulator_build_fix.md (header conflict solution)
- MASTER_DESIGN.md (original design)

---

## Execution Log

### Documentation Created

Created `docs/architecture_overview.md` with:

1. **High-Level Architecture** - ASCII diagram showing all layers
2. **Component Responsibilities** - Table of all Swift/ObjC files
3. **Data Flow** - Complete audio→transcription→translation→TTS flow
4. **C Bridging Patterns** - Two patterns documented:
   - Direct Swift↔C (LlamaContext)
   - Objective-C Wrapper (WhisperWrapper)
5. **Header Conflict Solution** - Why and how we isolate ggml.h
6. **Memory Management** - Lifecycle and ownership
7. **State Flow** - TranslationViewModel state machine
8. **Error Handling** - Graceful degradation patterns
9. **xcframework Structure** - Both llama and whisper frameworks
10. **Build Configuration** - SDK-conditional paths

### Key Insights Documented

1. The Objective-C wrapper pattern isolates whisper's ggml.h from llama's
2. Memory is managed with RAII pattern (Swift deinit calls unload)
3. App gracefully degrades if models fail to load
4. xcframeworks need complete header sets for transitive includes

### Output

- `docs/architecture_overview.md` (~400 lines of documentation)

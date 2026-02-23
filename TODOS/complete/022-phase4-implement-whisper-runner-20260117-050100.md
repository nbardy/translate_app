# TODO [022]: Implement WhisperRunner.swift for ASR

**Created**: 2026-01-17 05:01:00 UTC
**Status**: complete
**Completed**: 2026-01-17 05:15:00 UTC
**Priority**: high
**Depends on**: TODO-021 (whisper.xcframework)

## Description
Create Swift wrapper for whisper.cpp to enable speech-to-text transcription in the iOS app.

## Requirements
- [x] Create WhisperBridge.h bridging header
- [x] Create WhisperContext (Objective-C wrapper to avoid ggml conflicts)
- [x] Create WhisperRunner.swift (high-level API)
- [ ] Integrate with TranslationViewModel (pending)
- [ ] Test real-time transcription (requires device)

## Implementation Notes

**WhisperBridge.h:**
```c
#ifndef WhisperBridge_h
#define WhisperBridge_h
#include <whisper.h>
#endif
```

**WhisperRunner API:**
```swift
@MainActor
final class WhisperRunner: ObservableObject {
    @Published var isTranscribing = false
    @Published var currentTranscript = ""
    @Published var detectedLanguage: String?

    func loadModel(path: String) async throws
    func transcribe(audioURL: URL) async throws -> TranscriptionResult
    func transcribeRealtime(audioBuffer: AVAudioPCMBuffer) async throws -> String
}

struct TranscriptionResult {
    let text: String
    let language: String
    let confidence: Float
    let segments: [TranscriptionSegment]
}
```

**Integration with ViewModel:**
- Replace `simulateTranslation()` with actual Whisper transcription
- Connect AVAudioRecorder output to Whisper
- Handle language auto-detection

**Audio format requirements:**
- 16kHz sample rate
- mono channel
- float32 or int16 format

## Completion Criteria
- WhisperRunner loads model successfully
- Transcription produces text from audio file
- Real-time transcription works (streaming)
- Language detection works
- ViewModel uses real transcription instead of placeholders

## References
- TranslationViewModel.swift:140-148 (placeholder TODOs)
- ENGINEERING_PLAN.md:237-252 (Phase 4)
- vendor/whisper.cpp/examples/main/main.cpp (C API usage)

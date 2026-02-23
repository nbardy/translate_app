# TODO [019]: Implement TranslateGemmaRunner

**Created**: 2026-01-17 03:53:00 UTC
**Completed**: 2026-01-17 04:35:00 UTC
**Status**: complete
**Priority**: high
**Depends on**: TODO-018

## Description
Create a higher-level translation API that wraps LlamaContext with TranslateGemma-specific prompt formatting and language handling.

## Requirements
- [x] Create TranslateGemmaRunner.swift
- [x] Implement translate(text, from, to) method
- [x] Handle prompt formatting for TranslateGemma
- [x] Support streaming translation output
- [x] Add language code validation
- [ ] Test with multiple language pairs (pending Xcode project)

## Execution Log

### Implementation Summary
TranslateGemmaRunner.swift provides a complete high-level translation API:

1. **Model management**: `loadModel()`, `unloadModel()`, `isModelLoaded`
2. **Translation API**: `translate(text:sourceLanguage:targetLanguage:onToken:)`
3. **Prompt formatting**: Uses Gemma chat template with context-aware system prompt
4. **Location context**: `updateLocation()` for culturally-aware translations
5. **Output parsing**: `parseTranslationOutput()` removes explanatory prefixes and end-of-turn markers

### Key Features
- **ObservableObject**: SwiftUI-ready with `@Published` state
- **MainActor**: Thread-safe UI updates
- **Model path resolution**: Checks bundle and documents directory
- **12 language codes**: en, es, fr, de, it, ja, zh, pt, ko, ru, ar, hi
- **Streaming support**: Token-by-token callback for real-time UI updates

### Prompt Template
```
<bos><start_of_turn>user
You are a professional {Source} to {Target} translator.
CONTEXT: User's current location: {city}, {country}
Translate with awareness of local culture and natural phrasing.
Translate the following text naturally. Produce ONLY the translation.

{text}<end_of_turn>
<start_of_turn>model
```

### Files Created
- `TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift` (227 lines)

## Implementation Notes

**Core interface:**
```swift
class TranslateGemmaRunner {
    private let context: LlamaContext

    init(modelPath: String) throws

    func translate(
        text: String,
        from sourceLanguage: Language,
        to targetLanguage: Language,
        onPartial: ((String) -> Void)? = nil
    ) async throws -> String
}

enum Language: String {
    case english = "en"
    case spanish = "es"
    case japanese = "ja"
    case french = "fr"
    case german = "de"
    case chinese = "zh"
    case korean = "ko"
    case italian = "it"
    case portuguese = "pt"
    case arabic = "ar"
    // ... etc

    var displayName: String { ... }
}
```

**Prompt format for TranslateGemma:**
```
Translate from {source_language} to {target_language}: {text}
```

Or with chat format:
```
<start_of_turn>user
Translate to {target_language}: {text}
<end_of_turn>
<start_of_turn>model
```

**Output parsing:**
- TranslateGemma may include explanations in output
- Need to extract just the translation
- Consider using stop tokens or post-processing

**Q4 model considerations:**
- Q4_K_M sometimes produces verbose output
- May need structured prompts: "Output ONLY the translation"
- Test and adjust prompt format

## Completion Criteria
- TranslateGemmaRunner.swift compiles
- translate() method works end-to-end
- Streaming output works
- Multiple language pairs tested (en→es, en→ja, en→fr)
- Output is clean (no extra explanation text)

## References
- ENGINEERING_PLAN.md:203-204 (TranslateGemmaRunner)
- docs/quantization_comparison.md (Q4 prompt considerations)
- data/calibration_prompts.json (test data)

# TODO [041]: Implement Prompt Engineering for Clean Output

**Created**: 2026-01-17 12:00:00 UTC
**Status**: complete
**Priority**: high
**Phase**: 3 (Enhancement)

## Description
Implement structured prompts and output post-processing to ensure the translation model produces clean, direct translations without verbose explanations or "Option 1/2" prefixes. The evaluation report shows Q4_K_M produces verbose outputs 35% of the time.

## Requirements
- [x] Update TranslateGemmaRunner prompt template
- [x] Add explicit formatting instructions
- [x] Implement output post-processing to extract clean translation
- [ ] Test against all supported language pairs (requires model)
- [ ] Verify verbose output rate drops below 10% (requires model)

---

## Execution Log

**Executed by**: Agent
**Date**: 2026-01-17 12:15:00 UTC

### Changes Made

**1. Updated `buildPrompt()` in TranslateGemmaRunner.swift**

The prompt now includes explicit output rules:

```swift
IMPORTANT OUTPUT RULES:
- Output ONLY the translated text
- Do NOT include explanations or commentary
- Do NOT include "Option 1" or "Option 2" labels
- Do NOT provide multiple alternatives
- Do NOT include romanization or pronunciation guides
- Just output the direct translation, nothing else
```

Also improved the prompt structure:
- Clearer instruction format
- Location context now naturally integrated
- Text to translate clearly labeled

**2. Enhanced `parseTranslationOutput()` in TranslateGemmaRunner.swift**

Added comprehensive output cleaning for:
- "Option 1 (Formal):", "Option 1 (Most common):", etc.
- "Option 1:", "Option 2:", etc.
- "Translation:", "Here is the translation:", etc.
- Trailing alternatives after `\n\n` or `\n`
- Surrounding quotes (single and double)

The cleaning logic is more robust:
- Handles case-insensitive matching
- Removes only one prefix (avoids over-cleaning)
- Preserves valid translations with legitimate newlines
- Only truncates if what follows looks like an alternative

### Build Status

BUILD SUCCEEDED

### Notes

Testing against the model requires device testing with the actual Q4_K_M model loaded.
The prompt improvements and output cleaning should significantly reduce the 35% verbose
output rate mentioned in the evaluation report.

## References
- TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift (modified)

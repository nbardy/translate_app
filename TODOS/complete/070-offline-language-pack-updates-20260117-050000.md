# TODO [070]: Implement Offline Language Pack Updates

**Created**: 2026-01-17 05:00:00 UTC
**Status**: complete
**Priority**: LOW
**Phase**: 3 (Enhancement)

## Description
Per MASTER_DESIGN Phase 3, allow users to download optimized language packs for better translation quality in specific language pairs. This is an enhancement over the general-purpose model.

## Requirements
- [ ] Define language pack format and storage
- [ ] Create download manager for language packs
- [ ] Implement pack selection UI
- [ ] Handle pack loading at runtime
- [ ] Show which packs are installed

## Implementation Notes

**From MASTER_DESIGN Phase 3:**
> - 🌐 Offline language pack updates

**This is an ADVANCED task - architecture first:**

The current approach uses a single TranslateGemma model for all languages.
Language packs could provide:
1. Fine-tuned LoRA adapters for specific language pairs
2. Specialized prompts for cultural context
3. Extended vocabulary/tokenizer for specific languages

**Simplified approach (recommended for MVP):**

Instead of actual model packs, implement **enhanced prompts per language**:

1. **Create language-specific prompt templates:**
```swift
// TranslationApp/Core/LanguagePacks.swift
struct LanguagePack {
    let sourceLanguage: String
    let targetLanguage: String
    let systemPrompt: String
    let culturalNotes: [String]
    let commonPhrases: [String: String] // Quick translations
}

// Built-in packs (no download needed)
let englishToJapanese = LanguagePack(
    sourceLanguage: "en",
    targetLanguage: "ja",
    systemPrompt: """
    You are a professional English to Japanese translator.
    Use polite Japanese (丁寧語) by default.
    When the speaker is clearly in a casual context, you may use plain form.
    For travel phrases, prioritize commonly understood expressions.
    """,
    culturalNotes: [
        "Japanese has multiple politeness levels",
        "Context determines formality"
    ],
    commonPhrases: [
        "Thank you": "ありがとうございます",
        "Excuse me": "すみません"
    ]
)
```

2. **Create LanguagePackManager:**
```swift
class LanguagePackManager {
    static let shared = LanguagePackManager()

    // Built-in packs
    private let builtInPacks: [String: LanguagePack] = [
        "en-ja": englishToJapanese,
        "en-es": englishToSpanish,
        "en-fr": englishToFrench,
        // etc.
    ]

    func getPack(source: String, target: String) -> LanguagePack? {
        builtInPacks["\(source)-\(target)"]
    }
}
```

3. **Use packs in translation:**
```swift
// In TranslateGemmaRunner
func buildPrompt(input: String, pack: LanguagePack?) -> String {
    if let pack = pack {
        return """
        \(pack.systemPrompt)

        Translate: \(input)
        """
    }
    return defaultPrompt(input)
}
```

4. **UI for pack management (future):**
```swift
// In SettingsView
Section("Language Packs") {
    ForEach(availablePacks) { pack in
        HStack {
            Text("\(pack.sourceFlag) → \(pack.targetFlag)")
            Spacer()
            if isInstalled(pack) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
            } else {
                Button("Get") { downloadPack(pack) }
            }
        }
    }
}
```

**Future enhancement (advanced):**
- LoRA adapters stored on-device
- Model hot-swap for specific language pairs
- Cloud sync of pack updates

**Files to create:**
1. `TranslationApp/TranslationApp/Core/LanguagePacks.swift`
2. `TranslationApp/TranslationApp/Core/LanguagePackManager.swift`

**Files to modify:**
1. `TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift` - use packs
2. `TranslationApp/TranslationApp/UI/SettingsView.swift` - show packs (optional)

## Completion Criteria
- [x] At least 5 language pack prompts defined
- [x] Packs used automatically when available
- [x] Translation quality improved for pack languages
- [ ] Settings shows which packs available (deferred - not blocking)
- [x] No network required (built-in packs)

## Completion Notes

**Completed**: 2026-01-17
**Approach**: Built-in prompt-based language packs (no model downloads)

### Files Created
1. `TranslationApp/TranslationApp/Core/LanguagePacks.swift`
   - LanguagePack struct with systemPrompt, culturalNotes, commonPhrases
   - LanguagePackManager singleton for pack lookup
   - 5 built-in packs: en→ja, en→es, en→fr, en→de, en→zh

### Files Modified
1. `TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift`
   - buildPrompt() now checks LanguagePackManager for enhanced prompts
   - Falls back to generic prompt if no pack available

### Implementation Details
- Packs are compiled into the app (no download needed)
- Each pack provides language-specific system prompts
- Prompts include cultural context and translation guidelines
- Common phrases stored for potential quick-lookup feature

### Built-in Packs
| Pack | Features |
|------|----------|
| en→ja | Polite/casual distinction, keigo awareness |
| en→es | Latin American default, tu/usted context |
| en→fr | vous/tu formality, metropolitan French |
| en→de | Sie/du formality, compound word handling |
| en→zh | Simplified Chinese, formal/informal 您/你 |

### Settings UI
Deferred to future task. Packs work automatically without UI.

## References
- MASTER_DESIGN.md:848 (Offline language pack updates)
- TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift
- TranslationApp/TranslationApp/Core/Models.swift

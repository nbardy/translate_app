//
//  LanguagePacks.swift
//  TranslationApp
//
//  Language-specific translation enhancement packs.
//
//  ## Overview
//
//  Language packs provide enhanced prompts and cultural context for
//  specific language pairs. They improve translation quality by:
//
//  - Providing language-specific system prompts
//  - Including cultural notes and context
//  - Offering common phrase translations
//
//  ## Built-in Packs
//
//  The app ships with built-in packs for common language pairs.
//  No download required - they're compiled into the app.
//
//  Supported pairs:
//  - English → Japanese (formal/polite defaults)
//  - English → Spanish (Latin American awareness)
//  - English → French (formal/informal context)
//  - English → German (formal business defaults)
//  - English → Chinese (simplified, formal)
//
//  ## Usage
//
//  ```swift
//  let packManager = LanguagePackManager.shared
//  if let pack = packManager.getPack(source: "en", target: "ja") {
//      // Use pack.systemPrompt in translation
//  }
//  ```
//
//  ## References
//
//  - MASTER_DESIGN.md: Phase 3 language pack requirement
//  - TranslateGemmaRunner.swift: Uses packs in prompt building
//

import Foundation

// MARK: - LanguagePack

/// A language pack with enhanced prompts for a specific language pair.
///
/// Each pack contains:
/// - System prompt tuned for the language pair
/// - Cultural notes for translator awareness
/// - Common phrases for quick reference
struct LanguagePack: Identifiable {
    /// Unique identifier combining source and target codes.
    var id: String { "\(sourceLanguage)-\(targetLanguage)" }

    /// ISO 639-1 source language code (e.g., "en").
    let sourceLanguage: String

    /// ISO 639-1 target language code (e.g., "ja").
    let targetLanguage: String

    /// Display name for the pack (e.g., "English → Japanese").
    let displayName: String

    /// Enhanced system prompt for this language pair.
    ///
    /// This replaces the generic translation prompt with language-specific
    /// guidance for better results.
    let systemPrompt: String

    /// Cultural notes the translator should be aware of.
    ///
    /// These aren't injected into the prompt but can be shown to users
    /// to help them understand translation choices.
    let culturalNotes: [String]

    /// Common phrases and their translations.
    ///
    /// Can be used for quick lookups without model inference.
    let commonPhrases: [String: String]
}

// MARK: - Built-in Language Packs

/// English → Japanese pack.
///
/// Features:
/// - Defaults to polite Japanese (丁寧語)
/// - Aware of politeness levels
/// - Travel phrase optimization
let englishToJapanese = LanguagePack(
    sourceLanguage: "en",
    targetLanguage: "ja",
    displayName: "English → Japanese",
    systemPrompt: """
    You are a professional English to Japanese translator specializing in natural, conversational Japanese.

    TRANSLATION GUIDELINES:
    1. Use polite Japanese (丁寧語/teineigo) by default
    2. For clearly casual contexts (friends, family), use plain form (普通体)
    3. For business/formal contexts, use keigo (敬語)
    4. Prioritize commonly understood expressions for travelers
    5. Prefer natural phrasing over literal translations

    CULTURAL AWARENESS:
    - Japanese indirect communication style
    - Importance of context in determining formality
    - Common travel situations (directions, restaurants, shops)

    Output ONLY the translated text, nothing else.
    """,
    culturalNotes: [
        "Japanese has multiple politeness levels: casual (タメ口), polite (丁寧語), and honorific (敬語)",
        "Context determines the appropriate formality level",
        "Indirect communication is preferred; avoid being too direct",
        "Silence and pauses are meaningful in Japanese conversation"
    ],
    commonPhrases: [
        "Thank you": "ありがとうございます",
        "Excuse me": "すみません",
        "Where is...?": "...はどこですか？",
        "How much?": "いくらですか？",
        "I don't understand": "わかりません",
        "Please": "お願いします",
        "Sorry": "ごめんなさい",
        "Yes": "はい",
        "No": "いいえ",
        "Hello": "こんにちは"
    ]
)

/// English → Spanish pack.
///
/// Features:
/// - Latin American Spanish awareness
/// - Regional variation sensitivity
/// - Informal tu/formal usted context
let englishToSpanish = LanguagePack(
    sourceLanguage: "en",
    targetLanguage: "es",
    displayName: "English → Spanish",
    systemPrompt: """
    You are a professional English to Spanish translator with expertise in both Latin American and Castilian Spanish.

    TRANSLATION GUIDELINES:
    1. Default to Latin American Spanish unless context suggests Spain
    2. Use "tú" (informal) for casual contexts, "usted" (formal) for business
    3. Avoid region-specific slang that might not be universally understood
    4. Preserve idiomatic meaning over literal translation

    REGIONAL AWARENESS:
    - Mexico: Most common Latin American variant
    - Spain: Use vosotros and Castilian vocabulary when appropriate
    - Argentina: Aware of voseo but don't default to it

    Output ONLY the translated text, nothing else.
    """,
    culturalNotes: [
        "Spanish has formal (usted) and informal (tú) address forms",
        "Latin American Spanish differs from Castilian Spanish in vocabulary and pronunciation",
        "Regional slang varies significantly across countries",
        "Spanish tends to be more expressive and uses longer phrases than English"
    ],
    commonPhrases: [
        "Thank you": "Gracias",
        "Excuse me": "Disculpe / Perdón",
        "Where is...?": "¿Dónde está...?",
        "How much?": "¿Cuánto cuesta?",
        "I don't understand": "No entiendo",
        "Please": "Por favor",
        "Sorry": "Lo siento",
        "Yes": "Sí",
        "No": "No",
        "Hello": "Hola"
    ]
)

/// English → French pack.
///
/// Features:
/// - Formal vous/informal tu distinction
/// - Metropolitan French as default
/// - Polite phrasing awareness
let englishToFrench = LanguagePack(
    sourceLanguage: "en",
    targetLanguage: "fr",
    displayName: "English → French",
    systemPrompt: """
    You are a professional English to French translator with expertise in natural, elegant French.

    TRANSLATION GUIDELINES:
    1. Use "vous" (formal) by default for strangers and business contexts
    2. Use "tu" (informal) only for clearly casual contexts (friends, children)
    3. Maintain French politeness conventions (always greet before asking)
    4. Preserve nuance and tone from the original

    STYLE:
    - Prefer elegant, natural French phrasing
    - Avoid overly literal translations that sound awkward
    - Metropolitan (Parisian) French as the default
    - Be aware of Quebec French differences when relevant

    Output ONLY the translated text, nothing else.
    """,
    culturalNotes: [
        "Always greet before making any request (Bonjour before asking for help)",
        "Formal 'vous' is expected with strangers; 'tu' is reserved for close relationships",
        "French communication tends to be more formal and structured than English",
        "Politeness phrases are essential and not optional"
    ],
    commonPhrases: [
        "Thank you": "Merci",
        "Excuse me": "Excusez-moi",
        "Where is...?": "Où est...?",
        "How much?": "Combien ça coûte?",
        "I don't understand": "Je ne comprends pas",
        "Please": "S'il vous plaît",
        "Sorry": "Pardon / Désolé",
        "Yes": "Oui",
        "No": "Non",
        "Hello": "Bonjour"
    ]
)

/// English → German pack.
///
/// Features:
/// - Formal Sie/informal du distinction
/// - Business German awareness
/// - Compound word handling
let englishToGerman = LanguagePack(
    sourceLanguage: "en",
    targetLanguage: "de",
    displayName: "English → German",
    systemPrompt: """
    You are a professional English to German translator with expertise in clear, precise German.

    TRANSLATION GUIDELINES:
    1. Use "Sie" (formal) by default for all adult strangers and business contexts
    2. Use "du" (informal) only for explicitly casual contexts (close friends, children)
    3. German is direct; maintain appropriate directness in translation
    4. Handle compound words naturally (German creates many compound nouns)

    STYLE:
    - Clear, precise phrasing
    - Standard High German (Hochdeutsch) as default
    - Be aware of Austrian and Swiss German variations when relevant
    - Maintain appropriate capitalization for nouns

    Output ONLY the translated text, nothing else.
    """,
    culturalNotes: [
        "Germans value directness; being too indirect can seem insincere",
        "Formal 'Sie' is the safe default; 'du' requires mutual agreement",
        "Punctuality and precision are important cultural values",
        "German creates compound nouns freely (Handschuh = hand+shoe = glove)"
    ],
    commonPhrases: [
        "Thank you": "Danke",
        "Excuse me": "Entschuldigung",
        "Where is...?": "Wo ist...?",
        "How much?": "Was kostet das?",
        "I don't understand": "Ich verstehe nicht",
        "Please": "Bitte",
        "Sorry": "Entschuldigung / Es tut mir leid",
        "Yes": "Ja",
        "No": "Nein",
        "Hello": "Hallo / Guten Tag"
    ]
)

/// English → Chinese pack.
///
/// Features:
/// - Simplified Chinese as default
/// - Formal business context awareness
/// - Measure word handling
let englishToChinese = LanguagePack(
    sourceLanguage: "en",
    targetLanguage: "zh",
    displayName: "English → Chinese",
    systemPrompt: """
    You are a professional English to Chinese translator with expertise in natural Mandarin Chinese.

    TRANSLATION GUIDELINES:
    1. Use Simplified Chinese (简体中文) by default
    2. Use formal, polite phrasing (您) for business and strangers
    3. Use informal (你) for clearly casual contexts
    4. Handle measure words (量词) correctly for nouns
    5. Maintain natural Chinese sentence structure (topic-comment)

    STYLE:
    - Clear, natural Mandarin phrasing
    - Mainland China usage as default
    - Be aware of Taiwan/Hong Kong variations when relevant
    - Avoid overly literal translations that sound unnatural

    Output ONLY the translated text, nothing else.
    """,
    culturalNotes: [
        "Chinese uses Simplified characters in Mainland China, Traditional in Taiwan/HK",
        "Formal 您 (nín) is respectful; informal 你 (nǐ) is for friends",
        "Topic-comment sentence structure differs from English SVO",
        "Measure words are required for counting nouns"
    ],
    commonPhrases: [
        "Thank you": "谢谢",
        "Excuse me": "请问 / 不好意思",
        "Where is...?": "...在哪里？",
        "How much?": "多少钱？",
        "I don't understand": "我不明白",
        "Please": "请",
        "Sorry": "对不起",
        "Yes": "是",
        "No": "不是",
        "Hello": "你好"
    ]
)

// MARK: - LanguagePackManager

/// Manages access to language packs.
///
/// Provides lookup for built-in packs by source/target language pair.
/// All packs are built-in and require no download.
///
/// ## Usage
///
/// ```swift
/// let manager = LanguagePackManager.shared
///
/// // Get a pack for a specific pair
/// if let pack = manager.getPack(source: "en", target: "ja") {
///     print(pack.systemPrompt)
/// }
///
/// // List all available packs
/// for pack in manager.availablePacks {
///     print(pack.displayName)
/// }
/// ```
final class LanguagePackManager {
    /// Shared singleton instance.
    static let shared = LanguagePackManager()

    /// Built-in language packs keyed by "source-target" ID.
    private let builtInPacks: [String: LanguagePack]

    private init() {
        let packs = [
            englishToJapanese,
            englishToSpanish,
            englishToFrench,
            englishToGerman,
            englishToChinese
        ]

        var packDict: [String: LanguagePack] = [:]
        for pack in packs {
            packDict[pack.id] = pack
        }
        builtInPacks = packDict
    }

    /// Get a language pack for a specific source/target pair.
    ///
    /// - Parameters:
    ///   - source: Source language code (ISO 639-1)
    ///   - target: Target language code (ISO 639-1)
    /// - Returns: The pack if available, nil otherwise
    func getPack(source: String, target: String) -> LanguagePack? {
        builtInPacks["\(source)-\(target)"]
    }

    /// All available language packs.
    var availablePacks: [LanguagePack] {
        Array(builtInPacks.values).sorted { $0.displayName < $1.displayName }
    }

    /// Check if a pack exists for a language pair.
    func hasPack(source: String, target: String) -> Bool {
        builtInPacks["\(source)-\(target)"] != nil
    }

    /// Get the display name for a language pair.
    ///
    /// Returns the pack's display name if available, or a generic
    /// "Source → Target" format otherwise.
    func displayName(source: String, target: String) -> String {
        if let pack = getPack(source: source, target: target) {
            return pack.displayName
        }
        return "\(source.uppercased()) → \(target.uppercased())"
    }
}

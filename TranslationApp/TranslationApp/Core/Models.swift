//
//  Models.swift
//  TranslationApp
//
//  Core data models for the translation app.
//
//  ## Overview
//
//  This file contains the fundamental data types used throughout the app:
//
//  - `Language`: Represents a supported language with metadata
//  - `TranslationHistoryItem`: Stores past translations
//
//  ## Language Support
//
//  The app supports 12 languages for translation:
//  - Western European: English, Spanish, French, German, Italian, Portuguese
//  - Asian: Japanese, Chinese (Simplified), Korean, Hindi
//  - Middle Eastern: Arabic
//  - Eastern European: Russian
//
//  ## Adding New Languages
//
//  To add a new language:
//  1. Add a static `let` constant with all required fields
//  2. Add it to the `all` array
//  3. Add TTS voice mapping in TranslationViewModel
//  4. Add country mapping in LocationService
//
//  ## References
//
//  - ISO 639-1 language codes: https://en.wikipedia.org/wiki/List_of_ISO_639-1_codes
//  - Flag emoji: Unicode regional indicator symbols
//

import Foundation

// MARK: - Language

/// Represents a language supported by the translation app.
///
/// Each language includes:
/// - ISO 639-1 code for API calls
/// - Display names (English and native)
/// - Flag emoji for visual identification
/// - Localized "speak" command for the button
///
/// ## Usage
///
/// ```swift
/// // Access predefined languages
/// let spanish = Language.spanish
/// print(spanish.code)        // "es"
/// print(spanish.nativeName)  // "Español"
///
/// // Look up by code
/// if let lang = Language.fromCode("ja") {
///     print(lang.name)  // "Japanese"
/// }
///
/// // Iterate all supported languages
/// for lang in Language.all {
///     print("\(lang.flag) \(lang.name)")
/// }
/// ```
struct Language: Identifiable, Equatable, Codable, CaseIterable {
    /// Unique identifier - uses code for stability across sessions.
    var id: String { code }

    let code: String
    let name: String
    let nativeName: String
    let flag: String
    let speakWord: String  // "SPEAK" in that language

    static var allCases: [Language] {
        Language.all
    }

    static func == (lhs: Language, rhs: Language) -> Bool {
        lhs.code == rhs.code
    }

    // MARK: - Codable

    enum CodingKeys: String, CodingKey {
        case code, name, nativeName, flag, speakWord
    }

    // Common languages
    static let english = Language(
        code: "en", name: "English", nativeName: "English",
        flag: "\u{1F1FA}\u{1F1F8}", speakWord: "SPEAK"
    )
    static let spanish = Language(
        code: "es", name: "Spanish", nativeName: "Espa\u{00F1}ol",
        flag: "\u{1F1EA}\u{1F1F8}", speakWord: "HABLA"
    )
    static let french = Language(
        code: "fr", name: "French", nativeName: "Fran\u{00E7}ais",
        flag: "\u{1F1EB}\u{1F1F7}", speakWord: "PARLE"
    )
    static let german = Language(
        code: "de", name: "German", nativeName: "Deutsch",
        flag: "\u{1F1E9}\u{1F1EA}", speakWord: "SPRECHEN"
    )
    static let italian = Language(
        code: "it", name: "Italian", nativeName: "Italiano",
        flag: "\u{1F1EE}\u{1F1F9}", speakWord: "PARLA"
    )
    static let japanese = Language(
        code: "ja", name: "Japanese", nativeName: "\u{65E5}\u{672C}\u{8A9E}",
        flag: "\u{1F1EF}\u{1F1F5}", speakWord: "\u{8A71}\u{3057}\u{3066}"
    )
    static let chinese = Language(
        code: "zh", name: "Chinese", nativeName: "\u{4E2D}\u{6587}",
        flag: "\u{1F1E8}\u{1F1F3}", speakWord: "\u{8BF4}"
    )
    static let portuguese = Language(
        code: "pt", name: "Portuguese", nativeName: "Portugu\u{00EA}s",
        flag: "\u{1F1F5}\u{1F1F9}", speakWord: "FALE"
    )
    static let korean = Language(
        code: "ko", name: "Korean", nativeName: "\u{D55C}\u{AD6D}\u{C5B4}",
        flag: "\u{1F1F0}\u{1F1F7}", speakWord: "\u{B9D0}\u{D574}"
    )
    static let russian = Language(
        code: "ru", name: "Russian", nativeName: "\u{0420}\u{0443}\u{0441}\u{0441}\u{043A}\u{0438}\u{0439}",
        flag: "\u{1F1F7}\u{1F1FA}", speakWord: "\u{0413}\u{041E}\u{0412}\u{041E}\u{0420}\u{0418}"
    )
    static let arabic = Language(
        code: "ar", name: "Arabic", nativeName: "\u{0627}\u{0644}\u{0639}\u{0631}\u{0628}\u{064A}\u{0629}",
        flag: "\u{1F1F8}\u{1F1E6}", speakWord: "\u{062A}\u{0643}\u{0644}\u{0645}"
    )
    static let hindi = Language(
        code: "hi", name: "Hindi", nativeName: "\u{0939}\u{093F}\u{0902}\u{0926}\u{0940}",
        flag: "\u{1F1EE}\u{1F1F3}", speakWord: "\u{092C}\u{094B}\u{0932}\u{094B}"
    )

    /// All supported languages
    static let all: [Language] = [
        .english, .spanish, .french, .german, .italian,
        .japanese, .chinese, .portuguese, .korean,
        .russian, .arabic, .hindi
    ]

    /// Find language by code
    static func fromCode(_ code: String) -> Language? {
        all.first { $0.code == code }
    }
}

// MARK: - TranslationHistoryItem

/// Represents a saved translation in the history.
///
/// History items are stored by TranslationViewModel and displayed in HistoryView.
/// Items are sorted by timestamp (most recent first).
///
/// ## Storage
///
/// History is persisted to UserDefaults for cross-session availability.
/// Limited to 50 items to keep storage reasonable.
///
/// ## Codable
///
/// Implements Codable for JSON serialization to UserDefaults.
struct TranslationHistoryItem: Identifiable, Codable {
    /// Unique identifier for SwiftUI list rendering.
    let id: UUID

    /// When the translation was performed.
    let timestamp: Date

    /// Original text that was translated (from speech or manual input).
    let inputText: String

    /// The resulting translation output.
    let translatedText: String

    /// Detected or selected source language.
    let sourceLanguage: Language

    /// Target language the text was translated to.
    let targetLanguage: Language
}

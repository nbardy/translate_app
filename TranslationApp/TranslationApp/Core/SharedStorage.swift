//
//  SharedStorage.swift
//  TranslationApp
//
//  Shared storage for widget and main app communication.
//
//  Uses App Group container to share user preferences between
//  the main app and the home screen widget.
//

import Foundation

/// Keys for shared UserDefaults storage.
enum SharedStorageKeys {
    static let targetLanguageCode = "targetLanguageCode"
    static let lastTranslationInput = "lastTranslationInput"
    static let lastTranslationOutput = "lastTranslationOutput"
}

/// App Group identifier for shared container.
/// Must match the App Group capability in both the main app and widget extension.
let appGroupIdentifier = "group.com.translate.TranslationApp"

/// Shared UserDefaults for widget communication.
///
/// Returns the App Group shared container if available,
/// otherwise falls back to standard UserDefaults.
var sharedDefaults: UserDefaults {
    UserDefaults(suiteName: appGroupIdentifier) ?? .standard
}

// MARK: - Shared Storage Utilities

extension Language {
    /// Save this language as the current target to shared storage.
    func saveAsTargetLanguage() {
        sharedDefaults.set(code, forKey: SharedStorageKeys.targetLanguageCode)
    }

    /// Load the target language from shared storage.
    static func loadTargetLanguage() -> Language {
        guard let code = sharedDefaults.string(forKey: SharedStorageKeys.targetLanguageCode),
              let language = Language.fromCode(code) else {
            return .spanish // Default target
        }
        return language
    }
}

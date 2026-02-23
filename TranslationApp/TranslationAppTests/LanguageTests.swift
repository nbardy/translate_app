//
//  LanguageTests.swift
//  TranslationAppTests
//
//  Unit tests for Language model and related functionality.
//

import XCTest
@testable import TranslationApp

final class LanguageTests: XCTestCase {

    // MARK: - Language Properties

    func testLanguagePropertiesEnglish() {
        let lang = Language.english
        XCTAssertEqual(lang.code, "en")
        XCTAssertEqual(lang.name, "English")
        XCTAssertEqual(lang.nativeName, "English")
        XCTAssertEqual(lang.speakWord, "SPEAK")
        XCTAssertFalse(lang.flag.isEmpty)
    }

    func testLanguagePropertiesSpanish() {
        let lang = Language.spanish
        XCTAssertEqual(lang.code, "es")
        XCTAssertEqual(lang.name, "Spanish")
        XCTAssertEqual(lang.nativeName, "Español")
        XCTAssertEqual(lang.speakWord, "HABLA")
    }

    func testLanguagePropertiesJapanese() {
        let lang = Language.japanese
        XCTAssertEqual(lang.code, "ja")
        XCTAssertEqual(lang.name, "Japanese")
        XCTAssertEqual(lang.nativeName, "日本語")
        XCTAssertEqual(lang.speakWord, "話して")
    }

    // MARK: - Language Lookup

    func testFromCodeValidCodes() {
        XCTAssertEqual(Language.fromCode("en"), .english)
        XCTAssertEqual(Language.fromCode("es"), .spanish)
        XCTAssertEqual(Language.fromCode("fr"), .french)
        XCTAssertEqual(Language.fromCode("de"), .german)
        XCTAssertEqual(Language.fromCode("it"), .italian)
        XCTAssertEqual(Language.fromCode("ja"), .japanese)
        XCTAssertEqual(Language.fromCode("zh"), .chinese)
        XCTAssertEqual(Language.fromCode("pt"), .portuguese)
        XCTAssertEqual(Language.fromCode("ko"), .korean)
        XCTAssertEqual(Language.fromCode("ru"), .russian)
        XCTAssertEqual(Language.fromCode("ar"), .arabic)
        XCTAssertEqual(Language.fromCode("hi"), .hindi)
    }

    func testFromCodeInvalidCode() {
        XCTAssertNil(Language.fromCode("invalid"))
        XCTAssertNil(Language.fromCode(""))
        XCTAssertNil(Language.fromCode("xyz"))
    }

    func testFromCodeCaseSensitivity() {
        // Codes should be lowercase per ISO 639-1
        XCTAssertNil(Language.fromCode("EN"))
        XCTAssertNil(Language.fromCode("Es"))
    }

    // MARK: - Language Collection

    func testAllLanguagesCount() {
        XCTAssertEqual(Language.all.count, 12)
    }

    func testAllLanguagesUniqueCodes() {
        let codes = Language.all.map { $0.code }
        let uniqueCodes = Set(codes)
        XCTAssertEqual(codes.count, uniqueCodes.count, "All language codes should be unique")
    }

    func testAllLanguagesHaveFlags() {
        for lang in Language.all {
            XCTAssertFalse(lang.flag.isEmpty, "\(lang.name) should have a flag")
        }
    }

    // MARK: - Equatable

    func testLanguageEquality() {
        let lang1 = Language.spanish
        let lang2 = Language.spanish
        XCTAssertEqual(lang1, lang2)
    }

    func testLanguageInequality() {
        XCTAssertNotEqual(Language.english, Language.spanish)
        XCTAssertNotEqual(Language.japanese, Language.chinese)
    }

    // MARK: - Identifiable

    func testLanguageIdIsCode() {
        let lang = Language.french
        XCTAssertEqual(lang.id, "fr")
    }

    // MARK: - Codable

    func testLanguageEncodeDecode() throws {
        let original = Language.german
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let data = try encoder.encode(original)
        let decoded = try decoder.decode(Language.self, from: data)

        XCTAssertEqual(decoded.code, original.code)
        XCTAssertEqual(decoded.name, original.name)
        XCTAssertEqual(decoded.nativeName, original.nativeName)
        XCTAssertEqual(decoded.flag, original.flag)
        XCTAssertEqual(decoded.speakWord, original.speakWord)
    }
}

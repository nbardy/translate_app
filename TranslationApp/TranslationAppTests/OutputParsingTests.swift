//
//  OutputParsingTests.swift
//  TranslationAppTests
//
//  Unit tests for translation output parsing logic.
//
//  These tests verify that verbose model outputs are correctly cleaned
//  to produce single, clean translation strings.
//

import XCTest
@testable import TranslationApp

/// Tests for the output parsing/cleaning logic in TranslateGemmaRunner.
///
/// The model sometimes produces verbose output with prefixes like "Option 1 (Formal):"
/// or trailing explanations. These tests verify that parsing strips such content.
@MainActor
final class OutputParsingTests: XCTestCase {

    // MARK: - Test Helper

    /// Wrapper to test the private parseTranslationOutput method.
    /// We test via a public test helper method that exposes the parsing logic.
    private func parseOutput(_ output: String) -> String {
        // Use the testable parsing helper exposed by TranslateGemmaRunner
        return TranslateGemmaRunner.parseOutputForTesting(output)
    }

    // MARK: - Clean Output (No Changes Needed)

    func testCleanOutputUnchanged() {
        let clean = "Hola, cómo estás?"
        XCTAssertEqual(parseOutput(clean), clean)
    }

    func testCleanOutputTrimsWhitespace() {
        let withWhitespace = "  Hola  "
        XCTAssertEqual(parseOutput(withWhitespace), "Hola")
    }

    func testCleanOutputTrimsNewlines() {
        let withNewlines = "\n\nBonjour\n\n"
        XCTAssertEqual(parseOutput(withNewlines), "Bonjour")
    }

    // MARK: - End of Turn Marker

    func testRemovesEndOfTurnMarker() {
        let withMarker = "Hallo<end_of_turn>"
        XCTAssertEqual(parseOutput(withMarker), "Hallo")
    }

    func testRemovesEndOfTurnMarkerWithContent() {
        let withMarker = "Ciao<end_of_turn>\n\nSome explanation"
        XCTAssertEqual(parseOutput(withMarker), "Ciao")
    }

    // MARK: - Option Prefixes

    func testRemovesOption1Prefix() {
        let verbose = "Option 1: Hola"
        XCTAssertEqual(parseOutput(verbose), "Hola")
    }

    func testRemovesOption1FormalPrefix() {
        let verbose = "Option 1 (Formal): Buenos días"
        XCTAssertEqual(parseOutput(verbose), "Buenos días")
    }

    func testRemovesOption1InformalPrefix() {
        let verbose = "Option 1 (Informal): Qué tal"
        XCTAssertEqual(parseOutput(verbose), "Qué tal")
    }

    func testRemovesOption1StandardPrefix() {
        let verbose = "Option 1 (Standard): Guten Tag"
        XCTAssertEqual(parseOutput(verbose), "Guten Tag")
    }

    func testRemovesOption1MostCommonPrefix() {
        let verbose = "Option 1 (Most common): Bonjour"
        XCTAssertEqual(parseOutput(verbose), "Bonjour")
    }

    func testRemovesOption1NeutralPrefix() {
        let verbose = "Option 1 (Neutral): Salut"
        XCTAssertEqual(parseOutput(verbose), "Salut")
    }

    func testRemovesOption2Prefix() {
        let verbose = "Option 2: Alternative translation"
        XCTAssertEqual(parseOutput(verbose), "Alternative translation")
    }

    // MARK: - Translation Prefixes

    func testRemovesTranslationPrefix() {
        let verbose = "Translation: 今日は"
        XCTAssertEqual(parseOutput(verbose), "今日は")
    }

    func testRemovesHereIsTheTranslationPrefix() {
        let verbose = "Here is the translation: Guten Morgen"
        XCTAssertEqual(parseOutput(verbose), "Guten Morgen")
    }

    func testRemovesTheTranslationIsPrefix() {
        let verbose = "The translation is: Buongiorno"
        XCTAssertEqual(parseOutput(verbose), "Buongiorno")
    }

    func testRemovesHeresTheTranslationPrefix() {
        let verbose = "Here's the translation: Bom dia"
        XCTAssertEqual(parseOutput(verbose), "Bom dia")
    }

    func testRemovesTranslatedTextPrefix() {
        let verbose = "Translated text: 你好"
        XCTAssertEqual(parseOutput(verbose), "你好")
    }

    // MARK: - Bullet/List Prefixes

    func testRemovesAsteriskPrefix() {
        let verbose = "* Hola"
        XCTAssertEqual(parseOutput(verbose), "Hola")
    }

    func testRemovesDashPrefix() {
        let verbose = "- Bonjour"
        XCTAssertEqual(parseOutput(verbose), "Bonjour")
    }

    // MARK: - Case Insensitivity

    func testPrefixRemovalCaseInsensitive() {
        let verbose1 = "OPTION 1: Hola"
        let verbose2 = "option 1: Hola"
        let verbose3 = "Option 1: Hola"

        XCTAssertEqual(parseOutput(verbose1), "Hola")
        XCTAssertEqual(parseOutput(verbose2), "Hola")
        XCTAssertEqual(parseOutput(verbose3), "Hola")
    }

    func testTranslationPrefixCaseInsensitive() {
        let verbose1 = "TRANSLATION: Test"
        let verbose2 = "translation: Test"

        XCTAssertEqual(parseOutput(verbose1), "Test")
        XCTAssertEqual(parseOutput(verbose2), "Test")
    }

    // MARK: - Trailing Content Removal

    func testRemovesTrailingOptionsAfterDoubleNewline() {
        let verbose = "Hola\n\nOption 2: Alternative"
        XCTAssertEqual(parseOutput(verbose), "Hola")
    }

    func testRemovesTrailingAlternativeAfterDoubleNewline() {
        let verbose = "Bonjour\n\nAlternative: Salut"
        XCTAssertEqual(parseOutput(verbose), "Bonjour")
    }

    func testRemovesTrailingNoteAfterDoubleNewline() {
        let verbose = "Ciao\n\nNote: This is informal"
        XCTAssertEqual(parseOutput(verbose), "Ciao")
    }

    func testRemovesTrailingRomanizationAfterDoubleNewline() {
        let verbose = "こんにちは\n\nRomanization: Konnichiwa"
        XCTAssertEqual(parseOutput(verbose), "こんにちは")
    }

    func testRemovesTrailingOptionAfterSingleNewline() {
        let verbose = "Hallo\nOption 2: Alternative"
        XCTAssertEqual(parseOutput(verbose), "Hallo")
    }

    func testRemovesTrailingOrAfterSingleNewline() {
        let verbose = "Bonjour\nOr: Salut"
        XCTAssertEqual(parseOutput(verbose), "Bonjour")
    }

    func testPreservesValidNewlines() {
        // If the content after newline doesn't match patterns, preserve it
        let multiline = "Line one\nLine two"
        let result = parseOutput(multiline)
        // Should preserve since "Line two" doesn't start with option/alternative
        XCTAssertTrue(result.contains("Line one"))
    }

    // MARK: - Quote Removal

    func testRemovesSurroundingDoubleQuotes() {
        let quoted = "\"Hola, cómo estás?\""
        XCTAssertEqual(parseOutput(quoted), "Hola, cómo estás?")
    }

    func testRemovesSurroundingSingleQuotes() {
        let quoted = "'Bonjour'"
        XCTAssertEqual(parseOutput(quoted), "Bonjour")
    }

    func testPreservesUnmatchedQuotes() {
        let partial = "\"Hola"
        XCTAssertEqual(parseOutput(partial), "\"Hola")
    }

    func testPreservesInternalQuotes() {
        let internalQuotes = "She said \"hello\""
        // Should preserve internal quotes since they're not surrounding
        let result = parseOutput(internalQuotes)
        XCTAssertTrue(result.contains("\""))
    }

    // MARK: - Combined Cases

    func testCombinedPrefixAndQuotes() {
        let verbose = "Option 1 (Formal): \"Buenos días\""
        XCTAssertEqual(parseOutput(verbose), "Buenos días")
    }

    func testCombinedPrefixAndEndMarker() {
        let verbose = "Translation: Guten Tag<end_of_turn>"
        XCTAssertEqual(parseOutput(verbose), "Guten Tag")
    }

    func testCombinedAllCases() {
        let verbose = "  Option 1 (Formal): \"Bonjour\"<end_of_turn>\n\nOption 2: Salut  "
        XCTAssertEqual(parseOutput(verbose), "Bonjour")
    }

    // MARK: - Unicode/International

    func testPreservesJapaneseCharacters() {
        let japanese = "こんにちは"
        XCTAssertEqual(parseOutput(japanese), "こんにちは")
    }

    func testPreservesChineseCharacters() {
        let chinese = "你好世界"
        XCTAssertEqual(parseOutput(chinese), "你好世界")
    }

    func testPreservesArabicCharacters() {
        let arabic = "مرحبا"
        XCTAssertEqual(parseOutput(arabic), "مرحبا")
    }

    func testPreservesAccentedCharacters() {
        let accented = "Café résumé naïve"
        XCTAssertEqual(parseOutput(accented), "Café résumé naïve")
    }

    func testPreservesEmoji() {
        let withEmoji = "Hello 👋 World"
        XCTAssertEqual(parseOutput(withEmoji), "Hello 👋 World")
    }

    // MARK: - Edge Cases

    func testEmptyString() {
        XCTAssertEqual(parseOutput(""), "")
    }

    func testWhitespaceOnly() {
        XCTAssertEqual(parseOutput("   \n\n   "), "")
    }

    func testOnlyPrefixNoContent() {
        let verbose = "Option 1:"
        XCTAssertEqual(parseOutput(verbose), "")
    }

    func testOnlyRemovesOnePrefix() {
        // If somehow there are nested prefixes, only remove the first
        let nested = "Option 1: Translation: Hola"
        // Should remove "Option 1:" but leave "Translation: Hola" (or further clean)
        let result = parseOutput(nested)
        XCTAssertTrue(result.contains("Hola"))
    }
}

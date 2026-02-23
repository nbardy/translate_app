//
//  TranslationHistoryTests.swift
//  TranslationAppTests
//
//  Unit tests for TranslationHistoryItem model.
//

import XCTest
@testable import TranslationApp

final class TranslationHistoryTests: XCTestCase {

    // MARK: - Initialization

    func testHistoryItemCreation() {
        let item = TranslationHistoryItem(
            id: UUID(),
            timestamp: Date(),
            inputText: "Hello",
            translatedText: "Hola",
            sourceLanguage: .english,
            targetLanguage: .spanish
        )

        XCTAssertEqual(item.inputText, "Hello")
        XCTAssertEqual(item.translatedText, "Hola")
        XCTAssertEqual(item.sourceLanguage, .english)
        XCTAssertEqual(item.targetLanguage, .spanish)
    }

    // MARK: - Identifiable

    func testHistoryItemHasUniqueId() {
        let item1 = TranslationHistoryItem(
            id: UUID(),
            timestamp: Date(),
            inputText: "Hello",
            translatedText: "Hola",
            sourceLanguage: .english,
            targetLanguage: .spanish
        )

        let item2 = TranslationHistoryItem(
            id: UUID(),
            timestamp: Date(),
            inputText: "Hello",
            translatedText: "Hola",
            sourceLanguage: .english,
            targetLanguage: .spanish
        )

        XCTAssertNotEqual(item1.id, item2.id)
    }

    // MARK: - Codable

    func testHistoryItemEncodeDecode() throws {
        let originalId = UUID()
        let originalDate = Date()

        let original = TranslationHistoryItem(
            id: originalId,
            timestamp: originalDate,
            inputText: "How are you?",
            translatedText: "Comment allez-vous?",
            sourceLanguage: .english,
            targetLanguage: .french
        )

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let data = try encoder.encode(original)
        let decoded = try decoder.decode(TranslationHistoryItem.self, from: data)

        XCTAssertEqual(decoded.id, originalId)
        XCTAssertEqual(decoded.inputText, original.inputText)
        XCTAssertEqual(decoded.translatedText, original.translatedText)
        XCTAssertEqual(decoded.sourceLanguage.code, original.sourceLanguage.code)
        XCTAssertEqual(decoded.targetLanguage.code, original.targetLanguage.code)
    }

    func testHistoryItemArrayEncodeDecode() throws {
        let items = [
            TranslationHistoryItem(
                id: UUID(),
                timestamp: Date(),
                inputText: "Hello",
                translatedText: "Bonjour",
                sourceLanguage: .english,
                targetLanguage: .french
            ),
            TranslationHistoryItem(
                id: UUID(),
                timestamp: Date().addingTimeInterval(-60),
                inputText: "Goodbye",
                translatedText: "Au revoir",
                sourceLanguage: .english,
                targetLanguage: .french
            )
        ]

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let data = try encoder.encode(items)
        let decoded = try decoder.decode([TranslationHistoryItem].self, from: data)

        XCTAssertEqual(decoded.count, 2)
        XCTAssertEqual(decoded[0].inputText, "Hello")
        XCTAssertEqual(decoded[1].inputText, "Goodbye")
    }

    // MARK: - Timestamp

    func testHistoryItemTimestamp() {
        let now = Date()
        let item = TranslationHistoryItem(
            id: UUID(),
            timestamp: now,
            inputText: "Test",
            translatedText: "Test",
            sourceLanguage: .english,
            targetLanguage: .spanish
        )

        XCTAssertEqual(item.timestamp, now)
    }

    // MARK: - Unicode Content

    func testHistoryItemWithUnicodeContent() throws {
        let item = TranslationHistoryItem(
            id: UUID(),
            timestamp: Date(),
            inputText: "Hello",
            translatedText: "こんにちは",
            sourceLanguage: .english,
            targetLanguage: .japanese
        )

        // Test encoding/decoding preserves unicode
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let data = try encoder.encode(item)
        let decoded = try decoder.decode(TranslationHistoryItem.self, from: data)

        XCTAssertEqual(decoded.translatedText, "こんにちは")
    }

    func testHistoryItemWithEmoji() throws {
        let item = TranslationHistoryItem(
            id: UUID(),
            timestamp: Date(),
            inputText: "I love you 😍",
            translatedText: "Je t'aime 😍",
            sourceLanguage: .english,
            targetLanguage: .french
        )

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let data = try encoder.encode(item)
        let decoded = try decoder.decode(TranslationHistoryItem.self, from: data)

        XCTAssertTrue(decoded.translatedText.contains("😍"))
    }
}

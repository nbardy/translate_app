//
//  TranslateWidget.swift
//  TranslateWidget
//
//  iOS Home Screen Widget for quick translation access.
//
//  Provides small and medium widget sizes that show the current
//  target language and launch directly into the translation flow.
//
//  ## Features
//
//  - Small widget: Quick launch with flag icon
//  - Medium widget: Shows target language name and flag
//  - Tapping opens the main app ready to translate
//
//  ## Data Sharing
//
//  Uses App Group shared UserDefaults to read the current target
//  language from the main app. Widget updates when the timeline
//  refreshes (approximately every 15 minutes or on significant events).
//

import WidgetKit
import SwiftUI

// MARK: - Shared Storage Keys (mirrored from main app)

private let appGroupIdentifier = "group.com.translate.TranslationApp"
private let targetLanguageCodeKey = "targetLanguageCode"

// MARK: - Language Data (minimal copy for widget)

/// Minimal language data needed for widget display.
struct WidgetLanguage {
    let code: String
    let name: String
    let nativeName: String
    let flag: String

    static let spanish = WidgetLanguage(
        code: "es", name: "Spanish", nativeName: "Español", flag: "🇪🇸"
    )
    static let english = WidgetLanguage(
        code: "en", name: "English", nativeName: "English", flag: "🇺🇸"
    )
    static let french = WidgetLanguage(
        code: "fr", name: "French", nativeName: "Français", flag: "🇫🇷"
    )
    static let german = WidgetLanguage(
        code: "de", name: "German", nativeName: "Deutsch", flag: "🇩🇪"
    )
    static let italian = WidgetLanguage(
        code: "it", name: "Italian", nativeName: "Italiano", flag: "🇮🇹"
    )
    static let japanese = WidgetLanguage(
        code: "ja", name: "Japanese", nativeName: "日本語", flag: "🇯🇵"
    )
    static let chinese = WidgetLanguage(
        code: "zh", name: "Chinese", nativeName: "中文", flag: "🇨🇳"
    )
    static let portuguese = WidgetLanguage(
        code: "pt", name: "Portuguese", nativeName: "Português", flag: "🇵🇹"
    )
    static let korean = WidgetLanguage(
        code: "ko", name: "Korean", nativeName: "한국어", flag: "🇰🇷"
    )
    static let russian = WidgetLanguage(
        code: "ru", name: "Russian", nativeName: "Русский", flag: "🇷🇺"
    )
    static let arabic = WidgetLanguage(
        code: "ar", name: "Arabic", nativeName: "العربية", flag: "🇸🇦"
    )
    static let hindi = WidgetLanguage(
        code: "hi", name: "Hindi", nativeName: "हिंदी", flag: "🇮🇳"
    )

    static let all: [WidgetLanguage] = [
        .english, .spanish, .french, .german, .italian,
        .japanese, .chinese, .portuguese, .korean,
        .russian, .arabic, .hindi
    ]

    static func fromCode(_ code: String) -> WidgetLanguage? {
        all.first { $0.code == code }
    }
}

// MARK: - Timeline Entry

/// Entry for the widget timeline.
struct TranslateEntry: TimelineEntry {
    let date: Date
    let targetLanguage: WidgetLanguage
}

// MARK: - Timeline Provider

/// Provides timeline entries for the widget.
struct TranslateProvider: TimelineProvider {
    /// Placeholder shown while widget loads.
    func placeholder(in context: Context) -> TranslateEntry {
        TranslateEntry(date: Date(), targetLanguage: .spanish)
    }

    /// Snapshot for widget gallery preview.
    func getSnapshot(in context: Context, completion: @escaping (TranslateEntry) -> Void) {
        let language = loadTargetLanguage()
        completion(TranslateEntry(date: Date(), targetLanguage: language))
    }

    /// Timeline for widget updates.
    func getTimeline(in context: Context, completion: @escaping (Timeline<TranslateEntry>) -> Void) {
        let language = loadTargetLanguage()
        let entry = TranslateEntry(date: Date(), targetLanguage: language)

        // Refresh in 15 minutes
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }

    /// Load target language from shared App Group storage.
    private func loadTargetLanguage() -> WidgetLanguage {
        guard let defaults = UserDefaults(suiteName: appGroupIdentifier),
              let code = defaults.string(forKey: targetLanguageCodeKey),
              let language = WidgetLanguage.fromCode(code) else {
            return .spanish // Default
        }
        return language
    }
}

// MARK: - Widget Entry View

/// Main view for the widget.
struct TranslateWidgetEntryView: View {
    var entry: TranslateProvider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(language: entry.targetLanguage)
        case .systemMedium:
            MediumWidgetView(language: entry.targetLanguage)
        default:
            SmallWidgetView(language: entry.targetLanguage)
        }
    }
}

// MARK: - Small Widget View

/// Compact 2x2 widget showing quick translate button.
struct SmallWidgetView: View {
    let language: WidgetLanguage

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "globe")
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(.blue.gradient)

            Text("SPEAK")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.primary)

            Text(language.flag)
                .font(.system(size: 24))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(.fill.tertiary, for: .widget)
        .widgetURL(URL(string: "translate://speak"))
    }
}

// MARK: - Medium Widget View

/// Wider 4x2 widget with more detail.
struct MediumWidgetView: View {
    let language: WidgetLanguage

    var body: some View {
        HStack(spacing: 16) {
            // Left side - icon and action
            VStack(spacing: 8) {
                Image(systemName: "globe")
                    .font(.system(size: 40, weight: .medium))
                    .foregroundStyle(.blue.gradient)

                Text("SPEAK")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.secondary)
            }
            .frame(width: 80)

            // Divider
            Rectangle()
                .fill(.quaternary)
                .frame(width: 1)
                .padding(.vertical, 12)

            // Right side - language info
            VStack(alignment: .leading, spacing: 4) {
                Text("Translate to")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack(spacing: 8) {
                    Text(language.flag)
                        .font(.system(size: 28))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(language.name)
                            .font(.headline)
                            .foregroundColor(.primary)

                        Text(language.nativeName)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                Text("Tap to translate")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(.fill.tertiary, for: .widget)
        .widgetURL(URL(string: "translate://speak"))
    }
}

// MARK: - Widget Configuration

@main
struct TranslateWidget: Widget {
    let kind: String = "TranslateWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TranslateProvider()) { entry in
            TranslateWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Translate")
        .description("Quick access to voice translation.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Preview

#Preview(as: .systemSmall) {
    TranslateWidget()
} timeline: {
    TranslateEntry(date: .now, targetLanguage: .japanese)
}

#Preview(as: .systemMedium) {
    TranslateWidget()
} timeline: {
    TranslateEntry(date: .now, targetLanguage: .spanish)
}

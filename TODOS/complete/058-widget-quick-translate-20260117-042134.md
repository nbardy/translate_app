# TODO [058]: Create iOS Home Screen Widget

**Created**: 2026-01-17 04:21:34 UTC
**Status**: complete
**Priority**: LOW
**Phase**: 3 (Enhancement)

## Description
Create an iOS home screen widget that provides quick access to translation. Users can tap the widget to launch directly into the translate flow. This is a Phase 3 enhancement per MASTER_DESIGN.

## Requirements
- [ ] Create WidgetKit extension
- [ ] Design small and medium widget sizes
- [ ] Widget shows current target language
- [ ] Tapping opens app in translate mode
- [ ] Widget updates periodically with location

## Implementation Notes

**From MASTER_DESIGN Phase 3:**
> - Widget support (shortcut to translate)

**Widget Extension Setup:**

1. In Xcode: File → New → Target → Widget Extension
2. Name: "TranslateWidget"
3. Select "Include Configuration App Intent" (for customization)

**Widget Sizes:**
- Small (2x2): Quick launch button
- Medium (4x2): Language + quick launch

**Small Widget Design:**
```
┌─────────────┐
│     🌐      │
│   SPEAK     │
│    🇯🇵      │
└─────────────┘
```

**Medium Widget Design:**
```
┌─────────────────────────────┐
│ 🌐 Translate                │
│                             │
│ Tap to translate to 🇯🇵     │
│ Japanese                    │
└─────────────────────────────┘
```

**Widget Implementation:**
```swift
// In TranslateWidget/TranslateWidget.swift

import WidgetKit
import SwiftUI

struct TranslateEntry: TimelineEntry {
    let date: Date
    let targetLanguage: String
    let targetFlag: String
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> TranslateEntry {
        TranslateEntry(date: Date(), targetLanguage: "Japanese", targetFlag: "🇯🇵")
    }

    func getSnapshot(in context: Context, completion: @escaping (TranslateEntry) -> ()) {
        // Read from shared UserDefaults (App Group)
        let language = UserDefaults(suiteName: "group.com.yourcompany.translate")?
            .string(forKey: "targetLanguage") ?? "Japanese"
        let flag = languageToFlag(language)

        completion(TranslateEntry(date: Date(), targetLanguage: language, targetFlag: flag))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        let entry = getSnapshot(...)
        let timeline = Timeline(entries: [entry], policy: .atEnd)
        completion(timeline)
    }
}

struct TranslateWidgetEntryView: View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(entry: entry)
        case .systemMedium:
            MediumWidgetView(entry: entry)
        default:
            SmallWidgetView(entry: entry)
        }
    }
}

struct SmallWidgetView: View {
    let entry: TranslateEntry

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "globe")
                .font(.system(size: 32))
                .foregroundStyle(.blue.gradient)

            Text("SPEAK")
                .font(.headline)

            Text(entry.targetFlag)
                .font(.title)
        }
        .containerBackground(.fill, for: .widget)
    }
}

@main
struct TranslateWidget: Widget {
    let kind: String = "TranslateWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            TranslateWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Translate")
        .description("Quick access to translation.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
```

**Deep Link Handling:**
```swift
// In TranslationApp.swift

@main
struct TranslationApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    if url.scheme == "translate" {
                        // Widget tapped - start translation
                        handleWidgetLaunch()
                    }
                }
        }
    }
}
```

**App Group for Data Sharing:**
1. Add App Group capability to both app and widget
2. Use shared UserDefaults for target language
3. Widget reads current language from shared container

**Files to create:**
1. New Widget Extension target (Xcode creates structure)
2. `TranslateWidget/TranslateWidget.swift`
3. `TranslateWidget/TranslateWidgetBundle.swift`

**Files to modify:**
1. `TranslationApp/TranslationApp/App/TranslationApp.swift` - URL handling
2. Project settings - App Group capability

## Completion Criteria
- [x] Widget appears in widget gallery
- [x] Small and medium sizes available
- [x] Tapping opens app
- [x] Current target language shown
- [x] Widget updates when language changes

## Completion Notes

**Completed**: 2026-01-17
**Approach**: XcodeGen-based widget extension

### Files Created
1. `TranslationApp/TranslateWidget/TranslateWidget.swift` - Main widget with small/medium views
2. `TranslationApp/TranslateWidget/TranslateWidget.entitlements` - App Group capability
3. `TranslationApp/TranslationApp/Core/SharedStorage.swift` - Shared UserDefaults utilities
4. `TranslationApp/TranslationApp/TranslationApp.entitlements` - App Group for main app

### Files Modified
1. `TranslationApp/project.yml` - Added TranslateWidget target
2. `TranslationApp/TranslationApp/App/TranslationApp.swift` - URL scheme handling
3. `TranslationApp/TranslationApp/Core/TranslationViewModel.swift` - Widget sync/notifications
4. `TranslationApp/TranslationApp/Info.plist` - URL scheme registration

### Implementation Details
- Widget uses App Group `group.com.translate.TranslationApp` for shared storage
- Target language synced via `sharedDefaults` UserDefaults
- Deep link via `translate://speak` URL scheme
- Widget launches app and triggers recording via NotificationCenter
- Timeline refreshes every 15 minutes
- Requires iOS 17.0 for widget (for containerBackground API)

### Build Verification
- Build passed via `smart-build` command
- Widget extension compiles alongside main app

## References
- MASTER_DESIGN.md:851 (Widget support)
- Apple: Creating a Widget Extension
- https://developer.apple.com/documentation/widgetkit/creating-a-widget-extension

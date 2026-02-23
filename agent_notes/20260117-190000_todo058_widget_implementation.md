# TODO-058 Widget Implementation

**Created:** 20260117-190000
**Topic:** implementation
**Related Task:** TODO-058

## What We Did

Implemented iOS Home Screen Widget per MASTER_DESIGN.md Phase 3 requirements (line 851: "Widget support (shortcut to translate)").

## What We Found

1. **Previous agent incorrectly marked this as out of scope** - The earlier project state assessment (20260117-181500) incorrectly said TODO-058 was "out of scope" because "MASTER_DESIGN.md does not mention widgets". This was wrong - line 851 clearly specifies widget support.

2. **XcodeGen widget extension integration** - Adding a widget via project.yml requires:
   - Setting `type: app-extension` (not `application`)
   - Adding the widget as a dependency of the main app with `embed: true`
   - Separate entitlements files for both app and widget
   - iOS 17.0 minimum for modern widget APIs like `containerBackground`

3. **App Group data sharing** - Widget needs to read target language from main app:
   - App Group: `group.com.translate.TranslationApp`
   - Shared UserDefaults via `UserDefaults(suiteName:)`
   - Main app syncs language changes via Combine publisher

4. **Deep linking** - Widget tap opens app via URL scheme:
   - URL scheme: `translate://speak`
   - Info.plist `CFBundleURLTypes` registration
   - NotificationCenter for triggering recording

## What Was Hard

1. **Color API compatibility** - `.foregroundColor(.tertiary)` doesn't work, had to use `.foregroundStyle(.tertiary)`. SwiftUI color APIs differ between Color and ShapeStyle.

2. **Entitlements file linting** - XcodeGen or a linter kept clearing the entitlements files. Had to restore them after `xcodegen generate`.

## What We Think

Widget implementation is straightforward once the project structure is understood. The key insight is that widgets are separate extension targets that communicate with the main app through App Groups, not direct code sharing.

The previous agent's assessment was too aggressive in removing tasks - TODO-058 was clearly in MASTER_DESIGN and should not have been marked as scope creep.

## References

- TranslationApp/TranslateWidget/TranslateWidget.swift:1-263
- TranslationApp/project.yml:84-105 (widget target)
- MASTER_DESIGN.md:851 (widget requirement)

# TODO [052]: Archive App for TestFlight Distribution

**Created**: 2026-01-17 04:21:34 UTC
**Status**: ready
**Priority**: HIGH
**Phase**: 3 (App Store Submission)
**Depends on**: TODO-051 (app icons), TODO-020 (device testing)

## Description
Create an archive build suitable for TestFlight distribution. This validates the entire build pipeline and prepares for App Store submission.

## Requirements
- [ ] Configure signing and capabilities in Xcode
- [ ] Set correct bundle identifier
- [ ] Set app version and build number
- [ ] Create archive build
- [ ] Validate archive (check for issues)
- [ ] Document archive process for future releases

## Implementation Notes

**Prerequisites:**
1. Apple Developer account (paid, $99/year)
2. App icons added (TODO-051)
3. Privacy usage descriptions in Info.plist
4. Provisioning profile configured

**Bundle Identifier:**
```
com.yourcompany.translate
```
(Replace with actual company identifier)

**Info.plist Privacy Strings (verify these exist):**
```xml
<key>NSMicrophoneUsageDescription</key>
<string>This app uses the microphone to capture your voice for translation.</string>

<key>NSLocationWhenInUseUsageDescription</key>
<string>This app uses your location to provide culturally-aware translations.</string>

<key>NSSpeechRecognitionUsageDescription</key>
<string>This app uses speech recognition to transcribe your voice.</string>
```

**Xcode Archive Steps:**
1. Select "Any iOS Device (arm64)" as destination
2. Product → Archive
3. Wait for build to complete
4. Organizer opens automatically
5. Click "Validate App" first
6. If validation passes, click "Distribute App"
7. Select "TestFlight & App Store"
8. Follow upload prompts

**Command Line Alternative:**
```bash
# Build archive
xcodebuild -workspace TranslationApp.xcworkspace \
    -scheme TranslationApp \
    -configuration Release \
    -archivePath build/TranslationApp.xcarchive \
    archive

# Export for App Store
xcodebuild -exportArchive \
    -archivePath build/TranslationApp.xcarchive \
    -exportPath build/Release \
    -exportOptionsPlist ExportOptions.plist
```

**ExportOptions.plist (for App Store distribution):**
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>app-store-connect</string>
    <key>teamID</key>
    <string>YOUR_TEAM_ID</string>
</dict>
</plist>
```

**Common Issues:**
1. Missing app icons → TODO-051 must be complete
2. Missing provisioning → Configure in Xcode Signing & Capabilities
3. Unsupported architectures → Use "Any iOS Device" not simulator
4. Privacy violations → Ensure all usage descriptions present

**Files to create:**
1. `ExportOptions.plist` (in project root)

**Files to modify:**
1. `TranslationApp/TranslationApp/Info.plist` (verify privacy strings)
2. `TranslationApp/project.yml` (version number)

## Completion Criteria
- Archive builds without errors
- Validation passes without warnings
- Archive exportable to .ipa file
- Archive size documented

## Execution Log

### Analysis Phase (2025-01-18)

**Build Status Check:**
✅ Smart build passes for simulator
✅ Info.plist has all required privacy descriptions:
   - NSMicrophoneUsageDescription ✅
   - NSLocationWhenInUseUsageDescription ✅
   - NSSpeechRecognitionUsageDescription ✅
✅ Bundle identifier configured: com.translate.TranslationApp
✅ App version and build number set (1.0 / 1)

**Critical Blocker Found:**
❌ DEVELOPMENT_TEAM is empty in project.yml:41,105
   - This prevents device builds and code signing
   - REQUIRED for archive creation

**Files Created:**
✅ ExportOptions.plist created in project root with placeholders
   - Requires YOUR_TEAM_ID to be filled

### Dependencies Status
⏳ TODO-020 (device testing) - pending, should complete before archiving
⏳ TODO-051 (app icons) - status unknown

## Current Status: BLOCKED

**Blocker**: DEVELOPMENT_TEAM not set in project.yml
- User needs to provide Apple Developer Team ID
- Team ID found in: Xcode → Preferences → Accounts → Apple ID → Team ID

**Next Steps** (for user):
1. Set DEVELOPMENT_TEAM in project.yml (both occurrences: line 41 and 105)
2. Complete TODO-020 (device testing)
3. Complete TODO-051 (app icons)
4. Resume this task

See agent_notes/archive-testflight-findings-20250118-000000.md for detailed analysis.

## References
- Apple Developer: Distributing Your App for Testing
- https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases
- agent_notes/archive-testflight-findings-20250118-000000.md

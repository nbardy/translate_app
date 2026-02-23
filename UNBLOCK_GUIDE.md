# Unblocking the Project — Apple Developer Team ID Setup

**Status**: 🔴 BLOCKED — Waiting for user to provide Apple Developer Team ID
**Date**: 2026-01-18
**Goal**: Enable device testing and TestFlight distribution

---

## Current Project State

✅ **Complete**:
- Full speech → translate → speak pipeline implemented
- Whisper V3 Turbo ASR working
- TranslateGemma-4B translation via llama.cpp
- Apple TTS and optional Kokoro TTS
- Geolocation and context awareness
- Animations and full UI polish
- All unit tests passing (128 total)
- Simulator builds successful
- All privacy descriptions configured

❌ **Blocked** (waiting on DEVELOPMENT_TEAM):
- TODO-020: Device testing on real iPhone (performance metrics)
- TODO-052: TestFlight archive creation (App Store submission prep)

---

## What's Needed: Your Apple Developer Team ID

### Step 1: Find Your Team ID

1. **Open Xcode**
2. Go to: **Xcode** → **Preferences** (or **Xcode** → **Settings** on macOS 13+)
3. Click the **Accounts** tab
4. Select your **Apple ID** from the left sidebar
5. Look for **Team ID** — a 10-character alphanumeric code
   - Example: `ABC123XYZ0`
   - Example: `XXXXXXXXXX`

**Note**: If you don't have an Apple Developer account, you need to:
1. Go to https://developer.apple.com/
2. Sign in with your Apple ID
3. Enroll as an Apple Developer ($99/year)
4. Then follow the steps above to find your Team ID

### Step 2: Update Project Configuration

Edit: **`TranslationApp/project.yml`**

**Find** these two lines:

```yaml
# Line 41 (TranslationApp target):
DEVELOPMENT_TEAM: ""

# Line 109 (TranslateWidget target):
DEVELOPMENT_TEAM: ""
```

**Replace with** your Team ID (both locations):

```yaml
# Line 41:
DEVELOPMENT_TEAM: "ABC123XYZ0"

# Line 109:
DEVELOPMENT_TEAM: "ABC123XYZ0"
```

### Step 3: Regenerate Xcode Project

After updating `project.yml`, regenerate the project:

```bash
cd TranslationApp
xcodegen generate --project .
```

Or let the autonomous agent do it when it picks up the next task.

### Step 4: Verify

Build for device to verify signing works:

```bash
swift run --package-path xcode_tools xcode_tools device-build
```

You should see:
```
✅ Device build succeeded!
```

---

## What Happens Next

Once DEVELOPMENT_TEAM is set:

### Task 1: Execute TODO-020 (Device Testing)

The agent will:
1. Deploy app to iPhone 14 or 15 Pro (if available)
2. Measure performance metrics:
   - Model load time
   - First token latency
   - Tokens/sec
   - Memory usage
   - Thermal behavior
3. Document results in `docs/ios_device_metrics.json`
4. Compare against success criteria

### Task 2: Execute TODO-052 (TestFlight Archive)

The agent will:
1. Create a Release archive build
2. Validate the archive
3. Export to `.ipa` format
4. Document size and signing info

### Task 3: Ready for App Store

Once both tasks complete:
- App is ready for TestFlight beta testing
- Can submit to App Store for review
- All technical requirements met

---

## Troubleshooting

### "My Team ID is not showing in Preferences"

**Solution**:
1. Make sure you're signed into Xcode with your Apple ID
2. Go to Xcode → Preferences → Accounts → Apple ID
3. Click the "Manage Certificates" button
4. Make sure your development certificate is installed
5. Team ID should appear in the list below your Apple ID

### "I get a code signing error when building for device"

**Solution**:
1. Double-check the Team ID format (should be 10 alphanumeric characters)
2. Run `xcodegen generate --project .` again after updating project.yml
3. In Xcode, go to: Project → TranslationApp → Build Settings
4. Search for "Team" and verify it shows your Team ID
5. Clean build folder: Cmd+Shift+K
6. Rebuild

### "xcodegen command not found"

**Solution**:
```bash
# Install XcodeGen if not installed
brew install xcodegen

# Then regenerate
cd TranslationApp
xcodegen generate --project .
```

---

## References

- **Apple Developer Documentation**: https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases
- **iOS Device Testing Guide**: See `ENGINEERING_PLAN.md` line 226–231
- **Current Project State**: See `agent_notes/project_status_2026-01-18.md`

---

## Quick Checklist

- [ ] Find Apple Developer Team ID in Xcode Preferences
- [ ] Update `TranslationApp/project.yml` (lines 41 & 109)
- [ ] Run `xcodegen generate --project .` in TranslationApp/
- [ ] Verify device build works: `swift run --package-path xcode_tools xcode_tools device-build`
- [ ] Commit the change: `git add TranslationApp/project.yml && git commit -m "[SMALL] Set DEVELOPMENT_TEAM for device builds"`
- [ ] Agent will automatically pick up TODO-020 and TODO-052

---

**Once you complete these steps, the project will be unblocked and ready for device testing & TestFlight submission.**

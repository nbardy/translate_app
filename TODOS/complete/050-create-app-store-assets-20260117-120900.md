# TODO [050]: Create App Store Assets and Metadata

**Created**: 2026-01-17 12:09:00 UTC
**Status**: partial
**Priority**: low
**Phase**: 3 (Enhancement)

## Description
Prepare all assets and metadata required for App Store submission including app icons, screenshots, descriptions, and privacy policy documentation.

## Requirements
- [ ] Create app icon in all required sizes (requires design tools)
- [ ] Capture/create screenshots for all device sizes (requires device/simulator)
- [x] Write App Store description (short and long)
- [x] Write keywords for ASO
- [x] Create privacy policy page
- [x] Document app permissions usage

---

## Execution Log

**Executed by**: Agent
**Date**: 2026-01-17 12:35:00 UTC

### Changes Made

**1. Created `docs/app_store_description.md`**

Complete App Store listing content:
- App name: "Translate - Voice & Offline"
- Subtitle: "Speak, Translate, Connect"
- Short description (170 chars)
- Full description with feature highlights
- Keywords (100 chars): translate,translator,offline,voice,speech,language,travel,AI,private,speak
- Category recommendations
- Screenshot captions
- What's New template

**2. Created `docs/privacy_policy.md`**

Comprehensive privacy policy including:
- Overview of privacy-first design
- Data collection statement (none)
- On-device processing explanation
- Location data usage
- Microphone access explanation
- Translation history storage
- Third-party services (none)
- Data security
- Children's privacy
- Summary table

### Remaining Work (Requires Design Tools)

**App Icon:**
The following sizes are needed:
- 1024x1024 - App Store
- 180x180 - iPhone @3x
- 120x120 - iPhone @2x
- 167x167 - iPad Pro @2x
- 152x152 - iPad @2x

Design direction from TODO:
- Simple, recognizable symbol
- Globe or speech bubble concept
- Blue/gradient accent color
- Clean, minimal style

Tools: Figma, Sketch, or app-icon-generator

**Screenshots:**
Required sizes:
- 6.7" (iPhone 15 Pro Max): 1290 x 2796
- 6.5" (iPhone 14 Plus): 1284 x 2778
- 5.5" (iPhone 8 Plus): 1242 x 2208

Content:
1. Main SPEAK screen with glowing button
2. Translation result card with TTS button
3. Language selection
4. History view
5. Settings/quality selection

These require running the app on simulator/device and capturing screens.

## Build Status

N/A (Documentation task)

## References
- docs/app_store_description.md (created)
- docs/privacy_policy.md (created)

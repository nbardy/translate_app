# App Store Screenshots Guide

## Overview
App Store screenshots are critical for conversion. These guidelines detail what screenshots to capture and how to present them.

## Required Sizes

### iPhone Screenshots (Primary)
- **6.7"** (iPhone 15 Pro Max): 1290 × 2796
- **6.5"** (iPhone 14 Plus): 1284 × 2778
- **5.5"** (iPhone 8 Plus): 1242 × 2208

### iPad Screenshots
- **iPad Pro 12.9"**: 2048 × 2732
- **iPad Pro 11"**: 1668 × 2388

## Screenshot Plan

### Screenshot Set A: iPhone (Required - 5 screens minimum)

#### Screen 1: Main "SPEAK" - First Impression
**Purpose:** Immediate value proposition (voice-first)
**Content:**
- Full-screen view of main screen
- Large glowing "SPEAK" button center
- Language flag in top-right (e.g., 🇯🇵)
- Animated text below showing "話して" or translated "SPEAK"

**Caption (Optional):**
```
Just tap and speak naturally.
We'll handle the translation.
```

**Design Notes:**
- Keep UI clean, minimal distractions
- Show the pulsing glow effect (difficult in static image - consider overlay effect)
- Use a travel-appropriate background location indicator if possible

---

#### Screen 2: Recording / Listening
**Purpose:** Show the interaction in progress
**Content:**
- Microphone icon at center
- "LISTENING..." text
- Animated waveform visualization
- Top UI (history, flag) visible

**Caption:**
```
Speak in your native language.
No need to be perfect - we understand.
```

**Design Notes:**
- Show energy/movement with waveform
- This is a brief transition state, but important for showing the app listens

---

#### Screen 3: Translation Result (Key Screen)
**Purpose:** Show output quality and UX
**Content:**
- Input text at top (English example): "How do I get to the train station?"
- Translated text below (Japanese example): "駅へはどうやって行きますか？"
- Large glowing play/speaker button
- History, Copy, New Input buttons below

**Caption:**
```
Smart, contextual translations
adapted to where you are.
```

**Design Notes:**
- This is the HERO screenshot - make it shine
- Large readable fonts
- Highlight the translated output
- Show the speaker button prominently

---

#### Screen 4: Language Selection
**Purpose:** Show language flexibility
**Content:**
- "SELECT TARGET LANGUAGE" header
- Flag emoji list (Chinese 🇨🇳, Spanish 🇪🇸, French 🇫🇷, Japanese 🇯🇵, etc.)
- Microphone icon (voice input option)
- Scrollable list showing many languages available

**Caption:**
```
Translate to 30+ languages.
Just speak the language name.
```

**Design Notes:**
- Show diversity of languages supported
- Demonstrate voice-input capability
- Make it clear selection is easy

---

#### Screen 5: History / Privacy
**Purpose:** Show history features and privacy message
**Content:**
- History panel visible (from side slide)
- Recent translation pairs shown
- Privacy callout or lock icon
- "All conversations stay on your device" message optional

**Caption:**
```
Keep your conversation history private.
Everything stays on your device.
```

**Design Notes:**
- Emphasize privacy as a key differentiator
- Show history is available but secure
- No cloud/sync symbols

---

### Screenshot Set B: iPad (Optional - if resources allow)
Similar layout to iPhone but wider format.

#### iPad Screen 1: Main SPEAK with landscape
**Purpose:** Show bigger screen advantage
**Content:**
- Main SPEAK button (even larger on iPad)
- Language selector on one side
- Pulsing animation prominent
- Clean use of wider space

---

#### iPad Screen 2: Translation with full keyboard/input
**Purpose:** Show translation result in landscape
**Content:**
- Input and translation side-by-side or stacked
- Large readable fonts
- Speaker button prominent
- Full use of 12.9" screen real estate

---

## How to Capture Screenshots

### Option A: Real Device (Recommended)
```bash
# iPhone via Xcode
1. Connect iPhone to Mac
2. Xcode → Window → Devices and Simulators
3. Select device
4. App must be running
5. Right-click screen → Take Screenshot
```

### Option B: Simulator
```bash
# Simulator
1. Run simulator: xcrun simctl list devices available
2. Xcode → Product → Scheme → Select simulator
3. Run app (Cmd+R)
4. Cmd+S to take screenshot
```

### Option C: Design Tool (Mockup)
If app isn't yet running on device:
1. Use Figma / Sketch mockups
2. Create high-fidelity mockups of each screen
3. Export as PNG at required resolution

## Text Overlay (Optional)

App Store allows text overlay on screenshots. Format:
- **Font:** San Francisco or system font
- **Size:** Large, readable (40-60pt)
- **Color:** High contrast (white text on dark background typical)
- **Position:** Top or bottom, centered
- **Duration per screenshot:** 2-3 seconds in carousel

### Recommended Captions (without overlays)
Use these in App Store Connect during submission:
1. "Just tap and speak. We handle the translation."
2. "See translation instantly - completely offline."
3. "AI-powered. Context-aware. Your location, your language."
4. "Translate to 30+ languages. Keep conversations private."
5. "Built for travelers. Works anywhere, offline."

## File Organization

```
docs/screenshots/
├── iPhone_6.7_1290x2796/
│   ├── 1_main_speak.png
│   ├── 2_listening.png
│   ├── 3_translation_result.png
│   ├── 4_language_selection.png
│   └── 5_history_privacy.png
├── iPhone_6.5_1284x2778/
│   ├── 1_main_speak.png
│   ├── 2_listening.png
│   ├── 3_translation_result.png
│   ├── 4_language_selection.png
│   └── 5_history_privacy.png
└── iPad_Pro_2048x2732/
    ├── 1_main_landscape.png
    └── 2_translation_landscape.png
```

## Quality Requirements

- **Resolution:** Exact sizes above (no letterboxing, no scaling)
- **Format:** PNG or JPG (PNG recommended)
- **Colors:** RGB (sRGB, not P3 for broader compatibility)
- **Content:** Show actual app UI, not mockups (unless unavoidable)
- **Branding:** No competitor logos visible
- **Privacy:** No real personal information (use placeholder text)
- **Orientation:** Portrait for iPhone, landscape for iPad (typically)

## App Store Connect Upload

1. Go to App Store Connect
2. Select your app → Pricing and Availability → Localization
3. For each region/language:
   - Click "English" (or language)
   - Screenshots section
   - Drag/drop or click to upload
   - Ensure all required device sizes are covered
   - Add captions (optional but recommended)

## Testing Your Screenshots

- [ ] All required sizes present
- [ ] Text is readable on phone
- [ ] App UI is clear and recognizable
- [ ] No sensitive information visible
- [ ] Consistent branding across all screenshots
- [ ] Captions match key selling points
- [ ] Screenshots tell a compelling story (tap → speak → see result)

## Timeline

**Phase 1 (MVP):**
- Capture 5 iPhone screenshots at 6.7" size
- Use for App Store submission

**Phase 2 (Enhanced):**
- Add 5 iPhone 6.5" screenshots
- Add iPad screenshots if app works well in landscape
- Refine captions based on marketing feedback

## References

- [Apple App Store Screenshots Guidelines](https://developer.apple.com/app-store/screenshots/)
- [App Store Marketing Guidelines](https://developer.apple.com/app-store/marketing-guidelines/)
- [Promoting Your App with Screenshots](https://help.apple.com/app-store-connect/#/dev4e413fcf8)

## Important Notes

- Screenshots are the second-most important factor after app name/icon for conversion
- **Story flow matters:** Users should understand the core flow in 5 images
- **Avoid jargon:** Captions should be simple, not technical
- **Test different setups:** Try different content/wording with A/B testing if possible
- **Update regularly:** If UI changes significantly, update screenshots

## Current Status

- ✅ Main SPEAK screen design (MASTER_DESIGN.md § 225-241)
- ✅ Translation result card design (MASTER_DESIGN.md § 260-281)
- ✅ Language selection design (MASTER_DESIGN.md § 303-322)
- ✅ History panel (MASTER_DESIGN.md § 284-300)
- ✅ Animation specifications (MASTER_DESIGN.md § 327-385)

Once iOS app is ready for testing, capture screenshots following this guide.

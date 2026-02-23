# MASTER DESIGN - Offline Mobile Translation App

**Document Type**: Product Design Specification
**Version**: 1.0
**Created**: 2026-01-16
**Status**: Design Phase → Ready for Implementation Planning

---

## 🎯 Vision & Core Concept

**One-Tap Multilingual Translation via Voice**

A beautifully designed, offline iOS app that makes translation natural and intuitive through voice-first interaction. Unlike traditional translators (Google Translate, DeepL), this app:

✨ **Primary UX**: Speak → Translate → Hear (all offline, all local)
✨ **Philosophy**: Big fonts, simple screens, motion-driven experience
✨ **Intelligence**: Context-aware translation (knows your location, speaks the local culture)
✨ **Privacy**: Everything stays on device — no data leaves your phone

**Target User**: Traveler who speaks into phone, gets natural translation in local language, speaks it back to interact with locals.

---

## 🎨 Core User Experience

### The Main Screen (Resting State)

**Visual Elements**:
- **Dominant Center**: Large glowing pulsing animation of the word "SPEAK"
- **Below that**: The word "SPEAK" in the current target language, translated
- **Animation cycle**: Every 3 seconds:
  - Fade out current translation
  - Fade in new language translation
  - Cycles through 5-8 most common languages + location's primary language
- **Glow effect**: Soft, breathing pulse animation (scales 0.95 → 1.05 continuously)
- **Background**: Clean, minimal (dark/light mode support)

**Top-Left UI Element**:
- **Language bobble** (small, shrinks here after speech)
- **History bobble** (icon: clock or folder, click to view history)

**Top-Right UI Element**:
- **Country/Region flag bobble** (large, clickable, glowing indicator)
- Displays current target language as large flag emoji
- Tappable to change language

**Typography**:
- "SPEAK" text: 72-96pt bold, centered
- Translated text below: 48-64pt lighter weight
- All sans-serif, modern font

### User Taps "SPEAK" (Begins Recording)

1. **Microphone activates** → User speaks in their native language
2. **Real-time feedback** → Waveform visualization appears briefly
3. **Speech is chunked** → System breaks input into semantic chunks/sentences

### Chunk Received (Translation Flow)

**Stage 1: Display Input**
- Large card **slides up from bottom** of screen
- Shows: **Input text** (user's spoken words in detected language)
- Language bobble (top-left) shows source language
- Smooth animation: 0.3s ease-out

**Stage 2: Translation Display**
- Below input text, **translated text appears** with fade-in animation
- Translation language: User's selected target language
- **Font size**: Slightly larger than input (easier to read key output)
- **Translation is contextual**: Not literal — uses TranslateGemma with system prompt aware of:
  - Current city/region (geolocation)
  - Cultural context
  - Colloquialisms and local phrases

**Stage 3: Audio Output Button**
- **Glowing play button** prominently displayed on card
- Text: "Speak Translation" or just icon (speaker with glow)
- **On tap**: Speaks translation aloud using Apple TTS or Kokoro
- Visual feedback: Button pulse during playback

**Card Layout** (bottom sheet):
```
┌─────────────────────────────────────┐
│ INPUT TEXT                          │
│ (What you said, in your language)   │
│                                     │
│ TRANSLATED TEXT                     │
│ (What it means, in target language) │
│                                     │
│  [GLOWING SPEAKER BUTTON]           │
│   "Hear Translation"                │
│                                     │
│ [HISTORY BUTTON] [COPY] [NEW INPUT] │
└─────────────────────────────────────┘
```

### Interaction Model

**Gesture 1: Tap "SPEAK" button**
- Records audio until natural pause or user taps "Done"

**Gesture 2: Tap translation play button**
- Speaks the translated text aloud

**Gesture 3: Tap flag (top-right)**
- **Modal/popup appears**: "Select Language"
- **Options**: Speak the language name ("Chinese", "Spanish", "French", etc.)
- Or: Display list of 20-30 languages (scroll + speak to select)
- **Feedback**: Flag changes + glow effect indicates ready state

**Gesture 4: Tap history bobble (top-left)**
- Slides in history panel from left
- Shows: Recent translation pairs (input + output)
- Tap any entry to re-speak the translation

---

## 🌍 Language & Location System

### On App Launch

**GeoLocation Detection**:
1. App requests location permission
2. Detects current country and city (GPS or IP-based fallback)
3. Looks up primary language of that country

**Example**:
- User in Tokyo, Japan → Primary language = Japanese
- User in Madrid, Spain → Primary language = Spanish
- User in New York, USA → Primary language = English

**Visual Result**:
- **Large flag bobble (top-right)** shows detected country flag
- **Main screen "SPEAK" animation** includes translations to that language prominently

### Language Selection

**User taps flag bobble** → **Language selection interface**:

**Option A: Voice-based selection**
- "Say the language you want"
- User speaks: "Chinese" / "Mandarin" / "Spanish" / "French"
- ASR recognizes language name
- **Sets as target translation language**
- **Visual feedback**: Flag updates, glow effect pulses to confirm

**Option B: Visual selection (fallback)**
- List of ~30 common languages
- Search by typing (if needed)
- Scroll + tap to select
- Flag emoji shows selection

**After Selection**:
- Flag bobble (top-right) updates to new language flag
- **"SPEAK" animation now rotates new language into cycle**
- Main screen "SPEAK" text may translate to new target
- System ready for new input

---

## 💬 Translation Engine & Context Awareness

### Standard Translation (Google Translate Approach)

Traditional translator = literal word-by-word or phrase-by-phrase mapping.

**Problem**: Loses nuance, cultural context, colloquialisms.

Example:
- Input (Spanish): "No hay nada de eso"
- Google Translate: "There is nothing of that" ❌ (literal, awkward)
- Human understanding: "There's nothing like that" or "That doesn't exist" ✅

### Our Approach: Context-Aware Translation via LLM

**Engine**: TranslateGemma 4B (quantized)

**System Prompt Design**:
```
You are a professional [SOURCE_LANG] → [TARGET_LANG] translator.

Your user is currently in: [CITY], [COUNTRY]
Local language/culture: [CULTURAL_CONTEXT]

Your goal:
1. Accurately convey meaning and nuances of the original text
2. Adapt phrasing to sound natural in [TARGET_LANG]
3. Consider cultural sensitivities and local expressions
4. Use colloquialisms appropriate to the region when helpful
5. Produce ONLY the translation without commentary

Translate the following:
```

**What This Enables**:
- ✅ Contextual translation (knows user is in Japan, translates for Japanese context)
- ✅ Natural phrasing (not literal word-for-word)
- ✅ Cultural awareness (respects local idioms and expressions)
- ✅ Colloquial support (can use local slang appropriately)

**Example with context**:
```
Input: "Can you point me to a good café?"
Location: Barcelona, Spain
Target: Catalan

Standard: "¿Puedes señalarme un buen café?"
Context-aware: "Em pots indicar un bon cafè?" (or even more natural local phrasing)
```

### Processing Flow

1. **Input**: User's spoken words (chunked by Whisper ASR)
2. **Language Detection**: Whisper identifies source language
3. **Context Injection**: System knows user's location (city, country)
4. **TranslateGemma**: Processes with context-aware prompt
5. **Output**: Natural, culturally-aware translation
6. **Warning Check**: Analyze translation for idioms/context issues (parallel)
7. **TTS**: Apple TTS or Kokoro reads translation aloud

---

## ⚠️ Translation Context Warning System

### The Problem

Some translations are inherently difficult because they involve:
- **Idioms**: "pickup basketball" → literal Chinese means "pick up a ball from the ground", but in American English it means "informal basketball game with strangers"
- **Sayings/Expressions**: "break a leg" → wishing someone luck, not a curse
- **Cultural Context**: "tailgate party" → no direct equivalent in many cultures
- **Ambiguous Words**: "bank" could be financial institution or river edge

Even with context-aware translation, users benefit from knowing when a translation required interpretation rather than direct mapping.

### The Solution: Two-Pass Translation Check

After translation completes, run a **second prompt** that analyzes:
1. The original text (source language)
2. The translated text (target language)
3. Whether the translation required non-obvious interpretation

**Output Format**:
- `OK!` — Translation is straightforward, direct mapping
- `WARNING!: [explanation paragraph]` — Translation required interpretation, here's the context

### Warning Check Prompt

```
You are a translation quality analyzer.

TASK: Analyze whether this translation required non-obvious interpretation.

SOURCE TEXT ({source_language}):
"{original_text}"

TRANSLATED TEXT ({target_language}):
"{translated_text}"

Determine if this translation is:
1. DIRECT - A straightforward translation where words/phrases map clearly
2. CONTEXTUAL - Required interpretation of idioms, expressions, cultural concepts, or ambiguous terms

If DIRECT, respond with exactly:
OK!

If CONTEXTUAL, respond with:
WARNING!: [1-3 sentence explanation of what context was needed, what the literal translation would have been, and why the contextual translation is better]

EXAMPLES:

Source: "Where is the train station?"
Translation: "駅はどこですか？"
Response: OK!

Source: "Let's play pickup basketball"
Translation: "ストリートバスケをしよう"
Response: WARNING!: "Pickup basketball" is an American idiom meaning an informal game with strangers at a public court. A literal translation would incorrectly suggest physically picking up a basketball. The translation uses "street basketball" (ストリートバスケ) which conveys the informal, impromptu nature.

Source: "Break a leg!"
Translation: "頑張って！"
Response: WARNING!: "Break a leg" is an English idiom wishing someone good luck, especially before a performance. A literal translation would sound like a curse. The translation uses "頑張って" (do your best/good luck) which captures the intended meaning.

Source: "I need to go to the bank"
Translation: "銀行に行かなければなりません"
Response: OK!

Source: "We're having a tailgate party"
Translation: "駐車場でバーベキューパーティーをします"
Response: WARNING!: "Tailgate party" is an American tradition of grilling food in parking lots before sporting events. The concept doesn't exist in Japanese culture. The translation describes it as "a barbecue party in the parking lot" to convey the activity.

Now analyze:
```

### UI Behavior

**Always-Present Warning Indicator**:
A small circular indicator appears on the translation card, showing the status of the context check.

**States**:

| State | Icon | Color | Click Action |
|-------|------|-------|--------------|
| Checking | Spinning loader | Gray | "Analyzing translation..." |
| OK | ✓ Checkmark | Green | "This was a straightforward translation, no special context needed." |
| Warning | ! Exclamation | Yellow/Amber | Shows popup with warning explanation |

**Visual Placement**:
```
┌─────────────────────────────────────┐
│ Your input text here           [⟳] │ ← Spinner while checking
│ (What you said)                     │
│                                     │
│ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─  │
│                                     │
│ 翻訳されたテキスト             [✓] │ ← Green check = OK
│ (Translated text)                   │
│     OR                              │
│ 翻訳されたテキスト             [!] │ ← Yellow ! = Warning
│ (Translated text)                   │
└─────────────────────────────────────┘
```

**Warning Popup (on tap)**:
```
┌─────────────────────────────────────┐
│ ⚠️ Translation Context              │
├─────────────────────────────────────┤
│                                     │
│ "Pickup basketball" is an American  │
│ idiom meaning an informal game      │
│ with strangers at a public court.   │
│ A literal translation would         │
│ incorrectly suggest physically      │
│ picking up a basketball.            │
│                                     │
│              [ Got it ]             │
└─────────────────────────────────────┘
```

**OK Popup (on tap)**:
```
┌─────────────────────────────────────┐
│ ✅ Translation Status               │
├─────────────────────────────────────┤
│                                     │
│ This was a straightforward          │
│ translation with no special         │
│ context needed.                     │
│                                     │
│              [ OK ]                 │
└─────────────────────────────────────┘
```

### Implementation Notes

**Parallel Processing**:
The warning check runs **in parallel** with TTS preparation, not sequentially:
1. Translation completes → Display translation immediately
2. Simultaneously: Start TTS prep AND start warning check
3. Warning indicator shows spinner until check completes
4. User can interact with translation while warning check runs

**Performance Target**:
- Warning check should complete in <500ms (small prompt, fast response)
- Should not block user from hearing translation

**Caching**:
- Cache warning results with translation in history
- Same source+target pair should not re-run warning check

### Edge Cases

| Scenario | Behavior |
|----------|----------|
| Warning check fails/times out | Show gray "?" icon, tap shows "Unable to analyze" |
| Very short input ("Hi") | Still run check, will return OK! |
| Multiple idioms in one input | Warning explains the most significant one |
| User taps before check completes | Show "Still analyzing..." |

---

## 📱 Complete Screen Layouts

### Screen 1: Main / Resting State

```
┌─────────────────────────────────────┐
│ 🕐 (history)        🇯🇵 (flag)      │ ← Top bar
│                                     │
│                                     │
│            ✨ SPEAK ✨             │ ← Glowing, pulsing
│         (animated glow)             │
│                                     │
│     HABLO / PARLA / 說話             │ ← Rotating every 3s
│    (translated "SPEAK" text)        │
│                                     │
│                                     │
│                                     │
│                                     │
└─────────────────────────────────────┘
```

### Screen 2: Recording (Brief Transition)

```
┌─────────────────────────────────────┐
│ 🕐              🇯🇵 (smaller now)   │
│                                     │
│  🎤 LISTENING...                    │
│     ~~~ ~~ ~~~ (waveform)           │
│                                     │
│                                     │
│                                     │
│  [ ✓ DONE ]  or wait for pause      │
│                                     │
└─────────────────────────────────────┘
```

### Screen 3: After Translation (Main Output State)

```
┌─────────────────────────────────────┐
│ 🕐 (history)    🇯🇵 (flag)         │ ← Smaller language bubble
│                                     │
│ ════════════════════════════════════ │
│                                     │
│ Your input text here                │ ← Source language input
│ (What you said, large font)         │
│                                     │
│ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─  │
│                                     │
│ あなたが言ったことはここにあります   │ ← Translation (target language)
│ (Translated, even larger font)      │
│                                  [✓]│ ← Context indicator (green ✓ or yellow !)
│                                     │
│     [🔊 HEAR TRANSLATION 🔊]       │ ← Glowing play button
│           (animated glow)           │
│                                     │
│  [📋 COPY] [🎤 NEW] [⏮ HISTORY]   │
│                                     │
└─────────────────────────────────────┘
```

**Context Indicator States**:
- `[⟳]` Spinning = Checking translation context
- `[✓]` Green = Straightforward translation (tap for confirmation)
- `[!]` Yellow = Context warning (tap for explanation)

### Screen 4: History Panel (Left Slide-in)

```
HISTORY
──────────────────────────────
[2 min ago]
"How do I get to the station?"
→ "駅へはどうやって行きますか?"
──────────────────────────────
[5 min ago]
"Where is the bathroom?"
→ "トイレはどこですか?"
──────────────────────────────
[8 min ago]
"Thank you"
→ "ありがとうございました"
──────────────────────────────
```

### Screen 5: Language Selection (Voice or Visual)

```
┌─────────────────────────────────────┐
│ SELECT TARGET LANGUAGE              │
├─────────────────────────────────────┤
│                                     │
│ 🎤 "Say a language name..."         │ ← Voice input
│    (listening...)                   │
│                                     │
│ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─  │
│                                     │
│ 🇨🇳 Chinese (简体中文)             │
│ 🇪🇸 Spanish (Español)              │
│ 🇫🇷 French (Français)              │
│ 🇯🇵 Japanese (日本語)              │
│ 🇮🇹 Italian (Italiano)             │
│ ...more                             │
│                                     │
└─────────────────────────────────────┘
```

---

## 🎬 Animation Details

### "SPEAK" Button Pulse (Resting State)

**Animation**:
- Scale: 1.0 → 1.08 → 1.0 (continuous)
- Duration: 2 seconds per cycle
- Easing: ease-in-out
- Opacity: 1.0 → 0.8 → 1.0 (subtle breathing effect)
- Glow blur: 8pt → 16pt → 8pt

**Purpose**: Draws attention, feels alive and inviting

### Language Rotation (Resting State)

**Cycle**: Every 3 seconds

```
Cycle 1: SPEAK (English) → fade out
         ↓
         HABLO (Spanish) → fade in
         Duration: 0.5s fade out + 2.5s display + 0.5s fade in

Cycle 2: HABLO → fade out
         ↓
         PARLA (Italian) → fade in

... repeats through ~8 languages including detected local language
```

**Priority Order**:
1. Detected local language (e.g., Japanese in Tokyo)
2. User's phone language (e.g., English if phone set to English)
3. Most spoken languages (Spanish, Mandarin, French, German, Portuguese, Arabic, Italian)

### Input Card Appearance

**When translation received**:
- **Slide up from bottom**: 300ms ease-out animation
- **Scale fade**: Start at scale 0.95, fade to 1.0
- **Shadow**: Drop shadow appears as card slides up

**Text appearance within card**:
- Input text: Fade in 200ms
- Divider: Subtle line appears
- Translated text: Fade in 300ms (slightly delayed for hierarchy)

### Play Button Pulse (During Output)

**When translation ready**:
- Scale: 1.0 → 1.1 → 1.0 (continuous)
- Duration: 1.5 seconds per cycle
- Glow: More intense than SPEAK button
- Color: Accent color with glow effect

**On tap**:
- Button flash (200ms white overlay)
- Audio plays through speakers

---

## 🛠️ Technical Stack

### On-Device Components

**Speech Recognition (ASR)**:
- Model: Whisper V3 Turbo (quantized)
- Size: ~800MB
- Language support: 99+ languages
- Chunking: Automatic break on sentence/pause
- Output: Text chunks with language detection

**Translation Engine**:
- Model: TranslateGemma 4B (quantized to int4)
- Size: ~2GB
- Languages: 55 official, effective for 99+ with context
- Input: Text chunk + system prompt with location context
- Output: Contextually-aware, culturally-sensitive translation
- Processing: ~200-500ms per chunk on iPhone 14+

**Text-to-Speech (TTS)**:
- Primary: Apple AVSpeechSynthesizer (native iOS)
- Fallback: Kokoro TTS (if custom voice quality desired in Phase 2)
- Latency: <100ms (Apple native) vs ~200ms (Kokoro)
- Languages: 30+ (Apple), 82M params (Kokoro English-primary)

**Location Services**:
- GeoLocation: Native iOS CLLocationManager
- Frequency: On app launch, check daily, on region change
- Fallback: IP-based location if GPS unavailable
- Privacy: All local, no data sent to servers

### Architecture

```
User Voice Input
       ↓
┌──────────────────┐
│  Whisper V3      │ (ASR - detect language, transcribe)
│  Turbo (809MB)   │
└──────────────────┘
       ↓
  Detected language + text chunks
       ↓
┌──────────────────┐
│  Build System    │ (inject location context)
│  Prompt          │
└──────────────────┘
       ↓
┌──────────────────┐
│ TranslateGemma   │ (contextual translation)
│ 4B int4 (2GB)    │
└──────────────────┘
       ↓
  Translated text → Display immediately
       ↓
       ├─────────────────────────────────┐
       ↓                                 ↓
┌──────────────────┐          ┌──────────────────┐
│ Apple TTS        │          │ Warning Check    │ (parallel)
│ or Kokoro        │          │ Prompt           │
└──────────────────┘          └──────────────────┘
       ↓                                 ↓
User hears translation         Context indicator
                               updates (✓ or !)
```

---

## 🌐 Geolocation & Context System

### Location Detection

**On Launch**:
1. Request location permission (iOS standard)
2. Get GPS coordinates (or IP-fallback)
3. Reverse geocode to [city, country]
4. Look up primary language of region

**Mapping**:
```
Tokyo, Japan → Japanese
Madrid, Spain → Spanish
Paris, France → French
New York, USA → English
Mumbai, India → Hindi / English
São Paulo, Brazil → Portuguese
Beijing, China → Mandarin Chinese
```

### Using Context in Translation

**System Prompt Injection**:

```
You are a professional [SOURCE] → [TARGET] translator.

CONTEXT:
- User's current location: [CITY], [COUNTRY]
- Cultural context: [BRIEF_DESCRIPTION]
- Common local expressions to be aware of:
  [LOCAL_IDIOMS_AND_PHRASES]

Translate with awareness of local culture and natural phrasing.
Produce ONLY the translation.

Translate:
[USER_TEXT]
```

**Examples**:

```
Location: Barcelona, Spain
Context: Catalan region, blend of Spanish and Catalan culture
Translation: Uses natural Spanish phrasing with Catalan awareness

Location: Mumbai, India
Context: English widely spoken, Hindi primary language
Translation: Balances English fluency with Hindi cultural context

Location: Beijing, China
Context: Mandarin dominant, formal business setting
Translation: Formal, respectful Mandarin phrasing
```

---

## 🔄 Complete User Flow

### Scenario: Tourist in Tokyo needs to ask for train station

**Step 1: App Launch**
- Detects location: Tokyo, Japan
- Sets default language to Japanese
- Shows flag 🇯🇵 in top-right
- Main screen shows "SPEAK" with rotating Japanese "話して" (speak)

**Step 2: User taps "SPEAK"**
- Microphone activates
- User speaks (in English): "Excuse me, can you point me to the nearest train station?"
- Audio captured and processed

**Step 3: Whisper ASR**
- Recognizes as English
- Transcribes: "Excuse me, can you point me to the nearest train station?"

**Step 4: System Prompt Built**
```
You are a professional English → Japanese translator.
User is in: Tokyo, Japan
Cultural context: Respectful, formal, tourist asking local for directions

Translate naturally for Japanese speaker in Tokyo context:
[User text]
```

**Step 5: TranslateGemma Translation**
- Processes with context
- Outputs: "すみません、一番近い駅を指していただけますか？"
- (More natural than literal: "近い駅を示してもらえますか")

**Step 6: Display Output Card**
- Bottom card slides up
- Shows: English input + Japanese translation
- Glowing play button ready

**Step 7: User taps Play Button**
- Apple TTS speaks Japanese translation aloud
- User repeats to local person (or they respond, triggering new translation)

**Step 8: New Input**
- Local person responds in Japanese
- User can tap new speech to translate their response

**Step 9: History Tracking**
- Each pair stored in history
- User can tap history to re-speak earlier translations

---

## 📐 UI Component Specifications

### Bobbles (Interactive Buttons)

**History Bobble (top-left)**:
- Size: 56×56 pt (1× scale at rest)
- Icon: Clock / folder / clock-history
- Tap: Slides history panel from left edge
- Visual state: Subtle shadow, slight tap feedback

**Language Flag Bobble (top-right)**:
- Size: 72×72 pt (larger, more prominent)
- Content: Country flag emoji + ISO country code below
- States:
  - Resting: Flag + subtle shadow
  - Hover: Glow effect enabled
  - Tap: Selection menu appears / voice input activates
  - After selection: Glow pulse (confirms selection)

### Cards & Sheets

**Main Card (Output)**:
- Position: Bottom of screen
- Padding: 20pt margins
- Corner radius: 24pt (top corners only, bottom square)
- Background: White / dark gray (mode-dependent)
- Shadow: Elevated shadow effect
- Animation: Slide up with spring physics (bounce 0.1)

**Buttons on Card**:
- Play button: 64×64pt, centered, glow effect
- Secondary buttons: 44×44pt each, below
- Highlight color: Accent color (primary brand color)
- Tap feedback: Spring scale down and back

### Text Hierarchy

**"SPEAK" (main button text)**:
- Font: Inter / San Francisco Pro Bold
- Size: 96pt (main), 72pt (secondary)
- Color: Primary brand color (blue / accent)
- Line height: 1.0

**Input text (user's words)**:
- Font: Inter / San Francisco Pro Medium
- Size: 32pt
- Color: Dark gray / light gray (mode-dependent)
- Line height: 1.2

**Translated text (output)**:
- Font: Inter / San Francisco Pro Regular
- Size: 36pt (slightly larger for emphasis)
- Color: Accent color or primary text
- Line height: 1.3

---

## 🎯 Key Design Principles

### 1. **Speech-First, Not Keyboard**
- No text input boxes (except fallback)
- Primary interaction: Tap mic → Speak → See result
- No typing needed (travelers may not have time/signal for typing)

### 2. **Big Fonts, Simple Screens**
- Minimal text per screen
- Large, readable fonts (accessibility + impact)
- One clear action per screen (not cluttered)

### 3. **Motion Drives Experience**
- Animations are purposeful, not decorative
- Cards slide, buttons pulse, text fades
- Communicates state through motion

### 4. **Context > Literal Translation**
- Knows location, adjusts translation tone
- Understands culture, provides natural phrasing
- Not just word-for-word replacement

### 5. **Privacy & Offline First**
- All processing on device
- No cloud dependencies
- No data leaves phone

### 6. **Accessibility**
- High contrast options
- Large tap targets (56×56 minimum)
- VoiceOver support
- Haptic feedback for key interactions

---

## 🚀 Implementation Roadmap

### Phase 1 (MVP - Weeks 1-2)
- ✅ Core speech → translate → speak pipeline
- ✅ Simple main screen with pulsing SPEAK
- ✅ Basic output card with translation
- ✅ Apple TTS for audio output
- ✅ Whisper V3 Turbo ASR
- ✅ TranslateGemma 4B translation
- ⏳ Basic language selection (tap flag)

### Phase 2 (Polish - Weeks 3-4)
- 🎨 Full animation suite (pulse, fade, slide effects)
- 🌍 Geolocation detection + context injection
- 🗣️ Voice-based language selection ("Say the language")
- 📱 History panel and replay functionality
- 🎯 Refined UI components and spacing
- 🔊 Kokoro TTS integration (optional, high-quality voices)
- ⚠️ Translation context warning system (idiom/expression detection)

### Phase 3 (Enhancement - Week 5+)
- 🎤 Improved ASR accuracy on noisy audio
- 🌐 Offline language pack updates
- 📊 Usage analytics (local only)
- 🎨 Dark mode refinements
- 🧩 Widget support (shortcut to translate)
- 🤝 Share translations via messaging

---

## 🎬 Visual Reference / Mood

**Visual Style**: Modern, minimalist, with soft glowing effects

**Color Palette**:
- Primary: Accent color (blue, brand color)
- Background: Clean white or dark gray
- Text: High contrast (black/white depending on mode)
- Glow: Soft, 8-16pt blur, subtle

**Animations**: Spring-based, not linear
- Damping ratio: 0.7 (feels natural, not bouncy)
- Stiffness: 100-150 (responsive, not sluggish)

**Typography**: San Francisco Pro / Inter
- Modern, clean, easy to read
- No serifs (contemporary feel)

**Micro-interactions**:
- Tap feedback: Light haptic + subtle scale
- Loading: Animated dots or subtle spinner (no jarring)
- Success: Brief checkmark animation + glow pulse

---

## ✅ Success Metrics

### Core Functionality
- ✅ Speech recognized and transcribed accurately
- ✅ Translation is contextual and natural (not literal)
- ✅ Audio output is clear and properly localized
- ✅ All processing happens offline (no network required)

### User Experience
- ✅ Time from tap to first translation: <2 seconds
- ✅ Time to hear translation: <3 seconds total
- ✅ Visual feedback for every user action
- ✅ No crashes or errors during normal use

### Design & Polish
- ✅ Animations are smooth (60 FPS)
- ✅ Text is readable (large, high contrast)
- ✅ All buttons are easily tappable (56×56 minimum)
- ✅ Dark mode works seamlessly

---

## 📋 Status

**Design Phase**: Complete
**Next Step**: Create TODOs for implementation phases
**Related Research**: See `agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md` for model selections

**Questions to Clarify During Implementation**:
- Exact color palette for brand colors
- Animation timing preferences (duration, easing)
- Language priority order beyond top 8
- Fallback behavior if any model fails (graceful degradation)

---

## 📎 References

- **ASR/Translation Model Details**: `agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md`
- **iOS Implementation**: `TODO_LOOP_IMPLEMENTATION.md`
- **TODO System**: `TODOS/README.md` and `TODOS/QUICKSTART.md`

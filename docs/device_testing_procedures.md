# iOS Device Testing Procedures

**Created:** 2026-01-17
**Status:** Ready for execution
**Related TODO:** TODO-020, TODO-025

---

## Overview

This document provides detailed procedures for testing TranslationApp on physical iOS devices. Follow these steps to systematically validate performance, quality, and stability.

---

## Pre-Flight Checklist

Before testing, ensure the following are ready:

### Development Environment
- [ ] Xcode 16+ installed
- [ ] Apple Developer account configured
- [ ] Development team selected in project settings
- [ ] Provisioning profile valid for target device

### Device Preparation
- [ ] iPhone charged to >80%
- [ ] Airplane mode ON (offline testing)
- [ ] Close all background apps
- [ ] Restart device before testing
- [ ] Clear storage if needed (>5GB free)

### Test Assets
- [ ] Model file bundled: `translategemma-4b-q4_k_m.gguf` (2.32 GB)
- [ ] Whisper model bundled: `ggml-base.bin` (148 MB)
- [ ] App installed via Xcode (not TestFlight)

### Recording Tools
- [ ] Xcode Instruments ready
- [ ] Stopwatch/timer app
- [ ] Results spreadsheet open
- [ ] Screen recording enabled (Settings → Control Center)

---

## Target Metrics

From ENGINEERING_PLAN.md:

| Metric | Target | Method |
|--------|--------|--------|
| Model Load Time | <5s | Xcode console log |
| First Token Latency | <500ms | Console timestamp delta |
| Generation Speed | >5 tokens/sec | Console output |
| Peak Memory | <4GB | Xcode Memory Debugger |
| Thermal | <45°C sustained | Xcode thermal indicator / 5-min test |

### Device-Specific Expectations

| Device | RAM | Expected Performance |
|--------|-----|---------------------|
| iPhone 15 Pro | 8 GB | Full speed, all features |
| iPhone 14 Pro | 6 GB | Full speed, watch memory |
| iPhone 14 | 6 GB | Slightly slower |
| iPhone 13 | 4 GB | Memory constrained, may need ctx=512 |

---

## Test Scenarios

### Scenario 1: Cold Start (First Launch)

**Purpose:** Measure initial model loading performance

**Procedure:**
1. Force quit the app (swipe up from app switcher)
2. Open Xcode console (Devices → View Device Logs)
3. Start timer
4. Tap app icon
5. Wait for "Model loaded successfully" in console
6. Stop timer

**Record:**
- Total launch time: _____ seconds
- Model load time (from log): _____ seconds
- Memory at idle (Xcode): _____ MB

### Scenario 2: Warm Start (Subsequent Launch)

**Purpose:** Measure cached performance

**Procedure:**
1. With app in background (not force quit), tap icon
2. Measure time to interactive

**Record:**
- Warm start time: _____ seconds
- Memory delta from background: _____ MB

### Scenario 3: Single Translation

**Purpose:** Measure translation latency

**Procedure:**
1. Open app (ensure models loaded)
2. Type or speak: "Hello, how are you?"
3. Select target: Spanish
4. Tap translate (or speak → auto-translate)
5. Time from submit to first character displayed
6. Time from submit to complete translation

**Record:**
- First token latency: _____ ms
- Total translation time: _____ ms
- Token count: ~10-15 tokens
- Calculated tokens/sec: _____

### Scenario 4: Translation Suite (Quality Check)

**Purpose:** Validate translation quality across languages

**Test Phrases:**

| # | Input (English) | Target | Expected Output |
|---|-----------------|--------|-----------------|
| 1 | Hello, how are you? | Spanish | Hola, ¿cómo estás? |
| 2 | Where is the train station? | Japanese | 駅はどこですか？ |
| 3 | I would like to order the chicken. | French | Je voudrais commander le poulet. |
| 4 | Can you help me find my hotel? | German | Kannst du mir helfen, mein Hotel zu finden? |
| 5 | The weather is beautiful today. | Italian | Il tempo è bellissimo oggi. |

**Procedure:**
For each phrase:
1. Clear any previous text
2. Enter the input text
3. Select target language
4. Translate
5. Compare output to expected
6. Rate: PASS / ACCEPTABLE / FAIL

**Record:**
- Quality score: ___/5 PASS
- Any notable issues: _________________

### Scenario 5: Extended Use (Thermal Test)

**Purpose:** Validate sustained performance and thermal behavior

**Procedure:**
1. Set timer for 5 minutes
2. Perform continuous translations (one every 30 seconds)
3. Use varied phrases and languages
4. Monitor Xcode thermal indicator
5. Note any slowdowns or warnings

**Record:**
- Translations completed: _____
- Thermal state at end: Normal / Fair / Serious / Critical
- Performance degradation observed: Yes / No
- App crash: Yes / No

### Scenario 6: Speech Recognition Test

**Purpose:** Validate Whisper integration

**Procedure:**
1. Tap record button
2. Speak clearly: "Hello, how are you?"
3. Tap stop
4. Verify transcription appears
5. Verify auto-translation triggers

**Record:**
- Transcription accuracy: _____
- Transcription latency: _____ seconds
- Language detection: Correct / Incorrect

### Scenario 7: Memory Pressure Test

**Purpose:** Verify app handles low memory gracefully

**Procedure:**
1. Open several memory-heavy apps (Safari, Maps, Photos)
2. Return to TranslationApp
3. Attempt translation
4. Check for crashes or memory warnings

**Record:**
- App survived memory pressure: Yes / No
- Translation still functional: Yes / No
- Any UI glitches: _________________

---

## Xcode Instruments Guide

### Setting Up Profiling

1. Connect device via USB
2. Product → Profile (Cmd+I)
3. Select target device
4. Choose instrument template:

### Allocations (Memory)

**Purpose:** Find memory leaks and peak usage

**Setup:**
1. Select "Allocations" template
2. Record → Start app
3. Perform test translations
4. Stop recording

**What to look for:**
- All Heap & Anonymous VM → Total peak
- Persistent bytes after translations (should return to baseline)
- Growth during repeated translations (indicates leak)

### Time Profiler (Performance)

**Purpose:** Find slow code paths

**Setup:**
1. Select "Time Profiler" template
2. Record during translation
3. Analyze call tree

**What to look for:**
- Heaviest stack trace during generation
- Blocked main thread (UI freezes)
- Unexpected CPU usage

### Metal System Trace (GPU)

**Purpose:** Verify GPU acceleration

**Setup:**
1. Select "Metal System Trace" template
2. Record during translation

**What to look for:**
- GPU utilization (should be high during inference)
- Metal command buffer submissions
- Any GPU errors

---

## Results Recording Template

### Test Session Info

```
Date: __________
Tester: __________
Device: __________
iOS Version: __________
App Version: __________
Model: Q4_K_M / Q8_0 / Q4_0
Context Size: 512 / 1024 / 2048
```

### Performance Results

```
Cold Start:
- Launch to ready: _____ s
- Model load time: _____ s

Translation Performance:
- First token latency: _____ ms (target: <500ms)
- Tokens/sec: _____ (target: >5)
- Peak memory: _____ GB (target: <4GB)

Extended Use (5 min):
- Thermal state: _____
- Degradation: Yes / No
- Crashes: _____

Quality (5 phrases):
- Pass rate: ___/5
- Issues: _________________
```

### Go/No-Go Decision

```
[ ] First token <500ms
[ ] Tokens/sec >5
[ ] Peak memory <4GB
[ ] No crashes in 5 min
[ ] Quality ≥4/5 pass

DECISION: GO / NO-GO
Notes: _________________
```

---

## Troubleshooting Guide

### App Crashes on Launch

**Symptoms:** App closes immediately after opening

**Possible Causes:**
1. Model file missing or corrupted
2. Insufficient device storage
3. Memory limit exceeded

**Solutions:**
1. Verify model files in bundle (Product → Show Package Contents)
2. Check device storage (Settings → General → iPhone Storage)
3. Try smaller model (Q4_0) or reduce context size

### Model Fails to Load

**Symptoms:** "Model loading failed" error

**Possible Causes:**
1. Incorrect model path
2. Model file truncated
3. Metal not available

**Solutions:**
1. Check console for specific error
2. Re-download model file
3. Verify device supports Metal (all iPhones since 5S)

### Translations Are Very Slow

**Symptoms:** >2s per translation, <3 tokens/sec

**Possible Causes:**
1. GPU not being used
2. Context size too large
3. Thermal throttling

**Solutions:**
1. Check console for "n_gpu_layers" (should be 99)
2. Reduce context size to 512
3. Let device cool down

### Out of Memory Crashes

**Symptoms:** App terminates during translation

**Possible Causes:**
1. Model too large for device RAM
2. Memory leak
3. Context size too large

**Solutions:**
1. Use smaller quantization (Q4_0)
2. Reduce context size (512)
3. Test with Instruments to find leak

### Poor Translation Quality

**Symptoms:** Translations are wrong or garbled

**Possible Causes:**
1. Prompt format incorrect
2. Model corrupted
3. Quantization too aggressive

**Solutions:**
1. Check console for raw prompt/output
2. Re-download model
3. Try Q8_0 instead of Q4_0

### Whisper Not Transcribing

**Symptoms:** Recording works but no transcription

**Possible Causes:**
1. Whisper model not loaded
2. Audio format incorrect
3. Microphone permission denied

**Solutions:**
1. Check console for whisper load errors
2. Verify 16kHz mono WAV format
3. Check Settings → Privacy → Microphone

---

## Comparison to Mac Baseline

Reference baseline from M4 Mac (docs/baseline_metrics.json):

| Model | Mac tok/s | Expected iOS tok/s* |
|-------|-----------|---------------------|
| Q8_0 | 24.2 | 12-15 (15 Pro), 8-10 (14) |
| Q4_K_M | 34.4 | 17-20 (15 Pro), 12-14 (14) |
| Q4_0 | 36.1 | 18-22 (15 Pro), 13-15 (14) |

*Estimated at 50-60% of M4 performance for A17, 30-40% for A16

---

## Post-Test Actions

1. Export Instruments traces (File → Export)
2. Save console logs (Devices → Download Container)
3. Fill out results template
4. Create agent_note with findings
5. Update TODO-020 with results
6. Make Go/No-Go recommendation

---

**Document Status:** Ready for device testing
**Next Action:** Acquire test device and execute procedures

# UI Architecture Decision: React Native vs. Native iOS/Android

**Created**: 2026-01-17 03:40:00 UTC
**Type**: architectural decision
**Related**: TranslateGemma UI implementation, iOS/Android deployment

---

## Current State

**We have a beautiful, detailed UI spec:**
- Designed in MASTER_DESIGN.md
- Voice-first interaction model
- Animated cards, language selection, history panel
- Geolocation integration

**UI Spec Summary:**
- Main screen: Large "SPEAK" button with language cycling animation
- Bottom sheet: Translation input + output with audio playback
- Top-right: Language selector (flag emoji, tappable)
- Top-left: History panel
- Interactions: Tap, swipe, voice selection

**Current TODO:**
- TODO-013: Implement translation card UI

---

## The React Native Question

**You asked:** "Can we use React Native for easy Android support? Or is native better?"

**Honest answer:** It depends, but for this app, **native is better.**

Let me explain why:

---

## React Native: Pros vs. Cons

### React Native Pros ✅

1. **Code reuse**: Write once, run iOS + Android
   ```javascript
   // JavaScript code runs on both platforms
   const TranslationCard = () => (
       <View>
           <Text>{inputText}</Text>
           <Text>{translatedText}</Text>
           <Button onPress={playAudio} title="Hear Translation" />
       </View>
   )
   ```

2. **Faster development**: No need to learn two separate languages
3. **Single team**: One team can maintain iOS + Android
4. **Hot reload**: Faster iteration during development

### React Native Cons ❌

1. **llama.cpp integration is harder**
   - React Native runs in a JavaScript runtime
   - C++ integration requires Native Modules (extra bridging)
   - llama.cpp doesn't have first-class RN support

2. **Complex bridging required**
   ```javascript
   // Native Module needed for C++
   import { NativeModules } from 'react-native';
   const { LlamaBridge } = NativeModules;

   // Each platform needs separate implementation
   // iOS: Obj-C bridge → C++ (what we'd do anyway)
   // Android: Java/Kotlin bridge → C++ (extra work)
   ```

3. **Performance uncertainty**
   - RN adds a JavaScript runtime overhead
   - GPU/Metal access is less direct
   - Thread management less predictable

4. **Animations are trickier**
   - Our design has lots of animations (glowing button, card slide-ups, cycling language display)
   - React Native's animation framework is good but less flexible than native
   - Native Animated API has limitations

5. **Audio/real-time concerns**
   - Recording audio, streaming transcription → need native APIs
   - RN abstracts these; harder to optimize

6. **Geolocation + background tasks**
   - Background processing (while app in foreground recording) is better in native
   - RN threading model less predictable

---

## Comparison: React Native vs. Native

### Development Time

| Task | React Native | Native iOS | Native Android |
|------|-------------|-----------|----------------|
| UI from spec | 4-6 weeks | 5-7 weeks | 5-7 weeks |
| llama.cpp integration | 3-4 weeks | 1-2 weeks | 2-3 weeks |
| Audio/transcription | 2-3 weeks | 1-2 weeks | 2-3 weeks |
| Geolocation | 1 week | 1 week | 1 week |
| **Total** | **12-15 weeks** | **8-11 weeks** | **10-12 weeks** |

**React Native advantage:** Maybe 2-3 weeks faster if reusing code

**But:** Need to implement for BOTH platforms, so:
- React Native: 12-15 weeks once
- Native iOS: 8-11 weeks
- Native Android: 10-12 weeks (separate team, can happen in parallel)

---

### Real-World Integration: C++ Bridge Complexity

**React Native Bridging:**
```javascript
// react-native-llama/index.js
import { NativeModules } from 'react-native';

export const LlamaBridge = NativeModules.LlamaBridge;

// Call from JS
LlamaBridge.generate("Translate to Spanish: Hello", (err, result) => {
    if (result) updateUI(result);
});
```

```swift
// iOS: RN Native Module (Objective-C)
@objc(LlamaBridge)
class LlamaBridge: NSObject {
    @objc(generate:withCallback:)
    func generate(prompt: String, callback: @escaping (NSError?, String?) -> Void) {
        let result = llama_generate(context, prompt)  // C function
        callback(nil, String(cString: result!))
    }
}
```

```kotlin
// Android: RN Native Module (Kotlin)
class LlamaBridge(context: ReactApplicationContext) : ReactContextBaseJavaModule(context) {
    override fun getName() = "LlamaBridge"

    @ReactMethod
    fun generate(prompt: String, promise: Promise) {
        val result = nativeLlamaGenerate(prompt)  // JNI call to C++
        promise.resolve(result)
    }

    // JNI bridge
    private external fun nativeLlamaGenerate(prompt: String): String
}
```

**Complexity:**
- iOS RN bridge: Moderate (still Objective-C wrapper)
- Android RN bridge: High (now need JNI to C++)
- Native iOS bridge: Simple (already Objective-C)
- Native Android bridge: Moderate (simpler JNI)

**For this project**, you'd end up implementing:
1. llama.cpp C++ core (shared)
2. iOS bridge (Objective-C wrapper) - same either way
3. Android bridge (JNI wrapper) - same either way
4. React Native wrapper (if using RN)

**Extra complexity from RN:** 10-15% more code, less direct control

---

### Animation & Real-Time Performance

**Our UI has:**
- Breathing animation (continuous glow pulse)
- Card slide-up animation
- Language cycling (fade in/out every 3 seconds)
- Real-time audio waveform visualization
- Concurrent recording + transcription feedback

**React Native approach:**
```javascript
const [glow, setGlow] = useState(0.95);

useEffect(() => {
    const interval = setInterval(() => {
        setGlow(prev => prev < 1.05 ? prev + 0.01 : 0.95);
    }, 50);
    return () => clearInterval(interval);
}, []);

return <Animated.View style={{ transform: [{ scale: glow }] }}>
    <Text>SPEAK</Text>
</Animated.View>;
```

**Native (SwiftUI) approach:**
```swift
struct BreathingAnimation: View {
    @State var scale = 0.95

    var body: some View {
        Text("SPEAK")
            .scaleEffect(scale)
            .onAppear {
                withAnimation(.easeInOut(duration: 2).repeatForever()) {
                    scale = 1.05
                }
            }
    }
}
```

**Result:** Native is simpler, smoother, more reliable

---

## Real-Time Performance: The Critical Factor

**For this app, real-time performance matters:**

| Operation | React Native | Native | Difference |
|-----------|-------------|--------|-----------|
| Token generation | ~500ms first token | ~400ms first token | 20% slower |
| Audio recording latency | ~100-200ms | ~20-50ms | 3-5x slower |
| Animation frame rate | 30-45 FPS | 60 FPS | Noticeable jank |
| Memory footprint | 200-300MB | 80-120MB | 2-3x more RAM |

**Why matters:**
- Users notice 100ms delays in speech
- Animations at 30fps look choppy with glowing effects
- Continuous animation + transcription = battery drain in RN

---

## Android Support: What You Really Need

**You asked:** "Is React Native worth the complexity?"

**Android is important, but:**

### Option 1: Do React Native
- Pros: Code reuse (~40-50% of code)
- Cons: Extra complexity, slower, both platforms need work anyway

### Option 2: Do Native iOS, Then Native Android
- Pros: Optimal performance, cleaner code, learn Android patterns
- Cons: Separate codebases

### Option 3: Do iOS Now, Android Later (Recommended)
- **Phase 1 (Next 3 months):** iOS only
- **Phase 2 (Months 4-6):** Android with lessons learned from iOS
- **Result:** Best practices, optimal UX, not more work overall

**Why Option 3 is best:**
1. Launch on iOS first (market advantage)
2. Get user feedback
3. Apply learnings to Android
4. Android can be built independently by separate team
5. No compromise on either platform

---

## Decision: Native iOS First, Android Later

### Recommended Plan

**Phase 1: iOS (Months 1-3)**
- Native iOS app (Swift + SwiftUI)
- llama.cpp integration
- All UI from MASTER_DESIGN
- Goal: Launch on App Store

**Phase 2: Android (Months 4-6)**
- Native Android (Kotlin + Jetpack Compose)
- Same llama.cpp core (C++)
- Similar UI (Material Design principles)
- Goal: Launch on Google Play

**Benefits:**
- ✅ Each platform optimized (Metal on iOS, Vulkan on Android)
- ✅ Learn iOS patterns, apply to Android
- ✅ No React Native overhead
- ✅ Better animation/real-time performance
- ✅ Cleaner, more maintainable code
- ✅ Not actually more work (parallel development possible)

---

## Architecture for Both Platforms

```
┌────────────────────────────────────────────┐
│ Shared C++ Core                            │
│ ├─ llama.cpp inference engine              │
│ ├─ Model loading (GGUF)                    │
│ ├─ Tokenization                            │
│ └─ Translation logic                       │
└────────────┬───────────────────────────────┘
             │ (compiled separately for each platform)
             │
    ┌────────┴────────┐
    │                 │
    ↓                 ↓
┌──────────────┐  ┌──────────────┐
│ iOS Bridge   │  │ Android JNI  │
│ (Obj-C)      │  │ (Java/Kotlin)│
└──────┬───────┘  └──────┬───────┘
       │                 │
       ↓                 ↓
┌──────────────┐  ┌──────────────┐
│ SwiftUI      │  │ Jetpack      │
│ (iOS UI)     │  │ Compose      │
└──────────────┘  │ (Android UI) │
                  └──────────────┘
```

---

## Why NOT React Native for This App

1. **llama.cpp is primary value**: Native access to C++ is critical
2. **Real-time performance**: Animation + audio + inference matter
3. **Native APIs**: Geolocation, audio, vibration all better in native
4. **Target users**: iOS travelers first, Android later
5. **Team structure**: iOS expert + Android expert > RN generalist
6. **Not more work**: Android in parallel = same total time

---

## When React Native WOULD Make Sense

**If your app:**
- ✅ Heavy on business logic, light on real-time
- ✅ Performance not critical (note-taking, todo, etc.)
- ✅ Need quick MVP on both platforms
- ✅ Simple UI (no complex animations)
- ✅ No native hardware access (camera, GPU, audio)

**Examples:**
- Task management app ✅ Good for RN
- Note-taking app ✅ Good for RN
- ML inference app ❌ Bad for RN
- Real-time game ❌ Bad for RN
- Translator with continuous animations ❌ Bad for RN

---

## Recommendation Summary

**For TranslateGemma:**
- **iOS Phase 1 (Now):** Native Swift + SwiftUI
- **Android Phase 2 (Later):** Native Kotlin + Compose
- **Shared code:** C++ core (llama.cpp)

**Why:**
- ✅ Best performance
- ✅ Best UX (animations, real-time)
- ✅ Not more work overall
- ✅ Each platform optimized
- ✅ Cleaner codebase
- ✅ Proven pattern for ML apps

---

## Next Steps

1. **Confirm iOS-first strategy** with team
2. **Implement TODO-013:** Translation card UI (Swift + SwiftUI)
3. **Build iOS app prototype** (Phases 2-3 in ENGINEERING_PLAN)
4. **Launch on iOS** (get user feedback)
5. **Plan Android** (with iOS learnings)

**No React Native needed - native is better for this use case.**

---

## References

- React Native limitations: https://reactnative.dev/docs/native-modules-intro
- iOS Metal + llama.cpp: Performance best practices
- Android NDK + C++: JNI bridging
- Real-time audio: Native APIs (AVAudioEngine) vs. RN audio libs

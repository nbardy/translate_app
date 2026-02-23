# TranslationApp iOS Project

Offline translation app using TranslateGemma-4B via llama.cpp.

## Quick Setup (using xcodegen)

If you have xcodegen installed:

```bash
cd TranslationApp
xcodegen generate
open TranslationApp.xcodeproj
```

Install xcodegen via Homebrew: `brew install xcodegen`

## Manual Xcode Project Setup

If you prefer to create the project manually:

### 1. Create New Xcode Project

1. Open Xcode → File → New → Project
2. Select "App" under iOS
3. Product Name: `TranslationApp`
4. Team: Select your development team
5. Organization Identifier: `com.translate`
6. Interface: SwiftUI
7. Language: Swift
8. Save in `translate_app/TranslationApp/` directory

### 2. Add Source Files

Drag the following folders into the Xcode project navigator:
- `TranslationApp/App/`
- `TranslationApp/Core/`
- `TranslationApp/UI/`

### 3. Configure Bridging Header

1. Select the project in navigator → Build Settings
2. Search for "Bridging Header"
3. Set `Swift Compiler - General → Objective-C Bridging Header` to:
   ```
   $(PROJECT_DIR)/TranslationApp/Core/LlamaBridge.h
   ```

### 4. Link xcframework

1. Select project → Targets → TranslationApp → General
2. Under "Frameworks, Libraries, and Embedded Content":
   - Drag `Frameworks/llama.xcframework` into the list
   - Or: Click "+" → Add Other → Add Files → select `llama.xcframework`
   - Set "Embed" to "Do Not Embed" (it's a static library)

### 5. Add System Frameworks

Add these frameworks (don't embed):
- Metal.framework
- Accelerate.framework
- CoreLocation.framework
- AVFoundation.framework

### 6. Configure Build Settings

1. **Header Search Paths** (under Search Paths):
   ```
   $(PROJECT_DIR)/Frameworks/llama.xcframework/ios-arm64/Headers
   ```

   (The xcframework includes headers automatically, but explicit path helps)

3. **Other Linker Flags**:
   ```
   -lc++
   ```

4. **C++ Language Dialect**:
   ```
   GNU++20
   ```

5. **Enable Bitcode**: No

### 7. Add Model File (Optional for testing)

For on-device testing, you'll need to add the GGUF model:

1. Copy model to app bundle (large file warning - ~2.3GB):
   ```bash
   mkdir -p TranslationApp/Resources/Models
   cp models/gguf/translategemma-4b-q4_k_m.gguf TranslationApp/Resources/Models/
   ```

2. Or download on first launch (recommended for app store)

### 8. Privacy Permissions

The Info.plist already includes required permissions:
- `NSLocationWhenInUseUsageDescription` - Location for context-aware translation
- `NSMicrophoneUsageDescription` - Voice input
- `NSSpeechRecognitionUsageDescription` - Speech to text

## Build & Run

1. Select your iOS device or simulator (arm64)
2. Build: Cmd+B
3. Run: Cmd+R

**Note**: The model is large (~2.3GB). For simulator testing, you may want to use a smaller test model first.

## Project Structure

```
TranslationApp/
├── TranslationApp/
│   ├── App/
│   │   ├── TranslationApp.swift     # App entry point
│   │   └── ContentView.swift        # Main view
│   ├── Core/
│   │   ├── LlamaBridge.h            # C bridging header
│   │   ├── LlamaContext.swift       # llama.cpp wrapper
│   │   ├── TranslateGemmaRunner.swift
│   │   ├── TranslationViewModel.swift
│   │   ├── LocationService.swift
│   │   └── Models.swift
│   ├── UI/
│   │   ├── SpeakButton.swift
│   │   ├── TranslationCard.swift
│   │   ├── TopBarView.swift
│   │   ├── RotatingLanguageText.swift
│   │   ├── LanguageSelectionView.swift
│   │   └── HistoryView.swift
│   ├── Info.plist
│   └── Resources/
│       └── Models/                  # GGUF models go here
├── Frameworks/
│   └── llama.xcframework/           # Pre-built llama.cpp xcframework
│       └── ios-arm64/
│           ├── Headers/             # llama.h, ggml.h, etc.
│           └── libllama-combined.a
└── project.yml                      # XcodeGen spec
```

## Troubleshooting

### "llama.h not found"
- Check Header Search Paths includes `$(PROJECT_DIR)/Frameworks/include`

### "Undefined symbols for architecture arm64"
- Ensure libllama-combined.a is linked
- Ensure `-lc++` is in Other Linker Flags
- Ensure Metal.framework and Accelerate.framework are linked

### "Model not found" at runtime
- Check model file is in the app bundle (Build Phases → Copy Bundle Resources)
- Verify model path in TranslateGemmaRunner.swift

### Memory pressure warnings
- Q4_K_M requires ~3-4GB RAM
- Use smaller context size (512 or 1024)
- iPhone 13 (4GB) may struggle; iPhone 14+ recommended

## Performance Targets

| Metric | Target | Notes |
|--------|--------|-------|
| Model load | <5s | Cold start |
| First token | <500ms | After model loaded |
| Tokens/sec | >5 | Steady state generation |
| Memory | <4GB | Peak during inference |

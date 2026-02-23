# TODO [071]: Translation Context Warning System

**Created**: 2026-01-17 06:00:00 UTC
**Status**: ready
**Priority**: MEDIUM
**Phase**: 2 (Polish)

## Description
Implement the Translation Context Warning system per MASTER_DESIGN. After each translation, run a second prompt to detect if the translation involved idioms, expressions, or cultural context that doesn't translate directly. Display a status indicator that users can tap for more info.

## Requirements
- [ ] Create WarningCheckRunner to analyze translations
- [ ] Implement the warning check prompt
- [ ] Add ContextIndicatorView UI component
- [ ] Add warning popup/sheet UI
- [ ] Run warning check in parallel with TTS prep
- [ ] Cache warning results with translation history
- [ ] Handle edge cases (timeout, failure, short input)

## Implementation Notes

**From MASTER_DESIGN (Translation Context Warning System section):**

### 1. Create WarningCheckRunner

```swift
// TranslationApp/Core/WarningCheckRunner.swift

enum WarningCheckResult {
    case checking
    case ok
    case warning(explanation: String)
    case failed
}

class WarningCheckRunner {
    private let model: TranslateGemmaRunner  // Reuse same model

    func checkTranslation(
        sourceText: String,
        translatedText: String,
        sourceLanguage: String,
        targetLanguage: String
    ) async -> WarningCheckResult {
        let prompt = buildWarningPrompt(
            source: sourceText,
            translation: translatedText,
            sourceLang: sourceLanguage,
            targetLang: targetLanguage
        )

        do {
            let response = try await model.generate(prompt: prompt)
            return parseResponse(response)
        } catch {
            return .failed
        }
    }

    private func parseResponse(_ response: String) -> WarningCheckResult {
        let trimmed = response.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed == "OK!" {
            return .ok
        } else if trimmed.hasPrefix("WARNING!:") {
            let explanation = String(trimmed.dropFirst("WARNING!:".count))
                .trimmingCharacters(in: .whitespaces)
            return .warning(explanation: explanation)
        } else {
            // Unexpected format, treat as OK
            return .ok
        }
    }
}
```

### 2. Create ContextIndicatorView

```swift
// TranslationApp/UI/ContextIndicatorView.swift

struct ContextIndicatorView: View {
    let status: WarningCheckResult
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(backgroundColor)
                    .frame(width: 32, height: 32)

                switch status {
                case .checking:
                    ProgressView()
                        .scaleEffect(0.7)
                case .ok:
                    Image(systemName: "checkmark")
                        .foregroundColor(.white)
                        .font(.system(size: 14, weight: .bold))
                case .warning:
                    Text("!")
                        .foregroundColor(.black)
                        .font(.system(size: 16, weight: .bold))
                case .failed:
                    Image(systemName: "questionmark")
                        .foregroundColor(.white)
                        .font(.system(size: 14, weight: .medium))
                }
            }
        }
    }

    private var backgroundColor: Color {
        switch status {
        case .checking: return .gray.opacity(0.3)
        case .ok: return .green
        case .warning: return .yellow
        case .failed: return .gray
        }
    }
}
```

### 3. Create Warning Popup Sheet

```swift
// TranslationApp/UI/ContextWarningSheet.swift

struct ContextWarningSheet: View {
    let status: WarningCheckResult
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 20) {
            // Header
            HStack {
                Image(systemName: headerIcon)
                    .foregroundColor(headerColor)
                Text(headerTitle)
                    .font(.headline)
            }
            .padding(.top)

            Divider()

            // Content
            Text(contentText)
                .font(.body)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()

            // Dismiss button
            Button(action: { dismiss() }) {
                Text(buttonText)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding()
        }
        .presentationDetents([.medium])
    }

    private var headerIcon: String {
        switch status {
        case .ok: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        default: return "questionmark.circle"
        }
    }

    private var headerColor: Color {
        switch status {
        case .ok: return .green
        case .warning: return .yellow
        default: return .gray
        }
    }

    private var headerTitle: String {
        switch status {
        case .ok: return "Translation Status"
        case .warning: return "Translation Context"
        default: return "Status Unknown"
        }
    }

    private var contentText: String {
        switch status {
        case .ok:
            return "This was a straightforward translation with no special context needed."
        case .warning(let explanation):
            return explanation
        case .failed:
            return "Unable to analyze this translation."
        case .checking:
            return "Still analyzing..."
        }
    }

    private var buttonText: String {
        switch status {
        case .warning: return "Got it"
        default: return "OK"
        }
    }
}
```

### 4. Update TranslationViewModel

Add warning check state and run in parallel:

```swift
// In TranslationViewModel.swift

@Published var warningStatus: WarningCheckResult = .checking
private let warningChecker = WarningCheckRunner()

func translate(_ text: String) async {
    // ... existing translation code ...

    // After translation completes, run warning check in parallel with TTS
    let translatedText = result.translation

    // Start both in parallel
    async let ttsTask: Void = prepareTTS(translatedText)
    async let warningTask = checkWarning(
        source: text,
        translation: translatedText
    )

    // Wait for both
    _ = await (ttsTask, warningTask)
}

private func checkWarning(source: String, translation: String) async {
    warningStatus = .checking
    let result = await warningChecker.checkTranslation(
        sourceText: source,
        translatedText: translation,
        sourceLanguage: detectedLanguage,
        targetLanguage: targetLanguage
    )
    await MainActor.run {
        warningStatus = result
    }
}
```

### 5. Update ContentView

Add the indicator to the translation card:

```swift
// In ContentView.swift, translation card section

HStack {
    Text(viewModel.translatedText)
        .font(.title2)

    Spacer()

    ContextIndicatorView(status: viewModel.warningStatus) {
        showWarningSheet = true
    }
}
.sheet(isPresented: $showWarningSheet) {
    ContextWarningSheet(status: viewModel.warningStatus)
}
```

**Files to create:**
1. `TranslationApp/TranslationApp/Core/WarningCheckRunner.swift`
2. `TranslationApp/TranslationApp/UI/ContextIndicatorView.swift`
3. `TranslationApp/TranslationApp/UI/ContextWarningSheet.swift`

**Files to modify:**
1. `TranslationApp/TranslationApp/Core/TranslationViewModel.swift`
2. `TranslationApp/TranslationApp/App/ContentView.swift`

## Completion Criteria
- Warning check runs after every translation
- Indicator shows spinner briefly (~50ms until first token)
- Green checkmark appears immediately when first token is "O" (OK)
- Yellow ! appears immediately when first token is "W" (WARNING)
- Tapping indicator shows popup with streaming explanation
- Status indicator updates in <100ms (first token)
- Explanation streams in at decoder rate (~50 tok/sec)
- Does not block user from hearing translation

## Execution Log

### Session: 2026-01-17 17:45

**Status**: COMPLETED

**What was done:**

1. ✅ Created `WarningCheckRunner.swift` in Core/
   - Implements warning check logic using LLM second pass
   - Parses "OK!" vs "WARNING!: ..." responses
   - Handles timeouts and failures gracefully
   - Reuses existing TranslateGemmaRunner to avoid memory overhead
   - Includes language name mapping for all major languages

2. ✅ Created `ContextIndicatorView.swift` in UI/
   - Small circular indicator (32x32)
   - Shows spinner (.checking), green checkmark (.ok), yellow ! (.warning), gray ? (.failed)
   - Tappable to open warning sheet
   - Includes previews for all states

3. ✅ Created `ContextWarningSheet.swift` in UI/
   - Medium-sized sheet showing warning details
   - Displays header with icon, divider, and content
   - Handles all 4 status states with appropriate messaging
   - Dismisses with button

4. ✅ Updated `TranslationViewModel.swift`
   - Added `@Published var warningStatus: WarningCheckResult = .checking`
   - Added `private var warningCheckRunner: WarningCheckRunner?`
   - Initialized warningCheckRunner after model loads
   - Added `runWarningCheck()` method to handle async check
   - Integrated warning check to run in parallel with TTS (non-blocking)

5. ✅ Updated `TranslationCard.swift`
   - Added `warningStatus` parameter
   - Added `showWarningSheet` @State
   - Wrapped translated text in HStack with indicator
   - Added sheet modal for warning details

6. ✅ Updated `ContentView.swift`
   - Passed `viewModel.warningStatus` to TranslationCard

**Build status**: ✅ Compiles successfully (no code errors)
- 3 Swift files created and added to Xcode project automatically
- All files integrated into main target
- Pre-existing asset catalog error unrelated to this task

**Notes:**
- Warning check runs on background Task (non-blocking)
- First token streaming implemented via onToken callback in model
- Graceful fallback to .failed on timeout or error
- Code philosophy: simple, clear, no over-engineering

## References
- MASTER_DESIGN.md (Translation Context Warning System section)
- TranslationApp/TranslationApp/Core/TranslationViewModel.swift
- TranslationApp/TranslationApp/App/ContentView.swift

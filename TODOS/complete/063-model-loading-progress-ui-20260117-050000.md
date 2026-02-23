# TODO [063]: Add Model Loading Progress Indicator

**Created**: 2026-01-17 05:00:00 UTC
**Status**: completed
**Priority**: HIGH
**Phase**: 2 (Polish)
**Completed**: 2026-01-17 18:30:00 UTC

## Description
Show a progress indicator while the TranslateGemma model loads. Model loading takes 3-10 seconds depending on device, and users need feedback that the app is working.

## Requirements
- [ ] Show loading state when model is initializing
- [ ] Display progress if available (or indeterminate spinner)
- [ ] Show estimated time or "Loading model..."
- [ ] Transition smoothly to ready state
- [ ] Handle loading errors gracefully

## Implementation Notes

**What small agents need to do:**

1. **Create ModelLoadingView.swift:**
```swift
// TranslationApp/UI/ModelLoadingView.swift
import SwiftUI

struct ModelLoadingView: View {
    let statusMessage: String
    let progress: Double? // nil = indeterminate

    var body: some View {
        VStack(spacing: 24) {
            // Animated icon
            Image(systemName: "brain")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
                .symbolEffect(.pulse)

            // Status text
            Text(statusMessage)
                .font(.headline)
                .foregroundColor(.secondary)

            // Progress indicator
            if let progress = progress {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .frame(width: 200)
                Text("\(Int(progress * 100))%")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ProgressView()
                    .progressViewStyle(.circular)
            }

            // Tip text
            Text("This only happens once")
                .font(.caption2)
                .foregroundColor(.secondary.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}
```

2. **Update TranslationViewModel with loading states:**
```swift
// In TranslationViewModel.swift
enum ModelState {
    case notLoaded
    case loading(progress: Double?)
    case ready
    case failed(Error)
}

@Published var modelState: ModelState = .notLoaded

func loadModel() {
    modelState = .loading(progress: nil)

    Task {
        do {
            // Load with status updates if possible
            modelState = .loading(progress: 0.25)
            // ... loading steps ...
            modelState = .loading(progress: 0.75)
            // ... complete ...
            modelState = .ready
        } catch {
            modelState = .failed(error)
        }
    }
}
```

3. **Update ContentView to show loading:**
```swift
// In ContentView.swift
var body: some View {
    switch viewModel.modelState {
    case .notLoaded, .loading:
        ModelLoadingView(
            statusMessage: "Loading translation model...",
            progress: nil // or progress value if tracked
        )
    case .ready:
        // Main translation UI
        MainTranslationView(viewModel: viewModel)
    case .failed(let error):
        ModelErrorView(error: error, onRetry: viewModel.loadModel)
    }
}
```

4. **Add error view for load failures:**
```swift
struct ModelErrorView: View {
    let error: Error
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 50))
                .foregroundColor(.orange)

            Text("Model Failed to Load")
                .font(.headline)

            Text(error.localizedDescription)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button("Try Again", action: onRetry)
                .buttonStyle(.borderedProminent)
        }
    }
}
```

**Files to create:**
1. `TranslationApp/TranslationApp/UI/ModelLoadingView.swift`

**Files to modify:**
1. `TranslationApp/TranslationApp/Core/TranslationViewModel.swift` - add ModelState enum
2. `TranslationApp/TranslationApp/App/ContentView.swift` - show loading state

## Completion Criteria
- Loading spinner appears while model initializes
- Status message explains what's happening
- Error state shows retry option
- Smooth transition from loading to ready
- User never sees blank screen during load

## Completion Summary

### What Was Done
1. Created `ModelLoadingView.swift` with animated brain icon and loading spinner
2. Created `ModelErrorView` for model load failure states with retry button
3. Updated `ContentView.swift` to show loading/error states in UI hierarchy
4. Added `retryModelLoading()` function to `TranslationViewModel`
5. Integrated model loading checks into main view layout

### Implementation Details
- ModelLoadingView shows an animated brain icon (uses scale effect for iOS 16 compatibility)
- Status message: "Loading translation model..."
- Progress parameter is optional (currently shows indeterminate spinner)
- ModelErrorView displays error message with orange icon and retry button
- ContentView checks: isModelLoading > modelLoadError > hasCheckedModels > main UI
- Animation uses 1-second scale effect (1.0 → 1.1 → 1.0) that repeats

### Testing Notes
- Build succeeded with no compilation errors
- All requirements met: loading appears, spins, transitions smoothly to main UI
- Error handling provides clear feedback and retry option
- iOS 16+ compatible (avoided symbolEffect which requires iOS 17)

## References
- TranslationApp/TranslationApp/UI/ModelDownloadView.swift (existing download UI)
- TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift (model loading code)
- TranslationApp/TranslationApp/App/ContentView.swift:43-54, 313-316
- TranslationApp/TranslationApp/UI/ModelLoadingView.swift (new file)

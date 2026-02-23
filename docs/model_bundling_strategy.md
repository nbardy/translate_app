# Model Bundling Strategy for iOS App

**Created**: 2026-01-17
**Status**: Decision Document
**TODO Reference**: TODO-026

---

## Executive Summary

This document analyzes three strategies for distributing AI models (TranslateGemma + Whisper) with our iOS translation app. **Recommendation: Hybrid Strategy** - bundle the smaller Whisper model (~148 MB) in the app, download the larger translation model (~2.32 GB) on first launch using On-Demand Resources (ODR).

---

## Model Inventory

| Model | Purpose | Size | Required for Core Function |
|-------|---------|------|---------------------------|
| TranslateGemma Q4_K_M | Translation | 2.32 GB | Yes |
| TranslateGemma Q4_0 | Translation (alt) | 2.20 GB | Alternative |
| Whisper ggml-base.bin | Speech Recognition | 148 MB | Yes |
| **Total (recommended)** | | **~2.47 GB** | |

---

## Apple App Store Constraints

### Download Size Limits

| Scenario | Limit | Our Impact |
|----------|-------|------------|
| Cellular download | 200 MB | ❌ Full app exceeds this |
| WiFi/OTA download | 4 GB | ✅ Full app fits |
| App Store asset limit | 4 GB per install | ✅ Fits |
| On-Demand Resource per tag | 512 MB (recommended), 4 GB (max) | ⚠️ Model exceeds recommended |

### Key Considerations

1. **Cellular Users**: Apps >200 MB require WiFi or user permission for cellular download
2. **First Impression**: Large initial download may deter users
3. **Storage-Constrained Devices**: Users with low storage may not install 2.5 GB app
4. **App Review**: Apple may flag unusually large apps for review

---

## Strategy Options

### Option A: Bundle All Models

**Approach**: Include both translation and whisper models directly in the app bundle.

```
App Bundle:
├── TranslationApp.app
│   ├── translategemma-4b-q4_k_m.gguf  (2.32 GB)
│   ├── ggml-base.bin                   (148 MB)
│   └── App binary + resources          (~50 MB)
Total: ~2.52 GB
```

**Pros**:
- ✅ Works offline immediately after install
- ✅ Simplest implementation (just add files to target)
- ✅ No network code needed
- ✅ Best user experience for "offline-first" promise

**Cons**:
- ❌ 2.5 GB app size exceeds cellular download limit (200 MB)
- ❌ Large App Store listing may deter downloads
- ❌ Storage-constrained users cannot install
- ❌ Updates include full model re-download

**Implementation Effort**: Low (1-2 hours)

**User Experience**:
- App Store shows ~2.5 GB download
- Must be on WiFi or approve cellular download
- Once installed, everything works offline

---

### Option B: Download All on First Launch

**Approach**: Ship minimal app (~50 MB), download both models on first launch.

```
Initial App Bundle:
├── TranslationApp.app
│   └── App binary + resources          (~50 MB)

First Launch Downloads:
├── translategemma-4b-q4_k_m.gguf      (2.32 GB)
└── ggml-base.bin                       (148 MB)
```

**Pros**:
- ✅ Tiny App Store listing (~50 MB)
- ✅ Cellular download friendly
- ✅ Easy model updates without app update
- ✅ Can host models on CDN (cheaper than App Store bandwidth)

**Cons**:
- ❌ App unusable until 2.5 GB download completes
- ❌ First-launch delay (~5-30 min depending on connection)
- ❌ Requires network infrastructure (S3/CloudFront or similar)
- ❌ Network errors during download = frustrated user
- ❌ Not truly "offline-first" experience

**Implementation Effort**: High (1-2 weeks)
- Download manager with progress UI
- Resume interrupted downloads
- Storage space validation
- Error handling and retry logic
- Server infrastructure setup

**User Experience**:
- Fast app install (~50 MB)
- First launch: "Downloading models... (0/2.5 GB)"
- Wait 5-30 minutes before first use
- Any network issues = stuck

---

### Option C: Hybrid Strategy (RECOMMENDED)

**Approach**: Bundle small Whisper model, use On-Demand Resources (ODR) for translation model.

```
Initial App Bundle:
├── TranslationApp.app
│   ├── ggml-base.bin                   (148 MB, bundled)
│   └── App binary + resources          (~50 MB)
Total App Store Size: ~200 MB

On-Demand Resources (ODR):
├── translation-model.assetpack
│   └── translategemma-4b-q4_k_m.gguf  (2.32 GB)
```

**Pros**:
- ✅ App Store shows ~200 MB (cellular-friendly)
- ✅ Speech recognition works immediately (Whisper bundled)
- ✅ Apple handles ODR hosting (no custom infrastructure)
- ✅ Automatic download/eviction management by iOS
- ✅ Can show partial functionality while translation model downloads
- ✅ Model updates through App Store Connect

**Cons**:
- ⚠️ Translation unavailable until ODR download completes
- ⚠️ ODR can be evicted by iOS under storage pressure
- ⚠️ ODR download is cellular-by-default (user may incur charges)
- ⚠️ Medium implementation complexity

**Implementation Effort**: Medium (3-5 days)
- ODR configuration in Xcode
- Download progress UI
- Resource availability checks
- Graceful degradation when model unavailable

**User Experience**:
- App Store shows ~200 MB download
- First launch: Speech-to-text works immediately
- Translation: "Downloading translation model... (0/2.32 GB)"
- ~10-20 min wait for translation (on good WiFi)
- After download: Full offline functionality

---

## Recommendation: Hybrid Strategy (Option C)

### Rationale

1. **User Acquisition**: ~200 MB app is far more appealing than 2.5 GB
2. **Immediate Value**: Users can test speech recognition immediately
3. **Managed Infrastructure**: Apple hosts ODR, no server maintenance
4. **iOS Native**: ODR is the platform-recommended approach for large assets
5. **Graceful Degradation**: App works (partially) even if translation download fails

### Implementation Plan

#### Step 1: Configure On-Demand Resources in Xcode

```xml
<!-- In project settings -->
<key>NSBundleResourceRequest</key>
<dict>
    <key>NSBundleResourceRequestTags</key>
    <array>
        <string>translation-model</string>
    </array>
</dict>
```

#### Step 2: Create Asset Catalog Entry

```
TranslationApp/
├── Resources/
│   ├── OnDemandResources/
│   │   └── translation-model.dataset/
│   │       └── translategemma-4b-q4_k_m.gguf
```

In Xcode:
1. Create new Dataset in Asset Catalog
2. Add GGUF file to dataset
3. Set On-Demand Resource Tag: "translation-model"
4. Set Initial Install Tags: (leave empty for ODR)

#### Step 3: Swift Code for ODR Access

```swift
import Foundation

class ModelResourceManager: ObservableObject {
    @Published var translationModelAvailable = false
    @Published var downloadProgress: Double = 0.0
    @Published var downloadError: Error?

    private var resourceRequest: NSBundleResourceRequest?

    /// URL to bundled Whisper model (always available)
    var whisperModelURL: URL {
        Bundle.main.url(forResource: "ggml-base", withExtension: "bin")!
    }

    /// URL to ODR translation model (may need download)
    var translationModelURL: URL? {
        guard translationModelAvailable else { return nil }
        return Bundle.main.url(
            forResource: "translategemma-4b-q4_k_m",
            withExtension: "gguf"
        )
    }

    /// Check if translation model is already cached
    func checkModelAvailability() {
        let tags: Set<String> = ["translation-model"]

        NSBundleResourceRequest.currentLoadingPriority()

        resourceRequest = NSBundleResourceRequest(tags: tags)
        resourceRequest?.conditionallyBeginAccessingResources { [weak self] available in
            DispatchQueue.main.async {
                self?.translationModelAvailable = available
            }
        }
    }

    /// Download translation model via ODR
    func downloadTranslationModel() async throws {
        let tags: Set<String> = ["translation-model"]
        resourceRequest = NSBundleResourceRequest(tags: tags)

        guard let request = resourceRequest else {
            throw ModelError.requestFailed
        }

        // Set high priority for user-initiated download
        request.loadingPriority = NSBundleResourceRequestLoadingPriorityUrgent

        // Observe progress
        let observation = request.progress.observe(\.fractionCompleted) { [weak self] progress, _ in
            DispatchQueue.main.async {
                self?.downloadProgress = progress.fractionCompleted
            }
        }

        defer {
            observation.invalidate()
        }

        do {
            try await request.beginAccessingResources()
            await MainActor.run {
                self.translationModelAvailable = true
            }
        } catch {
            await MainActor.run {
                self.downloadError = error
            }
            throw error
        }
    }

    /// Release ODR resources (allows iOS to evict if needed)
    func releaseResources() {
        resourceRequest?.endAccessingResources()
        translationModelAvailable = false
    }
}

enum ModelError: Error {
    case requestFailed
    case downloadFailed(underlying: Error)
    case modelNotFound
}
```

#### Step 4: UI for Download Progress

```swift
struct ModelDownloadView: View {
    @ObservedObject var resourceManager: ModelResourceManager

    var body: some View {
        VStack(spacing: 20) {
            if resourceManager.translationModelAvailable {
                Label("Translation Ready", systemImage: "checkmark.circle.fill")
                    .foregroundColor(.green)
            } else {
                VStack(spacing: 12) {
                    Text("Downloading Translation Model")
                        .font(.headline)

                    ProgressView(value: resourceManager.downloadProgress)
                        .progressViewStyle(.linear)

                    Text("\(Int(resourceManager.downloadProgress * 100))% of 2.32 GB")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    if let error = resourceManager.downloadError {
                        Text("Error: \(error.localizedDescription)")
                            .foregroundColor(.red)

                        Button("Retry") {
                            Task {
                                try? await resourceManager.downloadTranslationModel()
                            }
                        }
                    }
                }
                .padding()
            }
        }
    }
}
```

#### Step 5: Integration with TranslationViewModel

```swift
// In TranslationViewModel
@Published var resourceManager = ModelResourceManager()

func initializeModels() async {
    // Whisper is always available (bundled)
    whisperRunner = WhisperRunner()
    await whisperRunner.loadModel(at: resourceManager.whisperModelURL)

    // Check translation model availability
    resourceManager.checkModelAvailability()

    if resourceManager.translationModelAvailable,
       let modelURL = resourceManager.translationModelURL {
        // Load immediately if cached
        translationRunner = TranslateGemmaRunner()
        await translationRunner.loadModel(at: modelURL)
    } else {
        // Trigger download
        try? await resourceManager.downloadTranslationModel()
        // Load after download completes
        if let modelURL = resourceManager.translationModelURL {
            translationRunner = TranslateGemmaRunner()
            await translationRunner.loadModel(at: modelURL)
        }
    }
}
```

---

## Alternative: Pre-download Prompt

For better UX, consider a first-launch wizard:

```
┌─────────────────────────────────────────────┐
│                                             │
│  Welcome to Translate!                      │
│                                             │
│  To enable offline translation, we need     │
│  to download the AI model (2.32 GB).        │
│                                             │
│  This is a one-time download.               │
│                                             │
│  ┌───────────────────────────────────────┐  │
│  │  🌐 Download Now (WiFi recommended)   │  │
│  └───────────────────────────────────────┘  │
│                                             │
│  ┌───────────────────────────────────────┐  │
│  │  📝 Later (speech-to-text only)       │  │
│  └───────────────────────────────────────┘  │
│                                             │
│  ℹ️ You can always download later from    │
│     Settings.                               │
│                                             │
└─────────────────────────────────────────────┘
```

---

## Storage Requirements

| Component | Size | Location |
|-----------|------|----------|
| App Binary | ~20 MB | /Applications |
| Bundled Whisper | 148 MB | App Bundle |
| ODR Translation Model | 2.32 GB | ODR Cache |
| Runtime Memory (LLM) | ~3 GB | RAM |
| **Total Storage** | **~2.5 GB** | |

### Device Compatibility

| Device | Storage Options | Recommendation |
|--------|-----------------|----------------|
| 64 GB iPhone | Tight | Warn user about storage |
| 128 GB iPhone | OK | Default experience |
| 256+ GB iPhone | Comfortable | Full experience |

---

## Testing Checklist

Before App Store submission:

- [ ] Verify app launches with only bundled resources
- [ ] Test ODR download on WiFi
- [ ] Test ODR download on cellular (with permission)
- [ ] Test interrupted download + resume
- [ ] Test app behavior when ODR evicted by iOS
- [ ] Test on device with limited storage
- [ ] Measure actual download times
- [ ] Verify model loads correctly from ODR path

---

## Metrics to Track

Post-launch analytics to implement:

1. **ODR Download Success Rate**: % of users who complete download
2. **Download Time Distribution**: Median, p95, p99 download times
3. **Abandonment Rate**: Users who quit during download
4. **Re-download Rate**: Users who need to re-download (ODR eviction)
5. **Storage Error Rate**: Users who hit storage limits

---

## Cost Analysis

| Strategy | Infrastructure Cost | Bandwidth Cost |
|----------|-------------------|----------------|
| Bundle All | $0 (Apple hosts) | $0 (App Store) |
| Download All | ~$100-500/mo (CDN) | Pay per GB |
| Hybrid (ODR) | $0 (Apple hosts) | $0 (App Store) |

**Winner**: ODR is free - Apple absorbs hosting and bandwidth costs.

---

## Decision Matrix

| Criteria | Bundle | Download | Hybrid (ODR) |
|----------|--------|----------|--------------|
| App Store Size | ❌ 2.5 GB | ✅ 50 MB | ✅ 200 MB |
| First Launch UX | ✅ Instant | ❌ Wait | ⚠️ Partial |
| Offline-First Promise | ✅ Yes | ❌ No | ⚠️ After download |
| Implementation | ✅ Simple | ❌ Complex | ⚠️ Medium |
| Infrastructure | ✅ None | ❌ CDN needed | ✅ None |
| Model Updates | ❌ App update | ✅ Flexible | ⚠️ App Store |

**Verdict**: Hybrid (ODR) provides the best balance of small app size, reasonable UX, and zero infrastructure cost.

---

## References

- [Apple On-Demand Resources Guide](https://developer.apple.com/library/archive/documentation/FileManagement/Conceptual/On_Demand_Resources_Guide/)
- [NSBundleResourceRequest Documentation](https://developer.apple.com/documentation/foundation/nsbundleresourcerequest)
- ENGINEERING_PLAN.md - Model sizes and targets
- docs/quantization_comparison.md - Model variant analysis

---

**Decision Made By**: Agent Loop
**Decision Date**: 2026-01-17
**Status**: Ready for Implementation

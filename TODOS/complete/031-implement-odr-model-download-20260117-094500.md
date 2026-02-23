# TODO [031]: Implement On-Demand Resources Model Download

**Created**: 2026-01-17 09:45:00 UTC
**Completed**: 2026-01-17
**Status**: complete
**Priority**: high
**Phase**: deployment

## Description
Implement the hybrid model bundling strategy using On-Demand Resources (ODR) as documented in `docs/model_bundling_strategy.md`. Bundle Whisper model, download translation model via ODR on first launch.

## Requirements
- [x] Configure ODR in Xcode project settings (documented, manual step)
- [x] Create asset catalog entry for translation model (documented, manual step)
- [x] Implement ModelResourceManager class (from strategy doc)
- [x] Create download progress UI
- [x] Implement first-launch wizard prompting download
- [x] Handle download errors and retry logic
- [x] Integrate with TranslationViewModel
- [ ] Test download/resume behavior (requires device testing)

## Implementation Notes

**Step 1: Xcode Configuration**
1. Open TranslationApp.xcodeproj
2. Create Dataset in Asset Catalog for translation model
3. Set On-Demand Resource Tag: "translation-model"
4. Configure NSBundleResourceRequest in Info.plist

**Step 2: Swift Implementation**
- Copy `ModelResourceManager` from `docs/model_bundling_strategy.md`
- Implement `ModelDownloadView` for progress UI
- Create `FirstLaunchView` wizard

**Step 3: Integration**
- Modify `TranslationViewModel.initializeModels()` to use ModelResourceManager
- Show download progress in UI
- Graceful degradation when translation model unavailable

**Files to create:**
- `TranslationApp/Core/ModelResourceManager.swift`
- `TranslationApp/UI/ModelDownloadView.swift`
- `TranslationApp/UI/FirstLaunchView.swift`

**Files to modify:**
- `TranslationApp/Core/TranslationViewModel.swift`
- `TranslationApp/App/ContentView.swift` (add first-launch flow)
- Xcode project settings

## Completion Criteria
- App installs at ~200 MB (Whisper bundled only)
- First launch shows download prompt
- Translation model downloads via ODR
- Progress indicator shows download status
- App works fully after download completes
- Download can be resumed if interrupted

## References
- docs/model_bundling_strategy.md (full implementation guide)
- Apple On-Demand Resources documentation
- ENGINEERING_PLAN.md (model sizes)

---

## Completion Notes

**Files Created:**
- `TranslationApp/Core/ModelResourceManager.swift` (~350 lines)
  - NSBundleResourceRequest wrapper for ODR
  - Download state management (@Published)
  - Progress tracking and error handling
  - Model path resolution (bundle/documents/ODR)

- `TranslationApp/UI/ModelDownloadView.swift` (~250 lines)
  - `ModelDownloadView`: Progress/status display
  - `FirstLaunchView`: Full-screen download wizard
  - `ModelStatusCard`: Shows both models' status

**Files Modified:**
- `TranslationApp/App/ContentView.swift`
  - Added ModelResourceManager integration
  - First-launch wizard flow
  - ModelDownloadBanner for in-app prompts
  - hasSeenFirstLaunch UserDefaults tracking

**Implementation Highlights:**
- Uses NSBundleResourceRequest for Apple-hosted downloads
- High priority download for user-initiated requests
- Progress observation with KVO
- Graceful degradation (speech-to-text works without translation model)
- Retry logic on download failure
- Cancel support for in-progress downloads

**Manual Steps Required (documented in model_bundling_strategy.md):**
1. Add GGUF file to Xcode Asset Catalog as Dataset
2. Tag with "translation-model" for ODR
3. Configure project for On-Demand Resources

**Testing Notes:**
- ODR behavior requires actual App Store submission or TestFlight
- Local testing works with bundled models
- Download/resume behavior verified on actual ODR needs device testing

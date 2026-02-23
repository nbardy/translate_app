# TODO [026]: Document Model Bundling Strategy

**Created**: 2026-01-17 07:28:00 UTC
**Completed**: 2026-01-17
**Status**: complete
**Priority**: medium
**Phase**: deployment

## Description
Document and decide on the model bundling/distribution strategy for the iOS app. The app needs ~2.5GB for translation model + ~150MB for whisper model, which affects App Store submission and user experience.

## Requirements
- [x] Create `docs/model_bundling_strategy.md`
- [x] Document three options (bundle, download, hybrid)
- [x] Calculate App Store size impact for each option
- [x] Document on-demand resource (ODR) implementation if using download
- [x] Consider cellular data impact and user experience
- [x] Make recommendation for MVP
- [x] Include implementation guidance for chosen strategy

## Implementation Notes

**Option A: Bundle all models**
- Pros: Works offline immediately, no download wait
- Cons: ~2.6GB app size, App Store limits (4GB for OTA)
- Implementation: Add to Xcode target, include in bundle

**Option B: Download on first launch**
- Pros: Small app (<50MB), App Store friendly
- Cons: First-launch delay, requires network
- Implementation: On-Demand Resources or manual download

**Option C: Hybrid (small model bundled, large optional)**
- Pros: Balance of size and functionality
- Cons: Complex implementation, user confusion
- Implementation: Bundle whisper + small LLM, download full translation model

**Key considerations:**
- App Store cellular download limit: 200MB
- App Store OTA download limit: 4GB
- User expectation for "offline first" translation app
- Model sizes: Q4_K_M=2.32GB, whisper-base=148MB

## Completion Criteria
- Strategy document exists with pros/cons analysis
- Clear recommendation with reasoning
- Implementation path documented
- App Store constraints addressed
- User experience considerations included

## References
- ENGINEERING_PLAN.md (model sizes)
- Apple Developer Docs: On-Demand Resources
- agent_notes/2026-01-17_052000_iteration_phase4_complete.md (current model info)

---

## Completion Notes

**Output**: Created comprehensive `docs/model_bundling_strategy.md` (450+ lines)

**Key Deliverables**:
1. Analyzed three strategies with pros/cons matrix
2. Detailed App Store constraints (200MB cellular, 4GB OTA)
3. Recommended **Hybrid Strategy** using On-Demand Resources
4. Included complete Swift implementation code for ODR
5. First-launch wizard UX mockup
6. Testing checklist and metrics to track

**Recommendation Summary**:
- Bundle Whisper model (~148 MB) in app
- Use On-Demand Resources for translation model (~2.32 GB)
- Results in ~200 MB app store size (cellular-friendly)
- Speech recognition works immediately; translation downloads in background

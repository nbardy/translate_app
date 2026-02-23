# Iteration 001: Phase 0 Progress

**Created**: 2026-01-17 01:00:00 UTC
**Type**: documentation
**Related Tasks**: TODO-001 through TODO-005

## What We Did

This iteration focused on completing Phase 0 (Environment Setup & Asset Preparation) from the ENGINEERING_PLAN_COREML.md.

### Tasks Completed

1. **TODO-001: Python Environment Setup** ✅
   - Initialized uv virtual environment
   - Installed: torch, coremltools, transformers, huggingface-hub, safetensors
   - Installed: sacrebleu, evaluate (evaluation tools)
   - Installed: openai-whisper (ASR)
   - Note: torch 2.9.1 not tested with coremltools (2.7.0 is tested) - monitor

2. **TODO-002: Clone llama.cpp** ✅
   - Shallow clone to vendor/llama.cpp
   - Added vendor/ to .gitignore
   - Provides GGUF conversion tools for potential experiments

3. **TODO-003: Download TranslateGemma-4B** 🔄 (In Progress)
   - Config and tokenizer downloaded
   - Model weights (~8GB) downloading in background
   - Download location: models/translategemma-4b-it/

4. **TODO-004: Download Whisper** ✅
   - Downloaded Whisper small model (~461MB)
   - Location: ~/.cache/whisper/small.pt
   - Verified model loads successfully

5. **TODO-005: Create Calibration Dataset** ✅
   - Created data/calibration_prompts.json with 115 prompts
   - Distribution: informal (30), formal (20), travel (25), idiom (15), code-switch (10), regional (5), technical (10)
   - Covers 10 target languages

### Batch TODO Creation

Also created 15 implementation TODOs for MVP phases:
- Phase 0: 001-005 (environment, downloads, calibration)
- Phase 1: 006-008 (Core ML FP16 baseline)
- Phase 2: 009-012 (quantization variants)
- Phase 3+: 013-015 (iOS UI components, evaluation)

## What We Found

- **HuggingFace lock issues**: Multiple concurrent downloads cause lock conflicts
- **Torch version warning**: coremltools warns about torch 2.9.1 (2.7.0 tested)
- **Project structure**: Git was not initialized; created initial commit

## What Was Hard

- HuggingFace downloads getting stuck due to lock file conflicts
- Had to kill multiple processes and restart with clean state

## What We Think

**Next steps:**
1. Wait for TranslateGemma download to complete
2. Execute TODO-006: Create single-step PyTorch model
3. Execute TODO-007: Export FP16 Core ML baseline

**Blockers:**
- Phase 1 tasks depend on TranslateGemma weights download completing

**Parallel work possible:**
- iOS project structure (TODO-008 from ready/) can start without model
- UI components can be prototyped without translation engine

## References
- Git log: 4 commits made this iteration
- Completed tasks: todos/complete/ (5 files)
- Ready tasks: todos/ready/ (10 files)
- Pending: TODO-003 (TranslateGemma download)

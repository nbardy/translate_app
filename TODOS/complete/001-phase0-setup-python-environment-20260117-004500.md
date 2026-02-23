# TODO [001]: Setup Python Environment with uv

**Created**: 2026-01-17 00:45:00 UTC
**Status**: COMPLETED
**Completed**: 2026-01-17 01:10:00 UTC
**Priority**: high

## Description
Initialize the Python development environment using uv (per project rules). Install all required dependencies for model conversion, quantization, and evaluation.

## Requirements
- [x] Create virtual environment with `uv venv`
- [x] Install PyTorch (CPU version for macOS)
- [x] Install coremltools>=8.0
- [x] Install huggingface-hub and transformers
- [x] Install quantization tools (llama-cpp-python)
- [x] Install evaluation tools (sacrebleu, evaluate)
- [x] Install openai-whisper
- [x] Verify all imports work

## Execution Log

### Step 1: PyTorch Installation
```bash
uv add torch torchvision torchaudio
# Result: torch 2.9.1 installed
```

### Step 2: Core ML & HuggingFace
```bash
uv add coremltools huggingface-hub transformers safetensors
# Result: coremltools 8.x, transformers 4.57.6 installed
```

### Step 3: Evaluation Tools
```bash
uv add sacrebleu evaluate
# Result: sacrebleu 2.6.0, evaluate 0.4.6 installed
```

### Step 4: Whisper
```bash
uv add openai-whisper
# Result: openai-whisper 20250625 installed with numba, tiktoken
```

### Step 5: Verification
```bash
uv run python -c "import torch; import coremltools; import transformers; import sacrebleu; import whisper; print('All imports OK')"
# Result: All imports OK
# Note: Warning about torch 2.9.1 not tested with coremltools (2.7.0 is tested)
```

## Notes

**Version compatibility warning:** coremltools shows warning about torch 2.9.1 not being tested (2.7.0 is the most recent tested version). Monitor for issues during model conversion.

**Packages installed in pyproject.toml:**
- torch>=2.9.1, torchvision>=0.24.1, torchaudio>=2.9.1
- coremltools>=8.0
- huggingface-hub>=0.36.0, transformers>=4.57.6, safetensors>=0.7.0
- llama-cpp-python
- sacrebleu>=2.0, evaluate>=0.4
- openai-whisper>=20250625

**Not installed (optional):**
- ggml (not available as pip package, part of llama.cpp)
- comet (requires separate installation with API key)

## References
- ENGINEERING_PLAN_COREML.md:12-25 (Phase 0 tooling)
- CLAUDE.md (uv requirements)

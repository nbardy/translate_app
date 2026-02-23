# TODO [003]: Download TranslateGemma-4B Weights

**Created**: 2026-01-17 00:45:02 UTC
**Status**: COMPLETED
**Completed**: 2026-01-17 01:50:00 UTC
**Priority**: high

## Description
Download the official TranslateGemma-4B-it weights from Hugging Face. This requires accepting the model license and authenticating with HF CLI.

## Requirements
- [x] Login to Hugging Face CLI (already logged in as Nbardy)
- [x] Accept TranslateGemma model license on HF website
- [x] Download google/translategemma-4b-it weights
- [x] Verify download integrity (check file sizes)
- [x] Store in models/ directory

## Implementation Notes
- Model: google/translategemma-4b-it
- Expected size: ~8GB (FP16/BF16 weights)
- Requires HF account and license acceptance
- Storage location: ./models/gemma-4b-it-fp32/

**Commands:**
```bash
huggingface-cli login
huggingface-cli download google/translategemma-4b-it --local-dir ./models/translategemma-4b-it
```

## Completion Criteria
- Weights downloaded to models/translategemma-4b-it/
- All shards present (verify with ls -la)
- Can load tokenizer: `from transformers import AutoTokenizer; AutoTokenizer.from_pretrained("./models/translategemma-4b-it")`

## Execution Log

### Step 1: Verify HF Login
```bash
uv run huggingface-cli whoami
# Result: Logged in as Nbardy
```

### Step 2: Download Model
```bash
uv run hf download google/translategemma-4b-it --local-dir ./models/translategemma-4b-it
# Result: Downloaded 2 safetensor shards (~8.6GB total)
# Duration: ~46 minutes
```

### Step 3: Verify Download
```
model-00001-of-00002.safetensors: 4.96GB
model-00002-of-00002.safetensors: 3.64GB
Total: ~8.6GB (matches model index metadata)
Weight tensors: 883
```

### Step 4: Verify Tokenizer
```python
from transformers import AutoTokenizer
tokenizer = AutoTokenizer.from_pretrained('./models/translategemma-4b-it')
# Result: Vocab size 262144
# Note: Warning about regex pattern (non-critical)
```

## Notes
- Download took ~46 minutes on current network
- Minor HF warning about regex pattern in tokenizer (non-breaking)
- Model is ready for Phase 1 Core ML conversion

## References
- ENGINEERING_PLAN_COREML.md:33-38 (Asset downloads)
- agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md (model research)

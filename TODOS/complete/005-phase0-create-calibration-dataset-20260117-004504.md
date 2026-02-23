# TODO [005]: Create Calibration Dataset for Quantization

**Created**: 2026-01-17 00:45:04 UTC
**Status**: COMPLETED
**Completed**: 2026-01-17 01:25:00 UTC
**Priority**: medium

## Description
Create a calibration_prompts.json file with 100-500 diverse translation prompts. This dataset is critical for quality-aware quantization (palettization) in Phase 2.

## Requirements
- [x] Create calibration_prompts.json with 100+ samples
- [x] Include diverse styles: informal, formal, business, slang
- [x] Include diverse language pairs (en->es, en->de, en->fr, en->ja, etc.)
- [x] Include edge cases: idioms, code-switching, regional variants
- [x] Validate JSON format

## Execution Log

### Step 1: Create data directory
```bash
mkdir -p data/
```

### Step 2: Create calibration_prompts.json
Created 115 diverse translation prompts in `data/calibration_prompts.json`

### Step 3: Validate dataset
```python
import json
data = json.load(open('data/calibration_prompts.json'))
print(f'Total prompts: {len(data)}')  # 115
```

## Dataset Statistics

**Total prompts:** 115

**Style distribution:**
- informal: 30 (26%)
- formal: 20 (17%)
- travel: 25 (22%)
- idiom: 15 (13%)
- code-switch: 10 (9%)
- regional: 5 (4%)
- technical: 10 (9%)

**Target languages:**
- es-MX: 8
- es-ES: 7
- de-DE: 15
- fr-FR: 14
- ja-JP: 14
- it-IT: 13
- pt-BR: 11
- zh-CN: 13
- ko-KR: 10
- ar-SA: 10

## Notes
- All 10 target languages represented
- Style distribution close to requirements
- Dataset includes challenging cases:
  - Slang/colloquialisms ("That's bussin", "No cap")
  - Code-switching with mixed languages
  - Regional variants (British, Australian, Southern US)
  - Technical content (addresses, phone numbers, coordinates)
  - Idioms requiring cultural adaptation

## References
- ENGINEERING_PLAN_COREML.md:44-70 (Calibration dataset)
- Dataset location: `data/calibration_prompts.json`

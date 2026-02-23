# TODO [006]: Create Single-Step PyTorch Model for Core ML Export

**Created**: 2026-01-17 00:45:05 UTC
**Status**: COMPLETED
**Completed**: 2026-01-17 02:05:00 UTC
**Priority**: high

## Description
Create a PyTorch wrapper model that performs a single decode step (not full generation loop). This is the format required for Core ML export with KV cache support.

## Requirements
- [x] Load TranslateGemma-4B weights
- [x] Create SingleStepGemma class that takes (token_ids, kv_cache) and returns (logits, new_kv)
- [x] Support fixed-shape KV cache (managed in Swift later)
- [x] Test single forward pass works correctly
- [x] Save as scripts/convert_to_coreml.py

## Implementation Notes
- NOT a full generation loop - just one decode step
- KV cache must be explicit inputs/outputs (not internal state)
- Fixed context sizes: 512, 1024, 2048 (create variants later)
- This enables Core ML to trace the model

**Key architecture:**
```python
class SingleStepGemma(nn.Module):
    def forward(self, input_ids, past_key_values):
        # Single step forward pass
        outputs = self.model(input_ids, past_key_values=past_key_values)
        return outputs.logits, outputs.past_key_values
```

## Completion Criteria
- scripts/convert_to_coreml.py exists
- SingleStepGemma loads weights successfully
- Forward pass completes without error
- Logits shape is correct: (batch, 1, vocab_size)

## Execution Log

### Step 1: Created scripts/convert_to_coreml.py
- Implemented SingleStepGemma wrapper class
- Takes (input_ids, past_key_values) and returns (logits, new_past_key_values)
- Added test_single_step() function for validation

### Step 2: Fixed config access for Gemma3
- TranslateGemma uses Gemma3Config with text_config sub-object
- Model params: 34 layers, 4 KV heads, head_dim=256, vocab=262208

### Step 3: Test Results
```
Input tokens: torch.Size([1, 2])
Logits shape: torch.Size([1, 2, 262208])  ✓
KV cache layers: 34  ✓
KV cache[0] key shape: torch.Size([1, 4, 2, 256])  ✓
Second pass logits shape: torch.Size([1, 1, 262208])  ✓
```

## Notes
- Added `accelerate` dependency for memory-efficient loading
- Minor tokenizer regex warning (non-blocking)
- torch_dtype deprecation warning (cosmetic)

## References
- ENGINEERING_PLAN_COREML.md:76-106 (Phase 1)

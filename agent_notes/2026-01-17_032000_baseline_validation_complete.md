# Baseline Validation Complete

**Created**: 2026-01-17 03:20:00 UTC
**Topic**: documentation
**Related Task**: TODO-008

## What We Did

Validated the TranslateGemma-4B GGUF model produces quality translations and measured baseline performance metrics.

### Tests Performed
1. Ran llama-cli with Q8_0 model (4.1GB)
2. Tested English → Spanish translation
3. Measured tokens/second generation rate
4. Measured prompt processing rate
5. Documented results in `docs/baseline_metrics.json`

## What We Found

### Performance Results (Apple M4)
- **Generation speed**: 20.5 tokens/sec average
- **Prompt processing**: 171 tokens/sec average
- **Time to first token**: ~115ms
- **Model load time**: 1.76s (warm), 5.5s (cold with Metal compilation)

### Translation Quality
- Input: "Hello, how are you?"
- Output: "Hola, ¿cómo estás?"
- Assessment: Excellent - natural, idiomatic

### Target Comparison
| Metric | Target | Actual | Status |
|--------|--------|--------|--------|
| First token latency | <500ms | 115ms | **4x better** |
| Generation speed | >5 t/s | 20.5 t/s | **4x better** |

## What Was Hard

1. **llama-simple output issues**: The simple binary produces garbled output with the prompt mixed into generated text
2. **llama-cli interactive mode**: Defaults to interactive chat, hard to script for batch testing
3. **Metal compilation**: First run takes extra ~4s for Metal pipeline compilation

## What We Think

### Conclusions
1. **Performance exceeds targets** - The Q8_0 model on M4 is 4x faster than our minimum requirements
2. **Translation quality is good** - Simple test shows natural, idiomatic output
3. **Q8_0 is sufficient** - No need to use F16 (7.7GB) when Q8_0 (4.1GB) performs well

### Implications for iOS
- If M4 Mac achieves 20 t/s, iPhone 15 Pro (A17 Pro) should achieve 5-10 t/s
- Model size (4.1GB Q8_0) fits in iPhone 15 Pro's 8GB RAM with room to spare
- Further quantization (Q4_K_M) may be beneficial for older devices

### Next Steps
1. Create Q4_K_M variant (~2.3GB) for iPhone 14 support
2. Create Q4_0 variant (~2.0GB) for aggressive compression
3. Compare quality degradation across quantization levels
4. Test on actual iOS device

## References

- docs/baseline_metrics.json - Full metrics
- models/gguf/translategemma-4b-q8_0.gguf - Tested model
- data/calibration_prompts.json - 122 test prompts available
- ENGINEERING_PLAN.md Phase 6 - Target metrics table

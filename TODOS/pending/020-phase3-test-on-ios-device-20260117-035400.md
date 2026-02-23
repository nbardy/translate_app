# TODO [020]: Test TranslateGemma on iOS Device

**Created**: 2026-01-17 03:54:00 UTC
**Status**: ready
**Priority**: high
**Depends on**: TODO-019

## Description
Deploy the app to a real iOS device and measure performance metrics. This validates that the model runs acceptably on target hardware.

## Requirements
- [ ] Deploy to iPhone (ideally 14 or 15)
- [ ] Measure model load time
- [ ] Measure time to first token
- [ ] Measure tokens per second
- [ ] Monitor memory usage
- [ ] Monitor thermal behavior
- [ ] Test multiple translations back-to-back
- [ ] Document results

## Implementation Notes

**Target devices (priority order):**
1. iPhone 15 Pro (8GB RAM) - primary target
2. iPhone 14 Pro (6GB RAM) - secondary
3. iPhone 13 (4GB RAM) - edge case

**Metrics to capture:**
| Metric | Target | How to measure |
|--------|--------|----------------|
| Model load | <5s | Timer from init to ready |
| First token | <500ms | Timer from prompt to first output |
| Tokens/sec | >5 t/s | Count tokens / generation time |
| Memory | <4GB | Xcode Memory debugger |
| Thermal | <45°C | Extended run test |

**Test procedure:**
1. Fresh app install
2. First launch: measure cold load time
3. Run 10 translations, measure each
4. Check memory pressure
5. Continuous use (5 min): monitor thermal
6. App restart: measure warm load time

**Test translations:**
```
1. "Hello, how are you?" → Spanish
2. "Where is the train station?" → Japanese
3. "I would like to order the chicken." → French
4. "Can you help me find my hotel?" → German
5. "The weather is beautiful today." → Italian
```

**Memory debugging:**
- Use Xcode Instruments: Allocations, Leaks, VM Tracker
- Watch for memory spikes during generation
- Ensure model memory is released on deinit

## Completion Criteria
- App runs on real iOS device
- All target metrics met (or documented gaps)
- No crashes during normal use
- Memory stays within bounds
- Results documented in docs/ios_device_metrics.json

## References
- ENGINEERING_PLAN.md:226-231 (Phase 3 success criteria)
- ENGINEERING_PLAN.md:275-287 (Go/No-Go matrix targets)
- docs/quantization_comparison.md (Mac performance baseline)

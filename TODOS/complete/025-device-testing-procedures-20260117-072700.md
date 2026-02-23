# TODO [025]: Create Device Testing Procedures Document

**Created**: 2026-01-17 07:27:00 UTC
**Completed**: 2026-01-17 09:00:00 UTC
**Status**: complete
**Priority**: medium
**Phase**: 6

## Description
Create detailed testing procedures for TODO-020 (device testing) so that when device access becomes available, testing can proceed efficiently with a clear checklist.

## Requirements
- [x] Create `docs/device_testing_procedures.md`
- [x] Document pre-flight checklist (what to prepare)
- [x] List all metrics to capture with measurement methods
- [x] Create test scenarios (cold start, warm start, extended use)
- [x] Document translation test suite (5-10 standard phrases)
- [x] Explain how to use Xcode Instruments for profiling
- [x] Include troubleshooting guide for common issues
- [x] Create results recording template

## Implementation Notes

**Metrics to capture (from ENGINEERING_PLAN.md):**
| Metric | Target | How to measure |
|--------|--------|----------------|
| Model load | <5s | Timer from init to ready |
| First token | <500ms | Timer from prompt to first output |
| Tokens/sec | >5 t/s | Count tokens / generation time |
| Memory | <4GB | Xcode Memory debugger |
| Thermal | <45°C | Extended run test (5 min) |

**Test translations (from TODO-020):**
1. "Hello, how are you?" → Spanish
2. "Where is the train station?" → Japanese
3. "I would like to order the chicken." → French
4. "Can you help me find my hotel?" → German
5. "The weather is beautiful today." → Italian

**Profiling tools:**
- Xcode Instruments: Allocations, Leaks, VM Tracker
- Memory debugger for peak RAM
- Network link conditioner (for future API fallback testing)

## Completion Criteria
- `docs/device_testing_procedures.md` exists
- All metrics have clear measurement procedures
- Test scenarios are detailed and repeatable
- Results template allows quantitative comparison
- Troubleshooting section covers common issues

## References
- ENGINEERING_PLAN.md:275-287 (Go/No-Go matrix)
- todos/ready/020-phase3-test-on-ios-device-20260117-035400.md (original task)
- docs/baseline_metrics_q4_k_m.json (Mac baseline to compare against)

---

## Execution Log

### Documentation Created

Created comprehensive `docs/device_testing_procedures.md` with:

1. **Pre-Flight Checklist** - Development env, device prep, test assets
2. **Target Metrics Table** - From ENGINEERING_PLAN with measurement methods
3. **7 Test Scenarios**:
   - Cold Start (first launch)
   - Warm Start (subsequent launch)
   - Single Translation (latency measurement)
   - Translation Suite (quality validation)
   - Extended Use (thermal test, 5 min)
   - Speech Recognition Test
   - Memory Pressure Test
4. **Xcode Instruments Guide** - Allocations, Time Profiler, Metal trace
5. **Results Recording Template** - Structured form for data capture
6. **Troubleshooting Guide** - Common issues and solutions
7. **Comparison to Mac Baseline** - Expected iOS performance

### Document Stats
- ~450 lines of documentation
- 7 detailed test scenarios
- 6 troubleshooting sections
- Fill-in-the-blank results template

### Ready for Use
When physical device becomes available, this document provides everything needed to execute TODO-020 systematically.

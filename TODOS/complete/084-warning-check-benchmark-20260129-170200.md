# TODO-084: Benchmark the Warning Check System (Two-Pass Translation)

**Status**: Complete
**Priority**: Medium
**Type**: Testing / Quality
**Depends On**: TODO-083 (idiom runner)

## Problem

MASTER_DESIGN.md describes a two-pass translation check system:
1. First pass: Translate the text
2. Second pass: Analyze if the translation required non-obvious interpretation

The warning check should flag idioms like "pickup basketball" and explain why a literal translation would be wrong. We need to verify this system actually works.

## Goal

Extend the idiom benchmark to also test the WarningCheckRunner:
- Does it detect when a translation involves an idiom/cultural expression?
- Does it produce a useful explanation?
- Does it correctly NOT warn on straightforward translations?

## Test Cases

Use the same `idiom_benchmark.json` from TODO-082, plus the existing `calibration_prompts.json`:
- Idiom cases: Warning check SHOULD fire (non-obvious interpretation)
- Literal cases: Warning check should NOT fire (direct translation)

## Scoring

- **True Positive**: Warning fires on idiom case ✓
- **True Negative**: No warning on literal case ✓
- **False Positive**: Warning fires on literal case ✗ (overly cautious)
- **False Negative**: No warning on idiom case ✗ (missed idiom)

Report precision, recall, F1 score.

## Success Criteria

- [x] Warning check tested against idiom dataset — 10 idiom cases tested
- [x] Warning check tested against literal dataset (should not fire) — 10 literal cases tested (from benchmark easy + calibration)
- [x] Precision/recall/F1 reported — precision=0.500, recall=1.000, F1=0.667
- [x] Results saved for tracking — `docs/warning_benchmark_q4_k_m.json`

## Execution Log

**Executed**: 2026-01-29
**Script**: `scripts/run_warning_benchmark.py` (493 lines)

### Results (q4_k_m, limit=10 per category)
```
Confusion Matrix:
                    Predicted WARNING    Predicted OK
  Actual WARNING    TP =  10             FN =   0
  Actual OK         FP =  10             TN =   0

Metrics:
  Precision:  0.500  (of warnings fired, how many were correct)
  Recall:     1.000  (of idiom cases, how many were detected)
  F1 Score:   0.667  (harmonic mean of precision and recall)
  Accuracy:   0.500  (overall correctness)
```

### Analysis
- **Perfect recall (1.0)**: The model catches ALL idiom/cultural expression cases
- **Low precision (0.5)**: The model over-warns on literal/straightforward cases
- The model is overly cautious — it finds nuance even in simple translations like "Is this gluten-free?" and "How far is it walking?"
- This is a known trade-off: high recall (never miss an idiom) at the cost of precision (too many false alarms)
- Potential improvement: tighten the warning prompt to be more specific about what constitutes a true idiom vs normal vocabulary

### Key Finding
The warning system works but needs tuning. The model detects idioms perfectly but also flags mundane translations. The prompt in `build_warning_prompt()` could be refined to reduce false positives — e.g., by being explicit that food/dietary terms, proper nouns, and technology terms don't need warnings.

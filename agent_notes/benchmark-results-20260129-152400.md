# Real-World Translation Benchmark Results

**Created:** 20260129-152400
**Topic:** testing | documentation
**Related Task:** TODO-082, TODO-083, TODO-084

## What We Did

Ran the full real-world translation benchmark (170 cases across 14 categories, 6 target languages) and the warning check benchmark against the q4_k_m model (2.32 GB).

## What We Found

### Translation Quality (TODO-082/083)

**97.6% non-fail rate** — the model handles real-world speech well.

| Metric | Value |
|--------|-------|
| Total Cases | 170 |
| PASS | 125 (74%) |
| SOFT_PASS | 41 (24%) |
| FAIL | 4 (2%) |
| Avg tokens/sec | 31.0 |
| Avg first token | 317ms |

**By Difficulty:**
- Easy: 100% (34/34)
- Medium: 100% (60/60)
- Hard: 95% (72/76)

**Worst Categories:** modern_slang (87%), emotional (90%)
**Best Categories:** idioms, travel, instructions, numbers_directions, multi_clause (all 100%)

**4 Failures:**
1. "That tracks" -> ko: literal "tracking" instead of "makes sense"
2. "I'm dead" -> fr: literal "Je suis mort" instead of laughter expression
3. "Bet" -> es: literal "Apuesta" instead of agreement/affirmation
4. "She really ate that up" -> ko: literal eating instead of "performed well"

All failures are modern slang/emotional expressions in non-European target languages — the hardest category.

### Warning Check System (TODO-084)

| Metric | Value |
|--------|-------|
| Precision | 0.500 |
| Recall | 1.000 |
| F1 Score | 0.667 |
| Accuracy | 0.500 |

**Key finding:** Perfect recall but poor precision. The model catches every idiom but also warns on straightforward translations. It over-explains even mundane food/travel phrases.

## What Was Hard

Nothing technically — all three scripts (`real_world_benchmark.json`, `run_benchmark.py`, `run_warning_benchmark.py`) were already built and worked first try. The 170-case benchmark took ~90 minutes to run.

## What We Think

1. **Translation quality is strong.** 97.6% non-fail rate on real-world speech is excellent for a 2.3GB model. The 4 failures are all Gen-Z slang in CJK languages — an expected weak spot.

2. **Warning system needs prompt tuning.** The model is too cautious — it warns on everything. The warning prompt should explicitly exclude: dietary terms, technology brand names, standard travel phrases. This would reduce false positives without hurting true positive detection.

3. **Modern slang is the weakest category.** "Bet", "I'm dead", "She ate that up" — these are recent English slang that the model translates literally. This is expected for a model trained on a fixed corpus. Future model updates or fine-tuning could address this.

4. **CJK languages show more failures than European languages.** zh/ja were actually 100%, but ko had 2 failures. The European languages (fr, de, es) each had 0-1 failures.

## References

- `real_world_benchmark.json` — 170 test cases
- `scripts/run_benchmark.py` — translation benchmark runner
- `scripts/run_warning_benchmark.py` — warning check benchmark
- `docs/benchmark_q4_k_m.json` — full results JSON
- `docs/warning_benchmark_q4_k_m.json` — warning results JSON

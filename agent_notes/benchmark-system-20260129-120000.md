# Real-World Translation Benchmark System

**Created:** 20260129-120000
**Topic:** documentation | testing
**Related Task:** TODO-082, TODO-083, TODO-084

## What We Built

Three interconnected pieces for measuring translation quality:

### 1. real_world_benchmark.json (TODO-082)
- 170 test cases across 14 categories
- Categories: idioms, casual_speech, cultural_refs, context_dependent, food_ordering, travel, social, workplace, emotional, instructions, modern_slang, polite_indirect, numbers_directions, multi_clause
- Difficulty mix: 34 easy, 59 medium, 77 hard
- 6 target languages: zh, ja, ko, es, fr, de
- Each case has reject_patterns (wrong translations) and accept_patterns (correct translations)

### 2. scripts/run_benchmark.py (TODO-083)
- Runs benchmark against any GGUF model variant
- Uses llama-simple (not llama-cli which enters interactive mode)
- Prompt format matches iOS app's Gemma chat template exactly
- Scoring: PASS / SOFT_PASS / FAIL based on pattern matching
- Breakdowns by difficulty, category, and target language
- CLI flags: --model, --category, --difficulty, --failures-only, --compare, --limit
- Exit code 0 if >70% non-fail rate, 1 otherwise
- Saves JSON results to docs/benchmark_*.json

### 3. scripts/run_warning_benchmark.py (TODO-084)
- Tests the two-pass warning check system
- Prompt format mirrors WarningCheckRunner.swift exactly
- Classifies cases as idiom (expect WARNING) or literal (expect OK)
- Reports precision, recall, F1 score, accuracy
- Uses both benchmark dataset AND calibration_prompts.json for literal cases

## What We Found

### Benchmark Results (30-case sample, q4_k_m)
- 93% non-fail rate (53% PASS, 40% SOFT_PASS, 7% FAIL)
- Only 2 failures: Korean slang ("that tracks" → 추적), and a test case bug (Super Bowl)
- Fixed Super Bowl test case: 超级碗 is the correct Chinese transliteration, not a reject
- Model handles idioms well (100% non-fail on idioms category)
- Korean is weakest language (75% vs 100% for Japanese/Spanish/French)
- 22.3 tok/s average, 433ms first token

### Warning Check Results (3+3 sample, q4_k_m)
- 100% recall (caught all idioms)
- 50% precision (too many false positives on literal cases)
- Model is overly cautious - warns even on straightforward translations
- Sample size too small for definitive conclusions, but pattern is clear

## What Was Hard

### llama-cli vs llama-simple
- llama-cli enters interactive/conversation mode by default, causing 180s timeouts
- llama-simple works perfectly for batch inference (positional prompt argument)
- Existing scripts (evaluate_baseline.py, evaluate_models.py) already use llama-simple
- The chat template's `<bos>` token causes a double-BOS warning since llama-simple adds its own
- Solution: omit `<bos>` from the prompt string, let llama-simple handle it

### Pattern Matching Nuance
- Some translations are correct but use unexpected phrasing (SOFT_PASS)
- reject_patterns must be carefully chosen - 超级碗 was wrongly in both reject AND accept lists
- accept_patterns need to be broad enough to catch valid alternatives

## Key Technical Details

- **Prompt format**: `<start_of_turn>user\n{system_prompt}<end_of_turn>\n<start_of_turn>model\n`
  - No `<bos>` prefix (llama-simple adds it)
  - Includes output formatting rules to prevent verbose responses
- **Output parsing**: Split on prompt echo, stop at "main: decoded" timing line
- **Warning prompt**: Matches WarningCheckRunner.buildWarningPrompt() exactly
  - Expects "OK!" or "WARNING!: [explanation]"
  - Falls back to keyword detection for ambiguous responses

## References

- `real_world_benchmark.json` - 170 test cases
- `scripts/run_benchmark.py` - Translation benchmark runner
- `scripts/run_warning_benchmark.py` - Warning check benchmark
- `scripts/evaluate_baseline.py` - Original baseline evaluation (pattern reference)
- `TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift:421` - iOS prompt format
- `TranslationApp/TranslationApp/Core/WarningCheckRunner.swift:148` - iOS warning prompt

#!/usr/bin/env python3
"""
Real-World Translation Benchmark Runner.

Runs real_world_benchmark.json against TranslateGemma GGUF models and produces
quantitative quality reports based on pattern matching.

Scoring:
  PASS:      No reject_patterns found AND at least one accept_pattern found
  SOFT_PASS: No reject_patterns found, no accept_patterns matched
  FAIL:      Any reject_pattern found in output

Usage:
    uv run python scripts/run_benchmark.py
    uv run python scripts/run_benchmark.py --model q4_k_m
    uv run python scripts/run_benchmark.py --category modern_slang
    uv run python scripts/run_benchmark.py --difficulty hard
    uv run python scripts/run_benchmark.py --failures-only
    uv run python scripts/run_benchmark.py --compare q4_k_m q8_0
"""

import argparse
import json
import re
import subprocess
import sys
from collections import defaultdict
from datetime import datetime
from pathlib import Path

# Paths
PROJECT_ROOT = Path(__file__).parent.parent
LLAMA_SIMPLE = PROJECT_ROOT / "vendor/llama.cpp/build/bin/llama-simple"
BENCHMARK_FILE = PROJECT_ROOT / "real_world_benchmark.json"
RESULTS_DIR = PROJECT_ROOT / "docs"

# Models
MODELS = {
    "f16": PROJECT_ROOT / "models/gguf/translategemma-4b-f16.gguf",
    "q8_0": PROJECT_ROOT / "models/gguf/translategemma-4b-q8_0.gguf",
    "q4_k_m": PROJECT_ROOT / "models/gguf/translategemma-4b-q4_k_m.gguf",
    "q4_0": PROJECT_ROOT / "models/gguf/translategemma-4b-q4_0.gguf",
}

LANG_NAMES = {
    "en": "English",
    "es": "Spanish",
    "ja": "Japanese",
    "fr": "French",
    "de": "German",
    "it": "Italian",
    "zh": "Chinese",
    "pt": "Portuguese",
    "ko": "Korean",
    "ru": "Russian",
    "ar": "Arabic",
    "hi": "Hindi",
}


def build_prompt(source: str, source_lang: str, target_lang: str) -> str:
    """Build translation prompt matching iOS app's Gemma chat template.

    Mirrors TranslateGemmaRunner.buildPrompt() from the iOS app.
    Note: llama-simple adds BOS automatically, so we omit <bos> here.
    """
    src_name = LANG_NAMES.get(source_lang, source_lang)
    tgt_name = LANG_NAMES.get(target_lang, target_lang)

    system_prompt = f"""Translate the following text from {src_name} to {tgt_name}.

IMPORTANT OUTPUT RULES:
- Output ONLY the translated text
- Do NOT include explanations or commentary
- Do NOT include "Option 1" or "Option 2" labels
- Do NOT provide multiple alternatives
- Do NOT include romanization or pronunciation guides
- Just output the direct translation, nothing else

Text to translate:
{source}"""

    return f"<start_of_turn>user\n{system_prompt}<end_of_turn>\n<start_of_turn>model\n"


def run_translation(model_path: Path, prompt: str, max_tokens: int = 60) -> dict:
    """Run a single translation using llama-simple.

    llama-simple echoes the prompt then generates. Timing info is in
    combined stdout+stderr output.
    """
    cmd = [
        str(LLAMA_SIMPLE),
        "-m", str(model_path),
        "-n", str(max_tokens),
        prompt,
    ]

    result = subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        timeout=120,
    )

    output = result.stdout + result.stderr

    # Extract generated text (after the prompt echo)
    generated = ""
    if prompt in output:
        parts = output.split(prompt)
        if len(parts) > 1:
            gen_part = parts[-1]
            # Stop at timing line
            if "main: decoded" in gen_part:
                gen_part = gen_part.split("main: decoded")[0]
            generated = gen_part.strip()

    # Parse timing metrics
    tokens_per_sec = None
    prompt_eval_ms = None
    total_ms = None

    prompt_match = re.search(
        r'prompt eval time\s*=\s*([\d.]+)\s*ms', output
    )
    if prompt_match:
        prompt_eval_ms = float(prompt_match.group(1))

    eval_match = re.search(
        r'eval time\s*=\s*([\d.]+)\s*ms\s*/\s*(\d+)\s*runs.*?([\d.]+)\s*tokens per second',
        output,
    )
    if eval_match:
        tokens_per_sec = float(eval_match.group(3))

    total_match = re.search(r'total time\s*=\s*([\d.]+)\s*ms', output)
    if total_match:
        total_ms = float(total_match.group(1))

    return {
        "raw_output": generated,
        "translation": extract_translation(generated),
        "prompt_eval_ms": prompt_eval_ms,
        "tokens_per_sec": tokens_per_sec,
        "total_time_ms": total_ms,
    }


def extract_translation(raw: str) -> str:
    """Extract clean translation from model output.

    TranslateGemma often outputs the translation followed by explanations,
    romanizations, or alternatives. We want just the first meaningful line.
    """
    # Remove common model artifacts
    text = re.sub(r'ggml_metal_.*', '', raw)
    text = re.sub(r'llama_model_.*', '', text)
    text = re.sub(r'llama_kv_cache.*', '', text)

    # Remove EOS markers
    for eos in ["<eos>", "</s>", "<|endoftext|>", "<end_of_turn>"]:
        text = text.split(eos)[0]

    lines = text.strip().split('\n')
    for line in lines:
        line = line.strip()
        if not line:
            continue
        lower = line.lower()
        # Skip meta-text
        if any(skip in lower for skip in [
            'this is the most common',
            'here are some',
            'depending on',
            'the most common translation',
            'other options',
            'note:',
            'in this context',
            'option 1',
            'option 2',
            'romanization',
            'pronunciation',
            'literally',
            'alternative',
        ]):
            continue
        # Skip prompt echoes
        if lower.startswith('translate'):
            continue
        # Remove markdown bold
        line = re.sub(r'\*\*([^*]+)\*\*', r'\1', line)
        line = re.sub(r'\*([^*]+)\*', r'\1', line)
        line = line.strip('*: \t')
        if line:
            return line

    # Fallback: first non-empty non-log line
    for line in lines:
        line = line.strip()
        if line and not line.startswith('ggml') and not line.startswith('llama'):
            return line[:300]

    return raw[:300]


def score_result(translation: str, test_case: dict) -> str:
    """Score a translation result.

    Returns: 'PASS', 'SOFT_PASS', or 'FAIL'
    """
    translation_lower = translation.lower()

    # Check reject patterns (case-insensitive)
    for pattern in test_case["reject_patterns"]:
        if pattern.lower() in translation_lower:
            return "FAIL"

    # Check accept patterns (case-insensitive)
    for pattern in test_case["accept_patterns"]:
        if pattern.lower() in translation_lower:
            return "PASS"

    return "SOFT_PASS"


def run_benchmark(
    model_name: str,
    model_path: Path,
    test_cases: list[dict],
    failures_only: bool = False,
) -> dict:
    """Run the full benchmark against a model."""
    print(f"\n{'═' * 60}")
    print(f"REAL-WORLD TRANSLATION BENCHMARK")
    print(f"Model: {model_name}")
    print(f"Path: {model_path}")
    print(f"Size: {model_path.stat().st_size / (1024**3):.2f} GB")
    print(f"Test cases: {len(test_cases)}")
    print(f"{'═' * 60}\n")

    results = []
    scores = {"PASS": 0, "SOFT_PASS": 0, "FAIL": 0}
    score_by_difficulty = defaultdict(lambda: {"PASS": 0, "SOFT_PASS": 0, "FAIL": 0, "total": 0})
    score_by_category = defaultdict(lambda: {"PASS": 0, "SOFT_PASS": 0, "FAIL": 0, "total": 0})
    score_by_lang = defaultdict(lambda: {"PASS": 0, "SOFT_PASS": 0, "FAIL": 0, "total": 0})
    all_tokens_sec = []
    all_prompt_eval = []
    errors = 0

    for i, tc in enumerate(test_cases):
        prompt = build_prompt(tc["source"], tc["source_lang"], tc["target_lang"])

        try:
            result = run_translation(model_path, prompt)
            translation = result["translation"]
            verdict = score_result(translation, tc)

            scores[verdict] += 1
            score_by_difficulty[tc["difficulty"]][verdict] += 1
            score_by_difficulty[tc["difficulty"]]["total"] += 1
            score_by_category[tc["category"]][verdict] += 1
            score_by_category[tc["category"]]["total"] += 1
            score_by_lang[tc["target_lang"]][verdict] += 1
            score_by_lang[tc["target_lang"]]["total"] += 1

            if result["tokens_per_sec"]:
                all_tokens_sec.append(result["tokens_per_sec"])
            if result["prompt_eval_ms"]:
                all_prompt_eval.append(result["prompt_eval_ms"])

            record = {
                "id": tc["id"],
                "source": tc["source"],
                "source_lang": tc["source_lang"],
                "target_lang": tc["target_lang"],
                "category": tc["category"],
                "difficulty": tc["difficulty"],
                "translation": translation,
                "verdict": verdict,
                "tokens_per_sec": result["tokens_per_sec"],
                "prompt_eval_ms": result["prompt_eval_ms"],
                "total_time_ms": result["total_time_ms"],
                "note": tc.get("note", ""),
            }

            # Check which patterns matched
            matched_reject = [
                p for p in tc["reject_patterns"]
                if p.lower() in translation.lower()
            ]
            matched_accept = [
                p for p in tc["accept_patterns"]
                if p.lower() in translation.lower()
            ]
            record["matched_reject"] = matched_reject
            record["matched_accept"] = matched_accept

            results.append(record)

            # Print result
            tag = {"PASS": "[PASS]", "SOFT_PASS": "[SOFT]", "FAIL": "[FAIL]"}[verdict]
            should_print = not failures_only or verdict == "FAIL"
            if should_print:
                src_preview = tc["source"][:40]
                tgt_preview = translation[:40]
                print(
                    f"  {tag}  #{tc['id']:>3}  "
                    f"\"{src_preview}\" → {tc['target_lang']}: {tgt_preview}"
                )
                if verdict == "FAIL" and matched_reject:
                    print(f"         reject matched: {matched_reject}")

        except subprocess.TimeoutExpired:
            errors += 1
            results.append({"id": tc["id"], "error": "timeout", "verdict": "ERROR"})
            print(f"  [ERR]  #{tc['id']:>3}  TIMEOUT")
        except Exception as e:
            errors += 1
            results.append({"id": tc["id"], "error": str(e), "verdict": "ERROR"})
            print(f"  [ERR]  #{tc['id']:>3}  {e}")

        # Progress indicator every 10 cases
        if (i + 1) % 10 == 0:
            total_scored = scores["PASS"] + scores["SOFT_PASS"] + scores["FAIL"]
            if total_scored > 0:
                pass_rate = (scores["PASS"] + scores["SOFT_PASS"]) / total_scored * 100
                print(f"\n  --- Progress: {i+1}/{len(test_cases)} "
                      f"({pass_rate:.0f}% non-fail rate) ---\n")

    # Print report
    total = scores["PASS"] + scores["SOFT_PASS"] + scores["FAIL"]
    print(f"\n{'─' * 60}")
    print(f"RESULTS")
    print(f"{'─' * 60}")
    print(f"Total:       {total}")
    print(f"Pass:        {scores['PASS']:>3} ({scores['PASS']/total*100:.0f}%)" if total else "")
    print(f"Soft Pass:   {scores['SOFT_PASS']:>3} ({scores['SOFT_PASS']/total*100:.0f}%)" if total else "")
    print(f"Fail:        {scores['FAIL']:>3} ({scores['FAIL']/total*100:.0f}%)" if total else "")
    if errors:
        print(f"Errors:      {errors}")

    print(f"\nBy Difficulty:")
    for diff in ["easy", "medium", "hard"]:
        d = score_by_difficulty[diff]
        if d["total"] > 0:
            non_fail = d["PASS"] + d["SOFT_PASS"]
            print(f"  {diff:>8}:  {non_fail:>3}/{d['total']}  "
                  f"({non_fail/d['total']*100:.0f}%) "
                  f"[{d['PASS']}P {d['SOFT_PASS']}S {d['FAIL']}F]")

    print(f"\nBy Category:")
    # Sort by pass rate ascending to highlight worst categories
    cat_rates = []
    for cat, d in score_by_category.items():
        if d["total"] > 0:
            non_fail = d["PASS"] + d["SOFT_PASS"]
            rate = non_fail / d["total"] * 100
            cat_rates.append((cat, d, rate))
    cat_rates.sort(key=lambda x: x[2])
    for cat, d, rate in cat_rates:
        non_fail = d["PASS"] + d["SOFT_PASS"]
        print(f"  {cat:>20}:  {non_fail:>3}/{d['total']}  "
              f"({rate:.0f}%) "
              f"[{d['PASS']}P {d['SOFT_PASS']}S {d['FAIL']}F]")

    print(f"\nBy Target Language:")
    lang_rates = []
    for lang, d in score_by_lang.items():
        if d["total"] > 0:
            non_fail = d["PASS"] + d["SOFT_PASS"]
            rate = non_fail / d["total"] * 100
            lang_rates.append((lang, d, rate))
    lang_rates.sort(key=lambda x: x[2])
    for lang, d, rate in lang_rates:
        non_fail = d["PASS"] + d["SOFT_PASS"]
        lang_full = LANG_NAMES.get(lang, lang)
        print(f"  {lang} ({lang_full:>10}):  {non_fail:>3}/{d['total']}  "
              f"({rate:.0f}%) "
              f"[{d['PASS']}P {d['SOFT_PASS']}S {d['FAIL']}F]")

    # Performance summary
    if all_tokens_sec:
        avg_tps = sum(all_tokens_sec) / len(all_tokens_sec)
        print(f"\nPerformance:")
        print(f"  Avg tokens/sec: {avg_tps:.1f}")
    if all_prompt_eval:
        avg_pe = sum(all_prompt_eval) / len(all_prompt_eval)
        print(f"  Avg first token: {avg_pe:.0f}ms")

    # Worst categories
    if cat_rates:
        worst = [c for c, _, r in cat_rates if r < 60]
        if worst:
            print(f"\nWORST CATEGORIES (<60%): {', '.join(worst)}")

    print(f"{'─' * 60}")

    # Build summary dict
    summary = {
        "model": model_name,
        "model_file": model_path.name,
        "model_size_gb": model_path.stat().st_size / (1024**3),
        "timestamp": datetime.now().isoformat(),
        "total_cases": total,
        "scores": dict(scores),
        "errors": errors,
        "pass_rate": scores["PASS"] / total * 100 if total else 0,
        "non_fail_rate": (scores["PASS"] + scores["SOFT_PASS"]) / total * 100 if total else 0,
        "by_difficulty": {k: dict(v) for k, v in score_by_difficulty.items()},
        "by_category": {k: dict(v) for k, v in score_by_category.items()},
        "by_language": {k: dict(v) for k, v in score_by_lang.items()},
        "avg_tokens_per_sec": sum(all_tokens_sec) / len(all_tokens_sec) if all_tokens_sec else None,
        "avg_prompt_eval_ms": sum(all_prompt_eval) / len(all_prompt_eval) if all_prompt_eval else None,
        "results": results,
    }

    return summary


def compare_models(results: dict[str, dict]) -> None:
    """Print side-by-side comparison of multiple model results."""
    print(f"\n{'═' * 60}")
    print("MODEL COMPARISON")
    print(f"{'═' * 60}")

    header = f"{'Metric':<25}"
    for model in results:
        header += f" {model:>12}"
    print(header)
    print("─" * (25 + 13 * len(results)))

    # Overall scores
    row = f"{'Pass Rate':<25}"
    for r in results.values():
        row += f" {r['pass_rate']:>10.1f}%"
    print(row)

    row = f"{'Non-Fail Rate':<25}"
    for r in results.values():
        row += f" {r['non_fail_rate']:>10.1f}%"
    print(row)

    row = f"{'PASS':<25}"
    for r in results.values():
        row += f" {r['scores']['PASS']:>12}"
    print(row)

    row = f"{'SOFT_PASS':<25}"
    for r in results.values():
        row += f" {r['scores']['SOFT_PASS']:>12}"
    print(row)

    row = f"{'FAIL':<25}"
    for r in results.values():
        row += f" {r['scores']['FAIL']:>12}"
    print(row)

    row = f"{'Avg tokens/sec':<25}"
    for r in results.values():
        tps = r.get('avg_tokens_per_sec')
        row += f" {tps:>11.1f}" if tps else f" {'N/A':>12}"
    print(row)

    # By difficulty comparison
    print(f"\nBy Difficulty:")
    for diff in ["easy", "medium", "hard"]:
        row = f"  {diff:<23}"
        for r in results.values():
            d = r["by_difficulty"].get(diff, {"PASS": 0, "SOFT_PASS": 0, "total": 0})
            if d["total"] > 0:
                non_fail = d["PASS"] + d["SOFT_PASS"]
                row += f" {non_fail}/{d['total']} ({non_fail/d['total']*100:.0f}%)"
            else:
                row += f" {'N/A':>12}"
        print(row)

    # Per-case disagreements
    model_names = list(results.keys())
    if len(model_names) == 2:
        a_name, b_name = model_names
        a_results = {r["id"]: r for r in results[a_name]["results"] if "verdict" in r}
        b_results = {r["id"]: r for r in results[b_name]["results"] if "verdict" in r}

        disagree = []
        for case_id in a_results:
            if case_id in b_results:
                va = a_results[case_id]["verdict"]
                vb = b_results[case_id]["verdict"]
                if va != vb:
                    disagree.append((case_id, va, vb, a_results[case_id]))

        if disagree:
            print(f"\nDisagreements ({len(disagree)} cases):")
            for case_id, va, vb, rec in disagree[:20]:
                src = rec["source"][:35]
                print(f"  #{case_id:>3} \"{src}\" → {rec['target_lang']}  "
                      f"{a_name}={va}  {b_name}={vb}")


def main():
    parser = argparse.ArgumentParser(description="Real-World Translation Benchmark")
    parser.add_argument(
        "--model", type=str, default="q4_k_m",
        help="Model variant to test (q4_k_m, q8_0, q4_0, f16)"
    )
    parser.add_argument(
        "--category", type=str,
        help="Filter by category"
    )
    parser.add_argument(
        "--difficulty", type=str, choices=["easy", "medium", "hard"],
        help="Filter by difficulty"
    )
    parser.add_argument(
        "--failures-only", action="store_true",
        help="Only print FAIL results"
    )
    parser.add_argument(
        "--compare", nargs=2, metavar="MODEL",
        help="Compare two models (e.g., --compare q4_k_m q8_0)"
    )
    parser.add_argument(
        "--limit", type=int,
        help="Limit number of test cases to run"
    )
    args = parser.parse_args()

    # Load benchmark data
    if not BENCHMARK_FILE.exists():
        print(f"Error: Benchmark file not found: {BENCHMARK_FILE}")
        print("Run TODO-082 first to create real_world_benchmark.json")
        sys.exit(1)

    with open(BENCHMARK_FILE) as f:
        test_cases = json.load(f)

    # Apply filters
    if args.category:
        test_cases = [tc for tc in test_cases if tc["category"] == args.category]
        if not test_cases:
            print(f"No test cases found for category: {args.category}")
            sys.exit(1)

    if args.difficulty:
        test_cases = [tc for tc in test_cases if tc["difficulty"] == args.difficulty]

    if args.limit:
        test_cases = test_cases[:args.limit]

    print(f"Loaded {len(test_cases)} test cases from {BENCHMARK_FILE.name}")

    RESULTS_DIR.mkdir(parents=True, exist_ok=True)

    if args.compare:
        # Compare mode: run both models
        all_results = {}
        for model_name in args.compare:
            if model_name not in MODELS:
                print(f"Unknown model: {model_name}. Available: {list(MODELS.keys())}")
                sys.exit(1)
            model_path = MODELS[model_name]
            if not model_path.exists():
                print(f"Model not found: {model_path}")
                sys.exit(1)

            summary = run_benchmark(model_name, model_path, test_cases, args.failures_only)
            all_results[model_name] = summary

            result_file = RESULTS_DIR / f"benchmark_{model_name}.json"
            with open(result_file, "w") as f:
                json.dump(summary, f, indent=2, ensure_ascii=False)
            print(f"Saved: {result_file}")

        compare_models(all_results)
    else:
        # Single model mode
        if args.model not in MODELS:
            print(f"Unknown model: {args.model}. Available: {list(MODELS.keys())}")
            sys.exit(1)

        model_path = MODELS[args.model]
        if not model_path.exists():
            print(f"Model not found: {model_path}")
            sys.exit(1)

        summary = run_benchmark(args.model, model_path, test_cases, args.failures_only)

        # Save results
        result_file = RESULTS_DIR / f"benchmark_{args.model}.json"
        with open(result_file, "w") as f:
            json.dump(summary, f, indent=2, ensure_ascii=False)
        print(f"\nResults saved to: {result_file}")

        # Exit code based on pass rate
        pass_threshold = 70
        non_fail_rate = summary["non_fail_rate"]
        if non_fail_rate < pass_threshold:
            print(f"\nWARNING: Non-fail rate {non_fail_rate:.1f}% is below {pass_threshold}% threshold")
            sys.exit(1)
        else:
            print(f"\nNon-fail rate: {non_fail_rate:.1f}% (threshold: {pass_threshold}%)")


if __name__ == "__main__":
    main()

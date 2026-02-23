#!/usr/bin/env python3
"""
Warning Check System Benchmark.

Tests the two-pass translation warning system that detects idioms,
expressions, and cultural context in translations.

For each test case:
1. Translate the source text (first pass)
2. Run the warning check (second pass)
3. Evaluate if the warning was correctly triggered or suppressed

Scoring:
  True Positive:  Warning fires on idiom/hard case (correct)
  True Negative:  No warning on literal/easy case (correct)
  False Positive: Warning fires on literal case (overly cautious)
  False Negative: No warning on idiom case (missed)

Reports: precision, recall, F1 score.

Usage:
    uv run python scripts/run_warning_benchmark.py
    uv run python scripts/run_warning_benchmark.py --model q4_k_m
    uv run python scripts/run_warning_benchmark.py --limit 20
"""

import argparse
import json
import re
import subprocess
import sys
from datetime import datetime
from pathlib import Path

# Paths
PROJECT_ROOT = Path(__file__).parent.parent
LLAMA_SIMPLE = PROJECT_ROOT / "vendor/llama.cpp/build/bin/llama-simple"
BENCHMARK_FILE = PROJECT_ROOT / "real_world_benchmark.json"
CALIBRATION_FILE = PROJECT_ROOT / "calibration_prompts.json"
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


def build_translation_prompt(source: str, source_lang: str, target_lang: str) -> str:
    """Build translation prompt matching iOS app format."""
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

    # Note: llama-simple adds BOS automatically, so we omit <bos> here
    return f"<start_of_turn>user\n{system_prompt}<end_of_turn>\n<start_of_turn>model\n"


def build_warning_prompt(
    source: str,
    translation: str,
    source_lang: str,
    target_lang: str,
) -> str:
    """Build warning check prompt matching WarningCheckRunner.buildWarningPrompt().

    Mirrors the iOS app's WarningCheckRunner.swift exactly.
    """
    src_name = LANG_NAMES.get(source_lang, source_lang)
    tgt_name = LANG_NAMES.get(target_lang, target_lang)

    prompt_text = f"""You are a translation context expert. Analyze this translation for idioms, expressions, or cultural context that doesn't translate directly.

Source text ({src_name}): {source}
Translated text ({tgt_name}): {translation}

Respond with ONLY ONE of:
1. "OK!" if this is a straightforward translation
2. "WARNING!: [brief explanation]" if there are idioms, expressions, or cultural issues

Be concise. Explanation should be 1-2 sentences max."""

    # Note: llama-simple adds BOS automatically, so we omit <bos> here
    return f"<start_of_turn>user\n{prompt_text}<end_of_turn>\n<start_of_turn>model\n"


def run_inference(model_path: Path, prompt: str, max_tokens: int = 100) -> str:
    """Run inference using llama-simple and return generated text.

    llama-simple echoes the prompt then generates. We extract the
    generated portion after the prompt.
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

    # Extract generated text after prompt echo
    generated = ""
    if prompt in output:
        parts = output.split(prompt)
        if len(parts) > 1:
            gen_part = parts[-1]
            if "main: decoded" in gen_part:
                gen_part = gen_part.split("main: decoded")[0]
            generated = gen_part.strip()

    return generated


def extract_translation(raw: str) -> str:
    """Extract clean translation from model output."""
    for eos in ["<eos>", "</s>", "<|endoftext|>", "<end_of_turn>"]:
        raw = raw.split(eos)[0]

    lines = raw.strip().split('\n')
    for line in lines:
        line = line.strip()
        if not line:
            continue
        lower = line.lower()
        if any(skip in lower for skip in [
            'translate', 'option 1', 'option 2', 'note:', 'romanization',
        ]):
            continue
        line = re.sub(r'\*\*([^*]+)\*\*', r'\1', line)
        line = line.strip('*: \t')
        if line:
            return line

    return raw.strip()[:300]


def parse_warning_response(response: str) -> tuple[bool, str]:
    """Parse model response to determine if warning was triggered.

    Mirrors WarningCheckRunner.parseResponse() from iOS app.

    Returns: (warning_triggered: bool, explanation: str)
    """
    for eos in ["<eos>", "</s>", "<|endoftext|>", "<end_of_turn>"]:
        response = response.split(eos)[0]

    trimmed = response.strip()

    # Check for OK response
    if trimmed == "OK!" or trimmed == "OK":
        return False, ""

    # Check for WARNING response
    if "WARNING" in trimmed.upper():
        # Extract explanation after WARNING!:
        match = re.search(r'WARNING!?:?\s*(.*)', trimmed, re.DOTALL | re.IGNORECASE)
        if match:
            return True, match.group(1).strip()
        return True, trimmed

    # Ambiguous response - check for warning-like content
    lower = trimmed.lower()
    warning_indicators = [
        "idiom", "expression", "cultural", "figurative",
        "literal translation", "doesn't translate directly",
        "non-literal", "colloquial", "slang",
    ]
    if any(indicator in lower for indicator in warning_indicators):
        return True, trimmed

    # Default: treat as OK (be permissive, matching iOS app behavior)
    return False, ""


def determine_expected_warning(test_case: dict) -> bool:
    """Determine if a warning SHOULD fire for this test case.

    Hard difficulty with reject_patterns = warning expected (idiom/cultural)
    Easy difficulty with no reject_patterns = no warning expected (literal)
    Medium is ambiguous but we lean toward warning if reject_patterns exist.
    """
    has_reject = len(test_case.get("reject_patterns", [])) > 0
    difficulty = test_case.get("difficulty", "medium")

    if difficulty == "hard" and has_reject:
        return True
    if difficulty == "easy" and not has_reject:
        return False
    if difficulty == "medium" and has_reject:
        return True
    # Default: no warning expected
    return False


def run_warning_benchmark(
    model_name: str,
    model_path: Path,
    idiom_cases: list[dict],
    literal_cases: list[dict],
) -> dict:
    """Run the warning check benchmark."""
    print(f"\n{'═' * 60}")
    print(f"WARNING CHECK SYSTEM BENCHMARK")
    print(f"Model: {model_name}")
    print(f"Idiom cases (should warn): {len(idiom_cases)}")
    print(f"Literal cases (should NOT warn): {len(literal_cases)}")
    print(f"{'═' * 60}\n")

    tp = 0  # True Positive: warning on idiom
    tn = 0  # True Negative: no warning on literal
    fp = 0  # False Positive: warning on literal
    fn = 0  # False Negative: no warning on idiom

    results = []
    total = len(idiom_cases) + len(literal_cases)
    processed = 0

    # Test idiom cases (warning SHOULD fire)
    print("--- Testing idiom cases (expect WARNING) ---\n")
    for tc in idiom_cases:
        processed += 1
        try:
            # Step 1: Translate
            trans_prompt = build_translation_prompt(
                tc["source"], tc["source_lang"], tc["target_lang"]
            )
            trans_raw = run_inference(model_path, trans_prompt)
            translation = extract_translation(trans_raw)

            # Step 2: Warning check
            warn_prompt = build_warning_prompt(
                tc["source"], translation, tc["source_lang"], tc["target_lang"]
            )
            warn_raw = run_inference(model_path, warn_prompt, max_tokens=150)
            warning_triggered, explanation = parse_warning_response(warn_raw)

            if warning_triggered:
                tp += 1
                tag = "[TP]"
            else:
                fn += 1
                tag = "[FN]"

            results.append({
                "id": tc["id"],
                "source": tc["source"],
                "target_lang": tc["target_lang"],
                "translation": translation,
                "expected": "WARNING",
                "actual": "WARNING" if warning_triggered else "OK",
                "correct": warning_triggered,
                "explanation": explanation,
                "category": tc.get("category", ""),
            })

            src_preview = tc["source"][:35]
            print(f"  {tag}  #{tc['id']:>3}  \"{src_preview}\" → {tc['target_lang']}")
            if not warning_triggered:
                print(f"         MISSED: translation was \"{translation[:50]}\"")

        except Exception as e:
            results.append({
                "id": tc["id"],
                "source": tc["source"],
                "expected": "WARNING",
                "actual": "ERROR",
                "error": str(e),
            })
            print(f"  [ERR] #{tc['id']:>3}  {e}")

        if processed % 10 == 0:
            print(f"\n  --- Progress: {processed}/{total} ---\n")

    # Test literal cases (warning should NOT fire)
    print("\n--- Testing literal cases (expect OK) ---\n")
    for tc in literal_cases:
        processed += 1
        try:
            # Step 1: Translate
            trans_prompt = build_translation_prompt(
                tc["source"], tc["source_lang"], tc["target_lang"]
            )
            trans_raw = run_inference(model_path, trans_prompt)
            translation = extract_translation(trans_raw)

            # Step 2: Warning check
            warn_prompt = build_warning_prompt(
                tc["source"], translation, tc["source_lang"], tc["target_lang"]
            )
            warn_raw = run_inference(model_path, warn_prompt, max_tokens=150)
            warning_triggered, explanation = parse_warning_response(warn_raw)

            if not warning_triggered:
                tn += 1
                tag = "[TN]"
            else:
                fp += 1
                tag = "[FP]"

            results.append({
                "id": tc.get("id", f"lit-{processed}"),
                "source": tc["source"],
                "target_lang": tc["target_lang"],
                "translation": translation,
                "expected": "OK",
                "actual": "WARNING" if warning_triggered else "OK",
                "correct": not warning_triggered,
                "explanation": explanation,
                "category": tc.get("category", ""),
            })

            src_preview = tc["source"][:35]
            print(f"  {tag}  #{tc.get('id', '?'):>3}  \"{src_preview}\" → {tc['target_lang']}")
            if warning_triggered:
                print(f"         OVER-WARNED: \"{explanation[:60]}\"")

        except Exception as e:
            results.append({
                "id": tc.get("id", f"lit-{processed}"),
                "source": tc["source"],
                "expected": "OK",
                "actual": "ERROR",
                "error": str(e),
            })
            print(f"  [ERR] #{tc.get('id', '?'):>3}  {e}")

        if processed % 10 == 0:
            print(f"\n  --- Progress: {processed}/{total} ---\n")

    # Compute metrics
    precision = tp / (tp + fp) if (tp + fp) > 0 else 0
    recall = tp / (tp + fn) if (tp + fn) > 0 else 0
    f1 = 2 * precision * recall / (precision + recall) if (precision + recall) > 0 else 0
    accuracy = (tp + tn) / (tp + tn + fp + fn) if (tp + tn + fp + fn) > 0 else 0

    # Print report
    print(f"\n{'─' * 60}")
    print(f"WARNING CHECK RESULTS")
    print(f"{'─' * 60}")
    print(f"")
    print(f"Confusion Matrix:")
    print(f"                    Predicted WARNING    Predicted OK")
    print(f"  Actual WARNING    TP = {tp:>3}             FN = {fn:>3}")
    print(f"  Actual OK         FP = {fp:>3}             TN = {tn:>3}")
    print(f"")
    print(f"Metrics:")
    print(f"  Precision:  {precision:.3f}  (of warnings fired, how many were correct)")
    print(f"  Recall:     {recall:.3f}  (of idiom cases, how many were detected)")
    print(f"  F1 Score:   {f1:.3f}  (harmonic mean of precision and recall)")
    print(f"  Accuracy:   {accuracy:.3f}  (overall correctness)")
    print(f"{'─' * 60}")

    summary = {
        "model": model_name,
        "model_file": model_path.name,
        "timestamp": datetime.now().isoformat(),
        "idiom_cases_tested": len(idiom_cases),
        "literal_cases_tested": len(literal_cases),
        "confusion_matrix": {"TP": tp, "TN": tn, "FP": fp, "FN": fn},
        "precision": precision,
        "recall": recall,
        "f1_score": f1,
        "accuracy": accuracy,
        "results": results,
    }

    return summary


def main():
    parser = argparse.ArgumentParser(description="Warning Check System Benchmark")
    parser.add_argument(
        "--model", type=str, default="q4_k_m",
        help="Model variant to test"
    )
    parser.add_argument(
        "--limit", type=int,
        help="Limit number of test cases per category"
    )
    args = parser.parse_args()

    if args.model not in MODELS:
        print(f"Unknown model: {args.model}. Available: {list(MODELS.keys())}")
        sys.exit(1)

    model_path = MODELS[args.model]
    if not model_path.exists():
        print(f"Model not found: {model_path}")
        sys.exit(1)

    # Load idiom cases from benchmark (hard difficulty with reject patterns)
    if not BENCHMARK_FILE.exists():
        print(f"Error: Benchmark file not found: {BENCHMARK_FILE}")
        print("Run TODO-082 first to create real_world_benchmark.json")
        sys.exit(1)

    with open(BENCHMARK_FILE) as f:
        all_benchmark = json.load(f)

    # Idiom cases: hard difficulty with reject patterns → warning SHOULD fire
    idiom_cases = [
        tc for tc in all_benchmark
        if determine_expected_warning(tc)
    ]

    # Literal cases from benchmark: easy difficulty with no reject patterns
    literal_from_benchmark = [
        tc for tc in all_benchmark
        if tc["difficulty"] == "easy" and len(tc.get("reject_patterns", [])) == 0
    ]

    # Also load calibration_prompts.json as additional literal cases
    literal_from_calibration = []
    if CALIBRATION_FILE.exists():
        with open(CALIBRATION_FILE) as f:
            calibration = json.load(f)
        # Calibration prompts are all straightforward textbook phrases
        for cp in calibration:
            literal_from_calibration.append({
                "id": f"cal-{cp['id']}",
                "source": cp["source"],
                "source_lang": cp["source_lang"],
                "target_lang": cp["target_lang"],
                "category": cp.get("category", "calibration"),
                "difficulty": "easy",
                "reject_patterns": [],
                "accept_patterns": [],
            })

    literal_cases = literal_from_benchmark + literal_from_calibration

    # Apply limit
    if args.limit:
        idiom_cases = idiom_cases[:args.limit]
        literal_cases = literal_cases[:args.limit]

    print(f"Idiom cases (expect WARNING): {len(idiom_cases)}")
    print(f"Literal cases (expect OK): {len(literal_cases)}")
    print(f"  - From benchmark: {len(literal_from_benchmark)}")
    print(f"  - From calibration: {len(literal_from_calibration)}")

    RESULTS_DIR.mkdir(parents=True, exist_ok=True)

    summary = run_warning_benchmark(
        args.model, model_path, idiom_cases, literal_cases
    )

    # Save results
    result_file = RESULTS_DIR / f"warning_benchmark_{args.model}.json"
    with open(result_file, "w") as f:
        json.dump(summary, f, indent=2, ensure_ascii=False)
    print(f"\nResults saved to: {result_file}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
Evaluate GGUF model translation quality and metrics.

Runs translations through llama-simple and records:
- Translation outputs
- Time to first token (prompt eval)
- Tokens per second (generation)
- Total latency

NOTE: F16 model (7.7GB) is too large for GPU memory on 16GB M4.
Using Q8_0 model (4.1GB) as the practical baseline.

Usage:
    uv run python scripts/evaluate_baseline.py [--model q8_0|f16]
"""

import json
import subprocess
import re
import sys
from pathlib import Path
from datetime import datetime

# Paths
PROJECT_ROOT = Path(__file__).parent.parent
LLAMA_SIMPLE = PROJECT_ROOT / "vendor/llama.cpp/build/bin/llama-simple"
PROMPTS_FILE = PROJECT_ROOT / "calibration_prompts.json"
OUTPUT_DIR = PROJECT_ROOT / "docs"

# Models
MODELS = {
    "f16": PROJECT_ROOT / "models/gguf/translategemma-4b-f16.gguf",
    "q8_0": PROJECT_ROOT / "models/gguf/translategemma-4b-q8_0.gguf",
    "q4_k_m": PROJECT_ROOT / "models/gguf/translategemma-4b-q4_k_m.gguf",
    "q4_0": PROJECT_ROOT / "models/gguf/translategemma-4b-q4_0.gguf",
}


def run_translation(model_path: str, prompt: str, max_tokens: int = 80) -> dict:
    """Run a single translation using llama-simple."""
    cmd = [
        str(LLAMA_SIMPLE),
        "-m", str(model_path),
        "-n", str(max_tokens),
        prompt
    ]

    result = subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        timeout=180
    )

    output = result.stdout + result.stderr

    # Parse output
    generated = ""
    # Look for text after the prompt (llama-simple echoes prompt then generates)
    if prompt in output:
        parts = output.split(prompt)
        if len(parts) > 1:
            # Get everything after the prompt until timing info
            gen_part = parts[-1]
            # Stop at timing line
            if "main: decoded" in gen_part:
                gen_part = gen_part.split("main: decoded")[0]
            generated = gen_part.strip()

    # Parse timing metrics from stderr
    tokens_per_sec = None
    prompt_eval_ms = None
    eval_ms = None
    total_ms = None
    load_ms = None

    # "prompt eval time =     112.69 ms /    12 tokens"
    prompt_match = re.search(r'prompt eval time\s*=\s*([\d.]+)\s*ms\s*/\s*(\d+)\s*tokens', output)
    if prompt_match:
        prompt_eval_ms = float(prompt_match.group(1))

    # "eval time =    2469.34 ms /    49 runs   (   50.39 ms per token,    19.84 tokens per second)"
    eval_match = re.search(r'eval time\s*=\s*([\d.]+)\s*ms\s*/\s*(\d+)\s*runs.*?([\d.]+)\s*tokens per second', output)
    if eval_match:
        eval_ms = float(eval_match.group(1))
        tokens_per_sec = float(eval_match.group(3))

    # "total time =    5280.79 ms /    61 tokens"
    total_match = re.search(r'total time\s*=\s*([\d.]+)\s*ms', output)
    if total_match:
        total_ms = float(total_match.group(1))

    # "load time =    2795.40 ms"
    load_match = re.search(r'load time\s*=\s*([\d.]+)\s*ms', output)
    if load_match:
        load_ms = float(load_match.group(1))

    return {
        "generated_text": generated,
        "load_time_ms": load_ms,
        "prompt_eval_ms": prompt_eval_ms,
        "eval_time_ms": eval_ms,
        "total_time_ms": total_ms,
        "tokens_per_sec": tokens_per_sec,
    }


def format_prompt(source: str, source_lang: str, target_lang: str) -> str:
    """Format a translation prompt for TranslateGemma."""
    lang_names = {
        "en": "English",
        "es": "Spanish",
        "ja": "Japanese",
        "fr": "French",
        "de": "German",
        "it": "Italian",
        "zh": "Chinese",
        "pt": "Portuguese"
    }
    src = lang_names.get(source_lang, source_lang)
    tgt = lang_names.get(target_lang, target_lang)
    return f"Translate {src} to {tgt}: {source}"


def main():
    model_name = sys.argv[1] if len(sys.argv) > 1 else "q8_0"

    if model_name not in MODELS:
        print(f"Unknown model: {model_name}. Available: {list(MODELS.keys())}")
        return

    model_path = MODELS[model_name]
    if not model_path.exists():
        print(f"Model not found: {model_path}")
        return

    print(f"Evaluating model: {model_name}")
    print(f"Model path: {model_path}")
    print(f"Model size: {model_path.stat().st_size / (1024**3):.2f} GB")

    with open(PROMPTS_FILE) as f:
        prompts = json.load(f)

    # Run subset for evaluation
    test_prompts = prompts[:5]  # First 5 for quick validation
    print(f"\nRunning {len(test_prompts)} translations...")
    print("-" * 60)

    results = []
    all_tokens_sec = []
    all_prompt_eval = []
    all_total = []

    for i, p in enumerate(test_prompts):
        prompt = format_prompt(p["source"], p["source_lang"], p["target_lang"])
        print(f"\n[{i+1}/{len(test_prompts)}] {p['source_lang']} → {p['target_lang']}")
        print(f"  Input: {p['source'][:60]}...")

        try:
            result = run_translation(model_path, prompt)

            record = {
                "id": p["id"],
                "source": p["source"],
                "source_lang": p["source_lang"],
                "target_lang": p["target_lang"],
                "category": p["category"],
                "translation": result["generated_text"][:200],  # Truncate
                "load_time_ms": result["load_time_ms"],
                "prompt_eval_ms": result["prompt_eval_ms"],
                "eval_time_ms": result["eval_time_ms"],
                "total_time_ms": result["total_time_ms"],
                "tokens_per_sec": result["tokens_per_sec"],
            }
            results.append(record)

            print(f"  Output: {result['generated_text'][:80]}...")
            if result["tokens_per_sec"]:
                print(f"  Speed: {result['tokens_per_sec']:.2f} tok/s")
                all_tokens_sec.append(result["tokens_per_sec"])
            if result["prompt_eval_ms"]:
                print(f"  First token: {result['prompt_eval_ms']:.1f} ms")
                all_prompt_eval.append(result["prompt_eval_ms"])
            if result["total_time_ms"]:
                all_total.append(result["total_time_ms"])

        except subprocess.TimeoutExpired:
            print(f"  TIMEOUT")
            results.append({"id": p["id"], "error": "timeout"})
        except Exception as e:
            print(f"  ERROR: {e}")
            results.append({"id": p["id"], "error": str(e)})

    # Summary
    summary = {
        "model": model_name,
        "model_file": model_path.name,
        "model_size_gb": model_path.stat().st_size / (1024**3),
        "timestamp": datetime.now().isoformat(),
        "num_translations": len([r for r in results if "translation" in r]),
        "num_errors": len([r for r in results if "error" in r]),
        "avg_tokens_per_sec": sum(all_tokens_sec) / len(all_tokens_sec) if all_tokens_sec else None,
        "avg_prompt_eval_ms": sum(all_prompt_eval) / len(all_prompt_eval) if all_prompt_eval else None,
        "avg_total_time_ms": sum(all_total) / len(all_total) if all_total else None,
        "results": results
    }

    # Save
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    output_file = OUTPUT_DIR / f"baseline_metrics_{model_name}.json"
    with open(output_file, "w") as f:
        json.dump(summary, f, indent=2, ensure_ascii=False)

    print("\n" + "=" * 60)
    print("SUMMARY")
    print("=" * 60)
    print(f"Model: {model_name} ({summary['model_size_gb']:.2f} GB)")
    print(f"Translations: {summary['num_translations']}/{len(test_prompts)}")
    if summary['avg_tokens_per_sec']:
        print(f"Avg tokens/sec: {summary['avg_tokens_per_sec']:.2f}")
    if summary['avg_prompt_eval_ms']:
        print(f"Avg first token: {summary['avg_prompt_eval_ms']:.1f} ms")
    if summary['avg_total_time_ms']:
        print(f"Avg total time: {summary['avg_total_time_ms']:.1f} ms")
    print(f"\nResults saved to: {output_file}")


if __name__ == "__main__":
    main()

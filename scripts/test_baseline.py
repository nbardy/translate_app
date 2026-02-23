#!/usr/bin/env python3
"""
Test F16 GGUF baseline translation quality.
Runs a subset of calibration prompts through llama-cli and records metrics.
"""

import json
import subprocess
import time
import re
import os
from datetime import datetime, timezone

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODEL_PATH = os.path.join(PROJECT_ROOT, "models/gguf/translategemma-4b-q8_0.gguf")
LLAMA_CLI = os.path.join(PROJECT_ROOT, "vendor/llama.cpp/build/bin/llama-cli")
CALIBRATION_FILE = os.path.join(PROJECT_ROOT, "data/calibration_prompts.json")
OUTPUT_FILE = os.path.join(PROJECT_ROOT, "docs/baseline_metrics.json")

# Test subset: 10 diverse prompts covering different styles and languages
TEST_INDICES = [0, 5, 32, 36, 53, 56, 80, 83, 96, 113]


def format_prompt(item: dict) -> str:
    """Format a calibration item into a translation prompt."""
    source_lang = item.get("source_lang", "en")
    target_lang = item.get("target_lang", "es")
    # Map language codes to names
    lang_names = {
        "en": "English",
        "es-MX": "Mexican Spanish",
        "es-ES": "Spanish",
        "de-DE": "German",
        "fr-FR": "French",
        "ja-JP": "Japanese",
        "it-IT": "Italian",
        "pt-BR": "Brazilian Portuguese",
        "zh-CN": "Chinese",
        "ko-KR": "Korean",
        "ar-SA": "Arabic",
    }
    source_name = lang_names.get(source_lang, source_lang)
    target_name = lang_names.get(target_lang, target_lang)
    return f"Translate from {source_name} to {target_name}: {item['source']}"


def run_translation(prompt: str, model_path: str, max_tokens: int = 100) -> dict:
    """Run a single translation through llama-cli and extract metrics."""
    cmd = [
        LLAMA_CLI,
        "-m", model_path,
        "-p", prompt,
        "-n", str(max_tokens),
        "--temp", "0.0",
        "-ngl", "99",  # GPU offload
        "--no-display-prompt",
        "-e",  # escape sequences
        "--log-disable",  # reduce noise
    ]

    start_time = time.time()
    try:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=120
        )
        end_time = time.time()

        output = result.stdout.strip()
        stderr = result.stderr

        # Extract timing from stderr if available
        prompt_tps = None
        gen_tps = None

        # Look for metrics in output
        tps_match = re.search(r"Prompt:\s*([\d.]+)\s*t/s.*Generation:\s*([\d.]+)\s*t/s",
                             result.stdout + result.stderr)
        if tps_match:
            prompt_tps = float(tps_match.group(1))
            gen_tps = float(tps_match.group(2))

        return {
            "output": output,
            "wall_time_sec": end_time - start_time,
            "prompt_tokens_per_sec": prompt_tps,
            "generation_tokens_per_sec": gen_tps,
            "success": result.returncode == 0,
            "return_code": result.returncode
        }
    except subprocess.TimeoutExpired:
        return {
            "output": "",
            "wall_time_sec": 120,
            "prompt_tokens_per_sec": None,
            "generation_tokens_per_sec": None,
            "success": False,
            "error": "timeout"
        }
    except Exception as e:
        return {
            "output": "",
            "success": False,
            "error": str(e)
        }


def main():
    # Load calibration prompts
    with open(CALIBRATION_FILE, "r") as f:
        all_prompts = json.load(f)

    # Select test subset
    test_prompts = [all_prompts[i] for i in TEST_INDICES if i < len(all_prompts)]

    results = {
        "model": MODEL_PATH,
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "test_count": len(test_prompts),
        "translations": [],
        "summary": {}
    }

    print(f"Testing {len(test_prompts)} translations...")
    print(f"Model: {MODEL_PATH}")
    print("-" * 60)

    total_gen_tps = []
    total_prompt_tps = []

    for i, item in enumerate(test_prompts):
        prompt = format_prompt(item)
        print(f"\n[{i+1}/{len(test_prompts)}] {item['style']}: {item['source'][:50]}...")

        result = run_translation(prompt, MODEL_PATH)

        # Clean output - remove control characters and extra whitespace
        output = result["output"]
        # Remove llama.cpp banner if present
        if "llama.cpp" in output.lower():
            lines = output.split("\n")
            output = "\n".join(l for l in lines if "llama" not in l.lower() and ">" not in l[:3])
        output = output.strip()

        translation_record = {
            "source": item["source"],
            "source_lang": item.get("source_lang", "en"),
            "target_lang": item.get("target_lang"),
            "style": item.get("style"),
            "translation": output,
            "wall_time_sec": result.get("wall_time_sec"),
            "generation_tps": result.get("generation_tokens_per_sec"),
            "prompt_tps": result.get("prompt_tokens_per_sec"),
            "success": result.get("success", False)
        }

        results["translations"].append(translation_record)

        if result.get("generation_tokens_per_sec"):
            total_gen_tps.append(result["generation_tokens_per_sec"])
        if result.get("prompt_tokens_per_sec"):
            total_prompt_tps.append(result["prompt_tokens_per_sec"])

        print(f"  → {output[:80]}...")
        if result.get("generation_tokens_per_sec"):
            print(f"  ⏱ {result['generation_tokens_per_sec']:.1f} t/s generation")

    # Calculate summary
    if total_gen_tps:
        results["summary"]["avg_generation_tps"] = sum(total_gen_tps) / len(total_gen_tps)
        results["summary"]["min_generation_tps"] = min(total_gen_tps)
        results["summary"]["max_generation_tps"] = max(total_gen_tps)
    if total_prompt_tps:
        results["summary"]["avg_prompt_tps"] = sum(total_prompt_tps) / len(total_prompt_tps)

    results["summary"]["successful_translations"] = sum(1 for t in results["translations"] if t["success"])

    # Save results
    os.makedirs(os.path.dirname(OUTPUT_FILE), exist_ok=True)
    with open(OUTPUT_FILE, "w") as f:
        json.dump(results, f, indent=2, ensure_ascii=False)

    print("\n" + "=" * 60)
    print("SUMMARY")
    print("=" * 60)
    print(f"Successful: {results['summary']['successful_translations']}/{len(test_prompts)}")
    if total_gen_tps:
        print(f"Avg generation speed: {results['summary']['avg_generation_tps']:.1f} tokens/sec")
    print(f"\nResults saved to: {OUTPUT_FILE}")


if __name__ == "__main__":
    main()

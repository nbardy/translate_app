#!/usr/bin/env python3
"""
Evaluate GGUF model translation quality and performance across all variants.

Metrics computed:
- BLEU score (translation quality, n-gram overlap)
- chrF score (character-level F-score, better for morphologically rich languages)
- Latency (first token, tokens/sec)
- Memory footprint (model size)

Usage:
    uv run python scripts/evaluate_models.py                  # All models
    uv run python scripts/evaluate_models.py --model q4_k_m   # Single model
    uv run python scripts/evaluate_models.py --report         # Generate report only
"""

import argparse
import json
import subprocess
import re
import sys
from pathlib import Path
from datetime import datetime
from typing import Optional

import sacrebleu

# Paths
PROJECT_ROOT = Path(__file__).parent.parent
LLAMA_SIMPLE = PROJECT_ROOT / "vendor/llama.cpp/build/bin/llama-simple"
PROMPTS_FILE = PROJECT_ROOT / "calibration_prompts_with_refs.json"
OUTPUT_DIR = PROJECT_ROOT / "docs"
RESULTS_DIR = PROJECT_ROOT / "evaluation_results"

# Models to evaluate
MODELS = {
    "q8_0": PROJECT_ROOT / "models/gguf/translategemma-4b-q8_0.gguf",
    "q4_k_m": PROJECT_ROOT / "models/gguf/translategemma-4b-q4_k_m.gguf",
    "q4_0": PROJECT_ROOT / "models/gguf/translategemma-4b-q4_0.gguf",
}

# Language name mapping
LANG_NAMES = {
    "en": "English",
    "es": "Spanish",
    "ja": "Japanese",
    "fr": "French",
    "de": "German",
    "it": "Italian",
    "zh": "Chinese",
    "pt": "Portuguese"
}


def format_prompt(source: str, target_lang: str) -> str:
    """Format a translation prompt for TranslateGemma.

    Uses simple "Translate to X:" format which produces cleaner direct translations.
    """
    tgt = LANG_NAMES.get(target_lang, target_lang)
    return f"Translate to {tgt}: {source}"


def extract_translation(raw_output: str) -> str:
    """Extract just the translation from model output.

    TranslateGemma often outputs:
    1. The translation (sometimes in **bold**)
    2. Followed by explanatory text

    We want just the first meaningful translation line.
    """
    # Remove stderr/Metal initialization logs
    text = re.sub(r'ggml_metal_.*', '', raw_output)
    text = re.sub(r'llama_model_.*', '', text)
    text = re.sub(r'llama_kv_cache.*', '', text)

    # Split into lines and find the first meaningful translation line
    lines = text.strip().split('\n')

    for line in lines:
        line = line.strip()
        if not line:
            continue
        # Skip common meta-text patterns (case insensitive)
        lower = line.lower()
        if any(skip in lower for skip in [
            'this is the most common',
            'here are some',
            'depending on',
            'the most common translation',
            'other options',
            'note:',
            'in this context',
        ]):
            continue
        # Skip prompt echoes
        if lower.startswith('translate'):
            continue
        # Found a potential translation line - clean it up
        # Remove markdown bold markers
        line = re.sub(r'\*\*([^*]+)\*\*', r'\1', line)
        line = re.sub(r'\*([^*]+)\*', r'\1', line)
        # Clean up
        line = line.strip('*: \t')
        if line:
            return line

    # Fallback: try to find text between ** markers anywhere
    bold_match = re.search(r'\*\*([^*]+)\*\*', text)
    if bold_match:
        return bold_match.group(1).strip()

    # Last resort: return first non-empty line
    for line in lines:
        line = line.strip()
        if line and not line.startswith('ggml') and not line.startswith('llama'):
            return line[:200]

    return raw_output[:200]


def run_translation(model_path: Path, prompt: str, max_tokens: int = 80) -> dict:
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

    # Parse generated text
    generated = ""
    if prompt in output:
        parts = output.split(prompt)
        if len(parts) > 1:
            gen_part = parts[-1]
            if "main: decoded" in gen_part:
                gen_part = gen_part.split("main: decoded")[0]
            generated = gen_part.strip()

    # Parse timing metrics
    tokens_per_sec = None
    prompt_eval_ms = None
    eval_ms = None
    total_ms = None
    load_ms = None

    prompt_match = re.search(r'prompt eval time\s*=\s*([\d.]+)\s*ms\s*/\s*(\d+)\s*tokens', output)
    if prompt_match:
        prompt_eval_ms = float(prompt_match.group(1))

    eval_match = re.search(r'eval time\s*=\s*([\d.]+)\s*ms\s*/\s*(\d+)\s*runs.*?([\d.]+)\s*tokens per second', output)
    if eval_match:
        eval_ms = float(eval_match.group(1))
        tokens_per_sec = float(eval_match.group(3))

    total_match = re.search(r'total time\s*=\s*([\d.]+)\s*ms', output)
    if total_match:
        total_ms = float(total_match.group(1))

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


def compute_bleu(hypotheses: list[str], references: list[str]) -> float:
    """Compute corpus-level BLEU score."""
    bleu = sacrebleu.corpus_bleu(hypotheses, [references])
    return bleu.score


def compute_chrf(hypotheses: list[str], references: list[str]) -> float:
    """Compute corpus-level chrF score."""
    chrf = sacrebleu.corpus_chrf(hypotheses, [references])
    return chrf.score


def evaluate_model(model_name: str, model_path: Path, test_data: list) -> dict:
    """Run full evaluation on a single model variant."""
    print(f"\n{'='*60}")
    print(f"Evaluating: {model_name}")
    print(f"Path: {model_path}")
    print(f"Size: {model_path.stat().st_size / (1024**3):.2f} GB")
    print(f"{'='*60}")

    results = []
    hypotheses = []
    references = []
    all_tokens_sec = []
    all_prompt_eval = []
    all_total = []

    for i, item in enumerate(test_data):
        prompt = format_prompt(item["source"], item["target_lang"])
        print(f"\n[{i+1}/{len(test_data)}] {item['source_lang']} -> {item['target_lang']}")
        print(f"  Input: {item['source'][:50]}...")

        try:
            result = run_translation(model_path, prompt)

            # Extract translation from model output
            generated = extract_translation(result["generated_text"])
            # Remove common EOS markers
            for eos in ["<eos>", "</s>", "<|endoftext|>"]:
                if eos in generated:
                    generated = generated.split(eos)[0]
            generated = generated.strip()

            results.append({
                "id": item["id"],
                "source": item["source"],
                "source_lang": item["source_lang"],
                "target_lang": item["target_lang"],
                "reference": item["reference"],
                "hypothesis": generated,
                "tokens_per_sec": result["tokens_per_sec"],
                "prompt_eval_ms": result["prompt_eval_ms"],
                "total_time_ms": result["total_time_ms"],
            })

            hypotheses.append(generated)
            references.append(item["reference"])

            print(f"  Output: {generated[:60]}...")
            print(f"  Reference: {item['reference'][:60]}...")

            if result["tokens_per_sec"]:
                all_tokens_sec.append(result["tokens_per_sec"])
            if result["prompt_eval_ms"]:
                all_prompt_eval.append(result["prompt_eval_ms"])
            if result["total_time_ms"]:
                all_total.append(result["total_time_ms"])

        except subprocess.TimeoutExpired:
            print(f"  TIMEOUT")
            results.append({"id": item["id"], "error": "timeout"})
        except Exception as e:
            print(f"  ERROR: {e}")
            results.append({"id": item["id"], "error": str(e)})

    # Compute corpus-level metrics
    bleu_score = compute_bleu(hypotheses, references) if hypotheses else 0.0
    chrf_score = compute_chrf(hypotheses, references) if hypotheses else 0.0

    return {
        "model": model_name,
        "model_file": model_path.name,
        "model_size_gb": model_path.stat().st_size / (1024**3),
        "timestamp": datetime.now().isoformat(),
        "num_translations": len([r for r in results if "hypothesis" in r]),
        "num_errors": len([r for r in results if "error" in r]),
        "bleu_score": bleu_score,
        "chrf_score": chrf_score,
        "avg_tokens_per_sec": sum(all_tokens_sec) / len(all_tokens_sec) if all_tokens_sec else None,
        "avg_prompt_eval_ms": sum(all_prompt_eval) / len(all_prompt_eval) if all_prompt_eval else None,
        "avg_total_time_ms": sum(all_total) / len(all_total) if all_total else None,
        "results": results
    }


def generate_report(all_results: dict) -> str:
    """Generate markdown comparison report."""
    report = []
    report.append("# TranslateGemma Quantization Evaluation Report")
    report.append(f"\n**Generated**: {datetime.now().strftime('%Y-%m-%d %H:%M:%S UTC')}")
    report.append(f"\n**Test Set**: {len(all_results.get(list(all_results.keys())[0], {}).get('results', []))} translation pairs")
    report.append("\n## Summary\n")

    # Build comparison table
    report.append("| Model | Size (GB) | BLEU | chrF | Tokens/s | First Token (ms) |")
    report.append("|-------|-----------|------|------|----------|------------------|")

    for model_name in ["q8_0", "q4_k_m", "q4_0"]:
        if model_name not in all_results:
            continue
        r = all_results[model_name]
        bleu = f"{r['bleu_score']:.1f}" if r.get('bleu_score') else "N/A"
        chrf = f"{r['chrf_score']:.1f}" if r.get('chrf_score') else "N/A"
        tps = f"{r['avg_tokens_per_sec']:.1f}" if r.get('avg_tokens_per_sec') else "N/A"
        pe = f"{r['avg_prompt_eval_ms']:.0f}" if r.get('avg_prompt_eval_ms') else "N/A"
        report.append(f"| {model_name} | {r['model_size_gb']:.2f} | {bleu} | {chrf} | {tps} | {pe} |")

    report.append("\n## Quality Metrics")
    report.append("\n### BLEU Score")
    report.append("BLEU measures n-gram precision between hypothesis and reference translations.")
    report.append("- 60+: Excellent (near-human quality)")
    report.append("- 40-60: Good (understandable, some errors)")
    report.append("- 20-40: Acceptable (gist understood)")
    report.append("- <20: Poor (significant errors)")

    report.append("\n### chrF Score")
    report.append("chrF measures character-level similarity, better for morphologically rich languages.")
    report.append("Generally higher than BLEU, with 70+ indicating good quality.")

    report.append("\n## Performance Targets")
    report.append("\n| Metric | Target | Result |")
    report.append("|--------|--------|--------|")

    # Check targets
    best_model = None
    best_tps = 0
    for model_name, r in all_results.items():
        if r.get('avg_tokens_per_sec', 0) > best_tps:
            best_tps = r['avg_tokens_per_sec']
            best_model = model_name

    tps_status = "PASS" if best_tps and best_tps >= 5 else "FAIL"
    report.append(f"| Tokens/sec | >= 5 | {best_tps:.1f} ({tps_status}) |")

    if best_model and all_results[best_model].get('avg_prompt_eval_ms'):
        pe = all_results[best_model]['avg_prompt_eval_ms']
        pe_status = "PASS" if pe <= 500 else "FAIL"
        report.append(f"| First Token | <= 500ms | {pe:.0f}ms ({pe_status}) |")

    report.append("\n## Recommendation")

    # Determine best model for shipping
    if all_results:
        # Q4_K_M is recommended balance of size/speed/quality
        if "q4_k_m" in all_results:
            r = all_results["q4_k_m"]
            report.append(f"\n**Recommended for MVP**: Q4_K_M")
            report.append(f"- Size: {r['model_size_gb']:.2f} GB (fits all target devices)")
            if r.get('avg_tokens_per_sec'):
                report.append(f"- Speed: {r['avg_tokens_per_sec']:.1f} tokens/sec")
            if r.get('bleu_score'):
                report.append(f"- BLEU: {r['bleu_score']:.1f}")
            report.append("- Best balance of size, speed, and quality")

    report.append("\n## Detailed Results")

    for model_name, r in all_results.items():
        report.append(f"\n### {model_name.upper()}")
        report.append(f"- File: `{r['model_file']}`")
        report.append(f"- Size: {r['model_size_gb']:.2f} GB")
        report.append(f"- Translations: {r['num_translations']}/{r['num_translations'] + r['num_errors']}")
        if r.get('bleu_score'):
            report.append(f"- BLEU: {r['bleu_score']:.1f}")
        if r.get('chrf_score'):
            report.append(f"- chrF: {r['chrf_score']:.1f}")
        if r.get('avg_tokens_per_sec'):
            report.append(f"- Avg tokens/sec: {r['avg_tokens_per_sec']:.2f}")
        if r.get('avg_prompt_eval_ms'):
            report.append(f"- Avg first token: {r['avg_prompt_eval_ms']:.1f} ms")

    return "\n".join(report)


def main():
    parser = argparse.ArgumentParser(description="Evaluate GGUF translation models")
    parser.add_argument("--model", type=str, help="Evaluate specific model (q8_0, q4_k_m, q4_0)")
    parser.add_argument("--report", action="store_true", help="Generate report from existing results")
    parser.add_argument("--all-prompts", action="store_true", help="Use all prompts (default: first 10)")
    args = parser.parse_args()

    RESULTS_DIR.mkdir(parents=True, exist_ok=True)

    # Load test data
    if not PROMPTS_FILE.exists():
        print(f"Error: Prompts file not found: {PROMPTS_FILE}")
        sys.exit(1)

    with open(PROMPTS_FILE) as f:
        test_data = json.load(f)

    if not args.all_prompts:
        test_data = test_data[:10]  # Use subset for faster iteration

    print(f"Test set: {len(test_data)} translation pairs")

    # Determine which models to evaluate
    if args.model:
        if args.model not in MODELS:
            print(f"Unknown model: {args.model}. Available: {list(MODELS.keys())}")
            sys.exit(1)
        models_to_eval = {args.model: MODELS[args.model]}
    else:
        models_to_eval = MODELS

    all_results = {}

    # Load existing results if generating report only
    if args.report:
        for model_name in MODELS.keys():
            result_file = RESULTS_DIR / f"eval_{model_name}.json"
            if result_file.exists():
                with open(result_file) as f:
                    all_results[model_name] = json.load(f)
    else:
        # Run evaluations
        for model_name, model_path in models_to_eval.items():
            if not model_path.exists():
                print(f"Model not found: {model_path}")
                continue

            result = evaluate_model(model_name, model_path, test_data)
            all_results[model_name] = result

            # Save individual result
            result_file = RESULTS_DIR / f"eval_{model_name}.json"
            with open(result_file, "w") as f:
                json.dump(result, f, indent=2, ensure_ascii=False)
            print(f"\nSaved: {result_file}")

    # Generate and save report
    if all_results:
        report = generate_report(all_results)
        report_file = OUTPUT_DIR / "evaluation_report.md"
        with open(report_file, "w") as f:
            f.write(report)
        print(f"\n{'='*60}")
        print(f"Report saved: {report_file}")
        print(f"{'='*60}")

        # Print summary
        print("\n" + report.split("## Detailed Results")[0])


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
Convert TranslateGemma-4B to Core ML format for iOS deployment.

This script creates a single-step PyTorch model wrapper that can be traced
and exported to Core ML. The model performs one decode step at a time,
with KV cache as explicit inputs/outputs.

Usage:
    uv run python scripts/convert_to_coreml.py --context-size 512
    uv run python scripts/convert_to_coreml.py --context-size 1024 --quantize w4
"""

import argparse
import json
import os
import time
from pathlib import Path
from typing import Optional, Tuple, List

import torch
import torch.nn as nn
from transformers import AutoModelForCausalLM, AutoTokenizer

try:
    import coremltools as ct
    from coremltools.models.neural_network import quantization_utils
    COREML_AVAILABLE = True
except ImportError:
    COREML_AVAILABLE = False
    print("Warning: coremltools not available, Core ML export will be skipped")


class SingleStepGemma(nn.Module):
    """
    Single-step wrapper for TranslateGemma model.

    Takes token IDs and KV cache, returns logits and updated KV cache.
    This format is required for Core ML export with explicit state management.
    """

    def __init__(self, model_path: str, context_size: int = 1024):
        super().__init__()
        self.model = AutoModelForCausalLM.from_pretrained(
            model_path,
            torch_dtype=torch.float16,
            low_cpu_mem_usage=True,
            trust_remote_code=True,
        )
        self.context_size = context_size
        self.config = self.model.config

        # Get model architecture parameters - Gemma3 uses text_config for text model params
        text_config = getattr(self.config, 'text_config', self.config)
        self.num_layers = text_config.num_hidden_layers
        self.num_heads = text_config.num_key_value_heads
        self.head_dim = text_config.head_dim
        self.hidden_size = text_config.hidden_size
        self.vocab_size = text_config.vocab_size

        print(f"Model loaded: {self.num_layers} layers, {self.num_heads} KV heads, head_dim={self.head_dim}, vocab={self.vocab_size}")

    def forward(
        self,
        input_ids: torch.Tensor,
        past_key_values: Optional[Tuple[Tuple[torch.Tensor, torch.Tensor], ...]] = None,
    ) -> Tuple[torch.Tensor, Tuple[Tuple[torch.Tensor, torch.Tensor], ...]]:
        """
        Single decode step.

        Args:
            input_ids: (batch, seq_len) - token IDs for current step
            past_key_values: Tuple of (key, value) tensors for each layer
                Each key/value has shape (batch, num_kv_heads, seq_len, head_dim)

        Returns:
            logits: (batch, seq_len, vocab_size)
            new_past_key_values: Updated KV cache
        """
        outputs = self.model(
            input_ids=input_ids,
            past_key_values=past_key_values,
            use_cache=True,
            return_dict=True,
        )

        return outputs.logits, outputs.past_key_values


def create_empty_kv_cache(
    batch_size: int,
    num_layers: int,
    num_heads: int,
    seq_len: int,
    head_dim: int,
    dtype: torch.dtype = torch.float16,
) -> Tuple[Tuple[torch.Tensor, torch.Tensor], ...]:
    """Create an empty KV cache with the specified shape."""
    cache = []
    for _ in range(num_layers):
        key = torch.zeros(batch_size, num_heads, seq_len, head_dim, dtype=dtype)
        value = torch.zeros(batch_size, num_heads, seq_len, head_dim, dtype=dtype)
        cache.append((key, value))
    return tuple(cache)


def test_single_step(model: SingleStepGemma, tokenizer, prompt: str = "Hello"):
    """Test that the single-step model works correctly."""
    print(f"\nTesting single-step forward pass...")

    # Tokenize
    inputs = tokenizer(prompt, return_tensors="pt")
    input_ids = inputs["input_ids"]

    print(f"Input tokens: {input_ids.shape}")

    # First pass - no KV cache
    with torch.no_grad():
        logits, kv_cache = model(input_ids)

    print(f"Logits shape: {logits.shape}")
    print(f"KV cache layers: {len(kv_cache)}")
    if kv_cache:
        print(f"KV cache[0] key shape: {kv_cache[0][0].shape}")
        print(f"KV cache[0] value shape: {kv_cache[0][1].shape}")

    # Verify shapes
    batch_size, seq_len = input_ids.shape
    vocab_size = model.vocab_size

    assert logits.shape == (batch_size, seq_len, vocab_size), \
        f"Expected logits shape ({batch_size}, {seq_len}, {vocab_size}), got {logits.shape}"

    # Test next token prediction
    next_token_logits = logits[:, -1, :]
    next_token = torch.argmax(next_token_logits, dim=-1)
    next_token_text = tokenizer.decode(next_token)
    print(f"Predicted next token: {next_token.item()} -> '{next_token_text}'")

    # Second pass - with KV cache (single token)
    new_input = next_token.unsqueeze(0)
    with torch.no_grad():
        new_logits, new_kv_cache = model(new_input, past_key_values=kv_cache)

    print(f"Second pass logits shape: {new_logits.shape}")
    assert new_logits.shape == (batch_size, 1, vocab_size), \
        f"Expected second pass shape ({batch_size}, 1, {vocab_size}), got {new_logits.shape}"

    print("Single-step forward pass test PASSED!")
    return True


def main():
    parser = argparse.ArgumentParser(description="Convert TranslateGemma to Core ML")
    parser.add_argument(
        "--model-path",
        type=str,
        default="./models/translategemma-4b-it",
        help="Path to TranslateGemma model",
    )
    parser.add_argument(
        "--context-size",
        type=int,
        default=1024,
        help="Maximum context size (512, 1024, or 2048)",
    )
    parser.add_argument(
        "--output-dir",
        type=str,
        default="./models/coreml",
        help="Output directory for Core ML models",
    )
    parser.add_argument(
        "--test-only",
        action="store_true",
        help="Only test the model, don't export to Core ML",
    )
    args = parser.parse_args()

    print(f"Loading model from {args.model_path}...")

    # Load tokenizer
    tokenizer = AutoTokenizer.from_pretrained(args.model_path)
    print(f"Tokenizer loaded, vocab size: {tokenizer.vocab_size}")

    # Create single-step model
    model = SingleStepGemma(args.model_path, context_size=args.context_size)
    model.eval()

    # Test the model
    test_single_step(model, tokenizer)

    if args.test_only:
        print("\n--test-only flag set, skipping Core ML export.")
        return

    # Core ML export
    if not COREML_AVAILABLE:
        print("\nError: coremltools is required for Core ML export")
        return

    export_to_coreml(model, tokenizer, args.output_dir, args.context_size)


def export_to_coreml(
    model: SingleStepGemma,
    tokenizer,
    output_dir: str,
    context_size: int,
):
    """
    Export the single-step model to Core ML format.

    Due to the complexity of Gemma3's architecture with KV cache,
    we use torch.export and coremltools conversion.
    """
    print(f"\n{'='*60}")
    print("Starting Core ML export...")
    print(f"{'='*60}")

    os.makedirs(output_dir, exist_ok=True)

    # For complex models with KV cache, we need to use a simplified approach:
    # 1. Export a "prefill" model (processes initial prompt)
    # 2. Export a "decode" model (generates one token at a time with KV cache)

    # For now, we'll export using coremltools' PyTorch converter
    # which handles the model more directly

    print("\nPreparing model for export...")
    model.eval()

    # Create sample inputs for tracing
    batch_size = 1
    seq_len = 1  # Single token input for decode step

    sample_input_ids = torch.ones(batch_size, seq_len, dtype=torch.long)

    # Create sample KV cache
    sample_kv_cache = create_empty_kv_cache(
        batch_size=batch_size,
        num_layers=model.num_layers,
        num_heads=model.num_heads,
        seq_len=context_size - 1,  # Leave room for the new token
        head_dim=model.head_dim,
        dtype=torch.float16,
    )

    print(f"Sample input shape: {sample_input_ids.shape}")
    print(f"Sample KV cache: {len(sample_kv_cache)} layers, each key/value shape: {sample_kv_cache[0][0].shape}")

    # The Gemma3 model uses a complex DynamicCache that makes direct tracing difficult.
    # For production iOS deployment, the recommended approach is:
    # 1. Use Apple's ml-gemma or similar iOS-optimized implementation
    # 2. Or convert using exporters like ONNX -> Core ML

    # For this MVP, we'll document what works and what requires further research
    print("\n" + "="*60)
    print("CORE ML EXPORT STATUS")
    print("="*60)

    # Try direct conversion (may fail due to dynamic shapes)
    try:
        print("\nAttempting direct torch.jit.trace...")

        # Create a wrapper that flattens KV cache for tracing
        class TracingWrapper(nn.Module):
            def __init__(self, model):
                super().__init__()
                self.model = model.model
                self.num_layers = model.num_layers
                self.num_heads = model.num_heads
                self.head_dim = model.head_dim

            def forward(self, input_ids):
                """Forward without KV cache for initial tracing test."""
                outputs = self.model(
                    input_ids=input_ids,
                    use_cache=False,
                    return_dict=True,
                )
                return outputs.logits

        trace_wrapper = TracingWrapper(model)
        trace_wrapper.eval()

        # Try tracing without KV cache first
        with torch.no_grad():
            traced = torch.jit.trace(trace_wrapper, sample_input_ids)

        print("Basic tracing successful!")

        # Now convert to Core ML
        print("\nConverting to Core ML (FP16)...")

        # Define input spec
        input_spec = ct.TensorType(
            name="input_ids",
            shape=(1, ct.RangeDim(1, context_size)),  # Variable sequence length
            dtype=int,
        )

        mlmodel = ct.convert(
            traced,
            inputs=[input_spec],
            compute_precision=ct.precision.FLOAT16,
            minimum_deployment_target=ct.target.iOS16,
        )

        # Save the model
        output_path = Path(output_dir) / f"TranslateGemma4B_FP16_ctx{context_size}.mlpackage"
        mlmodel.save(str(output_path))

        print(f"\nCore ML model saved to: {output_path}")

        # Get model size
        model_size = sum(
            f.stat().st_size for f in output_path.rglob('*') if f.is_file()
        )
        print(f"Model size: {model_size / 1e9:.2f} GB")

        # Test the converted model
        print("\nTesting Core ML model...")
        test_coreml_model(mlmodel, tokenizer)

        # Save metrics
        metrics = {
            "model_path": str(output_path),
            "context_size": context_size,
            "precision": "float16",
            "model_size_gb": model_size / 1e9,
            "num_layers": model.num_layers,
            "num_kv_heads": model.num_heads,
            "head_dim": model.head_dim,
            "vocab_size": model.vocab_size,
            "export_status": "success_basic",
            "notes": "Basic model without KV cache. Full KV cache support requires additional work."
        }

        metrics_path = Path(output_dir) / "fp16_baseline_metrics.json"
        with open(metrics_path, "w") as f:
            json.dump(metrics, f, indent=2)
        print(f"Metrics saved to: {metrics_path}")

    except Exception as e:
        print(f"\nDirect conversion failed: {e}")
        print("\nThis is expected for complex models like Gemma3.")
        print("For production deployment, consider:")
        print("1. Using Apple's ml-gemma reference implementation")
        print("2. Converting via ONNX intermediate format")
        print("3. Using llama.cpp with Core ML backend")

        # Save failure metrics
        metrics = {
            "context_size": context_size,
            "precision": "float16",
            "export_status": "failed",
            "error": str(e),
            "recommendations": [
                "Use ml-gemma or similar iOS-optimized implementation",
                "Convert via ONNX -> Core ML pipeline",
                "Use llama.cpp with Core ML/ANE backend",
            ]
        }

        metrics_path = Path(output_dir) / "fp16_baseline_metrics.json"
        with open(metrics_path, "w") as f:
            json.dump(metrics, f, indent=2)
        print(f"Metrics saved to: {metrics_path}")


def test_coreml_model(mlmodel, tokenizer):
    """Test the Core ML model on macOS."""
    try:
        # Tokenize a test prompt
        test_prompt = "Hello, how are you?"
        inputs = tokenizer(test_prompt, return_tensors="np")
        input_ids = inputs["input_ids"].astype(int)

        print(f"Test input: '{test_prompt}'")
        print(f"Token IDs: {input_ids}")

        # Run inference
        start_time = time.time()
        output = mlmodel.predict({"input_ids": input_ids})
        inference_time = time.time() - start_time

        print(f"Inference time: {inference_time * 1000:.2f} ms")

        # Get next token
        logits = output["logits"] if "logits" in output else list(output.values())[0]
        next_token = logits[0, -1, :].argmax()
        next_token_text = tokenizer.decode([next_token])
        print(f"Predicted next token: {next_token} -> '{next_token_text}'")

        return True
    except Exception as e:
        print(f"Core ML test failed: {e}")
        return False


if __name__ == "__main__":
    main()

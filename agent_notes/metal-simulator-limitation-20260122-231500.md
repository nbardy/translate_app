# Metal Simulator Limitation for ML Inference

**Created:** 20260122-231500
**Topic:** learning
**Related Task:** TODO-080

## What We Did

Attempted to run real integration tests with actual Whisper and TranslateGemma models on the iOS Simulator.

## What We Found

**The iOS Simulator cannot run Metal-based ML inference (whisper.cpp, llama.cpp).**

When attempting to load and run models on simulator:

1. Model loading begins normally
2. Metal GPU reports limited capabilities:
   ```
   GPU name: Apple iOS simulator GPU
   simdgroup reduction = false
   simdgroup matrix mul. = false
   has unified memory = false
   has tensor = false
   ```
3. Test host process crashes during inference
4. xcodebuild reports: "Restarting after unexpected exit, crash, or test timeout"

## What Was Hard

The original TODO-080 spec assumed simulator tests were possible ("Run on simulator - no device needed"). This turned out to be fundamentally incorrect due to Metal GPU limitations.

The simulator's Metal emulation lacks:
- SIMD group operations needed for matrix multiplication
- Unified memory access patterns used by ggml
- Tensor operations used by the inference engine

## What We Think

**Integration tests that exercise real ML models MUST run on physical devices.**

For this project:
- Unit tests and mock-based tests: Can run on simulator
- Real model integration tests: Require physical iOS device
- CI/CD should have a device runner for integration tests

**Recommended approach:**
1. Add `skipIfSimulator()` check to all tests requiring real ML inference
2. Run integration tests only on device (via xcodebuild with device destination)
3. Keep simulator tests for non-ML functionality

## References

- `TranslationApp/TranslationAppTests/Tests/RealIntegrationTests.swift` - Implementation with skip logic
- whisper.cpp Metal backend requirements
- llama.cpp ggml Metal requirements
- Apple Metal feature set documentation

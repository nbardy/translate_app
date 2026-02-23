//
//  LlamaContext.swift
//  TranslationApp
//
//  Swift wrapper for llama.cpp C API providing GGUF model inference.
//
//  ## Architecture Overview
//
//  This file bridges Swift and llama.cpp's C API. Key patterns:
//
//  1. **OpaquePointer Usage**: llama.cpp types (model, context, sampler) are
//     represented as OpaquePointer in Swift since they're C structs we don't
//     need to inspect—we only pass them to C functions.
//
//  2. **Memory Management**: Model loading allocates significant memory (~2-4GB).
//     Always call `unload()` or rely on deinit to free resources. The lifecycle:
//     - `init()` → stores path only (no allocation)
//     - `load()` → allocates model + context + sampler
//     - `unload()`/`deinit` → frees all resources in reverse order
//
//  3. **Batch Processing**: llama.cpp processes tokens in batches for efficiency.
//     The helper functions `llama_batch_add` and `llama_batch_clear` manage
//     the batch struct which contains parallel arrays for token data.
//
//  4. **Thread Safety**: LlamaContext is NOT thread-safe. Use from a single
//     thread (typically MainActor via TranslateGemmaRunner).
//
//  ## C API Version
//
//  Updated for llama.cpp 2026-01 API which includes:
//  - `llama_get_memory()` / `llama_memory_clear()` for KV cache
//  - `llama_vocab_is_eog()` for end-of-generation detection
//  - Sampler chain API for token sampling
//
//  ## References
//
//  - llama.cpp repo: vendor/llama.cpp
//  - C headers: Frameworks/llama.xcframework
//  - Architecture docs: docs/architecture_overview.md
//

import Foundation

// MARK: - Batch Helper Functions (Free Functions)

/// Clear all tokens from a batch, resetting token count to zero.
///
/// llama.cpp batches are reused across generation steps. This function
/// resets the batch for the next iteration without deallocating memory.
///
/// - Parameter batch: The llama_batch struct to clear (passed by reference)
func llama_batch_clear(_ batch: inout llama_batch) {
    batch.n_tokens = 0
}

/// Add a token to a batch for processing.
///
/// Batches contain parallel arrays for token IDs, positions, sequence IDs,
/// and logit flags. This function appends to all arrays simultaneously.
///
/// - Parameters:
///   - batch: The llama_batch struct to modify (passed by reference)
///   - id: Token ID from tokenization
///   - pos: Position in the sequence (0-indexed from start of context)
///   - seq_ids: Sequence IDs this token belongs to (typically [0] for single sequence)
///   - logits: Whether to compute logits for this token (only needed for last token during generation)
///
/// - Note: Ensure batch was initialized with sufficient capacity via `llama_batch_init()`
func llama_batch_add(_ batch: inout llama_batch, _ id: llama_token, _ pos: llama_pos, _ seq_ids: [llama_seq_id], _ logits: Bool) {
    batch.token[Int(batch.n_tokens)] = id
    batch.pos[Int(batch.n_tokens)] = pos
    batch.n_seq_id[Int(batch.n_tokens)] = Int32(seq_ids.count)
    for i in 0..<seq_ids.count {
        batch.seq_id[Int(batch.n_tokens)]![Int(i)] = seq_ids[i]
    }
    batch.logits[Int(batch.n_tokens)] = logits ? 1 : 0

    batch.n_tokens += 1
}

// MARK: - Error Types

/// Error types for LlamaContext operations.
///
/// These errors map to failure points in the llama.cpp lifecycle:
/// - Model loading (file not found, invalid format, out of memory)
/// - Context creation (insufficient memory for context size)
/// - Tokenization (invalid input)
/// - Generation (decode failures, context overflow)
enum LlamaError: Error {
    /// Model file not found at specified path
    case modelNotFound(String)
    /// Model failed to load (invalid format, corrupted, or out of memory)
    case modelLoadFailed(String)
    /// Failed to create inference context (usually out of memory)
    case contextCreationFailed
    /// Failed to tokenize input text
    case tokenizationFailed
    /// Generation failed during decode
    case generationFailed(String)
    /// Device thermal throttling - translation paused for safety
    case thermalThrottling(String)
}

// MARK: - LlamaContext

/// Swift wrapper around llama.cpp C API for GGUF model inference.
///
/// Manages the complete lifecycle of a GGUF model: loading, tokenization,
/// text generation, and resource cleanup.
///
/// ## Usage
///
/// ```swift
/// let ctx = LlamaContext(modelPath: "/path/to/model.gguf")
/// ctx.numGPULayers = 99  // Configure before loading
/// try ctx.load()
///
/// let output = try ctx.generate(prompt: "Hello", maxTokens: 100)
/// print(output)
///
/// ctx.unload()  // Or let deinit handle it
/// ```
///
/// ## Memory Requirements
///
/// - Q4_K_M model: ~2.3GB model + ~200MB context
/// - Q8_0 model: ~4.1GB model + ~200MB context
/// - Ensure device has sufficient RAM before loading
///
/// ## Performance Notes
///
/// - Use `numGPULayers = 99` on iOS for Metal acceleration
/// - Simulator builds force `numGPULayers = 0` (CPU only)
/// - Generation speed: ~10-20 tokens/sec on iPhone 15 Pro
///
/// - Note: Not thread-safe. Use from MainActor or single thread.
final class LlamaContext {
    // MARK: - Private Properties

    /// Pointer to loaded llama model (C struct, opaque to Swift)
    private var model: OpaquePointer?

    /// Pointer to inference context (holds KV cache and state)
    private var context: OpaquePointer?

    /// Pointer to vocabulary for tokenization (extracted from model)
    private var vocab: OpaquePointer?

    /// Pointer to sampler chain for token selection during generation
    private var sampler: UnsafeMutablePointer<llama_sampler>?

    /// Path to the GGUF model file on disk
    private let modelPath: String

    // MARK: - Configuration

    /// Number of CPU threads for inference (default: 4).
    ///
    /// Set before calling `load()`. Higher values may help on multi-core
    /// devices but can cause contention. 4 is a good default for iOS.
    var numThreads: Int32 = 4

    /// Context window size in tokens (default: 2048).
    ///
    /// Set before calling `load()`. Larger contexts use more memory:
    /// - 512: ~70MB KV cache
    /// - 1024: ~140MB KV cache
    /// - 2048: ~280MB KV cache
    ///
    /// For translation, 512-1024 is typically sufficient.
    var contextSize: Int32 = 2048

    /// Number of model layers to offload to GPU (default: 99 = all).
    ///
    /// Set before calling `load()`. On iOS with Metal:
    /// - 99: Maximum GPU offload (fastest)
    /// - 0: CPU only (simulator fallback)
    ///
    /// - Note: Automatically set to 0 on simulator builds.
    var numGPULayers: Int32 = 99  // Use all layers on GPU for Metal

    // MARK: - Initialization

    /// Initialize with path to GGUF model file.
    ///
    /// This only stores the path; no memory is allocated until `load()` is called.
    ///
    /// - Parameter modelPath: Absolute path to .gguf model file
    init(modelPath: String) {
        self.modelPath = modelPath
    }

    /// Cleanup: ensures model is unloaded when context is deallocated.
    deinit {
        unload()
    }

    // MARK: - Model Management

    /// Load the model into memory.
    ///
    /// Initializes the llama.cpp backend, loads the GGUF model file,
    /// creates an inference context, and sets up the sampler.
    ///
    /// This is a memory-intensive operation:
    /// - Q4_K_M: ~2.5GB total (model + context)
    /// - Q8_0: ~4.3GB total
    ///
    /// - Throws: `LlamaError.modelNotFound` if file doesn't exist
    /// - Throws: `LlamaError.modelLoadFailed` if model format is invalid or OOM
    /// - Throws: `LlamaError.contextCreationFailed` if context allocation fails
    ///
    /// - Important: Configure `numThreads`, `contextSize`, and `numGPULayers`
    ///   before calling this method.
    func load() throws {
        // Check if model file exists
        guard FileManager.default.fileExists(atPath: modelPath) else {
            throw LlamaError.modelNotFound(modelPath)
        }

        // Initialize llama backend (safe to call multiple times)
        llama_backend_init()

        // Configure model loading parameters
        var modelParams = llama_model_default_params()

        #if targetEnvironment(simulator)
        // Simulator doesn't support Metal GPU, force CPU-only
        modelParams.n_gpu_layers = 0
        print("Running on simulator, force use n_gpu_layers = 0")
        #else
        modelParams.n_gpu_layers = numGPULayers
        #endif

        // Load GGUF model from file (heavy operation, may take seconds)
        model = llama_model_load_from_file(modelPath, modelParams)

        guard let model = model else {
            throw LlamaError.modelLoadFailed("Failed to load model from \(modelPath)")
        }

        // Extract vocabulary from model for tokenization
        vocab = llama_model_get_vocab(model)

        // Create inference context with KV cache
        var contextParams = llama_context_default_params()
        contextParams.n_ctx = UInt32(contextSize)
        contextParams.n_threads = numThreads
        contextParams.n_threads_batch = numThreads

        context = llama_init_from_model(model, contextParams)

        guard context != nil else {
            // Clean up model if context creation fails
            llama_model_free(model)
            self.model = nil
            throw LlamaError.contextCreationFailed
        }

        // Create sampler chain for token selection
        setupSampler()
    }

    /// Unload the model and free all resources.
    ///
    /// Frees resources in reverse order of allocation:
    /// 1. Sampler chain
    /// 2. Inference context (KV cache)
    /// 3. Model weights
    /// 4. llama.cpp backend
    ///
    /// Safe to call multiple times or on already-unloaded context.
    func unload() {
        if let sampler = sampler {
            llama_sampler_free(sampler)
            self.sampler = nil
        }
        if let context = context {
            llama_free(context)
            self.context = nil
        }
        if let model = model {
            llama_model_free(model)
            self.model = nil
        }
        vocab = nil
        llama_backend_free()
    }

    /// Check if model is loaded and ready for inference.
    ///
    /// Returns true only if both model and context are initialized.
    var isLoaded: Bool {
        model != nil && context != nil
    }

    // MARK: - Sampler Setup

    /// Configure the sampler chain for token selection.
    ///
    /// Uses greedy sampling (temperature=0) for deterministic translation output.
    /// This is appropriate for translation where we want consistent results.
    ///
    /// For creative text generation, you would add temperature > 0 and
    /// potentially top-p/top-k samplers.
    private func setupSampler() {
        // Create sampler chain container
        let samplerParams = llama_sampler_chain_default_params()
        sampler = llama_sampler_chain_init(samplerParams)

        guard let sampler = sampler else { return }

        // Temperature=0 for deterministic output (greedy)
        llama_sampler_chain_add(sampler, llama_sampler_init_temp(0.0))

        // Greedy sampler: always pick highest probability token
        llama_sampler_chain_add(sampler, llama_sampler_init_greedy())
    }

    // MARK: - Tokenization

    /// Tokenize text into an array of token IDs.
    ///
    /// Converts a Swift String to the token IDs that the model understands.
    /// The tokenizer is extracted from the GGUF model file (no separate
    /// tokenizer file needed).
    ///
    /// - Parameters:
    ///   - text: The text to tokenize (UTF-8)
    ///   - addBos: Whether to prepend the beginning-of-sequence token (default: false)
    ///
    /// - Returns: Array of Int32 token IDs, or empty array on failure
    ///
    /// - Note: For generation prompts, set `addBos: true` to add the BOS token.
    ///   The Gemma model expects BOS at the start of conversations.
    func tokenize(_ text: String, addBos: Bool = false) -> [Int32] {
        guard let vocab = vocab else { return [] }

        // Estimate max tokens needed (worst case: 1 byte = 1 token + BOS + margin)
        let utf8Count = text.utf8.count
        let maxTokens = utf8Count + (addBos ? 1 : 0) + 1

        // Allocate C buffer for token output
        let tokens = UnsafeMutablePointer<llama_token>.allocate(capacity: maxTokens)
        defer { tokens.deallocate() }

        // Call llama.cpp tokenizer
        let numTokens = llama_tokenize(
            vocab,
            text,
            Int32(utf8Count),
            tokens,
            Int32(maxTokens),
            addBos,
            true  // Parse special tokens like <start_of_turn>
        )

        guard numTokens > 0 else { return [] }

        // Copy C array to Swift array
        var result: [llama_token] = []
        for i in 0..<numTokens {
            result.append(tokens[Int(i)])
        }

        return result
    }

    /// Convert token IDs back to text (detokenization).
    ///
    /// Used during streaming generation to convert each token to its
    /// text representation as it's generated.
    ///
    /// - Parameter tokens: Array of token IDs to convert
    /// - Returns: UTF-8 string representation of the tokens
    ///
    /// - Note: Some tokens may not have clean UTF-8 representations
    ///   (partial characters). The streaming callback handles this gracefully.
    func detokenize(_ tokens: [Int32]) -> String {
        guard let vocab = vocab else { return "" }

        var result = ""

        for token in tokens {
            // Start with small buffer (most tokens are short)
            let initialSize = 32
            var buffer = UnsafeMutablePointer<Int8>.allocate(capacity: initialSize)
            buffer.initialize(repeating: 0, count: initialSize)
            defer { buffer.deallocate() }

            // Try to convert token to piece
            let len = llama_token_to_piece(
                vocab,
                token,
                buffer,
                Int32(initialSize),
                0,
                true  // Render special tokens
            )

            if len < 0 {
                // Negative length means buffer too small; |len| is required size
                let newSize = Int(-len)
                let newBuffer = UnsafeMutablePointer<Int8>.allocate(capacity: newSize)
                newBuffer.initialize(repeating: 0, count: newSize)
                defer { newBuffer.deallocate() }

                let newLen = llama_token_to_piece(
                    vocab,
                    token,
                    newBuffer,
                    Int32(newSize),
                    0,
                    true
                )

                if newLen > 0 {
                    // Convert C buffer to Swift String
                    let bufferPointer = UnsafeBufferPointer(start: newBuffer, count: Int(newLen))
                    if let str = String(bytes: bufferPointer.map { UInt8(bitPattern: $0) }, encoding: .utf8) {
                        result += str
                    }
                }
            } else if len > 0 {
                // Token fit in initial buffer
                let bufferPointer = UnsafeBufferPointer(start: buffer, count: Int(len))
                if let str = String(bytes: bufferPointer.map { UInt8(bitPattern: $0) }, encoding: .utf8) {
                    result += str
                }
            }
            // len == 0 means empty token (skip)
        }

        return result
    }

    // MARK: - Text Generation

    /// Generate text from a prompt using autoregressive decoding.
    ///
    /// This is the core inference method. It:
    /// 1. Tokenizes the prompt
    /// 2. Clears the KV cache
    /// 3. Processes prompt tokens (prefill)
    /// 4. Generates tokens one-by-one until EOS or maxTokens
    ///
    /// ## Streaming
    ///
    /// The `onToken` callback enables streaming output. Each token is
    /// detokenized and passed to the callback as it's generated. Return
    /// `false` from the callback to stop generation early.
    ///
    /// ```swift
    /// let output = try ctx.generate(prompt: "Translate: Hello") { token in
    ///     print(token, terminator: "")  // Stream to console
    ///     return true  // Continue generation
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - prompt: The input text prompt (will be tokenized with BOS token)
    ///   - maxTokens: Maximum tokens to generate (default: 256)
    ///   - onToken: Optional streaming callback, receives each token as text.
    ///     Return `true` to continue, `false` to stop early.
    ///
    /// - Returns: The complete generated text (all tokens concatenated)
    ///
    /// - Throws: `LlamaError.generationFailed` if model not loaded
    /// - Throws: `LlamaError.tokenizationFailed` if prompt tokenization fails
    /// - Throws: `LlamaError.generationFailed` if decode fails mid-generation
    ///
    /// - Note: This method is synchronous and may take seconds for long outputs.
    ///   Wrap in Task for async usage.
    func generate(
        prompt: String,
        maxTokens: Int = 256,
        onToken: ((String) -> Bool)? = nil
    ) throws -> String {
        guard let context = context, let vocab = vocab, let sampler = sampler else {
            throw LlamaError.generationFailed("Model not loaded")
        }

        // Tokenize prompt with BOS token
        let promptTokens = tokenize(prompt, addBos: true)
        guard !promptTokens.isEmpty else {
            throw LlamaError.tokenizationFailed
        }

        // Clear KV cache to start fresh (important for multiple generations)
        if let memory = llama_get_memory(context) {
            llama_memory_clear(memory, true)
        }

        // Create batch for prompt processing (prefill)
        var batch = llama_batch_init(Int32(promptTokens.count), 0, 1)
        defer { llama_batch_free(batch) }

        // Add all prompt tokens to batch
        for (i, token) in promptTokens.enumerated() {
            llama_batch_add(&batch, token, Int32(i), [0], false)
        }

        // Only need logits for the last token (to sample first generated token)
        batch.logits[Int(batch.n_tokens - 1)] = 1

        // Prefill: process all prompt tokens at once
        if llama_decode(context, batch) != 0 {
            throw LlamaError.generationFailed("Failed to decode prompt")
        }

        // Autoregressive generation loop
        var generatedTokens: [Int32] = []
        var generatedText = ""
        var currentPos = Int32(promptTokens.count)

        for _ in 0..<maxTokens {
            // Sample next token using configured sampler (greedy)
            let newToken = llama_sampler_sample(sampler, context, batch.n_tokens - 1)

            // Check for end-of-generation token
            if llama_vocab_is_eog(vocab, newToken) {
                break
            }

            generatedTokens.append(newToken)

            // Detokenize for streaming output
            let tokenText = detokenize([newToken])
            generatedText += tokenText

            // Call streaming callback if provided
            if let onToken = onToken {
                if !onToken(tokenText) {
                    break  // Callback requested early stop
                }
            }

            // Prepare batch for next token (single token decode)
            llama_batch_clear(&batch)
            llama_batch_add(&batch, newToken, currentPos, [0], true)

            // Decode single token (updates KV cache)
            if llama_decode(context, batch) != 0 {
                throw LlamaError.generationFailed("Failed to decode token at position \(currentPos)")
            }

            currentPos += 1
        }

        return generatedText
    }
}

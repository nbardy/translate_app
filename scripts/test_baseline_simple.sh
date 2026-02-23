#!/bin/bash
# Simple baseline test script for TranslateGemma GGUF

MODEL="${1:-models/gguf/translategemma-4b-q8_0.gguf}"
OUTPUT_DIR="docs"
mkdir -p "$OUTPUT_DIR"

echo "Testing model: $MODEL"
echo "========================================"

# Test translations - using simple prompts
declare -a TESTS=(
    "en|es|Hello, how are you?"
    "en|ja|Where is the train station?"
    "en|de|Good morning, I hope this email finds you well."
    "en|fr|That movie was amazing, honestly."
    "en|zh|Can I have the bill, please?"
    "en|it|It's raining cats and dogs outside."
    "en|pt|Thank you for your help."
    "en|ko|What time does the museum open?"
)

RESULTS_FILE="$OUTPUT_DIR/baseline_metrics.json"
echo "{" > "$RESULTS_FILE"
echo "  \"model\": \"$MODEL\"," >> "$RESULTS_FILE"
echo "  \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"," >> "$RESULTS_FILE"
echo "  \"translations\": [" >> "$RESULTS_FILE"

LANG_MAP="en:English,es:Spanish,ja:Japanese,de:German,fr:French,zh:Chinese,it:Italian,pt:Portuguese,ko:Korean,ar:Arabic"

get_lang_name() {
    echo "$LANG_MAP" | tr ',' '\n' | grep "^$1:" | cut -d: -f2
}

FIRST=1
for test in "${TESTS[@]}"; do
    IFS='|' read -r src_lang tgt_lang text <<< "$test"
    src_name=$(get_lang_name "$src_lang")
    tgt_name=$(get_lang_name "$tgt_lang")

    prompt="Translate from $src_name to $tgt_name: $text"

    echo ""
    echo "Testing: $prompt"

    # Run translation and capture timing
    START_TIME=$(python3 -c "import time; print(time.time())")

    OUTPUT=$(./vendor/llama.cpp/build/bin/llama-simple \
        -m "$MODEL" \
        -p "$prompt" \
        -n 50 \
        -ngl 99 \
        2>&1)

    END_TIME=$(python3 -c "import time; print(time.time())")

    # Extract metrics
    EVAL_TPS=$(echo "$OUTPUT" | grep "eval time" | grep -oE "[0-9]+\.[0-9]+ tokens per second" | head -1 | cut -d' ' -f1)
    PROMPT_TPS=$(echo "$OUTPUT" | grep "prompt eval time" | grep -oE "[0-9]+\.[0-9]+ tokens per second" | head -1 | cut -d' ' -f1)

    WALL_TIME=$(python3 -c "print(round($END_TIME - $START_TIME, 2))")

    echo "  Generation: ${EVAL_TPS:-N/A} t/s | Prompt: ${PROMPT_TPS:-N/A} t/s | Wall: ${WALL_TIME}s"

    # Add to JSON (with proper comma handling)
    if [ $FIRST -eq 0 ]; then
        echo "    ," >> "$RESULTS_FILE"
    fi
    FIRST=0

    cat >> "$RESULTS_FILE" << EOF
    {
      "source": "$text",
      "source_lang": "$src_lang",
      "target_lang": "$tgt_lang",
      "generation_tps": $EVAL_TPS,
      "prompt_tps": $PROMPT_TPS,
      "wall_time_sec": $WALL_TIME
    }
EOF
done

echo "  ]" >> "$RESULTS_FILE"
echo "}" >> "$RESULTS_FILE"

echo ""
echo "========================================"
echo "Results saved to: $RESULTS_FILE"

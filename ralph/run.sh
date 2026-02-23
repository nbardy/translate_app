#!/bin/bash -l

# Spec-Driven Autonomous Development Loop
# NOTE: Using -l (login shell) to ensure nvm/node paths are loaded
# Runs the agent 20 times to drive project forward

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
PROMPT_FILE="$SCRIPT_DIR/agent_drive.txt"

echo "🤖 Starting Autonomous Development Loop"
echo "📁 Project: $PROJECT_ROOT"
echo "📝 Prompt: $PROMPT_FILE"
echo "🔄 Running 20 iterations..."
echo ""

for i in {1..20}; do
  echo "╔════════════════════════════════════════════════╗"
  echo "║ Iteration $i/20"
  echo "╚════════════════════════════════════════════════╝"
  echo ""

  # Call Claude with the agent prompt
  # Using opus for best reasoning, dangerously-skip-permissions for automation
  claude -p \
    --model opus \
    --dangerously-skip-permissions \
    --verbose \
    <<< "$(cat "$PROMPT_FILE")"

  # Capture exit code
  EXIT_CODE=$?

  if [ $EXIT_CODE -ne 0 ]; then
    echo ""
    echo "⚠️  Iteration $i failed with exit code $EXIT_CODE"
    echo "Continuing to next iteration..."
  fi

  echo ""
  echo "✅ Iteration $i complete"
  echo ""

  # Small pause between iterations to avoid rate limits
  if [ $i -lt 20 ]; then
    sleep 2
  fi
done

echo "╔════════════════════════════════════════════════╗"
echo "║ ✨ All 20 iterations complete!"
echo "╚════════════════════════════════════════════════╝"
echo ""
echo "📊 Summary:"
echo "  - Check git log for commits: git log --oneline -20"
echo "  - Review completed work: ls -t todos/complete/ | head -5"
echo "  - Read learnings: ls -t agent_notes/ | head -5"
echo ""

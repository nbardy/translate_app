#!/bin/bash -l

# Ralph Agent Runner
# NOTE: Using -l (login shell) to ensure nvm/node paths are loaded
# Default: LARGE (Opus) - smarter, creates tasks
# --small: SMALL (Haiku) - faster, executes only
# --manual "prompt": Inject human direction at top of prompt
#
# Safe Quit: Press "q" to quit gracefully after current iteration
# Immediate Kill: Press Ctrl+C to terminate immediately
#
# ═══════════════════════════════════════════════════════════════════════════════
# LOGGING & MULTIPLEXING
# ═══════════════════════════════════════════════════════════════════════════════
#
# Output is multiplexed to BOTH terminal AND log file using `tee`:
#   { main_loop } 2>&1 | tee "$LOG_FILE"
#
# This allows:
#   1. Live viewing in the running terminal (with colors via ANSI codes)
#   2. Following from other terminals: tail -f ralph/logs/<timestamp>_<uuid>.log
#   3. Post-run analysis of what the agent did
#
# Log files are stored in ralph/logs/ with format: YYYYMMDD-HHMMSS_<uuid>.log
# The UUID (first 8 chars) lets you identify runs when multiple are active.
#
# IMPORTANT: Because stdout goes through `tee`, the keypress reader MUST read
# from /dev/tty explicitly (not stdin). Otherwise "q" keypresses get swallowed
# by the pipe. See read_keypresses() for implementation.
# ═══════════════════════════════════════════════════════════════════════════════

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BASE_PROMPT="$SCRIPT_DIR/agent_drive.txt"
PARSER="$SCRIPT_DIR/parse_stream.py"
LOGS_DIR="$SCRIPT_DIR/logs"

# Create logs directory
mkdir -p "$LOGS_DIR"

# Generate unique run ID and log file
RUN_ID=$(uuidgen | tr '[:upper:]' '[:lower:]' | cut -c1-8)
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
LOG_FILE="$LOGS_DIR/${TIMESTAMP}_${RUN_ID}.log"

# Quit flag file (unique per session)
QUIT_FLAG="/tmp/ralph_quit_$$"

# Agent termination flag file (created by parse_stream.py when agent outputs AGENT_TERMINATE)
TERMINATE_FLAG="/tmp/ralph_terminate_$$"

# Timing file (stores iteration durations for sparkline)
TIMING_FILE="/tmp/ralph_timing_$$"

# Cleanup function
cleanup() {
    rm -f "$QUIT_FLAG"
    rm -f "$TERMINATE_FLAG"
    rm -f "$TIMING_FILE"
    rm -f "/tmp/ralph_manual_$$"
    # Kill the background keypress reader if it exists
    if [ -n "$KEYPRESS_PID" ] && kill -0 "$KEYPRESS_PID" 2>/dev/null; then
        kill "$KEYPRESS_PID" 2>/dev/null
    fi
    # Restore terminal settings
    stty sane 2>/dev/null
}

# Show quit notification box
show_quit_box() {
    echo ""
    echo "  ┌─────────────────────────────────────────────────────┐"
    echo "  │                                                     │"
    echo "  │   \"q\" pressed - Will quit at end of iteration      │"
    echo "  │                                                     │"
    echo "  │   Use Ctrl+C to kill immediately                    │"
    echo "  │                                                     │"
    echo "  └─────────────────────────────────────────────────────┘"
    echo ""
}

# Generate sparkline from durations
# Usage: generate_sparkline "60 120 90 45 180"
generate_sparkline() {
    local durations="$1"
    local sparks="▁▂▃▄▅▆▇█"
    local min max

    # Find min and max
    min=$(echo "$durations" | tr ' ' '\n' | sort -n | head -1)
    max=$(echo "$durations" | tr ' ' '\n' | sort -n | tail -1)

    # Handle edge case where all values are the same
    if [ "$min" -eq "$max" ]; then
        for _ in $durations; do echo -n "▄"; done
        return
    fi

    local range=$((max - min))
    local result=""

    for dur in $durations; do
        local normalized=$(( (dur - min) * 7 / range ))
        result="${result}${sparks:$normalized:1}"
    done

    echo "$result"
}

# Format seconds to human readable
format_duration() {
    local seconds=$1
    if [ "$seconds" -ge 3600 ]; then
        printf "%dh %dm %ds" $((seconds/3600)) $((seconds%3600/60)) $((seconds%60))
    elif [ "$seconds" -ge 60 ]; then
        printf "%dm %ds" $((seconds/60)) $((seconds%60))
    else
        printf "%ds" "$seconds"
    fi
}

# Print completion summary
print_summary() {
    local iterations=$1
    local total_seconds=$2
    local exit_reason=$3  # "complete" | "quit" | "terminate"

    # Read iteration durations
    local durations=""
    local dur_list=""
    if [ -f "$TIMING_FILE" ]; then
        durations=$(cat "$TIMING_FILE" | tr '\n' ' ')
        dur_list=$(cat "$TIMING_FILE")
    fi

    # Calculate stats
    local avg_duration=0
    local min_duration=0
    local max_duration=0
    if [ -n "$dur_list" ] && [ "$iterations" -gt 0 ]; then
        avg_duration=$((total_seconds / iterations))
        min_duration=$(echo "$dur_list" | sort -n | head -1)
        max_duration=$(echo "$dur_list" | sort -n | tail -1)
    fi

    # Generate sparkline
    local sparkline=""
    if [ -n "$durations" ]; then
        sparkline=$(generate_sparkline "$durations")
    fi

    echo ""
    echo ""
    if [ "$exit_reason" = "terminate" ]; then
        echo "  ╔═══════════════════════════════════════════════════════════════╗"
        echo "  ║                                                               ║"
        echo "  ║   🎉✨  PROJECT COMPLETE  ✨🎉                                ║"
        echo "  ║                                                               ║"
        echo "  ║         ██████╗  ██████╗ ███╗   ██╗███████╗██╗                ║"
        echo "  ║         ██╔══██╗██╔═══██╗████╗  ██║██╔════╝██║                ║"
        echo "  ║         ██║  ██║██║   ██║██╔██╗ ██║█████╗  ██║                ║"
        echo "  ║         ██║  ██║██║   ██║██║╚██╗██║██╔══╝  ╚═╝                ║"
        echo "  ║         ██████╔╝╚██████╔╝██║ ╚████║███████╗██╗                ║"
        echo "  ║         ╚═════╝  ╚═════╝ ╚═╝  ╚═══╝╚══════╝╚═╝                ║"
        echo "  ║                                                               ║"
        echo "  ║   Agent signaled completion - all tasks finished!             ║"
        echo "  ║                                                               ║"
        echo "  ╚═══════════════════════════════════════════════════════════════╝"
    elif [ "$exit_reason" = "quit" ]; then
        echo "  ╔═══════════════════════════════════════════════════════════════╗"
        echo "  ║                                                               ║"
        echo "  ║   👋  GRACEFUL SHUTDOWN                                       ║"
        echo "  ║                                                               ║"
        echo "  ║   User requested stop - completed current iteration           ║"
        echo "  ║                                                               ║"
        echo "  ╚═══════════════════════════════════════════════════════════════╝"
    else
        echo "  ╔═══════════════════════════════════════════════════════════════╗"
        echo "  ║                                                               ║"
        echo "  ║   ✅  RUN COMPLETE                                            ║"
        echo "  ║                                                               ║"
        echo "  ║   All $iterations iterations finished                              ║"
        echo "  ║                                                               ║"
        echo "  ╚═══════════════════════════════════════════════════════════════╝"
    fi

    echo ""
    echo "  ┌─────────────────────────────────────────────────────────────────┐"
    echo "  │  📊 RUN STATISTICS                                              │"
    echo "  ├─────────────────────────────────────────────────────────────────┤"
    printf "  │  🆔 Run ID:        %-43s │\n" "$RUN_ID"
    printf "  │  🔄 Iterations:    %-43s │\n" "$iterations/20"
    printf "  │  ⏱️  Total Time:    %-43s │\n" "$(format_duration $total_seconds)"
    if [ "$iterations" -gt 0 ]; then
    printf "  │  📈 Avg/Iteration: %-43s │\n" "$(format_duration $avg_duration)"
    printf "  │  ⚡ Fastest:       %-43s │\n" "$(format_duration $min_duration)"
    printf "  │  🐢 Slowest:       %-43s │\n" "$(format_duration $max_duration)"
    fi
    echo "  ├─────────────────────────────────────────────────────────────────┤"
    if [ -n "$sparkline" ]; then
    printf "  │  📉 Timeline:      %-43s │\n" "$sparkline"
    echo "  │                    (each bar = one iteration's duration)       │"
    fi
    echo "  ├─────────────────────────────────────────────────────────────────┤"
    printf "  │  📝 Log File:                                                  │\n"
    printf "  │     %-60s │\n" "$LOG_FILE"
    echo "  │                                                                 │"
    echo "  │  📋 Review with:                                                │"
    echo "  │     cat $LOG_FILE | less -R               │"
    echo "  └─────────────────────────────────────────────────────────────────┘"
    echo ""
    echo "  🤖 Ralph out. ✌️"
    echo ""
}

# Background keypress reader
# NOTE: We read from /dev/tty explicitly because stdout is piped through `tee`.
# If we read from stdin, keypresses would go to the tee pipe instead of here.
# The quit box also outputs to /dev/tty so it appears on terminal immediately.
read_keypresses() {
    # Save current terminal settings
    old_stty=$(stty -g -F /dev/tty 2>/dev/null || stty -g 2>/dev/null)

    # Set terminal to raw mode (no echo, immediate char reading)
    stty -F /dev/tty raw -echo 2>/dev/null || stty raw -echo 2>/dev/null

    while true; do
        # Read a single character from terminal (not stdin which may be redirected)
        char=$(dd bs=1 count=1 < /dev/tty 2>/dev/null)

        if [ "$char" = "q" ] || [ "$char" = "Q" ]; then
            # Create quit flag file
            touch "$QUIT_FLAG"
            # Restore terminal temporarily to print message
            stty -F /dev/tty "$old_stty" 2>/dev/null || stty "$old_stty" 2>/dev/null
            show_quit_box > /dev/tty
            stty -F /dev/tty raw -echo 2>/dev/null || stty raw -echo 2>/dev/null
        fi

        # Exit if parent process is gone
        if ! kill -0 $$ 2>/dev/null; then
            break
        fi
    done

    # Restore terminal settings
    stty -F /dev/tty "$old_stty" 2>/dev/null || stty "$old_stty" 2>/dev/null
}

# Parse args
MANUAL_PROMPT=""
MANUAL_FILE=""
USE_SMALL=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --small)
            USE_SMALL=true
            shift
            ;;
        --manual)
            MANUAL_PROMPT="$2"
            shift 2
            ;;
        *)
            shift
            ;;
    esac
done

if [ "$USE_SMALL" = true ]; then
    ADDON="$SCRIPT_DIR/ralph_small.txt"
    MODEL="haiku"
    LABEL="⚡ SMALL (Haiku) - Faster, Executes Only"
    EMOJI="⚡"
    SLEEP_TIME=1
else
    ADDON="$SCRIPT_DIR/ralph_large.txt"
    MODEL="opus"
    LABEL="🧠 LARGE (Opus) - Smarter, Creates Tasks"
    EMOJI="🧠"
    SLEEP_TIME=2
fi

# Create manual prompt file if provided
if [ -n "$MANUAL_PROMPT" ]; then
    MANUAL_FILE="/tmp/ralph_manual_$$"
    cat > "$MANUAL_FILE" << EOF
!!! IMPORTANT - HUMAN DIRECTION !!!
═══════════════════════════════════════════════════════════════════════════════
The human has injected a special prompt. You are not completely self-directed.
Use this as your primary direction for this session:

$MANUAL_PROMPT

═══════════════════════════════════════════════════════════════════════════════

EOF
fi

# Cleanup on exit (any exit)
trap cleanup EXIT

# Kill entire process group on Ctrl+C (kills claude + parser + everything)
trap "trap - SIGINT; kill -KILL 0" SIGINT

# Remove any stale flags
rm -f "$QUIT_FLAG"
rm -f "$TERMINATE_FLAG"
rm -f "$TIMING_FILE"
touch "$TIMING_FILE"

# Start background keypress reader
read_keypresses &
KEYPRESS_PID=$!

# Track start time
START_TIME=$(date +%s)

# Run the main loop, tee output to log file
{
    echo ""
    echo "  $EMOJI ═══════════════════════════════════════════════════════════"
    echo "  $EMOJI   $LABEL"
    echo "  $EMOJI ═══════════════════════════════════════════════════════════"
    echo ""
    echo "  📁 Project: $PROJECT_ROOT"
    echo "  📝 Log:     $LOG_FILE"
    echo "  🆔 Run ID:  $RUN_ID"

    # Show manual prompt if provided
    if [ -n "$MANUAL_PROMPT" ]; then
        echo ""
        echo "  🎯 ┌─────────────────────────────────────────────────────┐"
        echo "  🎯 │  HUMAN DIRECTION ACTIVE                             │"
        echo "  🎯 ├─────────────────────────────────────────────────────┤"
        # Word wrap the manual prompt to fit in the box
        echo "$MANUAL_PROMPT" | fold -w 51 | while read -r line; do
            printf "  🎯 │  %-51s │\n" "$line"
        done
        echo "  🎯 └─────────────────────────────────────────────────────┘"
    fi

    echo ""
    echo "  ┌─────────────────────────────────────────────────────┐"
    echo "  │  Press \"q\" to quit gracefully after iteration      │"
    echo "  │  Press Ctrl+C to kill immediately                   │"
    echo "  │                                                     │"
    echo "  │  Follow from another terminal:                      │"
    echo "  │    tail -f $LOG_FILE  │"
    echo "  └─────────────────────────────────────────────────────┘"
    echo ""

    EXIT_REASON="complete"
    FINAL_ITERATION=0

    for i in {1..20}; do
      ITERATION_START=$(date +%s)

      echo "═══════════════════════════════════════════════════════════════════"
      echo "  $EMOJI Iteration $i/20"
      echo "═══════════════════════════════════════════════════════════════════"

      # Build prompt: manual (if any) + base + addon
      if [ -n "$MANUAL_FILE" ] && [ -f "$MANUAL_FILE" ]; then
          cat "$MANUAL_FILE" "$BASE_PROMPT" "$ADDON"
      else
          cat "$BASE_PROMPT" "$ADDON"
      fi | claude -p \
        --model $MODEL \
        --dangerously-skip-permissions \
        --verbose \
        --output-format stream-json \
        | python3 -u "$PARSER"

      # Record iteration duration
      ITERATION_END=$(date +%s)
      ITERATION_DURATION=$((ITERATION_END - ITERATION_START))
      echo "$ITERATION_DURATION" >> "$TIMING_FILE"

      FINAL_ITERATION=$i
      echo ""
      echo "  ⏱️  Iteration $i completed in $(format_duration $ITERATION_DURATION)"
      echo ""

      # Check for quit flag after each iteration
      if [ -f "$QUIT_FLAG" ]; then
        EXIT_REASON="quit"
        break
      fi

      # Check for agent termination signal (agent output DONE! <AGENT_TERMINATE>)
      if [ -f "$TERMINATE_FLAG" ]; then
        EXIT_REASON="terminate"
        break
      fi

      sleep $SLEEP_TIME
    done

    # Calculate total time
    END_TIME=$(date +%s)
    TOTAL_SECONDS=$((END_TIME - START_TIME))

    # Print summary
    print_summary "$FINAL_ITERATION" "$TOTAL_SECONDS" "$EXIT_REASON"

} 2>&1 | tee "$LOG_FILE"

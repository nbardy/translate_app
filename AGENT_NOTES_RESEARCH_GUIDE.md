# Agent Notes & Research Guide

Quick reference for using timestamped research notes to inform TODO execution.

## System Overview

```
agent_notes/                     TODOS/
├─ Research & Findings          ├─ pending/
├─ Benchmarks                   ├─ in_process/
├─ Design Decisions             └─ completed/
├─ Learnings & Patterns
└─ Analysis
    ↓                               ↓
    └──→ INFORM TODO CREATION ←──┘
         (Link research when creating task)
    ↓
    └──→ GUIDE EXECUTION
         (Reference during implementation)
```

## Quick Start

### 1. Check Existing Research (Before Creating a TODO)

```bash
# See what's already been researched
ls -lt agent_notes/ | head -10

# Search for specific topic
grep -r "ASR\|speech" agent_notes/

# Read a specific research file
cat agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md
```

### 2. Create a TODO with Research References

```markdown
# TODO: Implement Whisper ASR Integration

**Created**: 2026-01-16 18:00:00 UTC

## Related Research
- **Model Comparison**: See `agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md`
  - Recommends: Whisper V3 Turbo for multilingual
  - Benchmark: ~6-7% WER, 99+ languages
  - Size: ~809MB (distilled variant)

## Requirements
- [ ] Integrate Whisper V3 Turbo per research recommendations
- [ ] Follow quantization strategy from research note
- [ ] Validate performance matches benchmarks
```

### 3. Create a New Agent Note (During Research)

```bash
# Create timestamped research note
cat > agent_notes/$(date -u +%Y-%m-%d_%H-%M-%S)_my_topic_slug.md << 'EOF'
# Research: [Topic]

**Created**: 2026-01-16 18:45:00 UTC
**Topic**: [What this research covers]
**Status**: Complete / In Progress

## Key Findings
- Finding 1: [Details]
- Finding 2: [Details]

## Implications for Project
[How this affects current and future work]

## Recommendations
[What should be done based on findings]
EOF
```

## File Structure & Naming

### Format
```
YYYY-MM-DD_HH-MM-SS_descriptive_slug.md
└─────┬──────┬──────────────────────┘
      │      │
   Date    Time    Descriptive slug (kebab-case)
```

### Examples

| File | Purpose |
|------|---------|
| `2026-01-16_17-25-00_asr_translation_model_comparison.md` | Benchmarks comparing ASR & translation models |
| `2026-01-16_18-30-00_whisper_ios_quantization_findings.md` | Learnings from quantizing Whisper for iOS |
| `2026-01-16_19-45-00_CRITICAL_licensing_implications.md` | Decision-critical research with CRITICAL prefix |
| `2026-01-16_20-00-00_UPDATE_model_performance_analysis.md` | Updated findings that modify previous research |

### Why Timestamps?

✅ **Chronological ordering** — Oldest research first
✅ **Clear creation time** — Context for how current the info is
✅ **Evolution tracking** — See progression of research
✅ **Easy discovery** — `ls agent_notes/2026-01-16_*` shows day's research

## Common Research Topics

### Technology Evaluation
```markdown
# Research: [Technology] Evaluation

**Created**: YYYY-MM-DD HH:MM:SS UTC

## Candidates Compared
| Technology | Metric 1 | Metric 2 | Metric 3 |
|---|---|---|---|
| Option A | X | Y | Z |
| Option B | X | Y | Z |

## Winner & Rationale
[Which won and why]

## Implementation Notes
[Important details for using it]
```

### Benchmark Analysis
```markdown
# Research: [Model] Benchmarks

**Created**: YYYY-MM-DD HH:MM:SS UTC

## Metrics
- WER: X%
- Speed: Yms
- Size: ZGB

## Performance vs. Alternatives
[Comparison table]

## Recommendations
[When to use this model]
```

### Debugging & Learnings
```markdown
# Research: [Issue] Analysis

**Created**: YYYY-MM-DD HH:MM:SS UTC

## Problem
[What went wrong]

## Root Cause
[Why it happened]

## Solution
[What fixed it]

## Prevention
[How to avoid this in future]
```

### Design Decisions
```markdown
# Research: [Feature/Architecture] Design

**Created**: YYYY-MM-DD HH:MM:SS UTC

## Requirements
[What needs to be done]

## Options Considered
1. [Option A + pros/cons]
2. [Option B + pros/cons]
3. [Option C + pros/cons]

## Decision
[What was chosen and why]

## Tradeoffs
[What was sacrificed to make this choice]
```

## Research → TODO Workflow

### Phase 1: Initial Research (5-30 minutes)
```bash
# Create agent_notes during exploration
cat > agent_notes/$(date -u +%Y-%m-%d_%H-%M-%S)_initial_research.md << 'EOF'
# Research: [Topic]
**Status**: In Progress
[Research findings as you discover them]
EOF
```

### Phase 2: Complete & Summarize (5-10 minutes)
```bash
# Finalize research with clear findings
# Update Status: Complete
# Add Key Takeaways, Recommendations, Next Steps
```

### Phase 3: Create TODO (5 minutes)
```bash
# Create TODO that references the research
# Link to agent_notes
# Use research findings to inform requirements
# Include specific recommendations from research
```

### Phase 4: Execution (implementation time)
```bash
# During TODO execution, reference agent_notes
# Follow recommendations from research
# If discoveries differ from research, update agent_notes
```

### Phase 5: Post-Implementation (5 minutes)
```bash
# Create follow-up agent_notes if new insights discovered
# Document what differed from research
# Update agent_notes with actual performance data
```

## Examples from Current Project

### Example 1: Model Selection Research

**File**: `agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md`

**Contains**:
- Benchmarks for Whisper, Canary Qwen, Parakeet TDT
- Comparison table showing WER, speed, language coverage
- Recommendations for each use case
- Quantization strategy for iOS
- Links to model repositories

**Used in TODO**:
```markdown
# TODO: Integrate ASR on iOS

## Related Research
- See: `agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md`
- Recommendation: Use Whisper V3 Turbo based on benchmarks
- Expected performance: ~6-7% WER, 809MB quantized
- Quantization approach: Follow int8 strategy from research
```

### Example 2: Debugging Findings

**File**: `agent_notes/2026-01-16_21-37-00_pixel_dit_ultra_audit.md`

**Contains**:
- Issues found in PixelDiT training
- Root causes of failures
- Solutions applied
- Performance before/after
- Recommendations for future

**Used in TODO**:
```markdown
# TODO: Fix PixelDiT Training Pipeline

## Related Research
- See: `agent_notes/2026-01-16_21-37-00_pixel_dit_ultra_audit.md`
- Issue: Sampling strategy causing mode collapse
- Solution: Use fixed random seed strategy
- Expected improvement: 15% faster convergence
```

## Commands Reference

### List & Browse

```bash
# Show 20 most recent agent notes
ls -lt agent_notes/ | head -20

# Show notes from specific day
ls agent_notes/2026-01-16_*.md

# Count total notes
ls agent_notes/*.md | wc -l

# Show latest from specific topic
ls -lt agent_notes/*translation*.md | head -5
```

### Search & Filter

```bash
# Search for keyword across all notes
grep -r "benchmark" agent_notes/

# Find notes with specific prefix
grep -r "^# Research:" agent_notes/ | head -10

# Search case-insensitive
grep -ri "model comparison" agent_notes/

# Find notes with specific status
grep -r "Status.*Complete" agent_notes/
```

### Read & Reference

```bash
# Read a specific note
cat agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md

# Read last modified note
cat $(ls -t agent_notes/*.md | head -1)

# Show first 50 lines of a note
head -50 agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md

# Search within specific note
grep "Whisper" agent_notes/2026-01-16_17-25-00_asr_translation_model_comparison.md
```

### Create & Update

```bash
# Create new agent note with current time
touch "agent_notes/$(date -u +%Y-%m-%d_%H-%M-%S)_topic_slug.md"

# Create and open in editor
nano "agent_notes/$(date -u +%Y-%m-%d_%H-%M-%S)_topic_slug.md"

# Create with template content
cat > "agent_notes/$(date -u +%Y-%m-%d_%H-%M-%S)_topic_slug.md" << 'EOF'
# Research: [Topic]

**Created**: $(date -u "+%Y-%m-%d %H:%M:%S UTC")
**Topic**: [Description]
**Status**: In Progress

## Key Findings
EOF
```

## Integration with Claude Code Loop

### Phase 2: Analysis (Claude Code reading TODOs)

Claude Code reads TODO and finds:
```markdown
## Related Research
- See: `agent_notes/2026-01-16_17-25-00_model_comparison.md`
```

Claude Code then:
1. Reads the referenced agent_notes
2. Understands the research findings
3. Incorporates recommendations into execution plan
4. References research in appended Execution Plan

### Phase 3: Planning (Claude Code creating plan)

Claude Code appends to TODO:
```markdown
## Execution Plan
**Added**: 2026-01-16 17:20:00 UTC

### Analysis Summary
Based on research in `agent_notes/2026-01-16_17-25-00_model_comparison.md`:
- Selected model: Whisper V3 Turbo
- Rationale: 99+ languages, ~809MB quantized size
- Expected WER: 6-7%

### Implementation Steps
1. Follow quantization strategy from research note
2. [rest of plan]
```

## Best Practices

✅ **DO**:
- Always timestamp agent notes
- Include clear findings and recommendations
- Link agent_notes in TODOs
- Update research if findings evolve
- Reference sources and links
- Create comparison tables for evaluations
- Mark decision-critical research with CRITICAL_ prefix
- Use consistent markdown formatting

❌ **DON'T**:
- Put research in TODOs instead of agent_notes
- Create vague filenames without descriptive slug
- Skip timestamps
- Leave incomplete research (at least note it as "In Progress")
- Duplicate research without noting existing work
- Forget to link related agent_notes

## Status

✅ Agent notes system fully integrated
✅ Example research added: `2026-01-16_17-25-00_asr_translation_model_comparison.md`
✅ README created for agent_notes
✅ CLAUDE.md updated with agent_notes reference
✅ Ready for use with TODO loop

## Next Steps

1. Before creating any TODO, check agent_notes:
   ```bash
   grep -r "your_topic" agent_notes/
   ```

2. Reference relevant research in TODO:
   ```markdown
   ## Related Research
   - See: agent_notes/[filename]
   ```

3. Create new agent_notes when discovering important findings:
   ```bash
   cat > agent_notes/$(date -u +%Y-%m-%d_%H-%M-%S)_new_topic.md << 'EOF'
   ...
   EOF
   ```

---

**See Also**:
- `agent_notes/README.md` - Full documentation
- `TODOS/README.md` - TODO system documentation
- `CLAUDE.md` - Project instructions

# In-Process TODOs

This directory contains tasks that Claude Code is currently working on.

## Lifecycle

TODOs flow through this state when being actively executed:
1. **pending/** → **in_process/** (when Claude Code picks it up)
2. **in_process/** → **completed/** (when finished)

## File Format

Each in-process TODO preserves its creation timestamp:
```
TODOS/in_process/2026-01-16_17-15-30_translate_app_ios_research.md
```

As Claude Code works on the TODO, it **appends** planning and execution notes to the file.

## Content Added During Processing

As Claude Code executes the TODO, it adds these sections:

### 1. Execution Plan (appended with timestamp)
```markdown
## Execution Plan
**Added**: 2026-01-16 17:20:00 UTC

### Analysis Phase
- Read relevant code files
- Understand current implementation
- Identify blockers or dependencies

### Implementation Steps
1. Step 1 with specific actions
2. Step 2 with specific actions
...

### Testing & Validation
- How to verify the work is complete
- Edge cases to test
```

### 2. Progress Notes (updated as work proceeds)
```markdown
## Progress
**Started**: 2026-01-16 17:20:15 UTC

- [x] Read code files X, Y, Z
- [x] Identified blockers A, B
- [ ] Implementing feature 1
- [ ] Testing implementation
```

### 3. Completion Summary (before moving to completed/)
```markdown
## Completion Summary
**Started**: 2026-01-16 17:20:15 UTC
**Completed**: 2026-01-16 18:45:30 UTC
**Duration**: ~1 hour 25 minutes

### What Was Done
- Completed all requirements
- References to commits/PRs

### Learnings
- Key insights
- Recommendations for future
```

## When to Move to Completed

Move the TODO to `completed/` when:
1. All requirements are met ✓
2. Work has been tested/verified ✓
3. Completion summary has been added ✓
4. Code changes are committed ✓

```bash
mv TODOS/in_process/2026-01-16_17-15-30_task.md TODOS/completed/2026-01-16_17-15-30_task.md
```

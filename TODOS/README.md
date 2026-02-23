# TODOS System - Overview

This directory manages all project tasks using an automated workflow system.

## Directory Structure

```
TODOS/
├── README.md                 # This file
├── pending/                  # Tasks ready to be started
│   ├── README.md
│   └── 2026-01-16_17-15-30_*.md  (with timestamp prefix)
├── in_process/              # Tasks currently being executed
│   ├── README.md
│   └── 2026-01-16_17-15-30_*.md  (with timestamp prefix)
└── completed/               # Finished tasks with notes & learnings
    ├── README.md
    └── 2026-01-16_17-15-30_*.md  (with timestamp prefix)
```

## Quick Reference

### Task Lifecycle

```
User creates TODO
        ↓
pending/ (awaiting execution)
        ↓
Claude picks it up → moves to in_process/
        ↓
Claude reads TODO file and related code
        ↓
Claude appends Execution Plan with timestamp
        ↓
Claude executes implementation
        ↓
Claude appends Progress updates + Completion Summary
        ↓
Claude moves to completed/
        ↓
User reviews learnings and patterns
```

### Task Naming Convention

All files use timestamp prefix: `YYYY-MM-DD_HH-MM-SS_descriptive_slug.md`

Examples:
- `2026-01-16_17-15-30_translate_app_ios_research.md`
- `2026-01-16_09-45-22_mae_model_optimization.md`
- `2026-01-15_14-20-10_dataset_preprocessing.md`

This enables:
- Chronological ordering (oldest first)
- Clear creation time
- Easy identification of when work was started

### Common Operations

**View pending TODOs (oldest first):**
```bash
ls -lt TODOS/pending/ | tail -n +2 | sort -k9
```

**View currently in-process work:**
```bash
ls -la TODOS/in_process/
```

**View completed TODOs:**
```bash
ls -la TODOS/completed/
```

**Search for a specific TODO:**
```bash
grep -r "search term" TODOS/pending/
grep -r "search term" TODOS/in_process/
grep -r "search term" TODOS/completed/
```

## For Users: Creating TODOs

1. **Create new file** in `TODOS/pending/` with format: `YYYY-MM-DD_HH-MM-SS_slug.md`
2. **Use this template:**
   ```markdown
   # TODO: [Task Name]

   **Created**: YYYY-MM-DD HH:MM:SS UTC
   **Status**: Pending / In Progress
   **Priority**: High / Medium / Low

   ## Description
   What needs to be done and why.

   ## Requirements
   - [ ] Specific requirement 1
   - [ ] Specific requirement 2
   - [ ] Specific requirement 3

   ## Implementation Notes
   - Key files involved
   - Expected challenges
   - Dependencies

   ## Resources & References
   - Links to docs
   - Related files
   - Relevant research

   ## Completion Criteria
   - How to know it's done
   - What to test/verify
   ```

3. **Claude Code picks it up** in the next loop cycle
4. **Review in completed/** to see what was accomplished

## For Claude Code: Processing TODOs

The automated loop follows these phases:

### Phase 1: Discovery
- Check `TODOS/pending/`
- Select oldest TODO by timestamp
- Move to `TODOS/in_process/`

### Phase 2: Analysis
- Read TODO file completely
- Extract requirements and implementation notes
- Read all related code files mentioned
- Analyze current state

### Phase 3: Planning
- Create detailed execution plan
- **Append to TODO file:**
  ```markdown
  ## Execution Plan
  **Added**: [timestamp] UTC
  **Executor**: Claude Code Loop

  ### Analysis Summary
  [findings from code review]

  ### Step-by-Step Implementation
  1. Action 1
  2. Action 2
  ...
  ```

### Phase 4: Execution
- Implement according to plan
- **Update progress in TODO:**
  ```markdown
  ## Progress
  **Started**: [timestamp] UTC

  - [x] Step 1 complete
  - [x] Step 2 complete
  - [ ] Step 3 in progress
  ```
- Make code changes and commit
- Test against completion criteria

### Phase 5: Completion
- **Append completion summary:**
  ```markdown
  ## Completion Summary
  **Started**: [timestamp]
  **Completed**: [timestamp]
  **Duration**: X hours Y minutes

  ### Accomplished
  - ✅ Requirement 1
  - ✅ Requirement 2
  - Commits: abc1234, def5678

  ### Learnings
  - Key insights
  - Patterns discovered
  - Recommendations
  ```
- Move from `in_process/` to `completed/`
- Return to Phase 1 for next TODO

## Best Practices

**For Writing Good TODOs:**
- ✅ Be specific and measurable
- ✅ Include file paths to relevant code
- ✅ Keep scope to 1-2 hours of work
- ✅ Link dependencies on other TODOs
- ✅ Specify validation/testing approach

**For the Loop:**
- ✅ Append new sections (don't overwrite originals)
- ✅ Always include timestamps with UTC timezone
- ✅ Make atomic commits with TODO reference
- ✅ Document learnings for future patterns
- ✅ Handle errors gracefully

## Configuration

Loop runs with these parameters:

```bash
claude run loop-todos \
  --batch-size 3              # Process 3 TODOs per session
  --stop-on-error false       # Skip failed TODOs
  --min-batch-size 1          # Process at least 1 TODO
```

Options:
- `--batch-size 0` = infinite (process until pending/ empty)
- `--batch-size N` = process N TODOs per session
- `--stop-on-error true` = halt on first error
- `--stop-on-error false` = skip errors and continue

## Troubleshooting

**TODO stuck in in_process/**
- Manually move back to pending/: `mv in_process/X pending/X`
- User can review what went wrong
- Loop will retry when resuming

**Loop not picking up new TODOs**
- Verify files are in `TODOS/pending/`
- Check timestamp format: `YYYY-MM-DD_HH-MM-SS_slug.md`
- Review loop logs for errors

**Need to prioritize a TODO**
- Move it to top by removing creation time (move before others)
- Or manually add to in_process/ to process immediately next

## See Also

- `CLAUDE.md` - Full documentation of TODO system and loop details
- `pending/README.md` - Details about pending TODOs
- `in_process/README.md` - Details about processing workflow
- `completed/README.md` - Historical reference and learnings

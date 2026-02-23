# Project Configuration & Autonomous Development

This project uses **spec-driven autonomous development**. The agent loop reads plans and decides what to build.

---

## Xcode Development Tools

**CRITICAL: Never manually edit `.pbxproj` files. Use the tools.**

### Quick Commands

```bash
# Fast build check (lint + simulator build)
swift run --package-path xcode_tools xcode_tools smart-build

# Device build (checks signing/provisioning)
swift run --package-path xcode_tools xcode_tools device-build

# Run tests
swift run --package-path xcode_tools xcode_tools run-tests

# List all Swift files
swift run --package-path xcode_tools xcode_tools list-files

# Add file to project (safe .pbxproj editing)
swift run --package-path xcode_tools xcode_tools add-file TranslationApp/NewFile.swift

# Remove file from project
swift run --package-path xcode_tools xcode_tools remove-file OldFile.swift
```

### Development Workflow

1. **Before committing**: Run `smart-build` to verify it compiles
2. **Adding files**: Use `add-file`, never edit .xcodeproj manually
3. **Testing**: Use `run-tests` for automated test runs
4. **Device testing**: Use `device-build` first to catch signing issues

### Build Logs

All build output saved to `TranslationApp/build_logs/`:
- `sim_build.log` - Simulator build output
- `device_build.log` - Device build output
- `test_results.log` - Test results

---

## Quick Start

**Run the autonomous loop:**
```bash
cd ralph/
./run_color.sh          # Large (Opus) - smarter, creates tasks
./run_color.sh --small  # Small (Haiku) - faster, executes only
```

This runs 20 iterations of the agent driving the project forward. The agent reads:
- `ENGINEERING_PLAN.md` (what we're building)
- `MASTER_DESIGN.md` (how we're building it)
- `todos/` (tasks to execute)
- `agent_notes/` (learnings from past work)

And decides each iteration whether to: **Execute TODOs** → **Update Plans** → **Write New TODOs**

---

## Agent Drive Prompt

Location: `ralph/agent_drive.txt`

The main prompt that orchestrates the loop. It contains:
- Decision logic (which task to do)
- TODO execution instructions
- Plan update guidelines
- New TODO creation patterns

Read this to understand how the agent thinks.

---

## Agent Notes System

**Purpose:** Record learnings, research, failures, and documentation from the agent's work.

**Directory:** `agent_notes/`

**File Naming Convention:**
```
[note-name]-[YYYYMMDD-HHMMSS].md
Example: authentication-research-20250116-143022.md
Example: database-setup-failure-20250116-144500.md
```

**What Goes in Agent Notes:**

These notes are NOT part of task tracking—they're the agent's working memory and documentation:

- **Learnings:** What we discovered about the codebase, patterns, libraries, best practices
- **Research:** Investigation results, options explored, why we chose one approach over another
- **Failures:** What didn't work, why it failed, what we tried instead
- **Documentation:** How things work, edge cases found, gotchas to remember
- **Decisions:** Why we made certain architectural or implementation choices
- **Experiments:** Things we tried, results, conclusions
- **Context:** Connections between different parts of the system we learned about

**Note File Template:**

```markdown
# [Note Title]

**Created:** YYYYMMDD-HHMMSS
**Topic:** [research | learning | failure | documentation | decision | experiment]
**Related Task:** [TICKET-NUMBER if applicable, else "None"]

## What We Did
[What we tried, researched, or tested]

## What We Found
[Results, discoveries, outcomes]

## What Was Hard
[Challenges, blockers, confusion points]

## What We Think
[Conclusions, implications, next steps]

## References
[Links to files, functions, resources we looked at]
```

**When to Write Agent Notes:**

- During task execution when discovering something important
- After debugging to document the root cause and solution
- When researching multiple approaches to a problem
- When learning how a part of the system works
- When hitting an unexpected limitation or constraint
- When making a decision that affects future work

**Reading Agent Notes:**

Before starting a task, check `agent_notes/` for relevant notes from previous work. They provide context and help avoid repeating research.

---

## Task Management System

See `prompt.md` for the main agent loop workflow.

**File Structure:**
```
todos/
├── ready/       # New tasks waiting to be picked up
├── pending/     # Tasks being worked on (with plan)
└── complete/    # Finished tasks (with test results)
```

**Task File Naming:**
```
[TICKET-NUMBER]-[ticket-name]-[YYYYMMDD-HHMMSS].md
```

Each task file includes:
- Description of what needs to be done
- Plan for execution
- Execution log of steps taken
- Test results proving completion
- Notes about issues or learnings

# TODO Loop Implementation Guide

This document explains how Claude Code implements the automated TODO processing loop.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    Claude Code TODO Loop                     │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Phase 1: Discovery → Phase 2: Analysis → Phase 3: Planning │
│                                                              │
│  Phase 4: Execution → Phase 5: Completion → [Loop]          │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

## Pseudocode: Loop Implementation

```python
def todo_processing_loop(batch_size=3, stop_on_error=False):
    """Main loop that processes pending TODOs."""
    processed_count = 0

    while processed_count < batch_size or batch_size == 0:
        # Phase 1: Discovery
        pending_todo = get_oldest_pending_todo()
        if not pending_todo:
            print("✅ All TODOs completed!")
            break

        todo_name = pending_todo.filename
        todo_path = f"TODOS/pending/{todo_name}"

        try:
            # Move to in_process
            move_file(todo_path, f"TODOS/in_process/{todo_name}")

            # Phase 2: Analysis
            todo_content = read_file(f"TODOS/in_process/{todo_name}")
            requirements = extract_requirements(todo_content)
            related_files = extract_file_paths(todo_content)

            print(f"📋 Processing: {todo_name}")
            print(f"   Requirements: {len(requirements)} items")
            print(f"   Related files: {len(related_files)}")

            # Phase 3: Planning
            analysis_notes = analyze_code_files(related_files)
            execution_plan = create_execution_plan(
                requirements,
                analysis_notes
            )

            # Append plan to TODO file
            append_to_todo(
                f"TODOS/in_process/{todo_name}",
                f"## Execution Plan\n**Added**: {now_utc()}\n" +
                execution_plan
            )

            print(f"📝 Execution plan created at {now_utc()}")

            # Phase 4: Execution
            append_progress_header(f"TODOS/in_process/{todo_name}")

            for step in execution_plan.steps:
                print(f"   ⚙️  {step.description}")

                # Execute step
                result = execute_step(step)

                # Update progress
                update_progress(
                    f"TODOS/in_process/{todo_name}",
                    f"- [x] {step.description}"
                )

                if not result.success and stop_on_error:
                    raise Exception(f"Step failed: {step}")

            # Test against completion criteria
            if not validate_completion(requirements):
                raise Exception("Completion criteria not met")

            print(f"✅ All requirements validated")

            # Phase 5: Completion
            completion_summary = create_completion_summary(
                started_at=plan_time,
                completed_at=now_utc(),
                learnings=extract_learnings(todo_content),
                commits=get_recent_commits()
            )

            append_to_todo(
                f"TODOS/in_process/{todo_name}",
                completion_summary
            )

            # Move to completed
            move_file(
                f"TODOS/in_process/{todo_name}",
                f"TODOS/completed/{todo_name}"
            )

            print(f"🎉 Completed: {todo_name}\n")
            processed_count += 1

        except Exception as error:
            if stop_on_error:
                # Move back to pending and halt
                move_file(
                    f"TODOS/in_process/{todo_name}",
                    f"TODOS/pending/{todo_name}"
                )
                print(f"❌ Error (halting): {error}\n")
                raise
            else:
                # Move back to pending and continue
                move_file(
                    f"TODOS/in_process/{todo_name}",
                    f"TODOS/pending/{todo_name}"
                )
                print(f"⚠️  Skipped (error): {error}\n")
                processed_count += 1
```

## Detailed Phase Implementations

### Phase 1: Discovery

**Input**: Filesystem state
**Output**: Selected TODO filename

```python
def get_oldest_pending_todo():
    """Find oldest pending TODO by creation timestamp."""
    pending_files = list_directory("TODOS/pending/")

    # Filter markdown files
    todo_files = [f for f in pending_files if f.endswith(".md") and f != "README.md"]

    if not todo_files:
        return None

    # Extract timestamps and sort
    # Format: YYYY-MM-DD_HH-MM-SS_slug.md
    sorted_todos = sorted(todo_files)  # Lexicographic sort works for ISO format

    return sorted_todos[0]  # Return oldest (first created)
```

### Phase 2: Analysis

**Input**: TODO file content + related code files
**Output**: Extracted requirements, analysis notes

```python
def analyze_code_files(file_paths):
    """Read and analyze all related code files."""
    analysis = {
        "files_analyzed": [],
        "code_structure": {},
        "findings": []
    }

    for path in file_paths:
        try:
            content = read_file(path)
            analysis["files_analyzed"].append(path)

            # Extract relevant info
            structure = analyze_code_structure(content)
            analysis["code_structure"][path] = structure

            # Find relevant patterns
            findings = identify_patterns(content)
            analysis["findings"].extend(findings)

        except FileNotFoundError:
            analysis["findings"].append(f"⚠️  File not found: {path}")

    return analysis
```

### Phase 3: Planning

**Input**: Requirements, analysis notes, context
**Output**: Detailed execution plan with steps

```python
def create_execution_plan(requirements, analysis):
    """Create detailed step-by-step plan."""
    plan = f"""
## Execution Plan
**Added**: {now_utc()} UTC
**Executor**: Claude Code Loop

### Analysis Summary
- Files analyzed: {len(analysis['files_analyzed'])}
- Key findings: {summarize(analysis['findings'])}
- Code structure: {describe_structure(analysis['code_structure'])}

### Step-by-Step Implementation
"""

    # For each requirement, create specific steps
    for i, req in enumerate(requirements, 1):
        plan += f"""
{i}. {req.description}
   - Implementation: [specific actions]
   - Files to modify: {", ".join(req.related_files)}
   - Testing: [how to verify]
"""

    plan += """
### Validation Strategy
- All requirements completed
- Code changes tested
- No regressions introduced
"""

    return plan
```

### Phase 4: Execution

**Input**: Execution plan
**Output**: Implemented changes, committed to git

```python
def execute_step(step):
    """Execute a single implementation step."""
    print(f"⚙️  Executing: {step.description}")

    start_time = now()

    try:
        # Read existing files
        files_to_modify = {}
        for file_path in step.files:
            try:
                files_to_modify[file_path] = read_file(file_path)
            except FileNotFoundError:
                files_to_modify[file_path] = ""  # New file

        # Implement the change
        modified_files = step.implement(files_to_modify)

        # Write changes
        for file_path, content in modified_files.items():
            write_file(file_path, content)

        # Test the change
        if not step.validate():
            raise Exception(f"Validation failed for {step.description}")

        # Commit the change
        commit_hash = git_commit(
            message=f"[TODO {step.todo_id}] {step.description}"
        )

        duration = now() - start_time

        return Result(
            success=True,
            message=f"Completed in {duration}",
            commit=commit_hash
        )

    except Exception as e:
        return Result(
            success=False,
            message=str(e),
            commit=None
        )
```

### Phase 5: Completion

**Input**: Started timestamp, completed timestamp, commits
**Output**: Completion summary appended to TODO

```python
def create_completion_summary(started_at, completed_at, learnings, commits):
    """Create final summary to append to TODO."""
    duration_minutes = (completed_at - started_at).total_seconds() / 60
    duration_hours = int(duration_minutes // 60)
    duration_mins = int(duration_minutes % 60)

    summary = f"""
## Completion Summary
**Started**: {started_at} UTC
**Completed**: {completed_at} UTC
**Duration**: {duration_hours}h {duration_mins}m

### What Was Accomplished
- ✅ All requirements completed
- Git commits: {", ".join(commits[:5])}

### Key Learnings
{format_learnings(learnings)}

### Recommendations for Future
- Consider similar approaches for [related areas]
- Watch out for [edge cases found]
- Document [patterns discovered]
"""

    return summary
```

## User Interaction Points

### Starting the Loop

**Option 1: Automatic continuous mode**
```bash
claude code <<< "start todo loop with batch-size 0"
```
Claude Code will:
1. Check `TODOS/pending/` every 30 seconds
2. Process oldest TODO
3. Append plan, execute, and mark complete
4. Loop until all pending TODOs processed

**Option 2: Single TODO processing**
```bash
claude code <<< "pick up the next pending TODO and execute it"
```
Claude Code will:
1. Find oldest pending TODO
2. Process through all 5 phases
3. Move to completed/
4. Wait for next command

**Option 3: Batch processing**
```bash
claude code <<< "process the next 3 pending TODOs"
```
Claude Code will process 3 TODOs and stop

### User Reviews Progress

User can check status at any time:

```bash
# See what's currently being worked on
cat TODOS/in_process/2026-01-16_17-15-30_*.md | head -100

# See execution plan that was created
grep -A 20 "## Execution Plan" TODOS/in_process/*/

# See recent completions and learnings
cat TODOS/completed/2026-01-16_*/  | grep -A 10 "## Completion Summary"
```

### User Pauses/Resumes

**To pause**:
```bash
# Move in-process TODO back to pending
mv TODOS/in_process/2026-01-16_17-15-30_*.md TODOS/pending/
```

**To resume**:
```bash
# User can invoke loop again, or Claude Code resumes on next activation
```

## Error Handling Strategy

### Recoverable Errors

File read errors, missing code files:
- Log the error
- If `--stop-on-error false`: Move TODO back to pending and continue
- If `--stop-on-error true`: Move TODO back to pending and halt

Implementation errors:
- Roll back any partial changes (git reset)
- Move TODO back to pending with error notes appended
- Continue or halt based on config

### Critical Errors

- Halt immediately and report to user
- Keep TODO in in_process/ for manual review
- Include full error trace in logs

## Performance Characteristics

| Phase | Typical Time |
|-------|-------------|
| Discovery | < 1s |
| Analysis | 1-5s (depends on code volume) |
| Planning | 5-15s |
| Execution | 1-30 min (depends on complexity) |
| Completion | 5-10s |
| **Total per TODO** | **2-45 min** |

For a batch of 3 TODOs: expect 6-135 minutes depending on complexity.

## Logging & Observability

Claude Code logs to `TODOS/.logs/todo_loop.log`:

```
[2026-01-16 17:15:30] Starting TODO loop (batch_size=3)
[2026-01-16 17:15:31] 📋 Picked up: 2026-01-16_17-15-30_translate_app_ios_research.md
[2026-01-16 17:15:45] 📝 Analysis complete (5 files analyzed)
[2026-01-16 17:16:00] 📝 Execution plan created
[2026-01-16 17:16:15] ⚙️  Starting phase 4 execution...
[2026-01-16 17:16:20] ⚙️  Step 1: Create directory structure
[2026-01-16 17:16:22] ✅ Step 1 validated
[2026-01-16 17:16:30] ⚙️  Step 2: Write documentation
...
[2026-01-16 17:45:30] ✅ Completed (30 minutes)
[2026-01-16 17:45:31] 📋 Picked up: 2026-01-16_09-45-22_*.md
...
```

## Integration Points

### Git Integration
- Every step produces one or more commits
- Commit messages include TODO reference
- User can review `git log --grep="TODO"` to see loop activity

### Code Analysis
- Claude Code reads source files to understand implementation
- Identifies code patterns for writing consistent changes
- Follows existing code style and conventions

### TODO File Updates
- Append-only pattern: never overwrite existing content
- Timestamps on every addition for audit trail
- Markdown formatting preserved for easy reading

## Future Enhancements

1. **Parallel Processing**: Process multiple TODOs simultaneously
2. **Smart Batching**: Group related TODOs to share context
3. **Dependency Resolution**: Process TODOs in dependency order
4. **Learning Feedback**: Use completed learnings to improve future TODOs
5. **Performance Tracking**: Track time per TODO to improve estimates
6. **Quality Metrics**: Track completion rate, error rate, duration variance

## See Also

- `TODOS/README.md` - System overview
- `CLAUDE.md` section "Claude Code TODO Processing Loop" - Full documentation
- `TODOS/in_process/README.md` - Details about what happens during processing

# Agent Loop - Main Prompt

## How This Works

This file drives the main agent loop for automated task execution. The agent follows this workflow:

### 1. Read Ready Tasks
- Check `todos/ready/` for markdown files
- Pick the oldest task (by creation date in filename)
- File format: `[TICKET-NUMBER]-[ticket-name]-[YYYYMMDD-HHMMSS].md`

### 2. Create Plan & Move to Pending
- Create a comprehensive plan for the task
- Write the plan into the task file
- Move file from `todos/ready/` → `todos/pending/`

### 3. Execute Task
- Follow the plan
- Document all steps taken
- Update the task file with progress

### 4. Test & Verify
- Run tests to confirm completion
- Document test results
- Record any issues found

### 5. Complete & Archive
- Move file from `todos/pending/` → `todos/complete/`
- Add final test results and confirmation
- Keep as record of completed work

---

## Task File Structure

Each markdown file should contain:

```markdown
# [TICKET-NUMBER]: [Task Name]

**Created:** YYYYMMDD-HHMMSS
**Status:** ready | pending | complete
**Priority:** high | medium | low

## Description
[What needs to be done]

## Plan
[Step-by-step plan - added when moving to pending]

## Execution Log
[Steps taken during execution]

## Test Results
[Test commands run and results - added before completion]

## Notes
[Any learnings or issues encountered]
```

---

## Agent Instructions

1. **Start Loop:** Read this file and check `todos/ready/`
2. **Pick Task:** Get oldest task by filename timestamp
3. **Read Task:** Parse the markdown file
4. **Plan:** Write comprehensive execution plan
5. **Update Status:** Move to pending, mark status as "pending"
6. **Execute:** Follow plan, document in execution log
7. **Test:** Run tests, document results
8. **Complete:** Move to complete, update status and test results
9. **Loop:** Go back to step 1 or exit if no ready tasks

---

## Current Status

Waiting for first task in `todos/ready/`...

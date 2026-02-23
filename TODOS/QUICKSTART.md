# TODO System Quick Start

Get started using the automated TODO processing system in 5 minutes.

## 1. Creating Your First TODO

**Step 1: Get the current timestamp**
```bash
date -u "+%Y-%m-%d_%H-%M-%S"
# Output: 2026-01-16_17-15-30
```

**Step 2: Create the file in pending/**
```bash
cat > TODOS/pending/2026-01-16_17-15-30_my_task_name.md << 'EOF'
# TODO: My Task Name

**Created**: 2026-01-16 17:15:30 UTC
**Status**: Pending
**Priority**: High

## Description
What I need to be done and why it matters.

## Requirements
- [ ] First requirement
- [ ] Second requirement
- [ ] Third requirement

## Implementation Notes
- Key files to modify: src/main.py, src/utils.py
- Dependencies: Must run after other_task
- Challenges: May need to handle edge case X

## Resources & References
- Link to documentation
- Link to related code
- Research file: agent_notes.md

## Completion Criteria
- All requirements done
- Code passes validation
- Tests pass
EOF
```

**Step 3: Verify it's created**
```bash
ls -la TODOS/pending/ | grep my_task
```

## 2. Understanding the Task States

Your TODO moves through these states:

```
pending/        → Claude picks it up
    ↓
in_process/     → Claude works on it, appends notes
    ↓
completed/      → Finished with summary of learnings
```

You can check the current state:
```bash
# What's waiting?
ls TODOS/pending/

# What's being worked on?
ls TODOS/in_process/

# What's been done?
ls TODOS/completed/
```

## 3. Starting the Loop

### Option A: Process single TODO manually
```bash
# Tell Claude Code to pick the next one and do it
"Pick up the oldest pending TODO and execute it"
```

### Option B: Process multiple TODOs in batch
```bash
# Process up to 3 TODOs
"Process the next 3 pending TODOs"
```

### Option C: Run continuous loop
```bash
# Keep processing until no pending TODOs left
"Start the TODO loop and process all pending tasks"
```

## 4. Monitoring Progress

### Watch in real-time
```bash
# See what Claude is working on right now
cat TODOS/in_process/*/

# Specifically see the execution plan
grep -A 50 "## Execution Plan" TODOS/in_process/*/
```

### Check completed work
```bash
# See the most recent completion
ls -t TODOS/completed/ | head -1 | xargs -I {} cat TODOS/completed/{}

# See completion summaries
grep -A 10 "## Completion Summary" TODOS/completed/*/
```

### Search for specific work
```bash
# Find TODOs about translation app
grep -r "translation" TODOS/

# Find TODOs from a specific date
ls TODOS/*/2026-01-16*
```

## 5. Examples

### Example 1: Simple Task

```markdown
# TODO: Fix typo in README

**Created**: 2026-01-16 18:30:00 UTC
**Status**: Pending
**Priority**: Low

## Description
Fix typo in main README.md where "th" should be "the"

## Requirements
- [ ] Find all instances of typo in README
- [ ] Fix them

## Completion Criteria
- README is corrected
- No other changes made
```

**Result after completion:**
```markdown
[... original content ...]

## Execution Plan
**Added**: 2026-01-16 18:32:00 UTC

### Analysis
- Found 2 instances of typo

### Steps
1. Fix typo on line 42
2. Fix typo on line 157

## Progress
**Started**: 2026-01-16 18:32:15 UTC

- [x] Found typos
- [x] Fixed typos
- [x] Verified changes

## Completion Summary
**Started**: 2026-01-16 18:32:15 UTC
**Completed**: 2026-01-16 18:33:45 UTC
**Duration**: 1m 30s

### What Was Accomplished
- ✅ Fixed 2 typo instances
- Commit: abc1234

### Key Learnings
- Fast task as expected
```

### Example 2: Implementation Task

```markdown
# TODO: Add validation to user input

**Created**: 2026-01-16 19:00:00 UTC
**Status**: Pending
**Priority**: High

## Description
Add email validation to the user registration form. Currently accepts any string.

## Requirements
- [ ] Add email format validation
- [ ] Show error message for invalid emails
- [ ] Add tests for validation
- [ ] Update documentation

## Implementation Notes
- Key files: src/forms.py, tests/test_forms.py, docs/API.md
- Use regex or email_validator library
- Current test coverage: 85%
- Related: User feedback ticket #123

## Resources & References
- Email validation library: https://pypi.org/project/email-validator/
- User feedback: ticket #123
- Current code: src/forms.py:45-60

## Completion Criteria
- Validation rejects invalid emails
- Tests pass (>85% coverage)
- Documentation updated
- No regressions on existing tests
```

**Result after completion:**
```markdown
[... original content ...]

## Execution Plan
**Added**: 2026-01-16 19:05:00 UTC
**Executor**: Claude Code Loop

### Analysis Summary
- Current validation: none
- Test coverage: 85%
- Dependencies: email-validator library available

### Step-by-Step Implementation
1. Add email-validator import to src/forms.py
   - Files: src/forms.py
   - Test: Use the validator
2. Add validation logic to registration form
   - Files: src/forms.py (lines 45-60)
   - Test: Submit invalid email and verify rejection
3. Add error message display
   - Files: src/forms.py, templates/register.html
   - Test: Visual validation in browser
4. Write unit tests
   - Files: tests/test_forms.py
   - Test: Run pytest and verify coverage >85%
5. Update documentation
   - Files: docs/API.md
   - Test: Documentation is clear and accurate

## Progress
**Started**: 2026-01-16 19:05:15 UTC

- [x] Analyzed current code
- [x] Added email-validator import
- [x] Implemented validation logic
- [x] Added error messages
- [x] Wrote unit tests (88% coverage)
- [x] Updated docs

## Completion Summary
**Started**: 2026-01-16 19:05:15 UTC
**Completed**: 2026-01-16 20:15:30 UTC
**Duration**: 1h 10m

### What Was Accomplished
- ✅ Added robust email validation
- ✅ Tests pass with 88% coverage
- ✅ Error messages UX-friendly
- ✅ Documentation complete
- Commits: abc1234, def5678, ghi9012

### Key Learnings
- email-validator library is robust and easy to use
- User feedback #123 now resolved
- Consider extracting validation to separate module for reuse
- Email validation could be used in password reset flow

### Recommendations
- Follow up: Add similar validation for other input fields
- Consider: Move validation to shared validators module
- Watch for: Rate limiting on email verification
```

## 6. Best Practices

✅ **DO:**
- Be specific in requirements
- Include file paths in implementation notes
- Keep tasks to 1-2 hours of work
- Test and verify before marking complete
- Document learnings for future reference

❌ **DON'T:**
- Create vague tasks ("fix things")
- Make TODOs larger than a few hours
- Forget to specify completion criteria
- Skip testing and validation
- Lose information by overwriting sections

## 7. Troubleshooting

**Claude Code isn't picking up TODOs**
- Check file is in `TODOS/pending/`
- Verify filename format: `YYYY-MM-DD_HH-MM-SS_slug.md`
- Ensure README.md exists in directories

**A TODO got stuck in in_process/**
- Claude probably encountered an error
- Check the appended notes for error messages
- Move it back to pending: `mv TODOS/in_process/X pending/X`
- Review what went wrong
- Claude will retry on next loop

**How to pause the loop**
- Move any in_process TODO back to pending
- Claude will detect the halt and stop
- You can resume later

**How to prioritize a TODO**
- Move it to top by file timestamp
- Or manually move to in_process/ for immediate processing

## 8. Typical Workflow

```
Morning:
1. Create new TODOs for the day
2. Check completed TODOs from yesterday
3. Review learnings and patterns

During day:
1. Start TODO loop: "Process pending TODOs"
2. Monitor progress: `cat TODOS/in_process/*/`
3. Let Claude work through the batch

Evening:
1. Review what was completed
2. Check learnings and recommendations
3. Plan next day's TODOs based on progress
```

## 9. For More Details

- **Full system docs**: See `CLAUDE.md` section "Claude Code TODO Processing Loop"
- **Implementation details**: See `TODO_LOOP_IMPLEMENTATION.md`
- **Directory structure**: See `README.md` in current folder
- **Individual directories**: See `pending/README.md`, `in_process/README.md`, `completed/README.md`

## Quick Command Reference

```bash
# Create a new TODO
cat > TODOS/pending/$(date -u +%Y-%m-%d_%H-%M-%S)_my_task.md << 'EOF'
[fill in template]
EOF

# View pending TODOs (oldest first)
ls TODOS/pending/ | grep -v README | sort

# View current work
ls TODOS/in_process/

# View completed work
ls TODOS/completed/ | grep -v README | sort -r | head -5

# Read a specific TODO
cat TODOS/pending/2026-01-16_17-15-30_my_task.md

# Search for keyword
grep -r "keyword" TODOS/

# Move TODO back from in_process to pending (pause)
mv TODOS/in_process/X TODOS/pending/X

# View most recent completion
ls -t TODOS/completed/ | head -1 | xargs -I {} cat TODOS/completed/{}
```

---

**Ready to start?** Create your first TODO and say:
```
"Pick up the oldest pending TODO and execute it"
```

Claude Code will handle the rest! 🚀

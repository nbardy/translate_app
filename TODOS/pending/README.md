# Pending TODOs

This directory contains tasks that are in progress or waiting to be started.

## Format

Each TODO is a single markdown file named with a timestamp prefix and descriptive slug:
```
TODOS/pending/2026-01-16_12-30-45_translate_app_whisper_integration.md
TODOS/pending/2026-01-16_09-15-20_mae_model_evaluation.md
TODOS/pending/2026-01-15_14-22-10_gpu_optimization.md
```

**Naming convention**: `YYYY-MM-DD_HH-MM-SS_kebab_case_slug.md`
- Timestamp is creation time
- Creates chronological ordering
- Slug must be descriptive and kebab-cased

## Moving to Completed

When a task is complete, move it to `completed/` while preserving the timestamp:
```bash
mv TODOS/pending/2026-01-16_12-30-45_task_name.md TODOS/completed/2026-01-16_12-30-45_task_name.md
```

Then update the completion date and add a summary to the top of the file.

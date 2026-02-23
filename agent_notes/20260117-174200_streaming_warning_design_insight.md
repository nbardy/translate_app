# Design Insight: Streaming Warning Response Pattern

**Created:** 20260117-174200
**Topic:** design proposal
**Related Task:** TODO-071

## What We Found

While reviewing TODO-071 (translation context warning), an agent discovered an optimization opportunity:

**Current design** (MASTER_DESIGN.md): Warning check must complete in <500ms before showing status.

**Proposed improvement**: Use streaming to show status faster:
1. First token = `O` or `W` → Immediately update indicator (~50ms)
2. If WARNING: explanation streams in as user reads popup
3. Status indicator updates in <100ms instead of waiting for full response

## Why This Is Better

- User sees green ✓ or yellow ! almost instantly
- No need to wait for full explanation before knowing status
- Explanation streams naturally if user taps to see details
- Better UX - immediate feedback

## Proposed Timeline

```
t=0ms    Translation done, start warning check
t=50ms   First token "W" received → Show yellow ! indicator
t=50ms+  User taps ! → Popup opens, sees streaming text
t=300ms  Full explanation complete
```

## Action Required

**This requires HUMAN approval to update MASTER_DESIGN.md.**

The agent cannot modify MASTER_DESIGN.md. The human should:
1. Review this proposal
2. If approved, update MASTER_DESIGN.md section "Context-Aware Translation Warning System"
3. Replace the "<500ms completion" target with streaming targets

## References

- `MASTER_DESIGN.md` lines 361-370 (Context Warning feature)
- `TODOS/ready/071-translation-context-warning-20260117-060000.md`

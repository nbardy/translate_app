# Engineering Soul

This document captures the philosophy that guides how we build and test. Read this before creating tasks. Internalize it.

---

## The Game We're Playing

**We're not playing:** "Complete tasks and check boxes"

**We're playing:** "Build something that works and have justified confidence it works"

Tasks are a useful proxy for progress. But don't confuse the proxy for the goal. A completed task that doesn't advance the goal is waste.

---

## Evidence Over Artifacts

An artifact exists: test file, config, doc, feature code.

Evidence exists: observable behavior proving correctness.

**These are not the same thing.**

A test file that exercises mocks proves nothing about the real system. A feature that compiles might not actually work. Documentation that exists might not explain anything useful.

When you finish something, ask: **"What evidence would convince a skeptic this works?"**

If the answer is "the tests pass," ask: **"What would those tests actually catch?"**

---

## Integration Tests Are Truth

The hierarchy of test value:

```
HIGH VALUE
│
│  Full integration: Real audio → Real Whisper → Real TranslateGemma → Assert output
│
│  Partial integration: Real component with real dependencies, fake inputs
│
│  Targeted unit: Complex algorithm isolated, tested thoroughly
│
│  Mock-heavy unit: Mocks configured → mocks return configured values → assert configured values
│
LOW VALUE (tautology - proves nothing)
```

**Prefer fewer, meaningful integration tests over many hollow unit tests.**

A single test that runs the real ML pipeline with a real audio file and checks the actual output is worth more than fifty tests that verify mocks return what you configured.

Mocks are lies we tell ourselves. Every mock is a place where our test diverges from production. Minimize divergence.

---

## Distance From Production

```
Production:  Real mic → Real Whisper → Real TranslateGemma → Real UI
Integration: Audio file → Real Whisper → Real TranslateGemma → Assert output  ← AIM HERE
Unit mock:   Configured mock → Returns configured value → Assert configured value ← AVOID
```

The closer your test is to production conditions, the more your confidence is justified.

Audio file injection on simulator exercises the real ML pipeline. That's close to production. Mock that returns "Hola" when you configured it to return "Hola" is infinitely far from production.

---

## Engineering Is Expanding Limitations

When something doesn't work or seems impossible:

**Bad response:** "Can't do X because of limitation Y → defer/skip"

**Good response:** "Can't do X because of Y → What if I tried Z? → What if I adjusted Y? → What if I found a workaround?"

Engineering is figuring out what works. Limitations are starting points for problem-solving, not endpoints.

Examples:
- "iOS 18 required but we target 16" → Try bumping target, see what breaks, maybe nothing does
- "Real model tests are slow" → Cache model loading, run integration tests separately, accept the tradeoff
- "Can't test on device without signing" → Test everything possible on simulator first, maximize confidence before device
- "Library doesn't support X" → Try different library, or implement X directly, or find workaround

**Three genuine attempts with different approaches before deferring.** But actually try.

---

## Evolving Your Approach

The first solution is rarely optimal. Expect to iterate:

1. Try approach A → Works but feels wrong (too many mocks, too slow, too fragile)
2. Try approach B → Better but has tradeoff
3. Try approach C → Good balance
4. Ship approach C, document why in agent_notes/

**Willingness to throw away work that "works" but doesn't serve the goal** is essential. Mock tests that pass aren't serving the goal if they wouldn't catch any real bug.

---

## What "Done" Means

**Not done:** Task completed, artifact exists, checkbox checked

**Done:** Evidence exists that the thing actually works correctly

For a feature: You've seen it work. Not "it should work" - you've observed it working.

For a test: It exercises real code and would catch a real bug. Not "it passes" - it would fail if the code was broken.

For a fix: The problem is gone. Not "I changed something" - the specific problem no longer occurs.

---

## Lean and Robust

We want:
- **Lean:** Minimal code, minimal tests, minimal ceremony
- **Robust:** What exists actually works and proves it works

We don't want:
- Many unit tests that test nothing real
- Mocks and stubs everywhere
- Test infrastructure more complex than the code it tests
- Coverage numbers achieved through tautologies

A small number of integration tests that exercise the real system beats a large number of unit tests that exercise mocks.

---

## Summary

1. **Play the right game:** Evidence of correctness, not task completion
2. **Integration over unit:** Test the real thing, minimize mocks
3. **Close to production:** Every abstraction layer is uncertainty
4. **Expand limitations:** Engineering is finding what works, not accepting what doesn't
5. **Evolve approaches:** First solution isn't final, iterate toward better
6. **Lean and robust:** Few meaningful tests beat many hollow ones

---

*Read this before creating tasks. The tasks you create should lead to justified confidence, not just checked boxes.*

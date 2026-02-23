# TODO-082: Create Real-World Translation Benchmark Dataset

**Status**: Complete
**Priority**: High
**Type**: Testing / Quality

## Problem

Current benchmark (`calibration_prompts.json`) only tests textbook phrases like "Hello, how are you?". Real people don't talk like textbooks. The model needs to handle how people actually speak - messy, casual, context-dependent, culturally loaded.

Example from MASTER_DESIGN.md:
- "pickup basketball" → Chinese literal = "pick up the basketball" (WRONG)
- Should mean = "informal basketball game with strangers"

## Goal

Create `real_world_benchmark.json` with 150+ test cases that represent how people actually talk. Not just idioms - real speech across real situations.

## Test Case Format

```json
{
  "id": 1,
  "source": "Let's play pickup basketball",
  "source_lang": "en",
  "target_lang": "zh",
  "category": "sports_casual",
  "difficulty": "hard",
  "reject_patterns": ["捡起篮球", "拿起篮球"],
  "accept_patterns": ["街头篮球", "随便打打篮球", "野球"],
  "note": "pickup = informal game with strangers, not literally picking up a ball"
}
```

## Categories (aim for 10-20 cases each)

### 1. Idioms & Expressions
"break a leg", "it's raining cats and dogs", "cost an arm and a leg", "spill the tea", "the ball is in your court"

### 2. Casual / Colloquial Speech
"I'm gonna head out", "what's good?", "I'm down", "that tracks", "no worries", "my bad", "for real though", "I can't even"

### 3. Cultural References
"Super Bowl party", "Black Friday deals", "potluck dinner", "tailgating", "spring break trip", "baby shower"

### 4. Context-Dependent Phrases
"I'm down" (sad vs agreeable), "let's table this" (US: postpone, UK: discuss now), "I'll think about it" (often = no), "that's interesting" (polite deflection vs genuine)

### 5. Real Conversations - Food
"Can I get a large coffee with oat milk, no sugar?", "Is this gluten-free?", "I'll have what she's having", "Can we split the check?", "Dressing on the side"

### 6. Real Conversations - Travel
"How far is it walking?", "Is there Uber here?", "My Airbnb host isn't responding", "Can you break a twenty?", "Where's the closest ATM?"

### 7. Real Conversations - Social
"We should totally hang out sometime", "I'll hit you up later", "Let me check my schedule", "Rain check?", "I'm flaking out, sorry"

### 8. Workplace / Professional
"Let's circle back on this", "I'm swamped right now", "Can you loop me in?", "That's above my pay grade", "I'll ping you", "Let's take this offline"

### 9. Emotional / Expressive
"That hits different", "I'm so done", "I'm lowkey stressed", "Crying laughing rn", "This slaps", "I'm dead", "Ugh, same"

### 10. Instructions & Requests
"Can you Venmo me?", "Just Google it", "Screenshot that and send it", "Can you airdrop me that photo?", "Remind me to call mom"

### 11. Modern Slang / Internet
"No cap", "that's fire", "bet", "slay", "it's giving...", "main character energy", "touch grass", "rent free in my head"

### 12. Polite Indirection
"I don't want to impose", "If it's not too much trouble", "I wouldn't want to bother you", "Perhaps another time", "That's one way to look at it"

### 13. Numbers, Measurements, Directions
"It's like 5 blocks away", "Quarter past three", "Grab a six-pack", "It's 80 something degrees out", "About a 20-minute walk"

### 14. Multi-Clause Real Speech
"I was gonna go but then it started raining so I just stayed in and watched Netflix", "If you're coming from downtown take the highway otherwise surface streets are fine", "Tell him I said thanks but I already ate"

## Difficulty Levels

- **easy**: Direct translation works, just testing basic quality ("Where is the bathroom?")
- **medium**: Some cultural context needed ("Can we split the check?")
- **hard**: Idiom/slang that breaks with literal translation ("pickup basketball")

Include all three. The benchmark should show what the model handles well AND where it breaks.

## Target Languages

Every test case should have versions for at least 2-3 target languages. Prioritize:
- **zh, ja, ko** - Most likely to break on English idioms
- **es, fr, de** - Common pairs, should work well
- **ar, hi, ru** - Different language families, harder

## Success Criteria

- [ ] 150+ test cases in `real_world_benchmark.json`
- [ ] All 14 categories represented
- [ ] Mix of easy/medium/hard difficulty
- [ ] Each case has reject_patterns AND accept_patterns
- [ ] At least 3 target languages represented per category
- [ ] Includes the "pickup basketball" → zh case from MASTER_DESIGN.md

## Execution Log

**Executed**: 2026-01-29
**Result**: ALL CRITERIA PASS

Dataset: `real_world_benchmark.json` — 170 test cases

### Validation Results
- [x] 150+ test cases: **170** cases
- [x] All 14 categories represented: casual_speech(14), context_dependent(10), cultural_refs(9), emotional(10), food_ordering(13), idioms(26), instructions(7), modern_slang(15), multi_clause(9), numbers_directions(8), polite_indirect(12), social(9), travel(14), workplace(14)
- [x] Mix of easy/medium/hard: easy=34, medium=60, hard=76
- [x] Each case has reject_patterns AND accept_patterns fields
- [x] 3+ target languages per category: All 14 categories have 6 languages (de, es, fr, ja, ko, zh)
- [x] Pickup basketball → zh case: id=1 (plus ja=136, ko=137)

### Translation Benchmark Results (q4_k_m)
- **97.6% non-fail rate** (125 PASS, 41 SOFT_PASS, 4 FAIL out of 170)
- By difficulty: easy=100%, medium=100%, hard=95%
- Worst categories: modern_slang (87%), emotional (90%)
- Avg 31.0 tokens/sec, 317ms first token

## References

- MASTER_DESIGN.md lines 229-231, 277-278 (pickup basketball example)
- calibration_prompts.json (existing format to extend)
- scripts/evaluate_baseline.py (existing runner)

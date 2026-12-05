---
tags: [build, how-to]
updated: 2026-12-05
---

# Add a human shout

Humans say a random line from a list when something happens (HumanService picks it). The lists are `Config.Shouts` in `src/ReplicatedStorage/FlockHeist/Config.luau`.

1. Find `Config.Shouts = {`. Each line is one moment:

| List | When |
| --- | --- |
| `Spot` | A human sees a bird steal |
| `Swat` | A swat lands |
| `Miss` | A swat misses |
| `GiveUp` | The human stops chasing |
| `Robbed` | A snack is snatched from their hand |
| `FirstFry` | A first-timer's start above this snacker |
| `Rain` | Rainstorm starts |
| `Whistle` | A guard calls for help |

2. Add your line inside the braces, in quotes, with a comma:

```lua
Spot = { "Hey! Put that back!", "Bird thief!", "My sandwich, you menace!" },
```

3. Rules: short (5 words is best, the bubble is small), kid-friendly, no insults beyond "rascal", nobody gets hurt.

A new moment (a new list) needs a script call `say(human, "MyList")` in HumanService: ask a coding assistant.

Check: playtest, steal from a human, read the bubble.

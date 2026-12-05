---
tags: [build, how-to]
---

# Add a pigeon name

Flock pigeons take their names from `Config.PigeonNames.List` (StatService). See [[Architecture]] "How named pigeons work".

1. Open `src/ReplicatedStorage/FlockHeist/Config.luau`, find `Config.PigeonNames`.
2. Add the name to `List`: an ordinary first name, one word, no titles or jokes about real people.
3. Names must be unique in the list (a duplicate just makes that name more likely and is harmless, but keep the list clean).
4. The list must stay longer than the biggest flock (`Config.Growth.MaxFlock`, 12), or later pigeons are all called "Pigeon".
5. Players never type names; nothing else to change. Sync and playtest: recruit a pigeon and see "<name> joined your flock".

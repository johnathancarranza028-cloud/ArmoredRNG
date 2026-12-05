---
tags: [cutscene, storyboard, reference]
updated: 2026-12-05
---
# The battle template as it is now (`Squads.CutsceneBattle`)

Twelve films are one template with a few values changed (`Squads.Cutscene<Id>` is a single line of spec). This is why they look alike. Read 5 Dec 2026 from `CutsceneBattle` (414 lines).

**The spec:** `Look` (one of 7 presets: snow_dusk, summer, spring_mud, winter_forest, ruins_smoke, overcast, italy), `Env` (one of 6 sets: village, town, field, forest, bridge, siegfried), `Card`, `WhatIf`, `End`, `First` / `Second` enemy, `Lines` (subtitles), `Smash` (fence / wall / teeth).

**Every one of the 12 plays the same five shots, with the same camera placements:**

| # | ~s | Camera (same in all 12) | Beat (same in all 12) |
|---|---|---|---|
| 1 | 5 | FOV 50, low at the road side (`at(5, 1.4, -18)`), looking back up the road; five smoke puffs across it | The hero drives **out of the smoke**; the first enemy fires and the round **bounces** off |
| 2 | 6 | FOV 44, riding alongside the hull | An MG rakes it; **two more rounds bounce**; a geyser beside it |
| 3 | 6 | FOV 36, over the turret | Halt, lay, fire: **the first enemy dies** |
| 4 | 8 | FOV 48, over the second enemy's engine deck (or beside the building) | The second enemy fires and **bounces**; the hero charges, **smashes through a fence or wall**, fires; the target goes up |
| 5 | 6 | FOV 46, low in front of the hero | Rolls on; end card; black |

**What repeats across the 12:** the same road along −Z, the same smoke wall, three or four bounces per film, the same "second target on the right", the same smash, and the same five camera positions. The audit timed them all at 32.6–34.3 s. "Rounds bounce off, it keeps coming" is also the main beat of seven hand-made films (Jumbo, KV-220, SMK, KV-2, Tiger, T-35, Black Prince; see [[Films As They Play (5 Dec 2026)]]).

**Rule for the 12 new storyboards:** each has its own place, terrain, weather, light, opening shot and main beat. **No bounce is the main beat in any of them.** They will need new sets and camera work, not new spec values: the template can stay as a helper (driving, gunnery, cards), but each film needs its own scene code.

[[Storyboards/README|Storyboards]] · [[Cutscene Battle Engine]]

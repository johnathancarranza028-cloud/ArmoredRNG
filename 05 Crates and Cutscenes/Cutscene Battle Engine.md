---
tags: [cutscene]
updated: 2026-12-02
---
# Cutscene Battle Engine

`Squads.CutsceneBattle`: a ~30 s action film from a spec. Called as `require(SQ.CutsceneBattle)(S, X, spec)`.

## Spec fields
- `Seed, Hero, Cal, HE`.
- `Look`: snow_dusk, winter_forest, summer, spring_mud, ruins_smoke, overcast, italy.
- `Env`: village, town, forest, bridge, field.
- `Snow, Wheat, Lake, Teeth`, `Card`, `WhatIf`, `End`.
- `First {Id, Cal}`, `Second {Id = tank | Building | Bunker | Gun}`, `Lines` (subtitles).

## Shots
1. Out of the smoke (optional WHAT IF card), then a bounce.
2. Alongside, under MG fire. Secondary turrets rake the street.
3. Halt and lay, over the shoulder: kill the first enemy.
4. The second enemy fires, and the hero drives at it and fires. Buildings collapse.
5. Hero shot and end card.

## Set
- Road along −Z. The first enemy is at (−6, −125) and the second at (16, −70).
- Dragon's teeth are concrete pyramids. Town rubble is block heaps.

Related: [[Legendary Cutscenes]], [[Cutscene Kit]].

[[Home]]

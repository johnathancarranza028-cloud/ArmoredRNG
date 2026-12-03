---
tags: [cutscene, tools]
updated: 2026-12-02
---
# Cutscene Kit

- **`Squads.CutsceneKit`** (about 135 KB), `K = require(CutsceneKit)(S, X, seed)`:
  - Driving and traverse: `K.drive, K.engine, K.traverse` (casemates pivot the hull).
  - Gunnery: `K.fire, K.shot, K.bounce, K.penetrate, K.kill`.
  - Text: `K.voices` (subtitles only), `K.card`.
  - Scenery: `K.ground, K.hedge, K.wood, K.wheat, K.street, K.battlefield, K.horizon, K.blaze, K.crater` (mud is a required argument), `K.prop, K.ARC` (gun arcs).
  - Foliage comes from `Squads.CutsceneProps` and is never balls.
- **`Squads.CutsceneExtras`** (`E`): `E.spline, E.crane, E.ride, E.watch, E.path, E.look, E.fill, E.mist, E.rain, E.gunFlash, E.shell, E.crows, E.exhaust, E.flag, E.hall, E.at`.
- **Other modules:** `Squads.CutsceneBackdrops` (far scenery), `Squads.CutsceneCrew` (the Katyusha crew), `Squads.CutsceneDuel`.
- **Tools:** `Tools.CutsceneStepper` and `ServerStorage.DevHarness` (dev only).

Related: [[Legendary Cutscenes]], [[Cutscene Battle Engine]].

[[Home]]

---
tags: [performance]
updated: 2026-12-02
---
# Performance

**Targets (owner, 2 Dec):** PC 200+ FPS (the owner sees 49–60 now), console and mobile 60.

## What already exists
- **`SPS.DetailCuller`:** small static scenery far from the camera isn't drawn.
- **`SPS.SmokeBudget`:** lingering smoke and fire are culled and limited.
- **`SPS.ConsolePerf`:** consoles only. Small parts stop casting shadows, plus a lighter look.
- **`SPS.FireFlicker`:** only lights within 160 studs, every other frame.
- **`SPS.NightLights`:** only lights near the camera.
- **`SPS.SquadClient`:** turret joints are written only when they move, and far turrets every 4th frame.
- **`OutskirtsClient` / `AreaStage`:** other fronts are hidden or stored away.
- **Edit-time:** `Tools.PartMerge` and `Tools.BuildingPolish`.

## Suspected frame destroyers (to measure)
- Per-frame Motor6D writes on many tanks (turrets, wheels, link tracks in `TankFX`).
- Shadow-casting small parts on PC.
- Particle-heavy effects (`CombatFX`, `DistantWar`).
- Part counts of 25,000+ per front.
- Many RenderStepped loops across ~60 client scripts.
- Attribute replication at 10–30 Hz per tank.

Record each finding and fix in [[Changelog]] and [[Bug Log]].

Related: [[Tank FX and Audio]], [[Map Building Tools]].

[[Home]]

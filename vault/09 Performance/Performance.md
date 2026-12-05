---
tags: [performance]
updated: 2026-12-03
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
- **`SPS.PerfLOD` (3 Dec 2026):** distance detail for things that move, on every platform:
  - Vehicles past 160 studs stop casting shadows, and their parts under 0.6 studs aren't drawn past 240.
  - Soldiers past 55 studs stop casting shadows, and their kit (Gear and Rifle; the helmet stays) isn't drawn past 75.
  - Only the 6 nearest lamps within 160 studs throw shadows (2 on mobile, 0 on console).
  - The outskirts cast no shadows.
  - Distances are scaled ×0.75 on console, ×0.55 on mobile, ×0.7 on Detail Low and ×0.45 on Potato.
  - Test switch: workspace attribute `PerfLODOff` puts everything back.

## Measured frame destroyers (3 Dec 2026, Normandy)
The camera was over the platoon looking at the enemy line: 93 soldiers, 24 enemy vehicles, 5 platoon tanks. Each group was hidden in turn on the client and the change measured. Triangles and draw batches are reliable in Studio. GPU and frame times are not: Studio runs the server in the same process, so they are noisy.

| What | Cost on that view |
|---|---|
| **Vehicle shadows** | Each shadow-casting part is drawn again for every shadow cascade. The War Thunder meshes run 50–700k triangles per vehicle with shadows: T26E4 713k, M36 553k, Pz IV H about 150k each ×16. Shadows of vehicles past 120 studs cost 3.4M triangles and 420 batches. |
| **Soldiers** | 93 men × 77 parts (16 body meshes, 60 kit parts). All of them cost 2.2M triangles and 1,100 batches; their shadows alone cost 1.3M and 650. The kit costs about 200 batches. |
| **Shadow-casting lamps (night)** | 21 lamps cost about 3 ms of GPU and 1.3 ms of render. The cost doesn't show in the triangle count. |
| **Outskirts shadows** | 9,800 parts: 0.5M triangles and 180 batches. |
| **Distant War (B-17s)** | About 1M triangles. Their shadows were already off. |

Result with PerfLOD on that view: **11.5M → 6.7M triangles (−42%), 4,300 → 2,700 batches (−37%)**. Shadow lamps went from 21 to 3.

What's left is mostly the platoon's own close-up tanks (300–700k triangles each) and the terrain, UI and post-effects floor (about 9.6 ms of Studio render CPU with every model hidden).

**Next steps:**
- ~~Lighter meshes for the heaviest tanks (T26E4, M36, M26, T95).~~ 4 Dec: they drop their shadows at 0.55 (T26E4, M36) and 0.6 (M26, T95) of the vehicle shadow distance (`PerfLOD` `HEAVY`), and the T95's running gear casts none. Decimated meshes would need new uploads by the owner.
- Fewer kit parts per soldier, built on the server.
- Measure on a real PC, console and phone with the in-game FPS counter. Studio's own FPS is not a client figure.

## Older suspects (not yet measured)
- Per-frame Motor6D writes on many tanks (turrets, wheels, link tracks in `TankFX`).
- Shadow-casting small parts on PC.
- Particle-heavy effects (`CombatFX`, `DistantWar`).
- Part counts of 25,000+ per front.
- Many RenderStepped loops across ~60 client scripts.
- Attribute replication at 10–30 Hz per tank.

Record each finding and fix in [[Changelog]] and [[Bug Log]].

Related: [[Tank FX and Audio]], [[Map Building Tools]].

[[Home]]

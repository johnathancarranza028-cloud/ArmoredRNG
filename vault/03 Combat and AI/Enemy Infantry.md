---
tags: [combat, ai, enemy]
updated: 2026-12-02
---
# Enemy Infantry

`SessionKit.EnemyServer` (about 74 KB). Mini R15 soldiers garrison the front. Their `Pose` attribute is animated on clients by `SPS.SoldierAnim` with `Squads.AnimClips` / `ClipPlayer`: Walk, Run, Cover, Peek, Aim, Prep, Idle, Knocked, Dead.
- **Riflemen** hold windows and barricades, duck into cover and peek out to fire. Rifles only spark on armour.
- **AT troops** (Panzerfaust and equivalents) pop up, aim and fire a rocket that damages by armour facing, then relocate to find side or rear shots.
- **Movement:** outdoor pathfinding, and a nav graph inside enterable buildings (`Tools.InteriorBuilder`, `Tools.MakeEnterable`, `Tools.DoorFix`).
- **Uniforms:** `Squads.Outfitter` dresses each army in its real uniform and kit.
- **Reveal:** `SPS.RevealClient` outlines the last few defenders.

Related: [[Battlefield Events]], [[Destruction]].

[[Home]]

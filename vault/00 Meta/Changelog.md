---
tags: [meta, log]
updated: 2026-12-02
---
# Changelog

Every change to the game, newest first. One bullet per change: what changed, and in which script, model or tool.

## 2026-12-02
- **Saved v1449.** Films: the generic battle engine and 12 battle films: TigerP, NbFz, T3457, SU100, Brummbar, SU152, StuIG33B, plus the WHAT IF films IS3, Maus, PantherII, M6A1 and T95.
- **Dragon's teeth** in [[Cutscene Battle Engine]] are now truncated concrete pyramids: one `Teeth` model, 3 rows.
- **Town rubble** is now heaps of broken blocks and brick instead of smooth domes.
- **Town look** has lifted exposure and ambient, so side shots read.
- **Bridge env:** no house is spawned on the second target.
- **Text fixes:**
  - Maus end card: "the Soviets rebuilt one - it stands at Kubinka".
  - T95 card date: Autumn 1944.
- **Turret audit (all 111 turreted templates, checked top-down with the turret at 0° and 90°).** All in `ServerStorage.TankTemplates`:
  - `RingCentre` measured for 12 templates that had none: M10, T-34 1940/42/43, Pz II, Char B1 bis, Panther D, Pz IV H, M4A1 76W, Pz I, Chi-Ha Kai, O-I.
  - **Puma:** `TurretBase` was the hull's rear deck. It is now the turret shell, the old part is `HullRear` in the hull, and the ring is re-measured.
  - **Cromwell and Firefly:** the turret and gun were modelled rotated 70° and pitched 20°. Both were rotated back about the ring and levelled about the trunnion.
  - **M24:** the hull deck and two hull fittings were in the turret group, so they turned with it. Moved to the hull.
  - **M18:** two turret-basket pieces (rear bustle and ring guard) were in the hull, so they didn't turn. Moved to the turret.
  - **Jagdtiger:** the side spare-track rack was in the gun group, so it swung with the gun. Moved to the hull.
  - **Tiger E, Tiger (Japan) and Tiger H:** hull-side decor strips were in the turret group. Moved to the hull.
- **`SessionKit.TankRig`:** casemate guns pivot at their mount (see [[Design Decisions]]).
- **`Squads.Upgrades`, `SessionKit.TankCombat` and `SessionKit.SquadServer`:** Gun Crew Drill now gives laying speed (`LayMul`), not extra arc.
- **Saved v1455.**
- **This vault created**, plus `CLAUDE.md` and the Graphify knowledge graph.

[[Home]]

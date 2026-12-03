---
tags: [meta, bugs]
updated: 2026-12-02
---
# Bug Log

Every bug fixed, with its **cause**. Format: symptom → cause → fix → where.

## 2026-12-02
- **Turrets "come off" the hull when they turn.**
  - Cause: these templates had no `Turret.RingCentre`. `TankRig` fell back to the turret mesh's own centre, which is off the ring (bustle or mantlet), so the turret orbited.
  - Fix: measured ring centres.
  - Where: [[Turret and Gun Rig]].
- **Puma turret swung the whole rear deck round.**
  - Cause: the imported model's biggest turret-group part, its `TurretBase`, was really the hull's rear deck.
  - Fix: the turret shell became `TurretBase`, and the deck moved to the hull.
- **Cromwell and Firefly guns pointed out to the side.**
  - Cause: the turret and gun were imported rotated 70° and pitched 20°, so "rest" was sideways.
  - Fix: rotated back about the ring and levelled about the trunnion.
- **Casemate guns traverse too far and go through the hull.**
  - Cause 1: the Gun Crew Drill upgrade added +3° per level to the arc (`CasemateBonus`).
  - Cause 2: the gun pivoted at the hull's ring-centre attribute, behind the mount, so a few degrees moved the muzzle and mantlet sideways through the plate.
  - Fix: real arc only, and pivot at the trunnion.
  - Where: `SessionKit.TankRig`, `Squads.Upgrades`.
- **Jagdtiger side tracks, M24 deck and Tiger side strips turned with the turret.**
  - Cause: parts were filed under `Turret` (or `Turret.Gun`) in the template, so `TankRig` welded them to the turret base or barrel.
  - Fix: moved to the hull.
- **M18 turret pieces stayed still while the turret turned.**
  - Cause: the turret-basket parts were filed under the hull.
  - Fix: moved into `Turret`.

## Still open
These are from the owner's 2 Dec list. See [[Open Work]].

[[Home]]

---
tags: [tanks, rig]
updated: 2026-12-02
---
# Turret and Gun Rig

How a template becomes a moving tank.

## Template layout
In `ServerStorage.TankTemplates`:
- `Root`: bottom centre, `LookVector` = forward (−Z).
- `Turret` model: `TurretBase` plus every part that turns with the turret. Attribute `RingCentre` = the turret ring centre (x, 0, z), local to `Root`.
- `Turret.Gun`: `Barrel`, `Mantlet` (trunnion marker) and everything that elevates.
- `Track` ×2 (hidden boxes) and `Secondary.<Mount>` (MG sub-turrets).
- Everything else is hull.

## Rig
`ServerStorage.SessionKit.TankRig` (`Combat.TankRig` is an older copy):
- `TurretMotor` (Root → TurretBase) sits at the ring: `RingCentre` (XZ), and Y = the turret base bottom + 35%.
- **Casemate guns** (`Casemate` ≤ 30): the "turret" pivots at the trunnion on the bore instead, so the gun swings in its mount and doesn't slide out of it.
- `GunMotor` (TurretBase → Barrel) sits at the `Mantlet`.
- Secondary mounts get `Sec_<Mount>` motors.
- Every other part is welded: parts under `Turret.Gun` to the barrel, parts under `Turret` to the turret base, and the rest to `Root`. **So the part's folder decides what moves with what.**

## Who drives it
The server (`SessionKit.TankCombat`) sets the model attributes `TY` / `GP` (turret yaw and gun pitch, in degrees). The client (`SPS.SquadClient`, RenderStepped) eases the motors toward them. A casemate's arc is clamped to `Casemate` degrees.

## Audit tools
These are defined in the Studio command bar during a session:
- `_G.top4(names)` / `_G.q4(k)`: top-down views, turret at 0° and 90°, with a red pin at the pivot.
- `_G.measureRing(template)`: the ring centre from the turret underside.

**Always check turrets from directly above** (owner's instruction).

## Tools that set RingCentre
`Tools.CSBuild`, `Tools.WTAssemble`, `Tools.SPABuilder`, `Tools.TankAdapter`, `Tools.TankClassify`, `Tools.TurretSplit`.

These take the ring centre from the turret mesh's underside. That can sit off the hull's ring opening (bustles, mantlets), so the turret swings off its ring as it turns. On 3 Dec 2026, ten templates were re-measured from the opening in the hull roof (turret removed, the roof ray-cast at 0.08-stud steps, the deep cells joined to the centre): Calliope, Cromwell, Firefly, IS-1, IS-2, M6A1, Pz 35(t), Type 89, Pz III F and Chi-Ha. When a new tank is added, turn its turret through 360 degrees and look from above. Also look for parts that should turn but sit in the hull. The importers put every non-turret mesh in the hull, so a single mesh can cover both the turret and the hull (the M6A1's bedrolls were one mesh until it was split).

Related: [[Tank Combat]], [[Running Gear]], [[Bug Log]].

[[Home]]

---
tags: [combat, tanks, ballistics]
updated: 2026-12-02
---
# Armour and Penetration

`ServerStorage.Combat.Armor` and the armour data in `TankCatalog.Armour`.

`Resolve(unit, part, hitPos, dir, gun, dist)`:
1. Works out which plate was struck: hull or turret (by the part hit), then the face (by position and direction), then the plate on that face (glacis, driver's plate, visor, lower plate, mantlet…).
2. The impact angle against the plate's real slope. Angling the hull raises it.
3. Ricochet chance rises steeply past about 62°, and a shell 3× thicker than the plate overmatches.
4. Penetration = `Pen` − `Drop` × distance, against the effective thickness.

## Shells
`TankCatalog.Shells / ShellsFor / ShellGun / Velocities`.

## Upgrade modifiers
Hard-core Shot (`PenBonus` within 60 studs), Spare Tracks (`SideBonus` +4 mm side) and Spall Liners (`SpallMul`).

## Planned rework (owner, 2 Dec)
Real ammo families with their own behaviour:
- **AP:** a forward spall cone.
- **APC:** the cap resists shatter.
- **APBC:** less drag, better normalisation.
- **APCBC:** both caps.
- **APHE:** delay fuse, then a 360° fragment sphere inside.
- **APCR:** high flat penetration close in, but fast velocity loss and poor on slopes.
- **APDS:** a sabot dart, with a narrow spall cone.

Shells check thickness and angle, then ricochet, then generate spall or fragments that hit [[Crew]] and [[Damage Modules]].

## Known issue
A hit on the side where the track is seems to be stopped by the track, even when it should go into the side plate.

Related: [[Tank Combat]], [[Damage Modules]].

[[Home]]

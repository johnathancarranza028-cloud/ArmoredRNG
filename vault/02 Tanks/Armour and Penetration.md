---
tags: [combat, tanks, ballistics]
updated: 2026-12-04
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

## Ammo families (4 Dec)
Each round's family comes from its designation `D` in `TankCatalog.Ammo` (`C.FamilyOf`), and `ShellGun` sets `Family`, `Capped`, `BCap`, `CanShatter`, `Sabot` and `RoundLabel` (the popup name, e.g. "APCBC").

| Family | Behaviour | Spall cone / fragments |
|---|---|---|
| AP | Uncapped: can shatter | 24° / 7 |
| APC | Cap: no shatter, normalises ×1.12 | 20° / 6 |
| APBC | Ballistic cap: velocity drop ×0.8 (where no K figure) | 24° / 7 |
| APCBC | Both caps | 20° / 6 |
| APHE (APHEBC, APC-HE, APCBC-HE) | Fuse delay, then a fragment sphere inside | 22° / 4 + burst |
| APCR / HVAP | Core: normalises ×0.45, ricochets 6° sooner, worse on slopes; breaks up over 45° (40%) | 13° / 4 |
| APDS | As APCR, dart | 8° / 2 |
| HEAT | Jet | 15° / 4 |

- **Shatter:** an uncapped round 35% of the time when it is barely beating the plate (effective/pen over 0.82) at over 20°. Popup "SHATTERED on the …".
- What happens after a penetration: [[Damage Modules]].

## Known issue
A hit on the side where the track is seems to be stopped by the track, even when it should go into the side plate.

Related: [[Tank Combat]], [[Damage Modules]].

[[Home]]

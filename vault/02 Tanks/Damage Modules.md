---
tags: [combat, damage]
updated: 2026-12-02
---
# Damage Modules

`ServerStorage.Combat.Modules`: internal damage. **Today there are three modules, on top of HP.**

| Module | Effect | Repair |
|---|---|---|
| Track | Immobilised | The crew re-links it in the field |
| Engine | 40% speed | Field repair |
| Barrel | Can't fire | Allied tanks drive back to camp to be repaired |

- Model attributes `Mod_Track` (+ `TrackSide`), `Mod_Engine` and `Mod_Barrel` hold the repair end time, or −1 = needs base.
- `SPS.DamageFX` draws the damage.
- `Combat.TankDeath` makes the wreck: soot-black, fire and a smoke column. An ammo rack hit throws the turret.

## Known issue
A destroyed track floats, and another track model pops up. The track should stay on the tank and come off properly. `DamageFX` likely spawns a separate loose track while the original link-by-link track ([[Running Gear]]) keeps drawing.

## Planned rework (owner, 2 Dec)
Component damage instead of HP.
- **Tanks:**
  - Modules: breech, barrel, turret ring and traverse drive, elevation, transmission, engine, tracks, optics, ammo racks, fuel tanks.
  - Each damaged module has a penalty: lost engine power, slow traverse, long reload, immobilised.
  - Fires and ammo detonations.
  - Crew knocked out by spall or fragments.
- **Aircraft:** see [[Air War and Fighters]].

Related: [[Armour and Penetration]], [[Crew]].

[[Home]]

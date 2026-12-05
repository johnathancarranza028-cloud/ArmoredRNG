---
tags: [combat, damage]
updated: 2026-12-04
---
# Damage Modules

Since 4 Dec (v1511), a crewed vehicle is killed by **what a penetration does inside it**, not by an HP bar running out. HP (`Health`) is now only the hull's structure: a penetration takes 0.4 of its old damage (`Battle.STRUCTURE`). Soft vehicles (lorries) and towed guns keep the old HP model.

## How a penetration is resolved
`ServerStorage.Combat.Interior` builds a box layout of the vehicle (`I.Layout`, cached in `u._IntLayout`): crew seats, modules, ammo racks and fuel tanks, placed in hull and turret frames by drive arrangement (rear drive, or front engine like the Sherman's transmission at the front). Diesel types are flagged (`u._Diesel`): fewer fires.

`I.Resolve(u, pos, dir, gun, r)` traces fragments through that layout as rays:
- **The core** (what's left of the round) runs on as far as its spare penetration takes it: `clamp(margin/45, 0.3, 1.1)` × hull length.
- **Spall** comes off the plate in a cone sized by ammo family (see [[Armour and Penetration]]).
- **APHE** bursts after its fuse delay (`clamp(1.4 + cal/70, 1.6, 3.4)` studs), throwing 10-46 fragments by filler weight in a full sphere. It doesn't go off if the plate was under 15 mm effective (overpenetration).
- **HE** bursts just inside the plate.

Each box a fragment crosses rolls for a hit; each hit soaks up some of the fragment's energy. It returns `{ Crew, Modules, Ammo, Fire }`.

## Modules
`ServerStorage.Combat.Modules`. Each damaged module costs the tank something until the crew repairs it in the field.

| Module | Effect | Field repair |
|---|---|---|
| Track | Immobilised (the BTs drop to their road wheels) | 10 s |
| Engine | 40% speed. Hit again: wrecked, immobilised, repair restarts at 1.5× | 16 s |
| Transmission | Immobilised | 18 s |
| Traverse (turret drive) | Turret turns by hand crank, 25% speed | 14 s |
| Breech | Reload ×2 | 16 s |
| Elevation (elevating gear) | Spread ×1.4 | 12 s |
| Optics (gunner's sight) | Spread ×2 | 12 s |
| Barrel | Can't fire; Allied tanks drive back to camp to be repaired | base 8 s / enemy 28 s |

- Effects are read through `M.SpeedMul`, `M.Immobile`, `M.ReloadMul`, `M.TraverseMul`, `M.SpreadMul`, `M.CanFire` (used by `SessionKit.TankCombat` and `Combat.Crew`).
- Model attributes `Mod_<name>` hold the repair end time (or −1 = needs base); `Mod_EngineWrecked` marks a wrecked engine. `M.NAMES` gives the popup and repair-feed names.
- A side or lower-hull penetration also has a 30% chance to break the track.

## How a vehicle dies
- **Ammo rack detonation:** a fragment into a rack (core 15%, spall `energy × 0.035`). "AMMO RACK DETONATED"; the turret is thrown.
- **Crew knocked out:** more than half the crew down (and fewer than 2 left), or all of them. The rest bail out. See [[Crew]].
- **Fire:** an engine hit (petrol 22%, diesel 8%) or a fuel tank hit (less on diesels). It burns 11 s (diesel 7 s), draining 4 HP/s, with a 4.5%/s chance of a crewman being overcome. Burned out: "BURNED OUT". Model attribute `Burning`; `StarterPlayerScripts.DamageFX` draws flames, smoke and light at the engine deck.
- **APHE burst:** a big charge can wreck it outright ("DESTROYED BY THE BURST INSIDE").
- **Structure:** HP runs out after many hits.

## Balance (harness, 4 Dec)
6 tanks per pairing, shells fired at random from front, side and rear at 120 studs (scratchpad harness through `Battle.ShellHit`). Shots to kill: Pz IV H 2.3-6.3; Panther 5.7-10.3; Tiger E 3.5-5.7 (17.7 with the Sherman 75, which can only go in from the flank); T-34-85 3.7-10.3; M4A1 2.0-5.7. Kills by cause: ammo 39%, crew 28%, structure 22%, burst 11%. APHE kills in fewer shots than solid AP; APCR/APDS need the most (small cores, narrow spall).

Related: [[Armour and Penetration]], [[Crew]], [[Tank Combat]], [[Air War and Fighters]].

[[Home]]

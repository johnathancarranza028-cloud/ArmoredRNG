---
tags: [combat, server, ai]
updated: 2026-12-02
---
# Tank Combat

`ServerStorage.SessionKit.TankCombat` (about 92 KB): turret, sights, spotting and weapons for every armoured vehicle, with the same rules for the player's platoon ("Allied") and enemy armour ("Axis").

- **Vision:** hull and driver ±60°, gunner sight ±35° around the gun, nothing above +40°, and anything within 7 studs is heard. Needs line of sight. Spotting takes time: less for big, loud tanks, more for men in buildings.
- **Turret laying:** `TC.Step` (AI) and `TC.PlayerStep` / `PlayerArtyStep` (player-driven) move `TurretYaw` / `GunPitch` at `Traverse` °/s (× `LayMul`). Casemates are clamped to their arc and ask the hull to turn (`WantHullYaw`). `OutOfArc` blocks firing.
- **Reporting:** `TY` / `GP` attributes 10×/s for AI, 30×/s when the player drives. `GunHit`: the server's own gun line, 12×/s, used for the player's aim circle.
- **Firing:** shells resolved by [[Armour and Penetration]], damage by [[Damage Modules]], HE splash on infantry, and secondaries (`stepSecondaries`).
- **Indirect fire** for artillery: `playerLob` and the arty upgrades.

## Known issue
Enemy tanks placed inside hills can shoot out but can't be targeted. The LOS rays probably start from a muzzle that's above the terrain while the target's aim point is inside it ([[Enemy Armour]]).

Related: [[Turret and Gun Rig]], [[Squad Commands]], [[Tank Driver]].

[[Home]]

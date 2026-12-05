---
tags: [combat, server, client]
updated: 2026-12-04
---
# Squad Commands

Server: `SessionKit.SquadServer` (about 121 KB). Each player commands a platoon of six small tanks of the active front's nation.
- **In camp:** the platoon follows the player in formation.
- **Leaving camp:** un-ordered tanks drive to the rally point.
- **Orders:** `("Order", zoneIndex, {unitIds})` / `("Return", ...)`. Tanks ordered to the same zone share it out.
- **Knocked out:** a tank is towed back and repaired (Mechanic Crews upgrade). Repaired, it heads back to its last order, but not alone into a point the enemy still holds: if no other live tank is ordered there it waits at camp and says why (4 Dec; not on the tutorial, not when it's the only tank, not in AUTO). See [[Design Decisions]].
- **AUTO hold (v1567):** a manual order (MoveTo, Return, a ground order) takes only the ordered tanks off AUTO for 25 s (`u.AutoHoldUntil`); the rest of the platoon stays on AUTO. Selecting or targeting never changes AUTO.
- **Also here:** camo nets (`camoNet`), and [[Upgrades]] applied through `Upgrades.Apply`.

Client: `SPS.SquadClient`:
- The unit bar: cards, or keys 1–6.
- Click a tank to select it, and the map with M.
- FOV sector lines.
- The turret animation for every tank (eases `TurretMotor` / `GunMotor` toward `TY` / `GP`).

Navigation: `Combat.TankNav` (the route at three hull widths, with fallbacks) and `Combat.Steer` (no neutral steering: a tracked hull only turns while rolling).

Related: [[Tank Combat]], [[Tank Driver]], [[Area System]].

[[Home]]

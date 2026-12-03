---
tags: [combat, server, client]
updated: 2026-12-02
---
# Squad Commands

Server: `SessionKit.SquadServer` (about 121 KB). Each player commands a platoon of six small tanks of the active front's nation.
- **In camp:** the platoon follows the player in formation.
- **Leaving camp:** un-ordered tanks drive to the rally point.
- **Orders:** `("Order", zoneIndex, {unitIds})` / `("Return", ...)`. Tanks ordered to the same zone share it out.
- **Knocked out:** a tank is towed back and repaired (Mechanic Crews upgrade).
- **Also here:** camo nets (`camoNet`), and [[Upgrades]] applied through `Upgrades.Apply`.

Client: `SPS.SquadClient`:
- The unit bar: cards, or keys 1–6.
- Click a tank to select it, and the map with M.
- FOV sector lines.
- The turret animation for every tank (eases `TurretMotor` / `GunMotor` toward `TY` / `GP`).

Navigation: `Combat.TankNav` (the route at three hull widths, with fallbacks) and `Combat.Steer` (no neutral steering: a tracked hull only turns while rolling).

Related: [[Tank Combat]], [[Tank Driver]], [[Area System]].

[[Home]]

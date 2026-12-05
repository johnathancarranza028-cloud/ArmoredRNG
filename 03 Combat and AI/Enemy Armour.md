---
tags: [combat, ai, enemy]
updated: 2026-12-02
---
# Enemy Armour

`SessionKit.EnemyArmor`: enemy tanks, assault guns and trucks for the active area.
- `DeployArea()` places the area's era-accurate armour (`AreaDefs.Armour`) on tactical positions. Each picks a spot with line of sight down the approach from the player's camp, cover beside it, away from other tanks, and parks hull-down.
- `Spawn(id, cf, opts)`: `opts.Zone` (the zone it defends) and `opts.Route` (for trucks).
- Towed AT guns are Static units.

## Known issue
Some tanks spawn inside hills ([[Open Work]]). The placement doesn't sample the terrain height under the hull footprint.

Related: [[Reinforcements]], [[Tank Combat]].

[[Home]]

---
tags: [tanks, data]
updated: 2026-12-02
---
# Tank Catalog

`ReplicatedStorage.Squads.TankCatalog` (about 200 KB; edit it with `multi_edit`). Every vehicle in the game: player tanks (from crates or issued), enemy armour and soft vehicles.

## Counts
- **By faction:** Germany 66, USSR 42, US 32, Japan 27, UK 11, France 6.
- **By rarity:** Common 20, Uncommon 25, Rare 24, Epic 27, Legendary 18, Mythic 13, Unique 10, Exotic 3, Enemy-only 44.

## Scale
Real length × about 1.36 studs per metre, so heights and widths are true to life.

## Per-tank fields
`Health, Speed, Traverse` (°/s), `Gun` (a key into `Guns`), `Armour` (a key into `Armour`), `Year, Faction, Rarity, Type`, `Casemate` (the arc in degrees for hull-mounted guns), `Elev / Depress, OpenTop, Static` (towed guns), `Secondary` (MG turrets, hull guns, crew), `InnerCrew` and `Blurb`.

## Guns table
`Cal` (mm), `Pen` (mm pierced at 100 studs, AP), `Drop` (mm lost per 100 studs), `Dmg` (HP knocked off on a penetration), `HE` (blast), `Reload` (s), `Burst`.

## Other exports
`Rarities, Crates, CratePool, Chance, RollCrate, PityRolls, EliteOdds, ShellsFor, Velocities, SlotCosts, ARVFor, InServiceAt, RarityRebalance`.

Templates live in `ServerStorage.TankTemplates.<Id>_Small` (157 of them), and factory previews in `ReplicatedStorage.Squads.TankPreviews`.

Related: [[Rarity and Crates]], [[Armour and Penetration]], [[Turret and Gun Rig]], [[Crew]].

[[Home]]

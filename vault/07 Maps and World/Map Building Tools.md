---
tags: [maps, tools]
updated: 2026-12-02
---
# Map Building Tools

Edit-time tools in `ServerStorage.Tools` (run from the command bar, never at runtime).

## Pipeline (`ServerStorage.FrontPipeline`)
1. Terrain, `Blockouts`, `AreaExpand`, `AreaExpand2`.
2. `AreaApproach`, `Topography`, border box, `BorderMountains`, `CampBuilder`.
3. Dressing and detail passes.

## Builders
`AreaBuilder` (layout), `Architect` (period buildings per front), `Restyle`, `Facade`, `WindowDetail`, `IzbaDress`, `RuinDress`, `StreetWar`, `MakeEnterable` / `InteriorBuilder` / `Furnish` / `DoorFix`, `GateBuilder`, `CampBuilder`, `AreaDressing`, `GroundDetail`, `BushDetail`, `TreeDetail` / `TreeMesh`, `RoadWorks` / `RoadLinks`, `HillSmoother` / `RollingHills`, `TunisiaRebuild`.

## Optimisation passes
`BuildingPolish` (CanTouch off and similar) and `PartMerge` (merges tiny window and book parts).

## Maps
`ReplicatedStorage.Squads.Maps.<Front>` holds baked map data, and `Squads.Outskirts` the far town or countryside.

Related: [[Area System]], [[Performance]].

[[Home]]

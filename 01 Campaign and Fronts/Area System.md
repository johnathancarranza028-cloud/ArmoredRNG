---
tags: [campaign, areas, server]
updated: 2026-12-02
---
# Area System

How fronts are loaded, fought and cleared.

## Scripts
- `ReplicatedStorage.Squads.AreaDefs`: the campaign in order. Each area has:
  - `Origin`, `Player` / `Enemy` factions, the issued platoon tank per slot (`Platoon`), era-accurate enemy `Armour`, and `Date`.
  - Helpers: `Get`, `NextFor`, `Campaign`, `MapOf` and `SubOf` (a sub-campaign front fought on another area's map).
- `ServerStorage.AreaStage`: which maps are in the world. Areas nobody is in wait in `ServerStorage.AreaStore`, because they all share one row along +X and would render in the distance.
- `SessionKit.AreaServer`: runs this player's campaign.
  - The player attribute `Area` says where they are.
  - Each player has their own `ExitGate_<UserId>`.
  - Clearing every zone opens it, and walking through it gives a title card and moves you to the next camp.
- `SessionKit.ZoneServer` / `ZoneMap`: capturing zones. Per-player attributes on the shared zone models: `Owner_ / Capture_ / FlagH_ / Units_ / Contested_ / Enemies_<UserId>`.
- Client: `SessionView` (mirrors your own area and captures), `FlagClient` (flag rise and progress bar), `AreaTitle`, `AreaLighting`, `AreaBackdrop`, `OutskirtsClient` (the town carrying on past the edge, your screen only).

## Layout
Battle area roughly x −100..100, z −110..102 (north = −Z), with the staging camp to the south and the exit gate to the north (`Tools.AreaBuilder`). `Tools.AreaApproach` pushed the camp back to add open country before the town.

## Known issue
Tunisia has a big gap between the camp and the battlefield, which tanks can't cross. Every front needs checking ([[Open Work]]).

Related: [[Map Building Tools]], [[Campaign Overview]].

[[Home]]

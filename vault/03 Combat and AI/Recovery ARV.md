---
tags: [combat, recovery, vehicles]
updated: 2026-12-04
---
# Recovery ARV

`SessionKit.Recovery`. Knocked-out enemy vehicles are stripped for Supplies by your nation's armoured recovery vehicle:
- US: M32 TRV
- Germany: Bergepanther
- USSR: T-34-T
- Japan: Se-Ri

## Flow
1. Click a wreck (or its SCRAP tag) to queue it.
2. The ARV drives out of camp and swings its crane over the wreck.
3. It strips the wreck in about 6 s and pays the Supplies.
4. It heads home.

## Model
Built by `Tools.ARVBuilder` from each nation's tank hull: turret off, recovery gear on. Output: `ServerStorage.VehicleTemplates.ARV_<nation>`, rigged as a soft unit.
- **Placing gear:** `surf(x, z)` and `backAt(x, y)` ray-cast the hull (the clone sits in the workspace while it's built), so gear sits on the real plates. `deckAt` (bounding-box tops) floats things over sloped plates; don't use it for new gear.
- **M32 TRV** (drawn first on the "M32 TRV Model Reference" Design canvas, then built to it): fixed welded turret with sloped front and leaning sides, commander's hatch on a low ring mount with the .50 cal, operator's split hatch, periscope guards, 81 mm smoke mortar fixed forward. A-frame of two steel tubes on tapered brackets on the front deck, laid back over the turret onto a two-post rest. Hook block on two falls, hoist line to a fairlead on the turret rear, bow fairlead on the glacis. Tow ropes on the rear plate, spare track on the glacis.
- **Matching the hull:** the M32's flat plates carry `HullSkin` Textures of the Sherman atlas, offset to a plain painted patch; round parts are Plastic (88, 86, 70). Reuse `skin(part, "Plate")` for the other ARVs (pick each hull's own patch).
- **Bergepanther:** armour-and-timber box, 40 t winch, 2 cm KwK 38, MG 42, jib crane on the left rail, timber baulks, the earth spade (Model `Spade`).
- **T-34-T:** plated ring with a hatch, timber platform with tarp load and fuel drums, side tow cables, unditching log. No crane.
- **Se-Ri:** riveted MG turret (Model `MGTurret`), collapsible jib along the left, winch on the rear deck.
- Every hull's plates use its own texture: per-spec `Patch` (atlas UV region) and `Solid` (colour of round parts).

## Covered wrecks (4 Dec)
The ARV doesn't drive to a wreck that live enemy armour still covers: an enemy tank, tank destroyer or anti-tank gun within 60 studs of it, or within 110 studs with a clear line of sight to it (`coverOf`, `COVER_NEAR` / `COVER_VIEW`).
- It takes the next uncovered wreck on the list first; if every wreck is covered it waits in camp (`RecoveryState` = `Waiting`) and says which enemy covers it.
- Checked every 2 s while waiting, and once a second on the way out (`goTo` takes an `abort` check): if an enemy turns up covering the wreck it turns back to camp and waits again.
- The "vehicle lost" message only mentions wrecks still on the list when there are some.
- Why: in the Vienna playtest two Bergepanthers in a row were knocked out at a wreck with a T-34-85 parked beside it, and a third on the way to a wreck deep in Deg.

## Perks
| ARV | Perk | What it does |
|---|---|---|
| M32 TRV | 81 mm smoke mortar | One smoke round per wreck, between the wreck and the nearest enemy |
| Bergepanther | Earth spade and 40 t winch | Spade digs in; strips 40% faster |
| T-34-T | Field conversion | Replacement in 20 s instead of 45 |
| Se-Ri | 7.7 mm turret MG | Fires at enemy infantry it can see within 70 studs |

Carried out in `SessionKit.Recovery` (the `PERK` table); described in `TankCatalog` (`Perk`, `PerkText`).

## Boom rig (Recovery)
- The crane is a Model `Recovery.Boom` with `PivotLocal` (root-local foot) and `SwingDeg` (default -28; M32 -125, up and over the bow).
- `rigBoom` welds it to a hinge on a `BoomMotor`. A child Model `Hang` (attribute `HangLocal`) gets its own `HangMotor` and is counter-turned so the hook block keeps hanging. A part `HoistLine` (attributes `From`, `To`, optional `FromFront`) moves to a `LineMotor` on the root and is re-stretched every step by `setBoom`; past 30° it runs from `FromFront`.
- Long swings take up to 72 steps (3.6 s).

## Owner requests (2 Dec)
More detailed TRV models, and fix parts that spin with the road wheels ([[Running Gear]]).

[[Home]]

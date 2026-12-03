---
tags: [combat, crew]
updated: 2026-12-02
---
# Crew

`ServerStorage.Combat.Crew`: War Thunder style crews, with each vehicle carrying its historical crew. Seats are manned in order of importance:

| Seat | Job | Without him |
|---|---|---|
| **D** driver | Drives | The tank can't move |
| **G** gunner | Fires the main gun and coax | They can't fire. Traverse ×0.45 and elevation ×0.6 while someone changes seats |
| **C** commander | Leads the crew | Spotting is slower and nobody rides head-out |
| **L** loader | Loads | The reload is much slower |
| **S#** sub-turret gunners | Man the extra turrets (T-28, T-35, M3 Lee…) | — |

Crewmen move up to fill the more important seats.

## Visuals
- `SPS.HatchCrew`: commanders head-out in hatches.
- `SPS.CrewAnim` and `SPS.GunCrewClient`: towed-gun and Flak crews.
- `SPS.AACrewClient`: AA crews.
- `TankRig.GunCrewman` / `PoseCrew`: crew placement.

Related: [[Damage Modules]], [[Armour and Penetration]].

[[Home]]

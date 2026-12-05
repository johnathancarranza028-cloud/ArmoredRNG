---
tags: [combat, crew]
updated: 2026-12-04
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

## Casualties (4 Dec)
- Crew are hit by the fragments `Combat.Interior` traces through their seats (spall, the round's core, an APHE burst): `Crew.Hit(u, zone, n, textAt, Battle)` takes a list of the exact seats hit.
- **Bail-out:** a crew of 3 or more abandons the tank when fewer than `max(2, ceil(N/2))` are left; any crew when nobody is. Death reason "CREW KNOCKED OUT".
- A fire can overcome a crewman (4.5% a second).
- `Crew.ReloadMul` also includes a damaged breech (`Modules.ReloadMul`).

## Visuals
- `SPS.HatchCrew`: commanders head-out in hatches.
- `SPS.CrewAnim` and `SPS.GunCrewClient`: towed-gun and Flak crews.
- `SPS.AACrewClient`: AA crews.
- `TankRig.GunCrewman` / `PoseCrew`: crew placement.

Related: [[Damage Modules]], [[Armour and Penetration]].

[[Home]]

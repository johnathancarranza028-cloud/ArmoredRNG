---
tags: [campaign, events]
updated: 2026-12-02
---
# Battlefield Events

`SessionKit.Events` (server) and `SPS.EventClient` (banners, red artillery circles, routes).

- Events run on every front from Leningrad on, never in the tutorial.
- Every half day/night cycle (`DayNight.CYCLE / 2` = 7 min), each event rolls its chance. Harder events are rarer, and Invasion and Advance roll only once per full cycle.
- At most one event runs at a time.
- **Artillery:** 6 salvos over about 45 s. Each target gets a red circle 5 s before the shells land, and a direct hit (within 4 studs) kills light or open vehicles.
- Other events include air raids, enemy advances and invasions (see the script for the full list).

Related: [[Day and Night]], [[Air War and Fighters]], [[Reinforcements]].

[[Home]]

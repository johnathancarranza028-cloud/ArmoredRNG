---
tags: [combat, air, ai]
updated: 2026-12-02
---
# Air War and Fighters

- **`SessionKit.AirWar`:** enemy aircraft over the battlefield, for AA guns to find. The planes fly the shared paths in `Squads.Support` (StrafePath, BombPath, CarpetPlane), so the server and client agree. `A.Add{Id, Pos=f(t), Total, HP, Name, Side}`, `A.Active(side)`, `A.Hit`.
- **`SessionKit.Fighters`:** fighter cover and dogfights. `F.Launch(side, n, dur, fac?)`.
  - Each fighter is a 10 Hz simulation of a real fighter: a fixed speed band, a turn-rate limit, and energy lost in hard turns.
  - Flights can be Allied (Anti-CAS) or Axis (intercepting).
- **Visuals:** `SPS.DistantWar` (flak barrages and bomber boxes past the edge of the map), `SPS.AACrewClient`.
- **Models:** `Squads.Aircraft`, built by `Tools.AircraftBuild` / `Tools.StorchBuilder`.
- **Candidates:** `ServerStorage.PlaneCandidates` holds imported kits that are not in use.

## Owner feedback (2 Dec)
Dogfights aren't intense enough: too little shooting, chasing and reversals. Wanted: guns firing in every engagement, tail chases, scissors, reversals and overshoots.

## Planned aircraft damage
- Airframe: spars, skin, cowls, fuselage, tail. Each has its own strength and material (duralumin, steel, armour, plywood, fabric).
- Engine, radiators and fuel: leaks, overheating, power loss, fire (incendiaries).
- Controls: ailerons, elevator, rudder, rods and cables, each of which can lock out an axis.
- Crew: a dead gunner stops turret fire, and a dead pilot ends the flight.

Related: [[Support and Manpower]], [[Damage Modules]].

[[Home]]

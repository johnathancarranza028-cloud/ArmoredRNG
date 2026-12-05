---
tags: [combat, air, ai]
updated: 2026-12-03
---
# Air War and Fighters

- **`SessionKit.AirWar`:** enemy aircraft over the battlefield, for AA guns to find. The planes fly the shared paths in `Squads.Support` (StrafePath, BombPath, CarpetPlane), so the server and client agree. `A.Add{Id, Pos=f(t), Total, HP, Name, Side}`, `A.Active(side)`, `A.Hit`.
- **`SessionKit.Fighters`:** fighter cover and dogfights. `F.Launch(side, n, dur, fac?)`.
  - Each fighter is a 10 Hz simulation of a real fighter: a fixed speed band, a turn-rate limit, and energy lost in hard turns.
  - Flights can be Allied (Anti-CAS) or Axis (intercepting).
- **Visuals:** `SPS.DistantWar` (flak barrages and bomber boxes past the edge of the map), `SPS.AACrewClient`.
- **Models:** `Squads.Aircraft`, built by `Tools.AircraftBuild` / `Tools.StorchBuilder`.
- **Candidates:** `ServerStorage.PlaneCandidates` holds imported kits that are not in use.

## The dogfight (3 Dec 2026)
- **Guns:** a firing solution (sight within atan(4/d) + 0.02 rad of the lead) gets a full 0.6 s burst. A snap shot inside the wider cone gets a 0.3 s squirt at up to 30% of the hit chance. Novices use a 14-stud cone, aces 8. Head-on shots reach 1.4× gun range at 55% of the chance. Guns stay live during Break, Scissors, Reverse and Zoom.
- **Attack:** lead pursuit. A turn fighter that closes too fast does a high yo-yo. Energy fighters stay in a turning fight up to 7.5 s (an ace 9), then zoom.
- **Overshoot:** if the target ends up behind within 170 studs, the fighter does a `Reverse` (a hard roll the other way and pull back onto him). Energy fighters reverse half the time and zoom the rest.
- **Defence:** a break by doctrine (Break, Split-S, Spiral, Hineri, Thach Weave, Dive). When the attacker overshoots, the defender reverses onto him. If the attacker is close and closing slowly, a turn fighter or the better roller goes into rolling `Scissors` instead.
- **`F.Stats`** counts bursts, hits, kills, overshoots, reversals, scissors and escapes. A 4 vs 4 for 90 s gives about 75 bursts, 20 reversals and a few scissors.

## Owner feedback (2 Dec)
Dogfights aren't intense enough: too little shooting, chasing and reversals. Wanted: guns firing in every engagement, tail chases, scissors, reversals and overshoots. **Done 3 Dec** (above).

## Aircraft damage (components)
`SessionKit.AirWar`: every aircraft is a set of components, each with a share of the airframe's strength. Which one a burst hits depends on the aspect (`ASPECT`: tail, side, head-on).
- **Engine:** smoke, power loss, then it seizes or catches fire.
- **Fuel:** a leak (white vapour); incendiaries and HE can set it alight; an unchecked fire blows the tank or burns a wing off.
- **Wings / Tail:** shredded, then shot away.
- **Pilot:** wounded, then killed (armour plate on the sturdy types).
- **Radiator** (4 Dec): liquid-cooled engines only (`LIQUID`: Merlin, DB 60x, Jumo, Allison, Klimov and Ha-40 types). Holed, it streams white glycol (`SupportClient` `H.PlaneDamage` "Coolant"), the engine overheats after 8-16 s and seizes 8-18 s later. Radials take those rounds in the engine.
- **Controls** (4 Dec): cables cut, the fighter's turn rate is ×0.55 (`pl.ControlsHurt` in `Fighters`) and it limps home; shot away, it spins in.
- **Gunners** (4 Dec): types with `S.Defence` stations; a hit gunner (`pl.GunnerDown[station]`) stops firing. Single-seaters take those rounds in the fuselage.

Still to do: airframe materials (duralumin, steel, plywood, fabric) and separate aileron/elevator/rudder lock-outs.

Related: [[Support and Manpower]], [[Damage Modules]].

[[Home]]

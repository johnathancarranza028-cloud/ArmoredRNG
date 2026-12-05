---
tags: [combat, air, ai]
updated: 2026-12-04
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

### Materials (4 Dec)
`SKIN` lists what each type's wings (`Wing`), fuselage and tail (`Fuse`) and engine/cockpit/tank area (`Core`) are built of; anything not listed is duralumin. `MAT` scales the damage a class of round does to that component:

| Material | mg | hmg | cannon | heavy | flak | Types |
|---|---|---|---|---|---|---|
| fabric | 1 | 1 | 0.7 | 0.75 | 0.8 | Hurricane rear fuselage, Storch, I-16 wings, Yak-3/9 rear fuselage |
| wood | 0.85 | 0.9 | 1.1 | 1.1 | 1 | Mosquito, La-5, Yak-3/9 wings, I-16 fuselage, Me 163 wing, R-10, IL-2 rear fuselage |
| steel | 0.2 | 0.45 | 0.8 | 1 | 0.55 | IL-2 armoured box (engine, cockpit, tanks, radiator) |

Wooden wings burn a little more readily (fire chance ×1.15); steel also cuts the chance a round starts a fire.

### Control surfaces (4 Dec)
`pl.Jam` holds jammed surfaces. A burst into a wing can jam the aileron (4% for rifle calibre, 10% otherwise); into the tail, the elevator or rudder (6% / 14%); cut controls always jam one of the three. In `Fighters`:
- **Aileron:** turn ×0.6 (it skids round on the rudder).
- **Elevator:** turn ×0.5 and it can barely climb or dive (flight path held within about ±7°).
- **Rudder:** turn ×0.9 and the sight wanders (aim error +0.03 rad).
Any jam sends it limping home.

## Models
- **Blender-built types** (4 Dec, v1535): MiG-3, Pe-3, Beaufighter, Potez 631, Ki-44.
  - Built by `tools/blender/aircraft_kit.py` + `aircraft_planes.py` (repo; run in Blender, which writes the GLBs, renders and outline dumps to `Documents/ArmoredRNG Aircraft`). Traced from scale three-views, checked against War Thunder's Sketchfab models with `tools/blender/overlay.py`.
  - In Studio: File > Import the GLBs, then nose to -Z, ×1.55, `Core` PrimaryPart, region names `Skin` / `LWing_Skin` / `RWing_Skin` / `Tail_Skin`, `Spin` + `SpinHub` on `Prop<n>` and `Spinner<n>`, a `PropBlur` disc per prop, flat colours set from the GLB materials (the importer drops them). The part-built versions are in `ServerStorage.ModelSources.<id>_Parts`.
  - Exhausts, cockpits, propellers checked against photos (v1539): Beaufighter long outboard pipes, Ki-44 recessed outlets, Potez under-nacelle pipes and pointed spinners, instrument dials by layout (`DIALS` in `aircraft_planes.py`). Crew figures unchanged.
  - Paint (v1537): panel lines and control-surface gaps, per-aircraft camouflage polygons (Beaufighter traced from a 252 Squadron profile), light wear; `tools/blender/aircraft_detail.py`.
  - Details (v1536): exhaust stubs with soot staining, instrument panels and sights, goggles, shaped and twisted propeller blades.
  - No landing gear yet (owner's call pending).
  - Reference sheets: the "Aircraft reference" Design artifact.
- **Part-built types** (Dec 2026, now replaced by the Blender ones above): `ServerStorage.Tools.FighterKit` builds them from real dimensions: lofted fuselage rings, airfoil wings and tail surfaces, spinning props, period camouflage and markings. The skin is unioned per colour and region (`LWing_` / `RWing_` / `Tail_`, so a wing can still come off whole), so each plane is 23-42 parts.
  - **MiG-3:** PVO interceptor, 1941 (Moscow, Leningrad).
  - **Pe-3:** USSR heavy fighter, 1941-42.
  - **Beaufighter Mk IC:** RAF heavy fighter, 1941-42 (Alamein); the Mosquito from 1943.
  - **Potez 631:** French heavy fighter, 1940.
  - **Ki-44-II Shoki:** interceptor over Tokyo.

  The Ki-102 now flies as Japan's heavy fighter from 1944.
- **Heavy fighters in battle** (v1543)- **Matchups by front** (v1551): see the 5 Dec Changelog entry; the per-front tables are `S.InterceptorByFront`, `S.HeavyByFront` (false = none there) and `S.NoJets`.
: one squadron of every escort of 3+ squadrons (`F.Squadrons`, `heavyK`), marked `pl.Heavy`, flown boom and zoom (`doctrineOf`: style Energy, escapes Dive / Break / Dive).
  - Balance check (Alamein 1942, 3 trials each, escort of 3 squadrons vs a scramble of 5, 45 s): with heavies (Beaufighter x4 + Spitfire x8 vs Bf 110 x4 + Bf 109 x16) the escort lost 4 of 35 and the Germans 7 of 59; without (Spitfires vs Bf 109s only) the escort lost 14 of 36 and the Germans 3 of 59. Small sample: read it as "the air raid escort does no worse, probably a little better", mostly because the enemy's scramble also loses a squadron of single-seaters to its Bf 110s.
  - Retest after the pull-out fix (5 Dec, 20 fights at Alamein, alternating): with heavies the escort lost 17 of 120 and the Germans 23 of 197; without, 25 of 119 and 34 of 199. The exchange ratio is the same (1.35 vs 1.36 German losses per British); fights are a bit less deadly for both sides with heavies (they don't turn-fight). Heavies' own losses: Beaufighter 3 of 40, Bf 110 2 of 40, against Spitfire 14 of 80 and Bf 109 21 of 157. Read: balanced.
  - Performance: same number of aircraft (the heavy squadron replaces one, it doesn't add one); the new models are lighter than most (Beaufighter 30 parts vs Spitfire 54). Measured in Studio Play: 28 fighters up cost about 7 FPS (39.5 -> 32.5) on the owner's PC, with or without the heavies.
- **Ki-102 Otsu** (4 Dec): IJAAF dark green (62,72,44) all over, brown propellers, red hinomaru top and bottom on the wings and white-bordered ones on the rear fuselage.
- Bombs: see [[Bomb Models]].

Related: [[Support and Manpower]], [[Damage Modules]].

[[Home]]

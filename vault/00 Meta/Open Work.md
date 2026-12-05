---
tags: [meta, todo]
updated: 2026-12-02
---
# Open Work

The owner's open requests, as of 2 Dec 2026. Tick them off here and record each fix in [[Changelog]] and [[Bug Log]].

- [x] Turret audit: rings, wrong-group parts, casemate arcs ([[Turret and Gun Rig]]).
- [x] Running gear: parts that move with the road wheels but shouldn't (Sherman TRV and others) ([[Running Gear]]).
- [x] M4S, M4A3 76W and the M32 TRV: spinning road wheels (GearKit with the Sherman wheel meshes).
- [x] A ball-shaped bush (a green sphere) in the Pacific base camp (and 1,607 more on 12 fronts, all replaced) breaks the "foliage is real tree models" rule ([[Map Building Tools]], BushDetail).
- [x] M32 TRV rebuilt in detail, to a design sheet ([[Recovery ARV]]).
- [x] Bergepanther, T-34-T and Se-Ri rebuilt in detail, plus a perk for each ARV ([[Recovery ARV]]).
- [x] Watch the ARV perks in a real recovery run (4 Dec, Bergepanther on Vienna: it was knocked out at every wreck still covered by enemy armour; now it waits until the wreck is clear, see [[Recovery ARV]]). M32 smoke, T-34-T and Se-Ri MG still unseen in a live run.
- [ ] Performance: 200+ FPS on PC, 60 on console and mobile. Explain the frame destroyers ([[Performance]]). 3 Dec: frame destroyers measured and explained, PerfLOD in (v1496); still to do: confirm FPS on real devices, lighter heavy-tank meshes.
- [x] Dogfights: more shooting, chasing and reversals ([[Air War and Fighters]]). Done 3 Dec (v1499).
- [x] Destroyed tracks float, and a second track model pops up. They should stay on the tank and come off properly ([[Damage Modules]]).
- [x] Side hits on the track: the track wrongly stops a shot that should go through the side plate ([[Armour and Penetration]]).
- [x] The stuck Pz II: nose-first in the snowbank.
- [x] Enemy tanks inside hills: they can't be targeted but can shoot out ([[Enemy Armour]]).
- [x] Tunisia (and every front): a big gap between the base camp and the battlefield ([[Area System]]).
- [x] Crate opening: map ground showing above the crate pad, and the light is too bright ([[Crate Opening]]).
- [x] Modular, component-based damage replacing HP, for tanks and aircraft (done 4 Dec; airframe materials still open, see [[Air War and Fighters]]). Real ammo types: AP, APC, APBC, APCBC, APHE, APCR, APDS ([[Damage Modules]], [[Armour and Penetration]]).
- [ ] Playtest the whole WW2 campaign and try to win. *4 Dec: Vienna played for ~25 min over three sessions; 3 of 21 points taken on AUTO in 11 min, so the front is winnable but slow. Findings below.*
- [ ] Design call (owner): a repaired tank drives straight back to its last order alone, so on a contested point the platoon re-enters one tank at a time and is picked off (Panther A killed 6 times in 10 min on Seregelyes). Option: it waits in camp for the others when its point is enemy-held ([[Squad Commands]]).
- [ ] Balance (owner): Vienna's first point Seregelyes has no defenders but sits 64 studs from camp between Lake Velence and Sarkeresztur, both 80 studs off with T-34-85s. Light vehicles (the 251/22) die before they reach it, and the counter-attack lands 4 vehicles on it within a minute of capture ([[Enemy Armour]], [[Reinforcements]]).
- [x] Four fake-player agents: a speedrunner, a hacker, a button-mashing kid and a bored player. Fix what they break. (4 Dec: tutorial rebuilt, AUTO gate, slot dead end, Daily Reward, map/window stacking. See [[Tutorial]].)
- [ ] From the testers, not fixed yet:
  - Escape doesn't close HQ windows (Index, Factory); the Tank Works menu stays on screen after F puts you in a tank; HQ hotkeys (M, C) do nothing while driving.
  - Tutorial pointer leftovers: a dim shade and thin line after the map closes; the CLICK word sits on the tab bar above the arrow; H hides the tutorial with no hint for bringing it back.
  - Crate reveal: "84 mm penetration" in the header vs 66 mm on the bar (M3 Stuart); quitter saw COMMON on the reveal but Rare in the inventory (LVT(A)-1).
  - Command Bunker (Pacific): a small open-top bunker on the straight line from camp to the exit gate; a character that hops in has to jump out.
  - Hacker (low): player position isn't clamped (no gain found); `ClientDiag` takes long strings (logged only).
- [ ] Old items:
  - Retire the T-35 film?
  - Kamikaze before Leyte?
  - Camo nets blocking sights.
  - Floating craters.
  - Japanese bomb models.
  - Ki-102 repaint.
  - Missing aircraft: Beaufighter, Whirlwind, Pe-3, Potez, Ki-44, MiG-3.

[[Home]]

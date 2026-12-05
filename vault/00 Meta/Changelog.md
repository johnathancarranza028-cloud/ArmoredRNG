---
tags: [meta, log]
updated: 2026-12-04
---
# Changelog

Every change to the game, newest first. One bullet per change: what changed, and in which script, model or tool.


## 2026-12-04
- **Saved v1525. Tester leftovers, old items, aircraft materials, heavy-tank shadows, repaired tanks regroup, new bomb models.**
  - **Escape closes HQ windows** (`SPS.FactoryClient`, `SPS.MenuClient`): Escape is checked before the `gameProcessed` early-out. The Tank Works menu closes when you take the wheel (`Driving` attribute).
  - **Crate reveal penetration** (`SPS.MenuClient` `GunText`): the header shows the tank's own `t.Pen` (the same figure as the bar), not the gun table's.
  - **Tutorial** (`SPS.Tutorial`): a "TUTORIAL [H]" tab brings it back after H hides it; the spotlight shade is cut on whole pixels (no thin line); the CLICK word sits beside a ▼ arrow, not on the tab bar above it; while you're driving, order steps point at the DRIVE button / F first.
  - **Command Bunker** (Pacific map, `Buildings.CommandBunker.CharacterRoof`): an invisible, characters-only lid on the open top, so nobody hops in and gets stuck.
  - **`ServerScriptService.ClientDiagLog`**: the report tag is cut to 12 letters and digits.
  - **Kamikaze only from Leyte** (`Squads.Support` `S.KamikazeOK`, `SessionKit.SupportServer`, `SessionKit.Events`): before October 1944 (any front but Leyte, year < 1945) the Japanese "ground pound" is a glide-bombing run by A6M2s that drops its bomb and flies on.
  - **Camo nets no longer block your sight** (`SPS.NetSway`, `SPS.TankDriver`): each net's holder in `workspace.NetFX` carries an `Of` link to its vehicle; driving a tank hides its own net.
  - **Craters sit in the ground** (`SessionKit.Destruction` `D.Crater`, `SPS.CraterClient`): clods are raycast onto the terrain; an undug crater bowl is lowered to the lowest ground under its rim (8 samples, at most 0.4 R).
  - **Bomb models** (`ReplicatedStorage.Squads.Bombs.Japan` rebuilt, `Bombs.UK` new): Navy Type 98 No. 25 (250 kg) and the British 500 lb MC Mk I-IV, to the new reference sheets. See [[Bomb Models]].
  - **Ki-102 repaint** (`Squads.Aircraft.Ki102`): IJAAF dark green (62,72,44) over the whole airframe, brown propellers, black details, red hinomaru on both wing surfaces and white-bordered ones on the rear fuselage.
  - **Airframe materials and control-surface jams** (`SessionKit.AirWar` `SKIN`/`MAT`/`jam`, `SessionKit.Fighters`). See [[Air War and Fighters]].
  - **Heavy-tank shadows** (`SPS.PerfLOD` `HEAVY`; `Squads.TankPreviews.T95` running gear `CastShadow` off): the T26E4, M36, M26 and T95 drop their shadows at 0.55-0.6 of the normal distance. See [[Performance]].
  - **Repaired tanks regroup** (`SessionKit.SquadServer` `ReviveNow`): a repaired tank won't drive alone into a point the enemy still holds; it waits at camp and says why. See [[Squad Commands]].
- **Saved v1518. Tutorial rebuilt after four fake-player playtests; menu fixes.** See [[Tutorial]].
  - `SPS.Tutorial`: 11 steps -> 8. Map + first order merged; ambush, repair and payback come before the shop; the shop is one step ("Buy slot #2, then open a crate"). SKIP's confirm window 3 s -> 5 s.
  - `SessionKit.TutorialServer`: the ambush starts 5 s after the truck is killed (it waited for slot #2); sets `Tut_Done` when the island is cleared.
  - `ServerStorage.Profiles`: new `P.TutorialSlot2` (the first crate's tank fills slot #2 on its own, in the field too); `autoFill` off on the tutorial front; `SetSlot` rejects a NaN slot.
  - `SessionKit.SquadServer`: AUTO refused on the tutorial front until the ambush is done; AUTO off clears `AutoStatus`.
  - `SPS.SquadClient`: the "AUTO: taking ..." hint goes back to the selection hint when AUTO is switched off; the theatre map closes when an HQ window opens.
  - `SPS.MenuClient`: Daily Reward waits for the end of the tutorial front; Escape, Space or a click on the shade also close it (and still claim).
- **Saved v1514. Fixes from the Vienna campaign playtest.**
  - **Recovery vehicle waits for covered wrecks** (`SessionKit.Recovery`): won't drive to a wreck an enemy tank, TD or AT gun still covers (within 60 studs, or 110 with line of sight); takes an uncovered one first or waits in camp (`RecoveryState` `Waiting`) with the reason; turns back if a threat appears on the way. See [[Recovery ARV]].
  - **Clicking an enemy wreck under one of yours** (`StarterPlayerScripts.SquadClient` `worldClick`): a knocked-out tank of yours no longer catches the click (its invisible track parts selected it), so the wreck behind it can be queued for recovery.
  - **Event cards no longer cover the support aiming banner** (`StarterPlayerScripts.EventClient`): while a call-in is being aimed the cards move below the banner (y 118 instead of 92).
  - **Zone names no longer stack along the horizon** (`StarterPlayerScripts.FlagClient`): a farther name whose 180 x 40 px label would overlap a nearer one is hidden until the view changes (`cullLabels`, every 0.15 s).
- **Saved v1511. Modular damage replaces HP for tanks; real ammo families.** See [[Damage Modules]], [[Armour and Penetration]], [[Crew]].
  - New `ServerStorage.Combat.Interior`: box layout of crew, modules, ammo racks and fuel tanks per vehicle; traces the core, the spall cone per family and APHE fragment bursts.
  - `Combat.Modules`: new Transmission, Traverse, Breech, Elevation and Optics modules with their penalties; a second engine hit wrecks it; `M.NAMES`.
  - `Combat.Crew`: hits exact seats; crews bail out when more than half are down.
  - `Squads.TankCatalog`: `FAMILY_BEHAVIOUR`, `FamilyOf`; `ShellGun` sets family, cap, ballistic cap, shatter and sabot behaviour and the popup label.
  - `SessionKit.Battle`: shatter check, crewed vehicles take 0.4 structure damage and die by interior effects (ammo, crew, fire, burst); popups show the round's real designation.
  - `SessionKit.TankCombat`: traverse, spread and fire effects; fire burns HP and crew. `StarterPlayerScripts.DamageFX`: tank fire effect (`Burning`). `SessionKit.SquadServer`: repair feed names.
  - Interior ammo-rack chance lowered to core 15% / spall `e × 0.035` after the harness showed racks deciding most kills.
- **Aircraft: radiator, controls and gunner components** (`SessionKit.AirWar`, `SessionKit.Fighters`, `StarterPlayerScripts.SupportClient`). Liquid-cooled engines leak glycol and seize; cut controls slow a fighter's turn ×0.55; a hit gunner's station falls silent (Fighters already read `GunnerDown`, but nothing set it). See [[Air War and Fighters]].

## 2026-12-03
- **Saved v1499. Dogfights: more shooting, chasing, overshoots, reversals and scissors** (`SessionKit.Fighters`).
  - **Guns:** a snap-shot cone round the firing solution, 14 studs wide off the lead (8 for an ace). Pilots fire as the target slides through the nose, in turns, reversals and head-on passes. Snap shots are half-length squirts with up to 30% of a full burst's hit chance. Range is up to 1.25× (1.4× head-on), and bursts come every 0.45-1 s instead of every 0.8-1.4 s. The guns stay live during break, scissors, reversal and zoom.
  - **Chasing:** energy fighters stay in a turning fight for 7.5 s (an ace 9) before zooming away; it was 4.5 s.
  - **Overshoot:** a fighter that flies past its target reverses onto it. Turn fighters always do; energy fighters half the time, otherwise they zoom.
  - **Reversal:** a fighter breaking away turns onto the man behind it when he overshoots. The break is held up to 3.2 s (was 1.8 s), until he overshoots.
  - **Scissors:** when the man behind is close and closing slowly, a turn fighter, or the better roller, rolls into scissors: alternating reversals, nose up and over, throttle back.
  - **Stats:** new `F.Stats` counters. A 4 vs 4 for 90 s on Normandy went from 19 bursts, 4 hits and no reversals to 75-77 bursts, 5-9 hits, 1-4 kills, 18-25 overshoots, 13-22 reversals and 5 scissors.
- **Saved v1496. New `StarterPlayerScripts.PerfLOD`: distance detail for vehicles, soldiers and lamps.** Past 160 studs, vehicles stop casting shadows; their tiny parts (under 0.6 studs) aren't drawn past 240. Past 55 studs, soldiers stop casting shadows; their kit isn't drawn past 75 (the helmet stays). Only the 6 nearest lamps throw shadows. The outskirts cast no shadows. Distances are scaled down on console, mobile, Low and Potato. On Normandy: triangles 11.5M → 6.7M, draw batches 4,300 → 2,700, shadow lamps 21 → 3. See [[Performance]].
- **Saved v1493. Turret sweep of all 112 turreted vehicles: parts that didn't turn with the turret, see-through gaps, off-centre turret rings.** Every template in `ServerStorage.TankTemplates` was turned about its `Turret.RingCentre` (0, 90, 135, 180 degrees) and checked from directly above and from the front; a script also flagged any non-turret part standing inside the turret's swept volume.
  - **M6A1** (`TankTemplates.M6A1_Small`, `TankPreviews.M6A1`): the bedroll mesh (`HullDetail3`, one mesh covering the turret-back rolls and the hull-side rolls, sitting in the hull) split in two with segment_mesh: `Turret.TurretBedroll` now turns with the turret, `DeckRoll` stays on the hull side. `HullDetail1`, an exact duplicate of it, deleted. New `Turret.Gun.MantletRotor` (a 1.45 x 0.72 cylinder, gun metal) fills the open mantlet slot so the hollow turret no longer shows round the gun.
  - **Churchill VII and Crocodile**: the turret-rear stowage bin (`HullDetail1`) was in the hull and stayed behind when the turret turned; moved into `Turret` as `TurretStowage`.
  - **Turán II**: the Schürzen plates round the turret and along the hull were 60% transparent (you could see through them); now solid, hull green, metal.
  - **Turret ring centres re-measured** (new ring finder: turret removed, the opening in the hull roof ray-cast at 0.08-stud steps): Calliope, Cromwell, Firefly, IS-1, IS-2, M6A1, Pz 35(t), Type 89, Pz III F and Chi-Ha. Their turrets swung off the ring and opened a gap onto the hull interior when turned; they now turn in place. Previews updated to match.

## 2026-12-02
- **Saved v1483. Ball shrubs replaced with real foliage on every front.** 1,608 shrubs and hedgerows built of sphere parts (12,024 parts) in `Areas.*` are now 1,952 foliage meshes from `Squads.CutsceneProps`, picked per front: ferns, plants and Shrub7 in the Pacific fronts, Shrub7 in Tunisia, Shrub3-6 in Europe and Russia. Model names and attributes kept (`Shrub`, `Hedgerow`); hedgerows get several bushes along their bank. Also about 10,000 fewer parts in the world.
- **Saved v1482. Combat and map bug fixes.**
  - **Shots through the track** (`SessionKit.Battle`): new `GearThrough` and `IsHERound`. A solid round that hits the track or road wheels loses the track's armour (20 mm, 25 mm on heavies, 12 mm wheels, taken at the strike angle) and carries on into the hull side; APHE's charge is spent on the track; HE and HEAT still burst on it. The track can still be broken by the same hit.
  - **Thrown track** (`StarterPlayerScripts.DamageFX`, `TankFX`): the run left under the wheels rides with the hull every frame (`RideConn`); repairs roll the links back onto the hull where it is now; a wreck keeps its thrown track on the ground. DamageFX sets a local `TrackThrownSide`, so TankFX keeps its own chain on that side hidden (no second track).
  - **Tanks inside hills** (`SessionKit.EnemyArmor`): `buriedLift` ray-casts the terrain from above; vehicles are never spawned inside a hill and are lifted onto the surface if they end up in one. (`TankCombat.canSeeContact`): a vehicle whose centre is hidden but whose turret top is visible counts as seen, so sight is symmetric.
  - **Tunisia camp gap**: a 38-stud sand ramp filled from the camp's front edge down to the desert (Terrain), and the M4A1 wreck on it set back on the ground. Every other front checked from the camp edge out: no other gap (the Japanese fronts' camps step at most 5.5 studs over terrain).
  - **Stuck Pz II** (Moscow `Props.StuckPzII`): driven nose-first into the snowbank, 14 degrees nose down, bow buried, tail out. The slope round it rebuilt clean (a stray snow voxel had made a spike).
  - **Crate opening** (`Squads.CrateCinematic`): the front's outskirts (built up to a minute after joining) are now put away even when they arrive during the scene - Leningrad's snow fields had risen over the pad; floodlights 7 -> 1.6 and range 60 -> 55, lens glow toned down, bloom 0.55 -> 0.3.
- **Saved v1476. Every painted ARV part is textured.** `ARVBuilder.skinAll` now textures every part in the hull paint or seam tone (seam tone = the same texture tinted to 72%), round parts included (boom tubes, turret, ring cover, hatches); only tiny bits under 0.2 studs stay plain. Textures per vehicle: M32 486, Bergepanther 540, T-34-T 180, Se-Ri 186; 0 untextured painted parts.
- **Saved v1474. ARV perks, and the Bergepanther, T-34-T and Se-Ri rebuilt in detail.**
  - **Perks** (`ServerStorage.SessionKit.Recovery`; names and text in `TankCatalog` as `Perk` / `PerkText` on each `ARV_*`):
    - M32: one 81 mm smoke round per wreck, lobbed from the mortar to burst between the wreck and the nearest enemy (`Battle.AddSmoke`, the TankSmoke effect).
    - Bergepanther: the spade swings down and digs in; wrecks stripped 40% faster.
    - T-34-T: a replacement rolls out in 20 s instead of 45.
    - Se-Ri: the turret MG traverses onto enemy infantry it can see within 70 studs and fires 6-round bursts (30% hits, 22 damage).
    - New in Recovery: `rigPivot` (any gear Model with `PivotLocal` on its own motor), `nearestThreat`, `smokeRound`, `swingSpade`, `mgLoop`; the roll-out message names the perk.
  - **Models** (`ServerStorage.Tools.ARVBuilder`, templates `VehicleTemplates.ARV_Germany / _USSR / _Japan`):
    - Shared: `skin` / `skinAll` (each hull's own texture on the flat plates; per-spec `Patch`, `Solid`), `lowUnder` / `highUnder` (sit gear on the ray-cast hull), `glacisLinks`, `tubeJib` (a tube crane with a hanging hook block and a stretching hoist line), `sideCables`, `towBar`.
    - Bergepanther: armour-and-timber box, 40 t winch with its rope to a rear fairlead, 2 cm KwK 38 on a pedestal, MG 42 on the right rail, jib crane stowed along the left rail, timber baulks, the earth spade on long arms pivoting on brackets outside the hull (Model `Spade`, `SwingDeg` 50), glacis track, tow coupling.
    - T-34-T: ring plated and bolted with a hatch, timber platform on bearers with a tarp load and two fuel drums, side tow cables, unditching log on the rear plate, toolboxes, glacis track, tow bar. No crane.
    - Se-Ri: riveted MG turret on the old ring (Model `MGTurret`, `MGMuzzle`), collapsible jib along the left clear of the turret, winch on the rear deck, bow fairlead, side tow cables, tow bar.
- **Design canvas** renamed "ARV Model Reference", with a third board: the four ARVs and their perks.
- **Saved v1469. M32 TRV wears the Sherman hull's own texture.** `ServerStorage.Tools.ARVBuilder` (M32): a skin pass puts a `Texture` ("HullSkin") of the hull's atlas on every face of the flat plates (turret body, glacis and side wedges, corners, roof, brackets and tapers, hatch doors, fairleads, boom head, mortar mount, periscopes), each showing only a plain painted, weathered patch of the atlas, unstretched, in the hull's Plastic material. Round parts are plain Plastic in the patch's lit colour (88, 86, 70); the boom tubes went from near-black to olive. 174 textures on `VehicleTemplates.ARV_US`.
- **Saved v1467. M32 TRV rebuilt to a design sheet** (the "M32 TRV Model Reference" Design canvas: side, plan and front views, then in-game captures). `ServerStorage.Tools.ARVBuilder` (M32 style), template `VehicleTemplates.ARV_US` rebuilt (397 gear parts):
  - Fixed welded turret: sloped front plate, sides leaning in, corner wedges, roof plate, weld beads, lifting eyes, pistol ports, stowage rail.
  - Commander's hatch on a low ring mount with the .50 cal M2 (carriage, cradle, receiver, jacket, ammo can); the operator's split hatch; two M6 periscope guards.
  - 81 mm M1 smoke mortar on the roof's front left, fixed forward at 45°.
  - A-frame boom of two steel tubes (was a lattice truss) on tapered brackets on the front deck, laid back over the turret onto a two-post rest with rubber pads; crosshead, cheek plates, sheave; hook block on two falls.
  - Hoist line to a fairlead on the turret rear; a bow fairlead on the glacis for the working line.
  - Spare track links laid flat on the glacis, clear of the bow MG; jerrycans and a smoke-round box on the engine deck; wire tow ropes on hooks on the rear plate (the side coils that sat on the bedrolls are gone; the external winch is gone - it is inside).
  - Paint matched to the weathered hull (82, 84, 66) instead of the flat catalog green.
- **ARVBuilder: real hull surfaces.** New `surf(x, z)` and `backAt(x, y)` ray-cast the hull (the clone is parented to the workspace while it's built); the M32 places everything with them. `trackLinks` takes a width. `towGear(noSideCoils)`.
- **Recovery: booms can carry a hanging hook block and a stretching line.** `ServerStorage.SessionKit.Recovery`: `rigBoom` hangs a boom's `Hang` model on its own motor and moves `HoistLine` to a root motor; new `setBoom` counter-turns the block and re-runs the line each step (from `FromFront` once past 30°); the swing angle is the boom's `SwingDeg` (M32: -125°, up and over the front); longer swings take more steps.
- **Saved v1449.** Films: the generic battle engine and 12 battle films: TigerP, NbFz, T3457, SU100, Brummbar, SU152, StuIG33B, plus the WHAT IF films IS3, Maus, PantherII, M6A1 and T95.
- **Dragon's teeth** in [[Cutscene Battle Engine]] are now truncated concrete pyramids: one `Teeth` model, 3 rows.
- **Town rubble** is now heaps of broken blocks and brick instead of smooth domes.
- **Town look** has lifted exposure and ambient, so side shots read.
- **Bridge env:** no house is spawned on the second target.
- **Text fixes:**
  - Maus end card: "the Soviets rebuilt one - it stands at Kubinka".
  - T95 card date: Autumn 1944.
- **Turret audit (all 111 turreted templates, checked top-down with the turret at 0° and 90°).** All in `ServerStorage.TankTemplates`:
  - `RingCentre` measured for 12 templates that had none: M10, T-34 1940/42/43, Pz II, Char B1 bis, Panther D, Pz IV H, M4A1 76W, Pz I, Chi-Ha Kai, O-I.
  - **Puma:** `TurretBase` was the hull's rear deck. It is now the turret shell, the old part is `HullRear` in the hull, and the ring is re-measured.
  - **Cromwell and Firefly:** the turret and gun were modelled rotated 70° and pitched 20°. Both were rotated back about the ring and levelled about the trunnion.
  - **M24:** the hull deck and two hull fittings were in the turret group, so they turned with it. Moved to the hull.
  - **M18:** two turret-basket pieces (rear bustle and ring guard) were in the hull, so they didn't turn. Moved to the turret.
  - **Jagdtiger:** the side spare-track rack was in the gun group, so it swung with the gun. Moved to the hull.
  - **Tiger E, Tiger (Japan) and Tiger H:** hull-side decor strips were in the turret group. Moved to the hull.
- **`SessionKit.TankRig`:** casemate guns pivot at their mount (see [[Design Decisions]]).
- **`Squads.Upgrades`, `SessionKit.TankCombat` and `SessionKit.SquadServer`:** Gun Crew Drill now gives laying speed (`LayMul`), not extra arc.
- **Saved v1455.**
- **`Combat.WheelRig`: only real running gear spins.**
  - An unnamed round part on a tracked vehicle must sit in its Track box's band.
  - A part sticking out above the track's top is accepted only if it's a small return roller, or a sprocket or idler at the very end of its side's run of wheels.
  - New excluded names: transmission, winch, drum, reel, spool, cable, jack, crane, boom, cap, headlight, periscope.
  - Tracked vehicles never get a lorry-style whole-axle mesh.
  - Towed guns are exempt from the track rule.
- **`VehicleTemplates`:** `Drive = Tracked` set on the four ARVs, Wirbelwind and Ostwind; `Drive = Halftrack` on the M3/M13/M15 halftracks, Sd.Kfz. 251 and 8, and Ho-Ha.
- **ARV_US (M32 TRV):** got the Sherman's track profile (`Prof*`), so its link tracks follow the right shape.
- **Tried and reverted:** GearKit part wheels on M4S and M4A3 76W, laid out from a guessed spec. Their real wheels were still showing underneath, so the wheels doubled.
- **M4S, M4A3 76W and ARV_US (M32 TRV) now have spinning road wheels.**
  - The baked running gear comes in three both-sides meshes: road wheels (7286253981), sprockets (7286239151) and idlers (7286242455).
  - Those three are tagged `GearMesh = 1` and hidden while the built gear is out.
  - The 6 road wheels per side, the sprocket and the idler were measured from those meshes (side-on silhouette) into `Gear`, with `WheelSet = Sherman` (the real Sherman wheel meshes).
  - The baked VVSS brackets and arms (part of the hull mesh) stay, so no `GearBogie` is built over them.
  - Checked in play: single wheels lined up under the brackets, and they turn when the tank moves.
- **Saved v1462.**
- **This vault created**, plus `CLAUDE.md` and the Graphify knowledge graph.
- **Graphify Cloud connected** (MCP, `api.graphify.com/mcp`, workspace johnathan-s-workspace-8fc3bf):
  - All 261 live scripts exported from Studio (`ServerStorage._ScriptExport` → `ArmoredRNG_scripts.rbxmx`, folder deleted afterwards).
  - Pushed as `.lua` files, with this vault, to the private repo `johnathancarranza028-cloud/ArmoredRNG` (commit e4fe3df).
  - Indexed and ready.

[[Home]]

---
tags: [meta, bugs]
updated: 2026-12-04
---
# Bug Log

Every bug fixed, with its **cause**. Format: symptom → cause → fix → where.

## 2026-12-05
- **Turrets in 14 films sounded like metal tapping; the Panther Sperber film had a fast metallic tapping.** Cause: the films' turret sound `SND.Gear` pointed at "Metal Impacts 3: multiple hits, rattles" (9116684830), not a motor, and `CutscenePantherSperber` L129 looped it at 2.2× by the camera as the IR-sight hum. Fix: a servo whir (9125924586) for powered turrets, a transformer hum for the IR sight, silence for hand-laid mounts. Where: `LegendaryCutscenes` L39 and the film modules listed in the Changelog (v1570).
- **On console, RT fired and also switched AUTO.** Cause (confirmed in Play): when the driven tank was lost or you climbed out with B, the server cleared `Driving`; the next RT reached `SquadClient`'s pad handler, whose only guard was that attribute, and ran `toggleAuto()`. Fix: `InputContext` keeps "Driving" for 1.5 s after the attribute clears and after a drive request. Where: `SquadClient`, `Squads.InputContext` (v1567).
- **R3 while driving opened the scoreboard as well as artillery aim.** Cause: `PlayerBoard`'s InputBegan had no driving check. Fix: scoreboard moved to hold View; R3 removed from it. Where: `PlayerBoard`, `GamepadControls` (v1567).
- **Tanks stopped acting on AUTO after you commanded one.** Cause (probable): any manual order (MoveTo, Return, a ground order) set `sq.AutoPauseUntil = now + 25`, pausing AUTO for the whole platoon while the button still read ON. Selecting and Target never changed AUTO (tested). Fix: a per-unit 25 s hold (`u.AutoHoldUntil`). Where: `SessionKit.SquadServer` (v1567).
- **Chi-Ri film threw a script error mid-film.** Cause: `for _, e in hg do` iterated the table's named fields too, including `hg.Pivot` (a CFrame), so `e.Part` was read off a CFrame. Fix: `ipairs(hg)`, which walks only the list part. Where: `ReplicatedStorage.Squads.CutsceneChiRi` L248 (v1560).


## 2026-12-04
- **Fighters dived at the ground and "bounced" back up.** Cause: the pull-up margin was a flat 6 studs on a deck run (40 up high), far less than a 60° dive at 100-140 studs/s needs to round out; the aircraft went through the floor and `nv.Y` was snapped to +0.12 in one 0.1 s tick. Fix: the margin is the real pull-out height from speed, turn rate and dive angle; below the floor it rotates up at 1.6× its turn rate (a hard snap only below 40% of the floor, never seen in testing); deck-run dive 50°. Where: `SessionKit.Fighters` (the floor block before `rotateToward`).
- **Black Prince, Churchill VII, Crocodile, TOG II and Comet had broken tracks** (links hanging under the hull, bogies showing, the top run missing). Cause: TankFX's link chain is built round the wheels from `TrackProfile`; on the Churchill family and the TOG the real track wraps round the hull side, so the chain missed it and the shape-based hiding also hid hull side plates; on the Comet the recorded profile put the bottom run below the wheels. Fix: `KeepTrack` on those templates (the model's own track is used, not animated). Where: `ServerStorage.TankTemplates`.
- **Heavy fighters (Pe-3, Beaufighter, Potez 631, Bf 110, Me 410, Ki-45, Ki-102, Mosquito) never appeared in a battle.** Cause: `F.Composition` only picks a heavy fighter when `opts.Heavy` is set, and no caller ever set it (`F.Interceptors` passed it through, but its slots are all interceptors, which override it). Fix: `F.Squadrons` makes the last squadron of any escort of 3+ squadrons heavy when `S.HeavyFor` gives a type; `pl.Heavy` marks them and `doctrineOf` flies them boom and zoom. Where: `ServerStorage.SessionKit.Fighters`.
- **First exports of the detail pass had no instrument dials.** Cause: Blender on the PC was still loading the previous `aircraft_planes.py`; the updated scripts had not reached `Documents\ArmoredRNG Aircraft`. Fix: copied all three scripts again and checked the file hash in Blender (`hasattr(AP, "DIALS")`) before rebuilding all five. Where: `tools/blender/*` → PC aircraft folder.
- **No wing-top roundels on the Ki-44, Beaufighter and Potez 631.** Cause: a marking on a face looking straight up or down had no "up" direction (the default up was parallel to the face's normal), so its frame was NaN and nothing was painted. Fix: such marks take forward (-z) as up. Where: `tools/blender/aircraft_kit.py` `marking_colours`.
- **MiG-3: the cowling guns were invisible.** Cause: the barrels sat 0.42 m up the nose, inside the cowling (its top is 0.45-0.50 m there). Fix: troughs painted into the top of the cowling and the barrels laid in them, muzzles proud. Where: `tools/blender/aircraft_planes.py` `mig3`, `Squads.Aircraft.MiG3`.
- **Beaufighter looked fat and blobby.** Cause: the fuselage sections were superellipses of one width top to bottom, so the upper fuselage was as wide as the belly (0.6 m either side at canopy height, War Thunder's is 0.42) and buried the pilot's hood. Fix: sections can now narrow toward the top (`pinch`) and have a squarer belly (`e_low`). Where: `tools/blender/aircraft_kit.py` `ring`, `aircraft_planes.py` `beaufighter`.
- **Twin-engine nacelles were half azure on their sides.** Cause: away from the fuselage, the underside colour went wherever a face pointed even slightly down. Fix: nacelles take a demarcation line along their sides like the fuselage (`camo_fn` `nac`). Where: `tools/blender/aircraft_kit.py`.
- **Escape didn't close HQ windows (Index, Factory).** Cause: the input handlers returned early on `gameProcessed`, and Roblox marks Escape as processed (it opens its own menu), so the close code never ran. Fix: Escape is checked before the `gp` early-out. Where: SPS.MenuClient, SPS.FactoryClient.
- **The Tank Works menu stayed on screen after F put you in a tank.** Cause: nothing in `FactoryClient` listened for driving. Fix: `leave()` on the player's `Driving` attribute. Where: SPS.FactoryClient.
- **A thin dark line after the tutorial spotlight closed.** Cause: the four shade frames round the spotlight were placed on fractional pixels, so their edges blended into a 1 px line. Fix: floor/ceil to whole pixels. Where: SPS.Tutorial.
- **The tutorial's CLICK word sat on the tab bar above the arrow.** Cause: the word was always placed above the target, so for a ▼ pointer it landed on the UI above. Fix: beside the arrow for ▼. Where: SPS.Tutorial.
- **H hid the tutorial with no way back.** Cause: no visible control once hidden. Fix: a "TUTORIAL [H]" tab. Where: SPS.Tutorial.
- **Crate reveal: "84 mm penetration" in the header vs 66 mm on the bar (M3 Stuart).** Cause: `GunText` printed the gun table's `g.Pen`; the bar and the game use the tank's own `t.Pen` (its shell). Fix: `t.Pen or g.Pen`. Where: SPS.MenuClient.
- **A character could hop into the Pacific Command Bunker and get stuck.** Cause: the bunker is open-topped and sits on the walk from camp to the gate. Fix: invisible `CharacterRoof` lid (CanQuery off, so shells and sight lines pass). Where: Pacific map `Buildings.CommandBunker`.
- **`ClientDiag` accepted any tag string.** Cause: the tag went into the log unchecked (logged only, low risk). Fix: letters and digits, 12 at most. Where: ServerScriptService.ClientDiagLog.
- **Your own camo net blocked the gunner's sight.** Cause: the net visuals are built client-side in `workspace.NetFX` with no link back to the vehicle, so `hideOwn` (which hides your tank in the driver view) couldn't find them. Fix: each net's holder has an `Of` ObjectValue; `hideOwn` hides those. Where: SPS.NetSway, SPS.TankDriver.
- **Craters floated on slopes and their clods hung in the air.** Cause: the bowl and the clods were placed at the impact point's height; on a slope, or where the shell hit a raised part, the low side of the rim was above the ground. Fix: clods raycast onto the terrain; the bowl drops to the lowest ground under its rim. Where: SessionKit.Destruction, SPS.CraterClient.
- **Kamikaze attacks on 1942 Guadalcanal.** Cause: `airPound` and `SupportServer.pound` played the kamikaze for any Japanese ground pound, whatever the date. Fix: `S.KamikazeOK(def)`. Where: Squads.Support, SessionKit.SupportServer, SessionKit.Events.
- **Tutorial step 6 was a dead end ("Pick slot #2, then your new tank" with nothing to pick).** Cause: `Profiles.SlotIds` runs `autoFill` when a nation's slots are all empty; the lent M2A4 is never written to a slot, so the first crate tank was auto-filled into slot #1 in its place, leaving slot #2 empty and no spare tank. Changing slots also needed the base camp, and step 3 leaves the player in the field. Fix: no autoFill on the tutorial front; `P.TutorialSlot2` puts the crate tank in slot #2 from anywhere. Where: ServerStorage.Profiles, [[Tutorial]].
- **AUTO could play the whole tutorial.** Cause: nothing gated AUTO on the tutorial front (pass owners and Studio have `AutoAllowed`); pressed early it took all five points and moved the player on with the tutorial on step 2-6. Fix: refused until `Tut_Ambush`. Where: SessionKit.SquadServer.
- **"AUTO: taking Seawall" stayed under the bar after AUTO was switched off.** Cause: the hint only updated on `AutoStatus` changes while AUTO was on. Fix: reset on AutoMode off. Where: SPS.SquadClient, SessionKit.SquadServer.
- **HQ windows opened over the theatre map couldn't be closed by their X.** Cause: the map's full-screen shade sat above them and took the click. Fix: the map closes when an HQ window opens. Where: SPS.SquadClient.
- **Daily Reward popped up mid-tutorial.** Cause: it only waited for `Tut_Ambush`. Fix: waits for `Tut_Done`; also closes on Escape / Space / shade click. Where: SPS.MenuClient.
- **`Garage SetSlot` with a NaN slot passed the range check.** Cause: `NaN < 1` and `NaN > 6` are both false; with an owned tank it would have errored on `Slots[NaN]`. Fix: `index ~= index` check. Where: ServerStorage.Profiles.
- **The recovery vehicle was knocked out on every run in the Vienna playtest (3 of 3).** Cause: `Recovery.run` sent it to the first wreck on the list with no check for enemies; the wrecks were on a contested point with a T-34-85 5 studs away, and deeper in Deg under guns 70-100 studs off. Fix: `coverOf` check before and during the drive; it waits in camp. Where: SessionKit.Recovery, [[Recovery ARV]].
- **Clicking an enemy wreck did nothing when one of your wrecks lay in front of it.** Cause: `worldClick`'s first ray includes your whole squad folder with no transparency filter, so it hit your wreck's invisible `Track` part and treated the click as selecting your (dead) tank. Fix: your knocked-out tanks don't count as a hit. Where: SPS.SquadClient.
- **The support aiming instructions were hidden behind event cards.** Cause: `SupportTargeting`'s banner sits at y 64-110 and the `Events` list starts at y 92, both at the top centre. Fix: the list moves below the banner while it shows. Where: SPS.EventClient.
- **Zone names overlapped on the horizon ("Velence" over "Sarviz Canal", "Seregelyes" over "Deg").** Cause: the labels are a fixed 180 x 40 px BillboardGui visible to 220 studs, so far points print at full size on top of each other. Fix: overlap culling, nearest first. Where: SPS.FlagClient.
- **"A replacement rolls out for the wrecks still on the list" with an empty list.** Cause: fixed text. Fix: says the count, or nothing. Where: SessionKit.Recovery.
- **Bomber gunners never died.** Cause: `Fighters` skips a station when `b.GunnerDown[si]` is set, but nothing in the game ever set it. Fix: `AirWar.Hit` now hits gunners as a component. Where: SessionKit.AirWar, [[Air War and Fighters]].
- **First modular-damage pass: ammo racks decided 63% of tank kills, crews almost never knocked a tank out.** Cause: per-fragment rack chance too high (APHE burst fragments each rolled), and the crew-lost rule needed every crewman dead. Fix: rack chance core 0.18 → 0.15, spall `e × 0.045` → `e × 0.035`; crews bail out past half down. Where: Combat.Interior, Combat.Crew, [[Damage Modules]].

## 2026-12-03
- **Dogfights had almost no shooting (owner: "not intense enough").** Cause: the guns fired only with the sight within about 2° of the computed lead (atan(4/d) + 0.02 rad), at most once every 0.8-1.4 s. Fighters turn 1.35 rad/s at a 10 Hz step, so the nose rarely sat in that cone. Energy fighters also broke off any turning fight after 4.5 s, and a defender's break lasted 1.8 s with no follow-up. Measured: 19 bursts in 90 s for 8 fighters. Fix: snap-shot cone, guns live in manoeuvres, longer turning fights, overshoot reversals, break-and-reverse, scissors. Where: SessionKit.Fighters, [[Air War and Fighters]].
- **M6A1: the bedroll on the turret back didn't turn with the turret, and you could see inside the turret round the gun (owner report).** Cause: the source model shipped all the bedrolls (turret back and hull side) as one mesh, and the template builder put every non-turret mesh in the hull; a second copy (`HullDetail1`) sat on top of it. The mantlet in the source is only a 0.13-stud marker, so the slot in the turret front was open. Fix: mesh split, turret part moved into `Turret`, duplicate deleted, mantlet cylinder added. Where: TankTemplates.M6A1_Small, [[Turret and Gun Rig]].
- **Churchill VII / Crocodile turret-rear bin stayed behind when the turret turned.** Cause: same builder rule (bin modelled as a separate hull mesh). Fix: moved into `Turret`. Where: TankTemplates.
- **Turrets swung off their ring on 10 vehicles, opening a gap onto the hull interior.** Cause: `RingCentre` came from the bottom of the turret mesh (CSBuild / WTAssemble), which on bustled or long turrets isn't over the hull's ring opening (IS-2 off by 0.54 studs, M6A1 0.46, Pz 35(t) 0.40). Fix: re-measured from the ring opening in the hull. Where: TankTemplates *.Turret RingCentre, [[Turret and Gun Rig]].
- **Turán II Schürzen were see-through.** Cause: imported at Transparency 0.6. Fix: solid. Where: TankTemplates.TuranII_Small.

## 2026-12-02
- **Ball-shaped bushes (house rule: foliage is real tree models, never balls).** Cause: the map dressing tool built shrubs and hedgerow tops out of sphere parts; only the Pacific camp's had been noticed, but 12 fronts had them. Fix: replaced with foliage meshes. Where: Areas.*.Dressing, [[Map Building Tools]].
- **Side shots that should penetrate were stopped by the track.** Cause: `Battle.ShellHit` treated any hit on a running-gear part as a full stop. Also: `gun.HE` is the gun's blast rating, on every round it fires, so the check also treated AP rounds from HE-capable guns as HE. Fix: `GearThrough` (track as spaced armour) and `IsHERound`. Where: SessionKit.Battle, [[Tank Combat]].
- **Destroyed tracks floated, and a second track appeared.** Cause: the links left under the wheels were placed once, at the hull's pose when the track broke; any later movement of the hull (shoved, settling, Christie running on wheels) left them in the air. On a wreck, `Mod_Track` is cleared, so the thrown track rolled back up and TankFX's own chain reappeared next to it. Fix: links ride with the hull; wrecks keep the thrown track; TankFX hides its chain while `TrackThrownSide` is set. Where: DamageFX, TankFX, [[Running Gear]].
- **Enemy tanks inside hills could shoot out but not be targeted.** Cause: the enemy ground probe starts just above wheel height; inside a hillside it starts under the surface, finds nothing, and the tank never rose. Sight to a tank aims at its hull centre (buried) while its own eye is above the slope. Fix: `buriedLift`, and a turret-top sight point. Where: SessionKit.EnemyArmor, TankCombat.
- **Tunisia: tanks couldn't leave the base camp.** Cause: the camp plate sits at y 4; the desert terrain in front of it was left 4-8 studs lower with a gap between them, a drop too steep to climb. Fix: a terrain ramp. Where: Areas.Tunisia, [[Map Building Tools]].
- **Crate opening: the front's ground showed over the crate pad.** Cause: `stageLighting` put the Outskirts away only if they already existed; they are built up to a minute after joining, so a crate opened early had them arrive mid-scene (Leningrad's snow field, 1839 x 2000 studs, at y 1.9 over the pad). Fix: a ChildAdded watch while the scene runs. Where: CrateCinematic, [[Crate Opening]].
- **ARV round parts and seam-tone parts were flat colour next to the textured plates (owner: "make sure they are textured").** Cause: `skin` only went on a named list of flat plates, on the assumption a Texture wouldn't wrap a cylinder; it does (curved side and caps). Fix: `skinAll` textures everything painted. Where: ARVBuilder.
- **Bergepanther spade swung under the hull when lowered (in a pose test).** Cause: the arms pivoted only 1.5 studs ahead of the blade, above it, so swinging down carried the blade forward under the rear plate. Fix: long arms pivoting on brackets outside the hull, the blade built in its lowered pose behind the tracks and swung up for travel. Where: ARVBuilder.
- **Se-Ri had a box cab where the real one had a machine-gun turret.** Cause: the old builder used a generic cab. Fix: the riveted MG turret. Where: ARVBuilder.
- **M32 TRV parts floating: spare track links, the bow fairlead box, bracket feet, jerrycans, ammo box, rest posts.**
  - Cause: ARVBuilder put gear on `deckAt`, the top of the bounding box of whichever hull mesh covered the point. Over the sloped glacis and the dished engine deck that box top is up to 0.9 studs above the real plate. The track links were also tilted 56° when the glacis is 36°.
  - Fix: ray-cast the hull (`surf`, `backAt`) and lay the links on the measured slope.
  - Where: `ServerStorage.Tools.ARVBuilder`, [[Recovery ARV]].
- **M32 tow-rope coils hovered on the bedrolls as black rings.** Cause: `towGear` hung coils at `deckY - 0.6` on both hull sides, where the Sherman's bedrolls are. Fix: no side coils on the M32; the ropes hang on hooks on the rear plate. Where: ARVBuilder.
- **M32 turret was a plastic-green box.** Cause: the hull is all textured meshes, so the "most common hull colour" fell back to the catalog colour (86, 92, 60). Fix: a paint matched by eye to the weathered texture. Where: ARVBuilder.
- **Turrets "come off" the hull when they turn.**
  - Cause: these templates had no `Turret.RingCentre`. `TankRig` fell back to the turret mesh's own centre, which is off the ring (bustle or mantlet), so the turret orbited.
  - Fix: measured ring centres.
  - Where: [[Turret and Gun Rig]].
- **Puma turret swung the whole rear deck round.**
  - Cause: the imported model's biggest turret-group part, its `TurretBase`, was really the hull's rear deck.
  - Fix: the turret shell became `TurretBase`, and the deck moved to the hull.
- **Cromwell and Firefly guns pointed out to the side.**
  - Cause: the turret and gun were imported rotated 70° and pitched 20°, so "rest" was sideways.
  - Fix: rotated back about the ring and levelled about the trunnion.
- **Casemate guns traverse too far and go through the hull.**
  - Cause 1: the Gun Crew Drill upgrade added +3° per level to the arc (`CasemateBonus`).
  - Cause 2: the gun pivoted at the hull's ring-centre attribute, behind the mount, so a few degrees moved the muzzle and mantlet sideways through the plate.
  - Fix: real arc only, and pivot at the trunnion.
  - Where: `SessionKit.TankRig`, `Squads.Upgrades`.
- **Jagdtiger side tracks, M24 deck and Tiger side strips turned with the turret.**
  - Cause: parts were filed under `Turret` (or `Turret.Gun`) in the template, so `TankRig` welded them to the turret base or barrel.
  - Fix: moved to the hull.
- **M18 turret pieces stayed still while the turret turned.**
  - Cause: the turret-basket parts were filed under the hull.
  - Fix: moved into `Turret`.

- **Things spin with the road wheels: Sherman TRV and others.**
  - Cause: `WheelRig.Find` takes any round, low, sideways part as a wheel.
  - What it caught:
    - M32 TRV: two bolt heads, plus its whole winch block as a lorry "axle".
    - M4S and M4A3 76W: a pair of hull fittings were the only "wheels" found.
    - Panther and Bergepanther: a cable reel on the hull side.
    - M4A3E8: a hull fitting.
    - T-34-T: the transmission housing.
    - O-I: a ladder.
  - Fix: track-band rule, more excluded names, and no axle rule on tracked vehicles. Checked every template before and after the change: only those parts changed.
  - Where: `ServerStorage.Combat.WheelRig`.
- **M4S, M4A3 76W and M32 TRV road wheels never turned.**
  - Cause: all 12 road wheels are one mesh spanning both sides, so there was nothing separate for `WheelRig` to spin. The GearKit spec wasn't set.
  - Fix: hide those meshes and build measured GearKit wheels (`WheelSet = Sherman`).

## Still open
These are from the owner's 2 Dec list. See [[Open Work]].

[[Home]]

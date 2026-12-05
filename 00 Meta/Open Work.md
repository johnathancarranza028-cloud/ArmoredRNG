---
tags: [meta, todo]
updated: 2026-12-05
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
- [ ] Film audit (5 Dec): time every Legendary+ film against the new 30 s cap, check each for choppy motion and FPS drops on console/mobile settings, and trim or optimize the ones that fail ([[Legendary Cutscenes]], [[Design Decisions]]). *5 Dec: timed and frame-checked in Studio on PC, see [[Film Audit 2026-12-05]]: 6 of 39 pass; 33 over (12 of them fixed by one battle-engine trim); ChiRi script error found; mobile/console settings and real devices not tested yet.*
- [ ] Music (5 Dec rule change): add a music volume slider to Settings (check whether one exists), route film music through it, and check the M26's western track: is it a licensed Roblox library track, or a copy of a specific score? Replace it if it isn't cleared ([[House Rules]], [[Design Decisions]]). *5 Dec: every film plays the music pad 1845531314 "Danger Lurks (pad Only)" at volume 0.4 (found by film-quick-fixes); check its licence and whether each storyboard wants it.*
- [x] Console input: one button, one action (**done v1567**, causes in [[Bug Log]]; real controller not tested) (owner, 5 Dec; rule in [[Design Decisions]]). Found so far (read-only, 5 Dec):
  - RT is bound in three places: `TankDriver` (fire), `SquadClient` (`toggleAuto`, skipped only when the `Driving` attribute is set) and the default `ControlModule` `BindActivate`. If `Driving` lags behind `TankDriver` having a tank (entering, swapping, respawn), one press fires **and** toggles AUTO. Suspected cause; confirm in Play.
  - A in `SquadClient` → `worldClick`, which only selects or sends `Target`/`Scrap`; nothing on the client switches AUTO. So the "selecting takes tanks off AUTO" bug is either the server dropping AUTO when it gets a selection/`Target` order, or RT/A firing together. Server scripts weren't readable while the window was in Play; check the server `Command` handler.
  - R3 while driving: `TankDriver` artillery toggle **and** `PlayerBoard` scoreboard (no driving check). Confirmed overlap.
  - Fix plan (Coder, when the real window is free): one input router per context (CAS priorities or a shared `InputContext` check) so lower handlers never see a press the top context used; move the scoreboard off R3; the gamepad guide rows match; Tester plays it on gamepad, Mobile Tester checks touch is unchanged; Bug Log gets the confirmed cause.
- [ ] Capture point flags show the holder's insignia, lowered and raised as the point changes hands (owner, 5 Dec; rule in [[Design Decisions]]). Builder: flag cloth and insignia decals (light, no overlaps); Coder: tie the flag to the point's owner and capture progress; Historian: the insignia per nation and year; Tester and Mobile Tester: readable from the tank and on a phone; captures shown to the owner.
- [x] HQ menu rework (**built v1567**; real phone and controller not tested): one MENU button that opens the left-side options (STORE, INVENTORY, INDEX, UPGRADES, SETTINGS, TUTORIAL), and it must look good (owner, 5 Dec). **Owner approved Option A, labelled "HQ" (5 Dec)**, see [[Menu Rework Proposal]]; Coder builds it when the owner says go; captures on PC, gamepad and phone.
- [ ] TOG II goes through a brick wall (owner, 5 Dec). The current TOG II film is a scripted "wall smash" copied from the Jumbo film; the TOG II never fought, so it isn't history either. The WHAT IF replacement storyboard ("Aquino"). Owner confirmed it was the crate film, not a battle. **Storyboard approved 5 Dec**: Film Unit builds it when the real window is free.
- [ ] Roblox Terms check of the game itself (House Rule, 5 Dec): no swastikas on German aircraft tails, engine-deck air-recognition flags, SS runes or Nazi names anywhere in game (decals, textures, aircraft and tank models, map names, subtitles). Storyboards already checked (all 25 clean; T-34-57's parked Ju 87s noted). Scripts contain no "Hitler". Decal images need a Builder to look at them, not a name search. **5 Dec audit (Builder, test copy): clean.** No swastika, SS rune, 1935–45 flag or Nazi name in 69 images, 12 German aircraft fins, 61 Axis tank previews, base-camp banners, film sets and infantry. Borderline, **fixes approved by the owner 5 Dec** (Builder, real window, after the Coder and the capture flags): Me163 fin texture (a black "X" where a swastika was cropped out), Fw190D red fin band (looks like the pre-war band), G10N Rising Sun decal (asset 65602505) → the plain Hinomaru. Me163 → plain fin or serial. Fw190D → correct fuselage bands or plain camo. Not checked: game-pass icons, every MeshPart texture one by one, ServerStorage-only models, Fi156 port side, StuckPzII, SleepingSoldier.
- [ ] Films get the battlefield muzzle blast (owner, 5 Dec). Today every film gun fires `S.flash` (`LegendaryCutscenes` ~L1348): a neon orange ball that swells and fades. The battlefield uses `CombatFX` `muzzleBlast` (a forward flame tongue, a smoke jet, muzzle-brake aware). VFX Artist moves the battlefield blast into the film kit, keeping the scene light; before/after captures; real window after the turret sounds.
- [x] Metal tapping in films (owner, 5 Dec; **fixed v1570**). Cause: the turret-traverse "whine" `SND.Gear` (rbxassetid://9116684830) is really "Metal Impacts 3: multiple hits, rattles"; `CutscenePantherSperber` L129 loops it at 2.2x by the camera as the IR-sight hum, and 13 other films use it for turret traverse. Fix written by film-quick-fixes; **owner chose B (5 Dec): all 14 films** (a real turret-motor loop at `LegendaryCutscenes` L39, owner hears it first). Real window, after the Coder. Sound choice left to the team (realistic, not annoying): see [[Turret Sound Swap Plan]].
- [ ] Film Director: the experimental tanks (IS-3, Maus, O-I and the rest) now appear in battle. Check which lack a film and which need the "WHAT IF" label ([[Legendary Cutscenes]]).
- [ ] Performance: 200+ FPS on PC, 60 on console and mobile. Explain the frame destroyers ([[Performance]]). 3 Dec: frame destroyers measured and explained, PerfLOD in (v1496); still to do: confirm FPS on real devices. 4 Dec: heavy tanks (T26E4, M36, M26, T95) drop shadows sooner (v1525); new decimated meshes would need the owner to upload them.
- [x] Dogfights: more shooting, chasing and reversals ([[Air War and Fighters]]). Done 3 Dec (v1499).
- [x] Destroyed tracks float, and a second track model pops up. They should stay on the tank and come off properly ([[Damage Modules]]).
- [x] Side hits on the track: the track wrongly stops a shot that should go through the side plate ([[Armour and Penetration]]).
- [x] The stuck Pz II: nose-first in the snowbank.
- [x] Enemy tanks inside hills: they can't be targeted but can shoot out ([[Enemy Armour]]).
- [x] Tunisia (and every front): a big gap between the base camp and the battlefield ([[Area System]]).
- [x] Crate opening: map ground showing above the crate pad, and the light is too bright ([[Crate Opening]]).
- [x] Modular, component-based damage replacing HP, for tanks and aircraft (done 4 Dec; airframe materials and control-surface jams too, v1525, see [[Air War and Fighters]]). Real ammo types: AP, APC, APBC, APCBC, APHE, APCR, APDS ([[Damage Modules]], [[Armour and Penetration]]).
- [ ] Playtest the whole WW2 campaign and try to win. *4 Dec: Vienna played for ~25 min over three sessions; 3 of 21 points taken on AUTO in 11 min, so the front is winnable but slow. Findings below.*
- [x] Design call (owner): a repaired tank drives straight back to its last order alone, so on a contested point the platoon re-enters one tank at a time and is picked off (Panther A killed 6 times in 10 min on Seregelyes). Option: it waits in camp for the others when its point is enemy-held ([[Squad Commands]]). *4 Dec (v1525): it now waits in camp when its point is enemy-held and it would go alone; the owner can still change the rule.*
- [ ] Balance (owner): Vienna's first point Seregelyes has no defenders but sits 64 studs from camp between Lake Velence and Sarkeresztur, both 80 studs off with T-34-85s. Light vehicles (the 251/22) die before they reach it, and the counter-attack lands 4 vehicles on it within a minute of capture ([[Enemy Armour]], [[Reinforcements]]).
- [x] Four fake-player agents: a speedrunner, a hacker, a button-mashing kid and a bored player. Fix what they break. (4 Dec: tutorial rebuilt, AUTO gate, slot dead end, Daily Reward, map/window stacking. See [[Tutorial]].)
- [x] From the testers (all done 4 Dec, v1525):
  - Escape closes HQ windows; the Tank Works menu closes when you drive; the tutorial points at DRIVE/F first while you're driving (HQ hotkeys stay off while driving, by design).
  - Tutorial pointer leftovers fixed; a TUTORIAL [H] tab brings it back.
  - Crate reveal penetration now matches the bar. Reveal rarity vs inventory rarity is by design (per-crate rarity, see [[Design Decisions]]).
  - Command Bunker has a characters-only lid.
  - Hacker (low): `ClientDiag` tag capped. Player position isn't clamped (no gain found, left).
- [x] Old items:
  - [x] Retire the T-35 film? No: it stays Unique in the Moscow crate, film kept (owner, v1529).
  - [x] Kamikaze before Leyte: no, glide bombing before Leyte (v1525).
  - [x] Camo nets blocking sights (v1525).
  - [x] Floating craters (v1525).
  - [x] Japanese bomb models, plus a British one, from a reference sheet ([[Bomb Models]], v1525).
  - [x] Ki-102 repaint (v1525).
  - [x] Missing aircraft: MiG-3, Pe-3, Beaufighter, Potez 631 and Ki-44 built and flying (v1529). The Whirlwind was left out: it never flew over any of the game's fronts.
  - [x] Catalog rarities follow the real vehicles (v1529, see [[Design Decisions]]).
- [x] The five new aircraft as accurate low-poly models, checked against real and War Thunder counterparts, cockpits included; MiG-3 guns and Beaufighter reworked (v1535, see [[Air War and Fighters]]).
- [ ] Aircraft landing gear: retractable and animated? The owner will decide later ("we'll do something later about the gears").

## From play-test v1570 (5 Dec; [[Playtest 2026-12-05 v1570]])- [ ] **Must:** Seregelyes: kills from unseen flanking enemies (77–155 studs, past the player's 140-stud view range) while the platoon barely fires back; check both sides' spotting in `TankCombat` (Level Designer + Coder).- [ ] **Must:** phone Inventory's only close X sits in Roblox's top bar (notch).- [ ] **Must:** the HQ button floats over windows on phones and small PC screens.- [ ] Should: Daily Reward over the tutorial's last step; the tutorial's first fight behind the open map; phone touch targets, broken tab labels and overlaps; enemies within 15 studs of camp (safe-zone radius); FPS 12–15 with the Inventory open (Performance Engineer); the 251/22 sent first on AUTO.- [ ] Nice: stale AUTO hint; small theatre map; HQ red badge on a fresh profile; dark HQ subtitles; overlapping zone labels; Guadalcanal crate in a pine forest (Historian); Jagdtiger film floating pine branch at ~12 s and grey frame at ~20 s (VFX); gamepad guide over the HQ button.
## Store and launch (owner, 5 Dec; [[Store Ideas (owner, 5 Dec 2026)]])
- [ ] **Launch blocker: the Korean War areas.** The game is published as soon as Korea is done; Vietnam follows after launch. No Korea or Vietnam notes yet (Level Designer + Historian first).
- [ ] Requisition (owner said build it, 5 Dec): Historian check **done** ([[Requisition Tank Check]]; M26 out of the Bulge crate, Mythics never for sale, 1946 = 699; Tiger (P) stays in Hungary as WHAT IF) → Coder (PassConfig, TankCatalog `C.RequisitionTier`, Profiles `Requisitioned`/`ReqCredit`/`ReqPending`, remote `Squads.Requisition`, the ProcessReceipt branch in BondsServer, a REQUISITION button on the tank card) → Tester (Studio test purchases) → Exploit Hunter → save. Owner: create the two developer products (early war 399 R$, late war 699 R$) and send the ids.
- [x] Owner, Creator Dashboard: the developer products and passes (**created 5 Dec**; ids in the Setup checklist of [[Store Ideas (owner, 5 Dec 2026)]]; regional pricing is on, so the store must read `PriceInRobux` from `GetProductInfo`, never hard-code prices, including the existing passes in MenuClient), private servers at 50 R$, genre to Strategy, description text.
- [ ] Coder: per-copy trait storage (today `Owned[id]` is a count); gift and season receipts through the one `ProcessReceipt`; the restricted-region swaps (`ArePaidRandomItemsRestricted`).
- [ ] Historian: officer insignia, unit honours, field add-on armour and season plates; Kolobanov facts for the KV-1 convoy moment.
- [ ] Film Unit: storyboards for the two unique interactions (KV-1 Leningrad convoy; four US 76 mm Shermans vs the Tiger boss), to the owner first.
- [ ] Designer and Coder: check the store numbers against `SessionKit.BalanceLog` battle earnings. Exploit Hunter: gifting, Requisition and season receipts.

## From the chat summary (v1555, 5 Dec)
Owner's to-dos:
- [ ] Rebuild the code graph (`python graphify-out/rebuild_graph.py`).
- [ ] Check what the second Studio window changed in v1538.

Needs the owner to check in a real session:
- [ ] The experimental tank's warning pop-up (Claude couldn't click it) ([[Support and Manpower]]).
- [ ] "Survive 10 bombing runs" (Project Z unlock) in a real battle ([[Support and Manpower]]).

Proposed, waiting on the owner's OK:
- [ ] Check every tank's tracks, not just the 5 on `KeepTrack` ([[Running Gear]]).
- [ ] Make the 5 `KeepTrack` tanks' tracks animate properly ([[Running Gear]]).
- [ ] Pilot skill by nation and year ([[Air War and Fighters]]).
- [ ] Enemy scramble size by front ([[Air War and Fighters]]).
- [ ] Re-export the repo copy of the scripts (`src/`) and fix the GitHub mirror's address (the repo moved).
- [ ] Clear old script backups (`ScriptBackup.*`) out of the game.
- [ ] Missing aircraft models: Spitfire IX, P-61, J1N ([[Air War and Fighters]]).
- [ ] Correct the British "light tank" support picks ([[Support and Manpower]]).
- [ ] Readable lock text on phones ([[Support and Manpower]], [[Input and Platforms]]).
- [ ] Split the ~200 KB menu script ([[HQ Menu]]).
- [ ] A one-click test clean-up tool (the House Rules pre-save list).
- [x] Bring in a reviewer to critique tonight's work: covered by the agent team's Critic (see [[Agent Team]]).

[[Home]]

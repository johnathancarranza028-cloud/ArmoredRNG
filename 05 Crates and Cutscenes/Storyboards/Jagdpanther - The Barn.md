---
tags: [cutscene, storyboard]
film: Jagdpanther
module: ReplicatedStorage.Squads.CutsceneJagdpanther
status: PROPOSED (awaiting owner approval)
updated: 2026-12-05
---
# Jagdpanther: "The barn"

**Now:** 40.7 s with a 1 s freeze. The ambushed column is **American**, built from **Soviet ZiS-5 trucks** plus an M3 GMC described as "quad fifties". **Proposed:** 26.4 s. The barn ambush stays, but the victims become the **British Churchills of Operation Bluecoat**, the Jagdpanther's best-known Normandy action.

## The film as it is now
| # | s | Running | Camera | Action / subtitle |
|---|---|---|---|---|
| 1 | 5.0 | 5.0 | FOV 40, dim barn, the hay-buried hull and barrel | Card "NORMANDY / August 1944". "Wait. Let them come... Let them all come into the open." |
| 2 | 5.0 (+ wait for the column) | 10.0 | Along the barrel and out of the door, FOV 34 | A US column on the lane below |
| 3 | 2.8 | 12.8 | FOV 44, riding alongside the lead Sherman | "The lead Sherman. Fire." |
| 4 | 2.0 | 14.8 | FOV 36, the barn door from the slope | 88 fires, hay bursts out of the door; the lead tank brews up |
| 5 | 3.9 | 18.7 | FOV 44, the lane | "Where's it coming from?! Anybody see it?!" Blind MG fire |
| 6 | 5.0 + up to 6 s waiting for the target to enter the gun's arc | ~29 | FOV 38 in the barn | "The last one. Bottle them up." "Loaded!" |
| 7 | 6.0 | ~35 | FOV 40, the lane | "Get off the road!" Three more kills |
| 8 | 4.6 | ~40 | The barn on its hill, smoke from the door | Black 1.0 + 0.4 |

## What really happened (sources)
- s.Pz.Jg.Abt. 654 had about 12 Jagdpanthers in Normandy. Its best-known action was **30 July 1944, near Les Loges/Caumont in Operation Bluecoat, against Churchills of the 6th Guards Tank Brigade**, with claimed losses of 11 to 14 Churchills.
- **No Jagdpanther ambush on a US convoy is documented.**
- Sources: dupuyinstitute.org/2018/08/01/repair-of-jadgpanthers-at-normandy-part-i/; dday-overlord.com/en/?p=134361. See [[Sources - Prototypes and Film Premises]].
- Hiding in a barn is staging; that detail is not documented.

## Proposed cut (≤ 30 s)
| # | s | Running | Camera | Action | Subtitle | VFX | Sound |
|---|---|---|---|---|---|---|---|
| 1 | 4.0 | 4.0 | FOV 40, the dim barn, light slatting through the boards onto the hay-buried hull | Only the 88 barrel shows | Card "NORMANDY: OPERATION BLUECOAT / 30 July 1944". COMMANDER: "Wait. Let them all come." | Dust in the light shafts | Creaks, distant engines |
| 2 | 4.0 | 8.0 | Slide along the barrel and out of the door, FOV 34 | **A column of Churchills** grinding along the sunken lane below (the column starts already in place: no waiting loop) | | Exhaust | Churchill engines, tracks |
| 3 | 2.5 | 10.5 | FOV 36, the barn door from the slope | The 88 fires; hay bursts from the door; recoil settles in about a second | COMMANDER: "The lead tank. Fire." | Muzzle blast, hay burst (no flame tongue) | 88 report |
| 4 | 3.0 | 13.5 | FOV 44, on the lane | The lead Churchill brews up; the column stops dead | BRITISH CREW: "Where's it coming from?!" | Soot-black wreck, fire, smoke | Boom, shouting engines |
| 5 | 4.0 | 17.5 | FOV 38, back in the barn, over the gunner | The barrel shifts a few degrees (the tail tank already in its arc) and fires | "The last one. Bottle them up." | Hay dust from the recoil | Gear, 88 |
| 6 | 4.0 | 21.5 | FOV 40, the lane from the hedge | The tail Churchill burns; the column is trapped; a third Churchill tries to reverse and is hit | "Get off the road!" | Two brew-ups 1.5 s apart | |
| 7 | 3.5 | 25.0 | Wide: the barn on its hill, a wisp of smoke from the doorway, the burning lane below | Nobody has seen it | | Smoke wisp | Fire crackle, wind |
| end | 1.4 | **26.4** | | Black 1.0 + hold 0.4 | | | |

## What's cut and why
- **The US column, the ZiS-5 trucks and the "quad fifties" M3 GMC:** historically wrong; Bluecoat Churchills are documented.
- **The column-arrival wait and the 6 s gun-arc wait:** these made the film run long, and the target could change (if the 6 s ran out, it fired at whatever was in its arc). Place the vehicles so each target is already in the arc.
- **The ride-along with the lead tank and the blind MG loop:** the lane shot in 4 carries the confusion. The MG loop spawned neon tracers with lights per vehicle.
- **Two of the five kills:** three kills tell the "bottle them up" story.

## Performance notes (the 1 s freeze)
- The hay sleeve on the barrel (about 600 parts) is `BulkMoveTo`'d **every frame for the whole film**, even while the barrel is still (about lines 345–350). Move it only while the barrel moves.
- About 800 hay panels with Textures, all with CastShadow on: turn off CastShadow on hay.
- The first `K.kill` and the first cut out to the landscape land close together. Pre-scorch the wreck copies before the fade-in.

## Build notes
- Needs Churchill models for the column (the game has ChurchillVII; a Churchill VI or VII mix fits 1944). British crews in the subtitles.

## Music
**Silence.** Barn creaks, dust in the light, the Churchills' engines on the lane. The ambush depends on stillness, and the enemy never finds the shooter, so nothing should announce the shots.
Sound effects first; the music sits under them, on the player's music slider.

## How it differs from the other films
The only **barn interior** with light through the boards, and the only ambush where the enemy **never finds the shooter**. **Overlap to watch:** Tiger (Japan)'s new WHAT IF also hides in a building, but it's a bamboo hut in tropical noon, it fires *through* the wall and the hut is blown apart around it; this one fires out of the door in a cool Normandy barn and stays unseen. Victims are Churchills; no other film kills Churchills. No bounce.

## Open for the owner
- Switch the victims to the documented British Churchills (proposed), or keep a US column as an unlabelled invention?

[[Storyboards/README|Storyboards]] · [[Film Audit 2026-12-05]] · [[Legendary Cutscenes]]

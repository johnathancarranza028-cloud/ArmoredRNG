---
tags: [cutscene, storyboard]
film: M26
module: ReplicatedStorage.Squads.CutsceneM26
status: PROPOSED (awaiting owner approval)
updated: 2026-12-05
---
# M26 Pershing: "Cologne, March 1945"

**Now:** 41.8 s. It plays a **spaghetti-western music track** in the stand-off (about lines 160/202; licence and originality unchecked), and **the Panther fires first** and bounces off, which is the wrong way round. **Proposed:** 27.4 s, a licensed western-*style* track under the stand-off only, and the Pershing fires first as it really did.

## The film as it is now
| # | s | Running | Camera | Action / subtitle |
|---|---|---|---|---|
| 1 | 5.5 | 5.5 | FOV 44, low in the square, rising to the spires, ending on the Panther | Card "COLOGNE / 6 March 1945" |
| 2 | 6.8 | 12.3 | FOV 40, behind the turret | "Easy round the corner... Panther! By the cathedral!" |
| 3 | 15.5 real (11.6 at 0.75 slow-mo) | 27.7 | Wide FOV 26, barrel close-ups, a tumbling newspaper, four FOV 14 barrel cuts, the gunner's sight | Both turrets traverse; **western music**, hawk cries. "Gunner, traverse right. He's turning too." "On him!" |
| 4 | 2.2 | 29.9 | FOV 38 | **Panther fires first**; it bounces off. "He bounced off us! Now!" |
| 5 | 1.0 | 30.9 | Sight, FOV 10 | "Fire!" |
| 6 | 3.3 | 34.1 | FOV 36 | Round 1 (HE tracer), round 2 kills. "Again!" |
| 7 | 7.3 | 41.4 | FOV 50 | Round 3, big blast. "He's burning! He's burning!" Black 1.0 + 0.4 |

## What really happened (sources)
- 6 March 1945, 3rd Armored Division. Sgt Bob Earley commanded the Pershing, and Clarence Smoyer was the gunner. The Panther had just knocked out a Sherman one street over, killing three men including Lt. Karl Kellner.
- **The Pershing fired first.** Smoyer: "I snapped off a quick shot and hit him first." He fired three rounds, **all into the Panther's side**, and it burned.
- Sources: army.mil/article/227380 (Smoyer's Bronze Star, 2020); Makos, *Spearhead* (2019). See [[Sources - Prototypes and Film Premises]].

## Proposed cut (≤ 30 s)
| # | s | Running | Camera | Action | Subtitle | VFX | Sound |
|---|---|---|---|---|---|---|---|
| 1 | 4.0 | 4.0 | FOV 44, low in the rubble, rising toward the cathedral spires | Smoke from the knocked-out Sherman (the existing M4A1 wreck) one street over | Card "COLOGNE / 6 March 1945" | Dust drift, smoke column | Wind, distant guns |
| 2 | 4.0 | 8.0 | FOV 40, behind the Pershing's turret | It eases round the corner; the Panther sits at the foot of the cathedral, side-on | "Panther! By the cathedral!" | | Engine, tracks |
| 3 | 5.0 | 13.0 | Stand-off, **licensed western-style music** (see Music), light slow-mo (0.75) on 3a and 3b only. 3a: wide low FOV 26, both tanks (2.0 s). 3b: Panther's turret turning toward them (1.5 s). 3c: the Pershing's barrel swinging onto its side (1.5 s) | The Panther is still traversing | "Gunner, he's turning. Traverse right." | Dust in the light | Wind, both turret gears whining, a hawk cry |
| 4 | 1.0 | 14.0 | Sight, FOV 10, the Panther's side in the reticle | | "On him! Fire!" | | |
| 5 | 3.0 | 17.0 | FOV 36, beside the Pershing | **Round 1 hits the Panther's side first**; recoil settles in about a second | | Muzzle blast, tracer (no neon), sparks on the side | Gun, impact |
| 6 | 3.0 | 20.0 | FOV 30, on the Panther | Rounds 2 and 3 into the side; it brews up | "Again!" | Fire, soot-black, smoke (no flying turret: not in the record) | Two shots, boom |
| 7 | 6.0 | 26.0 | FOV 50, slow pull back across the square | The Panther burning under the cathedral, the Pershing still in the corner | "He's burning." | Fire, smoke against the spires | Fire crackle, wind |
| end | 1.4 | **27.4** | | Black 1.0 + hold 0.4 | | | |

## What's cut and why
- **The current music track:** replaced. Music is now allowed in Legendary+ films (owner, 5 Dec 2026), but only a licensed track in a western *style*, never a copy of a specific score. Check the current track's licence and whether it imitates a known piece; if in doubt, swap it.
- **The Panther firing first and bouncing off:** the wrong way round. The real story, the Pershing beating the Panther to the shot, is better drama.
- **The newspaper and the four barrel cuts:** most of the 15.5 s stand-off; three cuts carry it.
- **Round 1 as HE tracer and the flying turret:** not in the record. All three rounds went into the side, and the Panther burned.

## Performance notes
- `S.slow()` walks `folder:GetDescendants()` over the whole set (cathedral and six streets) each time it is called, twice mid-film. Keep the slow-mo to one start and one stop, or make `S.slow` cache the list before the fade-in.

## Music
**Music (stand-off only).** Silence in the rubble. A **licensed track in a spaghetti-western *style*** enters when the Panther is seen by the cathedral (shot 2): sparse guitar and a lone trumpet over a slow pulse. Roblox audio library cleared for experiences, or the owner's own; **not a copy or sound-alike of any specific score**. It runs under the stand-off cuts and **cuts to silence on the Pershing's first shot**, so the three rounds land dry. **Still the owner's call:** whether the stand-off keeps its 0.75 slow motion.
Sound effects first; the music sits under them, on the player's music slider.

## How it differs from the other films
The only **cathedral square** and the only **stand-off duel** (cuts between turrets and barrels, both tanks traversing). T26E4's Dessau is a long apartment street seen down its length, with white flags; Maus's Wünsdorf is camouflaged bunkers. No other film is set in a German city square. No bounce.

## Open for the owner
- Should the stand-off keep its 0.75 slow motion, or play at full speed? (Still open.)

[[Storyboards/README|Storyboards]] · [[Film Audit 2026-12-05]] · [[Legendary Cutscenes]]

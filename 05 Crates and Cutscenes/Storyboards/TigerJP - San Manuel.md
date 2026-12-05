---
tags: [cutscene, storyboard]
film: TigerJP
module: ReplicatedStorage.Squads.CutsceneTigerJP
status: PROPOSED (awaiting owner approval)
updated: 2026-12-05
---
# Tiger (Japan): "San Manuel" (WHAT IF)

**Now:** 44.9 s with the worst stutter in the game (129 hitches). A crate opened in a ship's hold; no WHAT IF card, only "1944 - the voyage that never was". **Proposed:** 28.4 s, a WHAT IF battle on Luzon (the owner's call, 5 Dec 2026). The true story becomes the end card.

## The film as it is now
| # | s | Running | Camera | Action |
|---|---|---|---|---|
| 1 | 6.6 | 6.6 | FOV 46, dark hold | Card "KIEL TO KOBE / 1944 - the voyage that never was" |
| 2 | 6.6 | 13.2 | FOV 48, dolly along the crate | Stencils |
| 3 | 6.4 | 19.6 | FOV 52, crane up | Hatch boards fly off |
| 4 | 7.2 | 26.8 | FOV 50 | Lid lifted, walls fall |
| 5 | 7.4 | 34.2 | FOV 44, arc round the tank | |
| 6 | 8.4 | 42.6 | FOV 54, rising to the hatch | Gulls. Black 1.6 + 0.6 |

## What the record says
- **The tank:** Japan bought Tiger chassis **250 455**; payment reached Henschel on 28 Feb 1944; it went to **Bordeaux** for shipment that never happened. "Heavy Tank No.6" is a game name, not a Japanese designation. (wiki.warthunder.com/258-history-the-japanese-tiger-i; wiki.wargaming.net/en/Heavy_Tank_No._VI: weak, game-company sources.)
- **The WHAT IF setting:** the Japanese 2nd Tank Division on Luzon. At **San Manuel, 17–28 January 1945**, the Shigemi Detachment (about 40 Type 97 Chi-Ha and 5 Ha-Go) fought the **US 161st Infantry (25th Division) and Shermans of the 716th Tank Battalion**; its tanks were **dug in as pillboxes** among the barrio's buildings, and it made a night counter-attack. The ground: the flat central Luzon plain, dry-season paddies, barrios. (ibiblio.org/hyperwar/USA/USA-P-Triumph/USA-P-Triumph-11.html (CMH, *Triumph in the Philippines*); pacificwrecks.com/location/philippines_munoz.html.)
- **Why it's plausible:** if the Tiger had reached Japanese forces in 1944, the 2nd Tank Division on Luzon was where Japanese armour last fought US Shermans. See [[Sources - Prototypes and Film Premises]].

## The concept
The Chi-Has at San Manuel were dug in under the houses as pillboxes. WHAT IF one of those "pillboxes" had been a Tiger? A barrio in the dry-season heat, bamboo and nipa huts; Shermans nose in, expecting a Chi-Ha's 57 mm, and a hut's wall falls away to show an 88.

## Proposed cut (≤ 30 s)
| # | s | Running | Camera | Action | Subtitle | VFX | Sound |
|---|---|---|---|---|---|---|---|
| 1 | 4.5 | 4.5 | **Through the bamboo slats of a nipa hut**, hard sun in stripes, dust in the air; outside, a dry paddy and a dirt road; inside the dark, something big and still | Waiting | Cards "WHAT IF... / the Tiger Japan bought had reached Luzon" then "SAN MANUEL, LUZON / January 1945" | Sun stripes, dust motes, heat haze | Cicadas, a dog barking, distant engines |
| 2 | 3.5 | 8.0 | FOV 12, telephoto down the road | Two **Shermans** of the 716th Tank Battalion and infantry advance past palms and a burnt-out hut | US: "Watch the huts. They dug their tanks in under them." | Dust | Engines |
| 3 | 3.0 | 11.0 | FOV 36, behind the Tiger's turret inside the hut: the 88 traversing behind a wall of woven bamboo | | COMMANDER: "Wait... now." | Dust shaken from the thatch | Turret hum |
| 4 | 3.0 | 14.0 | FOV 44, outside, low | **The 88 fires through the hut wall**: bamboo and thatch blown outward | | Muzzle blast tearing the wall away, thatch flying | 88 report |
| 5 | 3.5 | 17.5 | FOV 14, telephoto | The lead Sherman stops and burns; infantry dive into the dry paddy | | Brew-up, soot-black | Boom, shouting |
| 6 | 4.0 | 21.5 | FOV 40, low in front of the hut | The second Sherman fires into the hut: **the hut explodes into splinters** around the Tiger, which is unhurt and now fully revealed in Japanese markings; it fires again; the second Sherman burns | "Again!" | Splinters, dust, the Tiger emerging from the wreck of the hut | Report, crash, report |
| 7 | 5.5 | 27.0 | FOV 52, crane up over the barrio: palms, smoke, the Tiger in the ruins of the hut | | Card "In truth, Japan paid for it in 1944. / It went to Bordeaux and never sailed." | Heat haze, smoke | Cicadas return |
| end | 1.4 | **28.4** | | Black 1.0 + hold 0.4 | | | |

## Music
**Silence.** Cicadas, a dog, heat. The waiting in the hut is the tension, and the 88 through the bamboo wall should come out of quiet. Music returns only under the end card: a **sparse, slow low-string line**, out with the black.
Sound effects first; the music sits under them, on the player's music slider.

## How it differs from the other films
The only **tropical** setting (palms, bamboo, nipa huts, dry-season heat), the only film opening **through woven bamboo slats**, and the only hero **firing through a building it's hidden in**. Chi-To's paddies are flooded in a misty spring dawn; these are dry in hard noon sun. The Sherman's shot **destroys the hut, not the tank**: no bounce.

## Performance note
Whatever the new set, avoid the current film's stutter causes: `Lighting.ClockTime` set every frame, shadow-casting PointLights moved every frame, beams rebuilt every frame (see the earlier read).

## Earlier proposal (set aside)
The ship's-hold crate reveal, trimmed, with a WHAT IF card. Replaced after the owner chose WHAT IF battles.

## Open for the owner
- The invented markings ("六號") and the index title "HEAVY TANK No.6" come from a game name. Keep them inside the WHAT IF, or retitle "TIGER I (JAPAN)"?
- Index subtitle: "The voyage that never was" → "San Manuel".

[[Storyboards/README|Storyboards]] · [[Film Audit 2026-12-05]] · [[Legendary Cutscenes]]

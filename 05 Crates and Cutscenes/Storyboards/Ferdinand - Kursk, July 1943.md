---
tags: [cutscene, storyboard]
film: Ferdinand
module: ReplicatedStorage.Squads.CutsceneFerdinand
status: PROPOSED (awaiting owner approval)
updated: 2026-12-05
---
# Ferdinand: "Kursk, July 1943"

**Now:** 42.1 s (audit), worst freeze in the game (2.3 s frame), 68 hitches. **Proposed:** 28.9 s including the fade-out.

## The film as it is now
Kursk, northern face, 9 July 1943, wheat under a white sky. A line of Ferdinands advances; T-34s crest a ridge; the 88s fire at 2,200 m; the T-34s burn; return fire bounces off the front plates; a second wave dies; the line moves on.

| # | s | Running | Camera | Action / subtitle |
|---|---|---|---|---|
| 1 | 5.0 | 5.0 | FOV 46, low in the wheat, pans with the middle Ferdinand | Card "KURSK, PONYRI / 9 July 1943" |
| 2 | 4.2 | 9.2 | FOV 40, high behind the line | COMMANDER: "Russian tanks on the ridge. Eleven o'clock." |
| 3 | 2.6 | 11.8 | FOV 9 telephoto on a T-34 | |
| 4 | 5.0 | 16.8 | FOV 38, close on Ferdinand 3 | Halt, guns traverse. "All Ferdinands, halt! Range two thousand two hundred." "Fire at will." |
| 5 | 2.6 | 19.4 | same framing | Three 88 volleys |
| 5b | 4.5 | 23.9 | FOV 10 telephoto | Three T-34s brew up within ~1.2 s. GUNNER: "Hit. He's burning." |
| 6 | ~4.2 | ~28.1 | FOV 40 near Ferdinand 1 | Seven random return-fire beats (bounces, geysers). "Another one off the front plate. They can't get through." |
| 7 | ~7.7 | ~35.8 | same | "Next. The one on the right." Two more volleys. "Hit!" Two more kills |
| 8 | 4.5 | 40.3 | FOV 44 beside the line | "Advance. Panzer marsch." |
| end | 1.4 | ~41.7 | | Black 1.0 + hold 0.4 |

## Proposed cut (≤ 30 s)
One engagement, told once: spot, halt, fire, burn, the answer bounces off, one more kill, move on.

| # | s | Running | Camera | Action | Subtitle | VFX | Sound |
|---|---|---|---|---|---|---|---|
| 1 | 3.5 | 3.5 | FOV 46, low in the wheat, flattened stalks in the foreground, slow pan with the middle Ferdinand | Line advances abreast | Card "KURSK, PONYRI / 9 July 1943" (3.5 s) | Dust trails, distant smoke columns | Engines, distant war |
| 2 | 3.0 | 6.5 | FOV 9 telephoto: T-34s come over the ridge in heat haze | Enemy appears | "Russian tanks on the ridge. Eleven o'clock." | Haze thinned | Faint engines |
| 3 | 4.0 | 10.5 | FOV 38, close on Ferdinand 3, slow push | Line halts, guns traverse | "All Ferdinands, halt. Fire at will." | | Traverse gear |
| 4 | 2.0 | 12.5 | same framing | Three 88s fire, staggered 0.5 s; recoil settles in ~1 s | | Muzzle blast (short, not flame-like), dust ring | Three gun reports |
| 5 | 4.0 | 16.5 | FOV 10 telephoto on the ridge | Two T-34s hit and brew up, **0.8 s apart** (was three in 1.2 s) | "Hit. He's burning." | Soot-black wrecks, fire, smoke | Boom ×2 |
| 6 | 4.0 | 20.5 | FOV 40 near Ferdinand 1 | One T-34 answers: flash, then a round **bounces off the front plate** (one bounce, one wheat geyser) | "Off the front plate. They can't get through." | Tracer, sparks, geyser | Ricochet clang |
| 7 | 3.5 | 24.0 | same, slight pan right | Ferdinand 2 fires; the shooter brews up | "The one on the right." | Wreck fire | Gun, Boom |
| 8 | 3.5 | 27.5 | FOV 44 beside the line, it rolls past the camera | Line moves on through the wheat, track marks left behind | "Panzer marsch." | Dust, flattened wheat | Engines, tracks |
| end | 1.4 | **28.9** | | Black 1.0 + hold 0.4 | | | Fade |

## What's cut and why
- **Shot 2 (high behind the line):** the telephoto of the T-34s does the same job faster; the commander's line moves onto it.
- **Second telephoto pass and the "Hit!" line:** repeats shot 5.
- **Five of seven return-fire beats:** one clear bounce tells the "can't get through" story; seven random beats were the longest unscripted stretch (variable 3.2–5.3 s).
- **One of the three first-wave kills and one of the two second-wave kills:** three kills in 1.2 s was the freeze (below); fewer, spaced kills read better too.

## Performance notes for the Coder/VFX (the 2.3 s freeze)
- **Likely cause:** `K.kill` → `S.brewUp` (LegendaryCutscenes ~1115–1196) runs three times within ~1.2 s, right on the cut to the telephoto. Each call walks every descendant of the T-34 synchronously to recolour it and creates several emitters. Fix idea: pre-scorch copies of the wrecks before the fade-in and swap them in, or space kills ≥ 0.8 s apart; at most two brew-ups on screen.
- **Per-frame wheat flattening** (lines ~108–147) loops over every stalk near the lanes every frame. Cap it to stalks near each tank (spatial buckets) or stop updating stalks already flattened.
- Not measured: whether these fixes remove the freeze. That needs a Tester run.

## Historical notes
- s.Pz.Jg.Abt. 654's Ferdinands fought at Ponyri/Maloarkhangelsk on the northern face; Ponyri fell about 10 July 1943, so the card's "9 July 1943" fits. *Sources: tankmuseum.org/?p=12795; en.wikipedia.org/wiki/653rd_Heavy_Panzerj%C3%A4ger_Battalion.* See [[Sources - Prototypes and Film Premises]].
- **A kill range of 2,000 m or more is UNVERIFIED**, so the proposed subtitle drops the number ("Halt. Fire at will." in place of "Range two thousand two hundred"). The telephoto still reads as long range.
- **The crop state in early July is UNVERIFIED.** Keep the wheat green-gold, not yellow (the owner dislikes yellow grass anyway).
- The subtitles are invented dialogue; no radio transcript exists. That is unchanged from now.

## Music
**Silence.** Heat, engines and the long gap between the 88s firing and the T-34s burning two kilometres away: the delay *is* the drama, and music would fill it. A **low held brass note** may sit under the end card only.
Sound effects first; the music sits under them, on the player's music slider.

## How it differs from the other films
The only **line of tank destroyers advancing abreast** and the only **two-kilometre shoot** under a hot white sky. **Overlap to watch:** the ISU-152 film is also Kursk wheat, and anachronistic (the ISU-152 entered service late 1943), so it should move, not this one. SU-152 has moved to the Dnieper. TOG II's wheat is wet and green in Italian rain; Tiger (P) shows Ferdinands static in Galician mud. One bounce is kept here, but it isn't the main beat.

## Open for the owner
- Keep two kills in the first volley (proposed) or three?

[[Storyboards/README|Storyboards]] · [[Film Audit 2026-12-05]] · [[Legendary Cutscenes]]

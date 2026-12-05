---
tags: [cutscene, storyboard]
film: SU100Y
module: ReplicatedStorage.Squads.CutsceneSU100Y
status: PROPOSED (awaiting owner approval)
updated: 2026-12-05
---
# SU-100Y: "One day late" (new concept)

**Now:** 51.1 s, the longest film, with 57 hitches and an EditableMesh memory warning. It is also a **workshop reveal**: factory gates swing open and "the prototype grinds out" ("That's the last seam. She's finished." / "Open the gates!"). And the premise rests on an **unverified** 1941 Moscow story. **Proposed:** a clearly labelled WHAT IF, 28.3 s.

## The film as it is now
Moscow (card: "KUBINKA, OUTSIDE MOSCOW / November 1941"), dusk at a snowbound city factory gate, with an air raid overhead.

| # | s | Running | Camera | Action / subtitle |
|---|---|---|---|---|
| 1a | ~7.2 | 7.2 | FOV 38, across the engine deck at a welder | "That's the last seam. She's finished." |
| 1b | 3.2 | 10.4 | FOV 34, along the barrel | Siren |
| 2 | ~4.6 | 15.0 | FOV 46, low at the gate | "Open the gates!" The gates swing open |
| 3a | ~7.7 | 22.7 | FOV 52, beside the gateway | "Steady... steady... Bring her out." It drives out |
| 3b | ~5.0 | 27.7 | FOV 44, crane | It stops in the road |
| 4 | ~3.5 | 31.2 | FOV 40, under the barrel | "Load! Elevation twelve. Toward the front." (the code raises it only 5°) |
| 5 | ~5.0 | 36.2 | FOV 48, slow-mo fire | "Fire!" 130 mm, shockwave, workers' arms up |
| 6 | ~7.7 | 43.9 | FOV 40, wide street | "Hurrah!" "Again! Load!" Second shot |
| 7 | 7.2 | 51.1 | FOV 48, high pull-back | Card "The SU-100Y went straight to the front at Moscow. / It was the only one ever built." Black 1.4 + 0.4 |

## What the record says (sources)
- Built at the Kirov Works, Leningrad, to crack Finnish bunkers. **Finished on 14 March 1940, one day after the Winter War ended**, so it never fought in Finland. To Kubinka in summer 1940; it survives there.
- **Its 1941 Moscow service is DISPUTED and UNVERIFIED:** no unit, place or firing is documented. The current end card ("went straight to the front at Moscow") states that claim as fact.
- Source: en.wikipedia.org/wiki/SU-100Y (check Pasholok on Tank Archives). See [[Sources - Prototypes and Film Premises]].

## The concept
**WHAT IF... it had been one day earlier?** The job it was built for: a 130 mm naval gun against a concrete bunker on the Mannerheim Line. A big, simple, dramatic shot with a wry, true twist on the end card. No factory, no gates.

## Proposed cut (≤ 30 s)
| # | s | Running | Camera | Action | Subtitle | VFX | Sound |
|---|---|---|---|---|---|---|---|
| 1 | 4.0 | 4.0 | FOV 40, low behind the huge hull at a snowy forest edge (birch and pine), the long barrel over the camera | It waits, engine idling | Card "WHAT IF... / the Mannerheim Line, March 1940" | Light snowfall, exhaust | Wind, idle |
| 2 | 3.0 | 7.0 | FOV 34, along the barrel to the muzzle (the current shot 1b) | | | | |
| 3 | 3.5 | 10.5 | FOV 12, telephoto: a concrete bunker on the far ridge, snow on its roof | An MG fires from the slit; rounds spark harmlessly off the hull | "Bunker. Twelve hundred metres." | MG flashes, sparks | Distant MG, pings |
| 4 | 3.0 | 13.5 | FOV 40, under the barrel looking up its length | The gun elevates (to the angle the code actually sets) | "Load! Elevation five." | | Gear whine, breech clang |
| 5 | 4.5 | 18.0 | FOV 48, low behind, then a cut in front of the muzzle cloud (keep the camera **outside** the smoke: no white frame). Short slow-mo, about 2 s real | "Fire!" The 130 mm fires; recoil settles in about a second | "Fire!" | Snow shockwave ring, muzzle blast (no flame tongue) | Huge report, then silence |
| 6 | 4.0 | 22.0 | FOV 12, telephoto on the bunker | A direct hit: concrete chunks and snow; the MG stops | "Direct hit." | Concrete debris, dust (grey, not fire) | Boom arriving late |
| 7 | 4.5 | 26.5 | FOV 48, high pull-back over the forest edge | The SU-100Y alone in the snow, smoke from the muzzle | Card "It was finished on 14 March 1940, / one day after the Winter War ended." | Snowfall | Wind |
| end | 1.8 | **28.3** | | Black 1.4 + hold 0.4 | | | |

## What's cut and why
- **The welder, the gates and the roll-out (about 28 s):** the forbidden workshop reveal, and most of the length.
- **The city set, the air raid, the crowd and "Hurrah!":** the raid spawner created tracers, flak and sounds all film, and the big set made `S.slow()` (which walks every part in the scene) hitch at the firing moment.
- **The second shot:** one shot is the story.
- **The "Moscow 1941" end card:** unverified; replaced by a fact that is sourced.

## Performance notes
- A forest edge and one bunker are a far lighter set than six streets and a factory. Keep the slow-mo to one short stretch.
- Find the source of the EditableMesh memory warning (the module itself makes none; probably the kit or the tank build). Not checked.

## Alternative
Keep **Moscow, 1941** as the setting but label it **WHAT IF** ("It may have fought at Moscow; no record of it firing survives."), and still drop the factory reveal.

## Note
The SMK film is also set in the Winter War (snow, Finnish line). The two will look alike; the VFX Artist can give this one a grey March overcast and different light.

## Music
**Music.** Silence at the forest edge. As the long 130 mm barrel rises onto the bunker, **slow low strings in a Russian style** (no choir: speech is subtitles only) build under the lay, then **cut to silence on the shot**. The end card ("one day after the Winter War ended") plays over wind alone.
Sound effects first; the music sits under them, on the player's music slider.

## How it differs from the other films
The only **naval 130 mm** and the only shot across **open snow at 1,200 m from a forest edge** in March light. **Overlaps to watch:** the SMK film is also the Winter War in birch forest, but it fights *inside* the forest in December and Finnish rounds bounce off it; here the camera stays at the edge looking out. The KV-2 also kills a bunker, but a log-and-concrete one on a June road at point-blank range. **Suggest:** cut the MG rounds sparking off the hull (shot 3), which reads as a small bounce beat; keep the flashes in the slit only.

## Open for the owner
1. The Mannerheim Line WHAT IF (proposed), or a WHAT IF at Moscow?
2. Index subtitle: "Moscow, 1941" → "One day late".

[[Storyboards/README|Storyboards]] · [[Film Audit 2026-12-05]] · [[Legendary Cutscenes]]

---
tags: [cutscene, history, tanks]
status: PROPOSED (awaiting owner approval)
updated: 2026-12-05
---
# Experimental tanks: films and WHAT IF labels

The owner's request: the experimental tanks (IS-3, Maus, O-I and the rest) now appear in battle through the **Experimental tank** support order. Which of them lack a film, and which films need a **WHAT IF** label?

**The rule** ([[Design Decisions]], Nov 2026, sharpened by the owner on 5 Dec 2026): prototypes that never fought get **WHAT IF battle films**, not trial films. Each shows a real front and year where it could plausibly have fought, against real enemies, with a "WHAT IF..." card first and the true story on the end card.

## The experimental list in the game
From `ReplicatedStorage.Squads.Support`, `S.ExpTankBy` (about lines 293–304), read 5 Dec 2026:
- **US:** M6A1 (from 1942), T26E4 (1945)
- **Germany:** Neubaufahrzeug (any year), Tiger (P) (1942), Maus (1944)
- **USSR:** SMK (any year), KV-220 (1941), T-34-57 (1943), IS-3 (1945)
- **Japan:** Ka-Chi (1943), Tiger (Japan) (1944), O-I (1945)
- **UK:** TOG II (1941), Black Prince (1945)

## Status of each one
Combat status and sources: [[Sources - Prototypes and Film Premises]].

| Tank | Fought in WW2? | Film now | Proposed storyboard | Label |
|---|---|---|---|---|
| M6A1 | NO | "What if: Normandy, 1944" (battle engine) | [[M6A1 - The Gela Plain]]: WHAT IF, Sicily, July 1943 | WHAT IF ✅ |
| T26E4 | YES, one (Dessau, Apr 1945) | "Dessau" | [[T26E4 - Dessau]] | none needed ✅. Victim DISPUTED |
| Neubaufahrzeug | YES (Norway, Apr 1940) | "Norway, April 1940" (battle engine) | [[NbFz - Kvam's Knee]]: Kvam, 25 Apr 1940 | none needed ✅ |
| Tiger (P) | YES (command tank, s.Pz.Jg.Abt. 653, from Apr 1944) | "The Porsche Tiger" (battle engine) | [[TigerP - Command Tank 003]]: Tarnopol relief | none needed ✅ |
| Maus | NO | "What if: the Oder, 1945" (battle engine) | [[Maus - The Crossroads at Wunsdorf]]: WHAT IF, Wünsdorf | WHAT IF ✅ |
| SMK | YES (Summa, Dec 1939) | "The Winter War, 1939" | not storyboarded (short film) | none needed ✅ |
| KV-220 | YES, but **with a KV-1 turret and 76 mm** (Leningrad, Oct 1941) | "Straight from the factory": **the 85 fires**, factory-gate start | not storyboarded here | ⚠️ **Fix:** show the 76 mm, or add WHAT IF for the 85 mm. The factory-gate opening may count as a workshop reveal |
| T-34-57 | YES (21st Tank Bde, Kalinin, Oct 1941) | "Moscow, 1941" (battle engine) | [[T3457 - The Airfield Raid]]: Migalovo, 17 Oct 1941 | none needed ✅ |
| IS-3 | NO (none before 9 May 1945) | "What if: Berlin, 1945" (battle engine) | [[IS3 - The Searchlights]]: WHAT IF, Seelow Heights | WHAT IF ✅ |
| **Ka-Chi** | NO | **No film** | | ⚠️ Epic, so no film under the current rules. Owner call: leave it, or raise its rarity and make a film? |
| Tiger (Japan) | NO (never delivered) | "The voyage that never was": crate in a ship's hold, no WHAT IF card | [[TigerJP - San Manuel]]: WHAT IF, Luzon, Jan 1945 | WHAT IF (proposed) |
| O-I | NO (a turretless hull that broke in 1943) | "The hundred-tonne secret": a finished O-I running in 1945, no label | [[OI - The Khingan Steppe]]: WHAT IF, Manchuria, Aug 1945 | WHAT IF (proposed) |
| TOG II | NO (one built, 1941) | "The Old Gang": a trial at Fosters' ground | [[TOGII - Aquino]]: WHAT IF, Italy, May 1944 | WHAT IF, **APPROVED 5 Dec**; replaces the quick-fix trim when built |
| Black Prince | NO (6 prototypes, c. May 1945) | "A week too late": a proof trial | [[BlackPrince - The Reichswald]]: WHAT IF, Feb 1945 | WHAT IF (proposed); replaces the quick-fix trim once approved |

## Other prototype films (not on the experimental list)
| Tank | Fought? | Film now | Proposed storyboard |
|---|---|---|---|
| Type 5 Chi-Ri | NO (gun never fitted) | "The prototype rolls out": workshop reveal | [[ChiRi - The Terraces of Kirishima]]: WHAT IF, Kyushu, Nov 1945 (a double WHAT IF: its gun never worked) |
| Type 4 Chi-To | NO (never issued) | "Sagami Arsenal": workshop reveal | [[ChiTo - The Causeway]]: WHAT IF, Kanto Plain, spring 1946 |
| **Type 5 Ho-Ri** | **NO: never built** | "The prototype": display reveal of a vehicle that never existed | [[HoRi - The Cliffs of Kushikino]]: WHAT IF, Kushikino, Nov 1945 (Iwo Jima rejected as anachronistic) |
| SU-100Y | NO in Finland (finished a day after the war ended); Moscow 1941 UNVERIFIED | "Moscow, 1941": factory-gate reveal | [[SU100Y - One Day Late]]: WHAT IF, Mannerheim Line, March 1940 |
| T95 | NO | "What if: the Siegfried Line" | [[T95 - The Dragon's Teeth]]: WHAT IF, Roetgen, Sept 1944 |
| Panther II | NO | "What if: the Ardennes" | [[PantherII - The Maginot Casemate]]: WHAT IF, Alsace, Jan 1945 |

## Summary for the owner
- **Lacking a film:** only the **Ka-Chi** (Epic, so none by the rules).
- **Every prototype that never fought now has a WHAT IF battle storyboard**, except KV-220 (it did fight, but its film shows the 85 mm), which still needs a fix.
- **Workshop or display reveals still in the game** until the storyboards are built: Chi-Ri, Chi-To, Ho-Ri, SU-100Y, and possibly KV-220 and TOG II.
- **Not checked:** the films' actual pictures (nobody played them). For battle-engine films I read the index, the template and each spec; for KV-220 only the header comment.

[[Storyboards/README|Storyboards]] · [[Legendary Cutscenes]] · [[Support and Manpower]]

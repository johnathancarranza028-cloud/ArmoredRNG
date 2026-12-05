---
tags: [cutscene, audit]
updated: 2026-12-05
---
# Film Audit, 5 Dec 2026

Every Legendary+ film timed against the new **30 s cap** and checked for choppiness. See [[Design Decisions]] (5 Dec: films are 30 s at most, smooth and light) and [[Open Work]].

## How it was measured
- Studio Play, client, through `DevHarness` (`_G.__run(id)`), all 39 films from `CS.List()` back to back, on the owner's PC.
- **Length** = film time from start to `CS.Play` returning (includes fades).
- **Frame data** from `RenderStepped`: average FPS, 1% low, longest frame, and "hitches" (frames over 50 ms).
- Studio FPS is not a real client figure (see [[Performance]]). Use the FPS numbers to compare films with each other, not against the 60 FPS target.

## Results
**6 of 39 pass the 30 s cap.** 33 run over.

| Film | Length (s) | Avg FPS | 1% low | Longest frame (ms) | Hitches | Notes |
|---|---|---|---|---|---|---|
| SU100Y | **51.1** | 37 | 16 | 442 | 57 | EditableMesh memory warning |
| KV1Z | **49.8** | 40 | 25 | 439 | 3 | |
| ChiTo | **46.1** | 52 | 25 | 466 | 8 | |
| TigerJP | **44.9** | 43 | **9** | 205 | **129** | constant stutter |
| OI | **44.7** | 41 | 25 | 236 | 4 | |
| ChiRi | **44.5** | 35 | 22 | 245 | 8 | **script error every frame** (below); opens "out of the hangar", a workshop reveal |
| Ferdinand | **42.1** | 26 | 16 | **2281** | 68 | worst freeze |
| M26 | **41.8** | 39 | 25 | 382 | 4 | |
| Jagdpanther | **40.7** | 37 | 23 | 1019 | 7 | 1 s freeze |
| T26E4 | **38.2** | 48 | 28 | 622 | 3 | |
| Crocodile | **36.7** | 29 | 21 | 1153 | 7 | 1.2 s freeze |
| BlackPrince | **36.2** | 36 | 22 | 471 | 8 | |
| IS2 | **34.3** | 43 | 27 | 312 | 4 | |
| TOGII | **34.3** | 35 | 21 | 364 | 10 | |
| StuIG33B | **34.3** | 38 | 20 | 478 | 11 | battle engine |
| Brummbar | **34.2** | 32 | 20 | 468 | 10 | battle engine |
| Comet | **34.0** | 37 | 23 | 376 | 5 | |
| NbFz | **33.9** | 39 | 25 | 278 | 3 | battle engine |
| KV220 | **33.8** | 36 | 22 | 356 | 4 | |
| T95 | **33.5** | 35 | 18 | 427 | 25 | battle engine |
| Jumbo | **33.4** | 39 | 22 | 365 | 8 | EditableMesh memory warning |
| T3457 | **33.2** | 39 | 22 | 525 | 6 | battle engine |
| SU152 | **33.0** | 33 | 16 | 1397 | 32 | battle engine; 1.4 s freeze |
| TigerII | **32.9** | 30 | 17 | 608 | 27 | |
| IS3 | **32.8** | 38 | 24 | 536 | 4 | battle engine |
| Maus | **32.8** | 39 | 24 | 425 | 3 | battle engine |
| TigerP | **32.8** | 38 | 21 | 510 | 7 | battle engine |
| ISU152 | **32.7** | 34 | 19 | 945 | 16 | ~1 s freeze |
| PantherII | **32.7** | 35 | 22 | 428 | 4 | battle engine |
| SU100 | **32.7** | 37 | 24 | 481 | 4 | battle engine |
| M6A1 | **32.6** | 37 | 23 | 439 | 3 | battle engine |
| PantherSperber | **32.5** | 32 | 21 | 627 | 9 | EditableMesh memory warning |
| Jagdtiger | **31.5** | 36 | 22 | 619 | 7 | |
| HoRi | 29.9 | 57 | 30 | 279 | 1 | pass (barely) |
| KV2 | 27.6 | 36 | 23 | 940 | 4 | pass; ~1 s freeze |
| Tiger | 22.4 | 32 | 15 | 493 | 25 | pass; stutters |
| T35 | 19.4 | 26 | 18 | 701 | 19 | pass; stutters |
| SMK | 18.4 | 40 | 25 | 353 | 2 | pass |
| Sturmtiger | 18.0 | 47 | 29 | 319 | 3 | pass |

## Findings
1. **The battle engine is one fix for 12 films.** IS3, Maus, T95, PantherII, M6A1, NbFz, TigerP, T3457, Brummbar, SU100, SU152 and StuIG33B all come from `Squads.CutsceneBattle` and all run 32.6–34.3 s. Trimming the engine's timeline by about 4 s brings all 12 under the cap.
2. **Ten hand-made films are far over (36–51 s)** and need real cuts, shot by shot: SU100Y, KV1Z, ChiTo, TigerJP, OI, ChiRi, Ferdinand, M26, Jagdpanther, T26E4. Crocodile and BlackPrince (36–37 s) need smaller trims.
3. **Nine are just over (31.5–34.3 s):** a 2–5 s trim each.
4. **Freezes (one frame of 0.9–2.3 s):** Ferdinand, SU152, Crocodile, Jagdpanther, ISU152, KV2. Probably scenery built or models cloned mid-film; build it before the fade-in.
5. **Constant stutter (many hitches):** TigerJP (129 hitches, 1% low 9 FPS), Ferdinand, SU100Y, SU152, TigerII, T95, Tiger.
6. **Script error in ChiRi** (`Squads.CutsceneChiRi` line 247): `Part is not a valid member of CFrame`, every frame. *Cause:* `for _, e in hg` loops over the whole `hg` table, including its `hg.Pivot` field (a CFrame), as if it were a part. *Fix:* loop with `ipairs(hg)`. Not fixed yet.
7. **EditableMesh memory budget warnings** in Jumbo, PantherSperber and SU100Y: something builds editable meshes and hits Roblox's memory budget. A mobile risk.
8. **ChiRi breaks a design call:** its drive comes "out of the hangar" and its subtitle is "The prototype rolls out": a workshop reveal, which films shouldn't be ([[Design Decisions]], Nov 2026).

## Not tested
- Mobile and console settings (`ForceMobile`, `ForceConsolePerf`) and real devices.
- Skip button, subtitles, the no-music rule, historical accuracy and visual quality: nobody watched the films. This was a stopwatch and frame-time run only.
- Whether each film's length includes a fixed fade that `CS.Play` adds; if it does, every film needs to fit in 30 s minus that fade.

[[Legendary Cutscenes]] · [[Home]]

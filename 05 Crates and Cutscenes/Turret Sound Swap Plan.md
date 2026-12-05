---
tags: [cutscene, audio, plan]
updated: 2026-12-05
---
# Turret Sound Swap Plan (5 Dec 2026)

**Problem:** `SND.Gear` (`LegendaryCutscenes` L39, rbxassetid://9116684830) is "Metal Impacts 3: multiple hits, rattles", so turrets in 14 films sound like metal tapping. `CutscenePantherSperber` L129 loops it at 2.2× as the IR-sight hum (the fast tapping). The owner chose to fix all 14 films (option B).

**Candidates** (Sound Designer, Roblox library, Pro Sound Effects, free; chosen from text descriptions, not listened to yet):
| # | Id | Name | Length | Notes |
|---|---|---|---|---|
| 1 | 9114841173 | Howitzer Tank 1 | 13.7 s | Hydraulic movement, servo whine. **Pick.** Risk: air release hiss. Needs a LoopRegion |
| 2 | 9114840954 | Howitzer Tank 2 | 17.2 s | Same session as #1 |
| 3 | 9116982665 | Motor Whir Big Machine Swivels 1 | 8.1 s | Telescope dome on its ring. **Fallback.** Risk: bursts, squeaks |
| 4 | 9125401025 | Bomb Bay Doors B-17 1 | 25.9 s | WW2-era electric servo; ends in a clunk |
| 5 | 9112838167 | Oil Pump Rhythmic Whine Whir 1 | 36.0 s | Tagged as a loop; may pulse |
Optional rumble layer: Conveyor Belt 1, 9113910299.
Panther Sperber IR sight: Transformer Hum 1, 9112889082, at about 0.05 only while the sight is on, or silence.

**Per film** (speed, volume; fade 0.2 s before every hard `:Stop()`; muted loops also `:Stop()`):
1. SU-100Y: L309 one-shot isn't a traverse → remove or `SND.Clang` ~0.35; L316 0.85 / 0.3, stop L332.
2. SMK: L257 0.95 / 0.35, stop L264.
3. Panther Sperber: remove the L129 loop and the L185 `hum.Volume` line; IR hum as above.
4. Jagdtiger: L131 0.8 / 0.2, stop L145.
5. Chi-To: L861 0.35×VOL; L882 speed `0.85 + 0.15*sin(πk)`; `:Stop()` at L885 and L891.
6. T26E4: L165 0.9 / 0.35, stop L178.
7. Sturmtiger (`LegendaryCutscenes` L3325): 0.8 / 0.3, stop L3336.
8. Tiger (`LegendaryCutscenes` L3867): an eyecup scrape, not a turret → remove.
9. O-I: L442 0.8, gate L459 0.3×VOL; L495 0.75, gate L507 0.35×VOL; `:Stop()` after L463 and L511.
10. Tiger II: L945 1.0, keep the 0.22/0.08/0 steps; L1010 0.75 / 0.3, `:Stop()` at L1037.
11. M26: L199 Pershing 0.95 / 0.3; L200 Panther 0.8 / 0.3; stops L278, L289.
12. IS-2 (`CutsceneDuel` L353): 0.9 / 0.25, stop L372.
13. Chi-Ri: L575 0.9, gate L593 0.35×VOL, `:Stop()` at L597.
14. KV-2: L220 0.75 / 0.4, stop L240.
Hand-cranked mounts get only a quiet gear rumble, not the motor whine: the Historian is checking each vehicle (see Turret Traverse Drives).

**Also:** `CrateCinematic` L33 `Chain` uses the same metal-impacts clip in the crate opening (Director/owner to decide). BM-13 L2318 is a retired film. The M26 western track (1838998447) plays through the sound-effects volume, not music.

Line numbers as read on 5 Dec; check them again before editing.

Related: [[Legendary Cutscenes]], [[Tank FX and Audio]], [[Open Work]].

## Decision (owner, 5 Dec)
The owner left the pick to the team: "whichever sounds realistic and not annoying for the players". Plan: #1 Howitzer Tank 1 with a LoopRegion over a steady stretch (no air hiss); if it hisses or grates, #3, then #5. The sound plays only while a turret actually moves, under the engines and guns (0.2–0.4), with fades in and out, and stops when the movement ends. Hand-cranked mounts (Historian's table) get only a quiet rumble. Panther Sperber: Transformer Hum at about 0.05, only while the IR sight is on. The owner hears the result in the film recordings before the Director saves.

## Per film after the Historian's check ([[Turret Traverse Drives]])
The owner left the choice to the team ("realistic, not annoying"), so the open calls take the most likely reading:
- **Gear rumble only (hand-laid):** Jagdtiger L131, Sturmtiger L3325, SU-100Y L316 (best call), the Tiger II handwheel (L945, if that is the gunner's fine lay), the O-I small turrets, Chi-To (the production tank).
- **Motor whine:** T26E4, M26 (Pershing and Panther), the Tiger II turret coming round (with the engine note rising under it), Chi-Ri, KV-2 (a slower, labouring whine), the O-I main turret, SMK (its relatives had electric drives).
- **IS-2:** whine for the big swing, rumble for the final lay.
- **Panther Sperber IR sight:** the faintest hum, only while the sight is on.
A rumble layer is needed for the hand-laid mounts: Conveyor Belt 1 (9113910299) at low volume and pitch, or the chosen motor clip pitched down with its whine filtered out (Sound Designer's call, by ear).

## Owner's own pick (5 Dec, later, in the film-quick-fixes session): supersedes the team's pick above
- `SND.Gear` → **9125924586** (a servo whir) at `LegendaryCutscenes` L39, which fixes every powered turret loop at once.
- Panther Sperber L129: the 2.2× loop → Transformer Hum 9112889082 at 1.0×.
- Jagdtiger L131 and the Tiger II gunner's handwheel L945: whine muted (hand-cranked).
- Sturmtiger, SU-100Y, Chi-To and the O-I small turrets (also hand-laid per [[Turret Traverse Drives]]): being put to the owner.
- `CrateCinematic` Chain and `SessionKit.Recovery` left as they are.

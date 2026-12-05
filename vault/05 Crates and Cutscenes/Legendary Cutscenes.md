---
tags: [cutscene]
updated: 2026-12-02
---
# Legendary Cutscenes

`ReplicatedStorage.Squads.LegendaryCutscenes` (about 227 KB, at Roblox's script size limit). A short film for each Legendary-and-above tank, played inside the crate opening or from the admin panel's SCENES tab.

- **API:** `CS.Has(id)`, `CS.List()`, `CS.Play(id, ctx)`.
- **Module scenes:** `Squads.Cutscene<Id>`, registered in `Squads.CutsceneIndex` as `{id, title, subtitle}` and wired as `require(mod)(S, {A3, SND, RunService})`.
- **S API:** `S.tank, S.camMove, S.track, S.every, S.wait, S.fov, S.focus, S.light, S.grade, S.smoke, S.fire, S.flash, S.bigBlast, S.tracer, S.house, S.rubble`… (`S.mgHit` does **not** exist).
- **Running-gear attributes:** `WheelC` / `WheelR` (spinning wheels), `CutShow` / `CutHide` and `KeepVisible`.

## Films
- **Hand-made:**
  - Tiger II (through the sight), Tiger JP (the voyage), Chi-Ri, Chi-To, Ho-Ri, O-I.
  - KV-1 (ZiS-5), KV-2, KV-220, SMK, SU-100Y, ISU-152, Ferdinand.
  - Jagdpanther, Jagdtiger, Panther Sperber, Jumbo, M26, T26E4.
  - Crocodile (Crépon, 7 Jun 1944), Comet (the Rhine), TOG II (wall smash), Black Prince (proof trial), IS-2 / Tiger (the `CutsceneDuel` "one shot").
- **Battle engine** ([[Cutscene Battle Engine]]): TigerP, NbFz, T-34-57, SU-100, Brummbär, SU-152, StuIG 33B.
- **WHAT IF:** IS-3 (Berlin), Maus (the Oder), Panther II (Ardennes), M6A1 (Normandy), T95 (Siegfried Line).

## Testing
In Play, on the Client:
1. `require(ReplicatedStorage.DevHarness)()`
2. `_G.__run(id)`, then `_G.__at(t)` to freeze at time t, and `_G.__skip()`.
3. Turn off the daily-reward GUI first.

Related: [[Cutscene Kit]], [[Design Decisions]].

The T-35's film stays: the tank is a Unique pull in the Moscow crate (decided 4 Dec 2026).

[[Home]]

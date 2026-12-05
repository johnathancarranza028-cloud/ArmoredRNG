---
tags: [client, onboarding]
updated: 2026-12-04
---
# Tutorial

A step-by-step coach on the first front (Pacific, Guadalcanal, `AreaDefs Tutorial = true`). Glowing buttons, bouncing arrows and beacons; each step waits for the player to actually do it, and steps already done are skipped.

- **`SPS.Tutorial`:** the steps (`STEPS`), pointers, SKIP (asks "SURE?", 5 s to confirm; turns hints off).
- **`SessionKit.TutorialServer`:** the scripted enemies:
  1. A troop truck behind Seawall: the first kill.
  2. **5 s after the truck dies:** a Chi-Ha ambush on Seawall that knocks the tank out (8 s tutorial repair); when it's back the Chi-Ha's gun has jammed.
  3. After the ambush: a Ha-Go (Coconut Grove), Ke-Ni (Airstrip) and Type 89 (Command Bunker).
  4. Island cleared: sets `Tut_Done`.
- **`Profiles.TutorialSlot2`:** once slot #2 is bought and a tank of the front's nation is spare (the first crate, either order), it goes into slot #2 by itself, out in the field too. On the tutorial front `autoFill` is off, so slot #1 stays the lent M2A4.

## Steps (8, since 4 Dec)
| # | Title | Do |
|---|---|---|
| 1 | Welcome to Guadalcanal | Walk to the glowing marker |
| 2 | First target | Open the map and send your tank to SEAWALL |
| 3 | Ambush! | Hold SEAWALL |
| 4 | Knocked out | Wait for the repair |
| 5 | Payback | Destroy the Chi-Ha |
| 6 | A bigger platoon | Buy slot #2, then open a crate |
| 7 | Take the island | Capture every point |
| 8 | Island secured | Walk through the north gate |

Measured (4 Dec, fresh profile): truck dead 9 s after the first order, ambush 21 s, repaired 29 s, Chi-Ha dead 33 s; slot + crate about 30 s more.

## Guards
- **AUTO** is refused on the tutorial front until the ambush is done (`Tut_Ambush`), with a message (`SquadServer` "Auto"). Before, AUTO pressed early took the island and sent the player to Leningrad with the tutorial on step 2.
- **Step 6 (v1567):** points at the HQ button (or the row once the HQ panel is open); on phones the step box tucks away while the panel is open.
- **Daily Reward** pop-up waits until the tutorial front is done (`Tut_Done`) ([[HQ Menu]]).
- **Hidden with H:** a "TUTORIAL [H]" tab stays on screen to bring it back.
- **Driving:** order steps point at DRIVE / F first, since the map and orders need you out of the tank.
- **Pointer:** the spotlight shade is cut on whole pixels; the CLICK word sits beside a ▼ arrow.

## Playtest history
- 4 Dec: four fake-player agents (speedrunner, hacker, button-mashing kid, bored quitter). The old 11-step tutorial put three shop steps before the first real fight, and its step 6 ("pick slot #2, then your new tank") was a dead end: the crate tank had replaced the lent M2A4 in slot #1, leaving nothing to pick. Fixed as above. See [[Bug Log]].

[[Home]]

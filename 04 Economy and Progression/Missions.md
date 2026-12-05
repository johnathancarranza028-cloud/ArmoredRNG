---
tags: [progression]
updated: 2026-12-02
---
# Missions

`Squads.MissionDefs` (shared) and `ServerStorage.Missions`.
- **Login streak:** day k pays `LOGIN[k]`. Missing a day restarts the streak, and it loops after day 7.
- **Dailies:** 3 a day (UTC midnight), the same for everyone that day.
- **Weeklies:** 3 a week (Monday 00:00 UTC).
- **Stats counted:** Kill, Tank, and others. Profiles calls `M.Progress(player, stat, n)` as you play.
- **Free crates:** `d.FreeCrates`.

[[Home]]

---
tags: [combat, support]
updated: 2026-12-02
---
# Support and Manpower

`ReplicatedStorage.Squads.Support` (shared data), `SessionKit.SupportServer` and `SPS.SupportClient`.

**MANPOWER** (player attribute) is a battle resource, not saved:
- Every front starts at `MANPOWER.Start`.
- It regenerates every second, and everything that pays you also gives a tenth of the Supplies in manpower, up to Max.
- Supplies are only for crates, upgrades and tanks.

## What it buys
- **Defensive:**
  - MG nest: rakes infantry within 80 studs.
  - AT gun: the nation's towed gun, dug in.
  - AA gun: a 40 mm Bofors-pattern gun with crew, firing at enemy aircraft within about 400 studs.
- **Offensive:** units (light tanks, infantry groups), strafing and bombing runs, artillery, smoke, and more.

## Targeting
`PlayerGui.SupportTarget:Fire(id)` shows a ground marker: green means allowed, red means not.

Related: [[Air War and Fighters]], [[Supplies and Economy]].

Kamikaze only from Leyte or 1945 (`S.KamikazeOK`); before that the Japanese ground pound is glide bombing. Bomb models: [[Bomb Models]].

[[Home]]

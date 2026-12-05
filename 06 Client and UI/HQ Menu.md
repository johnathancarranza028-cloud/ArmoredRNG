---
tags: [client, ui]
updated: 2026-12-05
---
# HQ Menu

`SPS.MenuClient` (about 195 KB) with `MenuClient.HQPanel` (v1567). The HQ menu's ScreenGui is still called "Garage".

## The HQ button and panel (v1567, Option A)
One **HQ** button on the left edge (72 × 72 PC, 56 × 56 phone; key **C**, **RB** on a pad) opens a field-file side panel (manila header like the loading screen) with ten rows in four groups:
- **Supply:** CRATES [G], MISSIONS [L]
- **Platoon:** INVENTORY [T], UPGRADES [U] (opens the factory, `SPS.FactoryClient`), MASTERY [J]
- **The War:** CAMPAIGNS [O], INDEX [N], REBIRTH
- **Command:** PARTY [Y], SETTINGS [P] (audio mix `Squads.AudioMix`, cutscene mode, night vision, credits)

Every old letter key still opens its page directly. Rows show live markers (free crates, missions to claim, Rebirth ready, party size); the HQ button has a red badge for rewards to claim and a gold dot for a free crate or Rebirth. On phones the panel is a 2 × 5 grid of 154 × 48 pt tiles over a scrim. The panel closes on a click outside (swallowed, so no ground order), B, RB, Esc or C. The HQ button hides while driving, in the factory, with the map open and during films. On a pad the open panel is the "menu" context of [[Input and Platforms]]. `dockBtns[id]` points at the rows, so badges and the Rebirth glow work as before. Design: [[Menu Rework Proposal]].

**STORE** is not in the panel: it is its own button under the Supplies counter, top right. ADMIN (F6, admins only) stays bottom-left. The old dock script is kept disabled as `ServerStorage.ScriptBackup.MenuClient_preHQPanel`.

## Other UI scripts
`Banners, ClockHUD, PlayerBoard` (roll call: Tab, or hold View on a pad), `PartyClient` (co-op), `AdminClient` (F6, admins only), `ServerNoticeClient`, `FPSCounter`, `ReplicatedFirst.LoadingScreen` (the field-dossier loading screen).

Related: [[Input and Platforms]], [[Tutorial]].

[[Home]]

---
tags: [economy, data, server]
updated: 2026-12-02
---
# Profiles and Saving

`ServerStorage.Profiles`: each player's profile in the DataStore `TankProfiles_v1`.

## Fields
- `Supplies, Bonds`, `Owned[tankId]` (copies) and `Slots[faction]` (6 tank ids).
- `Unlocked` (how many platoon slots take your own tanks), `Upgrades, Mastery, Rebirths, Flags, Seen, Receipts`.
- Missions and login state.

## One-off migrations
These are kept as `Flags`:
- `FilmsMigrated`: anything already owned counts as a film watched.
- `Mig_1940`: Paris became 1940.

## Studio sandbox
Set the workspace attribute `TestSandbox = true` for a throwaway profile. It is never saved and has 1M Supplies and every crate tank. Add `TestFresh` for a brand-new player, or `TestSlots = "A,B,..."` to choose the platoon. **Reset these before saving** ([[House Rules]]).

`ServerScriptService.ProfileServer` starts the service.

Related: [[Supplies and Economy]], [[Monetisation]].

[[Home]]

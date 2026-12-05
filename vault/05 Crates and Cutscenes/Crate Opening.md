---
tags: [crates, client, cutscene]
updated: 2026-12-02
---
# Crate Opening

`ReplicatedStorage.Squads.CrateCinematic` (about 150 KB). Opening a Supply Crate is a 3D cutscene on its own set: a floodlit concrete pad in a sandbagged depot at dusk, with red marker smoke, far south of every battlefield.
1. The screen fades to black.
2. The crate drops from the sky and slams down.
3. It bursts.
4. For Legendary+: the tank's film ([[Legendary Cutscenes]]).
5. The tank rises onto the turntable.

The set is built once on the client and reused, and the scene's light replaces the area's while it runs. `Squads.CrateModels` holds one crate look per front.

## Fixed (2 Dec)
- The front's ground over the crate pad: the Outskirts are now put away even if they're built during the scene.
- Light dimmed: floodlights 1.6, softer lens glow, bloom 0.3.

Related: [[Rarity and Crates]], [[Monetisation]].

[[Home]]

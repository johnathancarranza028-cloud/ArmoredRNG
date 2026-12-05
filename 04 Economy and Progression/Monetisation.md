---
tags: [economy, store]
updated: 2026-12-02
---
# Monetisation

- **`Squads.PassConfig`:**
  - **Luck Boost pass:** Rare+ weigh double. It uses the old "Skip Crate Cutscenes" pass ID, so its buyers keep it.
  - **AutoSkip pass:** crate openings go straight to the result, and it's the only way to skip an opening by hand.
  - **Bonds packs.**
- **`ServerScriptService.PassServer`:** publishes ownership as player attributes: `HasLuckBoost`, `CanSkipCrate`, `CanAutoSkip`.
- **`ServerScriptService.BondsServer`:** the game's single `ProcessReceipt`. It only confirms once the Bonds are on the profile and saved, and pays each receipt once. Players in regions that restrict paid random items can't buy packs.
- **`Squads.AutoConfig`:** who gets AUTO mode (a group, a pass, or everyone if neither is set).

Related: [[Rarity and Crates]], [[Profiles and Saving]].

[[Home]]

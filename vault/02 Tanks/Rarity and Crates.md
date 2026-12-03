---
tags: [tanks, economy, crates]
updated: 2026-12-02
---
# Rarity and Crates

## Rarities
Common, Uncommon, Rare, Epic, Legendary, Mythic, Unique, Exotic (`TankCatalog.Rarities`).

## Crates
There is one Supply Crate per nation: US, German, British, Imperial (Japan) and Soviet. Some fronts have area crates (`AreaCrates`), and Elite crates open with War Bonds.

## Mechanics
- **Rolls:** `RollCrate`, `Chance`, `TankOdds`, `PityRolls` / `PityRarity` (a guaranteed rarity after a dry streak), and `COMMON_MIN_SHARE`.
- **Luck Boost game pass:** Rare and above weigh double (`PassConfig.LuckBoostPassId`, `LUCK_MUL`).
- **Duplicates:** every copy adds to `Owned[id]`. Each copy fills one platoon slot and gives the tank's [[Mastery]] XP.
- **Nov 2026 per-crate rebalance:** the same tank can carry a different rarity in different crates (`RarityIn`). For example, Crocodile is Legendary only in the UKGold crate.

The opening itself is described in [[Crate Opening]], and the films for Legendary and above in [[Legendary Cutscenes]].

Related: [[Supplies and Economy]], [[Monetisation]].

[[Home]]

---
tags: [economy, progression]
updated: 2026-12-02
---
# Upgrades

`ReplicatedStorage.Squads.Upgrades`: the upgrade paths bought with Supplies in the factory (Menu > UPGRADES). `U.Apply(unit, levels, tankType)` turns levels into unit fields.

| Tree | Upgrades |
|---|---|
| **Main** (the whole platoon) | Vision, Tank Commander (360° view), Experience, Quartermaster, Mechanic Crews |
| **Light / Recon** | Recon Range, Field Mechanic, Scout Speed, Camouflage |
| **Medium** | Gunnery Drills, Fire on the Move, Hard-core Shot, Spare Tracks |
| **Heavy** | Extra Plating, Spall Liners, HE-Frag, Sidescraping |
| **Assault Guns** (SPG / TD) | Camo Nets, Rangefinder, Ambush Shot, Dug-in, **Gun Crew Drill** (−7% reload, +15% laying speed per level; changed 2 Dec, see [[Design Decisions]]) |
| **Artillery** | Forward Observers, Fire Direction Centre, Adjust Fire, Howitzer Drill, Heavy HE, Gun Pits, Sound Ranging |

- **On the tanks:** `Squads.UpgradeKit` shows the Heavy and Medium upgrades on the models: spare track links on the glacis, appliqué plates and so on.
- **In the factory:** `SPS.FactoryClient` builds the Tank Works scene (`WorkshopHall`, `WorkshopLife`, `WorkshopExtras`, `WorkshopAnims`).

Related: [[Mastery]], [[Tank Combat]].

[[Home]]

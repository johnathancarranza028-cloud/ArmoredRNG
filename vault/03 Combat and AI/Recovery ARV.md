---
tags: [combat, recovery, vehicles]
updated: 2026-12-02
---
# Recovery ARV

`SessionKit.Recovery`. Knocked-out enemy vehicles are stripped for Supplies by your nation's armoured recovery vehicle:
- US: M32 TRV
- Germany: Bergepanther
- USSR: T-34-T
- Japan: Se-Ri

## Flow
1. Click a wreck (or its SCRAP tag) to queue it.
2. The ARV drives out of camp and swings its crane over the wreck.
3. It strips the wreck in about 6 s and pays the Supplies.
4. It heads home.

## Model
Built by `Tools.ARVBuilder` from each nation's tank hull: turret off, recovery gear on. Output: `ServerStorage.VehicleTemplates.ARV_<nation>`, rigged as a soft unit.

## Owner requests (2 Dec)
More detailed TRV models, and fix parts that spin with the road wheels ([[Running Gear]]).

[[Home]]

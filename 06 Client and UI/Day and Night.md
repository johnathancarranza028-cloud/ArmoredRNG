---
tags: [client, world]
updated: 2026-12-02
---
# Day and Night

- **`Squads.DayNight`:** one server clock from the shared server time.
  - `D.Clock()`, `D.Dark()` (0..1 with dusk and dawn fades), `D.IsNight()`.
  - A full day is `CYCLE` seconds. The tutorial is always daytime.
- **`SPS.AreaLighting`:** sky, haze, colour and weather per front.
- **`SPS.NightVision`:** an image-intensifier look.
- **`SPS.NightLights`:** town lamps and lit windows near the camera.
- **`SPS.ClockHUD`:** DAY, DUSK, NIGHT or DAWN plus military time.

[[Home]]

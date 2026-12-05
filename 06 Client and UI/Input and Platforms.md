---
tags: [client, platform]
updated: 2026-12-02
---
# Input and Platforms

- **`Squads.InputMode`:**
  - `Platform()`: Console, Mobile or PC.
  - `Gamepad()`, `Ray()` (from the mouse or the centre crosshair), `Device()`.
- **`SPS.GamepadControls`:** a centre crosshair, (A) to act, and a virtual cursor in menus.
- **One button, one action (v1567):** `Squads.InputContext` routes every pad press to one context: Driving > Aiming support/targeting > an open menu or map > Commanding. Driving: RT fires, R3 artillery aim. Commanding: A selects/targets, RT toggles AUTO, X ground order. Hold View = scoreboard, tap View = cursor, double-tap View = hide the guide. RB (or C on PC) opens the HQ panel. "Driving" holds 1.5 s after you leave a tank so a late RT never reaches AUTO.
- **`SPS.MobileLayout`:** fits the HUD to phones.
- **`SPS.ConsolePerf`:** a lighter look on consoles: small parts stop casting shadows, among other changes.
- **Telemetry:** `ServerScriptService.DeviceLog` and `ClientDiag` / `ClientDiagLog` report devices and on-screen state from live servers.

Related: [[Performance]].

[[Home]]

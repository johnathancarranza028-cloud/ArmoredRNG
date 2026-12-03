---
tags: [server, admin]
updated: 2026-12-02
---
# Admin and Live Ops

- **`ServerScriptService.AdminServer` + `SPS.AdminClient` (F6):**
  - **Who:** owner, group top rank, the `ADMINS` list, and everyone in Studio.
  - **Tabs:** PLAYER (Supplies, slots, upgrades, reset), TANKS (give / remove), BATTLE (teleport, clear the front, reveal), SCENES (play films).
- **`ServerScriptService.ServerUpdate`:** pushes a new version without waiting. Rejoin is a soft shutdown through a hand-over server; Shutdown saves and kicks everyone.
- **Diagnostics:** `ServerScriptService.ClientDiagLog`, `DeviceLog`, `SessionKit.BalanceLog`.

[[Home]]

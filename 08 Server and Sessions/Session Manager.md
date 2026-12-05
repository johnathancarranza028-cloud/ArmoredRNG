---
tags: [server, sessions]
updated: 2026-12-02
---
# Session Manager

`ServerScriptService.SessionManager`: every player fights their own war.
- On join, `ServerStorage.SessionKit` is cloned for them as `ServerStorage.Sessions.S_<UserId>` and started.
- **Separation:** separate enemy folders (hidden on other clients by `SPS.SessionView`) and separate collision groups (`Kit.U / I / R`), so shots and sight lines pass through other players' battles.
- **`SessionKit.Kit`:** the session context (`Kit.Player`, `Kit.UserId`, collision groups). Every module in the clone requires its siblings.
- **Co-op parties:** up to 3 commanders fight the leader's battle (`SPS.PartyClient`).
- **`ServerScriptService.SquadColors`:** each player's colour for tags, pennants and map dots (`SPS.AllyMarks`).

Related: [[Area System]], [[Admin and Live Ops]].

[[Home]]

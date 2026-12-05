---
tags: [combat, world]
updated: 2026-12-04
---
# Destruction

`SessionKit.Destruction` (per session) and `ServerStorage.Destruction`. What a shell does to what it hits:
- **Window glass:** shatters, and the wall around it is blasted open.
- **Shell walls:** a jagged hole.
- **Interiors:** floors collapse, furniture is thrown, and positions there are lost.
- **Solid blocks:** scorch and chunks.
- **Small props:** knocked flying.
- **Ground:** a crater. `CraterClient` / `CraterMesh` turn it into a smooth mesh bowl, and `GroundCut` cuts the slab. Clods are raycast onto the ground, and a bowl that isn't dug into terrain drops to the lowest ground under its rim, so neither floats on a slope (4 Dec).

## Related systems
- **Collapses:** the server sets the final pose and the clients animate it (`CollapsePose`, `SPS.CollapseAnim`).
- **Trees:** tanks knock trees flat (`SessionKit.TreeFell`).

Related: [[Enemy Infantry]], [[Performance]].

[[Home]]

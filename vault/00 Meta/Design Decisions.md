---
tags: [meta, design]
updated: 2026-12-02
---
# Design Decisions

Every design call, newest first. Add one entry per decision: the date, the call, the reason, and the notes it touches.

## 2026-12-02: knowledge graph lives in `graphify-out/`, with no per-node notes in the vault
- **Call:** the graph is exported back into the vault as:
  - `GRAPH_REPORT.md`, an Obsidian note.
  - `graph.html`, the interactive graph.
  - `graph.json`, the queryable graph.
- **Not exported into the vault:** Graphify's one-note-per-node export (436 notes) is only written when asked (`--obsidian-dir`), to a folder **outside** the vault.
- **Why:** those notes reuse the real notes' names (Bug Log, Changelog, Area System…), so every `[[link]]` in this vault would become ambiguous.
- **Touches:** [[Home]], `CLAUDE.md`.

## 2026-12-02: casemate traverse is the real arc and never widens
- **Call:** the Assault Guns upgrade *Gun Crew Drill* no longer adds +3° of traverse per level. It now lays the gun **15% faster** per level (`u.LayMul`), alongside the existing −7% reload per level.
- **Why:** the owner reported hull-mounted guns swinging far past what the mount allows, until the gun came off and went through the hull. A casemate's arc is physical (War Thunder and the real vehicles), so drill can't widen it.
- **Touches:** [[Upgrades]], [[Turret and Gun Rig]], [[Tank Combat]].

## 2026-12-02: casemate guns pivot at their mount
- **Call:** a casemate gun (`Casemate` ≤ 30° in [[Tank Catalog]]) turns about the point on its bore level with the trunnion (the `Gun.Mantlet` marker), not about a ring centre behind it.
- **Why:** pivoting from the ring centre swung the mantlet sideways out of its opening.
- **Touches:** [[Turret and Gun Rig]].

## Nov 2026: per-crate rarity rebalance
- **Call:** these tanks dropped below Legendary:
  - BM-13 and Sd.Kfz. 251/22 → Rare.
  - IS-1, M7 and PW-42 → Epic.
  - Firefly also dropped.
  - Legendary+ films exist only for Legendary and above.
- **Open question:** the T-35 has a film but is now Epic in the Moscow crate. Retire the film or not?
- **Touches:** [[Rarity and Crates]], [[Legendary Cutscenes]].

## Nov 2026: legendary films are about 30 s action scenes
- **Call:** films run about 30 s, with dramatic action, or something funny. No "rolling out of the workshop" reveals.
- **Call:** prototypes that never fought get clearly labelled **WHAT IF** battle scenes.
- **Touches:** [[Legendary Cutscenes]], [[Cutscene Battle Engine]].

## Cutscene style (from DesignNotes)
- **Reference:** a documentary "one shot" clip. The sequence:
  1. The enemy fires first and misses.
  2. Hero shots of the tank in tall grass.
  3. The turret swings onto the camera, then a slow push into the muzzle.
  4. A slow-motion round with a stat card.
  5. Top-down strike, then the wreck burning.
- **Disliked:**
  - Long shaking after a shot. The recoil knockback should be over in about a second.
  - Rust-red wrecks: wrecks are soot-black.
  - Flamethrower-like barrel fire.
  - Neon shell stripes.
  - Yellow grass.
  - A blank white frame from the camera sitting inside smoke or a muzzle brake.
  - Parts sticking out of models.
  - Low cutscene frame rate.
- **Liked:**
  - The old Tiger "Over the hill" film.
  - Track marks and flattened grass.
  - The Tank Commander upgrade.

[[Home]]

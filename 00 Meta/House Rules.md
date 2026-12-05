---
tags: [meta, rules]
updated: 2026-12-05
---
# House Rules

The owner's standing rules. Every change must follow them. Source: `ServerStorage.DesignNotes` plus the owner's instructions in chat.

## Saving and publishing
- Only ever **save** the place (`save_place`). Never publish: the owner publishes.
- Save after every finished task.
- Before saving, clean up:
  - Reset these workspace attributes to nil: `TestSandbox, TestFresh, StudioStartArea, ClockOverride, FighterLog, ForceMobile, BalanceRun, BalanceDone, ForceConsolePerf, _ALog, _AATestOut, TestSlots`.
  - Delete every `workspace._View` folder.
  - Remove `ReplicatedStorage.DevHarness`. It is a copy of `ServerStorage.DevHarness` used only for testing.

## Content
- No AI or text-to-speech voice lines anywhere: subtitles only.
- No music in crate openings or cutscenes. Default (non-legendary) openings stay quick.
- Everything historically accurate: real tanks, guns, shells, places and dates. Use War Thunder and real-life stats.
- No overlapping parts at all (models, track prints, props).
- Foliage is real tree models, never balls.
- Camp life: no animated soldiers.
- Legendary+ cutscenes must be skippable (Settings > Cutscenes).

## Meshy (AI-generated 3D models), owner, 5 Dec 2026
- **What it's for:** props, scenery and set dressing (crates, sandbags, rubble, fences, barrels, camp gear, film backdrops), and rough reference meshes to model over.
- **Not for vehicles:** tanks and aircraft stay hand-built in Blender from scale drawings. A Meshy mesh may be used only as a rough blocking reference for them, never shipped as the model.
- **Every Meshy model is cleaned before it goes in the game:**
  - Reduced to a budget: about 2,000 triangles for small props, 5,000 for large ones.
  - No overlapping parts, no floating bits, sensible pivot and scale.
  - Period-correct: anything with a specific look (markings, equipment, buildings) is checked by the Historian, with a source.
  - Colours follow the house look: soot-black wrecks, never rust-red; green grass, never yellow.
- **Credits cost money:** get the owner's OK before each batch of generations, with the number of models and an estimate of the credits.
- **API key:** only the owner enters it. Agents never handle it.
- **Log it:** each Meshy model goes in the [[Changelog]] marked *Meshy*, with the prompt used and the final triangle count.

## Safety
- Don't download or buy anything without explicit permission.
- Never enter passwords or credentials.

See also [[Design Decisions]], [[Changelog]], [[Bug Log]].

[[Home]]

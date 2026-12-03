---
tags: [meta, rules]
updated: 2026-12-02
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

## Safety
- Don't download or buy anything without explicit permission.
- Never enter passwords or credentials.

See also [[Design Decisions]], [[Changelog]], [[Bug Log]].

[[Home]]

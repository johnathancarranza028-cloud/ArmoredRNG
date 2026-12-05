---
tags: [meta, team]
updated: 2026-12-05
---
# Agent Team

ArmoredRNG is built by a team of Claude Code agents. The **owner** decides what the game should be and publishes. The **main Claude session is the Director**: it turns the owner's requests into tasks, hands them to the agents, checks their work, writes the `00 Meta` notes and saves the place. Agent definitions live in `.claude/agents/`; the Director's rules are in `CLAUDE.md`.

## Main team
| Agent | Job | Changes the game? |
|---|---|---|
| Designer (`designer`) | Mechanics, economy, progression, rarities; proposals with numbers | Notes only |
| Coder (`coder`) | Luau scripts, server and client | Yes |
| Builder (`builder`) | Tanks, aircraft, props, maps (Studio and Blender); turret check from above | Yes |
| Historian (`historian`) | References and accuracy audits, with sources | No |
| Tester (`tester`) | Plays on PC and console settings; times films; files bugs | Test settings only |
| Mobile Tester (`mobile-tester`) | Phones and tablets: touch, layout, readability, FPS; mobile critique | Test settings only |
| Critic (`critic`) | Fun, pacing, clarity, feel; ranked must/should/nice | No |
| Exploit Hunter (`exploit-hunter`) | Server security: remotes, economy, profiles, purchases | No |
| Performance Engineer (`performance-engineer`) | FPS and memory: profiling, frame destroyers, budgets for new content, splitting oversized scripts | Yes (performance fixes) |
| Level Designer (`level-designer`) | How fronts play: points, routes, cover, sightlines, enemy placement, pacing; Korea and Vietnam fronts | Plans only (Builder and Coder build) |
| Art Director (`art-director`) | The overall look and all 2D art: store icon and thumbnails, UI art, film cards, textures and markings, reference sheets, style guide | Yes (art and textures; uploads need the owner's OK) |

## Film Unit (Legendary+ films)
| Agent | Job |
|---|---|
| Film Director (`film-director`) | References, storyboard and shot list (≤ 30 s), directs the unit, reviews takes |
| Animator (`animator`) | Smooth camera and motion, in films and in game |
| VFX Artist (`vfx-artist`) | Smoke, fire, flashes, tracers, weather, grading, within a performance budget |
| Sound Designer (`sound-designer`) | Engines, guns, impacts, ambience; licensed music in Legendary+ films only. No voices |

Storyboards go in `05 Crates and Cutscenes/Storyboards/`. The owner approves each storyboard before it is built. Film rules: [[Design Decisions]] (30 s at most, smooth and light).

## How a request flows
1. The owner asks the Director.
2. Designer (with the Historian) proposes; the owner approves design calls.
3. Coder, Builder or the Film Unit build it.
4. Tester and Mobile Tester play it; Critic and Exploit Hunter review it.
5. Fixes, then the Director logs everything, cleans up and saves.

## Studio windows and the test copy
- **Real game:** the window named `ArmoredRNG (placeId: 137231521997520)`. The only window ever saved.
- **Test copy:** `testcopy/ArmoredRNG_test.rbxl` (made 5 Dec), opened as a second window. Testers can play there while another agent edits the real game. Never saved to the cloud; not in git.
- **Play-tester copy:** `testcopy/ArmoredRNG_playtest.rbxl` (owner, 5 Dec; made from v1570), a third window kept for the Tester, Mobile Tester and Critic so they always have somewhere to play. Same rules as the test copy; refreshed the same way after each real save.
- One hands-on agent per window; read-only work can run alongside.

**Refreshing the test copy** (after each real save; the owner or the Director can do it). Note: Download a Copy fetches the **last saved** version from Roblox, so save first.
1. In the real window: File → **Download a Copy** (current Studio has no "Save to File As") → overwrite `Documents\ArmoredRNG\testcopy\ArmoredRNG_test.rbxl`.
2. Check the real window is still `ArmoredRNG (placeId: 137231521997520)` (`list_roblox_studios` shows `persistedToCloud: true`).
3. Close the old test copy window and open the new `.rbxl`.

Nothing made in the test copy carries over to the real game.

## Watching the team
- **Team Radio:** [[Team Radio]], short live updates from every agent, newest on top. Keep it open in Obsidian.
- **Sessions:** big jobs run as their own Claude sessions in the sidebar. Open one, or several side by side in split view, to watch its messages and tool calls live.

## Talking to one agent
The owner can ask for one agent directly, e.g. "have the critic look at the HQ menu".

Related: [[House Rules]], [[Open Work]].

[[Home]]

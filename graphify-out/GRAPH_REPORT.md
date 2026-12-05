# Graph Report - ArmoredRNG  (2026-12-03)

## Corpus Check
- 50 files · ~17,146 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 416 nodes · 724 edges · 35 communities (30 shown, 5 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 5 edges (avg confidence: 0.9)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Home
- Legendary Cutscenes
- Crew
- Air War and Fighters
- Map Building Tools (4)
- HQ Menu
- Area System
- Campaign Overview
- Destruction
- Design Decisions
- Running Gear
- ArmoredRNG — Home
- Turret and Gun Rig (12)
- Tank FX and Audio
- FrontPipeline
- Upgrades
- Admin and Live Ops
- Tank Catalog
- Turret and Gun Rig (18)
- Recovery ARV
- Script Index
- Armour and Penetration
- Map Building Tools (22)
- Bug Log
- House Rules
- Rarity and Crates
- Profiles and Saving
- Cutscene Battle Engine
- Performance
- Changelog
- ReplicatedFirst.TankSketches
- SupplyIcon
- TankController
- FPSCounter
- ScoutIcons

## God Nodes (most connected - your core abstractions)
1. `SS.SessionKit.SquadServer` - 16 edges
2. `Design Decisions` - 15 edges
3. `ArmoredRNG — Home` - 12 edges
4. `SS.SessionKit.EnemyArmor` - 11 edges
5. `SS.SessionKit.TankCombat` - 11 edges
6. `RS.Squads.CutsceneExtras` - 9 edges
7. `SS.FrontPipeline` - 8 edges
8. `Tank Catalog` - 6 edges
9. `Turret and Gun Rig` - 6 edges
10. `Recovery ARV` - 6 edges

## Surprising Connections (you probably didn't know these)
- `SS.SessionKit.Reinforcements` --calls--> `RS.Squads.AreaDefs`  [EXTRACTED]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 6 → community 7_
- `SS.SessionKit.SquadServer` --calls--> `RS.Squads.AreaDefs`  [EXTRACTED]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 6 → community 2_
- `RS.Squads.CrateCinematic` --calls--> `RS.Squads.LegendaryCutscenes`  [EXTRACTED]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 5 → community 1_
- `SPS.MenuClient` --calls--> `RS.Squads.TankCatalog`  [EXTRACTED]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 2 → community 5_
- `SS.Profiles` --calls--> `RS.Squads.TankCatalog`  [EXTRACTED]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 2 → community 0_

## Import Cycles
- None detected.

## Communities (35 total, 5 thin omitted)

### Community 0 - "Home"
Cohesion: 0.10
Nodes (26): Open Work, Known issue, Tank Combat, Mastery, Missions, Monetisation, Supplies and Economy, Crate Opening (+18 more)

### Community 1 - "Legendary Cutscenes"
Cohesion: 0.07
Nodes (38): UK Campaign, Cutscene Kit, Films, Legendary Cutscenes, Testing, RS.Squads.CutsceneBackdrops, RS.Squads.CutsceneBattle, RS.Squads.CutsceneBlackPrince (+30 more)

### Community 2 - "Crew"
Cohesion: 0.09
Nodes (28): Crew, Visuals, Damage Modules, Known issue, Planned rework (owner, 2 Dec), Squad Commands, Tank Driver, RS.Squads.CutsceneCrew (+20 more)

### Community 3 - "Air War and Fighters"
Cohesion: 0.10
Nodes (24): Battlefield Events, Air War and Fighters, Owner feedback (2 Dec), Planned aircraft damage, The dogfight (3 Dec 2026), Support and Manpower, Targeting, What it buys (+16 more)

### Community 4 - "Map Building Tools (4)"
Cohesion: 0.08
Nodes (26): SS.Tools.AAEmplacementBuilder, SS.Tools.Architect, SS.Tools.AreaDressing, SS.Tools.BushDetail, SS.Tools.DDBuilder, SS.Tools.DoorFix, SS.Tools.Facade, SS.Tools.Furnish (+18 more)

### Community 5 - "HQ Menu"
Cohesion: 0.09
Nodes (23): HQ Menu, Other UI scripts, Input and Platforms, Tutorial, ReplicatedFirst.LoadingScreen, RS.Credits, RS.Squads.AudioMix, RS.Squads.CrateCinematic (+15 more)

### Community 6 - "Area System"
Cohesion: 0.11
Nodes (23): Area System, Known issue, Layout, Scripts, Session Manager, RS.Squads.AreaDefs, RS.Squads.Outskirts, RS.Squads.ZoneMap (+15 more)

### Community 7 - "Campaign Overview"
Cohesion: 0.12
Nodes (17): Campaign Overview, Campaigns, Loop, Japan Campaign, Enemy Armour, Known issue, Reinforcements, Ranks and Rebirth (+9 more)

### Community 8 - "Destruction"
Cohesion: 0.16
Nodes (17): Destruction, Related systems, Enemy Infantry, RS.CollapsePose, RS.Squads.AnimClips, RS.Squads.ClipPlayer, RS.Squads.CraterMesh, RS.Squads.GroundCut (+9 more)

### Community 9 - "Design Decisions"
Cohesion: 0.13
Nodes (15): 2026-12-02: casemate guns pivot at their mount, 2026-12-02: casemate traverse is the real arc and never widens, 2026-12-02: each nation's ARV gets one perk from its real history, 2026-12-02: gear on built vehicles sits on the ray-cast hull surface, 2026-12-02: knowledge graph lives in `graphify-out/`, with no per-node notes in the vault, 2026-12-02: parts added to a textured hull borrow the hull's own texture, 2026-12-02: the GitHub repo is a read-only mirror; Studio stays the source of truth, 2026-12-02: the M32 TRV's A-frame is tubes, laid back over the turret, and swings 125° over the front to work (+7 more)

### Community 10 - "Running Gear"
Cohesion: 0.21
Nodes (11): Known issue, Running Gear, RS.Squads.GearKit, SPS.TankFX, SPS.TrackMarks, SS.Combat.HullRide, SS.Tools.GearBuild, SS.Tools.GearScan (+3 more)

### Community 11 - "ArmoredRNG — Home"
Cohesion: 0.17
Nodes (12): 00 Meta, 01 Campaign and Fronts, 02 Tanks, 03 Combat and AI, 04 Economy and Progression, 05 Crates and Cutscenes, 06 Client and UI, 07 Maps and World (+4 more)

### Community 12 - "Turret and Gun Rig (12)"
Cohesion: 0.27
Nodes (9): SS.Combat.TankRig, SS.Combat.WheelRig, SS.SessionKit.TankRig, SS.Tools.CSBuild, SS.Tools.SPABuilder, SS.Tools.TankAdapter, SS.Tools.TankClassify, SS.Tools.TurretSplit (+1 more)

### Community 13 - "Tank FX and Audio"
Cohesion: 0.27
Nodes (9): Tank FX and Audio, RS.Squads.SoundProfiles, RS.Squads.Tracers, SPS.AntennaSway, SPS.CombatFX, SPS.FireFlicker, SPS.GunRecoil, SPS.NetSway (+1 more)

### Community 14 - "FrontPipeline"
Cohesion: 0.22
Nodes (9): SS.FrontPipeline, SS.Tools.AreaApproach, SS.Tools.AreaBuilder, SS.Tools.AreaExpand, SS.Tools.AreaExpand2, SS.Tools.Blockouts, SS.Tools.BorderMountains, SS.Tools.CampBuilder (+1 more)

### Community 15 - "Upgrades"
Cohesion: 0.43
Nodes (7): Upgrades, RS.Squads.UpgradeKit, RS.Squads.WorkshopAnims, RS.Squads.WorkshopExtras, RS.Squads.WorkshopHall, RS.Squads.WorkshopLife, SPS.FactoryClient

### Community 16 - "Admin and Live Ops"
Cohesion: 0.38
Nodes (6): Admin and Live Ops, SPS.AdminClient, SPS.ServerNoticeClient, SS.SessionKit.BalanceLog, SSS.AdminServer, SSS.ServerUpdate

### Community 17 - "Tank Catalog"
Cohesion: 0.33
Nodes (6): Counts, Guns table, Other exports, Per-tank fields, Scale, Tank Catalog

### Community 18 - "Turret and Gun Rig (18)"
Cohesion: 0.33
Nodes (6): Audit tools, Rig, Template layout, Tools that set RingCentre, Turret and Gun Rig, Who drives it

### Community 19 - "Recovery ARV"
Cohesion: 0.33
Nodes (6): Boom rig (Recovery), Flow, Model, Owner requests (2 Dec), Perks, Recovery ARV

### Community 20 - "Script Index"
Cohesion: 0.33
Nodes (6): ReplicatedFirst, ReplicatedStorage, Script Index, ServerScriptService, ServerStorage, StarterPlayerScripts (client)

### Community 21 - "Armour and Penetration"
Cohesion: 0.40
Nodes (5): Armour and Penetration, Known issue, Planned rework (owner, 2 Dec), Shells, Upgrade modifiers

### Community 22 - "Map Building Tools (22)"
Cohesion: 0.40
Nodes (5): Builders, Map Building Tools, Maps, Optimisation passes, Pipeline (`ServerStorage.FrontPipeline`)

### Community 23 - "Bug Log"
Cohesion: 0.50
Nodes (4): 2026-12-02, 2026-12-03, Bug Log, Still open

### Community 24 - "House Rules"
Cohesion: 0.50
Nodes (4): Content, House Rules, Safety, Saving and publishing

### Community 25 - "Rarity and Crates"
Cohesion: 0.50
Nodes (4): Crates, Mechanics, Rarities, Rarity and Crates

### Community 26 - "Profiles and Saving"
Cohesion: 0.50
Nodes (4): Fields, One-off migrations, Profiles and Saving, Studio sandbox

### Community 27 - "Cutscene Battle Engine"
Cohesion: 0.50
Nodes (4): Cutscene Battle Engine, Set, Shots, Spec fields

### Community 28 - "Performance"
Cohesion: 0.50
Nodes (4): Measured frame destroyers (3 Dec 2026, Normandy), Older suspects (not yet measured), Performance, What already exists

### Community 29 - "Changelog"
Cohesion: 0.67
Nodes (3): 2026-12-02, 2026-12-03, Changelog

## Knowledge Gaps
- **77 isolated node(s):** `ReplicatedFirst.LoadingScreen`, `ReplicatedFirst.TankSketches`, `RS.Credits`, `RS.Squads.AutoConfig`, `RS.Squads.CutsceneChiRi` (+72 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 194 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **5 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Design Decisions` connect `Design Decisions` to `Home`?**
  _High betweenness centrality (0.066) - this node is a cross-community bridge._
- **What connects `ReplicatedFirst.LoadingScreen`, `ReplicatedFirst.TankSketches`, `RS.Credits` to the rest of the system?**
  _77 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Home` be split into smaller, more focused modules?**
  _Cohesion score 0.09620721554116558 - nodes in this community are weakly interconnected._
- **Why does `ArmoredRNG — Home` connect `ArmoredRNG — Home` to `Home`?**
  _High betweenness centrality (0.052) - this node is a cross-community bridge._
- **Should `Legendary Cutscenes` be split into smaller, more focused modules?**
  _Cohesion score 0.06951219512195123 - nodes in this community are weakly interconnected._
- **Why does `Turret and Gun Rig` connect `Turret and Gun Rig (18)` to `Turret and Gun Rig (12)`?**
  _High betweenness centrality (0.024) - this node is a cross-community bridge._
- **Should `Crew` be split into smaller, more focused modules?**
  _Cohesion score 0.08669354838709678 - nodes in this community are weakly interconnected._
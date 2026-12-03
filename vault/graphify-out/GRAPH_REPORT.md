# Graph Report - ArmoredRNG  (2026-12-02)

## Corpus Check
- 50 files · ~11,799 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 402 nodes · 700 edges · 26 communities (21 shown, 5 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 5 edges (avg confidence: 0.9)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Script Index (0)
- Home
- Legendary Cutscenes
- Air War and Fighters
- Map Building Tools (4)
- Area System
- HQ Menu
- Monetisation
- Destruction
- Turret and Gun Rig
- Running Gear
- ArmoredRNG — Home
- Tank FX and Audio
- Upgrades
- FrontPipeline
- Design Decisions
- Admin and Live Ops
- Tank Catalog
- Script Index (18)
- Armour and Penetration
- Map Building Tools (20)
- ReplicatedFirst.TankSketches
- SupplyIcon
- TankController
- FPSCounter
- ScoutIcons

## God Nodes (most connected - your core abstractions)
1. `SS.SessionKit.SquadServer` - 16 edges
2. `ArmoredRNG — Home` - 12 edges
3. `SS.SessionKit.EnemyArmor` - 11 edges
4. `SS.SessionKit.TankCombat` - 11 edges
5. `RS.Squads.CutsceneExtras` - 9 edges
6. `SS.FrontPipeline` - 8 edges
7. `Design Decisions` - 7 edges
8. `Tank Catalog` - 6 edges
9. `Turret and Gun Rig` - 6 edges
10. `Script Index` - 6 edges

## Surprising Connections (you probably didn't know these)
- `SS.Combat.TankRig` --semantically_similar_to--> `SS.SessionKit.TankRig`  [INFERRED] [semantically similar]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 9 → community 0_
- `SS.SessionKit.Reinforcements` --calls--> `RS.Squads.AreaDefs`  [EXTRACTED]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 5 → community 0_
- `RS.Squads.CrateCinematic` --calls--> `RS.Squads.LegendaryCutscenes`  [EXTRACTED]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 1 → community 2_
- `SPS.MenuClient` --calls--> `RS.Squads.CrateCinematic`  [EXTRACTED]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 1 → community 6_
- `SPS.MenuClient` --calls--> `RS.Squads.TankCatalog`  [EXTRACTED]
  10 Script Index/Script Index.md → 10 Script Index/Script Index.md  _Bridges community 0 → community 6_

## Import Cycles
- None detected.

## Communities (26 total, 5 thin omitted)

### Community 0 - "Script Index (0)"
Cohesion: 0.05
Nodes (52): Campaign Overview, Campaigns, Loop, Japan Campaign, Crew, Visuals, Damage Modules, Known issue (+44 more)

### Community 1 - "Home"
Cohesion: 0.06
Nodes (33): 2026-12-02, Bug Log, Still open, 2026-12-02, Changelog, Content, House Rules, Safety (+25 more)

### Community 2 - "Legendary Cutscenes"
Cohesion: 0.07
Nodes (38): UK Campaign, Cutscene Kit, Films, Legendary Cutscenes, Testing, RS.Squads.CutsceneBackdrops, RS.Squads.CutsceneBattle, RS.Squads.CutsceneBlackPrince (+30 more)

### Community 3 - "Air War and Fighters"
Cohesion: 0.11
Nodes (23): Battlefield Events, Air War and Fighters, Owner feedback (2 Dec), Planned aircraft damage, Support and Manpower, Targeting, What it buys, Day and Night (+15 more)

### Community 4 - "Map Building Tools (4)"
Cohesion: 0.08
Nodes (26): SS.Tools.AAEmplacementBuilder, SS.Tools.Architect, SS.Tools.AreaDressing, SS.Tools.BushDetail, SS.Tools.DDBuilder, SS.Tools.DoorFix, SS.Tools.Facade, SS.Tools.Furnish (+18 more)

### Community 5 - "Area System"
Cohesion: 0.11
Nodes (23): Area System, Known issue, Layout, Scripts, Session Manager, RS.Squads.AreaDefs, RS.Squads.Outskirts, RS.Squads.ZoneMap (+15 more)

### Community 6 - "HQ Menu"
Cohesion: 0.11
Nodes (20): HQ Menu, Other UI scripts, Input and Platforms, Tutorial, ReplicatedFirst.LoadingScreen, RS.Credits, RS.Squads.AudioMix, RS.Squads.InputMode (+12 more)

### Community 7 - "Monetisation"
Cohesion: 0.13
Nodes (17): Mastery, Missions, Monetisation, Fields, One-off migrations, Profiles and Saving, Studio sandbox, Supplies and Economy (+9 more)

### Community 8 - "Destruction"
Cohesion: 0.16
Nodes (17): Destruction, Related systems, Enemy Infantry, RS.CollapsePose, RS.Squads.AnimClips, RS.Squads.ClipPlayer, RS.Squads.CraterMesh, RS.Squads.GroundCut (+9 more)

### Community 9 - "Turret and Gun Rig"
Cohesion: 0.16
Nodes (13): Audit tools, Rig, Template layout, Tools that set RingCentre, Turret and Gun Rig, Who drives it, SS.Combat.TankRig, SS.Tools.CSBuild (+5 more)

### Community 10 - "Running Gear"
Cohesion: 0.21
Nodes (12): Known issue, Running Gear, RS.Squads.GearKit, SPS.TankFX, SPS.TrackMarks, SS.Combat.HullRide, SS.Combat.WheelRig, SS.Tools.GearBuild (+4 more)

### Community 11 - "ArmoredRNG — Home"
Cohesion: 0.17
Nodes (12): 00 Meta, 01 Campaign and Fronts, 02 Tanks, 03 Combat and AI, 04 Economy and Progression, 05 Crates and Cutscenes, 06 Client and UI, 07 Maps and World (+4 more)

### Community 12 - "Tank FX and Audio"
Cohesion: 0.27
Nodes (9): Tank FX and Audio, RS.Squads.SoundProfiles, RS.Squads.Tracers, SPS.AntennaSway, SPS.CombatFX, SPS.FireFlicker, SPS.GunRecoil, SPS.NetSway (+1 more)

### Community 13 - "Upgrades"
Cohesion: 0.36
Nodes (8): Upgrades, RS.Squads.UpgradeKit, RS.Squads.Upgrades, RS.Squads.WorkshopAnims, RS.Squads.WorkshopExtras, RS.Squads.WorkshopHall, RS.Squads.WorkshopLife, SPS.FactoryClient

### Community 14 - "FrontPipeline"
Cohesion: 0.22
Nodes (9): SS.FrontPipeline, SS.Tools.AreaApproach, SS.Tools.AreaBuilder, SS.Tools.AreaExpand, SS.Tools.AreaExpand2, SS.Tools.Blockouts, SS.Tools.BorderMountains, SS.Tools.CampBuilder (+1 more)

### Community 15 - "Design Decisions"
Cohesion: 0.29
Nodes (7): 2026-12-02: casemate guns pivot at their mount, 2026-12-02: casemate traverse is the real arc and never widens, 2026-12-02: knowledge graph lives in `graphify-out/`, with no per-node notes in the vault, Cutscene style (from DesignNotes), Design Decisions, Nov 2026: legendary films are about 30 s action scenes, Nov 2026: per-crate rarity rebalance

### Community 16 - "Admin and Live Ops"
Cohesion: 0.38
Nodes (6): Admin and Live Ops, SPS.AdminClient, SPS.ServerNoticeClient, SS.SessionKit.BalanceLog, SSS.AdminServer, SSS.ServerUpdate

### Community 17 - "Tank Catalog"
Cohesion: 0.33
Nodes (6): Counts, Guns table, Other exports, Per-tank fields, Scale, Tank Catalog

### Community 18 - "Script Index (18)"
Cohesion: 0.33
Nodes (6): ReplicatedFirst, ReplicatedStorage, Script Index, ServerScriptService, ServerStorage, StarterPlayerScripts (client)

### Community 19 - "Armour and Penetration"
Cohesion: 0.40
Nodes (5): Armour and Penetration, Known issue, Planned rework (owner, 2 Dec), Shells, Upgrade modifiers

### Community 20 - "Map Building Tools (20)"
Cohesion: 0.40
Nodes (5): Builders, Map Building Tools, Maps, Optimisation passes, Pipeline (`ServerStorage.FrontPipeline`)

## Knowledge Gaps
- **77 isolated node(s):** `ReplicatedFirst.LoadingScreen`, `ReplicatedFirst.TankSketches`, `RS.Credits`, `RS.Squads.AutoConfig`, `RS.Squads.CutsceneChiRi` (+72 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 180 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **5 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ArmoredRNG — Home` connect `ArmoredRNG — Home` to `Home`?**
  _High betweenness centrality (0.053) - this node is a cross-community bridge._
- **What connects `ReplicatedFirst.LoadingScreen`, `ReplicatedFirst.TankSketches`, `RS.Credits` to the rest of the system?**
  _77 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Script Index (0)` be split into smaller, more focused modules?**
  _Cohesion score 0.051923076923076926 - nodes in this community are weakly interconnected._
- **Why does `Design Decisions` connect `Design Decisions` to `Home`?**
  _High betweenness centrality (0.029) - this node is a cross-community bridge._
- **Should `Home` be split into smaller, more focused modules?**
  _Cohesion score 0.06262626262626263 - nodes in this community are weakly interconnected._
- **Should `Legendary Cutscenes` be split into smaller, more focused modules?**
  _Cohesion score 0.06951219512195123 - nodes in this community are weakly interconnected._
- **Should `Air War and Fighters` be split into smaller, more focused modules?**
  _Cohesion score 0.10826210826210826 - nodes in this community are weakly interconnected._
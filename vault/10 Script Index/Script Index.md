---
tags: [index, scripts]
updated: 2026-12-02
---
# Script Index

Every live script in the place (backups, `_old` and plane-candidate kits left out), with its size in KB, what it does (from its header comment) and the notes that cover it.
Prefixes: `RS` = ReplicatedStorage, `SS` = ServerStorage, `SSS` = ServerScriptService, `SPS` = StarterPlayer.StarterPlayerScripts.

## ReplicatedFirst

| Script | KB | What it does | Notes |
|---|---|---|---|
| `ReplicatedFirst.LoadingScreen` | 15 | Field-dossier loading screen while the battle is made ready | [[HQ Menu]] |
| `ReplicatedFirst.TankSketches` | 10 | Side-on pencil outlines of the tank models (loading screen) |  |

## ReplicatedStorage

| Script | KB | What it does | Notes |
|---|---|---|---|
| `RS.CollapsePose` | 2 | How the pieces of a collapsing building move (server final pose, clients animate) | [[Destruction]] |
| `RS.Credits` | 10 | Credits for other people's models (Settings > Credits; CC-BY) | [[HQ Menu]] |
| `RS.Squads.AnimClips` | 145 | Soldier keyframed animations baked from Blender (R15, IK) | [[Enemy Infantry]] |
| `RS.Squads.AreaDefs` | 21 | The campaign in order: areas, factions, platoon issue, enemy armour | [[Area System]] |
| `RS.Squads.AudioMix` | 2 | Sound mixer behind Settings (master + per-category) | [[HQ Menu]] |
| `RS.Squads.AutoConfig` | 1 | Who gets AUTO mode (group / pass / everyone) | [[Monetisation]] |
| `RS.Squads.ClipPlayer` | 7 | Plays the AnimClips on R15 joints | [[Enemy Infantry]] |
| `RS.Squads.CrateCinematic` | 150 | Crate opening as a 3D cutscene on its own depot set | [[Crate Opening]] |
| `RS.Squads.CrateModels` | 18 | 3D supply crates, one look per front | [[Crate Opening]] |
| `RS.Squads.CraterMesh` | 7 | Smooth crater meshes (EditableMesh) | [[Destruction]] |
| `RS.Squads.CutsceneBackdrops` | 5 | Far scenery for legendary films | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneBattle` | 25 | ~30 s action film from a spec (battle / WHAT IF films) | [[Legendary Cutscenes]] [[Cutscene Battle Engine]] [[Session Manager]] |
| `RS.Squads.CutsceneBlackPrince` | 12 | Black Prince - "A week too late" (proof trial, May 1945) | [[Legendary Cutscenes]] [[UK Campaign]] |
| `RS.Squads.CutsceneChiRi` | 37 | Chi-Ri - "The prototype" | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneChiTo` | 51 | Chi-To - "Sagami Arsenal" | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneComet` | 17 | Comet - "The Rhine" (Wesel, March 1945) | [[Legendary Cutscenes]] [[UK Campaign]] |
| `RS.Squads.CutsceneCrew` | 14 | Katyusha battery crew (BM-13 film) | [[Legendary Cutscenes]] [[Crew]] |
| `RS.Squads.CutsceneCrocodile` | 44 | Churchill Crocodile - "The wood south of Crepon" | [[Legendary Cutscenes]] [[UK Campaign]] |
| `RS.Squads.CutsceneDuel` | 30 | "One shot" film shared by IS-2 and Tiger | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneExtras` | 15 | Helpers for the late-2026 films (splines, mist, crows, hall...) | [[Legendary Cutscenes]] [[Cutscene Kit]] |
| `RS.Squads.CutsceneFerdinand` | 17 | Ferdinand - Kursk, July 1943 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneHoRi` | 35 | Ho-Ri - "The prototype" | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneISU152` | 16 | ISU-152 "Zveroboy" | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneIndex` | 2 | Registry of module scenes: id, title, subtitle | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneJagdpanther` | 35 | Jagdpanther - Normandy, August 1944 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneJagdtiger` | 15 | Jagdtiger - Ardennes, December 1944, night | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneJumbo` | 18 | M4A3E2 Jumbo - Assenois, 26 December 1944 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneKV1Z` | 44 | KV-1 (ZiS-5) - Leningrad, winter 1942 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneKV2` | 20 | KV-2 - Raseiniai, June 1941 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneKV220` | 10 | KV-220 - "Straight from the factory" | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneKit` | 135 | Shared set-dressing, subtitles, buildings and gunnery for films | [[Legendary Cutscenes]] [[Cutscene Kit]] |
| `RS.Squads.CutsceneM26` | 19 | M26 Pershing - Cologne, 6 March 1945 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneOI` | 31 | O-I - "The hundred-tonne secret" | [[Legendary Cutscenes]] |
| `RS.Squads.CutscenePantherSperber` | 14 | Panther "Sperber" - Lake Balaton, March 1945 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneSMK` | 15 | SMK - Winter War, December 1939 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneSU100Y` | 27 | SU-100Y - Moscow, November 1941 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneT26E4` | 13 | T26E4 Super Pershing - Dessau, April 1945 | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneTOGII` | 16 | TOG II - "The Old Gang" | [[Legendary Cutscenes]] [[UK Campaign]] |
| `RS.Squads.CutsceneTigerII` | 67 | Tiger II - "Through the sight" | [[Legendary Cutscenes]] |
| `RS.Squads.CutsceneTigerJP` | 34 | Tiger (Japan) - "The voyage that never was" | [[Legendary Cutscenes]] |
| `RS.Squads.DayNight` | 2 | One server clock from shared server time | [[Day and Night]] |
| `RS.Squads.GearKit` | 8 | Own running gear for models with baked-in wheels | [[Running Gear]] |
| `RS.Squads.GroundCut` | 4 | Cuts holes in ground slabs (client) for crater bowls | [[Destruction]] |
| `RS.Squads.GunSights` | 16 | Each vehicle's real gunner sight and reticle | [[Tank Driver]] |
| `RS.Squads.InputMode` | 6 | Device / platform detection and pointing ray | [[Input and Platforms]] |
| `RS.Squads.LegendaryCutscenes` | 227 | Film for each Legendary+ tank (crate opening / admin SCENES) | [[Legendary Cutscenes]] |
| `RS.Squads.Mastery` | 3 | Per-tank XP, mastery level and upgrade tree | [[Mastery]] |
| `RS.Squads.MissionDefs` | 4 | Login streak, daily and weekly mission definitions | [[Missions]] |
| `RS.Squads.Outfitter` | 26 | Dresses infantry in real uniforms and kit | [[Enemy Infantry]] |
| `RS.Squads.Outskirts` | 42 | Town / countryside past the battlefield edge | [[Area System]] |
| `RS.Squads.PassConfig` | 2 | Game passes (Luck Boost, AutoSkip) and Bonds packs | [[Monetisation]] |
| `RS.Squads.Ranks` | 4 | Rank ladder, one promotion per rebirth | [[Ranks and Rebirth]] |
| `RS.Squads.SoundProfiles` | 16 | Gun and engine sounds | [[Profiles and Saving]] [[Tank FX and Audio]] |
| `RS.Squads.SupplyIcon` | 2 | The Supplies logo |  |
| `RS.Squads.Support` | 80 | What MANPOWER calls in (shared data) | [[Support and Manpower]] |
| `RS.Squads.TankCatalog` | 201 | Every vehicle: stats, guns, armour, rarity, crates | [[Tank Catalog]] |
| `RS.Squads.Tracers` | 1 | Tracer colour per nation | [[Tank FX and Audio]] |
| `RS.Squads.UpgradeKit` | 13 | Heavy / Medium upgrades shown on the tank models | [[Upgrades]] |
| `RS.Squads.Upgrades` | 13 | Upgrade paths bought with Supplies; U.Apply | [[Upgrades]] |
| `RS.Squads.WorkshopAnims` | 18 | Workshop crew movements (Blender, baked) | [[Upgrades]] |
| `RS.Squads.WorkshopExtras` | 128 | The rest of the Tank Works at work | [[Upgrades]] |
| `RS.Squads.WorkshopHall` | 26 | The Tank Works building | [[Upgrades]] |
| `RS.Squads.WorkshopLife` | 144 | The Tank Works hall at work (crane, crew, radio) | [[Upgrades]] |
| `RS.Squads.ZoneMap` | 4 | Helpers over the active area's baked map data | [[Area System]] |
| `RS.TankKit.TankController` | 12 | Reusable tank movement and aiming |  |

## ServerScriptService

| Script | KB | What it does | Notes |
|---|---|---|---|
| `SSS.AdminServer` | 19 | Admin panel server side | [[Admin and Live Ops]] |
| `SSS.BondsServer` | 2 | War Bonds packs; the one ProcessReceipt | [[Monetisation]] |
| `SSS.CampaignServer` | 4 | CAMPAIGNS tab: which campaigns, progress, travel | [[Ranks and Rebirth]] |
| `SSS.ClientDiagLog` | 2 | Server end of ClientDiag reports | [[Input and Platforms]] |
| `SSS.DeviceLog` | 2 | Records each player's device | [[Input and Platforms]] |
| `SSS.PassServer` | 8 | Game-pass ownership as player attributes | [[Monetisation]] |
| `SSS.ProfileServer` | 0 | Starts the profile service | [[Profiles and Saving]] |
| `SSS.ServerUpdate` | 5 | Soft shutdown / update push | [[Admin and Live Ops]] |
| `SSS.SessionManager` | 15 | Every player fights their own war (SessionKit clone) | [[Session Manager]] |
| `SSS.SquadColors` | 1 | Each player's colour | [[Session Manager]] |

## ServerStorage

| Script | KB | What it does | Notes |
|---|---|---|---|
| `SS.AreaStage` | 5 | Which maps are in the world (AreaStore) | [[Area System]] |
| `SS.CamoWrap` | 26 | Camouflage nets shrink-wrapped to vehicles | [[Map Building Tools]] |
| `SS.Combat.Armor` | 21 | Plate-by-plate armour resolution | [[Armour and Penetration]] |
| `SS.Combat.Battle` | 10 | Shared combat state (older copy) | [[Session Manager]] |
| `SS.Combat.Crew` | 10 | Vehicle crews, War Thunder style | [[Crew]] |
| `SS.Combat.Destruction` | 9 | What a shell does to what it hits (older copy) | [[Destruction]] |
| `SS.Combat.EnemyArmor` | 17 | Enemy armour (older copy) | [[Armour and Penetration]] [[Enemy Armour]] |
| `SS.Combat.Interior` | 1 | Inside a tank: crew, modules, racks and fuel boxes; traces spall, cores and APHE bursts | [[Damage Modules]] |
| `SS.Combat.HullRide` | 10 | Hull riding on its suspension | [[Running Gear]] |
| `SS.Combat.Modules` | 4 | Internal damage: Track, Engine, Transmission, Traverse, Breech, Elevation, Optics, Barrel | [[Damage Modules]] |
| `SS.Combat.Steer` | 4 | Tracked steering without neutral turns | [[Squad Commands]] |
| `SS.Combat.TankDeath` | 6 | Knocked-out tank wreck look | [[Damage Modules]] |
| `SS.Combat.TankNav` | 6 | Route-finder for self-driving vehicles | [[Squad Commands]] |
| `SS.Combat.TankRig` | 7 | Tank rig (older copy) | [[Turret and Gun Rig]] |
| `SS.Combat.WheelRig` | 10 | Finds wheels and hangs them on motors | [[Running Gear]] |
| `SS.DesignNotes` | 3 | Owner's design notes (comments only) | [[Design Decisions]] |
| `SS.Destruction` | 43 | What a shell does to what it hits | [[Destruction]] |
| `SS.DevHarness` | 2 | DEV ONLY - delete from ReplicatedStorage before saving | [[Cutscene Kit]] |
| `SS.FrontPipeline` | 9 | Builds a front's map from nothing, in phases | [[Map Building Tools]] |
| `SS.Missions` | 7 | Login streak and missions (server) | [[Missions]] |
| `SS.Profiles` | 52 | Player profiles in DataStore TankProfiles_v1 | [[Profiles and Saving]] |
| `SS.SessionKit.AirWar` | 13 | Enemy aircraft for AA to shoot | [[Air War and Fighters]] |
| `SS.SessionKit.AreaServer` | 13 | Runs this player's campaign; exit gates | [[Area System]] |
| `SS.SessionKit.ArmourServer` | 1 | Puts enemy armour on the field per front | [[Enemy Armour]] |
| `SS.SessionKit.BalanceLog` | 10 | Battle telemetry for balancing | [[Admin and Live Ops]] |
| `SS.SessionKit.Battle` | 34 | Shared combat state for the session | [[Session Manager]] |
| `SS.SessionKit.Destruction` | 54 | Shell damage to buildings, props, ground | [[Destruction]] |
| `SS.SessionKit.EnemyArmor` | 40 | Enemy tanks, guns and trucks; positions | [[Armour and Penetration]] [[Enemy Armour]] |
| `SS.SessionKit.EnemyServer` | 74 | Enemy infantry garrison and AI | [[Enemy Infantry]] |
| `SS.SessionKit.Events` | 79 | Battlefield events (artillery, raids...) | [[Battlefield Events]] |
| `SS.SessionKit.Fighters` | 49 | Fighter cover and dogfights | [[Air War and Fighters]] |
| `SS.SessionKit.Kit` | 8 | Session context and collision groups | [[Session Manager]] |
| `SS.SessionKit.Recovery` | 22 | ARV recovers wrecks for Supplies | [[Recovery ARV]] |
| `SS.SessionKit.Reinforcements` | 12 | Enemy armour reinforcements at 75% / 50% | [[Reinforcements]] |
| `SS.SessionKit.SquadServer` | 121 | The player's platoon: orders, formation, repairs | [[Squad Commands]] |
| `SS.SessionKit.SupportServer` | 74 | Manpower call-ins | [[Support and Manpower]] |
| `SS.SessionKit.TankCombat` | 92 | Turret, sights, spotting, weapons for every vehicle | [[Tank Combat]] |
| `SS.SessionKit.TankRig` | 19 | Template -> rigged tank (turret ring, gun, mounts) | [[Turret and Gun Rig]] |
| `SS.SessionKit.TreeFell` | 5 | Tanks knock trees over | [[Destruction]] |
| `SS.SessionKit.TutorialServer` | 7 | Tutorial targets | [[Tutorial]] |
| `SS.SessionKit.ZoneMap` | 3 | Session copy of ZoneMap, per-player ownership | [[Area System]] |
| `SS.SessionKit.ZoneServer` | 8 | Zone capture | [[Area System]] |
| `SS.Tools.AAEmplacementBuilder` | 5 | AA mount -> placeable emplacement | [[Map Building Tools]] |
| `SS.Tools.ARVBuilder` | 25 | Builds each nation's ARV from a tank hull | [[Recovery ARV]] [[Map Building Tools]] |
| `SS.Tools.FighterKit` | 33 | Part-built aircraft from a spec (MiG-3, Pe-3, Beaufighter, Potez 631, Ki-44), unioned per colour and region | [[Air War and Fighters]] |
| `SS.Tools.AircraftBuild` | 4 | Source aircraft -> Squads.Aircraft entry | [[Air War and Fighters]] [[Map Building Tools]] |
| `SS.Tools.Architect` | 47 | Period buildings per front | [[Map Building Tools]] |
| `SS.Tools.AreaApproach` | 30 | Countryside before the town of a front | [[Map Building Tools]] |
| `SS.Tools.AreaBuilder` | 28 | Lays out a campaign area | [[Map Building Tools]] |
| `SS.Tools.AreaDressing` | 45 | Period set-dressing per battle | [[Map Building Tools]] |
| `SS.Tools.AreaExpand` | 28 | Grows a battlefield outward | [[Map Building Tools]] |
| `SS.Tools.AreaExpand2` | 30 | Second ring of growth | [[Map Building Tools]] |
| `SS.Tools.Blockouts` | 85 | Playable first passes of later areas | [[Map Building Tools]] |
| `SS.Tools.BorderMountains` | 5 | Border ranges per front | [[Map Building Tools]] |
| `SS.Tools.BuildingPolish` | 6 | Cheaper + better-looking buildings pass | [[Map Building Tools]] [[Performance]] |
| `SS.Tools.BushDetail` | 7 | Shrubs instead of green balls | [[Map Building Tools]] |
| `SS.Tools.CSBuild` | 6 | Creator Store tank model -> template | [[Turret and Gun Rig]] [[Map Building Tools]] |
| `SS.Tools.CampBuilder` | 18 | Lived-in base camps | [[Map Building Tools]] |
| `SS.Tools.CutsceneStepper` | 2 | Dev: freeze a film at given times | [[Legendary Cutscenes]] [[Cutscene Kit]] [[Map Building Tools]] |
| `SS.Tools.DDBuilder` | 6 | Sherman DD build | [[Map Building Tools]] |
| `SS.Tools.DoorFix` | 9 | Garrison can walk through every doorway | [[Map Building Tools]] |
| `SS.Tools.Facade` | 14 | Windows, wall finishes, roofs | [[Map Building Tools]] |
| `SS.Tools.Furnish` | 27 | Furniture in small enterable buildings | [[Map Building Tools]] |
| `SS.Tools.GateBuilder` | 4 | The exit gate | [[Map Building Tools]] |
| `SS.Tools.GearBuild` | 9 | Writes measured running gear onto templates | [[Running Gear]] [[Map Building Tools]] |
| `SS.Tools.GearScan` | 13 | Finds running gear baked into meshes | [[Running Gear]] [[Map Building Tools]] |
| `SS.Tools.GroundDetail` | 10 | Crater lips and ground detail | [[Map Building Tools]] |
| `SS.Tools.HillSmoother` | 13 | Makes hills drivable | [[Map Building Tools]] |
| `SS.Tools.InteriorBuilder` | 32 | Enterable buildings with rooms and garrison nav | [[Map Building Tools]] |
| `SS.Tools.IzbaDress` | 8 | Log-house izbas | [[Map Building Tools]] |
| `SS.Tools.MakeEnterable` | 10 | Makes some buildings enterable | [[Map Building Tools]] |
| `SS.Tools.PartMerge` | 4 | Map optimisation: merges tiny parts | [[Map Building Tools]] [[Performance]] |
| `SS.Tools.Restyle` | 5 | Swaps generic boxes for Architect designs | [[Map Building Tools]] |
| `SS.Tools.RoadLinks` | 12 | No road ends in nowhere | [[Map Building Tools]] |
| `SS.Tools.RoadWorks` | 17 | Joins and dresses road networks | [[Map Building Tools]] |
| `SS.Tools.RollingHills` | 11 | Smooth rolling hills | [[Map Building Tools]] |
| `SS.Tools.RuinDress` | 19 | Shelled-out city blocks | [[Map Building Tools]] |
| `SS.Tools.RunningGearBuild` | 4 | Film-only part running gear (CutShow/CutHide) | [[Running Gear]] [[Map Building Tools]] |
| `SS.Tools.SPABuilder` | 3 | Downloaded vehicle -> casemate template | [[Turret and Gun Rig]] [[Map Building Tools]] |
| `SS.Tools.SU152Builder` | 14 | SU-152 build | [[Map Building Tools]] |
| `SS.Tools.StorchBuilder` | 18 | Fi 156 Storch model | [[Air War and Fighters]] [[Map Building Tools]] |
| `SS.Tools.StreetWar` | 18 | Street battle damage | [[Map Building Tools]] |
| `SS.Tools.StuIGBuilder` | 16 | StuIG 33B build | [[Map Building Tools]] |
| `SS.Tools.SuspensionCourse` | 16 | Admin test lane for running gear | [[Running Gear]] [[Map Building Tools]] |
| `SS.Tools.TankAdapter` | 6 | Imported model -> template | [[Turret and Gun Rig]] [[Map Building Tools]] |
| `SS.Tools.TankClassify` | 7 | Finds turret and gun by geometry | [[Turret and Gun Rig]] [[Map Building Tools]] |
| `SS.Tools.Topography` | 18 | Real landforms per battlefield | [[Map Building Tools]] |
| `SS.Tools.TrackProfile` | 7 | Records each tank's track shape | [[Running Gear]] [[Map Building Tools]] |
| `SS.Tools.TreeDetail` | 11 | Detailed trees per front | [[Map Building Tools]] |
| `SS.Tools.TreeMesh` | 3 | Mesh trees from TreeLibrary | [[Map Building Tools]] |
| `SS.Tools.TunisiaRebuild` | 41 | Tunisia as desert country | [[Map Building Tools]] |
| `SS.Tools.TurretSplit` | 2 | Splits turret from hull | [[Turret and Gun Rig]] [[Map Building Tools]] |
| `SS.Tools.WTAssemble` | 6 | Blender War Thunder rig -> template | [[Turret and Gun Rig]] [[Map Building Tools]] |
| `SS.Tools.WindowDetail` | 6 | Real casement windows | [[Map Building Tools]] |

## StarterPlayerScripts (client)

| Script | KB | What it does | Notes |
|---|---|---|---|
| `SPS.AACrewClient` | 17 | AA gun crews (client) | [[Crew]] |
| `SPS.AdminClient` | 40 | Admin panel (F6) | [[Admin and Live Ops]] |
| `SPS.AllyMarks` | 11 | Other commanders' tank tags and pennants | [[Session Manager]] |
| `SPS.AntennaSway` | 3 | Whip antennas spring | [[Tank FX and Audio]] |
| `SPS.AreaBackdrop` | 6 | Horizon beyond the front (local) | [[Area System]] |
| `SPS.AreaLighting` | 15 | Light, sky and weather per front | [[Day and Night]] |
| `SPS.AreaTitle` | 5 | Title cards | [[Area System]] |
| `SPS.Banners` | 3 | Top-of-screen messages | [[HQ Menu]] |
| `SPS.CampDetailJP` | 21 | Japanese camp detail | [[Japan Campaign]] |
| `SPS.CampFlagSwap` | 5 | Your side's flag over shared camps | [[Japan Campaign]] |
| `SPS.ClientDiag` | 4 | Client diagnostics to server | [[Input and Platforms]] |
| `SPS.ClockHUD` | 3 | Day/night clock pill | [[Day and Night]] |
| `SPS.CollapseAnim` | 1 | Plays building collapses locally | [[Destruction]] |
| `SPS.CombatFX` | 102 | Gunfire, shells, explosions, damage FX and sound | [[Tank FX and Audio]] |
| `SPS.ConsolePerf` | 3 | Lighter graphics on consoles | [[Input and Platforms]] |
| `SPS.PerfLOD` | 3 | Distance shadows and detail for vehicles, soldiers and lamps; outskirts without shadows | [[Performance]] |
| `SPS.CraterClient` | 10 | Mesh craters on the client | [[Destruction]] |
| `SPS.CrewAnim` | 6 | Towed-gun crew animation | [[Crew]] |
| `SPS.DamageFX` | 36 | Damaged-tank visuals (track, engine, barrel) | [[Damage Modules]] |
| `SPS.DetailCuller` | 6 | Hides small far scenery | [[Performance]] |
| `SPS.DistantWar` | 12 | Flak and bombers past the map edge | [[Air War and Fighters]] |
| `SPS.EventClient` | 11 | Event banners, circles, routes | [[Battlefield Events]] |
| `SPS.FPSCounter` | 1 | FPS readout |  |
| `SPS.FactoryClient` | 56 | The Tank Works / UPGRADES scene | [[Upgrades]] |
| `SPS.FireFlicker` | 1 | Fire light flicker | [[Tank FX and Audio]] |
| `SPS.FlagClient` | 7 | Flag rise and capture bar | [[Area System]] |
| `SPS.GamepadControls` | 20 | Console / controller support | [[Input and Platforms]] |
| `SPS.GunCrewClient` | 9 | 8.8 cm Flak crew | [[Crew]] |
| `SPS.GunRecoil` | 2 | Barrel recoil | [[Tank FX and Audio]] |
| `SPS.HatchCrew` | 50 | Head-out commanders in hatches | [[Crew]] |
| `SPS.MenuClient` | 195 | HQ menu (store, inventory, index, upgrades, settings) | [[HQ Menu]] |
| `SPS.MobileLayout` | 9 | HUD on phones | [[Input and Platforms]] |
| `SPS.NetSway` | 7 | Camo nets move like cloth | [[Tank FX and Audio]] |
| `SPS.NightLights` | 4 | Town lights at night | [[Day and Night]] |
| `SPS.NightVision` | 5 | Night vision setting | [[Day and Night]] |
| `SPS.OutskirtsClient` | 7 | Hides other fronts, builds outskirts | [[Area System]] |
| `SPS.PartyClient` | 19 | Co-op parties | [[HQ Menu]] |
| `SPS.PlayerBoard` | 9 | TAB roll call | [[HQ Menu]] |
| `SPS.RankCeremony` | 14 | Rebirth promotion ceremony | [[Ranks and Rebirth]] |
| `SPS.RevealClient` | 3 | Outlines the last defenders | [[Enemy Infantry]] |
| `SPS.ScoutIcons` | 5 | Binoculars over spotted enemies |  |
| `SPS.ServerNoticeClient` | 2 | Server update banner | [[Admin and Live Ops]] |
| `SPS.SessionView` | 9 | What this client sees of the shared world | [[Area System]] |
| `SPS.SmokeBudget` | 3 | Smoke and fire budget | [[Performance]] |
| `SPS.SoldierAnim` | 21 | Infantry animation by Pose | [[Enemy Infantry]] |
| `SPS.SquadClient` | 56 | Platoon command UI; turret animation | [[Squad Commands]] |
| `SPS.SupportClient` | 139 | Support targeting and call-ins | [[Support and Manpower]] |
| `SPS.TankAudio` | 10 | Engine, track and squeal sounds | [[Tank FX and Audio]] |
| `SPS.TankDriver` | 54 | Drive a tank yourself | [[Tank Driver]] |
| `SPS.TankFX` | 70 | Wheels, suspension, link tracks, exhaust | [[Running Gear]] |
| `SPS.TrackMarks` | 7 | Track prints and flattened grass | [[Running Gear]] |
| `SPS.Tutorial` | 41 | Tutorial coach | [[Tutorial]] |

[[Home]]

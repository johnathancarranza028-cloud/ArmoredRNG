--[[
	TankCatalog — every vehicle in the campaign: player tanks (crate / issue), enemy armour, soft vehicles.
	Scale: real length x ~1.36 studs per metre, so heights and widths are true to the real vehicles.

	Gun      shell data (Guns table): Cal mm, Pen = mm of armour pierced at 100 studs (AP), Drop = mm lost per
	         100 studs, Dmg = hit points knocked off on a penetration, HE = blast power vs infantry/walls,
	         Reload s (relative historical rate of fire), Burst = rounds per trigger pull (autocannons),
	         HEAT = pen does not fall with range and barely ricochets.
	         Every Pen is against a FLAT plate (0°) at ~100 m, so all nations compare like for like (German
	         wartime tables quote 30° plates, which reads 20-30% lower: those were converted).
	Armour   Hull / Turret plates: { mm, slope degrees from vertical }. Weak = small plate worth aiming for
	         (flat driver's plates, visor ports). Effective thickness = mm / cos(impact angle).
	Type     Light / Medium / Heavy / SPG / TD
	Rarity   Common..Legendary = found in that nation's Supply Crate. Issue = handed out on a front, not in crates.
]]
local C = {}
C.Rarities = {
	{ Id = "Common",    Color = Color3.fromRGB(180, 182, 176), Chance = 50, Refund = 60 },
	{ Id = "Uncommon",  Color = Color3.fromRGB(90, 200, 90),   Chance = 27, Refund = 100 },
	{ Id = "Rare",      Color = Color3.fromRGB(70, 140, 240),  Chance = 14, Refund = 160 },
	{ Id = "Epic",      Color = Color3.fromRGB(170, 90, 230),  Chance = 7,  Refund = 240 },
	{ Id = "Legendary", Color = Color3.fromRGB(255, 176, 40),  Chance = 1.5, Refund = 400 },   -- (v677: the top tiers made harder - was 2 / 1 / 0.6 / 0.15)
	-- famous heavy hitters built in small numbers (Tiger II): above legendary
	{ Id = "Mythic",    Color = Color3.fromRGB(255, 70, 190),  Chance = 0.7, Refund = 500 },
	-- near one-of-a-kind vehicles (SMK, Jagdtiger): rarer than mythic
	{ Id = "Unique",    Color = Color3.fromRGB(235, 60, 70),   Chance = 0.4, Refund = 600 },
	-- prototypes that fought: one-of-a-kind vehicles (the SU-100Y), rarer than anything
	{ Id = "Exotic",    Color = Color3.fromRGB(40, 235, 215),  Chance = 0.1, Refund = 1000 },
}
-- LUCK BOOST (game pass, PassConfig.LuckBoostPassId; PassServer sets the player's HasLuckBoost attribute):
-- Rare and every band above it weigh LUCK_MUL times as much, so Common / Uncommon shrink to make room.
-- C.Chance(r, lucky) is the weight to roll with; on the client, lucky defaults to the local player's pass.
C.LUCK_MUL = 2
C.LUCK_FROM = "Rare"
function C.Chance(r, lucky)
	if lucky == nil and game:GetService("RunService"):IsClient() then
		local lp = game:GetService("Players").LocalPlayer
		lucky = lp ~= nil and lp:GetAttribute("HasLuckBoost") == true
	end
	if not lucky then return r.Chance end
	local from, mine = 0, 0
	for k, x in C.Rarities do if x.Id == C.LUCK_FROM then from = k end; if x == r or x.Id == r.Id then mine = k end end
	return (mine >= from and from > 0) and r.Chance * C.LUCK_MUL or r.Chance
end
-- RARITY PLAN for tanks still to add (agreed with the designer):
--   Epic: M18 Hellcat, Panther   Legendary: M4A3E2 Jumbo, Jagdpanther, IS-1
--   Mythic: Tiger II, Ferdinand/Elefant, Sturmtiger, M26 Pershing   Unique: Jagdtiger, IS-2, T26E4 Super Pershing
--   Unique is kept for (nearly) one-of-a-kind vehicles in the later regions.
C.CratePrice = 300
C.StartSupplies = 0                       -- the tutorial's first target (a truck) pays for the first crate
-- unlocking platoon slot i (slot 1 is open from the start). Slots 4-6 are long-term goals: they cost several
-- battles' worth of Supplies each (keep Upgrades.PlatoonSize.Costs in step)
C.SlotCosts = { 0, 400, 800, 2500, 4000, 6500 }
C.Crates = {
	USSR = { Name = "Soviet Supply Crate" },
	US   = { Name = "US Supply Crate" },
}
C.TypeInfo = {
	Light  = "Light tank — fast, thin armour, quick-firing light gun.",
	Medium = "Medium tank — the all-rounder.",
	Heavy  = "Heavy tank — thick armour, slow.",
	SPG    = "Self-propelled gun — no turret: the whole hull turns to aim.",
	TD     = "Tank destroyer — big gun, light armour.",
	AT     = "Towed anti-tank gun — dug in, hard to spot, thin shield.",
	Artillery = "Self-propelled artillery — lobs heavy shells over cover onto anything your platoon spots; keeps back from the line, open-topped.",
}
-- bounties (Supplies) for knocking out enemy vehicles
C.Bounty = { Light = 60, Medium = 90, Heavy = 150, SPG = 100, TD = 100, Truck = 45, AT = 120, Artillery = 110 }

-- ---------------- guns ----------------
-- Penetration from wartime firing tables, standard AP/APHE/APC round, against a FLAT (0 degree) plate at
-- ~100 m (German 30-degree tables x1.22; US M-series and Soviet BR-series acceptance data). Range scale for
-- fall-off: 100 studs of game range = ~330 m real, so Drop = mm lost per 330 m:
--   Drop = (pen at 100 m - pen at 1000 m) / 900 * 330
-- e.g. 88 mm KwK 36: 146 / 134 / 122 mm at 100 / 500 / 1000 m;  75 mm M3: 88 / 81 / 73;  76 mm F-34: 80 / 70 / 60
C.Guns = {
	-- autocannons fire short bursts of a random length (BurstMin..BurstMax rounds, BurstGap s apart = the gun's
	-- cyclic rate); Reload is the pause after an average burst (longer bursts, longer pause)
	TNSh20   = { Name = "20 mm TNSh",         Cal = 20,  Pen = 30,  Drop = 9,  Dmg = 12,  HE = 0.35, Reload = 2.4, Burst = 3, BurstMin = 2, BurstMax = 5, BurstGap = 0.11 },
	-- KwK 30: ~280 rounds/min cyclic from 10-round magazines, fired in short bursts
	KwK30    = { Name = "20 mm KwK 30",        Cal = 20,  Pen = 28,  Drop = 9,  Dmg = 11,  HE = 0.3,  Reload = 2.4, Burst = 3, BurstMin = 2, BurstMax = 5, BurstGap = 0.21 },
	-- the Panzer I's twin 7.92 mm MG 13s: long bursts, only good against men, trucks and the thinnest armour
	MG13x2   = { Name = "Twin 7.92 mm MG 13",  Cal = 8,   Pen = 12,  Drop = 9,  Dmg = 5,   HE = 0.15, Reload = 1.6, Burst = 6, BurstMin = 4, BurstMax = 9, BurstGap = 0.07 },
	K20_45   = { Name = "45 mm 20-K",          Cal = 45,  Pen = 55,  Drop = 7,  Dmg = 34,  HE = 0.6,  Reload = 5.5 },
	KwK36_37 = { Name = "37 mm KwK 36",        Cal = 37,  Pen = 42,  Drop = 5.5,  Dmg = 28,  HE = 0.45, Reload = 4.5 },
	KwK39_50 = { Name = "50 mm KwK 39 L/60",   Cal = 50,  Pen = 94,  Drop = 10,  Dmg = 40,  HE = 0.6,  Reload = 5.5 },
	KwK37_75 = { Name = "75 mm KwK 37 L/24",   Cal = 75,  Pen = 43,  Drop = 2.6,  Dmg = 48,  HE = 1.15, Reload = 7 },
	StuK37   = { Name = "75 mm StuK 37 L/24",  Cal = 75,  Pen = 43,  Drop = 2.6,  Dmg = 48,  HE = 1.15, Reload = 6.5 },
	KwK36_88 = { Name = "88 mm KwK 36",        Cal = 88,  Pen = 162, Drop = 8.8,  Dmg = 80,  HE = 1.3,  Reload = 8 },
	-- the Flak 18/36 "Acht-Acht": the Tiger's gun on a cruciform mount, with a crew of ten feeding it faster
	Flak36_88 = { Name = "8.8 cm Flak 36",     Cal = 88,  Pen = 162, Drop = 8.8,  Dmg = 80,  HE = 1.3,  Reload = 6.5 },
	KwK40_43 = { Name = "75 mm KwK 40 L/43",   Cal = 75,  Pen = 130, Drop = 7.3,  Dmg = 58,  HE = 1.15, Reload = 7 },
	KwK40_48 = { Name = "75 mm KwK 40 L/48",   Cal = 75,  Pen = 138, Drop = 8,  Dmg = 58,  HE = 1.15, Reload = 7.5 },
	StuK40_43 = { Name = "75 mm StuK 40 L/43", Cal = 75,  Pen = 130, Drop = 7.3,  Dmg = 58,  HE = 1.15, Reload = 6.5 },
	StuK40_48 = { Name = "75 mm StuK 40 L/48", Cal = 75,  Pen = 138, Drop = 8,  Dmg = 58,  HE = 1.15, Reload = 7 },
	-- the Pz.III N's short 75 fires hollow-charge rounds: modest pen, but it doesn't fall off with range
	KwK37_75N = { Name = "75 mm KwK 37 L/24 (HEAT)", Cal = 75, Pen = 100, Drop = 0, Dmg = 52, HE = 1.2, Reload = 6.5, HEAT = true },
	KT28     = { Name = "76 mm KT-28",         Cal = 76,  Pen = 36,  Drop = 3.3,  Dmg = 45,  HE = 1.1,  Reload = 8 },
	-- the T-28's gun from 1938 (and the one the model is of): L/26, nearly twice the KT-28's muzzle velocity
	L10      = { Name = "76 mm L-10",          Cal = 76,  Pen = 66,  Drop = 4.4,  Dmg = 45,  HE = 1.1,  Reload = 6.5 },
	F34      = { Name = "76 mm F-34",          Cal = 76,  Pen = 84,  Drop = 7.3,  Dmg = 55,  HE = 1.0,  Reload = 8.5 },
	ZiS5     = { Name = "76 mm ZiS-5",         Cal = 76,  Pen = 84,  Drop = 7.3,  Dmg = 55,  HE = 1.0,  Reload = 9 },
	-- the KV-1's and SMK's first gun: the short L/30.5 L-11 (BR-350A ~70 mm at 500 m vs the ZiS-5's ~80)
	L11      = { Name = "76 mm L-11",          Cal = 76,  Pen = 66,  Drop = 5.9,  Dmg = 55,  HE = 1.0,  Reload = 9 },
	-- British 2-pounder on the lend-lease Matildas and Valentines: solid AP shot only (no HE was issued for it in
	-- 1941, a common Soviet complaint), but it hits harder than the 45 mm
	QF2pdr   = { Name = "40 mm QF 2-pdr",      Cal = 40,  Pen = 70,  Drop = 7.7,  Dmg = 30,  HE = 0.3,  Reload = 4, Shells = { "AP" } },
	M10T     = { Name = "152 mm M-10T",        Cal = 152, Pen = 80,  Drop = 0,  Dmg = 120, HE = 3.2,  Reload = 22 },
	Type94_37  = { Name = "37 mm Type 94",     Cal = 37,  Pen = 40,  Drop = 5.5,  Dmg = 26,  HE = 0.4,  Reload = 4.5 },
	Type100_37 = { Name = "37 mm Type 100",    Cal = 37,  Pen = 45,  Drop = 6.2,  Dmg = 26,  HE = 0.4,  Reload = 4.5 },
	Type97_57  = { Name = "57 mm Type 97",     Cal = 57,  Pen = 30,  Drop = 2.2,  Dmg = 40,  HE = 0.85, Reload = 6.5 },
	-- the Type 89's short infantry-support gun: the Type 97's predecessor, a low-velocity HE thrower
	Type90_57  = { Name = "57 mm Type 90",     Cal = 57,  Pen = 26,  Drop = 2.4,  Dmg = 40,  HE = 0.9,  Reload = 7 },
	M5_37    = { Name = "37 mm M5",            Cal = 37,  Pen = 64,  Drop = 5.5,  Dmg = 28,  HE = 0.4,  Reload = 4.2 },
	M6_37    = { Name = "37 mm M6",            Cal = 37,  Pen = 66,  Drop = 5.5,  Dmg = 28,  HE = 0.4,  Reload = 4.2 },
	M1897    = { Name = "75 mm M1897A4",       Cal = 75,  Pen = 83,  Drop = 5.5,  Dmg = 55,  HE = 1.1,  Reload = 7 },
	M3_75    = { Name = "75 mm M3",            Cal = 75,  Pen = 88,  Drop = 5.5,  Dmg = 55,  HE = 1.1,  Reload = 7 },
	M2_75    = { Name = "75 mm M2",            Cal = 75,  Pen = 78,  Drop = 4.8,  Dmg = 52,  HE = 1.1,  Reload = 7 },
	M7_76    = { Name = "3-inch M7",           Cal = 76,  Pen = 127, Drop = 4,  Dmg = 60,  HE = 0.9,  Reload = 6.5 },
	-- the Priest's howitzer: lobs HE over cover onto anything the platoon has spotted (TankCombat: Indirect);
	-- HEAT for a tank that comes into its own sights
	M2A1_105 = { Name = "105 mm M2A1 howitzer", Cal = 105, Pen = 102, Drop = 9,  Dmg = 100, HE = 2.4,  Reload = 15, Shells = { "HEAT", "HE" },
		Indirect = { Min = 45, Max = 250, Spread = 0.045 } },
	-- German, Soviet and Japanese self-propelled artillery (all Indirect). Rocket launchers ripple a Salvo of
	-- light rockets (Dmg/HE are per rocket) and have no direct fire (NoDirect)
	LeFH18   = { Name = "10.5 cm leFH 18/2 howitzer", Cal = 105, Pen = 64, Drop = 9, Dmg = 95, HE = 2.3, Reload = 16, Shells = { "HE" },
		Indirect = { Min = 45, Max = 220, Spread = 0.05 } },
	StuH42_105 = { Name = "10.5 cm StuH 42 L/28", Cal = 105, Pen = 90, Drop = 8, Dmg = 95, HE = 2.3, Reload = 12, Shells = { "HEAT", "HE" },
		Indirect = { Min = 40, Max = 180, Spread = 0.05 } },
	NbW41    = { Name = "15 cm Nebelwerfer rockets", Cal = 150, Pen = 25, Drop = 0, Dmg = 45, HE = 1.6, Reload = 40, Shells = { "HE" },
		Indirect = { Min = 60, Max = 240, Spread = 0.09, Salvo = 10, SalvoGap = 0.3, NoDirect = true } },
	M13      = { Name = "132 mm M-13 rockets", Cal = 132, Pen = 20, Drop = 0, Dmg = 35, HE = 1.4, Reload = 45, Shells = { "HE" },
		Indirect = { Min = 60, Max = 260, Spread = 0.1, Salvo = 16, SalvoGap = 0.18, NoDirect = true } },
	-- Soviet self-propelled guns: direct-fire assault guns that could also shoot indirect
	-- SU-76M: the ZiS-3 divisional gun (BR-350A: ~80 mm at 100 m, 0 degrees)
	ZiS3Sh = { Name = "76 mm ZiS-3Sh", Cal = 76, Pen = 84, Drop = 7.7, Dmg = 52, HE = 1.2, Reload = 6.5,
		Indirect = { Min = 40, Max = 160, Spread = 0.045 } },
	-- ISU-152: 152 mm ML-20S gun-howitzer. BR-540 AP: ~125 mm at 100 m; a 43.5 kg HE shell that wrecks a Tiger
	-- even without penetrating (the "Zveroboy", beast-killer)
	ML20S = { Name = "152 mm ML-20S", Cal = 152, Pen = 125, Drop = 4.5, Dmg = 140, HE = 3.4, Reload = 20, Shells = { "APHE", "HE" },
		Indirect = { Min = 45, Max = 220, Spread = 0.045 } },
	-- SU-100Y: the 130 mm B-13 naval gun (BR-482 AP: ~150 mm at 100 m); a 33 kg shell
	B13 = { Name = "130 mm B-13-IIs", Cal = 130, Pen = 150, Drop = 5.5, Dmg = 150, HE = 3.0, Reload = 18 },
	-- the Bison's 15 cm schweres Infanteriegeschuetz 33: a huge HE shell lobbed a short way (4.7 km real)
	sIG33     = { Name = "15 cm sIG 33", Cal = 150, Pen = 40, Drop = 3, Dmg = 120, HE = 3.2, Reload = 20, Shells = { "HE" },
		Indirect = { Min = 40, Max = 160, Spread = 0.06 } },
	Type90_75 = { Name = "75 mm Type 90 field gun", Cal = 75, Pen = 84, Drop = 6, Dmg = 55, HE = 1.1, Reload = 8,
		Indirect = { Min = 40, Max = 180, Spread = 0.04 } },
	-- the Ho-Ro's 15 cm Type 38 howitzer: a short, old field howitzer (5.9 km real) throwing a 36 kg HE shell
	Type38_150 = { Name = "150 mm Type 38 howitzer", Cal = 150, Pen = 40, Drop = 3, Dmg = 120, HE = 3.2, Reload = 18, Shells = { "HE" },
		Indirect = { Min = 45, Max = 190, Spread = 0.06 } },
	-- French, 1940
	SA18_37  = { Name = "37 mm SA 18",         Cal = 37,  Pen = 18,  Drop = 2.2,  Dmg = 22,  HE = 0.45, Reload = 4.5 },
	SA38_37  = { Name = "37 mm SA 38",         Cal = 37,  Pen = 40,  Drop = 5.5,  Dmg = 26,  HE = 0.4,  Reload = 4.5 },
	SA35_47  = { Name = "47 mm SA 35",         Cal = 47,  Pen = 60,  Drop = 7.3,  Dmg = 34,  HE = 0.55, Reload = 5.5 },
	SA35_75  = { Name = "75 mm SA 35 (hull)",  Cal = 75,  Pen = 40,  Drop = 2.2,  Dmg = 46,  HE = 1.25, Reload = 9 },
	-- infantry anti-tank weapons
	Pak38     = { Name = "50 mm PaK 38",       Cal = 50,  Pen = 94,  Drop = 10,  Dmg = 34,  HE = 0.6, Reload = 3.6 },
	KwK38t    = { Name = "37 mm KwK 38(t)",    Cal = 37,  Pen = 48,  Drop = 5.5,  Dmg = 28,  HE = 0.45, Reload = 4.0 },
	Pak36t_47 = { Name = "47 mm PaK(t)",       Cal = 47,  Pen = 64,  Drop = 7,  Dmg = 36,  HE = 0.5, Reload = 4.2 },
	D5T       = { Name = "85 mm D-5T",         Cal = 85,  Pen = 125, Drop = 6.5, Dmg = 62,  HE = 1.2, Reload = 7.5 },
	-- late-war guns (Pen = mm at ~100 m against a flat plate)
	KwK42     = { Name = "75 mm KwK 42 L/70",  Cal = 75,  Pen = 185, Drop = 9.5, Dmg = 64,  HE = 1.1, Reload = 7 },
	KwK43     = { Name = "88 mm KwK 43 L/71",  Cal = 88,  Pen = 237, Drop = 10,  Dmg = 88,  HE = 1.35, Reload = 8.5 },
	PaK43     = { Name = "88 mm PaK 43 L/71",  Cal = 88,  Pen = 237, Drop = 10,  Dmg = 88,  HE = 1.35, Reload = 8.5 },
	PaK44     = { Name = "128 mm PaK 44 L/55", Cal = 128, Pen = 266, Drop = 9,   Dmg = 140, HE = 2.6, Reload = 15 },
	RW61      = { Name = "380 mm RW 61 rocket mortar", Cal = 380, Pen = 60, Drop = 0, Dmg = 260, HE = 6.0, Reload = 40, Shells = { "HE" },
		Indirect = { Min = 30, Max = 140, Spread = 0.05 } },
	M1_76     = { Name = "76 mm Gun M1",       Cal = 76,  Pen = 127, Drop = 4,   Dmg = 60,  HE = 0.9, Reload = 6 },
	M3_90     = { Name = "90 mm Gun M3",       Cal = 90,  Pen = 165, Drop = 6,   Dmg = 85,  HE = 1.4, Reload = 8 },
	T15E1     = { Name = "90 mm Gun T15E1",    Cal = 90,  Pen = 220, Drop = 7,   Dmg = 90,  HE = 1.4, Reload = 9 },
	D25T      = { Name = "122 mm D-25T",       Cal = 122, Pen = 200, Drop = 6,   Dmg = 125, HE = 2.6, Reload = 20, Shells = { "APHE", "HE" } },
	PaK39     = { Name = "75 mm PaK 39 L/48",  Cal = 75,  Pen = 138, Drop = 8,   Dmg = 58,  HE = 1.15, Reload = 7 },
	PaK42     = { Name = "75 mm PaK 42 L/70",  Cal = 75,  Pen = 185, Drop = 9.5, Dmg = 64,  HE = 1.1, Reload = 7.5 },
	M41_75    = { Name = "75 mm 41M L/25",     Cal = 75,  Pen = 52,  Drop = 2.6, Dmg = 50,  HE = 1.15, Reload = 6.5, Shells = { "AP", "HEAT", "HE" } },
	H40_105   = { Name = "105 mm 40/43M howitzer", Cal = 105, Pen = 90, Drop = 8, Dmg = 95, HE = 2.3, Reload = 12, Shells = { "HEAT", "HE" } },
	-- (6 s, not 4.2: at 4.2 a Marder out-damaged a King Tiger per second)
	Pak40     = { Name = "75 mm PaK 40",       Cal = 75,  Pen = 135, Drop = 9,  Dmg = 52,  HE = 1.0, Reload = 6 },
	Type1_47  = { Name = "47 mm Type 1",       Cal = 47,  Pen = 70,  Drop = 7.3,  Dmg = 30,  HE = 0.5, Reload = 3.2 },
	ZiS3_76   = { Name = "76 mm ZiS-3",        Cal = 76,  Pen = 84,  Drop = 7.7,  Dmg = 50,  HE = 1.2, Reload = 4.0 },
	M1_57     = { Name = "57 mm Gun M1",       Cal = 57,  Pen = 105, Drop = 6.6,  Dmg = 42,  HE = 0.7, Reload = 3.8 },
	PzB39     = { Name = "PzB 39 AT rifle",    Cal = 8,   Pen = 30,  Drop = 10, Dmg = 14,  HE = 0 },
	PTRD      = { Name = "PTRD AT rifle",      Cal = 14,  Pen = 35,  Drop = 9,  Dmg = 16,  HE = 0 },
	Type97AT  = { Name = "Type 97 AT rifle",   Cal = 20,  Pen = 30,  Drop = 9,  Dmg = 16,  HE = 0 },
	Panzerfaust = { Name = "Panzerfaust",      Cal = 149, Pen = 140, Drop = 0,  Dmg = 60,  HE = 0.8, HEAT = true },
	Type4Rocket = { Name = "Type 4 rocket",    Cal = 70,  Pen = 80,  Drop = 0,  Dmg = 45,  HE = 0.6, HEAT = true },
	Bazooka     = { Name = "M1A1 Bazooka",     Cal = 60,  Pen = 90,  Drop = 0,  Dmg = 45,  HE = 0.6, HEAT = true },
}
-- ---------------- armour layouts ----------------
-- H = hull plates, T = turret plates; each { mm, slope° }. DriverSide: -1 left, 1 right, 0 centre.
-- Weak = a spot wartime gunnery manuals actually told crews to aim for (a plate thinner than its
-- surroundings, a hatch that could be knocked in, a cut-out in add-on armour) - NOT every vision port: most
-- visors were armoured blocks as thick as the plate around them (the Tiger's was 100 mm). A weak hit does
-- 35% more damage and the AI gunners favour it. SideLow = the real lower side behind the running gear
-- (otherwise the upper side + 8 mm for the wheels and track in front of it).
local function A(h, t) return { Hull = h, Turret = t } end
C.Armour = {
	ATGun = A({ Front = { 8, 30 }, Lower = { 6, 10 }, Side = { 0, 0 }, Rear = { 0, 0 }, Top = 0, DriverSide = 0 },
	          { Front = { 8, 30 }, Mantlet = { 10, 0 }, Side = { 0, 0 }, Rear = { 0, 0 }, Roof = 0 }),
	T26  = A({ Front = { 15, 25 }, Glacis = { 15, 70 }, Driver = { 15, 0, Weak = true }, Lower = { 15, 30 }, Side = { 15, 0 }, Rear = { 15, 0 }, Top = 6, DriverSide = 1 },
	         { Front = { 15, 0 }, Mantlet = { 15, 0 }, Side = { 15, 0 }, Rear = { 15, 0 }, Roof = 10 }),
	-- BT fast tanks (Christie suspension): pointed nose, riveted/welded plate, 45 mm gun
	BT5  = A({ Front = { 13, 18 }, Glacis = { 10, 72 }, Driver = { 13, 18, Weak = true }, Lower = { 13, 60 }, Side = { 13, 0 }, Rear = { 10, 0 }, Top = 10, DriverSide = 0 },
	         { Front = { 13, 0 }, Mantlet = { 13, 0 }, Side = { 13, 0 }, Rear = { 13, 0 }, Roof = 10 }),
	BT7  = A({ Front = { 20, 18 }, Glacis = { 10, 72 }, Driver = { 20, 18, Weak = true }, Lower = { 20, 60 }, Side = { 13, 0 }, Rear = { 13, 0 }, Top = 10, DriverSide = 0 },
	         { Front = { 15, 18 }, Mantlet = { 15, 0 }, Side = { 15, 18 }, Rear = { 15, 18 }, Roof = 10 }),
	T60  = A({ Front = { 35, 27 }, Glacis = { 15, 70 }, Driver = { 20, 0, Weak = true }, Lower = { 35, 30 }, Side = { 15, 0 }, Rear = { 13, 0 }, Top = 10, DriverSide = 0 },
	         { Front = { 25, 25 }, Mantlet = { 25, 0 }, Side = { 25, 25 }, Rear = { 25, 25 }, Roof = 10 }),
	T28  = A({ Front = { 30, 30 }, Driver = { 20, 0, Weak = true }, Lower = { 30, 30 }, Side = { 20, 0 }, Rear = { 20, 0 }, Top = 15, DriverSide = 0 },
	         { Front = { 20, 0 }, Mantlet = { 20, 0 }, Side = { 20, 0 }, Rear = { 20, 0 }, Roof = 15 }),
	-- T-35: 30 mm nose, 20 mm everywhere else, thin riveted turrets
	T35  = A({ Front = { 30, 30 }, Driver = { 22, 0, Weak = true }, Lower = { 30, 30 }, Side = { 20, 0 }, Rear = { 20, 0 }, Top = 10, DriverSide = 0 },
	         { Front = { 20, 0 }, Mantlet = { 20, 0 }, Side = { 20, 0 }, Rear = { 20, 0 }, Roof = 15 }),
	-- KV-1 m1940 (L-11): 75 mm welded hull and turret, 90 mm gun shield
	-- the driver's vision block is set in the 75 mm plate and as thick; German 1941 reports found no weak spot
	-- on the KV's front - only point-blank shots from 50 mm guns got through
	KV1  = A({ Front = { 75, 30 }, Driver = { 75, 30 }, Visor = { 75, 10 }, Lower = { 75, 26 }, Side = { 75, 0 }, Rear = { 60, 13 }, Top = 30, DriverSide = 0 },
	         { Front = { 75, 15 }, Mantlet = { 90, 0 }, Side = { 75, 15 }, Rear = { 75, 16 }, Roof = 40 }),
	-- KV-1 with the ZiS-5, 1941-42: 25 mm appliqué bolted on the hull front, 90 mm cast turret
	-- the screened KV-1: the bolted-on 25 mm screens were cut away round the driver's vision block, leaving
	-- the plain 75 mm there - a genuine (small) weak spot
	KV1Z = A({ Front = { 100, 30 }, Driver = { 100, 30 }, Visor = { 75, 10, Weak = true }, Lower = { 100, 26 }, Side = { 75, 0 }, Rear = { 60, 13 }, Top = 30, DriverSide = 0 },
	         { Front = { 90, 15 }, Mantlet = { 90, 0 }, Side = { 90, 15 }, Rear = { 90, 16 }, Roof = 40 }),
	-- SMK, 1939: 60 mm all round (nose 45°, driver's plate 35°), 20 mm roofs; both turrets 60 mm
	SMK  = A({ Front = { 60, 45 }, Glacis = { 40, 75 }, Driver = { 60, 35 }, Visor = { 40, 0, Weak = true }, Lower = { 60, 45 }, Side = { 60, 0 }, Rear = { 60, 30 }, Top = 20, DriverSide = 0 },
	         { Front = { 60, 12 }, Mantlet = { 60, 0 }, Side = { 60, 12 }, Rear = { 60, 12 }, Roof = 20 }),
	-- British lend-lease infantry tanks (Moscow, winter 1941)
	-- Matilda II: 78 mm cast nose, 70 mm sides behind the skirts, 75 mm cast turret all round
	MatildaII = A({ Front = { 75, 30 }, Glacis = { 47, 62 }, Driver = { 75, 0 }, Visor = { 55, 0, Weak = true }, Lower = { 78, 10 }, Side = { 70, 0 }, Rear = { 55, 0 }, Top = 20, DriverSide = 0 },
	         { Front = { 75, 0 }, Mantlet = { 75, 0 }, Side = { 75, 0 }, Rear = { 75, 0 }, Roof = 20 }),
	-- Valentine II: 60 mm riveted front and sides, 65 mm turret face
	Valentine = A({ Front = { 60, 20 }, Glacis = { 30, 64 }, Driver = { 60, 20 }, Visor = { 40, 0, Weak = true }, Lower = { 60, 22 }, Side = { 60, 0 }, Rear = { 60, 0 }, Top = 10, DriverSide = 0 },
	         { Front = { 65, 0 }, Mantlet = { 65, 0 }, Side = { 60, 0 }, Rear = { 60, 0 }, Roof = 10 }),
	KV2  = A({ Front = { 75, 30 }, Driver = { 75, 30 }, Visor = { 75, 10 }, Lower = { 75, 25 }, Side = { 75, 0 }, Rear = { 60, 0 }, Top = 30, DriverSide = 0 },
	         { Front = { 75, 0 }, Mantlet = { 110, 0 }, Side = { 75, 0 }, Rear = { 75, 0 }, Roof = 40 }),
	-- T-34 m1941: no protruding visor - the driver's hatch sits in the 45 mm glacis at the same 60 degrees, but
	-- hits on it could knock it in (Soviet trials), so it's the frontal weak spot. German reports' real weak
	-- spot: the vertical 45 mm lower side behind the road wheels (pierced by 28 mm guns at 400 m), under the
	-- 40 mm sloped upper side
	T34  = A({ Front = { 45, 60 }, Driver = { 45, 60, Weak = true }, Lower = { 45, 53 }, Side = { 40, 40 }, SideLow = { 45, 0, Weak = true }, Rear = { 40, 47 }, Top = 20, DriverSide = -1 },
	         { Front = { 45, 10 }, Mantlet = { 45, 0 }, Side = { 45, 30 }, Rear = { 40, 30 }, Roof = 15 }),
	PzII = A({ Front = { 35, 10 }, Glacis = { 20, 70 }, Driver = { 30, 10, Weak = true }, Lower = { 35, 15 }, Side = { 20, 0 }, Rear = { 15, 0 }, Top = 10, DriverSide = -1 },
	         { Front = { 30, 10 }, Mantlet = { 30, 0 }, Side = { 15, 22 }, Rear = { 15, 15 }, Roof = 10 }),
	PzIIIE = A({ Front = { 30, 9 }, Glacis = { 25, 52 }, Driver = { 30, 9 }, Lower = { 30, 21 }, Side = { 30, 0 }, Rear = { 21, 10 }, Top = 16, DriverSide = -1 },
	         { Front = { 30, 15 }, Mantlet = { 37, 0 }, Side = { 30, 25 }, Rear = { 30, 15 }, Roof = 10 }),
	PzIIIL = A({ Front = { 70, 9 }, Glacis = { 25, 52 }, Driver = { 50, 9, Weak = true }, Lower = { 50, 21 }, Side = { 30, 0 }, Rear = { 50, 10 }, Top = 16, DriverSide = -1 },
	         { Front = { 57, 15 }, Mantlet = { 70, 0 }, Side = { 30, 25 }, Rear = { 30, 15 }, Roof = 10 }),
	-- Pz.IV F: 50 mm nose and driver's plate; its real weak spots are the 20 mm glacis strip, the 30 mm
	-- turret sides and the hull sides - not the 50 mm lower nose
	PzIV = A({ Front = { 50, 10 }, Glacis = { 20, 72 }, Driver = { 50, 10 }, Lower = { 50, 14 }, Side = { 30, 0 }, Rear = { 20, 10 }, Top = 11, DriverSide = -1 },
	         { Front = { 50, 11 }, Mantlet = { 50, 0 }, Side = { 30, 26 }, Rear = { 30, 15 }, Roof = 10 }),
	StuG = A({ Front = { 50, 10 }, Glacis = { 50, 75 }, Driver = { 50, 10 }, Visor = { 50, 0 }, Lower = { 50, 21 }, Side = { 30, 0 }, Rear = { 30, 10 }, Top = 10, DriverSide = -1 },
	         { Front = { 50, 10 }, Mantlet = { 50, 0 }, Side = { 30, 0 }, Rear = { 30, 0 }, Roof = 10 }),
	-- Tiger I: the driver's visor is a 100 mm block - no weaker than the plate. The Soviet 1943 manual's weak
	-- spots: the sides and rear (76/57/45 mm AP), the 60 mm lower side behind the interleaved wheels, the
	-- turret (at 500 m or closer) and the vision ports (to blind it, not to pierce it). SideLow is the bare
	-- plate (60): Armor adds no +8 wheel allowance when a tank lists SideLow (it was 68 = 60 + 8 by mistake)
	Tiger = A({ Front = { 100, 10 }, Glacis = { 60, 80 }, Driver = { 100, 10 }, Visor = { 100, 0 }, Lower = { 100, 24 }, Side = { 80, 0 }, SideLow = { 60, 0, Weak = true }, Rear = { 80, 8 }, Top = 25, DriverSide = -1 },
	         { Front = { 100, 8 }, Mantlet = { 120, 0 }, Side = { 80, 0 }, Rear = { 80, 0 }, Roof = 25 }),
	-- 1942-43 German armour (Stalingrad crate)
	PzIIIJ1 = A({ Front = { 50, 9 }, Glacis = { 25, 52 }, Driver = { 50, 9 }, Lower = { 50, 21 }, Side = { 30, 0 }, Rear = { 50, 10 }, Top = 16, DriverSide = -1 },
	         { Front = { 50, 15 }, Mantlet = { 50, 0 }, Side = { 30, 25 }, Rear = { 30, 15 }, Roof = 10 }),
	-- M / N: 20 mm spaced plate on the front and skirts (Schuerzen) on the sides
	-- the 20 mm spaced plate on the L/M superstructure had a cut-out for the driver's visor: only 50 mm there
	PzIIIM = A({ Front = { 70, 9 }, Glacis = { 25, 52 }, Driver = { 50, 9, Weak = true }, Lower = { 50, 21 }, Side = { 35, 0 }, Rear = { 50, 10 }, Top = 16, DriverSide = -1 },
	         { Front = { 57, 15 }, Mantlet = { 70, 0 }, Side = { 38, 25 }, Rear = { 30, 15 }, Roof = 10 }),
	PzIVF2 = A({ Front = { 50, 12 }, Glacis = { 25, 72 }, Driver = { 50, 10 }, Lower = { 50, 14 }, Side = { 30, 0 }, Rear = { 20, 10 }, Top = 11, DriverSide = -1 },
	         { Front = { 50, 11 }, Mantlet = { 50, 0 }, Side = { 30, 26 }, Rear = { 30, 15 }, Roof = 10 }),
	-- Pz.IV G (1943): 30 mm appliqué on the nose and driver's plate, but the lower nose stayed 50 mm
	PzIVG = A({ Front = { 80, 12 }, Glacis = { 25, 72 }, Driver = { 80, 10 }, Lower = { 50, 14, Weak = true }, Side = { 30, 0 }, Rear = { 20, 10 }, Top = 11, DriverSide = -1 },
	         { Front = { 50, 11 }, Mantlet = { 50, 0 }, Side = { 30, 26 }, Rear = { 30, 15 }, Roof = 10 }),
	-- the 1940 variants (France): the Pz.II C's rounded 14.5 mm nose, the Pz.IV C's 30 mm front and 15 mm sides
	PzIIC = A({ Front = { 15, 30 }, Glacis = { 15, 70 }, Driver = { 15, 10, Weak = true }, Lower = { 15, 30 }, Side = { 15, 0 }, Rear = { 10, 0 }, Top = 10, DriverSide = -1 },
	         { Front = { 15, 10 }, Mantlet = { 16, 0 }, Side = { 15, 22 }, Rear = { 15, 15 }, Roof = 10 }),
	-- Panzer I Ausf. B: 13 mm all round - proof against rifle bullets and nothing more
	PzI = A({ Front = { 13, 25 }, Glacis = { 13, 70 }, Driver = { 13, 20, Weak = true }, Lower = { 13, 25 }, Side = { 13, 0 }, Rear = { 13, 0 }, Top = 6, DriverSide = -1 },
	         { Front = { 13, 10 }, Mantlet = { 13, 0 }, Side = { 13, 22 }, Rear = { 13, 22 }, Roof = 8 }),
	PzIVC = A({ Front = { 30, 10 }, Glacis = { 15, 72 }, Driver = { 30, 10 }, Lower = { 30, 14 }, Side = { 15, 0 }, Rear = { 15, 10 }, Top = 11, DriverSide = -1 },
	         { Front = { 30, 11 }, Mantlet = { 30, 0 }, Side = { 15, 26 }, Rear = { 15, 15 }, Roof = 10 }),
	-- StuIG 33B: the StuG III hull under a new 80 mm box (armour 10-80 mm overall)
	StuIG33B = A({ Front = { 80, 10 }, Glacis = { 50, 75 }, Driver = { 80, 9 }, Visor = { 50, 0, Weak = true }, Lower = { 80, 21 }, Side = { 30, 0 }, Rear = { 30, 10 }, Top = 10, DriverSide = -1 },
	         { Front = { 80, 9 }, Mantlet = { 80, 0 }, Side = { 30, 0 }, Rear = { 30, 0 }, Roof = 10 }),
	StuGF = A({ Front = { 80, 10 }, Glacis = { 50, 75 }, Driver = { 80, 10 }, Visor = { 50, 0, Weak = true }, Lower = { 80, 21 }, Side = { 30, 0 }, Rear = { 30, 10 }, Top = 10, DriverSide = -1 },
	         { Front = { 80, 10 }, Mantlet = { 50, 0 }, Side = { 30, 0 }, Rear = { 30, 0 }, Roof = 10 }),
	-- (17 Dec 2026, Tank Expert's StuG G dossier: hull rear 50 (the casemate rear is 30), roof 16 (casemate 10-16,
	--  hull 15-16); the StuH 42 shares this hull)
	StuGG = A({ Front = { 80, 10 }, Glacis = { 50, 75 }, Driver = { 80, 10 }, Visor = { 50, 0, Weak = true }, Lower = { 80, 21 }, Side = { 30, 11 }, Rear = { 50, 10 }, Top = 16, DriverSide = -1 },
	         { Front = { 80, 10 }, Mantlet = { 60, 0 }, Side = { 30, 11 }, Rear = { 30, 0 }, Roof = 10 }),
	HaGo = A({ Front = { 12, 20 }, Driver = { 12, 0, Weak = true }, Lower = { 12, 20 }, Side = { 12, 0 }, Rear = { 10, 0 }, Top = 9, DriverSide = 1 },
	         { Front = { 12, 0 }, Mantlet = { 12, 0 }, Side = { 12, 0 }, Rear = { 12, 0 }, Roof = 9 }),
	ChiHa = A({ Front = { 25, 25 }, Driver = { 25, 9, Weak = true }, Lower = { 25, 20 }, Side = { 25, 0 }, Rear = { 20, 0 }, Top = 10, DriverSide = 1 },
	         { Front = { 25, 10 }, Mantlet = { 25, 0 }, Side = { 25, 10 }, Rear = { 25, 10 }, Roof = 10 }),
	-- late-war additions
	T3485 = A({ Front = { 45, 60 }, Driver = { 45, 60, Weak = true }, Lower = { 45, 53 }, Side = { 45, 40 }, SideLow = { 45, 0, Weak = true }, Rear = { 45, 47 }, Top = 20, DriverSide = -1 },
	         { Front = { 90, 10 }, Mantlet = { 90, 0 }, Side = { 75, 20 }, Rear = { 52, 10 }, Roof = 20 }),
	R35 = A({ Front = { 40, 25 }, Driver = { 40, 20, Weak = true }, Lower = { 40, 30 }, Side = { 40, 0 }, Rear = { 40, 15 }, Top = 25, DriverSide = 1 },
	         { Front = { 40, 15 }, Mantlet = { 40, 0 }, Side = { 40, 25 }, Rear = { 40, 25 }, Roof = 25 }),
	M4A3E8 = A({ Front = { 63, 47 }, Driver = { 63, 47 }, Lower = { 64, 25 }, Side = { 38, 0 }, Rear = { 38, 10 }, Top = 19, DriverSide = -1 },
	         { Front = { 64, 30 }, Mantlet = { 89, 0 }, Side = { 64, 13 }, Rear = { 64, 0 }, Roof = 25 }),
	M36 = A({ Front = { 38, 55 }, Driver = { 38, 40, Weak = true }, Lower = { 51, 25 }, Side = { 19, 38 }, Rear = { 19, 0 }, Top = 10, DriverSide = -1 },
	         { Front = { 76, 0 }, Mantlet = { 76, 0 }, Side = { 32, 5 }, Rear = { 32, 0 }, Roof = 0 }),
	M24 = A({ Front = { 25, 60 }, Driver = { 25, 60 }, Lower = { 25, 45 }, Side = { 25, 12 }, Rear = { 19, 0 }, Top = 13, DriverSide = -1 },
	         { Front = { 38, 0 }, Mantlet = { 38, 0 }, Side = { 25, 20 }, Rear = { 25, 0 }, Roof = 13 }),
	Puma = A({ Front = { 30, 35 }, Driver = { 30, 35 }, Lower = { 15, 40 }, Side = { 8, 35 }, Rear = { 10, 30 }, Top = 5, DriverSide = -1 },
	         { Front = { 30, 20 }, Mantlet = { 40, 0 }, Side = { 10, 25 }, Rear = { 10, 25 }, Roof = 10 }),
	Nashorn = A({ Front = { 30, 12 }, Driver = { 30, 12, Weak = true }, Lower = { 30, 20 }, Side = { 20, 0 }, Rear = { 20, 10 }, Top = 0, DriverSide = -1 },
	         { Front = { 10, 30 }, Mantlet = { 10, 0 }, Side = { 10, 15 }, Rear = { 0, 0 }, Roof = 0 }),
	Sdkfz251_22 = A({ Front = { 14, 30 }, Driver = { 10, 50, Weak = true }, Lower = { 14, 30 }, Side = { 8, 25 }, Rear = { 8, 15 }, Top = 0, DriverSide = -1 },
	         { Front = { 10, 25 }, Mantlet = { 10, 0 }, Side = { 0, 0 }, Rear = { 0, 0 }, Roof = 0 }),
	-- Type 89 I-Go: 17 mm riveted plate all round, 15 mm sides
	Type89 = A({ Front = { 17, 20 }, Driver = { 17, 0, Weak = true }, Lower = { 17, 25 }, Side = { 15, 0 }, Rear = { 15, 0 }, Top = 10, DriverSide = 1 },
	         { Front = { 17, 10 }, Mantlet = { 17, 0 }, Side = { 15, 10 }, Rear = { 15, 10 }, Roof = 10 }),
	KeNi = A({ Front = { 16, 20 }, Driver = { 16, 0, Weak = true }, Lower = { 16, 20 }, Side = { 12, 0 }, Rear = { 12, 0 }, Top = 6, DriverSide = 1 },
	         { Front = { 16, 10 }, Mantlet = { 16, 0 }, Side = { 16, 10 }, Rear = { 12, 10 }, Roof = 9 }),
	M2A4 = A({ Front = { 25, 17 }, Glacis = { 16, 69 }, Driver = { 25, 0, Weak = true }, Lower = { 25, 23 }, Side = { 16, 0 }, Rear = { 13, 0 }, Top = 10, DriverSide = -1 },
	         { Front = { 25, 10 }, Mantlet = { 25, 0 }, Side = { 25, 0 }, Rear = { 25, 0 }, Roof = 10 }),
	M3Stuart = A({ Front = { 38, 17 }, Glacis = { 16, 69 }, Driver = { 38, 17 }, Visor = { 25, 0, Weak = true }, Lower = { 44, 23 }, Side = { 25, 0 }, Rear = { 25, 0 }, Top = 10, DriverSide = -1 },
	         { Front = { 38, 10 }, Mantlet = { 51, 0 }, Side = { 25, 0 }, Rear = { 25, 0 }, Roof = 13 }),
	LVT  = A({ Front = { 13, 40 }, Driver = { 13, 20, Weak = true }, Lower = { 13, 50 }, Side = { 13, 0 }, Rear = { 6, 0 }, Top = 6, DriverSide = -1 },
	         { Front = { 13, 15 }, Mantlet = { 25, 0 }, Side = { 13, 15 }, Rear = { 13, 15 }, Roof = 6 }),
	-- M3 Lee: riveted hull, 75 mm in a right-hand sponson (the "turret" plates here are the sponson mount)
	M3Lee = A({ Front = { 51, 30 }, Driver = { 51, 10, Weak = true }, Lower = { 51, 20 }, Side = { 38, 0 }, Rear = { 38, 0 }, Top = 13, DriverSide = 1 },
	          { Front = { 51, 0 }, Mantlet = { 64, 0 }, Side = { 38, 0 }, Rear = { 38, 0 }, Roof = 22 }),
	-- M4A1: cast hull, rounded nose (less slope than the welded M4's glacis)
	M4A1 = A({ Front = { 51, 45 }, Driver = { 51, 25, Weak = true }, Lower = { 60, 25 }, Side = { 38, 0 }, Rear = { 38, 10 }, Top = 19, DriverSide = -1 },
	         { Front = { 76, 30 }, Mantlet = { 89, 0 }, Side = { 51, 5 }, Rear = { 51, 0 }, Roof = 25 }),
	-- M10: sloped thin hull, open-topped turret
	M10  = A({ Front = { 38, 55 }, Driver = { 38, 40, Weak = true }, Lower = { 51, 25 }, Side = { 19, 38 }, Rear = { 19, 0 }, Top = 10, DriverSide = -1 },
	         { Front = { 57, 45 }, Mantlet = { 57, 0 }, Side = { 25, 20 }, Rear = { 25, 0 }, Roof = 0 }),
	-- M7 Priest: Lee/Sherman lower hull, 13 mm open superstructure
	M7   = A({ Front = { 13, 30 }, Driver = { 13, 20, Weak = true }, Lower = { 51, 25 }, Side = { 13, 0 }, Rear = { 13, 0 }, Top = 0, DriverSide = 1 },
	         { Front = { 13, 0 }, Mantlet = { 13, 0 }, Side = { 0, 0 }, Rear = { 0, 0 }, Roof = 0 }),
	M3GMC = A({ Front = { 16, 30 }, Driver = { 13, 10, Weak = true }, Lower = { 6, 30 }, Side = { 6, 0 }, Rear = { 6, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 16, 10 }, Mantlet = { 16, 0 }, Side = { 6, 0 }, Rear = { 0, 0 }, Roof = 0 }),
	M4   = A({ Front = { 51, 56 }, Driver = { 51, 30, Weak = true }, Lower = { 60, 25 }, Side = { 38, 0 }, Rear = { 38, 10 }, Top = 19, DriverSide = -1 },
	         { Front = { 76, 30 }, Mantlet = { 89, 0 }, Side = { 51, 5 }, Rear = { 51, 0 }, Roof = 25 }),
	-- French 1940: thick cast armour, one-man turrets
	FT17 = A({ Front = { 16, 35 }, Driver = { 16, 20, Weak = true }, Lower = { 16, 30 }, Side = { 16, 0 }, Rear = { 16, 0 }, Top = 8, DriverSide = 0 },
	         { Front = { 22, 10 }, Mantlet = { 22, 0 }, Side = { 22, 10 }, Rear = { 22, 10 }, Roof = 8 }),
	H39  = A({ Front = { 34, 30 }, Driver = { 34, 20, Weak = true }, Lower = { 34, 30 }, Side = { 34, 0 }, Rear = { 22, 10 }, Top = 12, DriverSide = -1 },
	         { Front = { 45, 15 }, Mantlet = { 40, 0 }, Side = { 40, 15 }, Rear = { 40, 15 }, Roof = 12 }),
	S35  = A({ Front = { 47, 30 }, Driver = { 36, 20, Weak = true }, Lower = { 36, 30 }, Side = { 40, 10 }, Rear = { 25, 20 }, Top = 20, DriverSide = -1 },
	         { Front = { 56, 20 }, Mantlet = { 56, 0 }, Side = { 46, 20 }, Rear = { 46, 20 }, Roof = 30 }),
	CharB1 = A({ Front = { 60, 20 }, Driver = { 60, 0 }, Visor = { 40, 0, Weak = true }, Lower = { 60, 45 }, Side = { 55, 0 }, Rear = { 55, 0 }, Top = 25, DriverSide = 1 },
	         { Front = { 56, 0 }, Mantlet = { 56, 0 }, Side = { 46, 0 }, Rear = { 46, 0 }, Roof = 30 }),
	Truck = A({ Front = { 0, 0 }, Lower = { 0, 0 }, Side = { 0, 0 }, Rear = { 0, 0 }, Top = 0, DriverSide = 1 }, nil),
	-- self-propelled artillery: thin, open-topped
	-- SU-100Y: the T-100 heavy tank hull, 60 mm all round, under a tall 60 mm casemate
	SU100Y = A({ Front = { 60, 25 }, Driver = { 60, 25 }, Lower = { 60, 30 }, Side = { 60, 0 }, Rear = { 60, 0 }, Top = 20, DriverSide = -1 },
	         { Front = { 60, 10 }, Mantlet = { 60, 0 }, Side = { 60, 0 }, Rear = { 40, 0 }, Roof = 20 }),
	-- SU-76M: 25 mm front at 60 degrees, 15 mm sides, open-topped fighting compartment at the rear
	-- Marder III Ausf. M: Pz 38(t) hull, 20 mm front, 15 mm sides, 10 mm open-topped box round the PaK 40
	Marder3 = A({ Front = { 20, 15 }, Driver = { 20, 15, Weak = true }, Lower = { 15, 20 }, Side = { 15, 0 }, Rear = { 10, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 10, 25 }, Mantlet = { 10, 0 }, Side = { 10, 15 }, Rear = { 0, 0 }, Roof = 0 }),
	-- Pz 38(t) Ausf. B-D: riveted 25 mm Czech plate all round the front
	Pz38t = A({ Front = { 25, 17 }, Driver = { 25, 10, Weak = true }, Lower = { 25, 20 }, Side = { 15, 0 }, Rear = { 10, 0 }, Top = 8, DriverSide = -1 },
	         { Front = { 25, 10 }, Mantlet = { 25, 0 }, Side = { 15, 10 }, Rear = { 15, 10 }, Roof = 8 }),
	-- Panzerjaeger I: Panzer I hull (13 mm) with a 14.5 mm open-backed shield round the gun
	PzJgI = A({ Front = { 13, 27 }, Driver = { 13, 22, Weak = true }, Lower = { 13, 25 }, Side = { 13, 0 }, Rear = { 13, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 14, 30 }, Mantlet = { 14, 0 }, Side = { 14, 25 }, Rear = { 0, 0 }, Roof = 0 }),
	-- Marder II: Panzer II F hull (35 mm front) under a 10 mm open box
	Marder2 = A({ Front = { 35, 10 }, Driver = { 30, 10, Weak = true }, Lower = { 35, 15 }, Side = { 20, 0 }, Rear = { 15, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 10, 25 }, Mantlet = { 10, 0 }, Side = { 10, 15 }, Rear = { 0, 0 }, Roof = 0 }),
	-- Marder III H: Pz 38(t) Ausf. G hull (50 mm front) with the PaK 40 up front behind 15 mm
	Marder3H = A({ Front = { 50, 15 }, Driver = { 50, 15 }, Lower = { 50, 20 }, Side = { 15, 0 }, Rear = { 10, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 15, 25 }, Mantlet = { 10, 0 }, Side = { 15, 15 }, Rear = { 0, 0 }, Roof = 0 }),
	-- KV-85: the lightened KV-1S hull (75 mm front) under the new 100 mm cast turret
	KV85 = A({ Front = { 75, 30 }, Driver = { 75, 10, Weak = true }, Lower = { 75, 25 }, Side = { 60, 0 }, Rear = { 60, 10 }, Top = 30, DriverSide = -1 },
	         { Front = { 100, 10 }, Mantlet = { 100, 0 }, Side = { 100, 15 }, Rear = { 100, 15 }, Roof = 30 }),
	-- SU-152: the KV-1S hull (60-75 mm) under a 60 mm casemate, its front leaning back 30 degrees, a 65 mm cast mantlet
	SU152 = A({ Front = { 60, 30 }, Glacis = { 60, 72 }, Driver = { 60, 30 }, Lower = { 75, 25 }, Side = { 60, 0 }, Rear = { 60, 10 }, Top = 20, DriverSide = -1 },
	         { Front = { 60, 30 }, Mantlet = { 65, 0 }, Side = { 60, 15 }, Rear = { 60, 10 }, Roof = 20 }),
	-- T-70M: 45 mm welded nose, 15 mm sides, a 35 mm one-man turret
	T70 = A({ Front = { 45, 30 }, Glacis = { 35, 60 }, Driver = { 45, 30, Weak = true }, Lower = { 45, 30 }, Side = { 15, 0 }, Rear = { 25, 0 }, Top = 10, DriverSide = -1 },
	         { Front = { 35, 25 }, Mantlet = { 35, 0 }, Side = { 35, 25 }, Rear = { 35, 25 }, Roof = 10 }),
	-- late-war armour
	Panther = A({ Front = { 80, 55 }, Driver = { 80, 55 }, Lower = { 60, 55 }, Side = { 50, 30 }, SideLow = { 40, 0, Weak = true }, Rear = { 40, 30 }, Top = 16, DriverSide = -1 },
	         { Front = { 100, 10 }, Mantlet = { 100, 0 }, Side = { 45, 25 }, Rear = { 45, 25 }, Roof = 16 }),
	-- Ausf. D / A: 40 mm upper hull sides at 40 degrees (the G went to 50 mm at 30)
	PantherEarly = A({ Front = { 80, 55 }, Driver = { 80, 55 }, Lower = { 60, 55 }, Side = { 40, 40 }, SideLow = { 40, 0, Weak = true }, Rear = { 40, 30 }, Top = 16, DriverSide = -1 },
	         { Front = { 100, 10 }, Mantlet = { 100, 0 }, Side = { 45, 25 }, Rear = { 45, 25 }, Roof = 16 }),
	-- M4A1 (76)W: the large-hatch cast hull (no driver's hoods) under the T23 turret
	M4A1_76 = A({ Front = { 64, 47 }, Driver = { 64, 47 }, Lower = { 60, 25 }, Side = { 38, 0 }, Rear = { 38, 10 }, Top = 19, DriverSide = -1 },
	         { Front = { 64, 30 }, Mantlet = { 89, 0 }, Side = { 64, 13 }, Rear = { 64, 0 }, Roof = 25 }),
	TigerII = A({ Front = { 150, 50 }, Driver = { 150, 50 }, Lower = { 100, 50 }, Side = { 80, 25 }, SideLow = { 80, 0 }, Rear = { 80, 30 }, Top = 40, DriverSide = -1 },
	         { Front = { 180, 9 }, Mantlet = { 180, 0 }, Side = { 80, 21 }, Rear = { 80, 20 }, Roof = 40 }),
	Jagdpanther = A({ Front = { 80, 55 }, Driver = { 80, 55 }, Lower = { 60, 55 }, Side = { 50, 30 }, SideLow = { 40, 0, Weak = true }, Rear = { 40, 35 }, Top = 25, DriverSide = -1 },
	         { Front = { 80, 55 }, Mantlet = { 100, 0 }, Side = { 50, 30 }, Rear = { 40, 35 }, Roof = 25 }),
	Ferdinand = A({ Front = { 200, 10 }, Driver = { 200, 10 }, Lower = { 100, 35 }, Side = { 80, 0 }, SideLow = { 60, 0, Weak = true }, Rear = { 80, 0 }, Top = 30, DriverSide = -1 },
	         { Front = { 200, 25 }, Mantlet = { 125, 0 }, Side = { 80, 30 }, Rear = { 80, 0 }, Roof = 30 }),
	Jagdtiger = A({ Front = { 150, 50 }, Driver = { 150, 50 }, Lower = { 100, 50 }, Side = { 80, 25 }, SideLow = { 80, 0 }, Rear = { 80, 30 }, Top = 40, DriverSide = -1 },
	         { Front = { 250, 15 }, Mantlet = { 250, 0 }, Side = { 80, 25 }, Rear = { 80, 5 }, Roof = 40 }),
	Sturmtiger = A({ Front = { 100, 10 }, Driver = { 150, 45 }, Lower = { 100, 24 }, Side = { 80, 0 }, SideLow = { 60, 0, Weak = true }, Rear = { 80, 8 }, Top = 25, DriverSide = -1 },
	         { Front = { 150, 45 }, Mantlet = { 150, 0 }, Side = { 80, 20 }, Rear = { 80, 10 }, Roof = 40 }),
	M18 = A({ Front = { 13, 38 }, Driver = { 13, 38 }, Lower = { 13, 55 }, Side = { 13, 23 }, Rear = { 13, 13 }, Top = 8, DriverSide = -1 },
	         { Front = { 25, 23 }, Mantlet = { 19, 0 }, Side = { 13, 20 }, Rear = { 13, 20 }, Roof = 0 }),
	Jumbo = A({ Front = { 100, 47 }, Driver = { 100, 47 }, Lower = { 108, 45 }, Side = { 76, 0 }, Rear = { 38, 0 }, Top = 19, DriverSide = -1 },
	         { Front = { 150, 0 }, Mantlet = { 177, 0 }, Side = { 152, 0 }, Rear = { 152, 0 }, Roof = 25 }),
	M26 = A({ Front = { 102, 46 }, Driver = { 102, 46 }, Lower = { 76, 53 }, Side = { 76, 0 }, SideLow = { 51, 0, Weak = true }, Rear = { 51, 10 }, Top = 22, DriverSide = -1 },
	         { Front = { 102, 0 }, Mantlet = { 114, 0 }, Side = { 76, 0 }, Rear = { 76, 0 }, Roof = 25 }),
	T26E4 = A({ Front = { 140, 46 }, Driver = { 140, 46 }, Lower = { 76, 53 }, Side = { 76, 0 }, SideLow = { 51, 0, Weak = true }, Rear = { 51, 10 }, Top = 22, DriverSide = -1 },
	         { Front = { 140, 0 }, Mantlet = { 190, 0 }, Side = { 76, 0 }, Rear = { 76, 0 }, Roof = 25 }),
	-- IS-1 (IS-85): the early IS hull with the stepped nose - 120 mm upper plate, the flat 60 mm driver's step, 100 mm lower;
	-- the cast 100 mm turret it shared with the KV-85
	IS1 = A({ Front = { 120, 30 }, Glacis = { 60, 72 }, Driver = { 120, 30 }, Lower = { 100, 30 }, Side = { 90, 15 }, Rear = { 60, 49 }, Top = 30, DriverSide = -1 },
	         { Front = { 100, 25 }, Mantlet = { 100, 0 }, Side = { 100, 20 }, Rear = { 100, 30 }, Roof = 30 }),
	IS2 = A({ Front = { 120, 60 }, Driver = { 120, 60 }, Lower = { 100, 30 }, Side = { 90, 15 }, Rear = { 60, 49 }, Top = 30, DriverSide = -1 },
	         { Front = { 100, 25 }, Mantlet = { 100, 0 }, Side = { 90, 20 }, Rear = { 90, 30 }, Roof = 30 }),
	-- Spring Awakening, 1945
	PzIVH = A({ Front = { 80, 12 }, Driver = { 80, 10, Weak = true }, Lower = { 80, 14 }, Side = { 30, 0 }, Rear = { 20, 10 }, Top = 16, DriverSide = -1 },
	         { Front = { 50, 10 }, Mantlet = { 50, 0 }, Side = { 30, 25 }, Rear = { 30, 15 }, Roof = 16 }),
	JgPzIV = A({ Front = { 60, 50 }, Driver = { 60, 50 }, Lower = { 50, 55 }, Side = { 40, 30 }, Rear = { 20, 0 }, Top = 20, DriverSide = -1 },
	         { Front = { 60, 50 }, Mantlet = { 80, 0 }, Side = { 40, 30 }, Rear = { 20, 0 }, Roof = 20 }),
	PzIV70 = A({ Front = { 80, 50 }, Driver = { 80, 50 }, Lower = { 50, 55 }, Side = { 40, 30 }, Rear = { 20, 0 }, Top = 20, DriverSide = -1 },
	         { Front = { 80, 50 }, Mantlet = { 80, 0 }, Side = { 40, 30 }, Rear = { 20, 0 }, Roof = 20 }),
	Hetzer = A({ Front = { 60, 60 }, Driver = { 60, 60 }, Lower = { 60, 40 }, Side = { 20, 40 }, Rear = { 8, 15 }, Top = 10, DriverSide = -1 },
	         { Front = { 60, 60 }, Mantlet = { 60, 0 }, Side = { 20, 40 }, Rear = { 8, 15 }, Roof = 10 }),
	TuranII = A({ Front = { 60, 20 }, Driver = { 60, 10, Weak = true }, Lower = { 60, 20 }, Side = { 25, 0 }, Rear = { 25, 0 }, Top = 25, DriverSide = -1 },
	         { Front = { 60, 10 }, Mantlet = { 60, 0 }, Side = { 25, 10 }, Rear = { 25, 10 }, Roof = 25 }),
	ZrinyiII = A({ Front = { 75, 20 }, Driver = { 75, 20, Weak = true }, Lower = { 75, 20 }, Side = { 25, 0 }, Rear = { 25, 0 }, Top = 13, DriverSide = -1 },
	         { Front = { 75, 20 }, Mantlet = { 75, 0 }, Side = { 25, 10 }, Rear = { 25, 0 }, Roof = 13 }),
	SU76M = A({ Front = { 25, 60 }, Driver = { 25, 60 }, Lower = { 35, 30 }, Side = { 15, 0 }, Rear = { 15, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 25, 25 }, Mantlet = { 10, 0 }, Side = { 10, 0 }, Rear = { 0, 0 }, Roof = 0 }),
	-- ISU-152: IS hull, 90 mm casemate front, 100 mm round mantlet; the casemate front is the weak spot
	-- next to the mantlet (75 mm cheek plates)
	ISU152 = A({ Front = { 90, 30 }, Glacis = { 60, 72 }, Driver = { 90, 30 }, Lower = { 90, 30 }, Side = { 90, 0 }, Rear = { 60, 40 }, Top = 30, DriverSide = -1 },
	         { Front = { 75, 30, Weak = true }, Mantlet = { 100, 0 }, Side = { 75, 15 }, Rear = { 60, 0 }, Roof = 30 }),
	-- Sturmpanzer I Bison: Panzer I hull (13 mm) under a 10 mm open box round the gun
	Bison = A({ Front = { 13, 20 }, Driver = { 13, 20, Weak = true }, Lower = { 13, 25 }, Side = { 13, 0 }, Rear = { 13, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 10, 0 }, Mantlet = { 10, 0 }, Side = { 10, 0 }, Rear = { 0, 0 }, Roof = 0 }),
	Wespe = A({ Front = { 20, 30 }, Driver = { 20, 20, Weak = true }, Lower = { 30, 20 }, Side = { 15, 0 }, Rear = { 8, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 10, 0 }, Mantlet = { 10, 0 }, Side = { 0, 0 }, Rear = { 0, 0 }, Roof = 0 }),
	Maultier = A({ Front = { 8, 35 }, Driver = { 8, 30, Weak = true }, Lower = { 8, 30 }, Side = { 8, 0 }, Rear = { 8, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 6, 0 }, Mantlet = { 6, 0 }, Side = { 6, 0 }, Rear = { 6, 0 }, Roof = 0 }),
	Lorry = A({ Front = { 4, 0 }, Driver = { 3, 0, Weak = true }, Lower = { 4, 0 }, Side = { 3, 0 }, Rear = { 3, 0 }, Top = 0, DriverSide = -1 },
	         { Front = { 3, 0 }, Mantlet = { 3, 0 }, Side = { 3, 0 }, Rear = { 3, 0 }, Roof = 0 }),
	HoNi = A({ Front = { 25, 20 }, Driver = { 25, 10, Weak = true }, Lower = { 25, 20 }, Side = { 12, 0 }, Rear = { 12, 0 }, Top = 0, DriverSide = 1 },
	         { Front = { 12, 0 }, Mantlet = { 12, 0 }, Side = { 0, 0 }, Rear = { 0, 0 }, Roof = 0 }),
	-- Type 4 Ho-Ro: the Chi-Ha hull (25 mm front) under a tall 25 mm shield, open at the top and back
	HoRo = A({ Front = { 25, 20 }, Driver = { 25, 10, Weak = true }, Lower = { 25, 20 }, Side = { 12, 0 }, Rear = { 12, 0 }, Top = 0, DriverSide = 1 },
	         { Front = { 25, 0 }, Mantlet = { 25, 0 }, Side = { 12, 0 }, Rear = { 0, 0 }, Roof = 0 }),
}

-- ---------------- vehicles ----------------
-- Secondary: extra weapons with their own sight and traverse. Kind "MGTurret" = a sub-turret in the model
-- (Secondary.<Mount>); Kind "Crew" = a mini soldier added at Pos (fraction of hull: x, y, z; z -1 = front)
-- firing a rifle/MG. Arc = centre bearing and half-width (deg, 0 = ahead, + = left).
C.Tanks = {
	-- Soviet
	T26  = { Name = "T-26", Short = "T-26", Faction = "USSR", Type = "Light", Template = "T26_Small", Rarity = "Common",
		Health = 75, Speed = 10.5, Traverse = 32, Gun = "K20_45", Armour = "T26", Year = 1933,
		Blurb = "Interwar light tank with a 45 mm gun. 15 mm of armour — the flat driver's plate is its weak spot." },
	BT5  = { Name = "BT-5", Short = "BT-5", Faction = "USSR", Type = "Light", Template = "BT5_Small", Rarity = "Common",
		Health = 70, Speed = 16.5, Traverse = 34, Gun = "K20_45", Armour = "BT5", Year = 1933,
		Blurb = "Christie-suspension fast tank: 52 km/h on its tracks and the same 45 mm gun as the T-26. 13 mm of armour stops rifle bullets and little else." },
	BT7  = { Name = "BT-7", Short = "BT-7", Faction = "USSR", Type = "Light", Template = "BT7_Small", Rarity = "Uncommon",
		Health = 72, Speed = 17, Traverse = 34, Gun = "K20_45", Armour = "BT7", Year = 1935,
		Blurb = "The improved BT: welded 20 mm nose, sloped conical turret and a stronger engine. The fastest tank on the Leningrad front." },
	T60  = { Name = "T-60", Short = "T-60", Faction = "USSR", Type = "Light", Template = "T60_Small", Rarity = "Common",
		Health = 65, Speed = 13.5, Traverse = 36, Gun = "TNSh20", Armour = "T60", Year = 1941,
		Blurb = "Tiny, fast scout with a 20 mm autocannon — shreds infantry and light tanks, barely dents mediums." },
	T28  = { Name = "T-28", Short = "T-28", Faction = "USSR", Type = "Medium", Template = "T28_Small", Rarity = "Rare",
		Health = 115, Speed = 11, Traverse = 22, Gun = "L10", Armour = "T28", Year = 1933,
		Secondary = { { Kind = "MGTurret", Mount = "MG1", Arc = { 55, 110 }, Weapon = "DT" }, { Kind = "MGTurret", Mount = "MG2", Arc = { -55, 110 }, Weapon = "DT" } },
		Blurb = "Three-turreted medium tank: short 76 mm main gun plus two machine-gun turrets that pick their own targets." },
	-- the T-35 land battleship: five turrets — 76 mm main, two 45 mm (front right, rear left) and two MG turrets
	T35  = { Name = "T-35", Short = "T-35", Faction = "USSR", Type = "Heavy", Template = "T35_Small", Rarity = "Unique",
		Health = 165, Speed = 6.5, Traverse = 18, Gun = "KT28", Armour = "T35", Year = 1933,
		Secondary = {
			-- arcs measured against the hull and the other turrets' swept bodies (and kept clear of each other's
			-- barrels); Rest = the way each turret faces as modelled (the rear pair face aft)
			{ Kind = "MGTurret", Mount = "T45F", Arc = { -47.5, 82.5 }, Weapon = "K20_45" },
			{ Kind = "MGTurret", Mount = "T45R", Rest = 180, Arc = { 132.5, 82.5 }, Weapon = "K20_45" },
			{ Kind = "MGTurret", Mount = "MGF", Arc = { 62.5, 62.5 }, Weapon = "DT" },
			{ Kind = "MGTurret", Mount = "MGR", Rest = 180, Arc = { -77.5, 27.5 }, Weapon = "DT" },
		},
		-- the main gun can't depress over the sub-turrets: { from, to bearing (deg, + = left), lowest pitch }
		PitchFloor = { { -48, 18, 0 }, { 102, 208, 0 }, { -95, -65, -3 }, { 55, 85, -4 } },
		Blurb = "Five turrets, eleven crew and 50 tonnes: a short 76 mm main gun, two 45 mm turrets and two MG turrets all fighting at once. Thin armour, painfully slow — the last of them were lost around Moscow in 1941." },
	KV1  = { Name = "KV-1 (L-11)", Short = "KV-1", Faction = "USSR", Type = "Heavy", Template = "KV1L11_Small", Rarity = "Rare",
		Health = 160, Speed = 9.5, Traverse = 20, Gun = "L11", Armour = "KV1", Year = 1940,
		Blurb = "The first production KV-1 with the short 76 mm L-11. 75 mm of armour all round — 1941 German guns bounce off it. Slow." },
	KV1Z = { Name = "KV-1 (ZiS-5)", Short = "KV-1 ZiS-5", Faction = "USSR", Type = "Heavy", Template = "KV1_Small", Rarity = "Legendary",
		Health = 170, Speed = 9, Traverse = 20, Gun = "ZiS5", Armour = "KV1Z", Year = 1941,
		Blurb = "Late-1941 KV-1: the long ZiS-5, a 90 mm cast turret and 25 mm extra plate on the nose. Held the Leningrad line." },
	-- the SMK: two turrets stacked fore and aft, the main 76 mm on top, a 45 mm turret in front and below
	SMK  = { Name = "SMK", Short = "SMK", Faction = "USSR", Type = "Heavy", Template = "SMK_Small", Rarity = "Unique",
		Health = 190, Speed = 9, Traverse = 16, Gun = "L11", Armour = "SMK", Year = 1939,
		Secondary = { { Kind = "MGTurret", Mount = "T45", Arc = { 0, 135 }, Weapon = "K20_45" } },
		Blurb = "One-off 55-tonne twin-turret heavy tank, tried on the Mannerheim Line in 1939. A 76 mm L-11 up top and a 45 mm turret in front that picks its own targets." },
	KV2  = { Name = "KV-2", Short = "KV-2", Faction = "USSR", Type = "Heavy", Template = "KV2_Small", Rarity = "Legendary",
		Health = 175, Speed = 8, Traverse = 12, Gun = "M10T", Armour = "KV2", Year = 1940,
		Blurb = "152 mm howitzer on a KV hull. One shell brings a building down — then a very long reload." },
	-- British lend-lease, in Soviet service from November 1941 (Moscow)
	Valentine = { Name = "Valentine (lend-lease)", Short = "Valentine", Faction = "USSR", Type = "Medium", Template = "Valentine_Small", Rarity = "Uncommon",
		Health = 100, Speed = 8.5, Traverse = 24, Gun = "QF2pdr", Armour = "Valentine", Year = 1941,
		Blurb = "British infantry tank shipped to Murmansk and Arkhangelsk - the USSR took the Mk II, III, IV, V, VII, IX and X. This is the 1941 2-pounder version: 60 mm of riveted plate and solid shot only, no HE. Soviet crews rated it reliable and hard to knock out." },
	MatildaII = { Name = "Matilda II (lend-lease)", Short = "Matilda II", Faction = "USSR", Type = "Medium", Template = "MatildaII_Small", Rarity = "Rare",
		Health = 125, Speed = 7.5, Traverse = 18, Gun = "QF2pdr", Armour = "MatildaII", Year = 1941,
		Blurb = "The 'Queen of the Desert' in Russian snow: 78 mm of cast armour that 1941 German 37 and 50 mm guns can't get through from the front. Very slow, and its 2-pounder fires solid shot only." },
	-- US
	M2A4 = { Name = "M2A4", Short = "M2A4", Faction = "US", Type = "Light", Template = "M2A4_Small", Rarity = "Common",
		Health = 75, Speed = 14, Traverse = 34, Gun = "M5_37", Armour = "M2A4", Year = 1940,
		-- the .30 cal on the turret-roof pintle: turns with the turret and picks its own targets all round
		Secondary = { { Kind = "MGTurret", Mount = "MG1", OnTurret = true, Arc = { 0, 180 }, Weapon = "M1919" } },
		Blurb = "The US Marines' light tank on Guadalcanal. Quick-firing 37 mm, thin riveted armour." },
	M3Stuart = { Name = "M3 Stuart", Short = "M3", Faction = "US", Type = "Light", Template = "M3Stuart_Small", Rarity = "Uncommon",
		Health = 80, Speed = 15, Traverse = 34, Gun = "M6_37", Armour = "M3Stuart", Year = 1941,
		-- the .30 cal on the turret pintle: swivels on its post, covering the front and both flanks
		Secondary = { { Kind = "MGTurret", Mount = "MG1", OnTurret = true, Rest = 164, Arc = { 20, 100 }, Weapon = "M1919" } },
		Blurb = "Fast, reliable 'Honey'. 38 mm front plate and a hard-hitting 37 mm M6." },
	LVT  = { Name = "LVT(A)-1", Short = "LVT(A)-1", Faction = "US", Type = "Light", Template = "LVT_Small", Rarity = "Rare",
		Health = 85, Speed = 11, Traverse = 30, Gun = "M6_37", Armour = "LVT", Year = 1943,
		-- the two rear ring hatches: a gunner stands in each with the model's own .30 cal (guns face aft at rest)
		Secondary = { { Kind = "MGTurret", Mount = "MG1", Gunner = true, Rest = 180, Arc = { 125, 95 }, Weapon = "M1919" }, { Kind = "MGTurret", Mount = "MG2", Gunner = true, Rest = 180, Arc = { -125, 95 }, Weapon = "M1919" } },
		Blurb = "Armoured amphibian: a Stuart turret on an amtrac, with two .30 cal gunners in the rear ring mounts." },
	M4S  = { Name = "M4 Sherman", Short = "M4", Faction = "US", Type = "Medium", Template = "M4S_Small", Rarity = "Uncommon",
		Health = 120, Speed = 12.5, Traverse = 30, Gun = "M3_75", Armour = "M4", Year = 1942,
		Blurb = "Sloped 51 mm glacis and a dual-purpose 75 mm. The Allies' workhorse." },
	M3Lee = { Name = "M3 Lee", Short = "Lee", Faction = "US", Type = "Medium", Template = "M3Lee_Small", Rarity = "Common",
		Health = 115, Speed = 12, Traverse = 18, Gun = "M2_75", Armour = "M3Lee", Year = 1941, Casemate = 15,
		-- the top turret's 37 mm (all-round, its own gunner) and the .30 cal in the commander's cupola
		Secondary = { { Kind = "MGTurret", Mount = "T37", Arc = { 0, 180 }, Weapon = "M6_37" }, { Kind = "MGTurret", Mount = "MGc", Arc = { 0, 180 }, Weapon = "M1919" } },
		Blurb = "Tall, riveted and odd: a 75 mm in the hull sponson that only swings 15° - the hull turns to aim." },
	M4A1 = { Name = "M4A1 Sherman", Short = "M4A1", Faction = "US", Type = "Medium", Template = "M4A1_Small", Rarity = "Uncommon",
		Health = 120, Speed = 12.5, Traverse = 30, Gun = "M3_75", Armour = "M4A1", Year = 1942,
		Blurb = "The first Sherman into battle: a cast, rounded hull and the dual-purpose 75 mm." },
	-- the Duplex Drive Sherman (Tools.DDBuilder on M4A1_Small): a folding canvas screen and two propellers
	M4A1DD = { Name = "M4A1 Sherman DD", Short = "Sherman DD", Faction = "US", Type = "Medium", Template = "M4A1DD_Small", Rarity = "Epic",
		Health = 118, Speed = 12, Traverse = 30, Gun = "M3_75", Armour = "M4A1", Year = 1944,
		Blurb = "A Sherman that swims: a folding canvas screen and two propellers made it a boat for the run in to the beach. Off Omaha most were launched too far out and sank in the swell - the few that got ashore were the only armour the first wave had." },
	M4A2 = { Name = "M4A2 Sherman", Short = "M4A2", Faction = "US", Type = "Medium", Template = "M4A2_Small", Rarity = "Uncommon",
		Health = 128, Speed = 13, Traverse = 30, Gun = "M3_75", Armour = "M4", Year = 1942,
		Blurb = "Twin diesel Sherman: welded 51 mm glacis, more torque, harder to set alight." },
	M10  = { Name = "M10 Wolverine", Short = "M10", Faction = "US", Type = "TD", Template = "M10_Small", Rarity = "Uncommon",
		Health = 105, Speed = 13, Traverse = 9, Gun = "M7_76", Armour = "M10", Year = 1942, OpenTop = true,
		Blurb = "A 3-inch gun on a Sherman chassis in an open turret: punches through a Panzer IV front at range, slow to traverse." },
	M7   = { Name = "M7 Priest", Short = "Priest", Faction = "US", Type = "Artillery", Template = "M7_Small", Rarity = "Rare",
		Health = 95, Speed = 12, Traverse = 14, Gun = "M2A1_105", Armour = "M7", Year = 1942, Casemate = 22, OpenTop = true,
		Blurb = "Self-propelled artillery: a 105 mm howitzer that drops shells on anything your platoon spots, up to 250 studs away. Stays back from the line." },
	M3GMC = { Name = "M3 GMC", Short = "M3 GMC", Faction = "US", Type = "TD", Template = "M3GMC_Small", Rarity = "Rare",
		Health = 80, Speed = 15, Traverse = 18, Gun = "M1897", Armour = "M3GMC", Year = 1941, Casemate = 19, OpenTop = true,
		Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.42, 0.4, 0.55), Arc = { 0, 0 } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.42, 0.4, 0.72), Arc = { 0, 0 } } },
		Blurb = "A 75 mm field gun on a half-track: kills anything it sees, but open-topped and paper-thin." },
	-- German player tanks (issued on the Paris and Stalingrad fronts)
	PzIIIE = { Name = "Panzer III E", Short = "Pz.III E", Faction = "Germany", Type = "Medium", Template = "PzIIIE_Small", Rarity = "Issue",
		Health = 100, Speed = 13, Traverse = 28, Gun = "KwK36_37", Armour = "PzIIIE", Year = 1939 },
	PzIIIL = { Name = "Panzer III L", Short = "Pz.III L", Faction = "Germany", Type = "Medium", Template = "PzIIIL_Small", Rarity = "Issue",
		Health = 110, Speed = 12.5, Traverse = 28, Gun = "KwK39_50", Armour = "PzIIIL", Year = 1942 },
	-- enemy-only armour
	-- the T-34/76 by production year (Gates of Hell models): what changed is the gun, the turret and the armour
	T34_1940 = { Name = "T-34 Model 1940", Short = "T-34 (1940)", Faction = "USSR", Type = "Medium", Template = "T34_1940_Small", Rarity = "Enemy",
		Health = 105, Speed = 13.5, Traverse = 24, Gun = "L11", Armour = "T34", Year = 1940,
		Blurb = "The first production T-34: the short L-11 gun with its recoil cylinder over the barrel, a cramped welded turret with one huge hatch, and sloped armour that shrugged off every German tank gun of 1941." },
	T34  = { Name = "T-34 Model 1941", Short = "T-34 (1941)", Faction = "USSR", Type = "Medium", Template = "T34_Small", Rarity = "Enemy",
		Health = 110, Speed = 13, Traverse = 26, Gun = "F34", Armour = "T34", Year = 1941,
		Blurb = "The longer 76 mm F-34 gun gave the T-34 the punch to go with its armour - the tank that shocked the Wehrmacht outside Moscow." },
	T34_1942 = { Name = "T-34 Model 1942", Short = "T-34 (1942)", Faction = "USSR", Type = "Medium", Template = "T34_1942_Small", Rarity = "Enemy",
		Health = 116, Speed = 12.5, Traverse = 26, Gun = "F34", Armour = "T34", Year = 1942,
		Blurb = "Built in a hurry for Stalingrad: a cast turret, thicker plates and spare fuel drums on the sides. Simpler, tougher, and made in the thousands." },
	T34_1943 = { Name = "T-34 Model 1943", Short = "T-34 (1943)", Faction = "USSR", Type = "Medium", Template = "T34_1943_Small", Rarity = "Enemy",
		Health = 122, Speed = 13, Traverse = 28, Gun = "F34", Armour = "T34", Year = 1943,
		Blurb = "The hexagonal 'nut' turret with two hatches - roomier, better armoured and quicker to work. The T-34 of Kursk." },
	-- towed anti-tank guns: dug in, gun traverses a few degrees, the crew drag the trail round for bigger turns
	Pak38 = { Name = "5 cm PaK 38", Short = "PaK 38", Faction = "Germany", Type = "AT", Template = "Pak38_Small", Rarity = "Enemy",
		Health = 34, Speed = 0, Traverse = 20, Gun = "Pak38", Armour = "ATGun", Year = 1941, Casemate = 30, Static = true,
		Blurb = "Towed 50 mm anti-tank gun behind a spaced shield. Low and hard to spot - HE and machine guns finish the crew.", Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.55, 0.05, 0.25), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(86, 92, 84), Legs = Color3.fromRGB(80, 84, 78), Helmet = Color3.fromRGB(70, 76, 72) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.5, 0.05, 0.45), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(86, 92, 84), Legs = Color3.fromRGB(80, 84, 78), Helmet = Color3.fromRGB(70, 76, 72) } } } },
	Pak40 = { Name = "7.5 cm PaK 40", Short = "PaK 40", Faction = "Germany", Type = "AT", Template = "Pak40_Small", Rarity = "Enemy",
		Health = 40, Speed = 0, Traverse = 18, Gun = "Pak40", Armour = "ATGun", Year = 1942, Casemate = 30, Static = true,
		Blurb = "The standard German 75 mm anti-tank gun from 1942: kills a Sherman frontally at combat range.", Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.55, 0.05, 0.25), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(86, 92, 84), Legs = Color3.fromRGB(80, 84, 78), Helmet = Color3.fromRGB(70, 76, 72) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.5, 0.05, 0.45), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(86, 92, 84), Legs = Color3.fromRGB(80, 84, 78), Helmet = Color3.fromRGB(70, 76, 72) } } } },
	-- the 88: an anti-aircraft gun that became the most feared anti-tank gun of the war. Full 360-degree
	-- traverse on its cruciform mount, but tall and slow to hide - and the crew stand in the open
	Flak88 = { Name = "8.8 cm Flak 36", Short = "Flak 88", Faction = "Germany", Type = "AT", Template = "Flak88_Small", Rarity = "Enemy",
		Health = 55, Speed = 0, Traverse = 14, Gun = "Flak36_88", Armour = "ATGun", Year = 1936, Casemate = 180, Static = true,
		Blurb = "The 'Acht-Acht': an anti-aircraft gun turned tank killer. It can knock out any Allied tank from far beyond the range it can be seen at - but it's tall, and its crew stand in the open." },
	Type1AT = { Name = "Type 1 47 mm AT gun", Short = "Type 1", Faction = "Japan", Type = "AT", Template = "Type1AT_Small", Rarity = "Enemy",
		Health = 30, Speed = 0, Traverse = 22, Gun = "Type1_47", Armour = "ATGun", Year = 1942, Casemate = 30, Static = true,
		Blurb = "Japan's best anti-tank gun of the war, dug into jungle cover.", Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.55, 0.05, 0.25), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(128, 116, 72), Legs = Color3.fromRGB(120, 108, 70), Helmet = Color3.fromRGB(104, 98, 64) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.5, 0.05, 0.45), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(128, 116, 72), Legs = Color3.fromRGB(120, 108, 70), Helmet = Color3.fromRGB(104, 98, 64) } } } },
	-- (its two crew stand between the trail legs, gunner left of the breech, loader behind on the right: both stood
	--  across a trail leg until 16 Dec 2026 - measured in Play, 0.2-stud legs at knee height)
	ZiS3 = { Name = "76 mm ZiS-3", Short = "ZiS-3", Faction = "USSR", Type = "AT", Template = "ZiS3_Small", Rarity = "Enemy",
		Health = 40, Speed = 0, Traverse = 20, Gun = "ZiS3_76", Armour = "ATGun", Year = 1942, Casemate = 30, Static = true,
		Blurb = "Soviet divisional gun used as an anti-tank gun: a tough, simple 76 mm.", Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.02, 0.05, 0.4), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(120, 112, 76), Legs = Color3.fromRGB(96, 92, 66), Helmet = Color3.fromRGB(70, 86, 56) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.04, 0.05, 0.62), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(120, 112, 76), Legs = Color3.fromRGB(96, 92, 66), Helmet = Color3.fromRGB(70, 86, 56) } } } },
	M1AT57 = { Name = "57 mm Gun M1", Short = "57mm M1", Faction = "US", Type = "AT", Template = "M1AT57_Small", Rarity = "Enemy",
		Health = 38, Speed = 0, Traverse = 20, Gun = "M1_57", Armour = "ATGun", Year = 1943, Casemate = 30, Static = true,
		Blurb = "The US copy of the British 6-pounder: a light, hard-hitting 57 mm anti-tank gun.", Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.55, 0.05, 0.25), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(104, 100, 72), Legs = Color3.fromRGB(110, 98, 74), Helmet = Color3.fromRGB(84, 92, 62) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.5, 0.05, 0.45), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(104, 100, 72), Legs = Color3.fromRGB(110, 98, 74), Helmet = Color3.fromRGB(84, 92, 62) } } } },
	PzII = { Name = "Panzer II F", Short = "Pz.II", Faction = "Germany", Type = "Light", Template = "PzII_Small", Rarity = "Enemy",
		Health = 70, Speed = 14, Traverse = 30, Gun = "KwK30", Armour = "PzII", Year = 1941 },
	PzIV = { Name = "Panzer IV F1", Short = "Pz.IV", Faction = "Germany", Type = "Medium", Template = "PzIV_Small", Rarity = "Enemy",
		Health = 110, Speed = 12, Traverse = 26, Gun = "KwK37_75", Armour = "PzIV", Year = 1941 },
	-- the Panzer II and IV as they fought in France, 1940
	PzIIC = { Name = "Panzer II C", Short = "Pz.II C", Faction = "Germany", Type = "Light", Template = "PzIIC_Small", Rarity = "Common",
		Health = 60, Speed = 14, Traverse = 30, Gun = "KwK30", Armour = "PzIIC", Year = 1938,
		Blurb = "The Panzer II of the French campaign: a rounded nose, 14.5 mm of armour and a quick 20 mm autocannon. Fast enough to scout - too thin to stand and fight." },
	PzI = { Name = "Panzer I Ausf. B", Short = "Pz.I B", Faction = "Germany", Type = "Light", Template = "PzI_Small", Rarity = "Common",
		Health = 50, Speed = 14, Traverse = 36, Gun = "MG13x2", Armour = "PzI", Year = 1936,
		Blurb = "A training tank that went to war: two men, two machine guns and 13 mm of armour. Over 500 still crossed into France in May 1940 - quick and useful against infantry, helpless against anything with a gun." },
	PzIVC = { Name = "Panzer IV C", Short = "Pz.IV C", Faction = "Germany", Type = "Medium", Template = "PzIVC_Small", Rarity = "Epic",
		Health = 100, Speed = 12, Traverse = 26, Gun = "KwK37_75", Armour = "PzIVC", Year = 1939,
		Blurb = "The 1939 Panzer IV: the short 75 for knocking out guns and bunkers, 30 mm of armour. Few were built, and they were the heavy punch of the panzer divisions in France." },
	StuG = { Name = "StuG III B", Short = "StuG", Faction = "Germany", Type = "SPG", Template = "StuG_Small", Rarity = "Enemy",
		Health = 105, Speed = 12, Traverse = 18, Gun = "StuK37", Armour = "StuG", Year = 1940, Casemate = 12 },
	Tiger = { Name = "Tiger I (H1)", Short = "Tiger H1", Faction = "Germany", Type = "Heavy", Template = "TigerH_Small", Rarity = "Legendary",
		Health = 180, Speed = 9, Traverse = 12, Gun = "KwK36_88", Armour = "Tiger", Year = 1942,
		Blurb = "The first Tigers, 1942: 100 mm of flat armour and the 88. Slow, thirsty, nearly unstoppable from the front." },
	TigerE = { Name = "Tiger I (E)", Short = "Tiger E", Faction = "Germany", Type = "Heavy", Template = "TigerE_Small", Rarity = "Enemy",
		Health = 185, Speed = 9, Traverse = 12, Gun = "KwK36_88", Armour = "Tiger", Year = 1943 },
	-- Stalingrad crate, 1942-43
	PzIIIJ1 = { Name = "Panzer III J1", Short = "Pz.III J1", Faction = "Germany", Type = "Medium", Template = "PzIIIJ1_Small", Rarity = "Common",
		Health = 105, Speed = 13, Traverse = 28, Gun = "KwK39_50", Armour = "PzIIIJ1", Year = 1942,
		Blurb = "The long 50 mm L/60 in the old Pz.III turret: quick, handy, and finally able to hurt a T-34 from the side." },
	PzIIIM = { Name = "Panzer III M", Short = "Pz.III M", Faction = "Germany", Type = "Medium", Template = "PzIIIM_Small", Rarity = "Rare",
		Health = 112, Speed = 12.5, Traverse = 28, Gun = "KwK39_50", Armour = "PzIIIM", Year = 1942,
		Blurb = "Spaced plate up front and skirts down the sides: the toughest of the 50 mm Pz.IIIs." },
	PzIIIN = { Name = "Panzer III N", Short = "Pz.III N", Faction = "Germany", Type = "Medium", Template = "PzIIIN_Small", Rarity = "Uncommon",
		Health = 115, Speed = 12.5, Traverse = 28, Gun = "KwK37_75N", Armour = "PzIIIM", Year = 1942,
		Blurb = "Close-support Pz.III with the short 75: devastating HE on infantry, and hollow-charge rounds that punch the same at any range." },
	PzIVF2 = { Name = "Panzer IV F2", Short = "Pz.IV F2", Faction = "Germany", Type = "Medium", Template = "PzIVF2_Small", Rarity = "Epic",
		Health = 115, Speed = 12, Traverse = 24, Gun = "KwK40_43", Armour = "PzIVF2", Year = 1942,
		Blurb = "The 'Mark IV Special': the long 75 turned the Pz.IV into a tank-killer overnight." },
	PzIVG = { Name = "Panzer IV G", Short = "Pz.IV G", Faction = "Germany", Type = "Medium", Template = "PzIVG_Small", Rarity = "Rare",
		Health = 120, Speed = 11.5, Traverse = 24, Gun = "KwK40_48", Armour = "PzIVG", Year = 1942,
		Blurb = "80 mm on the nose and the L/48: built from spring 1942, the workhorse that carried the German panzer arm from Stalingrad into 1943." },
	StuGF = { Name = "StuG III F", Short = "StuG F", Faction = "Germany", Type = "SPG", Template = "StuGF_Small", Rarity = "Rare",
		Health = 110, Speed = 12, Traverse = 18, Gun = "StuK40_43", Armour = "StuGF", Year = 1942, Casemate = 12,
		Blurb = "Low, thick-fronted and armed with the long 75: an ambusher's tank. Hard to spot, quick to the first shot." },
	-- the Sturm-Infanteriegeschuetz 33B: 24 built in 1942 for the street fighting in Stalingrad (Tools.StuIGBuilder)
	StuIG33B = { Name = "Sturm-Infanteriegeschuetz 33B", Short = "StuIG 33B", Faction = "Germany", Type = "SPG", Template = "StuIG33B_Small", Rarity = "Unique",
		Health = 115, Speed = 11, Traverse = 16, Gun = "sIG33", Armour = "StuIG33B", Year = 1942, Casemate = 3,
		Blurb = "A 15 cm infantry gun in a tall armoured box on a StuG III: built to blast Stalingrad's buildings apart at point-blank range. The gun only swings 3 degrees each way - the hull turns to aim. Lobs HE onto anything the platoon spots when nothing is in its own sights." },
	StuGG = { Name = "StuG III G", Short = "StuG G", Faction = "Germany", Type = "SPG", Template = "StuGG_Small", Rarity = "Uncommon",
		Health = 115, Speed = 11.5, Traverse = 18, Gun = "StuK40_48", Armour = "StuGG", Year = 1943, Casemate = 10,
		Blurb = "The definitive StuG: wider superstructure, L/48 gun, 80 mm front. The most numerous German AFV of the war." },
	-- an assault howitzer, not artillery: it rolls up with the platoon and fires straight at what it sees,
	-- and only lobs HE (StuH42_105.Indirect) when nothing is in its own sights (TankCombat: dual-role)
	StuH42 = { Name = "StuH 42", Short = "StuH 42", Faction = "Germany", Type = "SPG", Template = "StuH42_Small", Rarity = "Rare",
		Health = 115, Speed = 11.5, Traverse = 18, Gun = "StuH42_105", Armour = "StuGG", Year = 1943, Casemate = 12,
		Blurb = "An assault howitzer: a StuG III G with a 10.5 cm gun. It advances with the tanks and fires HEAT and HE straight at what it sees, and lobs HE up to 180 studs onto anything your platoon spots when nothing is in its own sights." },
	-- EXOTIC: the single SU-100Y prototype (1940) - built on the failed T-100 heavy tank, tried against the
	-- Finnish Mannerheim Line, then sent out to defend Moscow in 1941. Moscow crate.
	SU100Y = { Name = "SU-100Y", Short = "SU-100Y", Faction = "USSR", Type = "TD", Template = "SU100Y_Small", Rarity = "Exotic",
		Health = 225, Speed = 7.5, Traverse = 10, Gun = "B13", Armour = "SU100Y", Year = 1940, Casemate = 6,
		Blurb = "The only one ever built: a 130 mm naval gun in a box on the 64-tonne T-100 hull. Built to smash Finnish bunkers in 1940, it fought in the defence of Moscow in 1941. Kills anything the Germans have from any angle - if it can turn to face it." },
	-- Soviet self-propelled guns (Kursk crate)
	-- dual role: rolls out with the platoon and fights as a tank destroyer; with nothing in its own sights it
	-- lobs HE onto whatever the platoon has spotted (TankCombat: dual-role indirect fire)
	SU76M = { Name = "SU-76M", Short = "SU-76M", Faction = "USSR", Type = "TD", Template = "SU76M_Small", Rarity = "Uncommon",
		Health = 75, Speed = 13, Traverse = 18, Gun = "ZiS3Sh", Armour = "SU76M", Year = 1943, Casemate = 15, OpenTop = true,
		Blurb = "Tank destroyer and light artillery in one: the ZiS-3 field gun on a stretched T-70 chassis. It advances with your platoon and hits like a T-34; when nothing is in its sights it lobs HE onto whatever the platoon spots. Light, quick, cheap - but its open-topped 15 mm box won't stop much." },
	ISU152 = { Name = "ISU-152", Short = "ISU-152", Faction = "USSR", Type = "SPG", Template = "ISU152_Small", Rarity = "Legendary",
		Health = 195, Speed = 9, Traverse = 12, Gun = "ML20S", Armour = "ISU152", Year = 1943, Casemate = 5, Elev = 20, Depress = 3,   -- (ML-20S: a 10° sector in all, -3 to +20 - the 1944 manual)
		Blurb = "'Zveroboy' - the beast-killer. A 152 mm gun-howitzer in a 90 mm casemate on the IS hull (successor to the SU-152 that fought at Kursk). Its 43 kg HE shell wrecks a Tiger even without getting through; long reload." },
	-- the SU-152 (Tools.SU152Builder on the KV-85's KV-1S hull): designed and built in 25 days in early 1943
	SU152 = { Name = "SU-152", Short = "SU-152", Faction = "USSR", Type = "SPG", Template = "SU152_Small", Rarity = "Legendary",
		Health = 175, Speed = 9, Traverse = 12, Gun = "ML20S", Armour = "SU152", Year = 1943, Casemate = 6, Elev = 18, Depress = 5,   -- (ML-20S: a 12 degree sector, -5 to +18)
		Blurb = "The first 'Zveroboy': a 152 mm gun-howitzer in a box on the KV-1S hull, designed and built in 25 days. A few dozen reached Kursk in July 1943 - its 49 kg shell could tear the turret off a Tiger. Slow to load; the hull turns to aim." },
	-- the T-70M (Kursk crate): the light tank of 1943
	T70 = { Name = "T-70M", Short = "T-70M", Faction = "USSR", Type = "Light", Template = "T70_Small", Rarity = "Common",
		Health = 70, Speed = 13.5, Traverse = 30, Gun = "K20_45", Armour = "T70", Year = 1943,
		Blurb = "The Soviet Union's most-built light tank: a 45 mm gun in a one-man turret - the commander loaded, aimed and fired it himself. Small, quiet and quick; at Kursk whole brigades of them went in beside the T-34s." },
	-- enemy self-propelled artillery: sits back in the deep zones and shells whatever its side can see
	Bison = { Name = "Sturmpanzer I Bison", Short = "Bison", Faction = "Germany", Type = "Artillery", Template = "Bison_Small", Rarity = "Epic",
		Health = 65, Speed = 9, Traverse = 10, Gun = "sIG33", Armour = "Bison", Year = 1940, Casemate = 12, OpenTop = true,
		Blurb = "The first German self-propelled gun: a 15 cm infantry gun bolted, wheels and all, onto a Panzer I. Top-heavy, overloaded and slow - but its 38 kg shell flattens anything it lands on, up to 160 studs away." },
	Wespe = { Name = "Wespe (Sd.Kfz. 124)", Short = "Wespe", Faction = "Germany", Type = "Artillery", Template = "Wespe_Small", Rarity = "Rare",
		Health = 80, Speed = 13, Traverse = 14, Gun = "LeFH18", Armour = "Wespe", Year = 1943, Casemate = 20, OpenTop = true,
		Blurb = "A 10.5 cm field howitzer in an open box on a Panzer II chassis: drops HE up to 220 studs onto anything your platoon spots. Paper-thin - keep it at the back." },
	Marder3 = { Name = "Marder III Ausf. M (Sd.Kfz. 138)", Short = "Marder III", Faction = "Germany", Type = "TD", Template = "Marder3_Small", Rarity = "Enemy",
		Health = 70, Speed = 12, Traverse = 16, Gun = "Pak40", Armour = "Marder3", Year = 1943, Casemate = 21, OpenTop = true,
		Blurb = "A 7.5 cm PaK 40 on the little Czech Pz 38(t) chassis, fighting compartment at the back. Hits like a Panther from ambush, but the open 10 mm box shrugs off nothing - HE through the roof finishes it." },
	KV85 = { Name = "KV-85", Short = "KV-85", Faction = "USSR", Type = "Heavy", Template = "KV85_Small", Rarity = "Epic",
		Health = 185, Speed = 9, Traverse = 20, Gun = "D5T", Armour = "KV85", Year = 1943,
		Blurb = "The stop-gap that bridged the KV-1 and the IS-2: the KV-1S hull with the IS-85 turret and an 85 mm gun. Only 148 were built, but they reached the front in time to shoot it out with Tigers and Panthers in Ukraine." },
	IS1 = { Name = "IS-1 (IS-85)", Short = "IS-1", Faction = "USSR", Type = "Heavy", Template = "IS1_Small", Rarity = "Legendary",
		Health = 190, Speed = 9, Traverse = 16, Gun = "D5T", Armour = "IS1", Year = 1943,
		Blurb = "The first of the Iosif Stalin heavies: the new IS hull with 120 mm of armour on the nose, under the cast turret and 85 mm gun of the KV-85. About 200 were built from October 1943 to January 1944 before the 122 mm IS-2 replaced it." },
	-- late-war vehicles
	-- Operation Spring Awakening (Vienna crate)
	PzIVH = { Name = "Panzer IV Ausf. H", Short = "Pz.IV H", Faction = "Germany", Type = "Medium", Template = "PzIVH_Small", Rarity = "Common",
		Health = 125, Speed = 11.5, Traverse = 26, Gun = "KwK40_48", Armour = "PzIVH", Year = 1944,
		Blurb = "The workhorse: 80 mm on the nose, the long 75, side skirts against Soviet anti-tank rifles. Still the backbone of every panzer regiment in 1945." },
	PzIVJ = { Name = "Panzer IV Ausf. J", Short = "Pz.IV J", Faction = "Germany", Type = "Medium", Template = "PzIVJ_Small", Rarity = "Common",
		Health = 120, Speed = 11, Traverse = 20, Gun = "KwK40_48", Armour = "PzIVH", Year = 1945,
		Blurb = "The last, simplified Panzer IV: no turret motor - the gunner cranks it round by hand - wire-mesh skirts and fewer return rollers. Built fast, built cheap, still dangerous." },
	PantherA = { Name = "Panther Ausf. A", Short = "Panther A", Faction = "Germany", Type = "Medium", Template = "PantherA_Small", Rarity = "Rare",
		Health = 160, Speed = 11.7, Traverse = 25, Gun = "KwK42", Armour = "PantherEarly", Year = 1944,
		Blurb = "The mature Panther with the new cast cupola and ball-mounted hull MG. The 75 L/70 goes through a T-34-85 at any range it can see." },
	PantherG = { Name = "Panther Ausf. G", Short = "Panther G", Faction = "Germany", Type = "Medium", Template = "PantherG_Small", Rarity = "Rare",
		Health = 166, Speed = 11.2, Traverse = 22, Gun = "KwK42", Armour = "Panther", Year = 1944,
		Blurb = "The final production Panther: simpler hull sides, no driver's visor in the glacis. Germany's premier tank, sent to Hungary by the hundred for the last offensive." },
	PantherSperber = { Name = "Panther Ausf. G (Sperber)", Short = "Panther Sperber", Faction = "Germany", Type = "Medium", Template = "PantherSperber_Small", Rarity = "Mythic",
		Health = 166, Speed = 11.5, Traverse = 22, Gun = "KwK42", Armour = "Panther", Year = 1945, NightSight = true,
		Blurb = "One of a small company fitted with the FG 1250 infrared searchlight and Sperber night sight. Spring Awakening opened in the dark; these were the tanks that could see. NIGHT SIGHT: sees and spots enemies in the dark as if it were day, out to 100 m." },
	JgPzIV = { Name = "Jagdpanzer IV", Short = "Jg.Pz. IV", Faction = "Germany", Type = "TD", Template = "JgPzIV_Small", Rarity = "Rare",
		Health = 120, Speed = 11, Traverse = 14, Gun = "PaK39", Armour = "JgPzIV", Year = 1944, Casemate = 12,
		Blurb = "A low, sloped casemate on the Panzer IV chassis with the 75 L/48. Lower than a man standing; the best ambusher Germany built." },
	PzIV70 = { Name = "Panzer IV/70 (V)", Short = "Pz.IV/70", Faction = "Germany", Type = "TD", Template = "PzIV70_Small", Rarity = "Rare",
		Health = 130, Speed = 9.5, Traverse = 14, Gun = "PaK42", Armour = "PzIV70", Year = 1944, Casemate = 12,
		Blurb = "The Jagdpanzer IV with the Panther's 75 L/70. Nose-heavy - the front rollers wore out fast - but it hits as hard as a Panther from a far smaller target." },
	Hetzer = { Name = "Jagdpanzer 38(t) Hetzer", Short = "Hetzer", Faction = "Germany", Type = "TD", Template = "Hetzer_Small", Rarity = "Uncommon",
		Health = 90, Speed = 11, Traverse = 16, Gun = "PaK39", Armour = "Hetzer", Year = 1944, Casemate = 8,
		Blurb = "Small, cheap and sloped all over, with a 75 that kills any Soviet medium. Very little gun traverse and cramped inside; used by German and Hungarian units alike." },
	TuranII = { Name = "40M Turan II", Short = "Turan II", Faction = "Germany", Type = "Medium", Template = "TuranII_Small", Rarity = "Enemy",
		Health = 110, Speed = 10.5, Traverse = 24, Gun = "M41_75", Armour = "TuranII", Year = 1943,
		Blurb = "Hungary's own medium tank, a Czech design with a short 75 in a tall turret. Outclassed by 1945, but the Royal Hungarian Army fought alongside the panzers to the last." },
	ZrinyiII = { Name = "40/43M Zrinyi II", Short = "Zrinyi II", Faction = "Germany", Type = "SPG", Template = "ZrinyiII_Small", Rarity = "Enemy",
		Health = 115, Speed = 10, Traverse = 16, Gun = "H40_105", Armour = "ZrinyiII", Year = 1943, Casemate = 11,
		Blurb = "A Hungarian assault howitzer on the Turan chassis: 75 mm of frontal armour and a 105 mm gun that clears strongpoints for the infantry." },
	Panther = { Name = "Panther Ausf. D", Short = "Panther", Faction = "Germany", Type = "Medium", Template = "Panther_Small", Rarity = "Epic",
		Health = 160, Speed = 11.5, Traverse = 22, Gun = "KwK42", Armour = "PantherEarly", Year = 1943,
		Blurb = "The answer to the T-34: 80 mm of sloped glacis and a long 75 that goes through almost anything. First blooded at Kursk, where half broke down before the fight; by 1944 the best tank of the war." },
	TigerII = { Name = "Tiger II (Henschel)", Short = "Tiger II", Faction = "Germany", Type = "Heavy", Template = "TigerII_Small", Rarity = "Legendary",
		Health = 230, Speed = 8.5, Traverse = 12, Gun = "KwK43", Armour = "TigerII", Year = 1944,
		Blurb = "The King Tiger: 150 mm at 50 degrees, 180 mm on the turret and the 88 L/71 that kills anything at any range. Under 500 built, mechanically fragile, nearly invulnerable from the front." },
	Jagdpanther = { Name = "Jagdpanther", Short = "Jagdpanther", Faction = "Germany", Type = "TD", Template = "Jagdpanther_Small", Rarity = "Legendary",
		Health = 175, Speed = 11, Traverse = 16, Gun = "PaK43", Armour = "Jagdpanther", Year = 1944, Casemate = 11,
		Blurb = "The Panther chassis with the 88 L/71 in a sloped casemate: fast, low and lethal - perhaps the best tank destroyer of the war. About 415 built." },
	Ferdinand = { Name = "Panzerjaeger Tiger (P) Ferdinand", Short = "Ferdinand", Faction = "Germany", Type = "TD", Template = "Ferdinand_Small", Rarity = "Mythic",
		Health = 240, Speed = 6.5, Traverse = 9, Gun = "PaK43", Armour = "Ferdinand", Year = 1943, Casemate = 12,
		Blurb = "91 built on Porsche's failed Tiger chassis: 200 mm of front armour and the 88 L/71. Unstoppable at Kursk from the front, slow and helpless without infantry." },
	Jagdtiger = { Name = "Jagdtiger", Short = "Jagdtiger", Faction = "Germany", Type = "TD", Template = "Jagdtiger_Small", Rarity = "Mythic",
		Health = 260, Speed = 7, Traverse = 9, Gun = "PaK44", Armour = "Jagdtiger", Year = 1944, Casemate = 10,
		Blurb = "The heaviest armoured vehicle to fight in the war: 250 mm of casemate and a 128 mm gun. Only about 80 were built, and most broke down before they fired." },
	Sturmtiger = { Name = "Sturmtiger", Short = "Sturmtiger", Faction = "Germany", Type = "SPG", Template = "Sturmtiger_Small", Rarity = "Mythic",
		Health = 200, Speed = 7, Traverse = 10, Gun = "RW61", Armour = "Sturmtiger", Year = 1944, Casemate = 10,
		Blurb = "18 built: a Tiger I with a 380 mm naval rocket mortar meant to level whole buildings. Each round weighs 350 kg; reloading takes a crane and minutes." },
	M18 = { Name = "M18 Hellcat", Short = "M18", Faction = "US", Type = "TD", Template = "M18_Small", Rarity = "Rare",
		Health = 75, Speed = 18, Traverse = 30, Gun = "M1_76", Armour = "M18", Year = 1944, OpenTop = true,
		Blurb = "The fastest tracked vehicle of the war - 55 mph on a road. A 76 mm gun in an open turret, armour you could punch through with a rifle; hit and run." },
	Jumbo = { Name = "M4A3E2 Jumbo (76 mm)", Short = "Jumbo (76)", Faction = "US", Type = "Medium", Template = "Jumbo_Small", Rarity = "Legendary",
		Health = 175, Speed = 8.5, Traverse = 22, Gun = "M1_76", Armour = "Jumbo", Year = 1944,
		Blurb = "A Jumbo re-gunned in the field with the long 76 mm: the assault Sherman's 100 mm hull front and 150 mm turret, now with a gun that can answer a Panther. Only a handful were converted." },
	Jumbo75 = { Name = "M4A3E2 Sherman Jumbo", Short = "Jumbo", Faction = "US", Type = "Medium", Template = "Jumbo75_Small", Rarity = "Epic",
		Health = 175, Speed = 8.5, Traverse = 22, Gun = "M3_75", Armour = "Jumbo", Year = 1944,
		Blurb = "The assault Sherman as built: 100 mm on the hull front, 150 mm on the turret and the dual-purpose 75 mm with its good HE. Only 254 built; they led the column at every ambush in the Bulge and the relief of Bastogne." },
	M4A1_76W = { Name = "M4A1 (76)W Sherman", Short = "M4A1 (76)W", Faction = "US", Type = "Medium", Template = "M4A1_76W_Small", Rarity = "Uncommon",
		Health = 120, Speed = 12.5, Traverse = 30, Gun = "M1_76", Armour = "M4A1_76", Year = 1944,
		Blurb = "The first 76 mm Sherman in battle: the cast M4A1 hull with the big T23 turret and the long 76. Rushed into Normandy for Operation Cobra in July 1944, when the 75 couldn't get through a Panther's front." },
	M4A3_76W = { Name = "M4A3 (76)W Sherman", Short = "M4A3 (76)W", Faction = "US", Type = "Medium", Template = "M4A3_76W_Small", Rarity = "Uncommon",
		Health = 125, Speed = 13, Traverse = 30, Gun = "M1_76", Armour = "M4A3E8", Year = 1944,
		Blurb = "The Ford V8 Sherman with the T23 turret and the 76 mm, still on the old narrow bogie suspension. The most common 76 mm Sherman in the Ardennes." },
	M26 = { Name = "M26 Pershing", Short = "M26", Faction = "US", Type = "Heavy", Template = "M26_Small", Rarity = "Legendary",
		Health = 170, Speed = 10, Traverse = 22, Gun = "M3_90", Armour = "M26", Year = 1945,
		Blurb = "America's first real heavy tank: 102 mm of armour and a 90 mm gun that could face a Tiger. Only about twenty reached combat in Europe before the war ended." },
	T26E4 = { Name = "T26E4 Super Pershing", Short = "Super Pershing", Faction = "US", Type = "Heavy", Template = "T26E4_Small", Rarity = "Unique",
		Health = 185, Speed = 9.5, Traverse = 18, Gun = "T15E1", Armour = "T26E4", Year = 1945,
		Blurb = "One of a kind: a Pershing with the long T15E1 90 mm and extra plate welded on in the field. Knocked out a Panther in Cologne in its only action." },
	IS2 = { Name = "IS-2 (1944)", Short = "IS-2", Faction = "USSR", Type = "Heavy", Template = "IS2_Small", Rarity = "Legendary",
		Health = 200, Speed = 9, Traverse = 16, Gun = "D25T", Armour = "IS2", Year = 1944,
		Blurb = "The breakthrough tank of the Red Army: 120 mm of sloped armour and a 122 mm gun whose shell could knock a Panther's turret off. Slow to reload - 28 rounds carried." },
	Pz38t = { Name = "Panzer 38(t) Ausf. B", Short = "Pz.38(t)", Faction = "Germany", Type = "Light", Template = "Pz38t_Small", Rarity = "Common",
		Health = 75, Speed = 15, Traverse = 34, Gun = "KwK38t", Armour = "Pz38t", Year = 1940,
		Blurb = "The Czech tank the Wehrmacht took over in 1939 - a third of the panzers in France were Czech-built. Fast and reliable, with a sharp little 37 mm gun, but only 25 mm of riveted plate." },
	PzJgI = { Name = "Panzerjaeger I", Short = "Pz.Jg. I", Faction = "Germany", Type = "TD", Template = "PzJgI_Small", Rarity = "Rare",
		Health = 55, Speed = 13, Traverse = 30, Gun = "Pak36t_47", Armour = "PzJgI", Year = 1940, Casemate = 17, OpenTop = true,
		Blurb = "Germany's first tank destroyer: a Czech 47 mm gun behind a small shield on a Panzer I. Out-hits every tank in France 1940 - but a rifle bullet through the open back is a real risk." },
	Marder2 = { Name = "Marder II (Sd.Kfz. 131)", Short = "Marder II", Faction = "Germany", Type = "TD", Template = "Marder2_Small", Rarity = "Rare",
		Health = 65, Speed = 13, Traverse = 18, Gun = "Pak40", Armour = "Marder2", Year = 1942, Casemate = 28, OpenTop = true,
		Blurb = "A 7.5 cm PaK 40 bolted onto a Panzer II: the answer to the T-34 in 1942. Kills anything the Soviets have at long range, but the open 10 mm box will not stop much coming back." },
	Marder3H = { Name = "Marder III Ausf. H (Sd.Kfz. 138)", Short = "Marder III H", Faction = "Germany", Type = "TD", Template = "Marder3H_Small", Rarity = "Rare",
		Health = 70, Speed = 12, Traverse = 16, Gun = "Pak40", Armour = "Marder3H", Year = 1942, Casemate = 21, OpenTop = true,
		Blurb = "The PaK 40 on the Czech 38(t) chassis, gun up front. Low, quick and deadly from cover - 50 mm on the hull nose, but only 15 mm round the gun and nothing on top." },
	PW42 = { Name = "Panzerwerfer 42 (Maultier)", Short = "Panzerwerfer", Faction = "Germany", Type = "Artillery", Template = "PW42_Small", Rarity = "Epic",
		Health = 70, Speed = 12, Traverse = 20, Gun = "NbW41", Armour = "Maultier", Year = 1943,
		Blurb = "Ten 15 cm rocket tubes on an armoured half-track: a screaming 10-rocket salvo onto anything your platoon spots up to 240 studs away, then a 40 s reload. The launcher turns all the way round, but there's no direct fire." },
	BM13 = { Name = "BM-13 Katyusha", Short = "Katyusha", Faction = "USSR", Type = "Artillery", Template = "BM13_Small", Rarity = "Rare",
		Health = 45, Speed = 11, Traverse = 10, Gun = "M13", Armour = "Lorry", Year = 1941, Casemate = 10,
		Blurb = "'Stalin's organ': 16 rockets rippled off in three seconds onto anything your platoon spots, up to 260 studs away. No direct fire and no armour - keep it well back." },
	HoNi = { Name = "Type 1 Ho-Ni I", Short = "Ho-Ni I", Faction = "Japan", Type = "Artillery", Template = "HoNi_Small", Rarity = "Enemy",
		Health = 70, Speed = 11, Traverse = 12, Gun = "Type90_75", Armour = "HoNi", Year = 1942, Casemate = 10, OpenTop = true,
		Blurb = "A 75 mm field gun behind a shield on a Chi-Ha chassis." },
	HoRo = { Name = "Type 4 Ho-Ro", Short = "Ho-Ro", Faction = "Japan", Type = "Artillery", Template = "HoRo_Small", Rarity = "Epic",
		Health = 75, Speed = 10, Traverse = 10, Gun = "Type38_150", Armour = "HoRo", Year = 1944, Casemate = 6, OpenTop = true,
		Blurb = "A 150 mm Type 38 howitzer behind a tall shield on the Chi-Ha chassis: its 36 kg shell drops onto anything your platoon spots, up to 190 studs away. Open at the top and back - keep it behind the tanks. Fought on Luzon in 1945." },
	-- French, Paris 1940 (enemy only)
	FT17 = { Name = "Renault FT", Short = "FT", Faction = "France", Type = "Light", Template = "FT17_Small", Rarity = "Enemy",
		Health = 55, Speed = 7, Traverse = 30, Gun = "SA18_37", Armour = "FT17", Year = 1918 },
	H39 = { Name = "Hotchkiss H39", Short = "H39", Faction = "France", Type = "Light", Template = "H39_Small", Rarity = "Enemy",
		Health = 75, Speed = 11, Traverse = 26, Gun = "SA38_37", Armour = "H39", Year = 1939 },
	S35 = { Name = "SOMUA S35", Short = "S35", Faction = "France", Type = "Medium", Template = "S35_Small", Rarity = "Enemy",
		Health = 105, Speed = 12, Traverse = 22, Gun = "SA35_47", Armour = "S35", Year = 1936 },
	CharB1 = { Name = "Char B1 bis", Short = "B1 bis", Faction = "France", Type = "Heavy", Template = "CharB1_Small", Variants = { "CharB1_Small", "CharB1b_Small" }, Rarity = "Enemy",
		Health = 160, Speed = 8, Traverse = 16, Gun = "SA35_47", Armour = "CharB1", Year = 1937,
		-- the 75 mm howitzer in the hull front: fires on whatever the hull is pointed at (HE at men and guns, AP at tanks)
		Secondary = { { Kind = "HullGun", Offset = Vector3.new(0.55, 1.4, -4.4), Arc = { 0, 6 }, Weapon = "SA35_75" } } },
	HaGo = { Name = "Type 95 Ha-Go", Short = "Ha-Go", Faction = "Japan", Type = "Light", Template = "HaGo_Small", Rarity = "Enemy",
		Health = 65, Speed = 13, Traverse = 30, Gun = "Type94_37", Armour = "HaGo", Year = 1936 },
	ChiHa = { Name = "Type 97 Chi-Ha", Short = "Chi-Ha", Faction = "Japan", Type = "Medium", Template = "ChiHa_Small", Rarity = "Enemy",
		Health = 90, Speed = 11.5, Traverse = 26, Gun = "Type97_57", Armour = "ChiHa", Year = 1938 },
	-- ---- late-war additions ----
	T3485 = { Name = "T-34-85", Short = "T-34-85", Faction = "USSR", Type = "Medium", Template = "T3485_Small", Rarity = "Uncommon",
		Health = 120, Speed = 13, Traverse = 24, Gun = "D5T", Armour = "T3485", Year = 1944,
		Blurb = "The T-34 with a three-man turret and an 85 mm gun: the tank that carried the Red Army to Berlin. Over 22,000 built in 1944-45." },
	R35 = { Name = "Renault R35", Short = "R35", Faction = "France", Type = "Light", Template = "R35_Small", Rarity = "Enemy",
		Health = 70, Speed = 7.5, Traverse = 24, Gun = "SA18_37", Armour = "R35", Year = 1936,
		Blurb = "France's most numerous tank of 1940: 40 mm of cast armour all round, but slow, with a one-man turret and the old short 37 mm." },
	M4A3E8 = { Name = "M4A3E8 Sherman", Short = "Easy Eight", Faction = "US", Type = "Medium", Template = "M4A3E8_Small", Rarity = "Rare",
		Health = 125, Speed = 13.5, Traverse = 28, Gun = "M1_76", Armour = "M4A3E8", Year = 1944,
		Blurb = "The 'Easy Eight': wide-track HVSS suspension, the T23 turret and the 76 mm with a muzzle brake. First reached the front at the Battle of the Bulge." },
	M36 = { Name = "M36 Jackson", Short = "M36", Faction = "US", Type = "TD", Template = "M36_Small", Rarity = "Rare",
		Health = 110, Speed = 13.5, Traverse = 22, Gun = "M3_90", Armour = "M36", Year = 1944, OpenTop = true,
		Blurb = "An open-topped turret with the 90 mm M3: the only American gun of 1944 that could kill a Panther from the front at range." },
	M24 = { Name = "M24 Chaffee", Short = "M24", Faction = "US", Type = "Light", Template = "M24_Small", Rarity = "Uncommon",
		Health = 80, Speed = 15.5, Traverse = 30, Gun = "M3_75", Armour = "M24", Year = 1944,
		Blurb = "The Stuart's replacement: torsion-bar suspension, a light 75 mm and a speed of 56 km/h. Rushed to the Ardennes in December 1944." },
	Puma = { Name = "Sd.Kfz. 234/2 Puma", Short = "Puma", Faction = "Germany", Type = "Light", Template = "Puma_Small", Rarity = "Epic",
		Health = 60, Speed = 17, Traverse = 30, Gun = "KwK39_50", Armour = "Puma", Year = 1944,
		Blurb = "An eight-wheeled armoured car with a 50 mm L/60 in a closed turret: the fastest thing on the battlefield, and a scout that bites." },
	Nashorn = { Name = "Nashorn", Short = "Nashorn", Faction = "Germany", Type = "TD", Template = "Nashorn_Small", Rarity = "Epic",
		Health = 85, Speed = 12, Traverse = 14, Gun = "PaK43", Armour = "Nashorn", Year = 1943, Casemate = 15, OpenTop = true,
		Blurb = "The 88 L/71 on a tall, open, thin-skinned hull: it kills anything from very far away, and must never be caught up close." },
	Sdkfz251_22 = { Name = "Sd.Kfz. 251/22", Short = "251/22", Faction = "Germany", Type = "TD", Template = "Sdkfz251_22_Small", Rarity = "Epic",
		Health = 55, Speed = 15, Traverse = 20, Gun = "Pak40", Armour = "Sdkfz251_22", Year = 1944, Casemate = 20, OpenTop = true,
		Blurb = "A last-ditch tank destroyer of 1944-45: a whole PaK 40, shield and all, bolted into a 251 half-track. Fast and deadly, with armour that stops only rifle bullets." },
	-- Japan's first production tank (1929): slow, thinly armoured, with a stubby 57 mm and a tail skid for
	-- crossing trenches. Obsolete by 1942 but still fighting in the Philippines, Malaya and Burma
	Type89 = { Name = "Type 89 I-Go", Short = "I-Go", Faction = "Japan", Type = "Medium", Template = "Type89_Small", Rarity = "Enemy",
		Health = 85, Speed = 9, Traverse = 22, Gun = "Type90_57", Armour = "Type89", Year = 1929, Scarce = true,
		Blurb = "Japan's first mass-produced tank: 17 mm of riveted armour, a short 57 mm gun and a trench-crossing tail." },
	KeNi = { Name = "Type 98 Ke-Ni", Short = "Ke-Ni", Faction = "Japan", Type = "Light", Template = "KeNi_Small", Rarity = "Enemy",
		Health = 60, Speed = 14, Traverse = 32, Gun = "Type100_37", Armour = "KeNi", Year = 1942 },
	-- soft vehicles
	Truck = { Name = "Type 94 truck", Short = "Truck", Faction = "Japan", Type = "Truck", Template = "Type94Truck", Rarity = "Enemy",
		Health = 30, Speed = 10, Armour = "Truck", Soft = true },
	-- supply lorries for the convoy event (one truck model, painted per nation by the Events module)
	OpelBlitz = { Name = "Opel Blitz truck", Short = "Opel Blitz", Faction = "Germany", Type = "Truck", Template = "OpelBlitzTruck", Rarity = "Enemy",
		Health = 32, Speed = 11, Armour = "Truck", Soft = true },
	ZiS5Truck = { Name = "ZiS-5 truck", Short = "ZiS-5", Faction = "USSR", Type = "Truck", Template = "ZiS5TruckTpl", Rarity = "Enemy",
		Health = 32, Speed = 10, Armour = "Truck", Soft = true },
	Laffly = { Name = "Laffly S20 truck", Short = "Laffly", Faction = "France", Type = "Truck", Template = "LafflyTruck", Rarity = "Enemy",
		Health = 30, Speed = 10, Armour = "Truck", Soft = true },
}
-- derived numbers used by the HUD / garage
for id, t in C.Tanks do
	t.Id = id
	local g = t.Gun and C.Guns[t.Gun]
	if g then t.Reload = g.Reload; t.Power = g.HE; t.Caliber = g.Cal; t.Pen = g.Pen end
	local a = C.Armour[t.Armour]
	if a then
		-- (the thickest of the upper front plates, sloped: a Sturmtiger's 150 mm casemate, not its 100 mm nose)
		local function eff(p) return p and math.floor(p[1] / math.cos(math.rad(p[2] or 0)) + 0.5) or 0 end
		t.FrontArmour = math.max(eff(a.Hull.Front), eff(a.Hull.Driver))
		t.SideArmour = a.Hull.Side[1]
	end
end
C.Defaults = { USSR = "T26", US = "M2A4", Germany = "PzII" }
-- every player tank comes out of a crate now (nothing is simply issued); the enemy armour you meet early on
-- turns up in the crates of the later fronts where that nation is yours to command
-- (Dec 2026: base rarities follow how rare the real vehicle was - how many were built and how many fought -
-- with every tank that has a film kept at Legendary or above and the starter tanks kept Common. The per-crate
-- tables further down still rank tanks inside each crate by how they fight on that front)
local CRATE_RARITY = {
	PzII = "Common", PzIIIE = "Rare", PzIIIL = "Rare", StuG = "Rare", PzIV = "Rare", Tiger = "Legendary",
	T34 = "Uncommon", T34_1940 = "Rare", T34_1942 = "Uncommon", T34_1943 = "Uncommon",
}
for id, r in CRATE_RARITY do C.Tanks[id].Rarity = r end
C.Crates.Germany = { Name = "German Supply Crate" }
-- one crate per front, named for it: the tanks that fought there
C.AreaCrates = {
	-- (no Sherman on Guadalcanal: it hadn't reached the Pacific yet in 1942)
	Pacific    = { Name = "Guadalcanal Crate", Faction = "US",      Pool = { "M2A4", "M3Stuart", "LVT", "M3GMC" } },
	Leningrad  = { Name = "Leningrad Crate",   Faction = "USSR",    Pool = { "T26", "BT5", "T60", "BT7", "T28", "T34_1940", "KV1", "KV2", "KV1Z", "SMK" },
		Rarity = { T28 = "Uncommon", T34_1940 = "Rare" } },
	-- (1940: the Pz.II C and Pz.IV C as they fought in France - the F and F1 are 1941 tanks, in the Stalingrad crate)
	Paris      = { Name = "Fall Rot Crate",    Faction = "Germany", Pool = { "PzI", "PzIIC", "Pz38t", "PzIIIE", "PzJgI", "StuG", "PzIVC", "Bison" },
		Rarity = { PzI = "Common", PzIIC = "Common", Pz38t = "Common", PzJgI = "Uncommon" } },
	Moscow     = { Name = "Moscow Crate",      Faction = "USSR",    Pool = { "T26", "T60", "BT7", "Valentine", "MatildaII", "T34_1940", "T34", "KV1", "KV1Z", "KV2", "T35", "BM13", "SU100Y" },
		Rarity = { T60 = "Common", BT7 = "Uncommon", KV1 = "Rare", KV1Z = "Epic" } },
	-- (late 1942: only what fought there - the StuG G, StuH 42, Wespe and Panzerwerfer are 1943 vehicles, in Vienna)
	Stalingrad = { Name = "Stalingrad Crate",  Faction = "Germany", Pool = { "PzIIIL", "PzIIIJ1", "PzII", "Pz38t", "PzIIIM", "PzIIIN", "PzIVF2", "PzIV", "Marder2", "Marder3H", "PzIVG", "StuGF", "StuIG33B" },
		Rarity = { PzIIIL = "Common", PzII = "Common", Pz38t = "Common", PzIV = "Rare", Marder2 = "Rare", Marder3H = "Rare", StuGF = "Epic" } },
	Tunisia    = { Name = "Kasserine Crate",   Faction = "US",      Pool = { "M3Stuart", "M3Lee", "M4A1", "M4S", "M4A2", "M3GMC", "M10", "M7" },
		Rarity = { M3Stuart = "Common", M4S = "Uncommon", M3GMC = "Uncommon", M4A2 = "Rare", M7 = "Epic", M10 = "Legendary" } },
	-- (by 1943 the ZiS-5 KV-1 was an old workhorse: a Rare here, not a Legendary)
	Kursk      = { Name = "Kursk Crate",       Faction = "USSR",    Pool = { "T60", "T70", "T28", "T34", "T34_1942", "T34_1943", "KV1", "KV2", "KV1Z", "BM13", "SU76M", "SU152" }, Rarity = { T70 = "Common", KV1 = "Uncommon", KV1Z = "Rare", SU152 = "Legendary" } },
	DDay       = { Name = "Omaha Crate",       Faction = "US",      Pool = { "M4S", "M4A1", "LVT", "M4A1DD", "M10" }, Rarity = { M4S = "Common", M4A1 = "Uncommon", LVT = "Rare", M4A1DD = "Epic", M10 = "Epic" } },
	Normandy   = { Name = "Bocage Crate",      Faction = "US",      Pool = { "M4S", "M4A1", "M3Stuart", "M10", "M4A1_76W", "M18" }, Rarity = { M4S = "Common", M4A1 = "Uncommon", M3Stuart = "Uncommon", M10 = "Rare", M4A1_76W = "Rare", M18 = "Epic" } },
	Bastogne   = { Name = "Bastogne Crate",    Faction = "US",      Pool = { "M4S", "M4A1", "M4A1_76W", "M4A3_76W", "M18", "M4A3E8", "Jumbo75", "Jumbo" }, Rarity = { M4S = "Common", M4A1_76W = "Uncommon", M4A3_76W = "Uncommon", Jumbo75 = "Epic", Jumbo = "Legendary" } },
	Bulge      = { Name = "Ardennes Crate",    Faction = "US",      Pool = { "M4S", "M4A1", "M4A1_76W", "M4A3_76W", "M24", "M10", "M4A3E8", "M18", "M36", "Jumbo75", "Jumbo", "M26", "T26E4" }, Rarity = { M4S = "Common", M4A1_76W = "Uncommon", M4A3_76W = "Uncommon", Jumbo75 = "Epic", Jumbo = "Legendary" } },
	-- Operation Spring Awakening, Hungary, March 1945: the last German offensive of the war
	Vienna     = { Name = "Spring Awakening Crate", Faction = "Germany", Pool = { "PzIVH", "PzIVJ", "StuGG", "Hetzer", "JgPzIV", "PzIV70", "StuH42", "Puma", "PantherA", "PantherG", "Nashorn", "Wespe", "TigerE", "Jagdpanther", "PantherSperber", "TigerII", "Jagdtiger", "Sdkfz251_22", "PW42" },
		Rarity = { PzIVH = "Common", PzIVJ = "Common", StuGG = "Common", Hetzer = "Uncommon", JgPzIV = "Rare", PzIV70 = "Rare", StuH42 = "Rare", Puma = "Rare", Nashorn = "Epic", PantherA = "Epic", PantherG = "Epic",
			TigerE = "Legendary", Jagdpanther = "Legendary", PantherSperber = "Mythic", TigerII = "Mythic", Jagdtiger = "Unique", Sdkfz251_22 = "Unique" } },
	Berlin     = { Name = "Berlin Crate",      Faction = "USSR",    Pool = { "SU76M", "T34", "T34_1943", "T3485", "KV85", "BM13", "ISU152", "IS1", "IS2" },
		Rarity = { SU76M = "Common", T34 = "Common", T3485 = "Common", KV85 = "Rare", BM13 = "Epic", ISU152 = "Legendary", IS1 = "Legendary", IS2 = "Mythic" } },
	NewGuinea  = { Name = "New Guinea Crate",  Faction = "US",      Pool = { "M2A4", "M3Stuart", "M3Lee", "M4A1", "M3GMC", "M10" },
		Rarity = { M2A4 = "Common", M3Stuart = "Common", M3Lee = "Uncommon", M4A1 = "Rare", M3GMC = "Rare", M10 = "Epic" } },
	Okinawa    = { Name = "Okinawa Crate",     Faction = "US",      Pool = { "LVT", "M4S", "M4A1", "M4A2", "M3GMC", "M10", "M7" },
		Rarity = { LVT = "Common", M4S = "Common", M4A1 = "Uncommon", M4A2 = "Uncommon", M3GMC = "Rare", M10 = "Rare", M7 = "Epic" } },
}
C.CrateOrder = { "Pacific", "Leningrad", "Paris", "Moscow", "Stalingrad", "Tunisia", "Kursk", "DDay", "Normandy", "Bastogne", "Bulge", "Vienna", "Berlin", "NewGuinea", "Okinawa" }
-- crates of the later fronts hold better tanks and cost more: CratePrice on the first front, +40 per front after it
-- (Pacific 300 ... Bulge 700). Later fronts also pay more per kill, so the number of battles per crate stays similar
-- a co-op party (2-3 commanders, player attribute PartySize) buys crates 10% cheaper
C.PARTY_CRATE_MUL = 0.9
function C.PartyPrice(price, partySize)
	if (tonumber(partySize) or 1) >= 2 and price and price > 0 then return math.floor(price * C.PARTY_CRATE_MUL + 0.5) end
	return price
end
function C.PriceOf(crateId)
	local cr = crateId and C.AreaCrates[crateId]
	if cr and cr.Price then return cr.Price end
	local i = crateId and table.find(C.CrateOrder, crateId) or 1
	return C.CratePrice + 40 * (i - 1)
end
-- ELITE CRATES (War Bonds, the premium currency - PassConfig.Bonds): every front's crate has an Elite version
-- holding only that front's Epic-and-rarer vehicles. Nothing in it is exclusive: the same tanks drop from the
-- normal crate, Elite just skips everything below Epic. The odds are fixed and shown in full before buying
-- (C.EliteOdds, used by the server's roll and the menu's Drop rate tab alike): each rarity band the crate has
-- keeps its normal weight (bands it lacks drop out), and every vehicle in a band is equally likely. The Luck
-- Boost doubles every band from Rare up alike, so it doesn't change these odds.
C.ELITE_FROM = "Epic"
function C.EliteOdds(crateId)
	local cr = C.AreaCrates[crateId]
	if not cr or cr.Admin then return {} end
	-- (1 in N: the Epic-and-rarer tanks keep their own odds against each other - C.TankOdds, without the Luck Boost)
	local from = 0
	for k, r in C.Rarities do if r.Id == C.ELITE_FROM then from = k end end
	local odds = C.TankOdds(crateId, false)
	local bands, total, bandP = {}, 0, {}
	for id, o in odds do
		for k, r in C.Rarities do
			if r.Id == o.Rarity and k >= from then
				bands[k] = bands[k] or {}; table.insert(bands[k], id)
				total += o.P; bandP[k] = (bandP[k] or 0) + o.P
			end
		end
	end
	local out = {}
	for k, r in C.Rarities do
		local b = bands[k]
		if b then
			table.sort(b, function(x, y) return odds[x].P > odds[y].P end)
			for _, id in b do
				local pct = odds[id].P / total * 100
				table.insert(out, { Id = id, Rarity = r.Id, Band = bandP[k] / total * 100, Pct = pct, N = 100 / pct })
			end
		end
	end
	return out
end
function C.HasElite(crateId) return #C.EliteOdds(crateId) > 0 end
-- YEAR LOCK: on a front, your platoon only fields vehicles that were in service by that front's year (an
-- AreaDefs entry's Year). A later tank waits in your inventory for a front where it fought. The front's own
-- crate, its free tank and the tutorial platoon are always allowed (they were picked for that front).
function C.InServiceAt(def, id)
	local t = C.Tanks[id]
	if not (def and t) then return true end
	local fy, ty = tonumber(def.Year), tonumber(t.Year)
	if not fy or not ty or ty <= fy then return true end
	if def.FreeTank == id then return true end
	local cr = C.AreaCrates[def.Id]
	if cr and table.find(cr.Pool, id) then return true end
	if def.Platoon and table.find(def.Platoon, id) then return true end
	return false
end
-- pity: the PityRolls-th crate of one kind in a row without a Rare or better is guaranteed to be Rare or better
C.PityRolls = 10
C.PityRarity = "Rare"
-- a vehicle's rarity in one crate (a crate can rate a tank differently from its usual band)
function C.RarityIn(crateId, id)
	local cr = crateId and C.AreaCrates[crateId]
	return (cr and cr.Rarity and cr.Rarity[id]) or (C.Tanks[id] and C.Tanks[id].Rarity)
end
function C.CratePool(crateId)
	local cr = C.AreaCrates[crateId]
	if not cr then return {} end
	local t = table.clone(cr.Pool); table.sort(t); return t
end
-- the ENEMY FILLER POOL: when the game adds tanks beyond an area's own Armour list (the flank zones at the
-- start, reinforcement waves, counterattacks) it draws only from the common workhorses on that list, so a
-- Panther or a StuH 42 listed once stays rare instead of being copied across the map. Scarce tanks (this
-- list, or Scarce = true on the tank) appear only as often as the area's list names them. (Player crate
-- rarity is no guide here: the StuG III G was the most common German AFV but is an Epic pull.)
-- filter(id, spec) narrows the pool further; if nothing passes, the plain filtered list is used.
-- armoured recovery vehicles: sent out from camp to strip knocked-out enemy vehicles for Supplies (Recovery).
-- Unarmed, armoured like the tank they're built on; enemy tanks will shoot them. Never in crates.
for nation, d in { US = { "M32 TRV", "M32 tank recovery vehicle", "M4", 150 }, Germany = { "Bergepanther", "Bergepanther recovery vehicle", "Panther", 190 },
	USSR = { "T-34-T", "T-34-T recovery tractor", "T34", 140 }, Japan = { "Se-Ri", "Type 97 Se-Ri recovery vehicle", "ChiHa", 110 } } do
	local id = "ARV_" .. nation
	C.Tanks[id] = { Id = id, Name = d[2], Short = d[1], Type = "Recovery", Template = id, Soft = true, Health = d[4], Speed = 9,
		Faction = nation, Armour = d[3], FrontArmour = 0, SideArmour = 0, Rarity = "Enemy", Hidden = true }
end
-- each ARV's perk, from what the real vehicle was known for (SessionKit.Recovery carries them out)
for id, p in {
	ARV_US = { "81 mm smoke mortar", "Early M32s carried an 81 mm mortar that fired only smoke. Lays a screen between each wreck and the nearest enemy while it works." },
	ARV_Germany = { "Earth spade and 40 t winch", "Digs its rear spade in to anchor the 40-tonne winch: strips wrecks 40% faster." },
	ARV_USSR = { "Field conversion", "Converted from worn-out T-34s in the field and plentiful: a replacement rolls out in 20 s instead of 45." },
	ARV_Japan = { "7.7 mm turret MG", "The only ARV with a turret: its machine gun fires at enemy infantry within 70 studs." },
} do C.Tanks[id].Perk = p[1]; C.Tanks[id].PerkText = p[2] end
-- self-propelled AA (the Defensive "Mobile AA" support, Squads.Support.MobileAAFor): follows the platoon and
-- shoots at enemy aircraft. Open-topped half-tracks: soft. Never in crates.
-- (Squads.Support.MobileAAFor / HeavyAAFor pick one by nation and the year of the front)
for id, d in {
	AA_US = { "M16 MGMC", "M16 multiple gun motor carriage", "US", 90, 12 },
	AA_US_M13 = { "M13 MGMC", "M13 multiple gun motor carriage", "US", 90, 12 },
	AA_US_M15 = { "M15 CGMC", "M15 combination gun motor carriage", "US", 100, 11 },
	AA_Germany = { "Sd.Kfz. 7/2", "Sd.Kfz. 7/2 (3.7 cm Flak 36)", "Germany", 100, 11 },
	AA_Sdkfz62 = { "Sd.Kfz. 6/2", "Sd.Kfz. 6/2 (3.7 cm Flak 36)", "Germany", 90, 11 },
	AA_Wirbelwind = { "Wirbelwind", "Flakpanzer IV Wirbelwind", "Germany", 160, 9 },
	AA_Ostwind = { "Ostwind", "Flakpanzer IV Ostwind", "Germany", 160, 9 },
	AA_Sdkfz8_Flak18 = { "8.8 cm Flak 18 (Sfl.)", "8.8 cm Flak 18 (Sfl.) auf Zugkraftwagen 12t", "Germany", 110, 9 },
	AA_GAZ_4M = { "GAZ-AAA (4M)", "GAZ-AAA with 4M quad Maxim", "USSR", 70, 12 },
	AA_GAZ_DShK = { "GAZ-AAA (DShK)", "GAZ-AAA with DShK", "USSR", 70, 12 },
	AA_GAZ_72K = { "GAZ-MM (72-K)", "GAZ-MM with 25 mm 72-K", "USSR", 70, 12 },
	AA_ZIS12 = { "ZiS-12 (94-KM)", "ZiS-12 with twin 25 mm 94-KM", "USSR", 80, 11 },
	AA_YaG10 = { "YaG-10 (29-K)", "YaG-10 with 76 mm 29-K", "USSR", 110, 8 },
	AA_JP_Type98 = { "Type 94 (Type 98)", "Isuzu Type 94 truck with a 20 mm Type 98", "Japan", 70, 12 },
	AA_JP_Type2 = { "Type 94 (Type 2)", "Isuzu Type 94 truck with a twin 20 mm Type 2", "Japan", 70, 12 },
	AA_JP_Type96 = { "Type 94 (Type 96)", "Isuzu Type 94 truck with a 25 mm Type 96 triple", "Japan", 75, 11 },
} do
	C.Tanks[id] = { Id = id, Name = d[2], Short = d[1], Type = "SPAA", Template = id, Soft = true, Health = d[4], Speed = d[5],
		Faction = d[3], Armour = "M3GMC", FrontArmour = 0, SideArmour = 0, Rarity = "Enemy", Hidden = true }
end
-- the Japanese tracked AA prototypes on the Ke-Ni chassis: rigged like the other SPAA (Soft), but armoured - the
-- Ke-Ni's plates: rifle and machine-gun fire stops on them (BulletProof); open-topped (splinters reach the crew)
C.Tanks.AA_JP_TaSe = { Id = "AA_JP_TaSe", Name = "Type 98 Ta-Se (experimental)", Short = "Ta-Se", Type = "SPAA", Template = "AA_JP_TaSe", Health = 90, Speed = 13, Soft = true, BulletProof = true,
	Faction = "Japan", Armour = "KeNi", OpenTop = true, Rarity = "Enemy", Hidden = true, Year = 1944 }
C.Tanks.AA_JP_SoKi = { Id = "AA_JP_SoKi", Name = "So-Ki (experimental)", Short = "So-Ki", Type = "SPAA", Template = "AA_JP_SoKi", Health = 95, Speed = 13, Soft = true, BulletProof = true,
	Faction = "Japan", Armour = "KeNi", OpenTop = true, Rarity = "Enemy", Hidden = true, Year = 1945 }
-- the infantry carriers (the Offensive "Armoured infantry assault"): thin-skinned (Soft), AI-driven
C.Tanks.APC_US_M3 = { Id = "APC_US_M3", Name = "M3 half-track", Short = "M3 half-track", Type = "APC", Template = "APC_US_M3", Soft = true, Health = 80, Speed = 14,
	Faction = "US", Armour = "M3GMC", Rarity = "Enemy", Hidden = true, Year = 1941 }
C.Tanks.APC_DE_251 = { Id = "APC_DE_251", Name = "Sd.Kfz. 251", Short = "Sd.Kfz. 251", Type = "APC", Template = "APC_DE_251", Soft = true, Health = 80, Speed = 14,
	Faction = "Germany", Armour = "Sdkfz251_22", Rarity = "Enemy", Hidden = true, Year = 1939 }
C.Tanks.APC_JP_HoHa = { Id = "APC_JP_HoHa", Name = "Type 1 Ho-Ha", Short = "Ho-Ha", Type = "APC", Template = "APC_JP_HoHa", Soft = true, Health = 80, Speed = 13,
	Faction = "Japan", Armour = "M3GMC", Rarity = "Enemy", Hidden = true, Year = 1944 }
C.ARVFor = { US = "ARV_US", Germany = "ARV_Germany", USSR = "ARV_USSR", Japan = "ARV_Japan", France = "ARV_US", UK = "ARV_US", Hungary = "ARV_Germany" }
C.ScarceEnemy = {
	Panther = true, PantherA = true, PantherG = true, StuH42 = true, Tiger = true, TigerE = true, TigerII = true,
	Jagdpanther = true, Jagdtiger = true, Ferdinand = true, Sturmtiger = true, KV85 = true, KV1Z = true,
	IS1 = true, IS2 = true, ISU152 = true, CharB1 = true, Type89 = true, SU152 = true,
	Flak88 = true,   -- one battery per map, not a field of them
	Nashorn = true, Puma = true, R35 = false,
	JgPzIV = true,   -- only a few dozen reached Normandy (Panzer Lehr, 12th SS); StuGs outnumbered them several times
}
function C.IsScarce(id)
	local t = C.Tanks[id]
	return t ~= nil and (t.Scarce == true or C.ScarceEnemy[id] == true)
end
function C.FillerPool(list, filter)
	local pool, all = {}, {}
	for _, id in list or {} do
		local t = C.Tanks[id]
		if t and (not filter or filter(id, t)) then
			table.insert(all, id)
			if not C.IsScarce(id) then table.insert(pool, id) end
		end
	end
	return #pool > 0 and pool or all
end
-- pick from a filler pool KEEPING THE MIX: each tank's share follows how often the pool names it, counting
-- what is already on the field (counts[id]), so one type can't pile up by luck (9 StuGs in Normandy)
function C.BalancedPick(pool, counts)
	local w = {}
	for _, id in pool do w[id] = (w[id] or 0) + 1 end
	local best, bs
	for id, n in w do
		local s = ((counts and counts[id]) or 0) / n + math.random() * 0.75
		if not bs or s < bs then best, bs = id, s end
	end
	return best
end
-- how many of each tank a list of units (EnemyArmor.Units) has alive
function C.CountUnits(units)
	local c = {}
	for _, u in units or {} do
		if u and not u.Destroyed and u.TankId then c[u.TankId] = (c[u.TankId] or 0) + 1 end
	end
	return c
end
-- the crates a tank can come out of (for "not found yet" hints)
function C.CratesWith(id)
	local out = {}
	for _, k in C.CrateOrder do for _, x in C.AreaCrates[k].Pool do if x == id then table.insert(out, C.AreaCrates[k].Name) break end end end
	return out
end
-- ---------------- shell types ----------------
-- Every gun fires AP (or APHE: a charge inside the shell), most also HE; German/Soviet guns from 37 to 76 mm
-- had a few APCR (tungsten-core) rounds. Gunners pick by target: HE for infantry, guns, trucks and cover;
-- APHE / AP for tanks; APCR when nothing else will get through at close range (only a few per sortie).
--   Pen      x penetration          Drop   x fall-off with range        Dmg  x damage after penetrating
--   NormMul  x normalisation        RicoShift  degrees earlier/later ricochet onset   SlopePow  cos^p on slopes
--   Blast    x blast vs infantry / buildings / cover
C.Shells = {
	AP    = { Name = "AP",   Pen = 1.0,  Drop = 1.0, Dmg = 1.0,  NormMul = 1.0,  RicoShift = 0,  SlopePow = 1.0, Blast = 0.45 },
	APHE  = { Name = "APHE", Pen = 0.97, Drop = 1.0, Dmg = 1.35, NormMul = 1.15, RicoShift = 1,  SlopePow = 1.0, Blast = 0.55, Module = 1.4 },
	-- APCR: ~1.5x the AP figure at point blank (50 mm PzGr 40: 130 mm vs 82), falling off fast, and poor on slopes
	APCR  = { Name = "APCR", Pen = 1.5,  Drop = 2.4, Dmg = 0.75, NormMul = 0.4,  RicoShift = -7, SlopePow = 1.15, Blast = 0.3 },
	HE    = { Name = "HE",   Pen = 0,    Drop = 0,   Dmg = 0.5,  NormMul = 0,    RicoShift = 99, SlopePow = 1.0, Blast = 1.5, HEPen = true },
	HEAT  = { Name = "HEAT", Pen = 1.0,  Drop = 0,   Dmg = 1.1,  NormMul = 0,    RicoShift = 0,  SlopePow = 1.0, Blast = 0.8 },
}
-- ---------------- each gun's real ammunition ----------------
-- T = the game's type (AP solid shot / APHE with filler / APCR tungsten core / HE / HEAT)
-- N = designation   D = what it is   F = filler g
-- First in the list = what's loaded by default. A gun not listed here falls back to the generic set.
-- Penetration figures are War Thunder's (old-wiki.warthunder.com, flat plate at 0 degrees):
--   P = pen at 100 m    K = pen at 1,000 m (the round's own fall-off with range)
-- Rounds the WT wiki doesn't list keep the earlier historical estimate (marked "est").
C.Ammo = {
	-- ---------- Germany ----------
	KwK30 = { { T = "AP", N = "PzGr", D = "API-T", P = 34, K = 14 }, { T = "APCR", N = "PzGr 40", D = "HVAP-T", P = 45, K = 20 }, { T = "HE", N = "Sprgr", D = "HEFI-T", P = 4, F = 6 } },
	KwK36_37 = { { T = "APHE", N = "PzGr", D = "APHE", P = 44, K = 21, F = 13 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 77, K = 26 }, { T = "HE", N = "Sprgr 18", D = "HE", F = 25 } },
	KwK38t = { { T = "AP", N = "Pzgr. 34(t)", D = "APC", P = 59, K = 32 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 77, K = 26 }, { T = "HE", N = "Sprgr(t)", D = "HE", F = 25 } },
	Pak36t_47 = { { T = "APHE", N = "PzGr 36(t)", D = "APHE (est)", P = 64, F = 20 }, { T = "APCR", N = "PzGr 40(t)", D = "APCR (est)", P = 88 }, { T = "HE", N = "Sprgr(t)", D = "HE", F = 50 } },
	KwK39_50 = { { T = "APHE", N = "PzGr 39", D = "APC-HE", P = 101, K = 65, F = 17 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 126, K = 56 }, { T = "HE", N = "Sprgr 38", D = "HE", P = 11, F = 170 } },
	Pak38 = { { T = "APHE", N = "PzGr 39", D = "APC-HE", P = 101, K = 65, F = 17 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 126, K = 56 }, { T = "HE", N = "Sprgr 38", D = "HE", P = 11, F = 170 } },
	-- the short 75: a low-velocity APHE, the hollow-charge rounds from 1942, and a good HE shell
	KwK37_75 = { { T = "APHE", N = "K.Gr.rot Pz.", D = "APCBC-HE", P = 51, K = 39, F = 80 }, { T = "HEAT", N = "Hl.Gr 38B", D = "HEAT", P = 80 }, { T = "HE", N = "Sprgr 34", D = "HE", P = 10, F = 686 } },
	StuK37 = { { T = "APHE", N = "K.Gr.rot Pz.", D = "APCBC-HE", P = 51, K = 39, F = 80 }, { T = "HEAT", N = "Hl.Gr 38B", D = "HEAT", P = 80 }, { T = "HE", N = "Sprgr 34", D = "HE", P = 10, F = 686 } },
	KwK37_75N = { { T = "HEAT", N = "Hl.Gr 38C", D = "HEAT", P = 115 }, { T = "APHE", N = "K.Gr.rot Pz.", D = "APCBC-HE", P = 51, K = 39, F = 80 }, { T = "HE", N = "Sprgr 34", D = "HE", P = 10, F = 686 } },
	KwK40_43 = { { T = "APHE", N = "PzGr 39", D = "APCBC-HE", P = 135, K = 110, F = 18 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 159, K = 126 }, { T = "HEAT", N = "Hl.Gr 38B", D = "HEAT", P = 80 }, { T = "HE", N = "Sprgr 34", D = "HE", P = 10, F = 686 } },
	StuK40_43 = { { T = "APHE", N = "PzGr 39", D = "APCBC-HE", P = 135, K = 110, F = 18 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 159, K = 126 }, { T = "HEAT", N = "Hl.Gr 38B", D = "HEAT", P = 80 }, { T = "HE", N = "Sprgr 34", D = "HE", P = 10, F = 686 } },
	KwK40_48 = { { T = "APHE", N = "PzGr 39", D = "APCBC-HE", P = 143, K = 116, F = 18 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 177, K = 140 }, { T = "HEAT", N = "Hl.Gr 38B", D = "HEAT", P = 80 }, { T = "HE", N = "Sprgr 34", D = "HE", P = 10, F = 686 } },
	StuK40_48 = { { T = "APHE", N = "PzGr 39", D = "APCBC-HE", P = 143, K = 116, F = 18 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 177, K = 140 }, { T = "HEAT", N = "Hl.Gr 38B", D = "HEAT", P = 80 }, { T = "HE", N = "Sprgr 34", D = "HE", P = 10, F = 686 } },
	PaK39 = { { T = "APHE", N = "PzGr 39", D = "APCBC-HE", P = 143, K = 116, F = 18 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 177, K = 140 }, { T = "HE", N = "Sprgr 34", D = "HE", P = 10, F = 686 } },
	-- (the PaK 40 fires the same rounds as the KwK 40 L/48)
	Pak40 = { { T = "APHE", N = "PzGr 39", D = "APCBC-HE", P = 143, K = 116, F = 18 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 177, K = 140 }, { T = "HE", N = "Sprgr 34", D = "HE", P = 10, F = 686 } },
	KwK42 = { { T = "APHE", N = "PzGr 39/42", D = "APCBC-HE", P = 188, K = 156, F = 18 }, { T = "APCR", N = "PzGr 40/42", D = "APCR", P = 224, K = 182 }, { T = "HE", N = "Sprgr 42", D = "HE", P = 12, F = 725 } },
	PaK42 = { { T = "APHE", N = "PzGr 39/42", D = "APCBC-HE", P = 188, K = 156, F = 18 }, { T = "APCR", N = "PzGr 40/42", D = "APCR", P = 224, K = 182 }, { T = "HE", N = "Sprgr 42", D = "HE", P = 12, F = 725 } },
	KwK36_88 = { { T = "APHE", N = "PzGr 39", D = "APCBC-HE", P = 162, K = 139, F = 59 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 207, K = 172 }, { T = "HEAT", N = "Hl.Gr 39", D = "HEAT", P = 110 }, { T = "HE", N = "Sprgr L/4.5", D = "HE", P = 18, F = 900 } },
	Flak36_88 = { { T = "APHE", N = "PzGr 39", D = "APCBC-HE", P = 162, K = 139, F = 59 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 207, K = 172 }, { T = "HE", N = "Sprgr L/4.5", D = "HE", P = 18, F = 870 } },
	KwK43 = { { T = "APHE", N = "PzGr 39/43", D = "APCBC-HE", P = 234, K = 207, F = 50 }, { T = "APCR", N = "PzGr 40/43", D = "APCR", P = 273, K = 227 }, { T = "HEAT", N = "Hl.Gr 39", D = "HEAT", P = 110 }, { T = "HE", N = "Sprgr 43", D = "HE", P = 19, F = 1000 } },
	PaK43 = { { T = "APHE", N = "PzGr 39/43", D = "APCBC-HE", P = 234, K = 207, F = 50 }, { T = "APCR", N = "PzGr 40/43", D = "APCR", P = 273, K = 227 }, { T = "HEAT", N = "Hl.Gr 39", D = "HEAT", P = 110 }, { T = "HE", N = "Sprgr 43", D = "HE", P = 19, F = 1000 } },
	PaK44 = { { T = "APHE", N = "PzGr 43", D = "APCBC-HE", P = 269, K = 242, F = 560 }, { T = "HE", N = "Sprgr L/5", D = "HE", P = 37, F = 3600 } },
	StuH42_105 = { { T = "HEAT", N = "Gr.39 rot Hl/C", D = "HEAT", P = 115 }, { T = "APHE", N = "PzGr", D = "APHE", P = 70, K = 55, F = 330 }, { T = "HE", N = "F.H.Gr.", D = "HE", P = 22, F = 2300 } },
	H40_105 = { { T = "HEAT", N = "40M HEAT", D = "HEAT (est)", P = 90 }, { T = "HE", N = "40M HE", D = "HE", F = 2200 } },
	LeFH18 = { { T = "HE", N = "F.H.Gr.", D = "HE", P = 22, F = 2300 } },
	sIG33 = { { T = "HE", N = "I.Gr.38", D = "HE", P = 61, F = 8300 }, { T = "HEAT", N = "I.Gr.39 Hl/A", D = "HEAT", P = 185 } },
	M41_75 = { { T = "AP", N = "41M AP", D = "AP (est)", P = 52 }, { T = "HEAT", N = "41M HEAT", D = "HEAT (est)", P = 80 }, { T = "HE", N = "41M HE", D = "HE", F = 600 } },
	-- ---------- USSR ----------
	K20_45 = { { T = "APHE", N = "BR-240", D = "APHEBC", P = 67, K = 47, F = 19 }, { T = "AP", N = "BR-240SP", D = "AP", P = 70, K = 50 }, { T = "APCR", N = "BR-240P", D = "APCR", P = 87, K = 43 }, { T = "HE", N = "O-240", D = "HE", P = 4, F = 118 } },
	TNSh20 = { { T = "AP", N = "API", D = "API", P = 24, K = 6 }, { T = "HE", N = "FI", D = "HEF-I", P = 3, F = 6 } },
	L10 = { { T = "APHE", N = "BR-350A", D = "APHEBC", P = 66, K = 54, F = 155 }, { T = "HE", N = "OF-350M", D = "HE", P = 10, F = 710 } },
	KT28 = { { T = "APHE", N = "BR-350A", D = "APHEBC", P = 37, K = 30, F = 155 }, { T = "HE", N = "OF-350M", D = "HE", P = 11, F = 710 } },
	L11 = { { T = "APHE", N = "BR-350A", D = "APHEBC", P = 76, K = 62, F = 155 }, { T = "AP", N = "BR-350SP", D = "AP", P = 88, K = 69 }, { T = "HE", N = "OF-350M", D = "HE", P = 10, F = 710 } },
	F34 = { { T = "APHE", N = "BR-350A", D = "APHEBC", P = 85, K = 69, F = 155 }, { T = "AP", N = "BR-350SP", D = "AP", P = 96, K = 76 }, { T = "APCR", N = "BR-354P", D = "APCR", P = 117, K = 60 }, { T = "HE", N = "OF-350M", D = "HE", P = 10, F = 710 } },
	ZiS5 = { { T = "APHE", N = "BR-350A", D = "APHEBC", P = 85, K = 69, F = 155 }, { T = "AP", N = "BR-350SP", D = "AP", P = 96, K = 76 }, { T = "APCR", N = "BR-354P", D = "APCR", P = 117, K = 60 }, { T = "HE", N = "OF-350M", D = "HE", P = 10, F = 710 } },
	ZiS3Sh = { { T = "APHE", N = "BR-350A", D = "APHEBC", P = 85, K = 69, F = 155 }, { T = "AP", N = "BR-350SP", D = "AP", P = 96, K = 76 }, { T = "APCR", N = "BR-354P", D = "APCR", P = 117, K = 60 }, { T = "HEAT", N = "BP-353A", D = "HEAT", P = 80 }, { T = "HE", N = "OF-350M", D = "HE", P = 10, F = 710 } },
	ZiS3_76 = { { T = "APHE", N = "BR-350A", D = "APHEBC", P = 85, K = 69, F = 155 }, { T = "AP", N = "BR-350SP", D = "AP", P = 96, K = 76 }, { T = "APCR", N = "BR-354P", D = "APCR", P = 117, K = 60 }, { T = "HE", N = "OF-350M", D = "HE", P = 10, F = 710 } },
	D5T = { { T = "APHE", N = "BR-365K", D = "APHE", P = 143, K = 106, F = 164 }, { T = "APCR", N = "BR-365P", D = "APCR", P = 187, K = 122 }, { T = "HE", N = "O-365K", D = "HE", P = 18, F = 741 } },
	-- (WT lists the BR-471 only at 10 m: 205 mm; 100 m is that less the gun's usual fall-off)
	D25T = { { T = "APHE", N = "BR-471", D = "APHE", P = 203, F = 156 }, { T = "HE", N = "OF-471", D = "HE", P = 37, F = 3600 } },
	ML20S = { { T = "APHE", N = "BR-540", D = "APHE", P = 169, K = 152, F = 480 }, { T = "HE", N = "OF-540", D = "HE", P = 49, F = 5900 } },
	M10T = { { T = "HE", N = "OF-530", D = "HE", P = 48, F = 6000 }, { T = "APHE", N = "G-530", D = "SAPCBC", P = 68, K = 60, F = 4700 } },
	B13 = { { T = "APHE", N = "PB-46A", D = "SAPCBC", P = 199, K = 179, F = 1900 }, { T = "HE", N = "OF-46", D = "HE", P = 36, F = 3600 } },
	M13 = { { T = "HE", N = "M-13 rocket", D = "HE-Frag", F = 4900 } },
	-- ---------- USA ----------
	M5_37 = { { T = "AP", N = "M51B1", D = "APCBC", P = 83, K = 59 }, { T = "HE", N = "M63", D = "HE", F = 39 } },
	M6_37 = { { T = "AP", N = "M51B1", D = "APCBC", P = 84, K = 60 }, { T = "HE", N = "M63", D = "HE", F = 39 } },
	-- (M1897: between the M2 and M3 75s it shares rounds with; WT has no page for it)
	M1897 = { { T = "APHE", N = "M61", D = "APCBC-HE (est)", P = 99, K = 81, F = 67 }, { T = "AP", N = "M72", D = "AP (est)", P = 85, K = 65 }, { T = "HE", N = "M48", D = "HE", P = 10, F = 666 } },
	M2_75 = { { T = "APHE", N = "M61", D = "APCBC-HE", P = 95, K = 78, F = 67 }, { T = "AP", N = "M72", D = "AP", P = 82, K = 62 }, { T = "HE", N = "M48", D = "HE", P = 10, F = 666 } },
	M3_75 = { { T = "APHE", N = "M61", D = "APCBC-HE", P = 102, K = 84, F = 67 }, { T = "AP", N = "M72", D = "AP", P = 88, K = 67 }, { T = "HE", N = "M48", D = "HE", P = 10, F = 666 } },
	M1_57 = { { T = "AP", N = "M86", D = "APCBC", P = 118, K = 87 }, { T = "HE", N = "M303", D = "HE", F = 80 } },
	M7_76 = { { T = "APHE", N = "M62", D = "APCBC-HE", P = 146, K = 119, F = 64 }, { T = "AP", N = "M79", D = "AP", P = 132, K = 109 }, { T = "APCR", N = "M93", D = "HVAP", P = 186, K = 146 }, { T = "HE", N = "M42A1", D = "HE", P = 16, F = 390 } },
	M1_76 = { { T = "APHE", N = "M62", D = "APCBC-HE", P = 146, K = 119, F = 64 }, { T = "AP", N = "M79", D = "AP", P = 132, K = 109 }, { T = "APCR", N = "M93", D = "HVAP", P = 186, K = 146 }, { T = "HE", N = "M42A1", D = "HE", P = 16, F = 390 } },
	M3_90 = { { T = "APHE", N = "M82", D = "APCBC-HE", P = 182, K = 155, F = 137 }, { T = "AP", N = "M77", D = "AP", P = 160, K = 135 }, { T = "APCR", N = "M304", D = "HVAP", P = 281, K = 234 }, { T = "HE", N = "M71", D = "HE", P = 20, F = 930 } },
	T15E1 = { { T = "AP", N = "T33", D = "APBC (est)", P = 220 }, { T = "APCR", N = "T30E16", D = "HVAP (est)", P = 304 }, { T = "HE", N = "M71", D = "HE", P = 20, F = 930 } },
	M2A1_105 = { { T = "HEAT", N = "M67", D = "HEAT", P = 130 }, { T = "HE", N = "M1", D = "HE", P = 27, F = 2180 } },
	-- ---------- Britain (lend-lease) ----------
	QF2pdr = { { T = "AP", N = "Shot Mk.1", D = "AP shot", P = 68, K = 37 } },
	-- ---------- Japan ----------
	Type94_37 = { { T = "APHE", N = "Type 94", D = "APHE", P = 33, K = 22, F = 8 }, { T = "HE", N = "Type 94", D = "HE", F = 60 } },
	Type100_37 = { { T = "APHE", N = "Type 1", D = "APHE", P = 44, K = 22, F = 8 }, { T = "HE", N = "Type 94", D = "HE", F = 60 } },
	Type1_37 = { { T = "APHE", N = "Type 1", D = "APHE", P = 54, K = 26, F = 8 }, { T = "HE", N = "Type 94", D = "HE", F = 60 } },
	Type1_47 = { { T = "APHE", N = "Type 1", D = "APHE", P = 75, K = 58, F = 17 }, { T = "HE", N = "Type 1", D = "HE", P = 9, F = 90 } },
	Type97_57 = { { T = "APHE", N = "Type 92", D = "APHE", P = 21, K = 16, F = 50 }, { T = "HEAT", N = "Type 3", D = "HEAT", P = 55 }, { T = "HE", N = "Type 90", D = "HE", F = 250 } },
	Type90_57 = { { T = "APHE", N = "Type 92", D = "APHE", P = 21, K = 16, F = 50 }, { T = "HEAT", N = "Type 3", D = "HEAT", P = 55 }, { T = "HE", N = "Type 90", D = "HE", F = 250 } },
	Type90_75 = { { T = "APHE", N = "Type 1", D = "APHE", P = 101, K = 82, F = 70 }, { T = "HE", N = "Type 94", D = "HE", P = 12, F = 800 } },
	Type38_150 = { { T = "HE", N = "Type 92", D = "HE", P = 50, F = 4500 } },
	Type3_75 = { { T = "APHE", N = "Type 1", D = "APHE", P = 101, K = 82, F = 70 }, { T = "HE", N = "Type 94", D = "HE", P = 12, F = 800 } },
	Type5_75 = { { T = "APHE", N = "Type 1", D = "APHE", P = 146, K = 118, F = 70 }, { T = "HE", N = "Type 90", D = "HE", P = 17, F = 800 } },
	Type5_105 = { { T = "APHE", N = "Type 2", D = "APHE", P = 228, K = 181, F = 330 }, { T = "HE", N = "Experimental HE", D = "HE", P = 30, F = 2200 } },
	-- ---------- France, 1940 ----------
	SA18_37 = { { T = "AP", N = "Mle 1916", D = "AP", P = 14, K = 7 }, { T = "HE", N = "Mle 1916", D = "HE", P = 2, F = 30 } },
	SA38_37 = { { T = "AP", N = "Mle 1938", D = "APC", P = 50, K = 24 }, { T = "HE", N = "Mle 1916", D = "HE", P = 2, F = 30 } },
	SA35_47 = { { T = "APHE", N = "Mle 1936", D = "APHE (est)", P = 60, F = 17 }, { T = "HE", N = "Mle 1932", D = "HE", F = 140 } },
	SA35_75 = { { T = "AP", N = "Mle 1910", D = "AP (est)", P = 40 }, { T = "HE", N = "Mle 1915", D = "HE", F = 750 } },
}
-- each round's fall-off: (100 m pen - 1,000 m pen) spread over 900 m, as mm lost per 100 studs (~330 m)
for _, list in C.Ammo do
	for _, r in list do
		if r.K and r.P and r.T ~= "HE" and r.T ~= "HEAT" then r.Drop = math.max(0, r.P - r.K) / 900 * 330 end
	end
end
-- MUZZLE VELOCITY (m/s) of every round, by gun and type (the WT / historical figures): V on each round, for
-- shell flight time and drop. The map scale is ~3.3 m to the stud (100 studs ~ 330 m): VelStuds = V / 3.3.
C.MPS_PER_STUD = 3.3
local VEL = {
	KwK30 = { AP = 780, APCR = 1050, HE = 900 }, KwK36_37 = { APHE = 745, APCR = 1020, HE = 745 }, KwK38t = { AP = 750, APCR = 1040, HE = 690 },
	Pak36t_47 = { APHE = 775, APCR = 1080, HE = 600 }, KwK39_50 = { APHE = 835, APCR = 1180, HE = 550 }, Pak38 = { APHE = 835, APCR = 1180, HE = 550 },
	KwK37_75 = { APHE = 385, HEAT = 450, HE = 420 }, StuK37 = { APHE = 385, HEAT = 450, HE = 420 }, KwK37_75N = { APHE = 385, HEAT = 450, HE = 420 },
	KwK40_43 = { APHE = 740, APCR = 920, HEAT = 450, HE = 550 }, StuK40_43 = { APHE = 740, APCR = 920, HEAT = 450, HE = 550 },
	KwK40_48 = { APHE = 790, APCR = 990, HEAT = 450, HE = 550 }, StuK40_48 = { APHE = 790, APCR = 990, HEAT = 450, HE = 550 },
	PaK39 = { APHE = 790, APCR = 990, HE = 550 }, Pak40 = { APHE = 792, APCR = 933, HE = 550 },
	KwK42 = { APHE = 925, APCR = 1120, HE = 700 }, PaK42 = { APHE = 925, APCR = 1120, HE = 700 },
	KwK36_88 = { APHE = 773, APCR = 930, HEAT = 600, HE = 820 }, Flak36_88 = { APHE = 773, APCR = 930, HE = 820 },
	KwK43 = { APHE = 1000, APCR = 1130, HEAT = 600, HE = 750 }, PaK43 = { APHE = 1000, APCR = 1130, HEAT = 600, HE = 750 },
	PaK44 = { APHE = 920, HE = 750 }, StuH42_105 = { HEAT = 470, APHE = 470, HE = 470 }, H40_105 = { HEAT = 450, HE = 450 },
	LeFH18 = { HE = 470 }, sIG33 = { HE = 240, HEAT = 280 }, M41_75 = { AP = 450, HEAT = 450, HE = 450 },
	K20_45 = { APHE = 760, AP = 757, APCR = 985, HE = 335 }, TNSh20 = { AP = 800, HE = 800 },
	KT28 = { APHE = 381, HE = 387 }, L11 = { APHE = 612, AP = 612, HE = 680 },
	F34 = { APHE = 662, AP = 662, APCR = 950, HE = 680 }, ZiS5 = { APHE = 662, AP = 662, APCR = 950, HE = 680 },
	ZiS3Sh = { APHE = 662, AP = 662, APCR = 950, HEAT = 355, HE = 680 }, ZiS3_76 = { APHE = 662, AP = 662, APCR = 950, HE = 680 },
	L10 = { APHE = 555, HE = 580 },
	D5T = { APHE = 792, APCR = 1050, HE = 785 }, D25T = { APHE = 800, HE = 800 }, ML20S = { APHE = 600, HE = 600 },
	M10T = { HE = 432, APHE = 432 }, B13 = { APHE = 870, HE = 870 }, M13 = { HE = 355 },
	M5_37 = { AP = 884, HE = 792 }, M6_37 = { AP = 884, HE = 792 },
	M1897 = { APHE = 610, AP = 619, HE = 463 }, M2_75 = { APHE = 588, AP = 588, HE = 464 }, M3_75 = { APHE = 618, AP = 619, HE = 463 },
	M1_57 = { AP = 853, HE = 820 }, M7_76 = { APHE = 792, AP = 792, APCR = 1036, HE = 800 }, M1_76 = { APHE = 792, AP = 792, APCR = 1036, HE = 800 },
	M3_90 = { APHE = 810, AP = 822, APCR = 1021, HE = 823 }, T15E1 = { AP = 975, APCR = 1143, HE = 853 }, M2A1_105 = { HEAT = 381, HE = 472 },
	QF2pdr = { AP = 792 },
	Type94_37 = { APHE = 700, HE = 700 }, Type100_37 = { APHE = 700, HE = 700 }, Type1_37 = { APHE = 780, HE = 780 }, Type1_47 = { APHE = 830, HE = 830 },
	Type97_57 = { APHE = 350, HEAT = 350, HE = 350 }, Type90_57 = { APHE = 350, HEAT = 350, HE = 350 }, Type90_75 = { APHE = 680, HE = 680 }, Type38_150 = { HE = 275 },
	Type3_75 = { APHE = 680, HE = 680 }, Type5_75 = { APHE = 850, HE = 850 }, Type5_105 = { APHE = 900, HE = 900 },
	SA18_37 = { AP = 388, HE = 388 }, SA38_37 = { AP = 701, HE = 701 }, SA35_47 = { APHE = 660, HE = 660 }, SA35_75 = { AP = 470, HE = 470 },
}
C.Velocities = VEL
for id, list in C.Ammo do
	local vt = VEL[id]
	if vt then for _, r in list do r.V = r.V or vt[r.T] end end
	local g = C.Guns[id]
	if g and vt then
		-- the gun's own figure: its first kinetic round's velocity
		for _, r in list do if r.V and r.T ~= "HE" and r.T ~= "HEAT" then g.Vel = r.V break end end
		g.Vel = g.Vel or (list[1] and list[1].V)
	end
end
-- the gun's headline Pen / Drop follow its first kinetic round
for id, list in C.Ammo do
	local g = C.Guns[id]
	if g then
		for _, r in list do
			if r.P and (r.T == "AP" or r.T == "APHE" or r.T == "APCR") then
				g.Pen = r.P; if r.Drop then g.Drop = r.Drop end
				break
			end
		end
	end
end
-- the round a gun fires as `shell` (nil: no such round in this gun's real list)
function C.Round(gunId, shell)
	local g = C.Guns[gunId] or gunId
	local key
	if type(gunId) == "string" then key = gunId else for k, v in C.Guns do if v == g then key = k break end end end
	local list = key and C.Ammo[key]
	if not list then return nil end
	for _, r in list do if r.T == shell then return r end end
	return nil
end
-- which shells a gun carries
function C.ShellsFor(gunId, faction)
	local g = C.Guns[gunId] or gunId
	if type(g) ~= "table" then return { "AP" } end
	-- its real ammunition list, when we have it
	local key
	if type(gunId) == "string" then key = gunId else for k, v in C.Guns do if v == g then key = k break end end end
	if key and C.Ammo[key] then
		local out = {}
		for _, r in C.Ammo[key] do if not table.find(out, r.T) then table.insert(out, r.T) end end
		return out
	end
	if g.Shells then return table.clone(g.Shells) end
	local out = {}
	if g.HEAT then table.insert(out, "HEAT")
	elseif (g.Cal or 0) >= 37 and (faction == "Germany" or faction == "USSR" or faction == "Japan") then table.insert(out, "APHE")
	else table.insert(out, "AP") end
	if (g.Cal or 0) >= 37 then table.insert(out, "HE") end
	if not g.HEAT and (g.Cal or 0) >= 37 and (g.Cal or 0) <= 76 and (faction == "Germany" or faction == "USSR") then table.insert(out, "APCR") end
	return out
end
-- ---------------- ammunition families ----------------
-- The round's real designation (D) decides how it behaves, beyond its penetration figures:
--   AP     solid shot, no caps: the plain cone of spall; can SHATTER on a plate it only just gets through
--   APC    an armour-piercing cap on the nose: resists shatter, bites better on slopes
--   APBC   a ballistic cap (windshield): less drag - keeps its penetration further out
--   APCBC  both caps: no shatter, better on slopes, less drag (the late-war standard)
--   APHE   any of those with a bursting charge (APHE, APHEBC, APC-HE, APCBC-HE): fuse delay, then a burst
--   APCR   a tungsten core in a light carrier (HVAP): huge penetration close in, loses it fast, poor on slopes
--   APDS   a tungsten core in a discarded sabot: very fast and flat-shooting, poor on slopes, little spall
-- Combat.Interior throws each family's own fragments; Battle.ShellHit applies shatter.
C.FAMILY_BEHAVIOUR = {
	AP = { Shatter = true }, APBC = { Shatter = true, BCap = true }, APC = { Cap = true }, APCBC = { Cap = true, BCap = true },
	APHE = { Shatter = true }, APHEBC = { Shatter = true, BCap = true }, APCHE = { Cap = true }, APCBCHE = { Cap = true, BCap = true },
	APCR = { Core = true }, APDS = { Core = true, Sabot = true },
}
function C.FamilyOf(T, D)
	local d = string.upper(tostring(D or "")):gsub("%s*%(EST%)", "")
	if T == "HE" then return "HE", "HE" end
	if T == "HEAT" then return "HEAT", "HEAT" end
	if d:find("APDS") then return "APDS", "APDS" end
	if T == "APCR" or d:find("HVAP") or d:find("APCR") then return "APCR", "APCR" end
	-- (with a bursting charge: the APHE family, in its capped forms)
	if T == "APHE" or d:find("HE") then
		if d:find("APCBC") then return "APHE", "APCBCHE" end
		if d:find("APC") then return "APHE", "APCHE" end
		if d:find("APHEBC") then return "APHE", "APHEBC" end
		return "APHE", "APHE"
	end
	if d:find("APCBC") then return "APCBC", "APCBC" end
	if d:find("APBC") then return "APBC", "APBC" end
	if d:find("APC") then return "APC", "APC" end
	return "AP", "AP"
end
-- the gun's numbers as fired with a given shell
local shellCache = {}
function C.ShellGun(gunId, shell)
	local g = C.Guns[gunId] or gunId
	if type(g) ~= "table" or not shell or not C.Shells[shell] then return g end
	shellCache[g] = shellCache[g] or {}
	if shellCache[g][shell] then return shellCache[g][shell] end
	local m = C.Shells[shell]
	local v = table.clone(g)
	v.Shell = shell
	local r = C.Round(gunId, shell)
	if m.HEPen then
		-- HE barely scratches armour (about a seventh of its calibre), but blasts everything around it
		v.Pen = (r and r.P) or math.floor((g.Cal or 50) * 0.15 + 0.5); v.Drop = 0; v.HEShell = true
	else
		v.Pen = (r and r.P) or math.floor(g.Pen * m.Pen + 0.5); v.Drop = (r and r.Drop) or (g.Drop or 6) * m.Drop
	end
	v.Dmg = g.Dmg * m.Dmg
	v.NormMul, v.RicoShift, v.SlopePow, v.Blast, v.ModuleMul = m.NormMul, m.RicoShift, m.SlopePow, m.Blast, m.Module
	-- the real round: its name, what it is, and its bursting charge
	if r then
		v.RoundName, v.RoundDesc, v.Filler = r.N, r.D, r.F
		v.Velocity = r.V or g.Vel; v.VelStuds = v.Velocity and v.Velocity / C.MPS_PER_STUD
		if shell == "HEAT" then v.HEAT = true; v.Drop = 0 end
		-- (a hollow-charge gun firing its kinetic round: that round falls off with range and slopes like any other)
		if shell ~= "HEAT" then v.HEAT = nil end
	elseif shell == "APHE" then
		v.Filler = math.floor((g.Cal or 50) ^ 3 / 9000 + 0.5)       -- (generic: grows with the cube of the calibre)
	elseif shell == "HE" then
		v.Filler = math.floor((g.Cal or 50) ^ 3 / 600 + 0.5)
	end
	-- the family: how the round behaves (caps, core, sabot) - Interior / ShellHit read v.Family and the flags
	local fam, kind = C.FamilyOf(shell, r and r.D)
	v.Family, v.FamilyKind = fam, kind
	local b = C.FAMILY_BEHAVIOUR[kind] or {}
	v.Capped, v.BCap, v.CanShatter, v.Sabot = b.Cap, b.BCap, b.Shatter, b.Sabot
	-- (a cap bites on a sloped plate: it turns the nose into the plate a little more)
	if b.Cap then v.NormMul = math.min(1.3, (v.NormMul or 1) * 1.12) end
	-- (a ballistic cap keeps the speed up: where the wiki gives no 1,000 m figure, the fall-off is a fifth less)
	if b.BCap and not (r and r.K) then v.Drop = (v.Drop or 0) * 0.8 end
	-- (the APDS dart: flat-shooting - it holds its penetration far better than an APCR core - but it doesn't
	-- normalise and glances off slopes early)
	if b.Sabot then
		v.NormMul = 0.45; v.RicoShift = -6; v.SlopePow = 1.2
		if not (r and r.K) then v.Drop = (g.Drop or 6) * 0.7 end
	end
	-- the name the player sees on a hit
	v.RoundLabel = (r and r.D and tostring(r.D):gsub("%s*%(est%)", "")) or shell
	shellCache[g][shell] = v
	return v
end
function C.Rarity(id) for _, r in C.Rarities do if r.Id == id then return r end end end
-- tanks that can come out of this nation's crate
function C.Pool(faction)
	local pool = {}
	for id, t in C.Tanks do if C.Rarity(t.Rarity) and (not faction or t.Faction == faction) then table.insert(pool, id) end end
	table.sort(pool)
	return pool
end
-- how many were built (approximate wartime production; Note overrides the wording). Shown on the crate card for
-- Rare and better pulls, so a rare pull reads as rare in history, not just rare in the crate.
C.Built = {
	-- US
	M2A4 = { 375 }, M3Stuart = { 5811 }, LVT = { 510, "About 510 LVT(A)-1s built" }, M3GMC = { 2202 }, M3Lee = { 6258 },
	M4A1 = { 6281 }, M4S = { 6748 }, M4A2 = { 8053 }, M4A3E8 = { 2600 }, M24 = { 4731 }, M10 = { 6706 }, M18 = { 2507 },
	M36 = { 2324 }, M7 = { 3490 }, Jumbo75 = { 254, "Only 254 built" }, Jumbo = { 254, "One of 254 Jumbos - only a handful re-gunned with the 76 mm" },
	M4A1_76W = { 3400 }, M4A3_76W = { 1400, "About 1,400 built on the old narrow suspension" }, M26 = { 2212 }, T26E4 = { 25, "Only 25 built - and just one or two ever saw combat" },
	-- USSR
	T60 = { 5920 }, T26 = { 11000 }, BT5 = { 2108 }, BT7 = { 5700 }, SU76M = { 11500 }, T3485 = { 22500, "About 22,500 built during the war" },
	Valentine = { 8275, "8,275 built - about 3,800 of them sent to the USSR" }, MatildaII = { 2987, "2,987 built - about 900 sent to the USSR" },
	T34_1940 = { 400, "Only about 400 built with the short L-11 gun" }, T34 = { 35000, "One of about 35,000 T-34/76s" },
	T34_1942 = { 35000, "One of about 35,000 T-34/76s" }, T34_1943 = { 35000, "One of about 35,000 T-34/76s" },
	T28 = { 503 }, KV85 = { 148 }, KV1 = { 4500, "One of about 4,500 KV-1s" }, KV1Z = { 4500, "One of about 4,500 KV-1s" },
	KV2 = { 334 }, BM13 = { 6800, "About 6,800 'Katyusha' launchers built" }, T35 = { 61 }, SMK = { 1 }, IS1 = { 207, "One of about 200 IS-1s" }, IS2 = { 3850 },
	ISU152 = { 3200 }, SU100Y = { 1 },
	-- Germany
	PzII = { 1850 }, Pz38t = { 1414 }, PzIIIE = { 96 }, PzIIIJ1 = { 1067 }, PzIIIL = { 653 }, PzIIIM = { 250 }, PzIIIN = { 700 },
	PzJgI = { 202 }, Hetzer = { 2800 }, Marder3H = { 418 }, Marder2 = { 650 }, StuGF = { 366 }, StuG = { 830, "About 830 short-gun StuGs built" },
	Puma = { 101 }, PzIV70 = { 1200 }, JgPzIV = { 769 }, PzIVF2 = { 175 }, PzIVG = { 1687 }, PzIVH = { 3774 }, PzIVJ = { 3100 },
	PzIV = { 1100, "About 1,100 short-gun Panzer IVs built" }, Panther = { 842 }, PantherA = { 2200 }, PantherG = { 2950 },
	Nashorn = { 494 }, Wespe = { 676 }, Bison = { 38 }, StuGG = { 7700 }, StuH42 = { 1200 }, Tiger = { 1347 }, TigerE = { 1347 },
	Jagdpanther = { 415 }, Sturmtiger = { 18 }, Ferdinand = { 91 }, PantherSperber = { 60, "Only a few dozen Panthers got the Sperber night sight" },
	TigerII = { 492 }, Sdkfz251_22 = { 300, "Only a few hundred built, in the last months of the war" }, PW42 = { 300 }, Jagdtiger = { 80 },
	PzIVC = { 134 }, PzI = { 1500, "About 1,500 built - over 500 still in the front line for France in 1940" },
	SU152 = { 670, "Only 670 built, all in 1943 - the first regiments reached Kursk in July" }, T70 = { 8226 },
	M4A1DD = { 0, "Of the 29 launched off Omaha by the 741st Tank Battalion, 27 sank - only two swam ashore" }, StuIG33B = { 24, "Only 24 built - the first 12 went straight to Stalingrad in October 1942" },
}
local function commas(n) local s = tostring(math.floor(n)); return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
function C.BuiltText(id)
	local b = C.Built[id]
	if not b then return nil end
	if b[2] then return b[2] end
	local n = b[1]
	if n <= 1 then return "The only one ever built" end
	if n <= 12 then return "Only " .. n .. " ever built" end
	if n <= 1000 then return "Only about " .. commas(n) .. " built" end
	return "About " .. commas(n) .. " built"
end
-- roof machine guns: the pintle / cupola-ring MG on the turret roof, worked by the commander and turning all the
-- way round (the model's own gun is the mount "RoofMG" in the template's Secondary folder)
do
	local ROOF = {
		-- the .50 cal Browning M2 on the US turrets
		M26 = "M2HB", T26E4 = "M2HB", M24 = "M2HB", M4A2 = "M2HB", M4A3E8 = "M2HB", M4A3_76W = "M2HB", M4A1_76W = "M2HB",
		Jumbo = "M2HB", Jumbo75 = "M2HB", M10 = "M2HB", M36 = "M2HB", M18 = "M2HB",
		-- the MG 34 on the German cupola's Fliegerbeschussgeraet ring
		PzIIIM = "MG34", PzIIIN = "MG34", PzIVJ = "MG34", PantherA = "MG34", PantherG = "MG34", PantherSperber = "MG34",
		TigerE = "MG34", TigerII = "MG34",
		-- the IS-2's 12.7 mm DShK on the loader's hatch
		IS2 = "DShK",
	}
	for id, w in ROOF do
		local t = C.Tanks[id]
		if t then
			t.Secondary = t.Secondary or {}
			table.insert(t.Secondary, { Kind = "MGTurret", Mount = "RoofMG", OnTurret = true, Arc = { 0, 180 }, Weapon = w, Roof = true })
		end
	end
end
-- the ADMIN BOX: given out from the admin panel only (never sold, never in CrateOrder). It holds every
-- Legendary, Mythic, Unique and Exotic vehicle, and nothing else; the band is rolled at the normal odds
-- between those four rarities.
-- ================= the Japanese tank tree (playable in "The Rising Sun" sub-campaign) =================
-- what Japan fielded, and what it built too late or only as prototypes: the sub-campaign's "what if" battles
C.Guns.Type1_37   = { Name = "37 mm Type 1",       Cal = 37,  Pen = 50,  Drop = 6,    Dmg = 27, HE = 0.4, Reload = 4.2 }
C.Guns.Type3_75   = { Name = "75 mm Type 3",       Cal = 75,  Pen = 80,  Drop = 6.4,  Dmg = 52, HE = 1.1, Reload = 5.5 }
C.Guns.Type5_75   = { Name = "75 mm Type 5",       Cal = 75,  Pen = 122, Drop = 8.5,  Dmg = 55, HE = 1.0, Reload = 5.8 }
C.Guns.Type38_120 = { Name = "120 mm Type 38 howitzer", Cal = 120, Pen = 60, Drop = 3.0, Dmg = 95, HE = 1.8, Reload = 11 }
C.Armour.ChiHe = A({ Front = { 50, 10 }, Driver = { 50, 10, Weak = true }, Lower = { 50, 20 }, Side = { 25, 0 }, Rear = { 20, 0 }, Top = 12, DriverSide = 1 },
                   { Front = { 50, 0 }, Mantlet = { 50, 0 }, Side = { 25, 10 }, Rear = { 25, 10 }, Roof = 12 })
C.Armour.ChiNu = A({ Front = { 50, 10 }, Driver = { 50, 10, Weak = true }, Lower = { 50, 20 }, Side = { 25, 0 }, Rear = { 20, 0 }, Top = 12, DriverSide = 1 },
                   { Front = { 50, 0 }, Mantlet = { 50, 0 }, Side = { 25, 10 }, Rear = { 25, 10 }, Roof = 12 })
C.Armour.KaMi  = A({ Front = { 12, 30 }, Driver = { 12, 20, Weak = true }, Lower = { 12, 30 }, Side = { 10, 0 }, Rear = { 8, 0 }, Top = 6, DriverSide = 1 },
                   { Front = { 12, 10 }, Mantlet = { 12, 0 }, Side = { 12, 0 }, Rear = { 12, 0 }, Roof = 6 })
C.Armour.KaChi = A({ Front = { 50, 20 }, Driver = { 50, 10, Weak = true }, Lower = { 40, 20 }, Side = { 20, 0 }, Rear = { 20, 0 }, Top = 10, DriverSide = 1 },
                   { Front = { 50, 0 }, Mantlet = { 50, 0 }, Side = { 25, 10 }, Rear = { 25, 10 }, Roof = 10 })
C.Armour.ChiTo = A({ Front = { 75, 10 }, Driver = { 75, 10, Weak = true }, Lower = { 50, 20 }, Side = { 35, 0 }, Rear = { 25, 0 }, Top = 12, DriverSide = 1 },
                   { Front = { 75, 0 }, Mantlet = { 75, 0 }, Side = { 50, 10 }, Rear = { 50, 10 }, Roof = 12 })
C.Armour.ChiRi = A({ Front = { 75, 15 }, Driver = { 75, 10, Weak = true }, Lower = { 50, 20 }, Side = { 35, 0 }, Rear = { 35, 0 }, Top = 15, DriverSide = 1 },
                   { Front = { 75, 0 }, Mantlet = { 75, 0 }, Side = { 50, 10 }, Rear = { 50, 10 }, Roof = 15 })
C.Armour.OI    = A({ Front = { 150, 0 }, Driver = { 150, 0, Weak = true }, Lower = { 100, 15 }, Side = { 70, 0 }, Rear = { 70, 0 }, Top = 25, DriverSide = 1 },
                   { Front = { 150, 0 }, Mantlet = { 150, 0 }, Side = { 75, 0 }, Rear = { 75, 0 }, Roof = 25 })
C.Tanks.ChiHaKai = { Name = "Type 97 Chi-Ha Kai", Short = "Chi-Ha Kai", Faction = "Japan", Type = "Medium", Template = "ChiHaKai_Small", Rarity = "Uncommon",
	Health = 92, Speed = 11.5, Traverse = 26, Gun = "Type1_47", Armour = "ChiHa", Year = 1942,
	Blurb = "The Chi-Ha with the new 'Shinhoto' turret and a 47 mm high-velocity gun - the answer to the M3 Stuart." }
C.Tanks.ChiHe = { Name = "Type 1 Chi-He", Short = "Chi-He", Faction = "Japan", Type = "Medium", Template = "ChiHe_Small", Rarity = "Epic",
	Health = 100, Speed = 13, Traverse = 26, Gun = "Type1_47", Armour = "ChiHe", Year = 1943,
	Blurb = "A welded, 50 mm-faced Chi-Ha successor. Most were held back in Japan for the defence of the home islands." }
C.Tanks.ChiNu = { Name = "Type 3 Chi-Nu", Short = "Chi-Nu", Faction = "Japan", Type = "Medium", Template = "ChiNu_Small", Rarity = "Epic",
	Health = 105, Speed = 12, Traverse = 24, Gun = "Type3_75", Armour = "ChiNu", Year = 1944,
	Blurb = "Japan's answer to the Sherman: a 75 mm field gun in a big turret on the Chi-He hull. Kept at home for the final battle that never came." }
C.Tanks.KaMi = { Name = "Type 2 Ka-Mi", Short = "Ka-Mi", Faction = "Japan", Type = "Light", Template = "KaMi_Small", Rarity = "Rare",
	Health = 60, Speed = 10, Traverse = 30, Gun = "Type1_37", Armour = "KaMi", Year = 1942,
	Blurb = "The Navy's swimming tank: pontoons fore and aft let it come ashore from the sea. Fought on Saipan and Kwajalein." }
C.Tanks.KaChi = { Name = "Type 3 Ka-Chi", Short = "Ka-Chi", Faction = "Japan", Type = "Medium", Template = "KaChi_Small", Rarity = "Epic",
	Health = 85, Speed = 9.5, Traverse = 24, Gun = "Type1_47", Armour = "KaChi", Year = 1943,
	Blurb = "A bigger amphibious tank on the Chi-He's running gear, with a 47 mm gun - built to be launched from submarines." }
C.Tanks.ChiTo = { Name = "Type 4 Chi-To", Short = "Chi-To", Faction = "Japan", Type = "Medium", Template = "ChiTo_Small", Rarity = "Mythic",
	Health = 115, Speed = 12.5, Traverse = 22, Gun = "Type5_75", Armour = "ChiTo", Year = 1945,
	Blurb = "Japan's best tank to be finished: 75 mm of armour and a long 75 mm anti-tank gun. Only two were completed before the surrender." }
C.Tanks.ChiRi = { Name = "Type 5 Chi-Ri", Short = "Chi-Ri", Faction = "Japan", Type = "Medium", Template = "ChiRi_Small", Rarity = "Mythic",
	Health = 125, Speed = 11.5, Traverse = 20, Gun = "Type5_75", Armour = "ChiRi", Year = 1945,
	Blurb = "A 37-tonne giant with an autoloading 75 mm. A single unfinished prototype - here it reaches the front." }
C.Tanks.OI = { Name = "O-I super-heavy tank", Short = "O-I", Faction = "Japan", Type = "Heavy", Template = "OI_Small", Rarity = "Mythic",
	Health = 180, Speed = 7, Traverse = 12, Gun = "Type38_120", Armour = "OI", Year = 1945,
	-- the front pair of sub-turrets (a 47 mm on the right, a machine gun on the left) and a machine gun aft,
	-- each picking its own targets
	Secondary = { { Kind = "MGTurret", Mount = "Gun47", Arc = { -45, 95 }, Weapon = "Type1_47" },
		{ Kind = "MGTurret", Mount = "MGFront", Arc = { 45, 95 }, Weapon = "Type97MG" },
		{ Kind = "MGTurret", Mount = "MGRear", Rest = 180, Arc = { 180, 110 }, Weapon = "Type97MG" } },
	Blurb = "A 100-tonne, three-turreted fortress planned for the invasion of the Soviet Union. Whether one was ever finished is still argued." }
C.Built.ChiHaKai = { 930, "About 930 built" }; C.Built.ChiHe = { 170, "About 170 built" }; C.Built.ChiNu = { 166, "About 166 built" }
C.Built.KaMi = { 184, "About 184 built" }; C.Built.KaChi = { 19, "Only 19 built" }; C.Built.ChiTo = { 2, "Only two were finished" }
C.Built.ChiRi = { 1, "One unfinished prototype" }; C.Built.OI = { 1, "A single prototype - if that" }
-- the Type 5 Ho-Ri (War Thunder's "Ho-Ri Production"): the Chi-Ri chassis with a fixed casemate at the rear and
-- the 105 mm Type 5 gun - 228 mm of penetration at 100 m (Type 2 APHE), 200-225 mm on the casemate front
C.Guns.Type5_105 = { Name = "105 mm Type 5", Cal = 105, Pen = 228, Drop = 8.2, Dmg = 85, HE = 1.4, Reload = 9.5 }
C.Armour.HoRi = A({ Front = { 120, 45 }, Driver = { 120, 45, Weak = true }, Lower = { 120, 8 }, Side = { 35, 0 }, Rear = { 20, 0 }, Top = 20, DriverSide = 1 },
                  { Front = { 200, 10 }, Mantlet = { 200, 0 }, Side = { 75, 17 }, Rear = { 35, 0 }, Roof = 20 })
C.Tanks.HoRi = { Name = "Type 5 Ho-Ri", Short = "Ho-Ri", Faction = "Japan", Type = "TD", Template = "HoRi_Small", Rarity = "Unique",
	Health = 160, Speed = 9, Traverse = 10, Gun = "Type5_105", Armour = "HoRi", Year = 1945, Casemate = 18, Elev = 25, NoHatch = true, Depress = 10,
	-- (gunner left of the breech at his sight, loader behind it on the right: seen through the roof opening)
	InnerCrew = { Scale = 0.45, { Role = "Gunner", Pos = Vector3.new(-0.8, 1.727, 3.12), Yaw = -12 }, { Role = "Loader", Pos = Vector3.new(0.74, 1.727, 3.5), Yaw = 38 } },
	Blurb = "Japan's answer to the Jagdtiger: the long 105 mm Type 5 in a 200 mm-faced casemate on the Chi-Ri chassis. Never finished - here it fights." }
-- Heavy Tank No.6: the Tiger I (chassis 250455) Japan bought in 1943 for 640,000 marks. It never left Germany -
-- no submarine could get it through - and was lent back to the SS. Here it made the voyage.
C.Tanks.TigerJP = { Name = "Heavy Tank No.6", Short = "No.6", Faction = "Japan", Type = "Heavy", Template = "TigerJP_Small", Rarity = "Mythic",
	Health = 185, Speed = 9.5, Traverse = 12, Gun = "KwK36_88", Armour = "Tiger", Year = 1944,
	Blurb = "The Tiger I that Japan bought from Germany in 1943 to copy at home. Paid for in full, it never reached Japan - in this war it did: 100 mm of armour and the 88 mm KwK 36." }
C.Built.HoRi = { 1, "Never built - a prototype was under way at the surrender" }
C.Built.TigerJP = { 1, "The one Tiger Japan bought" }
-- the older Japanese tanks become crate tanks too (they still turn up as enemies on the US fronts)
for id, r in { Type89 = "Common", HaGo = "Common", KeNi = "Uncommon", ChiHa = "Uncommon", HoNi = "Epic" } do C.Tanks[id].Rarity = r end
C.Crates.Japan = { Name = "Imperial Supply Crate" }
C.Defaults.Japan = "HaGo"
-- one crate for every battle of the sub-campaign. The early ones hold the 1942 tanks at their usual bands;
-- as the war goes on the old light tanks drop out (the Ha-Go and Type 89 after Saipan, every Common by Luzon,
-- everything below Rare by Shuri) and the last three home-island crates are Epic and rarer only.
do
	local JP = {
		{ "JGuadalcanal", "Rising Sun Crate", 450, { Type89 = "Common", HaGo = "Common", ChiHa = "Uncommon", KeNi = "Uncommon", ChiHaKai = "Uncommon", KaMi = "Uncommon", HoNi = "Epic" } },
		{ "JBuna", "Buna-Gona Crate", 490, { Type89 = "Common", HaGo = "Common", ChiHa = "Common", KeNi = "Uncommon", ChiHaKai = "Uncommon", KaMi = "Uncommon", HoNi = "Epic" } },
		{ "JSaipan", "Saipan Crate", 530, { HaGo = "Common", ChiHa = "Common", KeNi = "Uncommon", ChiHaKai = "Uncommon", KaMi = "Uncommon", HoNi = "Rare", ChiHe = "Rare", KaChi = "Epic" } },
		{ "JPeleliu", "Peleliu Crate", 570, { ChiHa = "Common", KeNi = "Uncommon", ChiHaKai = "Uncommon", KaMi = "Uncommon", HoNi = "Rare", ChiHe = "Rare", KaChi = "Epic", ChiNu = "Epic" } },
		{ "JLeyte", "Leyte Crate", 610, { ChiHaKai = "Common", KeNi = "Uncommon", KaMi = "Uncommon", ChiHe = "Uncommon", HoNi = "Rare", KaChi = "Rare", ChiNu = "Epic", TigerJP = "Mythic" } },
		{ "JLuzon", "Luzon Crate", 650, { ChiHaKai = "Uncommon", ChiHe = "Uncommon", HoNi = "Rare", KaChi = "Rare", ChiNu = "Epic", HoRo = "Epic", ChiTo = "Legendary", TigerJP = "Mythic" } },
		{ "JIwoJima", "Iwo Jima Crate", 700, { ChiHaKai = "Uncommon", ChiHe = "Rare", HoNi = "Rare", KaChi = "Rare", ChiNu = "Epic", ChiTo = "Legendary", TigerJP = "Mythic" } },
		{ "JShuri", "Ketsu-Go Crate", 800, { ChiHe = "Rare", HoNi = "Rare", KaChi = "Rare", ChiNu = "Epic", ChiTo = "Epic", ChiRi = "Legendary", TigerJP = "Mythic", OI = "Mythic", HoRi = "Unique" } },
		{ "JKyushu", "Olympic Crate", 860, { ChiHe = "Rare", KaChi = "Rare", ChiNu = "Epic", ChiTo = "Epic", HoRo = "Epic", ChiRi = "Legendary", TigerJP = "Mythic", OI = "Mythic", HoRi = "Unique" } },
		{ "JNagasaki", "Nagasaki Crate", 920, { ChiNu = "Epic", ChiTo = "Epic", ChiRi = "Legendary", TigerJP = "Legendary", OI = "Mythic", HoRi = "Unique" } },
		{ "JHiroshima", "Hiroshima Crate", 980, { ChiNu = "Epic", ChiTo = "Epic", ChiRi = "Epic", TigerJP = "Legendary", OI = "Mythic", HoRi = "Unique" } },
		{ "JTokyo", "Coronet Crate", 1050, { ChiNu = "Epic", ChiTo = "Epic", ChiRi = "Epic", TigerJP = "Legendary", OI = "Legendary", HoRi = "Unique" } },
	}
	for _, e in JP do
		local pool = {}
		for id in e[4] do if C.Tanks[id] then table.insert(pool, id) end end
		table.sort(pool)
		C.AreaCrates[e[1]] = { Name = e[2], Faction = "Japan", Price = e[3], Pool = pool, Rarity = e[4] }
		table.insert(C.CrateOrder, e[1])
	end
end
-- German heavies that had no crate: the Tiger (H1) with the Stalingrad relief (s.Pz.Abt. 503 on the Don,
-- winter 1942-43); the Panther, the Ferdinand / Elefant and the Sturmtiger in the last-year crate
do
	local add = { Stalingrad = { Tiger = "Legendary" }, Vienna = { Panther = "Epic", Ferdinand = "Mythic", Sturmtiger = "Mythic" } }
	for crate, list in add do
		local cr = C.AreaCrates[crate]
		for id, r in list do
			if cr and C.Tanks[id] and not table.find(cr.Pool, id) then
				table.insert(cr.Pool, id); cr.Rarity = cr.Rarity or {}; cr.Rarity[id] = r
			end
		end
	end
end
do
	local HI = { Legendary = true, Mythic = true, Unique = true, Exotic = true }
	local pool = {}
	for id, t in C.Tanks do if HI[t.Rarity] and not t.Hidden then table.insert(pool, id) end end
	table.sort(pool)
	C.AreaCrates.AdminBox = { Name = "Admin Box", Pool = pool, Admin = true, MinRarity = "Legendary" }
	-- the Japanese campaign's own admin box: its Legendary-and-rarer vehicles only (uses the same admin boxes)
	local jp = {}
	for _, id in pool do if C.Tanks[id].Faction == "Japan" then table.insert(jp, id) end end
	C.AreaCrates.AdminBoxJapan = { Name = "Imperial Admin Box", Faction = "Japan", Pool = jp, Admin = true, MinRarity = "Legendary" }
end
-- the derived HUD / garage numbers again, for the tanks added after the first pass (the Japanese tree, the
-- Ho-Ri, No.6...): their stat bars read 0 mm armour and 0 mm penetration. Only fills what is missing.
for id, t in C.Tanks do
	t.Id = t.Id or id
	local g = t.Gun and C.Guns[t.Gun]
	if g then
		t.Reload = t.Reload or g.Reload; t.Power = t.Power or g.HE; t.Caliber = t.Caliber or g.Cal; t.Pen = t.Pen or g.Pen
	end
	local a = C.Armour[t.Armour]
	if a and a.Hull and t.FrontArmour == nil then
		local function eff(p) return p and math.floor(p[1] / math.cos(math.rad(p[2] or 0)) + 0.5) or 0 end
		t.FrontArmour = math.max(eff(a.Hull.Front), eff(a.Hull.Driver))
		t.SideArmour = t.SideArmour or (a.Hull.Side and a.Hull.Side[1]) or 0
	end
end
-- ---------- RARITY REBALANCE (by how each tank performs in this game, not how many were built) ----------
-- Inside each crate a stronger tank is never an easier pull than a weaker one. Per crate, in campaign order.
C.RarityRebalance = {
	{ "Pacific",      { LVT = "Uncommon" } },
	{ "Leningrad",    { KV1Z = "Epic" } },
	{ "Paris",        { PzIVC = "Rare" } },
	{ "Moscow",       { BM13 = "Rare", T34 = "Rare" } },   -- (the T-35 stays Unique: a few of the 61 fought before Moscow, winter 1941-42)
	{ "Stalingrad",   { PzIV = "Uncommon", PzIVG = "Rare", StuGF = "Rare" } },
	{ "Tunisia",      { M10 = "Epic" } },
	{ "Kursk",        { T28 = "Uncommon", T34 = "Uncommon", T34_1942 = "Uncommon", T34_1943 = "Rare", BM13 = "Rare" } },
	{ "DDay",         { LVT = "Uncommon", M4A1DD = "Rare" } },
	{ "Bastogne",     { Jumbo75 = "Rare" } },
	{ "Bulge",        { M10 = "Rare", M18 = "Rare", Jumbo75 = "Rare" } },
	{ "Vienna",       { Puma = "Uncommon", Wespe = "Rare", Sdkfz251_22 = "Rare", PW42 = "Epic", PantherSperber = "Legendary" } },
	{ "Berlin",       { T34_1943 = "Common", T3485 = "Uncommon", IS1 = "Epic", BM13 = "Rare" } },
	{ "JGuadalcanal", { ChiHa = "Common" } },
	{ "JSaipan",      { KaChi = "Rare" } },
	{ "JPeleliu",     { KaChi = "Rare" } },
}
for _, e in C.RarityRebalance do
	local cr = C.AreaCrates[e[1] ]
	if cr then
		cr.Rarity = cr.Rarity or {}
		for id, r in e[2] do cr.Rarity[id] = r end
	end
end
-- ---------------- CRATE RARITY REBALANCE (Nov 2026) ----------------
-- Every crate re-ranked by how each tank does against the enemies on THAT front (can their guns get through it,
-- can it get through theirs - penetration, damage, health, speed, every turret counted), not by how many were
-- built. Inside a crate a stronger tank is never an easier pull than a weaker one.
local REBALANCE = {
	Pacific = { LVT = "Common" },
	Paris = { PzJgI = "Rare", Pz38t = "Uncommon", PzIIIE = "Common", PzIVC = "Uncommon" },
	Moscow = { KV1 = "Epic", KV1Z = "Legendary", Valentine = "Rare", BM13 = "Rare" },
	Stalingrad = { PzIV = "Common", PzIVG = "Rare" },
	Tunisia = { M4A2 = "Uncommon", M10 = "Epic" },
	Kursk = { T34 = "Uncommon", T34_1942 = "Uncommon", T34_1943 = "Rare", BM13 = "Rare" },
	DDay = { LVT = "Common", M4A1DD = "Rare" },
	Normandy = { M3Stuart = "Common" },
	Bulge = { Jumbo75 = "Rare", M10 = "Rare" },
	Vienna = { Hetzer = "Rare", PzIV70 = "Epic", Puma = "Uncommon", Wespe = "Rare", Sdkfz251_22 = "Rare", PW42 = "Epic", PantherSperber = "Legendary" },
	Berlin = { T34_1943 = "Common", T3485 = "Uncommon", IS1 = "Epic", BM13 = "Rare" },
	NewGuinea = { M4A1 = "Epic", M10 = "Rare", M3Stuart = "Uncommon" },
	Okinawa = { M3GMC = "Common" },
	JGuadalcanal = { ChiHaKai = "Rare", ChiHa = "Common" },
	JBuna = { ChiHaKai = "Rare" },
	JSaipan = { HoNi = "Epic", KaChi = "Rare" },
	JPeleliu = { HoNi = "Epic", KaChi = "Rare" },
	JLeyte = { HoNi = "Epic" },
	JLuzon = { HoNi = "Epic", HoNiII = "Epic" },
	JIwoJima = { HoNi = "Epic" },
	-- (the last home-island crates hold no light tanks at all: against Pershings the weakest tank there IS the
	--  basic pull, so it is the Common of that crate - and every 1 in N stays inside its rarity's range)
	JShuri = { KaChi = "Common", ChiHe = "Uncommon", HoNi = "Rare", ChiNu = "Epic", ChiTo = "Epic", ChiRi = "Legendary", OI = "Mythic", TigerJP = "Mythic", HoRi = "Unique" },
	JKyushu = { KaChi = "Common", ChiHe = "Uncommon", ChiNu = "Rare", ChiTo = "Epic", ChiRi = "Legendary", OI = "Legendary", TigerJP = "Mythic", HoRi = "Unique" },
	-- (the Japanese Tiger I stays a Mythic pull to the end of the campaign)
	JNagasaki = { ChiNu = "Common", ChiTo = "Uncommon", ChiRi = "Rare", OI = "Legendary", TigerJP = "Mythic" },
	JHiroshima = { ChiNu = "Common", ChiTo = "Uncommon", ChiRi = "Rare", OI = "Legendary", TigerJP = "Mythic" },
	JTokyo = { ChiNu = "Common", ChiTo = "Uncommon", ChiRi = "Rare", TigerJP = "Mythic" },
}
for area, t in REBALANCE do
	local cr = C.AreaCrates[area]
	if cr then
		cr.Rarity = cr.Rarity or {}
		for id, r in t do cr.Rarity[id] = r end
	end
end
-- the T-28 is out of the Kursk crate (obsolete by 1943)
do
	local k = C.AreaCrates.Kursk
	if k then
		local i = table.find(k.Pool, "T28"); if i then table.remove(k.Pool, i) end
		if k.Rarity then k.Rarity.T28 = nil end
	end
end

-- ---------------- NEW VEHICLES (Nov 2026): KojfDiscord's War Thunder models (CC-BY), Gaijin's data ----------------
-- Guns, shells, armour, elevation / depression and turret traverse from War Thunder's own figures and the real
-- vehicles' (penetration here is against a flat plate at ~100 m, as for every other gun in this file).
for id, g in {
	-- the Maus: 128 mm KwK 44 L/55 (the PaK 44's twin, same ammunition)
	KwK44_128 = { Name = "128 mm KwK 44 L/55", Cal = 128, Pen = 269, Drop = 9, Dmg = 140, HE = 2.6, Reload = 15 },
	-- the Brummbaer: 15 cm StuH 43 L/12 - the sIG 33's 38 kg shell in a short assault howitzer
	StuH43 = { Name = "15 cm StuH 43 L/12", Cal = 150, Pen = 40, Drop = 3, Dmg = 120, HE = 3.2, Reload = 18, Shells = { "HEAT", "HE" },
		Indirect = { Min = 40, Max = 170, Spread = 0.06 } },
	-- the Hummel: 15 cm sFH 18/1 L/30, a 43.5 kg shell lobbed 13 km in real life
	sFH18 = { Name = "15 cm sFH 18/1 L/30", Cal = 150, Pen = 55, Drop = 3, Dmg = 130, HE = 3.6, Reload = 22, Shells = { "HE" },
		Indirect = { Min = 50, Max = 260, Spread = 0.05 } },
	KwK34t = { Name = "37 mm KwK 34(t)", Cal = 37, Pen = 47, Drop = 5, Dmg = 27, HE = 0.5, Reload = 4 },
	-- the KV-220: 85 mm F-30 (BR-365K)
	F30_85 = { Name = "85 mm F-30", Cal = 85, Pen = 120, Drop = 6, Dmg = 62, HE = 1.2, Reload = 8.5 },
	-- the T-34-57: 57 mm ZiS-4 (BR-271)
	ZiS4_57 = { Name = "57 mm ZiS-4", Cal = 57, Pen = 112, Drop = 6, Dmg = 42, HE = 0.7, Reload = 4.5 },
	-- the SU-100: 100 mm D-10S (BR-412)
	D10S = { Name = "100 mm D-10S", Cal = 100, Pen = 200, Drop = 6, Dmg = 95, HE = 1.6, Reload = 9.5 },
	-- the SU-122: 122 mm M-30S howitzer (BP-460A HEAT, OF-462 HE)
	M30S = { Name = "122 mm M-30S", Cal = 122, Pen = 160, Drop = 5, Dmg = 110, HE = 2.7, Reload = 15, Shells = { "HEAT", "HE" },
		Indirect = { Min = 45, Max = 200, Spread = 0.05 } },
	-- the T95: 105 mm T5E1 (T32 AP shot)
	T5E1 = { Name = "105 mm T5E1", Cal = 105, Pen = 240, Drop = 8, Dmg = 110, HE = 2.0, Reload = 15 },
} do C.Guns[id] = g end
C.Ammo.KwK44_128 = C.Ammo.PaK44
C.Ammo.StuH43 = C.Ammo.sIG33
C.Ammo.sFH18 = { { T = "HE", N = "15 cm Gr 19", D = "HE", P = 55, F = 8000 } }
C.Ammo.KwK34t = { { T = "APHE", N = "PzGr", D = "APHE", P = 47, F = 13 }, { T = "HE", N = "Sprgr", D = "HE", P = 4, F = 30 } }
C.Ammo.F30_85 = { { T = "APHE", N = "BR-365K", D = "APHE", P = 120, F = 48 }, { T = "HE", N = "O-365K", D = "HE", P = 15, F = 660 } }
C.Ammo.ZiS4_57 = { { T = "APHE", N = "BR-271", D = "APHE", P = 112, F = 18 }, { T = "HE", N = "O-271U", D = "HE", P = 8, F = 220 } }
C.Ammo.D10S = { { T = "APHE", N = "BR-412", D = "APHE", P = 200, F = 65 }, { T = "HE", N = "OF-412", D = "HE", P = 20, F = 1460 } }
C.Ammo.M30S = { { T = "HEAT", N = "BP-460A", D = "HEAT", P = 160 }, { T = "HE", N = "OF-462", D = "HE", P = 34, F = 3670 } }
C.Ammo.T5E1 = { { T = "AP", N = "T32", D = "AP", P = 240 }, { T = "HE", N = "M11", D = "HE", P = 20, F = 2200 } }
-- (muzzle velocities, m/s)
for id, v in { KwK44_128 = { APHE = 920, HE = 750 }, StuH43 = { HE = 240, HEAT = 280 }, sFH18 = { HE = 495 }, KwK34t = { APHE = 675, HE = 687 },
	F30_85 = { APHE = 790, HE = 790 }, ZiS4_57 = { APHE = 990, HE = 700 }, D10S = { APHE = 895, HE = 900 }, M30S = { HEAT = 570, HE = 515 },
	T5E1 = { AP = 914, HE = 914 } } do
	VEL[id] = v
	for _, r in C.Ammo[id] or {} do r.V = r.V or v[r.T] end
	local g = C.Guns[id]
	for _, r in C.Ammo[id] or {} do if r.V and r.T ~= "HE" and r.T ~= "HEAT" then g.Vel = r.V break end end
	g.Vel = g.Vel or v.HE or v.HEAT
end
-- armour: { mm, slope from vertical }
for id, a in {
	Maus = A({ Front = { 200, 55 }, Driver = { 200, 55 }, Lower = { 200, 35 }, Side = { 180, 0 }, SideLow = { 100, 0 }, Rear = { 160, 37 }, Top = 60, DriverSide = -1 },
	         { Front = { 220, 0 }, Mantlet = { 250, 0 }, Side = { 200, 30 }, Rear = { 200, 15 }, Roof = 60 }),
	PantherII = A({ Front = { 100, 55 }, Driver = { 100, 55 }, Lower = { 60, 55 }, Side = { 60, 30 }, Rear = { 40, 30 }, Top = 30, DriverSide = -1 },
	         { Front = { 120, 10 }, Mantlet = { 150, 0 }, Side = { 60, 25 }, Rear = { 60, 25 }, Roof = 30 }),
	TigerP = A({ Front = { 100, 0 }, Driver = { 100, 0 }, Lower = { 100, 35 }, Side = { 80, 0 }, SideLow = { 60, 0, Weak = true }, Rear = { 80, 0 }, Top = 25, DriverSide = -1 },
	         { Front = { 100, 0 }, Mantlet = { 110, 0 }, Side = { 80, 0 }, Rear = { 80, 0 }, Roof = 25 }),
	Brummbar = A({ Front = { 100, 40 }, Driver = { 100, 40, Weak = true }, Lower = { 80, 14 }, Side = { 30, 0 }, Rear = { 20, 10 }, Top = 20, DriverSide = -1 },
	         { Front = { 100, 40 }, Mantlet = { 100, 0 }, Side = { 50, 15 }, Rear = { 30, 0 }, Roof = 20 }),
	Hummel = A({ Front = { 30, 20 }, Driver = { 30, 20, Weak = true }, Lower = { 30, 20 }, Side = { 20, 0 }, Rear = { 20, 10 }, Top = 0, DriverSide = -1 },
	         { Front = { 10, 35 }, Mantlet = { 10, 0 }, Side = { 10, 15 }, Rear = { 0, 0 }, Roof = 0 }),
	Pz35t = A({ Front = { 25, 17 }, Driver = { 25, 0, Weak = true }, Lower = { 25, 20 }, Side = { 16, 0 }, Rear = { 16, 0 }, Top = 8, DriverSide = -1 },
	         { Front = { 25, 10 }, Mantlet = { 25, 0 }, Side = { 15, 10 }, Rear = { 15, 10 }, Roof = 8 }),
	Sdkfz222 = A({ Front = { 14, 35 }, Driver = { 14, 35, Weak = true }, Lower = { 14, 35 }, Side = { 8, 35 }, Rear = { 8, 30 }, Top = 0, DriverSide = -1 },
	         { Front = { 8, 30 }, Mantlet = { 8, 0 }, Side = { 8, 30 }, Rear = { 8, 30 }, Roof = 0 }),
	KV220 = A({ Front = { 100, 30 }, Driver = { 100, 30 }, Lower = { 100, 25 }, Side = { 100, 0 }, Rear = { 100, 0 }, Top = 40, DriverSide = 1 },
	         { Front = { 100, 0 }, Mantlet = { 100, 0 }, Side = { 100, 15 }, Rear = { 100, 15 }, Roof = 40 }),
	T50 = A({ Front = { 37, 50 }, Driver = { 37, 50, Weak = true }, Lower = { 37, 45 }, Side = { 37, 40 }, Rear = { 25, 45 }, Top = 15, DriverSide = 1 },
	         { Front = { 37, 20 }, Mantlet = { 37, 0 }, Side = { 37, 20 }, Rear = { 37, 20 }, Roof = 15 }),
	SU122 = A({ Front = { 45, 50 }, Driver = { 45, 50, Weak = true }, Lower = { 45, 55 }, Side = { 45, 20 }, Rear = { 40, 45 }, Top = 20, DriverSide = 1 },
	         { Front = { 45, 50 }, Mantlet = { 45, 0 }, Side = { 45, 20 }, Rear = { 20, 0 }, Roof = 20 }),
	SU100 = A({ Front = { 75, 50 }, Driver = { 75, 50, Weak = true }, Lower = { 45, 55 }, Side = { 45, 20 }, Rear = { 45, 45 }, Top = 20, DriverSide = 1 },
	         { Front = { 75, 50 }, Mantlet = { 110, 0 }, Side = { 45, 20 }, Rear = { 45, 0 }, Roof = 20 }),
	SU85M = A({ Front = { 75, 50 }, Driver = { 75, 50, Weak = true }, Lower = { 45, 55 }, Side = { 45, 20 }, Rear = { 45, 45 }, Top = 20, DriverSide = 1 },
	         { Front = { 75, 50 }, Mantlet = { 75, 0 }, Side = { 45, 20 }, Rear = { 45, 0 }, Roof = 20 }),
	IS3 = A({ Front = { 110, 56 }, Driver = { 110, 56 }, Lower = { 110, 50 }, Side = { 90, 30 }, Rear = { 60, 50 }, Top = 30, DriverSide = -1 },
	         { Front = { 220, 15 }, Mantlet = { 250, 0 }, Side = { 150, 35 }, Rear = { 100, 30 }, Roof = 30 }),
	M6A1 = A({ Front = { 102, 30 }, Driver = { 102, 30 }, Lower = { 102, 10 }, Side = { 70, 0 }, Rear = { 51, 0 }, Top = 25, DriverSide = -1 },
	         { Front = { 83, 0 }, Mantlet = { 102, 0 }, Side = { 76, 0 }, Rear = { 76, 0 }, Roof = 25 }),
	T95 = A({ Front = { 305, 37 }, Driver = { 305, 37 }, Lower = { 130, 0 }, Side = { 152, 0 }, Rear = { 51, 0 }, Top = 38, DriverSide = -1 },
	         { Front = { 305, 37 }, Mantlet = { 305, 0 }, Side = { 152, 0 }, Rear = { 51, 0 }, Roof = 38 }),
	M8LAC = A({ Front = { 19, 30 }, Driver = { 16, 30, Weak = true }, Lower = { 13, 30 }, Side = { 10, 0 }, Rear = { 10, 0 }, Top = 6, DriverSide = -1 },
	         { Front = { 19, 0 }, Mantlet = { 19, 0 }, Side = { 19, 0 }, Rear = { 19, 0 }, Roof = 0 }),
} do C.Armour[id] = a end
-- the vehicles: Elev / Depress / Traverse are their real (and War Thunder) gun limits and turret speeds
local NEW = {
	Maus = { Name = "Panzerkampfwagen VIII Maus", Short = "Maus", Faction = "Germany", Type = "Heavy", Template = "Maus_Small", Rarity = "Exotic",
		Health = 330, Speed = 5, Traverse = 15, Gun = "KwK44_128", Armour = "Maus", Year = 1944, Elev = 23, Depress = 7, FrontArmour = 220, SideArmour = 180,
		Blurb = "188 tonnes: 200 mm of sloped front plate, a 128 mm KwK 44 with a 75 mm gun beside it, and 20 km/h on a good day. Two were built; neither fought." },
	PantherII = { Name = "Panther II", Short = "Panther II", Faction = "Germany", Type = "Medium", Template = "PantherII_Small", Rarity = "Mythic",
		Health = 215, Speed = 9, Traverse = 17, Gun = "KwK43", Armour = "PantherII", Year = 1945, Elev = 15, Depress = 8, FrontArmour = 100, SideArmour = 60,
		Blurb = "The up-armoured Panther meant for 1945, with the 88 mm L/71 of the Tiger II. Only a hull was ever finished." },
	TigerP = { Name = "Tiger (P)  VK 45.01 (P)", Short = "Tiger (P)", Faction = "Germany", Type = "Heavy", Template = "TigerP_Small", Rarity = "Mythic",
		Health = 200, Speed = 7.5, Traverse = 14, Gun = "KwK36_88", Armour = "TigerP", Year = 1942, Elev = 17, Depress = 8, FrontArmour = 100, SideArmour = 80,
		Blurb = "Porsche's losing Tiger: petrol-electric drive and the 88 mm KwK 36. Ten were built; one served as a command tank with the Ferdinands." },
	Brummbar = { Name = "Sturmpanzer IV Brummbaer", Short = "Brummbaer", Faction = "Germany", Type = "SPG", Template = "Brummbar_Small", Rarity = "Legendary",
		Health = 170, Speed = 7.5, Traverse = 10, Gun = "StuH43", Armour = "Brummbar", Year = 1943, Casemate = 10, Elev = 30, Depress = 8, FrontArmour = 100, SideArmour = 30,
		Blurb = "A 15 cm assault howitzer in a 100 mm box on the Panzer IV hull - a 38 kg shell for houses, bunkers and anything else in the way." },
	Hummel = { Name = "Hummel (Sd.Kfz. 165)", Short = "Hummel", Faction = "Germany", Type = "Artillery", Template = "Hummel_Small", Rarity = "Rare",
		Health = 90, Speed = 9, Traverse = 10, Gun = "sFH18", Armour = "Hummel", Year = 1943, Casemate = 15, Elev = 42, Depress = 3, OpenTop = true, FrontArmour = 30, SideArmour = 20,
		Blurb = "The heavy 15 cm field howitzer on an open Panzer III/IV chassis: drops a 43 kg shell onto anything your platoon spots, up to 260 studs away." },
	Pz35t = { Name = "Panzer 35(t)", Short = "Pz.35(t)", Faction = "Germany", Type = "Light", Template = "Pz35t_Small", Rarity = "Uncommon",
		Health = 60, Speed = 11, Traverse = 20, Gun = "KwK34t", Armour = "Pz35t", Year = 1939, Elev = 25, Depress = 10, FrontArmour = 25, SideArmour = 16,
		Blurb = "A Czech LT vz. 35 taken over in 1939: a 37 mm gun and riveted 25 mm plate. The 6th Panzer Division drove them into France." },
	Sdkfz222 = { Name = "Sd.Kfz. 222", Short = "Sd.Kfz. 222", Faction = "Germany", Type = "Light", Template = "Sdkfz222_Small", Rarity = "Common",
		Health = 45, Speed = 16, Traverse = 30, Gun = "KwK30", Armour = "Sdkfz222", Year = 1937, Elev = 80, Depress = 7, OpenTop = true, FrontArmour = 14, SideArmour = 8,
		Blurb = "A fast four-wheeled scout car with a 20 mm cannon that can point almost straight up. Thin plate - spot, then get out." },
	KV220 = { Name = "KV-220", Short = "KV-220", Faction = "USSR", Type = "Heavy", Template = "KV220_Small", Rarity = "Mythic",
		Health = 230, Speed = 7, Traverse = 13, Gun = "F30_85", Armour = "KV220", Year = 1941, Elev = 25, Depress = 6, FrontArmour = 100, SideArmour = 100,
		Blurb = "The one KV-220: 100 mm all round and an 85 mm gun. Rushed out of the Kirov works into the defence of Leningrad in October 1941." },
	T50 = { Name = "T-50", Short = "T-50", Faction = "USSR", Type = "Light", Template = "T50_Small", Rarity = "Epic",
		Health = 75, Speed = 12, Traverse = 30, Gun = "K20_45", Armour = "T50", Year = 1941, Elev = 25, Depress = 7, FrontArmour = 37, SideArmour = 37,
		Blurb = "The light tank meant to replace the T-26: sloped 37 mm plate, a 45 mm gun and torsion bars. Only 69 were built; some fought at Leningrad." },
	T3457 = { Name = "T-34-57", Short = "T-34-57", Faction = "USSR", Type = "Medium", Template = "T3457_Small", Rarity = "Legendary",
		Health = 140, Speed = 11, Traverse = 23, Gun = "ZiS4_57", Armour = "T34", Year = 1941, Elev = 25, Depress = 5, FrontArmour = 45, SideArmour = 40,
		Blurb = "A T-34 with the long 57 mm ZiS-4 - a tank-hunter's gun. A handful went to the 21st Tank Brigade before Moscow in October 1941." },
	SU122 = { Name = "SU-122", Short = "SU-122", Faction = "USSR", Type = "SPG", Template = "SU122_Small", Rarity = "Rare",
		Health = 150, Speed = 10, Traverse = 10, Gun = "M30S", Armour = "SU122", Year = 1942, Casemate = 10, Elev = 25, Depress = 3, FrontArmour = 45, SideArmour = 45,
		Blurb = "The 122 mm M-30 howitzer in a casemate on the T-34 hull, for blasting fieldworks at close range - and its HEAT shell hurts a Tiger." },
	SU100 = { Name = "SU-100", Short = "SU-100", Faction = "USSR", Type = "TD", Template = "SU100_Small", Rarity = "Legendary",
		Health = 165, Speed = 10, Traverse = 10, Gun = "D10S", Armour = "SU100", Year = 1944, Casemate = 8, Elev = 20, Depress = 3, FrontArmour = 75, SideArmour = 45,
		Blurb = "A 100 mm D-10S naval-derived gun on the T-34: it goes through a Panther's glacis at combat range. In Hungary and Berlin in 1945." },
	SU85M = { Name = "SU-85M", Short = "SU-85M", Faction = "USSR", Type = "TD", Template = "SU85M_Small", Rarity = "Rare",
		Health = 150, Speed = 10, Traverse = 10, Gun = "D5T", Armour = "SU85M", Year = 1944, Casemate = 10, Elev = 25, Depress = 5, FrontArmour = 75, SideArmour = 45,
		Blurb = "The SU-100's thicker hull and commander's cupola with the 85 mm gun, built while D-10S guns were short." },
	IS3 = { Name = "IS-3", Short = "IS-3", Faction = "USSR", Type = "Heavy", Template = "IS3_Small", Rarity = "Mythic",
		Health = 225, Speed = 9, Traverse = 17, Gun = "D25T", Armour = "IS3", Year = 1945, Elev = 20, Depress = 3, FrontArmour = 220, SideArmour = 90,
		Blurb = "The 'pike' nose and the bowl turret: 1945's answer to every German gun. The first regiments were forming as Berlin fell." },
	M6A1 = { Name = "Heavy Tank M6A1", Short = "M6A1", Faction = "US", Type = "Heavy", Template = "M6A1_Small", Rarity = "Mythic",
		Health = 200, Speed = 8.5, Traverse = 20, Gun = "M7_76", Armour = "M6A1", Year = 1942, Elev = 30, Depress = 10, FrontArmour = 102, SideArmour = 70,
		Blurb = "America's first heavy tank: 57 tonnes, a 3-inch gun with a 37 mm beside it. Forty were built in 1942-43; the Army chose the Sherman instead." },
	T95 = { Name = "T95 Gun Motor Carriage", Short = "T95", Faction = "US", Type = "TD", Template = "T95_Small", Rarity = "Exotic",
		Health = 320, Speed = 4.5, Traverse = 8, Gun = "T5E1", Armour = "T95", Year = 1945, Casemate = 10, Elev = 19.5, Depress = 5, FrontArmour = 305, SideArmour = 152,
		Blurb = "86 tonnes on four tracks with 305 mm of front plate, built to break the Siegfried Line with a 105 mm T5E1. Two were finished as the war ended." },
	M8LAC = { Name = "M8 Light Armored Car", Short = "M8 Greyhound", Faction = "US", Type = "Light", Template = "M8LAC_Small", Rarity = "Common",
		Health = 45, Speed = 18, Traverse = 30, Gun = "M6_37", Armour = "M8LAC", Year = 1943, Elev = 20, Depress = 10, OpenTop = true, FrontArmour = 19, SideArmour = 10,
		Blurb = "The Greyhound: six wheels, an open-topped turret with a 37 mm gun, and the fastest thing in the platoon." },
}
for id, t in NEW do t.Id = id; t.Caliber = C.Guns[t.Gun].Cal; t.Pen = C.Guns[t.Gun].Pen; t.Reload = C.Guns[t.Gun].Reload; t.Power = C.Guns[t.Gun].HE; C.Tanks[id] = t end
-- the Panzer IV F1 gets KojfDiscord's model
C.Tanks.PzIV.Template = "PzIVF1_Small"
C.Tanks.PzIV.Elev, C.Tanks.PzIV.Depress = 20, 10 -- the 7.5 cm KwK 37: -10 / +20
C.Tanks.HoRo.Elev, C.Tanks.HoRo.Depress = 30, 5 -- the Type 38 15 cm howitzer on the Chi-Ha hull
-- ---- two guns in the main turret: Gun2 is the second gun (TankCombat: its own breech, rounds and reload; the
-- player's fire alternates big gun -> second gun, and the ammo bar gives each gun its own keys) ----
-- the Maus's 7.5 cm KwK 44 L/36.5 fired the short 75's rounds (War Thunder: identical shells to the KwK 37)
C.Guns.KwK44_75 = { Name = "75 mm KwK 44 L/36.5", Cal = 75, Pen = 43, Drop = 2.6, Dmg = 48, HE = 1.15, Reload = 4.3 }
C.Ammo.KwK44_75 = C.Ammo.KwK37_75
VEL.KwK44_75 = VEL.KwK37_75
C.Guns.KwK44_75.Vel = C.Guns.KwK37_75.Vel
C.Tanks.Maus.Gun2 = "KwK44_75"
C.Tanks.M6A1.Gun2 = "M6_37"       -- the 37 mm M6 coaxial with the 3-inch M7
-- the Neubaufahrzeug: Rheinmetall's multi-turret tank of 1934 - a 75 mm KwK 37 L/24 and a 37 mm KwK 36 in the
-- main turret, an MG 13 in each of the two small turrets (front right, rear left). War Thunder's Nb.Fz.: hull
-- 20 / 13 / 13 mm, turret 15 / 13 / 13 mm, guns -10 / +22, 23.4 t, 30 km/h, six crew.
C.Armour.NbFz = A({ Front = { 20, 30 }, Driver = { 20, 10, Weak = true }, Lower = { 20, 20 }, Side = { 13, 0 }, Rear = { 13, 0 }, Top = 10, DriverSide = -1 },
	{ Front = { 15, 10 }, Mantlet = { 20, 0 }, Side = { 13, 10 }, Rear = { 13, 10 }, Roof = 10 })
C.Tanks.NbFz = { Id = "NbFz", Name = "Neubaufahrzeug (Nb.Fz.)", Short = "Nb.Fz.", Faction = "Germany", Type = "Medium", Template = "NbFz_Small", Rarity = "Unique",
	Health = 105, Speed = 9.5, Traverse = 14, Gun = "KwK37_75", Gun2 = "KwK36_37", Armour = "NbFz", Year = 1934, Elev = 22, Depress = 10, FrontArmour = 20, SideArmour = 13,
	Secondary = { { Kind = "MGTurret", Mount = "MGF", Arc = { -50, 110 }, Weapon = "MG13" }, { Kind = "MGTurret", Mount = "MGR", Rest = 180, Arc = { 130, 110 }, Weapon = "MG13" } },
	Blurb = "Rheinmetall's 'new construction vehicle': a 75 mm and a 37 mm in one turret and two machine-gun turrets besides. Five were built; three went to Norway in 1940 and were photographed everywhere for the propaganda." }
do local t = C.Tanks.NbFz; local g = C.Guns[t.Gun]; t.Caliber = g.Cal; t.Pen = g.Pen; t.Reload = g.Reload; t.Power = g.HE end
C.Built.NbFz = { 5, "Five built: two in mild steel, three armoured" }

-- ---------------- Creator Store models (Nov 2026): War Thunder / real figures ----------------
C.Guns.KwK38_50 = { Name = "50 mm KwK 38 L/42", Cal = 50, Pen = 77, Drop = 6, Dmg = 36, HE = 0.6, Reload = 5 }
C.Ammo.KwK38_50 = { { T = "APHE", N = "PzGr 39", D = "APCBC-HE", P = 77, F = 17, V = 685 }, { T = "APCR", N = "PzGr 40", D = "APCR", P = 110, V = 1050 }, { T = "HE", N = "Sprgr 38", D = "HE", P = 6, F = 165, V = 450 } }
C.Guns.KwK38_50.Vel = 685
-- the Calliope: the T34 launcher's sixty 4.5-inch M8 rockets, rippled off in seconds (its 75 mm still fights)
C.Guns.T34_M8 = { Name = "4.5 in M8 rockets", Cal = 114, Pen = 25, Drop = 0, Dmg = 40, HE = 1.6, Reload = 60, Shells = { "HE" },
	Indirect = { Min = 50, Max = 300, Spread = 0.11, Salvo = 60, SalvoGap = 0.07, NoDirect = true }, Vel = 260 }
C.Ammo.T34_M8 = { { T = "HE", N = "M8", D = "HE rocket", P = 25, F = 1950, V = 260 } }
-- the Ho-Ni II: 105 mm Type 91 howitzer (Type 3 HEAT, Type 91 HE)
C.Guns.Type91_105 = { Name = "105 mm Type 91 howitzer", Cal = 105, Pen = 120, Drop = 6, Dmg = 95, HE = 2.3, Reload = 12, Shells = { "HEAT", "HE" },
	Indirect = { Min = 40, Max = 220, Spread = 0.05 }, Vel = 545 }
C.Ammo.Type91_105 = { { T = "HEAT", N = "Type 3 HEAT", D = "HEAT", P = 120, V = 545 }, { T = "HE", N = "Type 91 HE", D = "HE", P = 30, F = 2200, V = 545 } }
-- the Ha-To: Type 4 300 mm heavy mortar, a 170 kg bomb out to 3 km
C.Guns.Type4_300 = { Name = "300 mm Type 4 mortar", Cal = 300, Pen = 60, Drop = 0, Dmg = 220, HE = 6, Reload = 60, Shells = { "HE" },
	Indirect = { Min = 60, Max = 280, Spread = 0.07, NoDirect = true }, Vel = 220 }
C.Ammo.Type4_300 = { { T = "HE", N = "Type 4 bomb", D = "HE", P = 60, F = 40000, V = 220 } }
for id, a in {
	PzIIIF = A({ Front = { 30, 9 }, Driver = { 30, 9, Weak = true }, Lower = { 30, 21 }, Side = { 30, 0 }, Rear = { 20, 10 }, Top = 16, DriverSide = -1 },
		{ Front = { 30, 15 }, Mantlet = { 30, 0 }, Side = { 30, 25 }, Rear = { 30, 15 }, Roof = 10 }),
	M5A1 = A({ Front = { 28, 48 }, Driver = { 28, 48, Weak = true }, Lower = { 28, 20 }, Side = { 28, 0 }, Rear = { 25, 20 }, Top = 13, DriverSide = -1 },
		{ Front = { 38, 10 }, Mantlet = { 51, 0 }, Side = { 32, 0 }, Rear = { 32, 0 }, Roof = 13 }),
	M4A2_76 = A({ Front = { 63, 47 }, Driver = { 63, 47 }, Lower = { 51, 30 }, Side = { 38, 0 }, Rear = { 38, 10 }, Top = 19, DriverSide = -1 },
		{ Front = { 63, 0 }, Mantlet = { 89, 0 }, Side = { 63, 0 }, Rear = { 63, 0 }, Roof = 25 }),
	Calliope = A({ Front = { 51, 56 }, Driver = { 51, 56 }, Lower = { 51, 30 }, Side = { 38, 0 }, Rear = { 38, 10 }, Top = 19, DriverSide = -1 },
		{ Front = { 76, 0 }, Mantlet = { 89, 0 }, Side = { 51, 5 }, Rear = { 51, 0 }, Roof = 25 }),
	HoNiII = A({ Front = { 25, 10 }, Driver = { 25, 10, Weak = true }, Lower = { 25, 20 }, Side = { 20, 0 }, Rear = { 20, 10 }, Top = 0, DriverSide = 1 },
		{ Front = { 25, 30 }, Mantlet = { 25, 0 }, Side = { 12, 0 }, Rear = { 0, 0 }, Roof = 0 }),
	HaTo = A({ Front = { 25, 20 }, Driver = { 25, 20, Weak = true }, Lower = { 12, 20 }, Side = { 12, 0 }, Rear = { 12, 0 }, Top = 0, DriverSide = 1 },
		{ Front = { 12, 10 }, Mantlet = { 12, 0 }, Side = { 12, 0 }, Rear = { 0, 0 }, Roof = 0 }),
} do C.Armour[id] = a end
for id, t in {
	PzIIIF = { Name = "Panzer III F", Short = "Pz.III F", Faction = "Germany", Type = "Medium", Template = "PzIIIF_Small", Rarity = "Uncommon",
		Health = 105, Speed = 12.5, Traverse = 14, Gun = "KwK38_50", Armour = "PzIIIF", Year = 1940, Elev = 20, Depress = 10, FrontArmour = 30, SideArmour = 30,
		Blurb = "A 1940 Panzer III refitted with the 5 cm KwK 38 L/42 and its single-MG outer mantlet - the backbone of the panzer divisions into 1942." },
	M5A1 = { Name = "M5A1 Stuart", Short = "M5A1", Faction = "US", Type = "Light", Template = "M5A1_Small", Rarity = "Uncommon",
		Health = 82, Speed = 15.5, Traverse = 36, Gun = "M6_37", Armour = "M5A1", Year = 1943, Elev = 20, Depress = 12, FrontArmour = 28, SideArmour = 28,
		Secondary = { { Kind = "MGTurret", Mount = "MG1", OnTurret = true, Rest = 164, Arc = { 20, 100 }, Weapon = "M1919" } },
		Blurb = "Twin Cadillac V8s and an automatic gearbox: the quiet, fast Stuart that scouted ahead of the armoured divisions from Normandy on." },
	M4A2_76 = { Name = "M4A2 (76) W", Short = "M4A2 (76)", Faction = "USSR", Type = "Medium", Template = "M4A2_76_Small", Rarity = "Uncommon",
		Health = 128, Speed = 13, Traverse = 24, Gun = "M1_76", Armour = "M4A2_76", Year = 1944, Elev = 25, Depress = 10, FrontArmour = 63, SideArmour = 38,
		Secondary = { { Kind = "MGTurret", Mount = "RoofMG", OnTurret = true, Roof = true, Arc = { 0, 180 }, Weapon = "M2HB" } },
		Blurb = "The lend-lease 'Emcha': a diesel Sherman with the 76 mm gun, wet stowage and a crew who swore by it. Soviet guards tank brigades drove them into Berlin." },
	Calliope = { Name = "T34 Calliope (M4A1)", Short = "Calliope", Faction = "US", Type = "Artillery", Template = "Calliope_Small", Rarity = "Epic",
		Health = 120, Speed = 12, Traverse = 24, Gun = "T34_M8", Gun2 = "M3_75", Armour = "Calliope", Year = 1944, Elev = 25, Depress = 10, FrontArmour = 51, SideArmour = 38,
		Blurb = "A Sherman with sixty 4.5-inch rocket tubes over the turret: a whole salvo onto anything your platoon spots, and its 75 mm for everything else. Q for the rockets." },
	HoNiII = { Name = "Type 1 Ho-Ni II", Short = "Ho-Ni II", Faction = "Japan", Type = "Artillery", Template = "HoNiII_Small", Rarity = "Epic",
		Health = 80, Speed = 11, Traverse = 10, Gun = "Type91_105", Armour = "HoNiII", Year = 1943, Casemate = 10, OpenTop = true, Elev = 20, Depress = 10, FrontArmour = 25, SideArmour = 20,
		Blurb = "The 105 mm Type 91 howitzer behind a shield on the Chi-Ha hull: direct fire against bunkers and armour, or shells dropped from far back." },
	HaTo = { Name = "Type 4 Ha-To", Short = "Ha-To", Faction = "Japan", Type = "Artillery", Template = "HaTo_Small", Rarity = "Epic",
		Health = 60, Speed = 12, Traverse = 8, Gun = "Type4_300", Armour = "HaTo", Year = 1945, Casemate = 8, OpenTop = true, Elev = 15, Depress = 5, FrontArmour = 25, SideArmour = 12,   -- (the mortar is modelled already laid at ~50 degrees: this is its play either side of that)
		Blurb = "A 300 mm heavy mortar on a lengthened Chi-To running gear: a 170 kg bomb onto anything within three kilometres. Four were built for the defence of the home islands." },
} do
	t.Id = id; local g = C.Guns[t.Gun]; t.Caliber = g.Cal; t.Pen = g.Pen; t.Reload = g.Reload; t.Power = g.HE
	C.Tanks[id] = t
end
for id, n in { PzIIIF = { 435 }, M5A1 = { 6810 }, M4A2_76 = { 2073, "2,073 went to the Red Army" },
	HoNiII = { 54 }, HaTo = { 4, "Four built" } } do C.Built[id] = n end
for _, e in { { "Stalingrad", "PzIIIF", "Common" }, { "Normandy", "M5A1", "Uncommon" }, { "Normandy", "Calliope", "Epic" }, { "Berlin", "M4A2_76", "Uncommon" },
	{ "JLuzon", "HoNiII", "Rare" }, { "JKyushu", "HaTo", "Epic" } } do
	local cr = C.AreaCrates[e[1]]
	if cr and C.Tanks[e[2]] then
		if not table.find(cr.Pool, e[2]) then table.insert(cr.Pool, e[2]) end
		cr.Rarity = cr.Rarity or {}; cr.Rarity[e[2]] = e[3]
	end
end
for id, n in { Maus = { 2, "Two built: one finished, one hull" }, KV220 = { 1, "One built" }, T95 = { 2, "Two built" }, M6A1 = { 40, "40 M6-series tanks built" },
	TigerP = { 10, "Ten built" }, Brummbar = { 306 }, Hummel = { 714 }, Pz35t = { 434 }, T50 = { 69, "Only 69 built" }, SU122 = { 638 }, SU85M = { 315 },
	Sdkfz222 = { 990 }, M8LAC = { 8523 }, PantherII = { 1, "One hull, never finished" } } do C.Built[id] = n end
-- into the crates of the fronts they belong to
for _, e in {
	{ "Paris", "Pz35t", "Common" }, { "Paris", "NbFz", "Unique" },
	{ "Stalingrad", "Sdkfz222", "Common" },
	{ "Vienna", "Hummel", "Epic" }, { "Vienna", "TigerP", "Legendary" }, { "Vienna", "Brummbar", "Legendary" }, { "Vienna", "PantherII", "Mythic" }, { "Vienna", "Maus", "Exotic" },
	{ "Leningrad", "T50", "Uncommon" }, { "Leningrad", "KV220", "Mythic" },
	{ "Moscow", "T3457", "Legendary" },
	{ "Kursk", "SU122", "Epic" },
	{ "Berlin", "SU85M", "Rare" }, { "Berlin", "SU100", "Legendary" }, { "Berlin", "IS3", "Mythic" },
	{ "Tunisia", "M6A1", "Mythic" },
	{ "Normandy", "M8LAC", "Common" },
	{ "Bulge", "T95", "Exotic" },
} do
	local cr = C.AreaCrates[e[1]]
	if cr and C.Tanks[e[2]] then
		if not table.find(cr.Pool, e[2]) then table.insert(cr.Pool, e[2]) end
		cr.Rarity = cr.Rarity or {}; cr.Rarity[e[2]] = e[3]
	end
end

-- ---------------- 1 IN N: every tank in a crate has its own chance ----------------
-- A tank's rarity is the range its "1 in N" falls in (OddsRange). Inside one rarity the stronger tank is the
-- longer shot (C.Strength: gun, front armour, health). A crate can pin a tank's N (CrateOddsFixed); the rest are
-- spread across their rarity's range, weakest first. The Commons share whatever chance is left (never less than
-- COMMON_MIN_SHARE: if the rarer tanks would leave them less, all of those are scaled down together).
-- Luck Boost: N is halved for Rare and up. Pity forces Rare or better and picks among those by the same odds.
-- C.TankOdds(crate, lucky) -> { [id] = { P = 0..1, N = 1/P, Rarity = id } } is what the server rolls with and
-- what the menu shows, so the numbers on screen are the real ones.
C.OddsRange = {
	Common = { 2, 5 }, Uncommon = { 6, 15 }, Rare = { 16, 50 }, Epic = { 51, 150 }, Legendary = { 151, 500 },
	Mythic = { 501, 1500 }, Unique = { 1501, 4000 }, Exotic = { 4001, 10000 },
}
C.COMMON_MIN_SHARE = 0.35
C.CrateOddsFixed = {
	Vienna = { Puma = 8, Hetzer = 18, StuH42 = 22, JgPzIV = 25, Wespe = 30, Sdkfz251_22 = 35, PantherA = 60, PantherG = 70, PantherD = 80,
		PzIV70 = 100, Nashorn = 120, PW42 = 150, TigerE = 200, PantherSperber = 300, Jagdpanther = 400, Ferdinand = 700, Sturmtiger = 900,
		TigerII = 1200, Jagdtiger = 2500 },
}
function C.Strength(id)
	local t = C.Tanks[id]
	if not t then return 0 end
	local g = t.Gun and C.Guns and C.Guns[t.Gun]
	return (t.Pen or (g and g.Pen) or 0) + (t.FrontArmour or 0) * 0.9 + (t.Health or 0) * 0.6 + ((g and g.Dmg) or 0) * 0.5
end
local oddsCache = {}
function C.TankOdds(crateId, lucky)
	if lucky == nil and game:GetService("RunService"):IsClient() then
		local lp = game:GetService("Players").LocalPlayer
		lucky = lp ~= nil and lp:GetAttribute("HasLuckBoost") == true
	end
	lucky = lucky == true
	local key = tostring(crateId) .. (lucky and "+" or "")
	if oddsCache[key] then return oddsCache[key] end
	local rank, luckFrom = {}, 0
	for k, r in C.Rarities do rank[r.Id] = k; if r.Id == C.LUCK_FROM then luckFrom = k end end
	local bands, commons = {}, {}
	for _, id in C.CratePool(crateId) do
		local rid = C.RarityIn(crateId, id)
		if rid == "Common" then table.insert(commons, id)
		elseif rank[rid] then bands[rid] = bands[rid] or {}; table.insert(bands[rid], id) end
	end
	local fixed = C.CrateOddsFixed[crateId] or {}
	local out, w, S = {}, {}, 0
	-- (rarest last, so the Luck Boost can't lift a band above the one beneath it: a halved N never beats the
	--  longest shot of a commoner band)
	local bandOrder = {}
	for rid in bands do table.insert(bandOrder, rid) end
	table.sort(bandOrder, function(a, b) return rank[a] < rank[b] end)
	local floorN = 1
	for _, rid in bandOrder do
		local list = bands[rid]
		local bandMax = floorN
		table.sort(list, function(a, b)
			local sa, sb = C.Strength(a), C.Strength(b)
			if sa ~= sb then return sa < sb end
			return a < b
		end)
		local lo, hi = table.unpack(C.OddsRange[rid] or { 10, 10 })
		for i, id in list do
			local n = fixed[id] or math.floor(lo * (hi / lo) ^ ((i - 0.5) / #list) + 0.5)
			if lucky and luckFrom > 0 and rank[rid] >= luckFrom then n = math.max(n / C.LUCK_MUL, floorN + 1) end
			bandMax = math.max(bandMax, n)
			w[id] = 1 / n; S += w[id]
			out[id] = { Rarity = rid }
		end
		floorN = bandMax
	end
	if #commons > 0 then
		local share = math.max(1 - S, C.COMMON_MIN_SHARE)
		if S > 1 - share then for id in w do w[id] *= (1 - share) / S end; S = 1 - share end
		-- (a rarer tank is never as likely as a Common: with many Commons splitting the rest, the others step back)
		local top = 0
		for _, p in w do top = math.max(top, p) end
		local each = share / #commons
		if top >= each * 0.85 then
			-- solve k so that k*top = 0.85 * (1 - k*S) / #commons
			local k = 0.85 / (top * #commons + 0.85 * S)
			for id in w do w[id] *= k end
			share = 1 - S * k
		end
		for _, id in commons do w[id] = share / #commons; out[id] = { Rarity = "Common" } end
	elseif S > 0 then
		for id in w do w[id] /= S end
	end
	for id, o in out do o.P = w[id] or 0; o.N = o.P > 0 and 1 / o.P or math.huge end
	oddsCache[key] = out
	return out
end
-- ======================== BRITAIN (the British sub-campaign) ========================
-- guns and vehicle figures from War Thunder (Realistic: upgraded turret traverse, vertical guidance, armour, ammunition; British APCBC was solid shot - no filler - so it is "AP" here, and the
-- sub-calibre APDS rides on the APCR slot)
--   OQF 75 mm Mk V: the US 75 mm M3's ammunition in a British gun (Cromwell, Churchill VII)
--   OQF 17-pdr: APCBC Mk 8 (163 mm) and the 1944 APDS Mk 1 (228 mm) - the Allies' best tank-killer
--   OQF 77 mm HV (Comet): a shorter 17-pdr case - APCBC 148 mm, APDS 207 mm
C.Guns.QF75 = { Name = "75 mm OQF Mk V", Cal = 75, Pen = 91, Drop = 5.5, Dmg = 55, HE = 1.1, Reload = 6.5, Vel = 618 }
C.Ammo.QF75 = { { T = "APHE", N = "M61", D = "APCBC-HE", P = 102, F = 67, V = 618 }, { T = "AP", N = "M72 Shot", D = "AP", P = 91, V = 619 },
	{ T = "HE", N = "M48", D = "HE", P = 10, F = 666, V = 463 } }
C.Guns.QF17 = { Name = "76.2 mm OQF 17-pdr", Cal = 76.2, Pen = 190, Drop = 3, Dmg = 72, HE = 0.8, Reload = 7.8, Vel = 883 }
C.Ammo.QF17 = { { T = "AP", N = "Shot Mk 8", D = "APCBC", P = 190, V = 883 }, { T = "APCR", N = "Shot SV Mk 1", D = "APDS", P = 228, V = 1203 },
	{ T = "HE", N = "Shell Mk 1", D = "HE", P = 15, F = 580, V = 876 } }
C.Guns.QF77 = { Name = "77 mm OQF HV", Cal = 76.2, Pen = 152, Drop = 3.4, Dmg = 70, HE = 0.8, Reload = 6.5, Vel = 785 }
C.Ammo.QF77 = { { T = "AP", N = "Shot Mk 8", D = "APCBC", P = 152, V = 785 }, { T = "APCR", N = "Shot SV Mk 1", D = "APDS", P = 216, V = 1121 },
	{ T = "HE", N = "Shell Mk 1", D = "HE", P = 15, F = 580, V = 715 } }
for id, a in {
	-- Cromwell IV: 64 mm nose and driver's plate, 76 mm turret face
	Cromwell = A({ Front = { 64, 0 }, Driver = { 64, 0, Weak = true }, Lower = { 57, 25 }, Side = { 32, 0 }, Rear = { 32, 0 }, Top = 20, DriverSide = 1 },
		{ Front = { 76, 0 }, Mantlet = { 76, 0 }, Side = { 63, 0 }, Rear = { 57, 0 }, Roof = 20 }),
	-- Churchill VII: 152 mm nose, 95 mm sides; a 152 mm composite turret
	ChurchillVII = A({ Front = { 152, 0 }, Driver = { 152, 0, Weak = true }, Lower = { 140, 20 }, Side = { 95, 0 }, Rear = { 50, 0 }, Top = 20, DriverSide = 1 },
		{ Front = { 152, 0 }, Mantlet = { 152, 0 }, Side = { 95, 0 }, Rear = { 95, 0 }, Roof = 20 }),
	-- Sherman Vc Firefly (M4A4): 51 mm at 56 degrees, 76 mm turret, 89 mm mantlet
	Firefly = A({ Front = { 51, 56 }, Driver = { 51, 56 }, Lower = { 51, 30 }, Side = { 38, 0 }, Rear = { 38, 10 }, Top = 19, DriverSide = 1 },
		{ Front = { 76, 0 }, Mantlet = { 89, 0 }, Side = { 51, 5 }, Rear = { 51, 0 }, Roof = 25 }),
	-- Comet I: 76 mm glacis, 102 mm turret face
	Comet = A({ Front = { 76, 20 }, Driver = { 76, 20 }, Lower = { 64, 20 }, Side = { 43, 0 }, Rear = { 32, 0 }, Top = 25, DriverSide = 1 },
		{ Front = { 102, 0 }, Mantlet = { 102, 0 }, Side = { 64, 0 }, Rear = { 57, 0 }, Roof = 25 }),
	-- TOG II*: 76 mm all round the front, 50 mm sides - a First World War trench-crosser built in 1941
	TOGII = A({ Front = { 101, 0 }, Driver = { 101, 0, Weak = true }, Lower = { 101, 20 }, Side = { 76, 0 }, Rear = { 76, 0 }, Top = 20, DriverSide = 1 },
		{ Front = { 127, 0 }, Mantlet = { 127, 0 }, Side = { 89, 0 }, Rear = { 89, 0 }, Roof = 20 }),
	-- Black Prince (A43): a Churchill widened to take the 17-pdr - 152 mm front
	BlackPrince = A({ Front = { 152, 0 }, Driver = { 152, 0, Weak = true }, Lower = { 140, 20 }, Side = { 95, 0 }, Rear = { 50, 0 }, Top = 20, DriverSide = 1 },
		{ Front = { 152, 0 }, Mantlet = { 152, 0 }, Side = { 95, 0 }, Rear = { 95, 0 }, Roof = 25 }),
} do C.Armour[id] = a end
for id, t in {
	Cromwell = { Name = "Cromwell IV", Short = "Cromwell", Faction = "UK", Type = "Medium", Template = "Cromwell_Small", Rarity = "Uncommon",
		Health = 118, Speed = 15.5, Traverse = 17.5, Gun = "QF75", Armour = "Cromwell", Year = 1944, Elev = 20, Depress = 12, FrontArmour = 64, SideArmour = 32,
		Blurb = "The fastest tank of the war in British service: a Rolls-Royce Meteor (a de-rated Merlin) pushed it to 64 km/h. Thin, boxy armour and a dual-purpose 75 mm - it drove the 7th Armoured Division from Normandy to Hamburg." },
	ChurchillVII = { Name = "Churchill VII", Short = "Churchill VII", Faction = "UK", Type = "Heavy", Template = "ChurchillVII_Small", Rarity = "Rare",
		Health = 165, Speed = 7.5, Traverse = 16.8, Gun = "QF75", Armour = "ChurchillVII", Year = 1944, Elev = 20, Depress = 12, FrontArmour = 152, SideArmour = 95,
		Blurb = "The heaviest-armoured Allied tank in Normandy: 152 mm on the nose, a 75 mm and a crawl of 20 km/h. It climbed slopes nothing else could - the infantry's own tank." },
	Firefly = { Name = "Sherman Vc Firefly", Short = "Firefly", Faction = "UK", Type = "Medium", Template = "Firefly_Small", Rarity = "Rare",
		Health = 125, Speed = 12, Traverse = 16.8, Gun = "QF17", Armour = "Firefly", Year = 1944, Elev = 25, Depress = 5, FrontArmour = 51, SideArmour = 38,
		Blurb = "A Sherman with the 17-pounder crammed into its turret - the radio moved into a box on the back. One in every troop of four, and the one the Tigers and Panthers were told to kill first." },
	Comet = { Name = "Comet I", Short = "Comet", Faction = "UK", Type = "Medium", Template = "Comet_Small", Rarity = "Legendary",
		Health = 140, Speed = 14, Traverse = 14.7, Gun = "QF77", Armour = "Comet", Year = 1945, Elev = 20, Depress = 12, FrontArmour = 76, SideArmour = 43,
		Blurb = "Britain's best tank of the war: a Cromwell grown up, with the 77 mm HV - a 17-pounder in all but name - in a 102 mm turret. 11th Armoured Division took it over the Rhine in March 1945." },
	TOGII = { Name = "TOG II*", Short = "TOG II", Faction = "UK", Type = "Heavy", Template = "TOGII_Small", Rarity = "Mythic",
		Health = 185, Speed = 5.5, Traverse = 23.1, Gun = "QF17", Armour = "TOGII", Year = 1943, Elev = 20, Depress = 10, FrontArmour = 101, SideArmour = 76,
		Blurb = "'The Old Gang' - First World War tank designers - built an 80-tonne trench-crosser for a war that never came. 10 metres long and diesel-electric; the single prototype got a 17-pounder turret in 1943. Here it goes to war." },
	BlackPrince = { Name = "Black Prince (A43)", Short = "Black Prince", Faction = "UK", Type = "Heavy", Template = "BlackPrince_Small", Rarity = "Unique",
		Health = 175, Speed = 6.5, Traverse = 11.9, Gun = "QF17", Armour = "BlackPrince", Year = 1945, Elev = 20, Depress = 10, FrontArmour = 152, SideArmour = 95,
		Blurb = "A Churchill widened to carry the 17-pounder: 152 mm of armour and the gun to match. Six prototypes reached trials in May 1945, a week after the war in Europe ended - in this war they were in time." },
} do C.Tanks[id] = t end
-- the tanks Britain shared with others, in British service
for id, e in {
	MatildaUK = { "MatildaII", "Matilda II", 1940, "Rare", "The 'Queen of the Desert': 78 mm of cast armour no German tank gun of 1940 could get through. At Arras on 21 May 1940 sixteen of them stopped Rommel's 7th Panzer Division dead." },
	ValentineUK = { "Valentine", "Valentine II", 1941, "Uncommon", "Vickers' private-venture infantry tank: small, reliable, hard to knock out. The Eighth Army's workhorse in the desert, with the 2-pounder and solid shot only." },
	StuartUK = { "M3Stuart", "Stuart I 'Honey'", 1941, "Common", "The first American tanks in British hands. Crews of the 8th Hussars, finding it fast and reliable after their worn-out cruisers, called it the 'Honey'." },
	ShermanUK = { "M4A1", "Sherman II", 1942, "Uncommon", "Rushed to Egypt in September 1942 after Tobruk fell: at El Alamein the Sherman II's 75 mm finally let the Eighth Army fight the panzers at their own range." },
} do
	local base = C.Tanks[e[1]]
	if base then
		local t = table.clone(base)
		t.Name = e[2]; t.Short = e[2]; t.Faction = "UK"; t.Year = e[3]; t.Rarity = e[4]; t.Blurb = e[5]
		t.Template = id .. "_Small"   -- (its own copy of the template, TankId = this id)
		C.Tanks[id] = t
	end
end
-- the Churchill Crocodile: a Churchill VII with a flame projector in place of the hull Besa, fed through an
-- armoured pipe under the belly from a 6.5-tonne fuel trailer - 80 one-second bursts out to ~110 m; it kept
-- its 75 mm, and the trailer could be dropped in action
do
	local t = table.clone(C.Tanks.ChurchillVII)
	t.Name = "Churchill Crocodile"; t.Short = "Crocodile"; t.Template = "Crocodile_Small"; t.Rarity = "Legendary"; t.Speed = 7
	t.NoHullMG = true
	t.Secondary = { { Kind = "MGTurret", Mount = "Flame", Rest = 0, Arc = { 0, 30 }, Weapon = "Crocodile" } }
	t.Blurb = "A Churchill VII towing 400 gallons of fuel in an armoured trailer, with a flame projector where the hull machine gun was. Eighty one-second bursts of burning fuel out to 110 m - the German infantry dreaded it more than any gun. It keeps its 75 mm."
	C.Tanks.Crocodile = t
end
C.Built.Crocodile = { 800, "About 800 Crocodile kits built" }
-- no bow machine gun at all: the Valentine (its only MG was the coaxial Besa), the StuG III (a casemate with the
-- MG carried inside or on the roof), the Ferdinand as built for Kursk in 1943 (the 1944 Elefant rebuild added the
-- ball-mounted MG 34) and the towed guns. TankCombat drops u.HullMG for these (spec.NoHullMG)
for _, id in { "Valentine", "ValentineUK", "StuG", "StuGF", "StuGG", "Ferdinand", "Pak38", "Pak40", "M1AT57", "ZiS3", "Type1AT", "Flak88" } do
	if C.Tanks[id] then C.Tanks[id].NoHullMG = true end
end
C.Built.Cromwell = { 4016, "4,016 Cromwells built" }; C.Built.ChurchillVII = { 1600, "About 1,600 Churchill VIIs built" }
C.Built.Firefly = { 2100, "About 2,100 Fireflies converted" }; C.Built.Comet = { 1186, "1,186 built" }
C.Built.TOGII = { 1, "One prototype" }; C.Built.BlackPrince = { 6, "Six prototypes" }
C.Built.MatildaUK = { 2987 }; C.Built.ValentineUK = { 8275 }; C.Built.StuartUK = { 5811 }; C.Built.ShermanUK = { 6281 }
C.Crates.UK = { Name = "British Supply Crate" }
C.Defaults.UK = "MatildaUK"
-- one crate for every battle of the British sub-campaign: what Britain fought with there (and, as with the other
-- nations, the one-offs at the top: the TOG II prototype, the Black Prince that came a week too late)
do
	local UKC = {
		{ "UKArras", "Arras Crate", 450, { MatildaUK = "Common", ValentineUK = "Rare" } },
		{ "UKAlamein", "Alamein Crate", 500, { StuartUK = "Common", ValentineUK = "Common", MatildaUK = "Uncommon", ShermanUK = "Rare" } },
		{ "UKCassino", "Cassino Crate", 550, { StuartUK = "Common", ShermanUK = "Common", ValentineUK = "Uncommon", ChurchillVII = "Rare", Firefly = "Epic" } },
		{ "UKGold", "Gold Beach Crate", 600, { ShermanUK = "Common", StuartUK = "Common", Cromwell = "Uncommon", ChurchillVII = "Rare", Firefly = "Epic", Crocodile = "Legendary" } },
		{ "UKCaen", "Goodwood Crate", 650, { ShermanUK = "Common", Cromwell = "Common", ChurchillVII = "Uncommon", Firefly = "Rare", Crocodile = "Epic", TOGII = "Mythic" } },
		{ "UKArnhem", "Market Garden Crate", 700, { Cromwell = "Common", ShermanUK = "Common", ChurchillVII = "Uncommon", Firefly = "Rare", Crocodile = "Epic", TOGII = "Mythic" } },
		{ "UKReichswald", "Veritable Crate", 760, { Cromwell = "Common", ChurchillVII = "Uncommon", Firefly = "Rare", Crocodile = "Epic", Comet = "Legendary", TOGII = "Mythic", BlackPrince = "Unique" } },
	}
	for _, e in UKC do
		local pool = {}
		for id in e[4] do if C.Tanks[id] then table.insert(pool, id) end end
		table.sort(pool)
		C.AreaCrates[e[1]] = { Name = e[2], Faction = "UK", Price = e[3], Pool = pool, Rarity = e[4] }
		table.insert(C.CrateOrder, e[1])
	end
end
-- (the British tanks came after the derived-numbers pass and the admin boxes were made: fill them in here)
do
	local HI = { Legendary = true, Mythic = true, Unique = true, Exotic = true }
	local uk = {}
	for id, t in C.Tanks do
		if t.Faction == "UK" then
			t.Id = t.Id or id
			local g = t.Gun and C.Guns[t.Gun]
			if g then t.Reload = t.Reload or g.Reload; t.Power = t.Power or g.HE; t.Caliber = t.Caliber or g.Cal; t.Pen = t.Pen or g.Pen end
			if HI[t.Rarity] and not t.Hidden then
				table.insert(uk, id)
				local ab = C.AreaCrates.AdminBox
				if ab and not table.find(ab.Pool, id) then table.insert(ab.Pool, id) end
			end
		end
	end
	table.sort(uk)
	if C.AreaCrates.AdminBox then table.sort(C.AreaCrates.AdminBox.Pool) end
	C.AreaCrates.AdminBoxUK = { Name = "Royal Admin Box", Faction = "UK", Pool = uk, Admin = true, MinRarity = "Legendary" }
end
-- "1 in 37" / "1 in 1,200"
function C.OddsText(n)
	if not n or n == math.huge then return "-" end
	local v = n < 10 and (math.floor(n * 10 + 0.5) / 10) or math.floor(n + 0.5)
	local s = tostring(v)
	if v >= 1000 then s = string.format("%d,%03d", math.floor(v / 1000), v % 1000) end
	return "1 in " .. s
end
-- one pull: minRank (pity / admin box) keeps only that rarity or better, at the same relative odds
function C.RollCrate(crateId, minRank, lucky, rng)
	local odds = C.TankOdds(crateId, lucky == true)
	local rank = {}; for k, r in C.Rarities do rank[r.Id] = k end
	minRank = minRank or 1
	local ids, tot = {}, 0
	for id, o in odds do if (rank[o.Rarity] or 0) >= minRank then table.insert(ids, id); tot += o.P end end
	if #ids == 0 then for id, o in odds do table.insert(ids, id); tot += o.P end end
	table.sort(ids)
	if #ids == 0 then return nil end
	local x = (rng and rng:NextNumber() or math.random()) * tot
	for _, id in ids do x -= odds[id].P; if x <= 0 then return id, odds[id].Rarity end end
	return ids[#ids], odds[ids[#ids]].Rarity
end
-- soft-ground class per vehicle ("Good" | "Poor"): Squads.Flotation (H4 rule, 11 Dec 2026)
do local Fl = require(script.Parent:WaitForChild("Flotation")); for id, t in C.Tanks do t.Flotation = t.Flotation or Fl.Of(id) end end
-- real gun limits and turret speeds (Squads.GunLimits, owner 16 Dec 2026): Elev / Depress, a casemate's arc each
-- way (CasemateL / CasemateR; Casemate = the wider, for the code that only asks "is it a casemate"), Traverse
do local GL = require(script.Parent:WaitForChild("GunLimits"))
	for id, t in C.Tanks do local g = GL[id]
		if g then
			t.Elev, t.Depress = g[1], g[2]
			if g[3] then t.CasemateL, t.CasemateR = g[3], g[4]; t.Casemate = math.max(g[3], g[4]) end
			if g[5] then t.Traverse = g[5] end
		end
	end
end
return C

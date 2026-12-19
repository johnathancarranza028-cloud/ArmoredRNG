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
	{ Id = "Legendary", Color = Color3.fromRGB(255, 176, 40),  Chance = 2,  Refund = 400 },
	-- famous heavy hitters built in small numbers (Tiger II): above legendary
	{ Id = "Mythic",    Color = Color3.fromRGB(255, 70, 190),  Chance = 1.0, Refund = 500 },
	-- near one-of-a-kind vehicles (SMK, Jagdtiger): rarer than mythic
	{ Id = "Unique",    Color = Color3.fromRGB(235, 60, 70),   Chance = 0.6, Refund = 600 },
	-- prototypes that fought: one-of-a-kind vehicles (the SU-100Y), rarer than anything
	{ Id = "Exotic",    Color = Color3.fromRGB(40, 235, 215),  Chance = 0.15, Refund = 1000 },
}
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
	K20_45   = { Name = "45 mm 20-K",          Cal = 45,  Pen = 55,  Drop = 7,  Dmg = 34,  HE = 0.6,  Reload = 5.5 },
	KwK36_37 = { Name = "37 mm KwK 36",        Cal = 37,  Pen = 42,  Drop = 5.5,  Dmg = 28,  HE = 0.45, Reload = 4.5 },
	KwK39_50 = { Name = "50 mm KwK 39 L/60",   Cal = 50,  Pen = 82,  Drop = 10,  Dmg = 40,  HE = 0.6,  Reload = 5.5 },
	KwK37_75 = { Name = "75 mm KwK 37 L/24",   Cal = 75,  Pen = 50,  Drop = 2.6,  Dmg = 48,  HE = 1.15, Reload = 7 },
	StuK37   = { Name = "75 mm StuK 37 L/24",  Cal = 75,  Pen = 50,  Drop = 2.6,  Dmg = 48,  HE = 1.15, Reload = 6.5 },
	KwK36_88 = { Name = "88 mm KwK 36",        Cal = 88,  Pen = 146, Drop = 8.8,  Dmg = 80,  HE = 1.3,  Reload = 9 },
	-- the Flak 18/36 "Acht-Acht": the Tiger's gun on a cruciform mount, with a crew of ten feeding it faster
	Flak36_88 = { Name = "8.8 cm Flak 36",     Cal = 88,  Pen = 146, Drop = 8.8,  Dmg = 80,  HE = 1.3,  Reload = 6.5 },
	KwK40_43 = { Name = "75 mm KwK 40 L/43",   Cal = 75,  Pen = 120, Drop = 7.3,  Dmg = 58,  HE = 1.15, Reload = 7 },
	KwK40_48 = { Name = "75 mm KwK 40 L/48",   Cal = 75,  Pen = 129, Drop = 8,  Dmg = 58,  HE = 1.15, Reload = 7.5 },
	StuK40_43 = { Name = "75 mm StuK 40 L/43", Cal = 75,  Pen = 120, Drop = 7.3,  Dmg = 58,  HE = 1.15, Reload = 6.5 },
	StuK40_48 = { Name = "75 mm StuK 40 L/48", Cal = 75,  Pen = 129, Drop = 8,  Dmg = 58,  HE = 1.15, Reload = 7 },
	-- the Pz.III N's short 75 fires hollow-charge rounds: modest pen, but it doesn't fall off with range
	KwK37_75N = { Name = "75 mm KwK 37 L/24 (HEAT)", Cal = 75, Pen = 75, Drop = 0, Dmg = 52, HE = 1.2, Reload = 6.5, HEAT = true },
	KT28     = { Name = "76 mm KT-28",         Cal = 76,  Pen = 36,  Drop = 3.3,  Dmg = 45,  HE = 1.1,  Reload = 8 },
	F34      = { Name = "76 mm F-34",          Cal = 76,  Pen = 80,  Drop = 7.3,  Dmg = 55,  HE = 1.0,  Reload = 8.5 },
	ZiS5     = { Name = "76 mm ZiS-5",         Cal = 76,  Pen = 80,  Drop = 7.3,  Dmg = 55,  HE = 1.0,  Reload = 9 },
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
	M7_76    = { Name = "3-inch M7",           Cal = 76,  Pen = 118, Drop = 4,  Dmg = 60,  HE = 0.9,  Reload = 6.5 },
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
	ZiS3Sh = { Name = "76 mm ZiS-3Sh", Cal = 76, Pen = 82, Drop = 7.7, Dmg = 52, HE = 1.2, Reload = 6.5,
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
	-- French, 1940
	SA18_37  = { Name = "37 mm SA 18",         Cal = 37,  Pen = 18,  Drop = 2.2,  Dmg = 22,  HE = 0.45, Reload = 4.5 },
	SA38_37  = { Name = "37 mm SA 38",         Cal = 37,  Pen = 40,  Drop = 5.5,  Dmg = 26,  HE = 0.4,  Reload = 4.5 },
	SA35_47  = { Name = "47 mm SA 35",         Cal = 47,  Pen = 60,  Drop = 7.3,  Dmg = 34,  HE = 0.55, Reload = 5.5 },
	SA35_75  = { Name = "75 mm SA 35 (hull)",  Cal = 75,  Pen = 40,  Drop = 2.2,  Dmg = 46,  HE = 1.25, Reload = 9 },
	-- infantry anti-tank weapons
	Pak38     = { Name = "50 mm PaK 38",       Cal = 50,  Pen = 82,  Drop = 10,  Dmg = 34,  HE = 0.6, Reload = 3.6 },
	KwK38t    = { Name = "37 mm KwK 38(t)",    Cal = 37,  Pen = 48,  Drop = 5.5,  Dmg = 28,  HE = 0.45, Reload = 4.0 },
	Pak36t_47 = { Name = "47 mm PaK(t)",       Cal = 47,  Pen = 64,  Drop = 7,  Dmg = 36,  HE = 0.5, Reload = 4.2 },
	D5T       = { Name = "85 mm D-5T",         Cal = 85,  Pen = 118, Drop = 6.5, Dmg = 62,  HE = 1.2, Reload = 7.5 },
	-- late-war guns (Pen = mm at ~100 m against a flat plate)
	KwK42     = { Name = "75 mm KwK 42 L/70",  Cal = 75,  Pen = 185, Drop = 9.5, Dmg = 64,  HE = 1.1, Reload = 7 },
	KwK43     = { Name = "88 mm KwK 43 L/71",  Cal = 88,  Pen = 232, Drop = 10,  Dmg = 88,  HE = 1.35, Reload = 8.5 },
	PaK43     = { Name = "88 mm PaK 43 L/71",  Cal = 88,  Pen = 232, Drop = 10,  Dmg = 88,  HE = 1.35, Reload = 8.5 },
	PaK44     = { Name = "128 mm PaK 44 L/55", Cal = 128, Pen = 266, Drop = 9,   Dmg = 140, HE = 2.6, Reload = 15 },
	RW61      = { Name = "380 mm RW 61 rocket mortar", Cal = 380, Pen = 60, Drop = 0, Dmg = 260, HE = 6.0, Reload = 40, Shells = { "HE" },
		Indirect = { Min = 30, Max = 140, Spread = 0.05 } },
	M1_76     = { Name = "76 mm Gun M1",       Cal = 76,  Pen = 116, Drop = 4,   Dmg = 60,  HE = 0.9, Reload = 6 },
	M3_90     = { Name = "90 mm Gun M3",       Cal = 90,  Pen = 165, Drop = 6,   Dmg = 85,  HE = 1.4, Reload = 8 },
	T15E1     = { Name = "90 mm Gun T15E1",    Cal = 90,  Pen = 220, Drop = 7,   Dmg = 90,  HE = 1.4, Reload = 9 },
	D25T      = { Name = "122 mm D-25T",       Cal = 122, Pen = 200, Drop = 6,   Dmg = 125, HE = 2.6, Reload = 20, Shells = { "APHE", "HE" } },
	PaK39     = { Name = "75 mm PaK 39 L/48",  Cal = 75,  Pen = 129, Drop = 8,   Dmg = 58,  HE = 1.15, Reload = 7 },
	PaK42     = { Name = "75 mm PaK 42 L/70",  Cal = 75,  Pen = 185, Drop = 9.5, Dmg = 64,  HE = 1.1, Reload = 7.5 },
	M41_75    = { Name = "75 mm 41M L/25",     Cal = 75,  Pen = 52,  Drop = 2.6, Dmg = 50,  HE = 1.15, Reload = 6.5, Shells = { "AP", "HEAT", "HE" } },
	H40_105   = { Name = "105 mm 40/43M howitzer", Cal = 105, Pen = 90, Drop = 8, Dmg = 95, HE = 2.3, Reload = 12, Shells = { "HEAT", "HE" } },
	Pak40     = { Name = "75 mm PaK 40",       Cal = 75,  Pen = 132, Drop = 9,  Dmg = 52,  HE = 1.0, Reload = 4.2 },
	Type1_47  = { Name = "47 mm Type 1",       Cal = 47,  Pen = 70,  Drop = 7.3,  Dmg = 30,  HE = 0.5, Reload = 3.2 },
	ZiS3_76   = { Name = "76 mm ZiS-3",        Cal = 76,  Pen = 82,  Drop = 7.7,  Dmg = 50,  HE = 1.2, Reload = 4.0 },
	M1_57     = { Name = "57 mm Gun M1",       Cal = 57,  Pen = 105, Drop = 6.6,  Dmg = 42,  HE = 0.7, Reload = 3.8 },
	PzB39     = { Name = "PzB 39 AT rifle",    Cal = 8,   Pen = 30,  Drop = 10, Dmg = 14,  HE = 0 },
	PTRD      = { Name = "PTRD AT rifle",      Cal = 14,  Pen = 35,  Drop = 9,  Dmg = 16,  HE = 0 },
	Type97AT  = { Name = "Type 97 AT rifle",   Cal = 20,  Pen = 30,  Drop = 9,  Dmg = 16,  HE = 0 },
	Panzerfaust = { Name = "Panzerfaust",      Cal = 149, Pen = 140, Drop = 0,  Dmg = 60,  HE = 0.8, HEAT = true },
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
	-- turret (at 500 m or closer) and the vision ports (to blind it, not to pierce it)
	Tiger = A({ Front = { 100, 10 }, Glacis = { 60, 80 }, Driver = { 100, 10 }, Visor = { 100, 0 }, Lower = { 100, 24 }, Side = { 80, 0 }, SideLow = { 68, 0, Weak = true }, Rear = { 80, 8 }, Top = 25, DriverSide = -1 },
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
	StuGF = A({ Front = { 80, 10 }, Glacis = { 50, 75 }, Driver = { 80, 10 }, Visor = { 50, 0, Weak = true }, Lower = { 80, 21 }, Side = { 30, 0 }, Rear = { 30, 10 }, Top = 10, DriverSide = -1 },
	         { Front = { 80, 10 }, Mantlet = { 50, 0 }, Side = { 30, 0 }, Rear = { 30, 0 }, Roof = 10 }),
	StuGG = A({ Front = { 80, 10 }, Glacis = { 50, 75 }, Driver = { 80, 10 }, Visor = { 50, 0, Weak = true }, Lower = { 80, 21 }, Side = { 30, 11 }, Rear = { 30, 10 }, Top = 10, DriverSide = -1 },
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
	-- late-war armour
	Panther = A({ Front = { 80, 55 }, Driver = { 80, 55 }, Lower = { 60, 55 }, Side = { 50, 30 }, SideLow = { 40, 0, Weak = true }, Rear = { 40, 30 }, Top = 16, DriverSide = -1 },
	         { Front = { 100, 10 }, Mantlet = { 100, 0 }, Side = { 45, 25 }, Rear = { 45, 25 }, Roof = 16 }),
	TigerII = A({ Front = { 150, 50 }, Driver = { 150, 50 }, Lower = { 100, 50 }, Side = { 80, 25 }, Rear = { 80, 30 }, Top = 40, DriverSide = -1 },
	         { Front = { 180, 9 }, Mantlet = { 180, 0 }, Side = { 80, 21 }, Rear = { 80, 20 }, Roof = 40 }),
	Jagdpanther = A({ Front = { 80, 55 }, Driver = { 80, 55 }, Lower = { 60, 55 }, Side = { 50, 30 }, SideLow = { 40, 0, Weak = true }, Rear = { 40, 35 }, Top = 25, DriverSide = -1 },
	         { Front = { 80, 55 }, Mantlet = { 100, 0 }, Side = { 50, 30 }, Rear = { 40, 35 }, Roof = 25 }),
	Ferdinand = A({ Front = { 200, 10 }, Driver = { 200, 10 }, Lower = { 100, 35 }, Side = { 80, 0 }, Rear = { 80, 0 }, Top = 30, DriverSide = -1 },
	         { Front = { 200, 25 }, Mantlet = { 125, 0 }, Side = { 80, 30 }, Rear = { 80, 0 }, Roof = 30 }),
	Jagdtiger = A({ Front = { 150, 50 }, Driver = { 150, 50 }, Lower = { 100, 50 }, Side = { 80, 25 }, Rear = { 80, 30 }, Top = 40, DriverSide = -1 },
	         { Front = { 250, 15 }, Mantlet = { 250, 0 }, Side = { 80, 25 }, Rear = { 80, 5 }, Roof = 40 }),
	Sturmtiger = A({ Front = { 100, 10 }, Driver = { 150, 45 }, Lower = { 100, 24 }, Side = { 80, 0 }, SideLow = { 68, 0, Weak = true }, Rear = { 80, 8 }, Top = 25, DriverSide = -1 },
	         { Front = { 150, 45 }, Mantlet = { 150, 0 }, Side = { 80, 20 }, Rear = { 80, 10 }, Roof = 40 }),
	M18 = A({ Front = { 13, 38 }, Driver = { 13, 38 }, Lower = { 13, 55 }, Side = { 13, 23 }, Rear = { 13, 13 }, Top = 8, DriverSide = -1 },
	         { Front = { 25, 23 }, Mantlet = { 19, 0 }, Side = { 13, 20 }, Rear = { 13, 20 }, Roof = 0 }),
	Jumbo = A({ Front = { 100, 47 }, Driver = { 100, 47 }, Lower = { 108, 45 }, Side = { 76, 0 }, Rear = { 38, 0 }, Top = 19, DriverSide = -1 },
	         { Front = { 150, 0 }, Mantlet = { 177, 0 }, Side = { 152, 0 }, Rear = { 152, 0 }, Roof = 25 }),
	M26 = A({ Front = { 102, 46 }, Driver = { 102, 46 }, Lower = { 76, 53 }, Side = { 76, 0 }, SideLow = { 51, 0, Weak = true }, Rear = { 51, 10 }, Top = 22, DriverSide = -1 },
	         { Front = { 102, 0 }, Mantlet = { 114, 0 }, Side = { 76, 0 }, Rear = { 76, 0 }, Roof = 25 }),
	T26E4 = A({ Front = { 140, 46 }, Driver = { 140, 46 }, Lower = { 76, 53 }, Side = { 76, 0 }, SideLow = { 51, 0, Weak = true }, Rear = { 51, 10 }, Top = 22, DriverSide = -1 },
	         { Front = { 140, 0 }, Mantlet = { 190, 0 }, Side = { 76, 0 }, Rear = { 76, 0 }, Roof = 25 }),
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
		Health = 115, Speed = 11, Traverse = 22, Gun = "KT28", Armour = "T28", Year = 1933,
		Secondary = { { Kind = "MGTurret", Mount = "MG1", Arc = { 55, 110 }, Weapon = "DT" }, { Kind = "MGTurret", Mount = "MG2", Arc = { -55, 110 }, Weapon = "DT" } },
		Blurb = "Three-turreted medium tank: short 76 mm main gun plus two machine-gun turrets that pick their own targets." },
	-- the T-35 land battleship: five turrets — 76 mm main, two 45 mm (front right, rear left) and two MG turrets
	T35  = { Name = "T-35", Short = "T-35", Faction = "USSR", Type = "Heavy", Template = "T35_Small", Rarity = "Mythic",
		Health = 210, Speed = 6.5, Traverse = 18, Gun = "KT28", Armour = "T35", Year = 1933,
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
	KV1  = { Name = "KV-1 (L-11)", Short = "KV-1", Faction = "USSR", Type = "Heavy", Template = "KV1L11_Small", Rarity = "Epic",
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
	M4A2 = { Name = "M4A2 Sherman", Short = "M4A2", Faction = "US", Type = "Medium", Template = "M4A2_Small", Rarity = "Rare",
		Health = 128, Speed = 13, Traverse = 30, Gun = "M3_75", Armour = "M4", Year = 1942,
		Blurb = "Twin diesel Sherman: welded 51 mm glacis, more torque, harder to set alight." },
	M10  = { Name = "M10 Wolverine", Short = "M10", Faction = "US", Type = "TD", Template = "M10_Small", Rarity = "Epic",
		Health = 105, Speed = 13, Traverse = 9, Gun = "M7_76", Armour = "M10", Year = 1942, OpenTop = true,
		Blurb = "A 3-inch gun on a Sherman chassis in an open turret: punches through a Panzer IV front at range, slow to traverse." },
	M7   = { Name = "M7 Priest", Short = "Priest", Faction = "US", Type = "Artillery", Template = "M7_Small", Rarity = "Legendary",
		Health = 95, Speed = 12, Traverse = 14, Gun = "M2A1_105", Armour = "M7", Year = 1942, Casemate = 22, OpenTop = true,
		Blurb = "Self-propelled artillery: a 105 mm howitzer that drops shells on anything your platoon spots, up to 250 studs away. Stays back from the line." },
	M3GMC = { Name = "M3 GMC", Short = "M3 GMC", Faction = "US", Type = "TD", Template = "M3GMC_Small", Rarity = "Epic",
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
		Blurb = "The 'Acht-Acht': an anti-aircraft gun turned tank killer. It can knock out any Allied tank from far beyond the range it can be seen at - but it's tall, and its crew stand in the open.", Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.6, 0.05, 0.3), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(86, 92, 84), Legs = Color3.fromRGB(80, 84, 78), Helmet = Color3.fromRGB(70, 76, 72) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.6, 0.05, 0.35), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(86, 92, 84), Legs = Color3.fromRGB(80, 84, 78), Helmet = Color3.fromRGB(70, 76, 72) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.1, 0.05, 0.75), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(86, 92, 84), Legs = Color3.fromRGB(80, 84, 78), Helmet = Color3.fromRGB(70, 76, 72) } } } },
	Type1AT = { Name = "Type 1 47 mm AT gun", Short = "Type 1", Faction = "Japan", Type = "AT", Template = "Type1AT_Small", Rarity = "Enemy",
		Health = 30, Speed = 0, Traverse = 22, Gun = "Type1_47", Armour = "ATGun", Year = 1942, Casemate = 30, Static = true,
		Blurb = "Japan's best anti-tank gun of the war, dug into jungle cover.", Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.55, 0.05, 0.25), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(128, 116, 72), Legs = Color3.fromRGB(120, 108, 70), Helmet = Color3.fromRGB(104, 98, 64) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.5, 0.05, 0.45), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(128, 116, 72), Legs = Color3.fromRGB(120, 108, 70), Helmet = Color3.fromRGB(104, 98, 64) } } } },
	ZiS3 = { Name = "76 mm ZiS-3", Short = "ZiS-3", Faction = "USSR", Type = "AT", Template = "ZiS3_Small", Rarity = "Enemy",
		Health = 40, Speed = 0, Traverse = 20, Gun = "ZiS3_76", Armour = "ATGun", Year = 1942, Casemate = 30, Static = true,
		Blurb = "Soviet divisional gun used as an anti-tank gun: a tough, simple 76 mm.", Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.55, 0.05, 0.25), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(120, 112, 76), Legs = Color3.fromRGB(96, 92, 66), Helmet = Color3.fromRGB(70, 86, 56) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.5, 0.05, 0.45), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(120, 112, 76), Legs = Color3.fromRGB(96, 92, 66), Helmet = Color3.fromRGB(70, 86, 56) } } } },
	M1AT57 = { Name = "57 mm Gun M1", Short = "57mm M1", Faction = "US", Type = "AT", Template = "M1AT57_Small", Rarity = "Enemy",
		Health = 38, Speed = 0, Traverse = 20, Gun = "M1_57", Armour = "ATGun", Year = 1943, Casemate = 30, Static = true,
		Blurb = "The US copy of the British 6-pounder: a light, hard-hitting 57 mm anti-tank gun.", Secondary = { { Kind = "Crew", Static = true, Pos = Vector3.new(-0.55, 0.05, 0.25), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(104, 100, 72), Legs = Color3.fromRGB(110, 98, 74), Helmet = Color3.fromRGB(84, 92, 62) } }, { Kind = "Crew", Static = true, Pos = Vector3.new(0.5, 0.05, 0.45), Arc = { 0, 0 }, Tint = { Coat = Color3.fromRGB(104, 100, 72), Legs = Color3.fromRGB(110, 98, 74), Helmet = Color3.fromRGB(84, 92, 62) } } } },
	PzII = { Name = "Panzer II F", Short = "Pz.II", Faction = "Germany", Type = "Light", Template = "PzII_Small", Rarity = "Enemy",
		Health = 70, Speed = 14, Traverse = 30, Gun = "KwK30", Armour = "PzII", Year = 1941 },
	PzIV = { Name = "Panzer IV F1", Short = "Pz.IV", Faction = "Germany", Type = "Medium", Template = "PzIV_Small", Rarity = "Enemy",
		Health = 110, Speed = 12, Traverse = 26, Gun = "KwK37_75", Armour = "PzIV", Year = 1941 },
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
	PzIIIM = { Name = "Panzer III M", Short = "Pz.III M", Faction = "Germany", Type = "Medium", Template = "PzIIIM_Small", Rarity = "Uncommon",
		Health = 112, Speed = 12.5, Traverse = 28, Gun = "KwK39_50", Armour = "PzIIIM", Year = 1942,
		Blurb = "Spaced plate up front and skirts down the sides: the toughest of the 50 mm Pz.IIIs." },
	PzIIIN = { Name = "Panzer III N", Short = "Pz.III N", Faction = "Germany", Type = "Medium", Template = "PzIIIN_Small", Rarity = "Uncommon",
		Health = 115, Speed = 12.5, Traverse = 28, Gun = "KwK37_75N", Armour = "PzIIIM", Year = 1942,
		Blurb = "Close-support Pz.III with the short 75: devastating HE on infantry, and hollow-charge rounds that punch the same at any range." },
	PzIVF2 = { Name = "Panzer IV F2", Short = "Pz.IV F2", Faction = "Germany", Type = "Medium", Template = "PzIVF2_Small", Rarity = "Rare",
		Health = 115, Speed = 12, Traverse = 24, Gun = "KwK40_43", Armour = "PzIVF2", Year = 1942,
		Blurb = "The 'Mark IV Special': the long 75 turned the Pz.IV into a tank-killer overnight." },
	PzIVG = { Name = "Panzer IV G", Short = "Pz.IV G", Faction = "Germany", Type = "Medium", Template = "PzIVG_Small", Rarity = "Epic",
		Health = 120, Speed = 11.5, Traverse = 24, Gun = "KwK40_48", Armour = "PzIVG", Year = 1943,
		Blurb = "80 mm on the nose and the L/48: the workhorse that carried the German panzer arm into 1943." },
	StuGF = { Name = "StuG III F", Short = "StuG F", Faction = "Germany", Type = "SPG", Template = "StuGF_Small", Rarity = "Rare",
		Health = 110, Speed = 12, Traverse = 18, Gun = "StuK40_43", Armour = "StuGF", Year = 1942, Casemate = 12,
		Blurb = "Low, thick-fronted and armed with the long 75: an ambusher's tank. Hard to spot, quick to the first shot." },
	StuGG = { Name = "StuG III G", Short = "StuG G", Faction = "Germany", Type = "SPG", Template = "StuGG_Small", Rarity = "Epic",
		Health = 115, Speed = 11.5, Traverse = 18, Gun = "StuK40_48", Armour = "StuGG", Year = 1943, Casemate = 12,
		Blurb = "The definitive StuG: wider superstructure, L/48 gun, 80 mm front. The most numerous German AFV of the war." },
	-- an assault howitzer, not artillery: it rolls up with the platoon and fires straight at what it sees,
	-- and only lobs HE (StuH42_105.Indirect) when nothing is in its own sights (TankCombat: dual-role)
	StuH42 = { Name = "StuH 42", Short = "StuH 42", Faction = "Germany", Type = "SPG", Template = "StuH42_Small", Rarity = "Epic",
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
	ISU152 = { Name = "ISU-152", Short = "ISU-152", Faction = "USSR", Type = "SPG", Template = "ISU152_Small", Rarity = "Unique",
		Health = 195, Speed = 9, Traverse = 12, Gun = "ML20S", Armour = "ISU152", Year = 1943, Casemate = 10,
		Blurb = "'Zveroboy' - the beast-killer. A 152 mm gun-howitzer in a 90 mm casemate on the IS hull (successor to the SU-152 that fought at Kursk). Its 43 kg HE shell wrecks a Tiger even without getting through; long reload." },
	-- enemy self-propelled artillery: sits back in the deep zones and shells whatever its side can see
	Bison = { Name = "Sturmpanzer I Bison", Short = "Bison", Faction = "Germany", Type = "Artillery", Template = "Bison_Small", Rarity = "Epic",
		Health = 65, Speed = 9, Traverse = 10, Gun = "sIG33", Armour = "Bison", Year = 1940, Casemate = 12, OpenTop = true,
		Blurb = "The first German self-propelled gun: a 15 cm infantry gun bolted, wheels and all, onto a Panzer I. Top-heavy, overloaded and slow - but its 38 kg shell flattens anything it lands on, up to 160 studs away." },
	Wespe = { Name = "Wespe (Sd.Kfz. 124)", Short = "Wespe", Faction = "Germany", Type = "Artillery", Template = "Wespe_Small", Rarity = "Epic",
		Health = 80, Speed = 13, Traverse = 14, Gun = "LeFH18", Armour = "Wespe", Year = 1943, Casemate = 20, OpenTop = true,
		Blurb = "A 10.5 cm field howitzer in an open box on a Panzer II chassis: drops HE up to 220 studs onto anything your platoon spots. Paper-thin - keep it at the back." },
	Marder3 = { Name = "Marder III Ausf. M (Sd.Kfz. 138)", Short = "Marder III", Faction = "Germany", Type = "TD", Template = "Marder3_Small", Rarity = "Enemy",
		Health = 70, Speed = 12, Traverse = 16, Gun = "Pak40", Armour = "Marder3", Year = 1943, Casemate = 21, OpenTop = true,
		Blurb = "A 7.5 cm PaK 40 on the little Czech Pz 38(t) chassis, fighting compartment at the back. Hits like a Panther from ambush, but the open 10 mm box shrugs off nothing - HE through the roof finishes it." },
	KV85 = { Name = "KV-85", Short = "KV-85", Faction = "USSR", Type = "Heavy", Template = "KV85_Small", Rarity = "Rare",
		Health = 185, Speed = 9, Traverse = 20, Gun = "D5T", Armour = "KV85", Year = 1943,
		Blurb = "The stop-gap that bridged the KV-1 and the IS-2: the KV-1S hull with the IS-85 turret and an 85 mm gun. Only 148 were built, but they reached the front in time to shoot it out with Tigers and Panthers in Ukraine." },
	-- late-war vehicles
	-- Operation Spring Awakening (Vienna crate)
	PzIVH = { Name = "Panzer IV Ausf. H", Short = "Pz.IV H", Faction = "Germany", Type = "Medium", Template = "PzIVH_Small", Rarity = "Common",
		Health = 125, Speed = 11.5, Traverse = 26, Gun = "KwK40_48", Armour = "PzIVH", Year = 1944,
		Blurb = "The workhorse: 80 mm on the nose, the long 75, side skirts against Soviet anti-tank rifles. Still the backbone of every panzer regiment in 1945." },
	PzIVJ = { Name = "Panzer IV Ausf. J", Short = "Pz.IV J", Faction = "Germany", Type = "Medium", Template = "PzIVJ_Small", Rarity = "Common",
		Health = 120, Speed = 11, Traverse = 20, Gun = "KwK40_48", Armour = "PzIVH", Year = 1945,
		Blurb = "The last, simplified Panzer IV: no turret motor - the gunner cranks it round by hand - wire-mesh skirts and fewer return rollers. Built fast, built cheap, still dangerous." },
	PantherA = { Name = "Panther Ausf. A", Short = "Panther A", Faction = "Germany", Type = "Medium", Template = "PantherA_Small", Rarity = "Epic",
		Health = 160, Speed = 11.5, Traverse = 22, Gun = "KwK42", Armour = "Panther", Year = 1944,
		Blurb = "The mature Panther with the new cast cupola and ball-mounted hull MG. The 75 L/70 goes through a T-34-85 at any range it can see." },
	PantherG = { Name = "Panther Ausf. G", Short = "Panther G", Faction = "Germany", Type = "Medium", Template = "PantherG_Small", Rarity = "Epic",
		Health = 160, Speed = 11.5, Traverse = 22, Gun = "KwK42", Armour = "Panther", Year = 1944,
		Blurb = "The final production Panther: simpler hull sides, no driver's visor in the glacis. Germany's premier tank, sent to Hungary by the hundred for the last offensive." },
	PantherSperber = { Name = "Panther Ausf. G (Sperber)", Short = "Panther Sperber", Faction = "Germany", Type = "Medium", Template = "PantherSperber_Small", Rarity = "Mythic",
		Health = 160, Speed = 11.5, Traverse = 22, Gun = "KwK42", Armour = "Panther", Year = 1945,
		Blurb = "One of a small company fitted with the FG 1250 infrared searchlight and Sperber night sight. Spring Awakening opened in the dark; these were the tanks that could see." },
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
		Health = 160, Speed = 11.5, Traverse = 22, Gun = "KwK42", Armour = "Panther", Year = 1943,
		Blurb = "The answer to the T-34: 80 mm of sloped glacis and a long 75 that goes through almost anything. First blooded at Kursk, where half broke down before the fight; by 1944 the best tank of the war." },
	TigerII = { Name = "Tiger II (Henschel)", Short = "Tiger II", Faction = "Germany", Type = "Heavy", Template = "TigerII_Small", Rarity = "Mythic",
		Health = 230, Speed = 8.5, Traverse = 12, Gun = "KwK43", Armour = "TigerII", Year = 1944,
		Blurb = "The King Tiger: 150 mm at 50 degrees, 180 mm on the turret and the 88 L/71 that kills anything at any range. Under 500 built, mechanically fragile, nearly invulnerable from the front." },
	Jagdpanther = { Name = "Jagdpanther", Short = "Jagdpanther", Faction = "Germany", Type = "TD", Template = "Jagdpanther_Small", Rarity = "Legendary",
		Health = 175, Speed = 11, Traverse = 16, Gun = "PaK43", Armour = "Jagdpanther", Year = 1944, Casemate = 11,
		Blurb = "The Panther chassis with the 88 L/71 in a sloped casemate: fast, low and lethal - perhaps the best tank destroyer of the war. About 415 built." },
	Ferdinand = { Name = "Panzerjaeger Tiger (P) Ferdinand", Short = "Ferdinand", Faction = "Germany", Type = "TD", Template = "Ferdinand_Small", Rarity = "Mythic",
		Health = 240, Speed = 6.5, Traverse = 9, Gun = "PaK43", Armour = "Ferdinand", Year = 1943, Casemate = 12,
		Blurb = "91 built on Porsche's failed Tiger chassis: 200 mm of front armour and the 88 L/71. Unstoppable at Kursk from the front, slow and helpless without infantry." },
	Jagdtiger = { Name = "Jagdtiger", Short = "Jagdtiger", Faction = "Germany", Type = "TD", Template = "Jagdtiger_Small", Rarity = "Unique",
		Health = 260, Speed = 7, Traverse = 9, Gun = "PaK44", Armour = "Jagdtiger", Year = 1944, Casemate = 10,
		Blurb = "The heaviest armoured vehicle to fight in the war: 250 mm of casemate and a 128 mm gun. Only about 80 were built, and most broke down before they fired." },
	Sturmtiger = { Name = "Sturmtiger", Short = "Sturmtiger", Faction = "Germany", Type = "SPG", Template = "Sturmtiger_Small", Rarity = "Mythic",
		Health = 200, Speed = 7, Traverse = 10, Gun = "RW61", Armour = "Sturmtiger", Year = 1944, Casemate = 10,
		Blurb = "18 built: a Tiger I with a 380 mm naval rocket mortar meant to level whole buildings. Each round weighs 350 kg; reloading takes a crane and minutes." },
	M18 = { Name = "M18 Hellcat", Short = "M18", Faction = "US", Type = "TD", Template = "M18_Small", Rarity = "Epic",
		Health = 75, Speed = 18, Traverse = 30, Gun = "M1_76", Armour = "M18", Year = 1944, OpenTop = true,
		Blurb = "The fastest tracked vehicle of the war - 55 mph on a road. A 76 mm gun in an open turret, armour you could punch through with a rifle; hit and run." },
	Jumbo = { Name = "M4A3E2 Sherman Jumbo", Short = "Jumbo", Faction = "US", Type = "Medium", Template = "Jumbo_Small", Rarity = "Legendary",
		Health = 175, Speed = 8.5, Traverse = 22, Gun = "M1_76", Armour = "Jumbo", Year = 1944,
		Blurb = "An assault Sherman with 100 mm on the hull front and 150 mm on the turret. Only 254 built; they led the column at every ambush in the Bulge and the relief of Bastogne." },
	M26 = { Name = "M26 Pershing", Short = "M26", Faction = "US", Type = "Heavy", Template = "M26_Small", Rarity = "Mythic",
		Health = 170, Speed = 10, Traverse = 22, Gun = "M3_90", Armour = "M26", Year = 1945,
		Blurb = "America's first real heavy tank: 102 mm of armour and a 90 mm gun that could face a Tiger. Only about twenty reached combat in Europe before the war ended." },
	T26E4 = { Name = "T26E4 Super Pershing", Short = "Super Pershing", Faction = "US", Type = "Heavy", Template = "T26E4_Small", Rarity = "Unique",
		Health = 185, Speed = 9.5, Traverse = 18, Gun = "T15E1", Armour = "T26E4", Year = 1945,
		Blurb = "One of a kind: a Pershing with the long T15E1 90 mm and extra plate welded on in the field. Knocked out a Panther in Cologne in its only action." },
	IS2 = { Name = "IS-2 (1944)", Short = "IS-2", Faction = "USSR", Type = "Heavy", Template = "IS2_Small", Rarity = "Unique",
		Health = 200, Speed = 9, Traverse = 16, Gun = "D25T", Armour = "IS2", Year = 1944,
		Blurb = "The breakthrough tank of the Red Army: 120 mm of sloped armour and a 122 mm gun whose shell could knock a Panther's turret off. Slow to reload - 28 rounds carried." },
	Pz38t = { Name = "Panzer 38(t) Ausf. B", Short = "Pz.38(t)", Faction = "Germany", Type = "Light", Template = "Pz38t_Small", Rarity = "Common",
		Health = 75, Speed = 15, Traverse = 34, Gun = "KwK38t", Armour = "Pz38t", Year = 1940,
		Blurb = "The Czech tank the Wehrmacht took over in 1939 - a third of the panzers in France were Czech-built. Fast and reliable, with a sharp little 37 mm gun, but only 25 mm of riveted plate." },
	PzJgI = { Name = "Panzerjaeger I", Short = "Pz.Jg. I", Faction = "Germany", Type = "TD", Template = "PzJgI_Small", Rarity = "Uncommon",
		Health = 55, Speed = 13, Traverse = 30, Gun = "Pak36t_47", Armour = "PzJgI", Year = 1940, Casemate = 17, OpenTop = true,
		Blurb = "Germany's first tank destroyer: a Czech 47 mm gun behind a small shield on a Panzer I. Out-hits every tank in France 1940 - but a rifle bullet through the open back is a real risk." },
	Marder2 = { Name = "Marder II (Sd.Kfz. 131)", Short = "Marder II", Faction = "Germany", Type = "TD", Template = "Marder2_Small", Rarity = "Rare",
		Health = 65, Speed = 13, Traverse = 18, Gun = "Pak40", Armour = "Marder2", Year = 1942, Casemate = 28, OpenTop = true,
		Blurb = "A 7.5 cm PaK 40 bolted onto a Panzer II: the answer to the T-34 in 1942. Kills anything the Soviets have at long range, but the open 10 mm box will not stop much coming back." },
	Marder3H = { Name = "Marder III Ausf. H (Sd.Kfz. 138)", Short = "Marder III H", Faction = "Germany", Type = "TD", Template = "Marder3H_Small", Rarity = "Rare",
		Health = 70, Speed = 12, Traverse = 16, Gun = "Pak40", Armour = "Marder3H", Year = 1942, Casemate = 21, OpenTop = true,
		Blurb = "The PaK 40 on the Czech 38(t) chassis, gun up front. Low, quick and deadly from cover - 50 mm on the hull nose, but only 15 mm round the gun and nothing on top." },
	PW42 = { Name = "Panzerwerfer 42 (Maultier)", Short = "Panzerwerfer", Faction = "Germany", Type = "Artillery", Template = "PW42_Small", Rarity = "Unique",
		Health = 70, Speed = 12, Traverse = 20, Gun = "NbW41", Armour = "Maultier", Year = 1943,
		Blurb = "Ten 15 cm rocket tubes on an armoured half-track: a screaming 10-rocket salvo onto anything your platoon spots up to 240 studs away, then a 40 s reload. The launcher turns all the way round, but there's no direct fire." },
	BM13 = { Name = "BM-13 Katyusha", Short = "Katyusha", Faction = "USSR", Type = "Artillery", Template = "BM13_Small", Rarity = "Legendary",
		Health = 45, Speed = 11, Traverse = 10, Gun = "M13", Armour = "Lorry", Year = 1941, Casemate = 10,
		Blurb = "'Stalin's organ': 16 rockets rippled off in three seconds onto anything your platoon spots, up to 260 studs away. No direct fire and no armour - keep it well back." },
	HoNi = { Name = "Type 1 Ho-Ni I", Short = "Ho-Ni I", Faction = "Japan", Type = "Artillery", Template = "HoNi_Small", Rarity = "Enemy",
		Health = 70, Speed = 11, Traverse = 12, Gun = "Type90_75", Armour = "HoNi", Year = 1942, Casemate = 10, OpenTop = true,
		Blurb = "A 75 mm field gun behind a shield on a Chi-Ha chassis." },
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
	M36 = { Name = "M36 Jackson", Short = "M36", Faction = "US", Type = "TD", Template = "M36_Small", Rarity = "Epic",
		Health = 110, Speed = 13.5, Traverse = 22, Gun = "M3_90", Armour = "M36", Year = 1944, OpenTop = true,
		Blurb = "An open-topped turret with the 90 mm M3: the only American gun of 1944 that could kill a Panther from the front at range." },
	M24 = { Name = "M24 Chaffee", Short = "M24", Faction = "US", Type = "Light", Template = "M24_Small", Rarity = "Uncommon",
		Health = 80, Speed = 15.5, Traverse = 30, Gun = "M3_75", Armour = "M24", Year = 1944,
		Blurb = "The Stuart's replacement: torsion-bar suspension, a light 75 mm and a speed of 56 km/h. Rushed to the Ardennes in December 1944." },
	Puma = { Name = "Sd.Kfz. 234/2 Puma", Short = "Puma", Faction = "Germany", Type = "Light", Template = "Puma_Small", Rarity = "Rare",
		Health = 60, Speed = 17, Traverse = 30, Gun = "KwK39_50", Armour = "Puma", Year = 1944,
		Blurb = "An eight-wheeled armoured car with a 50 mm L/60 in a closed turret: the fastest thing on the battlefield, and a scout that bites." },
	Nashorn = { Name = "Nashorn", Short = "Nashorn", Faction = "Germany", Type = "TD", Template = "Nashorn_Small", Rarity = "Epic",
		Health = 85, Speed = 12, Traverse = 14, Gun = "PaK43", Armour = "Nashorn", Year = 1943, Casemate = 15, OpenTop = true,
		Blurb = "The 88 L/71 on a tall, open, thin-skinned hull: it kills anything from very far away, and must never be caught up close." },
	Sdkfz251_22 = { Name = "Sd.Kfz. 251/22", Short = "251/22", Faction = "Germany", Type = "TD", Template = "Sdkfz251_22_Small", Rarity = "Unique",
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
		local f = a.Hull.Front
		t.FrontArmour = math.floor(f[1] / math.cos(math.rad(f[2])) + 0.5)
		t.SideArmour = a.Hull.Side[1]
	end
end
C.Defaults = { USSR = "T26", US = "M2A4", Germany = "PzII" }
-- every player tank comes out of a crate now (nothing is simply issued); the enemy armour you meet early on
-- turns up in the crates of the later fronts where that nation is yours to command
local CRATE_RARITY = {
	PzII = "Common", PzIIIE = "Uncommon", PzIIIL = "Rare", StuG = "Rare", PzIV = "Epic", Tiger = "Legendary",
	T34 = "Rare", T34_1940 = "Uncommon", T34_1942 = "Rare", T34_1943 = "Epic",
}
for id, r in CRATE_RARITY do C.Tanks[id].Rarity = r end
C.Crates.Germany = { Name = "German Supply Crate" }
-- one crate per front, named for it: the tanks that fought there
C.AreaCrates = {
	-- (no Sherman on Guadalcanal: it hadn't reached the Pacific yet in 1942)
	Pacific    = { Name = "Guadalcanal Crate", Faction = "US",      Pool = { "M2A4", "M3Stuart", "LVT", "M3GMC" } },
	Leningrad  = { Name = "Leningrad Crate",   Faction = "USSR",    Pool = { "T26", "BT5", "T60", "BT7", "T28", "T34_1940", "KV1", "KV2", "KV1Z", "SMK" } },
	Paris      = { Name = "Fall Rot Crate",    Faction = "Germany", Pool = { "PzII", "Pz38t", "PzIIIE", "PzJgI", "StuG", "PzIV", "Bison" },
		Rarity = { PzII = "Common", Pz38t = "Common", PzJgI = "Uncommon" } },
	Moscow     = { Name = "Moscow Crate",      Faction = "USSR",    Pool = { "T26", "T60", "BT7", "Valentine", "MatildaII", "T34_1940", "T34", "KV1", "KV1Z", "KV2", "T35", "BM13", "SU100Y" },
		Rarity = { T60 = "Common", BT7 = "Uncommon", KV1 = "Rare", KV1Z = "Epic" } },
	Stalingrad = { Name = "Stalingrad Crate",  Faction = "Germany", Pool = { "PzIIIL", "PzIIIJ1", "PzIIIM", "PzIVF2", "StuGF", "Marder2", "Marder3H", "PzIVG", "StuGG", "PzIIIN", "StuH42", "Wespe", "PW42" },
		Rarity = { PzIIIL = "Common", Marder2 = "Rare", Marder3H = "Rare" } },
	Tunisia    = { Name = "Kasserine Crate",   Faction = "US",      Pool = { "M3Stuart", "M3Lee", "M4A1", "M4S", "M4A2", "M3GMC", "M10", "M7" },
		Rarity = { M3Stuart = "Common", M4S = "Uncommon", M3GMC = "Rare" } },
	-- (by 1943 the ZiS-5 KV-1 was an old workhorse: a Rare here, not a Legendary)
	Kursk      = { Name = "Kursk Crate",       Faction = "USSR",    Pool = { "T60", "T28", "T34", "T34_1942", "T34_1943", "KV1", "KV2", "KV1Z", "BM13", "SU76M", "ISU152" }, Rarity = { KV1 = "Uncommon", KV1Z = "Rare", ISU152 = "Mythic" } },
	DDay       = { Name = "Omaha Crate",       Faction = "US",      Pool = { "LVT", "M3GMC", "M4S" }, Rarity = { M4S = "Common" } },
	Normandy   = { Name = "Bocage Crate",      Faction = "US",      Pool = { "M3Stuart", "LVT", "M3GMC", "M4S", "M10", "M18" }, Rarity = { M4S = "Common" } },
	Bastogne   = { Name = "Bastogne Crate",    Faction = "US",      Pool = { "M3GMC", "M4S", "M4A1", "M18", "M4A3E8", "Jumbo" }, Rarity = { M4S = "Common" } },
	Bulge      = { Name = "Ardennes Crate",    Faction = "US",      Pool = { "M3GMC", "M4S", "M4A1", "M24", "M10", "M4A3E8", "M18", "M36", "Jumbo", "M26", "T26E4" }, Rarity = { M4S = "Common" } },
	-- Operation Spring Awakening, Hungary, March 1945: the last German offensive of the war
	Vienna     = { Name = "Spring Awakening Crate", Faction = "Germany", Pool = { "PzIVH", "PzIVJ", "StuGG", "Hetzer", "JgPzIV", "PzIV70", "StuH42", "Puma", "PantherA", "PantherG", "Nashorn", "TigerE", "Jagdpanther", "PantherSperber", "TigerII", "Jagdtiger", "Sdkfz251_22" },
		Rarity = { PzIVH = "Common", PzIVJ = "Common", StuGG = "Common", Hetzer = "Uncommon", JgPzIV = "Rare", PzIV70 = "Rare", StuH42 = "Rare", Puma = "Rare", Nashorn = "Epic", PantherA = "Epic", PantherG = "Epic",
			TigerE = "Legendary", Jagdpanther = "Legendary", PantherSperber = "Mythic", TigerII = "Mythic", Jagdtiger = "Unique", Sdkfz251_22 = "Unique" } },
	Berlin     = { Name = "Berlin Crate",      Faction = "USSR",    Pool = { "SU76M", "T34", "T34_1943", "T3485", "KV1Z", "KV85", "BM13", "ISU152", "IS2" },
		Rarity = { SU76M = "Common", T34 = "Common", T3485 = "Common", KV1Z = "Uncommon", KV85 = "Rare", BM13 = "Epic", ISU152 = "Legendary", IS2 = "Unique" } },
	NewGuinea  = { Name = "New Guinea Crate",  Faction = "US",      Pool = { "M2A4", "M3Stuart", "M3Lee", "M4A1", "M3GMC", "M10" },
		Rarity = { M2A4 = "Common", M3Stuart = "Common", M3Lee = "Uncommon", M4A1 = "Rare", M3GMC = "Rare", M10 = "Epic" } },
	Okinawa    = { Name = "Okinawa Crate",     Faction = "US",      Pool = { "LVT", "M4S", "M4A1", "M4A2", "M3GMC", "M10", "M7" },
		Rarity = { LVT = "Common", M4S = "Common", M4A1 = "Uncommon", M4A2 = "Uncommon", M3GMC = "Rare", M10 = "Rare", M7 = "Epic" } },
}
C.CrateOrder = { "Pacific", "Leningrad", "Paris", "Moscow", "Stalingrad", "Tunisia", "Kursk", "DDay", "Normandy", "Bastogne", "Bulge", "Vienna", "Berlin", "NewGuinea", "Okinawa" }
-- crates of the later fronts hold better tanks and cost more: CratePrice on the first front, +40 per front after it
-- (Pacific 300 ... Bulge 700). Later fronts also pay more per kill, so the number of battles per crate stays similar
function C.PriceOf(crateId)
	local i = crateId and table.find(C.CrateOrder, crateId) or 1
	return C.CratePrice + 40 * (i - 1)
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
C.ARVFor = { US = "ARV_US", Germany = "ARV_Germany", USSR = "ARV_USSR", Japan = "ARV_Japan", France = "ARV_US", UK = "ARV_US", Hungary = "ARV_Germany" }
C.ScarceEnemy = {
	Panther = true, PantherA = true, PantherG = true, StuH42 = true, Tiger = true, TigerE = true, TigerII = true,
	Jagdpanther = true, Jagdtiger = true, Ferdinand = true, Sturmtiger = true, KV85 = true, KV1Z = true,
	IS2 = true, ISU152 = true, CharB1 = true, Type89 = true,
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
-- which shells a gun carries
function C.ShellsFor(gunId, faction)
	local g = C.Guns[gunId] or gunId
	if type(g) ~= "table" then return { "AP" } end
	if g.Shells then return table.clone(g.Shells) end
	local out = {}
	if g.HEAT then table.insert(out, "HEAT")
	elseif (g.Cal or 0) >= 37 and (faction == "Germany" or faction == "USSR" or faction == "Japan") then table.insert(out, "APHE")
	else table.insert(out, "AP") end
	if (g.Cal or 0) >= 37 then table.insert(out, "HE") end
	if not g.HEAT and (g.Cal or 0) >= 37 and (g.Cal or 0) <= 76 and (faction == "Germany" or faction == "USSR") then table.insert(out, "APCR") end
	return out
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
	if m.HEPen then
		-- HE barely scratches armour (about a seventh of its calibre), but blasts everything around it
		v.Pen = math.floor((g.Cal or 50) * 0.15 + 0.5); v.Drop = 0; v.HEShell = true
	else
		v.Pen = math.floor(g.Pen * m.Pen + 0.5); v.Drop = (g.Drop or 6) * m.Drop
	end
	v.Dmg = g.Dmg * m.Dmg
	v.NormMul, v.RicoShift, v.SlopePow, v.Blast, v.ModuleMul = m.NormMul, m.RicoShift, m.SlopePow, m.Blast, m.Module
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
return C

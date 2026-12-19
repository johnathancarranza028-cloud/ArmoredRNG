--[[
	SteerKinds (shared data) - how each tank turns on the spot when the player drives it (Coder, 15 Dec 2026; owner
	decided 15 Dec; research and table: Tank Expert, vault "Tank Driver" > "Steering on the spot"). Used only by
	SquadServer's possessed-tank drive: the AI's own driving (Combat.Steer) is not changed.
	  neutral  both tracks counter-rotate, the hull turns about its middle            Deg deg/s on firm ground
	  pivot    one track locked, the hull swings round it                             Deg deg/s
	  none     no turn on the spot (controlled differential, wheels, half-tracks): A/D alone crawls forward at
	           CRAWL studs/s round the tightest circle, radius R studs; S with A/D backs round it (three-point turns)
	All rates are game estimates (EST): the game compresses mobility (the Tiger II's real neutral turn was ~5 deg/s);
	the table keeps the ranking by kind and weight. Radii are real (1.36 studs to the metre): M4 19 m circle, M4A3
	21.5 m, M4A2(76) 10 m radius, T26E3 9.5 m, M24 7 m (Tank Expert's sources); the rest 13 EST.
	Ground (EST): mud / wet / snow and sand scale the rate (the crawl for "none"); the Panther family drops to a
	locked-track pivot in mud (the 1943 Kubinka trial). The drive's own min(1, ground + 0.25) stays as the base.
]]
local K = {}
K.CRAWL = 2
K.DEFAULT_R = 13
K.GROUND = {   -- [kind] = { mud, sand }
	neutral = { 0.5, 0.7 }, pivot = { 0.7, 0.7 }, none = { 0.8, 0.9 },
}
K.MUD_PIVOT = { Panther = true, PantherA = true, PantherG = true, PantherSperber = true, Jagdpanther = true, PantherII = true, ARV_Germany = true }

local T = {}
local function set(kind, deg, ids) for id in ids:gmatch("[%w_]+") do T[id] = { Kind = kind, Deg = deg } end end
set("neutral", 30, "Cromwell Comet S35")
set("neutral", 26, "Panther PantherA PantherG PantherSperber Jagdpanther PantherII ARV_Germany")
set("neutral", 24, "Tiger TigerE TigerJP ChurchillVII Crocodile BlackPrince CharB1")
set("neutral", 18, "TigerII Jagdtiger Sturmtiger Ferdinand TigerP TOGII")
set("neutral", 12, "Maus")
set("pivot", 36, "T26 BT5 BT7 T60 T70 T50 SU76M PzI PzII PzIIC Pz35t Pz38t Hetzer Marder2 Marder3 Marder3H PzJgI Wespe Bison HaGo KeNi KaMi Type89 FT17 Valentine ValentineUK")
set("pivot", 30, "T34_1940 T34 T34_1942 T34_1943 T3457 T3485 SU85M SU100 SU122 T28 MatildaII MatildaUK ARV_USSR "
	.. "PzIIIE PzIIIF PzIIIJ1 PzIIIL PzIIIM PzIIIN PzIV PzIVC PzIVF2 PzIVG PzIVH PzIVJ StuG StuGF StuGG StuIG33B StuH42 "
	.. "JgPzIV PzIV70 Brummbar Hummel Nashorn AA_Wirbelwind AA_Ostwind TuranII ZrinyiII NbFz ChiHa ChiHaKai ChiHe ChiNu KaChi ChiTo "
	.. "HoNi HoNiII HoRo HaTo ARV_Japan")
set("pivot", 24, "KV1 KV1Z KV2 KV220 KV85 SMK T35 IS1 IS2 IS3 ISU152 SU152 SU100Y ChiRi HoRi")
set("pivot", 15, "OI")
set("none", 0, "M2A4 M3Stuart StuartUK M5A1 LVT M3Lee M4S M4A1 ShermanUK M4A1DD M4A2 M4A2_76 M4A1_76W M4A3_76W M4A3E8 "
	.. "Jumbo Jumbo75 Calliope Firefly M10 M36 M7 M18 M24 M26 T26E4 M6A1 T95 ARV_US R35 H39 "
	.. "M8LAC Sdkfz222 Puma Sdkfz251_22 PW42 M3GMC BM13")
-- tightest radius (studs) for the "none" kind
local R = { M4A3_76W = 15, M4A3E8 = 15, Jumbo = 15, Jumbo75 = 15, M4A2_76 = 14, M26 = 13, T26E4 = 13, M24 = 9.5 }
for id, e in T do if e.Kind == "none" then e.R = R[id] or K.DEFAULT_R end end
K.Table = T

-- the entry for a tank: its id's, else by kind of vehicle (soft-skinned: wheels or half-tracks; US-built: the
-- controlled differential), else a clutch-brake pivot
local Cat
function K.Of(id)
	local e = T[id or ""]
	if e then return e end
	Cat = Cat or require(script.Parent.TankCatalog)
	local t = Cat.Tanks[id or ""]
	if t and (t.Soft or t.Faction == "US") then return { Kind = "none", Deg = 0, R = K.DEFAULT_R } end
	return { Kind = "pivot", Deg = 30 }
end
-- the ground's multiplier for a kind ("mud" | "sand" | other), and whether a neutral steer drops to a pivot
function K.Ground(id, kind, ground)
	local g = K.GROUND[kind] or K.GROUND.pivot
	if ground == "mud" then
		if kind == "neutral" and K.MUD_PIVOT[id] then return K.GROUND.pivot[1], "pivot" end
		return g[1], kind
	end
	if ground == "sand" then return g[2], kind end
	return 1, kind
end
return K

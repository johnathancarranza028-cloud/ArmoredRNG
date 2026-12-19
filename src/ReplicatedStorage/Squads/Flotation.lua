--[[
	Flotation - how well each vehicle crosses soft ground (mud, snow, sand, wet fields). Road and crater remodel
	step 3 (Coder, 11 Dec 2026). TankCatalog copies it into every entry as `Flotation = "Good" | "Poor"`.
	Rule (owner, 11 Dec 2026, Design Decisions "Wide tracks are judged by width or ground pressure"):
	  Good = track 500 mm or wider, OR nominal ground pressure 0.75 kg/cm2 or less.
	  Everything else, and every vehicle with no figure, is Poor. Wheeled vehicles and half-tracks are Poor.
	  Shermans with duckbills stay Poor (duckbills cut sinkage only 7-12%).
	Source: "07 Maps and World/Road and Crater Remodel Plan 2026-12-11", Historian check H4 (figures in the
	comment after each id), and "11 Reference Library/Mobility" section 2.
	"chassis" = not in H4 by name; the same running gear and weight class as a listed vehicle (ESTIMATE, for the
	Historian to confirm). Effect (SessionKit.Ground): soft ground x0.85 Good, x0.75 Poor; roads x1.25 for all.
]]
local F = {}
F.Good = {
	-- T-34 family: 550 / 480-550 / 500 mm (H4 [T1])
	T34_1940 = true, T34 = true, T34_1942 = true, T34_1943 = true, T3485 = true,
	T3457 = true,      -- chassis: T-34 Model 1941 with the 57 mm gun
	SU85M = true, SU100 = true,   -- H4
	SU122 = true,      -- chassis: T-34 hull
	ARV_USSR = true,   -- chassis: T-34-T recovery tractor
	-- KV / IS family: 650 mm (H4)
	KV1 = true, KV1Z = true, KV85 = true, KV2 = true, IS1 = true, IS2 = true, ISU152 = true, SU152 = true, IS3 = true,
	KV220 = true,      -- chassis: KV running gear
	-- Panther family: 660 mm (H4)
	Panther = true, PantherA = true, PantherG = true, Jagdpanther = true, PantherII = true,
	PantherSperber = true,   -- chassis: Panther G
	ARV_Germany = true,      -- chassis: Bergepanther
	-- Tiger family: 725 mm; Tiger II / Jagdtiger 800 mm; Ferdinand 640 mm (wide by the width rule) (H4)
	Tiger = true, TigerE = true, Sturmtiger = true, TigerP = true, TigerII = true, Jagdtiger = true, Ferdinand = true,
	TigerJP = true,          -- chassis: Tiger I
	-- HVSS Sherman 584 mm, M26 / T26E4 610 mm (H4)
	M4A3E8 = true, M26 = true, T26E4 = true,
	-- Churchill VII, Black Prince: 559 mm (H4)
	ChurchillVII = true, BlackPrince = true,
	Crocodile = true,        -- chassis: Churchill VII
	-- light, low pressure (H4): T-26 0.68, BT-7 0.74, M3 Stuart 0.72, Valentine 0.74, Chi-Ha (Shinhoto) 0.59
	T26 = true, BT7 = true, M3Stuart = true, Valentine = true, ChiHa = true, ChiHaKai = true,
	BT5 = true,              -- chassis: BT-7 running gear, lighter
	StuartUK = true,         -- chassis: M3 Stuart (Stuart I)
	ValentineUK = true,      -- chassis: Valentine
	HoRo = true,             -- chassis: Chi-Ha (16 t on the same tracks: about 0.64, ESTIMATE)
	ARV_Japan = true,        -- chassis: Chi-Ha (Se-Ri)
	-- not in H4; very wide tracks, figures from common references (ESTIMATE, Historian to confirm)
	Maus = true,             -- 1,100 mm
	M6A1 = true,             -- about 650 mm
}
-- Poor (listed so a review can see the call; anything not in Good is Poor anyway):
-- Pz III / StuG / StuH (360-400 mm, 0.92-1.04), Pz IV family and its chassis (400 mm, 0.86-0.93), VVSS Shermans
-- incl. Jumbo, Firefly, DD, Calliope, M7, M10, M36 (421 mm, 0.93-1.01), M3 Lee 0.89, M18 0.89, Cromwell, Comet
-- (356 mm, 1.05), Matilda 1.12, S35 0.85, T-70 / SU-76M 0.84, M24 0.79 (borderline), and every vehicle with no
-- figure (H4's last row): Pz I/II/35(t)/38(t), Hetzer, Marders, B1 bis, H39, R35, FT, Japanese mediums and guns,
-- M2A4, M5A1, LVT, T-28, T-35, SMK, T-50, T-60, TOG II, Turan, Zrinyi; trucks, half-tracks and armoured cars.
function F.Of(id)
	return (id and F.Good[tostring(id)]) and "Good" or "Poor"
end
return F

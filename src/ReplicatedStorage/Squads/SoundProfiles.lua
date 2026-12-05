--[[
	SoundProfiles - what every gun and every engine sounds like (used by CombatFX for gunfire and TankAudio
	for engines). All recordings are public Creator Store audio, checked to load.

	Guns: by gun id (TankCatalog.Guns). Snd = recording, Pitch = playback speed (lower = bigger / shorter barrel
	thumps, higher = smaller / longer barrel cracks), Vol, Cut = stop the sample after this many seconds
	(an autocannon burst, not the whole clip). Calibre families:
	  AC20      20 mm autocannon bursts (T-60, Pz.II)
	  G37       37-50 mm anti-tank guns: a sharp crack
	  G75       short / medium 57-75 mm guns: a heavier thump
	  G76       long high-velocity 75-76 mm guns: crack plus boom
	  Gun88b    3-inch M7 (M10)
	  Tiger88   the Tiger's own 8.8 cm KwK 36
	  M198      105 mm howitzers: a deep, rolling bang
	  Pion      122-152 mm (KV-2, sIG 33): the biggest guns on the field
	  RocketF   a rocket leaving its rail; RocketL a heavier rocket
	Engines: by vehicle id, from what it really ran on - Soviet V-2 diesels (T-34, KV), 1930s petrol engines
	(T-26, BT, FT), German Maybach petrols, US Continental radials (Stuart, Lee, Sherman, Priest), GM diesels
	(M4A2, M10), Japanese air-cooled diesels, lorry engines.
]]
local S = {}
local A = "rbxassetid://"
S.Sounds = {
	AC20 = A .. "6713090175",       -- 20 mm cannon burst
	G37 = A .. "18304900323",       -- 37 mm KwK 36
	G37Far = A .. "18304900722",    -- the same, heard from far off (echo)
	G75 = A .. "18245885467",       -- 75 mm cannon, exterior
	G76 = A .. "18245544654",       -- 76 mm cannon, exterior
	Gun88b = A .. "80237756014900", -- 88 mm-class tank gun
	Tiger88 = A .. "17132441238",   -- Tiger H1, 8.8 cm KwK 36 firing
	G122 = A .. "121731573890845",  -- large-calibre cannon
	M198 = A .. "102456709058304",  -- field howitzer
	-- (the old "Pion" clip had a Russian crew shout baked into it, so every 150 mm gun sounded Soviet;
	-- the heavy guns now use the clean large-calibre and howitzer recordings, pitched down)
	RocketF = A .. "139280587562313", -- rocket firing
	RocketL = A .. "8741569477",    -- rocket launcher
}
S.Gun = {
	-- autocannon: ONE sharp report per round (the server fires each round of a 2-5 round burst separately, so
	-- the sound matches the shots exactly - a pre-recorded burst clip never would)
	TNSh20 = { Snd = "G37", Pitch = 1.6, Vol = 0.85 },
	KwK30 = { Snd = "G37", Pitch = 1.48, Vol = 0.9 },
	-- small anti-tank guns: sharp cracks, smaller = higher
	SA18_37 = { Snd = "G37", Pitch = 0.92, Vol = 1.0 },    -- the FT's stubby 37: a pop
	SA38_37 = { Snd = "G37", Pitch = 1.04, Vol = 1.1 },
	KwK36_37 = { Snd = "G37", Pitch = 1.06, Vol = 1.15 },
	KwK38t = { Snd = "G37", Pitch = 1.03, Vol = 1.15 },
	D5T = { Snd = "G76", Pitch = 0.88, Vol = 1.35 },
	KwK42 = { Snd = "G76", Pitch = 0.93, Vol = 1.6 },
	PaK42 = { Snd = "G76", Pitch = 0.93, Vol = 1.6 },
	PaK39 = { Snd = "G76", Pitch = 1.0, Vol = 1.7 },
	M41_75 = { Snd = "G75", Pitch = 0.88, Vol = 1.35 },
	H40_105 = { Snd = "M198", Pitch = 1.1, Vol = 1.9 },
	KwK43 = { Snd = "Tiger88", Pitch = 0.9, Vol = 2.1 },
	PaK43 = { Snd = "Tiger88", Pitch = 0.9, Vol = 2.1 },
	PaK44 = { Snd = "G122", Pitch = 0.88, Vol = 2.3 },
	RW61 = { Snd = "M198", Pitch = 0.62, Vol = 2.6 },
	M1_76 = { Snd = "Gun88b", Pitch = 1.15, Vol = 1.6 },
	M3_90 = { Snd = "Gun88b", Pitch = 1.0, Vol = 1.9 },
	T15E1 = { Snd = "Gun88b", Pitch = 0.92, Vol = 2.1 },
	D25T = { Snd = "G122", Pitch = 0.95, Vol = 2.3 },
	Pak36t_47 = { Snd = "G37", Pitch = 0.9, Vol = 1.25 },
	Type94_37 = { Snd = "G37", Pitch = 1.08, Vol = 1.05 },
	Type100_37 = { Snd = "G37", Pitch = 1.1, Vol = 1.1 },
	M5_37 = { Snd = "G37", Pitch = 1.12, Vol = 1.15 },
	M6_37 = { Snd = "G37", Pitch = 1.14, Vol = 1.15 },
	QF2pdr = { Snd = "G37", Pitch = 1.0, Vol = 1.2 },
	K20_45 = { Snd = "G37", Pitch = 0.97, Vol = 1.2 },
	SA35_47 = { Snd = "G37", Pitch = 0.94, Vol = 1.2 },
	Type1_47 = { Snd = "G37", Pitch = 0.95, Vol = 1.25 },
	KwK39_50 = { Snd = "G37", Pitch = 0.86, Vol = 1.35 },  -- long 50 mm L/60: a hard crack
	Pak38 = { Snd = "G37", Pitch = 0.86, Vol = 1.35 },
	M1_57 = { Snd = "G76", Pitch = 1.22, Vol = 1.35 },     -- 6-pounder: high-velocity crack
	-- short and medium guns: thump
	Type97_57 = { Snd = "G75", Pitch = 1.12, Vol = 1.25 },
	Type90_57 = { Snd = "G75", Pitch = 1.08, Vol = 1.2 },
	KT28 = { Snd = "G75", Pitch = 0.88, Vol = 1.3 },
	L10 = { Snd = "G75", Pitch = 0.92, Vol = 1.3 },
	KwK37_75 = { Snd = "G75", Pitch = 0.84, Vol = 1.4 },   -- the stubby L/24 "Stummel"
	StuK37 = { Snd = "G75", Pitch = 0.84, Vol = 1.4 },
	KwK37_75N = { Snd = "G75", Pitch = 0.82, Vol = 1.4 },
	M2_75 = { Snd = "G75", Pitch = 0.93, Vol = 1.45 },
	M1897 = { Snd = "G75", Pitch = 0.97, Vol = 1.5 },
	M3_75 = { Snd = "G75", Pitch = 1.0, Vol = 1.5 },
	Type90_75 = { Snd = "G75", Pitch = 0.95, Vol = 1.5 },
	-- long high-velocity 75/76: crack and boom
	L11 = { Snd = "G76", Pitch = 0.9, Vol = 1.5 },
	F34 = { Snd = "G76", Pitch = 0.96, Vol = 1.6 },
	ZiS5 = { Snd = "G76", Pitch = 0.95, Vol = 1.6 },
	ZiS3_76 = { Snd = "G76", Pitch = 0.97, Vol = 1.6 },
	KwK40_43 = { Snd = "G76", Pitch = 1.03, Vol = 1.65 },
	StuK40_43 = { Snd = "G76", Pitch = 1.03, Vol = 1.65 },
	KwK40_48 = { Snd = "G76", Pitch = 1.0, Vol = 1.7 },
	StuK40_48 = { Snd = "G76", Pitch = 1.0, Vol = 1.7 },
	Pak40 = { Snd = "G76", Pitch = 0.98, Vol = 1.7 },
	M7_76 = { Snd = "Gun88b", Pitch = 1.1, Vol = 1.7 },
	ZiS3Sh = { Snd = "G76", Pitch = 0.98, Vol = 1.6 },
	ML20S = { Snd = "G122", Pitch = 0.82, Vol = 2.2 },
	B13 = { Snd = "G122", Pitch = 0.92, Vol = 2.2 },      -- 130 mm naval gun: a huge, sharp crack
	KwK36_88 = { Snd = "Tiger88", Pitch = 1.0, Vol = 2.0 },
	Flak36_88 = { Snd = "Tiger88", Pitch = 0.97, Vol = 2.1 },
	-- howitzers: deep bang
	StuH42_105 = { Snd = "M198", Pitch = 1.14, Vol = 1.9 },
	LeFH18 = { Snd = "M198", Pitch = 1.1, Vol = 1.9 },
	M2A1_105 = { Snd = "M198", Pitch = 1.08, Vol = 1.9 },
	sIG33 = { Snd = "M198", Pitch = 0.86, Vol = 2.1 },
	M10T = { Snd = "G122", Pitch = 0.86, Vol = 2.1 },
	-- infantry anti-tank weapons: AT rifles crack like a big rifle; the Panzerfaust whooshes
	PzB39 = { Snd = "G37", Pitch = 1.55, Vol = 0.7 },
	PTRD = { Snd = "G37", Pitch = 1.45, Vol = 0.8 },
	Type97AT = { Snd = "G37", Pitch = 1.4, Vol = 0.8 },
	Panzerfaust = { Snd = "RocketF", Pitch = 1.05, Vol = 0.9, Rocket = true },
	Type4Rocket = { Snd = "RocketF", Pitch = 1.15, Vol = 0.8, Rocket = true },
	Bazooka = { Snd = "RocketF", Pitch = 1.1, Vol = 0.85, Rocket = true },
	-- rockets (one per rocket in the salvo): the Nebelwerfer's scream, the Katyusha's roar
	NbW41 = { Snd = "RocketF", Pitch = 1.3, Vol = 1.1, Rocket = true },
	M13 = { Snd = "RocketL", Pitch = 0.95, Vol = 1.0, Rocket = true },
}
-- calibre fallback for anything not listed
function S.GunFallback(cal)
	cal = cal or 75
	if cal <= 25 then return { Snd = "G37", Pitch = 1.5, Vol = 0.85 }
	elseif cal <= 50 then return { Snd = "G37", Pitch = 1.06 - (cal - 37) * 0.012, Vol = 1.2 }
	elseif cal <= 75 then return { Snd = "G75", Pitch = 1.0, Vol = 1.5 }
	elseif cal <= 86 then return { Snd = "G76", Pitch = 1.0, Vol = 1.6 }
	elseif cal <= 95 then return { Snd = "Gun88b", Pitch = 1.0, Vol = 1.8 }
	elseif cal <= 110 then return { Snd = "M198", Pitch = 1.1, Vol = 1.9 }
	else return { Snd = "G122", Pitch = 0.86, Vol = 2.1 } end
end

-- ---------- crew voices ----------
-- a short shout from the crew when the gun fires, in the tank's own language. Only heard with the camera
-- right up close to that tank (CombatFX checks the distance), so a battle isn't a wall of shouting.
S.Voice = {
	Germany = { A .. "77984626500024" },                         -- "Achtung, Panzer!"
	USSR = { A .. "109421292454006", A .. "136659860393527" },  -- "Babakhni!" (blast it), "Ogon'!"
	US = { A .. "9118909467", A .. "9118909743", A .. "9118910062", A .. "9118910037", A .. "9118909725" }, -- sergeant shouts
	Japan = { A .. "111003958370851", A .. "98268321922184", A .. "92196771838632" },
	France = { A .. "88949041080169" },                          -- "Allez, allez!"
}
-- crews whose own language has no recording yet borrow the closest one
S.VoiceAlias = { Hungary = "Germany", UK = "US", Britain = "US" }
S.VoiceNation = { TuranII = "Hungary", ZrinyiII = "Hungary" }
S.VoiceRange = 28   -- studs between the camera and the tank
function S.VoiceFor(tankId, faction)
	local n = S.VoiceNation[tankId or ""] or faction
	n = S.VoiceAlias[n or ""] or n
	return n and S.Voice[n]
end

-- ---------- engines ----------
S.Engines = {
	SovietDiesel = { Id = A .. "81463666314251", Pitch = 1.0, Vol = 1.0 },   -- T-34's V-2 diesel
	SovietHeavy = { Id = A .. "5273222273", Pitch = 0.86, Vol = 1.1 },     -- V-2 in a 45-tonne KV: lower, slower
	OldPetrol = { Id = A .. "9112919271", Pitch = 0.95, Vol = 1.15 },      -- 1930s petrol engine, rattly
	-- (Drive = a second recording of the engine under load, faded in as the vehicle gets moving)
	Maybach = { Id = A .. "8213083943", Pitch = 1.0, Vol = 1.0, Drive = { A .. "8213082259", 0.35 } },   -- German Maybach petrol
	MaybachHeavy = { Id = A .. "99983675377388", Pitch = 0.88, Vol = 1.1, Drive = { A .. "8213082259", 1.3, 0.86 } },
	-- Ford GAA / GAF tank V-8 (M4A3 Shermans, M36, M26) and the M24's twin Cadillac V-8s: a deep, even burble
	USV8 = { Id = A .. "104736677442879", Pitch = 0.82, Vol = 2.4 },
	USRadial = { Id = A .. "87926551813528", Pitch = 1.05, Vol = 1.0 },    -- Continental radial (Stuart, Lee, Sherman)
	USDiesel = { Id = A .. "138131419723341", Pitch = 0.92, Vol = 0.95 },  -- GM twin diesel (M4A2, M10)
	JapDiesel = { Id = A .. "114308002809134", Pitch = 1.15, Vol = 0.9 },  -- Mitsubishi air-cooled diesel
	Amtrac = { Id = A .. "5744959044", Pitch = 1.0, Vol = 0.9 },
	Truck = { Id = A .. "138131419723341", Pitch = 1.25, Vol = 0.8 },
}
-- vehicle -> engine (and a pitch tweak: smaller engines and lighter vehicles rev higher)
S.EngineOf = {
	-- USSR
	T26 = { "OldPetrol", 1.05 }, BT5 = { "OldPetrol", 1.15 }, BT7 = { "OldPetrol", 1.1 }, T60 = { "OldPetrol", 1.25 },
	T28 = { "MaybachHeavy", 1.0 }, T35 = { "MaybachHeavy", 0.88 }, SMK = { "MaybachHeavy", 0.85 },
	T34 = { "SovietDiesel", 1.0 }, T34_1940 = { "SovietDiesel", 1.02 }, T34_1942 = { "SovietDiesel", 0.99 }, T34_1943 = { "SovietDiesel", 0.98 }, T3485 = { "SovietDiesel", 0.97 }, R35 = { "OldPetrol", 1.15 }, M4A3E8 = { "USV8", 1.0 }, M36 = { "USV8", 0.98 }, M24 = { "USV8", 1.15 }, Puma = { "Truck", 0.95 }, Nashorn = { "Maybach", 0.95 }, Sdkfz251_22 = { "Truck", 1.05 }, KV1 = { "SovietHeavy", 1.0 }, KV1Z = { "SovietHeavy", 1.0 }, KV2 = { "SovietHeavy", 0.94 },
	-- (the Nov 2026 vehicles)
	NbFz = { "Maybach", 1.02 },   -- (a BMW Va aero engine: 290 hp)
	Maus = { "Maybach", 0.78 }, PantherII = { "Maybach", 0.95 }, TigerP = { "Maybach", 0.88 }, Brummbar = { "Maybach", 1.0 }, Hummel = { "Maybach", 1.04 },
	Pz35t = { "OldPetrol", 1.18 }, Sdkfz222 = { "Truck", 1.1 }, M8LAC = { "Truck", 1.05 }, KV220 = { "SovietHeavy", 0.92 }, IS3 = { "SovietHeavy", 0.97 },
	T50 = { "SovietDiesel", 1.12 }, T3457 = { "SovietDiesel", 1.0 }, SU122 = { "SovietDiesel", 0.99 }, SU100 = { "SovietDiesel", 0.98 }, SU85M = { "SovietDiesel", 0.98 },
	M6A1 = { "USV8", 0.85 }, T95 = { "USV8", 0.8 },
	PzIIIF = { "Maybach", 1.03 }, M5A1 = { "USV8", 1.15 }, M4A2_76 = { "USDiesel", 1.0 }, Calliope = { "USRadial", 1.0 }, HoNiII = { "JapDiesel", 1.0 }, HaTo = { "JapDiesel", 0.95 },
	SU76M = { "OldPetrol", 1.22 }, Marder3 = { "OldPetrol", 1.12 }, Pz38t = { "OldPetrol", 1.2 }, PzJgI = { "OldPetrol", 1.35 }, Marder2 = { "Maybach", 1.15 }, Marder3H = { "OldPetrol", 1.14 }, KV85 = { "SovietHeavy", 0.96 }, Panther = { "MaybachHeavy", 0.98 }, TigerII = { "MaybachHeavy", 0.85 }, Jagdpanther = { "MaybachHeavy", 0.98 }, Ferdinand = { "MaybachHeavy", 0.78 }, Jagdtiger = { "MaybachHeavy", 0.8 }, Sturmtiger = { "MaybachHeavy", 0.9 }, M18 = { "USRadial", 1.15 }, Jumbo = { "USV8", 0.94 }, Jumbo75 = { "USV8", 0.94 }, M4A1_76W = { "USRadial", 1.0 }, M4A3_76W = { "USV8", 1.0 }, M26 = { "USV8", 0.9 }, T26E4 = { "USV8", 0.88 }, IS2 = { "SovietHeavy", 0.94 }, PzIVH = { "Maybach", 0.96 }, PzIVJ = { "Maybach", 0.97 }, PantherA = { "MaybachHeavy", 0.98 }, PantherG = { "MaybachHeavy", 0.98 }, PantherSperber = { "MaybachHeavy", 0.98 }, JgPzIV = { "Maybach", 0.98 }, PzIV70 = { "Maybach", 0.95 }, Hetzer = { "OldPetrol", 1.1 }, TuranII = { "Maybach", 1.06 }, ZrinyiII = { "Maybach", 1.04 }, ISU152 = { "SovietHeavy", 0.9 }, SU100Y = { "MaybachHeavy", 0.82 },
	-- (added: Kursk 1943 / France 1940 / Omaha DD)
	SU152 = { "SovietHeavy", 0.92 }, StuIG33B = { "Maybach", 1.0 }, M4A1DD = { "USRadial", 1.0 }, PzIVC = { "Maybach", 1.0 }, PzI = { "OldPetrol", 1.35 }, T70 = { "OldPetrol", 1.25 }, PzIIC = { "Maybach", 1.15 },
	Valentine = { "SovietDiesel", 1.12 }, MatildaII = { "USDiesel", 1.0 },
	-- Britain: the Cromwell's and Comet's Rolls-Royce Meteor V12; the Churchill's and Black Prince's Bedford flat-12;
	-- the Firefly's Chrysler multibank; the TOG's Paxman diesel driving its generators
	ValentineUK = { "SovietDiesel", 1.12 }, MatildaUK = { "USDiesel", 1.0 }, StuartUK = { "USRadial", 1.1 }, ShermanUK = { "USRadial", 1.0 },
	Cromwell = { "Maybach", 0.98 }, Comet = { "Maybach", 0.95 }, ChurchillVII = { "OldPetrol", 0.88 }, Crocodile = { "OldPetrol", 0.86 }, BlackPrince = { "OldPetrol", 0.85 },
	Firefly = { "USV8", 0.95 }, TOGII = { "SovietDiesel", 0.82 }, BM13 = { "Truck", 0.95 }, ZiS5Truck = { "Truck", 0.95 },
	-- Germany
	PzII = { "Maybach", 1.15 }, PzIIIE = { "Maybach", 1.03 }, PzIIIL = { "Maybach", 1.03 }, PzIIIJ1 = { "Maybach", 1.03 },
	PzIIIM = { "Maybach", 1.02 }, PzIIIN = { "Maybach", 1.02 }, PzIV = { "Maybach", 0.98 }, PzIVF2 = { "Maybach", 0.97 },
	PzIVG = { "Maybach", 0.96 }, StuG = { "Maybach", 1.02 }, StuGF = { "Maybach", 1.0 }, StuGG = { "Maybach", 0.99 },
	StuH42 = { "Maybach", 0.99 }, Wespe = { "Maybach", 1.12 }, Bison = { "OldPetrol", 1.18 },
	Tiger = { "MaybachHeavy", 0.92 }, TigerE = { "MaybachHeavy", 0.92 }, PW42 = { "Truck", 1.0 }, OpelBlitz = { "Truck", 1.05 },
	-- US
	M2A4 = { "USRadial", 1.15 }, M3Stuart = { "USRadial", 1.12 }, M3Lee = { "USRadial", 0.95 }, M4S = { "USRadial", 1.0 },
	M4A1 = { "USRadial", 1.0 }, M7 = { "USRadial", 0.96 }, M4A2 = { "USDiesel", 1.0 }, M10 = { "USDiesel", 0.97 },
	LVT = { "Amtrac", 1.0 }, M3GMC = { "Truck", 0.9 },
	-- Japan
	-- recovery vehicles: the engine of the tank they were built on, worked hard (a touch lower)
	ARV_US = { "USRadial", 0.94 }, ARV_Germany = { "Maybach", 0.92 }, ARV_USSR = { "SovietDiesel", 0.95 }, ARV_Japan = { "JapDiesel", 0.94 },
	-- Mitsubishi Type 100 diesels (Chi-He, Chi-Nu, Ka-Chi, Ka-Mi), the bigger Type 4 V-12 diesel (Chi-To); the
	-- Chi-Ri / Ho-Ri ran a Kawasaki V-12 aero petrol engine; the O-I super-heavy, several of them
	ChiHe = { "JapDiesel", 1.0 }, ChiHaKai = { "JapDiesel", 0.98 }, ChiNu = { "JapDiesel", 0.96 }, ChiTo = { "JapDiesel", 0.86 },
	ChiRi = { "Maybach", 0.9 }, HoRi = { "MaybachHeavy", 0.92 }, OI = { "MaybachHeavy", 0.76 }, TigerJP = { "MaybachHeavy", 0.92 },
	KaChi = { "JapDiesel", 0.95 }, KaMi = { "JapDiesel", 1.08 },
	-- self-propelled AA: lorries and half-tracks (White, Opel, GAZ / ZiS / YaG), the Sd.Kfz. 7/8 Maybachs, and the
	-- Panzer IV-based Wirbelwind / Ostwind
	AA_GAZ_4M = { "Truck", 1.1 }, AA_GAZ_72K = { "Truck", 1.08 }, AA_GAZ_DShK = { "Truck", 1.12 }, AA_ZIS12 = { "Truck", 1.0 }, AA_YaG10 = { "Truck", 0.88 }, AA_JP_Type98 = { "Truck", 1.1 }, AA_JP_Type2 = { "Truck", 1.1 }, AA_JP_Type96 = { "Truck", 1.06 }, AA_JP_TaSe = { "JapDiesel", 1.12 }, AA_JP_SoKi = { "JapDiesel", 1.12 },
	AA_Germany = { "Maybach", 1.12 }, AA_Sdkfz62 = { "Truck", 1.05 }, AA_Sdkfz8_Flak18 = { "Maybach", 1.04 },
	AA_Ostwind = { "Maybach", 0.97 }, AA_Wirbelwind = { "Maybach", 0.97 },
	AA_US = { "Truck", 0.95 }, AA_US_M13 = { "Truck", 0.95 }, AA_US_M15 = { "Truck", 0.95 },
	HaGo = { "JapDiesel", 1.08 }, KeNi = { "JapDiesel", 1.12 }, ChiHa = { "JapDiesel", 0.98 }, Type89 = { "JapDiesel", 0.9 }, HoNi = { "JapDiesel", 0.98 }, HoRo = { "JapDiesel", 0.96 },
	Truck = { "Truck", 1.1 },
	-- France
	FT17 = { "OldPetrol", 1.2 }, H39 = { "Maybach", 1.15 }, S35 = { "Maybach", 1.05 }, CharB1 = { "MaybachHeavy", 0.95 },
	Laffly = { "Truck", 1.08 },
}
function S.EngineFor(tankId, vtype)
	local e = tankId and S.EngineOf[tankId]
	if e then local base = S.Engines[e[1]]; return base.Id, base.Pitch * e[2], base.Vol, base.Drive end
	local base = (vtype == "Heavy" and S.Engines.MaybachHeavy) or (vtype == "Truck" and S.Engines.Truck) or S.Engines.Maybach
	return base.Id, base.Pitch * ((vtype == "Light" and 1.12) or 1), base.Vol, base.Drive
end
return S

--[[
	Support — what MANPOWER calls in on the field (shared by the menu, the targeting client and the session server).
	  Manpower (player attribute "Manpower") is a battle resource, not saved: every front starts you on
	  S.MANPOWER.Start, it comes back by itself (Regen a second) and with everything that pays you (a tenth of the
	  Supplies), up to Max. Cost below is in Manpower. Supplies are only for crates, upgrades and tanks.
	  Units: "Unit" orders (light tanks, infantry groups) follow your platoon or hold the point you pick.
	  Defensive: emplacements put down in ground you hold (or the base camp); they fight on their own.
	  Offensive: called in on any point of the map you can see on it; one of each in the air at a time.
	Kind: "Place" (an emplacement), "Point" (a strike on a spot), "Zone" (covers the zone the spot is in).
	Cooldown: seconds before the same support can be called again.
]]
local S = {}
S.List = {
	{ Id = "MGNest", Tab = "Defensive", Name = "Machine-gun nest", Cost = 700, Kind = "Place", Radius = 3, Cooldown = 15, Max = 4,
		Blurb = "A sandbagged MG position. Cuts down enemy infantry out to 80 studs in any direction. Enemy tanks and AT teams can knock it out." },
	{ Id = "ATGun", Tab = "Defensive", Name = "Anti-tank gun", Cost = 1000, Kind = "Place", Radius = 3.5, Cooldown = 15, Max = 3,
		Blurb = "A towed anti-tank gun dug in where you put it, facing the enemy. Engages armour on its own; the crew drag it round for wide turns." },
	{ Id = "AAGun", Tab = "Defensive", Name = "Light anti-aircraft gun", Cost = 800, Kind = "Place", Radius = 4, Cooldown = 20, Max = 2,
		Blurb = "Your nation's light AA gun and its crew, dug in where you put it: the US M45 quad .50 Maxson mount, the German 3.7 cm Flak 36, the Soviet 37 mm 61-K, the Japanese 25 mm Type 96 triple. Quick-firing, short-reaching: it hoses down strafers and dive bombers that come in low. Enemy tanks can knock it out." },
	{ Id = "AAHeavyGun", Tab = "Defensive", Name = "Heavy anti-aircraft gun", Cost = 2600, Kind = "Place", Radius = 4.5, Cooldown = 30, Max = 1,
		Blurb = "Your nation's heavy AA gun on its cruciform mount: the US 40 mm M1 Bofors, the German 8.8 cm Flak 36, the Soviet 85 mm 52-K. Long reach - the big guns fire time-fuzed shells that burst among bombers high overhead. Enemy tanks can knock it out." },
	{ Id = "MobileAA", Tab = "Defensive", Name = "Mobile anti-aircraft", Cost = 2200, Kind = "Call", Cooldown = 60, Max = 1,
		Blurb = "A self-propelled AA vehicle drives out from camp and follows your tanks, staying a little behind them, and shoots at every enemy aircraft that comes near. Thin-skinned: keep it out of the enemy's guns." },
	{ Id = "HeavyAA", Tab = "Defensive", Name = "Heavy anti-aircraft", Cost = 3500, Kind = "Call", Cooldown = 90, Max = 1,
		Blurb = "A heavy self-propelled AA gun follows your tanks: slow-firing, long-reaching shells that can bring down bombers high overhead. Thin-skinned." },
	{ Id = "AntiCAS", Tab = "Defensive", Name = "Anti-CAS fighter cover", Cost = 2800, Kind = "Call", Duration = 150, Cooldown = 210,
		Blurb = "A flight of four of your nation's fighters patrols over the battlefield for 2 min 30 s and goes for every enemy aircraft that shows up - Stukas, Il-2s, bombers - and for the enemy's own fighters if they come to contest the sky. Expect dogfights: the enemy may send fighters of his own." },
	{ Id = "Recon", Tab = "Offensive", Name = "Recon plane", Cost = 500, Kind = "Zone", Duration = 60, Cooldown = 30,
		Blurb = "A spotter plane circles the zone you pick for one minute: every enemy in it is marked, and your tanks know where they are." },
	{ Id = "Strafe", Tab = "Offensive", Name = "Strafing run", Cost = 900, Kind = "Point", Radius = 4, Length = 90, Cooldown = 45,
		Blurb = "A fighter dives and rakes a 90-stud strip end to end with its guns, along the line you choose (hold right-click and drag to turn it). Deadly to men in the open and trucks; scratches tanks." },
	{ Id = "GroundPound", Tab = "Offensive", Name = "Ground pound", Cost = 1800, Kind = "Point", Radius = 5, Length = 90, Cooldown = 60,
		Blurb = "A fighter-bomber dives along the line you choose (hold right-click and drag to turn it), firing its rockets together with its guns, then drops its bombs at the end of the run." },
	{ Id = "Bomb", Tab = "Offensive", Name = "Dive bomb", Cost = 1500, Kind = "Point", Radius = 14, Cooldown = 60,
		Blurb = "A dive bomber screams down and drops its whole bomb load on the spot. Flattens buildings and cover, and a near miss can kill a tank through its roof." },
	{ Id = "Artillery", Tab = "Offensive", Name = "Artillery barrage", Cost = 2000, Kind = "Point", Radius = 24, Cooldown = 90,
		Blurb = "A battery fires 16 shells across a wide circle over ten seconds, each on a different spot. Keep your own tanks out of it." },
	{ Id = "Infantry", Tab = "Offensive", Name = "Infantry group", Cost = 15, Kind = "Unit", Radius = 8, Cooldown = 10, Max = 5,
		Blurb = "A leader with an SMG, three riflemen and an anti-tank man come up from camp. FOLLOW: they keep up behind your tanks. DEFEND: they take the holes round the point you pick. Once out, FOLLOW and DEFEND re-order them all, free. Three men at a flag count as a tank. Up to 5 groups." },
	{ Id = "LightTank", Tab = "Offensive", Name = "Light tank support", Cost = 40, Kind = "Unit", Radius = 8, Cooldown = 20, Max = 4,
		Blurb = "A light tank of your nation's from the year's reserve. FOLLOW: it fights beside your platoon. DEFEND: it holds the point you pick, and counts at the flag like your own tanks. Once out, FOLLOW and DEFEND re-order them all, free. Up to 4." },
	-- (Dec 2026) the bigger reinforcements: a medium (up to 2 each) and a heavy (1 each - in a party, 1 per commander)
	{ Id = "MediumTank", Tab = "Offensive", Name = "Medium tank support", Cost = 90, Kind = "Unit", Radius = 8, Cooldown = 45, Max = 2,
		Blurb = "A medium tank of your nation's from the year's reserve. FOLLOW: it fights beside your platoon. DEFEND: it holds the point you pick, and counts at the flag like your own tanks. Once out, FOLLOW and DEFEND re-order them all, free. Up to 2." },
	{ Id = "HeavyTank", Tab = "Offensive", Name = "Heavy tank support", Cost = 160, Kind = "Unit", Radius = 8, Cooldown = 90, Max = 1,
		Blurb = "A heavy tank of your nation's from the year's reserve. FOLLOW: it fights beside your platoon. DEFEND: it holds the point you pick, and counts at the flag like your own tanks. Once out, FOLLOW and DEFEND re-order it, free. One at a time (one each in a party)." },
	-- ...and, earned with 100 tank reinforcements, one of the prototypes and oddities that really existed by then. It takes
	-- the whole Manpower bar, and Manpower comes back at half speed for the rest of the front.
	{ Id = "ExpTank", Tab = "Offensive", Name = "Experimental tank", Cost = 300, Kind = "Unit", Radius = 8, Cooldown = 120, Max = 1, AllManpower = true,
		Blurb = "One of your nation's prototypes or oddities, brought up from the proving ground. FOLLOW or DEFEND like the others (re-ordering it is free). It takes ALL your Manpower (a full bar), and your Manpower comes back 50% slower for the rest of this front. One per commander." },
	{ Id = "Carpet", Tab = "Offensive", Name = "Carpet bombing (light)", Cost = 7500, Kind = "Point", Radius = 7, Length = 230, Cooldown = 600, Carpet = "Light", Passes = 2,
		Blurb = "A chevron of bombers lays a dense carpet of light bombs along the line you choose (hold right-click and drag to turn it); each plane bombs its own lane, so bigger bombers cover a wider strip. A second chevron follows the first along the same line. Shreds infantry, soft vehicles and light buildings. Keep your own tanks well clear." },
	{ Id = "CarpetHeavy", Tab = "Offensive", Name = "Carpet bombing (heavy)", Cost = 12500, Kind = "Point", Radius = 13, Length = 230, Cooldown = 840, Carpet = "Heavy", Passes = 2,
		Blurb = "The same chevron of bombers, carrying a few very heavy bombs: fewer, far bigger blasts that bring buildings down and wreck tanks caught near them. A second chevron follows the first. Keep your own tanks well clear." },
	-- the full-scale raid: a whole air group's worth of strikes on one area, under three squadrons of fighters -
	-- and the other side scrambles five squadrons of interceptors to meet it
	{ Id = "AirRaid", Tab = "Offensive", Name = "Air raid", Cost = 19500, Kind = "Point", Radius = 40, Length = 230, Cooldown = 1320, Waves = 9,
		Blurb = "Everything at once over the area you pick (hold right-click and drag to turn it): wave after wave of strikes for about a minute and a half - by chance light or heavy carpet bombers, dive bombers, strafing runs and your nation's ground-attack planes (rockets, cannon or kamikaze) - escorted by three squadrons of four fighters. The enemy scrambles five squadrons of interceptors to meet it. Keep your own tanks well clear." },
	-- Germany only, from 1941: the Karl-Geraet 040 / 041 - a self-propelled 60 cm siege mortar (seven built), its
	-- 2,170 kg concrete-piercing shell meant for forts: Brest-Litovsk and Lvov 1941, Sevastopol 1942, Warsaw 1944, Remagen 1945
	{ Id = "Karl", Tab = "Offensive", Name = "Karl-Geraet", Cost = 150, Kind = "Point", Radius = 16, Cooldown = 900,
		Nations = { Germany = true }, FromYear = 1941,
		Blurb = "A Karl-Geraet siege mortar far behind the lines lobs two 60 cm shells - over two tonnes each - onto the spot you pick, a few seconds apart. Each one brings down whatever it lands on and wrecks tanks close by. Slow to arrive and slower to reload: one call per front, near enough. Keep your own tanks well clear." },
	-- Japan only: the "Z" plan's six-engined intercontinental bomber, the Nakajima G10N Fugaku - a lone giant
	-- dropping bombs bigger than any heavy carpet's. (Designed in 1943-44 to bomb America; never built.)
	{ Id = "ProjectZ", Tab = "Offensive", Name = "Project Z", Cost = 18000, Kind = "Point", Radius = 20, Length = 230, Cooldown = 1080, Carpet = "Z", Passes = 2,
		-- (the Fugaku was designed from 1943 and its design settled in 1944: not on the 1942-43 fronts)
		Nations = { Japan = true }, FromYear = 1944,
		Blurb = "Plan Z's six-engined giant, the Nakajima G10N Fugaku, flies over alone and lets go of a handful of enormous bombs along the line you choose (hold right-click and drag to turn it) - each one far bigger than a heavy carpet's - then comes round again for a second run. Keep your own tanks well clear." },
	-- Britain only, from 1944: Barnes Wallis's 12,000 lb Tallboy "earthquake" bomb, dropped from a single
	-- 617 Squadron Lancaster - the Saumur tunnel (June 1944), the U-boat pens, the Tirpitz
	{ Id = "Tallboy", Tab = "Offensive", Name = "Tallboy", Cost = 130, Kind = "Point", Radius = 24, Length = 230, Cooldown = 900, Carpet = "Tallboy", Passes = 1,
		Nations = { UK = true }, FromYear = 1944,
		Blurb = "A lone 617 Squadron Lancaster flies over at height along the line you choose and drops one 12,000 lb Tallboy - Barnes Wallis's 'earthquake bomb'. It buries itself and goes off deep: one enormous blast that brings down everything round it and wrecks any tank close by. Keep your own tanks well clear." },
}
-- DIG IN (owner, 14 Dec 2026; [[Dig-in Defences]] slice 1): cheap field works your own sappers build - a tank pit or
-- a camouflage net. Kind "Place" so it places like an emplacement (ghost, turning, PLACE), but the session's DigIn
-- module runs it, not the emplacement code: E (pad Y while placing) changes the type. Max = standing per commander
-- (a party: Ranks.PARTY_MAX.DigIn). Cooldown is per type (CD_DigIn_<type>). The price is the type's.
table.insert(S.List, 1, { Id = "DigIn", Tab = "Defensive", Name = "Dig in", Cost = 10, Kind = "Place", Radius = 6, Cooldown = 6, Max = 8,
	Blurb = "Sappers build field works in ground you hold: a tank pit (10), built up or dug in; five rifle pits your men fill first (8); a log wall that stops bullets until a tank or HE breaks it (10); or a camouflage net for a tank or pit (12). Pick DIG IN, then E changes it while placing; hold right-click and drag to turn it. Two teams, up to 8 works." })
-- the kinds (SessionKit.DigIn builds them; Squads.DigInRules says where they may go). Work: seconds for a full
-- team of four on site. Off: not offered. Short: the form in the placing banner (the full form overflowed it on a
-- phone, v2339 review). The dug pit (owner, 14 Dec) is cut into the ground from its 2nd stage (Ground.AddPit and
-- each client's own cut) and faces along its ground's square.
S.DigInTypes = {
	{ Id = "PitBuilt", Name = "Tank pit", Form = "built-up breastwork", Short = "built-up", Cost = 10, Template = "BuiltPit_Soviet", Kind = "Pit", MinNormal = 0.94, Work = 26 },
	{ Id = "PitDug", Name = "Tank pit", Form = "dug in", Short = "dug", Cost = 10, Template = "DugPit_Soviet", Kind = "Pit", MinNormal = 0.94, Work = 32 },
	-- (Slice 2, 14 Dec 2026: infantry cover - 5 rifle pits whose CoverSpots our infantry take first; a wall whose
	--  3 sections a tank crushes, or HE of 75 mm+ within 2 studs knocks down)
	{ Id = "Foxholes", Name = "Infantry cover", Form = "rifle pits", Short = "5 rifle pits", Cost = 8, Template = "Foxholes_Soviet", Kind = "Foxholes", MinNormal = 0.85, Work = 12 },
	{ Id = "Wall", Name = "Wall", Form = "log and earth", Short = "log and earth", Cost = 10, Template = "Wall_Soviet", Kind = "Wall", MinNormal = 0.94, Work = 15 },
	{ Id = "Net", Name = "Camouflage net", Form = "on poles", Cost = 12, Template = "CamoNet_Summer", Kind = "Net", MinNormal = 0.8, Work = 18 },
}
-- the prices in MANPOWER (what's in the list above is overwritten here, so it's all in one place)
S.MANPOWER = { Start = 100, Max = 300, Regen = 0.5, PayDiv = 10 }
S.MP = { MGNest = 20, ATGun = 30, AAGun = 25, AAHeavyGun = 50, MobileAA = 45, HeavyAA = 60, AntiCAS = 55,
	Recon = 10, Strafe = 20, GroundPound = 35, Bomb = 30, Artillery = 40, Infantry = 15, LightTank = 40,
	Carpet = 120, CarpetHeavy = 170, ProjectZ = 200, AirRaid = 260, Karl = 150, Tallboy = 130,
	MediumTank = 90, HeavyTank = 160, ExpTank = 300 }
for _, d in S.List do if S.MP[d.Id] then d.Cost = S.MP[d.Id] end end
S.ById = {}
for _, d in S.List do S.ById[d.Id] = d end
-- CHALLENGE LOCKS (Dec 2026, the owner's call): the heaviest strikes are earned, not just bought. A lock opens
-- for good when ANY one of its goals is met; a goal is a counter in the player's profile (flag Unl_<Stat>,
-- mirrored as a player attribute) reaching N. Once open: profile flag Strike_<Id>. Players who already had a
-- strike before the locks came in keep it (Profiles, Mig_StrikeLocks).
S.Locks = {
	CarpetHeavy = { { Stat = "LightCarpet", N = 5, Short = "5 light carpet bombings", Text = "Call in 5 light carpet bombings" } },
	AirRaid = { { Stat = "Carpet", N = 5, Short = "5 carpet bombings", Text = "Call in 5 carpet bombings" },
		{ Stat = "CoverKills", N = 10, Short = "10 fighter covers that down an enemy strike plane", Text = "Call in fighter cover against 10 enemy air strikes (it has to shoot one of their strike planes down)" } },
	ProjectZ = { { Stat = "RaidSurvived", N = 10, Short = "survive 10 enemy bombing runs without losing a tank", Text = "Survive 10 enemy bombing runs (air strikes, carpet bombings, air raids) without losing a tank" } },
	Karl = { { Stat = "Artillery", N = 10, Short = "10 artillery barrages", Text = "Call in 10 artillery barrages" } },
	Tallboy = { { Stat = "HeavyCarpet", N = 5, Short = "5 heavy carpet bombings", Text = "Call in 5 heavy carpet bombings" } },
	ExpTank = { { Stat = "TankCalls", N = 100, Short = "100 tank reinforcements", Text = "Call in 100 tank reinforcements (light, medium or heavy)" } },
}
-- (locks that came in after the first ones: never handed out to existing players)
S.LockNew = { ExpTank = true }
-- open? get(name) reads the player's flag or attribute (Strike_<Id>, Unl_<Stat>)
function S.LockOpen(id, get)
	local L = S.Locks[id]
	if not L or get("Strike_" .. id) == true then return true end
	for _, g in L do if (tonumber(get("Unl_" .. g.Stat)) or 0) >= g.N then return true end end
	return false
end
-- what's still to do: "LOCKED - 5 carpet bombings (2/5) or ..." (long = the full sentences)
function S.LockText(id, get, long)
	local L = S.Locks[id]
	if not L then return nil end
	local parts = {}
	for _, g in L do table.insert(parts, string.format("%s (%d/%d)", long and g.Text or g.Short, math.min(tonumber(get("Unl_" .. g.Stat)) or 0, g.N), g.N)) end
	return "LOCKED - " .. table.concat(parts, long and ", or " or "  or  ")
end
-- strikes flown along a line the player turns (the targeting marker is a strip, not a circle)
function S.IsLine(d) return d ~= nil and (d.Id == "Strafe" or d.Id == "GroundPound" or d.Id == "AirRaid" or d.Carpet ~= nil) end
-- the towed gun each nation brings
-- (Britain: the 6-pounder - the US 57 mm M1 is its licence-built copy)
S.ATGunFor = { Germany = "Pak38", USSR = "ZiS3", US = "M1AT57", Japan = "Type1AT", UK = "M1AT57" }
-- anti-aircraft. The emplacement is the 40 mm Bofors pattern every side fielded: the US M1, the Germans'
-- captured 4 cm Flak 28, the Soviet 37 mm 61-K (a Bofors derivative), the Japanese Type 5 (a copy).
-- The self-propelled one: the US M16 MGMC (quad .50 Maxson mount), the Soviet M17 MGMC (the same mount on
-- the Lend-Lease M5 half-track), Germany's Sd.Kfz. 7/2 (3.7 cm Flak 36 on the 8 t half-track). Japan never
-- fielded a self-propelled AA vehicle in numbers, so it has none.
S.AAGunName = { US = "40 mm M1 Bofors", Germany = "4 cm Flak 28 (Bofors)", USSR = "37 mm 61-K", Japan = "25 mm Type 96 triple", France = "40 mm Bofors", Hungary = "40 mm 36M Bofors", UK = "40 mm Bofors Mk III" }
-- Self-propelled AA by nation and the year of the front ({ from year, vehicle }; the last one whose year has come):
--   USSR light: 1941 GAZ-AAA with the 4M quad Maxim -> 1942 GAZ-AAA with a DShK -> 1943 GAZ-MM with the
--     25 mm 72-K -> 1944 ZiS-12 with the twin 25 mm 94-KM. Heavy: the YaG-10 with the 76 mm 29-K.
--   US light: M13 MGMC (twin .50) -> 1943 M16 MGMC (quad .50). Heavy: M15 CGMC (37 mm + twin .50).
--   Germany light: Sd.Kfz. 6/2 (3.7 cm) -> 1942 Sd.Kfz. 7/2 (3.7 cm) -> 1944 Wirbelwind (quad 2 cm).
--     Heavy: 8.8 cm Flak 18 (Sfl.) on the 12 t half-track -> 1944 Ostwind (3.7 cm Flak 43).
--   Japan: the Isuzu Type 94 6x4 with the 20 mm Type 98 on its bed (1942-43) -> 1944 the Ta-Se (the Type 98
--     20 mm in an open-topped round turret on the Ke-Ni light tank: armoured, but it never got past the
--     prototype) -> 1945 the So-Ki (twin 20 mm behind a gun shield on the Ke-Ni - experimental too).
--     Heavy: the 25 mm Type 96 triple on a Type 94 truck (AA_JP_Type96). (The twin Type 2 truck is kept as AA_JP_Type2.)
--   France and Britain get the US vehicles they were supplied with;
--   Hungary the German ones.
local NAT = { US = "US", France = "US", UK = "US", USSR = "USSR", Germany = "Germany", Hungary = "Germany", Japan = "Japan" }
S.AAByYear = {
	MobileAA = {
		USSR = { { 0, "AA_GAZ_4M" }, { 1942, "AA_GAZ_DShK" }, { 1943, "AA_GAZ_72K" }, { 1944, "AA_ZIS12" } },
		US = { { 0, "AA_US_M13" }, { 1943, "AA_US" } },
		Germany = { { 0, "AA_Sdkfz62" }, { 1942, "AA_Germany" }, { 1944, "AA_Wirbelwind" } },
		Japan = { { 0, "AA_JP_Type98" }, { 1944, "AA_JP_TaSe" }, { 1945, "AA_JP_SoKi" } },
	},
	HeavyAA = {
		USSR = { { 0, "AA_YaG10" } },
		US = { { 0, "AA_US_M15" } },
		Germany = { { 0, "AA_Sdkfz8_Flak18" }, { 1944, "AA_Ostwind" } },
		-- (Japan never put a heavy AA gun on wheels or tracks: its heaviest mobile AA was the navy's 25 mm Type 96
		--  triple mount bolted onto a Type 94 truck)
		Japan = { { 0, "AA_JP_Type96" } },
	},
}
function S.AAVehicle(kind, fac, year)
	-- (France before 1943 is the 1940 French army, not the Free French on US kit: it had no tracked or
	--  half-track AA at all - the M13 and M16 came in 1942-43 - so none)
	if fac == "France" and (tonumber(year) or 1943) < 1943 then return nil end
	local set = S.AAByYear[kind] and S.AAByYear[kind][NAT[fac or "US"] or ""]
	if not set then return nil end
	local y = tonumber(year) or 1943
	local pick = set[1][2]
	for _, t in set do if y >= t[1] then pick = t[2] end end
	return pick
end
S.AAName = {
	AA_US = "M16 MGMC", AA_US_M13 = "M13 MGMC", AA_US_M15 = "M15 CGMC", AA_Germany = "Sd.Kfz. 7/2", AA_Sdkfz62 = "Sd.Kfz. 6/2",
	AA_Wirbelwind = "Wirbelwind", AA_Ostwind = "Ostwind", AA_Sdkfz8_Flak18 = "8.8 cm Flak 18 (Sfl.)", AA_GAZ_4M = "GAZ-AAA (4M)",
	AA_GAZ_DShK = "GAZ-AAA (DShK)", AA_GAZ_72K = "GAZ-MM (72-K)", AA_ZIS12 = "ZiS-12 (94-KM)", AA_YaG10 = "YaG-10 (29-K)",
	AA_JP_Type98 = "Type 94 truck (Type 98)", AA_JP_Type2 = "Type 94 truck (Type 2)", AA_JP_Type96 = "Type 94 truck (Type 96)",
	AA_JP_TaSe = "Ta-Se (experimental)", AA_JP_SoKi = "So-Ki (experimental)",
}
S.AAArms = {
	AA_US = "four .50 cal machine guns", AA_US_M13 = "twin .50 cal machine guns", AA_US_M15 = "a 37 mm autocannon and twin .50s",
	AA_Germany = "its 3.7 cm Flak 36", AA_Sdkfz62 = "its 3.7 cm Flak 36", AA_Wirbelwind = "its quadruple 2 cm Flakvierling",
	AA_Ostwind = "its 3.7 cm Flak 43", AA_Sdkfz8_Flak18 = "its 8.8 cm Flak 18", AA_GAZ_4M = "four Maxim machine guns",
	AA_GAZ_DShK = "a 12.7 mm DShK", AA_GAZ_72K = "a 25 mm 72-K autocannon", AA_ZIS12 = "twin 25 mm autocannon", AA_YaG10 = "its 76 mm 29-K gun",
	AA_JP_Type98 = "a 20 mm Type 98 autocannon", AA_JP_Type2 = "a twin 20 mm Type 2 autocannon", AA_JP_Type96 = "a 25 mm Type 96 triple mount",
	AA_JP_TaSe = "a 20 mm Type 98 in its open-topped turret", AA_JP_SoKi = "twin 20 mm Type 98s behind a gun shield",
}
-- the guns (studs and seconds at the game's scale): Rate = rounds a second, Clip = rounds before a reload
-- pause, Range = how far it reaches up, Dmg = per hit (an aircraft has 100 / a bomber 220), Spread = degrees
S.AAGuns = {
	-- (Spread is the whole aiming problem - range estimation, lead, the target jinking - not just the gun's
	--  dispersion: against a fighter at 150 studs about one round in ten connects, as with the real thing)
	Bofors = { Cal = 40, Rate = 2.0, Clip = 4, Reload = 1.6, Range = 420, Dmg = 55, Spread = 4.0, Speed = 900, Flak = true },
	Flak36 = { Cal = 37, Rate = 2.6, Clip = 6, Reload = 2.2, Range = 400, Dmg = 50, Spread = 4.2, Speed = 880, Flak = true },
	Flak43 = { Cal = 37, Rate = 3.0, Clip = 8, Reload = 2.0, Range = 420, Dmg = 50, Spread = 4.0, Speed = 880, Flak = true },
	M1A2 = { Cal = 37, Rate = 2.0, Clip = 10, Reload = 2.2, Range = 420, Dmg = 50, Spread = 4.0, Speed = 860, Flak = true },
	Quad50 = { Cal = 12.7, Rate = 16, Group = 4, Clip = 48, Reload = 2.4, Range = 280, Dmg = 9, Spread = 3.5, Speed = 850 },
	Twin50 = { Cal = 12.7, Rate = 8, Group = 2, Clip = 24, Reload = 2.4, Range = 280, Dmg = 9, Spread = 3.5, Speed = 850 },
	QuadMaxim = { Cal = 7.62, Rate = 18, Group = 4, Clip = 80, Reload = 2.0, Range = 200, Dmg = 4, Spread = 3.6, Speed = 800 },
	DShK = { Cal = 12.7, Rate = 8, Group = 1, Clip = 50, Reload = 3.0, Range = 270, Dmg = 9, Spread = 3.3, Speed = 850 },
	K72 = { Cal = 25, Rate = 2.6, Clip = 5, Reload = 1.6, Range = 330, Dmg = 35, Spread = 3.8, Speed = 900, Flak = true },
	KM94 = { Cal = 25, Rate = 5.0, Group = 2, Clip = 10, Reload = 2.0, Range = 330, Dmg = 35, Spread = 3.8, Speed = 900, Flak = true },
	Flakvierling = { Cal = 20, Rate = 14, Group = 4, Clip = 80, Reload = 2.6, Range = 330, Dmg = 18, Spread = 3.6, Speed = 900, Flak = true },
	-- the heavy guns (their reach well up past where the fighters fight - the 8.8 cm could put a shell up past
	-- 8,000 m): one shell every few seconds, time-fuzed to burst at the aircraft's height - a near burst
	-- still tears it up (Prox: how far off a burst still hurts, in aircraft sizes)
	K29 = { Cal = 76, Rate = 0.35, Clip = 1, Reload = 0, Range = 1090, Dmg = 140, Spread = 2.6, Speed = 800, Flak = true, Prox = 3.5, ProxDmg = 0.45 },
	Flak37 = { Cal = 37, Rate = 2.8, Clip = 6, Reload = 2.2, Range = 410, Dmg = 50, Spread = 4.1, Speed = 880, Flak = true },
	K61 = { Cal = 37, Rate = 2.5, Clip = 5, Reload = 1.8, Range = 410, Dmg = 52, Spread = 4.0, Speed = 880, Flak = true },
	Flak36_88 = { Cal = 88, Rate = 0.3, Clip = 1, Reload = 0, Range = 1190, Dmg = 160, Spread = 2.3, Speed = 840, Flak = true, Prox = 3.8, ProxDmg = 0.5 },
	K52 = { Cal = 85, Rate = 0.32, Clip = 1, Reload = 0, Range = 1160, Dmg = 150, Spread = 2.4, Speed = 830, Flak = true, Prox = 3.7, ProxDmg = 0.5 },
	Flak18 = { Cal = 88, Rate = 0.3, Clip = 1, Reload = 0, Range = 1160, Dmg = 160, Spread = 2.4, Speed = 820, Flak = true, Prox = 3.8, ProxDmg = 0.5 },
	-- the Japanese 25 mm Type 96 triple mount: three guns firing together off 15-round box magazines
	Type96 = { Cal = 25, Rate = 6.0, Group = 3, Clip = 45, Reload = 3.2, Range = 340, Dmg = 32, Spread = 3.9, Speed = 900, Flak = true },
	-- the army's 20 mm Type 98 (20-round box) and the twin Type 2 that followed it
	Type98_20 = { Cal = 20, Rate = 3.5, Group = 1, Clip = 20, Reload = 2.6, Range = 300, Dmg = 18, Spread = 3.7, Speed = 880, Flak = true },
	Type2_20 = { Cal = 20, Rate = 7.0, Group = 2, Clip = 40, Reload = 2.8, Range = 310, Dmg = 18, Spread = 3.7, Speed = 880, Flak = true },
}
-- the enemy's AA emplacements (the same 40 mm Bofors-pattern gun, by the enemy's nation)
-- the emplacements (SupportModels), the gun each one fires and its name, by nation and weight
-- (US: the M45 quadmount on its trailer and the 40 mm M1 Bofors; Germany: the 3.7 cm Flak 36 and the 8.8 cm
--  Flak 36; USSR: the 37 mm 61-K and the 85 mm 52-K. Japan, France and the rest field the Bofors pattern.)
S.AAEmplacement = {
	Light = { US = { "AA_Light_US", "Quad50", "M45 quad .50" }, Germany = { "AA_Light_Germany", "Flak37", "3.7 cm Flak 36" }, USSR = { "AAGun", "K61", "37 mm 61-K" } },
	Heavy = { US = { "AAGun", "Bofors", "40 mm M1 Bofors" }, Germany = { "AA_Heavy_Germany", "Flak36_88", "8.8 cm Flak 36" }, USSR = { "AA_Heavy_USSR", "K52", "85 mm 52-K" } },
}
function S.AAEmplacementFor(weight, fac, year)
	-- France in 1940 (Paris): the Bofors pattern, not the US M45 quad mount the Free French got in 1944
	if fac == "France" and (tonumber(year) or 1943) < 1943 then return "AAGun", "Bofors", "40 mm Bofors" end
	local set = S.AAEmplacement[weight] or S.AAEmplacement.Light
	-- Japan: the 25 mm Type 96 triple mount (light); its 40 mm Type 5, a copy of the Bofors (heavy)
	if fac == "Japan" then
		if weight == "Heavy" then return "AAGun", "Bofors", "40 mm Type 5" end
		return "AA_Light_Japan", "Type96", "25 mm Type 96 triple"
	end
	local n = NAT[fac or "US"] or (tostring(fac or ""):find("Germany") and "Germany") or "US"
	local e = set[n] or { "AAGun", "Bofors", "40 mm Bofors" }
	return e[1], e[2], e[3]
end
S.EnemyAAName = { Germany = "4 cm Flak 28", GermanyWinter = "4 cm Flak 28", GermanyDAK = "4 cm Flak 28", USSR = "37 mm 61-K", Japan = "25 mm Type 96 triple", US = "40 mm M1 Bofors", Hungary = "40 mm 36M", France = "40 mm Bofors" }
S.AAGunFor = { AAGun = "Bofors", AA_US = "Quad50", AA_US_M13 = "Twin50", AA_US_M15 = "M1A2", AA_Germany = "Flak36", AA_Sdkfz62 = "Flak36",
	AA_Wirbelwind = "Flakvierling", AA_Ostwind = "Flak43", AA_Sdkfz8_Flak18 = "Flak18", AA_GAZ_4M = "QuadMaxim", AA_GAZ_DShK = "DShK",
	AA_GAZ_72K = "K72", AA_ZIS12 = "KM94", AA_YaG10 = "K29", AA_JP_Type98 = "Type98_20", AA_JP_Type2 = "Type2_20", AA_JP_Type96 = "Type96", AA_JP_TaSe = "Type98_20", AA_JP_SoKi = "Type2_20" }
-- An AA mount (the Bofors emplacement, the half-tracks' mounts): Root -> AAYawJoint -> AAYaw -> AAPitchJoint ->
-- AAPitch, each joint's C0 its rest pose (the barrel along the part's -Z). For a world direction: the turn and
-- elevation off the rest pose, and the AAPitch frame they give (muzzles are AAPitch-space attributes Muzzle1..n).
-- Shared, so the server's rounds leave the muzzles of the gun the client has turned.
S.AA_ELEV = { math.rad(-5), math.rad(87) }
function S.AAMount(m, dir: Vector3, rootCF: CFrame?)
	local root = m:FindFirstChild("Root")
	local yj = root and root:FindFirstChild("AAYawJoint")
	local pj = yj and yj.Part1 and yj.Part1:FindFirstChild("AAPitchJoint")
	if not pj then return 0, 0, nil end
	local yawBase = (rootCF or root.CFrame) * yj.C0
	local dl = yawBase:VectorToObjectSpace(dir)
	local dy = math.atan2(-dl.X, -dl.Z)
	local yawed = yawBase * CFrame.Angles(0, dy, 0)
	local d2 = yawed:VectorToObjectSpace(dir)
	local e = math.clamp(math.atan2(d2.Y, -d2.Z), S.AA_ELEV[1], S.AA_ELEV[2])
	local rest = m:GetAttribute("RestPitch") or 0
	local dp = e - rest
	return dy, dp, yawed * pj.C0 * CFrame.Angles(dp, 0, 0)
end
function S.AAMuzzles(m)
	local root = m:FindFirstChild("Root")
	local yj = root and root:FindFirstChild("AAYawJoint")
	local pitch = yj and yj.Part1 and yj.Part1:FindFirstChild("AAPitchJoint") and yj.Part1.AAPitchJoint.Part1
	local out = {}
	if pitch then for i = 1, pitch:GetAttribute("Muzzles") or 0 do table.insert(out, pitch:GetAttribute("Muzzle" .. i)) end end
	return out
end
-- whether a nation has this support at all
-- the Armoured infantry assault's carrier, by nation and year: the US M3 half-track, the German Sd.Kfz. 251,
-- Soviet tank riders on a T-60 (a T-70 from 1943 - the Red Army had no carriers; its infantry rode on the tanks),
-- the Japanese on a Type 94 truck, then the Type 1 Ho-Ha half-track from 1944
S.AssaultBy = {
	US = { { 0, "APC_US_M3" } }, Germany = { { 0, "APC_DE_251" } }, USSR = { { 0, "T60" }, { 1943, "T70" } },
	Japan = { { 0, "Truck" }, { 1944, "APC_JP_HoHa" } },
}
S.AssaultName = { APC_US_M3 = "M3 half-track", APC_DE_251 = "Sd.Kfz. 251", T60 = "T-60 with tank riders", T70 = "T-70 with tank riders",
	Truck = "Type 94 truck", APC_JP_HoHa = "Type 1 Ho-Ha" }
-- Light tank support, by nation and the year of the front
S.LightTankBy = {
	US = { { 0, "M3Stuart" }, { 1945, "M24" } }, Germany = { { 0, "PzIIC" }, { 1941, "Pz38t" }, { 1944, "Puma" } },
	USSR = { { 0, "T26" }, { 1942, "T60" }, { 1943, "T70" } }, Japan = { { 0, "HaGo" } }, France = { { 0, "H39" } },
	UK = { { 0, "MatildaUK" }, { 1941, "StuartUK" }, { 1944, "Cromwell" } },
}
-- Medium / heavy / experimental tank support, by nation and the year of the front (Dec 2026). What was actually
-- issued in numbers that year; no entry = that nation had none in service then (no heavy tanks for Japan; no US
-- heavy before the M4A3E2 Jumbo of 1944; the British heavy is the Churchill from 1944, the Matilda before it).
-- The experimental ones are prototypes and oddities that really existed by that year.
S.MediumTankBy = {
	US = { { 0, "M3Lee" }, { 1942, "M4A1" }, { 1944, "M4A3_76W" } },
	Germany = { { 0, "PzIIIF" }, { 1942, "PzIIIJ1" }, { 1943, "PzIVG" }, { 1944, "PzIVH" }, { 1945, "PzIVJ" } },
	USSR = { { 0, "T34_1940" }, { 1941, "T34" }, { 1942, "T34_1942" }, { 1943, "T34_1943" }, { 1944, "T3485" } },
	Japan = { { 0, "ChiHa" }, { 1942, "ChiHaKai" } },
	UK = { { 0, "MatildaUK" }, { 1941, "ValentineUK" }, { 1942, "ShermanUK" } },
}
S.HeavyTankBy = {
	US = { { 1944, "Jumbo75" }, { 1945, "M26" } },
	Germany = { { 1942, "Tiger" }, { 1944, "TigerII" } },
	USSR = { { 0, "KV1" }, { 1944, "IS2" } },
	UK = { { 0, "MatildaUK" }, { 1944, "ChurchillVII" } },
}
S.ExpTankBy = {
	-- the M6A1 heavy (40 built, 1942-44, never sent overseas); the T26E4 Super Pershing (one fought in 1945)
	US = { { 1942, "M6A1" }, { 1945, "T26E4" } },
	-- the Neubaufahrzeug (Norway 1940); the Porsche Tiger (1942); the Maus (1944 prototypes)
	Germany = { { 0, "NbFz" }, { 1942, "TigerP" }, { 1944, "Maus" } },
	-- the SMK (Finland 1939-40); the KV-220 (Leningrad 1941); the T-34-57 tank hunter (1941-43); the IS-3 (1945)
	USSR = { { 0, "SMK" }, { 1941, "KV220" }, { 1943, "T3457" }, { 1945, "IS3" } },
	-- the Ka-Chi amphibious tank (1943); the Tiger bought from Germany (1943-44); the O-I super-heavy (1945)
	Japan = { { 1943, "KaChi" }, { 1944, "TigerJP" }, { 1945, "OI" } },
	-- the TOG II* (1941-43 trials); the Black Prince (1945 prototypes)
	UK = { { 1941, "TOGII" }, { 1945, "BlackPrince" } },
}
S.TankUnit = { LightTank = true, MediumTank = true, HeavyTank = true, ExpTank = true }
local TANK_SETS = { MediumTank = "MediumTankBy", HeavyTank = "HeavyTankBy", ExpTank = "ExpTankBy" }
function S.SupportTankFor(kind, fac, year)
	if kind == "LightTank" then return S.LightTankFor(fac, year) end
	local tbl = TANK_SETS[kind] and S[TANK_SETS[kind]]
	if not tbl then return nil end
	local set = tbl[fac or ""] or tbl[NAT[fac or "US"] or ((tostring(fac or ""):find("Germany")) and "Germany") or "US"]
	if not set then return nil end
	local y = tonumber(year) or 1943
	local pick
	for _, t in set do if y >= t[1] then pick = t[2] end end
	return pick
end
function S.LightTankFor(fac, year)
	local set = S.LightTankBy[fac or ""] or S.LightTankBy[NAT[fac or "US"] or ((tostring(fac or ""):find("Germany")) and "Germany") or "US"] or S.LightTankBy.US
	local y = tonumber(year) or 1943
	local pick = set[1][2]
	for _, t in set do if y >= t[1] then pick = t[2] end end
	return pick
end
function S.AssaultVehicle(fac, year)
	local set = S.AssaultBy[NAT[fac or "US"] or ((tostring(fac or ""):find("Germany")) and "Germany") or "US"] or S.AssaultBy.US
	local y = tonumber(year) or 1943
	local pick = set[1][2]
	for _, t in set do if y >= t[1] then pick = t[2] end end
	return pick
end
function S.Available(d, fac, year)
	if d and d.Nations and not d.Nations[fac or ""] then return false end
	-- (a support that came into service later: not on an earlier front. On the server pass the session's
	--  year - the shared ZoneMap there is not the session's front)
	if d and d.FromYear then
		local y = tonumber(year)
		if not y then
			local ok, ZM = pcall(require, script.Parent:FindFirstChild("ZoneMap"))
			y = ok and ZM and ZM.Def and tonumber(ZM.Def.Year)
		end
		if y and y < d.FromYear then return false end
	end
	if d and (d.Id == "MobileAA" or d.Id == "HeavyAA") then return S.AAVehicle(d.Id, fac, 1943) ~= nil end
	-- (a tank order: only if that nation had one that year)
	if d and S.TankUnit[d.Id] and d.Id ~= "LightTank" then
		local y = tonumber(year)
		if not y then local ok, ZM = pcall(require, script.Parent:FindFirstChild("ZoneMap")); y = ok and ZM and ZM.Def and tonumber(ZM.Def.Year) end
		return S.SupportTankFor(d.Id, fac, y) ~= nil
	end
	return true
end
-- the aircraft each nation sends (models in Squads.Aircraft, nose toward -Z)
--   Recon: the spotter that circles a zone · Attack: the strafing run and the dive bomb
S.Aircraft = {
	US      = { Recon = "PBY",   Attack = "P47" },    -- PBY-5 Catalina · P-47 Thunderbolt
	Germany = { Recon = "Fi156", Attack = "Ju87" },   -- Fi 156 Storch · Ju 87 Stuka
	USSR    = { Recon = "R10",   Attack = "IL2" },    -- (R-10 stands in for the Su-2) · Il-2 Sturmovik
	Japan   = { Recon = "H8K",   Attack = "A6M2" },  -- H8K "Emily" flying boat · A6M Zero
	-- (no Lysander / Auster model yet: Coastal Command's Catalinas spot for the RAF) · Hawker Typhoon Ib
	UK      = { Recon = "PBY",   Attack = "Typhoon" },
}

-- ---------------- attack flight plans ----------------
-- Shared by SupportServer (when each round / bomb lands) and SupportClient (the plane you see), so the
-- tracers come out of the plane and the bombs leave it where the hits happen. Modelled on the real thing,
-- squeezed to map scale:
--   Strafe: in from one side at height, a wingover onto the line, a shallow dive (P-47 ~10-15°, Il-2 a
--     25-30° glide with rockets first), fire opens well out and walks from short of the line through it
--     while the pilot eases the nose up; then a hard pull-off into a climbing break.
--     StrafeFrom(): where the plane is when the round aimed at fraction `frac` of the line leaves the guns.
--   Bomb "Vertical" (Ju 87): level approach, half-roll as the target slides under the nose, pull through
--     into an ~80° dive held at constant speed by the dive brakes, release low, automatic ~6 g pull-out
--     that carries on round, exiting the way it came.
--   Bomb "Steep" (P-47 55°, Il-2 30°): in from one side, a wingover into the dive, release, pull out ahead.
S.Attack = {
	P47  = { Strafe = { Approach = 1.5, Fire = 2.0, X0 = 260, X1 = 110, H0 = 70, H1 = 30, Pow = 1.5, Span = 6, Rounds = 40 },
	         Bomb   = { Style = "Steep", Angle = 55, H0 = 400, Rel = 115, Bottom = 42, Speed = 100, Approach = 4.6, Bombs = 3 } },
	IL2  = { Strafe = { Approach = 1.5, Fire = 1.8, X0 = 190, X1 = 95, H0 = 95, H1 = 36, Pow = 1.2, Span = 5, Rounds = 30, Rockets = 4 },
	         Bomb   = { Style = "Steep", Angle = 30, H0 = 260, Rel = 80, Bottom = 36, Speed = 95, Approach = 4.4, Bombs = 2 } },
	Ju87 = { Strafe = { Approach = 1.6, Fire = 1.8, X0 = 220, X1 = 105, H0 = 82, H1 = 32, Pow = 1.4, Span = 5, Rounds = 30 },
	         Bomb   = { Style = "Vertical", Angle = 80, H0 = 440, Rel = 110, Bottom = 36, Speed = 88, Approach = 4.8, Bombs = 5, Gunner = true, Siren = true } },
}
-- the Hawker Typhoon Ib: four 20 mm Hispanos for the strafe; two 1000 lb MC bombs in a 45-60° dive (the
-- "Bombphoon"); and for the ground pound the 2nd TAF's cab-rank attack: eight RP-3 60 lb rockets off the wing
-- rails with the cannon, as at Mortain and the Falaise pocket
S.Attack.Typhoon = {
	Strafe = { Approach = 1.5, Fire = 2.0, X0 = 250, X1 = 105, H0 = 72, H1 = 30, Pow = 1.5, Span = 5, Rounds = 36 },
	Bomb   = { Style = "Steep", Angle = 50, H0 = 390, Rel = 112, Bottom = 42, Speed = 102, Approach = 4.6, Bombs = 2 },
	Pound  = { Approach = 1.5, Fire = 2.0, X0 = 250, X1 = 105, H0 = 75, H1 = 30, Pow = 1.5, Span = 5, Rounds = 36, Rockets = 8, Fall = 1.1 },
}
S.BOMB_G = 60          -- gravity for falling bombs (studs/s^2, at the game's time scale)
-- Ground pound: the strafing run with rockets fired alongside the guns, then the bombs let go at the bottom of
-- the run (Fall s later they land near the far end of the line). The Ju 87 never carried rockets: Germany's
-- version is the Ju 87 G "Kanonenvogel" - two 3.7 cm BK 3.7 cannon pods, diving on the tank nearest the line's
-- centre and firing 12 tungsten-cored rounds into its thin roof and engine deck (no bombs: the G carried none).
S.Attack.P47.Pound = { Approach = 1.5, Fire = 2.0, X0 = 260, X1 = 110, H0 = 75, H1 = 30, Pow = 1.5, Span = 6, Rounds = 40, Rockets = 6, Fall = 1.1 }
S.Attack.IL2.Pound = { Approach = 1.5, Fire = 1.9, X0 = 200, X1 = 95, H0 = 95, H1 = 32, Pow = 1.2, Span = 5, Rounds = 30, Rockets = 4, Fall = 1.1 }
S.Attack.Ju87.Pound = { Approach = 1.6, Fire = 2.2, X0 = 210, X1 = 60, H0 = 85, H1 = 24, Pow = 1.3, Span = 8.6, Rounds = 0, Cannon = 12 }
-- the A6M Zero: wing cannon and cowl MGs for the strafe, a 250 kg bomb for the dive (a 50-55° glide), and for
-- Japan the ground pound is the Kamikaze: the Zero with a 250 kg bomb on its centreline dives straight into the
-- spot you mark and blows up with it (Support.KamikazePath)
S.Attack.A6M2 = {
	Strafe = { Approach = 1.5, Fire = 1.9, X0 = 230, X1 = 100, H0 = 72, H1 = 30, Pow = 1.4, Span = 5, Rounds = 34 },
	Bomb   = { Style = "Steep", Angle = 52, H0 = 380, Rel = 110, Bottom = 40, Speed = 98, Approach = 4.5, Bombs = 1 },
	Pound  = { Kamikaze = true, Alt = 260, Angle = 48, Speed = 120, Approach = 3.2, R = 16, Power = 5.8 },
}

-- What hangs under each attack aircraft, per mission (plane-local studs, nose toward -Z, y up; At = the store's
-- centre). Bombs are the nation's own bomb model (Squads.Bombs) scaled to Len; Own = already modelled on the
-- aircraft (those parts are hidden as the bombs let go). Land = where it lands, {along the run, across} from the
-- aim point; Delay = extra fall time (a short ripple). R / Power / Gun = its blast.
--   P-47D: three 1000 lb AN-M65A1 (both wing pylons + the centreline) for the dive bomb; two 500 lb AN-M64 and
--     six M8 4.5 in rockets in M10 triple tubes for the ground pound
--   Ju 87 B-2: an SC 500 on the centreline crutch and four SC 50 on the wing racks; the G: two BK 3.7 pods
--   Il-2: two FAB-250 and four RS-132 on their rails under the outer wings
local V = Vector3.new
-- Typhoon Ib: the 1000 lb bombs on the two inner wing racks; RP-3s four to a wing on Mk I rails
local TY_RAILS = {}
for i = 0, 3 do
	for _, s in { -1, 1 } do table.insert(TY_RAILS, { Kind = "Rail", At = V(s * (3.3 + i * 0.75), -1.05, -1.2), Len = 2.6 }) end
end
S.Stores = {
	Typhoon = {
		Bomb = {
			{ Kind = "Bomb", Nat = "UK", Len = 2.7, At = V(-2.6, -1.25, -1.5), Land = { -4, -3 }, Delay = 0, R = 12, Power = 4.2, Gun = "Heavy" },
			{ Kind = "Bomb", Nat = "UK", Len = 2.7, At = V(2.6, -1.25, -1.5), Land = { 4, 3 }, Delay = 0.1, R = 12, Power = 4.2, Gun = "Heavy" },
		},
		Pound = TY_RAILS,
	},
	A6M2 = {
		Bomb = { { Kind = "Bomb", Nat = "Japan", Len = 2.2, At = V(0, 0.9, -0.6), Land = { 0, 0 }, Delay = 0, R = 12, Power = 4.2, Gun = "Heavy" } },
		Pound = { { Kind = "Bomb", Nat = "Japan", Len = 2.2, At = V(0, 0.9, -0.6), Land = { 0, 0 }, Delay = 0, R = 16, Power = 5.8, Gun = "Heavy", Ride = true } },
	},
	P47 = {
		Bomb = {
			{ Kind = "Bomb", Nat = "US", Len = 2.7, At = V(0, -1.90, -2.0), Land = { 0, 0 }, Delay = 0, R = 12, Power = 4.2, Gun = "Heavy" },
			{ Kind = "Bomb", Nat = "US", Len = 2.7, At = V(-3.2, -1.02, -2.3), Land = { -5, -4 }, Delay = 0.08, R = 12, Power = 4.2, Gun = "Heavy" },
			{ Kind = "Bomb", Nat = "US", Len = 2.7, At = V(3.2, -1.02, -2.3), Land = { 5, 4 }, Delay = 0.16, R = 12, Power = 4.2, Gun = "Heavy" },
		},
		Pound = {
			{ Kind = "Bomb", Nat = "US", Len = 2.3, At = V(-3.2, -0.97, -2.3), Land = { -6, -2.5 }, Delay = 0, R = 9, Power = 3.2, Gun = "Bomb" },
			{ Kind = "Bomb", Nat = "US", Len = 2.3, At = V(3.2, -0.97, -2.3), Land = { 0, 2.5 }, Delay = 0.1, R = 9, Power = 3.2, Gun = "Bomb" },
			{ Kind = "Tube", At = V(-5.6, -0.66, -2.4), Len = 4.4 },
			{ Kind = "Tube", At = V(5.6, -0.66, -2.4), Len = 4.4 },
		},
	},
	Ju87 = {
		Bomb = {
			{ Kind = "Bomb", Nat = "Germany", Len = 3.0, At = V(0, -1.92, -1.0), Land = { 0, 0 }, Delay = 0, R = 13, Power = 4.6, Gun = "Heavy", Crutch = true },
			{ Kind = "Bomb", Nat = "Germany", Len = 1.67, At = V(-4.6, -1.23, -2.2), Land = { -6, -5 }, Delay = 0.05, R = 5, Power = 1.8, Gun = "Light" },
			{ Kind = "Bomb", Nat = "Germany", Len = 1.67, At = V(4.6, -1.23, -2.2), Land = { -2, 5.5 }, Delay = 0.1, R = 5, Power = 1.8, Gun = "Light" },
			{ Kind = "Bomb", Nat = "Germany", Len = 1.67, At = V(-5.8, -0.96, -2.2), Land = { 4, -6 }, Delay = 0.15, R = 5, Power = 1.8, Gun = "Light" },
			{ Kind = "Bomb", Nat = "Germany", Len = 1.67, At = V(5.8, -0.96, -2.2), Land = { 7, 4.5 }, Delay = 0.2, R = 5, Power = 1.8, Gun = "Light" },
		},
		Pound = {
			{ Kind = "Pod", At = V(-4.3, -1.42, -2.4), Len = 3.6 },
			{ Kind = "Pod", At = V(4.3, -1.42, -2.4), Len = 3.6 },
		},
	},
	IL2 = {
		Bomb = {
			{ Kind = "Bomb", Nat = "USSR", Len = 2.6, At = V(-1.1, -2.0, -3.5), Own = true, Land = { -3, -3 }, Delay = 0, R = 10, Power = 3.6, Gun = "Bomb" },
			{ Kind = "Bomb", Nat = "USSR", Len = 2.6, At = V(1.1, -2.0, -3.5), Own = true, Land = { 3, 3 }, Delay = 0.1, R = 10, Power = 3.6, Gun = "Bomb" },
		},
		Strafe = {
			{ Kind = "Rail", At = V(-6.0, -1.44, -2.6), Len = 2.1 }, { Kind = "Rail", At = V(6.0, -1.44, -2.6), Len = 2.1 },
			{ Kind = "Rail", At = V(-7.2, -1.34, -2.6), Len = 2.1 }, { Kind = "Rail", At = V(7.2, -1.34, -2.6), Len = 2.1 },
		},
		Pound = {
			{ Kind = "Bomb", Nat = "USSR", Len = 2.6, At = V(-1.1, -2.0, -3.5), Own = true, Land = { -6, -2.5 }, Delay = 0, R = 10, Power = 3.6, Gun = "Bomb" },
			{ Kind = "Bomb", Nat = "USSR", Len = 2.6, At = V(1.1, -2.0, -3.5), Own = true, Land = { 0, 2.5 }, Delay = 0.1, R = 10, Power = 3.6, Gun = "Bomb" },
			{ Kind = "Rail", At = V(-6.0, -1.44, -2.6), Len = 2.1 }, { Kind = "Rail", At = V(6.0, -1.44, -2.6), Len = 2.1 },
			{ Kind = "Rail", At = V(-7.2, -1.34, -2.6), Len = 2.1 }, { Kind = "Rail", At = V(7.2, -1.34, -2.6), Len = 2.1 },
		},
	},
}
-- the stores for a mission ("Strafe" / "Bomb" / "Pound"), and just its bombs
function S.StoresFor(planeType, mission) return (S.Stores[planeType] or {})[mission] or {} end
function S.BombsOf(planeType, mission)
	local out = {}
	for _, s in S.StoresFor(planeType, mission) do if s.Kind == "Bomb" then table.insert(out, s) end end
	return out
end
-- where the k-th rocket leaves from (plane-local): M10 tubes and RS-132 rails, alternating left / right
function S.RocketMount(planeType, mission, r)
	local list = {}
	for _, s in S.StoresFor(planeType, mission) do if s.Kind == "Tube" or s.Kind == "Rail" then table.insert(list, s) end end
	if #list == 0 then return nil end
	local left, right = {}, {}
	for _, s in list do table.insert(s.At.X < 0 and left or right, s) end
	local side = (r % 2 == 1) and left or right
	if #side == 0 then side = list end
	local k = math.floor((r - 1) / 2)
	local s = side[(k % #side) + 1]
	if s.Kind == "Tube" then
		-- the three tubes of the cluster in turn
		local slot = math.floor(k / #side) % 3
		local o = ({ V(-0.12, -0.07, 0), V(0.12, -0.07, 0), V(0, 0.13, 0) })[slot + 1]
		return s.At + o - V(0, 0, s.Len / 2)
	end
	return s.At - V(0, 0.12, s.Len / 2)
end
-- the menu card: the same order, as the player's nation flies it
local VARIANT = {
	GroundPound = {
		P47 = { Blurb = "A P-47 dives along your line (hold right-click and drag to turn it) firing six M8 rockets from its wing tubes together with its eight .50 cals, then drops two 500 lb bombs at the end of the run." },
		IL2 = { Blurb = "An Il-2 dives along your line (hold right-click and drag to turn it) firing four RS-132 rockets together with its cannon and machine guns, then drops two FAB-250 bombs at the end of the run." },
		Ju87 = { Name = "Kanonenvogel", Blurb = "A Ju 87 G 'Kanonenvogel' dives on the enemy tank nearest the middle of your line and fires its two 3.7 cm cannon into the thin roof and engine deck. Built to kill one tank; no bombs." },
		Typhoon = { Name = "Rocket Typhoon", Blurb = "A Hawker Typhoon dives along your line (hold right-click and drag to turn it) firing all eight RP-3 60 lb rockets together with its four 20 mm cannon - the cab-rank attack that wrecked the panzers at Mortain and Falaise." },
		A6M2 = { Name = "Kamikaze", Blurb = "An A6M Zero with a 250 kg bomb under its belly comes in along your line (hold right-click and drag to turn it) and dives straight into the middle of it - the plane, the bomb and the pilot all go off together. Pin-point and brutal. AA can still bring it down short." },
	},
	Bomb = {
		P47 = { Blurb = "A P-47 dives and drops three 1000 lb bombs - both wing pylons and the centreline - on the spot. Flattens buildings and cover; a near miss can kill a tank through its roof." },
		Ju87 = { Blurb = "A Ju 87 Stuka screams down and drops an SC 500 and four SC 50 bombs on the spot. Flattens buildings and cover; a near miss can kill a tank through its roof." },
		IL2 = { Blurb = "An Il-2 dives and drops two FAB-250 bombs on the spot. Flattens buildings and cover; a near miss can kill a tank through its roof." },
		Typhoon = { Blurb = "A Hawker Typhoon dives at 50 degrees and drops its two 1000 lb bombs on the spot. Flattens buildings and cover; a near miss can kill a tank through its roof." },
		A6M2 = { Blurb = "An A6M Zero glides down at 50 degrees and drops its 250 kg bomb on the spot. Flattens buildings and cover; a near miss can kill a tank through its roof." },
	},
}
-- the organised kamikaze attacks began at Leyte (25 October 1944): before it - Guadalcanal, Buna, Saipan,
-- Peleliu - a Zero's ground-attack run is a glide-bombing pass, the 250 kg bomb released at the bottom of the
-- dive and the plane pulling out (SupportServer / Events check this)
local KAMIKAZE_FRONTS = { JLeyte = true }
function S.KamikazeOK(def)
	if not def then return true end
	return (tonumber(def.Year) or 1945) >= 1945 or KAMIKAZE_FRONTS[def.Id] == true
end
function S.Describe(d, fac)
	if d.Id == "GroundPound" and S.AttackType(fac or "US") == "A6M2" then
		local ok, ZM = pcall(require, script.Parent:FindFirstChild("ZoneMap"))
		if ok and ZM and ZM.Def and not S.KamikazeOK(ZM.Def) then
			return "Glide bombing", "An A6M Zero glides down at 50 degrees and drops its 250 kg bomb on the spot, then pulls out. (The kamikaze attacks only began at Leyte, October 1944.)"
		end
	end
	if d.Id == "AAGun" then
		local n = S.AAGunName[fac or "US"] or S.AAGunName.US
		return "AA gun (" .. n .. ")", d.Blurb
	end
	if d.Id == "LightTank" then
		local ok, ZM = pcall(require, script.Parent:FindFirstChild("ZoneMap"))
		local C = require(script.Parent:WaitForChild("TankCatalog"))
		local id = S.LightTankFor(fac, ok and ZM and ZM.Def and ZM.Def.Year)
		local n = (C.Tanks[id] and C.Tanks[id].Short) or id
		return "Light tank (" .. n .. ")", "A " .. n .. " from the reserve. FOLLOW: it tags along with your platoon and fights beside it. DEFEND: it holds the point you pick. Up to 4 out at once."
	end
	if S.TankUnit[d.Id] and d.Id ~= "LightTank" then
		local ok, ZM = pcall(require, script.Parent:FindFirstChild("ZoneMap"))
		local C = require(script.Parent:WaitForChild("TankCatalog"))
		local id = S.SupportTankFor(d.Id, fac, ok and ZM and ZM.Def and ZM.Def.Year)
		local n = id and ((C.Tanks[id] and C.Tanks[id].Short) or id)
		local what = d.Id == "MediumTank" and "Medium tank" or d.Id == "HeavyTank" and "Heavy tank" or "Experimental tank"
		if not n then return what, "Your nation had no " .. what:lower() .. " in service this year." end
		return what .. " (" .. n .. ")", (d.Blurb:gsub("^A medium tank of your nation's", "A " .. n):gsub("^A heavy tank of your nation's", "A " .. n):gsub("^One of your nation's prototypes or oddities", "The " .. n))
	end
	if d.Id == "Assault" then
		local ok, ZM = pcall(require, script.Parent:FindFirstChild("ZoneMap"))
		local id = S.AssaultVehicle(fac, ok and ZM and ZM.Def and ZM.Def.Year)
		local n = S.AssaultName[id] or id
		local how = (id == "T60" or id == "T70") and ("A " .. n .. " carries a squad on its hull to the spot you pick; they jump off and fight there for three minutes, helping your tanks take the point, while the tank backs them up with its gun.")
			or ("A " .. n .. " drives out from camp to the spot you pick and drops off an infantry squad (riflemen and an anti-tank man). They fight there for three minutes and help your tanks take the point, while the " .. n .. " covers them" .. (id == "Truck" and "." or " with its machine gun."))
		return "Infantry assault (" .. n .. ")", how
	end
	if d.Id == "MobileAA" or d.Id == "HeavyAA" then
		local ok, ZM = pcall(require, script.Parent:FindFirstChild("ZoneMap"))
		local year = ok and ZM and ZM.Def and ZM.Def.Year
		local id = S.AAVehicle(d.Id, fac, year)
		if not id then return d.Name, "Your nation never fielded a self-propelled anti-aircraft vehicle in numbers. Dig in AA guns instead." end
		local n = S.AAName[id] or id
		if d.Id == "HeavyAA" then
			return "Heavy AA (" .. n .. ")", "A " .. n .. " follows your tanks and engages enemy aircraft with " .. (S.AAArms[id] or "its gun") .. ": fewer shells, but they reach the bombers high overhead and one burst can bring a plane down. Thin-skinned."
		end
		return "Mobile AA (" .. n .. ")", "A " .. n .. " drives out from camp and follows your tanks, keeping a little behind them, and engages every enemy aircraft that comes near with " .. (S.AAArms[id] or "its guns") .. ". Thin-skinned: keep it out of the enemy's guns."
	end
	local v = VARIANT[d.Id] and VARIANT[d.Id][S.AttackType(fac or "US")]
	return (v and v.Name) or d.Name, (v and v.Blurb) or d.Blurb
end

-- ---------------- carpet bombing ----------------
-- The bomber each nation sends, by the year of the front (models in Squads.Aircraft, nose toward -Z).
-- (no usable Pe-2 model was found: the Soviet fronts get the Pe-8)
S.Bombers = {
	US      = { { 0, "B25" }, { 1943, "B17" }, { 1945, "B29" } },        -- B-25 Mitchell -> B-17 -> B-29
	Germany = { { 0, "Ju88" }, { 1942, "He111" }, { 1945, "Ar234" } },  -- Ju 88 -> He 111 -> Ar 234 Blitz
	USSR    = { { 0, "Pe8" } },                                          -- Pe-8
	-- Bomber Command: the Avro Lancaster (operational from March 1942) lays every RAF carpet
	UK      = { { 0, "Lancaster" } },
	-- Japan: the G4M "Betty" lays every light carpet; the heavy raids go from the G4M to the four-engined
	-- G5N Shinzan (1943) and the G8N Renzan (1945); Project Z is the G10N Fugaku, flying alone
	Japan   = { { 0, "G4M" }, { 1943, "G5N" }, { 1945, "G8N" } },
}
S.BomberByKind = { Japan = { Light = "G4M", Z = "G10N" } }
S.BomberFaction = { UK = "UK", Germany = "Germany", GermanyWinter = "Germany", GermanyDAK = "Germany", USSR = "USSR", US = "US", Japan = "Japan", France = "Germany", Hungary = "Germany" }
-- whose bombs a bomber carries (Squads.Bombs.<nation>) and the sound of its engines
S.BomberNation = { B25 = "US", B17 = "US", B29 = "US", Ju88 = "Germany", He111 = "Germany", Ar234 = "Germany", Pe2 = "USSR", Pe8 = "USSR", G4M = "Japan", G5N = "Japan", G8N = "Japan", G10N = "Japan", Lancaster = "UK" }
-- the fighters each nation flies, by the year of the front (Squads.Aircraft, nose toward -Z)
S.Fighters = {
	US      = { { 0, "P40" }, { 1943, "P47" }, { 1944, "P51" } },  -- P-40 Warhawk -> P-47 Thunderbolt -> P-51 Mustang
	Germany = { { 0, "Bf109" }, { 1943, "Fw190" }, { 1945, "Fw190D" } }, -- Bf 109 -> Fw 190 A -> Fw 190 D-9 (+ Me 262s, see Fighters)
	USSR    = { { 0, "I16" }, { 1942, "La5" }, { 1944, "Yak3" } },   -- I-16 -> La-5FN -> Yak-3
	Japan   = { { 0, "A6M2_21" }, { 1943, "A6M3" }, { 1944, "A6M5" }, { 1945, "Ki84" } }, -- Zero 21 -> 22/32 -> 52 -> Ki-84
	France  = { { 0, "D520" } },                                   -- Dewoitine D.520 (1940)
	-- RAF: the Hurricane (France 1940, the desert) -> the Spitfire (the Vb, 1941-43) -> the Tempest V (from
	-- April 1944: Normandy, the V-1s, the Rhine)
	UK      = { { 0, "HurricaneII" }, { 1941, "SpitfireVb" }, { 1944, "TempestV" } },
}
-- ...and by front, where the theatre decides more than the year does: who actually flew over that battle.
-- (the fronts not listed fall back to the year tables above)
S.FighterByFront = {
	-- Pacific: the carriers' and the Cactus Air Force's Wildcats against the Model 21 Zeros
	Pacific      = { US = "F4F", Japan = "A6M2_21" },
	JGuadalcanal = { US = "F4F", Japan = "A6M2_21" },
	-- Buna: 5th Air Force P-40s; the Lae / Rabaul Zeros (Model 22/32)
	NewGuinea    = { US = "P40", Japan = "A6M3" },
	JBuna        = { US = "P40", Japan = "A6M3" },
	-- Saipan: TF 58's Hellcats against the Model 52s; Peleliu: VMF-114's Corsairs
	JSaipan      = { US = "F6F", Japan = "A6M5" },
	JPeleliu     = { US = "F4U", Japan = "A6M5" },
	-- the Philippines: FEAF P-38s from Tacloban and Mindoro; the Army's Ki-84 Hayate
	JLeyte       = { US = "P38", Japan = "Ki84" },
	JLuzon       = { US = "P38", Japan = "Ki84" },
	-- Iwo Jima and Okinawa: Marine and Navy Corsairs; Zeros and Hayate up from Kyushu
	JIwoJima     = { US = "F4U", Japan = "A6M5" },
	Okinawa      = { US = "F4U", Japan = "Ki84" },
	JShuri       = { US = "F4U", Japan = "Ki84" },
	-- the home islands: carrier Corsairs and Iwo's / Okinawa's P-51Ds; the Navy's J2M Raiden interceptors
	JKyushu      = { US = "F4U", Japan = "J2M" },
	JNagasaki    = { US = "P51", Japan = "J2M" },
	JHiroshima   = { US = "P51", Japan = "Ki84" },
	JTokyo       = { US = "P51", Japan = "Ki61" },   -- the 244th Sentai's Hien defended Tokyo
	-- France 1940: the Armee de l'Air's D.520s against the Bf 109 E
	Paris        = { Germany = "Bf109", France = "D520" },
	-- the East: I-16s in 1941, the La-5 at Stalingrad and Kursk, Yak-3s and Fw 190 D-9s at the end
	Moscow       = { USSR = "I16", Germany = "Bf109" },
	Leningrad    = { USSR = "I16", Germany = "Bf109" },
	Stalingrad   = { USSR = "La5", Germany = "Bf109" },
	Kursk        = { USSR = "La5", Germany = "Fw190" },
	Vienna       = { USSR = "Yak3", Germany = "Fw190D" },
	Berlin       = { USSR = "Yak3", Germany = "Fw190D" },
	-- the West: Tunisia's P-40s; the 9th Air Force's P-47s over Normandy and the Bulge; D-9s over the Ardennes
	Tunisia      = { US = "P40", Germany = "Bf109" },
	Normandy     = { US = "P47", Germany = "Fw190" },
	DDay         = { US = "P47", Germany = "Fw190" },
	Bulge        = { US = "P47", Germany = "Fw190D" },
	Bastogne     = { US = "P47", Germany = "Fw190D" },
	-- the British Army: the Air Component's Hurricanes over Arras; the Desert Air Force's Hurricanes and
	-- Spitfires against JG 27's Bf 109 Fs; Spitfires over Cassino; 2nd TAF's Spitfires on D-Day, Tempests over
	-- Caen, Arnhem and the Reichswald, against the Fw 190s and the D-9s
	UKArras      = { UK = "HurricaneII", Germany = "Bf109" },
	UKAlamein    = { UK = "SpitfireVb", Germany = "Bf109" },
	UKCassino    = { UK = "SpitfireVb", Germany = "Bf109" },
	UKGold       = { UK = "SpitfireVb", Germany = "Fw190" },
	UKCaen       = { UK = "TempestV", Germany = "Fw190" },
	UKArnhem     = { UK = "TempestV", Germany = "Fw190" },
	UKReichswald = { UK = "TempestV", Germany = "Fw190D" },
}
-- INTERCEPTORS: the type each air force kept for going up after bombers - fast-climbing, heavily armed,
-- flown at the raid rather than at the other fighters. (Only types that really did that job, in that year.)
--   US      P-38 Lightning (from 1942: long-range bomber hunter - Yamamoto's G4M over Bougainville)
--   Germany Bf 109 E (1940) -> Fw 190 A (1942: the Sturmbock bomber-destroyer) -> Me 262 (1944: JG 7)
--   USSR    MiG-3 (1941: the PVO's high-altitude interceptor over Moscow and Leningrad) -> Yak-9 (1942: the PVO
--           air-defence regiments)
--   Japan   Ki-43 (to 1942) -> Ki-61 Hien (1943: the Tokyo defenders) -> J2M Raiden (1944: the Navy's B-29 interceptor)
--           -> J7W1 Shinden (1946): the canard pusher built as the B-29 killer - first flown at Mushiroda in August
--           1945, mass production ordered at Kyushu Hikoki (Fukuoka) and Nakajima; with no atomic bombs and the war
--           going on into the invasion of the home islands, it's what the Navy would have sent up over Kyushu and Honshu
--   France  D.520
--   UK      Hurricane (the Battle of Britain's bomber-killer: most of the RAF's 1940 kills) -> Typhoon (1942-43:
--           built and first used to catch the low-level Fw 190 "tip-and-run" raiders) -> Tempest V (1944: the
--           top V-1 killer of the war) -> Gloster Meteor (the RAF's jet: V-1s from August 1944, the Continent 1945)
--   Germany (1944) the Me 163 Komet rocket interceptor of JG 400 against the B-17 streams; (1945) the Me 262
S.Interceptors = {
	UK      = { { 0, "HurricaneII" }, { 1942, "Typhoon" }, { 1944, "TempestV" }, { 1945, "Meteor" } },
	US      = { { 0, "P40" }, { 1942, "P38" } },
	-- (Dec 2026: no Me 163 - JG 400 only ever defended Leuna and Brandis, none of our fronts; the 1944 fronts get the
	-- Fw 190 A Sturm, 1945 the Me 262 of JG 7 / KG 51 / JV 44)
	Germany = { { 0, "Bf109" }, { 1942, "Fw190" }, { 1945, "Me262" } },
	USSR    = { { 0, "I16" }, { 1941, "MiG3" }, { 1942, "Yak9" } },
	Japan   = { { 0, "Ki43" }, { 1943, "Ki61" }, { 1944, "J2M" }, { 1946, "J7W1" } },
	France  = { { 0, "D520" } },
}
-- ...and by front: Kyushu (the Olympic landings, late 1945) is where the Shinden was built - the first ones off
-- Kyushu Hikoki's line at Fukuoka go straight up from there
-- HEAVY FIGHTERS: the twin-engined Zerstoerer and heavy fighters - long range, a nose full of cannon, but no
-- match for a single-seater in a turning fight
--   Germany Bf 110 (1940-43) -> Me 410 Hornisse (from 1943)    UK  Beaufighter (1941-42: the desert) -> Mosquito FB.VI (from 1943)
--   US      P-38 Lightning                                   Japan Ki-45 Toryu (1942) -> Ki-102 (1944)
--   USSR    Pe-3 (1941-42: the 95th IAP over Moscow)          France Potez 631 (1940)
-- (false: no heavy fighter that year - the Pe-3s were gone from the fighter regiments by 1943)
S.HeavyFighters = {
	-- (the day Zerstoerer were gone by autumn 1944: ZG 26 and ZG 76 went over to single-seaters, KG 51 to the Me 262)
	Germany = { { 0, "Bf110" }, { 1943, "Me410" }, { 1945, false } },
	UK      = { { 1941, "Beaufighter" }, { 1943, "Mosquito" } },
	US      = { { 0, "P38" } },
	USSR    = { { 0, "Pe3" }, { 1943, false } },
	France  = { { 0, "Potez63" } },
	-- (the Ki-102, repainted in IJAAF green with hinomaru in Dec 2026, flies from 1945)
	-- (the Ki-45 reached New Guinea in 1943; the Ki-102 first fought in 1945, over Okinawa and Japan)
	Japan   = { { 1943, "Ki45" }, { 1945, "Ki102" } },
}
-- ...and by front, where the theatre decides more than the year (false: no heavy fighters flew there)
S.HeavyByFront = {
	-- Kursk and Tunisia: the Bf 110 G of ZG 1 and III./ZG 26 (the Me 410 never served in either)
	Kursk = { Germany = "Bf110" }, Tunisia = { Germany = "Bf110" },
	-- Italy 1944: no Zerstoerer left; the RAF's heavy fighter there was the Beaufighter
	UKCassino = { Germany = false, UK = "Beaufighter" },
	-- Arnhem (Sept 1944) and the Ardennes: the Zerstoerer were gone
	UKArnhem = { Germany = false }, Bulge = { Germany = false }, Bastogne = { Germany = false },
	-- the Navy's and Marines' islands: carrier and Marine fighters only (no P-38s), the Japanese Navy's Zeros
	JSaipan = { US = false, Japan = false }, JPeleliu = { US = false, Japan = false }, JIwoJima = { US = false, Japan = false },
	Okinawa = { US = false }, JShuri = { US = false },
	-- Luzon (January 1945): the Ki-45s still there, the Ki-102 not yet
	JLuzon = { Japan = "Ki45" },
}
function S.HeavyFor(fac, year, front)
	local key = S.FighterFaction[fac] or fac
	local byFront = front and S.HeavyByFront[front]
	if byFront and byFront[key] ~= nil then return byFront[key] or nil end
	local set = S.HeavyFighters[key]
	if not set then return nil end
	local y = tonumber(year) or 1943
	local pick
	for _, t in set do if y >= t[1] then pick = t[2] end end
	return pick
end
-- (and Tokyo: the Army's 70th and 47th Sentai went up after the B-29s in the Ki-44 Shoki)
-- (Dec 2026: who really went up after the bombers on each front, where the year table is wrong for it)
-- the fronts of 1944 fought before the Me 262 did (it first went into action over Normandy at the very end of
-- August 1944, and never over Italy that year): no jets turn up with the German fighters there
S.NoJets = { DDay = true, UKGold = true, Normandy = true, UKCaen = true, UKCassino = true }
S.InterceptorByFront = {
	JKyushu = { Japan = "J7W1" }, JTokyo = { Japan = "Ki44" },
	-- Alamein: no Typhoons or Fw 190s ever reached the desert - Hurricanes and JG 27's Bf 109 Fs
	UKAlamein = { UK = "HurricaneII", Germany = "Bf109" },
	-- Stalingrad 1942: still the Bf 109 (the Fw 190 reached the East late in 1942, in the north)
	Stalingrad = { Germany = "Bf109" },
	-- Cassino: no Tempests in Italy - Spitfires; the Luftwaffe's Bf 109 Gs
	UKCassino = { UK = "SpitfireVb", Germany = "Bf109" },
	-- Guadalcanal 1942: the Navy's Zeros out of Rabaul (the Army's Ki-43s only came in 1943)
	Pacific = { Japan = "A6M2_21" }, JGuadalcanal = { Japan = "A6M2_21" },
	-- the island landings: carrier Hellcats and Marine Corsairs, no P-38s; the Navy's Zeros (no Raidens out there)
	JSaipan = { US = "F6F", Japan = "A6M5" }, JPeleliu = { US = "F4U", Japan = "A6M5" },
	-- Iwo Jima: the VII Fighter Command P-51Ds flew from the island from March 1945
	JIwoJima = { US = "P51", Japan = "A6M5" },
	-- Okinawa: the Navy's Hellcats; the Army's Ki-84s from Kyushu and Formosa (the Raiden hadn't the range)
	Okinawa = { US = "F6F", Japan = "Ki84" }, JShuri = { US = "F6F", Japan = "Ki84" },
	-- the Philippines: the Army's Ki-84 Hayate (no Raidens there)
	JLeyte = { Japan = "Ki84" }, JLuzon = { Japan = "Ki84" },
}
function S.InterceptorFor(fac, year, front)
	local key = S.FighterFaction[fac] or fac
	local byFront = front and S.InterceptorByFront[front]
	if byFront and byFront[key] then return byFront[key] end
	local set = S.Interceptors[key] or S.Interceptors.US
	local pick = set[1][2]
	local y = tonumber(year) or 1943
	for _, t in set do if y >= t[1] then pick = t[2] end end
	return pick
end
S.FighterFaction = { GermanyWinter = "Germany", GermanyDAK = "Germany", Hungary = "Germany", Italy = "Germany", Romania = "Germany",
	Finland = "Germany" }
-- ---------------- fighter armament ----------------
-- Each gun: calibre (mm), rate of fire (rounds/s), damage per round that hits, and how well its rounds hold a
-- line at dogfight range (low-velocity cannon scatter more). Class drives the look and sound of the burst.
S.Guns = {
	M1919   = { Cal = 7.62, Rof = 20, Dmg = 1.0, Acc = 1.0, Class = "mg",   Name = "M1919 7.62 mm" },
	Type97  = { Cal = 7.7,  Rof = 15, Dmg = 1.0, Acc = 1.0, Class = "mg",   Name = "Type 97 7.7 mm" },
	MG17    = { Cal = 7.92, Rof = 20, Dmg = 1.05,Acc = 1.0, Class = "mg",   Name = "MG 17 7.92 mm" },
	ShKAS   = { Cal = 7.62, Rof = 30, Dmg = 1.0, Acc = 1.0, Class = "mg",   Name = "ShKAS 7.62 mm" },
	MAC34   = { Cal = 7.5,  Rof = 20, Dmg = 0.95,Acc = 1.0, Class = "mg",   Name = "MAC 1934 7.5 mm" },
	M2      = { Cal = 12.7, Rof = 13, Dmg = 2.6, Acc = 1.0, Class = "hmg",  Name = "M2 Browning 12.7 mm" },
	Ho103   = { Cal = 12.7, Rof = 15, Dmg = 2.5, Acc = 0.95,Class = "hmg",  Name = "Ho-103 12.7 mm" },
	UBS     = { Cal = 12.7, Rof = 16, Dmg = 2.6, Acc = 1.0, Class = "hmg",  Name = "UBS 12.7 mm" },
	MG131   = { Cal = 13,   Rof = 15, Dmg = 2.8, Acc = 1.0, Class = "hmg",  Name = "MG 131 13 mm" },
	Type99_1= { Cal = 20,   Rof = 8.5,Dmg = 9,   Acc = 0.75,Class = "cannon",Name = "Type 99 Mk 1 20 mm" },
	Type99_2= { Cal = 20,   Rof = 8,  Dmg = 9,   Acc = 0.9, Class = "cannon",Name = "Type 99 Mk 2 20 mm" },
	Ho5     = { Cal = 20,   Rof = 14, Dmg = 8,   Acc = 0.9, Class = "cannon",Name = "Ho-5 20 mm" },
	MGFF    = { Cal = 20,   Rof = 9,  Dmg = 8,   Acc = 0.75,Class = "cannon",Name = "MG FF 20 mm" },
	MG151   = { Cal = 20,   Rof = 12, Dmg = 10,  Acc = 0.95,Class = "cannon",Name = "MG 151/20 20 mm" },
	HS404   = { Cal = 20,   Rof = 11, Dmg = 9,   Acc = 0.95,Class = "cannon",Name = "Hispano 20 mm" },
	ShVAK   = { Cal = 20,   Rof = 13, Dmg = 8,   Acc = 0.95,Class = "cannon",Name = "ShVAK 20 mm" },
	Type5_30= { Cal = 30,   Rof = 8.5,Dmg = 26,  Acc = 0.6, Class = "heavy", Name = "Type 5 30 mm" },
	Ho3     = { Cal = 20,   Rof = 7,  Dmg = 10,  Acc = 0.75,Class = "cannon",Name = "Ho-3 20 mm" },
	Ho203   = { Cal = 37,   Rof = 2,  Dmg = 45,  Acc = 0.45,Class = "heavy", Name = "Ho-203 37 mm" },
	Ho401   = { Cal = 57,   Rof = 1,  Dmg = 90,  Acc = 0.35,Class = "heavy", Name = "Ho-401 57 mm" },
	Browning303 = { Cal = 7.7, Rof = 19, Dmg = 1.0, Acc = 1.0, Class = "mg",  Name = "Browning .303 Mk II" },
	MK108   = { Cal = 30,   Rof = 10, Dmg = 28,  Acc = 0.55,Class = "heavy", Name = "MK 108 30 mm" },
}
-- What each fighter carried: guns { type, count, rounds per gun, where (Wing / Nose / Hub) }, and how much
-- punishment the airframe takes (HP): the armoured, self-sealing American and German types against the
-- unprotected Zeros and Hayabusa.
S.FighterArms = {
	P40    = { HP = 190, Guns = { { "M2", 6, 281, "Wing" } } },                                            -- P-40E
	P47    = { HP = 290, Guns = { { "M2", 8, 425, "Wing" } } },                                            -- P-47D
	P51    = { HP = 180, Guns = { { "M2", 6, 330, "Wing" } } },                                            -- P-51D
	F4F    = { HP = 200, Guns = { { "M2", 6, 240, "Wing" } } },                                            -- F4F-4
	F6F    = { HP = 250, Guns = { { "M2", 6, 400, "Wing" } } },                                            -- F6F-3/5
	F4U    = { HP = 240, Guns = { { "M2", 6, 390, "Wing" } } },                                            -- F4U-1D
	P38    = { HP = 230, Guns = { { "M2", 4, 500, "Nose" }, { "HS404", 1, 150, "Nose" } } },              -- P-38J/L
	A6M2   = { HP = 110, Guns = { { "Type97", 2, 500, "Nose" }, { "Type99_1", 2, 60, "Wing" } } },       -- Model 21
	A6M2_21= { HP = 110, Guns = { { "Type97", 2, 500, "Nose" }, { "Type99_1", 2, 60, "Wing" } } },
	A6M3   = { HP = 115, Guns = { { "Type97", 2, 500, "Nose" }, { "Type99_1", 2, 100, "Wing" } } },      -- Model 22/32
	A6M5   = { HP = 125, Guns = { { "Type97", 2, 500, "Nose" }, { "Type99_2", 2, 100, "Wing" } } },      -- Model 52
	Ki43   = { HP = 105, Guns = { { "Ho103", 2, 270, "Nose" } } },                                         -- Ki-43-II
	Ki61   = { HP = 155, Guns = { { "Ho103", 4, 250, "Nose" } } },                                         -- Ki-61-I Otsu: 2 cowl + 2 wing
	Ki84   = { HP = 175, Guns = { { "Ho103", 2, 350, "Nose" }, { "Ho5", 2, 150, "Wing" } } },            -- Ki-84-Ia
	J2M    = { HP = 185, Guns = { { "Type99_2", 4, 200, "Wing" } } },                                      -- J2M3
	J7W1   = { HP = 200, Guns = { { "Type5_30", 4, 60, "Nose" } } },                                       -- J7W1: four 30 mm in the nose
	Bf109  = { HP = 150, Guns = { { "MG17", 2, 500, "Nose" }, { "MG151", 1, 200, "Hub" } } },           -- Bf 109 F-4 (E-3 / G-6 by year, below)
	Fw190  = { HP = 210, Guns = { { "MG131", 2, 475, "Nose" }, { "MG151", 4, 200, "Wing" } } },         -- Fw 190 A-8
	Fw190D = { HP = 205, Guns = { { "MG131", 2, 475, "Nose" }, { "MG151", 2, 250, "Wing" } } },         -- Fw 190 D-9
	Me262  = { HP = 175, Guns = { { "MK108", 4, 90, "Nose" } } },                                         -- Me 262 A-1a
	Yak9   = { HP = 145, Guns = { { "ShVAK", 1, 120, "Hub" }, { "UBS", 1, 200, "Nose" } } },            -- Yak-9
	Yak3   = { HP = 135, Guns = { { "ShVAK", 1, 120, "Hub" }, { "UBS", 2, 250, "Nose" } } },            -- Yak-3
	La5    = { HP = 175, Guns = { { "ShVAK", 2, 170, "Nose" } } },                                        -- La-5FN
	I16    = { HP = 125, Guns = { { "ShKAS", 4, 650, "Wing" } } },                                        -- I-16 type 24
	D520   = { HP = 145, Guns = { { "HS404", 1, 60, "Hub" }, { "MAC34", 4, 675, "Wing" } } },           -- D.520: moteur-canon + 4 wing MGs
	SpitfireVb = { HP = 160, Guns = { { "HS404", 2, 60, "Wing" }, { "Browning303", 4, 350, "Wing" } } }, -- Spitfire Vb: B wing
	Typhoon = { HP = 240, Guns = { { "HS404", 4, 144, "Wing" } } },                                     -- Typhoon Ib
	TempestV = { HP = 230, Guns = { { "HS404", 4, 200, "Wing" } } },                                    -- Tempest V: 4 Hispano Mk V
	HurricaneII = { HP = 160, Guns = { { "Browning303", 12, 350, "Wing" } } },                         -- Hurricane Mk IIB/Trop: twelve .303s
	Meteor = { HP = 200, Guns = { { "HS404", 4, 180, "Nose" } } },                                      -- Meteor F.3
	Me163  = { HP = 120, Guns = { { "MK108", 2, 60, "Wing" } } },                                       -- Me 163 B-1a
	Mosquito = { HP = 210, Guns = { { "HS404", 4, 150, "Nose" }, { "Browning303", 4, 750, "Nose" } } },  -- Mosquito FB.VI
	Bf110  = { HP = 230, Guns = { { "MG151", 2, 350, "Nose" }, { "MG17", 4, 1000, "Nose" } } },         -- Bf 110 G-2: 2 MG 151/20 + 4 MG 17
	Me410  = { HP = 250, Guns = { { "MG151", 4, 350, "Nose" }, { "MG17", 2, 1000, "Nose" } } },         -- Me 410 A-1/U2
	Ki45   = { HP = 220, Guns = { { "Ho203", 1, 15, "Nose" }, { "Ho3", 1, 100, "Nose" } } },           -- Ki-45 Kai Hei
	Ki102  = { HP = 230, Guns = { { "Ho401", 1, 15, "Nose" }, { "Ho5", 2, 200, "Nose" } } },           -- Ki-102 Otsu
	MiG3   = { HP = 140, Guns = { { "UBS", 1, 300, "Nose" }, { "ShKAS", 2, 375, "Nose" } } },        -- MiG-3: 1 UBS + 2 ShKAS over the engine
	Pe3    = { HP = 220, Guns = { { "UBS", 2, 250, "Nose" }, { "ShKAS", 1, 750, "Nose" } } },        -- Pe-3: 2 UBS + 1 ShKAS in the nose
	Beaufighter = { HP = 250, Guns = { { "HS404", 4, 240, "Nose" }, { "Browning303", 6, 1000, "Wing" } } }, -- Beaufighter Mk IC
	Potez63 = { HP = 160, Guns = { { "HS404", 2, 60, "Nose" } } },                                  -- Potez 631 C3: 2 HS 404 in the gondola
	Ki44   = { HP = 165, Guns = { { "Ho103", 4, 250, "Nose" } } },                                     -- Ki-44-II Hei: 4 Ho-103
}
-- the Bf 109 changed most over the war: the E's wing MG FF, the F's single engine cannon, the G-6's 13 mm
S.FighterArmsByYear = {
	Bf109 = { { 0, { HP = 145, Guns = { { "MG17", 2, 1000, "Nose" }, { "MGFF", 2, 60, "Wing" } } } },       -- E-3 (1940)
	          { 1941, nil },                                                                                -- F-4
	          { 1943, { HP = 155, Guns = { { "MG131", 2, 300, "Nose" }, { "MG151", 1, 200, "Hub" } } } } },  -- G-6
	-- the Bf 110 C / E (1940-42): two 20 mm MG FF and four MG 17 in the nose; the G-2 from 1943 (above)
	Bf110 = { { 0, { HP = 220, Guns = { { "MGFF", 2, 180, "Nose" }, { "MG17", 4, 1000, "Nose" } } } }, { 1943, nil } },
}
function S.ArmsFor(kind, year)
	local base = S.FighterArms[kind] or S.FighterArms.P40
	local byYear = S.FighterArmsByYear[kind]
	if byYear then
		local y = tonumber(year) or 1943
		local pick = base
		for _, e in byYear do if y >= e[1] then pick = e[2] or base end end
		return pick
	end
	return base
end
-- a one-line description of the guns, for the HUD / messages
function S.ArmsText(kind, year)
	local a = S.ArmsFor(kind, year)
	local parts = {}
	for _, g in a.Guns do
		local G = S.Guns[g[1]]
		table.insert(parts, g[2] .. " x " .. (G and G.Name or g[1]))
	end
	return table.concat(parts, ", ")
end

function S.FighterFor(fac, year, front)
	local key = S.FighterFaction[fac] or fac
	local byFront = front and S.FighterByFront[front]
	if byFront and byFront[key] then return byFront[key] end
	local set = S.Fighters[key] or S.Fighters.US
	local pick = set[1][2]
	local y = tonumber(year) or 1943
	for _, t in set do if y >= t[1] then pick = t[2] end end
	return pick
end
function S.BomberFor(fac, year, kind)
	local key = S.BomberFaction[fac] or fac
	local byKind = S.BomberByKind[key]
	if byKind and kind and byKind[kind] then return byKind[kind] end
	local set = S.Bombers[key] or S.Bombers.US
	local pick = set[1][2]
	local y = tonumber(year) or 1944
	for _, t in set do if y >= t[1] then pick = t[2] end end
	return pick
end
-- The raid in numbers, shared by the server (when and where each bomb lands) and the client (the bombers you
-- see, and the bombs falling out of them): Planes fly abreast along `dir` at Alt, Speed studs/s; the line
-- starts Lead seconds after the call. Each bomb is released ahead of its target by the distance it carries
-- forward while it falls (the bomber's speed), so it lands on the strip.
S.CARPET = { Alt = 210, Speed = 62, Lead = 11, Planes = 5, Bombs = 12 }
-- the two raids: a light one (many 100 kg-class bombs, a dense carpet of small blasts) and a heavy one (a few
-- 500 kg / 1000 kg-class bombs: big blasts that bring buildings down). Scale = the bomb model's size.
S.CarpetKinds = {
	Light = { Bombs = 11, Radius = 7, Power = 2.4, Scale = 0.8 },
	Heavy = { Bombs = 6, Radius = 13, Power = 4.6, Scale = 1.75 },
	-- Project Z: one aircraft, a few enormous bombs
	Z     = { Bombs = 7, Radius = 21, Power = 7.0, Scale = 3.0, Planes = 1, Alt = 260, HP = 700 },
	-- the Tallboy: one Lancaster, one 5.4-tonne bomb
	Tallboy = { Bombs = 1, Radius = 24, Power = 8.0, Scale = 3.2, Planes = 1, Alt = 270, HP = 600 },
}
function S.CarpetPlanes(kind) local K = S.CarpetKinds[kind or "Light"]; return (K and K.Planes) or S.CARPET.Planes end
-- the formation is a chevron - a vee with its point toward the heading: the leader out in front, then pairs of
-- wingmen, each pair further back, further out and stepped up. The spacing is the aircraft's own wingspan, so a
-- formation of B-29s is twice as wide as one of Ju 88s - and so is the carpet it lays.
local function spanOf(planeName)
	local ok, AF = pcall(function() return script.Parent:FindFirstChild("Aircraft") end)
	local m = ok and AF and AF:FindFirstChild(planeName or "")
	if m then local _, s = m:GetBoundingBox(); return math.max(s.X, 12) end
	return 40
end
S.SpanOf = spanOf
-- (wingmen sit half a span out and most of a span back: stepped like that, the wings never meet)
local LAT, BACK, STEP = 0.5, 0.85, 5
local function slot(k, span)
	-- k = 1 the leader; 2 / 3 the first pair (left / right); 4 / 5 the second pair ...
	if k == 1 then return 0, 0, 0 end
	local rank = math.floor(k / 2)
	local side = (k % 2 == 0) and -1 or 1
	return side * rank * span * LAT, rank * span * BACK, rank * STEP
end
-- how wide the strip is that a formation of these bombers covers (for the aiming marker)
function S.CarpetWidth(planeName, kind)
	local span = spanOf(planeName)
	local outer = math.floor(S.CarpetPlanes(kind) / 2)
	return 2 * outer * span * LAT + span * 0.5
end
-- Every bomb falls from its own aircraft: it leaves the bomb bay right under the plane, keeps the plane's
-- forward speed while it falls, and so lands in that aircraft's own lane, straight under its track - the lanes
-- of the chevron side by side make the carpet. (Server and client share this, so the blasts are where you see
-- the bombs hit.)
function S.CarpetPlan(p, dir, len, seed, planeName, kind)
	local C = S.CARPET
	local K = S.CarpetKinds[kind or "Light"] or S.CarpetKinds.Light
	local rng = Random.new(seed or 1)
	local right = dir:Cross(Vector3.yAxis)
	local a = p - dir * len / 2
	local span = spanOf(planeName)
	local drops = {}
	local nPlanes = K.Planes or C.Planes
	local alt = K.Alt or C.Alt
	for k = 1, nPlanes do
		local side, back, up = slot(k, span)
		local fall = math.sqrt(2 * (alt + up) / S.BOMB_G)
		for i = 1, K.Bombs do
			local f = (i - 0.5 + rng:NextNumber(-0.25, 0.25)) / K.Bombs
			-- the bombs leave the bay in a short ripple, a few studs either side of the plane's centreline
			local tgt = a + dir * (f * len) + right * (side + rng:NextNumber(-0.12, 0.12) * span * (nPlanes == 1 and 0.25 or 1))
			-- (the plane passes overhead when its bombs land: wingmen further back drop a little later)
			local tImpact = C.Lead + (f * len + back) / C.Speed
			table.insert(drops, { Plane = k, Target = tgt, Impact = tImpact, Release = tImpact - fall, Fall = fall })
		end
	end
	table.sort(drops, function(x, y) return x.Impact < y.Impact end)
	local outer = math.floor(nPlanes / 2)
	return { Drops = drops, Fall = math.sqrt(2 * alt / S.BOMB_G), Start = a, Right = right, Span = span, Kind = kind or "Light",
		Planes = nPlanes, Alt = alt, HP = K.HP,
		Radius = K.Radius, Power = K.Power, Scale = K.Scale, Width = S.CarpetWidth(planeName, kind),
		Total = C.Lead + (len + outer * span * BACK) / C.Speed + 10 }
end
-- where bomber k is at time t
function S.CarpetPlane(plan, dir, k, t)
	local C = S.CARPET
	local side, back, up = slot(k, plan.Span or 40)
	-- (a slow, gentle station-keeping drift, so the vee breathes a little instead of being welded together)
	local drift = math.sin(t * 0.7 + k * 2.1) * 1.2
	return plan.Start + dir * (C.Speed * (t - C.Lead) - back + drift) + plan.Right * side + Vector3.yAxis * ((plan.Alt or C.Alt) + up + math.sin(t * 0.5 + k) * 0.8)
end
S.ROCKET_T = 0.5       -- rocket flight time
function S.AttackType(fac) return (S.Aircraft[fac] or S.Aircraft.US).Attack end
function S.AttackPlan(fac) return S.Attack[S.AttackType(fac)] or S.Attack.P47 end
function S.StrafeFrom(st, a, b, dir, frac)
	local tgt = a:Lerp(b, frac)
	return tgt - dir * (st.X0 - (st.X0 - st.X1) * frac) + Vector3.yAxis * (st.H1 + (st.H0 - st.H1) * (1 - frac) ^ st.Pow)
end
function S.RocketDelay(r) return 0.12 * r end
function S.RocketPoint(st, a, b, dir, r)
	-- (a salvo of six walks a little faster down the line than four)
	local n = math.max(st.Rockets or 4, 4)
	return a:Lerp(b, 0.06 + 0.32 * r / n) + dir:Cross(Vector3.yAxis) * ((r % 2 == 0) and 1.6 or -1.6)
end
-- Ground pound bombs: let go as the guns stop (the plane at StrafeFrom(1)); each lands st.Fall (+ its Delay)
-- later at the far end of the line, offset by its Land {along, across}
function S.PoundDrops(planeType, st, a, b, dir)
	local right = dir:Cross(Vector3.yAxis)
	local out = {}
	for _, s in S.BombsOf(planeType, "Pound") do
		local tgt = b - dir * 8 + dir * s.Land[1] + right * s.Land[2]
		table.insert(out, { Store = s, Target = tgt, Release = st.Approach + st.Fire, Fall = (st.Fall or 1.1) + (s.Delay or 0) })
	end
	return out
end
-- Dive bomb: where each store lands (aim point p, run heading dir)
function S.BombDrops(planeType, bp, p, dir)
	local g = S.BombGeom(bp)
	local right = dir:Cross(Vector3.yAxis)
	local out = {}
	local list = S.BombsOf(planeType, "Bomb")
	for _, s in list do
		table.insert(out, { Store = s, Target = p + dir * s.Land[1] + right * s.Land[2], Release = g.Release, Fall = g.Fall + (s.Delay or 0) })
	end
	return out
end
-- the dive, in numbers (x along the attack bearing from the target, y up). Release = seconds from the call
-- to bomb release; Fall = seconds from release to impact.
function S.BombGeom(bp)
	local th = math.rad(bp.Angle)
	local sgn = bp.Style == "Vertical" and -1 or 1
	local vx, vy = bp.Speed * math.cos(th) * sgn, bp.Speed * math.sin(th)
	local g = S.BOMB_G
	local fall = (-vy + math.sqrt(vy * vy + 2 * g * bp.Rel)) / g
	-- (the entry is a wide, gentle pull-through: an aeroplane can't snap from level flight into the dive)
	local diveTop = bp.H0 - (bp.Style == "Vertical" and 95 or 70)
	local diveLen = (diveTop - bp.Rel) / math.sin(th)
	-- Stuka pull-through: a constant-speed arc turning the heading through 180° - Angle (level, over the
	-- top of the vertical, into the dive), sized to drop from H0 to the top of the dive
	local sweep = math.pi - th
	local entryR = (bp.H0 - diveTop) / (1 - math.cos(sweep))
	local entryT = bp.Style == "Vertical" and entryR * sweep / ((110 + bp.Speed) / 2) or 2.4
	local diveT = diveLen / bp.Speed
	-- pull-out: a constant-speed arc from the dive angle to level, dropping from Rel to Bottom
	local pullR = (bp.Rel - bp.Bottom) / (1 - math.cos(th))
	return { Th = th, Sgn = sgn, Fall = fall, RelX = -vx * fall, DiveTop = diveTop, DiveLen = diveLen, DiveT = diveT,
		EntryT = entryT, EntryR = entryR, Sweep = sweep, PullR = pullR, PullT = pullR * th / bp.Speed,
		Release = bp.Approach + entryT + diveT }
end

-- ---------------- flight paths ----------------
-- The whole path of an attack aircraft, shared by the client (the plane you see) and the session server (where
-- the enemy's aircraft are, for the AA guns to shoot at). rng = Random.new(seed) so both make the same choices
-- (which side it rolls in from, which way it breaks).
local function herm(p0, v0, p1, v1, T, t)
	local s = t / T
	local s2, s3 = s * s, s * s * s
	return p0 * (2 * s3 - 3 * s2 + 1) + v0 * (T * (s3 - 2 * s2 + s)) + p1 * (-2 * s3 + 3 * s2) + v1 * (T * (s3 - s2))
end
-- a route of segments { T=, p0, v0, p1, v1 } (positions AND velocities match at every join, so it flies
-- smoothly) or { T=, fn = f(localT) }; returns f(t), total time
function S.Route(segs)
	local total = 0
	for _, sg in segs do total += sg.T end
	local function at(sg, t) return sg.fn and sg.fn(t) or herm(sg[1], sg[2], sg[3], sg[4], sg.T, t) end
	return function(t)
		if t < 0 then return at(segs[1], t) end
		for _, sg in segs do
			if t <= sg.T then return at(sg, t) end
			t -= sg.T
		end
		local sg = segs[#segs]
		if sg.fn then return sg.fn(sg.T + t) end
		return sg[3] + sg[4] * t
	end, total
end
-- the gun run (Strafe / Pound): roll-in, settle, firing pass, pull-off and climbing break.
-- Returns f(t), total, t1 (guns open), t2 (guns stop)
function S.StrafePath(st, p, dir, len, rng)
	rng = rng or Random.new()
	local up = Vector3.yAxis
	local right = dir:Cross(up)
	local a, b = p - dir * len / 2, p + dir * len / 2
	local function F(fr) return S.StrafeFrom(st, a, b, dir, fr) end
	local F0, F1 = F(0), F(1)
	local V0 = (F(0.02) - F0) / (0.02 * st.Fire)
	local V1 = (F1 - F(0.98)) / (0.02 * st.Fire)
	local side = rng:NextNumber() < 0.5 and 1 or -1     -- rolls in from this side
	local brk = rng:NextNumber() < 0.5 and 1 or -1      -- breaks away to this side
	-- the roll-in: descending at the dive angle, off to one side and heading in at 60° to the line, a hard
	-- banked turn (constant rate, ~70° of bank) brings it round onto the line; it rolls wings-level and
	-- settles for a moment, then opens fire
	local vh = Vector3.new(V0.X, 0, V0.Z).Magnitude
	local slope = -V0.Y / vh
	local PHI, R, SETTLE = math.rad(60), 70, 0.4
	local tArc = R * PHI / vh
	local tPre = math.max(0.1, st.Approach - SETTLE - tArc)
	local S1 = F0 - V0 * SETTLE
	local function arc(th) return S1 + right * side * R * (1 - math.cos(th)) - dir * R * math.sin(th) + up * (slope * R * th) end
	local A1 = arc(PHI)
	local h0v = (dir * math.cos(PHI) - right * side * math.sin(PHI)) * vh + up * V0.Y
	local P2 = F1 + dir * 115 + up * 55 + right * brk * 25
	local P2v = (dir * 0.8 + up * 0.55 + right * brk * 0.25).Unit * 125
	local P3 = P2 + dir * 170 + right * brk * 220 + up * 190
	local P3v = (dir * 0.35 + right * brk * 0.65 + up * 0.55).Unit * 135
	local f, total = S.Route({
		{ T = tPre, fn = function(t) return A1 - h0v * (tPre - t) end },
		{ T = tArc, fn = function(t) return arc(PHI * (1 - t / tArc)) end },
		{ T = SETTLE, fn = function(t) return S1 + V0 * t end },
		{ T = st.Fire, fn = function(t) return F(t / st.Fire) end },
		{ T = 1.0, F1, V1, P2, P2v },
		{ T = 2.4, P2, P2v, P3, P3v },
	})
	local t1 = tPre + tArc + SETTLE
	return f, total, t1, t1 + st.Fire
end
-- the Ju 87 G's cannon run: in from straight behind the line in a shallow dive, the firing pass, pull-off
-- returns f(t), total, T0 (guns open)
function S.CannonPath(st, p, dir, len, rng)
	rng = rng or Random.new()
	local up = Vector3.yAxis
	local right = dir:Cross(up)
	local a, b = p - dir * len / 2, p + dir * len / 2
	local function F(fr) return S.StrafeFrom(st, a, b, dir, fr) end
	local F0, F1 = F(0), F(1)
	local V0 = (F(0.02) - F0) / (0.02 * st.Fire)
	local V1 = (F1 - F(0.98)) / (0.02 * st.Fire)
	local brk = rng:NextNumber() < 0.5 and 1 or -1
	local T0 = st.Approach
	local A0 = F0 - V0 * T0 + up * 30
	local P2 = F1 + dir * 110 + up * 60 + right * brk * 30
	local P2v = (dir * 0.8 + up * 0.55 + right * brk * 0.25).Unit * 110
	local P3 = P2 + dir * 160 + right * brk * 200 + up * 170
	local P3v = (dir * 0.35 + right * brk * 0.65 + up * 0.55).Unit * 115
	local f, total = S.Route({
		{ T = T0, A0, V0 + up * -20, F0, V0 },
		{ T = st.Fire, fn = function(t) return F(t / st.Fire) end },
		{ T = 1.1, F1, V1, P2, P2v },
		{ T = 2.6, P2, P2v, P3, P3v },
	})
	return f, total, T0
end
-- the Kamikaze: in high along the run's heading, a wingover into a steep dive held all the way into the
-- target. Returns f(t), total (the moment it hits p)
function S.KamikazePath(st, p, dir, rng)
	rng = rng or Random.new()
	local up = Vector3.yAxis
	local right = dir:Cross(up)
	local th = math.rad(st.Angle or 48)
	local d = (dir * math.cos(th) - up * math.sin(th)).Unit       -- the dive line, ending in p
	local diveLen = (st.Alt - 40) / math.sin(th)
	local D0 = p - d * diveLen                                     -- top of the dive
	local Dv = d * st.Speed
	local diveT = diveLen / st.Speed
	local side = rng:NextNumber() < 0.5 and 1 or -1
	local T = st.Approach
	local A0 = D0 - dir * (100 * T) + right * side * (50 * T) + up * 45
	local f, total = S.Route({
		{ T = T, A0, (dir * 0.88 - right * side * 0.45).Unit * 110, D0, Dv },
		{ T = diveT, D0, Dv, p, Dv * 1.12 },
	})
	return f, total
end
-- the recon plane: a wide, slow orbit well above the rooftops over the zone's flag
function S.ReconPath(flag, dur)
	local R, alt, w = 85, 155, 0.19
	local entry = flag + Vector3.new(-320, alt + 40, 160)
	local function lerp(a, b, t) return a + (b - a) * t end
	local function bez(a, b, c, t) return lerp(lerp(a, b, t), lerp(b, c, t), t) end
	return function(t)
		if t < 6 then return bez(entry, flag + Vector3.new(-R * 2, alt, R), flag + Vector3.new(-R, alt, 0), t / 6) end
		local a = math.pi - (t - 6) * w
		local p = flag + Vector3.new(math.cos(a) * R, alt, math.sin(a) * R)
		if t > dur - 5 then p = p:Lerp(flag + Vector3.new(360, alt + 70, -240), (t - (dur - 5)) / 5) end
		return p
	end
end
-- the dive bomb (Support.Attack.*.Bomb): returns f(t), total, g (BombGeom)
function S.BombPath(bp, p, dir, rng)
	rng = rng or Random.new()
	local g = S.BombGeom(bp)
	local up = Vector3.yAxis
	local right = dir:Cross(up)
	local d = (dir * (math.cos(g.Th) * g.Sgn) - up * math.sin(g.Th)).Unit    -- the dive line
	local REL = p + dir * g.RelX + up * bp.Rel
	local D0 = REL - d * g.DiveLen
	local Dv = d * bp.Speed
	local hdir = dir * g.Sgn                  -- heading out of the pull-out
	local brk = rng:NextNumber() < 0.5 and 1 or -1
	local B = REL + (hdir * math.sin(g.Th) + up * (math.cos(g.Th) - 1)) * g.PullR
	local Bv = hdir * bp.Speed
	local function pull(t)
		local be = -g.Th + g.Th * t / g.PullT
		return REL + (hdir * (math.sin(be) + math.sin(g.Th)) + up * (math.cos(g.Th) - math.cos(be))) * g.PullR
	end
	local C = B + hdir * 260 + right * brk * 90 + up * 110
	local Cv = (hdir * 0.85 + up * 0.38 + right * brk * 0.25).Unit * 105
	local segs
	if bp.Style == "Vertical" then
		local r = g.EntryR
		local RI = D0 - (dir * math.sin(g.Sweep) - up * (1 - math.cos(g.Sweep))) * r
		segs = { { T = bp.Approach, RI - dir * 110 * bp.Approach, dir * 110, RI, dir * 110 },
			{ T = g.EntryT, fn = function(t)
				local ph = g.Sweep * t / g.EntryT
				return RI + (dir * math.sin(ph) - up * (1 - math.cos(ph))) * r
			end } }
	else
		local side = rng:NextNumber() < 0.5 and 1 or -1
		local T = bp.Approach + g.EntryT
		segs = { { T = T, D0 - dir * (95 * T) + right * side * (55 * T) + up * 40, (dir * 0.85 - right * side * 0.5).Unit * 115, D0, Dv } }
	end
	table.insert(segs, { T = g.DiveT, D0, Dv, REL, Dv })
	table.insert(segs, { T = g.PullT, fn = pull })
	table.insert(segs, { T = 3.2, B, Bv, C, Cv })
	local f, total = S.Route(segs)
	return f, total, g
end
-- ---------------- bombers' defensive guns ----------------
-- The flexible guns the bombers and two-seaters really carried, station by station. Each station:
--   Pos  where the gunner sits, as a fraction of the half-extents (x right, y up, z FORWARD)
--   Dir  the middle of his field of fire (same axes), Arc  how far off that he can swing (degrees, half-angle)
--   Gun  an S.Guns type, N  how many barrels on the mount
-- Hand-held and turret guns on a bouncing, buffeted aircraft were far less accurate than a fighter's fixed
-- guns: the gunners hosed a lot of rounds for few hits, but a box of bombers firing together was deadly.
S.Guns.MG15  = { Cal = 7.92, Rof = 17, Dmg = 1.0, Acc = 1.0, Class = "mg",  Name = "MG 15 7.92 mm" }
S.Guns.MG81  = { Cal = 7.92, Rof = 25, Dmg = 1.0, Acc = 1.0, Class = "mg",  Name = "MG 81 7.92 mm" }
S.Guns.UBT   = { Cal = 12.7, Rof = 16, Dmg = 2.6, Acc = 1.0, Class = "hmg", Name = "UBT 12.7 mm" }
S.Guns.Type92 = { Cal = 7.7, Rof = 10, Dmg = 1.0, Acc = 1.0, Class = "mg",  Name = "Type 92 7.7 mm" }
S.Guns.Type2_13 = { Cal = 13, Rof = 15, Dmg = 2.7, Acc = 1.0, Class = "hmg", Name = "Type 2 13 mm" }
local NOSE, TAIL = Vector3.new(0, 0, 1), Vector3.new(0, 0, -1)
local UP, DOWN = Vector3.new(0, 1, 0), Vector3.new(0, -1, -0.2)
local REAR_UP, REAR_DN = Vector3.new(0, 0.55, -1), Vector3.new(0, -0.55, -1)
local L, R = Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0)
local function st(name, gun, n, pos, dir, arc) return { Name = name, Gun = gun, N = n, Pos = pos, Dir = dir.Unit, Arc = arc } end
S.Defence = {
	-- B-17G: chin, cheeks, top, ball, waists, tail - 13 x .50
	B17 = { st("Chin", "M2", 2, Vector3.new(0, -0.35, 0.95), Vector3.new(0, -0.35, 1), 55),
		st("CheekL", "M2", 1, Vector3.new(-0.06, 0, 0.8), Vector3.new(-1, 0, 1), 40), st("CheekR", "M2", 1, Vector3.new(0.06, 0, 0.8), Vector3.new(1, 0, 1), 40),
		st("Top", "M2", 2, Vector3.new(0, 0.6, 0.5), UP, 88), st("Ball", "M2", 2, Vector3.new(0, -0.6, 0), DOWN, 85),
		st("WaistL", "M2", 1, Vector3.new(-0.07, 0.1, -0.35), L, 55), st("WaistR", "M2", 1, Vector3.new(0.07, 0.1, -0.35), R, 55),
		st("Tail", "M2", 2, Vector3.new(0, 0.1, -1), TAIL, 50) },
	-- B-25J: nose, top turret, waists, tail
	B25 = { st("Nose", "M2", 1, Vector3.new(0, 0, 1), NOSE, 40), st("Top", "M2", 2, Vector3.new(0, 0.6, 0.3), UP, 88),
		st("WaistL", "M2", 1, Vector3.new(-0.06, 0.1, -0.45), L, 50), st("WaistR", "M2", 1, Vector3.new(0.06, 0.1, -0.45), R, 50),
		st("Tail", "M2", 2, Vector3.new(0, 0.2, -1), TAIL, 45) },
	-- B-29: the remote-controlled turrets (sighted from the blisters) and the tail
	B29 = { st("UpperFwd", "M2", 4, Vector3.new(0, 0.7, 0.6), UP, 88), st("UpperAft", "M2", 2, Vector3.new(0, 0.7, -0.3), UP, 88),
		st("LowerFwd", "M2", 2, Vector3.new(0, -0.7, 0.5), Vector3.new(0, -1, 0.3), 85), st("LowerAft", "M2", 2, Vector3.new(0, -0.7, -0.4), DOWN, 85),
		st("Tail", "M2", 2, Vector3.new(0, 0.1, -1), TAIL, 45) },
	-- He 111 H: the nose gun, the dorsal and ventral (the "Bola") guns firing aft, the beam windows
	He111 = { st("Nose", "MGFF", 1, Vector3.new(0, 0, 1), NOSE, 35), st("Dorsal", "MG15", 1, Vector3.new(0, 0.7, -0.1), REAR_UP, 50),
		st("Ventral", "MG81", 2, Vector3.new(0, -0.7, -0.05), REAR_DN, 45),
		st("BeamL", "MG15", 1, Vector3.new(-0.06, 0, -0.2), L, 40), st("BeamR", "MG15", 1, Vector3.new(0.06, 0, -0.2), R, 40) },
	-- Ju 88 A-4: the windscreen gun, two firing aft from the canopy, the Bola under the nose
	Ju88 = { st("Nose", "MG81", 1, Vector3.new(0, 0.3, 0.85), NOSE, 30), st("Dorsal", "MG81", 2, Vector3.new(0, 0.6, 0.45), REAR_UP, 45),
		st("Ventral", "MG81", 2, Vector3.new(0, -0.6, 0.4), REAR_DN, 40) },
	-- Ju 87: the radio operator's twin MG 81Z
	Ju87 = { st("Rear", "MG81", 2, Vector3.new(0, 0.5, -0.05), REAR_UP, 50) },
	-- Il-2 (two-seat): the rear gunner's UBT
	IL2 = { st("Rear", "UBT", 1, Vector3.new(0, 0.5, -0.15), REAR_UP, 50) },
	-- Pe-8: ShKAS in the nose, ShVAK turrets on top and in the tail, UBTs in the inner nacelles
	Pe8 = { st("Nose", "ShKAS", 2, Vector3.new(0, 0, 1), NOSE, 45), st("Top", "ShVAK", 1, Vector3.new(0, 0.6, 0.2), UP, 88),
		st("Tail", "ShVAK", 1, Vector3.new(0, 0.1, -1), TAIL, 45),
		st("NacelleL", "UBT", 1, Vector3.new(-0.3, -0.2, -0.1), REAR_DN, 35), st("NacelleR", "UBT", 1, Vector3.new(0.3, -0.2, -0.1), REAR_DN, 35) },
	-- Pe-2: the navigator's dorsal gun and the ventral hatch gun
	Pe2 = { st("Dorsal", "UBT", 1, Vector3.new(0, 0.6, 0.1), REAR_UP, 50), st("Ventral", "UBT", 1, Vector3.new(0, -0.5, -0.2), REAR_DN, 40) },
	-- G4M: the tail stinger 20 mm and the 7.7s in the nose, dorsal blister and beam blisters
	G4M = { st("Nose", "Type92", 1, Vector3.new(0, 0, 1), NOSE, 40), st("Dorsal", "Type92", 1, Vector3.new(0, 0.6, 0.1), UP, 80),
		st("BeamL", "Type92", 1, Vector3.new(-0.06, 0.1, -0.4), L, 45), st("BeamR", "Type92", 1, Vector3.new(0.06, 0.1, -0.4), R, 45),
		st("Tail", "Type99_1", 1, Vector3.new(0, 0.1, -1), TAIL, 45) },
	G5N = { st("Nose", "Type92", 2, Vector3.new(0, 0, 1), NOSE, 40), st("Dorsal", "Type99_1", 1, Vector3.new(0, 0.6, 0.2), UP, 85),
		st("Ventral", "Type92", 1, Vector3.new(0, -0.6, 0), DOWN, 70), st("Tail", "Type99_1", 1, Vector3.new(0, 0.1, -1), TAIL, 45) },
	-- G8N: four 20 mm twin turrets and beam 13 mm
	G8N = { st("Nose", "Type99_2", 2, Vector3.new(0, 0, 1), NOSE, 50), st("Dorsal", "Type99_2", 2, Vector3.new(0, 0.6, 0.2), UP, 88),
		st("Ventral", "Type99_2", 2, Vector3.new(0, -0.6, 0), DOWN, 85), st("Tail", "Type99_2", 2, Vector3.new(0, 0.1, -1), TAIL, 45),
		st("BeamL", "Type2_13", 1, Vector3.new(-0.06, 0.1, -0.4), L, 45), st("BeamR", "Type2_13", 1, Vector3.new(0.06, 0.1, -0.4), R, 45) },
	-- G10N (the project): 20 mm turrets all round
	G10N = { st("Nose", "Type99_2", 2, Vector3.new(0, 0, 1), NOSE, 50), st("Dorsal", "Type99_2", 2, Vector3.new(0, 0.6, 0.3), UP, 88),
		st("Dorsal2", "Type99_2", 2, Vector3.new(0, 0.6, -0.3), UP, 88), st("Ventral", "Type99_2", 2, Vector3.new(0, -0.6, 0), DOWN, 85),
		st("Tail", "Type99_2", 2, Vector3.new(0, 0.1, -1), TAIL, 45) },
	-- H8K: 20 mm in the bow, dorsal turret, beam blisters and tail
	H8K = { st("Bow", "Type99_1", 1, Vector3.new(0, 0, 1), NOSE, 45), st("Dorsal", "Type99_1", 1, Vector3.new(0, 0.6, 0.2), UP, 88),
		st("BeamL", "Type99_1", 1, Vector3.new(-0.06, 0, -0.3), L, 45), st("BeamR", "Type99_1", 1, Vector3.new(0.06, 0, -0.3), R, 45),
		st("Tail", "Type99_1", 1, Vector3.new(0, 0.1, -1), TAIL, 45) },
	-- PBY: the bow turret, the waist blisters' .50s, the tunnel gun
	PBY = { st("Bow", "M1919", 2, Vector3.new(0, 0.1, 1), NOSE, 45), st("BlisterL", "M2", 1, Vector3.new(-0.08, 0.3, -0.3), L, 55),
		st("BlisterR", "M2", 1, Vector3.new(0.08, 0.3, -0.3), R, 55), st("Tunnel", "M1919", 1, Vector3.new(0, -0.5, -0.5), REAR_DN, 40) },
	Fi156 = { st("Rear", "MG15", 1, Vector3.new(0, 0.5, -0.1), REAR_UP, 45) },
	R10 = { st("Rear", "ShKAS", 1, Vector3.new(0, 0.5, -0.1), REAR_UP, 50) },
}
S.GUNNER_RANGE = 150
return S

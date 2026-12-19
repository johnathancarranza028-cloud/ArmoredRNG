--[[
	CraterShape - one crater shape and size table for everything (client mesh, server records and ride, map
	tools, later films). Road and crater remodel step 2 (Coder, 11 Dec 2026).
	Source: "07 Maps and World/Road and Crater Remodel Plan 2026-12-11", Historian check H2 (sizes) and H3 (soil).
	Scale: 1.36 studs per metre.

	CS.size(round, soil?, fuze?) -> { R, D, Lip, Spoil, W }
		round   number = HE calibre in mm, or a table { Cal = mm } / { Kg = bomb weight } plus optional
		        Fuze = "delay", AP = true (an armour-piercing slug: a small scar), Mortar = true
		soil    a CS.Soils key (default "Firm")
		fuze    "quick" (default, impact) or "delay"; overrides round.Fuze
		R       lip-crest radius, studs (the historian's "R (lip)")
		D       depth of the bowl below the old ground, studs
		Lip     height of the lip crest above the old ground, studs (0.25 x D: H2 says 0.2-0.3)
		Spoil   radius of the continuous thrown spoil, studs (2 R, H2)
		W       HE filling, kg (the number the sizes scale from)
	CS.profile(r) -> h        the mean radial shape: r = distance / R, h = height / D (bowl -1 at the centre, lip
	                          crest +LIP at r = 1, spoil out to r = SPOIL). The meshes wobble round it.
	CS.heightAt(dist, R, D) -> studs above (or below) the old ground at that distance from the centre
	CS.SoilFor(front, material) -> soil key     CS.PaletteFor(front, groundColor?) -> palette (see CS.Palettes)

	How the sizes are made (fitted to the Historian's H2 table, 11 Dec):
	- A crater scales with the cube root of its HE filling W (kg): R = 0.92 x W^(1/3) studs fits every H2 row
	  within its range (81 mm to 1,000 kg).
	- Depth: shells D = 0.60 R (quick fuze), bombs D = 0.75 R (they come down steeper and bury a little).
	- Shell filling: W = 0.8 x (calibre / 75)^3 kg (75 mm 0.8, 105 mm 2.2, 150 mm 6.4, 203 mm 15.6: H2's fill column).
	- Bomb filling: W = 0.48 x bomb weight (GP bombs were about half explosive: H2 50 kg ~25, 250 kg ~100-130,
	  500 kg ~200-250).
	- A delay fuze: R x 1.55, D x 2.3 (H2: a 15 cm shell, quick about 3.4 x 1.25 studs, delay 5.4 x 2.4).
	- Soil (H2/H3, period table C2: "for ordinary soil somewhat increased, for chalk somewhat lower"; snow wider
	  and shallower, frozen ground smaller, C1): multipliers in CS.Soils. All soil multipliers are ESTIMATES.
	Check (firm soil, quick): 75 mm R 0.85 D 0.51 | 105 mm R 1.20 D 0.72 | 150 mm R 1.71 D 1.03 |
	50 kg R 2.65 D 1.99 | 250 kg R 4.54 D 3.40 | 500 kg R 5.72 D 4.29 | 1000 kg R 7.21 D 5.41  (H2 ranges: 0.7-1.0 /
	0.4-0.7, 1.0-1.4 / 0.5-0.8, 1.5-2.0 / 1.0-1.5, 2.0-2.7 / 1.4-2.0, 4.1-6.1 / 2.7-4.1, 4.1-6.8 / 4.1-5.4, 6.8-8.8 / 5.4-6.8)
]]
local CS = {}
CS.STUDS_PER_M = 1.36
CS.LIP = 0.25          -- lip crest above the old ground, in D
CS.SPOIL = 2.0         -- continuous spoil out to 2 R
CS.BOWL_EDGE = 0.92    -- where the bowl wall meets the old ground level (before the lip is added), in R

-- the Historian's table (H2), kept here so tools and reviews read the same numbers (studs; tag as in H2)
CS.Table = {
	{ Round = "81/82 mm mortar", R = { 0.55, 0.8 }, D = { 0.3, 0.5 }, Tag = "ESTIMATE" },
	{ Round = "75-88 mm HE", R = { 0.7, 1.0 }, D = { 0.4, 0.7 }, Tag = "ESTIMATE" },
	{ Round = "105 mm HE", R = { 1.0, 1.4 }, D = { 0.5, 0.8 }, Tag = "partly SOURCED (CRREL SR 95-02)" },
	{ Round = "150/155 mm quick", R = { 1.5, 2.0 }, D = { 1.0, 1.5 }, Tag = "ESTIMATE" },
	{ Round = "150/155 mm delay", R = { 2.7, 2.7 }, D = { 2.4, 2.4 }, Tag = "SOURCED (GHQ 1918, 15 cm in clay)" },
	{ Round = "203 mm quick", R = { 2.0, 2.7 }, D = { 1.4, 2.0 }, Tag = "ESTIMATE" },
	{ Round = "50 kg bomb", R = { 2.0, 2.7 }, D = { 1.4, 2.0 }, Tag = "ESTIMATE" },
	{ Round = "250 kg bomb", R = { 4.1, 6.1 }, D = { 2.7, 4.1 }, Tag = "SECONDARY" },
	{ Round = "500 kg bomb", R = { 4.1, 6.8 }, D = { 4.1, 5.4 }, Tag = "SECONDARY" },
	{ Round = "1000 kg bomb", R = { 6.8, 8.8 }, D = { 5.4, 6.8 }, Tag = "ESTIMATE" },
}

-- soil: R and D multipliers (ESTIMATES from H2/H3 wording; the period table's baseline is clay = 1)
CS.Soils = {
	Firm      = { R = 1.00, D = 1.00 },   -- clay, firm field
	Loam      = { R = 1.05, D = 1.05 },   -- "ordinary soil: somewhat increased" (Normandy fields)
	Stony     = { R = 0.95, D = 0.90 },   -- loam over schist / sandstone
	Limestone = { R = 0.85, D = 0.80 },   -- "chalk: somewhat lower" (DDay's Bessin plateau, Caen plain)
	Sand      = { R = 1.15, D = 0.80 },
	Mud       = { R = 1.10, D = 0.85 },   -- wet ground slumps back in
	Snow      = { R = 1.25, D = 0.60 },   -- wider and shallower (CRREL C1)
	Frozen    = { R = 0.80, D = 0.75 },
	Paved     = { R = 0.80, D = 0.70 },   -- tarmac, setts, concrete: smaller hole, more chips
	Coral     = { R = 0.85, D = 0.80 },
	Ash       = { R = 1.20, D = 0.70 },   -- Iwo Jima: holes slump and fill
	-- snow lying on frozen ground (the winter fronts, map conversion 12 Dec 2026): the snow cover is blown wide (CRREL C1:
	-- 105 mm in snow R 1.15 m) but the bowl stays in the frozen ground under it (C1: 105 mm in frozen silt R 0.74 m,
	-- 0.37 m deep, about R x0.85 D x0.70 of our firm soil). ESTIMATE between the two
	FrozenSnow = { R = 1.10, D = 0.65 },
	-- Tarawa (Betio, Nov 1943): loose white coral sand over coral rock, the water table 5-7 ft down (Intelligence
	-- Bulletin, Mar 1944): wide smooth funnels, and no hole goes deeper than the water (DMax, ESTIMATE 1.8). Not Coral:
	-- that is Peleliu's hard limestone (Tarawa Front Audit 2026-12-12, section 3)
	CoralSand = { R = 1.15, D = 0.75, DMax = 1.8 },
}

local function fillOf(round)
	if type(round) == "number" then return 0.8 * (round / 75) ^ 3, false end
	-- (an explicit HE filling, kg: rockets, whose filling doesn't follow a gun shell's calibre rule)
	if round.W then return round.W, false end
	if round.Kg then return 0.48 * round.Kg, true end
	return 0.8 * ((round.Cal or 75) / 75) ^ 3, false
end

function CS.size(round, soil, fuze)
	round = round or 75
	local t = type(round) == "table" and round or {}
	fuze = fuze or t.Fuze or "quick"
	local W, bomb = fillOf(round)
	local R, D
	if t.AP then
		-- an armour-piercing slug digs a scar, not a crater (plan 2c: R about 0.5)
		local cal = t.Cal or 75
		R = math.clamp(0.25 + cal / 300, 0.35, 0.9); D = R * 0.35
	else
		R = 0.92 * W ^ (1 / 3)
		D = R * (bomb and 0.75 or 0.60)
		if t.Mortar then R *= 0.85; D *= 0.7 end
		if fuze == "delay" then R *= 1.55; D *= 2.3 end
	end
	local s = CS.Soils[soil or "Firm"] or CS.Soils.Firm
	R = math.max(0.35, R * s.R); D = math.max(0.12, D * s.D)
	local wet = s.DMax and D >= s.DMax or nil      -- (it reached the water table: standing water in the bottom)
	if wet then D = s.DMax end
	return { R = R, D = D, Lip = D * CS.LIP, Spoil = R * CS.SPOIL, W = W, Wet = wet }
end

local function smooth(a, b, x) local t = math.clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) end
CS.smooth = smooth
-- the mean radial profile: r in R, height in D
-- (crater look pass, VFX Artist, 11 Dec 2026: the lip's outer slope now dies away by RIM_OUT = 1.45 R, not 2 R.
--  The mesh's spoil ends in a ragged edge 1.45-2 R out, and past its edge the ground is flat; the old profile still
--  stood 0.06 D up at 1.5 R (0.1 D at 1.4 R), so a tank rode on a rim the player couldn't see there, and the mesh
--  squeezed the profile's run-out into its own reach to end flat - two different shapes. Now the mesh is drawn from
--  this profile unsqueezed, so both are one shape. The thin spray of soil beyond 1.45 R is colour only.
--  Bowl, depth and lip height (0.25 D at R) are unchanged; the outer slope is a smoothstep from the crest at R to
--  the old ground at 1.45 R: at most 0.83 D per R, 27 degrees on a shell crater, 32 on a bomb crater.)
CS.RIM_OUT = 1.45
function CS.profile(r, lip)
	lip = lip or CS.LIP
	local bowl = -(1 - smooth(0.04, CS.BOWL_EDGE, r))
	-- the lip: a steep inner face, then an outer slope of heaped spoil down to the old ground at RIM_OUT
	local rim = r < 1 and lip * math.exp(-((r - 1) / 0.2) ^ 2) or lip * (1 - smooth(1, CS.RIM_OUT, r))
	return bowl + rim
end
function CS.heightAt(dist, R, D) return CS.profile(dist / R) * D end

--[[ Palettes per front (vertex colours of the crater mesh). The VFX Artist tunes these. All colours ESTIMATE.
	Burnt  the blackened floor          Wall   the bowl walls (fresh-cut subsoil)
	Fresh  the heaped lip (fresh earth) Clod   lumps and chips on the lip (stone, turf, paving)
	Spoil  the thrown-out soil apron    Scorch blast-browned ground under the spoil
	Edge   the ground at the outer edge: nil = the map's own ground (its Battlefield slab), read on the client
	Snow   true: the apron is snow (Snow material; the dark fan reads on the white)
	Mat    the mesh's material by name (nil: Ground, or Snow). Water / WaterAt: a crater this deep holds water (CraterClient)
	Soil   the default CS.Soils key on this front's fields
	(crater look pass, VFX Artist, 11 Dec 2026; both optional)
	Dry    the thrown spoil where it has thinned and dried, at the apron's outer part (nil: Spoil a little lighter)
	Sub    the subsoil under the topsoil: shown only in deep craters (R >= CS.DEEP_R, bombs and big delay shells),
	       as a band in the bowl wall and as lumps on top of the lip (thrown out last, it lands on top). nil: none ]]
CS.DEEP_R = 2.4
local function c(r, g, b) return Color3.fromRGB(r, g, b) end
CS.Palettes = {
	-- Saint-Lo bocage: brown loam over grey-brown clay and schist, NO chalk (Historian H0 #3, H3)
	-- (Sub: the grey-brown clay under the loam, H3 [R5]; Dry: the loam dried pale. Colours ESTIMATE)
	Normandy = { Burnt = c(26, 22, 18), Wall = c(84, 70, 56), Fresh = c(112, 88, 62), Clod = c(104, 100, 92), Spoil = c(98, 78, 56), Scorch = c(60, 58, 40), Dry = c(132, 112, 86), Sub = c(118, 106, 90), Soil = "Loam" },
	-- the Bessin plateau / Caen plain: pale cream limestone rubble under brown loam (H3)
	-- (Dry: the loam dried pale on the thin spoil; Sub: the cream limestone a big burst throws up. Map conversion, 13 Dec 2026)
	DDay = { Burnt = c(34, 30, 26), Wall = c(150, 138, 112), Fresh = c(176, 166, 138), Clod = c(198, 190, 168), Spoil = c(140, 124, 96), Scorch = c(78, 74, 56), Dry = c(184, 174, 150), Sub = c(206, 198, 176), Soil = "Limestone", Mat = "Sand" },   -- (Mat: the Ground texture turned the chalk olive-grey, 13 Dec 2026)
	-- chernozem, near black (H3): moist and clumpy at the lip (Clod darker than Fresh: wet lumps), drying to grey-brown
	-- dust as the spoil thins (Dry). Sub: the paler carbonate loam under the dark humus horizons. A typical Kursk
	-- chernozem (a pit 10 km south of Kursk) is humus horizons over a carbonate horizon on loess-like loam, described
	-- to 170 cm (Gerasimova et al. 2016, Eurasian Soil Science, doi 10.1134/S1064229316100033), so field-gun holes
	-- (0.4-0.8 m) stay in the black and only bomb craters (2-3 m) cut into the paler loam. Colours ESTIMATE; the
	-- humus depth is SECONDARY (abstract and search summary only).
	Kursk = { Burnt = c(16, 14, 12), Wall = c(48, 42, 36), Fresh = c(58, 50, 42), Clod = c(36, 31, 27), Spoil = c(64, 56, 47), Scorch = c(40, 37, 31), Dry = c(108, 98, 84), Sub = c(150, 128, 96), Soil = "Loam" },
	-- dark earth thrown on snow (H3, CRREL)
	-- (map conversion, Coder, 12 Dec 2026) SnowSoil: the soil a crater on snow digs (CS.SoilFor): FrozenSnow, the snow
	-- cover on frozen ground (Moscow, December 1941; the Ardennes froze hard from 23 December 1944, Historian H1 [R6b]).
	-- Dry: thin spoil on snow is grey, dirty snow, not dried earth. Sub: the frozen subsoil a bomb throws up.
	-- SnowCut: the snow layer cut through at the top of the bowl wall, a white band over the earth (the bowl itself
	-- is earth: never a white disc)
	Moscow = { Burnt = c(22, 18, 16), Wall = c(64, 52, 42), Fresh = c(78, 64, 50), Clod = c(90, 84, 76), Spoil = c(70, 58, 46), Scorch = c(120, 116, 112), Dry = c(150, 144, 138), Sub = c(112, 92, 70), Snow = true, SnowCut = true, Soil = "FrozenSnow", SnowSoil = "FrozenSnow" },
	-- the Ardennes: stony brown soil with grey slate chips (H3)
	Bastogne = { Burnt = c(22, 18, 16), Wall = c(70, 58, 46), Fresh = c(84, 70, 54), Clod = c(96, 98, 104), Spoil = c(74, 62, 48), Scorch = c(124, 120, 116), Dry = c(152, 148, 144), Sub = c(104, 100, 96), Snow = true, SnowCut = true, Soil = "FrozenSnow", SnowSoil = "FrozenSnow" },
	-- Stalingrad, autumn 1942: a shattered industrial city on the steppe's loess and clay. The spoil is earth mixed with
	-- brick, plaster and soot (H3: "paving chips, brick and plaster dust"): brick-red chips on the lip, a pale
	-- plaster-and-loess dust as it thins, a sooty scorch; Sub: the yellow loess a bomb throws up. Colours ESTIMATE
	Stalingrad = { Burnt = c(20, 17, 15), Wall = c(96, 80, 62), Fresh = c(112, 94, 74), Clod = c(132, 78, 60), Spoil = c(106, 92, 76), Scorch = c(52, 48, 44), Dry = c(158, 146, 128), Sub = c(160, 136, 100), Soil = "Firm" },
	-- (map conversion, Coder, 13 Dec 2026: the city fronts. H3: "paving chips, brick and plaster dust, sand/fill under
	--  setts", ESTIMATE; colours ESTIMATE)
	-- Leningrad, September 1941 (not winter: the snow-white ground parts are the winter stand-in map, and a crater on
	-- them digs unfrozen city fill, SnowSoil Firm, no snow band): grey setts and granite chips, brick, grey Neva-delta
	-- clay and sand under them (Sub)
	Leningrad = { Burnt = c(22, 19, 17), Wall = c(88, 80, 70), Fresh = c(104, 94, 82), Clod = c(118, 104, 96), Spoil = c(100, 92, 82), Scorch = c(50, 47, 44), Dry = c(150, 144, 134), Sub = c(132, 124, 108), Soil = "Firm", SnowSoil = "Firm" },
	-- Berlin, April 1945: brick-red chips and pale plaster dust over the glacial sand the city stands on (Sub; the sand
	-- is UNSOURCED in H3)
	Berlin = { Burnt = c(20, 17, 15), Wall = c(100, 86, 70), Fresh = c(118, 102, 82), Clod = c(136, 84, 64), Spoil = c(112, 100, 86), Scorch = c(50, 46, 42), Dry = c(162, 152, 136), Sub = c(178, 156, 112), Soil = "Firm" },
	-- Paris, June 1940: grey setts over the pale Lutetian limestone and its fill (Soil Limestone; the limestone under
	-- Paris is SECONDARY, general geology)
	Paris = { Burnt = c(26, 23, 20), Wall = c(132, 122, 106), Fresh = c(152, 142, 124), Clod = c(116, 110, 104), Spoil = c(140, 130, 112), Scorch = c(64, 60, 54), Dry = c(180, 174, 160), Sub = c(194, 184, 158), Soil = "Limestone" },
	-- Lake Velence, March 1945: dark mud (H3 [R8]); Dry: a dried mud crust on the thin spoil, Sub: the grey clay under it
	Vienna = { Burnt = c(20, 18, 15), Wall = c(58, 48, 38), Fresh = c(70, 58, 44), Clod = c(80, 70, 58), Spoil = c(62, 52, 40), Scorch = c(56, 52, 40), Dry = c(98, 88, 72), Sub = c(92, 86, 78), Soil = "Mud" },
	-- Tunisia, February 1943 (Kasserine): ochre-grey stony soil, dark when wet; rain, fog and mud (H1, H3 [R7]). The
	-- bowl and fresh spoil wet and dark, the thin spoil dried to ochre dust (Dry), grey stones in the lip (Clod), the grey
	-- marl under it (Sub). Soil Mud, and the map's sand digs as wet ground too (map conversion, 13 Dec 2026; was Stony). NOTE: UK Alamein (October 1942, dust) is
	-- fought on this map too and gets the same palette. Colours ESTIMATE
	Tunisia = { Burnt = c(30, 25, 20), Wall = c(96, 82, 64), Fresh = c(112, 96, 74), Clod = c(150, 142, 124), Spoil = c(118, 100, 76), Scorch = c(80, 72, 56), Dry = c(176, 158, 124), Sub = c(140, 128, 108), Soil = "Mud", MatSoil = { Sand = "Mud" } },
	-- (map conversion batch 4, 13 Dec 2026: Dry, Sub; the black sand beaches dig as ash too, MatSoil. Iwo Jima: "soft black
	--  volcanic ash" (Wikipedia, Battle of Iwo Jima; H3 [R22]); Peleliu: white-grey coral limestone rubble, almost no soil
	--  (H3 [R21]), the mesh in Sand like Tarawa's; Saipan: red-brown earth over coral, coral chips (H3 [R11]))
	JIwoJima = { Burnt = c(14, 13, 13), Wall = c(34, 32, 32), Fresh = c(44, 42, 42), Clod = c(58, 54, 52), Spoil = c(40, 38, 38), Scorch = c(46, 44, 42), Dry = c(72, 68, 64), Sub = c(58, 50, 46), Soil = "Ash",
		MatSoil = { Sand = "Ash", Mud = "Ash" } },
	JPeleliu = { Burnt = c(40, 36, 32), Wall = c(176, 172, 160), Fresh = c(200, 196, 184), Clod = c(220, 216, 204), Spoil = c(184, 180, 168), Scorch = c(120, 114, 100), Dry = c(222, 218, 206), Sub = c(196, 192, 180), Soil = "Coral",
		Mat = "Sand" },
	JSaipan = { Burnt = c(30, 22, 18), Wall = c(112, 66, 46), Fresh = c(132, 80, 56), Clod = c(196, 188, 168), Spoil = c(120, 74, 52), Scorch = c(76, 60, 44), Dry = c(160, 112, 82), Sub = c(206, 198, 178), Soil = "Firm" },
	-- (batch 5, 13 Dec 2026: Kyushu's Dry and Sub, the pale shirasu pumice-flow deposit that covers over half of southern
	--  Kyushu (SECONDARY: Wikipedia, Shirasu-Daichi); Tokyo's Dry, the ash of the 1945 fire raids on the thin spoil, and Sub,
	--  the deeper loam. Colours ESTIMATE)
	JKyushu = { Burnt = c(34, 32, 30), Wall = c(168, 164, 152), Fresh = c(186, 182, 170), Clod = c(196, 192, 180), Spoil = c(170, 164, 150), Scorch = c(90, 86, 72), Dry = c(204, 198, 184), Sub = c(214, 210, 198), Soil = "Sand" },
	JTokyo = { Burnt = c(26, 20, 16), Wall = c(110, 72, 44), Fresh = c(128, 86, 54), Clod = c(130, 90, 72), Spoil = c(116, 78, 50), Scorch = c(70, 58, 44), Dry = c(122, 116, 108), Sub = c(140, 86, 50), Soil = "Firm" },
	-- anything not listed: the step-0 look, from the map's ground (soil a dark loam)
	Default = { Burnt = c(20, 16, 13), Wall = c(66, 54, 42), Fresh = c(86, 70, 52), Clod = c(96, 90, 80), Spoil = c(78, 62, 46), Scorch = c(56, 52, 42), Soil = "Firm" },
}
-- the Bulge: the Bastogne look; its roads are Mud parts, frozen hard from 23 December 1944 (H1 [R6b]), so they dig
-- like the frozen fields (owner, 13 Dec 2026: winter craters stay shallow)
CS.Palettes.Bulge = table.clone(CS.Palettes.Bastogne)
CS.Palettes.Bulge.MatSoil = { Mud = "FrozenSnow" }
-- Okinawa: clay and sandy loam with coral and limestone chips (Clod), blue clay on low ground (Sub), dense dust when
-- dry (Dry) (H3 [R16, R16b]; Dry and Sub added 13 Dec 2026). Colours ESTIMATE
CS.Palettes.Okinawa = { Burnt = c(26, 22, 18), Wall = c(102, 88, 66), Fresh = c(122, 106, 80), Clod = c(190, 184, 166), Spoil = c(110, 94, 70), Scorch = c(66, 60, 44), Dry = c(168, 156, 130), Sub = c(112, 120, 118), Soil = "Firm" }
-- New Guinea, Buna, Nov 1942 - Jan 1943 (batch 4, 13 Dec 2026; was a Vienna alias): black swamp muck over grey clay
-- (H3 [R15]); "the water table... shallow at about 3 feet" and "rain turned the tracks to mud" (SECONDARY: Wikipedia,
-- Battle of Buna-Gona), so a crater deeper than 0.9 holds brown water (CraterClient). Colours ESTIMATE. JBuna uses this map
CS.Palettes.NewGuinea = { Burnt = c(14, 12, 10), Wall = c(40, 34, 26), Fresh = c(50, 42, 32), Clod = c(64, 58, 40), Spoil = c(46, 38, 28), Scorch = c(40, 36, 28), Dry = c(84, 74, 56), Sub = c(88, 84, 74), Soil = "Mud",
	Water = c(58, 54, 38), WaterAt = 0.9 }
-- UK El Alamein, October 1942, fought on the Tunisia map (its own key: Destruction.FrontKey; batch 4, 13 Dec 2026):
-- "a rocky limestone bed with a thin covering of sand" (SECONDARY: Warfare History Network, Rommel's failed gamble),
-- dry and dusty: buff sand, pale limestone chips and subsoil, shallower holes (Stony). Colours ESTIMATE
CS.Palettes.UKAlamein = { Burnt = c(44, 38, 30), Wall = c(176, 154, 118), Fresh = c(198, 176, 136), Clod = c(206, 200, 186), Spoil = c(190, 168, 128), Scorch = c(112, 98, 76), Dry = c(218, 200, 162), Sub = c(214, 208, 192), Soil = "Stony",
	MatSoil = { Sand = "Stony", Mud = "Stony" }, Mat = "Sand" }
-- Leyte Valley, October 1944 (batch 5, 13 Dec 2026; was a Vienna alias): flooded rice paddies, "Rarely is the water level
-- more than a few inches below the surface", and "thirty-five inches in forty days" of rain (CMH, Cannon, Leyte: The Return
-- to the Philippines). Wet grey-brown paddy clay, green paddy-turf lumps on the lip (Clod), grey gley clay under it (Sub);
-- a crater from 0.6 deep holds muddy water (CraterClient). Colours and WaterAt ESTIMATE
CS.Palettes.JLeyte = { Burnt = c(18, 16, 13), Wall = c(62, 54, 42), Fresh = c(74, 64, 48), Clod = c(70, 78, 46), Spoil = c(66, 56, 42), Scorch = c(52, 50, 38), Dry = c(110, 100, 80), Sub = c(96, 94, 88), Soil = "Mud",
	Water = c(78, 72, 52), WaterAt = 0.6 }
-- Manila, early 1945 (JLuzon; batch 5): grey-brown city fill with pale chips of the volcanic tuff ("adobe") the old city is
-- built of (SECONDARY: Wikipedia, Intramuros) and of stucco (Clod), the yellowish tuff under it (Sub). Colours ESTIMATE
CS.Palettes.JLuzon = { Burnt = c(24, 21, 18), Wall = c(92, 80, 64), Fresh = c(108, 96, 78), Clod = c(178, 166, 132), Spoil = c(104, 94, 80), Scorch = c(54, 50, 44), Dry = c(150, 142, 126), Sub = c(164, 150, 116), Soil = "Firm" }
-- Nagasaki (batch 5): brown hillside earth with grey roof-tile (kawara) chips (Clod), a weathered red-brown volcanic clay
-- under it (Sub). Colours and the clay ESTIMATE
CS.Palettes.JNagasaki = { Burnt = c(22, 19, 16), Wall = c(96, 78, 58), Fresh = c(112, 92, 68), Clod = c(70, 72, 76), Spoil = c(104, 88, 68), Scorch = c(52, 48, 42), Dry = c(148, 136, 118), Sub = c(150, 112, 78), Soil = "Firm" }
-- Hiroshima (batch 5): the Ota delta, whose top layers are sand "of granitic origin" (SECONDARY: ICG2022 abstract 345 on
-- the Hiroshima Delta): pale grey-buff granite sand (Sub), grey roof-tile chips (Clod). Colours ESTIMATE
CS.Palettes.JHiroshima = { Burnt = c(26, 23, 20), Wall = c(128, 116, 96), Fresh = c(146, 134, 112), Clod = c(70, 72, 76), Spoil = c(138, 126, 106), Scorch = c(62, 58, 50), Dry = c(176, 168, 150), Sub = c(184, 174, 150), Soil = "Sand" }
-- the Pacific map is Tarawa (Betio, 20-23 Nov 1943; owner's call, 13 Dec 2026; it was Guadalcanal's volcanic mud):
-- white coral sand, "as white as snow" (Alexander, Across the Reef), so the bowls are pale, the burn a grey powder
-- mark, not black, and the subsoil a greyer coral grit (Sub). Its sand and mud dig as coral sand too (MatSoil); the
-- concrete runway is Paved. Water: a crater that reaches CoralSand's depth cap holds seawater (CraterClient).
-- Colours ESTIMATE (Tarawa Front Audit 2026-12-12, section 3). JGuadalcanal uses this map, so it shows these too
CS.Palettes.Pacific = { Burnt = c(70, 66, 60), Wall = c(206, 200, 184), Fresh = c(228, 224, 208), Clod = c(196, 190, 174), Spoil = c(220, 214, 196), Scorch = c(128, 122, 108), Dry = c(238, 234, 222), Sub = c(176, 168, 150), Soil = "CoralSand",
	MatSoil = { Sand = "CoralSand", Mud = "CoralSand" }, Mat = "Sand", Water = c(70, 100, 92), WaterAt = 1.8 }

local PAVED = { [Enum.Material.Cobblestone] = true, [Enum.Material.Pavement] = true, [Enum.Material.Asphalt] = true,
	[Enum.Material.Concrete] = true, [Enum.Material.Brick] = true, [Enum.Material.Slate] = true }
-- the soil under a burst: the material it hit first, then the front's own fields
function CS.SoilFor(front, material)
	if material then
		-- (a palette's MatSoil can say what a material digs like on that front: the Bulge's mud roads froze, 13 Dec 2026)
		local fp = CS.Palettes[front or ""]
		if fp and fp.MatSoil and fp.MatSoil[material.Name] then return fp.MatSoil[material.Name] end
		if PAVED[material] then return "Paved" end
		if material == Enum.Material.Snow or material == Enum.Material.Glacier then
			local p = CS.Palettes[front or ""]
			return p and p.SnowSoil or "Snow"
		end
		if material == Enum.Material.Ice then return "Frozen" end
		if material == Enum.Material.Sand then return "Sand" end
		if material == Enum.Material.Mud then return "Mud" end
		if material == Enum.Material.Rock or material == Enum.Material.Basalt then return "Stony" end
	end
	local p = CS.Palettes[front or ""] or CS.Palettes.Default
	return p.Soil or "Firm"
end
function CS.PaletteFor(front)
	return CS.Palettes[front or ""] or CS.Palettes.Default, (CS.Palettes[front or ""] and front) or "Default"
end
return CS

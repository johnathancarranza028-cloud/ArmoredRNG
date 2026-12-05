-- AreaDefs: the campaign, in order. Each area lives in workspace.Areas.<Id> at its own Origin (stored in
-- ServerStorage.AreaStore while inactive); only the active area is garrisoned and fought over. Clearing an
-- area opens its exit gate; going through the gate moves you and the platoon to the next area's staging camp.
--   Player / Enemy : faction ids (see Factions below)
--   Platoon        : the issued tank (TankCatalog id) for each of the six platoon slots on this front
--                    (slots you've unlocked in the Garage can hold your own tanks instead)
--   Armour         : enemy vehicles defending the area (TankCatalog ids), era-accurate
local A = {}
A.Order = { "Pacific", "Leningrad", "Paris", "Moscow", "Stalingrad", "Tunisia", "Kursk", "DDay", "Normandy", "Bastogne", "Bulge", "Vienna", "Berlin", "NewGuinea", "Okinawa" }
local function six(a, b, c, d, e, f) return { a, b or a, c or a, d or a, e or a, f or a } end
A.Areas = {
	Pacific    = { Name = "THE PACIFIC FRONT", Sub = "Area 1 · Tutorial · Guadalcanal", Year = "1942", Player = "US", Enemy = "Japan", Theme = "Beach", Tutorial = true,
		Platoon = six("M2A4", "LVT", "M3Stuart", "LVT", "M2A4", "M3Stuart"), Armour = { "HaGo", "KeNi", "HoNi" } },
	Leningrad  = { Name = "LENINGRAD", Sub = "Area 2 · The Siege Begins", Year = "1941", Player = "USSR", Enemy = "Germany", Theme = "City",
		Platoon = six("T26"), Armour = { "PzII", "PzIIIE", "PzIV", "StuG", "PzIIIE", "Pak38", "Pak38", "Bison" }, FreeTank = "T26" },
	Paris      = { Name = "PARIS", Sub = "Area 3", Year = "1940", Player = "Germany", Enemy = "France", Theme = "City",
		Platoon = six("PzIIIE"), Armour = { "H39", "S35", "FT17", "CharB1", "S35", "CharB1", "R35", "R35" }, FreeTank = "PzIIC",
		-- the last stand under the Eiffel Tower: the strongest point on the map, held by its own armour
		Hardpoint = { Zone = 20, Armour = { "CharB1", "CharB1", "S35", "H39" } } },
	Moscow     = { Name = "MOSCOW", Sub = "Area 4", Year = "1941", Player = "USSR", Enemy = "GermanyWinter", Theme = "Snow",
		Platoon = six("T26"), Armour = { "PzII", "PzIIIE", "PzIIIE", "PzIV", "PzIIIE", "Pak38", "Pak38", "Bison" } },
	Stalingrad = { Name = "STALINGRAD", Sub = "Area 5", Year = "1942", Player = "Germany", Enemy = "USSR", Theme = "Ruins",
		Platoon = six("PzIIIL"), Armour = { "T60", "T34", "T34_1942", "T34_1942", "KV1Z", "MatildaII", "Valentine", "ZiS3", "ZiS3", "BM13" } },
	Tunisia    = { Name = "TUNISIA", Sub = "Area 6", Year = "1943", Player = "US", Enemy = "GermanyDAK", Theme = "Desert",
		Platoon = six("M4S"), Armour = { "PzIIIJ1", "PzIVF2", "Tiger", "PzIIIM", "Pak40", "Pak38", "Wespe", "Flak88" },
		-- two Tiger Is patrol the back road between Feriana, Hadjeb el Aioun and the exit gate
		Roamers = { Armour = { "Tiger", "Tiger" }, Zones = { 20, 21 }, Gate = "ExitGate", GateOffset = 40, Radius = 20 } },
	Kursk      = { Name = "KURSK", Sub = "Area 7", Year = "1943", Player = "USSR", Enemy = "Germany", Theme = "Steppe",
		Platoon = six("T26"), Armour = { "PzIIIM", "StuGG", "PzIVG", "Tiger", "PzIVG", "Pak40", "Pak40", "Marder3", "Marder3", "Wespe", "StuH42", "Panther", "Nashorn" },
		-- the Ferdinands of schwere Panzerjaeger-Regiment 656 hold the last line
		Hardpoint = { Zone = 10, Armour = { "Ferdinand", "Ferdinand" } } },
	DDay       = { Name = "D-DAY", Sub = "Area 8 · Omaha Beach", Year = "1944", Player = "US", Enemy = "Germany", Theme = "Beach",
		Platoon = six("M4S"), Armour = { "StuGG", "PzIVH", "PzIVH", "Pak40", "Pak40", "Pak38", "Wespe" } },
	Normandy   = { Name = "NORMANDY", Sub = "Area 9 · The Bocage", Year = "1944", Player = "US", Enemy = "Germany", Theme = "Bocage",
		Platoon = six("M4S"), Armour = { "StuGG", "PzIVH", "TigerE", "PzIVH", "Pak40", "Pak40", "PW42", "StuH42", "Panther", "Panther", "JgPzIV", "Flak88" } },
	Bastogne   = { Name = "BASTOGNE", Sub = "Area 10 · The Siege", Year = "1944", Player = "US", Enemy = "GermanyWinter", Theme = "SnowTown",
		Platoon = six("M4S"), Armour = { "PzIVH", "StuGG", "PzIVH", "StuGG", "Pak40", "Pak40", "StuH42" } },
	Bulge      = { Name = "BATTLE OF THE BULGE", Sub = "Area 11 · The Ardennes", Year = "1944", Player = "US", Enemy = "GermanyWinter", Theme = "Forest",
		Platoon = six("M4S"), Armour = { "StuGG", "PzIVH", "Panther", "PzIVH", "Pak40", "Pak40", "PW42", "Wespe", "Panther", "JgPzIV", "Puma" },
		-- schwere Panzer-Abteilung 506 and a Jagdtiger at the St. Vith road
		Hardpoint = { Zone = 10, Armour = { "TigerII", "Jagdtiger", "Jagdpanther" } } },
	-- Operation Spring Awakening (Fruehlingserwachen), 6-15 March 1945: the 6th SS Panzer Army and its Hungarian allies
	-- strike between Lake Velence and Lake Balaton for the Danube - the last German offensive, ahead of the defence of Vienna
	Vienna     = { Name = "VIENNA (1945)", Sub = "Area 12 · Operation Spring Awakening", Year = "1945", Player = "Germany", Enemy = "USSR", Theme = "Steppe",
		Platoon = six("PzIVH"), Armour = { "T3485", "T3485", "SU76M", "KV85", "ZiS3", "ZiS3", "SU76M", "T34_1943", "BM13", "T3485" },
		Hardpoint = { Zone = 10, Armour = { "IS2", "ISU152" } },
		-- the FRIENDLY ADVANCE event: Hungarian armour of the 2nd Armoured Division with German support
		AdvanceTanks = { "ZrinyiII", "ZrinyiII", "TuranII", "TuranII", "TuranII", "PzIVH", "Hetzer", "StuGG" }, AdvanceCount = 3,
		Origin = Vector3.new(7200, 0, 0) },
	-- the last push: the 1st Belorussian Front fights street by street to the Reichstag, April 1945
	Berlin     = { Name = "BERLIN", Sub = "Area 13 · The Reichstag", Year = "1945", Player = "USSR", Enemy = "Germany", Theme = "Ruins",
		Platoon = six("T34"), Armour = { "PzIVH", "StuGG", "Panther", "PzIVH", "StuGG", "Pak40", "Pak40", "Marder3", "PW42" },
		-- the last defenders of the Reichstag
		Hardpoint = { Zone = 10, Armour = { "TigerII", "Jagdpanther", "Sturmtiger" } },
		Origin = Vector3.new(6000, 0, 0) },
	-- Buna-Gona, November 1942 - January 1943: the Allied assault on the Japanese beachheads on the north coast of
	-- Papua - coconut plantations, two airstrips, tidal swamps and creeks, kunai grass, and coconut-log bunkers
	-- the Stuarts had to knock out one by one. The Owen Stanley Range stands behind the Allied lines.
	NewGuinea  = { Name = "NEW GUINEA", Sub = "Area 14 · Buna-Gona", Year = "1942", Player = "US", Enemy = "Japan", Theme = "Beach",
		Platoon = six("M3Stuart"), Armour = { "HaGo", "HaGo", "Type1AT", "Type1AT", "Type89", "ChiHa", "KeNi", "HaGo", "Type1AT", "HoNi" },
		Origin = Vector3.new(8400, 0, 0) },
	-- the last battle: the US Tenth Army against the Shuri Line, April-June 1945
	Okinawa    = { Name = "OKINAWA", Sub = "Area 15 · The Shuri Line", Year = "1945", Player = "US", Enemy = "Japan", Theme = "Beach",
		Platoon = six("M4S"), Armour = { "ChiHa", "ChiHa", "HaGo", "ChiHa", "Type1AT", "Type1AT", "HoNi", "HaGo", "KeNi", "Type89" },
		Origin = Vector3.new(6600, 0, 0) },
}
-- nation info (fallback tank template, display name, flag colour)
A.Factions = {
	US      = { Tank = "M4S_Small", Short = "M4", Name = "United States", Flag = Color3.fromRGB(70, 110, 170) },
	USSR    = { Tank = "T26_Small", Short = "T-26", Name = "Soviet Union", Flag = Color3.fromRGB(176, 42, 36) },
	Germany = { Tank = "PzIIIE_Small", Short = "Pz.III", Name = "Germany", Flag = Color3.fromRGB(60, 60, 60) },
	Japan   = { Tank = "ChiHa_Small", Short = "Chi-Ha", Name = "Imperial Japanese Army", Flag = Color3.fromRGB(196, 40, 44) },
	UK      = { Tank = "MatildaUK_Small", Short = "Matilda", Name = "British Army", Flag = Color3.fromRGB(1, 33, 105) },
	France  = { Name = "French Army" },
}
-- enemy faction id -> nation (GermanyWinter / GermanyDAK are uniforms of the German army)
A.Nation = { GermanyWinter = "Germany", GermanyDAK = "Germany" }
for i, id in A.Order do
	local a = A.Areas[id]
	a.Id = id; a.Index = i
	a.Next = A.Order[i + 1]
	-- Leningrad keeps the original origin; the others are laid out 600 studs apart along +X
	a.Origin = a.Origin or Vector3.new((i - 2) * 600, 0, 0)
end
-- ---------------- sub-campaigns ----------------
-- Side campaigns a commander can take on any time from rebirth 1, and leave and come back to whenever he likes.
-- They're fought on maps that already exist (Map = the area whose map, zones and camp they use), with the sides
-- turned round. Finishing one pays its Reward for good.
--   THE RISING SUN: the Imperial Japanese Army against the Americans - the October 1942 offensive on Henderson
--   Field (Guadalcanal), the Buna-Gona beachhead and the push inland (New Guinea, 1942), and the 32nd Army's
--   counteroffensive at the Shuri Line (Okinawa, 4-5 May 1945).
A.Sub = {
	Japan = { Name = "THE RISING SUN", Short = "Japan", Player = "Japan", Rebirths = 1,
		Order = { "JGuadalcanal", "JBuna", "JSaipan", "JPeleliu", "JLeyte", "JLuzon", "JIwoJima", "JShuri", "JKyushu", "JNagasaki", "JHiroshima", "JTokyo" },
		Blurb = "Fight the Pacific war as the Imperial Japanese Army, from Guadalcanal and New Guinea through Saipan, the Philippines, Iwo Jima and Okinawa - and then the invasion of Japan that never came: Operation Downfall, as if the atomic bombs had never been dropped, from the beaches of Kyushu to Tokyo.",
		Reward = { StartSupplies = 1000, Luck = true },
		RewardText = "+1,000 starting Supplies on every rebirth, and a permanent LUCK BOOST (Rare and rarer tanks weigh double in every crate)" },
}
A.Areas.JGuadalcanal = { Name = "HENDERSON FIELD", Sub = "The Rising Sun 1 · Guadalcanal, October 1942", Year = "1942", Player = "Japan", Enemy = "US",
	Theme = "Beach", Map = "Pacific", SubCampaign = "Japan", FreeTank = "HaGo",
	Platoon = six("HaGo"), Armour = { "M2A4", "M3Stuart", "M2A4", "M3Stuart", "M3GMC", "LVT", "M3Stuart", "M2A4" } }
A.Areas.JBuna = { Name = "BUNA-GONA", Sub = "The Rising Sun 2 · New Guinea, 1942", Year = "1942", Player = "Japan", Enemy = "US",
	Theme = "Beach", Map = "NewGuinea", SubCampaign = "Japan",
	Platoon = six("ChiHa"), Armour = { "M3Stuart", "M3Stuart", "M3Lee", "M3Stuart", "M3GMC", "M2A4", "M3Lee", "M3Stuart", "M4A1" } }
A.Areas.JShuri = { Name = "THE SHURI COUNTEROFFENSIVE", Sub = "The Rising Sun 3 · Okinawa, May 1945", Year = "1945", Player = "Japan", Enemy = "US",
	Theme = "Beach", Map = "Okinawa", SubCampaign = "Japan",
	Platoon = six("ChiHa"), Armour = { "M4S", "M4A1", "M4S", "M4A3_76W", "LVT", "M10", "M7", "M4S", "M18", "M4A2" } }
-- the fronts with a map of their own (no Map field: the front IS the map, built at Origin). Each one is built
-- in turn; until its map exists (Squads.Maps.<id>), the campaign steps over it (A.NextFor)
local function front(id, n, name, sub, year, origin, armour, extra)
	local a = { Name = name, Sub = "The Rising Sun " .. n .. " · " .. sub, Year = year, Player = "Japan", Enemy = "US", Theme = "Beach",
		SubCampaign = "Japan", Origin = origin, Platoon = six(year >= "1944" and "ChiHe" or "ChiHa"), Armour = armour }
	for k, v in extra or {} do a[k] = v end
	A.Areas[id] = a
end
front("JSaipan", 3, "THE NIGHT ATTACK ON SAIPAN", "Saipan, June 1944", "1944", Vector3.new(9000, 0, 0),
	{ "M4A2", "M4A2", "M3Stuart", "LVT", "M3GMC", "M4A2", "LVT", "M4A2" })
front("JPeleliu", 4, "PELELIU AIRFIELD", "Peleliu, September 1944", "1944", Vector3.new(9600, 0, 0),
	{ "M4A2", "M4A2", "LVT", "LVT", "M4A2", "M3GMC", "M4A2" })
front("JLeyte", 5, "LEYTE", "The Philippines, October 1944", "1944", Vector3.new(10200, 0, 0),
	{ "M4A1", "M4S", "M4A1", "M10", "M7", "M3Stuart", "LVT", "M4S" }, { Theme = "Jungle" })
front("JLuzon", 6, "SAN MANUEL AND MANILA", "Luzon, the Philippines, January 1945", "1945", Vector3.new(10800, 0, 0),
	{ "M4S", "M4A3_76W", "M4A1", "M10", "M7", "M4S", "M18", "M4A3_76W" }, { Theme = "City" })
front("JIwoJima", 7, "IWO JIMA", "Iwo Jima, February 1945", "1945", Vector3.new(11400, 0, 0),
	{ "M4S", "M4A2", "M4S", "LVT", "M4S", "M4A2", "LVT" }, { Theme = "Ash" })
front("JKyushu", 9, "OPERATION OLYMPIC", "Kyushu, November 1945 (what if)", "1945", Vector3.new(12000, 0, 0),
	{ "M4A3E8", "M4A3_76W", "M26", "M4A3E8", "M18", "M36", "M24", "M4A3E8" })
front("JNagasaki", 10, "NAGASAKI", "Kyushu, December 1945 (what if)", "1945", Vector3.new(12600, 0, 0),
	{ "M4A3E8", "M26", "M4A3_76W", "M36", "M24", "M4A3E8", "M7" }, { Theme = "City" })
-- Hiroshima: Easy Eights across the approaches with a Jumbo leading at the first point; Pershings and one
-- Super Pershing hold the city itself (the main battlefield)
front("JHiroshima", 11, "HIROSHIMA", "Honshu, January 1946 (what if)", "1946", Vector3.new(13200, 0, 0),
	{ "M4A3E8", "M4A3E8", "M4A3E8", "M4A3_76W", "M4A3E8" },
	{ Theme = "City", FrontArmour = { "Jumbo" }, MainArmour = { "M26", "M26", "T26E4", "M26" } })
-- Tokyo: Chaffees, Hellcats and Jacksons everywhere; Pershings in the city, one Super Pershing at Haneda and one
-- across at Edogawa
front("JTokyo", 12, "OPERATION CORONET", "The Kanto Plain and Tokyo, March 1946 (what if)", "1946", Vector3.new(13800, 0, 0),
	{ "M24", "M18", "M36", "M24", "M18", "M36", "M24", "M36" },
	{ Theme = "City", MainArmour = { "M26", { "T26E4", 20 }, "M26", "M26", { "T26E4", 21 }, "M26" } })
-- ---------------- THE BRITISH ARMY ----------------
-- Britain's war on land, on maps that already exist: the Arras counter-attack (21 May 1940, the Matildas that
-- shook Rommel), Second El Alamein (October 1942), Monte Cassino (May 1944), Gold Beach (6 June 1944),
-- Operation Goodwood at Caen (July 1944), the drive for Arnhem (September 1944) and Operation Veritable in the
-- Reichswald (February 1945)
A.Sub.UK = { Name = "THE BRITISH ARMY", Short = "Britain", Player = "UK", Rebirths = 1,
	Order = { "UKArras", "UKAlamein", "UKCassino", "UKGold", "UKCaen", "UKArnhem", "UKReichswald" },
	Blurb = "Fight Britain's war on land: the Matildas' counter-attack at Arras in 1940, the desert at El Alamein, the ruins of Monte Cassino, Gold Beach on D-Day, the tank battles round Caen, the road to Arnhem and the Reichswald forest on the way to the Rhine - from the Matilda to the Comet.",
	Reward = { Manpower = 50, Regen = 1.2, Bonds = 200 },
	RewardText = "+50 starting and maximum Manpower, Manpower comes back 20% faster, and 200 War Bonds" }
local function uk(id, n, name, sub, year, map, theme, enemy, platoon, armour, extra)
	local a = { Name = name, Sub = "The British Army " .. n .. " · " .. sub, Year = year, Player = "UK", Enemy = enemy, Theme = theme,
		Map = map, SubCampaign = "UK", Platoon = six(platoon), Armour = armour }
	for k, v in extra or {} do a[k] = v end
	A.Areas[id] = a
end
-- Arras: 7th Panzer's Panzer 38(t)s, IIs and IVs - and the 88s Rommel turned on the Matildas
uk("UKArras", 1, "ARRAS", "The counter-attack, 21 May 1940", "1940", "Paris", "City", "Germany", "MatildaUK",
	{ "Pz38t", "PzII", "Pz38t", "PzIVC", "Sdkfz222", "Flak88", "PzI", "Pz38t", "Flak88" }, { FreeTank = "MatildaUK" })
-- El Alamein: the Afrika Korps' Panzer IIIs and IVs dug in behind the minefields, the 5 cm Pak 38s and the 88s
uk("UKAlamein", 2, "EL ALAMEIN", "The Western Desert, October 1942", "1942", "Tunisia", "Desert", "GermanyDAK", "ValentineUK",
	{ "PzIIIJ1", "PzIIIL", "PzIVF2", "PzIIIJ1", "Pak38", "Pak38", "Flak88", "PzII", "Marder3H" })
-- Monte Cassino: the Gustav Line - StuGs and Panzer IVs in the rubble, Pak 40s, Nebelwerfers
uk("UKCassino", 3, "MONTE CASSINO", "The Gustav Line, Italy, May 1944", "1944", "Stalingrad", "Ruins", "Germany", "ShermanUK",
	{ "StuGG", "PzIVH", "StuGG", "Pak40", "Pak40", "PW42", "Marder3H", "StuH42", "PzIVH" })
-- Gold Beach: the 716th Division's bunkers and Pak 40s, 21st Panzer's IVs coming up
uk("UKGold", 4, "GOLD BEACH", "D-Day, 6 June 1944", "1944", "DDay", "Beach", "Germany", "ShermanUK",
	{ "StuGG", "PzIVH", "PzIVH", "Pak40", "Pak40", "Pak38", "Wespe" })
-- Goodwood: the Tigers (and the first King Tigers) of s.Pz.Abt. 503, Panthers, the 88s of Bourguebus Ridge
uk("UKCaen", 5, "OPERATION GOODWOOD", "Caen, July 1944", "1944", "Normandy", "Bocage", "Germany", "Cromwell",
	{ "PzIVH", "TigerE", "Panther", "PzIVH", "Pak40", "Flak88", "StuGG", "JgPzIV", "Panther", "TigerII" })
-- Arnhem: II SS Panzer Corps - StuGs, Panzer IVs, the King Tigers of s.Pz.Abt. 506 on the road to the bridge
uk("UKArnhem", 6, "ARNHEM", "Market Garden, September 1944", "1944", "Leningrad", "City", "Germany", "Cromwell",
	{ "StuGG", "PzIVH", "StuGG", "Pak40", "Puma", "PW42", "PzIVH", "TigerII" })
-- the Reichswald: Jagdpanthers, Hetzers and Panthers in the mud and the pines on the way to the Rhine
uk("UKReichswald", 7, "THE REICHSWALD", "Operation Veritable, February 1945", "1945", "Bulge", "Forest", "Germany", "ChurchillVII",
	{ "PzIVH", "Jagdpanther", "Hetzer", "PantherG", "Pak40", "Pak40", "StuGG", "JgPzIV", "PW42" })
-- (the fronts fought on an existing map keep their numbers in the new order)
A.Areas.JShuri.Sub = "The Rising Sun 8 · Okinawa, May 1945"
for _, sub in A.Sub do
	for i, id in sub.Order do
		local a = A.Areas[id]
		local m = A.Areas[a.Map]
		a.Id = id; a.Index = i
		a.Next = sub.Order[i + 1]
		if a.Map then a.Origin = m and m.Origin end
	end
end
-- the map an area is fought on (a sub-campaign front uses another area's map)
-- THE TEST RANGE (Studio only): a front of its own on a private copy of the Guadalcanal map, fought as Japan in
-- 1945 so every Japanese tank and support is on hand. Reached only through the Studio sandbox (workspace
-- attribute TestSandbox = true): a throwaway profile, nothing loaded from or saved to the real one.
A.Areas.TestRange = { Name = "TEST RANGE", Sub = "Studio sandbox · nothing here is saved", Year = "1945", Player = "Japan", Enemy = "US",
	Theme = "Beach", Map = "Pacific", Test = true, FreeTank = "ChiNu",
	Platoon = { "ChiNu", "ChiTo", "ChiRi", "OI", "KaMi", "ChiHe" },
	Armour = { "M4A1", "M4S", "M3Stuart", "M10", "M4A1", "M3Stuart" } }
A.Areas.TestRange.Id = "TestRange"
A.Areas.TestRange.Origin = A.Areas.Pacific and A.Areas.Pacific.Origin
function A.MapOf(id)
	local a = id and A.Areas[id]
	return (a and a.Map) or id
end
function A.SubOf(id)
	local a = id and A.Areas[id]
	return a and a.SubCampaign and A.Sub[a.SubCampaign], a and a.SubCampaign
end
-- the Korean War (1950-53): opens after Okinawa for commanders with Rebirths >= 5. Its areas go in Korea.Order
-- (and in A.Areas, with Next chaining between them) once they're built.
A.Korea = { Order = {}, Rebirths = 5 }
-- the Vietnam War (1965-73): after Korea, for commanders with Rebirths >= 10 (areas go in Vietnam.Order when built)
A.Vietnam = { Order = {}, Rebirths = 10 }
function A.Get(id) return A.Areas[id] end
-- ---- the campaign by rebirths ----
-- Each later war adds itself to the campaign: from rebirth 5 the war only ends after Korea, from rebirth 10 after
-- Vietnam (while a war's fronts aren't built yet, the campaign ends where the last built one does). And each
-- rebirth starts the commander one front further along: rebirth 1 at Leningrad, 2 at Paris, 3 at Moscow ...
-- running on into Korea / Vietnam once those are part of his war, never past its last front.
function A.Campaign(rebirths)
	local n = tonumber(rebirths) or 0
	local list = {}
	for i = 2, #A.Order do table.insert(list, A.Order[i]) end      -- (the WW2 fronts after the tutorial)
	if n >= A.Korea.Rebirths then for _, id in A.Korea.Order do table.insert(list, id) end end
	if n >= A.Vietnam.Rebirths then for _, id in A.Vietnam.Order do table.insert(list, id) end end
	return list
end
function A.CampaignEnd(rebirths)
	local list = A.Campaign(rebirths)
	return list[#list]
end
-- returns the front and its index in A.Order (nil for a Korea / Vietnam front)
function A.StartArea(rebirths)
	local n = tonumber(rebirths) or 0
	local list = A.Campaign(n)
	local id = list[math.clamp(n, 1, #list)]
	return id, table.find(A.Order, id)
end
-- the front after this one for this commander: the next WW2 front; after Okinawa, Korea (rebirth 5+); after
-- Korea, Vietnam (rebirth 10+)
-- whether a front's map has been built yet
function A.Built(id)
	local maps = script.Parent:FindFirstChild("Maps")
	return maps ~= nil and maps:FindFirstChild(A.MapOf(id)) ~= nil
end
function A.NextFor(id, rebirths)
	local d = A.Areas[id]
	-- (a sub-campaign steps over the fronts whose maps aren't built yet)
	if d and d.SubCampaign then
		local nx = d.Next
		while nx and not A.Built(nx) do nx = A.Areas[nx] and A.Areas[nx].Next end
		return nx
	end
	if d and d.Next then return d.Next end
	local n = tonumber(rebirths) or 0
	if id == A.Order[#A.Order] and #A.Korea.Order > 0 and n >= A.Korea.Rebirths then return A.Korea.Order[1] end
	if #A.Korea.Order > 0 and id == A.Korea.Order[#A.Korea.Order] and #A.Vietnam.Order > 0 and n >= A.Vietnam.Rebirths then return A.Vietnam.Order[1] end
	return nil
end
function A.Active()
	local f = workspace:FindFirstChild("Areas")
	return f and f:GetAttribute("Active") or "Pacific"
end
return A

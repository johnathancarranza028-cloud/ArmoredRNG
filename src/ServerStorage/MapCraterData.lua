--[[
	MapCraterData - the map's own shell and bomb craters, per front (road and crater remodel step 6, Coder, 11 Dec 2026).
	Laid by SessionKit.MapCraters when a session arrives on the front, as ordinary crater records (Destruction.D.Crater
	with Map = true): the same mesh, bowl, crawl, infantry cover and hull-down as a battle crater.
	Each entry: { x, z, round, yawDegrees? }. round is a code from ROUNDS. The yaw is the shell's line (the spoil is
	thrown along it); when it is left out the round's side gives it: German fire travels north (+Z), Soviet south.
	Placing rules (checked with the placement checker before each entry went in): never in camp, never on a hold spot
	or a zone flag (2 R + 5 clear), clear of buildings, wrecks, trenches, sandbags, trees, poles and the Kursk balka
	boxes, not over flat dressing (track marks, wheat, scorch), no 250 kg bomb on a road (no road block, so never the
	last route), and no two craters' aprons overlapping.
	Sizes: Squads.CraterShape from the round (Historian H2), soil from CraterShape.SoilFor.
]]
local M = {}

-- round codes: the CraterShape round, which side fired it (the shell's line), and what it is
M.ROUNDS = {
	M81 = { Round = { Cal = 81, Mortar = true }, Side = "German" },   -- 8 cm Granatwerfer 34
	L105 = { Round = { Cal = 105 }, Side = "German" },               -- 10.5 cm leFH 18
	S150 = { Round = { Cal = 150 }, Side = "German" },               -- 15 cm sFH 18
	SC50 = { Round = { Kg = 50 }, Side = "German" },                 -- SC 50 bomb (Ju 87)
	SC250 = { Round = { Kg = 250 }, Side = "German" },               -- SC 250 bomb (Ju 87)
	Z76 = { Round = { Cal = 76 }, Side = "Soviet" },                 -- 76 mm ZiS-3 divisional gun
	M122 = { Round = { Cal = 122 }, Side = "Soviet" },               -- 122 mm M-30 howitzer
	ML152 = { Round = { Cal = 152 }, Side = "Soviet" },              -- 152 mm ML-20 gun-howitzer
	FAB250 = { Round = { Kg = 250 }, Side = "Soviet" },              -- FAB-250 bomb (Pe-2)
	-- (map conversion, Coder, 12 Dec 2026)
	M82 = { Round = { Cal = 82, Mortar = true }, Side = "Soviet" },  -- 82 mm battalion mortar BM-37
	-- M-13 rocket (BM-13 "Katyusha"): 132 mm, about 4.9 kg of HE in a 22 kg warhead (SECONDARY: missilery.info,
	-- armedconflicts.com), so sized by its filling, not a calibre rule
	RS132 = { Round = { W = 4.9 }, Side = "Soviet" },
	SC500 = { Round = { Kg = 500 }, Side = "German" },               -- SC 500 bomb (He 111, Ju 88)
	US81 = { Round = { Cal = 81, Mortar = true }, Side = "US" },       -- 81 mm M1 mortar
	US105 = { Round = { Cal = 105 }, Side = "US" },                    -- 105 mm M2A1 howitzer
	US155 = { Round = { Cal = 155 }, Side = "US" },                    -- 155 mm M1 howitzer
	B4 = { Round = { Cal = 203 }, Side = "Soviet" },                  -- 203 mm B-4 howitzer (Berlin, April 1945)
	F75 = { Round = { Cal = 75 }, Side = "French" },                  -- 75 mm Mle 1897 field gun
	F155 = { Round = { Cal = 155 }, Side = "French" },                -- 155 mm Schneider howitzer
	-- (map conversion batch 3, 13 Dec 2026) naval gunfire, sized by the shell's own bursting charge (navweaps.com):
	-- 5"/38 AAC Mk 34 3.3 kg; 14"/45 HC Mk 19 / Mk 22 47.3 kg (New York and Nevada classes: Texas at Omaha, the old
	-- battleships off Okinawa); 16"/45 HC Mk 13 69.7 kg (Colorado class: Colorado, Maryland, West Virginia off Okinawa)
	N5 = { Round = { W = 3.3 }, Side = "US" },
	N14 = { Round = { W = 47.3 }, Side = "US" },
	N16 = { Round = { W = 69.7 }, Side = "US" },
	US75 = { Round = { Cal = 75 }, Side = "US" },                     -- 75 mm M1A1 pack howitzer (Marines: 1/10 and 2/10 at Tarawa)
	J75 = { Round = { Cal = 75 }, Side = "Japan" },                   -- 75 mm Type 41 mountain gun (10 on Betio: Stockman, App. I)
	-- (Tarawa, 13 Dec 2026; Tarawa Front Audit 2026-12-12, section 3) the cruisers' guns, by their HC shells' bursting
	-- charge (navweaps.com): 6"/47 HC Mk 34 6.0 kg (Mobile, Santa Fe); 8"/55 HC Mk 24/25 9.7 kg (Portland, Indianapolis)
	N6 = { Round = { W = 6.0 }, Side = "US" },
	N8 = { Round = { W = 9.7 }, Side = "US" },
	US500 = { Round = { Kg = 227 }, Side = "US" },                    -- 500 lb GP bomb (carrier aircraft; Alexander, Across the Reef)
	US1000 = { Round = { Kg = 454 }, Side = "US" },                   -- 1,000 lb GP bomb (SBD; ESTIMATE)
	J70 = { Round = { Cal = 70 }, Side = "Japan" },                   -- 70 mm Type 92 battalion gun (6 on Betio: Stockman, App. I)
	-- (batch 4, 13 Dec 2026) British and Australian guns: the 25-pounder (87.6 mm) of the field batteries and the
	-- 5.5-inch of the medium batteries (Alamein's 882 "field and medium" guns: SECONDARY, Wikipedia, Second Battle of
	-- El Alamein; the types ESTIMATE), the 3-inch mortar, the 3.7-inch mountain howitzer and six 25-pounders at Buna
	-- (Wikipedia, Battle of Buna-Gona), the RAF's 250 lb GP bomb (Desert Air Force; bomb type ESTIMATE)
	UK25 = { Round = { Cal = 87.6 }, Side = "UK" },
	UK55 = { Round = { Cal = 140 }, Side = "UK" },
	UK3M = { Round = { Cal = 81, Mortar = true }, Side = "UK" },
	UK37 = { Round = { Cal = 94 }, Side = "UK" },
	UK250 = { Round = { Kg = 113 }, Side = "UK" },
	J105 = { Round = { Cal = 105 }, Side = "Japan" },                 -- 10 cm howitzers (24 round Saipan's beaches: Wikipedia, Battle of Saipan)
	J141 = { Round = { Cal = 141, Mortar = true }, Side = "Japan" },   -- the "very heavy" 141 mm mortars on Peleliu (Gayle, Bloody Beaches)
	J81 = { Round = { Cal = 81, Mortar = true }, Side = "Japan" },     -- 81 mm Type 97 infantry mortar
	J150 = { Round = { Cal = 150 }, Side = "Japan" },                  -- 15 cm Type 96 howitzer
	-- 36 cm Type 0 HE, 29.5 kg bursting charge (navweaps.com): Kongo and Haruna on Henderson Field, 13-14 Oct 1942
	JN14 = { Round = { W = 29.5 }, Side = "Japan" },
	J60 = { Round = { Kg = 60 }, Side = "Japan" },                    -- No. 6 60 kg bomb (G4M, D3A)
	J250 = { Round = { Kg = 250 }, Side = "Japan" },                  -- No. 25 250 kg bomb
}
-- the shell's line when an entry gives none: the direction the fire travels (degrees, 90 = +Z). On every front
-- converted so far the player's camp is at +Z: the enemy's fire travels +Z, the player's side's fire -Z
M.YAW = { German = 90, Soviet = -90, US = -90, Japan = 90, UK = -90 }
-- (fronts where the player is the German side, camp at +Z: the lines turn round)
M.YAW_FRONT = {
	Vienna = { German = -90, Soviet = 90 },
	Paris = { German = -90, French = 90 },
	-- (the Rising Sun fronts on maps of their own: the player is Japan, camp at +Z, the Americans attack from -Z)
	JPeleliu = { US = 90, Japan = -90 },
	JSaipan = { US = 90, Japan = -90 },
	JIwoJima = { US = 90, Japan = -90 },
	JLeyte = { US = 90, Japan = -90 },
	JLuzon = { US = 90, Japan = -90 },
	JKyushu = { US = 90, Japan = -90 },
	JNagasaki = { US = 90, Japan = -90 },
	JHiroshima = { US = 90, Japan = -90 },
	JTokyo = { US = 90, Japan = -90 },
}

-- Kursk, July 1943: the Soviet side holds the camp in the north (z > 100). The Germans' preparation fire has walked
-- over the registered road junction at the railway (3000, 38) and the approaches to Kolkhoz Fields; Stukas caught
-- T-34s in the stubble east of the balka; the Soviet guns have answered on the German lines to the south.
M.Kursk = {
	-- the registered junction (3000, 38): German 81 mm mortars and 105 mm, some on the road itself
	{ 2996, 41, "L105" }, { 3004, 35, "M81" }, { 3002, 47, "M81" }, { 2989, 36, "L105" }, { 3011, 40, "M81" },
	{ 2989, 50, "M81" }, { 2984, 44, "M81" }, { 3020, 40, "M81" }, { 2995, 21, "L105" },
	-- the approaches to Kolkhoz Fields from the west, and the Kolkhoz track: 105 and 150 mm preparation fire
	{ 2924, 46, "S150" }, { 2936, 52, "L105" }, { 2930, 64, "S150" }, { 2918, 70, "L105" }, { 2924, 82, "S150" },
	{ 2948, 70, "L105" }, { 2954, 52, "M81" }, { 2906, 94, "L105" }, { 2996, 64, "L105" }, { 2996, 82, "M81" },
	-- the Stuka strike on the T-34s in the stubble east of the balka (the hero: black earth on golden stubble)
	{ 3086, 68, "SC250", 20 }, { 3106, 78, "SC250", 35 }, { 3082, 80, "L105" }, { 3060, 10, "L105" },
	-- a bomb aimed at the railway underbridge
	{ 2987, 13, "SC50", 0 },
	-- the line along the railway and in front of the Trench Line: both sides' fire, and a Pe-2's FAB-250
	{ 2977.75, -18.24, "Z76" }, { 2944.76, -21.33, "L105" }, { 2951, -21, "M81" }, { 2911.4, -32.63, "Z76" },
	{ 2938.54, 27.86, "M81" }, { 2878.38, -18.1, "M122" }, { 3018.52, 12.76, "L105" }, { 3071.27, 26.45, "Z76" },
	{ 2926, -16, "FAB250", -60 },
	-- the German lines to the south (Trench Line, Hill 252.2, the Anti-Tank Line, the Command Post): Soviet 76, 122
	-- and 152 mm
	{ 2942.66, -72.09, "M122" }, { 2972.97, -88.29, "M122" }, { 2931.47, -90.03, "Z76" }, { 2913.86, -93.4, "Z76" },
	{ 2913.16, -59.21, "M122" }, { 2906.55, -65.74, "Z76" }, { 2890.63, -42.82, "M122" }, { 2896.76, -52.53, "Z76" },
	{ 3006.58, -75.95, "Z76" }, { 3018.77, -114.99, "ML152" }, { 3023.35, -108.22, "Z76" }, { 3012.78, -126.46, "M122" },
	{ 2882.56, -113.75, "Z76" }, { 2878.98, -122.71, "M122" }, { 3043.87, -55.09, "Z76" }, { 3041.44, -154.53, "ML152" },
	{ 3023.47, -155.4, "Z76" }, { 2976.23, -152.86, "M122" }, { 2947.37, -154.61, "Z76" }, { 2896.29, -149.36, "M122" },
	{ 3121.46, -109.16, "M122" }, { 3099.17, -104.63, "Z76" }, { 3027.27, -191.31, "ML152" }, { 3067.15, -190.01, "M122" },
	{ 2848.62, -91.46, "Z76" },
}

-- Moscow, December 1941 (map conversion, Coder, 12 Dec 2026; the map had no craters before). The Soviet
-- counteroffensive: the player's camp is in the south (+Z), the German line north of it. Laid out as a story, then
-- each spot checked (Tools.MapCraterConvert.Check). Snow on frozen ground: wide, shallow bowls (CraterShape
-- FrozenSnow), so even a 150 mm hole is a jolt, not a crawl.
M.Moscow = {
	-- German 10.5 / 15 cm and 8 cm mortar fire on the Soviet start line, short of the Volokolamsk Road point
	{ 1169.1, 97.8, "M81" }, { 1218.6, 99.9, "S150" }, { 1168.9, 88.7, "L105" }, { 1242.1, 83.1, "S150" }, { 1269, 84.2, "M81" },
	{ 1251.1, 94.7, "M81" }, { 1150.2, 81.8, "M81" }, { 1163.3, 95.3, "S150" }, { 1241, 98.8, "M81" },
	-- Soviet preparation fire (76 mm, 122 mm, 82 mm mortars) on the Kolkhoz and Birch Wood
	{ 1149, 20.3, "M82" }, { 1162.2, 48.7, "Z76" }, { 1141.7, 18.8, "Z76" }, { 1157.1, 24.3, "M82" }, { 1162.9, 25.9, "Z76" },
	{ 1150.2, 23.8, "Z76" }, { 1254.6, 26.7, "M82" }, { 1271.1, 38.1, "Z76" }, { 1243.5, 19.7, "Z76" }, { 1250.1, 27.3, "M82" },
	{ 1260.8, 27.2, "M122" },
	-- a Katyusha salvo across the Railway Halt: ten M-13s spread along the line of fire
	{ 1185.2, 18.3, "RS132", -95 }, { 1213.5, -2.4, "RS132", -95 }, { 1201.7, -30, "RS132", -95 }, { 1218.5, 23.8, "RS132", -95 },
	{ 1182, -14.2, "RS132", -95 }, { 1186.5, -10.2, "RS132", -95 }, { 1172.4, -4.6, "RS132", -95 }, { 1228.9, -1.3, "RS132", -95 },
	{ 1226.5, 10, "RS132", -95 }, { 1172.6, 1.6, "RS132", -95 },
	-- 152 / 122 mm on the Village Church and the Tank Traps (the hedgehog belt and houses leave little open ground)
	{ 1139.6, -65.5, "ML152" }, { 1241.2, -46.6, "M122" },
	-- the outer points: Kryukovo, Istra, Solnechnogorsk, a salvo at the Yakhroma bridge, Krasnaya Polyana
	{ 1318.2, 9, "M122" }, { 1314.2, 13.3, "Z76" }, { 1347.9, 9.7, "M122" }, { 1064.8, 39.5, "M82" }, { 1070.7, 37.1, "M82" },
	{ 1077.4, 12.8, "Z76" }, { 1078.2, -130.8, "M122" }, { 1054.7, -160.7, "M122" }, { 1081.1, -142.9, "M122" },
	{ 1320.9, -156.3, "RS132", -85 }, { 1333.5, -170.6, "RS132", -85 }, { 1324.6, -126.9, "RS132", -85 }, { 1315.2, -143.9, "RS132", -85 },
	{ 1215.1, -165, "M122" }, { 1220.1, -153.5, "M122" }, { 1177.3, -157.3, "M122" }, { 1179.8, -188.9, "M122" },
	-- Dubosekovo: German 10.5 cm and mortar fire from the November fighting
	{ 1384.4, 35.9, "M81" }, { 1419.8, 34.9, "M81" }, { 1386.5, 47.6, "M81" }, { 1424.5, 24.5, "L105" },
	-- Lenino and the Nara
	{ 1081.1, -232.6, "M122" }, { 1323.3, -246.6, "Z76" },
}

M.Stalingrad = {
	-- converted from the old discs, holes and ShellCrater models (12 Dec 2026, Tools.MapCraterConvert): same places,
	-- sized by who fired there; every second road shell hole dropped to thin the clutter
	-- Luftwaffe bombing from the August 1942 raids onwards: 50 kg and 250 kg bombs in the city, never on a road
	{ 1670.2, -277.8, "SC250" }, { 1680.9, -222, "SC250" }, { 1800.5, -235.7, "SC50" }, { 1801.5, -147.8, "SC50" }, { 1917.9, -186.7, "SC50" },
	{ 1945.6, -77.7, "SC50" }, { 1668.5, -29.6, "SC50" }, { 1946.7, -49.6, "SC50" }, { 1753.6, 1.2, "SC50" }, { 1795.6, -35.1, "SC50" },
	{ 1756.4, 19.7, "SC50" }, { 1842.1, 38.4, "SC50" }, { 1780, 96.1, "SC50" }, { 1844, 83.1, "SC50" }, { 1882.4, 88.4, "SC50" },
	{ 1711, 158.3, "SC50" }, { 2008.6, 196, "SC50" }, { 1622, 276.5, "SC50" },
	-- German 10.5 / 15 cm and 8 cm mortar fire on the Soviet approach and the start line
	{ 1930.4, 80.4, "S150" }, { 1797.3, 137.1, "M81" }, { 1811, 124.6, "L105" }, { 1922.6, 92.1, "S150" }, { 1974, 90.6, "M81" },
	{ 2002.2, 89.7, "S150" }, { 1584.9, 219.7, "L105" }, { 1751.2, 214.5, "S150" }, { 1604.3, 297.4, "L105" }, { 1624.7, 265.2, "L105" },
	{ 1709.8, 281.8, "L105" }, { 1637.9, 362.5, "S150" }, { 1829.8, 329.4, "S150" }, { 1624.3, 425.5, "S150" },
	-- Soviet 122 / 152 mm guns firing from across the Volga, and 82 mm mortars, on the German-held blocks
	{ 1633.7, -257.3, "M82" }, { 1741.3, -259.5, "M82" }, { 1865.8, -259.8, "M82" }, { 1567.5, -215.7, "ML152" }, { 1933.7, -255.6, "ML152" },
	{ 1933.9, -244.8, "ML152" }, { 1591.1, -196.6, "M82" }, { 1629, -191.7, "ML152" }, { 1801.3, -214.7, "M82" }, { 1756.5, -161.8, "M82" },
	{ 1781.7, -166.9, "M82" }, { 1799.5, -154.2, "M82" }, { 1890.1, -168.2, "M82" }, { 1895.4, -190.4, "ML152" }, { 1898.5, -182.2, "ML152" },
	{ 1905.3, -189.5, "ML152" }, { 1930.6, -191.7, "ML152" }, { 1964.4, -212.1, "ML152" }, { 2003.8, -190.7, "ML152" }, { 2006.1, -177.9, "M82" },
	{ 1664.5, -105, "M82" }, { 1676.8, -88, "ML152" }, { 1688.1, -113.2, "ML152" }, { 1694.5, -147.2, "ML152" }, { 1714.4, -113.5, "ML152" },
	{ 1723.2, -131.7, "ML152" }, { 1745, -119.8, "M122" }, { 1756.2, -118.9, "M122" }, { 1757.9, -148.5, "ML152" }, { 1858.5, -131, "ML152" },
	{ 1593.5, -60, "M82" }, { 1594.5, -63.8, "M82" }, { 1732.6, -68.9, "ML152" }, { 1752.9, -79.9, "ML152" }, { 1787.8, -66.7, "ML152" },
	{ 1796.6, -64.8, "ML152" }, { 1917.2, -90.5, "ML152" }, { 1931.9, -107.3, "ML152" }, { 1932.7, -102, "M82" }, { 1700.1, -29.5, "ML152" },
	{ 1763.5, -28.7, "M82" }, { 1768.1, -30.3, "ML152" }, { 1934.5, -63.9, "M82" }, { 2006.2, -62.7, "M82" }, { 1755.3, 11.8, "ML152" },
	{ 1760.8, 14.2, "M122" }, { 1802.3, -14.2, "ML152" }, { 1803.1, -7.4, "ML152" }, { 1838.1, -45, "M122" }, { 1857.3, 14.1, "M82" },
	{ 1949.2, 10.7, "ML152" }, { 1949.7, -4.4, "ML152" }, { 2004.7, -15, "M82" }, { 1668, 56, "M82" }, { 1793.8, 40.5, "ML152" },
	{ 1819.9, 36.2, "M82" }, { 1906.7, 45.6, "ML152" }, { 1972.7, 38.7, "M82" }, { 1985.2, 51.9, "M122" },
}

M.Bastogne = {
	-- December 1944 (12 Dec 2026, Tools.MapCraterConvert): the old discs and road holes at the same places where the
	-- checker allows (not under the snow ruts and verges), every second road hole dropped, and a story layout added.
	-- No bombs: the Luftwaffe raids of 24-26 Dec hit the town centre, which is German-held on this map. (SECONDARY:
	-- Wikipedia, Siege of Bastogne.) Snow on frozen ground: the bowls are shallow, nothing here is a route detour.
	-- German 10.5 / 15 cm howitzers and 8 cm mortars on the American start line, Marvie Road, the Rail Yard and the Seminary
	{ 4654.4, 86.4, "L105" }, { 4665.2, 68.7, "M81" }, { 4699.8, 67.5, "L105" }, { 4714.1, 77.4, "S150" }, { 4734.4, 82.9, "M81" },
	{ 4745.6, 76.8, "L105" }, { 4784.3, 81, "M81" }, { 4818, 82.1, "M81" }, { 4826.1, 83.8, "L105" }, { 4829.1, 81.1, "M81" },
	{ 4846.1, 86.2, "L105" }, { 4854.6, 81.3, "L105" }, { 4856.4, 66.9, "S150" }, { 4872.3, 87.3, "L105" }, { 4878, 79.2, "L105" },
	{ 4719.4, 38.5, "L105" }, { 4724.9, 38.2, "M81" }, { 4755.5, 37.6, "M81" }, { 4900.6, 50.7, "M81" }, { 4912.4, -2, "M81" },
	-- American 105 / 155 mm howitzers and 81 mm mortars on the German-held roads and villages (Neffe Road, Barracks,
	-- Mardasson Hill, Foy and Noville Roads, Longchamps, Mageret)
	{ 4794, -29.6, "US81" }, { 4800.9, -38.5, "US81" }, { 4809.3, -29, "US81" }, { 4833, -29.9, "US81" }, { 4855.7, -33.9, "US81" },
	{ 4853.8, -64.2, "US105" }, { 4665.9, -111.9, "US81" }, { 4797.1, -109.8, "US105" }, { 4857.8, -100.8, "US81" }, { 4902.5, -92.7, "US105" },
	{ 4904.4, -82, "US105" }, { 4905.5, -89.2, "US105" }, { 4906.1, -116.1, "US105" }, { 4916.7, -87.1, "US105" }, { 4594.4, -152.3, "US81" },
	{ 4679.9, -147, "US81" }, { 4782.6, -158.4, "US105" }, { 4798.9, -143.6, "US81" }, { 4805.3, -142.4, "US81" }, { 4768.9, -181.1, "US105" },
	{ 4825.5, -169.7, "US105" }, { 4900.6, -155.9, "US155" }, { 4953.2, -128.1, "US81" }, { 4950.8, -178.9, "US155" }, { 5005.5, -162.1, "US81" },
	{ 4618.6, -259.4, "US81" }, { 4860.1, -260.1, "US81" }, { 4890.5, -276.9, "US105" }, { 4921.3, -260.4, "US81" }, { 4941.7, -278.5, "US105" },
}

M.Leningrad = {
	-- September 1941, the siege begins (13 Dec 2026, Tools.MapCraterConvert): the old discs and road holes at the same places
	-- where the checker allows (most road holes lie on the tram rails), every second road hole dropped, and a story layout.
	-- German heavy shelling of the city began on 4 September and the Luftwaffe raids on 8 September (the Badayev warehouses)
	-- (SECONDARY: Wikipedia, Siege of Leningrad). Unfrozen city fill: September, not winter (CraterShape Leningrad palette).
	-- German 10.5 / 15 cm and 8 cm mortar fire on the Kirov Works, the Smolny Quarter and the Soviet start line, and
	-- 50 kg bombs from the September raids, off the roads
	{ -60.5, 61.5, "L105" }, { -16.7, 62.8, "M81" }, { 37.8, 63.9, "L105" }, { 69, 64.1, "M81" }, { 95.9, 64.9, "L105" },
	{ 186.5, 82.9, "M81" }, { -161.6, 31, "L105" }, { -151.6, 56.2, "M81" }, { -98, 58.8, "SC50" }, { -161.2, 24.9, "M81" },
	{ -30.2, 50.3, "S150" }, { 3.5, 43.6, "SC50" }, { 13.7, 45.9, "SC50" }, { 125.1, 55.4, "L105" }, { 154.8, 51.8, "L105" },
	{ -137.3, 13.4, "M81" }, { -104.6, 41.7, "M81" }, { -98.9, 33.1, "L105" }, { 116.1, 30.2, "M81" }, { 122.2, 8.3, "L105" },
	{ 145.1, 24.5, "M81" }, { 159.2, 36.6, "M81" },
	-- Soviet 76 / 122 / 152 mm guns and 82 mm mortars on the crossroads, Tram Avenue and the north bank
	{ -111, -14.1, "M122" }, { -65.5, -37.5, "Z76" }, { -56.5, -27, "ML152" }, { -1.1, -18.2, "M82" }, { 0.9, -28, "M82" },
	{ 41, -21.4, "M82" }, { 115.9, -0.2, "M122" }, { -107.6, -59.4, "ML152" }, { 73.4, -36.8, "M82" }, { -151.9, -93.1, "Z76" },
	{ 44.7, -96.4, "Z76" }, { 55.1, -102.7, "M82" }, { 57.6, -88.9, "M82" }, { 60.9, -104, "ML152" }, { 74.4, -89.4, "M82" },
	{ 82.4, -96.4, "ML152" }, { 93.4, -97.1, "M122" }, { 109, -103.3, "M82" },
}

M.Berlin = {
	-- April 1945, the Reichstag (13 Dec 2026, Tools.MapCraterConvert): the old discs, road holes and ShellCrater models at the
	-- same places where the checker allows, every second road hole dropped, sized by who fired there, plus a story layout.
	-- The Soviet assault on central Berlin was prepared by massed guns and rocket launchers, and 203 mm B-4 howitzers fired
	-- over open sights at strongpoints (SECONDARY: Wikipedia, Battle of Berlin / Battle in Berlin; B-4 use ESTIMATE).
	-- German 10.5 / 15 cm and 8 cm mortar fire on the Soviet start line and the Seelow Road (camp side)
	{ 5928.2, 75.2, "S150" }, { 5952.3, 72.3, "M81" }, { 5979.7, 92.3, "L105" }, { 6012.9, 70.5, "M81" }, { 6016.1, 96, "M81" },
	{ 5892.2, 36.7, "M81" }, { 5943.7, 64.6, "S150" }, { 6017.2, 91.5, "S150" }, { 6100.3, 93.2, "M81" }, { 6104.3, 50.9, "S150" },
	{ 6105.8, 60.4, "S150" }, { 6106.1, 39.8, "L105" }, { 6191.7, 66.4, "S150" }, { 6205.7, 79.5, "M81" }, { 5833.8, 22.8, "S150" },
	{ 5997.9, 26.5, "M81" }, { 6001, 32.6, "S150" }, { 6186.7, 34.2, "M81" },
	-- Soviet 122 / 152 / 203 mm guns and 82 mm mortars on the German-held blocks, a Katyusha salvo across the Königsplatz
	-- and the Kroll Opera, and two FAB-250s from the Pe-2s on the Tiergarten, off the roads
	{ 5777.3, -3.3, "ML152" }, { 5865.3, 2.2, "M82" }, { 5897.8, 6.4, "M122" }, { 5924.8, -21.1, "ML152" }, { 5942.2, -5.5, "B4" },
	{ 6058.6, 7, "M82" }, { 5966.8, -32.5, "ML152" }, { 6000.1, -21.8, "M122" }, { 6059.9, -4.9, "M122" }, { 6060.3, -10.6, "M122" },
	{ 6116.9, 6.5, "FAB250" }, { 5897.6, -43.9, "M122" }, { 6084.5, -29.5, "ML152" }, { 6154.8, -15.9, "FAB250" }, { 6229.5, -23, "ML152" },
	{ 5796.3, -61.4, "M82" }, { 6230.4, -61.7, "ML152" }, { 5792.9, -95.6, "M82" }, { 5865.3, -90.2, "M82" }, { 5952.9, -66.7, "M82" },
	{ 6057, -92.4, "M122" }, { 6134.3, -67.9, "M82" }, { 5952.8, -117.6, "RS132" }, { 6105, -103.4, "M122" }, { 6116.9, -91.7, "B4" },
	{ 6131.9, -108.6, "M82" }, { 6154.4, -89.8, "ML152" }, { 6169.6, -93.4, "ML152" }, { 6172, -105.8, "M122" }, { 6181.4, -106.2, "ML152" },
	{ 6187.3, -95, "B4" }, { 6194, -108.3, "ML152" }, { 5775.9, -153.9, "M122" }, { 5824.9, -147.5, "M122" }, { 5838.2, -138.9, "M122" },
	{ 5848.1, -126.8, "M82" }, { 5938.8, -128.3, "B4" }, { 5990.5, -143.5, "RS132" }, { 5998.1, -138.6, "B4" }, { 6002.1, -127.4, "M82" },
	{ 6009.7, -128.2, "RS132" }, { 6015.1, -139.4, "RS132" }, { 6020.6, -147.8, "RS132" }, { 6047.5, -130.2, "RS132" }, { 6131.6, -129.2, "B4" },
	{ 6148.4, -126.7, "ML152" }, { 6177.6, -128.5, "B4" }, { 6185.7, -129.1, "M82" }, { 5779.4, -181.6, "M122" }, { 5796.2, -177.2, "M82" },
	{ 5849.3, -160.5, "B4" }, { 6014.3, -155, "RS132" }, { 6026, -153.5, "RS132" }, { 5809.4, -191.4, "ML152" }, { 5853.6, -184, "M122" },
	{ 5897.4, -172.3, "M82" }, { 5898.8, -190.2, "ML152" }, { 5945, -185.6, "B4" }, { 6076, -168.4, "M82" }, { 6136.4, -171.5, "B4" },
	{ 5867.8, -219.5, "M82" }, { 5880, -206.7, "B4" }, { 5915.2, -224.2, "B4" }, { 5969.3, -202.4, "M122" }, { 6204.6, -186.1, "M82" },
	{ 5818.9, -258.4, "M82" }, { 5832, -238.8, "B4" }, { 5896.9, -259.6, "M82" }, { 5903.5, -247.1, "M122" }, { 5924.5, -233.9, "M122" },
	{ 5997.8, -230.4, "B4" }, { 6002.3, -249.4, "M82" }, { 6004.2, -255.4, "ML152" }, { 6015.3, -240.2, "B4" }, { 6124.3, -258.6, "M82" },
	{ 6132.6, -255.3, "B4" }, { 6233.1, -263, "ML152" },
}

M.Vienna = {
	-- March 1945, Operation Spring Awakening between Lake Velence and Lake Balaton (13 Dec 2026, Tools.MapCraterConvert):
	-- the old discs at the same places where the checker allows, sized by who fired there, plus a story layout. The player
	-- is the German side here (camp at +Z), so the lines of fire turn round (MapCraterData.YAW_FRONT). Thaw mud (H3 [R8]):
	-- the holes slump (Mud soil); flooded craters are not drawn yet.
	-- German 10.5 / 15 cm howitzers and 8 cm mortars on the Soviet-held villages, canals and the Danube road
	{ 7080.9, -1.6, "S150" }, { 7099, 0.6, "L105" }, { 7151.8, 12, "M81" }, { 7086, -18.1, "L105" }, { 7187.3, -11.5, "L105" },
	{ 7272.1, -1.4, "L105" }, { 7275.9, -7.3, "S150" }, { 7385.8, 6.3, "L105" }, { 7433.7, 15.2, "M81" }, { 6969.8, -44.6, "M81" },
	{ 7024.6, -39.4, "S150" }, { 7272.1, -18.3, "S150" }, { 7351.1, -28.4, "S150" }, { 7356.7, -15.2, "S150" }, { 7421.9, -25.5, "L105" },
	{ 7422.2, -11.2, "M81" }, { 7432.2, -9.6, "M81" }, { 6967.4, -79.9, "M81" }, { 7028.7, -89.7, "S150" }, { 7050.3, -82.1, "S150" },
	{ 7215.4, -92.6, "M81" }, { 7099.7, -130.7, "S150" }, { 7297.4, -131.1, "S150" }, { 7048.5, -173.6, "S150" }, { 7054.7, -177.5, "S150" },
	{ 7116.3, -183.5, "L105" }, { 7147.1, -190.1, "S150" }, { 7159.5, -186.7, "S150" }, { 7104.5, -220.4, "M81" }, { 7166.2, -212.8, "L105" },
	{ 7250.1, -212.2, "S150" }, { 7270.9, -195.1, "S150" }, { 7290.7, -193.3, "L105" }, { 7346.2, -209.3, "S150" }, { 7353.8, -220.2, "S150" },
	{ 7359.6, -208.2, "L105" }, { 7323.4, -273.7, "M81" }, { 7392, -244.6, "S150" }, { 7012.7, -280.3, "L105" },
	-- Soviet 76 / 122 / 152 mm guns, 82 mm mortars and a few M-13 rockets on the German start line south of Seregelyes
	{ 7007.3, 65.9, "ML152" }, { 7119.6, 72.2, "ML152" }, { 7123.7, 83.4, "Z76" }, { 7129.3, 80.2, "Z76" }, { 7131.6, 83.5, "Z76" },
	{ 7133.8, 87.5, "M122" }, { 7151.1, 90.8, "Z76" }, { 7174, 94.2, "M122" }, { 7183.5, 53.5, "RS132" }, { 7273.9, 83.4, "M82" },
	{ 7118.1, 48.2, "RS132" }, { 7127.6, 24.8, "M122" }, { 7197.1, 40.5, "RS132" }, { 7266.2, 27.8, "M82" }, { 7272.1, 25.7, "M82" },
}

M.Paris = {
	-- June 1940 (13 Dec 2026, Tools.MapCraterConvert): the map's five old discs, sized by who fired there, and a few more.
	-- Kept light on purpose: Paris was declared an open city and entered on 14 June without a fight, and the Luftwaffe's
	-- raid of 3 June (Operation Paula) hit factories and airfields on the outskirts (SECONDARY: Wikipedia, Fall of France /
	-- Operation Paula). No bombs here. The player is the German side (camp at +Z): MapCraterData.YAW_FRONT turns the lines.
	-- German 10.5 / 15 cm howitzers and 8 cm mortars on the French-held quarters
	{ 427.9, 9.4, "S150" }, { 595.3, -7.5, "L105" }, { 601.7, -6.2, "L105" }, { 602.6, -11.9, "L105" }, { 641, -3.5, "L105" },
	{ 786.2, -64.8, "S150" }, { 583.4, -242.1, "L105" }, { 697.9, -281.7, "S150" },
	-- French 75 mm Mle 1897 and 155 mm fire on the German start line
	{ 545.6, 83.7, "F75" }, { 584.3, 83.6, "F75" }, { 637.4, 86.8, "F75" }, { 665.5, 80.1, "F75" }, { 777.8, 95.1, "F75" },
}

M.Bulge = {
	-- December 1944, the northern shoulder of the Ardennes offensive (13 Dec 2026, Tools.MapCraterConvert; the Bastogne rules):
	-- the old discs where the checker allows, sized by who fired there, plus a story layout: the German dawn barrage of
	-- 16 December on the American line (camp side, +Z), and the American guns massed on Elsenborn Ridge answering on the
	-- German side (SECONDARY: Wikipedia, Battle of Elsenborn Ridge). No bombs. Frozen ground: shallow bowls (owner, 13 Dec 2026).
	-- German 10.5 / 15 cm howitzers and 8 cm mortars on the American line
	{ 5370.2, 91.5, "L105" }, { 5272.9, 36.3, "S150" }, { 5284.2, 40.2, "L105" }, { 5288.1, 40.1, "M81" }, { 5296.4, 57.7, "S150" },
	{ 5499, 83.3, "M81" }, { 5299.9, 35.5, "L105" }, { 5326.6, 49.9, "L105" }, { 5493.9, 49.4, "S150" }, { 5505.4, 72.7, "M81" },
	{ 5502.7, 40.7, "M81" }, { 5516.5, 46.3, "S150" }, { 5518.2, 39.2, "L105" }, { 5519.6, 65.8, "M81" }, { 5376.6, 27.2, "M81" },
	{ 5411.7, 24, "M81" }, { 5419.9, 27.7, "M81" }, { 5300.4, -4.1, "L105" }, { 5522.1, 8.8, "S150" }, { 5532.8, 31.9, "M81" },
	-- American 105 / 155 mm howitzers and 81 mm mortars on the German side
	{ 5297.5, -40, "US81" }, { 5491.7, -44.9, "US155" }, { 5502.2, -19.6, "US105" }, { 5169.2, -113.1, "US155" }, { 5181.6, -93.8, "US155" },
	{ 5213.8, -95.9, "US105" }, { 5279, -117.9, "US105" }, { 5300.4, -91, "US105" }, { 5344.8, -112.4, "US105" }, { 5363.2, -91, "US81" },
	{ 5381.7, -68.3, "US81" }, { 5382.7, -91.2, "US105" }, { 5427.8, -81.4, "US81" }, { 5243.3, -141.1, "US105" }, { 5252, -162, "US105" },
	{ 5253.5, -150.4, "US155" }, { 5293.1, -143.9, "US105" }, { 5487.9, -117.2, "US155" }, { 5306.7, -152.9, "US105" }, { 5468.1, -154.9, "US105" },
	{ 5523.6, -158.7, "US81" }, { 5544.3, -143.5, "US81" }, { 5546.1, -147, "US81" }, { 5551.9, -142.6, "US81" }, { 5558.6, -160.4, "US105" },
}

M.Tunisia = {
	-- February 1943, Sidi Bou Zid and Kasserine (13 Dec 2026, Tools.MapCraterConvert): no old craters on this map; a story
	-- layout. Ju 87s supported the German attack through the Faid Pass on 14 February, and German guns and mortars fell on
	-- the American side (camp, +Z); American 105 / 155 mm answered on the German-held djebels, Sidi Bou Zid and Thala, where
	-- the 9th Division's artillery helped stop the Germans on 22 February (SECONDARY: Wikipedia, Battle of Sidi Bou Zid,
	-- Battle of the Kasserine Pass). February rain: the soil is wet (CraterShape Tunisia, Mud).
	-- German 10.5 / 15 cm howitzers, 8 cm mortars and Ju 87 bombs (SC 50) on the American side
	{ 2179.4, 69.5, "SC50" }, { 2192.2, 69.2, "SC50" }, { 2242.5, 56.7, "SC50" }, { 2273.4, 65.1, "SC50" }, { 2292.2, 54.6, "SC50" },
	{ 2299.7, 48.4, "SC50" }, { 2351.4, 37.6, "M81" }, { 2366.4, 54.4, "L105" }, { 2370, 56.6, "M81" }, { 2376.6, 48.5, "L105" },
	{ 2399.1, 35.2, "S150" }, { 2401.4, 43.3, "S150" }, { 2450, 55.1, "M81" }, { 2510.4, 43, "S150" }, { 2516, 47.1, "L105" },
	{ 2526, 57.6, "S150" },
	-- American 105 / 155 mm howitzers and 81 mm mortars on the German side
	{ 2338.9, -45.6, "US81" }, { 2355.2, -40, "US105" }, { 2359.1, -52.6, "US105" }, { 2360.6, -43.9, "US105" }, { 2392.1, -49.2, "US81" },
	{ 2185.5, -108, "US105" }, { 2194, -112.7, "US81" }, { 2212, -105.8, "US105" }, { 2217.5, -115.9, "US155" }, { 2241.2, -106.8, "US81" },
	{ 2581.7, -107.2, "US105" }, { 2582.5, -117.2, "US105" }, { 2583.7, -102.9, "US105" }, { 2588.6, -97, "US155" }, { 2598.4, -90.9, "US105" },
	{ 2480.2, -175.1, "US155" }, { 2496.8, -185.7, "US105" }, { 2514.2, -158.2, "US155" }, { 2521.6, -159.3, "US105" }, { 2531.5, -158.5, "US155" },
}

M.DDay = {
	-- 6 June 1944, Omaha Beach (13 Dec 2026, Tools.MapCraterConvert): the old discs where the checker allows, sized by
	-- who fired there, plus a story layout. German mortars and guns on the beach sectors (camp side, +Z); destroyers closing
	-- in with 5-inch fire on the strongpoints and draws, and USS Texas's 14-inch behind the bluffs (SECONDARY: Wikipedia,
	-- Omaha Beach). No bombs: the bombers' loads fell inland, beyond this map (SECONDARY, same). Beach sand: wide shallow holes.
	-- German 10.5 / 15 cm guns and 8 cm mortars on the beach
	{ 3578.1, 97.6, "L105" }, { 3437.9, 36.3, "M81" }, { 3463.2, 37.2, "M81" }, { 3470.4, 32.6, "L105" }, { 3482.7, 32.9, "S150" },
	{ 3486.6, 57.3, "L105" }, { 3499.6, 86.8, "L105" }, { 3531.8, 72.9, "M81" }, { 3696.8, 73.6, "M81" }, { 3710.9, 62.8, "M81" },
	{ 3634.6, 29.8, "L105" }, { 3647.7, 26, "M81" }, { 3668.7, 26.4, "M81" }, { 3690.8, 29, "M81" }, { 3715.1, 54.8, "L105" },
	{ 3439.3, 21.8, "S150" }, { 3502.4, -1.6, "L105" }, { 3578.5, 0.7, "S150" }, { 3583.3, 13.5, "L105" }, { 3658.1, 17, "M81" },
	{ 3672.3, 20.9, "L105" },
	-- US Navy 5-inch (destroyers) and 14-inch (USS Texas) on the German side
	{ 3544.7, -33.2, "N5" }, { 3554, -30, "N5" }, { 3582.7, -58, "N5" }, { 3596.1, -34.4, "N5" }, { 3487.6, -101.3, "N5" },
	{ 3604, -71.5, "N5" }, { 3632.3, -90.8, "N5" }, { 3658.6, -66.1, "N5" }, { 3760.9, -94.1, "N14" }, { 3560.1, -129.2, "N5" },
	{ 3698.1, -113.9, "N14" }, { 3428.9, -171.3, "N14" },
}


M.Okinawa = {
	-- Okinawa, April-June 1945 (13 Dec 2026, Tools.MapCraterConvert): the old discs where the checker allows, sized by who
	-- fired there, plus a story layout. Japanese 15 cm howitzers and mortars on the American side (camp, +Z) and the Kakazu
	-- approach; on the Japanese side the heaviest naval and land fire of the Pacific war: battleships' 14- and 16-inch
	-- (USS Mississippi on Shuri Castle; Colorado-class 16-inch), destroyers' 5-inch, and corps 105 / 155 mm on Sugar Loaf,
	-- Half Moon and Conical Hill (SECONDARY: Wikipedia, Battle of Okinawa). Mississippi's 14"/50 shell is sized as the
	-- 14"/45 HC (ESTIMATE). Clay and loam with coral chips (H3 [R16]).
	-- Japanese 15 cm Type 96 howitzers and 81 mm mortars on the American side
	{ 6448.6, 96.9, "J150" }, { 6698.6, 78, "J81" }, { 6368.2, 45, "J150" }, { 6556.3, 29.2, "J81" }, { 6575.2, 37.7, "J81" },
	{ 6603.1, 39.2, "J81" }, { 6612.9, 25.9, "J150" }, { 6645.5, 22.2, "J150" }, { 6668.1, 25, "J150" }, { 6719.1, 45.9, "J81" },
	{ 6698.9, 9.6, "J150" }, { 6734.7, 39.2, "J81" }, { 6744.1, 60.4, "J81" }, { 6770.1, 52.3, "J81" }, { 6831.3, 39.9, "J150" },
	{ 6437.4, 8.2, "J150" }, { 6670.1, 7.7, "J150" }, { 6757.9, 23, "J150" }, { 6776.7, 9.4, "J150" },
	-- US Navy 5-, 14- and 16-inch and US 105 / 155 mm on the Japanese side
	{ 6411.5, -4.8, "US105" }, { 6671.2, -9.1, "US155" }, { 6828.6, -10.2, "US155" }, { 6424.5, -54.6, "US155" }, { 6584.9, -41, "US105" },
	{ 6426.8, -77.1, "N14" }, { 6586.2, -51.4, "US105" }, { 6613.3, -56.6, "US155" }, { 6624.1, -58.7, "US155" }, { 6631.6, -58.3, "US105" },
	{ 6648.6, -47.5, "US105" }, { 6773.3, -29.6, "US105" }, { 6382.4, -78.2, "US155" }, { 6639.5, -107.1, "N14" }, { 6698.5, -82.5, "N14" },
	{ 6792.7, -103.5, "US105" }, { 6440.6, -144.4, "US105" }, { 6529.5, -118, "N14" }, { 6569.5, -114.6, "US155" }, { 6517, -152.7, "N5" },
	{ 6640.9, -124.5, "US155" }, { 6436.1, -179, "N14" }, { 6502.4, -183.8, "US155" }, { 6520.8, -158.2, "N5" }, { 6574.8, -160.5, "N5" },
	{ 6581.9, -150.5, "N5" }, { 6621.2, -156.7, "US155" }, { 6705.6, -146.9, "US155" }, { 6716, -148.5, "N5" }, { 6749.4, -141.9, "US155" },
	{ 6673.6, -184.4, "US105" }, { 6777.3, -155.2, "US105" }, { 6405.2, -205.4, "US155" }, { 6572.9, -231.5, "N16" }, { 6790.7, -204.2, "US155" },
	{ 6821.1, -210.4, "US105" }, { 6832.8, -209.1, "N14" }, { 6532, -243.7, "N14" }, { 6373.2, -280.3, "US155" }, { 6566.2, -281.7, "US155" },
	{ 6664.7, -272.9, "N14" },
}


M.Pacific = {
	-- Tarawa, Betio, 20-23 November 1943 (owner's call, 13 Dec 2026; was Guadalcanal; Tarawa Front Audit 2026-12-12,
	-- section 3). On the Japanese side (-Z): the destroyers' 5-inch (Ringgold and Dashiell from inside the lagoon, just
	-- inland of the seawall), the cruisers' 6- and 8-inch, the battleships' 14- and 16-inch (Tennessee; Maryland and
	-- Colorado on the 8-inch gun sites at the corners), carrier 500 lb and SBD 1,000 lb bombs on the airfield's ends and
	-- beside the Command Bunker (no hole in it), and the Marines' 75 mm pack howitzers: 1/10 from the beachhead, 2/10 from
	-- Bairiki to the east from the night of D+1 (yaw 180: the fire travels -X; the map's east taken as +X from the audit's
	-- SW / SE gun sites). On the beach strip (+Z, never in camp): Type 41 mountain guns, Type 92 battalion guns and mortars
	-- on the Marines at the seawall; most Japanese fire fell in the lagoon and on the reef, so few craters there. Sources:
	-- Dyer, The Amphibians Came to Conquer ch. 18; Alexander, Across the Reef; Stockman, The Battle for Tarawa App. I.
	-- Coral sand: no hole deeper than the water table (CraterShape CoralSand, 1.8); the bomb craters hold seawater.
	-- Japanese 75 mm Type 41, 70 mm Type 92 and mortars on the beach
	{ -721.1, 93.6, "J70" }, { -710.1, 95.9, "J81" }, { -704.3, 96.1, "J81" }, { -685.9, 87.5, "J70" }, { -663.6, 89.8, "J75" },
	{ -663.3, 84.8, "J75" }, { -565, 96.7, "J75" },
	-- US Navy 5-, 6-, 8-, 14- and 16-inch on the Japanese side
	{ -748.6, 68.5, "N5" }, { -714.2, 50.1, "N6" }, { -703.4, 52, "N6" }, { -678.8, 61.7, "N5" }, { -670, 51.7, "N5" },
	{ -668.7, 65.1, "N5" }, { -616.9, 66.3, "N5" }, { -568.8, 66.2, "N5" }, { -730, 34.1, "N5" }, { -667, 21.8, "N5" },
	{ -523.2, 24.3, "N5" }, { -512.6, 51.2, "N5" }, { -465.5, 38.9, "N6" }, { -451, 63, "N5" }, { -768, -2, "N16" },
	{ -704, -18, "N5" }, { -678.2, -22, "N14" }, { -496, -10, "N5" }, { -707.4, -88.8, "N8" }, { -657.7, -70.2, "N8" },
	{ -625.4, -104.7, "N16" }, { -770, -212, "N16" }, { -748, -212, "N16" }, { -513, -231, "N16" },
	-- carrier aircraft: 500 lb and 1,000 lb bombs
	{ -768, -26, "US1000" }, { -448, -10, "US1000" }, { -424, -2, "US1000" }, { -760, -50, "US1000" }, { -440, -34, "US500" },
	{ -637.4, -91.7, "US500" }, { -574.2, -92.4, "US500" },
	-- Marine 75 mm pack howitzers (the last three from Bairiki, from the east)
	{ -566.4, -84.7, "US75" }, { -528.1, -76.5, "US75" }, { -509.2, -71.8, "US75" }, { -440, -103.3, "US75", 180 }, { -422.1, -95.4, "US75", 180 },
	{ -408.8, -78.1, "US75", 180 },
}

M.UKAlamein = {
	-- UK El Alamein, 23 October 1942 onwards, on the Tunisia map (batch 4, 13 Dec 2026; MapCraters lays this list, not
	-- M.Tunisia, when the player's front is UKAlamein). The opening barrage of 882 field and medium guns (SECONDARY: Wikipedia,
	-- Second Battle of El Alamein): 25-pounders on the German forward line, 3-inch mortars on the posts, 5.5-inch counter-battery
	-- on the German guns, and the Desert Air Force's bombs on the rear ("over 1,000 sorties" on 24 October, same source; the
	-- 250 lb bomb ESTIMATE). German 10.5 / 15 cm and 8 cm mortar fire on the British start line and the minefield gaps.
	-- Rocky limestone under thin sand: shallow holes (CraterShape UKAlamein, Stony). Placed with the Tunisia checker.
	-- German 10.5 / 15 cm howitzers and 8 cm mortars on the British side
	{ 2278.9, 29.6, "S150" }, { 2286.9, 34.9, "L105" }, { 2292.9, 43.8, "S150" }, { 2394.9, 16.4, "M81" }, { 2397.1, 41.9, "S150" },
	{ 2459.3, 25.7, "M81" }, { 2471.3, 40.8, "L105" }, { 2473.2, 34.8, "L105" }, { 2484.2, 20.2, "M81" }, { 2501.4, 16.3, "M81" },
	-- British 25-pounders, 5.5-inch, 3-inch mortars and RAF 250 lb bombs on the German side
	{ 2305.8, -46.2, "UK25" }, { 2341.1, -38.1, "UK25" }, { 2368.4, -27.4, "UK25" }, { 2375.7, -25.4, "UK25" }, { 2401.5, -14.5, "UK3M" },
	{ 2421.5, -16.6, "UK3M" }, { 2310.7, -46.9, "UK25" }, { 2473.8, -20.5, "UK3M" }, { 2320.3, -58.1, "UK25" }, { 2357.5, -51.8, "UK25" },
	{ 2454.8, -52.9, "UK25" }, { 2460.8, -48.9, "UK25" }, { 2485.4, -46.3, "UK25" }, { 2538.1, -39.6, "UK25" }, { 2541.6, -23.1, "UK3M" },
	{ 2542.6, -35.8, "UK25" }, { 2320, -139.4, "UK55" }, { 2332.4, -137.4, "UK55" }, { 2470.2, -132.3, "UK55" }, { 2529.6, -136.4, "UK55" },
	{ 2320.5, -171, "UK55" }, { 2478.7, -167.7, "UK55" }, { 2405, -223.9, "UK250" }, { 2411.8, -258.5, "UK250" }, { 2427.6, -228.6, "UK250" },
	{ 2431.5, -259.5, "UK250" },
}

M.NewGuinea = {
	-- Buna, November 1942 - January 1943 (batch 4, 13 Dec 2026, Tools.MapCraterConvert): the old discs where the checker
	-- allows, sized by who fired there, plus a little story. Allied guns were few: two 3.7-inch mountain howitzers, then six
	-- Australian 25-pounders by 26 November (SECONDARY: Wikipedia, Battle of Buna-Gona), the campaign's only 105 mm "carried
	-- to the front by aircraft" and 163 tons of bombs on Buna Mission and the Old Strip (CMH, Papuan Campaign [R15]; the 500 lb
	-- bomb ESTIMATE), 81 mm mortars. Japanese: a mountain artillery battery (same) and mortars (ESTIMATE) on the Allied side.
	-- Swamp muck with the water table about 3 ft down: deeper holes hold water (CraterShape NewGuinea). JBuna uses this list.
	-- Japanese 75 mm mountain guns and 81 mm mortars on the Allied side
	{ 8180.9, 75.3, "J75" }, { 8232.3, 89.5, "J75" }, { 8252.7, 70.4, "J75" }, { 8254.5, 97.5, "J75" }, { 8242.1, 55.9, "J81" },
	{ 8338.4, 78.2, "J81" }, { 8463.3, 82.6, "J75" }, { 8289.9, 42.3, "J81" }, { 8421.3, 49.2, "J81" }, { 8551, 75, "J75" },
	{ 8627.9, 76, "J75" }, { 8434.6, 38.4, "J81" },
	-- Allied 25-pounders, 3.7-inch, the one 105 mm, 81 / 3-inch mortars and 500 lb bombs on the Japanese side
	{ 8243.7, 2.9, "UK37" }, { 8284.4, 2.4, "UK25" }, { 8376.7, -15.7, "UK25" }, { 8500.7, 7.3, "UK37" }, { 8510.5, 4.8, "UK25" },
	{ 8248.3, -50.7, "UK25" }, { 8303.8, -50, "UK37" }, { 8520.3, -45.1, "UK37" }, { 8218.3, -84, "UK25" }, { 8281.8, -85.6, "UK25" },
	{ 8386.6, -79.9, "UK37" }, { 8459.9, -69.6, "UK37" }, { 8559.8, -93.6, "UK25" }, { 8560.6, -73.1, "UK37" }, { 8561.9, -83.7, "US500" },
	{ 8628.5, -66.1, "UK25" }, { 8327.6, -113.5, "US81" }, { 8335.4, -106.6, "UK37" }, { 8345.5, -115.1, "US105" }, { 8371.7, -107.9, "UK25" },
	{ 8591.7, -98.7, "UK25" }, { 8227.2, -148.8, "UK25" }, { 8372.4, -119.5, "US105" }, { 8372.8, -154, "US81" }, { 8429.1, -125.2, "US81" },
	{ 8575.4, -173.4, "UK25" }, { 8308.9, -206, "US500" }, { 8437.1, -183.7, "US81" }, { 8321.1, -217.4, "UK37" }, { 8630.2, -202.7, "UK37" },
	{ 8181.3, -262.9, "US81" }, { 8472.8, -242.1, "UK25" }, { 8576.4, -273.9, "US81" },
}

M.JPeleliu = {
	-- Peleliu, September 1944 (Rising Sun 4; batch 4, 13 Dec 2026, Tools.MapCraterConvert): the old ShellCrater spots where
	-- the checker allows (9 sat on coral outcrops), sized by who fired there. The player is Japan, camp at +Z (YAW_FRONT turns
	-- the lines round). The three-day bombardment by Pennsylvania, Maryland, Mississippi, Tennessee and Idaho, the cruisers
	-- Indianapolis, Louisville, Minneapolis, Portland, Cleveland, Denver and Honolulu, and the carriers' air strikes (SECONDARY:
	-- Wikipedia, Battle of Peleliu; bomb weights ESTIMATE), then the Marines' light artillery (Gayle, Bloody Beaches [R21];
	-- calibres ESTIMATE): on the Japanese side (z > 0) and on the airfield and beaches before the landing. Japanese 75 mm guns
	-- and the 'very heavy' 141 mm mortars (Gayle) on the American beachhead (z < 0). Hard coral: small, shallow holes (Coral).
	-- US Navy 5-, 6-, 8-, 14- and 16-inch, carrier bombs and Marine 75 / 105 mm
	{ 9389.9, 360.6, "N14" }, { 9475.7, 304.3, "US500" }, { 9478.2, 242.6, "US105" }, { 9720.3, 247.1, "US105" }, { 9759.7, 207.6, "N8" },
	{ 9792.7, 196.1, "N6" }, { 9406.3, 131, "N6" }, { 9478.2, 152.8, "US1000" }, { 9505.1, 73.8, "N5" }, { 9532.5, 92.4, "N6" },
	{ 9539.1, 80.6, "N8" }, { 9676.3, 89, "N8" }, { 9698.1, 96.9, "N5" }, { 9429.6, 63.6, "N6" }, { 9489.1, 52.9, "N8" },
	{ 9440.2, 21.1, "US500" }, { 9520.3, 27.2, "US105" }, { 9561.7, 49.4, "N5" }, { 9571.3, 14, "N8" }, { 9708.6, -11.7, "N8" },
	{ 9712.8, 7.6, "US105" }, { 9715.3, -2.5, "US105" }, { 9768.6, 9.4, "N8" }, { 9783, 12.6, "N8" }, { 9370.9, -29.1, "US105" },
	{ 9817.8, -4.3, "US105" }, { 9764.9, -54.9, "US1000" }, { 9770.8, -26.2, "N5" }, { 9632.9, -103.1, "N8" }, { 9404.9, -161.8, "N8" },
	{ 9707.4, -146.6, "N5" }, { 9447.1, -181.1, "N8" }, { 9453.6, -174.8, "N8" }, { 9748.1, -169.5, "US500" }, { 9826.8, -154.1, "US105" },
	{ 9366.4, -271.9, "US105" }, { 9406.4, -242.5, "US105" }, { 9513.7, -277.3, "N8" }, { 9546.4, -280.4, "N16" }, { 9581.6, -282, "N6" },
	{ 9637.6, -272.3, "N8" }, { 9757.6, -279.1, "US105" }, { 9823.2, -281.3, "N16" },
	-- Japanese 75 mm guns, 81 mm and 141 mm mortars on the American beachhead
	{ 9432.6, -31.8, "J75" }, { 9451.6, -2.6, "J75" }, { 9452.6, -13.3, "J75" }, { 9489.7, -19, "J75" }, { 9509.9, -14.9, "J141" },
	{ 9622.3, -2.2, "J75" }, { 9786.2, -14.3, "J75" }, { 9372.2, -78.5, "J75" }, { 9694.4, -50.8, "J75" }, { 9826.9, -46.9, "J75" },
	{ 9420.1, -84.3, "J75" }, { 9448.8, -64.2, "J141" }, { 9650.2, -79.6, "J81" }, { 9673.5, -61.6, "J75" }, { 9411.4, -116.6, "J75" },
	{ 9496, -110.8, "J75" }, { 9522.9, -91.3, "J75" }, { 9535.6, -93.8, "J75" }, { 9547.6, -100.3, "J75" }, { 9645.4, -97.4, "J75" },
	{ 9770.3, -87.1, "J75" }, { 9777.6, -110.1, "J75" }, { 9786.6, -139.9, "J75" }, { 9431.7, -195.3, "J75" }, { 9585.2, -185.7, "J75" },
	{ 9375.8, -246.5, "J75" }, { 9479.5, -224.4, "J141" }, { 9525.8, -226.2, "J75" }, { 9573.4, -227.1, "J75" }, { 9621.7, -223.3, "J75" },
	{ 9643.4, -212.2, "J75" }, { 9657.7, -224.7, "J75" }, { 9716.3, -213.8, "J75" }, { 9827.9, -225.7, "J75" }, { 9520.4, -280.3, "J75" },
}

M.JSaipan = {
	-- Saipan, the night attack of 16-17 June 1944 (Rising Sun 3; batch 4, 13 Dec 2026, Tools.MapCraterConvert): the old
	-- ShellCrater spots where the checker allows, plus a story layout. The player is Japan, camp at +Z (YAW_FRONT). On the
	-- Japanese side: the bombardment of 13-14 June, "seven fast battleships" then "seven older battleships" (16- and 14-inch),
	-- destroyers' 5-inch, and the Marines' 75 / 105 mm on the attack's line (calibres ESTIMATE). On the American beachhead:
	-- the "24 105-mm howitzers and 30 75-mm field pieces" round the beaches (SECONDARY: Wikipedia, Battle of Saipan; the
	-- attack: about 35 tanks, broken up by bazookas, 37 mm guns and Shermans). Red-brown earth over coral (H3 [R11]).
	-- US Navy 5-, 14- and 16-inch and Marine 75 / 105 mm on the Japanese side
	{ 8878.1, 388.9, "US75" }, { 8811, 324.4, "N16" }, { 9178.9, 333.7, "US75" }, { 9047.5, 269.8, "N14" }, { 9060.1, 245.7, "N14" },
	{ 9064.3, 273, "N16" }, { 9064.3, 264.4, "US105" }, { 9071, 234.4, "N5" }, { 9090.8, 261.5, "N16" }, { 8903.7, 205.1, "N5" },
	{ 8960.4, 213.4, "N5" }, { 9039.7, 212.1, "US105" }, { 8859.1, 180.7, "N5" }, { 9044.8, 195.4, "N5" }, { 9072.7, 185.9, "N5" },
	{ 9083.3, 208.5, "N5" }, { 8895.1, 149, "N5" }, { 8942.1, 164.7, "N5" }, { 9166.7, 170.3, "N14" }, { 9210.3, 129.5, "US105" },
	{ 8959.5, 50.8, "US75" }, { 9040.4, 67.3, "US105" }, { 9042.1, 47.3, "US75" }, { 9045, 38.2, "US75" }, { 9050.4, 38.1, "US105" },
	{ 9061.9, 58, "US105" }, { 9065.5, 68.4, "US75" }, { 9131.6, 49.9, "US105" },
	-- Japanese 10 cm howitzers and 75 mm field guns on the American beachhead
	{ 8918.7, -59.9, "J75" }, { 8965.4, -38.5, "J75" }, { 8985.9, -41.3, "J75" }, { 8989.1, -64.1, "J75" }, { 9006.2, -53.1, "J75" },
	{ 8947.6, -94.5, "J105" }, { 9070, -76.6, "J75" }, { 8928.5, -139.2, "J105" }, { 8959.7, -117.2, "J105" }, { 9163.7, -105.6, "J105" },
	{ 8969.3, -136.7, "J105" }, { 9074.8, -117, "J105" }, { 9000.4, -156.4, "J105" },
}

M.JIwoJima = {
	-- Iwo Jima, February 1945 (Rising Sun 7; batch 4, 13 Dec 2026, Tools.MapCraterConvert): the old ShellCrater spots where
	-- the checker allows (19 sat on basalt outcrops), sized by who fired there. The player is Japan, camp at +Z (YAW_FRONT).
	-- "The longest and most intense preliminary bombardments in the Pacific Theater" (SECONDARY: Wikipedia, Battle of Iwo
	-- Jima): USS New York's 14-inch, the cruisers' 8-inch (Pensacola), destroyers' 5-inch and months of air raids (bomb weight
	-- ESTIMATE), then the Marine artillery regiments' 105 / 155 mm (calibres ESTIMATE), on the Japanese side and on the beaches
	-- before the landing. Japanese guns and mortars from "hundreds of hidden artillery and mortar positions" (same; calibres
	-- ESTIMATE; the 320 mm spigot mortar left out, its crater size unknown) on the American beachhead. Soft black volcanic ash:
	-- wide holes that slump (CraterShape Ash; the black sand digs as ash too).
	-- US Navy 5-, 8- and 14-inch, air raids and Marine 105 / 155 mm
	{ 11320.9, 405.6, "US105" }, { 11365.1, 399.9, "US105" }, { 11537.3, 390.2, "US105" }, { 11569.4, 397.8, "US105" }, { 11348.9, 305.6, "US155" },
	{ 11606.6, 313.8, "US500" }, { 11502.2, 189.3, "N5" }, { 11540, 206.4, "N14" }, { 11306.5, 91.8, "US105" }, { 11308, 65.6, "N5" },
	{ 11411.8, 92.5, "US105" }, { 11629, 93, "N5" }, { 11355.8, 59.1, "US105" }, { 11435.1, 51.5, "US155" }, { 11514, 61.2, "US105" },
	{ 11581.1, 68.6, "N5" }, { 11629.5, 62.7, "N5" }, { 11177.3, 0.4, "US105" }, { 11357.9, 26, "US105" }, { 11420.2, 21.8, "US105" },
	{ 11430.3, 21.9, "US105" }, { 11437.7, 26.1, "US105" }, { 11620.5, 6.9, "US105" }, { 11244.4, -54.7, "US155" }, { 11322.2, -53.2, "US105" },
	{ 11323.2, -61.9, "US105" }, { 11332.5, -52.7, "N5" }, { 11381.7, -40.7, "US105" }, { 11518.8, -54.9, "US105" }, { 11180.1, -164.4, "N5" },
	{ 11290.8, -143.2, "US105" }, { 11368.1, -155.7, "US105" }, { 11379.8, -132.3, "N8" }, { 11440.1, -145.3, "US105" }, { 11568.3, -116.5, "N8" },
	{ 11179.9, -175.8, "US155" }, { 11487.1, -159.5, "US105" }, { 11565.7, -167.2, "US155" }, { 11574, -162.6, "US105" }, { 11631.7, -146.3, "US105" },
	{ 11290.6, -197.2, "N5" }, { 11298.3, -214, "US105" }, { 11379, -187.6, "N14" }, { 11419.8, -207.2, "US105" }, { 11457, -192, "N14" },
	{ 11520.2, -195.6, "US155" }, { 11544.4, -191.1, "US155" }, { 11238.4, -239.5, "US105" }, { 11458.3, -237, "US105" }, { 11551.1, -225, "US155" },
	{ 11554.3, -210.2, "US105" }, { 11568.9, -224.8, "N5" }, { 11626.7, -221.8, "US155" }, { 11253, -282.9, "US105" }, { 11340.7, -279.1, "N5" },
	{ 11588.1, -279.3, "N5" },
	-- Japanese 15 cm and 75 mm guns and 81 mm mortars on the American beachhead
	{ 11208, -45, "J81" }, { 11227.1, -30.3, "J75" }, { 11241.2, -20.5, "J75" }, { 11352.6, -19, "J75" }, { 11546.3, -24.7, "J150" },
	{ 11574.9, -15, "J75" }, { 11582.2, -14.9, "J81" }, { 11238.6, -66, "J150" }, { 11384.9, -50.4, "J150" }, { 11245.4, -103, "J81" },
	{ 11289.6, -90, "J75" }, { 11291.2, -99.1, "J150" }, { 11296.5, -82.6, "J75" }, { 11298.4, -91.6, "J150" }, { 11356.4, -99.9, "J75" },
	{ 11356.6, -88, "J150" }, { 11498.3, -62.4, "J81" }, { 11567.8, -67, "J81" }, { 11167.4, -130.8, "J150" }, { 11387.2, -136.9, "J81" },
	{ 11451.4, -110.8, "J75" }, { 11163.9, -144.3, "J150" }, { 11173.6, -151.2, "J75" }, { 11209.2, -144, "J75" }, { 11234.3, -164.2, "J150" },
	{ 11330.3, -151, "J75" }, { 11382.6, -146.4, "J75" }, { 11420.2, -148.2, "J150" }, { 11440.1, -151.4, "J150" }, { 11230.7, -185.9, "J75" },
	{ 11555.9, -160.6, "J81" }, { 11571, -176.9, "J75" }, { 11282.7, -224.1, "J75" }, { 11296.5, -205.4, "J75" }, { 11300.9, -222.2, "J150" },
	{ 11310.4, -220.1, "J81" }, { 11313.6, -205.2, "J81" }, { 11337.1, -222.5, "J75" }, { 11345, -207.1, "J75" }, { 11355.1, -197.7, "J75" },
	{ 11372.8, -233.6, "J75" }, { 11374.1, -246, "J150" }, { 11521.4, -224.6, "J75" }, { 11556.2, -239.1, "J75" }, { 11559.4, -227.4, "J75" },
	{ 11577.3, -241.6, "J75" }, { 11590.2, -217.7, "J75" }, { 11375.3, -280.3, "J75" }, { 11379, -273.2, "J75" }, { 11630.4, -252.7, "J75" },
	{ 11451.1, -283.7, "J81" }, { 11548.6, -272.9, "J81" },
}

M.JLeyte = {
	-- Leyte, October 1944 (Rising Sun 5; batch 5, 13 Dec 2026, Tools.MapCraterConvert): the old ShellCrater spots where the
	-- checker allows (paddy water, bunkers and slopes refused 10), and a story layout. The player is Japan, camp at +Z.
	-- Inland in Leyte Valley (Dagami, Buri and Bayug airstrips): the US Sixth Army's 105 / 155 mm and 81 mm mortars on the
	-- Japanese side, a carrier-strike bomb on the Buri strip (bomb weight ESTIMATE); no naval rounds this far inland (the six
	-- battleships fired area fire on the beaches; CMH, Cannon, Leyte: The Return to the Philippines, ch. 4). Japanese 75 mm
	-- guns and mortars ("artillery and mortar fire", same) on the American side. Paddy mud: "Rarely is the water level more
	-- than a few inches below the surface" and "thirty-five inches in forty days" of rain (same), so a crater from 0.6 deep
	-- holds water (CraterShape JLeyte).
	-- US 105 / 155 mm, 81 mm mortars and a carrier bomb on the Japanese side
	{ 10294, 432.4, "US81" }, { 9997.6, 367.6, "US81" }, { 10099.7, 358.1, "US81" }, { 10363.3, 378.5, "US81" }, { 10174.8, 287.4, "US155" },
	{ 10240.9, 264.8, "US105" }, { 10270.3, 198.4, "US105" }, { 10090.2, 152, "US105" }, { 10172.5, 139.2, "US105" }, { 10232.3, 139.5, "US81" },
	{ 10109.5, 71.3, "US81" }, { 10122.3, 68.8, "US155" }, { 10149.4, 81.1, "US81" }, { 10163.4, 59.8, "US155" }, { 10200.2, 59.3, "US105" },
	{ 10229.7, 80.2, "US155" }, { 10291, 77, "US155" }, { 10418.5, 61.2, "US105" }, { 10084.7, 1.8, "US105" }, { 10159.6, 5, "US81" },
	{ 10376.7, 3.5, "US105" }, { 10028.3, -54.9, "US105" }, { 10032.7, -73.5, "US105" }, { 10348.9, -51.6, "US500" }, { 10081.1, -107.8, "US155" },
	{ 10181.8, -237.7, "US81" },
	-- Japanese 75 mm guns and mortars on the American side
	{ 10091.7, -2.9, "J81" }, { 10013.6, -77.8, "J81" }, { 10146.2, -67.3, "J75" }, { 10197.8, -69.7, "J75" }, { 10206.9, -67.5, "J81" },
	{ 10359.1, -56.1, "J81" }, { 10094.4, -104.7, "J81" }, { 10152.3, -78.5, "J81" }, { 10176.2, -88.3, "J75" }, { 10186.2, -97.7, "J75" },
	{ 10231.5, -77.4, "J81" }, { 10304.3, -76.2, "J75" }, { 10233.1, -131.4, "J81" }, { 10247.4, -111.4, "J75" }, { 10273.1, -135.3, "J81" },
	{ 10373, -144.1, "J81" }, { 10427.8, -152.2, "J75" }, { 10296.5, -184.4, "J81" }, { 10305.8, -271.3, "J75" },
}

M.JLuzon = {
	-- Manila, early 1945 (Rising Sun 6, "San Manuel and Manila"; batch 5, 13 Dec 2026, Tools.MapCraterConvert): the old
	-- ShellCrater spots where the checker allows, and a story layout. The player is Japan, camp at +Z. The map is Manila (Rizal
	-- Avenue, Intramuros, Binondo); the Battle of Manila ran 3 February - 3 March 1945, and MacArthur at first "largely forbade
	-- the use of U.S. artillery and air support", then the Americans shelled the city "from 240mm howitzers down" (SECONDARY:
	-- Wikipedia, Battle of Manila (1945), quoting R. R. Smith, Triumph in the Philippines). So: no bomb craters; US 105 / 155 mm
	-- (the division artillery calibres; no 240 mm round here) and 81 mm mortars on the Japanese side. The defenders' "artillery
	-- and heavy mortars" (same; calibres ESTIMATE: 75 / 105 mm, 81 mm) on the American side. Mostly paved ground: small, chipped
	-- holes (Paved soil).
	-- US 105 / 155 mm and 81 mm mortars on the Japanese side
	{ 10715.7, 429.2, "US105" }, { 10869.6, 388.2, "US105" }, { 10968.3, 409.7, "US81" }, { 10996.5, 431.9, "US81" }, { 10753.2, 315.6, "US105" },
	{ 10613.2, 282.7, "US155" }, { 10660.3, 220.4, "US155" }, { 10759.9, 196.3, "US105" }, { 10889.4, 199.7, "US105" }, { 10698.8, 55.6, "US155" },
	{ 10734.4, 73.5, "US105" }, { 10762.8, 83.3, "US81" }, { 10804.6, 85.1, "US105" }, { 10819.4, 69.6, "US105" }, { 10821.2, 73.1, "US81" },
	{ 10867.2, 80.9, "US81" }, { 10972.2, 88.4, "US81" }, { 10576.2, 20, "US105" }, { 10623.4, 19.3, "US155" }, { 10633.8, 6.6, "US105" },
	{ 10702.4, 7.8, "US155" }, { 10973.4, -23.3, "US155" }, { 10855.3, -93, "US105" }, { 10692.3, -136.7, "US105" }, { 10875.1, -277, "US155" },
	{ 11028.2, -250.9, "US105" },
	-- Japanese 75 / 105 mm and mortars on the American line (Intramuros, the Post Office, Binondo)
	{ 10620.2, -26.8, "J75" }, { 10646.8, -29.6, "J81" }, { 10765.7, -29.5, "J75" }, { 10795.5, -20.3, "J75" }, { 10805.2, -19.8, "J81" },
	{ 10838.8, -29.3, "J75" }, { 10915.3, -15.6, "J81" }, { 10581.5, -75.7, "J81" }, { 10680.5, -82.8, "J75" }, { 10708.7, -63.7, "J75" },
	{ 10759.1, -61.2, "J81" }, { 10959.4, -50.7, "J75" }, { 10651, -101.7, "J81" }, { 10891.6, -112.9, "J75" }, { 10633.4, -145.6, "J75" },
	{ 10578.8, -176.3, "J75" }, { 10732.4, -149.5, "J81" }, { 10946.7, -147.8, "J81" }, { 10712.3, -201.8, "J105" }, { 10904.8, -182.3, "J81" },
	{ 10958.2, -169.4, "J81" }, { 10631.3, -240.9, "J81" }, { 10640.2, -235.3, "J75" }, { 10737, -212.8, "J105" }, { 10979, -189.6, "J81" },
	{ 10912.8, -223.3, "J105" }, { 10693.6, -276.5, "J81" },
}

M.JKyushu = {
	-- Operation Olympic, Miyazaki, November 1945 - WHAT IF (Rising Sun 9; batch 5, 13 Dec 2026, Tools.MapCraterConvert): the
	-- old ShellCrater spots where the checker allows (paddy dikes, slopes and props refused 8), and a story layout. The player is
	-- Japan, camp at +Z; the American beachhead (Hyuga Beach) at -Z. Olympic was to land the Sixth Army at Miyazaki, Ariake and
	-- Kushikino on 1 November 1945 (SECONDARY: Wikipedia, Operation Downfall). The rounds are ESTIMATE, as for any landing of
	-- 1944-45: naval 5-, 8- and 14-inch fire and US 105 / 155 mm and 81 mm mortars on the Japanese side; Japanese 75 / 105 /
	-- 150 mm and 81 mm mortars on the beachhead. Soil: the pale shirasu pumice-flow deposit that covers over half of southern
	-- Kyushu (SECONDARY: Wikipedia, Shirasu-Daichi), CraterShape JKyushu (Sand).
	-- US Navy 5-, 8- and 14-inch, US 105 / 155 mm and 81 mm mortars on the Japanese side
	{ 12196.8, 433.3, "US105" }, { 11844.9, 400.2, "US81" }, { 12079.1, 341.9, "N8" }, { 12211.5, 286.1, "N5" }, { 12088.1, 233, "US81" },
	{ 12171.1, 238.9, "US81" }, { 11878.8, 175.8, "US81" }, { 12098.9, 202.1, "N8" }, { 11885.5, 127, "N5" }, { 12028.4, 148.7, "US81" },
	{ 11816.8, 85.8, "US81" }, { 11911.5, 91.3, "N14" }, { 11934.4, 72, "US155" }, { 11951.7, 78.9, "US81" }, { 11779.2, 41.7, "US105" },
	{ 12011, 61.3, "US81" }, { 12018, 58.9, "US105" }, { 12067.3, 71.1, "US81" }, { 12096.3, 68.3, "US155" }, { 11965, 25.3, "US105" },
	{ 11986.3, 19.7, "US105" }, { 11877.9, -55.3, "US105" }, { 12112.8, -44.6, "N14" }, { 12222, -20.3, "US105" }, { 11894.5, -78.6, "N8" },
	{ 11979.4, -146.2, "N5" }, { 11931.5, -220.7, "US81" }, { 11930.6, -283.1, "US81" },
	-- Japanese 75 / 105 / 150 mm guns and 81 mm mortars on the American beachhead
	{ 11896, -3, "J75" }, { 11836.2, -34.6, "J75" }, { 11909.9, -6.7, "J75" }, { 11883.5, -46, "J105" }, { 12032.2, -17.3, "J81" },
	{ 12108, -8.6, "J75" }, { 12171.2, -8.6, "J81" }, { 12189.2, -25.2, "J105" }, { 11924.7, -71, "J75" }, { 11925.8, -90.2, "J75" },
	{ 11954.6, -88.7, "J105" }, { 11964.2, -87.8, "J81" }, { 11987.1, -58, "J75" }, { 12092.1, -62.5, "J81" }, { 12017.5, -115.2, "J81" },
	{ 12022.4, -111.2, "J105" }, { 12032.4, -107.1, "J81" }, { 12036.7, -120.6, "J81" }, { 12040.9, -110.4, "J81" }, { 12099.6, -106.9, "J105" },
	{ 12187.1, -87.4, "J81" }, { 11851.9, -148.1, "J150" }, { 12100.7, -154.7, "J81" }, { 11944.9, -192.7, "J81" }, { 11965, -184.8, "J150" },
	{ 11971.3, -208.1, "J81" }, { 12016.7, -231.5, "J105" }, { 12043.1, -212.6, "J75" }, { 12111.1, -208.4, "J81" }, { 12121.8, -203.9, "J81" },
	{ 12224.6, -197.2, "J81" }, { 12230.1, -191.1, "J75" }, { 12231.9, -198.9, "J75" }, { 11855.2, -240.7, "J81" }, { 12031.8, -235.7, "J75" },
	{ 12183.9, -228, "J81" }, { 12166.9, -275, "J75" }, { 12231.7, -254.9, "J75" },
}

M.JNagasaki = {
	-- Nagasaki, December 1945 - WHAT IF, no atomic bomb (Rising Sun 10; batch 5, 13 Dec 2026, Tools.MapCraterConvert): the old
	-- ShellCrater spots where the checker allows (7 on slopes refused), and the real raid's bombs. The player is Japan, camp at +Z.
	-- No crater stands for the atomic bombing (Director, 13 Dec 2026). Before August 1945 Nagasaki "was bombed on a small scale
	-- five times"; on 1 August "a number of conventional high-explosive bombs" fell, and "several hit the Mitsubishi Steel and
	-- Arms Works" (SECONDARY: Wikipedia, Atomic bombings of Hiroshima and Nagasaki); the July raids were B-24s and B-25s
	-- (SECONDARY: Pacific Wrecks, Nagasaki). So three bomb craters by the Mitsubishi Steel Works (bomb weight ESTIMATE), and the
	-- rest is the what-if street fighting: US 105 / 155 mm and 81 mm mortars on the Japanese side, Japanese 75 / 105 mm and
	-- mortars on the American side (calibres ESTIMATE). Mostly paved city ground: small, chipped holes (Paved soil).
	-- the real 1 August 1945 raid: high-explosive bombs by the Mitsubishi Steel and Arms Works
	{ 12538, 80, "US500" }, { 12498, 40, "US500" }, { 12498, 58, "US500" },
	-- US 105 / 155 mm and 81 mm mortars on the Japanese side
	{ 12429.8, 432, "US81" }, { 12472.3, 394.9, "US105" }, { 12535.3, 401.1, "US105" }, { 12497.3, 355.4, "US105" }, { 12601.4, 359.2, "US105" },
	{ 12793.4, 283.4, "US81" }, { 12668.2, 144.4, "US105" }, { 12742.9, 128.5, "US81" }, { 12787, 68.4, "US81" }, { 12793.3, 76, "US155" },
	{ 12371.5, -163.8, "US81" }, { 12444.9, -150.6, "US105" }, { 12519.2, -199.7, "US105" }, { 12830.4, -175.9, "US105" }, { 12687.6, -228.7, "US155" },
	{ 12404.7, -279.7, "US81" }, { 12690.4, -275.3, "US105" },
	-- Japanese 75 / 105 mm and mortars on the American side
	{ 12411.5, -22.1, "J75" }, { 12451.1, -56.8, "J81" }, { 12784.5, -45.7, "J75" }, { 12494.2, -92.8, "J105" }, { 12531.5, -78.8, "J75" },
	{ 12763.9, -54.8, "J105" }, { 12445.4, -111.1, "J81" }, { 12520.6, -117.4, "J75" }, { 12586.8, -138, "J81" }, { 12669.9, -152.5, "J81" },
	{ 12453.2, -185.9, "J81" }, { 12557.3, -188, "J81" }, { 12778, -167.4, "J105" }, { 12415.3, -234.2, "J105" }, { 12491.1, -219, "J75" },
	{ 12522, -276.2, "J75" }, { 12585.1, -283.1, "J75" }, { 12610.5, -281.8, "J75" }, { 12666.6, -278.9, "J105" },
}

M.JHiroshima = {
	-- Hiroshima, January 1946 - WHAT IF, no atomic bomb (Rising Sun 11; batch 5, 13 Dec 2026, Tools.MapCraterConvert): the old
	-- ShellCrater spots where the checker allows (one by a kerb dropped). The player is Japan, camp at +Z. No crater stands for the atomic bombing
	-- (Director, 13 Dec 2026), and none for air raids either: Hiroshima "was the second largest city in Japan after Kyoto that was
	-- still undamaged by air raids", and on 3 July 1945 it was placed "off limits to bombers" (SECONDARY: Wikipedia, Atomic
	-- bombings of Hiroshima and Nagasaki). Every crater is the what-if street fighting: US 105 / 155 mm and 81 mm mortars on the
	-- Japanese side, Japanese 75 / 105 / 150 mm and mortars on the American side (calibres ESTIMATE). Paved city ground and the
	-- Ota delta's granite sand (CraterShape JHiroshima).
	-- US 105 / 155 mm and 81 mm mortars on the Japanese side
	{ 12992.1, 419.4, "US81" }, { 13312.2, 367.8, "US105" }, { 13366.3, 370, "US81" }, { 13023.4, 218.7, "US105" }, { 13079.9, 224.2, "US105" },
	{ 13067.2, 179.6, "US105" }, { 12993.3, 139.9, "US81" }, { 13068.4, 168.9, "US105" }, { 13031.5, 127, "US105" },
	{ 13356.3, 173.9, "US105" }, { 13174.5, 94.7, "US155" }, { 13229.3, 93.2, "US105" }, { 13296.9, 95.3, "US105" }, { 13394.7, 82.5, "US105" },
	{ 13315.8, 43.3, "US105" }, { 13015.4, 4.9, "US105" }, { 13010.5, -109.9, "US105" }, { 13121.4, -119.8, "US105" }, { 13212, -115, "US105" },
	{ 13013.3, -155.2, "US105" }, { 13211.9, -148, "US105" }, { 13320.5, -120.4, "US81" }, { 13220.6, -181.9, "US81" }, { 13345.3, -165.8, "US105" },
	{ 13116.3, -219.2, "US81" }, { 13060, -275.2, "US105" }, { 13311.2, -278, "US105" }, { 13423.8, -278.4, "US81" },
	-- Japanese 75 / 105 / 150 mm and mortars on the American side
	{ 12976.5, -60.2, "J81" }, { 13010.5, -64.7, "J81" }, { 12974.1, -120.2, "J81" }, { 13042.2, -95.7, "J75" }, { 13270.3, -68.1, "J105" },
	{ 13241.5, -119.2, "J150" }, { 13011, -167.1, "J75" }, { 13020.7, -159.7, "J75" }, { 13010.3, -215.9, "J81" }, { 13025.7, -185.9, "J150" },
	{ 13109, -181.5, "J105" }, { 13097.8, -223.6, "J75" }, { 13125.4, -209.9, "J75" }, { 13129.1, -184.7, "J75" }, { 13168.3, -205.3, "J81" },
	{ 13293.8, -248.1, "J81" },
}

M.JTokyo = {
	-- Operation Coronet, Tokyo, March 1946 - WHAT IF (Rising Sun 12; batch 5, 13 Dec 2026, Tools.MapCraterConvert): KEPT LIGHT,
	-- 34 craters on 123 old spots (Director, 13 Dec 2026). Why: the city on this map is the one the 1945 fire raids burned out
	-- (the BurntPlot ruins). The 10 March 1945 raid dropped M47 napalm bombs and M69 incendiary clusters, 1,665 short tons, and
	-- burned out 15.8 square miles (SECONDARY: Wikipedia, Bombing of Tokyo (10 March 1945)): an incendiary leaves ash and burnt
	-- plots, not craters. So no bomb craters and no naval rounds; only the what-if ground fighting a year later, thinner than on the
	-- other fronts: one road hole in six kept as a mortar hole, half the old craters kept as US 105 / 155 mm and 81 mm mortar
	-- fire on the Japanese side and Japanese 75 mm and 81 mm mortar fire on the American side (calibres ESTIMATE). Coronet was
	-- to land on the Kanto Plain, 1 March 1946 (SECONDARY: Wikipedia, Operation Downfall). Soil: red-brown Kanto loam under
	-- ash and burnt timber (CraterShape JTokyo).
	-- US 105 / 155 mm and 81 mm mortars on the Japanese side
	{ 13597.9, 384, "US81" }, { 13791, 406.9, "US81" }, { 13674.6, 283.1, "US105" }, { 13757.3, 283.7, "US81" }, { 13806.6, 270.1, "US81" },
	{ 13893.3, 270.3, "US81" }, { 13663.9, 81.4, "US81" }, { 13816.8, 83, "US105" }, { 13877, 74, "US105" }, { 13961.2, 61.1, "US105" },
	{ 13575.6, 30, "US105" }, { 13592.6, 1.3, "US81" }, { 13797.9, -3.4, "US81" }, { 13619.5, -95.9, "US105" }, { 13777.7, -69.8, "US81" },
	{ 13711.9, -201.3, "US155" }, { 13912.4, -224.2, "US105" },
	-- Japanese 75 mm and 81 mm mortars on the American side
	{ 13665.4, -17.3, "J81" }, { 13888.1, -36.8, "J81" }, { 13949.6, -51.1, "J81" }, { 13959.5, -39, "J81" }, { 13956.8, -73.4, "J75" },
	{ 13823.1, -181.2, "J81" }, { 13861, -171, "J81" }, { 13964.4, -144.5, "J81" }, { 13953.6, -175.3, "J81" }, { 13972.8, -158.9, "J81" },
	{ 13736.8, -191.2, "J81" }, { 13635.8, -257.4, "J81" }, { 13842.6, -260.6, "J81" }, { 13990, -262.2, "J81" }, { 14031, -239.9, "J81" },
	{ 13707.3, -280, "J75" }, { 13851.9, -278, "J75" },
}

M.Normandy = {
	-- The bocage before Saint-Lo, July 1944 (batch 5, 13 Dec 2026, Tools.MapCraterConvert): the 5 old dressing craters where the
	-- checker allows (2 sat on Expansion slabs), and a story layout. The US camp is at +Z, the German line at -Z (default YAW).
	-- "The battle of the hedgerows", 7-19 July 1944; "Martainville hill was continuously showered by German artillery" and the
	-- 29th Division's Major Howie was killed by "a mortar shell explosion"; the American bombardment destroyed up to 95% of
	-- Saint-Lo (SECONDARY: Wikipedia, Battle of Saint-Lo). So: German 8 cm mortars and 10.5 cm on the American start line and
	-- the hedgerow lanes, US 105 / 155 mm and 81 mm mortars on the German line and on the outskirts of Saint-Lo (calibres: the
	-- standard divisional pieces, ESTIMATE). Brown loam over grey-brown clay (CraterShape Normandy, Loam).
	-- German 8 cm mortars and 10.5 cm on the American start line and the hedgerow lanes
	{ 4114.5, 54.9, "M81" }, { 4175.4, 61.6, "L105" }, { 4179.1, 55.1, "M81" }, { 4180.5, 83.2, "L105" }, { 4156.3, 49.5, "M81" },
	{ 4181.2, 50.8, "M81" }, { 4200.2, 40, "M81" }, { 4213.6, 51.5, "M81" }, { 4227.4, 53.4, "L105" }, { 4247.1, 37.5, "M81" },
	-- US 105 / 155 mm and 81 mm mortars on the German line and the outskirts of Saint-Lo
	{ 4131, -20, "US105" }, { 4161, -9.9, "US81" }, { 4164.5, -1.7, "US105" }, { 4170.3, -6, "US105" }, { 4155.4, -78.3, "US105" },
	{ 4161.7, -85, "US155" }, { 4168.1, -82.6, "US155" }, { 4087.2, -119.1, "US81" }, { 4163.8, -102, "US155" }, { 4168.6, -92.5, "US105" },
	{ 4230.7, -134.8, "US155" }, { 4232.2, -111, "US155" },
}

return M

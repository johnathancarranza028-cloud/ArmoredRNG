--[[
	Topography — real-world landforms for each battlefield, sculpted in smooth Terrain on top of the flat ground slabs.
	Every area gets its own named features (hills, ridges, embankments) placed where they sit relative to the
	fighting, plus gentle rolling ground. Roads, bridges, water, buildings, flags and the base camp stay flat: the
	height fades out around them. Props, cover, fire points and hedgerows are lifted (and tilted) onto the slope.
	T.Run(areaId) -> summary.
]]
local T = {}
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local GY = 4
local CELL = 4
local M = Enum.Material

-- feature: { "hill", x, z, radius, height } | { "ridge", x1, z1, x2, z2, halfWidth, height }
local LAND = {
	Pacific = { mat = M.LeafyGrass, top = M.Mud, topH = 11, roll = 2.2, f = {
		{ "hill", -160, -235, 70, 16 },                 -- Mount Austen
		{ "ridge", 70, -40, 95, -160, 24, 8 },          -- Edson's (Bloody) Ridge, south of Henderson Field
		{ "ridge", -235, -150, -175, -60, 22, 9 },      -- the Galloping Horse
		{ "hill", -205, -262, 38, 10 },                  -- the Sea Horse
		{ "ridge", 150, -270, 235, -200, 26, 7 },        -- jungle spurs inland
	} },
	Leningrad = { mat = M.Snow, roll = 0.8, f = {
		{ "ridge", -232, -30, -232, 85, 20, 6 },          -- Pulkovo Heights
		{ "hill", 225, 70, 26, 4 },
	} },
	Paris = { mat = M.Pavement, roll = 0.6, f = {
		{ "hill", 30, -262, 55, 11 },                    -- Butte Montmartre
		{ "hill", -225, -60, 40, 6 },                    -- Chaillot / Trocadero rise
		{ "hill", 180, -200, 40, 5 },                     -- Belleville heights
	} },
	Moscow = { mat = M.Snow, roll = 2.6, f = {
		{ "ridge", -240, -255, 240, -230, 34, 10 },      -- Klin-Dmitrov ridge
		{ "hill", -190, -90, 45, 7 },                    -- Dubosekovo heights
		{ "hill", 200, -40, 40, 6 },
	} },
	Stalingrad = { mat = M.Mud, roll = 1.0, f = {
		{ "hill", 10, -215, 80, 18 },                    -- Mamayev Kurgan, Height 102
		{ "ridge", 232, -280, 232, 80, 22, 8 },          -- the high west bank above the Volga
		{ "ridge", -240, -120, -150, -260, 18, 5 },      -- spoil heaps by the Tractor Factory
	} },
	Tunisia = { mat = M.Sand, top = M.Sandstone, topH = 8, roll = 1.8, f = {
		{ "hill", -190, -215, 70, 20 },                  -- Djebel Chambi
		{ "hill", 190, -215, 66, 17 },                   -- Djebel Semmama (Kasserine Pass between)
		{ "hill", 155, -40, 42, 11 },                    -- Djebel Lessouda
		{ "hill", -150, -60, 38, 10 },                   -- Djebel Ksaira
		{ "ridge", -240, 30, -200, -40, 22, 7 },
	} },
	Kursk = { mat = M.Ground, roll = 2.0, f = {
		{ "hill", 60, -240, 75, 9 },                     -- Hill 252.2 above Prokhorovka
		{ "ridge", -230, -285, -60, -175, 30, 7 },       -- the Psel river bank
		{ "ridge", -240, -112, 240, -112, 6, 3 },        -- the railway embankment
		{ "ridge", -140, -150, -40, -210, 26, 6 },       -- Olkhovatka ridge
	} },
	DDay = { mat = M.Grass, roll = 1.2, f = {
		{ "ridge", -245, 8, 245, 8, 26, 10 },            -- the Omaha bluffs (the draws stay open)
		{ "hill", -200, -200, 50, 7 },                   -- Pointe du Hoc plateau
		{ "hill", 180, -230, 45, 6 },
	} },
	Normandy = { mat = M.Grass, roll = 2.0, f = {
		{ "hill", 150, -220, 75, 12 },                   -- Hill 192
		{ "ridge", -225, -140, -60, -205, 26, 7 },       -- Martinville Ridge
		{ "hill", -175, -255, 45, 9 },                   -- Hill 122
	} },
	Bastogne = { mat = M.Snow, roll = 2.0, f = {
		{ "ridge", -70, -265, 170, -248, 30, 8 },        -- Foy-Recogne ridge
		{ "hill", 205, -40, 50, 9 },                     -- Mardasson hill
		{ "hill", -210, -80, 45, 8 },                    -- Senonchamps
	} },
	Bulge = { mat = M.Snow, roll = 3.0, f = {
		{ "ridge", 50, -275, 240, -150, 46, 14 },        -- Elsenborn Ridge
		{ "hill", -180, -200, 55, 12 },                  -- forested Ardennes heights
		{ "hill", -205, 20, 40, 8 },
		{ "hill", 120, -60, 40, 9 },
	} },
	Berlin = { mat = M.Mud, roll = 0.7, f = {
		{ "hill", -205, -230, 45, 10 },                 -- Humboldthain flak tower and its rubble mound
		{ "ridge", -240, -128, 240, -128, 8, 3 },        -- the Spree embankment
		{ "hill", 195, -60, 40, 5 },                     -- Tiergarten rise
	} },
	-- Buna: a low, wet coastal flat - only slight rises (old dune lines near the coast, jungle knolls inland)
	NewGuinea = { mat = M.LeafyGrass, top = M.Mud, topH = 6, roll = 1.4, f = {
		{ "ridge", -230, 40, -150, -120, 26, 5 },        -- jungle knolls west of the Old Strip
		{ "ridge", 120, -270, 230, -230, 30, 4 },       -- old dune line behind Cape Endaiadere
		{ "hill", 200, 60, 36, 5 },                      -- Duropa rise
	} },
	-- Saipan: the ground rises inland (south, the Japanese side) to Hill 500 and the Fina Sisu ridge; the
	-- coastal plain to the north, toward the beaches, stays low and flat
	JSaipan = { mat = M.Grass, top = M.Mud, topH = 9, roll = 1.6, f = {
		{ "hill", -175, 70, 52, 14 },                    -- Hill 500
		{ "ridge", 160, 70, 225, -40, 30, 10 },          -- Fina Sisu ridge
		{ "hill", 210, -120, 34, 6 },                     -- the knoll above the sugar mill
		{ "ridge", -230, -40, -200, 40, 24, 7 },         -- the slope above Lake Susupe
	} },
	Okinawa = { mat = M.LeafyGrass, top = M.Mud, topH = 10, roll = 2.4, f = {
		{ "ridge", -230, -60, -120, -150, 28, 11 },      -- Kakazu Ridge
		{ "hill", 160, -150, 42, 14 },                   -- Sugar Loaf Hill
		{ "hill", 205, 30, 46, 13 },                     -- Conical Hill
		{ "ridge", -200, -268, 200, -268, 40, 16 },      -- the Shuri heights
		{ "hill", -195, 40, 36, 8 },                     -- Tombstone Ridge spur
	} },
	Vienna = { mat = M.Mud, roll = 1.4, f = {
		{ "ridge", -240, -150, 240, -150, 10, 4 },       -- the Sio canal embankment
		{ "hill", -190, -240, 60, 9 },                   -- the Velence hills
		{ "hill", 185, -60, 45, 6 },
		{ "ridge", -230, 30, -150, -60, 20, 5 },
	} },
}
-- Manila sits flat on the bay; the low rise of Santa Mesa to the east
LAND.JLuzon = { mat = M.Grass, top = M.Ground, topH = 6, roll = 0.6, f = {
	{ "hill", 200, 40, 46, 6 },
	{ "ridge", -232, 92, -180, 20, 26, 5 },
} }
-- Miyazaki: the coastal plain, the wooded foothills rising inland (south) and a knoll by the river
LAND.JKyushu = { mat = M.Grass, top = M.LeafyGrass, topH = 9, roll = 1.6, f = {
	{ "ridge", -232, 92, -150, 40, 30, 12 },
	{ "ridge", 150, 92, 232, 20, 28, 10 },
	{ "hill", 200, -180, 36, 7 },
} }
-- Nagasaki: a narrow valley city, the hills climbing steeply on both sides (Inasa to the west)
LAND.JNagasaki = { mat = M.LeafyGrass, top = M.Grass, topH = 12, roll = 1.4, f = {
	{ "ridge", -232, 90, -232, -280, 40, 18 },       -- Mount Inasa
	{ "ridge", 232, 90, 232, -280, 40, 16 },         -- the eastern hills
	{ "hill", -200, -120, 40, 10 },
} }
-- Hiroshima: the flat delta of the Ota, Hijiyama hill on the east
LAND.JHiroshima = { mat = M.Grass, top = M.LeafyGrass, topH = 8, roll = 0.6, f = {
	{ "hill", 205, -60, 44, 12 },                    -- Hijiyama
	{ "ridge", -232, 92, -232, -40, 30, 9 },
} }
-- Tokyo: flat low city; the Yamanote bluff to the west
LAND.JTokyo = { mat = M.Ground, top = M.Grass, topH = 6, roll = 0.5, f = {
	{ "ridge", -232, 92, -232, -280, 30, 7 },         -- the Yamanote bluff
	{ "hill", 200, 60, 30, 5 },                        -- Ueno hill
} }
-- Iwo Jima: the Motoyama plateau is broken ground - ridges and knobs of basalt (Hill 382, Turkey Knob,
-- the Amphitheater's rim) on the Japanese side; Mount Suribachi's cone stands far off to the north-west
LAND.JIwoJima = { mat = M.Basalt, top = M.Slate, topH = 8, roll = 2.0, f = {
	{ "hill", -205, -235, 44, 26 },                  -- Mount Suribachi, far behind the Marines
	{ "hill", -200, 70, 40, 12 },                    -- Hill 382
	{ "hill", 195, 60, 30, 10 },                     -- Turkey Knob
	{ "ridge", 140, 92, 230, -20, 22, 9 },           -- the Amphitheater's rim
	{ "ridge", -232, -20, -180, -120, 24, 6 },       -- Charlie-Dog Ridge
} }
-- Leyte: the valley floor is flat paddy land; Catmon Hill rises on the north-east and the foothills of the
-- cordillera close in on the west and south (the Japanese side)
LAND.JLeyte = { mat = M.LeafyGrass, top = M.Grass, topH = 9, roll = 1.2, f = {
	{ "hill", 200, -200, 56, 13 },                   -- Catmon Hill
	{ "ridge", -232, 90, -200, -120, 28, 10 },       -- the cordillera's foothills
	{ "ridge", 140, 92, 230, 40, 26, 8 },            -- the Dagami ridge
	{ "hill", -190, -240, 30, 5 },
} }
-- Peleliu: the airfield sits on a dead-flat coral shelf; the Umurbrogol's ridges rise sharply behind it to the
-- south-west and west (the Five Sisters, Walt and Boyd ridges), the north-east point is a low knoll
LAND.JPeleliu = { mat = M.Sand, top = M.Rock, topH = 7, roll = 0.9, f = {
	{ "ridge", -232, 92, -176, -40, 26, 11 },        -- the western spur of the Umurbrogol (the Five Sisters)
	{ "ridge", 170, 92, 228, 10, 24, 9 },            -- Walt Ridge
	{ "hill", 205, -205, 32, 5 },                     -- the knoll on the Point
	{ "hill", -200, -230, 30, 4 },                    -- the dune behind White Beach
} }
local COLORS = {
	[M.LeafyGrass] = Color3.fromRGB(62, 104, 46), [M.Grass] = Color3.fromRGB(92, 128, 62), [M.Snow] = Color3.fromRGB(232, 236, 240),
	[M.Sand] = Color3.fromRGB(210, 180, 128), [M.Sandstone] = Color3.fromRGB(176, 146, 106), [M.Mud] = Color3.fromRGB(112, 100, 86),
	[M.Ground] = Color3.fromRGB(150, 146, 88), [M.Pavement] = Color3.fromRGB(150, 146, 136),
}
local FLAT_GROUND = { Road = 2, Avenue = 2, Avenue_Walk = 1, CrossStreet = 2, Cross_Walk = 1, Bridge = 3, BridgeDeck = 3, Embankment_Road = 2,
	Embankment_Walk = 1, EmbankmentWall = 2, NorthBank_Road = 2, TramRail = 1, CampRoad = 2, Pier = 3, RiverIce = 4, Riverbed = 4, NorthBank = 1,
	SouthBank = 1, IceCrack = 2, IceHole = 2, Parapet = 2, Runway = 2, Airstrip = 2 }
local LIFT_FOLDERS = { "Props", "Barricades", "FirePoints" }
local WATERY = { Sea = true, Surf = true, LST = true, LandingCraft = true }

local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
local function segD(px, pz, ax, az, bx, bz)
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz), 0, 1)
	return math.sqrt((px - ax - dx * t) ^ 2 + (pz - az - dz * t) ^ 2), t
end

function T.Clear(id)
	local A = workspace.Areas[id]
	local O = Defs.Get(id).Origin
	local XN, ZN = A:GetAttribute("FieldXN") or 240, A:GetAttribute("FieldZN") or -290
	workspace.Terrain:FillBlock(CFrame.new(O + Vector3.new(0, 24, (ZN + 104) / 2)), Vector3.new(2 * XN + 24, 48, 104 - ZN + 24), M.Air)
end
function T.Run(id)
	local land = LAND[id]; if not land then return id .. ": no landforms" end
	local A = workspace.Areas:FindFirstChild(id); if not A then return id .. ": no area" end
	if A:GetAttribute("Topography") then return id .. ": already sculpted" end
	local O = Defs.Get(id).Origin
	local XN, ZN = A:GetAttribute("FieldXN") or 240, A:GetAttribute("FieldZN") or -290
	local x0, z0 = math.floor((-XN - 4) / CELL) * CELL, math.floor((ZN - 4) / CELL) * CELL   -- voxel-grid aligned
	local NX, NZ = math.ceil((2 * XN + 8) / CELL), math.ceil((104 - z0) / CELL)
	local function cx(i) return x0 + (i - 0.5) * CELL end
	local function cz(k) return z0 + (k - 0.5) * CELL end
	local seed = #id * 17.3
	local H = {}
	for i = 1, NX do
		local col = {}
		for k = 1, NZ do
			local x, z = cx(i), cz(k)
			local h = 0
			for _, f in land.f do
				if f[1] == "hill" then
					local d = math.sqrt((x - f[2]) ^ 2 + (z - f[3]) ^ 2) / f[4]
					if d < 1 then h = math.max(h, f[5] * (1 - d * d) ^ 2) end
				else
					local d, t = segD(x, z, f[2], f[3], f[4], f[5])
					d = d / f[6]
					if d < 1 then
						local crest = 0.85 + 0.15 * math.noise(t * 4, seed, 3.1)
						h = math.max(h, f[7] * crest * (1 - d * d) ^ 2)
					end
				end
			end
			-- knolls: rolling ground only where the noise rises well above its mean (open country stays mostly level)
			local nz = math.noise(x / 48, z / 48, seed) + 0.4 * math.noise(x / 19, z / 19, seed + 9)
			h += land.roll * 1.6 * math.max(0, nz - 0.25)
			h *= smooth((86 - z) / 16)
			col[k] = h
		end
		H[i] = col
	end
	-- keep-flat mask: distance from anything that must stay level
	local D = {}
	for i = 1, NX do D[i] = table.create(NZ, 1e9) end
	local function stamp(cf, sx, sz, pad)
		local r = math.sqrt(sx * sx + sz * sz) / 2 + pad + 14
		local p = cf.Position - O
		local i1, i2 = math.floor((p.X - r - x0) / CELL) + 1, math.ceil((p.X + r - x0) / CELL)
		local k1, k2 = math.floor((p.Z - r - z0) / CELL) + 1, math.ceil((p.Z + r - z0) / CELL)
		local flat = CFrame.new(cf.Position) * CFrame.Angles(0, select(2, cf:ToOrientation()), 0)
		for i = math.max(1, i1), math.min(NX, i2) do
			for k = math.max(1, k1), math.min(NZ, k2) do
				local l = flat:PointToObjectSpace(O + Vector3.new(cx(i), cf.Position.Y - O.Y, cz(k)))
				local ex = math.max(0, math.abs(l.X) - sx / 2)
				local ez = math.max(0, math.abs(l.Z) - sz / 2)
				local d = math.sqrt(ex * ex + ez * ez) - pad
				if d < D[i][k] then D[i][k] = d end
			end
		end
	end
	local function boxOf(o)
		if o:IsA("Model") then return o:GetBoundingBox() elseif o:IsA("BasePart") then
			local cf, s = o.CFrame, o.Size
			local R = cf.Rotation
			return cf, Vector3.new(math.abs(R.RightVector.X) * s.X + math.abs(R.UpVector.X) * s.Y + math.abs(R.LookVector.X) * s.Z, s.Y,
				math.abs(R.RightVector.Z) * s.X + math.abs(R.UpVector.Z) * s.Y + math.abs(R.LookVector.Z) * s.Z)
		end
	end
	for _, g in A.Ground:GetChildren() do
		local pad = FLAT_GROUND[g.Name]
		if pad and g:IsA("BasePart") then stamp(g.CFrame, g.Size.X, g.Size.Z, pad) end
	end
	local PASS = { Hedgerow = true, Rocks = true, Hedge = true }
	for _, b in A.Buildings:GetChildren() do
		if b:IsA("Model") and not PASS[b.Name] then local cf, s = b:GetBoundingBox(); stamp(cf, s.X, s.Z, 3) end
	end
	for _, z in A.Zones:GetChildren() do
		local a = z:FindFirstChild("Anchor")
		if a then stamp(CFrame.new(a.Position), 0, 0, 12) end
	end
	for _, v in A.TankNoGo:GetChildren() do
		if v:IsA("BasePart") and not v.Name:find("^B_") then stamp(v.CFrame, v.Size.X, v.Size.Z, 3) end
	end
	for _, p in A.Props:GetChildren() do
		if WATERY[p.Name] then local cf, s = boxOf(p); if cf then stamp(CFrame.new(cf.Position), s.X, s.Z, 6) end end
	end
	local gate = A:FindFirstChild("ExitGate")
	if gate then local cf, s = gate:GetBoundingBox(); stamp(cf, s.X, s.Z, 6) end
	local maxH, n = 0, 0
	for i = 1, NX do for k = 1, NZ do
		H[i][k] *= smooth(D[i][k] / 14)
		if H[i][k] > maxH then maxH = H[i][k] end
		if H[i][k] > 0.5 then n += 1 end
	end end
	-- write voxels
	local TER = workspace.Terrain
	for mat, c in COLORS do pcall(function() TER:SetMaterialColor(mat, c) end) end
	local NY = math.ceil((GY + maxH + 2) / CELL)
	local mats, occ = {}, {}
	for i = 1, NX do
		local mi, oi = {}, {}
		for j = 1, NY do
			local mj, oj = table.create(NZ, M.Air), table.create(NZ, 0)
			local y0 = (j - 1) * CELL
			for k = 1, NZ do
				local h = H[i][k]
				if h > 0.3 then
					local o = math.clamp((GY + h - y0) / CELL, 0, 1)
					if o > 0 then
						oj[k] = o
						mj[k] = (land.top and h >= (land.topH or 99)) and land.top or land.mat
					end
				end
			end
			mi[j], oi[j] = mj, oj
		end
		mats[i], occ[i] = mi, oi
	end
	local lo = O + Vector3.new(x0, 0, z0)
	local region = Region3.new(lo, lo + Vector3.new(NX * CELL, NY * CELL, NZ * CELL))
	TER:WriteVoxels(region, CELL, mats, occ)
	-- lift things onto the slope
	local function hAt(x, z)
		local fx, fz = (x - x0) / CELL + 0.5, (z - z0) / CELL + 0.5
		local i, k = math.floor(fx), math.floor(fz)
		local tx, tz = fx - i, fz - k
		local function g(a, b) a = math.clamp(a, 1, NX); b = math.clamp(b, 1, NZ); local v = H[a][b]; return v > 0.3 and v or 0 end
		return (g(i, k) * (1 - tx) + g(i + 1, k) * tx) * (1 - tz) + (g(i, k + 1) * (1 - tx) + g(i + 1, k + 1) * tx) * tz
	end
	local lifted, dropped = 0, 0
	local function lift(obj)
		local cf, size = boxOf(obj)
		if not cf then return end
		local p = cf.Position - O
		local h = hAt(p.X, p.Z)
		if h < 0.15 then return end
		local long = math.max(size.X, size.Z)
		if obj:IsA("Model") and long > 7 then
			local ax = (size.X >= size.Z) and cf.RightVector or cf.LookVector
			ax = Vector3.new(ax.X, 0, ax.Z)
			if ax.Magnitude < 0.1 then ax = Vector3.xAxis end
			ax = ax.Unit
			local e1, e2 = p + ax * long / 2, p - ax * long / 2
			local h1, h2 = hAt(e1.X, e1.Z), hAt(e2.X, e2.Z)
			local tilt = math.atan2(h1 - h2, long)
			local axis = ax:Cross(Vector3.yAxis)
			local c = cf.Position
			local rot = CFrame.new(c) * CFrame.fromAxisAngle(axis, -tilt) * CFrame.new(-c)
			obj:PivotTo((rot * obj:GetPivot()) + Vector3.new(0, (h1 + h2) / 2 - 0.15, 0))
		elseif obj:IsA("Model") then
			obj:PivotTo(obj:GetPivot() + Vector3.new(0, h - 0.1, 0))
		else
			obj.CFrame = obj.CFrame + Vector3.new(0, h - (obj.Name == "FirePoint" and 0 or 0.1), 0)
		end
		lifted += 1
	end
	for _, fname in LIFT_FOLDERS do
		local F = A:FindFirstChild(fname)
		if F then for _, o in F:GetChildren() do if not WATERY[o.Name] then lift(o) end end end
	end
	for _, b in A.Buildings:GetChildren() do if PASS[b.Name] then lift(b) end end
	for _, g in A.Ground:GetChildren() do
		if g:IsA("BasePart") and (g.Name == "Patch" or g.Name == "SnowPatch" or g.Name == "Crater") then
			local p = g.Position - O
			if hAt(p.X, p.Z) > 0.6 then g:Destroy(); dropped += 1 end
		end
	end
	A:SetAttribute("Topography", true)
	return string.format("%s: %d cells raised, peak %.1f studs, %d objects lifted, %d decals dropped", id, n, maxH, lifted, dropped)
end
return T

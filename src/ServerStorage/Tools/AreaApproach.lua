--[[
	AreaApproach — the countryside you fight across BEFORE the town / city of a front.
	The base camp (and everything south of the battlefield: camp, depot, rally point, camp-side boundary) moves
	back by D studs; the gap becomes open country sculpted in smooth Terrain: rolling hills, gullies, a kurgan,
	wheat fields and meadows, windbreak tree lines, a farm hamlet, a winding road up to the town, and three new
	capture zones held by dug-in infantry. The town / city itself is not touched.
	The baked Maps.<Id> module is re-baked (old grid kept cell for cell, camp rows shifted, the band shared out
	between the new zones).
	AP.Build(id, D?) -> summary. Idempotent: an area with attribute "Approach" is skipped.
	Terrain never goes below the old ground (y = 4): the river / void checks (LOW_GROUND) stay valid.
]]
local AP = {}
local B = require(script.Parent.AreaBuilder)
local Arch = require(script.Parent.Architect)
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local GY = 4
local CELL = 4
local M = Enum.Material
local SPLIT = 102          -- local z: south of this is camp side (moves back)
local FIELD_S = 104        -- the old battlefield's south edge

-- per front: the landscape and the three new zones (x, depth fraction from the town edge 0..1)
local LAND = {
	Stalingrad = {
		names = { "Gumrak Heights", "Rossoshka Balka", "Pitomnik Farm" },
		zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
		grass = M.Grass, meadow = M.LeafyGrass, field = M.Ground, low = M.Mud,
		trees = { "Oak1", "Oak2", "Oak3", "Oak5", "Birch1", "Birch2", "Birch3", "Birch5", "Pine2", "Pine5" },
		kindsFrom = "Kursk",            -- farm buildings: rural designs, not the city's
		-- { kind, x, f(depth), radius / halfwidth, height } ; gullies are cut between raised banks
		features = {
			{ "hill", -60, 0.42, 60, 13 },          -- the kurgan (an ancient burial mound): the high ground
			{ "hill", 175, 0.25, 46, 8 },
			{ "hill", -190, 0.84, 50, 9 },
			{ "ridge", -230, 0.70, -40, 0.52, 22, 7 },  -- the balka's north bank
			{ "ridge", -230, 0.86, -40, 0.70, 22, 6 },  -- and its south bank
			{ "ridge", 60, 0.95, 230, 0.80, 26, 6 },
		},
		roll = 3.2,
	},
	-- Saipan inland: the Japanese side, climbing from the plain toward Mount Tapotchau - cane and grass on
	-- rolling red-earth ground, palm groves and stands of flame trees, a planters' hamlet, gullies
	JSaipan = {
		names = { "Tsutsuuran", "Tapotchau Foothills", "Laulau Track" },
		zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
		grass = M.Grass, meadow = M.LeafyGrass, field = M.Ground, low = M.Mud,
		trees = { "Palm1", "Palm1", "Palm1", "Oak2", "Oak3" },
		kindsFrom = "JSaipan",
		features = {
			{ "hill", -90, 0.45, 64, 12 },
			{ "hill", 170, 0.3, 48, 9 },
			{ "hill", -200, 0.82, 56, 11 },
			{ "ridge", 40, 0.95, 230, 0.78, 30, 8 },
			{ "ridge", -230, 0.68, -60, 0.55, 24, 6 },
		},
		roll = 2.6,
	},
}
-- Luzon: the 2nd Tank Division's last stand - the rice-plain towns of San Manuel, Munoz and Lupao
LAND.JLuzon = {
	names = { "San Manuel", "Munoz", "Lupao" },
	zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
	grass = M.Grass, meadow = M.LeafyGrass, field = M.Mud, low = M.Mud,
	trees = { "Palm1", "Palm1", "Oak2", "Oak3" },
	kindsFrom = "JLeyte",
	features = { { "hill", -100, 0.45, 50, 8 }, { "hill", 170, 0.32, 40, 7 }, { "ridge", 40, 0.95, 230, 0.8, 26, 7 } },
	roll = 2.0,
}
-- Kyushu inland: terraced valleys and wooded hills toward the Kirishima mountains
LAND.JKyushu = {
	names = { "Kirishima Road", "Terraced Valley", "Cedar Wood" },
	zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
	grass = M.Grass, meadow = M.LeafyGrass, field = M.Mud, low = M.Mud,
	trees = { "Pine2", "Pine5", "Pine2", "Oak2", "Oak3" },
	kindsFrom = "JKyushu",
	features = { { "hill", -90, 0.45, 60, 13 }, { "hill", 170, 0.3, 48, 10 }, { "ridge", 40, 0.95, 230, 0.78, 30, 10 }, { "ridge", -230, 0.68, -60, 0.55, 24, 8 } },
	roll = 3.0,
}
LAND.JNagasaki = {
	names = { "Urakami Valley", "Michino-o Road", "Hillside Terraces" },
	zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
	grass = M.Grass, meadow = M.LeafyGrass, field = M.Mud, low = M.Mud,
	trees = { "Pine2", "Oak2", "Oak3", "Pine5" },
	kindsFrom = "JKyushu",
	features = { { "ridge", -230, 0.3, -230, 0.95, 40, 18 }, { "ridge", 230, 0.3, 230, 0.95, 40, 16 }, { "hill", 120, 0.6, 40, 10 } },
	roll = 3.0,
}
LAND.JHiroshima = {
	names = { "Yaguchi Road", "Ota Valley", "Futaba Hill" },
	zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
	grass = M.Grass, meadow = M.LeafyGrass, field = M.Mud, low = M.Mud,
	trees = { "Pine2", "Oak2", "Oak3", "Pine5" },
	kindsFrom = "JKyushu",
	features = { { "hill", 160, 0.4, 50, 12 }, { "ridge", -230, 0.6, -60, 0.5, 26, 9 }, { "hill", -170, 0.86, 44, 10 } },
	roll = 2.4,
}
LAND.JTokyo = {
	names = { "Kanto Plain", "Tama River", "Arakawa Levee" },
	zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
	grass = M.Grass, meadow = M.LeafyGrass, field = M.Mud, low = M.Mud,
	trees = { "Pine2", "Oak2", "Oak3", "Oak5" },
	kindsFrom = "JKyushu",
	features = { { "ridge", -230, 0.5, 230, 0.42, 16, 5 }, { "hill", 150, 0.8, 40, 6 } },
	roll = 1.2,
}
-- Iwo Jima's north: the "Meat Grinder" - a maze of basalt ridges, gorges and caves where the defence ended
LAND.JIwoJima = {
	names = { "The Meat Grinder", "Bloody Gorge", "Hill 362C" },
	zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
	grass = M.Basalt, meadow = M.Slate, field = M.Ground, low = M.Basalt,
	trees = { "DeadTree", "DeadTree", "DeadTree" },
	kindsFrom = "JIwoJima",
	features = {
		{ "ridge", -230, 0.42, -50, 0.34, 22, 15 },
		{ "hill", 150, 0.36, 46, 14 },
		{ "ridge", 40, 0.95, 230, 0.78, 24, 13 },       -- the walls of Bloody Gorge
		{ "ridge", 20, 0.62, 200, 0.55, 18, 11 },
		{ "hill", -170, 0.86, 44, 13 },
	},
	roll = 3.2,
}
-- Leyte inland: the road from Ormoc over the mountains - jungle ridges, gullies, a barrio in a clearing
LAND.JLeyte = {
	names = { "Ormoc Valley", "Mahonag", "Shoestring Ridge" },
	zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
	grass = M.LeafyGrass, meadow = M.Grass, field = M.Mud, low = M.Mud,
	trees = { "Palm1", "Oak2", "Oak3", "Palm1", "Oak5" },
	kindsFrom = "JLeyte",
	features = {
		{ "ridge", -230, 0.45, -60, 0.35, 26, 14 },      -- Breakneck Ridge
		{ "hill", 160, 0.4, 54, 13 },
		{ "ridge", -60, 0.95, 140, 0.8, 24, 12 },        -- Shoestring Ridge
		{ "hill", -180, 0.86, 44, 12 },
	},
	roll = 2.8,
}
-- Peleliu inland: the Umurbrogol pocket, where the Japanese held out until November - steep, broken coral
-- ridges stripped bare by the shelling, box canyons between them, scrub and splintered trees in the hollows
LAND.JPeleliu = {
	names = { "Bloody Nose Ridge", "The Horseshoe", "China Wall" },
	zones = { { 0, 0.26 }, { -150, 0.62 }, { 150, 0.58 } },
	grass = M.Grass, meadow = M.Rock, field = M.Ground, low = M.Mud,
	trees = { "Palm1", "DeadTree", "Palm1", "DeadTree", "Oak3" },
	kindsFrom = "JPeleliu",
	features = {
		{ "ridge", -230, 0.40, -70, 0.30, 22, 15 },      -- Bloody Nose Ridge
		{ "ridge", 70, 0.52, 230, 0.42, 22, 14 },        -- the far wall of the Horseshoe
		{ "hill", -160, 0.88, 46, 16 },
		{ "ridge", -40, 0.98, 120, 0.82, 20, 13 },       -- the China Wall
		{ "hill", 190, 0.85, 36, 10 },
	},
	roll = 2.2,
}
AP.LAND = LAND

-- tree and shrub models by name: Squads.CutsceneProps first, then every sub-folder of ServerStorage.TreeLibrary
-- (Palm1 lives only in TreeLibrary.Palm: looking in CutsceneProps alone missed it, and every miss used to fall
-- back to a ball-crowned B.Tree - the source of JSaipan's 113 ball trees, fixed 11 Dec 2026).
-- A name that resolves nowhere warns once and builds FALLBACK_TREE (a mesh oak), never a ball.
local SHRUBS = { "Shrub2", "Shrub4", "Shrub5", "Shrub7", "Fern1", "Fern3", "Grass2", "Plant1" }
local FALLBACK_TREE = "Oak3"
AP.SHRUBS = SHRUBS
local function findProp(name)
	local cp = game.ReplicatedStorage.Squads:FindFirstChild("CutsceneProps")
	local m = cp and cp:FindFirstChild(name)
	if m then return m, "CutsceneProps" end
	local lib = game.ServerStorage:FindFirstChild("TreeLibrary")
	if lib then
		for _, f in lib:GetChildren() do
			local q = f:FindFirstChild(name)
			if q then return q, "TreeLibrary." .. f.Name end
		end
	end
	return nil
end
AP.FindProp = findProp
local warned = {}
local function propOrFallback(name, fallback)
	local m = findProp(name)
	if m then return m end
	if not warned[name] then
		warned[name] = true
		warn("[AreaApproach] no model named '" .. tostring(name) .. "' in CutsceneProps or TreeLibrary" .. (fallback and ("; using " .. fallback) or "; skipped"))
	end
	return fallback and findProp(fallback) or nil
end
-- dry run: does every tree and shrub name a front asks for resolve? AP.CheckNames(id) -> report, missing count
function AP.CheckNames(id)
	local land = LAND[id]; if not land then return id .. ": no approach design", -1 end
	local lines, miss, seen = {}, 0, {}
	for _, list in { land.trees, SHRUBS } do
		for _, n in list do
			if not seen[n] then
				seen[n] = true
				local m, where = findProp(n)
				if not m then miss += 1 end
				table.insert(lines, n .. " -> " .. (m and where or "MISSING"))
			end
		end
	end
	return id .. ": " .. table.concat(lines, ", "), miss
end

local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
local function segD(px, pz, ax, az, bx, bz)
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz), 0, 1)
	return math.sqrt((px - ax - dx * t) ^ 2 + (pz - az - dz * t) ^ 2), t
end

function AP.Build(id, D)
	D = D or 360
	local land = LAND[id]; if not land then return id .. ": no approach design" end
	local A = workspace.Areas:FindFirstChild(id); if not A then return id .. ": no area" end
	if A:GetAttribute("Approach") then return id .. ": already has its approach" end
	local def = Defs.Get(id)
	local O = def.Origin
	local ctx = { Id = id, Def = def, O = O, F = A, Theme = B.THEMES[def.Theme] or B.THEMES.City, ZoneList = {}, Seed = #id * 7919 + 77 }
	for _, n in { "Ground", "Buildings", "Barricades", "Props", "FirePoints", "Zones", "TankNoGo", "TankWalls", "Boundary" } do
		local f = A:FindFirstChild(n); if not f then f = Instance.new("Folder"); f.Name = n; f.Parent = A end
		ctx[n] = f
	end
	local r = Random.new(ctx.Seed)
	local XN = A:GetAttribute("FieldXN") or 240
	local Z1, Z2 = FIELD_S, FIELD_S + D       -- the band: town edge .. new camp edge (local z)
	local function L(p) return p - O end
	local function depthZ(f) return Z1 + f * D end

	-- 0. the terrain camp-side (the backdrop hills behind the camp) moves back with it
	do
		local TER = workspace.Terrain
		local vx0 = math.floor((O.X - XN - 120) / CELL)
		local vx1 = math.ceil((O.X + XN + 120) / CELL)
		local vz0 = math.floor((O.Z + SPLIT) / CELL)
		local vz1 = math.ceil((O.Z + SPLIT + 520) / CELL)
		local ok, tr = pcall(function() return TER:CopyRegion(Region3int16.new(Vector3int16.new(vx0, -4, vz0), Vector3int16.new(vx1, 40, vz1))) end)
		if ok and tr then
			TER:FillBlock(CFrame.new(O + Vector3.new(0, 70, SPLIT + 260 + D / 2)), Vector3.new(2 * XN + 260, 160, 520 + D + 8), M.Air)
			TER:PasteRegion(tr, Vector3int16.new(vx0, -4, vz0 + math.floor(D / CELL)), true)
		end
	end

	-- 1. everything camp-side moves back by D
	local moved = 0
	local shift = Vector3.new(0, 0, D)
	local function pos(o) return o:IsA("Model") and o:GetPivot().Position or (o:IsA("BasePart") and o.Position) or nil end
	for _, f in A:GetChildren() do
		if f.Name == "BaseCamp" or f.Name == "SupplyDepot" then
			if f:IsA("Model") then f:PivotTo(f:GetPivot() + shift) else for _, c in f:GetChildren() do if c:IsA("Model") then c:PivotTo(c:GetPivot() + shift) elseif c:IsA("BasePart") then c.Position += shift elseif c:IsA("Folder") then for _, q in c:GetDescendants() do if q:IsA("BasePart") then q.Position += shift end end end end end
			moved += 1
		elseif f.Name ~= "ExitGate" and (f:IsA("Folder") or f:IsA("Model")) then
			for _, c in f:GetChildren() do
				local p = pos(c)
				if p and (L(p).Z > SPLIT or c.Name == "RallyPoint") then
					-- (a long side wall that runs past the old camp: stretched, not moved)
					if c:IsA("BasePart") and c.Size.Z > 120 and math.abs(c.CFrame.LookVector.Z) > 0.99 then
						c.Size += Vector3.new(0, 0, D); c.Position += shift / 2
					elseif (f.Name == "Boundary" or f.Name == "Border") and c.Name == "Berm" and math.abs(L(p).X) > 100 and L(p).Z < 125 then
						c:Destroy()                               -- old berms across the flanks beside the camp
					else
						if c:IsA("Model") then c:PivotTo(c:GetPivot() + shift) else c.Position += shift end
					end
					moved += 1
				elseif c:IsA("BasePart") and (f.Name == "Boundary" or f.Name == "Border") then
					-- side walls whose far end reaches the camp side: grow them south
					local lz = L(p).Z
					if c.Size.Z > 120 and math.abs(c.CFrame.LookVector.Z) > 0.99 and lz + c.Size.Z / 2 > SPLIT then
						c.Size += Vector3.new(0, 0, D); c.Position += shift / 2
					end
				end
			end
		end
	end

	-- 2. the plan: roads, zones, hamlet, fields (all decided before the ground is shaped, so it stays level under them)
	local zones = {}
	for k, z in land.zones do zones[k] = Vector2.new(z[1], depthZ(z[2])) end
	local roads = {}
	local function road(a, b, w) table.insert(roads, { a, b, w }) end
	-- the main road: from the camp up to the town, swinging past the zones
	local mainPts = { Vector2.new(0, Z2 - 2), Vector2.new(-18, depthZ(0.82)), Vector2.new(-24, depthZ(0.6)), Vector2.new(12, depthZ(0.4)), Vector2.new(4, depthZ(0.18)), Vector2.new(0, Z1 - 4) }
	for i = 1, #mainPts - 1 do road(mainPts[i], mainPts[i + 1], 12) end
	-- farm tracks out to the flank zones
	road(Vector2.new(-22, depthZ(0.66)), zones[2] + Vector2.new(20, 0), 8)
	road(Vector2.new(-10, depthZ(0.5)), zones[3] + Vector2.new(-20, 4), 8)
	road(zones[3] + Vector2.new(0, -12), Vector2.new(150, Z1 - 4), 8)
	road(zones[2] + Vector2.new(0, -14), Vector2.new(-160, Z1 - 4), 8)
	local function nearRoad(p, pad)
		for _, rd in roads do if segD(p.X, p.Y, rd[1].X, rd[1].Y, rd[2].X, rd[2].Y) < rd[3] / 2 + pad then return true end end
		return false
	end
	local function nearZone(p, pad) for _, z in zones do if (p - z).Magnitude < 16 + pad then return true end end return false end
	local function inBand(p, pad) return math.abs(p.X) < XN - 8 - pad and p.Y > Z1 + 6 + pad and p.Y < Z2 - 14 - pad end
	-- the hamlet round the farm zone, a lone farmstead or two elsewhere
	local lots = {}
	local function lot(p, sx, sz, yaw) table.insert(lots, { P = p, SX = sx, SZ = sz, Yaw = yaw }) end
	local hz = zones[3]
	for k = 1, 7 do
		local a = k / 7 * math.pi * 2 + r:NextNumber(-0.25, 0.25)
		local p = hz + Vector2.new(math.cos(a), math.sin(a)) * r:NextNumber(30, 44)
		if inBand(p, 6) and not nearRoad(p, 9) then lot(p, r:NextInteger(9, 13), r:NextInteger(8, 11), r:NextInteger(0, 3) * 90 + r:NextNumber(-8, 8)) end
	end
	for _, p in { Vector2.new(-150, depthZ(0.2)), Vector2.new(190, depthZ(0.85)), Vector2.new(-110, depthZ(0.9)) } do
		if inBand(p, 6) and not nearRoad(p, 9) and not nearZone(p, 10) then lot(p, r:NextInteger(9, 12), r:NextInteger(8, 10), r:NextNumber(0, 90)) end
	end
	local function inLot(p, pad)
		for _, b in lots do if (p - b.P).Magnitude < math.max(b.SX, b.SZ) * 0.75 + pad then return true end end
		return false
	end
	-- fields: big rectangles of wheat / stubble / meadow on the level ground between the roads
	local fields = {}
	for _ = 1, 26 do
		local p = Vector2.new(r:NextNumber(-XN + 30, XN - 30), r:NextNumber(Z1 + 26, Z2 - 30))
		local sx, sz = r:NextNumber(36, 70), r:NextNumber(30, 56)
		table.insert(fields, { P = p, SX = sx, SZ = sz, Yaw = r:NextNumber(-12, 12), Mat = (r:NextNumber() < 0.55) and land.field or land.meadow })
	end
	local function fieldMat(x, z)
		for _, f in fields do
			local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
			local dx, dz = x - f.P.X, z - f.P.Y
			local lx, lz = dx * c - dz * s, dx * s + dz * c
			if math.abs(lx) < f.SX / 2 and math.abs(lz) < f.SZ / 2 then return f.Mat end
		end
		return nil
	end

	-- 3. the height field (past the flank banks too: rough country rising away, the view out)
	local x0 = math.floor((-XN - 56) / CELL) * CELL
	local z0 = math.floor(Z1 / CELL) * CELL
	local NX, NZ = math.ceil((2 * XN + 112) / CELL), math.ceil((Z2 - z0) / CELL)
	local function cx(i) return x0 + (i - 0.5) * CELL end
	local function cz(k) return z0 + (k - 0.5) * CELL end
	local seed = #id * 23.7
	local H, MAT = {}, {}
	for i = 1, NX do
		local col, mcol = {}, {}
		for k = 1, NZ do
			local x, z = cx(i), cz(k)
			local h = 0
			for _, f in land.features do
				if f[1] == "hill" then
					local d = math.sqrt((x - f[2]) ^ 2 + (z - depthZ(f[3])) ^ 2) / f[4]
					if d < 1 then h = math.max(h, f[5] * (1 - d * d) ^ 2) end
				else
					local d, t = segD(x, z, f[2], depthZ(f[3]), f[4], depthZ(f[5]))
					d = d / f[6]
					if d < 1 then h = math.max(h, f[7] * (0.85 + 0.15 * math.noise(t * 4, seed, 2.3)) * (1 - d * d) ^ 2) end
				end
			end
			local nz = math.noise(x / 56, z / 56, seed) + 0.45 * math.noise(x / 23, z / 23, seed + 7)
			h += land.roll * math.max(0, nz + 0.1)
			-- the flanks rise into a natural bank (an earth berm inside it keeps everyone in), and beyond it rough hills
			h = math.max(h, 12 * smooth((math.abs(x) - (XN - 22)) / 18))
			if math.abs(x) > XN + 6 then h = 14 + (math.abs(x) - XN - 6) * 0.35 + 9 * (math.noise(x / 37, z / 37, seed + 5) + 0.6) end
			-- level where the band meets the town and the camp
			h *= smooth((z - Z1) / 22) * smooth((Z2 - z) / 26)
			col[k] = h
			mcol[k] = fieldMat(x, z) or land.grass
		end
		H[i], MAT[i] = col, mcol
	end
	-- keep-flat: roads, zone flags, house lots
	for i = 1, NX do
		for k = 1, NZ do
			local p = Vector2.new(cx(i), cz(k))
			local d = 1e9
			for _, rd in roads do d = math.min(d, segD(p.X, p.Y, rd[1].X, rd[1].Y, rd[2].X, rd[2].Y) - rd[3] / 2) end
			for _, z in zones do d = math.min(d, (p - z).Magnitude - 14) end
			for _, b in lots do d = math.min(d, (p - b.P).Magnitude - math.max(b.SX, b.SZ) * 0.7) end
			if math.abs(p.X) < XN - 26 then H[i][k] *= smooth(d / 16) end
			if d < 3 then MAT[i][k] = land.low end      -- track verges churned to mud
		end
	end
	local function hAt(x, z)
		local fx, fz = (x - x0) / CELL + 0.5, (z - z0) / CELL + 0.5
		local i, k = math.floor(fx), math.floor(fz)
		local tx, tz = fx - i, fz - k
		local function g(a, b) a = math.clamp(a, 1, NX); b = math.clamp(b, 1, NZ); return H[a][b] end
		return (g(i, k) * (1 - tx) + g(i + 1, k) * tx) * (1 - tz) + (g(i, k + 1) * (1 - tx) + g(i + 1, k + 1) * tx) * tz
	end
	AP.LastH = hAt

	-- 4. terrain: solid up to the ground surface (4 + h), its material by field / meadow / mud.
	--    (a voxel's surface sits 2 studs above its bottom plus occupancy x 4, over a full voxel: measured)
	local TER = workspace.Terrain
	TER:FillBlock(CFrame.new(O + Vector3.new(0, 40, (Z1 + Z2) / 2 + 2)), Vector3.new(2 * XN + 120, 96, D + 4), M.Air)
	local maxH = 0
	for i = 1, NX do for k = 1, NZ do maxH = math.max(maxH, H[i][k]) end end
	local NY = math.ceil((GY + maxH + 6) / CELL) + 1
	local mats, occ = {}, {}
	for i = 1, NX do
		local mi, oi = {}, {}
		for j = 1, NY do
			local mj, oj = table.create(NZ, M.Air), table.create(NZ, 0)
			local y0 = (j - 2) * CELL                  -- j = 1 is the solid layer under y = 0
			for k = 1, NZ do
				local o = math.clamp((GY + H[i][k] - y0 - 2) / CELL, 0, 1)
				if o > 0.02 then oj[k] = o; mj[k] = (H[i][k] > 9 and land.low ~= MAT[i][k]) and land.meadow or MAT[i][k] end
			end
			mi[j], oi[j] = mj, oj
		end
		mats[i], occ[i] = mi, oi
	end
	local lo = O + Vector3.new(x0, -4, z0)
	TER:WriteVoxels(Region3.new(lo, lo + Vector3.new(NX * CELL, NY * CELL, NZ * CELL)), CELL, mats, occ)
	-- the camp keeps its own built ground: no terrain (and no tall grass) under it
	local cg = ctx.Ground:FindFirstChild("CampGround")
	if cg then TER:FillBlock(CFrame.new(cg.Position.X, 0, cg.Position.Z), Vector3.new(cg.Size.X + 2, 14, cg.Size.Z + 2), M.Air) end

	-- 5. things on the ground (each set at the ground height where it stands)
	local function at(folder, inst, x, z, dy)
		local y = hAt(x, z)
		if inst:IsA("Model") then inst:PivotTo(inst:GetPivot() + Vector3.new(0, y + (dy or 0), 0)) else inst.Position += Vector3.new(0, y + (dy or 0), 0) end
	end
	for _, rd in roads do
		local p = B.Road(ctx, rd[1], rd[2], rd[3], { Name = "Road", Color = Color3.fromRGB(112, 96, 74), Mat = M.Ground })
		p.Size = Vector3.new(p.Size.X, 0.2, p.Size.Z)
	end
	local before = {}
	for _, b in A.Buildings:GetChildren() do before[b] = true end
	local kinds = Arch.KindsFor(land.kindsFrom or id)
	for _, b in lots do
		local ok, m = pcall(Arch.Build, Arch.Pick(kinds, b.SX, b.SZ, r), B.CF(ctx, b.P.X, GY + hAt(b.P.X, b.P.Y), b.P.Y, b.Yaw), b.SX, b.SZ, r)
		if ok and m then m.Name = "Farm_AP_" .. #A.Buildings:GetChildren(); m.Parent = ctx.Buildings end
	end
	-- windbreaks: tree lines along field edges (the steppe's shelter belts), copses, lone trees
	local trees = 0
	local function tree(x, z, kind, sc)
		local p = Vector2.new(x, z)
		if not inBand(p, 0) or nearRoad(p, 3) or nearZone(p, 4) or inLot(p, 3) then return end
		local src = propOrFallback(kind, FALLBACK_TREE)
		if not src then return end
		-- a real tree model at tank scale (11-17 studs), no collision but an invisible trunk the hull can't pass
		local m = src:Clone(); m.Name = "Tree"
		local _, size = m:GetBoundingBox()
		m:ScaleTo(m:GetScale() * (11 + 6 * r:NextNumber()) / size.Y)
		m:PivotTo(m:GetPivot() * CFrame.Angles(0, r:NextNumber(0, math.pi * 2), 0))
		local cf2, size2 = m:GetBoundingBox()
		local gy = GY + hAt(x, z)
		m:PivotTo(m:GetPivot() + (O + Vector3.new(x, gy + size2.Y / 2 - 0.4, z) - cf2.Position))
		for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false end end
		local tr = Instance.new("Part"); tr.Name = "Trunk"; tr.Shape = Enum.PartType.Cylinder; tr.Anchored = true; tr.Transparency = 1
		tr.Size = Vector3.new(6, 1.4, 1.4); tr.CFrame = CFrame.new(O + Vector3.new(x, gy + 3, z)) * CFrame.Angles(0, 0, math.rad(90)); tr.CanTouch = false
		tr.CanCollide = false; tr.CanQuery = true   -- (every map tree's trunk: takes shells and sight lines, never blocks; TreeFell)
		tr.Parent = m
		m.Parent = ctx.Props
		trees += 1
	end
	for _, f in fields do
		if r:NextNumber() < 0.55 then
			local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
			local side = r:NextInteger(0, 3)
			local len = (side % 2 == 0) and f.SX or f.SZ
			for t = -len / 2, len / 2, 5.5 do
				local lx, lz
				if side == 0 then lx, lz = t, -f.SZ / 2 elseif side == 2 then lx, lz = t, f.SZ / 2 elseif side == 1 then lx, lz = -f.SX / 2, t else lx, lz = f.SX / 2, t end
				local wx, wz = f.P.X + lx * c + lz * s, f.P.Y - lx * s + lz * c
				tree(wx + r:NextNumber(-1, 1), wz + r:NextNumber(-1, 1), land.trees[r:NextInteger(1, #land.trees)], 0.85 + r:NextNumber() * 0.35)
			end
		end
	end
	for _ = 1, 9 do
		local c = Vector2.new(r:NextNumber(-XN + 30, XN - 30), r:NextNumber(Z1 + 30, Z2 - 30))
		for _ = 1, r:NextInteger(5, 10) do tree(c.X + r:NextNumber(-12, 12), c.Y + r:NextNumber(-12, 12), land.trees[r:NextInteger(1, #land.trees)], 0.9 + r:NextNumber() * 0.4) end
	end
	-- shrubs, ferns and tufts scattered over the open ground (no collision)
	for _ = 1, 260 do
		local p = Vector2.new(r:NextNumber(-XN + 12, XN - 12), r:NextNumber(Z1 + 10, Z2 - 10))
		local src = propOrFallback(SHRUBS[r:NextInteger(1, #SHRUBS)], nil)
		if src and not nearRoad(p, 3) and not nearZone(p, 4) and not inLot(p, 2) then
			local m = src:Clone(); m.Name = "Shrub"
			local _, size = m:GetBoundingBox()
			m:ScaleTo(m:GetScale() * r:NextNumber(2.2, 4.5) / size.Y)
			m:PivotTo(m:GetPivot() * CFrame.Angles(0, r:NextNumber(0, 6.28), 0))
			local cf2, size2 = m:GetBoundingBox()
			m:PivotTo(m:GetPivot() + (O + Vector3.new(p.X, GY + hAt(p.X, p.Y) + size2.Y / 2 - 0.3, p.Y) - cf2.Position))
			for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false; q.CastShadow = false end end
			m.Parent = ctx.Props
		end
	end
	-- the defenders: trench lines facing the camp in front of each zone, foxholes round it, a few wrecks and craters
	local fps = 0
	for k, z in zones do
		local face = Vector2.new(z.X * 0.5, z.Y + 120)
		for t = -3, 3 do
			local p = z + Vector2.new(t * 7, 22 + math.abs(t) * 1.5)
			if not nearRoad(p, 2) then
				local sb = B.Sandbags(ctx, p.X, p.Y, 6, 0, 1.2); at("Barricades", sb, p.X, p.Y)
				local fp = B.FirePoint(ctx, p.X, p.Y - 1.6, face.X, face.Y, "Barricade"); at("FirePoints", fp, p.X, p.Y - 1.6); fps += 1
			end
		end
		for q = 1, 4 do
			local a = q / 4 * math.pi * 2 + r:NextNumber(-0.3, 0.3)
			local p = z + Vector2.new(math.cos(a), math.sin(a)) * 17
			if not nearRoad(p, 1) then
				local dir = (face - p).Unit
				local yaw = math.deg(math.atan2(-dir.X, -dir.Y))
				local sb = B.Sandbags(ctx, p.X + dir.X * 1.3, p.Y + dir.Y * 1.3, 2.6, yaw, 1.2); at("Barricades", sb, p.X, p.Y)
				local fp = B.FirePoint(ctx, p.X, p.Y, face.X, face.Y, "Barricade"); at("FirePoints", fp, p.X, p.Y); fps += 1
			end
		end
	end
	for _ = 1, 14 do
		local p = Vector2.new(r:NextNumber(-XN + 20, XN - 20), r:NextNumber(Z1 + 20, Z2 - 30))
		if inBand(p, 0) and not nearRoad(p, 2) and not inLot(p, 2) and not nearZone(p, 2) then
			local c0 = #ctx.Ground:GetChildren()
			B.Crater(ctx, p.X, p.Y, r:NextNumber(1.6, 3.2))
			local cr = ctx.Ground:GetChildren()[#ctx.Ground:GetChildren()]
			if cr and #ctx.Ground:GetChildren() > c0 then cr.Position += Vector3.new(0, hAt(p.X, p.Y) + 0.05, 0) end
		end
	end
	-- the flanks: an earth berm inside the bank (the hard edge)
	local edge = Color3.fromRGB(96, 104, 66)
	for _, s in { -1, 1 } do
		local w = B.Part(ctx, "Boundary", "Berm", Vector3.new(6, 30, D + 12), B.CF(ctx, s * (XN + 6), GY + 7, (Z1 + Z2) / 2), edge, M.Ground)
		-- (an invisible tank wall: the TankWall group collides with Units only, so it stops vehicles but never a
		--  shell, a bullet or a line of sight - raycasts in the map's R<k> group pass through it)
		w.Transparency = 1; w.CollisionGroup = "TankWall"; w.CanTouch = false; w.CastShadow = false
	end

	-- 6. the zones
	local maps = game.ReplicatedStorage.Squads.Maps
	local mod = maps:FindFirstChild(id)
	local old = require(mod:Clone())
	local zlist = table.clone(old.Zones)
	for _, zd in zlist do if zd.home then zd.z += D end end
	local firstNew = #zlist + 1
	for k, z in zones do
		local nm = land.names[k] or ("Sector " .. (#zlist + 1))
		table.insert(zlist, { id = (nm:gsub("[^%w]", "")), name = nm, x = O.X + z.X, y = GY + 0.1, z = O.Z + z.Y, home = false, troops = 3 })
	end
	for i = firstNew, #zlist do
		local zd = zlist[i]
		local m = Instance.new("Model"); m.Name = "Zone_" .. i
		m:SetAttribute("Index", i); m:SetAttribute("Id", zd.id); m:SetAttribute("DisplayName", zd.name)
		m:SetAttribute("Home", false); m:SetAttribute("Owner", "Axis"); m:SetAttribute("Capture", 0)
		local base = Vector3.new(zd.x, GY, zd.z)
		local anchor = B.Part(ctx, m, "Anchor", Vector3.new(1, 1, 1), CFrame.new(base)); anchor.Transparency = 1; anchor.CanCollide = false; anchor.CanQuery = false
		local RED = Color3.fromRGB(176, 42, 36)
		local pole = B.Part(ctx, m, "Pole", Vector3.new(10, 0.3, 0.3), CFrame.new(base + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 70, 50), M.Wood, Enum.PartType.Cylinder)
		local flag = B.Part(ctx, m, "Flag", Vector3.new(3.2, 2, 0.08), CFrame.new(base + Vector3.new(1.75, 8.8, 0)), RED, M.Fabric)
		local foot = B.Part(ctx, m, "Foot", Vector3.new(0.2, 6, 6), CFrame.new(base + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)), RED, M.Neon, Enum.PartType.Cylinder)
		foot.Transparency = 0.55
		for _, q in { pole, flag, foot } do q.CanCollide = false; q.CanQuery = false end
		local bb = Instance.new("BillboardGui"); bb.Name = "Label"; bb.Size = UDim2.fromOffset(180, 40); bb.StudsOffset = Vector3.new(0, 11.5, 0)
		bb.MaxDistance = 220; bb.Parent = anchor
		local t = Instance.new("TextLabel"); t.Name = "Text"; t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBold
		t.TextScaled = true; t.TextColor3 = Color3.fromRGB(240, 235, 220); t.TextStrokeTransparency = 0.4; t.Text = zd.name; t.Parent = bb
		m.PrimaryPart = anchor
		m.Parent = ctx.Zones
	end

	-- 7. re-bake the map: the old grid north of the split as it was, the camp rows D further south, the band
	--    shared out between the new zones
	local CH, OC = old.CH, old.CELL
	assert(#zlist <= #CH, "not enough zone letters")
	local X0, Z0 = old.X0, old.Z0
	local ROWS = old.ROWS + math.ceil(D / OC)
	local COLS = old.COLS
	local grid = {}
	for rr = 1, ROWS do
		local row = table.create(COLS, ".")
		local z = Z0 + (rr - 0.5) * OC
		local lz = z - O.Z
		for c = 1, COLS do
			local x = X0 + (c - 0.5) * OC
			local lx = x - O.X
			local v = "."
			if lz < SPLIT then
				local orr = rr
				if orr >= 1 and orr <= old.ROWS then v = old.Grid[orr]:sub(c, c) end
			elseif lz >= SPLIT + D then
				local orr = rr - math.ceil(D / OC)
				if orr >= 1 and orr <= old.ROWS then v = old.Grid[orr]:sub(c, c) end
			elseif math.abs(lx) < XN + 4 then
				local best, bd
				for i = firstNew, #zlist do
					local d = (x - zlist[i].x) ^ 2 + (z - zlist[i].z) ^ 2
					if not bd or d < bd then best, bd = i, d end
				end
				v = CH:sub(best, best)
			end
			row[c] = v
		end
		grid[rr] = table.concat(row)
	end
	local idx = {}; for i = 1, #CH do idx[CH:sub(i, i)] = i end
	local seen, adj = {}, {}
	for rr = 1, ROWS do for c = 1, COLS do
		local a = idx[grid[rr]:sub(c, c)]
		if a then
			for _, d in { { 0, 1 }, { 1, 0 } } do
				local b = grid[rr + d[1]] and idx[grid[rr + d[1]]:sub(c + d[2], c + d[2])]
				if b and b ~= a then
					local key = math.min(a, b) .. "," .. math.max(a, b)
					if not seen[key] then seen[key] = true; table.insert(adj, "{" .. math.min(a, b) .. "," .. math.max(a, b) .. "}") end
				end
			end
		end
	end end
	local Ls = { "-- " .. def.Name .. " map data (baked by AreaBuilder, grown by AreaExpand / AreaExpand2 / AreaApproach). Grid cell = " .. OC .. " studs; char index into CH = zone index; '.' = off-map.", "return {" }
	table.insert(Ls, string.format('CH = "%s",', CH))
	table.insert(Ls, string.format("CELL = %d, X0 = %d, Z0 = %d, COLS = %d, ROWS = %d,", OC, X0, Z0, COLS, ROWS))
	table.insert(Ls, "Grid = {")
	for rr, row in grid do table.insert(Ls, '\t"' .. row .. '"' .. (rr < ROWS and "," or "")) end
	table.insert(Ls, "},\nZones = {")
	for i, zd in zlist do
		local tr = zd.troops and (", troops = " .. zd.troops) or ""
		table.insert(Ls, string.format('\t{ id = "%s", name = "%s", x = %.1f, y = %.2f, z = %.1f, home = %s%s }%s', zd.id, zd.name, zd.x, zd.y or GY + 0.1, zd.z, tostring(zd.home), tr, i < #zlist and "," or ""))
	end
	table.insert(Ls, "},")
	table.insert(Ls, "Adjacent = { " .. table.concat(adj, ", ") .. " },")
	table.insert(Ls, "Buildings = {")
	local blist = {}
	for _, b in old.Buildings or {} do
		local bz = b[2]
		if bz - O.Z > SPLIT then bz += D end
		table.insert(blist, string.format('\t{%.1f,%.1f,%.1f,%.1f,%.3f,"%s"}', b[1], bz, b[3], b[4], b[5], b[6] or ""))
	end
	for _, b in A.Buildings:GetChildren() do
		if b:IsA("Model") and not before[b] then
			local cf, size = b:GetBoundingBox()
			local _, ry = cf:ToOrientation()
			table.insert(blist, string.format('\t{%.1f,%.1f,%.1f,%.1f,%.3f,"%s"}', cf.X, cf.Z, size.X, size.Z, ry, b.Name))
			local p = Instance.new("Part"); p.Name = "B_" .. b.Name; p.Anchored = true; p.CanCollide = false; p.CanQuery = true; p.CanTouch = false
			p.Transparency = 1; p.CFrame = CFrame.new(cf.Position.X, cf.Position.Y, cf.Position.Z) * cf.Rotation; p.Size = Vector3.new(size.X + 5, 12, size.Z + 5); p.CollisionGroup = "NoGoVolume"
			local pm = Instance.new("PathfindingModifier"); pm.Label = "TankNoGo"; pm.Parent = p
			p.Parent = ctx.TankNoGo
		end
	end
	table.insert(Ls, table.concat(blist, ",\n"))
	table.insert(Ls, "},\n}")
	mod.Source = table.concat(Ls, "\n")
	A:SetAttribute("Approach", D)
	return string.format("%s: moved %d camp-side pieces back %d, terrain %dx%d (max %.1f), %d farm buildings, %d trees, %d fire points, +3 zones (%d total), grid %dx%d",
		id, moved, D, NX, NZ, maxH, #lots, trees, fps, #zlist, COLS, ROWS)
end
return AP

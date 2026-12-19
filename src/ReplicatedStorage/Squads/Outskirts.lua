--[[
	Outskirts - the town (or the countryside) carrying on past the edge of the battlefield, built on ONE screen.
	The front you fight on stays exactly as it is. Past its edge:
	  * its roads run on out through a line of Czech hedgehogs, into more streets, crossroads and blocks of
	    buildings (cloned from the front's own houses, so it's the same town), or lanes, fields and woods
	  * a sea side stays sea
	  * further out, the blocks become plain massing (cheap), out to the horizon
	Nobody can get there: the front's Border (invisible walls and a lid, server-side) still stops every man and
	tank. Nothing here collides, casts queries or touches; it's scenery.
	  O.Build(area, holder, uid?) -> builds into holder (uid picks the player's private copies, "<Folder>_<uid>")
]]
local CollectionService = game:GetService("CollectionService")
local O = {}

local OUT = 760                 -- how far the streets go
local FAR = 8000                -- the ground, out past the horizon
local HORIZON = 3400            -- the far band of plain town / country silhouettes ends here
local BUDGET = 12000            -- parts in full building clones (beyond: plain massing)
local MARGIN = 16               -- nothing stands this close to the edge (the hedgehogs do)

local ROADWORD = { "road", "street", "lane", "avenue", "strasse", "boulevard", "track", "path" }
local TREEWORD = { "tree", "pine", "palm", "birch", "oak", "spruce", "fir", "bush", "shrub", "cypress", "bamboo", "poplar", "willow", "cedar", "sakura", "maple" }
local POLEWORD = { "telegraph", "pole", "streetlamp", "lamppost", "streetlight" }
local SKIPWORD = { "cathedral", "reichstag", "tower", "eiffel", "landmark", "palace", "castle", "bunker", "pillbox", "hq", "depot", "factory" }
local function has(name, words)
	name = name:lower()
	for _, w in words do if name:find(w, 1, true) then return true end end
	return false
end
local function findF(area, name, uid)
	return (uid and area:FindFirstChild(name .. "_" .. uid)) or area:FindFirstChild(name)
end

local holder
local function part(size, cf, col, mat, cls)
	local p = Instance.new(cls or "Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = holder
	return p
end
-- make a clone pure scenery: no scripts, no tags the game's own scripts look for, nothing to hit
local function scenery(m)
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("Sound") or d:IsA("TouchTransmitter")
			-- (scenery: no lamps, no chimney smoke or fires of its own - those cost frames by the hundred)
			or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Beam") or d:IsA("Trail") then
			d:Destroy()
		else
			for _, t in CollectionService:GetTags(d) do CollectionService:RemoveTag(d, t) end
			for k in d:GetAttributes() do d:SetAttribute(k, nil) end
			if d:IsA("BasePart") then
				d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
				d.CollisionGroup = "Default"
			end
		end
	end
	for _, t in CollectionService:GetTags(m) do CollectionService:RemoveTag(m, t) end
	for k in m:GetAttributes() do m:SetAttribute(k, nil) end
	return m
end
local function nParts(m)
	local n = 0
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
	return n
end
-- a world-axis box for a part (only near-upright, near-square-on parts are asked)
local function aabb(p)
	local cf, s = p.CFrame, p.Size
	local hx = math.abs(cf.XVector.X) * s.X / 2 + math.abs(cf.YVector.X) * s.Y / 2 + math.abs(cf.ZVector.X) * s.Z / 2
	local hz = math.abs(cf.XVector.Z) * s.X / 2 + math.abs(cf.YVector.Z) * s.Y / 2 + math.abs(cf.ZVector.Z) * s.Z / 2
	return cf.X - hx, cf.X + hx, cf.Z - hz, cf.Z + hz
end
local function overlaps(b, list, pad)
	pad = pad or 0
	for _, o in list do
		if b[1] < o[2] + pad and b[2] > o[1] - pad and b[3] < o[4] + pad and b[4] > o[3] - pad then return true end
	end
	return false
end
-- a building's wall colour and material, for its plain massing block and its painted skyline shape.
-- (11 Dec, batch 6: was the single largest-volume part, which on log izbas and wooden churches is the onion
-- dome or the roof - their walls are dozens of thin logs - so Moscow's churches massed as solid blue blocks.
-- Now: surface area summed per colour + material, roofs, domes, trim, fences and furniture left out; if a
-- model is nothing but those, they count after all.)
local TRIMWORD = { "roof", "onion", "dome", "spire", "cupola", "steeple", "tip", "cross", "trim", "frame", "pane", "glass",
	"window", "door", "snow", "chimney", "plinth", "foundation", "casing", "bargeboard", "gableboard", "towel", "gutter",
	"shutter", "sill", "flag", "sign", "awning", "ridge", "fascia", "cornice", "parapet", "drum", "belfry", "lantern",
	"finial", "band", "course", "floor", "table", "chair", "bed", "barrel", "crate", "stair", "balcon", "rail", "cap",
	"lintel", "step", "dormer", "dresser", "drawer", "stove", "oven", "shelf", "bench", "rug", "bunk", "cabinet",
	"wardrobe", "chest", "icon", "furniture", "picket", "fence" }
local function isTrim(name)
	name = name:lower()
	if name:find("eave", 1, true) and not name:find("leave", 1, true) then return true end   -- (eaves, not hedge leaves)
	for _, w in TRIMWORD do if name:find(w, 1, true) then return true end end
	return false
end
local function dominant(m)
	local walls, trim = {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.5 and d.Material ~= Enum.Material.Glass and d.Material ~= Enum.Material.Neon
			and d.Material ~= Enum.Material.ForceField then
			local s = d.Size
			local a = s.X * s.Y + s.Y * s.Z + s.X * s.Z
			local key = d.BrickColor.Number * 4096 + d.Material.Value
			local t = isTrim(d.Name) and trim or walls
			local e = t[key]
			if not e then e = { A = 0, C = d.Color, M = d.Material }; t[key] = e end
			e.A += a
		end
	end
	local best
	for _, e in walls do if not best or e.A > best.A then best = e end end
	if not best then for _, e in trim do if not best or e.A > best.A then best = e end end end
	return best and best.C or Color3.fromRGB(150, 140, 125), best and best.M or Enum.Material.Concrete
end

-- every front's playing rectangle (x0, x1, z0, z1: the Border walls), for hiding the others' terrain
O.RECTS = {
	Bastogne = { 4545, 5055, -352, 203 },
	Berlin = { 5745, 6255, -352, 203 },
	Bulge = { 5145, 5655, -352, 203 },
	DDay = { 3345, 3855, -352, 203 },
	JHiroshima = { 12945, 13455, -352, 563 },
	JIwoJima = { 11145, 11655, -352, 563 },
	JKyushu = { 11745, 12255, -352, 563 },
	JLeyte = { 9945, 10455, -352, 563 },
	JLuzon = { 10545, 11055, -352, 563 },
	JNagasaki = { 12345, 12855, -352, 563 },
	JPeleliu = { 9345, 9855, -352, 563 },
	JSaipan = { 8745, 9255, -352, 563 },
	JTokyo = { 13545, 14055, -352, 563 },
	Kursk = { 2745, 3255, -352, 203 },
	Leningrad = { -255, 302, -136, 197 },
	Moscow = { 945, 1455, -352, 203 },
	NewGuinea = { 8145, 8655, -352, 203 },
	Normandy = { 3945, 4455, -352, 203 },
	Okinawa = { 6345, 6855, -352, 203 },
	Pacific = { -855, -345, -352, 203 },
	Paris = { 345, 855, -352, 203 },
	Stalingrad = { 1545, 2055, -352, 563 },
	Tunisia = { 2145, 2655, -352, 203 },
	Vienna = { 6945, 7455, -352, 203 },
}
O.CITY = { Leningrad = true }      -- (a besieged city whose blocks aren't separate models)
O.LAND = { DDay = { Color3.fromRGB(92, 116, 66), Enum.Material.Grass } }
-- the painted woods, per MAP (a front on a borrowed map shares its value): { conifer share, spire share }.
-- Spires are spruce and fir; the rest of the conifers are pines (flat crowns high on bare trunks). Not listed: all
-- broadleaf. Values from the Historian's "Skyline Tree Mix 2026-12-10" note (sources there): Leningrad is about
-- 0.5 because UK Arnhem (Veluwe pine) uses the same map; Berlin is the Tiergarten's broadleaf; the Japanese fronts
-- are pine country (black pine, red pine) - they only show if the map's far band draws woods.
O.CONIFER = {
	Moscow = { 0.55, 0.45 }, Leningrad = { 0.5, 0.3 }, Bulge = { 0.65, 0.6 }, Bastogne = { 0.5, 0.45 },
	Berlin = { 0.1, 0.05 }, Kursk = { 0.12, 0.03 }, Vienna = { 0.03, 0.02 }, Paris = { 0.05, 0.02 },
	Okinawa = { 0.35, 0.1 }, JKyushu = { 0.4, 0 }, JNagasaki = { 0.4, 0 }, JHiroshima = { 0.6, 0 }, JTokyo = { 0.3, 0 },
}
-- December fronts: their broadleaf woods are painted leafless
O.WINTER = { Moscow = true, Bastogne = true, Bulge = true }
function O.Build(area, into, uid, opts)
	opts = opts or {}
	-- (the player's graphics level scales the detail: 0.45 on the lowest settings, 1 on the highest)
	local Q = math.clamp(opts.Quality or 1, 0.45, 1)
	local BUDGET = math.floor(BUDGET * Q)
	local potato = opts.Potato == true
	if potato then BUDGET = 0 end           -- (Potato mode: no full building copies at all - plain blocks, then the painted ring)
	-- (this build's own folder: two builds can overlap while you move between fronts)
	local holder = into
	local function part(size, cf, col, mat, cls)
		local p = Instance.new(cls or "Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = holder
		return p
	end
	-- the playing rectangle (stored: under streaming the Border walls may not have arrived yet)
	local R = O.RECTS[area.Name]
	local x0, x1, z0, z1
	if R then x0, x1, z0, z1 = R[1] + 3, R[2] - 3, R[3] + 3, R[4] - 3
	else
		local B = area:FindFirstChild("Border")
		if not (B and B:FindFirstChild("BorderW") and B:FindFirstChild("BorderE") and B:FindFirstChild("BorderN") and B:FindFirstChild("BorderS")) then return end
		x0, x1 = B.BorderW.Position.X + B.BorderW.Size.X / 2, B.BorderE.Position.X - B.BorderE.Size.X / 2
		z0, z1 = B.BorderN.Position.Z + B.BorderN.Size.Z / 2, B.BorderS.Position.Z - B.BorderS.Size.Z / 2
	end
	local seed = 0
	for i = 1, #area.Name do seed = (seed * 31 + area.Name:byte(i)) % 2147483 end
	local rng = Random.new(seed)

	-- ---------- the ground just inside each edge: its height, its look, sea or land ----------
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	local inc = { workspace.Terrain }
	for _, n in { "Ground", "Props", "BaseCamp" } do local f = findF(area, n, uid); if f then table.insert(inc, f) end end
	local pf = findF(area, "Props", uid)
	rp.FilterDescendantsInstances = inc; rp.IgnoreWater = false
	local SIDES = {
		N = { Out = Vector3.new(0, 0, -1), L0 = x0, L1 = x1, Lat = "X" },
		S = { Out = Vector3.new(0, 0, 1), L0 = x0, L1 = x1, Lat = "X" },
		W = { Out = Vector3.new(-1, 0, 0), L0 = z0, L1 = z1, Lat = "Z" },
		E = { Out = Vector3.new(1, 0, 0), L0 = z0, L1 = z1, Lat = "Z" },
	}
	-- side-space (d outward from the edge, l along it) to the world
	local function at(side, d, l)
		if side == "N" then return l, z0 - d elseif side == "S" then return l, z1 + d
		elseif side == "W" then return x0 - d, l else return x1 + d, l end
	end
	local heights = {}
	for name, sd in SIDES do
		local ys, cols, sea, n = {}, {}, 0, 0
		for k = 1, 24 do
			local l = sd.L0 + (sd.L1 - sd.L0) * (k - 0.5) / 24
			local x, z = at(name, -12, l)
			local r = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), rp)
			if r then
				n += 1
				local inst = r.Instance
				local nm = inst.Name:lower()
				local isSea = r.Material == Enum.Material.Water or nm:find("sea") or nm:find("ocean") or nm:find("water") or nm:find("surf")
				if isSea then sea += 1 end
				table.insert(ys, r.Position.Y)
				if not has(nm, ROADWORD) and not isSea then
					local col, mat
					if inst:IsA("Terrain") then col, mat = workspace.Terrain:GetMaterialColor(r.Material), r.Material
					else col, mat = inst.Color, inst.Material end
					local key = mat.Name
					cols[key] = cols[key] or { N = 0, C = col, M = mat }
					cols[key].N += 1
				end
			end
		end
		table.sort(ys)
		sd.Y = ys[math.max(1, math.floor(#ys * 0.4))] or 4
		table.insert(heights, sd.Y)
		local best
		for _, c in cols do if not best or c.N > best.N then best = c end end
		sd.Col = best and best.C or Color3.fromRGB(110, 120, 80)
		sd.Mat = best and best.M or Enum.Material.Grass
		sd.Sampled = best ~= nil and best.M ~= Enum.Material.Rock and best.M ~= Enum.Material.Slate and best.M ~= Enum.Material.Basalt
		if sd.Mat == Enum.Material.Water then sd.Mat = Enum.Material.Grass end
		sd.Sea = n > 0 and sea >= n * 0.5
	end
	local bigTown = false
	do
		local bf0 = findF(area, "Buildings", uid)
		bigTown = bf0 ~= nil and #bf0:GetChildren() > 140
	end
	-- the land's look and level: the front's own main ground (its Battlefield piece), the same on every side
	local gf0 = findF(area, "Ground", uid)
	local main = gf0 and gf0:FindFirstChild("Battlefield")
	if not main and gf0 then
		local bv
		for _, p in gf0:GetDescendants() do
			if p:IsA("BasePart") and not has(p.Name, ROADWORD) then local v = p.Size.X * p.Size.Z; if not bv or v > bv then main, bv = p, v end end
		end
	end
	local G = main and (main.Position.Y + main.Size.Y / 2) or 4
	-- (snow fronts and towns: the main ground all round; elsewhere what's actually at each edge - the green
	-- hinterland behind a sandy beach, say)
	local useMain = main and (main.Material == Enum.Material.Snow or main.Material == Enum.Material.Pavement or (bigTown and true))
	for _, sd in SIDES do
		if main and (useMain or not sd.Sampled) then sd.Col, sd.Mat = main.Color, main.Material end
		if not sd.Sea then sd.Y = G end
		-- (Normandy's beach is sand; the country behind it is green bocage)
		if O.LAND[area.Name] then sd.Col, sd.Mat = O.LAND[area.Name][1], O.LAND[area.Name][2] end
	end
	-- the sea's look: the front's own sea part if it has one
	local seaPart
	if pf then for _, d in pf:GetDescendants() do if d:IsA("BasePart") and (d.Name:lower():find("sea") or d.Name:lower():find("ocean")) then seaPart = d break end end end
	-- a side is sea if the front's own sea runs out past that edge along most of it
	local seaParts = {}
	for _, d in area:GetDescendants() do
		if d:IsA("BasePart") and d.Size.X * d.Size.Z > 2000 then
			local nm = d.Name:lower()
			if d.Material == Enum.Material.Water or nm:find("sea") or nm:find("ocean") then table.insert(seaParts, d); seaPart = seaPart or d end
		end
	end
	for name, sd in SIDES do
		for _, p in seaParts do
			local ax0, ax1, az0, az1 = aabb(p)
			local beyond, cover
			if name == "N" then beyond, cover = az0 < z0 - 20, math.min(ax1, x1) - math.max(ax0, x0)
			elseif name == "S" then beyond, cover = az1 > z1 + 20, math.min(ax1, x1) - math.max(ax0, x0)
			elseif name == "W" then beyond, cover = ax0 < x0 - 20, math.min(az1, z1) - math.max(az0, z0)
			else beyond, cover = ax1 > x1 + 20, math.min(az1, z1) - math.max(az0, z0) end
			if beyond and cover > (sd.L1 - sd.L0) * 0.4 then sd.Sea = true; sd.SeaY = p.Position.Y + p.Size.Y / 2 end
		end
	end
	local seaCol = seaPart and seaPart.Color or Color3.fromRGB(56, 104, 150)
	local seaMat = seaPart and seaPart.Material or Enum.Material.Glass
	local seaTr = seaPart and seaPart.Transparency or 0.1

	-- ---------- the roads that reach the edge ----------
	local gf = findF(area, "Ground", uid)
	local exits = { N = {}, S = {}, W = {}, E = {} }
	local roadLook
	local function scanRoads(folder)
		if not folder then return end
		for _, p in folder:GetDescendants() do
			if p:IsA("BasePart") and has(p.Name, ROADWORD) and math.abs(p.CFrame.YVector.Y) > 0.95 then
				local ax0, ax1, az0, az1 = aabb(p)
				local w = { X = ax1 - ax0, Z = az1 - az0 }
				local top = p.Position.Y + p.Size.Y / 2
				roadLook = roadLook or { C = p.Color, M = p.Material }
				if w.Z > w.X * 2.5 and w.X >= 6 then
					local l = (ax0 + ax1) / 2
					if l > x0 + 20 and l < x1 - 20 then
						if az0 <= z0 + 40 then table.insert(exits.N, { L = l, W = w.X, C = p.Color, M = p.Material, Y = top }) end
						if az1 >= z1 - 40 then table.insert(exits.S, { L = l, W = w.X, C = p.Color, M = p.Material, Y = top }) end
					end
				elseif w.X > w.Z * 2.5 and w.Z >= 6 then
					local l = (az0 + az1) / 2
					if l > z0 + 20 and l < z1 - 20 then
						if ax0 <= x0 + 40 then table.insert(exits.W, { L = l, W = w.Z, C = p.Color, M = p.Material, Y = top }) end
						if ax1 >= x1 - 40 then table.insert(exits.E, { L = l, W = w.Z, C = p.Color, M = p.Material, Y = top }) end
					end
				end
			end
		end
	end
	scanRoads(gf)
	roadLook = roadLook or { C = Color3.fromRGB(80, 78, 74), M = Enum.Material.Asphalt }
	-- one exit per spot (a road built of several pieces counts once); a side with none gets a lane or two
	for name, list in exits do
		local sd = SIDES[name]
		table.sort(list, function(a, b) return a.L < b.L end)
		local kept = {}
		if sd.Sea then list = {} end
		for _, e in list do
			if not kept[#kept] or e.L - kept[#kept].L > math.max(24, e.W * 2) then table.insert(kept, e)
			elseif e.W > kept[#kept].W then kept[#kept] = e end
		end
		if #kept == 0 and not sd.Sea then
			local span = sd.L1 - sd.L0
			for _, f in (span > 400 and { 0.3, 0.72 } or { 0.5 + rng:NextNumber(-0.12, 0.12) }) do
				table.insert(kept, { L = sd.L0 + span * f, W = 10, C = roadLook.C, M = roadLook.M, Y = sd.Y, Lane = true })
			end
		end
		exits[name] = kept
	end

	-- ---------- what the town is built of ----------
	local bf = findF(area, "Buildings", uid)
	local blds, bCount, bArea = {}, 0, 0
	if bf then
		for _, m in bf:GetChildren() do
			if m:IsA("Model") then
				local ok, cf, size = pcall(function() local c, s = m:GetBoundingBox(); return c, s end)
				if ok and size then
					bCount += 1
					bArea += size.X * size.Z
					local np = nParts(m)
					if size.X <= 64 and size.Z <= 64 and size.Y <= 70 and size.X >= 6 and size.Z >= 6 and np <= 500 and np >= 1
						and not has(m.Name, SKIPWORD) and math.abs(cf.YVector.Y) > 0.97 then
						local col, mat = dominant(m)
						table.insert(blds, { M = m, CF = cf, Size = size, N = np, Col = col, Mat = mat })
					end
				end
			end
		end
	end
	local playArea = (x1 - x0) * (z1 - z0)
	local density = bArea / playArea
	local city = density > 0.15 or (bCount > 140 and density > 0.07) or O.CITY[area.Name] == true
	local village = not city and bCount > 12
	local trees, poles, hog = {}, {}, nil
	for _, fn in { "Dressing", "Nature", "Props" } do
		local f = findF(area, fn, uid)
		if f then
			for _, m in f:GetDescendants() do
				if (m:IsA("Model") or m:IsA("MeshPart")) and #trees < 40 and has(m.Name, TREEWORD) then
					local np = m:IsA("Model") and nParts(m) or 1
					if np >= 1 and np <= 30 then table.insert(trees, m) end
				elseif m:IsA("Model") and #poles < 6 and has(m.Name, POLEWORD) and nParts(m) <= 12 then
					table.insert(poles, m)
				end
			end
		end
	end
	local barr = findF(area, "Barricades", uid)
	if barr then for _, m in barr:GetDescendants() do if m:IsA("Model") and m.Name:lower():find("hedgehog") and nParts(m) <= 12 then hog = m break end end end

	-- ---------- the ground and the sea ----------
	local function slab(side, d0, d1, l0, l1, col, mat, y, tr)
		local ax, az = at(side, d0, l0)
		local bx, bz = at(side, d1, l1)
		local X0, X1, Z0, Z1 = math.min(ax, bx), math.max(ax, bx), math.min(az, bz), math.max(az, bz)
		if X1 - X0 < 0.5 or Z1 - Z0 < 0.5 then return end
		-- (a part is at most 2048 across: tile it)
		local nx, nz = math.ceil((X1 - X0) / 2000), math.ceil((Z1 - Z0) / 2000)
		local tx, tz = (X1 - X0) / nx, (Z1 - Z0) / nz
		local last
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				local p = part(Vector3.new(tx, 4, tz), CFrame.new(X0 + tx * (i + 0.5), y - 2, Z0 + tz * (j + 0.5)), col, mat)
				p.CastShadow = false; p.Name = tr and "Sea" or "Land"
				if tr then p.Transparency = tr end
				last = p
			end
		end
		return last
	end
	for name, sd in SIDES do
		-- (each side owns the strip out from its edge; the corners are N's and S's)
		local ext = (sd.Lat == "X") and FAR or 0
		if sd.Sea then
			local p = slab(name, 0, FAR, sd.L0 - ext, sd.L1 + ext, seaCol, seaMat, (sd.SeaY or sd.Y - 1.2) - 0.1, seaTr)
			if p then p.Name = "Sea" end
		else
			slab(name, 0, FAR, sd.L0 - ext, sd.L1 + ext, sd.Col, sd.Mat, sd.Y - 0.15)
		end
	end

	-- ---------- the street plan ----------
	local roads = {}           -- world boxes {x0,x1,z0,z1}
	local segs = {}            -- { side, kind "R" (outward) / "C" (along), at (l or d), a, b (range), w }
	local play = { x0 - MARGIN, x1 + MARGIN, z0 - MARGIN, z1 + MARGIN }
	local function road(side, kind, fixed, a, b, w, col, mat, y)
		local ax, az, bx, bz
		if kind == "C" and SIDES[side].Lat == "Z" then
			-- (the streets stop at the shore)
			if SIDES.N.Sea then a = math.max(a, SIDES[side].L0 + 8) end
			if SIDES.S.Sea then b = math.min(b, SIDES[side].L1 - 8) end
		end
		if kind == "R" and SIDES[side].Lat == "Z" and ((SIDES.N.Sea and fixed < SIDES[side].L0 + 8) or (SIDES.S.Sea and fixed > SIDES[side].L1 - 8)) then return end
		if kind == "R" then ax, az = at(side, a, fixed - w / 2); bx, bz = at(side, b, fixed + w / 2)
		else ax, az = at(side, fixed - w / 2, a); bx, bz = at(side, fixed + w / 2, b) end
		local bx0, bx1, bz0, bz1 = math.min(ax, bx), math.max(ax, bx), math.min(az, bz), math.max(az, bz)
		if bx1 - bx0 < 1 or bz1 - bz0 < 1 then return end
		local p = part(Vector3.new(bx1 - bx0, 0.2, bz1 - bz0), CFrame.new((bx0 + bx1) / 2, y + 0.02, (bz0 + bz1) / 2), col, mat)
		p.CastShadow = false; p.Name = "Road"
		table.insert(roads, { bx0, bx1, bz0, bz1 })
		table.insert(segs, { Side = side, Kind = kind, At = fixed, A = a, B = b, W = w })
	end
	local step = city and 95 or (village and 150 or 230)
	for name, sd in SIDES do
		if not sd.Sea then
			local y = sd.Y
			local list = exits[name]
			local rc, rm = roadLook.C, roadLook.M
			-- the exits: on out to the horizon (a lane fades out sooner)
			for _, e in list do
				road(name, "R", e.L, 0, e.Lane and OUT * 0.7 or OUT, e.W, e.C, e.M, y)
			end
			-- cross streets (ring roads round the town, meeting the next side's at the corners)
			local d = step * 0.75
			while d < OUT - 40 do
				local w = city and 11 or 9
				local half = city and (sd.L1 - sd.L0) / 2 + d or (sd.L1 - sd.L0) * 0.35 + d * 0.6
				local mid = (sd.L0 + sd.L1) / 2
				if city or rng:NextNumber() < 0.75 then road(name, "C", d, mid - half, mid + half, w, rc, rm, y) end
				d += step * (city and 1 or rng:NextNumber(0.9, 1.4))
			end
			-- in a town, more streets outward between the exits (from the first cross street on)
			if city then
				local l = sd.L0 - OUT * 0.5
				while l < sd.L1 + OUT * 0.5 do
					local near = false
					for _, e in list do if math.abs(e.L - l) < 50 then near = true end end
					if not near then
						-- (only where it stays in this side's wedge)
						local dmin = math.max(step * 0.75, l < sd.L0 and (sd.L0 - l) or (l > sd.L1 and (l - sd.L1) or 0))
						if dmin < OUT - 60 then road(name, "R", l, dmin, OUT, 10, rc, rm, y) end
					end
					l += 115
				end
			end
		end
	end

	-- ---------- the hedgehogs across every road leaving the battlefield ----------
	-- (11 Dec 2026) the game's one real hedgehog (Squads.Hedgehog), and only on the fronts where they stood
	-- (Hedgehog.ALLOWED, owner call: Moscow, Leningrad, Stalingrad, DDay, a few in Berlin); a belt of staggered
	-- rows, centres 3.3 apart (Omaha's big ones 4.6). Was: a clone of the front's first Barricades hedgehog, or a
	-- fallback 2.4x too big, on every front.
	local Hog = require(script.Parent:WaitForChild("Hedgehog"))
	local allowHog = Hog.Allowed(area.Name)
	local function makeHog(cf)
		local m = Hog.Build(cf * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), allowHog.Variant, nil, { Snow = allowHog.Snow, Rust = allowHog.Rust, Collide = false })
		scenery(m)
		m.Parent = holder
	end
	if allowHog then
		local step = allowHog.Variant == "Omaha" and 4.6 or 3.3
		local rows = allowHog.Few and 2 or 3
		for name, sd in SIDES do
			for _, e in exits[name] do
				local span = e.W / 2 + 14
				for row = 0, rows - 1 do
					local d = 7 + row * 4
					local l = e.L - span + (row % 2) * step / 2
					while l <= e.L + span do
						local x, z = at(name, d, l)
						makeHog(CFrame.new(x, sd.Y, z))
						l += step
					end
				end
			end
		end
	end

	-- ---------- buildings along the streets ----------
	-- (desert towns: flat roofs)
	local flatRoofs = main and main.Material == Enum.Material.Sand and not area.Name:find("^J") and area.Name ~= "DDay"
	local placed = {}
	local used = 0
	local crossings
	local war = area:FindFirstChild("WarDressing") ~= nil
	local function inWedge(side, d, l)
		local sd = SIDES[side]
		if sd.Lat == "Z" then
			if SIDES.N.Sea and l < sd.L0 + 8 then return false end
			if SIDES.S.Sea and l > sd.L1 - 8 then return false end
		end
		return d > MARGIN and l > sd.L0 - d and l < sd.L1 + d
	end
	local smokes = 0
	local function smoke(pos, size)
		-- (a couple of dozen columns is a burning town; hundreds is just lost frames)
		if smokes >= (potato and 0 or 24) then return end
		smokes += 1
		local a = part(Vector3.one * 0.2, CFrame.new(pos), Color3.new(), nil); a.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(40, 38, 36), Color3.fromRGB(100, 96, 90))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(10, 16); e.Rate = 1.2; e.Speed = NumberRange.new(5, 8); e.SpreadAngle = Vector2.new(10, 10)
		e.Acceleration = Vector3.new(1.5, 0.4, 0.8); e.LightInfluence = 1
		e:SetAttribute("SBDecor", true)      -- (SmokeBudget: town smoke has its own cap, never a battlefield slot)
		e.Parent = a
		if smokes <= 8 then
			local f = Instance.new("PointLight"); f.Color = Color3.fromRGB(255, 140, 60); f.Range = 18; f.Brightness = 1.5; f.Parent = a
		end
	end
	-- ---------- the painted ring ----------
	-- Past a ring ~420 studs out from the edge, nothing is built: every block, house and wood out there is drawn
	-- once into images on a ring of flat cards round the battlefield (from where you can stand it looks the same,
	-- and thousands of parts become sixteen). A device that can't make images builds them as plain parts instead.
	local cx0, cz0 = (x0 + x1) / 2, (z0 + z1) / 2
	local Rc = math.max(x1 - x0, z1 - z0) / 2 + (potato and 200 or 420)
	local painted = {}
	local canPaint = opts.Paint ~= false and pcall(function()
		local t = game:GetService("AssetService"):CreateEditableImage({ Size = Vector2.new(4, 4) }); t:Destroy()
	end)
	local function paintable(x, z, w)
		local dx, dz = x - cx0, z - cz0
		local r = math.sqrt(dx * dx + dz * dz)
		return canPaint and r > Rc + w * 0.5, math.atan2(dz, dx), r
	end
	local function farPart(size, cf, col, mat, kind)
		local ok, a, r = paintable(cf.X, cf.Z, size.X)
		if ok then
			table.insert(painted, { A = a, R = r, W = math.max(size.X, size.Z), H = size.Y + (cf.Y - size.Y / 2 - G), Col = col, Kind = kind })
			return nil
		end
		local p = part(size, cf, col, mat)
		p.CastShadow = false
		return p
	end
	local pending = {}
	local function realize(q)
		local t, cx, cz, yaw, y, ex, ez, ruin, full = q.T, q.X, q.Z, q.Yaw, q.Y, q.EX, q.EZ, q.Ruin, q.Full
		if full and used + t.N <= BUDGET then
			local m = scenery(t.M:Clone())
			local off = t.CF:ToObjectSpace(m:GetPivot())
			local yawOnly = CFrame.Angles(0, yaw, 0)
			m:PivotTo(CFrame.new(cx, y + t.Size.Y / 2 - 0.3, cz) * yawOnly * off)
			if ruin then
				-- shelled: the upper storeys gone, a jagged shell left
				local cut = y + t.Size.Y * rng:NextNumber(0.35, 0.6)
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and d.Position.Y > cut and rng:NextNumber() < 0.8 then d:Destroy() end
				end
			end
			m.Parent = holder
			used += t.N
		else
			-- out past the clones: plain massing (a block and a roof), the town's colours
			local h = ruin and t.Size.Y * 0.5 or t.Size.Y * (city and rng:NextNumber(0.9, 1.3) or 0.85)
			local sx, sz = ex * 2 - 0.5, ez * 2 - 0.5
			local pOk, pa, pr = paintable(cx, cz, math.max(sx, sz))
			if pOk then
				-- (beyond the ring: painted - the wall, and the roof a darker band on top)
				local rh = (not ruin and not flatRoofs) and math.min(math.min(sx, sz) * 0.4, 9) or 0
				table.insert(painted, { A = pa, R = pr, W = (sx + sz) / 2, H = h, Col = t.Col, Kind = "House", Ruin = ruin,
					RoofH = rh, RoofCol = Color3.new(t.Col.R * 0.55, t.Col.G * 0.5, t.Col.B * 0.48) })
				return true
			end
			local blk = part(Vector3.new(sx, h, sz), CFrame.new(cx, y + h / 2, cz), t.Col, t.Mat)
			if q.D > 300 then blk.CastShadow = false end
			if not ruin and not flatRoofs then
				-- a pitched roof: two wedges back to back along the long side
				local rh = math.min(math.min(sx, sz) * 0.4, 9)
				local roofCol = Color3.new(t.Col.R * 0.55, t.Col.G * 0.5, t.Col.B * 0.48)
				local long, short = math.max(sx, sz), math.min(sx, sz)
				local base = CFrame.new(cx, y + h + rh / 2, cz) * (sx >= sz and CFrame.Angles(0, math.rad(90), 0) or CFrame.new())
				-- (in base's frame the ridge runs along Z, the eaves are at X = +-short/2)
				local w1 = part(Vector3.new(long, rh, short / 2), base * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, 0, -short / 4), roofCol, Enum.Material.Slate, "WedgePart")
				local w2 = part(Vector3.new(long, rh, short / 2), base * CFrame.Angles(0, math.rad(-90), 0) * CFrame.new(0, 0, -short / 4), roofCol, Enum.Material.Slate, "WedgePart")
				w1.CastShadow = false; w2.CastShadow = false
			end
		end
		if rng:NextNumber() < (war and 0.08 or 0.03) then smoke(Vector3.new(cx, y + t.Size.Y * 0.6, cz), 6) end
		return true
	end
	-- a plot: kept if it's clear; built later, nearest the battlefield first in full detail
	local function put(t, cx, cz, look, y, d)
		local yaw = math.atan2(-look.X, -look.Z)
		local quarter = math.abs(look.X) > 0.5
		local ex, ez = (quarter and t.Size.Z or t.Size.X) / 2, (quarter and t.Size.X or t.Size.Z) / 2
		local box = { cx - ex, cx + ex, cz - ez, cz + ez }
		if overlaps(box, roads, 1.5) or overlaps(box, placed, 2.5) or overlaps(box, { play }, 0) then return false end
		table.insert(placed, box)
		table.insert(pending, { T = t, X = cx, Z = cz, Yaw = yaw, Y = y, EX = ex, EZ = ez, Ruin = war and rng:NextNumber() < 0.3, D = d })
		return true
	end
	-- the crossroads, per side (d, l): where the villages are
	crossings = {}
	for _, a in segs do
		if a.Kind == "R" then
			for _, b in segs do
				if b.Kind == "C" and b.Side == a.Side and b.At > a.A and b.At < a.B and a.At > b.A and a.At < b.B then
					crossings[a.Side] = crossings[a.Side] or {}
					-- (not every crossroads has a village)
					if rng:NextNumber() < 0.7 then table.insert(crossings[a.Side], { b.At, a.At }) end
				end
			end
		end
	end
	-- fields: patches of ploughed earth, stubble and meadow in the open country (not on snow or sand)
	if not city then
		local tints = { Color3.fromRGB(104, 84, 60), Color3.fromRGB(150, 138, 90), Color3.fromRGB(92, 112, 62), Color3.fromRGB(120, 128, 74) }
		local mats = { Enum.Material.Ground, Enum.Material.Grass, Enum.Material.Grass, Enum.Material.Grass }
		for name, sd in SIDES do
			if not sd.Sea and sd.Mat ~= Enum.Material.Snow and sd.Mat ~= Enum.Material.Sand and sd.Mat ~= Enum.Material.Sandstone and sd.Mat ~= Enum.Material.Pavement then
				for _ = 1, 26 do
					local d = rng:NextNumber(MARGIN + 30, OUT + 300)
					local l = rng:NextNumber(sd.L0 - d, sd.L1 + d)
					local w, h = rng:NextNumber(50, 130), rng:NextNumber(40, 110)
					local cx, cz = at(name, d, l)
					local box = { cx - w / 2, cx + w / 2, cz - h / 2, cz + h / 2 }
					local m = math.max(w, h) / 2
					local inside = inWedge(name, d, l - m) and inWedge(name, d, l + m) and inWedge(name, d - m, l) and inWedge(name, d + m, l)
					if inside and not overlaps(box, roads, 2) and not overlaps(box, { play }, 0) then
						local k = rng:NextInteger(1, #tints)
						local f = part(Vector3.new(w, 0.2, h), CFrame.new(cx, G + 0.03, cz), tints[k]:Lerp(sd.Col, 0.35), mats[k])
						f.CastShadow = false; f.Name = "Field"
					end
				end
			end
		end
	end
	if #blds > 0 then
		-- nearest streets first, so the full clones go where you can see them best
		table.sort(segs, function(a, b)
			local da = a.Kind == "C" and a.At or a.A
			local db = b.Kind == "C" and b.At or b.A
			return da < db
		end)
		local gap = city and 3 or (village and 18 or 45)
		local nTries = 0
		for _, s in segs do
			local sd = SIDES[s.Side]
			local y = sd.Y
			for _, sgn in { -1, 1 } do
				local u = s.A + rng:NextNumber(4, 14)
				while u < s.B - 6 do
					local t = blds[rng:NextInteger(1, #blds)]
					if city then
						-- (a town's streets are lined with its bigger buildings)
						local t2 = blds[rng:NextInteger(1, #blds)]
						if t2.Size.X * t2.Size.Z * t2.Size.Y > t.Size.X * t.Size.Z * t.Size.Y then t = t2 end
					end
					local front = math.min(t.Size.X, t.Size.Z)
					local depth = math.max(t.Size.X, t.Size.Z)
					local width = t.Size.X       -- (along the street: the model's own width)
					local set = s.W / 2 + (city and 2.5 or rng:NextNumber(5, 12)) + t.Size.Z / 2
					local d, l
					if s.Kind == "R" then d, l = u + width / 2, s.At + sgn * set
					else d, l = s.At + sgn * set, u + width / 2 end
					-- (in the country the houses gather into villages at the crossroads, with a farm here and there)
					local ok = city
					if not city then
						local near = math.huge
						for _, q in crossings[s.Side] or {} do near = math.min(near, math.abs(q[1] - d) + math.abs(q[2] - l)) end
						ok = (near < (village and 110 or 70)) or rng:NextNumber() < (village and 0.08 or 0.04)
					end
					if d < OUT + 40 and inWedge(s.Side, d, l) and ok then
						local cx, cz = at(s.Side, d, l)
						-- the front faces the street
						local rx, rz
						if s.Kind == "R" then rx, rz = at(s.Side, d, s.At) else rx, rz = at(s.Side, s.At, l) end
						local look = Vector3.new(rx - cx, 0, rz - cz)
						look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
						put(t, cx, cz, look, y, d)
					end
					u += width + gap + (city and rng:NextNumber(0, 4) or rng:NextNumber(0, 30))
					nTries += 1
					if nTries % 40 == 0 then task.wait() end
				end
			end
		end
		-- in a town the blocks behind the street fronts fill in too (back courts, more houses)
		if city then
			for name, sd in SIDES do
				if not sd.Sea then
					for _ = 1, 160 do
						local d = rng:NextNumber(40, OUT)
						local l = rng:NextNumber(sd.L0 - d, sd.L1 + d)
						local t = blds[rng:NextInteger(1, #blds)]
						local cx, cz = at(name, d, l)
						local o = SIDES[name].Out
						put(t, cx, cz, Vector3.new(-o.X, 0, -o.Z), sd.Y, d)
					end
					task.wait()
				end
			end
		end
	end

	-- build the plots: the nearest in full detail (while the budget lasts), the rest as massing
	table.sort(pending, function(a, b) return a.D < b.D end)
	for i, q in pending do
		-- (the first row facing the battlefield always; the budget decides how far back the detail goes)
		q.Full = q.D < (city and 220 or 380)
		realize(q)
		if i % 40 == 0 then task.wait() end
	end
	-- ---------- the far band: out to the horizon, one plain part per block / house / wood ----------
	-- (the further out, the bigger and plainer: no roofs, no shadows, no detail - just the town's skyline, or the
	-- country's scattered villages and dark woods, so the land never just stops)
	do
		local pal = {}
		for _, t in blds do table.insert(pal, { t.Col, t.Mat, t.Size.Y }) end
		if #pal == 0 then pal = { { Color3.fromRGB(140, 130, 116), Enum.Material.Concrete, 14 } } end
		local snowy = SIDES.N.Mat == Enum.Material.Snow
		local woodCol = snowy and Color3.fromRGB(46, 62, 50) or Color3.fromRGB(62, 82, 48)
		if flatRoofs then woodCol = Color3.fromRGB(92, 98, 60) end
		local cap = math.floor((city and 2600 or 1500) * Q)
		local made = 0

		local horizon = HORIZON * (0.7 + 0.3 * Q)
		local landSides = 0
		for _, sd in SIDES do if not sd.Sea then landSides += 1 end end
		local sideCap = math.floor(cap / math.max(1, landSides))
		for name, sd in SIDES do
			made = 0
			local cap = sideCap
			if not sd.Sea then
				-- the exit roads run on to the horizon as plain strips
				for _, e in exits[name] do
					local ax, az = at(name, OUT, e.L - e.W / 2)
					local bx, bz = at(name, horizon, e.L + e.W / 2)
					local p = part(Vector3.new(math.abs(bx - ax), 0.2, math.abs(bz - az)), CFrame.new((ax + bx) / 2, G + 0.02, (az + bz) / 2), roadLook.C, roadLook.M)
					p.CastShadow = false
				end
				local d = OUT + 25
				while d < horizon and made < cap do
					local cell = (city and 60 or 90) + (d - OUT) * 0.06
					local l = sd.L0 - d + rng:NextNumber(0, cell)
					while l < sd.L1 + d and made < cap do
						local cx, cz = at(name, d + rng:NextNumber(-cell, cell) * 0.25, l)
						local n = math.noise(cx / 340, cz / 340, seed % 97 + 0.5)
						local onRoad = false
						for _, e in exits[name] do if math.abs(e.L - l) < e.W / 2 + cell * 0.5 then onRoad = true end end
						if not onRoad and inWedge(name, d, l) then
							local town = city and n > -0.45 or n > 0.32
							if town then
								local pk = pal[rng:NextInteger(1, #pal)]
								local w = cell * rng:NextNumber(0.45, 0.85)
								local h = math.max(6, pk[3] * rng:NextNumber(0.7, 1.4)) * (city and 1 or 0.8)
								farPart(Vector3.new(w, h, w * rng:NextNumber(0.6, 1)), CFrame.new(cx, G + h / 2, cz), pk[1], pk[2], "Town")
								made += 1
							elseif not city and n < -0.3 and not (sd.Mat == Enum.Material.Sand or sd.Mat == Enum.Material.Sandstone) then
								-- a wood: a dark treeline, as you see one far off (a low, long band)
								local s = cell * rng:NextNumber(0.9, 1.4)
								local th = rng:NextNumber(12, 20)
								farPart(Vector3.new(s, th, s * rng:NextNumber(0.5, 0.9)), CFrame.new(cx, G + th / 2, cz) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), woodCol, Enum.Material.Grass, "Wood")
								made += 1
							end
						end
						l += cell
					end
					d += cell
					task.wait()
				end
			end
		end
		-- paint the far band onto the ring of cards
		if #painted > 0 then
			local AS = game:GetService("AssetService")
			-- EYE: the eye's height above the land (G), the same as the cards' bottom. It's where a far house's foot
			-- lands on the card, so it has to be a real eye: the camp's (7.5) and a tank's mid-map (8). (It was 25, a
			-- camera far above any tank's: every far house was drawn 6-13 studs up, on the sky above the land line.)
			-- Drawn for the lower one, a house's foot sits on the horizon or just in front of it, never above it.
			local N, EYE, HS = 16, 7.5, 90           -- cards; the eye's height; the cards' height (studs)
			local W, H = 512, 96                     -- each card's image (about a stud a pixel at the ring)
			local step = 2 * math.pi / N
			local cardW = 2 * Rc * math.tan(math.pi / N)
			-- (the far half of it fades into the haze)
			local haze = Color3.fromRGB(176, 184, 194)
			-- (the front's usual haze from FrontLight, not the live Atmosphere: the cards are painted once, so a live read
			--  baked in whatever weather or hour was up at build time. The old live read is kept for FidOff_LightPass.)
			local fc
			if not workspace:GetAttribute("FidOff_LightPass") then
				local lp = game:GetService("Players").LocalPlayer
				local okFL, FL = pcall(require, script.Parent:FindFirstChild("FrontLight"))
				if okFL and FL then fc = FL.HazeColor(area.Name, opts.Front or (lp and lp:GetAttribute("Campaign"))) end
			end
			local atm = game:GetService("Lighting"):FindFirstChildOfClass("Atmosphere")
			if fc then haze = fc elseif atm and atm.Density > 0 then haze = atm.Color end
			table.sort(painted, function(a, b) return a.R > b.R end)
			local imgs = {}
			-- (with the editable budget full CreateEditableImage returns nil rather than erroring: that's a failure too)
			local ok = pcall(function() for i = 1, N do imgs[i] = AS:CreateEditableImage({ Size = Vector2.new(W, H) }); if not imgs[i] then error("budget", 0) end end end)
			if ok then
				-- ---- the painter: every block, house and wood as you'd see it from the camp, about a stud a pixel ----
				-- (Sky detail, 10 Dec 2026: crowned treelines, pitched roofs and chimneys, window rows, a lit and a shaded
				--  face, shelled houses broken off. All the jitter is a hash of the object's place in the list, so the
				--  skyline is the same every session; all of it is drawn once here, nothing runs after the build.)
				local OW, BL = Enum.ImageCombineType.Overwrite, Enum.ImageCombineType.BlendSourceOver
				local PXS, PYS = W / cardW, H / HS            -- pixels per stud across and up the card
				local seedK = (seed * 97) % 4294967296
				local function hsh(a)
					local x = (a * 40503 + seedK) % 4294967296
					x = bit32.bxor(x, bit32.lshift(x, 13)); x = bit32.bxor(x, bit32.rshift(x, 17)); x = bit32.bxor(x, bit32.lshift(x, 5))
					x = bit32.bxor(x, bit32.lshift(x, 13)); x = bit32.bxor(x, bit32.rshift(x, 17)); x = bit32.bxor(x, bit32.lshift(x, 5))
					return x / 4294967296
				end
				local function mul(c, k) return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1)) end
				local function rowOf(y) return H - y / HS * H end      -- height on the card (studs) -> image row
				local function rect(img, x, y, w, h, c, tr)
					local x1, y1 = math.min(x + w, W), math.min(y + h, H)
					x, y = math.max(x, 0), math.max(y, 0)
					if x1 > x and y1 > y then img:DrawRectangle(Vector2.new(x, y), Vector2.new(x1 - x, y1 - y), c, tr or 0, tr and BL or OW) end
				end
				-- the sun's side: fixed, early afternoon in the south (-Z here); a live read would bake one hour in
				local SUN = Vector3.new(-0.35, 0, -0.94).Unit
				-- the woods' mix (O.CONIFER: keyed by map, so a borrowed map shares its value) and the season
				local mix = O.CONIFER[area.Name]
				local conif, spires = mix and mix[1] or 0, mix and mix[2] or 0
				local winter = O.WINTER[area.Name] == true
				local snowCol = Color3.fromRGB(214, 220, 228)
				-- (each image column's angle off its card's middle, worked out once)
				local phi = {}
				for px = 0, W - 1 do phi[px] = math.atan(((px + 0.5) / W - 0.5) * cardW / Rc) end
				-- a wood's crowns along its length (studs from its left end): "S" spruce/fir spires, "P" pines (a flat
				-- umbrella high on bare trunks), "B" broadleaf domes (bare twigs in a winter wood)
				local function crownsOf(o, n)
					local cr, u, k = {}, -3, 0
					while u < o.W + 3 and k < 160 do
						k += 1
						local b = n * 1024 + k * 4
						local r1, r2, r3, r4 = hsh(b), hsh(b + 1), hsh(b + 2), hsh(b + 3)
						local kind = r1 < spires and "S" or (r1 < conif and "P" or "B")
						local rad, rise, gap
						if kind == "S" then rad, rise, gap = 2 + r2 * 1.5, o.H * (0.24 + r3 * 0.2), 0.8 + r3 * 0.7
						elseif kind == "P" then rad, rise, gap = 3.5 + r2 * 2, o.H * (0.2 + r3 * 0.1), 1.1 + r3 * 0.6
						else rad, rise, gap = 4 + r2 * 3.2, o.H * (0.14 + r3 * 0.14), 0.95 + r2 * 0.45 end
						if r4 > 0.95 then rise *= 1.5 elseif r4 < 0.06 then rise *= 0.3 end   -- (a tall one; a gap)
						cr[k] = { U = u, R = rad, Rise = rise, Kind = kind, Tone = 0.93 + r4 * 0.14 }
						u += rad * gap
					end
					return cr
				end
				-- a wood: column by column, its ends tapering down. In leaf: a darker body under a lighter, hazier
				-- crowned top. Pines: a dark crown with see-through trunks under it. Winter: leafless broadleaf is a
				-- lacy grey-brown you can half see through, and the spruce in it reads near-black.
				local function paintWood(img, o, n, ai, sc, px0, pxEnd, botEx, fog)
					o.Crowns = o.Crowns or crownsOf(o, n)
					local cr = o.Crowns
					local hz = math.min(fog + 0.08, 0.6)
					local bodyC = mul(o.Col, 0.86):Lerp(haze, fog)
					local topB = mul(o.Col, 1.06):Lerp(haze, hz)
					local topK = Color3.new(o.Col.R * 0.86, o.Col.G * 0.95, o.Col.B * 0.98):Lerp(haze, hz)
					local pineC = Color3.new(o.Col.R * 0.9, o.Col.G * 0.94, o.Col.B * 0.84):Lerp(haze, hz)
					local trunkC = Color3.fromRGB(74, 62, 54):Lerp(haze, fog)
					local spruceW = Color3.new(o.Col.R * 0.52, o.Col.G * 0.64, o.Col.B * 0.64):Lerp(haze, fog)
					local bareC = Color3.fromRGB(110, 99, 92):Lerp(haze, fog)
					if snowy then topB = topB:Lerp(snowCol, 0.14); topK = topK:Lerp(snowCol, 0.1); pineC = pineC:Lerp(snowCol, 0.08) end
					local a0 = o.A - (o.W / 2) / o.R
					local baseH = o.H * 0.74
					local edge = o.W * 0.12 + 6
					local splitR = math.ceil(rowOf(EYE + (baseH * 0.8 - EYE) * sc))
					local pineD = o.H * 0.32                 -- (a pine's crown depth; trunks below it)
					local j = 1
					local runX = nil                      -- (the body under the split: one rectangle per unbroken run)
					for px = px0, pxEnd - 1 do
						local th = ai + phi[px]
						local u = ((th - a0 + math.pi) % (2 * math.pi) - math.pi) * o.R
						local e = math.clamp(math.min(u, o.W - u) / edge, 0, 1)
						e = e * e * (3 - 2 * e)
						while cr[j + 1] and cr[j].U + 8 < u do j += 1 end
						local best, bc, near, nd = 0, nil, nil, math.huge
						local k = j
						while cr[k] and cr[k].U - 8 <= u do
							local c = cr[k]
							local x = math.abs(u - c.U) / c.R
							if x < 1 then
								local p
								if c.Kind == "S" then p = c.Rise * (1 - x) ^ 1.3
								elseif c.Kind == "P" then p = c.Rise * math.sqrt(math.min(1, 1.8 * (1 - x * x)))
								else p = c.Rise * math.sqrt(1 - x * x) end
								if p > best then best, bc = p, c end
							end
							if x < nd then near, nd = c, x end
							k += 1
						end
						local kind = (bc or near) and (bc or near).Kind or "B"
						-- (in leaf, broadleaf and spire columns share one body rectangle; the rest are drawn on their own)
						local plain = kind ~= "P" and not winter
						local top = baseH * (0.45 + 0.55 * e) + best * (0.55 + 0.45 * e)
						local pT = rowOf(EYE + (top - EYE) * sc)
						local r0 = math.max(math.ceil(pT), 0)
						if plain and r0 <= splitR and splitR < botEx then
							runX = runX or px
						elseif runX then
							rect(img, runX, splitR, px - runX, botEx - splitR, bodyC); runX = nil
						end
						if r0 < botEx then
							local cov = r0 - pT
							if plain then
								local tc = topB
								if bc then bc.TC = bc.TC or mul(bc.Kind == "S" and topK or topB, bc.Tone); tc = bc.TC end
								local sr = math.clamp(splitR, r0, botEx)
								rect(img, px, r0, 1, sr - r0, tc)
								if not runX then rect(img, px, sr, 1, botEx - sr, bodyC) end
								-- (the crown's edge: the part-covered pixel above, blended - a soft top, not a stair)
								if cov > 0.12 and r0 >= 1 then rect(img, px, r0 - 1, 1, 1, tc, 1 - cov) end
							elseif kind == "P" then
								-- a pine: the flat crown, then bare trunks you can see between
								local tc = pineC
								if bc then bc.TC = bc.TC or mul(pineC, bc.Tone); tc = bc.TC end
								local cb = math.clamp(math.ceil(rowOf(EYE + (top - pineD - EYE) * sc)), r0 + 1, botEx)
								rect(img, px, r0, 1, cb - r0, tc)
								rect(img, px, cb, 1, botEx - cb, trunkC, 0.45)
								if cov > 0.12 and r0 >= 1 then rect(img, px, r0 - 1, 1, 1, tc, 1 - cov) end
							elseif kind == "S" then
								-- winter spruce: near-black, solid to the ground
								local tc = spruceW
								if bc then bc.TC = bc.TC or mul(spruceW, bc.Tone):Lerp(snowCol, 0.05); tc = bc.TC end
								rect(img, px, r0, 1, botEx - r0, tc)
								if cov > 0.12 and r0 >= 1 then rect(img, px, r0 - 1, 1, 1, tc, 1 - cov) end
							else
								-- winter broadleaf: bare twigs, lacy at the top, denser with the trunks lower down
								local lace = hsh(7000000 + n * 512 + px % 512)
								local sr = math.clamp(splitR, r0, botEx)
								rect(img, px, r0, 1, sr - r0, bareC, 0.45 + lace * 0.3)
								rect(img, px, sr, 1, botEx - sr, mul(bareC, 0.9), 0.22 + lace * 0.12)
							end
						end
					end
					if runX then rect(img, runX, splitR, pxEnd - runX, botEx - splitR, bodyC) end
				end
				-- a block or house: walls (a lit face and a darker end), window rows, the roof and a chimney
				local function paintHouse(img, o, n, sc, px0, wpx, py0, botEx, fog)
					local b = n * 16
					local h1, h2, h3, h4, h5, h6 = hsh(b), hsh(b + 1), hsh(b + 2), hsh(b + 3), hsh(b + 4), hsh(b + 5)
					local out = Vector3.new(math.cos(o.A), 0, math.sin(o.A))
					local right = Vector3.new(-out.Z, 0, out.X)
					local base = o.Ruin and mul(o.Col, 0.8) or o.Col
					local wallC = mul(base, 1 + 0.07 * (-out):Dot(SUN)):Lerp(haze, fog)
					local sideLeft = h1 < 0.5
					local sideC = mul(base, 0.86 + 0.1 * (sideLeft and -right or right):Dot(SUN)):Lerp(haze, fog)
					local sw = wpx >= 5 and math.max(1, math.floor(wpx * (0.16 + h2 * 0.2))) or 0
					local sx = sideLeft and px0 or px0 + wpx - sw
					local wallPx = botEx - py0
					local jag = 0
					if o.Ruin and wallPx >= 3 then
						-- (shelled: the top broken off unevenly, two pixels at a time)
						jag = math.max(1, math.floor(wallPx * 0.45))
						for x = px0, px0 + wpx - 1 do
							local v = hsh(5000000 + n * 64 + math.floor((x - px0) / 2) % 64)
							local off = math.floor(v * v * (jag + 1))
							local inSide = sw > 0 and x >= sx and x < sx + sw
							rect(img, x, py0 + off, 1, wallPx - off, inSide and sideC or wallC)
						end
					else
						rect(img, px0, py0, wpx, wallPx, wallC)
						if sw > 0 then rect(img, sx, py0, sw, wallPx, sideC) end
					end
					-- the windows: a row of dark panes on each storey, where the wall is big enough to show them
					local storeys = math.clamp(math.floor(o.H / 10 + 0.5), 1, 7)
					local sH = o.H / storeys
					if sH * sc * PYS >= 3 and wpx >= 5 then
						local winW = math.max(1, math.floor(2.4 * sc * PXS + 0.5))
						local pitch = math.max(winW + 1, math.floor(6.5 * sc * PXS + 0.5))
						local nW = math.min(math.floor((wpx - 2 + pitch - winW) / pitch), 16)
						if nW >= 1 then
							local x0 = px0 + math.floor((wpx - (nW * pitch - pitch + winW)) / 2)
							local wc = mul(o.Col, o.Ruin and 0.28 or 0.5):Lerp(haze, fog)
							local wh = math.max(1, math.floor(sH * 0.3 * sc * PYS + 0.5))
							for s = 1, storeys do
								local r = math.floor(rowOf(EYE + ((s - 1) * sH + sH * 0.56 - EYE) * sc) - wh / 2 + 0.5)
								if r > py0 + jag and r + wh < botEx then
									for w = 0, nW - 1 do
										-- (a few blind or shuttered)
										if hsh(6000000 + n * 128 + s * 16 + w % 16) > 0.12 then rect(img, x0 + w * pitch, r, winW, wh, wc, 0.25) end
									end
								end
							end
						end
					end
					-- the roof
					local roofH = o.RoofH or 0
					local flat = flatRoofs
					if o.Kind == "Town" and not flatRoofs then
						-- (the far band's blocks: a village is nearly all pitched roofs, a city about half)
						if h3 < (city and 0.5 or 0.88) then roofH = math.min(o.W * 0.4, 9) * (city and 0.55 or 1) else flat = true end
					elseif roofH <= 0 then flat = true end
					local roofC = (o.RoofCol or Color3.new(o.Col.R * 0.55, o.Col.G * 0.5, o.Col.B * 0.48)):Lerp(haze, fog)
					local chimC = Color3.fromRGB(62, 46, 40):Lerp(haze, fog)
					if roofH > 0 and not o.Ruin then
						local rTop = math.floor(H - (EYE + (o.H + roofH - EYE) * sc) / HS * H)
						local rh = py0 - rTop
						if rh >= 1 then
							-- seen end-on (a gable: wall under the roof's two edges), hipped, or broadside
							local style = h4 < 0.34 and 1 or (h4 < 0.67 and 2 or 3)
							local rdg = wpx / 2 * (style == 1 and 0.04 or (style == 2 and 0.4 or 0.82))
							local cx = px0 + wpx / 2
							local eave = wpx / 2 + (wpx >= 8 and 1 or 0)
							local gableC = mul(base, 0.9):Lerp(haze, fog)
							for r = 0, rh - 1 do
								local hw = rdg + (eave - rdg) * (r + 0.5) / rh
								local xl = math.floor(cx - hw + 0.5)
								local xr = math.max(math.floor(cx + hw + 0.5), xl + 1)
								rect(img, xl, rTop + r, xr - xl, 1, roofC)
								if style == 1 and xr - xl > 2 and r > 0 then rect(img, xl + 1, rTop + r, xr - xl - 2, 1, gableC) end
							end
							-- a chimney through the roof
							if h5 < 0.6 and wpx >= 5 then
								local cw = wpx >= 26 and 2 or 1
								local x = math.floor(cx + (h6 - 0.5) * eave * 1.2)
								local dx = math.abs(x + cw / 2 - cx)
								local at = rTop + math.floor((eave > rdg and math.max(0, (dx - rdg) / (eave - rdg)) or 0) * rh)
								local chH = math.max(1, math.floor(rh * 0.45 + 0.5))
								rect(img, x, at - chH, cw, chH + 1, chimC)
							end
						end
					elseif flat and not o.Ruin and wpx >= 4 and wallPx >= 4 then
						-- a flat roof: the parapet a shade darker; here and there a stair-head (desert) or a chimney stack
						rect(img, px0, py0, wpx, 1, mul(base, 0.8):Lerp(haze, fog))
						if h5 < 0.45 then
							local w2 = flatRoofs and math.max(1, math.floor(wpx * 0.22)) or 1
							local hh = math.max(1, math.floor(wallPx * 0.12 + 0.5))
							rect(img, px0 + math.floor(h6 * (wpx - w2)), py0 - hh, w2, hh, flatRoofs and mul(base, 0.92):Lerp(haze, fog) or chimC)
						end
					end
				end
				local tY = os.clock()
				for n, o in painted do
					local half = (o.W / 2) / o.R
					local fog = math.clamp((o.R - Rc) / 2600, 0, 0.5)
					for i = 1, N do
						local ai = (i - 0.5) * step - math.pi
						local d0 = (o.A - half - ai + math.pi) % (2 * math.pi) - math.pi
						local lo, hi = math.max(d0, -step / 2), math.min(d0 + 2 * half, step / 2)
						if hi > lo then
							-- (where the rays from the middle to it cross the card)
							local sc = (Rc / math.cos((lo + hi) / 2)) / o.R
							local yTop, yBot = EYE + (o.H - EYE) * sc, EYE - EYE * sc
							local px0 = math.clamp(math.floor((Rc * math.tan(lo) / cardW + 0.5) * W), 0, W - 1)
							local px1 = (Rc * math.tan(hi) / cardW + 0.5) * W
							local py0 = math.clamp(math.floor(H - yTop / HS * H), 0, H - 1)
							local py1 = H - yBot / HS * H
							local wpx = math.clamp(math.ceil(px1 - px0), 1, W - px0)
							local hpx = math.clamp(math.ceil(py1 - py0), 1, H - py0)
							-- (the foot stays on the same row as before the detail pass: on the horizon or just below it)
							local botEx = py0 + hpx
							if o.Kind == "Wood" then
								paintWood(imgs[i], o, n, ai, sc, px0, math.min(W, px0 + wpx), botEx, fog)
							else
								paintHouse(imgs[i], o, n, sc, px0, wpx, py0, botEx, fog)
							end
						end
					end
					-- (a few milliseconds a frame, so the build never hitches)
					if os.clock() - tY > 0.004 then task.wait(); tY = os.clock() end
				end
				for i = 1, N do
					local ai = (i - 0.5) * step - math.pi
					local mid = Vector3.new(cx0, G + HS / 2, cz0)
					local pos = mid + Vector3.new(math.cos(ai), 0, math.sin(ai)) * Rc
					local card = part(Vector3.new(cardW + 0.6, HS, 0.2), CFrame.lookAt(pos, mid), Color3.new(), Enum.Material.SmoothPlastic)
					card.Transparency = 1; card.CastShadow = false; card.Name = "Skyline"
					local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front
					sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; sg.CanvasSize = Vector2.new(W, H)
					sg.LightInfluence = 1; sg.ClipsDescendants = true; sg.Parent = card
					local im = Instance.new("ImageLabel"); im.Size = UDim2.fromScale(1, 1); im.BackgroundTransparency = 1
					im.ImageContent = Content.fromObject(imgs[i]); im.Parent = sg
				end
			else
				-- (couldn't make the images after all: build the far band after all)
				for _, img in imgs do pcall(function() img:Destroy() end) end
				for _, o in painted do
					local p = part(Vector3.new(o.W, o.H, o.W * 0.8), CFrame.new(cx0 + math.cos(o.A) * o.R, G + o.H / 2, cz0 + math.sin(o.A) * o.R), o.Col, Enum.Material.SmoothPlastic)
					p.CastShadow = false
				end
			end
		end
	end
	-- ---------- trees: woods and hedgerows in the country, a few in the town ----------
	if potato then trees = {}; poles = {} end
	if #trees == 0 and not city and not potato then
		-- (no tree models on this front: plain broadleaf trees, or pines on snow)
		local snowy = SIDES.N.Mat == Enum.Material.Snow
		for k = 1, 3 do
			local m = Instance.new("Model"); m.Name = "Tree"
			local hgt = 10 + k * 3
			local tr = Instance.new("Part"); tr.Anchored = true; tr.CanCollide = false; tr.CanQuery = false; tr.CanTouch = false
			tr.Size = Vector3.new(1.2, hgt * 0.5, 1.2); tr.CFrame = CFrame.new(0, hgt * 0.25, 0); tr.Color = Color3.fromRGB(86, 66, 48); tr.Material = Enum.Material.Wood; tr.Parent = m
			local leafCol = snowy and Color3.fromRGB(52, 74, 56) or Color3.fromRGB(70 + k * 8, 98 + k * 6, 52)
			for j = 0, 1 do
				local b = Instance.new("Part"); b.Anchored = true; b.CanCollide = false; b.CanQuery = false; b.CanTouch = false
				b.Shape = Enum.PartType.Ball; b.Size = Vector3.one * (hgt * (0.55 - j * 0.15)); b.Material = Enum.Material.Grass
				b.CFrame = CFrame.new(0, hgt * (0.55 + j * 0.25), 0); b.Color = leafCol; b.Parent = m
			end
			m.PrimaryPart = tr
			table.insert(trees, m)
		end
	end
	if #trees > 0 then
		local nT = city and 70 or (village and 320 or 420)
		local tries = 0
		local names = {}
		for n in SIDES do if not SIDES[n].Sea then table.insert(names, n) end end
		if #names > 0 then
			local made = 0
			while made < nT and tries < nT * 4 do
				tries += 1
				local name = names[rng:NextInteger(1, #names)]
				local sd = SIDES[name]
				-- (in clumps: a wood's worth round one spot)
				local d0 = rng:NextNumber(MARGIN + 10, OUT + 200)
				local l0 = rng:NextNumber(sd.L0 - d0, sd.L1 + d0)
				for _ = 1, rng:NextInteger(3, 9) do
					local d, l = d0 + rng:NextNumber(-25, 25), l0 + rng:NextNumber(-25, 25)
					if inWedge(name, d, l) then
						local cx, cz = at(name, d, l)
						local box = { cx - 3, cx + 3, cz - 3, cz + 3 }
						if not overlaps(box, roads, 1) and not overlaps(box, placed, 1) and not overlaps(box, { play }, 0) then
							local src = trees[rng:NextInteger(1, #trees)]
							local m = scenery(src:Clone())
							local cf, size
							if m:IsA("Model") then cf, size = m:GetBoundingBox() else cf, size = m.CFrame, m.Size end
							local piv = m:GetPivot()
							local off = cf:ToObjectSpace(piv)
							m:PivotTo(CFrame.new(cx, sd.Y + size.Y / 2 - 0.4, cz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * off)
							m.Parent = holder
							made += 1
						end
					end
				end
				if tries % 30 == 0 then task.wait() end
			end
		end
	end

	-- ---------- telegraph poles / street lamps along the exit roads ----------
	if #poles > 0 then
		for name, sd in SIDES do
			for _, e in exits[name] do
				local dd = 30
				while dd < OUT * 0.8 do
					local x, z = at(name, dd, e.L + e.W / 2 + 2.5)
					local m = scenery(poles[rng:NextInteger(1, #poles)]:Clone())
					local cf, size = m:GetBoundingBox()
					local off = cf:ToObjectSpace(m:GetPivot())
					local o = sd.Out
					m:PivotTo(CFrame.lookAt(Vector3.new(x, sd.Y + size.Y / 2, z), Vector3.new(x, sd.Y + size.Y / 2, z) + o) * off)
					m.Parent = holder
					dd += 34
				end
			end
		end
	end
	return { City = city, Village = village, Used = used, Buildings = #placed, Templates = #blds, Trees = #trees, Exits = exits }
end
return O

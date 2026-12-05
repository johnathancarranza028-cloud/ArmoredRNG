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
local function dominant(m)
	local best, bv, mat
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.5 then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if not bv or v > bv then best, bv, mat = d.Color, v, d.Material end
		end
	end
	return best or Color3.fromRGB(150, 140, 125), mat or Enum.Material.Concrete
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
	local function makeHog(cf)
		if hog then
			local m = scenery(hog:Clone())
			m:PivotTo(cf * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0))
			m.Parent = holder
			return
		end
		-- (a Czech hedgehog: three steel angles crossed at the middle)
		local steel = Color3.fromRGB(62, 58, 54)
		local c = cf * CFrame.new(0, 1.9, 0) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		part(Vector3.new(0.5, 0.5, 6), c * CFrame.Angles(math.rad(35), 0, 0), steel, Enum.Material.Metal)
		part(Vector3.new(0.5, 0.5, 6), c * CFrame.Angles(0, math.rad(120), 0) * CFrame.Angles(math.rad(35), 0, 0), steel, Enum.Material.Metal)
		part(Vector3.new(0.5, 0.5, 6), c * CFrame.Angles(0, math.rad(240), 0) * CFrame.Angles(math.rad(35), 0, 0), steel, Enum.Material.Metal)
	end
	for name, sd in SIDES do
		for _, e in exits[name] do
			local span = e.W / 2 + 14
			for row = 0, 1 do
				local d = 7 + row * 6
				local l = e.L - span + (row * 2.5)
				while l <= e.L + span do
					local x, z = at(name, d, l)
					makeHog(CFrame.new(x, sd.Y, z))
					l += 5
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
		e.Acceleration = Vector3.new(1.5, 0.4, 0.8); e.LightInfluence = 1; e.Parent = a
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
	local function farPart(size, cf, col, mat)
		local ok, a, r = paintable(cf.X, cf.Z, size.X)
		if ok then
			table.insert(painted, { A = a, R = r, W = math.max(size.X, size.Z), H = size.Y + (cf.Y - size.Y / 2 - G), Col = col })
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
				table.insert(painted, { A = pa, R = pr, W = (sx + sz) / 2, H = h, Col = t.Col,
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
								farPart(Vector3.new(w, h, w * rng:NextNumber(0.6, 1)), CFrame.new(cx, G + h / 2, cz), pk[1], pk[2])
								made += 1
							elseif not city and n < -0.3 and not (sd.Mat == Enum.Material.Sand or sd.Mat == Enum.Material.Sandstone) then
								-- a wood: a dark treeline, as you see one far off (a low, long band)
								local s = cell * rng:NextNumber(0.9, 1.4)
								local th = rng:NextNumber(12, 20)
								farPart(Vector3.new(s, th, s * rng:NextNumber(0.5, 0.9)), CFrame.new(cx, G + th / 2, cz) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), woodCol, Enum.Material.Grass)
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
			local N, EYE, HS = 16, 25, 90            -- cards; the eye's height; the cards' height (studs)
			local W, H = 512, 96                     -- each card's image (about a stud a pixel at the ring)
			local step = 2 * math.pi / N
			local cardW = 2 * Rc * math.tan(math.pi / N)
			-- (the far half of it fades into the haze)
			local haze = Color3.fromRGB(176, 184, 194)
			local atm = game:GetService("Lighting"):FindFirstChildOfClass("Atmosphere")
			if atm and atm.Density > 0 then haze = atm.Color end
			table.sort(painted, function(a, b) return a.R > b.R end)
			local imgs = {}
			local ok = pcall(function() for i = 1, N do imgs[i] = AS:CreateEditableImage({ Size = Vector2.new(W, H) }) end end)
			if ok then
				for n, o in painted do
					local half = (o.W / 2) / o.R
					local col = o.Col:Lerp(haze, math.clamp((o.R - Rc) / 2600, 0, 0.5))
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
							imgs[i]:DrawRectangle(Vector2.new(px0, py0), Vector2.new(wpx, hpx), col, 0, Enum.ImageCombineType.Overwrite)
							if o.RoofH and o.RoofH > 0 then
								-- the roof: a darker, narrower band on top (a pitched roof seen end-on, near enough)
								local rTop = math.floor(H - (EYE + (o.H + o.RoofH - EYE) * sc) / HS * H)
								local inset = math.floor(wpx * 0.18)
								local rpx = math.clamp(px0 + inset, 0, W - 1)
								local ry = math.clamp(rTop, 0, H - 1)
								local rw = math.clamp(wpx - inset * 2, 1, W - rpx)
								local rhpx = math.clamp(py0 - ry, 1, H - ry)
								local rc = o.RoofCol:Lerp(haze, math.clamp((o.R - Rc) / 2600, 0, 0.5))
								imgs[i]:DrawRectangle(Vector2.new(rpx, ry), Vector2.new(rw, rhpx), rc, 0, Enum.ImageCombineType.Overwrite)
							end
						end
					end
					if n % 300 == 0 then task.wait() end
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

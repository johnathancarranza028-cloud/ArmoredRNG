--[[
	RollingHills (edit-time tool) - replaces a battlefield's lumpy terrain mounds with broad, smooth rolling hills
	like the Stalingrad approach (AreaApproach): long gentle slopes a tank drives straight over.
	RH.Run(areaName, opts) -> summary
	  1. reads the field's terrain (4-stud voxels): how high each column stands above the ground parts
	  2. blurs that wide (the hills stay where the old mounds were, as broad swells) and scales it up to opts.Height
	     (default 11), adds a gentle roll of noise
	  3. eases it down to level ground round roads, craters, buildings, zone flags and the camp, and limits the
	     slope to opts.Slope degrees (default 14)
	  4. rewrites the terrain over the field (grass, meadow grass on the tops), the flanks and the backdrop beyond
	     the field left as they were
	  5. lifts / lowers whatever stood on the ground (trees, shrubs, sandbags, trenches, fire points) to the new surface
	A copy of the old terrain goes to ServerStorage.TerrainBackups.<area>_preRolling first.
]]
local RH = {}
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local M = Enum.Material
local RES, GY = 4, 4
local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
local function bounds(inst)
	local mn, mx, any = Vector3.one * 1e9, -Vector3.one * 1e9, false
	local list = inst:IsA("BasePart") and { inst } or inst:GetDescendants()
	for _, p in list do
		if p:IsA("BasePart") then
			any = true
			local c, h = p.CFrame, p.Size / 2
			local e = Vector3.new(
				math.abs(c.XVector.X) * h.X + math.abs(c.YVector.X) * h.Y + math.abs(c.ZVector.X) * h.Z,
				math.abs(c.XVector.Y) * h.X + math.abs(c.YVector.Y) * h.Y + math.abs(c.ZVector.Y) * h.Z,
				math.abs(c.XVector.Z) * h.X + math.abs(c.YVector.Z) * h.Y + math.abs(c.ZVector.Z) * h.Z)
			mn = mn:Min(c.Position - e); mx = mx:Max(c.Position + e)
		end
	end
	return any and mn, any and mx
end

function RH.Run(areaName, opts)
	opts = opts or {}
	local A = workspace.Areas:FindFirstChild(areaName)
	if not A then return "no area" end
	local def = Defs.Get(areaName)
	local O = def.Origin
	local T = workspace.Terrain
	local XN = (A:GetAttribute("FieldXN") or 240) - 14
	local ZN = (A:GetAttribute("FieldZN") or -290) + 10
	local ZS = opts.South or 104
	local HEIGHT = opts.Height or 11
	local STEP = RES * math.tan(math.rad(opts.Slope or 14))
	-- the voxel grid over the field
	local x0 = math.floor((O.X - XN) / RES) * RES
	local z0 = math.floor((O.Z + ZN) / RES) * RES
	local x1 = math.ceil((O.X + XN) / RES) * RES
	local z1 = math.ceil((O.Z + ZS) / RES) * RES
	local region = Region3.new(Vector3.new(x0, -4, z0), Vector3.new(x1, 64, z1)):ExpandToGrid(RES)
	local rmin = region.CFrame.Position - region.Size / 2
	local mats, occs = T:ReadVoxels(region, RES)
	local NX, NY, NZ = mats.Size.X, mats.Size.Y, mats.Size.Z
	local function cellXZ(i, k) return rmin.X + (i - 0.5) * RES, rmin.Z + (k - 0.5) * RES end
	-- level ground: roads, craters, the camp, buildings, zone flags, the supply depot and gate, water
	local rpG = RaycastParams.new(); rpG.FilterType = Enum.RaycastFilterType.Include; rpG.FilterDescendantsInstances = { A.Ground }
	local keep = {}
	for _, n in { "Buildings", "SupplyDepot", "ExitGate", "BaseCamp", "TankWalls" } do
		local f = A:FindFirstChild(n)
		if f then
			local list = (f:IsA("Model") or n == "BaseCamp" or n == "SupplyDepot" or n == "ExitGate") and { f } or f:GetChildren()
			for _, c in list do local a, b = bounds(c); if a then table.insert(keep, { a - Vector3.new(3, 0, 3), b + Vector3.new(3, 0, 3) }) end end
		end
	end
	local flags = {}
	for _, z in (A:FindFirstChild("Zones") and A.Zones:GetChildren() or {}) do
		if z:IsA("Model") and z:GetAttribute("Index") then table.insert(flags, z:GetPivot().Position) end
	end
	local old, flat, water = {}, {}, {}
	local oldTop = {}
	for i = 1, NX do
		old[i], flat[i], water[i], oldTop[i] = {}, {}, {}, {}
		for k = 1, NZ do
			local x, z = cellXZ(i, k)
			local top
			for j = NY, 1, -1 do
				local mt = mats[i][j][k]
				if mt == M.Water then water[i][k] = true end
				if mt ~= M.Air and mt ~= M.Water and occs[i][j][k] > 0.02 then top = rmin.Y + (j - 1) * RES + RES / 2 + occs[i][j][k] * RES; break end
			end
			oldTop[i][k] = top
			old[i][k] = math.max(0, (top or GY) - GY)
			local gh = workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -140, 0), rpG)
			local nm = gh and gh.Instance.Name or ""
			local f = (nm:find("Road") or nm:find("Crater") or nm:find("Camp") or nm:find("Bridge") or nm:find("River")) and true or false
			if water[i][k] then f = true end
			if not f then for _, bx in keep do if x >= bx[1].X and x <= bx[2].X and z >= bx[1].Z and z <= bx[2].Z then f = true break end end end
			if not f then for _, p in flags do if (Vector2.new(x - p.X, z - p.Z)).Magnitude < 15 then f = true break end end end
			flat[i][k] = f
		end
	end
	-- distance (studs) from each cell to the nearest level-ground cell (two-pass chamfer)
	local dist = {}
	for i = 1, NX do dist[i] = {}; for k = 1, NZ do dist[i][k] = flat[i][k] and 0 or 1e6 end end
	local D2 = RES * math.sqrt(2)
	for i = 1, NX do for k = 1, NZ do
		local d = dist[i][k]
		if i > 1 then d = math.min(d, dist[i - 1][k] + RES); if k > 1 then d = math.min(d, dist[i - 1][k - 1] + D2) end; if k < NZ then d = math.min(d, dist[i - 1][k + 1] + D2) end end
		if k > 1 then d = math.min(d, dist[i][k - 1] + RES) end
		dist[i][k] = d
	end end
	for i = NX, 1, -1 do for k = NZ, 1, -1 do
		local d = dist[i][k]
		if i < NX then d = math.min(d, dist[i + 1][k] + RES); if k < NZ then d = math.min(d, dist[i + 1][k + 1] + D2) end; if k > 1 then d = math.min(d, dist[i + 1][k - 1] + D2) end end
		if k < NZ then d = math.min(d, dist[i][k + 1] + RES) end
		dist[i][k] = d
	end end
	-- 1. the wide blur: the old mounds become broad swells (separable Gaussian, sigma ~ opts.Spread studs)
	local sigma = (opts.Spread or 22) / RES
	local R = math.ceil(sigma * 2.5)
	local w = {}
	for d = -R, R do w[d] = math.exp(-(d * d) / (2 * sigma * sigma)) end
	local tmp, blur = {}, {}
	for i = 1, NX do
		tmp[i] = {}
		for k = 1, NZ do
			local s, ws = 0, 0
			for d = -R, R do local v = old[i][k + d]; if v then s += v * w[d]; ws += w[d] end end
			tmp[i][k] = s / ws
		end
	end
	local mx = 0
	for i = 1, NX do
		blur[i] = {}
		for k = 1, NZ do
			local s, ws = 0, 0
			for d = -R, R do local row = tmp[i + d]; if row then s += row[k] * w[d]; ws += w[d] end end
			blur[i][k] = s / ws
			mx = math.max(mx, blur[i][k])
		end
	end
	-- 2. scale up to the hill height, a gentle roll on top, eased to level ground near roads / buildings / flags
	local seed = #areaName * 31.7
	local H = {}
	for i = 1, NX do
		H[i] = {}
		for k = 1, NZ do
			local x, z = cellXZ(i, k)
			local h = mx > 0 and (blur[i][k] / mx) ^ 0.8 * HEIGHT or 0
			local nz = math.noise(x / 60, z / 60, seed) + 0.45 * math.noise(x / 25, z / 25, seed + 7)
			h += (opts.Roll or 2.2) * math.max(0, nz + 0.05)
			h *= smooth((dist[i][k] - 2) / 18)
			-- level where the field meets its edges (the flank banks and the camp side stay as they are)
			local lx, lz = x - O.X, z - O.Z
			h *= smooth((XN - math.abs(lx)) / 16) * smooth((lz - ZN) / 16) * smooth((ZS - lz) / 16)
			H[i][k] = h
		end
	end
	-- 3. slope limit: cut the high side down (never steeper than STEP per cell)
	local DG = math.sqrt(2)
	for _ = 1, 60 do
		local changed = false
		for i = 1, NX do for k = 1, NZ do
			local lim = H[i][k]
			for a = -1, 1 do for c = -1, 1 do
				if a ~= 0 or c ~= 0 then
					local row = H[i + a]; local v = row and row[k + c]
					if v then local m = v + STEP * ((a ~= 0 and c ~= 0) and DG or 1); if m < lim then lim = m end end
				end
			end end
			if lim < H[i][k] - 0.01 then H[i][k] = math.max(0, lim); changed = true end
		end end
		if not changed then break end
	end
	-- 4. write the terrain: solid from y 0 up to the new surface; nothing above the ground where it's level
	local grass, meadow = opts.Grass or M.Grass, opts.Meadow or M.LeafyGrass
	local maxH = 0
	for i = 1, NX do
		for k = 1, NZ do
			if water[i][k] then continue end
			local h = H[i][k]
			maxH = math.max(maxH, h)
			for j = 1, NY do
				local yb = rmin.Y + (j - 1) * RES
				if yb >= 0 then
					-- (the surface runs on just under the ground parts where it's level, so a hill rises straight out
					-- of the ground with no lip at its foot)
					local s = GY - 0.5 + h
					local o = math.clamp((s - yb - RES / 2) / RES, 0, 1)
					if o > 0.02 then mats[i][j][k] = (h > HEIGHT * 0.55) and meadow or grass; occs[i][j][k] = o
					else mats[i][j][k] = M.Air; occs[i][j][k] = 0 end
				end
			end
		end
	end
	if opts.DryRun then return string.format("%s (dry): %dx%d cells, old max %.1f, new max %.1f", areaName, NX, NZ, mx, maxH) end
	pcall(function()
		local bf = game.ServerStorage:FindFirstChild("TerrainBackups") or Instance.new("Folder")
		bf.Name = "TerrainBackups"; bf.Parent = game.ServerStorage
		local nm = areaName .. "_preRolling"
		if not bf:FindFirstChild(nm) then
			local lo, hi = rmin / RES, (rmin + region.Size) / RES
			local tr = T:CopyRegion(Region3int16.new(Vector3int16.new(lo.X, lo.Y, lo.Z), Vector3int16.new(hi.X - 1, hi.Y - 1, hi.Z - 1)))
			tr.Name = nm; tr:SetAttribute("Corner", Vector3.new(lo.X, lo.Y, lo.Z)); tr.Parent = bf
		end
	end)
	T:WriteVoxels(region, RES, mats, occs)
	-- 5. everything that stood on the ground moves to the new surface
	local function cellOf(p)
		local i = math.floor((p.X - rmin.X) / RES) + 1
		local k = math.floor((p.Z - rmin.Z) / RES) + 1
		if i < 1 or k < 1 or i > NX or k > NZ then return nil end
		return i, k
	end
	local moved = 0
	for _, n in { "Dressing", "Props", "FirePoints", "Barricades", "TankNoGo" } do
		local f = A:FindFirstChild(n)
		if f then
			for _, c in f:GetChildren() do
				local p, bottom
				if c:IsA("Model") then local cf, sz = c:GetBoundingBox(); p = cf.Position; bottom = p.Y - sz.Y / 2
				elseif c:IsA("BasePart") then p = c.Position; bottom = p.Y - c.Size.Y / 2
				elseif c:IsA("Attachment") then p = c.WorldPosition; bottom = p.Y end
				local i, k
				if p then i, k = cellOf(p) end
				if i then
					-- (opts.Rerun: things were already moved by a run that put the surface at GY + H)
					local was = opts.Rerun and (GY + H[i][k]) or (GY + old[i][k])
					local now = GY + math.max(0, H[i][k] - 0.5)
					if math.abs(now - was) > 0.15 and math.abs(bottom - was) < 3.5 then
						local off = Vector3.new(0, now - was, 0)
						if c:IsA("Model") then c:PivotTo(c:GetPivot() + off) elseif c:IsA("BasePart") then c.CFrame += off else c.WorldPosition += off end
						moved += 1
					end
				end
			end
		end
	end
	A:SetAttribute("RollingHills", true)
	return string.format("%s: %dx%d cells, old mounds max %.1f (blurred), new hills max %.1f, moved %d things", areaName, NX, NZ, mx, maxH, moved)
end
return RH

--[[
	HillSmoother (edit-time tool) - reshapes an area's terrain hills so tanks can drive up them.
	The old hills were steep blobs and narrow ridges: tanks nosed onto them and hung on the crest.
	H.Run(areaName, opts) -> stats
	  1. reads the terrain over the area (4-stud voxels) into a height field
	  2. smooths it (two 5x5 Gaussian passes: crests come down, the feet spread out)
	  3. limits the slope everywhere to opts.Slope degrees (default 20) by building up the lower side
	  4. writes it back, keeping each column's surface material
	  5. lifts / lowers anything that stood on a hill (trees, shrubs, sandbags, fire points) by the change
	Left alone: tall mountains (> opts.Mountain studs above the ground, the map's walls), the base camp, roads,
	buildings, barricades, the supply depot, the exit gate, and water.
]]
local H = {}
local RES = 4
local NATURAL = { Grass = true, LeafyGrass = true, Ground = true, Mud = true, Sand = true, Snow = true, Glacier = false, Rock = true, Sandstone = true, Limestone = true }

local function bounds(inst)
	local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
	local any = false
	local list = inst:IsA("BasePart") and { inst } or inst:GetDescendants()
	for _, p in list do
		if p:IsA("BasePart") then
			any = true
			local c = p.CFrame; local h = p.Size / 2
			local e = Vector3.new(
				math.abs(c.XVector.X) * h.X + math.abs(c.YVector.X) * h.Y + math.abs(c.ZVector.X) * h.Z,
				math.abs(c.XVector.Y) * h.X + math.abs(c.YVector.Y) * h.Y + math.abs(c.ZVector.Y) * h.Z,
				math.abs(c.XVector.Z) * h.X + math.abs(c.YVector.Z) * h.Y + math.abs(c.ZVector.Z) * h.Z)
			mn = mn:Min(c.Position - e); mx = mx:Max(c.Position + e)
		end
	end
	return any and mn, any and mx
end

function H.Run(areaName, opts)
	opts = opts or {}
	local A = workspace.Areas:FindFirstChild(areaName)
	if not A then return "no area" end
	local T = workspace.Terrain
	local slope = math.rad(opts.Slope or 20)
	local STEP = RES * math.tan(slope)
	local MOUNTAIN = opts.Mountain or 22
	local ground = A:FindFirstChild("Ground")
	local mn, mx = bounds(ground)
	local Z = A:FindFirstChild("Zones")
	if Z then local a, b = bounds(Z); if a then mn = mn:Min(a); mx = mx:Max(b) end end
	-- the region, on the voxel grid
	local x0, z0 = math.floor(mn.X / RES) * RES, math.floor(mn.Z / RES) * RES
	local x1, z1 = math.ceil(mx.X / RES) * RES, math.ceil(mx.Z / RES) * RES
	local y0, y1 = -8, opts.Top or 72
	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)):ExpandToGrid(RES)
	local mats, occs = T:ReadVoxels(region, RES)
	local size = mats.Size
	local NX, NY, NZ = size.X, size.Y, size.Z
	local rmin = region.CFrame.Position - region.Size / 2
	-- keep-out zones (boxes, in XZ)
	local keep = {}
	for _, n in { "BaseCamp", "Buildings", "SupplyDepot", "ExitGate", "TankWalls" } do
		local f = A:FindFirstChild(n)
		if f then
			local list = (n == "BaseCamp" or n == "SupplyDepot" or n == "ExitGate") and { f } or f:GetChildren()
			for _, c in list do
				local a, b = bounds(c)
				if a then table.insert(keep, { a - Vector3.new(2, 0, 2), b + Vector3.new(2, 0, 2) }) end
			end
		end
	end
	-- the ground parts (roads are parts named Road*)
	local rpG = RaycastParams.new(); rpG.FilterType = Enum.RaycastFilterType.Include
	rpG.FilterDescendantsInstances = { ground }
	local function cellXZ(i, k) return rmin.X + (i - 0.5) * RES, rmin.Z + (k - 0.5) * RES end
	local hgt, base, surf, allow, locked = {}, {}, {}, {}, {}
	local matCount = {}
	for i = 1, NX do
		hgt[i], base[i], surf[i], allow[i], locked[i] = {}, {}, {}, {}, {}
		for k = 1, NZ do
			local x, z = cellXZ(i, k)
			-- the ground part under it
			local was = {}
			local gh = workspace:Raycast(Vector3.new(x, y1 + 50, z), Vector3.new(0, -(y1 - y0 + 100), 0), rpG)
			local b = gh and gh.Position.Y or nil
			local roadish = gh and (gh.Instance.Name:find("Road") or gh.Instance.Name:find("Crater") or gh.Instance.Name:find("Camp")) and true or false
			-- the terrain column's top
			local top, m, water = nil, nil, false
			for j = NY, 1, -1 do
				local mt = mats[i][j][k]
				if mt == Enum.Material.Water then water = true end
				if mt ~= Enum.Material.Air and mt ~= Enum.Material.Water and occs[i][j][k] > 0.02 then
					-- (smooth terrain draws the surface half a voxel above the top voxel's bottom, plus its
					--  occupancy in voxels: measured - occ 0 -> centre, 0.5 -> top face, 1 -> next centre)
					top = rmin.Y + (j - 1) * RES + RES / 2 + occs[i][j][k] * RES; m = mt
					break
				end
			end
			if m then matCount[m] = (matCount[m] or 0) + 1 end
			local ground0 = b or (top and rmin.Y) or nil
			local h = math.max(top or -1e9, b or -1e9)
			if h < -1e8 then h = nil end
			hgt[i][k] = h; base[i][k] = b or rmin.Y; surf[i][k] = m
			local inKeep = false
			for _, bx in keep do
				if x >= bx[1].X and x <= bx[2].X and z >= bx[1].Z and z <= bx[2].Z then inKeep = true break end
			end
			local ok = h ~= nil and not water and not inKeep and not roadish and (m == nil or NATURAL[m.Name] ~= false)
			allow[i][k] = ok
			locked[i][k] = h ~= nil and b ~= nil and (h - b) > MOUNTAIN or (h ~= nil and b == nil and (h - rmin.Y) > MOUNTAIN + 8)
		end
	end
	-- holes (no ground part found, no terrain): the usual ground level, fixed - so a bank next to one still
	-- gets ramped down to it
	local bs = {}
	for i = 1, NX do for k = 1, NZ do if hgt[i][k] then table.insert(bs, base[i][k]) end end end
	table.sort(bs)
	local med = bs[math.max(1, math.floor(#bs / 2))] or 1
	for i = 1, NX do for k = 1, NZ do
		if not hgt[i][k] then hgt[i][k] = med; base[i][k] = med; allow[i][k] = false; locked[i][k] = false end
	end end
	-- next to a road / building plot nothing is built up (smooth terrain would spill over the road's edge)
	local noFill = {}
	for i = 1, NX do
		noFill[i] = {}
		for k = 1, NZ do
			local near = false
			for a = -1, 1 do for c = -1, 1 do
				local row = allow[i + a]
				if row and row[k + c] == false then near = true end
			end end
			noFill[i][k] = near
		end
	end
	-- the area's usual hill surface
	local common, cn = Enum.Material.Grass, 0
	for m, n in matCount do if n > cn then common, cn = m, n end end
	-- 1. Gaussian smoothing (only cells that may change; the rest act as fixed edges)
	local W = { 1, 4, 6, 4, 1 }
	local cur = hgt
	for pass = 1, (opts.Blur or 2) do
		local nxt = {}
		for i = 1, NX do
			nxt[i] = {}
			for k = 1, NZ do
				local h = cur[i][k]
				if h and allow[i][k] and not locked[i][k] then
					local s, w = 0, 0
					for a = -2, 2 do
						for c = -2, 2 do
							local row = cur[i + a]
							local v = row and row[k + c]
							-- (mountains don't bleed into the field)
							if v and not locked[i + a][k + c] then local ww = W[a + 3] * W[c + 3]; s += v * ww; w += ww end
						end
					end
					local v = w > 0 and s / w or h
					if noFill[i][k] then v = math.min(v, h) end
					nxt[i][k] = math.max(base[i][k], v)
				else
					nxt[i][k] = h
				end
			end
		end
		cur = nxt
	end
	-- 2. slope limit: build up the low side (never steeper than STEP per cell)
	local D = math.sqrt(2)
	for pass = 1, 40 do
		local changed = false
		for i = 1, NX do
			for k = 1, NZ do
				if allow[i][k] and not locked[i][k] and not noFill[i][k] and cur[i][k] then
					local need = cur[i][k]
					for a = -1, 1 do
						for c = -1, 1 do
							if a ~= 0 or c ~= 0 then
								local row = cur[i + a]
								local v = row and row[k + c]
								if v and not locked[i + a][k + c] then
									local lim = v - STEP * ((a ~= 0 and c ~= 0) and D or 1)
									if lim > need then need = lim end
								end
							end
						end
					end
					if need > cur[i][k] + 0.01 then cur[i][k] = need; changed = true end
				end
			end
		end
		if not changed then break end
	end
	-- 3. and cut the high side down to the same slope: a plateau that stops at a road, a building plot or a
	--    zone's square used to end in a sheer bank; now it ramps down onto it
	for pass = 1, 80 do
		local changed = false
		for i = 1, NX do
			for k = 1, NZ do
				if allow[i][k] and not locked[i][k] and cur[i][k] then
					local lim = cur[i][k]
					for a = -1, 1 do
						for c = -1, 1 do
							if a ~= 0 or c ~= 0 then
								local row = cur[i + a]
								local v = row and row[k + c]
								if v and not locked[i + a][k + c] then
									local m = v + STEP * ((a ~= 0 and c ~= 0) and D or 1)
									if m < lim then lim = m end
								end
							end
						end
					end
					lim = math.max(lim, base[i][k])
					if lim < cur[i][k] - 0.01 then cur[i][k] = lim; changed = true end
				end
				end
			end
		if not changed then break end
	end
	-- the material for new ground: the nearest terrain surface's
	local function matNear(i, k)
		for r = 0, 4 do
			for a = -r, r do
				for c = -r, r do
					local row = surf[i + a]
					local m = row and row[k + c]
					if m then return m end
				end
			end
		end
		return common
	end
	-- 3. write back the columns that changed
	local nChanged, raised, lowered, maxUp, maxDown = 0, 0, 0, 0, 0
	local delta = {}
	for i = 1, NX do
		delta[i] = {}
		for k = 1, NZ do
			local old, new = hgt[i][k], cur[i][k]
			delta[i][k] = 0
			if old and new and math.abs(new - old) > 0.25 then
				nChanged += 1
				delta[i][k] = new - old
				if new > old then raised += 1; maxUp = math.max(maxUp, new - old) else lowered += 1; maxDown = math.max(maxDown, old - new) end
				local m = surf[i][k] or matNear(i, k)
				local b = base[i][k]
				local from = math.min(old, new) - 2 * RES
				-- the top voxel for this surface height, and its occupancy
				local jTop = math.floor((new - RES / 2 - rmin.Y) / RES) + 1
				local ybTop = rmin.Y + (jTop - 1) * RES
				local oTop = math.clamp((new - ybTop - RES / 2) / RES, 0.02, 1)
				for j = 1, NY do
					local yb = rmin.Y + (j - 1) * RES
					if yb + RES > from then
						if j < jTop then
							if mats[i][j][k] == Enum.Material.Air or mats[i][j][k] == Enum.Material.Water then mats[i][j][k] = m end
							occs[i][j][k] = 1
						elseif j == jTop then
							mats[i][j][k] = m
							occs[i][j][k] = oTop
						else
							mats[i][j][k] = Enum.Material.Air; occs[i][j][k] = 0
						end
					end
				end
			end
		end
	end
	if not opts.DryRun then
		-- a copy of the old terrain first (ServerStorage.TerrainBackups.<area>, put back with Terrain:PasteRegion)
		pcall(function()
			local bf = game.ServerStorage:FindFirstChild("TerrainBackups") or Instance.new("Folder")
			bf.Name = "TerrainBackups"; bf.Parent = game.ServerStorage
			if not bf:FindFirstChild(areaName) then
				local lo, hi = rmin / RES, (rmin + region.Size) / RES
				local r16 = Region3int16.new(Vector3int16.new(lo.X, lo.Y, lo.Z), Vector3int16.new(hi.X - 1, hi.Y - 1, hi.Z - 1))
				local tr = T:CopyRegion(r16); tr.Name = areaName
				tr:SetAttribute("Corner", Vector3.new(lo.X, lo.Y, lo.Z))
				tr.Parent = bf
			end
		end)
		T:WriteVoxels(region, RES, mats, occs)
	end
	-- 4. whatever stood on a hill moves with it
	local moved = 0
	local function dAt(p)
		local i = math.floor((p.X - rmin.X) / RES) + 1
		local k = math.floor((p.Z - rmin.Z) / RES) + 1
		local row = delta[i]
		return row and row[k] or 0, i, k
	end
	if not opts.DryRun then
		for _, n in { "Dressing", "Props", "FirePoints", "TankNoGo", "Barricades" } do
			local f = A:FindFirstChild(n)
			if f then
				for _, c in f:GetChildren() do
					local p, bottom
					if c:IsA("Model") then
						local cf, sz = c:GetBoundingBox(); p = cf.Position; bottom = p.Y - sz.Y / 2
					elseif c:IsA("BasePart") then p = c.Position; bottom = p.Y - c.Size.Y / 2
					elseif c:IsA("Attachment") then p = c.WorldPosition; bottom = p.Y end
					if p then
						local d, i, k = dAt(p)
						local old = hgt[i] and hgt[i][k]
						-- (only things resting on the old surface, give or take)
						if d ~= 0 and old and math.abs(bottom - old) < 3.5 then
							local off = Vector3.new(0, d, 0)
							if c:IsA("Model") then c:PivotTo(c:GetPivot() + off)
							elseif c:IsA("BasePart") then c.CFrame += off
							else c.WorldPosition += off end
							moved += 1
						end
					end
				end
			end
		end
	end
	local probe = ""
	for _, p in opts.Probe or {} do
		local i = math.floor((p.X - rmin.X) / RES) + 1
		local k = math.floor((p.Z - rmin.Z) / RES) + 1
		probe ..= string.format("\n[%d,%d] old %.1f new %.1f base %.1f allow %s locked %s surf %s", i, k, hgt[i][k] or -99, cur[i][k] or -99, base[i][k] or -99, tostring(allow[i][k]), tostring(locked[i][k]), tostring(surf[i][k]))
	end
	return probe .. string.format("%s: %dx%d cells, changed %d (raised %d max +%.1f, lowered %d max -%.1f), moved %d things, surface %s", areaName, NX, NZ, nChanged, raised, maxUp, lowered, maxDown, moved, common.Name)
end
return H

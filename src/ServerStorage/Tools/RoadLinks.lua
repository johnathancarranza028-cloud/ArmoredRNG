--[[
	RoadLinks — no road on a map just stops in the middle of nowhere.
	For every road end that doesn't meet another road (and isn't running off the edge of the map):
	  1. straight on: the road is carried on to the next road ahead (up to 170 studs) if nothing built is in the way
	  2. a dog-leg: a new stretch runs off to the side from the end of the road to the nearest road there
	  3. otherwise the end is closed off with a roadblock (concrete blocks and a barrier pole) so it reads,
	     and drives, as a real dead end
	Trees, bushes and loose props standing on a new stretch of road are cleared away; buildings, walls,
	barricades and tank no-go volumes are never driven through.
	R.Run(areaName) -> summary. New road parts are named "RoadLink" (marked Joined), roadblocks "RoadBlock"
	(in Barricades). Re-run RoadWorks afterwards for the road dressing.
	11 Dec 2026: a new stretch stops at the near edge of the road it meets (it used to run 0.6 studs into it, and a
	road end already overlapping another counted as a gap), and RoadWorks.Untangle runs at the end, so no two
	road surfaces ever overlap. Only flat, square road parts are measured (Untangle's wedge triangles are left out).
]]
local R = {}
local function isRoad(d) return d:IsA("BasePart") and (d.Name:find("Road") ~= nil or d.Name == "Lane" or d.Name == "CrossStreet") and d.Name ~= "RoadBlock" end
local function rectOf(p)
	local h = p.Size / 2
	local ax = math.abs(p.CFrame.RightVector.X) > 0.5
	local sx, sz = ax and h.X or h.Z, ax and h.Z or h.X
	return { x0 = p.Position.X - sx, x1 = p.Position.X + sx, z0 = p.Position.Z - sz, z1 = p.Position.Z + sz, part = p, top = p.Position.Y + h.Y }
end
local function inside(r, x, z, pad) return x >= r.x0 - pad and x <= r.x1 + pad and z >= r.z0 - pad and z <= r.z1 + pad end

function R.Run(areaName)
	local area = workspace.Areas:FindFirstChild(areaName)
	local mod = game.ReplicatedStorage.Squads.Maps:FindFirstChild(areaName)
	if not area or not mod then return areaName .. ": no area" end
	local c = mod:Clone(); c.Parent = mod.Parent; local D = require(c); c:Destroy()
	local BX0, BZ0, BX1, BZ1 = D.X0, D.Z0, D.X0 + D.COLS * D.CELL, D.Z0 + D.ROWS * D.CELL
	local roads = {}
	for _, d in area.Ground:GetDescendants() do
		if isRoad(d) and d.ClassName == "Part" and math.abs(d.CFrame.UpVector.Y) > 0.99 then table.insert(roads, rectOf(d)) end
	end
	-- what a road may not be laid through / what gets cleared off it
	local hard, soft = {}, {}
	for _, n in { "Buildings", "Barricades", "TankNoGo", "Boundary", "Landmarks", "TankWalls", "ExitGate", "SupplyDepot", "BaseCamp" } do local f = area:FindFirstChild(n); if f then table.insert(hard, f) end end
	for _, n in { "Nature", "Props" } do local f = area:FindFirstChild(n); if f then table.insert(soft, f) end end
	local opH = OverlapParams.new(); opH.FilterType = Enum.RaycastFilterType.Include; opH.FilterDescendantsInstances = hard
	local opS = OverlapParams.new(); opS.FilterType = Enum.RaycastFilterType.Include; opS.FilterDescendantsInstances = soft
	local function box(x0, x1, z0, z1, y) return CFrame.new((x0 + x1) / 2, y + 3, (z0 + z1) / 2), Vector3.new(math.max(0.5, x1 - x0), 5, math.max(0.5, z1 - z0)) end
	local function clear(x0, x1, z0, z1, y)
		local cf, sz = box(x0, x1, z0, z1, y)
		for _, q in workspace:GetPartBoundsInBox(cf, sz, opH) do
			-- NoGo volumes count (pathfinding avoids them); anything else only if it's solid
			if q:FindFirstChildOfClass("PathfindingModifier") or (q.CanCollide and q.Transparency < 0.95) then return false end
		end
		return true
	end
	local cleared = 0
	local function sweep(x0, x1, z0, z1, y)
		local cf, sz = box(x0, x1, z0, z1, y)
		for _, q in workspace:GetPartBoundsInBox(cf, sz, opS) do
			local top = q
			while top.Parent and not table.find(soft, top.Parent) do top = top.Parent end
			if top.Parent then top:Destroy(); cleared += 1 end
		end
	end
	local linkFolder = area.Ground:FindFirstChild("RoadLinks") or Instance.new("Folder"); linkFolder.Name = "RoadLinks"; linkFolder.Parent = area.Ground
	local function lay(src, x0, x1, z0, z1)
		local p = src.part:Clone()
		for _, ch in p:GetChildren() do ch:Destroy() end
		p.Name = "RoadLink"
		p.Size = Vector3.new(x1 - x0, src.part.Size.Y, z1 - z0)
		p.CFrame = CFrame.new((x0 + x1) / 2, src.part.Position.Y, (z0 + z1) / 2)
		p:SetAttribute("Joined", true)
		p.Parent = linkFolder
		sweep(x0, x1, z0, z1, src.top)
		local r = rectOf(p); table.insert(roads, r)
		return r
	end
	-- the roadblock that closes a real dead end
	local function block(x, z, y, alongX, w, outward)
		local m = Instance.new("Model"); m.Name = "RoadBlock"
		local function P(size, cf, col, mat)
			local p = Instance.new("Part"); p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat
			p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth; p.Parent = m; return p
		end
		local yaw = alongX and 0 or math.rad(90)          -- the barrier lies across the road
		local base = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local half = w / 2
		for _, s in { -1, 1 } do
			P(Vector3.new(1.4, 1.6, 1.4), base * CFrame.new(0, 0.8, s * (half - 0.9)), Color3.fromRGB(150, 146, 136), Enum.Material.Concrete)
		end
		local pole = P(Vector3.new(0.35, 0.35, w - 1.2), base * CFrame.new(0, 1.35, 0), Color3.fromRGB(230, 226, 214), Enum.Material.Wood)
		for k = -2, 2 do
			P(Vector3.new(0.38, 0.38, (w - 1.2) / 10), base * CFrame.new(0, 1.35, k * (w - 1.2) / 5), Color3.fromRGB(190, 40, 32), Enum.Material.SmoothPlastic)
		end
		-- low concrete blocks in between so nothing drives past
		for k = -1, 1 do P(Vector3.new(1.1, 0.9, 1.6), base * CFrame.new(0, 0.45, k * (half - 2) * 0.6), Color3.fromRGB(136, 132, 124), Enum.Material.Concrete) end
		m.PrimaryPart = pole
		m.Parent = area:FindFirstChild("Barricades") or area
	end

	-- a fresh run decides the dead ends again
	local bf = area:FindFirstChild("Barricades")
	if bf then for _, b in bf:GetChildren() do if b.Name == "RoadBlock" then b:Destroy() end end end
	local nStraight, nLeg, nBlock, nEdge = 0, 0, 0, 0
	local count = #roads
	for i = 1, count do
		local r = roads[i]
		local ax = (r.x1 - r.x0) >= (r.z1 - r.z0)
		local w = ax and (r.z1 - r.z0) or (r.x1 - r.x0)
		for _, e in { -1, 1 } do
			local ex = ax and (e < 0 and r.x0 or r.x1) or (r.x0 + r.x1) / 2
			local ez = ax and (r.z0 + r.z1) / 2 or (e < 0 and r.z0 or r.z1)
			local touching = false
			-- (a road that runs a few studs past a crossing road is only an overhang, not a dead end)
			for j, o in roads do if o ~= r and inside(o, ex, ez, math.max(1.2, w * 0.8)) then touching = true break end end
			local atEdge = ex - BX0 < 26 or BX1 - ex < 26 or ez - BZ0 < 26 or BZ1 - ez < 26
			if atEdge and not touching then nEdge += 1 end
			-- (a road running up to the map's edge is joined up too where it can be, but never barricaded)
			if not touching then
				local done = false
				-- 1. straight on to the next road ahead
				local best, bo
				for _, o in roads do if o ~= r then
					local d
					if ax then if ez >= o.z0 + 1 and ez <= o.z1 - 1 then d = e > 0 and (o.x0 - ex) or (ex - o.x1) end
					else if ex >= o.x0 + 1 and ex <= o.x1 - 1 then d = e > 0 and (o.z0 - ez) or (ez - o.z1) end end
					if d and d > 0.05 and (not best or d < best) then best, bo = d, o end
				end end
				if best and best <= 170 then
					local reach = best
					local x0, x1, z0, z1
					if ax then x0, x1 = e > 0 and ex or ex - reach, e > 0 and ex + reach or ex; z0, z1 = r.z0, r.z1
					else z0, z1 = e > 0 and ez or ez - reach, e > 0 and ez + reach or ez; x0, x1 = r.x0, r.x1 end
					if clear(x0 + (ax and 0 or 1), x1 - (ax and 0 or 1), z0 + (ax and 1 or 0), z1 - (ax and 1 or 0), r.top) then
						lay(r, x0, x1, z0, z1); nStraight += 1; done = true
					end
				end
				-- 2. a dog-leg off to the side, from the last road-width square of this road
				for back = 0, 2 do
				if done then break end
				local len = ax and (r.x1 - r.x0) or (r.z1 - r.z0)
				if back * w + w > len then break end
				do
					local sqx0, sqx1, sqz0, sqz1
					local bx, bz = ax and (ex - e * back * w) or ex, ax and ez or (ez - e * back * w)
					if ax then sqx0, sqx1 = e > 0 and bx - w or bx, e > 0 and bx or bx + w; sqz0, sqz1 = r.z0, r.z1
					else sqz0, sqz1 = e > 0 and bz - w or bz, e > 0 and bz or bz + w; sqx0, sqx1 = r.x0, r.x1 end
					local cx, cz = (sqx0 + sqx1) / 2, (sqz0 + sqz1) / 2
					local options = {}
					for _, s in { -1, 1 } do
						local bb, bo2
						for _, o in roads do if o ~= r then
							local d
							if ax then if cx >= o.x0 + 1 and cx <= o.x1 - 1 then d = s > 0 and (o.z0 - sqz1) or (sqz0 - o.z1) end
							else if cz >= o.z0 + 1 and cz <= o.z1 - 1 then d = s > 0 and (o.x0 - sqx1) or (sqx0 - o.x1) end end
							if d and d > 0.05 and (not bb or d < bb) then bb, bo2 = d, o end
						end end
						if bb and bb <= 130 then table.insert(options, { s = s, d = bb }) end
					end
					table.sort(options, function(a, b) return a.d < b.d end)
					for _, op in options do
						local reach = op.d
						local x0, x1, z0, z1
						if ax then x0, x1 = sqx0, sqx1; z0, z1 = op.s > 0 and sqz1 or sqz0 - reach, op.s > 0 and sqz1 + reach or sqz0
						else z0, z1 = sqz0, sqz1; x0, x1 = op.s > 0 and sqx1 or sqx0 - reach, op.s > 0 and sqx1 + reach or sqx0 end
						if clear(x0 + (ax and 1 or 0), x1 - (ax and 1 or 0), z0 + (ax and 0 or 1), z1 - (ax and 0 or 1), r.top) then
							lay(r, x0, x1, z0, z1); nLeg += 1; done = true; break
						end
					end
				end
				end
				-- 2b. on a little, then off to the side: carry the road on until a side road is within reach of a turn
				if not done then
					for a = 6, 140, 4 do
						local x0, x1, z0, z1
						if ax then x0, x1 = e > 0 and ex or ex - a, e > 0 and ex + a or ex; z0, z1 = r.z0, r.z1
						else z0, z1 = e > 0 and ez or ez - a, e > 0 and ez + a or ez; x0, x1 = r.x0, r.x1 end
						if not clear(x0 + (ax and 0 or 1), x1 - (ax and 0 or 1), z0 + (ax and 1 or 0), z1 - (ax and 1 or 0), r.top) then break end
						-- the corner square at the new end
						local sqx0, sqx1, sqz0, sqz1
						if ax then sqx0, sqx1 = e > 0 and x1 - w or x0, e > 0 and x1 or x0 + w; sqz0, sqz1 = z0, z1
						else sqz0, sqz1 = e > 0 and z1 - w or z0, e > 0 and z1 or z0 + w; sqx0, sqx1 = x0, x1 end
						local cx, cz = (sqx0 + sqx1) / 2, (sqz0 + sqz1) / 2
						local found
						for _, s in { -1, 1 } do
							for _, o in roads do if o ~= r then
								local d
								if ax then if cx >= o.x0 + 1 and cx <= o.x1 - 1 then d = s > 0 and (o.z0 - sqz1) or (sqz0 - o.z1) end
								else if cz >= o.z0 + 1 and cz <= o.z1 - 1 then d = s > 0 and (o.x0 - sqx1) or (sqx0 - o.x1) end end
								if d and d > 0.05 and d <= 110 and (not found or d < found.d) then
									local reach = d
									local a0, a1, b0, b1
									if ax then a0, a1 = sqx0, sqx1; b0, b1 = s > 0 and sqz1 or sqz0 - reach, s > 0 and sqz1 + reach or sqz0
									else b0, b1 = sqz0, sqz1; a0, a1 = s > 0 and sqx1 or sqx0 - reach, s > 0 and sqx1 + reach or sqx0 end
									if clear(a0 + (ax and 1 or 0), a1 - (ax and 1 or 0), b0 + (ax and 0 or 1), b1 - (ax and 0 or 1), r.top) then
										found = { d = d, a0 = a0, a1 = a1, b0 = b0, b1 = b1 }
									end
								end
							end end
						end
						if found then
							lay(r, x0, x1, z0, z1)
							lay(r, found.a0, found.a1, found.b0, found.b1)
							nLeg += 1; done = true
							break
						end
					end
				end
				-- 3. a real dead end: close it off
				if not done and not atEdge then
					local bx = ax and (ex - e * 0.9) or ex
					local bz = ax and ez or (ez - e * 0.9)
					block(bx, bz, r.top, ax, w, e)
					nBlock += 1
				end
			end
		end
	end
	-- no two road surfaces may overlap (house rule): cut whatever still does so the roads meet edge to edge
	local RW = game.ServerStorage.Tools:FindFirstChild("RoadWorks")
	local untangled = RW and require(RW).Untangle(areaName) or "RoadWorks missing: not untangled"
	return string.format("%s: %d roads · carried straight on %d · dog-legs %d · roadblocks %d · run off the map edge %d · props cleared %d | %s", areaName, count, nStraight, nLeg, nBlock, nEdge, cleared, tostring(untangled))
end
return R

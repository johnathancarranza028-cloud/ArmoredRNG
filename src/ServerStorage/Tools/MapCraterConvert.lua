--[[
	Tools.MapCraterConvert - turns a front's old painted-on crater dressing into real map craters (ServerStorage.
	MapCraterData, laid by SessionKit.MapCraters as crater records: dug bowls the tanks dip into and steer round).
	Coder, 12 Dec 2026 (owner: "all maps, one at a time"). Edit-time tool only; nothing here runs in a game.
	  T.Sites(front) -> sites, objs     the old crater objects grouped into sites { X, Z, Size (old diameter), Kind }
	                                    and every old object (discs, spoil, shell holes and rims, ShellCrater models)
	  T.Check(front, entries, codes) -> results   the placement checker (Kursk rules, step 6): for each entry
	                                    { x, z, code } -> { Ok, Why, R, D, Y, Road, Soil }. Rules: the ground under it
	                                    level (a slab the client can dig, or terrain); not in camp; 2 R + 5 clear of
	                                    every zone flag and hold spot; its apron (1.6 R) clear of every building, prop,
	                                    tree, wreck, trench, barricade, fire point, TankNoGo / route box and flat
	                                    dressing (ruts, track marks, scorch); no 250 kg+ bomb on a road; no two aprons
	                                    overlapping (earlier entries win).
	  T.Backup(front) -> n              moves the old objects into ServerStorage.MapBackup.<front>_preCraters (each
	                                    keeps its old parent's path in attribute From; T.Restore(front) puts them back)
	  T.Lines(entries) -> string        MapCraterData lines
]]
-- (a fresh copy: a module required earlier in this Studio session is cached as it was then)
local CS = require(game.ReplicatedStorage.Squads.CraterShape:Clone())
local T = {}

local OLD_DRESS = { Crater = true, Spoil = true }
local OLD_RD = { ShellHole = true, ShellRim = true }
local function isOld(d)
	local n, p = d.Name, d.Parent and d.Parent.Name
	if p == "Ground" and n == "Crater" then return "GroundCrater" end
	if p == "Dressing" and OLD_DRESS[n] then return "Dressing" .. n end
	if p == "RoadDetail" and OLD_RD[n] then return n end
	if n:sub(1, 11) == "ShellCrater" then return "ShellCrater" end
	return nil
end
T.IsOld = isOld

function T.Sites(front)
	local a = workspace.Areas[front]
	local objs, sites = {}, {}
	for _, d in a:GetDescendants() do
		local k = isOld(d)
		if k and not (d.Parent and isOld(d.Parent)) then
			local p, s
			if d:IsA("BasePart") then p, s = d.Position, d.Size else local cf, sz = d:GetBoundingBox(); p, s = cf.Position, sz end
			local dia = (d:IsA("BasePart") and d.Shape == Enum.PartType.Cylinder) and math.max(s.Y, s.Z) or math.max(s.X, s.Z)
			table.insert(objs, { Inst = d, Kind = k, X = p.X, Y = p.Y, Z = p.Z, Size = dia })
		end
	end
	-- the brick rubble RoadWorks scattered round each road shell hole (3 a hole) goes with its hole
	local holes = {}
	for _, o in objs do if o.Kind == "ShellHole" then table.insert(holes, Vector2.new(o.X, o.Z)) end end
	if #holes > 0 then
		for _, d in a:GetDescendants() do
			if d.Name == "Rubble" and d:IsA("BasePart") and d.Parent and d.Parent.Name == "RoadDetail" then
				local p = Vector2.new(d.Position.X, d.Position.Z)
				for _, h in holes do
					if (h - p).Magnitude < 4 then table.insert(objs, { Inst = d, Kind = "HoleRubble", X = p.X, Y = d.Position.Y, Z = p.Y, Size = 0 }); break end
				end
			end
		end
	end
	-- sites: every disc / hole / ShellCrater; a rim at the same spot as a hole joins it; spoil and rubble are only removed
	for _, o in objs do
		if o.Kind ~= "DressingSpoil" and o.Kind ~= "HoleRubble" then
			local joined = false
			for _, s in sites do
				if (Vector2.new(s.X - o.X, s.Z - o.Z)).Magnitude < 0.6 then s.Size = math.max(s.Size, o.Size); joined = true; break end
			end
			if not joined then table.insert(sites, { X = o.X, Z = o.Z, Y = o.Y, Size = o.Size, Kind = o.Kind }) end
		end
	end
	return sites, objs
end

-- obstacles: every part of the area outside its Ground and Zones (and not old crater dressing), as XZ boxes
local CELL = 16
local function boxOf(p)
	local cf, s = p.CFrame, p.Size
	local ex = (math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z) / 2
	local ey = (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
	local ez = (math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z) / 2
	local c = cf.Position
	return { X0 = c.X - ex, X1 = c.X + ex, Z0 = c.Z - ez, Z1 = c.Z + ez, Y0 = c.Y - ey, Y1 = c.Y + ey, P = p }
end
local SKIP_TOP = { Ground = true, Zones = true }
local TREE = { "Tree", "Pine", "Birch", "Spruce", "Oak", "Palm", "Fir", "Poplar", "Willow", "Elm", "Ash" }
local function treeOf(d)
	local a = d.Parent
	while a and not a:IsA("Folder") do
		for _, t in TREE do if a.Name:find(t) then return true end end
		a = a.Parent
	end
	return false
end
local function obstacleIndex(a, old)
	local grid, n = {}, 0
	local function add(b)
		for cx = math.floor(b.X0 / CELL), math.floor(b.X1 / CELL) do
			for cz = math.floor(b.Z0 / CELL), math.floor(b.Z1 / CELL) do
				local k = cx .. "," .. cz
				grid[k] = grid[k] or {}
				table.insert(grid[k], b)
			end
		end
	end
	for _, top in a:GetChildren() do
		if not SKIP_TOP[top.Name] then
			for i, d in top:GetDescendants() do
				-- (not: invisible helper parts other than no-go and sunken volumes - the old road detail hidden under a
				--  ribbon, path-cost areas like Exposed_*; not the open-ground path costs)
				local skip = d:IsA("BasePart") and d.Transparency >= 0.99 and top.Name ~= "TankNoGo" and top.Name ~= "Barricades" and top.Name ~= "FirePoints" and d.Name:sub(1, 6) ~= "Sunken"
				if d:IsA("BasePart") and not skip and not old[d] and not (d.Parent and old[d.Parent]) and not isOld(d) and not (d.Parent and isOld(d.Parent)) then
					local b = boxOf(d)
					-- (a fire point: where a gun or a squad is set up - room for it round the marker)
					if top.Name == "FirePoints" then b.X0 -= 2; b.X1 += 2; b.Z0 -= 2; b.Z1 += 2; b.Y1 = math.max(b.Y1, b.Y0 + 2) end
					-- (a tree: its trunk and the low crown only, not the whole canopy's box)
					if treeOf(d) then
						local cx, cz, hx, hz = (b.X0 + b.X1) / 2, (b.Z0 + b.Z1) / 2, (b.X1 - b.X0) * 0.15, (b.Z1 - b.Z0) * 0.15
						b.X0, b.X1, b.Z0, b.Z1 = cx - hx, cx + hx, cz - hz, cz + hz
					end
					-- (huge boxes - the map's border mountains, boundary walls - are only near the edge; kept)
					if (b.X1 - b.X0) < 400 and (b.Z1 - b.Z0) < 400 then add(b); n += 1 end
				end
				if i % 4000 == 0 then task.wait() end
			end
		end
	end
	-- the zone markers (flags, anchors, feet) are handled by distance; the zones' big capture volumes are not walls
	return grid, n
end
local function circleBox(x, z, r, b)
	local cx, cz = math.clamp(x, b.X0, b.X1), math.clamp(z, b.Z0, b.Z1)
	return (cx - x) ^ 2 + (cz - z) ^ 2 < r * r
end
local ROADS = { Road = true, RoadLink = true, CampRoad = true, CrossStreet = true, Avenue = true, Embankment_Road = true,
	Runway = true, RunwayCap = true, BridgeDeck = true, Lane = true, SunkenLane = true, LaneFloor = true }

function T.Check(front, entries, codes)
	local a = workspace.Areas[front]
	local ground = a.Ground
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { ground, workspace.Terrain }
	-- (the old crater dressing is going: it is neither ground nor an obstacle)
	local old = {}
	local _, objs = T.Sites(front)
	for _, o in objs do old[o.Inst] = true end
	local grid = obstacleIndex(a, old)
	-- camp, flags, hold spots, roads
	local camp = {}
	for _, n in { "CampGround", "CampRoad" } do local p = ground:FindFirstChild(n); if p then table.insert(camp, boxOf(p)) end end
	local cp = ground:FindFirstChild("CampPockets")
	if cp then for _, p in cp:GetDescendants() do if p:IsA("BasePart") then table.insert(camp, boxOf(p)) end end end
	local bca = a.Zones:FindFirstChild("BaseCampArea")
	if bca then table.insert(camp, boxOf(bca)) end
	local flags = {}
	for _, z in a.Zones:GetChildren() do
		if z:IsA("Model") then local p = z:GetPivot().Position; table.insert(flags, Vector2.new(p.X, p.Z)) end
	end
	local okM, MD = pcall(require, game.ReplicatedStorage.Squads.Maps:FindFirstChild(front))
	if okM and type(MD) == "table" and MD.Zones then
		for _, z in MD.Zones do
			if type(z) == "table" and z.hold then for _, h in z.hold do table.insert(flags, Vector2.new(h[1], h[2])) end end
		end
	end
	local roads = {}
	for _, d in ground:GetDescendants() do
		if d:IsA("BasePart") and (ROADS[d.Name] or d:GetAttribute("Road") or (d.Parent and d.Parent.Name == "RoadLinks")) then table.insert(roads, boxOf(d)) end
	end
	local out, placed = {}, {}
	for i, e in entries do
		local r = { Ok = false }
		out[i] = r
		local code = codes[e[3]]
		local top = 80
		local h = workspace:Raycast(Vector3.new(e[1], top, e[2]), Vector3.new(0, -160, 0), rp)
		while h and (old[h.Instance] or (h.Instance.Parent and old[h.Instance.Parent])) do
			top = h.Position.Y - 0.01
			h = workspace:Raycast(Vector3.new(e[1], top, e[2]), Vector3.new(0, -80, 0), rp)
		end
		if not code then r.Why = "no round " .. tostring(e[3]); continue end
		if not h then r.Why = "no ground"; continue end
		local mat = h.Instance:IsA("Terrain") and h.Material or h.Instance.Material
		r.Soil = CS.SoilFor(front, mat)
		local s = CS.size(code.Round, r.Soil)
		r.R, r.D, r.Y = s.R, s.D, h.Position.Y
		local apron = s.R * CS.RIM_OUT + 0.3
		if h.Instance:IsA("Terrain") then
			if h.Normal.Y < 0.9 then r.Why = string.format("terrain slope %.2f", h.Normal.Y); continue end
		else
			if h.Normal.Y < 0.995 then r.Why = string.format("part slope %.3f", h.Normal.Y); continue end
			local sz = h.Instance.Size
			if sz.X < 6 or sz.Z < 6 then r.Why = "on a small part " .. h.Instance.Name; continue end
		end
		local bad
		for _, b in camp do if circleBox(e[1], e[2], s.R * 2, b) then bad = "camp"; break end end
		if not bad then
			for _, f in flags do if (f - Vector2.new(e[1], e[2])).Magnitude < 2 * s.R + 5 then bad = "flag/hold"; break end end
		end
		if not bad then
			local seen = {}
			for cx = math.floor((e[1] - apron) / CELL), math.floor((e[1] + apron) / CELL) do
				for cz = math.floor((e[2] - apron) / CELL), math.floor((e[2] + apron) / CELL) do
					for _, b in grid[cx .. "," .. cz] or {} do
						if not seen[b] then
							seen[b] = true
							-- (only what stands on or over the ground here: not a bridge far above, not a cellar)
							if b.Y1 > h.Position.Y - 0.3 and b.Y0 < h.Position.Y + 3 and circleBox(e[1], e[2], apron, b) then
								bad = b.P:GetFullName():gsub("^Workspace%.Areas%." .. front .. "%.", "")
								break
							end
						end
					end
					if bad then break end
				end
				if bad then break end
			end
		end
		for _, b in roads do if circleBox(e[1], e[2], s.R * 1.45, b) then r.Road = true; break end end
		-- (13 Dec 2026: the 14- and 16-inch naval shells too, 25 kg of HE and more: R 2.8-4.2, D 1.4-2.3)
		-- (Tarawa, 13 Dec 2026: the US 500 lb bomb, 227 kg, is the same class: 200 kg and up)
		if not bad and r.Road and ((code.Round.Kg or 0) >= 200 or (code.Round.W or 0) >= 25) then bad = "250 kg+ on a road" end
		if not bad then
			for _, q in placed do
				if (Vector2.new(q[1] - e[1], q[2] - e[2])).Magnitude < 1.6 * (q[3] + s.R) then bad = string.format("apron overlaps (%.0f,%.0f)", q[1], q[2]); break end
			end
		end
		if bad then r.Why = bad else r.Ok = true; table.insert(placed, { e[1], e[2], s.R }) end
	end
	return out
end

function T.Backup(front)
	local mb = game.ServerStorage:FindFirstChild("MapBackup")
	local name = front .. "_preCraters"
	local f = mb:FindFirstChild(name)
	if f then return 0, "backup exists: " .. name end
	local _, objs = T.Sites(front)
	f = Instance.new("Folder"); f.Name = name
	f:SetAttribute("Note", "Old painted-on crater dressing of " .. front .. " (discs, spoil, shell holes and rims, ShellCrater models), replaced by MapCraterData." .. front .. " (Coder, 12 Dec 2026). Each object's attribute From is its old parent; ServerStorage.Tools.MapCraterConvert.Restore('" .. front .. "') puts them back.")
	f.Parent = mb
	local n = 0
	for _, o in objs do
		local d = o.Inst
		d:SetAttribute("From", d.Parent:GetFullName())
		d.Parent = f
		n += 1
	end
	return n
end
function T.Restore(front)
	local f = game.ServerStorage.MapBackup:FindFirstChild(front .. "_preCraters")
	if not f then return 0 end
	local n = 0
	for _, d in f:GetChildren() do
		local path = d:GetAttribute("From")
		local p = game
		for seg in path:gmatch("[^%.]+") do p = p and p:FindFirstChild(seg) end
		if p then d.Parent = p; d:SetAttribute("From", nil); n += 1 end
	end
	return n
end

-- a story layout: clusters { Name, X, Z, RX, RZ (half-spread; the long axis along the line of fire), N, Codes = {...} }
-- scattered with a fixed seed, run through the checker, the first N that pass kept per cluster. -> entries, report
function T.Gen(front, clusters, codes, seed)
	local rng = Random.new(seed or 1941)
	local cand, owner = {}, {}
	for ci, c in clusters do
		for k = 1, c.N * 8 do
			local a, rr = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber())
			local code = c.Codes[(k - 1) % #c.Codes + 1]
			table.insert(cand, { c.X + math.cos(a) * rr * c.RX, c.Z + math.sin(a) * rr * c.RZ, code, c.Yaw })
			table.insert(owner, ci)
		end
	end
	-- (pass 1 picks per cluster in order; pass 2 re-checks only the picks, so a skipped candidate never blocks one)
	local got, picked = {}, {}
	local res = T.Check(front, cand, codes)
	for i, r in res do
		local ci = owner[i]
		got[ci] = got[ci] or 0
		if r.Ok and got[ci] < clusters[ci].N then got[ci] += 1; table.insert(picked, cand[i]) end
	end
	local res2 = T.Check(front, picked, codes)
	local final, rep = {}, {}
	for i, r in res2 do if r.Ok then table.insert(final, picked[i]) else table.insert(rep, "dropped " .. tostring(r.Why)) end end
	for ci, c in clusters do table.insert(rep, string.format("%s: %d/%d", c.Name, got[ci] or 0, c.N)) end
	return final, table.concat(rep, "\n")
end

function T.Lines(entries, per)
	per = per or 5
	local out, line = {}, {}
	for _, e in entries do
		local s = string.format("{ %g, %g, \"%s\"%s }", math.floor(e[1] * 10 + 0.5) / 10, math.floor(e[2] * 10 + 0.5) / 10, e[3], e[4] and (", " .. e[4]) or "")
		table.insert(line, s)
		if #line >= per then table.insert(out, "\t" .. table.concat(line, ", ") .. ","); line = {} end
	end
	if #line > 0 then table.insert(out, "\t" .. table.concat(line, ", ") .. ",") end
	return table.concat(out, "\n")
end
return T

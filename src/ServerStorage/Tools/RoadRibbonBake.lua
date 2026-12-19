--[[
	RoadRibbonBake (Tools) - writes ReplicatedStorage.Squads.RoadRibbonData for one front: what Squads.RoadRibbon
	needs to draw the roads, sunken lanes and field openings on the client (road and crater remodel step 2, Coder,
	11 Dec 2026). The client can't read it from the map itself: with streaming on it never has the whole map.
	RRB.Run(front) -> report. Re-run after RoadWorks, BocagePlan or SunkenLanes change the front.
	Data per front:
	  Roads { {cx, cz, rx, rz, hx, hz, top, kind} }  a road part: centre, its local X axis (rx, rz), half sizes along
	        local X and Z, top height; kind 1 road, 2 camp road
	  Lanes { {ax, az, bx, bz, floor, fieldA, fieldB, half, ramp, sunk} }  sunk 0: left at field level (a hill)
	  Sides { {x0, z0, x1, z1, floor, field, half} }  a field opening's ramp up out of a lane
	  Gates { {x, z, dx, dz, fieldSide, y} }  a field opening: centre, the hedge's direction, its ground height
	  Field  the fields' colour; Top  the fields' height; Style  "Earth" for an unpaved earth road (Kursk), else nil
RRB.CutTerrain(front, dry?) -> report  (step 6, Coder, 11 Dec 2026) cuts the terrain down under the road parts and their
	verges so it never draws over the roads (plan R8). Cause on Kursk: a thin sheet of Grass terrain (one 4-stud cell,
	occupancy about 0.38, air below) lies under the road parts at y about 3.5; its grass blades (Terrain.Decoration)
	stand up through the 0.2-stud road (to about y 4.35), and in places the field terrain beside a road rises to
	4.2-4.8, over the verge. Under a road the cell is lowered to a surface of about 3.35 and turned to Ground (no
	blades); within ~1.5 studs of the edge the same; out to the verge's 3.7 studs it is lowered to 3.55; past that it
	may rise again at 0.6 studs per stud. Only ever lowers (never adds terrain); Water is left alone. Back up the
	front's terrain first (TerrainBackups).
]]
local RRB = {}
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local function r2(x) return math.floor(x * 100 + 0.5) / 100 end
-- the road style per front (nil: Normandy's crowned tarmac). Kursk 1943: unpaved earth (plan H1)
RRB.STYLE = { Kursk = "Earth" }

function RRB.Run(front)
	local A = workspace.Areas:FindFirstChild(front)
	if not A then return "no front " .. tostring(front) end
	local ground = A.Ground
	local roads = {}
	for _, p in ground:GetDescendants() do
		if p:IsA("Part") and (p.Name == "Road" or p.Name == "RoadLink" or p.Name == "CampRoad") then
			local cf = p.CFrame
			if math.abs(cf.UpVector.Y) > 0.999 then
				table.insert(roads, string.format("{%s,%s,%s,%s,%s,%s,%s,%d}", r2(cf.X), r2(cf.Z), r2(cf.RightVector.X), r2(cf.RightVector.Z),
					r2(p.Size.X / 2), r2(p.Size.Z / 2), r2(cf.Y + p.Size.Y / 2), p.Name == "CampRoad" and 2 or 1))
			end
		end
	end
	local ok, layouts = pcall(function() return require(game.ServerStorage.Tools.BocageFields:Clone()) end)
	local layout = ok and layouts[front]
	local O = Defs.Get(front).Origin
	local lanes, sides, gates = {}, {}, {}
	local SL = require(script.Parent.SunkenLanes)
	if layout then
		-- the lane parts SunkenLanes made (their Lane attribute)
		local floors = {}
		for _, p in ground:GetChildren() do
			local li = p:GetAttribute("Lane")
			if li and p.Name == "SunkenLane" then
				floors[li] = floors[li] or { Ramps = 0 }
				if p:GetAttribute("Ramp") then floors[li].Ramps += 1
				elseif p:GetAttribute("Unsunk") then floors[li].Unsunk = true
				elseif not floors[li].Top then floors[li].Top = p.Position.Y + p.Size.Y / 2 end
			end
		end
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { ground }
		local function gy(x, z)
			local h = workspace:Raycast(Vector3.new(x, 12, z), Vector3.new(0, -14, 0), rp)
			return h and h.Position.Y or 4
		end
		for li, l in layout.Lanes or {} do
			local f = floors[li]
			if f and f.Top and not f.Unsunk then
				local ax, az, bx, bz = O.X + l[1], O.Z + l[2], O.X + l[3], O.Z + l[4]
				local u = Vector2.new(bx - ax, bz - az).Unit
				local n = Vector2.new(-u.Y, u.X) * (SL.HALF + 0.15)
				-- the fields' height at each end: just outside the cut, either side
				local function field(x, z) return math.max(gy(x + n.X, z + n.Y), gy(x - n.X, z - n.Y)) end
				table.insert(lanes, string.format("{%s,%s,%s,%s,%s,%s,%s,%s,%s,1}", r2(ax), r2(az), r2(bx), r2(bz), r2(f.Top),
					r2(field(ax + u.X * 2, az + u.Y * 2)), r2(field(bx - u.X * 2, bz - u.Y * 2)), SL.HALF, SL.RAMP))
			end
		end
		for _, rc in (A:FindFirstChild("RouteCost") or Instance.new("Folder")):GetChildren() do
			local li, k = rc.Name:match("^Sunken_Lane(%d+)_Gap(%d+)$")
			if li then
				local cf = rc.CFrame
				local half = rc.Size.Z / 2
				-- the box's long axis is its local Z; which end is the field: the higher ground
				local e0 = cf.Position - cf.LookVector * half
				local e1 = cf.Position + cf.LookVector * half
				if gy(e0.X, e0.Z) > gy(e1.X, e1.Z) then e0, e1 = e1, e0 end
				local fl = floors[tonumber(li)] and floors[tonumber(li)].Top or (cf.Y)
				table.insert(sides, string.format("{%s,%s,%s,%s,%s,%s,%s}", r2(e0.X), r2(e0.Z), r2(e1.X), r2(e1.Z), r2(fl),
					r2(gy(e1.X + (e1 - e0).Unit.X, e1.Z + (e1 - e0).Unit.Z)), SL.GAP_HALF))
			end
		end
		for _, g in layout.Gaps or {} do
			local x, z = O.X + g[1], O.Z + g[2]
			table.insert(gates, string.format("{%s,%s,%s,%s,%d,%s}", r2(x), r2(z), r2(g[3]), r2(g[4]), g[6] or 1, r2(gy(x, z))))
		end
	end
	local bf
	for _, p in ground:GetChildren() do
		if p:IsA("Part") and p.Name == "Battlefield" and (not bf or p.Size.X * p.Size.Z > bf.Size.X * bf.Size.Z) then bf = p end
	end
	local fc = bf and bf.Color or Color3.fromRGB(90, 120, 60)
	local top = bf and (bf.Position.Y + bf.Size.Y / 2) or 4
	local style = RRB.STYLE[front] and string.format("Style = %q, ", RRB.STYLE[front]) or ""
	local entry = string.format("D[%q] = {\n\t" .. style .. "Field = Color3.fromRGB(%d, %d, %d), Top = %s,\n\tRoads = {\n\t\t%s\n\t},\n\tLanes = { %s },\n\tSides = { %s },\n\tGates = {\n\t\t%s\n\t},\n}\n",
		front, fc.R * 255 + 0.5, fc.G * 255 + 0.5, fc.B * 255 + 0.5, r2(top), table.concat(roads, ",\n\t\t"),
		table.concat(lanes, ", "), table.concat(sides, ", "), table.concat(gates, ",\n\t\t"))
	-- write into the data module, replacing this front's entry
	local mod = game.ReplicatedStorage.Squads:FindFirstChild("RoadRibbonData")
	if not mod then
		mod = Instance.new("ModuleScript"); mod.Name = "RoadRibbonData"
		mod.Source = "-- RoadRibbonData: baked by ServerStorage.Tools.RoadRibbonBake (RRB.Run(front)). Do not edit by hand.\n"
			.. "-- Read by Squads.RoadRibbon. One entry per front drawn with road ribbons.\nlocal D = {}\n-- @end\nreturn D\n"
		mod.Parent = game.ReplicatedStorage.Squads
	end
	local src = mod.Source
	local s0 = src:find("D%[\"" .. front .. "\"%] = {")
	if s0 then
		local s1 = src:find("\n}\n", s0, true)
		src = src:sub(1, s0 - 1) .. src:sub(s1 + 3)
	end
	src = src:gsub("%-%- @end", function() return entry .. "-- @end" end)
	mod.Source = src
	return string.format("%s: %d roads, %d lanes, %d side ramps, %d openings; data %d bytes", front, #roads, #lanes, #sides, #gates, #src)
end

-- ---------------------------------------------------------------- the terrain under the roads (R8)
RRB.CUT = { Road = 3.35, Verge = 3.55, VergeW = 3.7, Bare = 1.5, Slope = 0.6 }
function RRB.CutTerrain(front, dry)
	local A = workspace.Areas:FindFirstChild(front)
	if not A then return "no front " .. tostring(front) end
	local T = workspace.Terrain
	local rects = {}
	local lo, hi = Vector3.new(1e9, 0, 1e9), Vector3.new(-1e9, 0, -1e9)
	for _, p in A.Ground:GetDescendants() do
		if p:IsA("Part") and (p.Name == "Road" or p.Name == "RoadLink" or p.Name == "CampRoad") and math.abs(p.CFrame.UpVector.Y) > 0.999 then
			table.insert(rects, { cf = p.CFrame, hx = p.Size.X / 2, hz = p.Size.Z / 2 })
			local r = p.Size.Magnitude / 2 + 14
			lo = lo:Min(p.Position - Vector3.new(r, 0, r)); hi = hi:Max(p.Position + Vector3.new(r, 0, r))
		end
	end
	if #rects == 0 then return "no roads" end
	local function dist(x, z)
		local best = math.huge
		for _, r in rects do
			local l = r.cf:PointToObjectSpace(Vector3.new(x, r.cf.Y, z))
			local qx, qz = math.max(math.abs(l.X) - r.hx, 0), math.max(math.abs(l.Z) - r.hz, 0)
			best = math.min(best, math.sqrt(qx * qx + qz * qz))
		end
		return best
	end
	local C = RRB.CUT
	local function target(dv)
		if dv <= 0 then return C.Road end
		if dv < C.VergeW then return C.Verge end
		return C.Verge + (dv - C.VergeW) * C.Slope
	end
	local x0, z0 = math.floor(lo.X / 4) * 4, math.floor(lo.Z / 4) * 4
	local x1, z1 = math.ceil(hi.X / 4) * 4, math.ceil(hi.Z / 4) * 4
	local Y0, Y1 = -8, 24
	local cells, cols, mats, maxDrop = 0, 0, 0, 0
	-- (in strips along X, so no single read or write is big)
	for xs = x0, x1 - 4, 64 do
		local xe = math.min(xs + 64, x1)
		local reg = Region3.new(Vector3.new(xs, Y0, z0), Vector3.new(xe, Y1, z1))
		local M, O = T:ReadVoxels(reg, 4)
		local touched = false
		for xi = 1, #M do
			for zi = 1, #M[1][1] do
				local cx, cz = xs + (xi - 1) * 4 + 2, z0 + (zi - 1) * 4 + 2
				-- (a cell reaches 2 studs either side of its centre)
				local dv = math.max(0, dist(cx, cz) - 2)
				if dv < 14 then
					local H = target(dv)
					local any = false
					for yi = 1, #M[1] do
						local yb = Y0 + (yi - 1) * 4
						local m = M[xi][yi][zi]
						if m ~= Enum.Material.Air and m ~= Enum.Material.Water then
							-- (measured on Kursk: a top cell's surface is about its bottom + 2 + 3.8 x occupancy)
							local allow = math.clamp((H - yb - 2) / 3.8, 0, 1)
							local o = O[xi][yi][zi]
							if o > allow + 0.005 then
								maxDrop = math.max(maxDrop, (o - allow) * 3.8)
								O[xi][yi][zi] = allow; cells += 1; any = true
								if allow <= 0 then M[xi][yi][zi] = Enum.Material.Air end
							end
							if dv <= C.Bare and (m == Enum.Material.Grass or m == Enum.Material.LeafyGrass) and M[xi][yi][zi] ~= Enum.Material.Air then
								M[xi][yi][zi] = Enum.Material.Ground; mats += 1; any = true
							end
						end
					end
					if any then cols += 1; touched = true end
				end
			end
		end
		if touched and not dry then T:WriteVoxels(reg, 4, M, O) end
		task.wait()
	end
	return string.format("%s%s: %d roads; %d cells lowered (most %.2f studs), %d cells Grass -> Ground, %d columns; x %d..%d z %d..%d",
		dry and "(dry) " or "", front, #rects, cells, maxDrop, mats, cols, x0, x1, z0, z1)
end
return RRB

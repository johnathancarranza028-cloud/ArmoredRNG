--[[
	SunkenLanes (Tools) - digs the bocage's sunken lanes into the ground (road and crater remodel step 2, Coder,
	11 Dec 2026). Normandy pilot.
	A real Normandy lane ran 4-6 ft (1.2-1.8 m, 1.6-2.5 studs) below the fields, between hedge banks (Historian,
	remodel plan H0 #7; Busting the Bocage). BocagePlan only laid a flat LaneFloor strip between the two lane
	hedges. This cuts the lane out of the ground for real:
	  * the ground slabs (Ground.*) lose a lane-aligned strip 2 x HALF wide (cut with RoadWorks.Geo: rectangles
	    stay Parts, the slanted edges become flat WedgeParts, so the lane's walls are the slabs' own cut faces);
	  * in the strip: a floor block (Ground.SunkenLane, its top DEPTH below the fields) and at each end a ramp
	    (WedgePart, RAMP studs) up to the road the lane meets;
	  * a field opening onto the lane (BocageFields Gaps) gets a side ramp up into its field (SIDE_RAMP studs);
	  * RouteCost.Sunken_Lane* boxes: the floor is below SquadServer's LOW_GROUND (2.6), which is the void
	    unless a Sunken_* volume says the ground was dug on purpose (TankNav.InSunken);
	  * the old flat LaneFloor strips (Dressing.FieldGaps) and any non-solid dressing left hanging over the new
	    hole are removed (listed in the report).
	The banks, tank walls and NoGo strips are not touched (the strip stops 0.3 inside the banks' feet).
	The surface detail (mud, ruts, grass in the middle, root-hung walls) is drawn by Squads.RoadRibbon on the client.
	SL.Run(front, opts) -> report   opts.dry: only report what would be cut or removed
	Backup before running: MapBackup.<front>_preRoadRemodel (Ground, Dressing.FieldGaps, RouteCost).
]]
local SL = {}
local RW = require(script.Parent:WaitForChild("RoadWorks"))
local Geo = RW.Geo
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
SL.DEPTH = 1.6        -- floor below the fields (Historian: 1.6-2.5 studs)
SL.HALF = 3.4         -- half-width of the lane (bank feet are about 3.7 out)
SL.RAMP = 9           -- ramp at each end, up to the road (about 10 degrees)
SL.SIDE_RAMP = 8      -- a field opening's ramp up into its field
SL.GAP_HALF = 3.25    -- an opening is 6.5 studs toe to toe

local function v3(p, y) return Vector3.new(p.X, y, p.Y) end
local function rectPoly(a, b, half)
	local u = (b - a).Unit
	local n = Vector2.new(-u.Y, u.X)
	return Geo.ccw({ a - n * half, b - n * half, b + n * half, a + n * half })
end
local function isSlab(p, ground)
	if not (p:IsA("Part") or p:IsA("WedgePart")) or not p:IsDescendantOf(ground) then return false end
	if p.Name:find("Road") or p.Name == "Lane" or p.Name == "CrossStreet" or p.Name == "SunkenLane" then return false end
	if p:IsA("Part") then return p.Shape == Enum.PartType.Block and math.abs(p.CFrame.UpVector.Y) > 0.999 and p.Size.Y >= 1 end
	return math.abs(p.CFrame.RightVector.Y) > 0.999 and p.Size.X >= 1
end
local function copyProps(src, p)
	p.Name = src.Name; p.Color = src.Color; p.Material = src.Material; p.MaterialVariant = src.MaterialVariant
	p.Reflectance = src.Reflectance; p.Transparency = src.Transparency; p.Anchored = true
	p.CanCollide = src.CanCollide; p.CanQuery = src.CanQuery; p.CanTouch = src.CanTouch; p.CastShadow = src.CastShadow
	p.CollisionGroup = src.CollisionGroup; p.Locked = src.Locked
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	for k, val in src:GetAttributes() do p:SetAttribute(k, val) end
	for _, t in src:GetTags() do p:AddTag(t) end
end
-- cut convex polygon Q out of a flat slab; returns the number of pieces made (0: not touched)
local function cut(slab, Q)
	local P = Geo.footprint(slab)
	if Geo.penetration(P, Q) <= 0.01 then return 0 end
	local cf = slab.CFrame
	local u, v, th
	if slab:IsA("WedgePart") then
		u = Vector2.new(cf.LookVector.X, cf.LookVector.Z).Unit; v = Vector2.new(cf.UpVector.X, cf.UpVector.Z).Unit; th = slab.Size.X
	else
		u = Vector2.new(cf.RightVector.X, cf.RightVector.Z).Unit; v = Vector2.new(cf.LookVector.X, cf.LookVector.Z).Unit; th = slab.Size.Y
	end
	local y = slab.Position.Y
	local pieces = Geo.subtract(P, Q, u)
	local made = 0
	local function world(q) local w = u * q.X + v * q.Y; return Vector3.new(w.X, y, w.Y) end
	for _, poly in pieces do
		local L = {}
		for _, q in poly do table.insert(L, Vector2.new(q:Dot(u), q:Dot(v))) end
		local rs, ts = Geo.decompose(Geo.ccw(L))
		for _, r in rs do
			local p = Instance.new("Part")
			copyProps(slab, p)
			local c = world(Vector2.new((r.x0 + r.x1) / 2, (r.y0 + r.y1) / 2))
			local ul, vl = r.x1 - r.x0, r.y1 - r.y0
			if slab:IsA("Part") then
				p.Size = Vector3.new(ul, th, vl)
				p.CFrame = CFrame.new(c) * cf.Rotation
			else
				local back = -Vector3.new(u.X, 0, u.Y)
				p.Size = Vector3.new(vl, th, ul)
				p.CFrame = CFrame.fromMatrix(c, Vector3.yAxis:Cross(back), Vector3.yAxis, back)
			end
			p.Parent = slab.Parent; made += 1
		end
		for _, T in ts do
			local Qp, A, B = world(T[1]), world(T[2]), world(T[3])
			local la, lb = (A - Qp).Magnitude, (B - Qp).Magnitude
			if la > 1e-3 and lb > 1e-3 then
				local vZ = (Qp - A).Unit; local vY = (B - Qp).Unit
				local vX = vY:Cross(vZ)
				local w = Instance.new("WedgePart")
				copyProps(slab, w)
				w.Size = Vector3.new(th, lb, la)
				w.CFrame = CFrame.fromMatrix(Qp + vY * lb / 2 - vZ * la / 2, vX, vY, vZ)
				w.Parent = slab.Parent; made += 1
			end
		end
	end
	slab:Destroy()
	return math.max(made, 1)
end
SL.Cut = cut

-- the parts of one lane: a floor block, and ramps (a wedge rising to `hi` at the end `at`, running `len` back along -dir)
local function block(parent, name, a, b, half, y0, y1, col, mat)
	local u = (b - a).Unit
	local u3 = Vector3.new(u.X, 0, u.Y)
	local mid = (a + b) / 2
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.Color = col; p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	p.Size = Vector3.new(half * 2, y1 - y0, (b - a).Magnitude)
	p.CFrame = CFrame.fromMatrix(v3(mid, (y0 + y1) / 2), Vector3.yAxis:Cross(-u3), Vector3.yAxis)
	p.Parent = parent
	return p
end
-- a ramp: from floor height lo at `inner` up to hi at `outer` (Vector2 points on the centre line), width 2 half
local function ramp(parent, inner, outer, half, lo, hi, col, mat)
	local d = outer - inner
	local z = Vector3.new(d.X, 0, d.Y).Unit          -- local +Z (the wedge's tall back) towards the high end
	local w = Instance.new("WedgePart")
	w.Name = "SunkenLane"; w.Anchored = true; w.Color = col; w.Material = mat
	w.TopSurface = Enum.SurfaceType.Smooth; w.BottomSurface = Enum.SurfaceType.Smooth
	w.CastShadow = false
	w.Size = Vector3.new(half * 2, hi - lo, d.Magnitude)
	w.CFrame = CFrame.fromMatrix(v3((inner + outer) / 2, (lo + hi) / 2), Vector3.yAxis:Cross(z), Vector3.yAxis)
	w:SetAttribute("Ramp", true)
	w.Parent = parent
	return w
end

function SL.Run(front, opts)
	opts = opts or {}
	local A = workspace.Areas:FindFirstChild(front)
	local layout = require(game.ServerStorage.Tools.BocageFields:Clone())[front]
	if not (A and layout and layout.Lanes and #layout.Lanes > 0) then return "no lanes for " .. tostring(front) end
	local O = Defs.Get(front).Origin
	local O2 = Vector2.new(O.X, O.Z)
	local ground = A.Ground
	local report = {}
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { ground }
	local function slabTop(p)
		local best
		for _, q in workspace:GetPartBoundsInBox(CFrame.new(v3(p, 2)), Vector3.new(0.2, 8, 0.2)) do
			if isSlab(q, ground) and Geo.penetration(Geo.footprint(q), { p + Vector2.new(-0.05, -0.05), p + Vector2.new(0.05, -0.05), p + Vector2.new(0.05, 0.05), p + Vector2.new(-0.05, 0.05) }) > 0 then
				local top = q:IsA("WedgePart") and q.Position.Y + q.Size.X / 2 or q.Position.Y + q.Size.Y / 2
				if not best or top > best then best = top end
			end
		end
		return best or 4
	end
	local rc = A:FindFirstChild("RouteCost")
	if not rc and not opts.dry then rc = Instance.new("Folder"); rc.Name = "RouteCost"; rc.Parent = A end
	local holes = {}            -- { poly, floor parts to build }
	local lanesOut = {}
	for li, l in layout.Lanes do
		local a, b = O2 + Vector2.new(l[1], l[2]), O2 + Vector2.new(l[3], l[4])
		local u = (b - a).Unit
		local n = Vector2.new(-u.Y, u.X)
		local gA, gB, gM = slabTop(a + u * 2), slabTop(b - u * 2), slabTop((a + b) / 2)
		local F = math.min(gA, gB, gM) - SL.DEPTH
		local lane = { I = li, A = a, B = b, F = F, GA = gA, GB = gB, Gaps = {} }
		table.insert(holes, { Poly = rectPoly(a, b, SL.HALF), Lane = lane })
		-- openings onto this lane: a side ramp up into the field
		for gi, g in layout.Gaps or {} do
			local p = O2 + Vector2.new(g[1], g[2])
			local t = (p - a):Dot(u)
			local lat = (p - a):Dot(n)
			if t > SL.RAMP and t < (b - a).Magnitude - SL.RAMP and math.abs(lat) < 9 then
				local s = lat >= 0 and 1 or -1
				local c0 = a + u * t + n * s * SL.HALF
				local c1 = a + u * t + n * s * (SL.HALF + SL.SIDE_RAMP)
				local gr = { Gap = gi, T = t, S = s, C0 = c0, C1 = c1, G = slabTop(c1 + n * s * 1) }
				table.insert(lane.Gaps, gr)
				table.insert(holes, { Poly = rectPoly(c0, c1, SL.GAP_HALF), Side = gr, Lane = lane })
			end
		end
		table.insert(lanesOut, lane)
	end
	-- what hangs over the new holes (non-solid dressing on the old ground) goes; solid things are reported
	local removed, solid = {}, {}
	-- (every part of the front, not a spatial query: dressing with CanQuery off isn't returned by one)
	local all = {}
	for _, q in A:GetDescendants() do
		-- (RoadDetail is kept as the old road look's backup; sandbag piles are moved down into the lane by hand)
		if q:IsA("BasePart") and not q:IsDescendantOf(ground) and q.Position.Y < 8 and not q:FindFirstAncestor("RoadDetail")
			and not q:FindFirstAncestor("Sandbags") then table.insert(all, q) end
	end
	for _, h in holes do
		local P = h.Poly
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, q in P do x0 = math.min(x0, q.X); x1 = math.max(x1, q.X); z0 = math.min(z0, q.Y); z1 = math.max(z1, q.Y) end
		for _, q in all do
			if q.Position.X > x0 - 1 and q.Position.X < x1 + 1 and q.Position.Z > z0 - 1 and q.Position.Z < z1 + 1 and not removed[q] then
				-- (its footprint centre over the hole, and its bottom on the old ground)
				local c = Vector2.new(q.Position.X, q.Position.Z)
				local inside = Geo.penetration(P, { c + Vector2.new(-0.1, -0.1), c + Vector2.new(0.1, -0.1), c + Vector2.new(0.1, 0.1), c + Vector2.new(-0.1, 0.1) }) > 0
				local bottom = q.Position.Y - q.Size.Y / 2
				if inside and bottom < 4.5 then
					local inTW = q:FindFirstAncestor("TankWalls") or q:FindFirstAncestor("TankNoGo")
					if not inTW and (not q.CanCollide or q.Name == "LaneFloor") then removed[q] = true
					elseif not inTW then solid[q] = true end
				end
			end
		end
	end
	local nr, ns = 0, 0
	local names = {}
	for q in removed do nr += 1; names[q.Name] = (names[q.Name] or 0) + 1 end
	local sn = {}
	for q in solid do ns += 1; table.insert(sn, q:GetFullName()) end
	local nl = {}
	for k, c in names do table.insert(nl, k .. " x" .. c) end
	table.insert(report, string.format("%d lanes, %d side ramps; dressing over the holes to remove: %d (%s); solid parts in the way: %d %s",
		#lanesOut, #holes - #lanesOut, nr, table.concat(nl, ", "), ns, table.concat(sn, "; ")))
	if opts.dry then
		for _, ln in lanesOut do table.insert(report, string.format("lane %d: len %.1f floor %.2f (fields %.2f / %.2f), %d side ramps", ln.I, (ln.B - ln.A).Magnitude, ln.F, ln.GA, ln.GB, #ln.Gaps)) end
		return table.concat(report, "\n")
	end
	for q in removed do q:Destroy() end
	-- cut the slabs (each hole against every slab piece it meets, including pieces an earlier hole made)
	local cuts = 0
	for _, h in holes do
		local P = h.Poly
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, q in P do x0 = math.min(x0, q.X); x1 = math.max(x1, q.X); z0 = math.min(z0, q.Y); z1 = math.max(z1, q.Y) end
		local hit = {}
		for _, q in workspace:GetPartBoundsInBox(CFrame.new((x0 + x1) / 2, 2, (z0 + z1) / 2), Vector3.new(x1 - x0, 6, z1 - z0)) do
			if isSlab(q, ground) then table.insert(hit, q) end
		end
		for _, q in hit do if q.Parent then cuts += cut(q, P) > 0 and 1 or 0 end end
	end
	-- the floors and ramps
	local FLOOR = Color3.fromRGB(86, 72, 54)
	local made = 0
	for _, ln in lanesOut do
		local a, b = ln.A, ln.B
		local u = (b - a).Unit
		local bottom = ln.F - 2
		local fl = block(ground, "SunkenLane", a, b, SL.HALF, bottom, ln.F, FLOOR, Enum.Material.Mud)
		fl:SetAttribute("Lane", ln.I); made += 1
		ramp(ground, a + u * SL.RAMP, a, SL.HALF, ln.F, ln.GA, FLOOR, Enum.Material.Mud):SetAttribute("Lane", ln.I); made += 1
		ramp(ground, b - u * SL.RAMP, b, SL.HALF, ln.F, ln.GB, FLOOR, Enum.Material.Mud):SetAttribute("Lane", ln.I); made += 1
		for _, g in ln.Gaps do
			local sf = block(ground, "SunkenLane", g.C0, g.C1, SL.GAP_HALF, bottom, ln.F, FLOOR, Enum.Material.Mud)
			sf:SetAttribute("Lane", ln.I); made += 1
			ramp(ground, g.C0, g.C1, SL.GAP_HALF, ln.F, g.G, FLOOR, Enum.Material.Mud):SetAttribute("Lane", ln.I); made += 1
		end
		-- the route-finder's "dug on purpose" volume
		local function sunk(name, p0, p1, half)
			local s = block(rc, name, p0, p1, half, ln.F - 4, ln.F + 4, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			s.Transparency = 1; s.CanCollide = false; s.CanQuery = false; s.CanTouch = false
		end
		sunk("Sunken_Lane" .. ln.I, a, b, SL.HALF)
		for k, g in ln.Gaps do sunk("Sunken_Lane" .. ln.I .. "_Gap" .. k, g.C0, g.C1, SL.GAP_HALF) end
		table.insert(report, string.format("lane %d: len %.1f floor %.2f (fields %.2f / %.2f), %d side ramps", ln.I, (b - a).Magnitude, ln.F, ln.GA, ln.GB, #ln.Gaps))
	end
	table.insert(report, string.format("%d slab cuts, %d lane parts", cuts, made))
	return table.concat(report, "\n"), lanesOut
end
return SL

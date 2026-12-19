--[[
	RoadWorks — joins up each map's road network and dresses the roads for their front.
	  1. Connect: a road that stops short of another road straight ahead (gap up to 90 studs, nothing built in
	     the way) is extended to meet it; overlapping junctions get one flush pad so they don't flicker.
	  2. Detail (Dressing.RoadDetail, visual only: no collision, no ray hits, so pathing and cover are untouched),
	     broken off wherever another road crosses:
	       city (Paris, Leningrad)  kerbs, drains / manholes, cobbles in Paris, tram rails on Leningrad's long roads
	       ruins (Stalingrad)       broken kerbs, rubble and shell holes in the road
	       snow (Moscow, Bastogne, the Bulge)  packed-snow ruts, snow banks pushed to the sides, telegraph line
	       country (Normandy, Kursk, D-Day, Pacific, Tunisia)  wheel ruts, verges, puddles / sand drifts,
	                                telegraph poles and wires
	     and a wooden fingerpost at every junction.
	R.Run(areaName) -> summary (idempotent: rebuilds RoadDetail each time; extensions are only done once)
  11 Dec 2026: an extension stops at the near edge of the road ahead, then R.Untangle runs, so road surfaces
  never overlap; there are no Junction pads any more; puddles are opaque muddy water on top of the ruts.
]]
local R = {}
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function isRoad(d) return d:IsA("BasePart") and (d.Name:find("Road") ~= nil or d.Name == "Lane" or d.Name == "CrossStreet") end

local STYLE = {
	Paris = "City", Leningrad = "City", Stalingrad = "Ruins", Berlin = "Ruins",
	Moscow = "Snow", Bastogne = "Snow", Bulge = "Snow",
	Normandy = "Country", Kursk = "Country", DDay = "Country", Pacific = "Country", Tunisia = "Desert",
	-- Peleliu's roads were crushed coral like the airfield: pale drifts and ruts, no grass verges
	JPeleliu = "Desert",
}
STYLE.JLuzon = "City"; STYLE.JNagasaki = "City"; STYLE.JHiroshima = "City"; STYLE.JTokyo = "Ruins"
STYLE.JIwoJima = "Desert"

local function rectOf(p)
	local h = p.Size / 2
	local ax = math.abs(p.CFrame.RightVector.X) > 0.5
	local sx, sz = ax and h.X or h.Z, ax and h.Z or h.X
	return { x0 = p.Position.X - sx, x1 = p.Position.X + sx, z0 = p.Position.Z - sz, z1 = p.Position.Z + sz, part = p, top = p.Position.Y + h.Y }
end
local function alongX(r) return (r.x1 - r.x0) >= (r.z1 - r.z0) end
local function setRect(r)
	-- write the rectangle back to the part (keeps its thickness and Y)
	local p = r.part
	local w, l = r.x1 - r.x0, r.z1 - r.z0
	p.Size = Vector3.new(w, p.Size.Y, l)
	p.CFrame = CFrame.new((r.x0 + r.x1) / 2, p.Position.Y, (r.z0 + r.z1) / 2)
end

--[[
	R.Untangle(areaName, opts) -> summary, report    (11 Dec 2026, road remodel step 0)
	No two road surfaces may overlap (house rule): where they did, both tops sat at the same height and the
	junction flickered and showed doubled edges. Untangle cuts every overlapping pair so the roads meet edge to
	edge, keeping exactly the same paved area (same union, so pathing, the ride and the bocage plan see the same
	road). For each overlapping pair it cuts the road that needs fewer new parts to clear the other (a road that
	runs into a junction is cut back to the edge; at a crossing the lower-priority road is split: RoadLink after
	Road, the shorter after the longer, a slanted road after a square one). Square cuts stay Parts; where a
	slanted road meets another at an angle, the leftover triangle is a WedgePart lying flat (same name,
	material, colour, collision and attributes as its road). Road surfaces get CastShadow false.
	opts.area   a folder to work on instead of workspace.Areas[areaName] (tests)
	opts.dry    count only, change nothing
]]
local EPS = 1e-4
local function isRoadSurface(d)
	if not isRoad(d) or d.Name == "RoadBlock" or d.Name:find("Wheel") then return false end
	if d.ClassName == "Part" then return d.Shape == Enum.PartType.Block and math.abs(d.CFrame.UpVector.Y) > 0.999 end
	-- a flat triangle of road left by an earlier Untangle (lying on its side: local X is vertical)
	return d.ClassName == "WedgePart" and math.abs(d.CFrame.RightVector.Y) > 0.999
end
local function cross2(a, b) return a.X * b.Y - a.Y * b.X end
local function polyArea(P) local s = 0; for i = 1, #P do s += cross2(P[i], P[i % #P + 1]) end; return s / 2 end
local function ccw(P) if polyArea(P) < 0 then local Q = {}; for i = #P, 1, -1 do table.insert(Q, P[i]) end; return Q end; return P end
-- the flat footprint of a road part (Part: 4 corners; flat WedgePart: its 3 corners)
local function footprint(p)
	local cf, s = p.CFrame, p.Size
	local pts = {}
	if p:IsA("WedgePart") then
		-- lying flat: local X is vertical; the triangle is in local Y-Z, right angle at (-Y/2, +Z/2)
		for _, c in { { -1, 1 }, { -1, -1 }, { 1, 1 } } do
			local w = cf:PointToWorldSpace(Vector3.new(0, c[1] * s.Y / 2, c[2] * s.Z / 2))
			table.insert(pts, Vector2.new(w.X, w.Z))
		end
	else
		for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			local w = cf:PointToWorldSpace(Vector3.new(c[1] * s.X / 2, 0, c[2] * s.Z / 2))
			table.insert(pts, Vector2.new(w.X, w.Z))
		end
	end
	return ccw(pts)
end
local function topOf(p) return p:IsA("WedgePart") and (p.Position.Y + p.Size.X / 2) or (p.Position.Y + p.Size.Y / 2) end
local function thickOf(p) return p:IsA("WedgePart") and p.Size.X or p.Size.Y end
-- do two slabs (top, thickness) share more than a hair of height? (a road lying on a ground block only touches it)
local function slabsMeet(ta, ha, tb, hb) return math.min(ta, tb) - math.max(ta - ha, tb - hb) > 0.005 end
-- SAT penetration depth of two convex polygons (<= 0: apart or only touching)
local function penetration(A, B)
	local best = math.huge
	for _, P in { A, B } do
		for i = 1, #P do
			local e = P[i % #P + 1] - P[i]
			if e.Magnitude > EPS then
				local n = Vector2.new(e.Y, -e.X).Unit
				local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
				for _, q in A do local d = q:Dot(n); a0 = math.min(a0, d); a1 = math.max(a1, d) end
				for _, q in B do local d = q:Dot(n); b0 = math.min(b0, d); b1 = math.max(b1, d) end
				best = math.min(best, math.min(a1, b1) - math.max(a0, b0))
			end
		end
	end
	return best
end
-- keep the part of convex polygon P on the side where (x - p0)·n >= 0
local function clipHalf(P, p0, n)
	local out = {}
	for i = 1, #P do
		local a, b = P[i], P[i % #P + 1]
		local da, db = (a - p0):Dot(n), (b - p0):Dot(n)
		if da >= 0 then table.insert(out, a) end
		if (da >= 0) ~= (db >= 0) then table.insert(out, a + (b - a) * (da / (da - db))) end
	end
	-- drop repeated points
	local clean = {}
	for i, q in out do if (q - out[(i - 2) % #out + 1]).Magnitude > 1e-5 then table.insert(clean, q) end end
	return clean
end
local function minWidth(P)
	local best = math.huge
	for i = 1, #P do
		local e = P[i % #P + 1] - P[i]
		if e.Magnitude > EPS then
			local n = Vector2.new(e.Y, -e.X).Unit
			local a0, a1 = math.huge, -math.huge
			for _, q in P do local d = q:Dot(n); a0 = math.min(a0, d); a1 = math.max(a1, d) end
			best = math.min(best, a1 - a0)
		end
	end
	return best
end
-- P minus Q, both convex: a list of disjoint convex pieces. Q's edges are used in order of how square they lie
-- across P's length (u), so a road is cut straight across first and only then trimmed along its sides.
local function subtract(P, Q, u)
	local edges = {}
	for i = 1, #Q do
		local a, b = Q[i], Q[i % #Q + 1]
		local e = b - a
		if e.Magnitude > EPS then table.insert(edges, { a = a, n = Vector2.new(e.Y, -e.X).Unit, k = math.abs(e.Unit:Dot(u)) }) end
	end
	table.sort(edges, function(x, y) return x.k < y.k end)
	local pieces, rem = {}, P
	for _, e in edges do
		local outside = clipHalf(rem, e.a, e.n)          -- outward normal side of a CCW edge
		if #outside >= 3 and math.abs(polyArea(outside)) > 0.01 and minWidth(outside) > 0.02 then table.insert(pieces, ccw(outside)) end
		rem = clipHalf(rem, e.a, -e.n)
		if #rem < 3 or math.abs(polyArea(rem)) < 1e-6 then break end
	end
	return pieces
end
-- split a convex polygon (in its road's frame: x along u, y along v) into axis rectangles and right triangles
local function decompose(P)
	local xs = {}
	for _, q in P do
		local dup = false
		for _, x in xs do if math.abs(x - q.X) < 1e-3 then dup = true break end end
		if not dup then table.insert(xs, q.X) end
	end
	table.sort(xs)
	-- snap every corner onto its slab line (fix 11 Dec): on a slanted road a cut edge that is square to the road
	-- comes back from the CFrame maths a hair off square (x differs by ~1e-4). Unsnapped, the slab sample just
	-- inside the end met that edge part-way down, so the slab's side line was wrong and a strip of road was lost.
	do
		local S = {}
		for _, q in P do
			local x = q.X
			for _, sx in xs do if math.abs(sx - x) < 1e-3 then x = sx break end end
			table.insert(S, Vector2.new(x, q.Y))
		end
		P = S
	end
	local function span(x)
		local lo, hi = math.huge, -math.huge
		for i = 1, #P do
			local a, b = P[i], P[i % #P + 1]
			if (a.X - x) * (b.X - x) <= 0 then
				local y
				if math.abs(b.X - a.X) < 1e-6 then
					lo = math.min(lo, a.Y, b.Y); hi = math.max(hi, a.Y, b.Y)
				else
					y = a.Y + (b.Y - a.Y) * (x - a.X) / (b.X - a.X); lo = math.min(lo, y); hi = math.max(hi, y)
				end
			end
		end
		return lo, hi
	end
	local rects, tris = {}, {}
	for i = 1, #xs - 1 do
		local x0, x1 = xs[i], xs[i + 1]
		-- sample just inside the slab so vertical edges at its ends don't widen it
		local e = math.min(1e-4, (x1 - x0) / 4)
		local b0, t0 = span(x0 + e); local b1, t1 = span(x1 - e)
		-- extrapolate back to the slab ends (the edges are straight inside a slab)
		local k = (x1 - x0) / (x1 - x0 - 2 * e)
		local tb0, tb1 = b0 - (b1 - b0) * (e / (x1 - x0 - 2 * e)), b1 + (b1 - b0) * (e / (x1 - x0 - 2 * e))
		local tt0, tt1 = t0 - (t1 - t0) * (e / (x1 - x0 - 2 * e)), t1 + (t1 - t0) * (e / (x1 - x0 - 2 * e))
		b0, b1, t0, t1 = tb0, tb1, tt0, tt1
		local rb, rt = math.max(b0, b1), math.min(t0, t1)
		if rt >= rb - 1e-4 then
			if rt - rb > 1e-3 then table.insert(rects, { x0 = x0, x1 = x1, y0 = rb, y1 = rt }) end
			if math.abs(t0 - t1) > 1e-3 then
				-- right angle under the higher end
				if t1 > t0 then table.insert(tris, { Vector2.new(x1, rt), Vector2.new(x0, rt), Vector2.new(x1, t1) })
				else table.insert(tris, { Vector2.new(x0, rt), Vector2.new(x1, rt), Vector2.new(x0, t0) }) end
			end
			if math.abs(b0 - b1) > 1e-3 then
				if b1 < b0 then table.insert(tris, { Vector2.new(x1, rb), Vector2.new(x0, rb), Vector2.new(x1, b1) })
				else table.insert(tris, { Vector2.new(x0, rb), Vector2.new(x1, rb), Vector2.new(x0, b0) }) end
			end
		else
			-- a slanted sliver: two triangles, each split at its foot into two right triangles
			local quad = { Vector2.new(x0, b0), Vector2.new(x1, b1), Vector2.new(x1, t1), Vector2.new(x0, t0) }
			for _, T in { { quad[1], quad[2], quad[3] }, { quad[1], quad[3], quad[4] } } do
				-- longest side as the base, foot of the altitude from the opposite corner
				local bi, bl = 1, -1
				for j = 1, 3 do local l = (T[j % 3 + 1] - T[j]).Magnitude; if l > bl then bi, bl = j, l end end
				local A, B, C = T[bi], T[bi % 3 + 1], T[(bi + 1) % 3 + 1]
				local d = (B - A).Unit
				local F = A + d * (C - A):Dot(d)
				if (F - A).Magnitude > 1e-3 then table.insert(tris, { F, A, C, slant = true }) end
				if (B - F).Magnitude > 1e-3 then table.insert(tris, { F, B, C, slant = true }) end
			end
		end
	end
	-- merge neighbouring rectangles with the same side lines
	local merged = {}
	for _, r in rects do
		local last = merged[#merged]
		if last and math.abs(last.x1 - r.x0) < 1e-3 and math.abs(last.y0 - r.y0) < 1e-3 and math.abs(last.y1 - r.y1) < 1e-3 then last.x1 = r.x1
		else table.insert(merged, { x0 = r.x0, x1 = r.x1, y0 = r.y0, y1 = r.y1 }) end
	end
	return merged, tris
end

function R.Untangle(areaName, opts)
	opts = opts or {}
	local report = {}
	local area = opts.area or workspace.Areas:FindFirstChild(areaName)
	if not area then return "no area" end
	local holder = area:FindFirstChild("Ground") or area
	-- working items: a convex footprint plus the road it came from and that road's frame
	local items = {}
	for _, d in holder:GetDescendants() do
		if isRoadSurface(d) then
			local cf, s = d.CFrame, d.Size
			local u, v
			if d:IsA("WedgePart") then u = Vector2.new(cf.LookVector.X, cf.LookVector.Z).Unit; v = Vector2.new(cf.UpVector.X, cf.UpVector.Z).Unit
			elseif s.Z >= s.X then u = Vector2.new(cf.LookVector.X, cf.LookVector.Z).Unit; v = Vector2.new(cf.RightVector.X, cf.RightVector.Z).Unit
			else u = Vector2.new(cf.RightVector.X, cf.RightVector.Z).Unit; v = Vector2.new(cf.LookVector.X, cf.LookVector.Z).Unit end
			local square = math.abs(u.X) > 0.999 or math.abs(u.Y) > 0.999
			local rank = (d.Name == "CampRoad" and 0 or (d.Name == "RoadLink" and 2 or 1)) + (square and 0 or 3)
			table.insert(items, { poly = footprint(d), src = d, u = u, v = v, top = topOf(d), rank = rank,
				len = math.max(s.X, s.Z), cut = false, uIsZ = d:IsA("Part") and s.Z >= s.X })
		end
	end
	local function count(it, pieces)
		-- parts needed to draw these pieces in the item's frame
		local n = 0
		for _, P in pieces do
			local L = {}
			for _, q in P do table.insert(L, Vector2.new(q:Dot(it.u), q:Dot(it.v))) end
			local rs, ts = decompose(ccw(L))
			n += #rs + #ts
		end
		return n
	end
	local overlaps0, stacked, guard = 0, 0, 0
	for i = 1, #items do for j = i + 1, #items do
		local a, b = items[i], items[j]
		if penetration(a.poly, b.poly) > 0.01 then
			if math.abs(a.top - b.top) < 0.05 then overlaps0 += 1
			elseif slabsMeet(a.top, thickOf(a.src), b.top, thickOf(b.src)) then
				-- different heights but the slabs still intersect: the lower one is cut (the higher one is what shows)
				stacked += 1
				table.insert(report, string.format("stacked %s/%s (top %.2f) and %s/%s (top %.2f)", a.src.Parent.Name, a.src.Name, a.top, b.src.Parent.Name, b.src.Name, b.top))
			end
		end
	end end
	local resolved = 0
	while true do
		guard += 1
		if guard > 5000 then table.insert(report, "gave up after 5000 cuts") break end
		local fa, fb
		for i = 1, #items do
			for j = i + 1, #items do
				local a, b = items[i], items[j]
				if not a.gone and not b.gone and slabsMeet(a.top, thickOf(a.src), b.top, thickOf(b.src)) and penetration(a.poly, b.poly) > 0.01 then fa, fb = a, b break end
			end
			if fa then break end
		end
		if not fa then break end
		local pa = subtract(fa.poly, fb.poly, fa.u)
		local pb = subtract(fb.poly, fa.poly, fb.u)
		local ca, cb = count(fa, pa), count(fb, pb)
		-- cut the one that needs fewer parts; on a tie the lower-priority road
		local cutA
		if math.abs(fa.top - fb.top) >= 0.05 then cutA = fa.top < fb.top
		elseif ca ~= cb then cutA = ca < cb
		elseif fa.rank ~= fb.rank then cutA = fa.rank > fb.rank
		else cutA = fa.len <= fb.len end
		local it, pieces = cutA and fa or fb, cutA and pa or pb
		it.gone = true
		for _, P in pieces do
			table.insert(items, { poly = P, src = it.src, u = it.u, v = it.v, top = it.top, rank = it.rank, len = it.len, cut = true, uIsZ = it.uIsZ })
		end
		resolved += 1
	end
	if opts.dry then
		return string.format("%s: %d road surfaces, %d overlapping pairs, %d stacked, %d cuts needed (dry run)", tostring(areaName), #items - resolved, overlaps0, stacked, resolved), report
	end
	-- write back: every road that was cut is replaced by its pieces
	local bySrc, made, removed, wedges = {}, 0, 0, 0
	for _, it in items do
		if it.cut or it.gone then bySrc[it.src] = bySrc[it.src] or {}; if not it.gone then table.insert(bySrc[it.src], it) end end
	end
	local function copyProps(src, p)
		p.Name = src.Name; p.Color = src.Color; p.Material = src.Material; p.MaterialVariant = src.MaterialVariant
		p.Reflectance = src.Reflectance; p.Transparency = src.Transparency; p.Anchored = true
		p.CanCollide = src.CanCollide; p.CanQuery = src.CanQuery; p.CanTouch = src.CanTouch; p.CastShadow = false
		p.CollisionGroup = src.CollisionGroup; p.Locked = src.Locked
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		for k, val in src:GetAttributes() do p:SetAttribute(k, val) end
		for _, t in src:GetTags() do p:AddTag(t) end
	end
	for src, list in bySrc do
		local y, th = src:IsA("WedgePart") and src.Position.Y or src.Position.Y, thickOf(src)
		local u, v = list[1] and list[1].u, list[1] and list[1].v
		for _, it in list do
			local L = {}
			for _, q in it.poly do table.insert(L, Vector2.new(q:Dot(u), q:Dot(v))) end
			local rs, ts = decompose(ccw(L))
			local function world(q) local w = u * q.X + v * q.Y; return Vector3.new(w.X, y, w.Y) end
			for _, r in rs do
				local p = Instance.new("Part")
				copyProps(src, p)
				local c = world(Vector2.new((r.x0 + r.x1) / 2, (r.y0 + r.y1) / 2))
				local ul, vl = r.x1 - r.x0, r.y1 - r.y0
				if src:IsA("Part") then
					-- keep the road's own rotation, so its material texture runs the same way
					p.Size = it.uIsZ and Vector3.new(vl, th, ul) or Vector3.new(ul, th, vl)
					p.CFrame = CFrame.new(c) * src.CFrame.Rotation
				else
					local back = -Vector3.new(u.X, 0, u.Y)
					p.Size = Vector3.new(vl, th, ul)
					p.CFrame = CFrame.fromMatrix(c, Vector3.yAxis:Cross(back), Vector3.yAxis, back)
				end
				p.Parent = src.Parent; made += 1
			end
			for _, T in ts do
				-- T[1] is the right-angle corner; T[2], T[3] the ends of its legs
				local Q, A, B = world(T[1]), world(T[2]), world(T[3])
				local la, lb = (A - Q).Magnitude, (B - Q).Magnitude
				if la > 1e-3 and lb > 1e-3 then
					local vZ = (Q - A).Unit; local vY = (B - Q).Unit
					local vX = vY:Cross(vZ)
					local w = Instance.new("WedgePart")
					copyProps(src, w)
					w.Size = Vector3.new(th, lb, la)
					w.CFrame = CFrame.fromMatrix(Q + vY * lb / 2 - vZ * la / 2, vX, vY, vZ)
					w.Parent = src.Parent; made += 1; wedges += 1
				end
			end
		end
		src:Destroy(); removed += 1
	end
	-- every road surface left: no shadow (a 0.2-stud slab only draws a dark line along one edge)
	local shadowOff = 0
	for _, d in holder:GetDescendants() do if isRoadSurface(d) and d.CastShadow then d.CastShadow = false; shadowOff += 1 end end
	return string.format("%s: %d overlapping pairs, %d cuts, %d roads replaced by %d parts (%d wedges), %d shadows off",
		tostring(areaName), overlaps0, resolved, removed, made, wedges, shadowOff), report
end

function R.Run(areaName)
	local area = workspace.Areas:FindFirstChild(areaName)
	if not area then return "no area" end
	local style = STYLE[areaName] or "Country"
	local rng = Random.new(#areaName * 131)
	-- (11 Dec) roads come out of Untangle as square pieces plus flat wedge triangles: the strip and junction
	-- maths below works on the square pieces; every surface (wedges too) counts for "is this end touching a road"
	local roads, surfaces = {}, {}
	local function collect()
		roads, surfaces = {}, R.Footprints(area.Ground)
		for _, f in surfaces do if f.src:IsA("Part") then table.insert(roads, rectOf(f.src)) end end
	end
	collect()
	local blockers = {}
	for _, n in { "Buildings", "Barricades", "Props", "Nature" } do local f = area:FindFirstChild(n); if f then table.insert(blockers, f) end end
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = blockers
	local function clear(x0, x1, z0, z1, y)
		local parts = workspace:GetPartBoundsInBox(CFrame.new((x0 + x1) / 2, y + 3, (z0 + z1) / 2), Vector3.new(math.max(0.5, x1 - x0), 4, math.max(0.5, z1 - z0)), op)
		for _, q in parts do if q.CanCollide and q.Transparency < 0.9 then return false end end
		return true
	end

	-- 1. connect loose ends to the road straight ahead
	local joined = 0
	for i, r in roads do
		if not r.part:GetAttribute("Joined") then
			local ax = alongX(r)
			for _, e in { -1, 1 } do
				local ex = ax and (e < 0 and r.x0 or r.x1) or (r.x0 + r.x1) / 2
				local ez = ax and (r.z0 + r.z1) / 2 or (e < 0 and r.z0 or r.z1)
				local touching = false
				local best, bestO
				for _, f in surfaces do
					if f.src ~= r.part and ex >= f.x0 - 0.5 and ex <= f.x1 + 0.5 and ez >= f.z0 - 0.5 and ez <= f.z1 + 0.5 and R.InPoly(f.poly, ex, ez, 0.5) then touching = true end
				end
				for j, o in roads do if j ~= i then
					local d
					if ax then if ez >= o.z0 and ez <= o.z1 then d = e > 0 and (o.x0 - ex) or (ex - o.x1) end
					else if ex >= o.x0 and ex <= o.x1 then d = e > 0 and (o.z0 - ez) or (ez - o.z1) end end
					if d and d > 0 and (not best or d < best) then best, bestO = d, o end
				end end
				if not touching and best and best <= 90 then
					-- run on to the near edge of the road ahead, never into it (11 Dec: running on to its middle made
					-- two coplanar road tops over the junction, which flickered and broke the no-overlap rule)
					local reach = best
					local n = { x0 = r.x0, x1 = r.x1, z0 = r.z0, z1 = r.z1 }
					if ax then if e > 0 then n.x1 += reach else n.x0 -= reach end
					else if e > 0 then n.z1 += reach else n.z0 -= reach end end
					-- only the new stretch has to be clear of buildings
					local sx0, sx1, sz0, sz1
					if ax then sx0, sx1 = (e > 0) and r.x1 or n.x0, (e > 0) and n.x1 or r.x0; sz0, sz1 = r.z0 + 1, r.z1 - 1
					else sz0, sz1 = (e > 0) and r.z1 or n.z0, (e > 0) and n.z1 or r.z0; sx0, sx1 = r.x0 + 1, r.x1 - 1 end
					if clear(sx0, sx1, sz0, sz1, r.top) then
						r.x0, r.x1, r.z0, r.z1 = n.x0, n.x1, n.z0, n.z1
						setRect(r)
						joined += 1
					end
				end
			end
			r.part:SetAttribute("Joined", true)
		end
	end
	-- whatever was joined, no two road surfaces may overlap
	local untangled = R.Untangle(areaName)
	collect()

	-- 2. detail
	local dressing = area:FindFirstChild("Dressing")
	if not dressing then dressing = Instance.new("Folder"); dressing.Name = "Dressing"; dressing.Parent = area end
	local old = dressing:FindFirstChild("RoadDetail"); if old then old:Destroy() end
	local D = Instance.new("Model"); D.Name = "RoadDetail"
	local count = 0
	local function P(name, size, cf, col, mat, shape, shadow)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = shadow == true
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = D; count += 1
		return p
	end
	-- junctions (11 Dec): the roads now meet edge to edge, so there is no overlap and no pad. A junction is where
	-- two square pieces running different ways touch; its box is the crossing square (the one road's width by the
	-- other's). Pieces of one road split by a crossing give the same square, so squares are kept once.
	local junctions = {}
	for i = 1, #roads do for j = i + 1, #roads do
		local a, b = roads[i], roads[j]
		if alongX(a) ~= alongX(b) and a.x0 <= b.x1 + 0.05 and b.x0 <= a.x1 + 0.05 and a.z0 <= b.z1 + 0.05 and b.z0 <= a.z1 + 0.05 then
			local xr, zr = alongX(a) and b or a, alongX(a) and a or b      -- the road running along z gives the x range
			local x0, x1, z0, z1 = xr.x0, xr.x1, zr.z0, zr.z1
			local dup = false
			for _, o in junctions do if math.abs(o.x0 - x0) < 0.5 and math.abs(o.x1 - x1) < 0.5 and math.abs(o.z0 - z0) < 0.5 and math.abs(o.z1 - z1) < 0.5 then dup = true break end end
			if not dup and x1 - x0 > 1 and z1 - z0 > 1 then
				table.insert(junctions, { x0 = x0, x1 = x1, z0 = z0, z1 = z1, top = math.max(a.top, b.top), a = a, b = b })
			end
		end
	end end
	-- along-road intervals that are free of crossings (for strips that must break at junctions)
	local function freeSpans(r)
		local ax = alongX(r)
		local s0, s1 = ax and r.x0 or r.z0, ax and r.x1 or r.z1
		local cuts = {}
		-- strips break 1.2 studs either side of a junction square (the verge strips reach 1.1 past a road's edge)
		for _, j in junctions do
			local x0, x1, z0, z1 = math.max(r.x0, j.x0 - 1.2), math.min(r.x1, j.x1 + 1.2), math.max(r.z0, j.z0 - 1.2), math.min(r.z1, j.z1 + 1.2)
			if x1 - x0 > 0.05 and z1 - z0 > 0.05 then
				table.insert(cuts, ax and { j.x0 - 1.2, j.x1 + 1.2 } or { j.z0 - 1.2, j.z1 + 1.2 })
			end
		end
		-- and wherever a building stands on the road, nothing is drawn under it
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		local bStart
		for s = s0, s1, 2 do
			local x, z = ax and s or cx, ax and cz or s
			local blocked = not clear(x - 1, x + 1, z - 1, z + 1, r.top)
			if blocked and not bStart then bStart = s end
			if not blocked and bStart then table.insert(cuts, { bStart - 2, s + 1 }); bStart = nil end
		end
		if bStart then table.insert(cuts, { bStart - 2, s1 + 1 }) end
		table.sort(cuts, function(a, b) return a[1] < b[1] end)
		local spans, cur = {}, s0
		for _, c in cuts do
			if c[1] > cur + 1 then table.insert(spans, { cur, c[1] }) end
			cur = math.max(cur, c[2])
		end
		if s1 > cur + 1 then table.insert(spans, { cur, s1 }) end
		return spans
	end
	-- a strip lying on road r, from along-coordinate a to b, at a side offset `off` from the centre line
	local function strip(r, a, b, off, width, thick, yOff, name, col, mat, shadow)
		local ax = alongX(r)
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		local mid = (a + b) / 2
		local pos = ax and Vector3.new(mid, r.top + yOff + thick / 2, cz + off) or Vector3.new(cx + off, r.top + yOff + thick / 2, mid)
		local size = ax and Vector3.new(b - a, thick, width) or Vector3.new(width, thick, b - a)
		return P(name, size, CFrame.new(pos), col, mat, nil, shadow)
	end
	local function point(r, s, off, yOff)
		local ax = alongX(r)
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		return ax and Vector3.new(s, r.top + yOff, cz + off) or Vector3.new(cx + off, r.top + yOff, s)
	end
	local function onAnyRoad(p, pad)
		for _, o in roads do if p.X > o.x0 - pad and p.X < o.x1 + pad and p.Z > o.z0 - pad and p.Z < o.z1 + pad then return true end end
		return false
	end
	local ground = area:FindFirstChild("Ground")
	local rpG = RaycastParams.new(); rpG.FilterType = Enum.RaycastFilterType.Include; rpG.FilterDescendantsInstances = { ground }
	local function groundY(p) local h = workspace:Raycast(p + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), rpG); return h and h.Position.Y or p.Y end

	local base = roads[1] and roads[1].part.Color or rgb(90, 80, 70)
	local rut = base:Lerp(rgb(0, 0, 0), 0.28)
	if areaName == "Paris" then
		for _, f in surfaces do f.src.Material = Enum.Material.Cobblestone; f.src.Color = rgb(110, 106, 100) end
	end
	for _, r in roads do
		local ax = alongX(r)
		local w = ax and (r.z1 - r.z0) or (r.x1 - r.x0)
		local len = ax and (r.x1 - r.x0) or (r.z1 - r.z0)
		local spans = freeSpans(r)
		for _, sp in spans do
			local a, b = sp[1], sp[2]
			if style == "City" or style == "Ruins" then
				-- kerbstones along both edges (the ruined city's are broken up)
				for _, sd in { -1, 1 } do
					if style == "Ruins" then
						local s = a
						while s < b - 1 do
							local l = rng:NextNumber(2, 7)
							if rng:NextNumber() < 0.7 then strip(r, s, math.min(b, s + l), sd * (w / 2 - 0.2), 0.4, 0.22, 0, "Kerb", rgb(120, 112, 104), Enum.Material.Concrete, true) end
							s += l + rng:NextNumber(0.5, 3)
						end
					else
						strip(r, a, b, sd * (w / 2 - 0.2), 0.4, 0.22, 0, "Kerb", rgb(150, 146, 138), Enum.Material.Concrete, true)
					end
				end
				-- drains / manholes
				for s = a + 6, b - 4, 22 do
					-- (clear of the kerb, whose inner edge is 0.4 in from the road edge)
					local p = point(r, s, (rng:NextNumber() < 0.5 and -1 or 1) * (w / 2 - 1.1), 0.012)
					P("Manhole", Vector3.new(0.02, 1.2, 1.2), CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)), rgb(52, 50, 48), Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
				end
				-- Leningrad's long avenues carry tram lines
				if areaName == "Leningrad" and len > 100 then
					for _, off in { -0.75, 0.75 } do strip(r, a, b, off, 0.12, 0.03, 0, "TramRail", rgb(120, 118, 114), Enum.Material.Metal) end
				end
			else
				-- wheel and track ruts: two worn lanes, darker (packed snow is greyer, sand paler)
				local rc = style == "Snow" and rgb(150, 150, 152) or (style == "Desert" and base:Lerp(rgb(255, 240, 210), 0.12) or rut)
				for _, off in { -w * 0.24, w * 0.24 } do
					strip(r, a, b, off + rng:NextNumber(-0.2, 0.2), math.min(1.2, w * 0.12), 0.02, 0.004, "Rut", rc, style == "Snow" and Enum.Material.Snow or Enum.Material.Mud)
				end
				-- verges: a strip of the roadside colour each side
				local vc = style == "Snow" and rgb(236, 240, 246) or (style == "Desert" and rgb(214, 190, 140) or rgb(108, 116, 70))
				for _, sd in { -1, 1 } do
					strip(r, a, b, sd * (w / 2 + 0.55), 1.1, 0.03, -0.05, "Verge", vc, style == "Snow" and Enum.Material.Snow or (style == "Desert" and Enum.Material.Sand or Enum.Material.Grass))
				end
				if style == "Snow" then
					-- snow ploughed up into banks along both sides
					for _, sd in { -1, 1 } do
						for s = a + 2, b - 2, 7 do
							local p = point(r, s + rng:NextNumber(-1, 1), sd * (w / 2 + 1.2), 0)
							if not onAnyRoad(p, 0.5) then
								local sz = rng:NextNumber(3, 5)
								P("SnowBank", Vector3.new(sz, sz * 0.32, sz * 0.7), CFrame.new(p.X, groundY(p) - sz * 0.05, p.Z) * CFrame.Angles(0, ax and 0 or math.rad(90), 0), rgb(240, 243, 248), Enum.Material.Snow, Enum.PartType.Ball)
							end
						end
					end
				elseif style == "Desert" then
					-- sand blown across the road
					for _ = 1, math.floor((b - a) / 30) do
						-- (on top of the ruts, 0.026-0.106; it used to sink 0.03 into the road slab)
						local p = point(r, rng:NextNumber(a + 3, b - 3), rng:NextNumber(-w / 2 + 1.5, w / 2 - 1.5), 0.066)
						P("SandDrift", Vector3.new(rng:NextNumber(3, 6), 0.08, rng:NextNumber(1.2, 2.5)), CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rgb(222, 198, 150), Enum.Material.Sand)
					end
				else
					-- puddles in the ruts: muddy water, opaque (as placed on the maps since v1956; 11 Dec: no more blue
					-- glass), lying on top of the rut (rut top is road top + 0.024) instead of sunk into it
					for _ = 1, math.floor((b - a) / 35) do
						local p = point(r, rng:NextNumber(a + 3, b - 3), (rng:NextNumber() < 0.5 and -1 or 1) * w * 0.24, 0.036)
						P("Puddle", Vector3.new(0.02, rng:NextNumber(1.2, 2.4), rng:NextNumber(2, 4)), CFrame.new(p) * CFrame.Angles(0, ax and math.rad(90) or 0, math.rad(90)), rgb(66, 56, 42), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
					end
				end
			end
			-- shell holes / patched potholes in the road on the hard-fought fronts
			if style == "Ruins" or areaName == "Kursk" or areaName == "Leningrad" or areaName == "Bastogne" then
				for _ = 1, math.floor((b - a) / 40) do
					-- layered so nothing intersects: rut 0.004-0.024, puddle 0.026-0.046, rim 0.048-0.058, hole 0.060-0.080
					local p = point(r, rng:NextNumber(a + 3, b - 3), rng:NextNumber(-w * 0.3, w * 0.3), 0.07)
					local s = rng:NextNumber(1.6, 3)
					P("ShellHole", Vector3.new(0.02, s, s), CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)), rgb(40, 36, 32), Enum.Material.Ground, Enum.PartType.Cylinder)
					P("ShellRim", Vector3.new(0.01, s * 1.35, s * 1.35), CFrame.new(p - Vector3.new(0, 0.017, 0)) * CFrame.Angles(0, 0, math.rad(90)), base:Lerp(rgb(0, 0, 0), 0.12), Enum.Material.Ground, Enum.PartType.Cylinder)
					if style == "Ruins" then
						for k = 1, 3 do P("Rubble", Vector3.new(0.6, 0.35, 0.5) * rng:NextNumber(0.7, 1.4), CFrame.new(p + Vector3.new(rng:NextNumber(-1.5, 1.5), 0.12, rng:NextNumber(-1.5, 1.5))) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), rgb(130, 82, 64), Enum.Material.Brick, nil, true) end
					end
				end
			end
		end
		-- telegraph line along one side of the country roads (long stretches only)
		if style ~= "City" and style ~= "Ruins" and len > 60 then
			local sd = (#r.part.Name % 2 == 0) and 1 or -1
			local last
			for _, sp in spans do
				for s = sp[1] + 6, sp[2] - 4, 26 do
					local p = point(r, s, sd * (w / 2 + 3), 0)
					local gy = groundY(p)
					if not onAnyRoad(p, 1) and clear(p.X - 0.6, p.X + 0.6, p.Z - 0.6, p.Z + 0.6, gy) then
						local pole = P("TelegraphPole", Vector3.new(0.35, 9, 0.35), CFrame.new(p.X, gy + 4.5, p.Z), rgb(86, 66, 46), Enum.Material.Wood, nil, true)
						local arm = P("CrossArm", ax and Vector3.new(0.2, 0.2, 2.4) or Vector3.new(2.4, 0.2, 0.2), CFrame.new(p.X, gy + 8.4, p.Z), rgb(80, 62, 44), Enum.Material.Wood, nil, true)
						local top = Vector3.new(p.X, gy + 8.55, p.Z)
						if last and (top - last).Magnitude < 30 then
							for _, o in { -1, 1 } do
								local oo = ax and Vector3.new(0, 0, o) or Vector3.new(o, 0, 0)
								local a1, b1 = last + oo, top + oo
								local mid = (a1 + b1) / 2 - Vector3.new(0, 0.5, 0)        -- sags a little
								for _, seg in { { a1, mid }, { mid, b1 } } do
									P("Wire", Vector3.new(0.04, 0.04, (seg[2] - seg[1]).Magnitude), CFrame.lookAt((seg[1] + seg[2]) / 2, seg[2]), rgb(30, 30, 30), Enum.Material.Metal)
								end
							end
						end
						last = top
					else
						last = nil
					end
				end
				last = nil
			end
		end
	end
	-- fingerposts at the junctions (one per junction, on a free corner)
	for _, j in junctions do
		for _, c in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
			local p = Vector3.new(c[1] > 0 and j.x1 + 1.6 or j.x0 - 1.6, 0, c[2] > 0 and j.z1 + 1.6 or j.z0 - 1.6)
			local gy = groundY(Vector3.new(p.X, j.top, p.Z))
			if not onAnyRoad(p, 0.4) and clear(p.X - 0.5, p.X + 0.5, p.Z - 0.5, p.Z + 0.5, gy) then
				P("SignPost", Vector3.new(0.25, 5, 0.25), CFrame.new(p.X, gy + 2.5, p.Z), rgb(92, 72, 50), Enum.Material.Wood, nil, true)
				for k, yaw in { 0, 90 } do
					local board = P("SignBoard", Vector3.new(2.4, 0.45, 0.08), CFrame.new(p.X, gy + 4.2 - k * 0.6, p.Z) * CFrame.Angles(0, math.rad(yaw + rng:NextNumber(-8, 8)), 0) * CFrame.new(1.1, 0, 0),
						style == "Desert" and rgb(210, 200, 170) or rgb(226, 220, 200), Enum.Material.Wood, nil, true)
					P("SignTip", Vector3.new(0.35, 0.32, 0.081), board.CFrame * CFrame.new(1.2, 0, 0) * CFrame.Angles(0, 0, math.rad(45)), board.Color, Enum.Material.Wood)
				end
				break
			end
		end
	end
	D.Parent = dressing
	return string.format("%s (%s): %d roads, %d ends joined, %d junctions, %d detail parts | %s", areaName, style, #roads, joined, #junctions, count, tostring(untangled))
end

--[[
	Checks (11 Dec 2026, road remodel step 0)
	R.Footprints(holder) -> list of { poly, top, thick, src } for every road surface under holder
	R.Overlaps(list) -> overlapping pairs whose slabs intersect (coplanar or stacked), pairs only touching edge to edge don't count
	R.Compare(before, after, step) -> lost, gained, sampled: grid points (every `step` studs) inside the old road union but
		outside the new one, and the other way round
]]
function R.Footprints(holder)
	local list = {}
	for _, d in holder:GetDescendants() do
		if isRoadSurface(d) then
			local P = footprint(d)
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for _, q in P do x0 = math.min(x0, q.X); x1 = math.max(x1, q.X); z0 = math.min(z0, q.Y); z1 = math.max(z1, q.Y) end
			table.insert(list, { poly = P, top = topOf(d), thick = thickOf(d), src = d, x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
		end
	end
	return list
end
function R.Overlaps(list, tol)
	tol = tol or 0.01
	local n, pairs = 0, {}
	for i = 1, #list do for j = i + 1, #list do
		local a, b = list[i], list[j]
		if a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1
			and slabsMeet(a.top, a.thick, b.top, b.thick) and penetration(a.poly, b.poly) > tol then
			n += 1
			if #pairs < 12 then table.insert(pairs, string.format("%s/%s @(%.1f,%.1f) x %s/%s", a.src.Parent.Name, a.src.Name, a.src.Position.X, a.src.Position.Z, b.src.Parent.Name, b.src.Name)) end
		end
	end end
	return n, pairs
end
-- inside a CCW polygon, with a tolerance in studs (tol > 0 counts points that far outside an edge)
local function inPoly(P, x, z, tol)
	tol = tol or 1e-4
	for i = 1, #P do
		local a, b = P[i], P[i % #P + 1]
		local e = b - a
		local m = e.Magnitude
		if m > 1e-9 and (e.X * (z - a.Y) - e.Y * (x - a.X)) / m < -tol then return false end
	end
	return true
end
function R.Compare(before, after, step, tol)
	step = step or 0.5
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, f in before do x0 = math.min(x0, f.x0); x1 = math.max(x1, f.x1); z0 = math.min(z0, f.z0); z1 = math.max(z1, f.z1) end
	local lost, gained, sampled, rows = 0, 0, 0, 0
	local where = {}
	-- offset the grid a little so points don't land exactly on the many whole-stud edges
	local z = z0 + step * 0.37
	while z < z1 do
		local rb, ra = {}, {}
		for _, f in before do if z >= f.z0 and z <= f.z1 then table.insert(rb, f) end end
		for _, f in after do if z >= f.z0 and z <= f.z1 then table.insert(ra, f) end end
		local x = x0 + step * 0.61
		while x < x1 do
			local inB, inA = false, false
			for _, f in rb do if x >= f.x0 and x <= f.x1 and inPoly(f.poly, x, z) then inB = true break end end
			for _, f in ra do if x >= f.x0 - 0.1 and x <= f.x1 + 0.1 and inPoly(f.poly, x, z, tol) then inA = true break end end
			if inB then sampled += 1 end
			if inB and not inA then lost += 1; if #where < 6 then table.insert(where, string.format("(%.1f,%.1f)", x, z)) end end
			if inA and not inB then
				local reallyIn = false
				for _, f in ra do if x >= f.x0 and x <= f.x1 and inPoly(f.poly, x, z, -(tol or 0)) then reallyIn = true break end end
				local nearB = false
				for _, f in rb do if x >= f.x0 - 0.1 and x <= f.x1 + 0.1 and inPoly(f.poly, x, z, tol) then nearB = true break end end
				if reallyIn and not nearB then gained += 1 end
			end
			x += step
		end
		z += step
		rows += 1
		if rows % 40 == 0 then task.wait() end
	end
	return lost, gained, sampled, where
end

-- point in a road footprint (with a tolerance in studs), used by R.Run's "is this end touching a road"
R.InPoly = inPoly
-- (11 Dec 2026, step 2) the polygon helpers, for Tools.SunkenLanes (cutting lanes out of ground slabs) and RibbonData
R.Geo = { subtract = subtract, decompose = decompose, footprint = footprint, ccw = ccw, penetration = penetration, polyArea = polyArea }
return R

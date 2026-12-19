--[==[
	BocagePlan (Builder, 11 Dec 2026) - lays out a front's bocage FIELD NETWORK from the map as it stands, and bakes it
	into ServerStorage.Tools.BocageFields[front] so a rebuild gives the same hedges (Squads.Bocage.Network builds it).
	Edit-time only. Spec: "07 Maps and World/Hedgehogs and Hedges 2026-12-11" 3a; owner calls 11 Dec: fields joined
	into a network, one opening of about 6 studs per field, sunken lanes between paired hedges.

	How the fields are found:
	  * every road (Ground.Road / RoadLink / CampRoad) is grown by M = 6.4 studs: the verge (telegraph poles stand 2-4
	    studs out), then the bank's foot at 4.5 and its centre line at 6.4. Sides within 2.6 studs of each other are
	    snapped together so roads of slightly different widths don't leave 1-stud jogs.
	  * the edge of the union of those grown roads is the hedge network along the roads (the roads run in sunken lanes
	    between two hedges); the map-edge berms close the outer fields (no hedge doubles a berm).
	  * at every corner the X-running hedge runs on through the corner (W/2 past it) and the Z-running one stops
	    against its foot: they meet with no gap and no overlap; T-junctions the same way.
	  * each block between roads is a field; a block longer than 100 or bigger than 5,600 sq studs is split by 1-2
	    slanted hedges (4-13 deg off square), and a big one gets a sunken lane (two hedges 11.2 apart, open at both
	    roads) instead of one of them.
	  * anything that must stay open cuts the hedges: buildings (their TankNoGo boxes), flags (13 studs round; CAP_R is 30), fire
	    points, barricades, wrecks, sandbags, telegraph poles and sign posts, the camp mouth, the exit gate.
	  * every field gets one opening (6.5 studs toe to toe; the tank walls 7.5), on a side facing a road or lane if it
	    has one, never within 7 studs of a junction or 3.5 of a telegraph pole.
	Scale: the real fields were about 200 x 400 yd (Breakout and Pursuit ch. 1); here 40-110 studs a side (about
	30-80 m at the game's 1.36 studs per metre), so a tank fight crosses 3-6 hedgerows, not 1.

	P.Plan(id) -> layout, report        (nothing built)
	P.Bake(id) -> report                (Plan, then writes the layout into ServerStorage.Tools.BocageFields)
	P.Clear(id, backupFolder) -> n      (removes the old hedgerows, their walls and no-go boxes)
	P.Displaced(id, layout) -> list     (decor in the way of the banks: trees, bales, posts, craters... to move)
	P.Build(id, opts) -> report         (the old hedges out, the baked network in, the squad map list refreshed)
	P.MapList(id) -> report             (the squad map's building list: the hedge legs as they stand)
]==]
local P = {}
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)

P.M = 6.4          -- hedge centre line from the road's edge
P.HW = 1.9         -- half a bank's planning width (the widest bank: 3.8)
P.GAP = 6.5        -- a field opening, toe to toe
P.FRONTS = {
	-- ZMax: south limit of the network (Normandy: the camp berms; DDay: the inland belt ends at the bluff bunkers)
	Normandy = { ZMax = 109, Open = false, Keep = { { 4134, 74, 4266, 112 } } },
	DDay = { ZMax = 27, Open = true, Keep = {} },
}

local function rot2(v, a) local c, s = math.cos(a), math.sin(a); return Vector2.new(v.X * c - v.Y * s, v.X * s + v.Y * c) end

-- 2D oriented boxes: { C = Vector2, U = Vector2 (unit, along), HU, HV }
local function obb(c, u, hu, hv) return { C = c, U = u, V = Vector2.new(-u.Y, u.X), HU = hu, HV = hv } end
local function obbOfPart(p, grow)
	local cf = p.CFrame
	local lx = Vector2.new(cf.XVector.X, cf.XVector.Z)
	local lz = Vector2.new(cf.ZVector.X, cf.ZVector.Z)
	-- (a part tipped over - a cylinder lying flat - has its footprint along whichever axes lie flat)
	local ex = lx.Magnitude > 0.5 and p.Size.X or (math.abs(cf.YVector.Y) < 0.5 and p.Size.Y or p.Size.X)
	local u = lx.Magnitude > 0.5 and lx.Unit or Vector2.new(cf.YVector.X, cf.YVector.Z).Unit
	local hz = (lz.Magnitude > 0.5) and p.Size.Z / 2 or p.Size.Y / 2
	return obb(Vector2.new(cf.X, cf.Z), u, ex / 2 + (grow or 0), hz + (grow or 0))
end
local function sepAxis(a, b, ax)
	local function rad(o) return o.HU * math.abs(o.U:Dot(ax)) + o.HV * math.abs(o.V:Dot(ax)) end
	return math.abs((b.C - a.C):Dot(ax)) > rad(a) + rad(b)
end
local function obbHit(a, b)
	return not (sepAxis(a, b, a.U) or sepAxis(a, b, a.V) or sepAxis(a, b, b.U) or sepAxis(a, b, b.V))
end
local function obbAABB(o)
	local ex = o.HU * math.abs(o.U.X) + o.HV * math.abs(o.V.X)
	local ez = o.HU * math.abs(o.U.Y) + o.HV * math.abs(o.V.Y)
	return o.C.X - ex, o.C.X + ex, o.C.Y - ez, o.C.Y + ez
end

local function roadRects(A)
	local list = {}
	for _, p in A.Ground:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "Road" or p.Name == "RoadLink" or p.Name == "CampRoad") then
			local o = obbOfPart(p)
			local x0, x1, z0, z1 = obbAABB(o)
			table.insert(list, { x0 = x0, x1 = x1, z0 = z0, z1 = z1, Name = p.Name })
		end
	end
	return list
end

local function bounds(A, O)
	local xmin, xmax, zmin = -1e9, 1e9, -1e9
	for _, b in A.Boundary:GetChildren() do
		if b:IsA("BasePart") then
			if b.Size.Z > 200 then
				if b.Position.X < O.X then xmin = math.max(xmin, b.Position.X + b.Size.X / 2) else xmax = math.min(xmax, b.Position.X - b.Size.X / 2) end
			elseif b.Size.X > 150 and b.Position.Z < O.Z - 100 then
				zmin = math.max(zmin, b.Position.Z + b.Size.Z / 2)
			end
		end
	end
	return xmin, xmax, zmin
end

-- snap the grown roads' sides: values of one kind within 2.6 of each other take the outermost one
local function snap(rects)
	for _, k in { { "x0", math.min }, { "x1", math.max }, { "z0", math.min }, { "z1", math.max } } do
		local vals = {}
		for i, r in rects do table.insert(vals, { r[k[1]], i }) end
		table.sort(vals, function(a, b) return a[1] < b[1] end)
		local i = 1
		while i <= #vals do
			local j = i
			while j < #vals and vals[j + 1][1] - vals[j][1] < 2.6 do j += 1 end
			local v = vals[i][1]
			for q = i, j do v = k[2](v, vals[q][1]) end
			for q = i, j do rects[vals[q][2]][k[1]] = v end
			i = j + 1
		end
	end
end

function P.Plan(id)
	local cfg = P.FRONTS[id]
	assert(cfg, "no bocage network config for " .. tostring(id))
	local def = Defs.Get(id)
	local O = def.Origin
	local A = workspace.Areas[id]
	local M, HW = P.M, P.HW
	local report = {}
	local rng0 = Random.new(#id * 977 + 11)
	local xmin, xmax, zmin = bounds(A, O)
	local zmax = cfg.ZMax
	table.insert(report, string.format("bounds x %.1f..%.1f z %.1f..%.1f", xmin, xmax, zmin, zmax))

	-- the grown roads
	local rects = {}
	for _, r in roadRects(A) do
		-- (only roads on the battlefield: the camp's own roads beyond the berm would draw a hedge along it)
		if r.x1 > xmin and r.x0 < xmax and r.z1 > zmin and r.z0 < zmax then
			table.insert(rects, { x0 = r.x0 - M, x1 = r.x1 + M, z0 = r.z0 - M, z1 = r.z1 + M })
		end
	end
	snap(rects)
	for _, k in cfg.Keep do table.insert(rects, { x0 = k[1], z0 = k[2], x1 = k[3], z1 = k[4], Keep = true }) end
	local function inBounds(x, z) return x > xmin and x < xmax and z > zmin and z < zmax end
	local function covered(x, z)
		for _, r in rects do if x > r.x0 and x < r.x1 and z > r.z0 and z < r.z1 then return r end end
		return nil
	end
	local function free(x, z) return inBounds(x, z) and not covered(x, z) end

	-- blocks: flood fill on a 2-stud raster; slivers (under 12 studs across) join the road band
	local CELL = 2
	local nx, nz = math.ceil((xmax - xmin) / CELL), math.ceil((zmax - zmin) / CELL)
	local function cellXZ(i, j) return xmin + (i - 0.5) * CELL, zmin + (j - 0.5) * CELL end
	local blocks, blockOf
	local function fill()
		blocks, blockOf = {}, {}
		for i = 1, nx do for j = 1, nz do
			local k = i * 10000 + j
			if not blockOf[k] then
				local x, z = cellXZ(i, j)
				if free(x, z) then
					local b = { Cells = {}, X0 = 1e9, X1 = -1e9, Z0 = 1e9, Z1 = -1e9 }
					table.insert(blocks, b)
					local stack = { { i, j } }
					blockOf[k] = b
					while #stack > 0 do
						local c = table.remove(stack)
						table.insert(b.Cells, c)
						local cx, cz = cellXZ(c[1], c[2])
						b.X0 = math.min(b.X0, cx); b.X1 = math.max(b.X1, cx); b.Z0 = math.min(b.Z0, cz); b.Z1 = math.max(b.Z1, cz)
						for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
							local ii, jj = c[1] + d[1], c[2] + d[2]
							local kk = ii * 10000 + jj
							if ii >= 1 and ii <= nx and jj >= 1 and jj <= nz and not blockOf[kk] then
								local xx, zz = cellXZ(ii, jj)
								if free(xx, zz) then blockOf[kk] = b; table.insert(stack, { ii, jj }) end
							end
						end
					end
				end
			end
		end end
	end
	fill()
	local slivers = 0
	for _, b in blocks do
		if (b.X1 - b.X0 + CELL) < 12 or (b.Z1 - b.Z0 + CELL) < 12 or #b.Cells * CELL * CELL < 200 then
			-- (grown a stud past its cells, so it closes up against the road bands beside it whatever the cell grid)
			table.insert(rects, { x0 = b.X0 - CELL / 2 - 1, x1 = b.X1 + CELL / 2 + 1, z0 = b.Z0 - CELL / 2 - 1, z1 = b.Z1 + CELL / 2 + 1, Sliver = true })
			slivers += 1
		end
	end
	if slivers > 0 then snap(rects); fill() end    -- (snapped again: a sliver's cell-aligned edge sat 0.6 off a road's, two hedges side by side)
	table.insert(report, string.format("%d blocks (%d slivers joined the road band)", #blocks, slivers))
	local function blockAt(x, z)
		local i, j = math.floor((x - xmin) / CELL) + 1, math.floor((z - zmin) / CELL) + 1
		return blockOf[i * 10000 + j]
	end

	-- the hedges along the roads: the edge of the union of the grown roads, inside the berms
	local lines = { H = {}, V = {} }     -- [c] = list of {u, v}
	local function addLine(kind, c, u, v)
		local key = string.format("%.2f", c)
		lines[kind][key] = lines[kind][key] or { C = c, I = {} }
		table.insert(lines[kind][key].I, { u, v })
	end
	for _, r in rects do
		for _, side in { { "H", r.z0, r.x0, r.x1, -1 }, { "H", r.z1, r.x0, r.x1, 1 }, { "V", r.x0, r.z0, r.z1, -1 }, { "V", r.x1, r.z0, r.z1, 1 } } do
			local kind, c, u0, u1, n = side[1], side[2], side[3], side[4], side[5]
			local inRange = kind == "H" and (c > zmin and c < zmax) or (kind == "V" and c > xmin and c < xmax)
			-- (no hedge in a strip under 8 studs between a road and the berm: the berm is that field edge already)
			if kind == "H" and ((n == 1 and zmax - c < 8) or (n == -1 and c - zmin < 8)) then inRange = false end
			if kind == "V" and ((n == 1 and xmax - c < 8) or (n == -1 and c - xmin < 8)) then inRange = false end
			if inRange then
				local lo, hi = kind == "H" and xmin or zmin, kind == "H" and xmax or zmax
				u0, u1 = math.max(u0, lo), math.min(u1, hi)
				local bps = { u0, u1 }
				for _, q in rects do
					for _, v in (kind == "H" and { q.x0, q.x1 } or { q.z0, q.z1 }) do if v > u0 and v < u1 then table.insert(bps, v) end end
				end
				table.sort(bps)
				for i = 1, #bps - 1 do
					local a, b = bps[i], bps[i + 1]
					if b - a > 0.05 then
						local m = (a + b) / 2
						local px, pz = kind == "H" and m or c + n * 0.05, kind == "H" and c + n * 0.05 or m
						if inBounds(px, pz) and not covered(px, pz) then addLine(kind, c, a, b) end
					end
				end
			end
		end
	end
	-- merge each line's intervals, classify the ends
	local legs = {}    -- { A = Vector2, B = Vector2, CapA, CapB, Kind, Line = "H"/"V" }
	for kind, set in lines do
		for _, ln in set do
			table.sort(ln.I, function(a, b) return a[1] < b[1] end)
			local merged = {}
			for _, iv in ln.I do
				local last = merged[#merged]
				if last and iv[1] <= last[2] + 0.05 then last[2] = math.max(last[2], iv[2]) else table.insert(merged, { iv[1], iv[2] }) end
			end
			for _, iv in merged do
				local u0, u1 = iv[1], iv[2]
				local caps = {}
				for e, u in { u0, u1 } do
					local lo, hi = kind == "H" and xmin or zmin, kind == "H" and xmax or zmax
					local sgn = e == 1 and -1 or 1          -- outward along the line
					local cap, du
					if math.abs(u - lo) < 0.02 or math.abs(u - hi) < 0.02 then
						-- at the berm (or the open south end of DDay's belt)
						if kind == "V" and math.abs(u - zmax) < 0.02 and cfg.Open then cap, du = "S", 0 else cap, du = "F", -0.6 end
					elseif kind == "H" then cap, du = "C", HW            -- runs on through the corner
					else cap, du = "F", -(HW + 0.05) end                   -- stops against the other bank's foot
					caps[e] = cap
					if e == 1 then u0 = u0 - du else u1 = u1 + du end
					_ = sgn
				end
				if u1 - u0 >= 4 then
					local a = kind == "H" and Vector2.new(u0, ln.C) or Vector2.new(ln.C, u0)
					local b = kind == "H" and Vector2.new(u1, ln.C) or Vector2.new(ln.C, u1)
					table.insert(legs, { A = a, B = b, CapA = caps[1], CapB = caps[2], Kind = "Road", Line = kind })
				end
			end
		end
	end
	table.insert(report, #legs .. " road-side hedge runs")

	-- split the big blocks: slanted hedges, and a sunken lane in the biggest
	local dividers, lanes = {}, {}
	local function march(p, d)
		local t = 0
		while t < 400 do
			local q = p + d * (t + 0.25)
			if not free(q.X, q.Y) then break end
			t += 0.25
		end
		return p + d * t
	end
	-- the end of a divider at E (just short of the grown road / berm / open edge it ran into); returns the end point
	-- moved by the right trim and its cap; through = a lane hedge that runs on through the road-side hedge
	local function finishEnd(E, d, through)
		local q = E + d * 0.3
		if not inBounds(q.X, q.Y) then
			if q.Y >= zmax and cfg.Open then return E, "S", nil end
			return E - d * 0.6, "F", nil
		end
		local r = covered(q.X, q.Y)
		if not r or r.Keep then return E - d * 1.5, "S", nil end
		local dx = math.min(math.abs(E.X - r.x0), math.abs(E.X - r.x1))
		local dz = math.min(math.abs(E.Y - r.z0), math.abs(E.Y - r.z1))
		local side = dx < dz and Vector2.new(0, 1) or Vector2.new(1, 0)      -- the road-side hedge's direction
		local sn = math.max(0.15, math.abs(d.X * side.Y - d.Y * side.X))    -- sin of the angle between them
		local cs = math.abs(d:Dot(side))
		local trim = HW / sn + HW * cs / sn + 0.15
		if through then return E + d * trim, "F", side end
		return E - d * trim, "F", side
	end
	for bi, b in blocks do
		local w, h = b.X1 - b.X0 + CELL, b.Z1 - b.Z0 + CELL
		local area = #b.Cells * CELL * CELL
		b.Div = {}
		local long = math.max(w, h)
		if area / (w * h) < 0.45 then
			-- the ring between the outermost roads and the berms: cross hedges every 55-90 studs, near square to the berm
			local sides = {
				{ Vector2.new(xmin + 8, zmin), Vector2.new(0, 1), zmax - zmin },
				{ Vector2.new(xmax - 8, zmin), Vector2.new(0, 1), zmax - zmin },
				{ Vector2.new(xmin, zmin + 8), Vector2.new(1, 0), xmax - xmin },
				{ Vector2.new(xmin, zmax - 8), Vector2.new(1, 0), xmax - xmin },
			}
			for _, sd in sides do
				local t = rng0:NextNumber(34, 48)
				while t < sd[3] - 34 do
					local p = sd[1] + sd[2] * t
					if free(p.X, p.Y) and blockAt(p.X, p.Y) == b then
						local d = rot2(Vector2.new(sd[2].Y, sd[2].X), math.rad(rng0:NextNumber(-7, 7)))
						local e1, e2 = march(p, -d), march(p, d)
						local a, ca, sa = finishEnd(e1, -d, false)
						local bb, cb, sb = finishEnd(e2, d, false)
						-- (not where it would run alongside a hedge already there: a ring seed beside a road's end)
						local crowded = 0
						for q = 0, 4 do
							local pt = a:Lerp(bb, q / 4)
							for _, o in legs do
								local od = o.B - o.A
								local tt = math.clamp((pt - o.A):Dot(od) / math.max(od:Dot(od), 1e-6), 0, 1)
								if (o.A + od * tt - pt).Magnitude < 6 then crowded += 1 break end
							end
						end
						if (bb - a).Magnitude > 6 and (bb - a):Dot(d) > 0 and crowded < 3 then
							table.insert(dividers, { A = a, B = bb, CapA = ca, CapB = cb, EA = e1, EB = e2, SideA = sa, SideB = sb, Dir = d, Kind = "Divider" })
						end
						t += rng0:NextNumber(55, 90)
					else
						t += 4
					end
				end
			end
		elseif long > 100 or area > 5600 then
			local k = (area > 9500 or long > 150) and 3 or 2
			local alongX = w >= h
			local laneAt = (area > 6400 and long > 100) and rng0:NextInteger(1, k - 1) or nil
			for i = 1, k - 1 do
				local f = i / k + rng0:NextNumber(-0.07, 0.07)
				local p = alongX and Vector2.new(b.X0 + w * f, (b.Z0 + b.Z1) / 2) or Vector2.new((b.X0 + b.X1) / 2, b.Z0 + h * f)
				if not free(p.X, p.Y) or blockAt(p.X, p.Y) ~= b then
					-- (an L-shaped block: slide across to a free spot)
					local found
					for s = 2, 60, 2 do for _, sg in { -1, 1 } do
						local q = alongX and p + Vector2.new(0, s * sg) or p + Vector2.new(s * sg, 0)
						if not found and free(q.X, q.Y) and blockAt(q.X, q.Y) == b then found = q end
					end end
					p = found
				end
				if p then
					local ang = math.rad(rng0:NextNumber(4, 13) * (rng0:NextNumber() < 0.5 and -1 or 1))
					local d = rot2(alongX and Vector2.new(0, 1) or Vector2.new(1, 0), ang)
					local isLane = laneAt == i
					local function oneLine(p0)
						local e1, e2 = march(p0, -d), march(p0, d)
						local a, ca, sa = finishEnd(e1, -d, isLane)
						local bb, cb, sb = finishEnd(e2, d, isLane)
						return { A = a, B = bb, CapA = ca, CapB = cb, EA = e1, EB = e2, SideA = sa, SideB = sb, Dir = d }
					end
					if isLane then
						local n = Vector2.new(-d.Y, d.X)
						local l1, l2 = oneLine(p + n * 5.6), oneLine(p - n * 5.6)
						-- a lane only where both ends reach roads (a hedge's T at each end), and it's long enough
						if l1.SideA and l1.SideB and l2.SideA and l2.SideB and (l1.B - l1.A).Magnitude > 20 then
							l1.Kind, l2.Kind = "Lane", "Lane"
							table.insert(dividers, l1); table.insert(dividers, l2)
							local c1, c2 = march(p, -d), march(p, d)
							table.insert(lanes, { A = c1 - d * (M - 0.5), B = c2 + d * (M - 0.5), N = n, D = d, P = p, L1 = l1, L2 = l2, Block = b })
							table.insert(b.Div, { P = p, N = n, Lane = true })
						else
							isLane = false
						end
					end
					if not isLane then
						local l = oneLine(p)
						if (l.B - l.A).Magnitude > 6 then
							l.Kind = "Divider"
							table.insert(dividers, l)
							table.insert(b.Div, { P = p, N = Vector2.new(-d.Y, d.X) })
						end
					end
				end
			end
		end
		b.Index = bi
	end
	-- the lane mouths cut the road-side hedges (pieces there butt flat against the lane's hedges)
	local cutters = {}
	for _, ln in lanes do
		for _, e in { { ln.L1.EA, ln.L2.EA, ln.L1.SideA }, { ln.L1.EB, ln.L2.EB, ln.L1.SideB } } do
			local side = e[3]
			local sn = math.max(0.15, math.abs(ln.D.X * side.Y - ln.D.Y * side.X))
			local cs = math.abs(ln.D:Dot(side))
			local ext = HW / sn + HW * cs / sn + 0.25
			local mid = (e[1] + e[2]) / 2
			local half = math.abs((e[1] - e[2]):Dot(side)) / 2 + ext
			table.insert(cutters, { O = obb(mid, side, half, HW + 2.5), Cap = "F", Only = "Road" })
		end
	end
	for _, l in dividers do table.insert(legs, l) end

	-- the fields: flood fill of the open ground, walled by every hedge line (before the cuts and openings)
	local wall = {}
	for _, l in legs do
		local d = l.B - l.A
		local L = d.Magnitude
		if L > 0.01 then
			local u = d.Unit
			local n = Vector2.new(-u.Y, u.X)
			local r = HW + 0.6
			local x0, x1 = math.min(l.A.X, l.B.X) - r, math.max(l.A.X, l.B.X) + r
			local z0, z1 = math.min(l.A.Y, l.B.Y) - r, math.max(l.A.Y, l.B.Y) + r
			for i = math.max(1, math.floor((x0 - xmin) / CELL) + 1), math.min(nx, math.floor((x1 - xmin) / CELL) + 1) do
				for j = math.max(1, math.floor((z0 - zmin) / CELL) + 1), math.min(nz, math.floor((z1 - zmin) / CELL) + 1) do
					local x, z = cellXZ(i, j)
					local q = Vector2.new(x, z) - l.A
					local t = q:Dot(u)
					if t > -r and t < L + r and math.abs(q:Dot(n)) < r then wall[i * 10000 + j] = true end
				end
			end
		end
	end
	local label, nLabel = {}, 0
	for i = 1, nx do for j = 1, nz do
		local k = i * 10000 + j
		local x, z = cellXZ(i, j)
		if not label[k] and not wall[k] and free(x, z) then
			nLabel += 1
			local id = string.format("F%03d", nLabel)
			label[k] = id
			local stack = { { i, j } }
			while #stack > 0 do
				local c = table.remove(stack)
				for _, dd in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local ii, jj = c[1] + dd[1], c[2] + dd[2]
					local kk = ii * 10000 + jj
					if ii >= 1 and ii <= nx and jj >= 1 and jj <= nz and not label[kk] and not wall[kk] then
						local xx, zz = cellXZ(ii, jj)
						if free(xx, zz) then label[kk] = id; table.insert(stack, { ii, jj }) end
					end
				end
			end
		end
	end end
	local laneLabel, cellsOf = {}, {}
	for _, ln in lanes do
		local i, j = math.floor((ln.P.X - xmin) / CELL) + 1, math.floor((ln.P.Y - zmin) / CELL) + 1
		local id = label[i * 10000 + j]
		if id then laneLabel[id] = true end
	end
	for _, id in label do cellsOf[id] = (cellsOf[id] or 0) + 1 end
	table.insert(report, string.format("%d dividers, %d sunken lanes", #dividers - #lanes * 2, #lanes))

	-- what must stay open
	local hard = {}
	local function addHard(o, cap, kind) table.insert(hard, { O = o, Cap = cap or "S", Kind = kind }) end
	for _, q in A.TankNoGo:GetChildren() do
		if q:IsA("BasePart") and q.Name ~= "B_Hedgerow" then addHard(obbOfPart(q, 0.6)) end
	end
	local function addModel(m, grow)
		local cf, size = m:GetBoundingBox()
		addHard(obb(Vector2.new(cf.X, cf.Z), Vector2.new(cf.XVector.X, cf.XVector.Z).Unit, size.X / 2 + grow, size.Z / 2 + grow))
	end
	for _, m in A.Barricades:GetChildren() do if m:IsA("Model") then addModel(m, 0.8) elseif m:IsA("BasePart") then addHard(obbOfPart(m, 0.8)) end end
	for _, n in { "ExitGate", "SupplyDepot" } do local m = A:FindFirstChild(n); if m then addModel(m, 2) end end
	for _, q in A.FirePoints:GetChildren() do if q:IsA("BasePart") then addHard(obb(Vector2.new(q.Position.X, q.Position.Z), Vector2.new(1, 0), 2.5, 2.5)) end end
	for _, z in A.Zones:GetChildren() do
		local an = z:IsA("Model") and z:FindFirstChild("Anchor")
		if an and not z:GetAttribute("Home") then
			-- (a circle as an octagon of boxes is overkill: a 16-stud box turned 45 deg plus one square = an octagon)
			local c = Vector2.new(an.Position.X, an.Position.Z)
			addHard(obb(c, Vector2.new(1, 0), 13, 13), nil, "Zone"); addHard(obb(c, Vector2.new(0.7071, 0.7071), 13, 13), nil, "Zone")
		end
	end
	local rally = A.Zones:FindFirstChild("RallyPoint")
	if rally then addHard(obb(Vector2.new(rally.Position.X, rally.Position.Z), Vector2.new(1, 0), 20, 20), nil, "Zone") end
	for _, d in A.Dressing:GetChildren() do
		if d:IsA("Model") and (d.Name:find("^Wreck") or d.Name == "Sandbags") then addModel(d, 1.2) end
	end
	local rd = A.Dressing:FindFirstChild("RoadDetail")
	local poles = {}
	if rd then
		for _, q in rd:GetChildren() do
			if q:IsA("BasePart") and (q.Name == "TelegraphPole" or q.Name == "SignPost") then
				-- (poles stand 2-3.5 studs off the road edge and signposts 0.5-1.5: all short of the bank's foot at 4.5,
				-- so they don't cut the hedge; a pole only keeps the openings clear of it, below)
				local off = math.max(q.Size.X, q.Size.Z) / 2
				addHard(obb(Vector2.new(q.Position.X, q.Position.Z), Vector2.new(1, 0), off, off))
				if q.Name == "TelegraphPole" then table.insert(poles, Vector2.new(q.Position.X, q.Position.Z)) end
			end
		end
	end
	for _, c in cutters do table.insert(hard, c) end

	-- cut every leg where it meets something that must stay open
	local final = {}
	local function cutLeg(l)
		local d = (l.B - l.A)
		local L = d.Magnitude
		local u = d.Unit
		local full = obb((l.A + l.B) / 2, u, L / 2, HW + 0.05)
		local x0, x1, z0, z1 = obbAABB(full)
		local mine = {}
		for _, h in hard do
			local a0, a1, b0, b1 = obbAABB(h.O)
			if (not h.Only or h.Only == l.Kind) and a1 >= x0 and a0 <= x1 and b1 >= z0 and b0 <= z1 and obbHit(full, h.O) then table.insert(mine, h) end
		end
		local blocked = {}    -- intervals {t0, t1, cap}
		if #mine > 0 then
			local t = 0
			local cur
			while t <= L do
				local seg = obb(l.A + u * t, u, 0.25, HW + 0.05)
				local hit
				for _, h in mine do if obbHit(seg, h.O) then hit = h break end end
				if hit then
					if cur then cur[2] = t else cur = { t, t, hit.Cap }; table.insert(blocked, cur) end
				else cur = nil end
				t += 0.5
			end
		end
		local s = 0
		local capS = l.CapA
		local pieces = {}
		for _, iv in blocked do
			local e0, e1 = iv[1] - 0.6, iv[2] + 0.6
			if e0 - s >= 5 then table.insert(pieces, { s, e0, capS, iv[3] }) end
			s = e1; capS = iv[3]
		end
		if L - s >= 5 then table.insert(pieces, { s, L, capS, l.CapB }) end
		for _, pc in pieces do
			table.insert(final, { A = l.A + u * pc[1], B = l.A + u * pc[2], CapA = pc[3], CapB = pc[4], Kind = l.Kind, Line = l.Line })
		end
	end
	for _, l in legs do cutLeg(l) end
	-- an end that was to butt against another hedge (F, C) whose hedge was cut away there slopes down instead
	-- (else the bank's sawn-off end shows as a raw box); ends at the berm stay flat against it
	local function segDist(p, a, b)
		local d = b - a
		local t = math.clamp((p - a):Dot(d) / math.max(d:Dot(d), 1e-6), 0, 1)
		return (a + d * t - p).Magnitude
	end
	local resloped = 0
	for i, l in final do
		for e = 1, 2 do
			local cap = e == 1 and l.CapA or l.CapB
			if cap == "F" or cap == "C" then
				local p = e == 1 and l.A or l.B
				local atBerm = p.X - xmin < 1.2 or xmax - p.X < 1.2 or p.Y - zmin < 1.2 or (zmax - p.Y < 1.2 and not cfg.Open)
				local met = atBerm
				if not met then
					for j, o in final do
						if j ~= i and segDist(p, o.A, o.B) < 3.2 then met = true break end    -- (a corner end is 2.7 off the other leg)
					end
				end
				if not met then
					if e == 1 then l.CapA = "S" else l.CapB = "S" end
					resloped += 1
				end
			end
		end
	end
	table.insert(report, resloped .. " hedge ends sloped where the hedge they met was cut")
	table.insert(report, #final .. " hedge legs after the cuts")

	-- which field (or road, or lane) a point is in
	local function fieldAt(x, z)
		if not inBounds(x, z) then return nil end
		if covered(x, z) then return "road" end
		local id = label[(math.floor((x - xmin) / CELL) + 1) * 10000 + math.floor((z - zmin) / CELL) + 1]
		if not id then return nil end
		if laneLabel[id] then return "lane" end
		if (cellsOf[id] or 0) < 100 then return nil end    -- (a scrap under 400 sq studs is no field)
		return id
	end
	-- candidate openings
	local cands = {}     -- [field] = list
	local junctions = {}
	for _, l in dividers do table.insert(junctions, l.EA); table.insert(junctions, l.EB) end
	local function collect(endMin, jMin, only)
	for li, l in final do
		local d = l.B - l.A
		local L = d.Magnitude
		local u = d.Unit
		local n = Vector2.new(-u.Y, u.X)
		local t = endMin + P.GAP / 2
		while t <= L - endMin - P.GAP / 2 do
			local q = l.A + u * t
			local ok = true
			for _, j in junctions do if (j - q).Magnitude < jMin then ok = false break end end
			local fa, fb = fieldAt((q + n * (HW + 2.5)).X, (q + n * (HW + 2.5)).Y), fieldAt((q - n * (HW + 2.5)).X, (q - n * (HW + 2.5)).Y)
			if ok then
				-- (no telegraph pole in the way of a tank turning in off the road)
				for _, pl in poles do
					local r = pl - q
					if math.abs(r:Dot(u)) < 3.5 and r.Magnitude < M + 1 then ok = false break end
				end
			end
			if ok then
				-- (room to drive through: nothing solid - a house, sandbags, a wreck - in a tank's path either side)
				for _, sgn in { -1, 1 } do
					local probe = obb(q + n * (sgn * 7), u, 3.4, 2.6)
					for _, h in hard do
						if h.Kind ~= "Zone" and not h.Only and obbHit(probe, h.O) then ok = false break end
					end
					if not ok then break end
				end
			end
			if ok and fa and fb and fa ~= fb then
				for _, pair in { { fa, fb, 1 }, { fb, fa, -1 } } do
					local f, other = pair[1], pair[2]
					if f ~= "road" and f ~= "lane" and (not only or only[f]) then
						local score = (other == "road" or other == "lane") and 2 or 1
						cands[f] = cands[f] or {}
						table.insert(cands[f], { Leg = li, T = t, Score = score, Side = pair[3], Mid = math.abs(t - L / 2) / L })
					end
				end
			end
			t += 1
		end
	end
	end
	collect(5, 7, nil)
	-- (a small field hemmed in by junctions: try again closer to the corners)
	local short = {}
	for id, n in cellsOf do if n >= 100 and not laneLabel[id] and not cands[id] then short[id] = true end end
	if next(short) then collect(2.2, 4.6, short) end
	-- one opening per field: the best side (a road or lane), near the middle of its hedge, then a little chance
	local gaps = {}
	local nf, nfNo = 0, 0
	local fieldNames = {}
	for f in cands do table.insert(fieldNames, f) end
	table.sort(fieldNames)
	for _, f in fieldNames do
		local list = cands[f]
		nf += 1
		local best = 0
		for _, c in list do best = math.max(best, c.Score) end
		local pool = {}
		for _, c in list do if c.Score == best and c.Mid < 0.3 then table.insert(pool, c) end end
		if #pool == 0 then for _, c in list do if c.Score == best then table.insert(pool, c) end end end
		local frng = Random.new(#f * 31 + nf * 7)
		local tries = 0
		local placed = false
		while #pool > 0 and tries < 20 and not placed do
			tries += 1
			local c = pool[frng:NextInteger(1, #pool)]
			local clash = false
			for _, g in gaps do if g.Leg == c.Leg and math.abs(g.T - c.T) < P.GAP + 6 then clash = true end end
			if not clash then
				local r = frng:NextNumber()
				table.insert(gaps, { Leg = c.Leg, T = c.T, Side = c.Side, Field = f, Style = r < 0.55 and "Plain" or (r < 0.8 and "Gate" or "Torn") })
				placed = true
			end
		end
		if not placed then nfNo += 1 end
	end
	-- fields that no candidate reached (walled in by cuts): listed, so they can be checked by eye
	local noCand, noOpen = 0, {}
	for id, n in cellsOf do if n >= 100 and not laneLabel[id] and not cands[id] then noCand += 1; noOpen[id] = { 1e9, 1e9, -1e9, -1e9 } end end
	for k, id in label do
		local bb = noOpen[id]
		if bb then
			local x, z = cellXZ(k // 10000, k % 10000)
			bb[1] = math.min(bb[1], x); bb[2] = math.min(bb[2], z); bb[3] = math.max(bb[3], x); bb[4] = math.max(bb[4], z)
		end
	end
	table.insert(report, string.format("%d fields, %d openings, %d fields with no possible opening spot, %d not placed", nf + noCand, #gaps, noCand, nfNo))

	-- apply the openings: split each leg round its gaps
	local out = {}
	local gapOut = {}
	for li, l in final do
		local mine = {}
		for _, g in gaps do if g.Leg == li then table.insert(mine, g) end end
		table.sort(mine, function(a, b) return a.T < b.T end)
		local d = l.B - l.A
		local u = d.Unit
		local s, capS = 0, l.CapA
		for _, g in mine do
			local cap = g.Style == "Torn" and "R" or "S"
			table.insert(out, { A = l.A + u * s, B = l.A + u * (g.T - P.GAP / 2), CapA = capS, CapB = cap, Kind = l.Kind, Line = l.Line })
			s = g.T + P.GAP / 2; capS = cap
			local c = l.A + u * g.T
			table.insert(gapOut, { c.X - O.X, c.Y - O.Z, u.X, u.Y, g.Style, g.Side })
		end
		table.insert(out, { A = l.A + u * s, B = l.B, CapA = capS, CapB = l.CapB, Kind = l.Kind, Line = l.Line })
	end
	-- ditches: the field side of a road hedge (sometimes both, sometimes none); either or both on the others
	local legOut = {}
	for i, l in out do
		local d = (l.B - l.A)
		if d.Magnitude >= 2.5 then
			local u = d.Unit
			local n = Vector2.new(-u.Y, u.X)
			local mid = (l.A + l.B) / 2
			local fa = fieldAt((mid + n * (HW + 2.5)).X, (mid + n * (HW + 2.5)).Y)
			local r = rng0:NextNumber()
			local ditch
			if l.Kind == "Road" then
				local fs = (fa and fa ~= "road" and fa ~= "lane") and 1 or -1
				ditch = r < 0.7 and fs or (r < 0.85 and 2 or 0)
			else
				ditch = r < 0.4 and 1 or (r < 0.8 and -1 or (r < 0.9 and 2 or 0))
			end
			-- (the leg builder's local +Z is (-u.Z, u.X): the same as n here)
			table.insert(legOut, { math.round((l.A.X - O.X) * 100) / 100, math.round((l.A.Y - O.Z) * 100) / 100, math.round((l.B.X - O.X) * 100) / 100, math.round((l.B.Y - O.Z) * 100) / 100, l.CapA, l.CapB, ditch, 1000 + i * 37 })
		end
	end
	local laneOut = {}
	for _, ln in lanes do table.insert(laneOut, { ln.A.X - O.X, ln.A.Y - O.Z, ln.B.X - O.X, ln.B.Y - O.Z }) end
	local total = 0
	for _, l in legOut do total += Vector2.new(l[3] - l[1], l[4] - l[2]).Magnitude end
	table.insert(report, string.format("%d legs, %.0f studs of hedgerow, %d openings, %d lanes", #legOut, total, #gapOut, #laneOut))
	return { Legs = legOut, Gaps = gapOut, Lanes = laneOut }, table.concat(report, "\n"), { Rects = rects, Blocks = blocks, NoOpen = noOpen }
end

-- the baked layouts live in ServerStorage.Tools.BocageFields (a data module: [front] = { Legs, Gaps, Lanes })
local function ser(v)
	if type(v) == "number" then return (math.floor(v) == v) and tostring(v) or string.format("%.2f", v) end
	if type(v) == "string" then return '"' .. v .. '"' end
	return tostring(v)
end
function P.Bake(id, layout)
	local report
	if not layout then layout, report = P.Plan(id) end
	local mod = game.ServerStorage.Tools:FindFirstChild("BocageFields")
	local old = {}
	if mod then
		local ok, t = pcall(function() return require(mod:Clone()) end)
		if ok and type(t) == "table" then old = t end
	end
	old[id] = layout
	local L = { "--[[ BocageFields: the baked bocage field networks (ServerStorage.Tools.BocagePlan.Bake; built by Squads.Bocage.Network).",
		"\tLegs  { ax, az, bx, bz, capA, capB, ditch, seed }   X/Z relative to the front's Origin; caps S slope, R torn, F flat, C corner",
		"\tGaps  { x, z, dx, dz, style, fieldSide }   one per field; Lanes { ax, az, bx, bz } sunken-lane floors. Do not edit by hand:",
		"\tre-run BocagePlan.Bake(id) after the roads change. ]]", "return {" }
	local ids = {}
	for k in old do table.insert(ids, k) end
	table.sort(ids)
	for _, k in ids do
		local t = old[k]
		table.insert(L, "\t" .. k .. " = {")
		for _, sec in { "Legs", "Gaps", "Lanes" } do
			table.insert(L, "\t\t" .. sec .. " = {")
			for _, row in t[sec] or {} do
				local parts = {}
				for _, v in row do table.insert(parts, ser(v)) end
				table.insert(L, "\t\t\t{" .. table.concat(parts, ",") .. "},")
			end
			table.insert(L, "\t\t},")
		end
		table.insert(L, "\t},")
	end
	table.insert(L, "}")
	if not mod then mod = Instance.new("ModuleScript"); mod.Name = "BocageFields"; mod.Parent = game.ServerStorage.Tools end
	mod.Source = table.concat(L, "\n")
	return report or "baked"
end

-- the ground under p for the bank builder: terrain or the area's ground parts (y, onPart)
function P.GroundFn(id)
	local A = workspace.Areas[id]
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain, A.Ground }
	return function(p)
		local r = workspace:Raycast(Vector3.new(p.X, 80, p.Z), Vector3.new(0, -140, 0), rp)
		if r then return r.Position.Y, r.Instance ~= workspace.Terrain end
		return 4, true
	end
end

-- remove the old hedgerows (their models, tank walls and no-go boxes) into a backup folder
function P.Clear(id, into)
	local A = workspace.Areas[id]
	local n = 0
	for _, m in A.Buildings:GetChildren() do if m.Name == "Hedgerow" then m.Parent = into; n += 1 end end
	for _, p in A.TankWalls:GetChildren() do if p.Name == "Bocage" then p:Destroy() end end
	for _, p in A.TankNoGo:GetChildren() do if p.Name == "B_Hedgerow" then p:Destroy() end end
	local fg = A.Dressing:FindFirstChild("FieldGaps"); if fg then fg:Destroy() end
	return n
end

-- decor standing where a bank will be (trees, bales, posts, fence rails, craters, scorch, spoil, track marks)
local SOFT = { Pine = true, Oak1 = true, Oak2 = true, Oak3 = true, Shrub = true, Tree = true, Bale = true, Crater = true, Debris = true, Scorch = true, Spoil = true, TrackMark = true, Post = true, Rail = true, Crate = true, Puddle = true }
function P.Displaced(id, layout)
	local A = workspace.Areas[id]
	local O = Defs.Get(id).Origin
	local legs = {}
	for _, l in layout.Legs do
		local a, b = Vector2.new(l[1] + O.X, l[2] + O.Z), Vector2.new(l[3] + O.X, l[4] + O.Z)
		local d = b - a
		if d.Magnitude > 0.1 then table.insert(legs, obb((a + b) / 2, d.Unit, d.Magnitude / 2 + 0.3, P.HW + 0.6)) end
	end
	local hits = {}
	local function test(inst, o)
		for _, lo in legs do if obbHit(lo, o) then table.insert(hits, inst) return end end
	end
	for _, folder in { A.Props, A.Dressing } do
		for _, c in folder:GetChildren() do
			if SOFT[c.Name] then
				if c:IsA("BasePart") then test(c, obbOfPart(c, 0.1))
				elseif c:IsA("Model") then
					-- (a tree by its trunk, anything else by its box)
					local trunk = c:FindFirstChild("Trunk", true)
					if trunk and trunk:IsA("BasePart") then test(c, obb(Vector2.new(trunk.Position.X, trunk.Position.Z), Vector2.new(1, 0), 1, 1))
					else
						local cf, size = c:GetBoundingBox()
						if c.Name == "Tree" or c.Name == "Pine" or c.Name:match("^Oak%d$") then test(c, obb(Vector2.new(cf.X, cf.Z), Vector2.new(1, 0), 1.2, 1.2))
						else test(c, obb(Vector2.new(cf.X, cf.Z), Vector2.new(cf.XVector.X, cf.XVector.Z).Unit, size.X / 2, size.Z / 2)) end
					end
				end
			end
		end
	end
	return hits
end

-- the baked layout of a front (nil: none). Reads the BocageFields module next to this one, so it works from the
-- pipeline's ToolsRun copy as well
function P.Layout(id)
	local mod = script.Parent:FindFirstChild("BocageFields")
	if not mod then return nil end
	local ok, t = pcall(require, mod)
	return ok and type(t) == "table" and t[id] or nil
end
function P.Has(id) return P.Layout(id) ~= nil end

-- the squad map's building list: the old Hedgerow entries out, one per hedge leg in (its bank's footprint, not the
-- standards' crowns), so the map draws the real hedges. Everything else in Squads.Maps[id] is left as it is
function P.MapList(id)
	local mod = game.ReplicatedStorage.Squads.Maps:FindFirstChild(id)
	if not mod then return "no map module" end
	local src = mod.Source
	local i0, i1 = src:find("Buildings = {", 1, true)
	if not i0 then return "no Buildings list" end
	local close = src:find("\n},", i1, true) or src:find("},\n}", i1, true)
	local head, body, tail = src:sub(1, i1), src:sub(i1 + 1, close - 1), src:sub(close)
	local keep, dropped = {}, 0
	for entry in body:gmatch("{[^{}]*}") do
		if entry:find('"Hedgerow"', 1, true) then dropped += 1 else table.insert(keep, "\t" .. entry) end
	end
	local added = 0
	for _, m in workspace.Areas[id].Buildings:GetChildren() do
		if m.Name == "Hedgerow" and m:IsA("Model") then
			local cf = m.WorldPivot
			local len = m:GetAttribute("Length") or 0
			if len <= 0 then local _, s = m:GetBoundingBox(); len = s.X end
			local _, ry = cf:ToOrientation()
			table.insert(keep, string.format('\t{%.1f,%.1f,%.1f,%.1f,%.3f,"Hedgerow"}', cf.X, cf.Z, len, 3.6, ry))
			added += 1
		end
	end
	mod.Source = head .. "\n" .. table.concat(keep, ",\n") .. tail
	return string.format("map list: %d old hedge entries out, %d in", dropped, added)
end

-- build a front's network from its baked layout: the old hedgerows (models, tank walls, no-go boxes, gap dressing)
-- out, the decor standing where a bank goes removed (into opts.Keep if given, else destroyed), the network built,
-- the squad map list refreshed. FrontPipeline phase 4 runs it ("BocageNetwork", after Shrubs)
function P.Build(id, opts)
	opts = opts or {}
	local layout = P.Layout(id)
	if not layout then return "no baked network for " .. id end
	local Bocage = require(game.ReplicatedStorage.Squads.Bocage)
	local A = workspace.Areas[id]
	local O = Defs.Get(id).Origin
	local bin = Instance.new("Folder")
	local n = P.Clear(id, bin)
	bin:Destroy()
	local moved = 0
	for _, inst in P.Displaced(id, layout) do
		if opts.Keep then inst:SetAttribute("From", inst.Parent:GetFullName()); inst.Parent = opts.Keep else inst:Destroy() end
		moved += 1
	end
	local made = Bocage.Network(A, layout, { Origin = O, Ground = P.GroundFn(id) })
	local ml = P.MapList(id)
	return string.format("%d old hedgerows out, %d decor moved off the banks, %d hedge legs built; %s", n, moved, made, ml)
end

return P

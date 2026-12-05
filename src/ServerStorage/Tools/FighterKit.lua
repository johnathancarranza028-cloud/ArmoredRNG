--[[
	FighterKit - builds part-made aircraft for Squads.Aircraft from a spec (nose toward -Z, X along the span,
	Y up, pivot on the Core part). Same kit as StorchBuilder: lofted 8-sided fuselage rings, wings and tail
	surfaces as airfoil strips (leading edge, 30 % thickness line, trailing edge) of thin wedge triangles, so
	the skin is one layer with no parts overlapping. Props spin (Spin / SpinHub, read by SupportClient).
		local FK = require(game.ServerStorage.Tools.FighterKit)
		FK.Install("MiG3")          -- (Edit mode) builds it and puts it in Squads.Aircraft (replaces one there)
	Specs are in metres (real dimensions), scaled by K = 1.55 studs per metre like the other aircraft.
]]
local M = {}
local K = 1.55
local function V(x, y, z) return Vector3.new(x, y, z) * K end
local model
local DARK = Color3.fromRGB(30, 30, 30)

local function P(name, size, cf, col, mat, shape)
	local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col
	p.Material = mat or Enum.Material.SmoothPlastic; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = model
	return p
end
local function W(cf, size, col, mat)
	local w = Instance.new("WedgePart"); w.Name = "Skin"; w.Size = size; w.CFrame = cf; w.Color = col; w.Material = mat or Enum.Material.SmoothPlastic
	w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.Parent = model
	return w
end
-- a flat triangle of two wedges (th thick), laid just inside the surface (inside: a point within the body)
local function tri(a, b, c, col, mat, th, inside, tr)
	th = th or 0.05
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then c, a = a, c
	elseif acd > bcd and acd > abd then a, b = b, a end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab)
	if right.Magnitude < 1e-6 then return end
	right = right.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	if height < 1e-3 then return end
	local centre = (a + b + c) / 3
	local n = right
	if inside and n:Dot(centre - inside) < 0 then n = -n end
	local off = inside and (-n * th / 2) or Vector3.zero
	if typeof(col) == "function" then col = col(centre, n) end
	local l1, l2 = math.abs(ab:Dot(back)), math.abs(ac:Dot(back))
	if l1 > 1e-3 then local w = W(CFrame.fromMatrix((a + b) / 2 + off, right, up, back), Vector3.new(th, height, l1), col, mat); if tr then w.Transparency = tr end end
	if l2 > 1e-3 then local w = W(CFrame.fromMatrix((a + c) / 2 + off, -right, up, -back), Vector3.new(th, height, l2), col, mat); if tr then w.Transparency = tr end end
end
local function quad(a, b, c, d, col, mat, th, inside, tr)
	if typeof(col) == "function" then
		local centre = (a + b + c + d) / 4
		local n = (c - a):Cross(d - b)
		n = n.Magnitude > 1e-6 and n.Unit or Vector3.yAxis
		if inside and n:Dot(centre - inside) < 0 then n = -n end
		col = col(centre, n)
	end
	tri(a, b, c, col, mat, th, inside, tr); tri(a, c, d, col, mat, th, inside, tr)
end
local function rod(name, a, b, d, col, mat)
	local len = (b - a).Magnitude
	return P(name, Vector3.new(len, d, d), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0), col, mat or Enum.Material.Metal, Enum.PartType.Cylinder)
end
-- a flat disc lying on a surface (cf: Y is the outward normal), d metres across
local function disc(name, cf, d, col, lift)
	return P(name, Vector3.new(0.02, d * K, d * K), cf * CFrame.new(0, (lift or 0.01) * K, 0) * CFrame.Angles(0, 0, math.pi / 2), col, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
end

-- ===== the fuselage: 8-point rings (x half-width, from top to bottom), lofted =====
-- st = { z, hw, top, bot [, cx] } in metres; round: 0 = boxy .. 1 = round (how far the corners are cut)
local function ring(st, round)
	local z, hw, top, bot, cx = st[1], st[2], st[3], st[4], st[5] or 0
	local mid = (top + bot) / 2
	local h = (top - bot) / 2
	local k = 0.42 + 0.29 * (round or 1)      -- (0.71 = a true octagon round a circle)
	return {
		V(cx - hw * (1 - k), top, z), V(cx + hw * (1 - k), top, z), V(cx + hw, mid + h * (1 - k), z), V(cx + hw, mid - h * (1 - k), z),
		V(cx + hw * (1 - k), bot, z), V(cx - hw * (1 - k), bot, z), V(cx - hw, mid - h * (1 - k), z), V(cx - hw, mid + h * (1 - k), z),
	}
end
local function loft(stations, col, round, skip)
	local rings = {}
	for i, st in stations do rings[i] = ring(st, round) end
	for i = 1, #rings - 1 do
		local A, B = rings[i], rings[i + 1]
		local mid = Vector3.zero
		for _, p in A do mid += p end
		for _, p in B do mid += p end
		mid /= 16
		for j = 1, 8 do
			if not (skip and skip(i, j)) then
				local j2 = j % 8 + 1
				quad(A[j], A[j2], B[j2], B[j], col, nil, 0.05 * K, mid)
			end
		end
	end
	return rings
end
-- close a ring to a point (a nose or tail cone)
local function cap(r, tip, col, inside)
	for j = 1, 8 do tri(r[j], r[j % 8 + 1], tip, col, nil, 0.04 * K, inside) end
end

-- ===== a lifting surface: wing, tailplane or fin =====
-- o = { root = Vector3 (m, leading edge at the root), span = m, rc, tc = chords, sweep = m the LE moves back by
-- the tip, dih = deg, t = thickness / chord, side = +-1, segs, col = fn, vertical = true for a fin,
-- from = m along the span to start (a wing outboard of a nacelle) }
local function surface(o)
	local side = o.side or 1
	local dih = math.rad(o.dih or 0)
	local spanDir, thick
	if o.vertical then spanDir, thick = Vector3.new(0, 1, 0), Vector3.new(1, 0, 0)
	else spanDir = Vector3.new(side * math.cos(dih), math.sin(dih), 0); thick = Vector3.new(-side * math.sin(dih), math.cos(dih), 0) end
	local t = o.t or 0.12
	local segs = o.segs or 2
	local st = {}
	for i = 0, segs do
		local u = i / segs
		local s = (o.from or 0) + (o.span - (o.from or 0)) * u
		local f = s / o.span
		local c = o.rc + (o.tc - o.rc) * f
		local le = o.root + spanDir * s + Vector3.new(0, 0, (o.sweep or 0) * f)
		local tt = t * c * (o.tipT and (1 - f * (1 - o.tipT)) or 1)
		st[i] = {
			LE = le * K,
			T = (le + Vector3.new(0, 0, 0.3 * c) + thick * tt * 0.62) * K,
			B = (le + Vector3.new(0, 0, 0.3 * c) - thick * tt * 0.38) * K,
			TE = (le + Vector3.new(0, 0, c)) * K,
		}
	end
	for i = 0, segs - 1 do
		local a, b = st[i], st[i + 1]
		local inside = (a.LE + a.TE + b.LE + b.TE) / 4 + (a.T - a.B) * 0.05
		quad(a.LE, b.LE, b.T, a.T, o.col, nil, 0.035 * K, inside)
		quad(a.T, b.T, b.TE, a.TE, o.col, nil, 0.035 * K, inside)
		quad(a.LE, a.B, b.B, b.LE, o.col, nil, 0.035 * K, inside)
		quad(a.B, a.TE, b.TE, b.B, o.col, nil, 0.035 * K, inside)
	end
	-- the tip, closed
	local e = st[segs]
	local inside = (e.LE + e.TE) / 2 - spanDir * 0.05
	tri(e.LE, e.T, e.TE, o.col, nil, 0.03 * K, inside)
	tri(e.LE, e.B, e.TE, o.col, nil, 0.03 * K, inside)
	return st
end

-- ===== the propeller: spinner, blades (they spin), the blur disc =====
local function prop(hub, o)
	local d = o.dia or 3
	local spinCol = o.spinner or DARK
	local sp = P("Spinner", V(o.sp or 0.45, o.sp or 0.45, (o.sp or 0.45) * 1.6), CFrame.new(hub - V(0, 0, (o.sp or 0.45) * 0.35)), spinCol)
	Instance.new("SpecialMesh", sp).MeshType = Enum.MeshType.Sphere
	local n = o.blades or 3
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2
		local dir = Vector3.new(math.cos(a), math.sin(a), 0)
		local mid = hub + dir * (d * 0.27 * K)
		local b = P("Blade", Vector3.new(0.05 * K, d * 0.42 * K, 0.2 * K), CFrame.fromMatrix(mid, dir:Cross(Vector3.zAxis), dir) * CFrame.Angles(0, math.rad(22), 0), o.blade or Color3.fromRGB(34, 34, 34), Enum.Material.Metal)
		b:SetAttribute("Spin", true)
		b:SetAttribute("SpinHub", b.CFrame:PointToObjectSpace(hub))
	end
	local blur = P("PropBlur", Vector3.new(0.02, d * K, d * K), CFrame.new(hub + V(0, 0, 0.05)) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(60, 60, 58), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	blur.Transparency = 0.88
end

-- ===== national markings =====
local RED_STAR = Color3.fromRGB(196, 32, 30)
-- a five-pointed star lying on a surface: a disc for the centre, a wedge triangle for each point
-- (upW: the world direction its top point faces - forward on a wing, up on the fuselage and fin)
local function star(cf, r, col, upW)
	col = col or RED_STAR
	local ri = r * 0.382
	disc("Marking", cf, ri * 2 * 0.9, col, 0.012)
	local n = cf.UpVector
	local u = (upW or Vector3.yAxis) - n * (upW or Vector3.yAxis):Dot(n)
	u = u.Magnitude > 1e-3 and u.Unit or cf.LookVector
	local v = u:Cross(n)
	local o = cf.Position + n * 0.014 * K
	local function at(rad, ang) return o + (u * math.cos(ang) + v * math.sin(ang)) * rad * K end
	for k = 0, 4 do
		local ao = k * math.pi * 2 / 5
		tri(at(ri * 0.98, ao - math.pi / 5), at(r, ao), at(ri * 0.98, ao + math.pi / 5), col, nil, 0.01, o - n)
	end
end
local function roundel(cf, d, rings)
	-- rings: { {colour, fraction of d}, ... } from the outside in, each lifted a little over the last
	for i, r in rings do disc("Marking", cf, d * r[2], r[1], 0.01 + i * 0.008) end
end

-- a canopy over the open top of the fuselage between rings A and B: the top three panels raised by h (m)
-- at each fraction in fracs, glazed, with a frame round each raised hoop
local GLASS = Color3.fromRGB(70, 88, 100)
local function canopy(A, B, h, fracs)
	local chain = { A }
	for _, f in fracs or { 0.45 } do
		local r = {}
		for j = 1, 8 do r[j] = A[j]:Lerp(B[j], f) + Vector3.new(0, ((j == 1 or j == 2) and h or ((j == 3 or j == 8) and h * 0.45 or 0)) * K, 0) end
		table.insert(chain, r)
	end
	table.insert(chain, B)
	local inside = (A[1] + A[5] + B[1] + B[5]) / 4
	for i = 1, #chain - 1 do
		local a, b = chain[i], chain[i + 1]
		for _, j in { 8, 1, 2 } do
			local j2 = j % 8 + 1
			quad(a[j], a[j2], b[j2], b[j], GLASS, Enum.Material.Glass, 0.02 * K, inside, 0.45)
		end
	end
	for i = 2, #chain - 1 do
		local r = chain[i]
		rod("Frame", r[8], r[1], 0.03 * K, DARK); rod("Frame", r[1], r[2], 0.03 * K, DARK); rod("Frame", r[2], r[3], 0.03 * K, DARK)
	end
end
-- the camouflage: a two-tone disruptive pattern on top (soft blotches from a fixed noise), one colour below
local function camoFn(top1, top2, under, scale, extra, thresh)
	scale = scale or 2.2
	thresh = thresh or 0.35
	return function(c, n)
		if extra then local e = extra(c, n); if e then return e end end
		if n and n.Y < -0.3 then return under end
		if not top2 then return top1 end
		local x, z = c.X / K / scale, c.Z / K / scale
		local v = math.sin(x * 1.7 + z * 0.9) + math.sin(z * 1.9 - x * 0.6 + 1.3) + 0.6 * math.sin(x * 3.1 + z * 2.7)
		return v > thresh and top2 or top1
	end
end

-- surfaces on the model at build time: raycast onto a part (it is in workspace, CanQuery on, while we look)
local function onto(from, dir)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { model }
	local h = workspace:Raycast(from * K, dir * K, rp)
	if not h then return nil end
	local up = h.Normal
	local fwd = Vector3.zAxis - up * Vector3.zAxis:Dot(up)
	if fwd.Magnitude < 1e-3 then fwd = Vector3.xAxis end
	-- (Y is the surface normal, Z along the surface toward the tail)
	return CFrame.lookAt(h.Position, h.Position + fwd, up)
end

local SPECS = {}

-- ======================================================================================================
-- MiG-3 (1941): AM-35A V-12, the PVO's high-altitude interceptor over Moscow and Leningrad.
-- 8.25 m long, 10.2 m span, wing 17.44 m2. Green / black over light blue (AMT-4 / AMT-6 / AMT-7), red stars.
-- ======================================================================================================
SPECS.MiG3 = function()
	local G, B, U = Color3.fromRGB(70, 86, 50), Color3.fromRGB(38, 42, 34), Color3.fromRGB(128, 158, 172)
	local camo = camoFn(G, B, U, 1.6, nil, 0.75)
	-- the long nose of the AM-35, the cockpit well aft, the slim tail
	local st = {
		{ -4.05, 0.33, 0.36, -0.36 }, { -3.6, 0.43, 0.48, -0.5 }, { -2.6, 0.48, 0.52, -0.62 }, { -1.3, 0.5, 0.56, -0.7 },
		{ -0.2, 0.5, 0.62, -0.72 }, { 0.6, 0.47, 0.62, -0.66 }, { 1.8, 0.36, 0.5, -0.5 }, { 3.2, 0.22, 0.38, -0.28 }, { 4.15, 0.08, 0.32, -0.04 },
	}
	-- (the canopy sits between z -0.2 and 0.6: no top skin there)
	local rings = loft(st, camo, 0.9, function(i, j) return (i == 5) and (j == 1 or j == 2 or j == 8) end)
	cap(rings[#rings], V(0, 0.16, 4.3), camo, V(0, 0.1, 3.9))
	prop(V(0, 0, -4.25), { dia = 3.0, sp = 0.5, spinner = G })
	-- the canopy: windscreen, sliding hood, fixed rear glazing
	canopy(rings[5], rings[6], 0.36, { 0.3, 0.7 })
	P("Head", V(0.25, 0.28, 0.28), CFrame.new(V(0, 0.72, 0.3)), Color3.fromRGB(70, 52, 36), Enum.Material.Leather, Enum.PartType.Ball)
	P("Cockpit", V(0.7, 0.05, 1.0), CFrame.new(V(0, 0.36, 0.25)), DARK)
	-- the wing: flat centre section, 6 deg dihedral outer panels
	for _, s in { -1, 1 } do
		surface({ root = Vector3.new(s * 0.5, -0.42, -1.25), span = 1.4, rc = 2.35, tc = 2.2, sweep = 0.05, side = s, segs = 1, t = 0.14, col = camo, from = 0 })
		surface({ root = Vector3.new(s * 1.9, -0.42, -1.2), span = 3.2, rc = 2.2, tc = 1.05, sweep = 0.45, dih = 6, side = s, segs = 2, t = 0.12, tipT = 0.6, col = camo })
		-- the tailplane
		surface({ root = Vector3.new(s * 0.22, 0.02, 3.05), span = 1.55, rc = 1.05, tc = 0.55, sweep = 0.3, side = s, segs = 1, t = 0.08, col = camo })
		-- exhaust stubs along the cowling, six a side
		for k = 0, 5 do
			local a = V(s * 0.47, 0.1, -3.35 + k * 0.28)
			rod("Exhaust", a, a + V(s * 0.08, -0.04, 0.06), 0.07 * K, Color3.fromRGB(56, 44, 36))
		end
	end
	surface({ root = Vector3.new(0, 0.32, 3.2), span = 1.15, rc = 1.15, tc = 0.55, sweep = 0.45, vertical = true, segs = 2, t = 0.08, col = camo })
	-- the belly radiator bath under the cockpit
	quad(V(-0.3, -0.72, -0.4), V(0.3, -0.72, -0.4), V(0.3, -0.98, 0.3), V(-0.3, -0.98, 0.3), U, nil, 0.04 * K, V(0, -0.7, 0.3))
	P("RadiatorFace", V(0.6, 0.24, 0.04), CFrame.new(V(0, -0.86, -0.38)), DARK)
	return {
		markings = function()
			for _, s in { -1, 1 } do
				local c = onto(Vector3.new(s * 1.2, 0, 2.1), Vector3.new(-s * 2, 0, 0)); if c then star(c, 0.36, nil, Vector3.yAxis) end
				local u = onto(Vector3.new(s * 3.6, -3, -0.2), Vector3.new(0, 4, 0)); if u then star(u, 0.42, nil, -Vector3.zAxis) end
				local w = onto(Vector3.new(s * 3.6, 3, -0.2), Vector3.new(0, -4, 0)); if w then star(w, 0.42, nil, -Vector3.zAxis) end
				local f = onto(Vector3.new(s * 1, 0.85, 3.85), Vector3.new(-s * 2, 0, 0)); if f then star(f, 0.24, nil, Vector3.yAxis) end
			end
		end,
	}
end

-- ======================================================================================================
-- Pe-3 (1941): the Pe-2 dive bomber turned long-range fighter - two M-105R V-12s, a solid gun nose, twin fins.
-- 12.66 m long, 17.16 m span. Green / black over light blue, red stars. (95th IAP defended Moscow in 1941.)
-- ======================================================================================================
SPECS.Pe3 = function()
	local G, B, U = Color3.fromRGB(70, 86, 50), Color3.fromRGB(38, 42, 34), Color3.fromRGB(128, 158, 172)
	local camo = camoFn(G, B, U, 2.4, nil, 0.75)
	local st = {
		{ -4.6, 0.3, 0.2, -0.3 }, { -4.1, 0.5, 0.42, -0.62 }, { -3.0, 0.62, 0.6, -0.8 }, { -1.6, 0.66, 0.66, -0.82 },
		{ -0.2, 0.62, 0.7, -0.78 }, { 1.3, 0.55, 0.62, -0.62 }, { 3.5, 0.36, 0.46, -0.36 }, { 6.0, 0.16, 0.28, -0.08 }, { 7.7, 0.08, 0.22, 0.04 },
	}
	local rings = loft(st, camo, 0.9, function(i, j) return (i == 3 or i == 4) and (j == 1 or j == 2 or j == 8) end)
	cap(rings[1], V(0, -0.05, -4.75), camo, V(0, 0, -4.3))
	cap(rings[#rings], V(0, 0.14, 7.8), camo, V(0, 0.12, 7.5))
	canopy(rings[3], rings[5], 0.42, { 0.2, 0.55, 0.85 })
	for _, z in { -1.7, -0.9 } do P("Head", V(0.25, 0.28, 0.28), CFrame.new(V(0, 0.82, z)), Color3.fromRGB(70, 52, 36), Enum.Material.Leather, Enum.PartType.Ball) end
	P("Cockpit", V(0.9, 0.05, 2.2), CFrame.new(V(0, 0.4, -1.4)), DARK)
	-- the wing: centre section through the nacelles, outer panels with dihedral
	for _, s in { -1, 1 } do
		surface({ root = Vector3.new(s * 0.62, -0.5, -1.5), span = 2.9, rc = 3.3, tc = 3.1, sweep = 0.1, dih = 2, side = s, segs = 2, t = 0.15, col = camo })
		surface({ root = Vector3.new(s * 3.5, -0.4, -1.4), span = 5.0, rc = 3.0, tc = 1.35, sweep = 0.55, dih = 7, side = s, segs = 2, t = 0.12, tipT = 0.6, col = camo })
		-- the nacelle: the M-105 V-12 with its long cowling, the radiators in the wing either side of it
		local x = s * 2.3
		local nst = { { -3.1, 0.3, 0.12, -0.38, x }, { -2.6, 0.48, 0.3, -0.62, x }, { -1.4, 0.5, 0.32, -0.75, x }, { 0.5, 0.42, 0.22, -0.7, x }, { 1.9, 0.18, 0.02, -0.4, x } }
		local nr = loft(nst, camo, 0.8)
		cap(nr[#nr], V(x, -0.2, 2.2), camo, V(x, -0.2, 1.8))
		prop(V(x, -0.12, -3.25), { dia = 3.0, sp = 0.45, spinner = G })
		for k = 0, 5 do local a = V(x + s * 0.48, -0.05, -2.4 + k * 0.26); rod("Exhaust", a, a + V(s * 0.08, -0.04, 0.06), 0.07 * K, Color3.fromRGB(56, 44, 36)) end
		P("Radiator", V(0.6, 0.1, 0.06), CFrame.new(V(x - s * 0.8, -0.46, -1.52)), DARK)
		P("Radiator", V(0.6, 0.1, 0.06), CFrame.new(V(x + s * 0.8, -0.44, -1.52)), DARK)
		-- the tailplane, its fin and rudder on each tip (endplate fins)
		surface({ root = Vector3.new(s * 0.15, 0.2, 5.75), span = 2.65, rc = 1.5, tc = 1.1, sweep = 0.25, dih = 6, side = s, segs = 2, t = 0.08, col = camo })
		local tipX = s * 2.75
		surface({ root = Vector3.new(tipX, 0.0, 5.75), span = 1.05, rc = 1.3, tc = 0.85, sweep = 0.2, vertical = true, segs = 1, t = 0.07, col = camo })
		surface({ root = Vector3.new(tipX, 0.48, 5.7), span = -0.85, rc = 1.3, tc = 0.85, sweep = 0.15, vertical = true, segs = 1, t = 0.07, col = camo })
	end
	-- the nose guns: the UBS and ShKAS muzzles
	rod("Gun", V(-0.12, 0.05, -4.6), V(-0.12, 0.05, -5.0), 0.05 * K, DARK)
	rod("Gun", V(0.12, 0.05, -4.6), V(0.12, 0.05, -5.0), 0.05 * K, DARK)
	return {
		markings = function()
			for _, s in { -1, 1 } do
				local c = onto(Vector3.new(s * 1.5, 0.1, 3.3), Vector3.new(-s * 2, 0, 0)); if c then star(c, 0.42, nil, Vector3.yAxis) end
				local u = onto(Vector3.new(s * 6.0, -3, -0.05), Vector3.new(0, 4, 0)); if u then star(u, 0.55, nil, -Vector3.zAxis) end
				local f = onto(Vector3.new(s * 4, 0.55, 6.3), Vector3.new(-s * 1.5, 0, 0)); if f then star(f, 0.3, nil, Vector3.yAxis) end
			end
		end,
	}
end

-- ======================================================================================================
-- Bristol Beaufighter Mk IC (desert, 1941-42): two 14-cylinder Hercules radials hung far out in front of a
-- short nose; four 20 mm Hispanos in the belly and six .303s in the wings. 12.6 m long, 17.63 m span.
-- Dark Earth / Middle Stone over Azure, type B roundels on top, C1 on the fuselage, a fin flash.
-- ======================================================================================================
SPECS.Beaufighter = function()
	local DE, MS, AZ = Color3.fromRGB(104, 80, 54), Color3.fromRGB(176, 146, 96), Color3.fromRGB(102, 142, 182)
	local camo = camoFn(MS, DE, AZ, 2.6)
	local st = {
		{ -3.45, 0.42, 0.38, -0.55 }, { -3.15, 0.62, 0.62, -0.82 }, { -2.2, 0.7, 0.78, -0.92 }, { -0.8, 0.7, 0.82, -0.92 },
		{ 1.0, 0.64, 0.78, -0.84 }, { 3.0, 0.48, 0.62, -0.6 }, { 5.6, 0.26, 0.42, -0.24 }, { 7.6, 0.1, 0.3, 0.02 },
	}
	local rings = loft(st, camo, 0.85, function(i, j) return (i == 2) and (j == 1 or j == 2 or j == 8) end)
	cap(rings[1], V(0, -0.08, -3.6), camo, V(0, -0.1, -3.2))
	cap(rings[#rings], V(0, 0.16, 7.75), camo, V(0, 0.16, 7.4))
	canopy(rings[2], rings[3], 0.4, { 0.25, 0.7 })
	P("Head", V(0.25, 0.28, 0.28), CFrame.new(V(0, 0.88, -2.5)), Color3.fromRGB(70, 52, 36), Enum.Material.Leather, Enum.PartType.Ball)
	P("Cockpit", V(0.9, 0.05, 1.2), CFrame.new(V(0, 0.4, -2.5)), DARK)
	-- the observer's perspex dome aft of the wing
	local dome = P("ObserverDome", V(0.7, 0.36, 1.0), CFrame.new(V(0, 0.86, 2.0)), GLASS, Enum.Material.Glass)
	dome.Transparency = 0.45; Instance.new("SpecialMesh", dome).MeshType = Enum.MeshType.Sphere
	for _, s in { -1, 1 } do
		surface({ root = Vector3.new(s * 0.7, -0.45, -1.7), span = 2.8, rc = 3.5, tc = 3.25, sweep = 0.1, dih = 2, side = s, segs = 2, t = 0.16, col = camo })
		surface({ root = Vector3.new(s * 3.5, -0.35, -1.6), span = 5.3, rc = 3.25, tc = 1.55, sweep = 0.6, dih = 6, side = s, segs = 2, t = 0.12, tipT = 0.6, col = camo })
		-- the Hercules nacelle: a big round cowling right out in front
		local x = s * 2.4
		local nst = { { -3.9, 0.62, 0.42, -0.82, x }, { -3.75, 0.76, 0.56, -0.96, x }, { -2.6, 0.76, 0.56, -0.96, x }, { -1.6, 0.66, 0.42, -0.9, x }, { 0.6, 0.5, 0.24, -0.82, x }, { 2.4, 0.22, 0.0, -0.5, x } }
		local nr = loft(nst, camo, 1)
		cap(nr[#nr], V(x, -0.25, 2.7), camo, V(x, -0.25, 2.3))
		-- the engine face behind the cowling ring
		P("EngineFace", Vector3.new(0.04, 1.3 * K, 1.3 * K), CFrame.new(V(x, -0.2, -3.85)) * CFrame.Angles(0, math.pi / 2, 0), DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
		prop(V(x, -0.2, -4.05), { dia = 3.9, sp = 0.5, spinner = DARK })
		-- the tailplane (flat on the Mk IC)
		surface({ root = Vector3.new(s * 0.15, 0.25, 5.6), span = 2.85, rc = 1.65, tc = 1.0, sweep = 0.35, side = s, segs = 2, t = 0.09, col = camo })
		-- the six .303s in the wings, the cannon muzzles under the nose
		for k = 0, 2 do rod("Gun", V(x + s * (1.6 + k * 0.35), -0.42, -1.75), V(x + s * (1.6 + k * 0.35), -0.42, -2.0), 0.04 * K, DARK) end
		for k = 0, 1 do rod("Cannon", V(s * (0.2 + k * 0.25), -0.92, -1.4), V(s * (0.2 + k * 0.25), -0.92, -1.9), 0.08 * K, DARK) end
	end
	surface({ root = Vector3.new(0, 0.5, 5.4), span = 1.55, rc = 2.1, tc = 0.95, sweep = 0.95, vertical = true, segs = 2, t = 0.08, col = camo })
	return {
		markings = function()
			local BL, RD, WH, YL = Color3.fromRGB(32, 50, 110), Color3.fromRGB(170, 34, 34), Color3.fromRGB(230, 230, 226), Color3.fromRGB(220, 182, 40)
			for _, s in { -1, 1 } do
				local w = onto(Vector3.new(s * 6.2, 3, -0.1), Vector3.new(0, -4, 0)); if w then roundel(w, 1.5, { { BL, 1 }, { RD, 0.4 } }) end
				local u = onto(Vector3.new(s * 6.2, -3, -0.1), Vector3.new(0, 4, 0)); if u then roundel(u, 1.3, { { YL, 1 }, { BL, 0.86 }, { WH, 0.6 }, { RD, 0.3 } }) end
				local c = onto(Vector3.new(s * 1.6, -0.05, 3.6), Vector3.new(-s * 2, 0, 0)); if c then roundel(c, 0.95, { { YL, 1 }, { BL, 0.86 }, { WH, 0.6 }, { RD, 0.3 } }) end
				-- the fin flash: red, white, blue from the front
				local f = onto(Vector3.new(s * 1, 1.0, 6.0), Vector3.new(-s * 2, 0, 0))
				if f then
					for k, col in { RD, WH, BL } do
						P("Marking", Vector3.new(0.18 * K, 0.02, 0.5 * K), f * CFrame.new(0, 0.012 * K, (0.18 - (k - 1) * 0.18) * K) * CFrame.Angles(0, math.pi / 2, 0), col)
					end
				end
			end
		end,
	}
end

-- ======================================================================================================
-- Potez 631 C3 (1940): the Armee de l'Air's twin-engined three-seat fighter - two Gnome-Rhone 14M radials,
-- a long greenhouse canopy, twin fins. 11.07 m long, 16 m span. Khaki / brown / blue-grey over light grey,
-- cocardes, rudder stripes.
-- ======================================================================================================
SPECS.Potez63 = function()
	local KH, BR, BG, LG = Color3.fromRGB(98, 94, 60), Color3.fromRGB(78, 58, 42), Color3.fromRGB(86, 96, 106), Color3.fromRGB(168, 176, 180)
	local base = camoFn(KH, BR, LG, 2.0)
	local camo = function(c, n)
		if n and n.Y < -0.3 then return LG end
		local x, z = c.X / K / 2.6, c.Z / K / 2.6
		if math.sin(x * 1.3 - z * 1.1 + 2) > 0.55 then return BG end
		return base(c, n)
	end
	local st = {
		{ -4.4, 0.25, 0.2, -0.3 }, { -4.0, 0.46, 0.4, -0.55 }, { -3.0, 0.56, 0.52, -0.7 }, { -1.5, 0.58, 0.56, -0.72 },
		{ 0.5, 0.55, 0.56, -0.66 }, { 2.0, 0.45, 0.48, -0.5 }, { 4.2, 0.26, 0.32, -0.2 }, { 6.6, 0.08, 0.2, 0.04 },
	}
	local rings = loft(st, camo, 0.9, function(i, j) return (i >= 3 and i <= 5) and (j == 1 or j == 2 or j == 8) end)
	cap(rings[1], V(0, -0.05, -4.55), camo, V(0, -0.05, -4.2))
	cap(rings[#rings], V(0, 0.12, 6.7), camo, V(0, 0.12, 6.4))
	-- the long greenhouse: pilot, radio operator, rear gunner under one framed canopy
	canopy(rings[3], rings[6], 0.4, { 0.08, 0.35, 0.65, 0.92 })
	for _, z in { -2.1, -0.6, 1.0 } do P("Head", V(0.25, 0.28, 0.28), CFrame.new(V(0, 0.72, z)), Color3.fromRGB(70, 52, 36), Enum.Material.Leather, Enum.PartType.Ball) end
	P("Cockpit", V(0.8, 0.05, 4.2), CFrame.new(V(0, 0.36, -0.4)), DARK)
	for _, s in { -1, 1 } do
		surface({ root = Vector3.new(s * 0.56, -0.5, -1.5), span = 2.6, rc = 2.9, tc = 2.7, sweep = 0.1, dih = 3, side = s, segs = 2, t = 0.15, col = camo })
		surface({ root = Vector3.new(s * 3.15, -0.37, -1.4), span = 4.85, rc = 2.7, tc = 1.2, sweep = 0.5, dih = 6, side = s, segs = 2, t = 0.12, tipT = 0.6, col = camo })
		local x = s * 2.1
		local nst = { { -3.2, 0.42, 0.18, -0.66, x }, { -3.05, 0.52, 0.3, -0.76, x }, { -2.2, 0.52, 0.3, -0.76, x }, { -1.0, 0.44, 0.2, -0.72, x }, { 0.8, 0.3, 0.06, -0.62, x }, { 1.9, 0.12, -0.12, -0.42, x } }
		local nr = loft(nst, camo, 1)
		cap(nr[#nr], V(x, -0.27, 2.1), camo, V(x, -0.27, 1.8))
		P("EngineFace", Vector3.new(0.04, 0.95 * K, 0.95 * K), CFrame.new(V(x, -0.23, -3.15)) * CFrame.Angles(0, math.pi / 2, 0), DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
		prop(V(x, -0.23, -3.35), { dia = 2.9, sp = 0.4, spinner = DARK })
		surface({ root = Vector3.new(s * 0.12, 0.12, 5.1), span = 2.45, rc = 1.35, tc = 1.0, sweep = 0.2, side = s, segs = 2, t = 0.08, col = camo })
		local tipX = s * 2.5
		surface({ root = Vector3.new(tipX, 0.0, 5.0), span = 0.95, rc = 1.35, tc = 0.85, sweep = 0.25, vertical = true, segs = 1, t = 0.07, col = camo })
		surface({ root = Vector3.new(tipX, 0.36, 5.0), span = -0.6, rc = 1.35, tc = 0.95, sweep = 0.1, vertical = true, segs = 1, t = 0.07, col = camo })
		-- the two 20 mm HS 404s in the gondola under the nose
		rod("Cannon", V(s * 0.18, -0.75, -2.2), V(s * 0.18, -0.75, -2.8), 0.08 * K, DARK)
	end
	return {
		markings = function()
			local BL, WH, RD = Color3.fromRGB(30, 54, 120), Color3.fromRGB(232, 232, 228), Color3.fromRGB(178, 36, 36)
			for _, s in { -1, 1 } do
				local w = onto(Vector3.new(s * 6.0, 3, -0.2), Vector3.new(0, -4, 0)); if w then roundel(w, 1.15, { { BL, 1 }, { WH, 0.66 }, { RD, 0.33 } }) end
				local u = onto(Vector3.new(s * 6.0, -3, -0.2), Vector3.new(0, 4, 0)); if u then roundel(u, 1.15, { { BL, 1 }, { WH, 0.66 }, { RD, 0.33 } }) end
				local c = onto(Vector3.new(s * 1.4, 0.05, 3.2), Vector3.new(-s * 2, 0, 0)); if c then roundel(c, 0.6, { { BL, 1 }, { WH, 0.66 }, { RD, 0.33 } }) end
				-- the rudder stripes on the outside of each fin: blue, white, red from the front
				local f = onto(Vector3.new(s * 3.6, 0.15, 5.75), Vector3.new(-s * 1.6, 0, 0))
				if f then for k, col in { BL, WH, RD } do P("Marking", Vector3.new(0.22 * K, 0.02, 0.8 * K), f * CFrame.new(0, 0.012 * K, (0.22 - (k - 1) * 0.22) * K) * CFrame.Angles(0, math.pi / 2, 0), col) end end
			end
		end,
	}
end

-- ======================================================================================================
-- Nakajima Ki-44-II Shoki (1943-45): the Army's interceptor - a big Ha-109 radial on a short fuselage and small
-- wings; the 70th and 47th Sentai flew it against the B-29s over Tokyo. 8.84 m long, 9.45 m span.
-- Dark green over grey, yellow leading-edge ID strips, hinomaru (white-bordered on the fuselage).
-- ======================================================================================================
SPECS.Ki44 = function()
	local G, U, Y = Color3.fromRGB(62, 72, 44), Color3.fromRGB(168, 168, 158), Color3.fromRGB(214, 160, 40)
	local camo = camoFn(G, nil, U, 2, function(c, n)
		-- the yellow-orange ID strip on the inner leading edges
		local x, z, y = c.X / K, c.Z / K, c.Y / K
		if math.abs(x) > 0.7 and math.abs(x) < 2.6 and z < -0.85 and y < -0.15 and y > -0.75 then return Y end
	end)
	local st = {
		{ -3.55, 0.56, 0.5, -0.62 }, { -3.4, 0.66, 0.62, -0.74 }, { -2.4, 0.66, 0.64, -0.76 }, { -1.3, 0.56, 0.58, -0.72 },
		{ -0.3, 0.48, 0.58, -0.66 }, { 0.7, 0.42, 0.56, -0.56 }, { 2.4, 0.28, 0.42, -0.34 }, { 4.6, 0.1, 0.32, 0.0 },
	}
	local rings = loft(st, camo, 1, function(i, j) return (i == 5) and (j == 1 or j == 2 or j == 8) end)
	cap(rings[#rings], V(0, 0.16, 4.75), camo, V(0, 0.16, 4.4))
	P("EngineFace", Vector3.new(0.04, 1.1 * K, 1.1 * K), CFrame.new(V(0, -0.06, -3.5)) * CFrame.Angles(0, math.pi / 2, 0), DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
	prop(V(0, -0.06, -3.75), { dia = 3.05, sp = 0.48, spinner = Color3.fromRGB(110, 84, 52), blade = Color3.fromRGB(110, 84, 52) })
	canopy(rings[5], rings[6], 0.4, { 0.3, 0.75 })
	P("Head", V(0.25, 0.28, 0.28), CFrame.new(V(0, 0.74, 0.25)), Color3.fromRGB(70, 52, 36), Enum.Material.Leather, Enum.PartType.Ball)
	P("Cockpit", V(0.7, 0.05, 1.0), CFrame.new(V(0, 0.34, 0.2)), DARK)
	for _, s in { -1, 1 } do
		surface({ root = Vector3.new(s * 0.5, -0.5, -1.1), span = 4.22, rc = 2.15, tc = 1.0, sweep = 0.4, dih = 6, side = s, segs = 3, t = 0.14, tipT = 0.6, col = camo })
		surface({ root = Vector3.new(s * 0.2, 0.08, 3.4), span = 1.55, rc = 1.0, tc = 0.55, sweep = 0.25, side = s, segs = 1, t = 0.08, col = camo })
		for k = 0, 3 do local a = V(s * 0.55, -0.35 + k * 0.15, -2.6); rod("Exhaust", a, a + V(s * 0.06, -0.02, 0.18), 0.08 * K, Color3.fromRGB(56, 44, 36)) end
	end
	surface({ root = Vector3.new(0, 0.32, 3.45), span = 1.05, rc = 1.25, tc = 0.6, sweep = 0.6, vertical = true, segs = 2, t = 0.08, col = camo })
	return {
		markings = function()
			local RD, WH = Color3.fromRGB(176, 26, 30), Color3.fromRGB(236, 234, 226)
			for _, s in { -1, 1 } do
				local w = onto(Vector3.new(s * 3.2, 3, -0.15), Vector3.new(0, -4, 0)); if w then roundel(w, 0.95, { { RD, 1 } }) end
				local u = onto(Vector3.new(s * 3.2, -3, -0.15), Vector3.new(0, 4, 0)); if u then roundel(u, 0.95, { { RD, 1 } }) end
				local c = onto(Vector3.new(s * 1.2, -0.05, 2.0), Vector3.new(-s * 2, 0, 0)); if c then roundel(c, 0.72, { { WH, 1 }, { RD, 0.78 } }) end
			end
		end,
	}
end

-- the hundreds of skin triangles merged into one union per colour and region (left wing, right wing, tail,
-- the rest), so a plane is a couple of dozen parts to move each frame, not a thousand. The regions are named
-- LWing_ / RWing_ / Tail_ so SupportClient's regionParts can still tear a wing or the tail off whole.
local function merge()
	local GS = game:GetService("GeometryService")
	local prevParent = model.Parent
	model.Parent = workspace
	local _, size = model:GetBoundingBox()
	local span, len = size.X, size.Z
	local groups = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Core" and not d:GetAttribute("Spin") and d.Name ~= "PropBlur" then
			local l = d.Position
			local region = (l.Z > len * 0.3 and "Tail") or (l.X < -span * 0.18 and "LWing") or (l.X > span * 0.18 and "RWing") or "Body"
			local key = region .. "|" .. d.Color:ToHex() .. d.Material.Name .. string.format("%.2f", d.Transparency)
			groups[key] = groups[key] or { Region = region }
			table.insert(groups[key], d)
		end
	end
	for _, list in groups do
		local name = list.Region == "Body" and "Skin" or (list.Region .. "_Skin")
		if #list >= 2 then
			local ok, res = pcall(function()
				return GS:UnionAsync(list[1], { table.unpack(list, 2) }, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic, SplitApart = false })
			end)
			if ok and res and res[1] then
				local u = res[1]
				u.Name = name; u.Anchored = true; u.CanCollide = false; u.CanQuery = false; u.CanTouch = false; u.Massless = true
				u.UsePartColor = true; u.CastShadow = list[1].Transparency < 0.5
				u.Parent = model
				for _, p in ipairs(list) do p:Destroy() end
			else
				warn("[FighterKit] union failed: " .. tostring(res))
				for _, p in ipairs(list) do p.Name = name end
			end
		else
			list[1].Name = name
		end
	end
	model.Parent = prevParent
end
M.Merge = function(m) model = m; merge() end

function M.Build(id)
	local spec = SPECS[id]
	assert(spec, "no spec for " .. tostring(id))
	model = Instance.new("Model"); model.Name = id
	local core = P("Core", Vector3.one * 0.5, CFrame.new(), Color3.new(1, 1, 1)); core.Transparency = 1
	model.PrimaryPart = core
	local extra = spec()
	-- the markings go on by raycast onto the finished skin (in workspace, queryable, just for this)
	if extra and extra.markings then
		model.Parent = workspace
		local q = {}
		for _, d in model:GetDescendants() do if d:IsA("BasePart") and d.Name == "Skin" and d.Transparency < 0.3 then q[d] = d.CanQuery; d.CanQuery = true end end
		extra.markings()
		for d, v in q do d.CanQuery = v end
		model.Parent = nil
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.CastShadow = d.Size.Magnitude > 0.8 * K and d.Transparency < 0.5; d.Massless = true end
	end
	model:PivotTo(CFrame.new())
	merge()
	return model
end
function M.Install(id)
	local AF = game.ReplicatedStorage.Squads.Aircraft
	local m = M.Build(id)
	local old = AF:FindFirstChild(id)
	if old then old:Destroy() end
	m.Parent = AF
	local n = 0
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
	return n
end
M.Specs = SPECS
return M

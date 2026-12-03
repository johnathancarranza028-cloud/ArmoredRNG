--[[
	StorchBuilder - builds the Fieseler Fi 156C Storch for Squads.Aircraft (nose toward -Z, pivot on the Core part).
		require(game.ServerStorage.Tools.StorchBuilder).Build()     -- (Edit mode) returns the new model
	True proportions (span 14.25 m, length 9.9 m, wing chord 2.1 m) at 21 studs of span. Built like the real thing:
	a lofted steel-tube-and-fabric fuselage, the Argus As 10C's cowling with its exhaust stubs, the big glazed
	cabin with bulged side windows, a high rectangular wing with full-span leading-edge slats and slotted flaps and
	ailerons, V-struts, the long-stroke main gear legs, a braced tailplane, the rear gunner's MG 15. Upper surfaces
	in the RLM 70/71 splinter, RLM 65 underneath, the yellow Eastern Front fuselage band and wingtip undersides,
	Balkenkreuze on wings and fuselage. The two prop blades and the blur disc spin (SupportClient).
]]
local M = {}
local K = 21 / 14.25
local function V(x, y, z) return Vector3.new(x, y, z) * K end
local C70, C71, C65 = Color3.fromRGB(46, 54, 42), Color3.fromRGB(74, 86, 58), Color3.fromRGB(146, 168, 182)
local YEL, BLACK, WHITE = Color3.fromRGB(212, 168, 38), Color3.fromRGB(20, 20, 20), Color3.fromRGB(232, 232, 228)
local GLASS, FRAME, METAL = Color3.fromRGB(64, 80, 92), Color3.fromRGB(46, 52, 42), Color3.fromRGB(60, 62, 60)
local model

local function splinter(p)
	-- RLM 70/71: straight-edged patches on a skewed grid, as the factory painted them with masks
	local u = math.floor((p.X * 0.55 + p.Z * 0.42) / (1.7 * K))
	local v = math.floor((p.X * 0.42 - p.Z * 0.55) / (2.2 * K))
	return ((u + v) % 2 == 0) and C70 or C71
end
local function camo(c, n)
	if n and n.Y < -0.35 then return C65 end
	return splinter(c)
end
local function fuseCol(c, n)
	local zm = c.Z / K
	if zm > 3.7 and zm < 4.25 then return YEL end      -- the theatre band round the rear fuselage
	-- (the fuselage in the big soft-edged-looking blocks the factory painted: one tone a side per section)
	if not (n and n.Y < -0.35) then return (math.floor(zm / 1.6) + (c.X > 0 and 1 or 0) + (n and n.Y > 0.6 and 1 or 0)) % 2 == 0 and C70 or C71 end
	return camo(c, n)
end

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
	local w1 = W(CFrame.fromMatrix((a + b) / 2 + off, right, up, back), Vector3.new(th, height, math.abs(ab:Dot(back))), col, mat)
	local w2 = W(CFrame.fromMatrix((a + c) / 2 + off, -right, up, -back), Vector3.new(th, height, math.abs(ac:Dot(back))), col, mat)
	if tr then w1.Transparency = tr; w2.Transparency = tr end
end
-- (a quad is coloured as one: both its triangles take the colour of the quad's centre, so camouflage edges
-- and the yellow band follow the panel lines instead of zig-zagging across them)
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
-- a rounded-rectangle cross-section (8 points, clockwise from the top left); ct: how much the top corners are cut
local function ring(z, hw, top, bot, ct)
	ct = ct or 0.22
	local h = top - bot
	return {
		V(-hw * 0.55, top, z), V(hw * 0.55, top, z), V(hw, top - h * ct, z), V(hw, bot + h * 0.25, z),
		V(hw * 0.6, bot, z), V(-hw * 0.6, bot, z), V(-hw, bot + h * 0.25, z), V(-hw, top - h * ct, z),
	}
end
local function loft(rings, col, skip)
	for i = 1, #rings - 1 do
		local A, B = rings[i], rings[i + 1]
		local mid = Vector3.zero
		for _, p in A do mid += p end
		for _, p in B do mid += p end
		mid /= 16
		for j = 1, 8 do
			if not (skip and skip[j]) then
				local j2 = j % 8 + 1
				quad(A[j], A[j2], B[j2], B[j], col, nil, 0.06, mid)
			end
		end
	end
end
-- a Balkenkreuz lying on a surface: cf's X/Z is the plane, Y the outward normal; a = arm length (m)
local function cross(cf, a)
	local w = a * 0.24
	local function bars(size, lift, col, extra)
		-- (one full bar and two halves, so no two pieces of one colour overlap)
		P("Marking", V(size, 0.01, w + extra), cf * CFrame.new(0, lift, 0), col)
		for _, s in { -1, 1 } do
			local half = (size - (w + extra)) / 2
			P("Marking", V(w + extra, 0.01, half), cf * CFrame.new(0, lift, s * K * ((w + extra) / 2 + half / 2)), col)
		end
	end
	bars(a * 2 + 0.16, 0.006 * K, WHITE, 0.16)
	bars(a * 2, 0.02 * K, BLACK, 0)
end

function M.Build()
	model = Instance.new("Model"); model.Name = "Fi156"
	local core = P("Core", Vector3.one * 0.5, CFrame.new(), Color3.new(1, 1, 1)); core.Transparency = 1
	model.PrimaryPart = core

	-- ===== the fuselage (thrust line y = 0, wing root mid-chord z = 0, metres x K) =====
	-- the Argus As 10C cowling: an inverted V8, so deep below the thrust line, slim on top
	loft({ ring(-3.2, 0.29, 0.28, -0.3), ring(-2.8, 0.4, 0.36, -0.46), ring(-2.25, 0.46, 0.44, -0.62), ring(-1.9, 0.48, 0.5, -0.76) }, camo)
	-- the cabin's lower body up to the window sills (the glazing above is built separately)
	loft({ ring(-1.9, 0.48, -0.05, -0.76, 0), ring(-0.55, 0.52, -0.05, -0.86, 0), ring(0.8, 0.5, -0.05, -0.82, 0) }, fuseCol, { [1] = true, [2] = true, [8] = true })
	-- the rear fuselage tapering to the tail post
	loft({ ring(0.8, 0.5, 0.82, -0.82), ring(2.0, 0.42, 0.64, -0.6), ring(3.2, 0.34, 0.5, -0.4), ring(3.7, 0.307, 0.458, -0.317), ring(4.25, 0.27, 0.413, -0.225), ring(4.4, 0.26, 0.4, -0.2), ring(5.6, 0.17, 0.32, -0.02), ring(6.55, 0.06, 0.26, 0.12) }, fuseCol)
	do -- the tail post cap
		local r = ring(6.55, 0.06, 0.26, 0.12)
		local c = V(0, 0.19, 6.6)
		for j = 1, 8 do tri(r[j], r[j % 8 + 1], c, C70, nil, 0.04, V(0, 0.19, 6.4)) end
	end
	-- the cabin floor and the dark inside, the two seats in tandem, pilot and observer
	P("Floor", V(0.9, 0.04, 2.6), CFrame.new(V(0, -0.7, -0.55)), Color3.fromRGB(40, 40, 38))
	P("Bulkhead", V(0.92, 0.7, 0.04), CFrame.new(V(0, -0.38, -1.86)), Color3.fromRGB(36, 36, 34))
	for _, z in { -0.95, 0.05 } do
		P("Seat", V(0.42, 0.06, 0.42), CFrame.new(V(0, -0.42, z + 0.1)), Color3.fromRGB(70, 54, 40), Enum.Material.Leather)
		P("SeatBack", V(0.42, 0.5, 0.05), CFrame.new(V(0, -0.15, z + 0.32)) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(70, 54, 40), Enum.Material.Leather)
		P("Torso", V(0.4, 0.5, 0.24), CFrame.new(V(0, -0.1, z + 0.12)), Color3.fromRGB(82, 82, 70), Enum.Material.Fabric)
		P("Head", V(0.24, 0.27, 0.27), CFrame.new(V(0, 0.32, z + 0.1)), Color3.fromRGB(62, 46, 34), Enum.Material.Leather, Enum.PartType.Ball)
	end
	P("Panel", V(0.86, 0.3, 0.06), CFrame.new(V(0, 0.18, -1.55)) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(30, 30, 30))
	-- the rear gunner's MG 15 on its mount, pointing back over the turtle deck
	rod("MG15", V(0, 0.55, 0.45), V(0, 0.92, 1.45), 0.05 * K, Color3.fromRGB(34, 34, 34))
	P("MG15Drum", V(0.16, 0.16, 0.08), CFrame.lookAt(V(0, 0.62, 0.62), V(0, 0.95, 1.5)) * CFrame.new(0, 0.1 * K, 0), Color3.fromRGB(40, 40, 38), Enum.Material.Metal, Enum.PartType.Cylinder)

	-- ===== the glazing: windscreen, bulged side windows, roof under the wing =====
	local G = function(a, b, c, d) quad(a, b, c, d, GLASS, Enum.Material.Glass, 0.03, V(0, 0.3, -0.5), 0.45) end
	G(V(-0.44, 0.5, -1.9), V(0.44, 0.5, -1.9), V(0.5, 0.85, -1.15), V(-0.5, 0.85, -1.15))
	for _, s in { -1, 1 } do
		-- the front side panes, from the cowling back to the wing's leading edge
		tri(V(s * 0.48, -0.05, -1.9), V(s * 0.44, 0.5, -1.9), V(s * 0.62, 0.38, -1.15), GLASS, Enum.Material.Glass, 0.03, V(0, 0.3, -0.5), 0.45)
		tri(V(s * 0.44, 0.5, -1.9), V(s * 0.5, 0.85, -1.15), V(s * 0.62, 0.38, -1.15), GLASS, Enum.Material.Glass, 0.03, V(0, 0.3, -0.5), 0.45)
		tri(V(s * 0.48, -0.05, -1.9), V(s * 0.62, 0.38, -1.15), V(s * 0.51, -0.05, -1.15), GLASS, Enum.Material.Glass, 0.03, V(0, 0.3, -0.5), 0.45)
		-- the two big bulged panes each side, sill to bulge to roof
		local zs = { -1.15, -0.2, 0.8 }
		for k = 1, 2 do
			local z0, z1 = zs[k], zs[k + 1]
			G(V(s * 0.51, -0.05, z0), V(s * 0.51, -0.05, z1), V(s * 0.62, 0.38, z1), V(s * 0.62, 0.38, z0))
			G(V(s * 0.62, 0.38, z0), V(s * 0.62, 0.38, z1), V(s * 0.5, 0.85, z1), V(s * 0.5, 0.85, z0))
		end
		-- the frames: posts, sill rail, the bulge line, the roof rail
		for _, z in { -1.15, -0.2, 0.8 } do
			rod("Frame", V(s * 0.51, -0.05, z), V(s * 0.62, 0.38, z), 0.035 * K, FRAME)
			rod("Frame", V(s * 0.62, 0.38, z), V(s * 0.5, 0.85, z), 0.035 * K, FRAME)
		end
		rod("Frame", V(s * 0.44, 0.5, -1.9), V(s * 0.5, 0.85, -1.15), 0.04 * K, FRAME)
		rod("Frame", V(s * 0.62, 0.38, -1.15), V(s * 0.62, 0.38, 0.8), 0.03 * K, FRAME)
		rod("Frame", V(s * 0.51, -0.05, -1.9), V(s * 0.51, -0.05, 0.8), 0.04 * K, FRAME)
		-- the door handle
		P("Handle", V(0.03, 0.03, 0.14), CFrame.new(V(s * 0.53, 0.05, -0.32)), METAL, Enum.Material.Metal)
	end
	rod("Frame", V(-0.44, 0.5, -1.9), V(0.44, 0.5, -1.9), 0.04 * K, FRAME)
	rod("Frame", V(0, 0.5, -1.9), V(0, 0.85, -1.15), 0.03 * K, FRAME)

	-- ===== the cowling details =====
	for _, s in { -1, 1 } do
		for k = 0, 3 do
			local a = V(s * 0.4, -0.38, -2.95 + k * 0.2)
			rod("Exhaust", a, a + V(s * 0.12, -0.1, 0.05), 0.07 * K, Color3.fromRGB(52, 40, 34), Enum.Material.Metal)
		end
		-- the panel line and the fasteners along the cowling
		P("Panel", V(0.01, 0.02, 1.25), CFrame.new(V(s * 0.455, 0.2, -2.55)) * CFrame.Angles(0, 0, math.rad(s * -20)), FRAME)
	end
	P("Intake", V(0.34, 0.16, 0.36), CFrame.new(V(0, -0.66, -2.75)), Color3.fromRGB(30, 32, 30))
	P("OilCooler", V(0.3, 0.12, 0.5), CFrame.new(V(0, -0.82, -2.0)), C65)
	-- the spinner, the two-bladed wooden prop, its blur when it turns
	local hub = V(0, 0, -3.33)
	P("Spinner", V(0.32, 0.32, 0.32), CFrame.new(V(0, 0, -3.38)), C70, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	P("SpinnerBase", V(0.16, 0.5, 0.5), CFrame.new(V(0, 0, -3.24)) * CFrame.Angles(0, math.pi / 2, 0), C70, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	for _, s in { -1, 1 } do
		local b = P("Blade", V(0.17, 1.15, 0.045), CFrame.new(hub + V(0, s * 0.72, 0)) * CFrame.Angles(0, math.rad(s * 16), 0), Color3.fromRGB(58, 44, 32), Enum.Material.Wood)
		b:SetAttribute("Spin", true)
		b:SetAttribute("SpinHub", b.CFrame:PointToObjectSpace(hub))
	end
	local blur = P("PropBlur", V(0.02, 2.6, 2.6), CFrame.new(hub) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(70, 66, 60), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	blur.Transparency = 0.86

	-- ===== the wing: high, rectangular, full-span slats in front, flaps and ailerons behind =====
	local SPAN, YB = 7.125, 0.85
	for k = -3, 2 do
		local x0, x1 = k * 2.3, (k + 1) * 2.3
		if k == -3 then x0 = -6.9 elseif k == 2 then x1 = 6.9 end
		local cx, w = (x0 + x1) / 2, x1 - x0
		local cz = -0.25
		P("WingTop", V(w, 0.05, 1.42), CFrame.new(V(cx, YB + 0.195, cz)), splinter(V(cx, 1, cz)))
		P("WingCore", V(w, 0.12, 1.42), CFrame.new(V(cx, YB + 0.11, cz)), C65:Lerp(Color3.new(0, 0, 0), 0.25))
		P("WingBottom", V(w, 0.05, 1.42), CFrame.new(V(cx, YB + 0.025, cz)), (math.abs(cx) > 5.8) and YEL or C65)
	end
	for _, s in { -1, 1 } do
		-- the rounded leading edge, the fixed slat standing proud of it, the slot between
		P("LeadingEdge", V(6.9, 0.2, 0.2), CFrame.new(V(s * 3.45, YB + 0.11, -0.96)), splinter(V(s * 3.4, 1, -1)), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		P("Slat", V(6.3, 0.035, 0.24), CFrame.new(V(s * 3.75, YB + 0.13, -1.18)) * CFrame.Angles(math.rad(28), 0, 0), splinter(V(s * 3.75, 1, -1.2)))
		for k = 0, 4 do rod("SlatBracket", V(s * (0.9 + k * 1.45), YB + 0.08, -1.06), V(s * (0.9 + k * 1.45), YB + 0.1, -1.2), 0.025 * K, FRAME) end
		-- slotted flap (inboard) and aileron (outboard), hinged below the trailing edge with a gap
		P("Flap", V(3.75, 0.08, 0.44), CFrame.new(V(s * 2.48, YB + 0.08, 0.73)) * CFrame.Angles(math.rad(-4), 0, 0), splinter(V(s * 2.5, 1, 0.73)))
		P("Aileron", V(2.55, 0.08, 0.44), CFrame.new(V(s * 5.6, YB + 0.1, 0.73)) * CFrame.Angles(math.rad(-2), 0, 0), splinter(V(s * 5.6, 1, 0.73)))
		for k = 0, 5 do P("Hinge", V(0.04, 0.08, 0.14), CFrame.new(V(s * (1.0 + k * 1.15), YB - 0.01, 0.5)), FRAME, Enum.Material.Metal) end
		-- the rounded wingtip, a navigation light (red to port, green to starboard)
		local tip = P("Tip", V(0.3, 0.17, 1.5), CFrame.new(V(s * 6.94, YB + 0.11, -0.22)), splinter(V(s * 7, 1, -0.25)))
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = tip
		P("NavLight", V(0.04, 0.04, 0.04), CFrame.new(V(s * 7.08, YB + 0.11, -0.75)), s < 0 and Color3.fromRGB(160, 30, 30) or Color3.fromRGB(30, 130, 50), Enum.Material.Glass, Enum.PartType.Ball)
		-- Balkenkreuze, above and below
		cross(CFrame.new(V(s * 4.7, YB + 0.22, -0.25)), 0.55)
		cross(CFrame.new(V(s * 4.7, YB, -0.25)) * CFrame.Angles(math.pi, 0, 0), 0.55)
		-- the V-struts from the lower fuselage to the wing, with a jury strut
		local f1, f2 = V(s * 0.5, -0.74, -0.95), V(s * 0.5, -0.74, 0.25)
		local w1, w2 = V(s * 3.1, YB, -0.75), V(s * 3.1, YB, 0.35)
		rod("Strut", f1, w1, 0.08 * K, C70)
		rod("Strut", f2, w2, 0.08 * K, C70)
		rod("JuryStrut", f1:Lerp(w1, 0.55), V(s * 1.9, YB, -0.7), 0.04 * K, C70)
		-- the long-stroke main gear: the oleo leg up to the front of the cabin, radius rods to the belly
		local axle = V(s * 1.55, -2.05, -1.3)
		rod("Oleo", axle + V(0, 0.08, 0), V(s * 0.52, 0.42, -1.82), 0.1 * K, C70)
		rod("OleoBoot", axle + V(-s * 0.18, 0.55, -0.06), axle + V(-s * 0.33, 1.05, -0.12), 0.13 * K, Color3.fromRGB(40, 40, 38), Enum.Material.Rubber)
		rod("RadiusRod", axle, V(s * 0.42, -0.8, -1.55), 0.06 * K, C70)
		rod("RadiusRod", axle, V(s * 0.42, -0.82, -0.6), 0.06 * K, C70)
		P("Tyre", V(0.2, 0.68, 0.68), CFrame.new(axle), Color3.fromRGB(26, 26, 26), Enum.Material.Rubber, Enum.PartType.Cylinder)
		P("Hub", V(0.22, 0.34, 0.34), CFrame.new(axle), C70, Enum.Material.Metal, Enum.PartType.Cylinder)
		-- the fuselage cross
		cross(CFrame.new(V(s * 0.385, 0.05, 2.75)) * CFrame.Angles(0, 0, math.rad(-s * 90)), 0.22)
	end
	-- the pitot tube on the starboard wing, the radio mast and its aerial to the fin
	rod("Pitot", V(5.2, YB + 0.02, -1.0), V(5.2, YB + 0.02, -1.55), 0.025 * K, METAL)
	rod("Mast", V(0, YB + 0.22, 0.55), V(0, YB + 0.62, 0.7), 0.035 * K, FRAME)
	rod("Aerial", V(0, YB + 0.62, 0.7), V(0, 1.48, 6.2), 0.012 * K, Color3.fromRGB(30, 30, 30))

	-- ===== the tail: braced tailplane, fin and rudder, tailwheel =====
	for _, s in { -1, 1 } do
		local function tp(y, col) P("Tailplane", V(1.95, 0.035, 0.62), CFrame.new(V(s * 1.2, y, 5.83)), col) end
		tp(0.345, splinter(V(s * 1.2, 1, 5.8)))
		tp(0.31, C65)
		local el = P("Elevator", V(1.95, 0.05, 0.36), CFrame.new(V(s * 1.2, 0.325, 6.35)), splinter(V(s * 1.2, 1, 6.35)))
		local tipT = P("TailTip", V(0.36, 0.07, 0.98), CFrame.new(V(s * 2.17, 0.325, 6.0)), splinter(V(s * 2.2, 1, 6)))
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = tipT
		rod("TailStrut", V(s * 1.25, 0.29, 5.9), V(s * 0.12, -0.02, 5.55), 0.04 * K, C70)
	end
	do
		local fin = function(a, b, c) tri(V(0, a[1], a[2]), V(0, b[1], b[2]), V(0, c[1], c[2]), splinter(V(0.5, 1, 6.1)), nil, 0.07 * K) end
		fin({ 0.3, 5.25 }, { 1.4, 5.95 }, { 0.3, 6.15 })
		fin({ 1.4, 5.95 }, { 1.52, 6.2 }, { 0.3, 6.15 })
		-- the rudder behind its hinge line
		local rud = function(a, b, c) tri(V(0, a[1], a[2]), V(0, b[1], b[2]), V(0, c[1], c[2]), splinter(V(-0.5, 1, 6.5)), nil, 0.06 * K) end
		rud({ 0.2, 6.2 }, { 1.52, 6.24 }, { 1.4, 6.6 })
		rud({ 0.2, 6.2 }, { 1.4, 6.6 }, { 0.15, 6.8 })
		rod("Hinge", V(0, 0.2, 6.18), V(0, 1.5, 6.22), 0.03 * K, FRAME)
	end
	rod("TailFork", V(0, 0.1, 6.25), V(0, -0.22, 6.35), 0.05 * K, C70)
	P("TailWheel", V(0.08, 0.26, 0.26), CFrame.new(V(0, -0.26, 6.38)), Color3.fromRGB(26, 26, 26), Enum.Material.Rubber, Enum.PartType.Cylinder)

	-- the skin is camouflage canvas over steel tube: matte
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.SmoothPlastic and d.Transparency < 0.5 and d.Name ~= "PropBlur" then d.Material = Enum.Material.Fabric end
		if d:IsA("BasePart") then d.CastShadow = d.Size.Magnitude > 0.6 and d.Transparency < 0.5 end
	end
	model:PivotTo(CFrame.new())
	return model
end

-- swap it into Squads.Aircraft (the old one kept in ServerStorage.ModelSources)
function M.Install()
	local AF = game.ReplicatedStorage.Squads.Aircraft
	local old = AF:FindFirstChild("Fi156")
	if old and not game.ServerStorage.ModelSources:FindFirstChild("Fi156_blocky") then
		local b = old:Clone(); b.Name = "Fi156_blocky"; b.Parent = game.ServerStorage.ModelSources
	end
	local m = M.Build()
	if old then old:Destroy() end
	m.Parent = AF
	local n = 0
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
	return n
end
return M

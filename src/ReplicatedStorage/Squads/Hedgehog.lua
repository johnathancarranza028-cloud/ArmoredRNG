--[==[
	Hedgehog - the ONE Czech hedgehog (anti-tank obstacle) for every map, film and crate scene (11 Dec 2026).
	Spec: vault [[Hedgehogs and Hedges 2026-12-11]] (Historian). Owner calls 11 Dec: hedgehogs only where they
	really stood (H.ALLOWED); no Teller mines on them.

	The real thing: three equal steel arms at TRUE right angles to each other (the three axes of a cube), crossed at
	their middles, stood on three tips with three prongs up. Every arm slopes 35.26 deg; seen from above the six
	tips are 60 deg apart, alternating up and down. Built here in "cube space" (arms along X, Y, Z), then tipped so
	the cube's diagonal (1,1,1) points straight up.

	No overlapping parts: the three arms don't pass through each other. Arm X sits in the +Y+Z quadrant round its
	axis, arm Y in -X-Z, arm Z in +X-Y, so the arms' BACKS meet in three contact planes; a gusset plate G thick
	fills each contact (the riveted / welded joint), and the arms stand off it by exactly its thickness. Bolt heads
	sit on the flange behind each joint (Czech, Omaha: riveted / bolted; Soviet: welded, none). Foot plates on all
	six ends. Each arm is split at the middle (or, on Omaha, at the tide line) so the low half can rust (or be wet).

	Variants (studs = metres x 1.36):
	  Czech   L 140x140x13 angles, 1.80 m arms (2.45), ~1.56 tall. Mill-scale grey, rust on edges and low arms.
	  Omaha   Atlantic Wall beach type: "about five and one-half feet high" (2.28), angles 0.24, big gussets a man
	          could shelter behind, one tide line: wet and weed-dark below.
	  Soviet  Gorikker's 1941 "ezh": rolled I-beams (0.30 deep est.), 2.0 m arms (2.72), welded.
	  opts.Snow (Moscow Dec 1941): new dark steel, snow on the up-facing flanges (a second union, Snow material).
	  opts.Rust (Stalingrad, Berlin): rust, brick dust and soot - CorrodedMetal, browner.

	Every hedgehog is a Model named "Hedgehog" (Destruction's COVER_HP and EnemyServer's no-cover rule find it by
	name) holding one UnionOperation "Steel" (+ "Snow"): one part, one draw, however detailed. The unions are made
	once in Studio by H.MakeProtos() into ReplicatedStorage.Squads.HedgehogKit and cloned; if a proto is missing
	H.Build falls back to the same geometry as loose parts (no overlaps either way).

	API
	  H.Build(cf, variant?, parent?, opts?) -> Model. cf = the ground point it stands on (yaw included).
	  H.Belt(parent, a, b, opts) -> { Models }: staggered rows across the line a->b (world ground points).
	       opts: Variant, Rows (2-4), Spacing (3-3.5), RowGap (3-5), Snow, Rust, Wire (Soviet rows), Rng,
	       Ground (function(Vector3) -> y or nil), Skip (function(Vector3) -> true to leave a spot empty), Side.
	  H.ALLOWED[front] = { Variant, Snow, Rust, Wire, Few }  (fronts where hedgehogs stood; elsewhere none)
	  H.Parts(variant, opts) -> { {Name, Size, CFrame (relative to the ground centre), Color, Snow?} }
	  H.MakeProtos()  (Studio edit only: GeometryService unions)
]==]
local H = {}

H.VARIANTS = {
	Czech  = { L = 2.45, Sec = "L", W = 0.19, T = 0.035, G = 0.04, E = 0.12, Plate = 0.05, Bolts = true },
	Omaha  = { L = 3.4, Sec = "L", W = 0.24, T = 0.04,  G = 0.05, E = 0.50, Plate = 0.06, Bolts = true, Tide = 0.95 },
	Soviet = { L = 2.62, Sec = "I", W = 0.30, D = 0.20, T = 0.035, TW = 0.03, G = 0.04, E = 0.08, Plate = 0.05, Bolts = false },
}
-- the fronts where hedgehogs really stood (owner, 11 Dec 2026). Everywhere else: none.
H.ALLOWED = {
	Moscow = { Variant = "Soviet", Snow = true, Wire = true },
	Leningrad = { Variant = "Soviet" },
	Stalingrad = { Variant = "Soviet", Rust = true },
	DDay = { Variant = "Omaha" },
	Berlin = { Variant = "Czech", Rust = true, Few = true },
}
function H.Allowed(front) return front and H.ALLOWED[front] end

-- colours (spec 1c; est.). The spec's mill-scale grey (62,60,58) and rust (110,72,48) are the look wanted; the
-- Metal material renders about a third darker than its Color, so they're set 1.5x brighter to land there
-- (checked side by side 11 Dec). Rust variant: CorrodedMetal, darkened toward soot so it never goes orange.
local MILL = Color3.fromRGB(93, 90, 87)
local RUST = Color3.fromRGB(128, 86, 60)
local SOOT = Color3.fromRGB(66, 56, 50)
local WET = Color3.fromRGB(54, 60, 48)
local WEED = Color3.fromRGB(60, 74, 46)
local BOLT = Color3.fromRGB(46, 44, 42)
local SNOW = Color3.fromRGB(236, 240, 246)

-- ---------- geometry (cube space) ----------
-- section rectangles in (u, v), both >= 0; the arm's two contact faces are u = 0 and v = 0
local function section(V)
	if V.Sec == "I" then
		-- I-beam: depth along u (the flange back at u = 0 meets a gusset), flange width along v
		local Du, Wv, tf, tw = V.W, V.D, V.T, V.TW
		return {
			{ "Flange", 0, tf, 0, Wv },
			{ "Flange", Du - tf, Du, 0, Wv },
			{ "Web", tf, Du - tf, Wv / 2 - tw / 2, Wv / 2 + tw / 2 },
		}, Du, Wv
	end
	-- equal-leg angle: leg A in the u = 0 plane, leg B in the v = 0 plane, B starting where A ends (no overlap)
	local W, t = V.W, V.T
	return { { "LegA", 0, t, 0, W }, { "LegB", t, W, 0, t } }, W, W
end

-- the three arms: axis, and how (u, v) map into cube coordinates (see header)
local function arms(V)
	local g = V.G
	return {
		{ Name = "ArmX", Axis = Vector3.xAxis, U = Vector3.yAxis, V = Vector3.zAxis, O = Vector3.zero },
		{ Name = "ArmY", Axis = Vector3.yAxis, U = -Vector3.xAxis, V = -Vector3.zAxis, O = Vector3.new(0, 0, -g) },
		{ Name = "ArmZ", Axis = Vector3.zAxis, U = Vector3.xAxis, V = -Vector3.yAxis, O = Vector3.new(g, -g, 0) },
	}
end

-- the rotation that stands the cube on its corner: (1,1,1) -> up
local UPC = Vector3.new(1, 1, 1).Unit
local TIP do
	local axis = UPC:Cross(Vector3.yAxis).Unit
	local ang = math.acos(UPC:Dot(Vector3.yAxis))
	TIP = CFrame.fromAxisAngle(axis, ang)
	if TIP:VectorToWorldSpace(UPC).Y < 0.999 then TIP = CFrame.fromAxisAngle(axis, -ang) end
end
H.TIP = TIP

-- the raw list in cube space
local function raw(V)
	local rects, Wu, Wv = section(V)
	local L, g, e, tp = V.L, V.G, V.E, V.Plate
	local list = {}
	-- (the arms sit off-centre by up to a section width, each in its own quadrant, so their centrelines are at
	--  slightly different heights; each arm slides along its own axis by dS so all three stand level on their
	--  low tips - equal arms, crossing a hair off their exact middles)
	local AR = arms(V)
	local hs, hm = {}, 0
	for i, A in AR do hs[i] = (A.O + A.U * (Wu / 2) + A.V * (Wv / 2)):Dot(UPC); hm += hs[i] / 3 end
	for i, A in AR do
		local ax, U, Vv, O = A.Axis, A.U, A.V, A.O
		local dS = (hm - hs[i]) * math.sqrt(3)
		local zA = (U:Cross(Vv):Dot(ax) > 0) and ax or -ax
		for _, r in rects do
			local u0, u1, v0, v1 = r[2], r[3], r[4], r[5]
			local c = O + U * ((u0 + u1) / 2) + Vv * ((v0 + v1) / 2)
			table.insert(list, { Name = r[1], Kind = "Flange", Arm = A, C = c, U = U, V = Vv, Z = zA, SU = u1 - u0, SV = v1 - v0, S0 = -L / 2 + dS, S1 = L / 2 + dS })
		end
		-- foot plates on both ends (a little wider than the section)
		local m = 0.02
		local cc = O + U * (Wu / 2) + Vv * (Wv / 2)
		for _, s in { -1, 1 } do
			table.insert(list, { Name = "Foot", Kind = "Foot", Arm = A, End = s, C = cc + ax * (dS + s * (L / 2 + tp / 2)), U = U, V = Vv, Z = zA, SU = Wu + 2 * m, SV = Wv + 2 * m, Len = tp })
		end
	end
	-- gussets: each fills the gap g between two arms' backs, over their crossing, grown outward by e
	--   G_XY: slab z in [-g, 0], x in [-Wu-e, 0], y in [0, Wu+e]
	--   G_XZ: slab y in [-g, 0], x in [g, g+Wu+e], z in [0, Wv+e]
	--   G_YZ: slab x in [0, g], y in [-g-Wv-e, -g], z in [-g-Wv-e, -g]
	local function gus(x0, x1, y0, y1, z0, z1)
		table.insert(list, { Name = "Gusset", Kind = "Gusset", C = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
			U = Vector3.xAxis, V = Vector3.yAxis, Z = Vector3.zAxis, SU = x1 - x0, SV = y1 - y0, Len = z1 - z0 })
	end
	gus(-Wu - e, 0, 0, Wu + e, -g, 0)
	gus(g, g + Wu + e, -g, 0, 0, Wv + e)
	gus(0, g, -g - Wv - e, -g, -g - Wv - e, -g)
	-- bolt heads behind each joint, on the inside face of the leg whose back is the contact (angles only)
	if V.Bolts and V.Sec == "L" then
		local hb, sb = 0.035, 0.075
		local W, t = Wu, V.T
		local function bolt(pos, n)
			table.insert(list, { Name = "Bolt", Kind = "Bolt", C = pos + n * (hb / 2), N = n, SU = sb, SV = sb, Len = hb })
		end
		-- arm X: G_XY on its v = 0 back (leg B, inside face z = t) at x = -Wu/2; G_XZ on u = 0 (leg A, inside face y = t) at x = g + Wu/2
		bolt(Vector3.new(-Wu / 2, (t + W) / 2, t), Vector3.zAxis)
		bolt(Vector3.new(g + Wu / 2, t, (t + W) / 2), Vector3.yAxis)
		-- arm Y (u -> -x, v -> -z, offset z -g): G_XY on v = 0 at y = Wu/2; G_YZ on u = 0 at y = -g - Wv/2
		bolt(Vector3.new(-(t + W) / 2, Wu / 2, -g - t), -Vector3.zAxis)
		bolt(Vector3.new(-t, -g - Wv / 2, -g - (t + W) / 2), -Vector3.xAxis)
		-- arm Z (u -> x = g+u, v -> y = -g-v): G_YZ on u = 0 at z = -g - Wv/2; G_XZ on v = 0 at z = Wv/2
		bolt(Vector3.new(g + t, -g - (t + W) / 2, -g - Wv / 2), Vector3.xAxis)
		bolt(Vector3.new(g + (t + W) / 2, -g - t, Wv / 2), -Vector3.yAxis)
	end
	return list, Wu, Wv
end

local function cfOf(q)
	if q.Kind == "Flange" then
		local mid = (q.S0 + q.S1) / 2
		return CFrame.fromMatrix(q.C + q.Arm.Axis * mid, q.U, q.V, q.Z), Vector3.new(q.SU, q.SV, q.S1 - q.S0)
	elseif q.Kind == "Bolt" then
		local n = q.N
		local a = math.abs(n.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis
		local x = a:Cross(n).Unit
		local y = n:Cross(x).Unit
		return CFrame.fromMatrix(q.C, x, y, n), Vector3.new(q.SU, q.SV, q.Len)
	else
		return CFrame.fromMatrix(q.C, q.U, q.V, q.Z), Vector3.new(q.SU, q.SV, q.Len)
	end
end

local function corners(cf, s)
	local t = {}
	for _, a in { -0.5, 0.5 } do for _, b in { -0.5, 0.5 } do for _, c in { -0.5, 0.5 } do
		table.insert(t, cf:PointToWorldSpace(Vector3.new(s.X * a, s.Y * b, s.Z * c)))
	end end end
	return t
end

-- H.Parts: the finished list, relative to the hedgehog's ground centre (Y = 0 at the lowest point)
local cache = {}
function H.Parts(variant, opts)
	opts = opts or {}
	variant = H.VARIANTS[variant] and variant or "Czech"
	local key = variant .. (opts.Snow and "S" or "") .. (opts.Rust and "R" or "")
	if cache[key] then return cache[key] end
	local V = H.VARIANTS[variant]
	local list, Wu, Wv = raw(V)
	-- ground shift: lowest corner at y 0; centred over the middle of the three foot plates on the ground
	local minY, feet = math.huge, Vector3.zero
	for _, q in list do
		local cf, s = cfOf(q)
		for _, p in corners(TIP * cf, s) do minY = math.min(minY, p.Y) end
		if q.Kind == "Foot" and q.End < 0 then feet += TIP:PointToWorldSpace(q.C) / 3 end
	end
	local shift = CFrame.new(-feet.X, -minY, -feet.Z) * TIP   -- cube space -> ground-centred
	-- split each flange: at the tide line (Omaha) or the middle; the low part rusts (or is wet)
	local split = {}
	local k = 1 / math.sqrt(3)
	for _, q in list do
		if q.Kind == "Flange" then
			local s = 0
			if V.Tide then s = (V.Tide - shift:PointToWorldSpace(q.C).Y) / k end
			s = math.clamp(s, q.S0 + 0.05, q.S1 - 0.05)
			local lo = table.clone(q); lo.S1 = s; lo.Tone = V.Tide and "Wet" or "Low"
			local hi = table.clone(q); hi.S0 = s; hi.Tone = "High"
			table.insert(split, lo); table.insert(split, hi)
		else
			table.insert(split, q)
		end
	end
	local out = {}
	local rust = opts.Rust
	local base = rust and SOOT or MILL
	for i, q in split do
		local cf, s = cfOf(q)
		local col
		if q.Kind == "Flange" then
			if q.Tone == "Wet" then col = WET:Lerp(WEED, (i % 3) / 4)
			elseif q.Tone == "Low" then col = base:Lerp(rust and Color3.fromRGB(84, 62, 48) or RUST, rust and 0.5 or 0.35)
			else col = base:Lerp(rust and Color3.fromRGB(58, 54, 52) or Color3.fromRGB(112, 108, 102), (i % 4) / 10) end
			if q.Name == "Web" then col = col:Lerp(Color3.new(0, 0, 0), 0.12) end
		elseif q.Kind == "Foot" then
			local low = q.End < 0
			col = (low and V.Tide) and WET or (low and (rust and Color3.fromRGB(84, 62, 48) or RUST) or base:Lerp(RUST, rust and 0.2 or 0.45))
		elseif q.Kind == "Gusset" then
			col = base:Lerp(Color3.fromRGB(120, 116, 110), rust and 0.15 or 0.4)
			if V.Tide and shift:PointToWorldSpace(q.C).Y < V.Tide then col = WET end
		else
			col = BOLT
		end
		table.insert(out, { Name = q.Name, CFrame = shift * cf, Size = s, Color = col })
	end
	-- snow on the up-facing flange faces of the three raised half-arms (Moscow, December 1941)
	if opts.Snow then
		local st = 0.035
		local rects = section(V)
		local e = V.E
		local AR = arms(V)
		local hs, hm = {}, 0
		for i, A in AR do hs[i] = (A.O + A.U * (Wu / 2) + A.V * (Wv / 2)):Dot(UPC); hm += hs[i] / 3 end
		for i, A in AR do
			local dS = (hm - hs[i]) * math.sqrt(3)
			local taken = {}
			for _, r in rects do table.insert(taken, { r[2], r[3], r[4], r[5] }) end
			local zA = (A.U:Cross(A.V):Dot(A.Axis) > 0) and A.Axis or -A.Axis
			for _, r in rects do
				local u0, u1, v0, v1 = r[2], r[3], r[4], r[5]
				local faces
				if (u1 - u0) <= (v1 - v0) then faces = { { "u", u1, 1 }, { "u", u0, -1 } } else faces = { { "v", v1, 1 }, { "v", v0, -1 } } end
				for _, f in faces do
					local n = (f[1] == "u" and A.U or A.V) * f[3]
					if TIP:VectorToWorldSpace(n).Y > 0.3 then
						-- the slab just outside this face, trimmed clear of the arm's other plates and earlier snow
						local s0, s1 = math.min(f[2], f[2] + f[3] * st), math.max(f[2], f[2] + f[3] * st)
						local a, b
						if f[1] == "u" then a, b = v0, v1 else a, b = u0, u1 end
						for _, o in taken do
							local on0, on1, ot0, ot1
							if f[1] == "u" then on0, on1, ot0, ot1 = o[1], o[2], o[3], o[4] else on0, on1, ot0, ot1 = o[3], o[4], o[1], o[2] end
							if on1 > s0 + 1e-4 and on0 < s1 - 1e-4 and ot1 > a + 1e-4 and ot0 < b - 1e-4 then
								if (ot0 + ot1) / 2 < (a + b) / 2 then a = math.max(a, ot1) else b = math.min(b, ot0) end
							end
						end
						if b - a > 0.04 then
							local rect
							if f[1] == "u" then rect = { s0, s1, a, b } else rect = { a, b, s0, s1 } end
							table.insert(taken, rect)
							local c = A.O + A.U * ((rect[1] + rect[2]) / 2) + A.V * ((rect[3] + rect[4]) / 2)
							-- along the raised half only, clear of the gussets
							local sa, sb = math.max(Wu, Wv) + e + 0.1, V.L / 2 + dS - 0.06
							local cf = CFrame.fromMatrix(c + A.Axis * ((sa + sb) / 2), A.U, A.V, zA)
							table.insert(out, { Name = "Snow", Snow = true, CFrame = shift * cf, Size = Vector3.new(rect[2] - rect[1], rect[4] - rect[3], sb - sa), Color = SNOW })
						end
					end
				end
			end
		end
	end
	cache[key] = out
	return out
end

-- ---------- building ----------
local function newPart(q, cf, mat)
	local p = Instance.new("Part")
	p.Name = q.Name; p.Anchored = true; p.Size = q.Size; p.CFrame = cf * q.CFrame; p.Color = q.Color
	p.Material = mat; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = q.Size.Magnitude > 0.2
	return p
end
local function kitFolder() return script.Parent:FindFirstChild("HedgehogKit") end
local function protoName(variant, opts) return variant .. ((opts and opts.Snow) and "Snow" or "") .. ((opts and opts.Rust) and "Rust" or "") end

function H.Build(cf: CFrame, variant: string?, parent: Instance?, opts)
	opts = opts or {}
	variant = H.VARIANTS[variant or ""] and variant or "Czech"
	local kit = kitFolder()
	local proto = kit and kit:FindFirstChild(protoName(variant, opts))
	local m
	if proto then
		m = proto:Clone()
	else
		m = Instance.new("Model")
		local mat = opts.Rust and Enum.Material.CorrodedMetal or Enum.Material.Metal
		for _, q in H.Parts(variant, opts) do
			newPart(q, CFrame.identity, q.Snow and Enum.Material.Snow or mat).Parent = m
		end
		m.WorldPivot = CFrame.identity
	end
	m.Name = "Hedgehog"
	m:SetAttribute("Variant", variant)
	m:PivotTo(cf)
	if opts.Collide == false then
		for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CanCollide = false; p.CanQuery = false; p.CanTouch = false end end
	end
	if parent then m.Parent = parent end
	return m
end

-- Studio only: union each variant into ReplicatedStorage.Squads.HedgehogKit (one part per hedgehog in the game)
function H.MakeProtos()
	local GS = game:GetService("GeometryService")
	local kit = kitFolder()
	if not kit then kit = Instance.new("Folder"); kit.Name = "HedgehogKit"; kit.Parent = script.Parent end
	local made = {}
	for _, spec in { { "Czech" }, { "Czech", { Rust = true } }, { "Omaha" }, { "Soviet" }, { "Soviet", { Snow = true } }, { "Soviet", { Rust = true } } } do
		local variant, opts = spec[1], spec[2] or {}
		local name = protoName(variant, opts)
		local old = kit:FindFirstChild(name); if old then old:Destroy() end
		local steel, snow = {}, {}
		local mat = opts.Rust and Enum.Material.CorrodedMetal or Enum.Material.Metal
		for _, q in H.Parts(variant, opts) do
			table.insert(q.Snow and snow or steel, newPart(q, CFrame.identity, q.Snow and Enum.Material.Snow or mat))
		end
		local m = Instance.new("Model"); m.Name = name
		local function union(list, pname, pmat)
			if #list == 0 then return end
			local first = table.remove(list, 1)
			local u = GS:UnionAsync(first, list, { SplitApart = false, CollisionFidelity = Enum.CollisionFidelity.Default, RenderFidelity = Enum.RenderFidelity.Automatic })[1]
			u.Name = pname; u.UsePartColor = false; u.Material = pmat; u.Anchored = true
			u.Parent = m
			return u
		end
		local s = union(steel, "Steel", mat)
		local w = union(snow, "Snow", Enum.Material.Snow)
		if w then w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.CastShadow = false end
		-- (no PrimaryPart: the pivot is the ground centre, not the union's own frame)
		m.WorldPivot = CFrame.identity
		m:SetAttribute("Variant", variant)
		m.Parent = kit
		table.insert(made, name)
	end
	return made
end

-- ---------- belts ----------
-- staggered rows across the line a -> b (world ground points). Centres Spacing apart along the line, rows RowGap
-- apart toward opts.Side (default: left of a->b), every other row shifted half a step: the gaps between tips are
-- narrower than a tank. Returns the models.
function H.Belt(parent: Instance, a: Vector3, b: Vector3, opts)
	opts = opts or {}
	local allowed = opts.Front and H.ALLOWED[opts.Front]
	local variant = opts.Variant or (allowed and allowed.Variant) or "Czech"
	local snow = opts.Snow; if snow == nil and allowed then snow = allowed.Snow end
	local rust = opts.Rust; if rust == nil and allowed then rust = allowed.Rust end
	local wireOn = opts.Wire; if wireOn == nil and allowed then wireOn = allowed.Wire end
	local rng = opts.Rng or Random.new(math.floor(a.X * 7 + a.Z * 13 + b.X))
	local rows = opts.Rows or 3
	-- (centres 3.3 apart; Omaha's big beach ones reach 1.8 from their centre, so 4.6. With the jitter below two
	--  neighbours are never closer than 3.1, more than twice the widest Czech/Soviet reach of 1.46: no overlaps)
	local sp = opts.Spacing or (variant == "Omaha" and 4.6 or 3.3)
	local gap = opts.RowGap or 4
	local d = b - a
	d = Vector3.new(d.X, 0, d.Z)
	local len = d.Magnitude
	local dir = d.Unit
	local side = opts.Side or Vector3.yAxis:Cross(dir)
	local made = {}
	for r = 0, rows - 1 do
		local off = (r % 2 == 1) and sp / 2 or 0
		local prev
		local n = math.floor((len - off) / sp + 1e-6)
		for i = 0, n do
			local p = a + dir * (off + i * sp + rng:NextNumber(-0.1, 0.1)) + side * (r * gap + rng:NextNumber(-0.25, 0.25))
			local y = nil
			if not (opts.Skip and opts.Skip(p)) then y = opts.Ground and opts.Ground(p) or p.Y end
			if y then
				local m = H.Build(CFrame.new(p.X, y, p.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), variant, parent, { Snow = snow, Rust = rust })
				table.insert(made, m)
				if wireOn and prev then H.Wire(parent, prev, m, rng) end
				prev = m
			else
				prev = nil
			end
		end
	end
	return made
end

-- the three raised prongs of a variant (ground-centred, model space): points 3/4 of the way up each raised arm
local prongCache = {}
local function prongs(variant)
	if prongCache[variant] then return prongCache[variant] end
	local tips, mid = {}, Vector3.zero
	for _, q in H.Parts(variant) do
		if q.Name == "Foot" then
			if q.CFrame.Position.Y > 0.6 then table.insert(tips, q.CFrame.Position) end
		end
	end
	for _, q in H.Parts(variant) do if q.Name == "Gusset" then mid += q.CFrame.Position / 3 end end
	local out = {}
	for _, p in tips do table.insert(out, mid + (p - mid) * 0.72) end
	prongCache[variant] = out
	return out
end
-- barbed wire strung between two neighbouring hedgehogs (Moscow rows): lashed from the facing raised prong of one
-- to the facing prong of the next, sagging between. Thin, no collision, no queries.
function H.Wire(parent, m1, m2, rng)
	local variant = m1:GetAttribute("Variant") or "Czech"
	local function near(m, toward)
		local best, bd
		for _, p in prongs(variant) do
			local w = m:GetPivot():PointToWorldSpace(p)
			local d = (w - toward).Magnitude
			if not bd or d < bd then best, bd = w, d end
		end
		return best
	end
	local c1, c2 = m1:GetPivot().Position, m2:GetPivot().Position
	local a, b = near(m1, c2), near(m2, c1)
	-- (start just clear of the steel, on the side facing the other hedgehog)
	local d = (b - a).Unit
	a += d * 0.16; b -= d * 0.16
	local w = Instance.new("Model"); w.Name = "Wire"
	local mid = (a + b) / 2 - Vector3.new(0, 0.18 + (rng and rng:NextNumber(0, 0.1) or 0), 0)
	for _, seg in { { a, mid }, { mid, b } } do
		local s = Instance.new("Part"); s.Name = "Strand"
		s.Anchored = true; s.CanCollide = false; s.CanQuery = false; s.CanTouch = false; s.CastShadow = false
		s.Size = Vector3.new(0.04, 0.04, (seg[2] - seg[1]).Magnitude)
		s.CFrame = CFrame.lookAt((seg[1] + seg[2]) / 2, seg[2])
		s.Color = Color3.fromRGB(58, 54, 50); s.Material = Enum.Material.Metal
		s.Parent = w
	end
	w.Parent = parent
	return w
end

return H

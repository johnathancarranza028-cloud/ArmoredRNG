--[[
	UpgradeKit - what the Heavy and Medium upgrades look like ON the tanks (in battle and in the Tank Works).
	K.Build(model, tankType, levels, opts) adds a "UpgradeKit" model to the tank; it is rebuilt from scratch every
	call (so buying a level just calls it again). Every piece is laid onto the tank's real surface, found by rays
	against its own hull / turret parts, so it fits any model.
	  Heavy  Extra Plating  1: spare track links laid across the glacis   2: + bolted appliqué plates on the hull
	                        sides   3: + appliqué cheek plates on the turret sides
	         Spall Liners   1-3: rows of the liners' mounting bolts showing through the hull sides (more per level)
	  Medium Spare Tracks   1: track links hung on the hull sides   2: + on the turret sides
	         Gunnery Drills 1-3: ready-round boxes strapped on the engine deck (one per level)
	         Fire on the Move 1: a gunner's periscope on the turret roof  2: + the commander's  3: + an armoured
	                        sight hood beside the gun
	opts.Weld = true: welded to the moving tank (battle); otherwise anchored where they are (display).
]]
local K = {}
local STEEL = Color3.fromRGB(64, 62, 58)
local LINK = Color3.fromRGB(58, 54, 48)
local BOLT = Color3.fromRGB(46, 46, 44)
local WOOD = Color3.fromRGB(96, 84, 58)
local function geometry(m)
	local root = m:FindFirstChild("Root")
	local turret = m:FindFirstChild("Turret")
	local tb = turret and turret:FindFirstChild("TurretBase")
	local hull, tur = {}, {}
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") and q ~= root and q.Transparency < 0.9 and not q:FindFirstAncestor("UpgradeKit") and not q:FindFirstAncestor("CamoBushes")
			and not q:FindFirstAncestor("Secondary") and q.Name ~= "Track" then
			local mdl = q:FindFirstAncestorWhichIsA("Model")
			if mdl and (mdl.Name:find("^Crew") or mdl.Name == "HatchCrew") then continue end
			if turret and q:IsDescendantOf(turret) then
				if not q:IsDescendantOf(turret:FindFirstChild("Gun") or turret) or not turret:FindFirstChild("Gun") then table.insert(tur, q) end
			else table.insert(hull, q) end
		end
	end
	return root, tb, hull, tur
end
-- a ray against just these parts (they may be CanQuery off: switched on for the cast)
local function cast(parts, from, dir)
	local was = {}
	for i, p in parts do was[i] = p.CanQuery; p.CanQuery = true end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
	local h = workspace:Raycast(from, dir, rp)
	for i, p in parts do p.CanQuery = was[i] end
	return h
end
function K.Build(m, ttype, lv, opts)
	opts = opts or {}
	local old = m:FindFirstChild("UpgradeKit"); if old then old:Destroy() end
	if ttype ~= "Heavy" and ttype ~= "Medium" then return end
	lv = lv or {}
	local function L(id) return lv[id] or 0 end
	local root, tb, hull, tur = geometry(m)
	if not root or #hull == 0 then return end
	local R = root.CFrame
	local kit = Instance.new("Model"); kit.Name = "UpgradeKit"
	-- the hull's extent (from its bigger parts), in root space
	local hx, hz, top = 0.5, 1, 0
	for _, q in hull do
		if q.Size.Magnitude > 0.8 then
			local c = R:ToObjectSpace(q.CFrame)
			local l, h = c.Position, q.Size / 2
			-- the part's half-extent along each root axis
			local ex = math.abs(c.XVector.X) * h.X + math.abs(c.YVector.X) * h.Y + math.abs(c.ZVector.X) * h.Z
			local ez = math.abs(c.XVector.Z) * h.X + math.abs(c.YVector.Z) * h.Y + math.abs(c.ZVector.Z) * h.Z
			hx = math.max(hx, math.abs(l.X) + ex); hz = math.max(hz, math.abs(l.Z) + ez * 0.9); top = math.max(top, l.Y)
		end
	end
	local function P(name, size, cf, col, onTurret, shape, mat)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col
		p.Material = mat or Enum.Material.Metal; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = true
		if shape then p.Shape = shape end
		if opts.Weld then
			p.Anchored = false; p.Massless = true
			local w = Instance.new("WeldConstraint"); w.Part0 = (onTurret and tb) or root; w.Part1 = p; w.Parent = p
		else p.Anchored = true end
		p.Parent = kit
		return p
	end
	-- a frame lying on a surface: Y out of it, Z along `along` (projected onto the surface)
	local function onSurf(pos, n, along)
		local z = (along - n * along:Dot(n)); if z.Magnitude < 1e-3 then z = n:Cross(Vector3.xAxis) end
		z = z.Unit
		return CFrame.fromMatrix(pos, n:Cross(z).Unit * -1, n, z * -1)
	end
	-- one track link: the shoe plate, its centre guide horn and a grouser bar
	local function link(cf, w, onT)
		local l = w * 0.38
		P("Link", Vector3.new(w, 0.07, l), cf * CFrame.new(0, 0.035, 0), LINK, onT)
		P("LinkGrouser", Vector3.new(w * 0.92, 0.06, l * 0.22), cf * CFrame.new(0, 0.09, l * 0.25), LINK:Lerp(Color3.new(0, 0, 0), 0.25), onT)
		P("LinkHorn", Vector3.new(w * 0.12, w * 0.15, l * 0.5), cf * CFrame.new(0, 0.07 + w * 0.075, -l * 0.08), LINK, onT)
		for _, sx in { -1, 1 } do   -- the hinge knuckles at each end
			P("LinkPin", Vector3.new(w * 0.14, l * 0.24, l * 0.24), cf * CFrame.new(sx * w * 0.3, 0.05, -l * 0.5), LINK:Lerp(Color3.new(0, 0, 0), 0.1), onT, Enum.PartType.Cylinder)
		end
	end
	local s = math.clamp(hx / 2, 0.6, 1.3)          -- (kit scaled to the tank's width)

	local PAINT = opts.Paint or m:GetAttribute("HatchPaint") or Color3.fromRGB(84, 88, 66)
	local PLATE = PAINT:Lerp(Color3.new(0, 0, 0), 0.12)
	-- a row of spare links across the upper glacis (straight down onto the front of the hull), n links, row r
	-- the sloped front plate: scanned straight down the centre line, front to back; the run of hits that face
	-- forward-and-up is the glacis (returns its lower and upper z, in root space)
	local function glacisSpan()
		local lo, hi
		for z = -hz * 1.1, 0, 0.06 do
			local h = cast(hull, (R * Vector3.new(0, top + 5, z)), -R.UpVector * (top + 8))
			if h then
				local n = R:VectorToObjectSpace(h.Normal)
				if n.Y > 0.3 and n.Z < -0.3 then lo = lo or z; hi = z elseif lo and z - hi > 0.4 then break end
			end
		end
		return lo, hi
	end
	-- spare links laid in columns up the glacis (the way crews really hung them), with a retaining bar across
	-- the bottom and top rows: `cols` columns, `rows` links high, starting `from` (0..1) of the way up the slope
	local function glacisRow(_, rows, cols, from)
		cols = cols or 2; from = from or 0.3
		local lo, hi = glacisSpan()
		if not lo or hi - lo < 0.3 then lo, hi = -hz * 0.95, -hz * 0.6 end
		local W, PITCH = 0.62 * s, 0.25 * s
		local first, last, ups = {}, {}, {}
		local placed = 0
		for c = 1, cols do
			local x = (c - (cols + 1) / 2) * (W + 0.05)
			local z = lo + (hi - lo) * from
			for r = 1, rows do
				local h = cast(hull, (R * Vector3.new(x, top + 5, z)), -R.UpVector * (top + 8))
				if not h or h.Normal:Dot(R.UpVector) < 0.25 then break end
				local up = (R.UpVector - h.Normal * R.UpVector:Dot(h.Normal)).Unit   -- up the slope
				link(onSurf(h.Position + h.Normal * 0.03, h.Normal, up), W)
				placed += 1
				if c == 1 then first[r] = h; ups[r] = up end
				if c == cols then last[r] = h end
				z += PITCH * math.max(0.3, math.abs(R:VectorToObjectSpace(up).Z))
				if z > hi + 0.05 then break end
			end
		end
		for _, r in { 1, rows } do
			local a, b = first[r], last[r]
			if a and b then
				local n, up = a.Normal, ups[r]
				local pa = a.Position - R.RightVector * W * 0.62
				local pb = b.Position + R.RightVector * W * 0.62
				local mid = (pa + pb) / 2 + n * 0.16
				P("LinkBar", Vector3.new((pb - pa).Magnitude, 0.07, 0.07), CFrame.lookAt(mid, mid + (pb - pa).Unit, n) * CFrame.Angles(0, math.pi / 2, 0), STEEL, false, Enum.PartType.Cylinder)
				for _, e in { pa, pb } do
					P("BarClamp", Vector3.new(0.09, 0.2, 0.12), onSurf(e + n * 0.09, n, up), STEEL)
				end
			end
		end
		return placed
	end
	-- a bolted plate laid on a surface (frame from onSurf), w across, d along
	local function plate(cf, w, d, onT)
		local pl = P("Applique", Vector3.new(w, 0.09, d), cf * CFrame.new(0, 0.045, 0), PLATE, onT)
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			P("Bolt", Vector3.new(0.065, 0.065, 0.065), pl.CFrame * CFrame.new(q[1] * (w / 2 - 0.09), 0.05, q[2] * (d / 2 - 0.09)), BOLT, onT, Enum.PartType.Ball)
		end
		return pl
	end
	-- the turret's sides and cheeks, found by rays at the turret alone (the tracks and fenders never get in the way)
	local function turretSide(sx, zOff, y)
		if not tb or #tur == 0 then return nil end
		local tl = R:PointToObjectSpace(tb.Position)
		return cast(tur, (R * Vector3.new(sx * (hx + 3), y or tl.Y, tl.Z + zOff)), R:VectorToWorldSpace(Vector3.new(-sx, 0, 0)) * (hx + 4))
	end
	local function turretFront(xOff, y)
		if not tb or #tur == 0 then return nil end
		local tl = R:PointToObjectSpace(tb.Position)
		return cast(tur, (R * Vector3.new(tl.X + xOff, y or tl.Y, tl.Z - 6)), R.LookVector * 7)
	end

	if ttype == "Heavy" then
		-- Extra Plating 1: spare links across the glacis; 2: + a bolted appliqué plate on the nose below them;
		-- 3: + appliqué cheek plates on the turret sides (as the KV-1E and late Tigers carried)
		if L("Plating") >= 1 then glacisRow(nil, 4, 3, 0.15) end
		if L("Plating") >= 2 then
			local h = cast(hull, (R * Vector3.new(0, top + 5, -hz * 0.95)), -R.UpVector * (top + 8))
			if h and h.Normal:Dot(R.UpVector) > 0.1 then plate(onSurf(h.Position, h.Normal, -R.LookVector), 1.7 * s, 0.4 * s) end
			-- (and the bolted plates over the hull roof's front corners)
			for _, sx in { -1, 1 } do
				local h2 = cast(hull, (R * Vector3.new(sx * hx * 0.55, top + 5, -hz * 0.55)), -R.UpVector * (top + 8))
				if h2 and h2.Normal:Dot(R.UpVector) > 0.5 then plate(onSurf(h2.Position, h2.Normal, R.LookVector), 0.55 * s, 0.6 * s) end
			end
		end
		if L("Plating") >= 3 then
			for _, sx in { -1, 1 } do
				local h = turretSide(sx, -0.1 * s)
				if h then plate(onSurf(h.Position, h.Normal, R.LookVector), 0.55 * s, 0.85 * s, true) end
			end
		end
		-- Spall Liners: rows of the liners' mounting bolts showing on the turret sides, one more row per level
		for row = 1, L("Spall") do
			for _, sx in { -1, 1 } do
				for k = -2, 2 do
					local tl = tb and R:PointToObjectSpace(tb.Position)
					if tl then
						local h = turretSide(sx, k * 0.22 * s, tl.Y - 0.15 + row * 0.16 * s)
						if h then P("LinerBolt", Vector3.new(0.055, 0.055, 0.055), CFrame.new(h.Position + h.Normal * 0.02), BOLT, true, Enum.PartType.Ball) end
					end
				end
			end
		end
	else
		-- Spare Tracks 1: links across the glacis (Shermans and T-34s carried them there for extra protection);
		-- 2: + links hung on the turret sides
		if L("SpareTracks") >= 1 then glacisRow(nil, 5, 2, 0.35) end
		if L("SpareTracks") >= 2 then
			for _, sx in { -1, 1 } do
				for _, dz in { -0.16, 0.16 } do
					local h = turretSide(sx, dz * s)
					if h then link(onSurf(h.Position + h.Normal * 0.01, h.Normal, R.UpVector), 0.36 * s, true) end
				end
			end
		end
		-- Gunnery drills: ready-round boxes strapped across the engine deck
		for k = 1, L("Gunnery") do
			local x = (k - 2) * 0.62 * s
			local h = cast(hull, (R * Vector3.new(x, top + 3, hz * 0.72)), -R.UpVector * 8)
			if h then
				local cf = onSurf(h.Position, h.Normal, R.LookVector)
				local box = P("AmmoBox", Vector3.new(0.5 * s, 0.24 * s, 0.34 * s), cf * CFrame.new(0, 0.12 * s, 0), WOOD, false, nil, Enum.Material.WoodPlanks)
				P("BoxLid", Vector3.new(0.52 * s, 0.04, 0.36 * s), box.CFrame * CFrame.new(0, 0.12 * s + 0.02, 0), WOOD:Lerp(Color3.new(0, 0, 0), 0.15), false, nil, Enum.Material.WoodPlanks)
				P("Strap", Vector3.new(0.05, 0.27 * s, 0.37 * s), box.CFrame, Color3.fromRGB(70, 60, 44), false, nil, Enum.Material.Fabric)
				P("Stencil", Vector3.new(0.2 * s, 0.1 * s, 0.01), box.CFrame * CFrame.new(0, 0, -0.17 * s - 0.005), Color3.fromRGB(220, 210, 170), false, nil, Enum.Material.SmoothPlastic)
			end
		end
		-- Fire on the move: periscopes on the turret roof, then an armoured sight hood
		if tb and #tur > 0 then
			local tl = R:PointToObjectSpace(tb.Position)
			local spots = { { 0.32, -0.05 }, { -0.3, 0.15 }, { 0.12, -0.35 } }
			for k = 1, math.min(L("Stabilizer"), 3) do
				local sp = spots[k]
				local h = cast(tur, (R * Vector3.new(tl.X + sp[1] * s, tl.Y + 4, tl.Z + sp[2] * s)), -R.UpVector * 8)
				if h then
					local cf = onSurf(h.Position, h.Normal, R.LookVector)
					if k < 3 then
						P("ScopeBase", Vector3.new(0.24 * s, 0.06, 0.2 * s), cf * CFrame.new(0, 0.03, 0), PLATE, true)
						local head = P("Periscope", Vector3.new(0.16 * s, 0.18 * s, 0.12 * s), cf * CFrame.new(0, 0.12 * s, 0), PLATE, true)
						P("ScopeGlass", Vector3.new(0.12 * s, 0.06 * s, 0.01), head.CFrame * CFrame.new(0, 0.02, 0.06 * s + 0.006), Color3.fromRGB(30, 38, 44), true, nil, Enum.Material.Glass)
						P("ScopeGuard", Vector3.new(0.2 * s, 0.03, 0.16 * s), head.CFrame * CFrame.new(0, 0.1 * s, 0.02), STEEL, true)
					else
						local hood = P("SightHood", Vector3.new(0.3 * s, 0.18 * s, 0.34 * s), cf * CFrame.new(0, 0.09 * s, 0), PLATE, true)
						P("SightSlit", Vector3.new(0.2 * s, 0.04, 0.01), hood.CFrame * CFrame.new(0, 0.02, 0.17 * s + 0.006), Color3.fromRGB(20, 22, 22), true)
					end
				end
			end
		end
	end
	-- take on the tank's own paint where it sits on paint (plates and boxes keep their own)
	kit.Parent = m
	return kit
end
return K

local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	JAGDPANTHER - Normandy, August 1944. Inside a dim timber barn, light in thin blades through the boards. Hay piled
	high... and out of the hay, the long 88. The camera drifts along the barrel, out through the doorway into the
	sun: a convoy rolling along the lane below. One by one they're picked off - and they never find where it's coming from.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 88)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 14.2, Brightness = 2.6, Ambient = Color3.fromRGB(78, 72, 64), OutdoorAmbient = Color3.fromRGB(150, 140, 120),
		FogColor = Color3.fromRGB(200, 196, 180), FogStart = 250, FogEnd = 1600, ExposureCompensation = 0, GeographicLatitude = 49,
		Atmosphere = { Density = 0.24, Color = Color3.fromRGB(214, 206, 186), Decay = Color3.fromRGB(140, 120, 100), Haze = 0.9, Glare = 0.4, Offset = 0.1 } })
	S.grade({ Contrast = 0.16, Saturation = -0.08, Tint = Color3.fromRGB(255, 244, 226) })
	-- the barn stands on a rise; the lane runs along the valley 14 studs below
	local LY = -5
	local GRASS = Color3.fromRGB(88, 106, 56)
	K.ground(GRASS, Enum.Material.Grass, nil, LY)
	S.P("Rise", Vector3.new(260, -LY, 80), CFrame.new(O + Vector3.new(0, LY / 2, 10)), GRASS, Enum.Material.Grass)
	K.wedge(Vector3.new(260, -LY, 70), CFrame.new(O + Vector3.new(0, LY / 2, -65)), GRASS, Enum.Material.Grass)
	S.groundAt = function() return O.Y end

	local HAY = Color3.fromRGB(196, 168, 100)
	local WOOD = Color3.fromRGB(104, 88, 70)
	-- THE BARN: timber frame, plank walls with gaps, a big open doorway facing -Z down the slope to the lane
	local B = CFrame.new(O)
	local W, D, H = 16, 22, 9
	local function plankWall(cf, len, h, gapEvery)
		local n = math.floor(len / 0.9)
		for i = 0, n - 1 do
			if not (gapEvery and i % gapEvery == 0) then
				S.P("Plank", Vector3.new(0.85, h, 0.25), cf * CFrame.new(-len / 2 + 0.45 + i * 0.9, h / 2, 0), WOOD:Lerp(Color3.fromRGB(74, 62, 50), rng:NextNumber()), Enum.Material.Wood)
			end
		end
	end
	-- side walls and the back wall (with thin gaps so blades of light come through)
	plankWall(B * CFrame.new(-W / 2, 0, 0) * A3(0, 90, 0), D, H, 6)
	plankWall(B * CFrame.new(W / 2, 0, 0) * A3(0, 90, 0), D, H, 7)
	plankWall(B * CFrame.new(0, 0, D / 2), W, H)
	S.P("BackBoard", Vector3.new(W, H, 0.2), B * CFrame.new(0, H / 2, D / 2 + 0.2), Color3.fromRGB(60, 46, 36), Enum.Material.WoodPlanks)
	-- (outside: a course of rough local stone along the foot of the walls, as Normandy barns have, so from the
	-- lane it reads as an old farm building and not a dark box)
	-- (laid just outside the posts and planks, corners lapped, nothing overlapping)
	for _, w in { { CFrame.new(-W / 2 - 0.55, 0, 0) * A3(0, 90, 0), D + 0.6 }, { CFrame.new(W / 2 + 0.55, 0, 0) * A3(0, 90, 0), D + 0.6 }, { CFrame.new(0, 0, D / 2 + 0.55), W + 1.6 }, { CFrame.new(-W / 2 + 1.85, 0, -D / 2 - 0.55), 5.3 }, { CFrame.new(W / 2 - 1.85, 0, -D / 2 - 0.55), 5.3 } } do
		S.P("Footing", Vector3.new(w[2], 2.2, 0.5), B * w[1] * CFrame.new(0, 1.1, 0), Color3.fromRGB(168, 156, 132), Enum.Material.Cobblestone)
		S.P("FootCap", Vector3.new(w[2], 0.2, 0.5), B * w[1] * CFrame.new(0, 2.3, 0), Color3.fromRGB(140, 128, 108), Enum.Material.Slate)
	end
	-- the slope down to the lane: tussocks, brambles and a few old apple trees, not a bare green ramp
	for _ = 1, 70 do
		local x, z = rng:NextNumber(-120, 120), rng:NextNumber(-98, -32)
		if math.abs(x) > 10 or z < -60 then
			local y = LY + (-LY) * math.clamp((z + 100) / 70, 0, 1)
			local r = rng:NextNumber()
			if r < 0.5 then K.weed(O + Vector3.new(x, y, z), rng:NextNumber(1.6, 2.8))
			elseif r < 0.85 then K.bush(O + Vector3.new(x, y - 0.3, z), rng:NextNumber(2.5, 4.5))
			elseif math.abs(x) > 30 then K.smallTree(O + Vector3.new(x, y, z), rng:NextNumber(8, 11)) end
		end
	end
	-- the front: plank walls either side of the doorway, a lintel beam, one door hanging half open
	plankWall(B * CFrame.new(-W / 2 + 2.25, 0, -D / 2), 4.5, H)
	plankWall(B * CFrame.new(W / 2 - 2.25, 0, -D / 2), 4.5, H)
	plankWall(B * CFrame.new(0, H - 1.6, -D / 2), 7.2, 1.6)
	S.P("Lintel", Vector3.new(8, 0.6, 0.6), B * CFrame.new(0, H - 1.9, -D / 2 - 0.2), Color3.fromRGB(70, 54, 40), Enum.Material.Wood)
	S.P("Door", Vector3.new(3.6, H - 2.2, 0.3), B * CFrame.new(-3.6 - 1.4, (H - 2.2) / 2, -D / 2 - 1.7) * A3(0, -60, 0), WOOD, Enum.Material.WoodPlanks)
	-- posts, the roof (two pitched slopes of old tile, a few holes), the floor of trodden earth and straw
	for _, x in { -W / 2, W / 2 } do for _, z in { -D / 2, 0, D / 2 } do S.P("Post", Vector3.new(0.6, H, 0.6), B * CFrame.new(x, H / 2, z), Color3.fromRGB(70, 54, 40), Enum.Material.Wood) end end
	for _, sx in { -1, 1 } do
		K.wedge(Vector3.new(D + 1.2, 5, W / 2 + 0.8), B * CFrame.new(sx * (W / 4 + 0.2), H + 2.5, 0) * A3(0, sx * 90, 0) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(120, 74, 56), Enum.Material.Slate)
	end
	S.P("Floor", Vector3.new(W, 0.1, D), B * CFrame.new(0, 0.05, 0), Color3.fromRGB(120, 100, 66), Enum.Material.Ground)
	S.P("Loft", Vector3.new(W, 0.3, D), B * CFrame.new(0, H - 0.15, 0), Color3.fromRGB(80, 62, 46), Enum.Material.WoodPlanks)
	for _ = 1, 200 do S.P("Straw", Vector3.new(0.05, 0.05, rng:NextNumber(0.8, 2)), B * CFrame.new(rng:NextNumber(-7, 7), 0.12, rng:NextNumber(-10, 10)) * A3(0, rng:NextNumber(0, 180), 0), HAY:Lerp(Color3.fromRGB(220, 196, 130), rng:NextNumber()), Enum.Material.Wood).CastShadow = false end
	-- hay bales stacked along the walls and up into the loft
	local function bale(cf)
		local b = S.P("Bale", Vector3.new(2.4, 1.1, 1.3), cf, HAY:Lerp(Color3.fromRGB(160, 136, 82), rng:NextNumber()), Enum.Material.SmoothPlastic)
		-- (pressed straw on every face, each bale a little lighter or darker than the next)
		local tint = Color3.fromRGB(255, 246, 226):Lerp(Color3.fromRGB(170, 150, 118), rng:NextNumber(0, 0.6))
		for _, f in Enum.NormalId:GetEnumItems() do
			local t = Instance.new("Texture"); t.Texture = "rbxassetid://18955102175"; t.Face = f; t.Color3 = tint
			t.StudsPerTileU = 2.4; t.StudsPerTileV = 2.4; t.OffsetStudsU = rng:NextNumber(0, 2.4); t.OffsetStudsV = rng:NextNumber(0, 2.4); t.Parent = b
		end
		for _, x in { -0.6, 0.6 } do S.P("Twine", Vector3.new(0.06, 1.14, 1.34), cf * CFrame.new(x, 0, 0), Color3.fromRGB(110, 92, 60), Enum.Material.Fabric) end
		return b
	end
	for row = 0, 4 do for k = 0, 6 do
		bale(B * CFrame.new(W / 2 - 1.4, 0.55 + row * 1.1, -8 + k * 2.6 + (row % 2) * 0.6) * A3(0, 90 + rng:NextNumber(-4, 4), 0))
		if row < 3 then bale(B * CFrame.new(-W / 2 + 1.4, 0.55 + row * 1.1, -2 + k * 2.0) * A3(0, 90 + rng:NextNumber(-4, 4), 0)) end
	end end
	-- dust motes hanging in the light
	S.emitter(CFrame.new(O + Vector3.new(0, 4, 0)), {
		Texture = "rbxassetid://241594419", Color = ColorSequence.new(Color3.fromRGB(255, 240, 200)), LightEmission = 0.6, Size = S.NS(0, 0.06, 1, 0.06),
		Transparency = S.NS(0, 1, 0.3, 0.4, 0.7, 0.4, 1, 1), Lifetime = NumberRange.new(6, 10), Speed = NumberRange.new(0.1, 0.4),
		SpreadAngle = Vector2.new(180, 180), Rate = 0, Acceleration = Vector3.new(0.05, -0.02, 0),
	}, 0)
	local motes = S.emitter(CFrame.new(O + Vector3.new(0, 4, -4)), {
		Texture = "rbxassetid://241594419", Color = ColorSequence.new(Color3.fromRGB(255, 240, 200)), LightEmission = 0.7, Size = S.NS(0, 0.05, 1, 0.05),
		Transparency = S.NS(0, 1, 0.3, 0.3, 0.7, 0.3, 1, 1), Lifetime = NumberRange.new(8, 12), Speed = NumberRange.new(0.1, 0.3),
		SpreadAngle = Vector2.new(180, 180), Rate = 25, Acceleration = Vector3.new(0.04, -0.01, 0),
	})
	motes.Parent.Size = Vector3.new(12, 6, 18); motes.Shape = Enum.ParticleEmitterShape.Box; motes.Enabled = true
	local mk = motes.Parent:Clone(); motes.Parent:Destroy(); mk.Parent = S.folder; mk:FindFirstChildOfClass("ParticleEmitter").Enabled = true

	-- THE JAGDPANTHER, backed into the barn, nose to the doorway, buried in hay: only the barrel shows
	local JP = O + Vector3.new(0, 0, -1.5)
	local J = S.tank("Jagdpanther", CFrame.lookAt(JP, JP + Vector3.new(0, 0, -1)))
	if not J then return end
	local R = J.Turret
	-- a camouflage net thrown over it: one continuous sheet draped over the real shape of the hull (a height map
	-- from rays down onto the deck and the casemate), sagging down over the sides to the floor, olive and brown
	-- in patches, with burlap scrim strips tied into it. The gun pokes out through a gap; strips wound round the
	-- barrel so even the gun reads as part of the heap. The muzzle stays clear.
	local STRAW = Color3.fromRGB(196, 166, 96)
	local function strawCol() return STRAW:Lerp(Color3.fromRGB(150, 122, 70), rng:NextNumber(0, 0.55)):Lerp(Color3.fromRGB(214, 190, 120), rng:NextNumber(0, 0.3)) end
	local function clump(cf, size)
		local p = S.ball("Hay", size, cf, strawCol(), Enum.Material.Fabric)
		p.CastShadow = true
		return p
	end
	-- (the cover is loose HAY forked over a net: pale sun-dried straw on top, going golden and then
	-- grey-brown and damp down the sides and in the folds, where the light doesn't reach)
	local HAYLIT = { Color3.fromRGB(214, 188, 120), Color3.fromRGB(200, 170, 102), Color3.fromRGB(222, 198, 132), Color3.fromRGB(190, 160, 96) }
	local HAYSHADE = Color3.fromRGB(118, 98, 62)
	local SCRIM = { Color3.fromRGB(206, 178, 110), Color3.fromRGB(184, 152, 92), Color3.fromRGB(224, 200, 136), Color3.fromRGB(166, 136, 82), Color3.fromRGB(196, 168, 104) }
	local topY = 0
	local HAYTEX = "rbxassetid://18955102175"
	local BARREL, BARREL_L
	for _, e in (R and R.GunParts or {}) do
		local p = e[1]
		local d = { p.Size.X, p.Size.Y, p.Size.Z }; table.sort(d)
		if p.Transparency < 1 and d[3] > d[2] * 2.2 and (not BARREL_L or d[3] > BARREL_L) then BARREL, BARREL_L = p, d[3] end
	end
	-- (the cover is draped over the hull AND the mantlet casting; only the barrel itself stays out of it)
	local gunSet = {}
	for _, e in (R and R.GunParts or {}) do
		local p = e[1]
		local d = { p.Size.X, p.Size.Y, p.Size.Z }; table.sort(d)
		if p == BARREL or d[3] > d[2] * 2.2 then gunSet[p] = true end
	end
	local hull = {}
	for _, p in J.Model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and not gunSet[p] and p.Name ~= "Link" then p.CanQuery = true; table.insert(hull, p) end
	end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = hull
	local mant = select(1, J.muzzle(R))
	local mantlet = R and R.GunRel and (J.Base * CFrame.new(0, J.Lift or 0, 0) * R.Pivot * R.GunRel).Position or J.Base.Position
	local mantL = J.Base:PointToObjectSpace(mantlet)
	local bx, bz = J.Size.X / 2, J.Size.Z / 2
	-- the height map (J.Base-local), 0.5 studs a cell, two cells of overhang all round
	local G = 0.5
	local x0, z0 = -bx - 2 * G, -bz - 2 * G
	local nx, nz = math.ceil((2 * bx + 4 * G) / G), math.ceil((2 * bz + 4 * G) / G)
	local H = {}
	for i = 0, nx do
		H[i] = {}
		for j = 0, nz do
			local x, z = x0 + i * G, z0 + j * G
			local from = (J.Base * CFrame.new(x, J.Size.Y + 3, z)).Position
			local h = workspace:Raycast(from, -J.Base.UpVector * (J.Size.Y + 4), rp)
			if h then
				local y = J.Base:PointToObjectSpace(h.Position).Y
				if y > 0.2 then H[i][j] = y + 0.14 + rng:NextNumber(0, 0.06) end
			end
		end
	end
	for _, p in hull do p.CanQuery = false end
	for i = 0, nx do for j = 0, nz do if H[i][j] and H[i][j] > topY then topY = H[i][j] end end end
	-- the overhang: past the edge the net falls away steeply to the floor
	for _ = 1, 4 do
		local add = {}
		for i = 0, nx do for j = 0, nz do
			if not H[i][j] then
				local best
				for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local v = H[i + d[1]] and H[i + d[1]][j + d[2]]
					if v and (not best or v > best) then best = v end
				end
				if best then table.insert(add, { i, j, math.max(0.08, best - 1.1) }) end
			end
		end end
		for _, a in add do H[a[1]][a[2]] = a[3] end
	end
	-- a gap where the gun comes out
	-- (a slot only as wide as the barrel's drape, from the mantlet forward, where the barrel comes out of the heap)
	local function hole(x, z) return false end   -- (no gap: the heap covers the mantlet and glacis right up under the barrel)
	local function P(i, j) return J.Base * Vector3.new(x0 + i * G, H[i][j], z0 + j * G) end
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local a, b, c, d = H[i][j], H[i + 1][j], H[i][j + 1], H[i + 1][j + 1]
			local cx, cz = x0 + (i + 0.5) * G, z0 + (j + 0.5) * G
			if a and b and c and d and not hole(cx, cz) then
				local p00, p10, p01, p11 = P(i, j), P(i + 1, j), P(i, j + 1), P(i + 1, j + 1)
				local X = ((p10 + p11) - (p00 + p01)) / 2
				local Z = ((p01 + p11) - (p00 + p10)) / 2
				local up = Z:Cross(X)
				if up.Magnitude > 1e-4 then
					up = up.Unit
					if up:Dot(J.Base.UpVector) < 0 then up = -up end
					local centre = (p00 + p10 + p01 + p11) / 4
					local cf = CFrame.fromMatrix(centre, X.Unit, up)
					-- (big patches of colour, the way the garnish clumps on a real net)
					local n = math.noise(cx * 0.35, cz * 0.35, 3.7)
					-- (colour blends smoothly across the heap - pale straw into gold - never a patchwork of tiles)
					local k = math.clamp(n + 0.5, 0, 1) * (#HAYLIT - 1)
					local i0 = math.clamp(math.floor(k) + 1, 1, #HAYLIT - 1)
					local col = HAYLIT[i0]:Lerp(HAYLIT[i0 + 1], k - (i0 - 1))
					-- (shading: the steeper and lower the hay, the deeper in shadow and the damper it is)
					local hgt = (H[i][j] + H[i + 1][j + 1]) / 2
					local occl = math.clamp(1 - hgt / math.max(topY, 0.5), 0, 1) * 0.55 + (1 - up:Dot(J.Base.UpVector)) * 0.5
					occl = math.clamp(occl, 0, 0.75)
					col = col:Lerp(HAYSHADE, occl):Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.03))
					local panel = S.P("HayCover", Vector3.new(X.Magnitude + 0.05, 0.04, Z.Magnitude + 0.05), cf, col, Enum.Material.SmoothPlastic)
					panel.CastShadow = true
					-- (a photo texture of loose straw on its top, tinted down in the shadowed folds; the world-aligned
					-- offset keeps the straw continuous from one panel to the next)
					local tx = Instance.new("Texture"); tx.Texture = HAYTEX; tx.Face = Enum.NormalId.Top
					tx.StudsPerTileU = 3; tx.StudsPerTileV = 3; tx.OffsetStudsU = -cx % 3; tx.OffsetStudsV = -cz % 3
					tx.Color3 = Color3.fromRGB(255, 248, 232):Lerp(Color3.fromRGB(104, 92, 74), math.clamp(occl * 1.1, 0, 1)):Lerp(Color3.fromRGB(232, 218, 186), math.clamp((n + 0.5) * 0.3, 0, 0.3))
					tx.Parent = panel
					-- loose straw lying on it every which way, a few stalks standing proud of the surface
					if rng:NextNumber() < 0.55 then
						local sc = SCRIM[rng:NextInteger(1, #SCRIM)]:Lerp(HAYSHADE, occl * 0.8)
						local s = S.P("Straw", Vector3.new(0.022, 0.022, rng:NextNumber(0.45, 0.9)),
							cf * CFrame.new(rng:NextNumber(-0.22, 0.22), 0.04, rng:NextNumber(-0.22, 0.22)) * A3(rng:NextNumber(-20, 30), rng:NextNumber(0, 180), rng:NextNumber(-10, 10)),
							sc, Enum.Material.SmoothPlastic)
						s.CastShadow = false
					end
				end
			end
		end
	end
	-- the barrel: hay forked over it like a net thrown across it - a lumpy sleeve over the top and sides, the
	-- loose ends hanging down both sides in ragged fringes with stalks trailing from them, longest and heaviest
	-- at the mantlet where it runs on into the cover on the hull, thinning out towards the muzzle (left clear)
	do
		local barrel, bl = BARREL, BARREL_L
		if barrel then
			local sz = barrel.Size
			local axis = (sz.Z == bl and Vector3.new(0, 0, 1)) or (sz.X == bl and Vector3.new(1, 0, 0)) or Vector3.new(0, 1, 0)
			local tip = barrel.CFrame:PointToObjectSpace(mant)
			local sign = tip:Dot(axis) > 0 and 1 or -1
			local ax = axis * sign
			local rad = math.min(sz.X, sz.Y, sz.Z) * 0.5
			-- (straight down in the world, in the barrel's own frame: the fringes hang under gravity)
			local downL = barrel.CFrame:VectorToObjectSpace(-Vector3.yAxis)
			local u = (-downL - ax * (-downL):Dot(ax)).Unit          -- "up" round the barrel
			local v = ax:Cross(u).Unit                              -- across it
			local list, rels = {}, {}
			local function add(p, rel) table.insert(list, p); table.insert(rels, rel) end
			local function tex(p, face, tint)
				local tx = Instance.new("Texture"); tx.Texture = HAYTEX; tx.Face = face; tx.Color3 = tint
				tx.StudsPerTileU = 1.6; tx.StudsPerTileV = 1.6; tx.OffsetStudsU = rng:NextNumber(0, 1.6); tx.OffsetStudsV = rng:NextNumber(0, 1.6)
				tx.Parent = p
			end
			local LIT, SHD = Color3.fromRGB(255, 246, 226), Color3.fromRGB(118, 104, 82)
			local T0, T1, STEP = -0.95, 0.4, 0.045
			-- (behind the barrel's root the drape swells out over the round cast mantlet, so it is buried too)
			local MR = 0
			for _, e in (R and R.GunParts or {}) do
				local gp = e[1]
				if gp ~= barrel and gp.Transparency < 1 then
					local d = { gp.Size.X, gp.Size.Y, gp.Size.Z }; table.sort(d)
					if d[3] < d[2] * 2.2 then MR = math.max(MR, d[2] * 0.5) end
				end
			end
			MR = math.clamp(MR * 1.12 + 0.05, rad + 0.2, rad + 0.75)
			-- (the barrel's root meets the mantlet a little before the barrel part ends: start swelling there)
			local function swell(t) return math.clamp((-0.44 - t) / 0.1, 0, 1) end
			local t = T0
			while t < T1 do
				local k = (t - T0) / (T1 - T0)                       -- 0 at the mantlet, 1 at the end of the drape
				local segL = STEP * bl * 1.18
				local c = ax * (t + STEP / 2) * bl
				local bulge = (1 - k) * 0.025 + swell(t) * (MR - rad)
				-- the sleeve: panels round the top and sides of the barrel
				local A0 = math.rad(118 - k * 18 + swell(t) * 18)
				local nA = 10
				for a = 0, nA do
					local ang = -A0 + (2 * A0) * a / nA
					local out = u * math.cos(ang) + v * math.sin(ang)
					local r = rad + 0.022 + bulge + math.noise(t * 9, ang * 1.3, 4.2) * 0.012
					local tang = ax:Cross(out).Unit
					local rel = CFrame.fromMatrix(c + out * r, tang, out)
					local w = 2 * math.pi * r * (2 * A0 / (2 * math.pi)) / nA * 1.12
					local p = S.P("BarrelHay", Vector3.new(w, 0.025, segL), barrel.CFrame * rel, HAYLIT[rng:NextInteger(1, #HAYLIT)], Enum.Material.SmoothPlastic)
					-- (lit on top, falling into shadow down the sides)
					tex(p, Enum.NormalId.Top, LIT:Lerp(SHD, math.clamp((1 - math.cos(ang)) * 0.45 + rng:NextNumber(0, 0.12), 0, 0.8)))
					p.CastShadow = true
					add(p, rel)
				end
				-- the fringes: ragged hanging ends on both sides, longer near the mantlet, a gap here and there
				for _, sd in { -1, 1 } do
					if rng:NextNumber() < 0.9 - k * 0.35 then
						local ang = sd * A0
						local out = u * math.cos(ang) + v * math.sin(ang)
						local r = rad + 0.022 + bulge
						local edge = c + out * r
						local side = (v * sd)
						local Lh = (0.2 + 0.5 * (1 - k)) * rng:NextNumber(0.45, 1.25)
						local ctr = edge + downL * (Lh / 2) + side * rng:NextNumber(0.0, 0.04)
						-- (the hanging sheet: X along the barrel, its faces outward/inward, its length straight down)
						local zv = ax:Cross(side).Unit
						if zv:Dot(downL) < 0 then zv = -zv end
						local rel = CFrame.fromMatrix(ctr, ax, zv:Cross(ax).Unit) * A3(rng:NextNumber(-6, 6), 0, 0)
						local p = S.P("BarrelFringe", Vector3.new(segL * rng:NextNumber(0.8, 1.15), 0.035, Lh), barrel.CFrame * rel, HAYLIT[rng:NextInteger(1, #HAYLIT)], Enum.Material.SmoothPlastic)
						local tint = LIT:Lerp(SHD, rng:NextNumber(0.35, 0.65))
						tex(p, Enum.NormalId.Top, tint); tex(p, Enum.NormalId.Bottom, tint:Lerp(SHD, 0.3))
						p.CastShadow = true
						add(p, rel)
						-- stalks trailing from the ragged bottom edge
						for _ = 1, rng:NextInteger(2, 4) do
							local sl = rng:NextNumber(0.15, 0.4)
							local bot = ctr + downL * (Lh / 2 + sl / 2 - 0.04) + ax * rng:NextNumber(-segL / 2, segL / 2)
							local srel = CFrame.lookAt(bot, bot + downL) * A3(rng:NextNumber(-14, 14), rng:NextNumber(-14, 14), 0)
							local st = S.P("BarrelStalk", Vector3.new(0.022, 0.022, sl), barrel.CFrame * srel, SCRIM[rng:NextInteger(1, #SCRIM)]:Lerp(HAYSHADE, rng:NextNumber(0.2, 0.5)), Enum.Material.SmoothPlastic)
							st.CastShadow = false
							add(st, srel)
						end
					end
				end
				-- a few stalks lying loose on top
				if rng:NextNumber() < 0.6 then
					local at = c + u * (rad + 0.04 + bulge) + v * rng:NextNumber(-0.05, 0.05)
					local srel = CFrame.lookAt(at, at + (ax + v * rng:NextNumber(-0.25, 0.25)).Unit, u)
					local st = S.P("BarrelStalk", Vector3.new(0.022, 0.022, rng:NextNumber(0.3, 0.55)), barrel.CFrame * srel, SCRIM[rng:NextInteger(1, #SCRIM)], Enum.Material.SmoothPlastic)
					st.CastShadow = false
					add(st, srel)
				end
				t += STEP
			end
			-- the drape's last ragged edge towards the muzzle: loose stalks pointing forward
			for _ = 1, 14 do
				local ang = rng:NextNumber(-1.9, 1.9)
				local out = u * math.cos(ang) + v * math.sin(ang)
				local at = ax * T1 * bl + out * (rad + 0.02)
				local srel = CFrame.lookAt(at, at + (ax + out * rng:NextNumber(0, 0.15)).Unit, out)
				local st = S.P("BarrelStalk", Vector3.new(0.022, 0.022, rng:NextNumber(0.2, 0.45)), barrel.CFrame * srel, SCRIM[rng:NextInteger(1, #SCRIM)], Enum.Material.SmoothPlastic)
				st.CastShadow = false
				add(st, srel)
			end
			-- tied down with twine at two points so it doesn't blow off when it fires
			for _, tt in { -0.4, -0.08 } do
				local rel = CFrame.lookAt(ax * tt * bl, ax * tt * bl + ax) * A3(0, 90, 0)
				local tw = S.P("Twine", Vector3.new(0.035, (rad + 0.05) * 2, (rad + 0.05) * 2), barrel.CFrame * rel, Color3.fromRGB(92, 74, 50), Enum.Material.Fabric)
				tw.Shape = Enum.PartType.Cylinder; tw.CastShadow = false
				add(tw, rel)
			end
			S.every(function()
				if not barrel.Parent then return end
				local cfs = {}
				for i, r in rels do cfs[i] = barrel.CFrame * r end
				workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end)
		end
	end
	-- hay in front of the barn: two stacks either side of the doorway and loose heaps along the front, clear of the
	-- line of fire out of the door
	for _, sx in { -1, 1 } do
		S.haystack(O + Vector3.new(sx * rng:NextNumber(12, 14), 0, -D / 2 - rng:NextNumber(6, 10)), rng, nil, { small = true })
		S.haystack(O + Vector3.new(sx * rng:NextNumber(21, 24), 0, -D / 2 - rng:NextNumber(4, 8)), rng, nil, { small = true })
		for k = 0, 4 do
			local p = O + Vector3.new(sx * rng:NextNumber(5.5, 12), 0, -D / 2 - rng:NextNumber(1.2, 5))
			local w = rng:NextNumber(1.6, 3)
			clump(CFrame.new(p + Vector3.new(0, 0.25, 0)) * A3(0, rng:NextNumber(0, 360), 0), Vector3.new(w, rng:NextNumber(0.7, 1.4), w * rng:NextNumber(0.7, 1.1)))
			for _ = 1, 14 do
				local q = p + Vector3.new(rng:NextNumber(-w, w) * 0.7, rng:NextNumber(0.05, 0.6), rng:NextNumber(-w, w) * 0.7)
				S.P("Strand", Vector3.new(0.035, 0.035, rng:NextNumber(0.6, 1.4)), CFrame.new(q) * A3(rng:NextNumber(-40, 40), rng:NextNumber(0, 180), rng:NextNumber(-40, 40)), strawCol(), Enum.Material.Fabric).CastShadow = false
			end
		end
	end

	-- THE LANE below: hedges, an orchard, and the convoy coming along it from the left
	local LZ = -150
	S.P("Lane", Vector3.new(800, 0.1, 7), CFrame.new(O + Vector3.new(0, LY + 0.05, LZ)), Color3.fromRGB(122, 102, 74), Enum.Material.Ground)
	K.hedge(O + Vector3.new(-300, LY, LZ - 6), O + Vector3.new(300, LY, LZ - 6), { away = Vector3.new(0, 0, -1), oaks = 0.15 })
	-- (no hedge on the near side along the killing ground below the barn: the gunner - and we - see the whole column)
	for x = -300, 300, 60 do if x < -150 or x > 20 then K.hedge(O + Vector3.new(x, LY, LZ + 6), O + Vector3.new(x + 22, LY, LZ + 6), { away = Vector3.new(0, 0, 1), oaks = 0.05 }) end end
	K.wood(-300, 300, -380, -200, 90, { h = { 24, 34 }, y = LY })
	for row = 0, 3 do for col = 0, 5 do K.smallTree(O + Vector3.new(col * 12 + 50, 0, 36 - row * 12), rng:NextNumber(9, 11)) end end
	for _ = 1, 8 do S.haystack(O + Vector3.new(rng:NextNumber(-140, 140), LY, rng:NextNumber(-140, -112)), rng) end
	K.wood(-130, -40, -20, 50, 20, { h = { 22, 30 } })
	S.house(CFrame.new(O + Vector3.new(26, 0, 6)) * A3(0, 90, 0), 18, 10, 6, rng, { Wall = Color3.fromRGB(190, 176, 150), Roof = Color3.fromRGB(110, 76, 56), Smoke = true })
	-- the valley has seen fighting already: shell holes in the meadows either side of the lane, a burnt-out
	-- jeep-sized wreck, the barrage rumbling on the far ridge
	K.battlefield({ At = O + Vector3.new(0, LY, LZ), Y = O.Y + LY, R0 = 10, R1 = 130, Craters = 16, Debris = 16, Wrecks = { "M4A1" }, Columns = 3,
		Dir = Vector3.new(0, 0, -1), Barrage = { Min = 3, Max = 7, Vol = 0.35 }, Ash = false,
		Keep = function(p) local z = p.Z - (O.Z + LZ); return math.abs(z) > 12 and p.Z < O.Z - 80 and not K.lane(p, O + Vector3.new(15, 0, -21), O + Vector3.new(-36, 0, LZ), 8) end })
	-- the convoy: a Sherman leading, trucks and a halftrack behind, another Sherman at the tail
	local ids = { "M4A1", "Truck", "M3GMC", "Truck", "M4S" }
	local CONVOY = {}
	-- (already rolling into view when we come out of the barn - no long wait on an empty lane)
	local cx = -70
	for i, id in ids do
		local V = S.tank(id == "Truck" and "ZiS5Truck" or id, CFrame.new())
		if V then table.insert(CONVOY, { V = V, id = id, x = cx - (i - 1) * 16, z = 0, h = 0, v = 4.5, dead = false }) end
	end
	S.every(function(dt)
		for i, c in CONVOY do
			if not c.dead then
				local want
				if c.scatter then
					-- swing toward its own escape heading and go for it (or back up hard, the tail Sherman)
					c.h += math.clamp(c.scatter.h - c.h, -1.2 * dt, 1.2 * dt)
					want = c.z > 26 and 0 or c.scatter.v
				else
					local ahead = CONVOY[i - 1]
					want = 5.5
					-- (once the lead is hit the column concertinas up behind the wreck)
					if ahead and not ahead.scatter and ahead.x - c.x < (CONVOY[1].dead and 9.5 or 13) then want = 0 end
				end
				c.v += math.clamp(want - c.v, -6 * dt, 2.5 * dt)
				c.x += math.cos(c.h) * c.v * dt
				c.z += math.sin(c.h) * c.v * dt
				-- (keep out of the far hedge and off the slope up to the barn)
				c.z = math.clamp(c.z, -3, 34)
			end
			local p = O + Vector3.new(c.x, LY, LZ + c.z)
			local fwd = Vector3.new(math.cos(c.h), 0, math.sin(c.h))
			if not c.dead then c.V.place(CFrame.lookAt(p, p + (c.v >= 0 and fwd or fwd))) end
		end
	end)
	-- the order to scatter: each vehicle its own way off the lane, into the meadow, or reversing back the way it came
	-- (they swing off the road toward the dead ground at the foot of the slope - straight into the 88's arc:
	-- the barn is the one place nobody looks)
	local function scatter()
		for i, c in CONVOY do
			if not c.dead then
				local tx, tz = rng:NextNumber(-8, 8), rng:NextNumber(18, 30)
				local pl = { h = math.atan2(tz - c.z, tx - c.x), v = rng:NextNumber(3, 4.2) }
				SCN.delay(rng:NextNumber(0, 0.8), function() c.scatter = pl end)
			end
		end
	end
	local convoyEng = S.sound(K.ENG.Sherman, O + Vector3.new(-200, LY + 2, LZ), 0.5, 0.9, true, 200)
	S.every(function() if convoyEng.Parent and CONVOY[1] then convoyEng.Parent.CFrame = CFrame.new(CONVOY[1].V.Base.Position) end end)

	local say = K.voices({
		wait = { "COMMANDER", "Wait. Let them come... Let them all come into the open." },
		lead = { "COMMANDER", "The lead Sherman. Fire." },
		next = { "COMMANDER", "The last one. Bottle them up." },
		load = { "LOADER", "Loaded!" },
		trucks = { "COMMANDER", "Now the trucks. Take your time." },
		amer = { "AMERICAN", "Where's it coming from?! Anybody see it?!" },
		amer2 = { "AMERICAN", "Get off the road! Get off the road!" },
	}, {
		COMMANDER = { Id = "1", Speed = 0.95, Pitch = -3 }, LOADER = { Id = "7", Speed = 1.1, Pitch = -1 },
		AMERICAN = { Id = "5", Speed = 1.25, Pitch = 1, Radio = false, Vol = 1.1 },
	})
	-- the gun only bears through the doorway: a target is taken only once it is inside the casemate's arc
	-- (the Jagdpanther can't swing round in the barn), and the shot leaves along the barrel, out of the door
	local LIM = math.rad(math.min(J.Lim and J.Lim[1] or 11, J.Lim and J.Lim[2] or 11) * 0.75)
	local function bearing(c)
		local l = J.Base:PointToObjectSpace(c.V.Base.Position)
		return math.atan2(-l.X, -l.Z)
	end
	local function inArc(c) return c and not c.dead and math.abs(bearing(c)) < LIM end
	local function waitArc(c, maxT)
		local t = 0
		while c and not c.dead and not inArc(c) and t < (maxT or 6) do S.wait(0.05); t += 0.05 end
		return inArc(c)
	end
	local function shoot(c, he)
		if not c or c.dead then return end
		if not waitArc(c) then
			-- (out of the arc: take whoever is in it instead)
			c = nil
			for _, d in CONVOY do if inArc(d) then c = d; break end end
			if not c then return end
		end
		local tgt = c.V.Base.Position + Vector3.new(0, c.V.Size.Y * 0.5, 0)
		if J.__aimStop then J.__aimStop() end
		local _, st = K.traverse(J, function() return c.V.Base.Position + Vector3.new(0, c.V.Size.Y * 0.5, 0) end, 0.25, R)
		J.__aimStop = st
		S.wait(0.9)
		tgt = c.V.Base.Position + Vector3.new(0, c.V.Size.Y * 0.5, 0)
		local mp = K.fire(J, 88, { K = 1.4, Rock = 0.6, Rig = R, Smoke = 0.35, Dust = Color3.fromRGB(176, 150, 100) })
		-- the blast blows hay and dust off the tank and out through the doorway
		S.smoke(O + Vector3.new(0, 2, -D / 2 - 1), 8, 2.4, Color3.fromRGB(196, 176, 130), 6, 3, Vector3.new(0, 0.2, -1), 40)
		S.emitter(CFrame.lookAt(J.Base.Position + Vector3.new(0, 3, 0), J.Base.Position + Vector3.new(0, 4, -10)), {
			Color = ColorSequence.new(HAY), Size = S.NS(0, 0.25, 1, 0.2), Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(4, 12),
			SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, -6, 0), Drag = 2, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-300, 300), LightInfluence = 1,
		}, 60)
		S.wait(0.1)
		SCN.spawn(function()
			S.tracer(mp, tgt, Color3.fromRGB(255, 150, 90), 900, 0.3)
			c.dead = true
			K.kill(c.V)
		end)
	end

	-- 1. inside the barn: blades of light, dust, the hay... the barrel
	S.fov(40)
	S.focus(5, 3)
	local mp0 = select(1, J.muzzle(R))
	-- (dimmer inside the barn: the camera starts in the shade)
	local Lg = game:GetService("Lighting")
	local amb0, oamb0 = Lg.Ambient, Lg.OutdoorAmbient
	Lg.Ambient = Color3.fromRGB(40, 36, 32); Lg.OutdoorAmbient = Color3.fromRGB(80, 74, 64)
	SCN.delay(7, function() SCN.tween(Lg, TweenInfo.new(3), { Ambient = amb0, OutdoorAmbient = oamb0 }) end)
	local b0 = CFrame.lookAt(O + Vector3.new(-6.4, 3.4, 9), O + Vector3.new(0, 2.4, -5))
	local b1 = CFrame.lookAt(O + Vector3.new(-4.6, 3.0, -6.5), mp0 + Vector3.new(0, 0, -3))
	S.camCF = b0
	S.unblack(1.6)
	K.card({ "NORMANDY", "August 1944" }, 4.5)
	S.camMove(b0, b1, 5, "inout")
	local l = say("wait")
	-- 2. along the barrel, out through the doorway into the light: the lane, the convoy coming
	S.focus(150, 120)
	local out0 = b1
	local out1 = CFrame.lookAt(mp0 + Vector3.new(0.8, 0.9, -6), O + Vector3.new(-62, LY + 2, LZ))
	S.camMove(out0, out1, 4.5, "inout")
	S.fov(34, 2)
	S.wait(math.max(0.5, l - 9))
	-- (the convoy rolls on into the killing ground)
	while CONVOY[1] and CONVOY[1].x < -16 do S.wait(0.05) end
	-- 2b. down on the lane, riding alongside the lead Sherman: the commander up in his hatch, the hill and the
	-- barn small and quiet over his shoulder
	local lead = CONVOY[1]
	S.fov(44)
	S.focus(9, 40)
	local trk = S.every(function()
		if not lead or lead.dead or not lead.V.Base then return end
		local p = lead.V.Base.Position
		S.camCF = CFrame.lookAt(p + Vector3.new(12, 1.5, -2.6), p + Vector3.new(0, 1.9, 2.2))
	end)
	l = say("lead")
	S.wait(math.max(2.8, l * 0.8))
	trk()
	-- 3. from the slope below the barn: the long barrel nosing out of the dark doorway through the hay - and it fires
	S.fov(36)
	S.focus(13, 9)
	local d0 = CFrame.lookAt(O + Vector3.new(-6, 1.3, -D / 2 - 11.5), O + Vector3.new(0.4, 2.8, -D / 2))
	S.camCF = d0
	SCN.spawn(function() S.camMove(d0, CFrame.lookAt(O + Vector3.new(-5.2, 1.1, -D / 2 - 10.5), O + Vector3.new(0.4, 2.9, -D / 2)), 3.2, "linear") end)
	shoot(lead)
	-- (hold on the doorway: the flash, the hay and dust blown out of it)
	S.wait(1.0)
	-- 4. down on the lane: the lead tank brewing up, the column jamming up behind it, nobody knows where it came from
	scatter()
	S.fov(44)
	S.focus(20, 14)
	local lx = lead.x
	local lane0 = CFrame.lookAt(O + Vector3.new(lx - 20, LY + 1.5, LZ + 13), O + Vector3.new(lx - 6, LY + 2.2, LZ))
	S.camCF = lane0
	SCN.spawn(function() S.camMove(lane0, CFrame.lookAt(O + Vector3.new(lx - 23, LY + 1.9, LZ + 12), O + Vector3.new(lx - 9, LY + 2.4, LZ)), 5, "linear") end)
	l = say("amer")
	-- they hose the far hedgerow blind: the halftrack's quad fifties, the Shermans' machine guns
	local blind = true
	SCN.spawn(function()
		while blind and S.folder.Parent do
			for _, c in CONVOY do
				if not c.dead and rng:NextNumber() < 0.6 then
					local from = c.V.Base.Position + Vector3.new(0, c.V.Size.Y * 0.8, 0)
					S.sound(SND.MG, from, 0.4, rng:NextNumber(0.95, 1.15), false, 120)
					for _ = 1, 6 do
						SCN.spawn(S.tracer, from, O + Vector3.new(c.x + rng:NextNumber(-30, 30), LY + rng:NextNumber(0, 6), LZ - rng:NextNumber(10, 60)), Color3.fromRGB(255, 120, 90), 600, 0.14)
						task.wait(0.07)
					end
				end
			end
			task.wait(rng:NextNumber(0.3, 0.8))
		end
	end)
	S.wait(l + 0.2)
	-- their turrets swing the wrong way - toward the hedges on the far side
	for i, c in CONVOY do
		-- (the M3 GMC's gun sits on a pedestal with only a narrow arc - it can't swing round like a turret)
		if not c.dead and c.V.Turret and c.id ~= "M3GMC" then K.traverse(c.V, O + Vector3.new(c.x + rng:NextNumber(-40, 40), LY + 2, LZ - 120), 0.5) end
	end
	S.wait(0.6)
	-- 4. back in the barn: the tail Sherman
	S.fov(38)
	S.focus(6, 4)
	local tail = CONVOY[#CONVOY]
	local bb = CFrame.lookAt(J.Base.Position + Vector3.new(2.6, 4.6, 5.0), tail and tail.V.Base.Position or O + Vector3.new(0, LY + 2, LZ))
	S.camCF = bb
	l = say("next")
	S.wait(l * 0.7)
	shoot(CONVOY[#CONVOY])
	S.wait(1.0)
	say("load")
	S.sound(SND.Clang, J.Base.Position + Vector3.new(0, 2, 0), 0.5, 0.9, false, 30)
	S.wait(1.4)
	-- 5. the trucks, one after another, seen from the lane
	S.fov(40)
	S.focus(30, 20)
	local t0 = CFrame.lookAt(O + Vector3.new(34, LY + 2.6, LZ + 2), O + Vector3.new(0, LY + 2, LZ + 20))
	S.camCF = t0
	SCN.spawn(function() S.camMove(t0, CFrame.lookAt(O + Vector3.new(36, LY + 3, LZ + 4), O + Vector3.new(-2, LY + 2, LZ + 22)), 6, "linear") end)
	say("amer2")
	S.wait(0.6)
	for i = 2, #CONVOY - 1 do
		if CONVOY[i] and not CONVOY[i].dead then shoot(CONVOY[i]); S.wait(0.8) end
	end
	blind = false
	-- 6. the barn on its hill, peaceful in the sun; a curl of smoke from the doorway
	S.fov(36)
	S.focus(140, 80)
	local f0 = CFrame.lookAt(O + Vector3.new(-30, LY + 3, LZ + 3), O + Vector3.new(0, 4, 0))
	S.camCF = f0
	SCN.spawn(function() S.camMove(f0, CFrame.lookAt(O + Vector3.new(-34, LY + 3.3, LZ + 2.5), O + Vector3.new(0, 4, 0)), 4, "linear") end)
	local w = S.smoke(O + Vector3.new(0, 3, -D / 2 - 1), 0, 1.5, Color3.fromRGB(196, 186, 170), 1.5, 5, Vector3.new(0, 1, -0.3), 20); w.Rate = 4; w.Enabled = true
	S.wait(3.2)
	S.black(1.0)
	K.silence()
	S.wait(0.4)
end

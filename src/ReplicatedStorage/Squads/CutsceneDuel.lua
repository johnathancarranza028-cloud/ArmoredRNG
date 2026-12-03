--[[
	CutsceneDuel — the "one shot" film shared by the IS-2 and Tiger legendary scenes (a documentary-style duel):
	 1. An enemy gun in the treeline fires first: the camera skims low through the grass beside it, then rides the
	    round over the meadow - it falls short, a geyser of earth in front of our tank.
	 2. Our tank in the tall grass by the village: two slow hero shots, and the turret swings round onto the enemy
	    until the barrel points straight down the lens.
	 3. A long, slow push right into the muzzle until the bore fills the frame... a glow deep inside it.
	 4. Fire - and time all but stops: the round leaves the muzzle through its own fireball, its name and figures
	    (type, calibre, mass, muzzle velocity) beside it.
	 5. Still in slow motion it streaks past a tree trunk toward the enemy.
	 6. From straight above the enemy: the strike, the fireball, black smoke boiling up into the lens.
	 7. Down in the grass: the wreck burning.
	cfg: { Seed, Hero, HeroCal, Foe, FoeCal, Shell = { Name, Type, Cal, Mass, Vel, Body, Band, Band2, Nose, BoreK },
	       Place = { line1, line2 }, Look = "summer" | "golden", Church = "spire" | "onion" }
]]
return function(S, X, cfg)
	local K = require(script.Parent.CutsceneKit)(S, X, cfg.Seed or 1944)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local Y = Vector3.yAxis
	local golden = cfg.Look == "golden"

	-- ===================================== the look =====================================
	if golden then
		S.light({ ClockTime = 17.3, Brightness = 2.1, Ambient = Color3.fromRGB(104, 94, 80), OutdoorAmbient = Color3.fromRGB(150, 136, 112),
			FogColor = Color3.fromRGB(206, 190, 160), FogStart = 110, FogEnd = 850, ExposureCompensation = 0, GeographicLatitude = 51,
			Atmosphere = { Density = 0.32, Color = Color3.fromRGB(216, 196, 160), Decay = Color3.fromRGB(150, 120, 90), Haze = 1.6, Glare = 0.5, Offset = 0.1 } })
		S.grade({ Contrast = 0.14, Saturation = 0.02, Tint = Color3.fromRGB(255, 240, 216) })
	else
		S.light({ ClockTime = 13.6, Brightness = 2.6, Ambient = Color3.fromRGB(122, 120, 108), OutdoorAmbient = Color3.fromRGB(168, 164, 148),
			FogColor = Color3.fromRGB(214, 214, 200), FogStart = 120, FogEnd = 900, ExposureCompensation = 0.25, GeographicLatitude = 53,
			Atmosphere = { Density = 0.3, Color = Color3.fromRGB(214, 214, 198), Decay = Color3.fromRGB(140, 136, 116), Haze = 1.4, Glare = 0.3, Offset = 0.1 } })
		S.grade({ Contrast = 0.1, Saturation = 0.08, Brightness = 0.03, Tint = Color3.fromRGB(255, 250, 232) })
	end
	-- (the ground a touch darker than the grass clumps, so their square bases melt into it)
	local GREEN = golden and Color3.fromRGB(104, 104, 58) or Color3.fromRGB(56, 84, 38)
	K.ground(GREEN, Enum.Material.Grass, nil, nil, { Tufts = false })
	S.groundAt = function() return O.Y end

	-- ===================================== the layout =====================================
	-- our tank at O, hull facing +X; the enemy at the edge of a wood off to the north-east, facing it
	local HP = O
	local GP = O + Vector3.new(60, 0, -95)
	local fwd = ((HP - GP) * Vector3.new(1, 0, 1)).Unit          -- the enemy's forward (toward us)
	local fside = fwd:Cross(Y).Unit
	local I = S.tank(cfg.Hero, CFrame.lookAt(HP, HP + Vector3.new(1, 0, 0)))
	if not I then return end
	local F = S.tank(cfg.Foe, CFrame.lookAt(GP, GP + fwd))
	if not F then return end
	-- (a few models are built back to front - gun toward +Z: turn those round so the gun leads)
	for _, T in { I, F } do
		local sum, n = Vector3.zero, 0
		for _, e in (T.Turret and T.Turret.GunParts or {}) do if e[1].Transparency < 1 then sum += e[1].Position; n += 1 end end
		if n > 0 and T.Base:PointToObjectSpace(sum / n).Z > 0.3 then T.place(T.Base * CFrame.Angles(0, math.pi, 0)) end
	end
	local hitPt = GP + Vector3.new(0, F.Size.Y * 0.42, 0) + fwd * (F.Size.Z * 0.3)
	local missPt = HP - fwd * 9 + fside * 2

	-- the line the round will fly: from (about) our muzzle to the enemy; a tree stands just beside it near the end
	local ring0 = I.Base.Position + Vector3.new(0, I.Size.Y * 0.72, 0)
	local dirS0 = (hitPt - ring0).Unit
	local perpS = dirS0:Cross(Y).Unit
	local treeAt = hitPt - dirS0 * 11
	treeAt = Vector3.new(treeAt.X, O.Y, treeAt.Z) + perpS * 1.25
	local function nearLine(p, w, a, b) return K.lane(p, a or ring0, b or hitPt, w) end
	-- where the camera goes (kept clear of grass, so it frames the shot instead of filling it)
	local c0 = GP - fwd * 3 + fside * 7.5 + Vector3.new(0, 1.1, 0)
	local c1 = GP + fwd * 9 + fside * 6.5 + Vector3.new(0, 1.2, 0)
	local a0 = HP + Vector3.new(15, 1.9, -9)
	local a1 = HP + Vector3.new(13.5, 2.1, -5.5)
	local b0 = HP + Vector3.new(-7, 1.6, -11.5)
	local b1 = HP + Vector3.new(4, 1.7, -12)
	local e0 = GP + fside * 17 + fwd * 4 + Vector3.new(0, 1.1, 0)
	local e1 = GP + fside * 15.5 + fwd * 1.5 + Vector3.new(0, 1.2, 0)
	local LANES = { { c0, c1 }, { a0, a1 }, { b0, b1 }, { e0, e1 } }
	local function inLane(p) for _, l in LANES do if K.lane(p, l[1], l[2], 2.2) then return true end end; return false end

	-- ===================================== the set =====================================
	-- the village behind our tank (south-west): log houses, a church, a fence, orchard trees
	local LOG = Color3.fromRGB(122, 94, 68)
	local ROOF = golden and Color3.fromRGB(150, 128, 86) or Color3.fromRGB(92, 82, 70)
	for _, h in { { -16, 30, 14 }, { -44, 26, -8 }, { 4, 44, 6 }, { -60, 52, 20 }, { -28, 62, -14 } } do
		pcall(S.house, CFrame.new(O + Vector3.new(h[1], 0, h[2])) * A3(0, h[3], 0), rng:NextNumber(13, 16), rng:NextNumber(8, 10), rng:NextNumber(5.5, 6.5), rng,
			{ Wall = LOG, Roof = ROOF, Mat = Enum.Material.WoodPlanks })
	end
	local CH = CFrame.new(O + Vector3.new(-34, 0, 78)) * A3(0, 25, 0)
	if cfg.Church == "onion" then
		S.onionChurch(CH, Color3.fromRGB(214, 206, 190))
	else
		-- a village church: whitewashed nave, a square tower and a tall slate spire
		local wall = Color3.fromRGB(214, 208, 196)
		S.P("Nave", Vector3.new(9, 7, 15), CH * CFrame.new(0, 3.5, 0), wall, Enum.Material.Concrete)
		S.W("NaveRoof", Vector3.new(9.8, 3.4, 7.5), CH * CFrame.new(0, 8.7, -3.75), Color3.fromRGB(110, 60, 48), Enum.Material.Slate)
		S.W("NaveRoof", Vector3.new(9.8, 3.4, 7.5), CH * CFrame.new(0, 8.7, 3.75) * A3(0, 180, 0), Color3.fromRGB(110, 60, 48), Enum.Material.Slate)
		S.P("Tower", Vector3.new(4.6, 16, 4.6), CH * CFrame.new(0, 8, 9.8), wall, Enum.Material.Concrete)
		S.P("Belfry", Vector3.new(1.2, 2.2, 0.1), CH * CFrame.new(0, 13, 12.15), Color3.fromRGB(30, 28, 26), Enum.Material.Concrete)
		S.cone("Spire", 5.2, 11, CH * CFrame.new(0, 21.5, 9.8), Color3.fromRGB(70, 74, 80), Enum.Material.Slate)
		S.P("Cross", Vector3.new(0.2, 2.4, 0.2), CH * CFrame.new(0, 28.2, 9.8), Color3.fromRGB(60, 56, 50), Enum.Material.Metal)
		S.P("CrossBar", Vector3.new(1.2, 0.2, 0.2), CH * CFrame.new(0, 28.6, 9.8), Color3.fromRGB(60, 56, 50), Enum.Material.Metal)
	end
	S.fence(O + Vector3.new(-15, 0, 9), O + Vector3.new(13, 0, 12), rng, true)
	S.fence(O + Vector3.new(-15, 0, 9), O + Vector3.new(-22, 0, -6), rng, true)
	for _, p in { { -26, 18 }, { 18, 26 }, { -6, 22 }, { -52, 10 }, { 26, 8 }, { -40, 44 }, { 20, 52 } } do
		local at = O + Vector3.new(p[1] + rng:NextNumber(-2, 2), 0, p[2] + rng:NextNumber(-2, 2))
		if rng:NextNumber() < 0.5 then K.oak(at, rng:NextNumber(16, 24)) else K.birch(at, rng:NextNumber(18, 26)) end
	end
	-- the wood behind the enemy, and copses round the meadow (nothing on the round's line or the camera paths)
	local function clear(x, z)
		local p = O + Vector3.new(x, 0, z)
		if (p - GP).Magnitude < 27 then return false end      -- (no canopy over the enemy: the top-down shot sees it)
		if nearLine(p, 9) then return false end
		if (p - (treeAt + Vector3.new(0, 0, 0))).Magnitude < 6 then return false end
		return true
	end
	K.wood(30, 150, -170, -102, 46, { kind = golden and "mixed" or "birch", h = { 22, 34 }, keep = clear })
	K.wood(-160, -60, -150, -60, 30, { kind = "mixed", h = { 20, 32 }, keep = clear })
	K.wood(100, 190, -60, 40, 22, { kind = golden and "mixed" or "birch", h = { 20, 30 }, keep = clear })
	-- THE tree the round flies past
	local tree = K.oak(treeAt, 26)
	-- (the oak models' trunks aren't at their pivots: slide the tree so its TRUNK stands at treeAt)
	if tree then
		local sum, n = Vector3.zero, 0
		for _, d in tree:GetDescendants() do
			if d:IsA("BasePart") and d.Position.Y < treeAt.Y + 3 then sum += d.Position; n += 1 end
		end
		if n > 0 then
			local c = sum / n
			tree:PivotTo(tree:GetPivot() + Vector3.new(treeAt.X - c.X, 0, treeAt.Z - c.Z))
		end
	end
	-- tall grass: thick round both tanks and along the camera paths, thinner across the meadow
	local GR = { "Grass2" }       -- (Grass1 is a flowering bush, not grass)
	local tint = golden and Color3.fromRGB(196, 170, 96) or nil
	local function grass(p, h)
		local m = K.prop(GR[rng:NextInteger(1, #GR)], Vector3.new(p.X, O.Y, p.Z), h, 6)
		if m and tint and rng:NextNumber() < 0.55 then K.tint(m, tint, rng:NextNumber(0.35, 0.7)) end
		-- (summer: a deeper, cooler green - the raw blades go a sickly yellow in full sun)
		if m and not tint then K.tint(m, Color3.fromRGB(44, 84, 30), rng:NextNumber(0.6, 0.78)) end
		-- (grass casts no shadow: hundreds of clumps of shadow-casting blades were the film's biggest cost)
		if m then for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.CastShadow = false end end end
		return m
	end
	local function patch(c, r0, r1, n, h0, h1, keep)
		local made = 0
		for _ = 1, n * 3 do
			if made >= n then break end
			local a, d = rng:NextNumber(0, 6.283), r0 + (r1 - r0) * math.sqrt(rng:NextNumber())
			local p = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			if not inLane(p) and (not keep or keep(p)) then
				grass(p, rng:NextNumber(h0, h1)); made += 1
				if made % 80 == 0 then task.wait() end
			end
		end
	end
	local hullBox = function(T, p, m) local l = T.Base:PointToObjectSpace(p); return math.abs(l.X) < T.Size.X / 2 + m and math.abs(l.Z) < T.Size.Z / 2 + m end
	-- (dense only where a camera looks closely - round both tanks, the tree and along the round's line; the
	--  open meadow gets fewer, taller clumps, which read just as full at a distance)
	patch(HP, 2, 26, 190, 1.0, 2.1, function(p) return not hullBox(I, p, 0.2) and (p - (HP + Vector3.new(0, 0, 9))).Magnitude > 1.5 end)
	patch(GP, 2, 22, 150, 0.9, 1.8, function(p) return not hullBox(F, p, 0.2) end)
	patch(treeAt, 1.5, 12, 50, 0.9, 1.8, function(p) return (p - treeAt).Magnitude > 1.4 and not nearLine(p, 1.6) end)
	for k = 0, 8 do
		local c = ring0:Lerp(hitPt, k / 8)
		patch(Vector3.new(c.X, O.Y, c.Z), 1, 12, 26, 1.0, 2.0, function(p) return not nearLine(p, 1.4) end)
	end
	patch((HP + GP) / 2, 0, 66, 520, 1.4, 2.6, nil)
	patch((HP + GP) / 2, 66, 140, 170, 1.6, 2.8, nil)

	-- (only things near the action cast shadows: far trees, houses and the horizon do without)
	task.defer(function()
		for _, d in S.folder:GetDescendants() do
			if d:IsA("BasePart") and d.CastShadow then
				local p = d.Position
				if (p - HP).Magnitude > 60 and (p - GP).Magnitude > 45 and (p - treeAt).Magnitude > 20 then d.CastShadow = false end
			end
		end
	end)

	-- ===================================== helpers =====================================
	local function W(d) S.wait(d * S.timeScale) end         -- wait d REAL seconds, even in slow motion
	local heroEng = K.engine(I, K.engineId(I), nil, 0.35)
	local foeEng = K.engine(F, K.engineId(F), nil, 0.3)
	-- the bore of our gun: the barrel's own thickness at the muzzle
	local function barrelDia(T)
		local mp = T.muzzle(T.Turret)
		local best, bd = nil, math.huge
		for _, e in (T.Turret and T.Turret.GunParts or {}) do
			local p = e[1]
			if p.Transparency < 1 then
				local s = { p.Size.X, p.Size.Y, p.Size.Z }; table.sort(s)
				if s[3] > s[2] * 2.2 then
					local d = (p.Position - mp).Magnitude - s[3] / 2
					if d < bd then bd = d; best = s[2] end
				end
			end
		end
		return best or 0.4
	end
	-- the round itself, built along its CFrame's look (base at the CFrame, nose forward)
	local SH = cfg.Shell
	local function makeShell(D)
		local parts = {}
		local z = 0
		local function seg(name, len, dia, col, mat)
			local p = S.P(name, Vector3.new(len, dia, dia), CFrame.new(), col, mat or Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			p.CastShadow = false
			table.insert(parts, { p, CFrame.new(0, 0, -(z + len / 2)) * CFrame.Angles(0, math.rad(90), 0) })
			z += len
			return p
		end
		local body = SH.Body or Color3.fromRGB(34, 34, 36)
		local tr = seg("Tracer", D * 0.08, D * 0.5, Color3.fromRGB(255, 120, 60), Enum.Material.Neon)
		seg("Base", D * 0.14, D * 0.98, Color3.fromRGB(70, 66, 60), Enum.Material.Metal)
		seg("BodyR", D * 0.32, D, body, Enum.Material.Metal)
		seg("Band", D * 0.22, D * 1.04, Color3.fromRGB(140, 84, 44), Enum.Material.Metal)
		seg("BodyM", D * 0.9, D, body, Enum.Material.Metal)
		-- (paint bands: matte and a shade darker, so the sun and the bloom don't make them glow)
		if SH.Band then seg("Stripe", D * 0.2, D * 1.002, SH.Band:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Concrete) end
		seg("BodyF", D * 0.45, D, body, Enum.Material.Metal)
		if SH.Band2 then seg("Stripe2", D * 0.14, D * 1.002, SH.Band2:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Concrete) end
		seg("Shoulder", D * 0.3, D * 0.995, body, Enum.Material.Metal)
		-- the ogive nose: an ellipsoid whose rear half sits hidden inside the body's front
		local noseL = D * 1.35
		local nose = S.ball("Nose", Vector3.new(D * 0.995, D * 0.995, noseL * 2), CFrame.new(), SH.Nose or body, Enum.Material.Metal)
		nose.CastShadow = false
		table.insert(parts, { nose, CFrame.new(0, 0, -z) })
		-- (the tracer's light is small and sits behind the base: it mustn't light the paint bands up like neon)
		local glow = Instance.new("PointLight"); glow.Color = Color3.fromRGB(255, 140, 70); glow.Range = D * 3; glow.Brightness = 1.2; glow.Parent = tr
		tr.Size = Vector3.new(D * 0.06, D * 0.45, D * 0.45)
		local sh = { Parts = parts, Len = z + noseL, D = D }
		function sh.set(cf)
			sh.CF = cf
			local list, cfs = {}, {}
			for _, e in parts do table.insert(list, e[1]); table.insert(cfs, cf * e[2]) end
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		function sh.hide() for _, e in parts do e[1].Transparency = 1 end; glow.Enabled = false end
		sh.set(CFrame.new(O + Vector3.new(0, -50, 0)))
		return sh
	end
	-- the figures card beside the round: its name big in red, then four lines of data
	local function statCard(dur)
		local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
		local TS = game:GetService("TweenService")
		local g = Instance.new("ScreenGui"); g.Name = "ShellCard"; g.IgnoreGuiInset = true; g.DisplayOrder = K.topOrder(); g.Parent = pg
		table.insert(S.extras, g)
		local vy = S.cam.ViewportSize.Y
		local fr = Instance.new("Frame"); fr.BackgroundTransparency = 1; fr.AnchorPoint = Vector2.new(0.5, 0.5)
		fr.Position = UDim2.fromScale(0.76, 0.4); fr.Size = UDim2.new(0, vy * 0.56, 0, vy * 0.36); fr.Parent = g
		local title = Instance.new("TextLabel"); title.BackgroundTransparency = 1; title.Size = UDim2.new(1, 0, 0.34, 0)
		title.Font = Enum.Font.GothamBlack; title.TextScaled = true; title.Text = SH.Name; title.TextColor3 = Color3.fromRGB(214, 36, 36)
		title.TextStrokeTransparency = 0.6; title.TextTransparency = 1; title.TextStrokeColor3 = Color3.fromRGB(60, 0, 0); title.Parent = fr
		local rows = { { "TYPE:", SH.Type }, { "CALIBER:", SH.Cal }, { "PROJECTILE MASS:", SH.Mass }, { "MUZZLE VELOCITY:", SH.Vel } }
		local labels = { title }
		for i, r in rows do
			local y = 0.42 + (i - 1) * 0.13
			local a = Instance.new("TextLabel"); a.BackgroundTransparency = 1; a.Position = UDim2.fromScale(0, y); a.Size = UDim2.fromScale(0.52, 0.11)
			a.Font = Enum.Font.GothamMedium; a.TextScaled = true; a.TextXAlignment = Enum.TextXAlignment.Right; a.Text = r[1]
			a.TextColor3 = Color3.fromRGB(226, 226, 220); a.TextTransparency = 1; a.TextStrokeTransparency = 1; a.Parent = fr
			local b = Instance.new("TextLabel"); b.BackgroundTransparency = 1; b.Position = UDim2.fromScale(0.56, y); b.Size = UDim2.fromScale(0.44, 0.11)
			b.Font = Enum.Font.GothamBold; b.TextScaled = true; b.TextXAlignment = Enum.TextXAlignment.Left; b.Text = r[2]
			b.TextColor3 = Color3.fromRGB(255, 255, 255); b.TextTransparency = 1; b.TextStrokeTransparency = 1; b.Parent = fr
			table.insert(labels, a); table.insert(labels, b)
		end
		task.spawn(function()
			TS:Create(title, TweenInfo.new(0.35), { TextTransparency = 0, TextStrokeTransparency = 0.6 }):Play()
			for i = 2, #labels, 2 do
				task.wait(0.12)
				for j = i, i + 1 do TS:Create(labels[j], TweenInfo.new(0.3), { TextTransparency = 0, TextStrokeTransparency = 0.75 }):Play() end
			end
			task.wait(dur)
			for _, l in labels do TS:Create(l, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end
			task.wait(0.6)
			g:Destroy()
		end)
	end

	-- ===================================== 1. the enemy fires first =====================================
	if F.Turret then
		F.Turret.Yaw = F.aimYaw(F.Turret, missPt)
		F.Turret.Pitch = F.aimPitch(F.Turret, missPt)
		F.place()
	end
	S.handheld = 1
	S.fov(50)
	S.focus(7, 5)
	local fc = GP + Vector3.new(0, F.Size.Y * 0.5, 0)
	local t1 = 0
	local stop1 = S.every(function(dt)
		t1 += dt
		local k = math.min(1, t1 / 2.0)
		local p = c0:Lerp(c1, k)
		S.camCF = CFrame.lookAt(p, fc + fwd * (2.5 + 3 * k))
	end)
	S.unblack(0.5)
	S.wait(1.35)
	-- (the muzzle: the front end of the longest part of the gun - some casemate models fool T.muzzle)
	local fmp, fdir = F.muzzle(F.Turret)
	do
		local best, bl
		for _, e in (F.Turret and F.Turret.GunParts or {}) do
			local p = e[1]
			local s = { p.Size.X, p.Size.Y, p.Size.Z }; table.sort(s)
			if p.Transparency < 1 and s[3] > s[2] * 2.2 and (not bl or s[3] > bl) then
				local ax = (p.Size.Z == s[3] and p.CFrame.LookVector) or (p.Size.X == s[3] and p.CFrame.RightVector) or p.CFrame.UpVector
				if ax:Dot(fwd) < 0 then ax = -ax end
				best, bl = { p.Position + ax * s[3] / 2, ax }, s[3]
			end
		end
		if best then fmp, fdir = best[1], best[2] end
	end
	S.gunBlast(fmp, fdir, math.clamp(cfg.FoeCal / 90, 0.5, 2.2), { Smoke = 0.3, Dust = Color3.fromRGB(150, 136, 110) })
	do local g = K.GUN[cfg.FoeCal] or K.GUN[75]; S.sound(g[1], fmp, 1, g[2], false, 300) end
	F.Shake = math.max(F.Shake or 0, 0.6)
	-- (cut away on the flash, before the camera is swallowed by the gun's smoke)
	S.wait(0.2)
	stop1()
	-- the round over the meadow: we ride just behind it
	do
		local slug = S.P("Slug", Vector3.new(0.14, 0.14, 0.7), CFrame.new(fmp), Color3.fromRGB(255, 170, 90), Enum.Material.Neon)
		slug.CastShadow = false
		local sl = Instance.new("PointLight"); sl.Color = Color3.fromRGB(255, 150, 80); sl.Range = 8; sl.Brightness = 3; sl.Parent = slug
		-- (picked up well clear of the gun's own smoke cloud)
		local a, b = fmp + fdir * 14, missPt
		local d = (b - a)
		local T, tt = d.Magnitude / 80, 0
		S.fov(62)
		S.focus(4, 6)
		while tt < T do
			tt += game:GetService("RunService").RenderStepped:Wait() * S.speed()
			local head = a:Lerp(b, math.min(1, tt / T))
			slug.CFrame = CFrame.lookAt(head, head + d.Unit)
			local cp = head - d.Unit * 3.4 + Vector3.new(0, 0.7, 0)
			cp = Vector3.new(cp.X, math.max(cp.Y, O.Y + 4.2), cp.Z)
			-- (riding above the grass tops, eyes on the IS-2 the round is heading for)
			S.camCF = CFrame.lookAt(cp, (head + d.Unit * 30):Lerp(HP + Vector3.new(0, I.Size.Y * 0.5, 0), 0.6))
		end
		slug:Destroy()
	end

	-- ===================================== 2. our tank =====================================
	S.fov(44)
	S.focus(13, 8)
	local ic = I.Base.Position + Vector3.new(0, I.Size.Y * 0.5, 0)
	local t2 = 0
	local stop2 = S.every(function(dt) t2 += dt; S.camCF = CFrame.lookAt(a0:Lerp(a1, math.min(1, t2 / 2.8)), ic) end)
	S.geyser(missPt, Color3.fromRGB(110, 92, 66), 1.5)
	S.sound(SND.Expl, missPt, 1, 1, false, 300)
	K.crater(missPt, 2.2, Color3.fromRGB(96, 82, 60), Color3.fromRGB(56, 46, 36))
	S.shake = 1.1
	if cfg.Place then K.card(cfg.Place, 4.5) end
	S.wait(1.0)
	-- the turret starts round toward the enemy
	local isDone, stopTrav = K.traverse(I, hitPt, 0.22)
	local whine = S.sound(SND.Gear or SND.Wind, ring0, 0.25, 0.8, true, 30)
	S.wait(1.8)
	stop2()
	-- side-on, the camera sliding along the hull through the grass
	S.focus(12, 7)
	local t3 = 0
	local stop3 = S.every(function(dt) t3 += dt; local p = b0:Lerp(b1, math.min(1, t3 / 2.8)); S.camCF = CFrame.lookAt(p, ic + Vector3.new((p.X - HP.X) * 0.3, 0.4, 0)) end)
	S.wait(2.8)
	stop3()
	-- on the line of fire: the barrel swings round until it stares down the lens
	S.fov(36)
	local ringNow = I.Base.Position + Vector3.new(0, I.Size.Y * 0.72, 0)
	local camP = ringNow + dirS0 * 19 + perpS * 1.2 + Vector3.new(0, 0.2, 0)
	S.focus(17, 8)
	S.camCF = CFrame.lookAt(camP, ringNow)
	local w0 = os.clock()
	while not isDone() and os.clock() - w0 < 6 do S.wait(0.05) end
	S.wait(0.7)
	stopTrav()
	if whine and whine.Parent then whine:Stop() end

	-- ===================================== 3. laid on =====================================
	-- (the camera off the muzzle, just to one side of the line of fire: the barrel end big in the frame, the
	-- meadow and the enemy's wood beyond - the round will come out of it at us)
	local mp, dir = I.muzzle(I.Turret)
	local bd = barrelDia(I)
	local boreD = bd * (SH.BoreK or 0.5)
	local up = dir:Cross(perpS).Unit
	if up.Y < 0 then up = -up end
	local camM = mp + dir * 7 + perpS * 2.6 + up * 0.7
	S.fov(34)
	S.focus((camM - mp).Magnitude, 3)
	S.camCF = CFrame.lookAt(camM, mp + dir * 1.2)
	S.wait(1.1)

	-- ===================================== 4. the shot, in slow motion =====================================
	local D = boreD * 0.96
	local shell = makeShell(D)
	-- the shot (its own muzzle blast: a fireball and smoke that stay BEHIND the round, so the camera can sit
	-- just ahead of it - the kit's blast throws its flame tens of studs forward and would swallow the lens)
	do
		local g = K.GUN[cfg.HeroCal] or K.GUN[88]
		S.sound(g[1], mp, 1, g[2], false, 300)
		S.sound(SND.Boom, mp, 0.6, 0.8, false, 400)
		I.Shake = math.max(I.Shake or 0, 1.1)
		local fb = S.fire(mp + dir * 0.6, 46, 1.5, 7, 1.4, dir, 55)
		S.fire(mp + dir * 0.3, 20, 0.9, 4, 1.0, dir, 90)
		S.smoke(mp + dir * 0.8, 26, 1.4, Color3.fromRGB(206, 200, 190), 4, 4, dir, 60)
		S.smoke(mp, 14, 1.0, Color3.fromRGB(190, 186, 178), 3, 4, dir, 100)
		local lp = S.P("BlastLight", Vector3.one * 0.1, CFrame.new(mp + dir * 1.2)); lp.Transparency = 1
		local bl = Instance.new("PointLight"); bl.Color = Color3.fromRGB(255, 170, 90); bl.Range = 10; bl.Brightness = 1.5; bl.Parent = lp
		S.shockwave(Vector3.new(mp.X, O.Y, mp.Z) + dir * 2, 12, Color3.fromRGB(170, 160, 130), 1.6)
	end
	S.slow(0.05)
	S.shake = 0
	local side = perpS
	-- (the round leaves the muzzle in the same locked-off frame, punching out through the fireball)
	local sPos = mp + dir * 0.2
	local vScene = 26
	local shellOn = true
	local stopFly = S.every(function(dt)
		if not shellOn then return end
		sPos += dir * vScene * dt
		shell.set(CFrame.lookAt(sPos, sPos + dir))
	end)
	W(1.5)
	-- then the camera picks it up and travels with it
	S.fov(30)
	S.focus(2.4, 1.2)
	local stopCam = S.every(function()
		local c = sPos + dir * (shell.Len * 0.5)
		S.camCF = CFrame.lookAt(c + dir * (D * 15) + side * (D * 3.6) + Vector3.new(0, D * 1.3, 0), c - side * (D * 2.6))
	end)
	statCard(4.3)
	W(1.9)
	stopCam()
	-- side-on: the round hanging in the air, the meadow streaming past
	S.fov(32)
	S.focus(D * 9, D * 4)
	stopCam = S.every(function()
		local c = sPos + dir * (shell.Len * 0.5)
		S.camCF = CFrame.lookAt(c + side * (D * 9) + dir * (D * 1.5) + Vector3.new(0, D * 0.8, 0), c)
	end)
	W(2.4)
	stopCam()

	-- ===================================== 5. past the tree =====================================
	local dirS = (hitPt - mp).Unit
	dir = dirS
	sPos = hitPt - dirS * 24
	vScene = 38
	S.slow(0.13)
	-- a locked-off camera low beside the tree, looking back up the line: the round comes at us out of the
	-- meadow and streaks past the trunk (the trunk big in the foreground, the round just clearing it)
	local tLine = (treeAt - hitPt):Dot(dirS)                  -- (where the tree stands along the line; < 0)
	local camT = hitPt + dirS * (tLine + 3.2) + perpS * 0.4
	camT = Vector3.new(camT.X, sPos.Y + 0.25, camT.Z)
	local lookT = hitPt + dirS * (tLine - 10)
	lookT = Vector3.new(lookT.X, sPos.Y, lookT.Z) + perpS * 0.9
	S.fov(46)
	S.focus((camT - treeAt).Magnitude, 6)
	S.camCF = CFrame.lookAt(camT, lookT)
	local wt = 0
	while (sPos - hitPt):Dot(dirS) < tLine + 2.6 and wt < 6 do local d0 = os.clock(); S.wait(0.03 * S.timeScale); wt += os.clock() - d0 end
	stopCam()
	-- ===================================== 5b. the strike =====================================
	-- low beside the enemy's hull, square-on to the plate it hits: the round comes in out of the meadow and punches
	-- into the armour - a white flash, sparks and molten steel spraying back, the round gone inside
	local strikeH = S.strike(F.Model, hitPt - dirS * 30, hitPt)
	local hp = strikeH and strikeH.Position or hitPt
	local hn = strikeH and strikeH.Normal or -dirS
	sPos = hp - dirS * 14
	S.slow(0.08)
	local camI = hp + hn * 2.5 + perpS * 5.5 + Vector3.new(0, 0.9, 0)
	S.fov(40)
	S.focus((camI - hp).Magnitude, 3)
	S.camCF = CFrame.lookAt(camI, hp - dirS * 2.5)
	local wi = 0
	while (sPos - hp):Dot(dirS) < -(shell.Len * 0.95) and wi < 6 do local d0 = os.clock(); S.wait(0.02 * S.timeScale); wi += os.clock() - d0 end
	shellOn = false
	stopFly()
	shell.hide()
	S.slow(0.3)
	S.flash(hp + hn * 0.3, 7, Color3.fromRGB(255, 244, 220), 0.25)
	S.armourHit(hp, hn, dirS, true, 1.8)
	S.scar(hp, hn, strikeH and strikeH.Instance, dirS, 1.8)
	S.sparks(hp, hn, 40, 26)
	S.sound(SND.HeavyHit, hp, 1, 0.8, false, 400)
	S.sound(SND.Clang, hp, 1, 0.6, false, 400)
	F.Shake = math.max(F.Shake or 0, 1.2)
	W(1.1)

	-- ===================================== 6. from above: the strike =====================================
	S.slow(1)
	S.fov(48)
	S.focus(34, 20)
	local topP = GP + Vector3.new(0, 34, 0)
	S.camCF = CFrame.lookAt(topP, GP, fwd)
	S.wait(0.85)
	-- (register the round's line so the hole is punched where it really came in)
	S.tracer(hitPt - dirS * 40, hitPt, Color3.fromRGB(255, 150, 80), 1e6, 0.2)
	if heroEng then heroEng:Stop() end
	-- the kill, made here rather than by the kit's death effects (those light the burnt hull rust-red, jet
	-- flame sideways out of the gun and lay a flat brown smoke disc over everything seen from above):
	-- the round punches in, a fireball, then the hull chars black and fire roars straight up out of the hatches
	pcall(K.penetrate, F)
	F.Dead = true
	if foeEng then foeEng:Stop() end
	local hatch = GP + Vector3.new(0, F.Size.Y * 0.92, 0)
	S.flash(hatch, 16, Color3.fromRGB(255, 210, 150), 0.3)
	S.sound(SND.Boom, GP, 1, 0.7, false, 800); S.sound(SND.Expl, GP, 0.9, 0.9, false, 600)
	S.fire(GP + Vector3.new(0, 2, 0), 40, 4.4, 18, 0.9, Y, 75)
	S.shockwave(GP, 18, Color3.fromRGB(150, 136, 110), 2)
	S.debris(GP + Vector3.new(0, 3, 0), 10, Color3.fromRGB(70, 66, 60), Enum.Material.Metal, 30, 1.2, 0.8)
	S.shake = 1.2
	-- the hull burns black: paint gone, matte soot-black steel (the kit's char goes coppery-red in sunlight)
	task.delay(0.6, function()
		if not F.Model.Parent then return end
		local TS = game:GetService("TweenService")
		for _, d in F.Model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local sa = d:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
				if d:IsA("MeshPart") then pcall(function() d.TextureID = "" end) end
				d.Material = Enum.Material.Slate; d.Reflectance = 0
				local c = Color3.fromRGB(34, 32, 30):Lerp(Color3.fromRGB(58, 52, 46), rng:NextNumber())
				TS:Create(d, TweenInfo.new(0.8), { Color = c }):Play()
			elseif d:IsA("Decal") or d:IsA("Texture") then d.Transparency = 1 end
		end
	end)
	-- the fire: flame licking straight up out of the hatches, a little light that flickers, smoke off the top
	-- (flames sit ON the roof and lick upward: slow, short-lived, so they stay attached to the hull)
	local flame = S.fire(hatch - Vector3.new(0, 0.7, 0), 0, 1.3, 1.6, 0.75, Y, 30)
	flame.Acceleration = Vector3.new(0, 3, 0); flame.Drag = 2
	flame.Size = S.NS(0, 1.1, 0.35, 1.5, 1, 0.4)
	flame.Rate = 30; flame.Enabled = true
	local flameKeep = flame.Parent:Clone(); flame.Parent:Destroy(); flameKeep.Parent = S.folder
	flame = flameKeep:FindFirstChildOfClass("ParticleEmitter"); flame.Enabled = true
	local fl = Instance.new("PointLight"); fl.Color = Color3.fromRGB(255, 160, 80); fl.Range = 14; fl.Brightness = 1.4; fl.Shadows = false; fl.Parent = flameKeep
	S.every(function() if fl.Parent then fl.Brightness = 1.1 + math.noise(os.clock() * 6, 3) * 0.6 end end)
	local t6 = 0
	local stop6 = S.every(function(dt) t6 += dt; S.camCF = CFrame.lookAt(topP + Vector3.new(0, t6 * 1.2, 0), GP, fwd) * CFrame.Angles(0, 0, t6 * 0.05) end)
	S.wait(1.4)
	-- dark smoke starts rising, thin enough to see the burning tank through it
	local bl = S.smoke(hatch + Vector3.new(0, 1, 0), 0, 2.4, Color3.fromRGB(26, 24, 22), 7, 5, Y, 14)
	bl.Transparency = S.NS(0, 0.35, 0.6, 0.6, 1, 1); bl.Drag = 0.8; bl.Acceleration = Vector3.new(0.6, 0.6, 0)
	bl.Rate = 6; bl.Enabled = true
	local smokeKeep = bl.Parent:Clone(); bl.Parent:Destroy(); smokeKeep.Parent = S.folder
	smokeKeep:FindFirstChildOfClass("ParticleEmitter").Enabled = true
	S.wait(1.7)
	stop6()

	-- ===================================== 7. the wreck burning =====================================
	S.fov(44)
	S.focus(17, 10)
	local t7 = 0
	S.handheld = 0.8
	local stop7 = S.every(function(dt) t7 += dt; S.camCF = CFrame.lookAt(e0:Lerp(e1, math.min(1, t7 / 4.5)), GP + Vector3.new(0, 2.6, 0)) end)
	S.wait(3.6)
	S.black(1.2)
	stop7()
	K.silence()
	S.wait(0.3)
end

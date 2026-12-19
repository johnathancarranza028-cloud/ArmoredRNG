local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	CutsceneHoRi - "The prototype". Summer 1945, an Army Technical Bureau office above the proving-ground yard.
	Through the eyes of a senior officer at his desk: the general-arrangement drawing of the Type 5 Ho-Ri under his
	hands; he draws it aside to the carved wooden model beyond it; cheering from outside, and he turns to the tall
	window on his right - below, the real Ho-Ri on display, soldiers crowding round it. Cut to outside the glass,
	looking in at him as he looks out - and the camera pulls back and up, away from the window, out over the yard,
	down onto the tank as the men throw their arms up together: "Banzai!" three times.
	No voices: the room's quiet, a clock, the crowd heard through the glass and then out in the open.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1945)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local RunService = game:GetService("RunService")
	local TS = game:GetService("TweenService")
	local SQ = script.Parent
	local SHEET = "rbxassetid://83972648085743"
	local CHEER = "rbxassetid://117750774203463"
	local CLOCK = "rbxassetid://9113286969"
	pcall(function() local d = Instance.new("Decal"); d.Texture = SHEET; game:GetService("ContentProvider"):PreloadAsync({ d }) end)

	S.light({ ClockTime = 15.4, Brightness = 2.5, Ambient = Color3.fromRGB(112, 100, 84), OutdoorAmbient = Color3.fromRGB(156, 142, 118),
		FogColor = Color3.fromRGB(214, 204, 180), FogStart = 240, FogEnd = 1400, ExposureCompensation = 0, GeographicLatitude = 35, EnvironmentDiffuseScale = 0.25, EnvironmentSpecularScale = 0.4,
		Atmosphere = { Density = 0.28, Color = Color3.fromRGB(224, 212, 186), Decay = Color3.fromRGB(166, 140, 106), Haze = 1.2, Glare = 0.4, Offset = 0.1 } })
	S.grade({ Contrast = 0.16, Saturation = -0.1, Tint = Color3.fromRGB(255, 240, 216) })
	S.groundAt = function() return O.Y end

	-- (every set part is kept, so the crowd can be placed clear of them all - v2503)
	local setParts = {}
	local function P(name, size, cf, col, mat, shape)
		local p = S.P(name, size, cf, col, mat or Enum.Material.SmoothPlastic, shape)
		table.insert(setParts, p)
		return p
	end
	local function at(x, y, z) return O + Vector3.new(x, y, z) end
	local function smooth(k) return k * k * (3 - 2 * k) end
	local function light(pos, range, bright, col, shadows, kind, face)
		local b = P("Light", Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), Color3.new(1, 1, 1))
		b.Transparency = 1; b.CastShadow = false
		local l = Instance.new(kind or "PointLight"); l.Range = range; l.Brightness = bright; l.Color = col; l.Shadows = shadows == true
		if face then l.Face = face end
		l.Parent = b
		return l, b
	end
	local sway = 0
	local function eye(cf)
		if sway <= 0 then return cf end
		local t = os.clock()
		return cf * CFrame.Angles(math.rad(math.sin(t * 0.9) * 0.35 * sway), math.rad(math.sin(t * 0.63 + 1) * 0.45 * sway), 0)
	end
	local function path(frames, T)
		local t = 0
		while t < T do
			t += RunService.RenderStepped:Wait() * S.speed()
			local k = smooth(math.min(1, t / T))
			local f = k * (#frames - 1)
			local i = math.min(#frames - 1, math.floor(f) + 1)
			S.camCF = eye(frames[i]:Lerp(frames[i + 1], f - (i - 1)))
		end
		S.camCF = eye(frames[#frames])
	end
	local function cr(a, b, c, d, u)
		return 0.5 * ((2 * b) + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u * u * u)
	end
	local function spline(pts, k)
		local n = #pts
		local f = k * (n - 1)
		local i = math.min(n - 1, math.floor(f) + 1)
		local u = f - (i - 1)
		return cr(pts[math.max(1, i - 1)], pts[i], pts[i + 1], pts[math.min(n, i + 2)], u)
	end
	local function crane(ps, ts, T, ease)
		local t = 0
		while t < T do
			t += RunService.RenderStepped:Wait() * S.speed()
			local k = (ease or smooth)(math.min(1, t / T))
			S.camCF = CFrame.lookAt(spline(ps, k), spline(ts, k))
		end
		S.camCF = CFrame.lookAt(ps[#ps], ts[#ts])
	end
	local function hold(cf, T)
		local t = 0
		while t < T do t += RunService.RenderStepped:Wait() * S.speed(); S.camCF = eye(cf) end
	end

	-- ================================== THE YARD ==================================
	P("Ground", Vector3.new(600, 2, 600), CFrame.new(at(0, -1, 0)), Color3.fromRGB(150, 138, 112), Enum.Material.Ground)
	P("Yard", Vector3.new(76, 0.1, 86), CFrame.new(at(40, 0.05, 0)), Color3.fromRGB(146, 134, 110), Enum.Material.Ground)
	for k = 1, 5 do
		P("Rut", Vector3.new(30, 0.04, 0.8), CFrame.new(at(46 + rng:NextNumber(-4, 4), 0.11, -10 + k * 3.6)) * A3(0, rng:NextNumber(-6, 6), 0), Color3.fromRGB(118, 106, 86), Enum.Material.Ground).CastShadow = false
	end
	local function shed(cx, cz, w, d, h, rot)
		local b = CFrame.new(at(cx, 0, cz)) * A3(0, rot or 0, 0)
		P("ShedWall", Vector3.new(w, h, d), b * CFrame.new(0, h / 2, 0), Color3.fromRGB(122, 84, 64), Enum.Material.Brick)
		for _, s2 in { -1, 1 } do
			P("ShedRoof", Vector3.new(w + 1, 0.3, d / 2 + 1.2), b * CFrame.new(0, h + d * 0.12, s2 * d / 4) * A3(s2 * 14, 0, 0), Color3.fromRGB(96, 98, 96), Enum.Material.CorrodedMetal)
		end
		P("ShedGable", Vector3.new(w - 0.2, d * 0.24, d * 0.6), b * CFrame.new(0, h + d * 0.08, 0), Color3.fromRGB(110, 78, 60), Enum.Material.Brick)
		for k = -1, 1 do
			P("ShedDoor", Vector3.new(w * 0.18, h * 0.75, 0.3), b * CFrame.new(k * w * 0.3, h * 0.375, -d / 2 - 0.05), Color3.fromRGB(70, 74, 64), Enum.Material.CorrodedMetal)
			P("DoorRail", Vector3.new(w * 0.22, 0.2, 0.2), b * CFrame.new(k * w * 0.3, h * 0.77, -d / 2 - 0.2), Color3.fromRGB(50, 50, 48), Enum.Material.Metal)
		end
		for k = -3, 3 do
			P("ShedWin", Vector3.new(w * 0.07, h * 0.16, 0.2), b * CFrame.new(k * w * 0.13, h * 0.86, -d / 2 - 0.05), Color3.fromRGB(46, 48, 46), Enum.Material.SmoothPlastic)
		end
		P("Gutter", Vector3.new(w + 1, 0.25, 0.25), b * CFrame.new(0, h + 0.1, -d / 2 - 1.05), Color3.fromRGB(70, 70, 66), Enum.Material.Metal)
	end
	shed(80, -6, 44, 16, 9, 90)
	shed(44, -46, 40, 14, 8, 0)
	shed(44, 48, 36, 14, 8, 180)
	for k = 1, 12 do
		local p = at(rng:NextNumber(62, 70), 0, rng:NextNumber(-24, 14))
		local h = rng:NextNumber() < 0.3 and 2 or 1
		for j = 1, h do P("Crate", Vector3.new(1.4, 0.8, 0.9), CFrame.new(p + Vector3.new(0, 0.4 + (j - 1) * 0.8, 0)) * A3(0, rng:NextNumber(-12, 12), 0), Color3.fromRGB(120, 96, 62), Enum.Material.WoodPlanks) end
	end
	for k = 1, 7 do
		local p = at(rng:NextNumber(7, 10), 0, rng:NextNumber(8, 30))
		P("Crate", Vector3.new(1.4, 0.8, 0.9), CFrame.new(p + Vector3.new(0, 0.4, 0)) * A3(0, rng:NextNumber(-20, 20), 0), Color3.fromRGB(120, 96, 62), Enum.Material.WoodPlanks)
	end
	for k = 1, 4 do P("Drum", Vector3.new(1.3, 0.9, 0.9), CFrame.new(at(8 + (k % 2) * 1.0, 0.65, 34 + k)) * A3(0, 0, 90), Color3.fromRGB(70, 80, 62), Enum.Material.Metal, Enum.PartType.Cylinder) end
	for k = 1, 6 do P("Drum", Vector3.new(1.3, 0.9, 0.9), CFrame.new(at(62 + k * 1.0, 0.65, 20)) * A3(0, 0, 90), Color3.fromRGB(70, 80, 62), Enum.Material.Metal, Enum.PartType.Cylinder) end
	local lorryP = at(58, 0, 28)
	S.tank("Truck", CFrame.lookAt(lorryP, lorryP + Vector3.new(-1, 0, -0.3)), { Lite = true })
	for _, x in { 22, 36, 50 } do
		for _, s in { -1, 1 } do K.oak(at(x + rng:NextNumber(-3, 3), 0, s * 58 + rng:NextNumber(-2, 2)), rng:NextNumber(20, 28)) end
	end
	for k = 1, 14 do K.pine(at(rng:NextNumber(100, 220), 0, rng:NextNumber(-150, 150)), rng:NextNumber(24, 40)) end
	local poleBase = at(54, 0, -16)
	P("PoleFoot", Vector3.new(1.4, 0.5, 1.4), CFrame.new(poleBase + Vector3.new(0, 0.25, 0)), Color3.fromRGB(150, 144, 130), Enum.Material.Concrete)
	P("Pole", Vector3.new(0.35, 26, 0.35), CFrame.new(poleBase + Vector3.new(0, 13, 0)), Color3.fromRGB(220, 214, 200), Enum.Material.Metal)
	P("PoleBall", Vector3.new(0.7, 0.7, 0.7), CFrame.new(poleBase + Vector3.new(0, 26.2, 0)), Color3.fromRGB(196, 166, 80), Enum.Material.Metal, Enum.PartType.Ball)
	local flag = P("Flag", Vector3.new(0.05, 4, 6), CFrame.new(), Color3.fromRGB(240, 236, 226), Enum.Material.Fabric)
	local disc = P("FlagSun", Vector3.new(0.07, 2.4, 2.4), CFrame.new(), Color3.fromRGB(188, 24, 36), Enum.Material.Fabric, Enum.PartType.Cylinder)
	flag.CastShadow = false
	local flagT = 0
	S.every(function(dt)
		flagT += dt
		local w = math.sin(flagT * 2.4) * 7 + math.sin(flagT * 5.1) * 2
		local cf = CFrame.new(poleBase + Vector3.new(0, 23.8, 0)) * A3(0, w, 0) * CFrame.new(0, 0, 3.1)
		flag.CFrame = cf; disc.CFrame = cf * A3(0, 0, 90)
	end)

	local HORI = at(26, 0, 1)
	local T = S.tank("HoRi", CFrame.lookAt(HORI, HORI + Vector3.new(0.15, 0, -0.99)))
	if T and T.Turret then T.Turret.Pitch = math.rad(6); T.place() end
	if T then
		for _, s in { -1, 1 } do
			local a = (T.Base * CFrame.new(s * 1.9, 6.2, 2.9)).Position
			-- (dressed back to the casemate's rear corners, behind the gun: run forward to x 0.9 it crossed the gun by
			--  the new gun shield, and any line to the bow crosses it in a side shot - Tester, 17 Dec 2026)
			local b = (T.Base * CFrame.new(s * 2.0, 3.85, 5.1)).Position
			for k = 0, 11 do
				local u = k / 11
				local p = a:Lerp(b, u) - Vector3.new(0, math.sin(u * math.pi) * 0.35, 0)
				P("Bunting", Vector3.new(0.15, 0.22, 0.02), CFrame.lookAt(p, b) * A3(0, 90, 0), (k % 2 == 0) and Color3.fromRGB(196, 30, 40) or Color3.fromRGB(240, 236, 226), Enum.Material.Fabric).CastShadow = false
			end
		end
		for k = 0, 9 do
			local a = math.rad(-70 + k * 16)
			local p = HORI + (T.Base.Rotation * CFrame.new(math.sin(a) * 7.2, 0, -math.cos(a) * 8.4)).Position
			P("Stake", Vector3.new(0.12, 1.4, 0.12), CFrame.new(p + Vector3.new(0, 0.7, 0)), Color3.fromRGB(200, 194, 176), Enum.Material.Wood)
			if k > 0 then
				local a2 = math.rad(-70 + (k - 1) * 16)
				local q = HORI + (T.Base.Rotation * CFrame.new(math.sin(a2) * 7.2, 0, -math.cos(a2) * 8.4)).Position
				local m2 = (p + q) / 2 + Vector3.new(0, 1.15, 0)
				P("Rope", Vector3.new(0.05, 0.05, (p - q).Magnitude), CFrame.lookAt(m2, p + Vector3.new(0, 1.2, 0)), Color3.fromRGB(196, 30, 40), Enum.Material.Fabric).CastShadow = false
			end
		end
	end

	do
		local d = P("DustSrc", Vector3.new(22, 0.2, 22), CFrame.new(HORI + Vector3.new(0, 0.3, 0)), Color3.new(1, 1, 1))
		d.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/smoke_main.dds"; e.Rate = 6; e.Lifetime = NumberRange.new(4, 7)
		e.Speed = NumberRange.new(0.3, 0.8); e.SpreadAngle = Vector2.new(60, 60); e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.88), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(Color3.fromRGB(196, 180, 146)); e.Acceleration = Vector3.new(1.2, 0.15, 0.4); e.LightInfluence = 1; e.Parent = d
	end
	local tmpl = SQ.CrewSoldiers:FindFirstChild("Japan")
	local function makeOfficer(m)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and (d.Name:match("Helmet") or d.Name == "Star" or d.Name == "Havelock" or d.Name:match("Pouch") or d.Name:match("Canteen") or d.Name == "Bayonet" or d.Name == "BreadBag" or d.Name == "Strap") then d:Destroy() end
		end
		local head = m:FindFirstChild("Head")
		if head then
			local hs = head.Size
			local function cap(size, off2, col, mat, shape)
				local p = Instance.new("Part"); p.Name = "Cap"; p.Size = size; p.Color = col; p.Material = mat; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
				if shape then p.Shape = shape end
				p.CFrame = head.CFrame * off2
				local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = p; w.Parent = p; p.Parent = m
			end
			local D = math.max(hs.X, hs.Z) * 1.08
			cap(Vector3.new(hs.Y * 0.36, D * 1.12, D * 1.12), CFrame.new(0, hs.Y * 0.5, 0) * A3(0, 0, 90), Color3.fromRGB(110, 100, 66), Enum.Material.Fabric, Enum.PartType.Cylinder)
			cap(Vector3.new(hs.Y * 0.14, D * 1.02, D * 1.02), CFrame.new(0, hs.Y * 0.34, 0) * A3(0, 0, 90), Color3.fromRGB(170, 30, 36), Enum.Material.Fabric, Enum.PartType.Cylinder)
			cap(Vector3.new(D * 0.8, hs.Y * 0.04, D * 0.36), CFrame.new(0, hs.Y * 0.28, -D * 0.6) * A3(-12, 0, 0), Color3.fromRGB(20, 18, 16), Enum.Material.Leather)
			cap(Vector3.new(D * 0.14, D * 0.14, hs.Y * 0.03), CFrame.new(0, hs.Y * 0.36, -D * 0.52), Color3.fromRGB(214, 176, 70), Enum.Material.Metal)
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and (d.Name:match("Torso") or d.Name:match("Arm") or d.Name == "TunicSkirt" or d.Name == "Collar") then d.Color = Color3.fromRGB(116, 104, 70) end
			if d:IsA("BasePart") and d.Name:match("Leg") then d.Color = Color3.fromRGB(106, 96, 66) end
			if d:IsA("BasePart") and d.Name:match("Foot") then d.Color = Color3.fromRGB(40, 28, 20) end
		end
	end
	local crowd = {}
	local function man(cf, h, officer)
		local A = S.actor(cf, h or rng:NextNumber(2.45, 2.62), tmpl)
		if not A then return end
		if officer then makeOfficer(A.Model) end
		A.Lag = rng:NextNumber(0, 0.12); A.Bob = rng:NextNumber(0, 6.28); A.Officer = officer
		A.Spread = rng:NextNumber(-6, 10); A.Lean = rng:NextNumber(-4, 4)
		table.insert(crowd, A)
		return A
	end
	-- (every man a body-width (2.1 studs, arms up when cheering) from every other, the two crew by the tail included:
	--  a crowd spot 0.57 from one of them put two men inside each other - Tester, v2500)
	local GAP = 2.1
	local tail = T and { (T.Base * CFrame.new(1.4, 0, 6.3)).Position, (T.Base * CFrame.new(-1.5, 0, 6.6)).Position } or {}
	-- (and clear of every set part - the rope-barrier stakes and rope, crates, drums - and outside the rope: the
	--  wider spacing put two men on the rope line, a stake through one's body - Tester, v2503. A man is a box
	--  1.9 wide (arms up), 2.5 tall, 0.9 deep, turned the way he faces; boxes are tested exactly (separating axes))
	local function obb(a, sa, b, sb)
		local axA, axB = { a.RightVector, a.UpVector, a.LookVector }, { b.RightVector, b.UpVector, b.LookVector }
		local d, ha, hb = b.Position - a.Position, sa / 2, sb / 2
		local function sep(L)
			if L.Magnitude < 1e-5 then return false end
			local ra = math.abs(axA[1]:Dot(L)) * ha.X + math.abs(axA[2]:Dot(L)) * ha.Y + math.abs(axA[3]:Dot(L)) * ha.Z
			local rb = math.abs(axB[1]:Dot(L)) * hb.X + math.abs(axB[2]:Dot(L)) * hb.Y + math.abs(axB[3]:Dot(L)) * hb.Z
			return math.abs(d:Dot(L)) > ra + rb
		end
		for i = 1, 3 do if sep(axA[i]) or sep(axB[i]) then return false end end
		for i = 1, 3 do for j = 1, 3 do if sep(axA[i]:Cross(axB[j])) then return false end end end
		return true
	end
	local MAN = Vector3.new(1.9, 2.5, 0.9)
	local function clearOfSet(cf)
		local body = cf * CFrame.new(0, 0.2 + MAN.Y / 2, 0)
		for _, q in setParts do
			-- (the ground, the yard and its ruts, and invisible helpers don't count)
			if q.Parent and q.Transparency < 0.99 and q.Position.Y + q.Size.Magnitude / 2 > HORI.Y + 0.2 and (q.Position - body.Position).Magnitude < q.Size.Magnitude / 2 + 2 then
				if obb(body, MAN, q.CFrame, q.Size) then return false end
			end
		end
		return true
	end
	local spots, faces = {}, {}
	for k = 1, 160 do
		local a = rng:NextNumber(0, 6.28)
		local r = rng:NextNumber(7.6, 13.5)
		local p = HORI + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r * 0.85)
		local dv = (p - HORI) * Vector3.new(1, 0, 1)
		local ok = dv.Unit:Dot(Vector3.new(1, 0, 0.12).Unit) < 0.62 and dv.Unit:Dot(Vector3.new(-1, 0, 0)) < 0.93
		for _, q in spots do if (q - p).Magnitude < GAP then ok = false end end
		for _, q in tail do if ((q - p) * Vector3.new(1, 0, 1)).Magnitude < GAP then ok = false end end
		-- (never inside the tank's own footprint: one stood in the front-left track - Tester, 17 Dec 2026)
		if ok and T and T.Model then
			local bcf, bsz = T.Model:GetBoundingBox()
			local l = bcf:PointToObjectSpace(p)
			if math.abs(l.X) < bsz.X / 2 + 1.1 and math.abs(l.Z) < bsz.Z / 2 + 1.1 then ok = false end
		end
		-- (outside the rope across the front: at least 0.9 studs beyond it, not inside the cordon)
		if ok and T then
			local l = T.Base.Rotation:PointToObjectSpace(p - HORI)
			if l.Z < -1.8 and (l.X / 7.2) ^ 2 + (l.Z / 8.4) ^ 2 < (1 + 0.9 / 7.8) ^ 2 then ok = false end
		end
		local cf = CFrame.lookAt(p, HORI + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)))
		if ok and not clearOfSet(cf) then ok = false end
		if ok and #spots < 34 then table.insert(spots, p); table.insert(faces, cf) end
	end
	for i, cf in faces do man(cf, nil, i % 9 == 0) end
	if T then
		-- (two of the crew by the tail, on the ground: the remodelled casemate now covers the old rear deck they
		--  stood on, so they stood inside it - 17 Dec 2026)
		for _, q in tail do man(CFrame.new(q) * T.Base.Rotation * A3(0, rng:NextNumber(150, 210), 0)) end
	end
	local cheerT = 0
	local function bz(t)
		local cyc = t % 5.2
		if cyc > 3.4 then return 0 end
		local ph = (cyc % 1.13) / 1.13
		if ph < 0.14 then return smooth(ph / 0.14) elseif ph < 0.56 then return 1 elseif ph < 0.78 then return 1 - smooth((ph - 0.56) / 0.22) else return 0 end
	end
	S.every(function(dt)
		cheerT += dt
		for _, A in crowd do
			local up = bz(cheerT - A.Lag)
			local arm = math.rad(12 + (166 + A.Spread * 0.3) * up)
			local chat = (1 - up) * math.sin(cheerT * 1.7 + A.Bob)
			A.pose({ RS = CFrame.Angles(arm, 0, math.rad(-6 - A.Spread * up)), LS = CFrame.Angles(arm, 0, math.rad(6 + A.Spread * up)),
				RE = CFrame.Angles(math.rad(6 * (1 - up)), 0, 0), LE = CFrame.Angles(math.rad(6 * (1 - up)), 0, 0),
				Waist = CFrame.Angles(math.rad(-8 * up + A.Lean), math.rad(chat * 10), 0), Neck = CFrame.Angles(math.rad(-14 * up), math.rad(chat * 18), 0),
				Root = CFrame.new(0, 0.1 * up + 0.03 * math.max(0, chat), 0) })
		end
	end)

	-- ================================== THE OFFICE ==================================
	local FY = 6.8
	local RX, RZ, RH = 4.5, 3.75, 4.8
	local WALL = Color3.fromRGB(214, 194, 154)
	local WOOD = Color3.fromRGB(96, 64, 40)
	local DARK = Color3.fromRGB(66, 44, 28)
	local FX = RX + 0.4
	local FAC = Color3.fromRGB(184, 172, 148)
	local function wallBox(z0, z1, y0, y1) P("Facade", Vector3.new(0.4, y1 - y0, z1 - z0), CFrame.new(at(RX + 0.2, (y0 + y1) / 2, (z0 + z1) / 2)), FAC, Enum.Material.Concrete) end
	wallBox(-30, -1.5, 0, 16); wallBox(1.5, 30, 0, 16); wallBox(-1.5, 1.5, 0, FY + 0.5); wallBox(-1.5, 1.5, FY + 4.2, 16)
	P("Plinth", Vector3.new(0.6, 2.4, 60), CFrame.new(at(RX + 0.35, 1.2, 0)), Color3.fromRGB(120, 114, 104), Enum.Material.Slate)
	P("StringCourse", Vector3.new(0.7, 0.4, 60), CFrame.new(at(RX + 0.4, FY - 0.2, 0)), Color3.fromRGB(160, 150, 130), Enum.Material.Concrete)
	P("Cornice", Vector3.new(1.0, 0.6, 60), CFrame.new(at(RX + 0.4, 16, 0)), Color3.fromRGB(160, 150, 130), Enum.Material.Concrete)
	P("Roof", Vector3.new(16, 1, 60), CFrame.new(at(RX - 7, 16.8, 0)) * A3(0, 0, -8), Color3.fromRGB(70, 66, 62), Enum.Material.Slate)
	P("BackBlock", Vector3.new(14, 16, 60), CFrame.new(at(-RX - 7, 8, 0)), Color3.fromRGB(150, 140, 122), Enum.Material.Concrete)
	-- (the pipe stands off the wall on brackets, clear of the plinth, string course and cornice it ran through - v2500)
	P("DownPipe", Vector3.new(0.25, 15.7, 0.25), CFrame.new(at(FX + 0.5, 7.85, -4.2)), Color3.fromRGB(74, 72, 68), Enum.Material.Metal)
	for _, y in { 4, 10, 14 } do P("PipeBracket", Vector3.new(0.375, 0.1, 0.1), CFrame.new(at(FX + 0.1875, y, -4.2)), Color3.fromRGB(60, 58, 54), Enum.Material.Metal) end
	for _, z in { -24, -18, -12, -6, 6, 12, 18, 24 } do
		for _, y in { 2.7, FY + 0.5 } do
			if y > 3 or math.abs(z) > 3 then
				P("DarkWin", Vector3.new(0.08, 3.6, 2.2), CFrame.new(at(FX + 0.01, y + 1.85, z)), Color3.fromRGB(34, 32, 30), Enum.Material.SmoothPlastic).Reflectance = 0.08
				P("WinFrame", Vector3.new(0.1, 3.7, 0.14), CFrame.new(at(FX + 0.05, y + 1.85, z)), DARK, Enum.Material.Wood)
				P("WinFrame", Vector3.new(0.1, 0.14, 2.3), CFrame.new(at(FX + 0.05, y + 2.6, z)), DARK, Enum.Material.Wood)
				P("WinSill", Vector3.new(0.4, 0.18, 2.6), CFrame.new(at(FX + 0.15, y - 0.05, z)), Color3.fromRGB(160, 150, 130), Enum.Material.Concrete)
			end
		end
	end
	-- (the entrance has its own bay, the centre one under the office window: at z -6 the door covered half a
	--  ground-floor window and sat inside the plinth; the name board hung on the down pipe - Tester, v2500)
	P("Steps", Vector3.new(2, 0.6, 5), CFrame.new(at(FX + 1.25, 0.3, 0)), Color3.fromRGB(150, 144, 130), Enum.Material.Concrete)
	P("Door", Vector3.new(0.1, 4, 2.6), CFrame.new(at(FX + 0.3, 2.6, 0)), DARK, Enum.Material.Wood)
	P("DoorLintel", Vector3.new(0.35, 0.3, 3.2), CFrame.new(at(FX + 0.175, 4.75, 0)), Color3.fromRGB(160, 150, 130), Enum.Material.Concrete)
	for _, s in { -1, 1 } do P("DoorJamb", Vector3.new(0.35, 2.2, 0.2), CFrame.new(at(FX + 0.175, 3.5, s * 1.4)), Color3.fromRGB(160, 150, 130), Enum.Material.Concrete) end
	local board = P("NameBoard", Vector3.new(0.1, 3.2, 0.6), CFrame.new(at(FX + 0.05, 4.1, -2.1)), Color3.fromRGB(226, 218, 196), Enum.Material.Wood)
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Right; sg.CanvasSize = Vector2.new(60, 320); sg.Parent = board
	local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "陸\n軍\n技\n術\n本\n部"; tl.TextScaled = true
	tl.Font = Enum.Font.SourceSans; tl.TextColor3 = Color3.fromRGB(20, 18, 16); tl.Parent = sg
	local WY0, WY1 = FY + 0.5, FY + 4.2
	for _, z in { -1.5, 1.5 } do P("Mullion", Vector3.new(0.12, WY1 - WY0, 0.12), CFrame.new(at(RX + 0.05, (WY0 + WY1) / 2, z)), WOOD, Enum.Material.Wood) end
	for _, y in { WY0, WY1 - 1.0, WY1 } do P("Transom", Vector3.new(0.12, 0.12, 3.1), CFrame.new(at(RX + 0.05, y, 0)), WOOD, Enum.Material.Wood) end
	local glass = P("Glass", Vector3.new(0.04, WY1 - WY0, 3), CFrame.new(at(RX + 0.05, (WY0 + WY1) / 2, 0)), Color3.fromRGB(200, 214, 220), Enum.Material.SmoothPlastic)
	glass.Transparency = 0.9; glass.CastShadow = false
	P("Sill", Vector3.new(0.5, 0.12, 3.3), CFrame.new(at(RX - 0.1, WY0 - 0.05, 0)), WOOD, Enum.Material.Wood)
	for _, z in { -1.85, 1.85 } do P("Curtain", Vector3.new(0.12, WY1 - WY0 + 0.4, 0.5), CFrame.new(at(RX - 0.2, (WY0 + WY1) / 2 + 0.1, z)), Color3.fromRGB(214, 204, 176), Enum.Material.Fabric) end
	P("CurtainRod", Vector3.new(0.06, 0.06, 4.4), CFrame.new(at(RX - 0.2, WY1 + 0.35, 0)), Color3.fromRGB(120, 100, 60), Enum.Material.Metal)
	P("Floor", Vector3.new(RX * 2, 0.2, RZ * 2), CFrame.new(at(0, FY - 0.1, 0)), Color3.fromRGB(84, 58, 38), Enum.Material.WoodPlanks)
	P("Rug", Vector3.new(3.6, 0.03, 3.0), CFrame.new(at(0, FY + 0.015, -0.2)), Color3.fromRGB(108, 44, 36), Enum.Material.Fabric)
	P("Ceiling", Vector3.new(RX * 2, 0.2, RZ * 2), CFrame.new(at(0, FY + RH + 0.1, 0)), Color3.fromRGB(222, 212, 190))
	P("WallBack", Vector3.new(RX * 2, RH, 0.2), CFrame.new(at(0, FY + RH / 2, RZ + 0.1)), WALL, Enum.Material.Plaster)
	P("WallFront", Vector3.new(RX * 2, RH, 0.2), CFrame.new(at(0, FY + RH / 2, -RZ - 0.1)), WALL, Enum.Material.Plaster)
	P("WallLeft", Vector3.new(0.2, RH, RZ * 2), CFrame.new(at(-RX - 0.1, FY + RH / 2, 0)), WALL, Enum.Material.Plaster)
	for _, w in { { Vector3.new(RX * 2, 1.4, 0.06), CFrame.new(at(0, FY + 0.7, -RZ + 0.02)) }, { Vector3.new(RX * 2, 1.4, 0.06), CFrame.new(at(0, FY + 0.7, RZ - 0.02)) }, { Vector3.new(0.06, 1.4, RZ * 2), CFrame.new(at(-RX + 0.02, FY + 0.7, 0)) } } do
		P("Wainscot", w[1], w[2], WOOD, Enum.Material.Wood)
	end
	P("MapBoard", Vector3.new(4, 2.4, 0.08), CFrame.new(at(-0.6, FY + 3.0, -RZ + 0.06)), Color3.fromRGB(206, 196, 160), Enum.Material.SmoothPlastic)
	P("MapFrame", Vector3.new(4.2, 2.6, 0.05), CFrame.new(at(-0.6, FY + 3.0, -RZ + 0.03)), WOOD, Enum.Material.Wood)
	for k = 1, 14 do
		local u = k / 14
		P("Coast", Vector3.new(0.4, 0.06, 0.02), CFrame.new(at(-2.2 + u * 3.2, FY + 2.2 + math.sin(u * 4) * 0.5 + u * 0.9, -RZ + 0.11)) * A3(0, 0, 30 + math.cos(u * 4) * 30), Color3.fromRGB(80, 90, 110))
	end
	for k = 1, 6 do P("Pin", Vector3.new(0.06, 0.06, 0.06), CFrame.new(at(-2 + rng:NextNumber(0, 3), FY + rng:NextNumber(2.2, 3.8), -RZ + 0.12)), Color3.fromRGB(190, 30, 30), Enum.Material.SmoothPlastic, Enum.PartType.Ball) end
	P("Cabinet", Vector3.new(1.6, 3.0, 0.9), CFrame.new(at(-RX + 0.9, FY + 1.5, -RZ + 0.6)), WOOD, Enum.Material.Wood)
	for k = 0, 3 do P("Drawer", Vector3.new(1.3, 0.6, 0.04), CFrame.new(at(-RX + 0.9, FY + 0.45 + k * 0.7, -RZ + 1.06)), DARK, Enum.Material.Wood) end
	P("CaseBack", Vector3.new(0.06, 3.4, 2.4), CFrame.new(at(-RX + 0.13, FY + 1.7, 1.8)), DARK, Enum.Material.Wood)
	for _, z in { 0.62, 2.98 } do P("CaseSide", Vector3.new(0.6, 3.4, 0.08), CFrame.new(at(-RX + 0.4, FY + 1.7, z)), WOOD, Enum.Material.Wood) end
	for sh = 0, 4 do P("Shelf", Vector3.new(0.6, 0.06, 2.4), CFrame.new(at(-RX + 0.4, FY + 0.47 + sh * 0.8, 1.8)), WOOD, Enum.Material.Wood) end
	P("CaseTop", Vector3.new(0.66, 0.08, 2.5), CFrame.new(at(-RX + 0.42, FY + 3.42, 1.8)), DARK, Enum.Material.Wood)
	for sh = 0, 3 do
		local y = FY + 0.5 + sh * 0.8
		local z = 0.7
		while z < 2.9 do
			local w = rng:NextNumber(0.05, 0.12)
			local bh = rng:NextNumber(0.45, 0.62)
			P("Book", Vector3.new(0.4, bh, w), CFrame.new(at(-RX + 0.42, y + bh / 2, z + w / 2)), Color3.fromRGB(rng:NextInteger(60, 140), rng:NextInteger(40, 80), rng:NextInteger(30, 60)), Enum.Material.SmoothPlastic)
			z += w + 0.01
		end
	end
	P("ClockFace", Vector3.new(0.06, 0.8, 0.8), CFrame.new(at(-RX + 0.05, FY + 3.9, -0.8)) * A3(0, 0, 90), Color3.fromRGB(236, 230, 214), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	P("ClockRim", Vector3.new(0.05, 0.9, 0.9), CFrame.new(at(-RX + 0.03, FY + 3.9, -0.8)) * A3(0, 0, 90), DARK, Enum.Material.Wood, Enum.PartType.Cylinder)
	P("CoatStand", Vector3.new(0.08, 3.2, 0.08), CFrame.new(at(2.9, FY + 1.6, RZ - 0.6)), DARK, Enum.Material.Wood)
	P("Sword", Vector3.new(0.06, 1.6, 0.08), CFrame.new(at(3.05, FY + 1.6, RZ - 0.55)) * A3(0, 0, 6), Color3.fromRGB(40, 34, 28), Enum.Material.Leather)
	P("HungCoat", Vector3.new(0.7, 1.4, 0.4), CFrame.new(at(2.9, FY + 2.4, RZ - 0.62)), Color3.fromRGB(110, 100, 66), Enum.Material.Fabric)
	local DY = FY + 1.13
	P("Desk", Vector3.new(2.6, 0.1, 1.3), CFrame.new(at(0, DY - 0.05, -0.6)), WOOD, Enum.Material.Wood)
	P("DeskEdge", Vector3.new(2.64, 0.06, 1.34), CFrame.new(at(0, DY - 0.12, -0.6)), DARK, Enum.Material.Wood)
	for _, sx in { -1, 1 } do
		P("Pedestal", Vector3.new(0.8, 1.03, 1.2), CFrame.new(at(sx * 0.85, FY + 0.52, -0.6)), WOOD:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Wood)
		for k = 0, 2 do P("DeskDrawer", Vector3.new(0.66, 0.26, 0.03), CFrame.new(at(sx * 0.85, FY + 0.22 + k * 0.32, 0.01)), DARK, Enum.Material.Wood) end
	end
	P("Blotter", Vector3.new(1.5, 0.02, 0.9), CFrame.new(at(0, DY + 0.01, -0.55)), Color3.fromRGB(46, 70, 52), Enum.Material.Leather)
	for k = 2, 1, -1 do P("OldSheet", Vector3.new(0.66, 0.006, 0.47), CFrame.new(at(0.03 * k, DY + 0.024 + k * 0.002, -0.5 - 0.02 * k)) * A3(0, -4 * k, 0), Color3.fromRGB(226, 216, 190), Enum.Material.SmoothPlastic) end
	local sheet = P("Sheet", Vector3.new(0.66, 0.006, 0.47), CFrame.new(at(0, DY + 0.032, -0.48)) * A3(0, 183, 0), Color3.fromRGB(236, 226, 198), Enum.Material.SmoothPlastic)
	local dec = Instance.new("Decal"); dec.Texture = SHEET; dec.Face = Enum.NormalId.Top; dec.Color3 = Color3.fromRGB(226, 218, 200); dec.Parent = sheet
	local sheetCF0 = sheet.CFrame
	P("Pencil", Vector3.new(0.26, 0.012, 0.012), CFrame.new(at(0.46, DY + 0.03, -0.32)) * A3(0, 30, 0), Color3.fromRGB(70, 90, 60), Enum.Material.Wood, Enum.PartType.Cylinder)
	P("Ruler", Vector3.new(0.5, 0.006, 0.04), CFrame.new(at(-0.42, DY + 0.026, -0.2)) * A3(0, -8, 0), Color3.fromRGB(214, 196, 150), Enum.Material.Wood)
	P("Folder", Vector3.new(0.5, 0.03, 0.36), CFrame.new(at(1.0, DY + 0.03, -0.4)) * A3(0, 10, 0), Color3.fromRGB(150, 126, 80), Enum.Material.SmoothPlastic)
	P("InkStand", Vector3.new(0.22, 0.06, 0.14), CFrame.new(at(0.5, DY + 0.03, -1.05)), Color3.fromRGB(40, 36, 32), Enum.Material.Marble)
	P("Inkwell", Vector3.new(0.07, 0.08, 0.07), CFrame.new(at(0.45, DY + 0.1, -1.05)), Color3.fromRGB(30, 30, 40), Enum.Material.Glass)
	P("Pen", Vector3.new(0.2, 0.012, 0.012), CFrame.new(at(0.56, DY + 0.12, -1.05)) * A3(0, 0, 40), Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	P("TeaCup", Vector3.new(0.09, 0.1, 0.1), CFrame.new(at(0.85, DY + 0.05, -0.15)) * A3(0, 0, 90), Color3.fromRGB(226, 222, 210), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	P("Saucer", Vector3.new(0.015, 0.16, 0.16), CFrame.new(at(0.85, DY + 0.008, -0.15)) * A3(0, 0, 90), Color3.fromRGB(226, 222, 210), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	P("Phone", Vector3.new(0.22, 0.12, 0.2), CFrame.new(at(1.05, DY + 0.06, -0.95)), Color3.fromRGB(24, 22, 20), Enum.Material.SmoothPlastic)
	P("Handset", Vector3.new(0.26, 0.05, 0.06), CFrame.new(at(1.05, DY + 0.15, -0.95)), Color3.fromRGB(24, 22, 20), Enum.Material.SmoothPlastic)
	P("LampBase", Vector3.new(0.05, 0.22, 0.22), CFrame.new(at(1.0, DY + 0.03, -1.05)) * A3(0, 0, 90), Color3.fromRGB(40, 60, 46), Enum.Material.Metal, Enum.PartType.Cylinder)
	P("LampStem", Vector3.new(0.03, 0.5, 0.03), CFrame.new(at(1.0, DY + 0.28, -1.05)), Color3.fromRGB(150, 130, 70), Enum.Material.Metal)
	local shade = P("LampShade", Vector3.new(0.26, 0.14, 0.26), CFrame.new(at(0.92, DY + 0.52, -0.95)) * A3(20, 0, -20), Color3.fromRGB(40, 64, 48), Enum.Material.Metal)
	local ll = Instance.new("SpotLight"); ll.Face = Enum.NormalId.Bottom; ll.Angle = 90; ll.Range = 4.5; ll.Brightness = 1.6; ll.Color = Color3.fromRGB(255, 206, 150); ll.Parent = shade
	light(at(RX - 0.6, FY + 2.8, 0), 14, 1.5, Color3.fromRGB(255, 230, 196), true)
	light(at(-1.2, FY + 2.6, 0.4), 11, 0.7, Color3.fromRGB(255, 210, 160), false)
	P("CeilingLamp", Vector3.new(0.5, 0.25, 0.5), CFrame.new(at(0, FY + RH - 0.35, 0)), Color3.fromRGB(230, 220, 196), Enum.Material.Glass, Enum.PartType.Ball)
	P("LampCord", Vector3.new(0.03, 0.3, 0.03), CFrame.new(at(0, FY + RH - 0.1, 0)), Color3.fromRGB(30, 30, 30))
	light(at(0, FY + RH - 0.6, 0), 9, 0.5, Color3.fromRGB(255, 214, 170), false)
	do
		local d = P("MoteSrc", Vector3.new(2.5, 3, 3), CFrame.new(at(RX - 1.6, FY + 2.4, 0)), Color3.new(1, 1, 1))
		d.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Rate = 10; e.Lifetime = NumberRange.new(5, 9); e.Speed = NumberRange.new(0.02, 0.08)
		e.SpreadAngle = Vector2.new(180, 180); e.Size = NumberSequence.new(0.025); e.LightEmission = 0.6; e.Color = ColorSequence.new(Color3.fromRGB(255, 236, 200))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Acceleration = Vector3.new(0, -0.01, 0); e.Parent = d
	end
	local pool = P("SunPatch", Vector3.new(2.6, 0.01, 1.8), CFrame.new(at(2.6, FY + 0.03, 0.3)), Color3.fromRGB(255, 226, 170), Enum.Material.Neon)
	pool:Destroy()

	local MODEL = at(-0.72, DY, -0.95)
	P("Plinth", Vector3.new(0.62, 0.05, 0.3), CFrame.new(MODEL + Vector3.new(0, 0.025, 0)), Color3.fromRGB(58, 36, 22), Enum.Material.Wood)
	P("PlinthEdge", Vector3.new(0.66, 0.015, 0.34), CFrame.new(MODEL + Vector3.new(0, 0.008, 0)), Color3.fromRGB(40, 24, 14), Enum.Material.Wood)
	P("Plate", Vector3.new(0.16, 0.03, 0.004), CFrame.new(MODEL + Vector3.new(0, 0.025, 0.152)), Color3.fromRGB(176, 146, 70), Enum.Material.Metal)
	local wm = SQ.TankPreviews:FindFirstChild("HoRi")
	if wm then
		local mm = wm:Clone()
		for _, n in { "Antennas", "Interior", "InnerGunner", "InnerLoader" } do local x = mm:FindFirstChild(n); if x then x:Destroy() end end
		for _, d in mm:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
				d.Material = Enum.Material.Wood
				d.Color = Color3.fromRGB(176, 128, 80):Lerp(Color3.fromRGB(128, 86, 50), rng:NextNumber(0, 0.35))
				if d:IsA("MeshPart") then d.TextureID = "" end
				if d.Name:match("Track") or d.Name:match("Tyre") then d.Color = Color3.fromRGB(84, 54, 32) end
				if d.Name == "HR_TailLens" then d.Transparency = 1 end
			elseif d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") or d:IsA("LuaSourceContainer") or d:IsA("ParticleEmitter") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy() end
		end
		mm.Parent = S.folder
		local _, sz = mm:GetBoundingBox()
		pcall(function() mm:ScaleTo(mm:GetScale() * 0.56 / math.max(sz.Z, sz.X)) end)
		local cf, sz2 = mm:GetBoundingBox()
		mm:PivotTo(CFrame.new(MODEL + Vector3.new(0, 0.05 + sz2.Y / 2, 0)) * A3(0, 128, 0) * (CFrame.new(cf.Position):Inverse() * mm:GetPivot()))
	end

	local seat = at(0, FY, 0.55)
	P("ChairSeat", Vector3.new(0.75, 0.08, 0.7), CFrame.new(seat + Vector3.new(0, 0.7, 0.05)), WOOD, Enum.Material.Wood)
	P("ChairBack", Vector3.new(0.75, 1.1, 0.07), CFrame.new(seat + Vector3.new(0, 1.3, 0.42)) * A3(-8, 0, 0), WOOD, Enum.Material.Wood)
	for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do P("ChairLeg", Vector3.new(0.06, 0.7, 0.06), CFrame.new(seat + Vector3.new(sx * 0.32, 0.35, 0.05 + sz * 0.3)), WOOD, Enum.Material.Wood) end end
	local off = S.actor(CFrame.lookAt(seat, seat + Vector3.new(0, 0, -1)), 2.55, tmpl)
	local povArms = {}
	if off then
		local m = off.Model
		makeOfficer(m)
		for _, side in { "Right", "Left" } do
			local la, h = m:FindFirstChild(side .. "LowerArm"), m:FindFirstChild(side .. "Hand")
			if la and h then
				local a2 = la:Clone(); local h2 = h:Clone()
				for _, q in { a2, h2 } do
					q:ClearAllChildren(); q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false; q.Parent = S.folder
				end
				a2.Color = Color3.fromRGB(116, 104, 70)
				a2.Size = a2.Size * Vector3.new(0.55, 1.15, 0.55); h2.Size = h2.Size * 0.62; local hd = m:FindFirstChild("Head"); if hd then h2.Color = hd.Color end
				local cuff = P(side .. "Cuff", Vector3.new(a2.Size.X * 1.1, 0.03, a2.Size.Z * 1.1), CFrame.new(), Color3.fromRGB(96, 86, 56), Enum.Material.Fabric)
				povArms[side] = { Arm = a2, Hand = h2, Cuff = cuff }
			end
		end
		off.base = { Root = CFrame.new(0, -0.5, 0.05), RH = CFrame.Angles(math.rad(90), 0, math.rad(4)), LH = CFrame.Angles(math.rad(90), 0, math.rad(-4)),
			RK = CFrame.Angles(math.rad(-88), 0, 0), LK = CFrame.Angles(math.rad(-88), 0, 0),
			RS = CFrame.Angles(math.rad(48), 0, math.rad(-6)), LS = CFrame.Angles(math.rad(48), 0, math.rad(6)), RE = CFrame.Angles(math.rad(48), 0, 0), LE = CFrame.Angles(math.rad(48), 0, 0) }
		off.look = 0
		S.every(function()
			local p = {}
			for k, v in off.base do p[k] = v end
			local t = os.clock()
			p.Neck = CFrame.Angles(math.rad(-4 + math.sin(t * 0.8) * 1.2), math.rad(-off.look * 0.62), 0)
			p.Waist = CFrame.Angles(math.rad(-10 + math.sin(t * 1.1) * 0.8), math.rad(-off.look * 0.38), 0)
			off.pose(p)
		end)
		off.hide = function(h) for _, d in m:GetDescendants() do if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = h and 1 or 0 end end end
		off.hide(true)
	end
	local function setArm(side, handPos, dir)
		local A = povArms[side]
		if not A then return end
		dir = dir.Unit
		local yAx = -dir
		local palm = side == "Right" and Vector3.new(0, 1, 0) or Vector3.new(0, -1, 0)
		local xAx = (palm - yAx * palm:Dot(yAx)).Unit
		local zAx = xAx:Cross(yAx)
		local hl = A.Hand.Size.Y
		local hcf = CFrame.fromMatrix(handPos, xAx, yAx, zAx)
		A.Hand.CFrame = hcf
		local wrist = handPos + yAx * (hl / 2)
		A.Arm.CFrame = CFrame.fromMatrix(wrist + yAx * (A.Arm.Size.Y / 2) + Vector3.new(0, -0.02, 0), xAx, yAx, zAx)
		A.Cuff.CFrame = CFrame.fromMatrix(wrist + yAx * 0.05, xAx, yAx, zAx)
	end
	local function armsVisible(v)
		for _, A in povArms do for _, q in { A.Arm, A.Hand, A.Cuff } do q.LocalTransparencyModifier = v and 0 or 1 end end
	end

	-- ================================== THE FILM ==================================
	local EYE = at(0, FY + 1.86, 0.40)
	local clock = S.sound(CLOCK, at(-RX, FY + 3.9, -0.8), 0.08, 1.6, true, 12)
	local cheerIn = S.sound(CHEER, at(RX + 3, FY + 2, 0), 0.0, 1.0, true, 30)
	local wind = S.sound(SND.Wind, at(RX + 2, FY + 2, 0), 0.05, 0.8, true, 40)
	S.fov(50)
	S.focus(0.95, 0.4)
	sway = 1
	local RH0 = at(0.42, DY + 0.035, -0.42)
	setArm("Left", at(-0.46, DY + 0.035, -0.44), Vector3.new(0.35, -0.04, -1))
	setArm("Right", RH0, Vector3.new(-0.32, -0.04, -1))
	armsVisible(true)
	local d0 = CFrame.lookAt(EYE, at(0.02, DY, -0.5))
	local d1 = CFrame.lookAt(EYE + Vector3.new(0, -0.08, -0.1), at(-0.05, DY, -0.52))
	S.camCF = eye(d0)
	S.unblack(1.2)
	K.card({ "ARMY TECHNICAL BUREAU", "Summer 1945" }, 4)
	SCN.spawn(function() path({ d0, d1 }, 4.2) end)
	S.wait(3.6)
	SCN.spawn(function()
		local t, Tm = 0, 1.5
		while t < Tm do
			t += RunService.RenderStepped:Wait() * S.speed()
			local k = smooth(math.min(1, t / Tm))
			sheet.CFrame = sheetCF0 * CFrame.new(-0.3 * k, 0.004, -0.14 * k) * A3(0, -14 * k, 0)
			setArm("Right", RH0 + Vector3.new(0.3 * k, 0.03 * math.sin(k * math.pi), 0.14 * k), Vector3.new(-0.32 + 0.1 * k, -0.04, -1))
		end
	end)
	S.wait(0.6)
	S.focus(1.25, 0.35)
	local m0 = CFrame.lookAt(EYE + Vector3.new(0, -0.08, -0.12), MODEL + Vector3.new(0, 0.12, 0))
	local m1 = CFrame.lookAt(EYE + Vector3.new(-0.2, -0.22, -0.45), MODEL + Vector3.new(0, 0.1, 0))
	path({ d1, m0 }, 1.3)
	path({ m0, m1 }, 3.0)
	TS:Create(cheerIn, TweenInfo.new(2.5), { Volume = 0.24 * (S.vol or 1) }):Play()
	hold(m1, 0.5)
	S.focus(6, 4)
	armsVisible(false)
	local w0 = CFrame.lookAt(EYE + Vector3.new(0.05, 0.1, 0), EYE + Vector3.new(1, -0.1, -0.1))
	local w1 = CFrame.lookAt(EYE + Vector3.new(0.6, 0.45, 0.05), HORI + Vector3.new(0, 2, 0))
	path({ m1, w0, w1 }, 2.2)
	S.focus(26, 14)
	hold(w1, 1.6)
	sway = 0
	clock.Volume = 0
	if off then off.hide(false); off.look = 85 end
	S.fov(36)
	local wc = at(RX + 0.05, FY + 2.3, 0)
	local o0 = CFrame.lookAt(at(RX + 2.4, FY + 2.15, 0.45), at(0, FY + 1.8, 0.5))
	S.camCF = o0
	S.focus(2.6, 1.6)
	cheerIn.Volume = 0
	local cheer = S.sound(CHEER, HORI + Vector3.new(0, 3, 0), 0.75, 1.0, true, 80)
	wind.Volume = 0.12 * (S.vol or 1)
	S.wait(1.8)
	S.focus(24, 30)
	local look = HORI + Vector3.new(0, 2.2, 0)
	-- (always looking back at the building: his window shrinks into the facade, then the crowd and the tank rise
	--  into the bottom of the frame as the camera passes back over them)
	local ps = { at(RX + 2.4, FY + 2.15, 0.45), at(RX + 6.5, FY + 3.0, 0.4), at(RX + 15.5, FY + 4.7, 1.2), at(RX + 27.5, FY + 4.2, 2.6), at(RX + 37.5, FY + 0.2, 4) }
	local ts = { at(0, FY + 1.8, 0.5), at(0.5, FY + 1.9, 0.4), at(RX, FY + 1.8, 0.3), at(RX + 5, FY - 0.6, 0.6), HORI + Vector3.new(-6, 3.2, 0) }
	S.fov(44, 6)
	cheerT = 4.4
	crane(ps, ts, 8.5)
	S.focus(15, 8)
	SCN.spawn(function() crane({ ps[#ps], HORI + Vector3.new(14, 6.2, 2.8) }, { ts[#ts], HORI + Vector3.new(-5, 3.0, 0) }, 4.2) end)
	S.wait(3.6)
	S.black(1.4)
	K.silence()
	S.wait(0.6)
end

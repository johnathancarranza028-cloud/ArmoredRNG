local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	CutsceneOI - "The hundred-tonne secret". Dawn, 1945: the Mitsubishi proving ground at Sagamihara, mist lying on
	the wet earth, a travelling gantry still standing over the place it was put together. Out of the dark, one road
	wheel. Back along the run of the track: wheel after wheel after wheel, while the two little forward turrets
	swing out like the arms of a sentry. Up the side of the hull, past men who stop walking to look at it, to the
	main turret and the gun. Then the engine opens up and the whole thing lurches forward: the ground shakes, the
	puddles shiver, dust slides off the plates, the crows go up off the gantry. Low under its nose as it settles,
	the turret turning to look down at you; and last, the whole yard in the mist - the men, the gantry, the thing
	they built.
	No voices, no music: the engine, the tracks, the gear of the turrets, the birds, the wind.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1945)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local RunService = game:GetService("RunService")
	local Lighting = game:GetService("Lighting")
	local SQ = script.Parent
	local SFX = { Wings = "rbxassetid://9113444620", Crash = "rbxassetid://9126260819", Thunder = "rbxassetid://9120018695" }
	local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local VOL = S.vol or 1

	S.light({ ClockTime = 6.45, Brightness = 2.2, Ambient = Color3.fromRGB(46, 46, 54), OutdoorAmbient = Color3.fromRGB(128, 124, 136),
		FogColor = Color3.fromRGB(200, 190, 182), FogStart = 30, FogEnd = 420, ExposureCompensation = 0.15, GeographicLatitude = 35,
		EnvironmentDiffuseScale = 0.35, EnvironmentSpecularScale = 0.6,
		Atmosphere = { Density = 0.48, Color = Color3.fromRGB(214, 200, 186), Decay = Color3.fromRGB(176, 132, 100), Haze = 2.4, Glare = 1.6, Offset = 0.1 } })
	S.grade({ Contrast = 0.16, Saturation = -0.1, Tint = Color3.fromRGB(255, 238, 220) })
	S.groundAt = function() return O.Y end

	local sd = Lighting:GetSunDirection()
	local hz = Vector3.new(sd.X, 0, sd.Z)
	hz = hz.Magnitude > 0.05 and hz.Unit or Vector3.xAxis
	local SA = math.rad(40)
	local X0 = hz * math.cos(SA) + hz:Cross(Vector3.yAxis) * math.sin(SA)
	local H = CFrame.fromMatrix(O, X0, Vector3.yAxis, X0:Cross(Vector3.yAxis))
	local function at(x, y, z) return H:PointToWorldSpace(Vector3.new(x, y, z)) end
	local function cf(x, y, z, ry, rx, rz) return H * CFrame.new(x, y, z) * A3(rx or 0, ry or 0, rz or 0) end
	local function P(name, size, c, col, mat, shape) return S.P(name, size, c, col, mat or Enum.Material.SmoothPlastic, shape) end
	local function smooth(k) return k * k * (3 - 2 * k) end
	local function cr(a, b, c, d, u) return 0.5 * ((2 * b) + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u * u * u) end
	local function spline(pts, k)
		local n = #pts
		if n == 1 then return pts[1] end
		local f = k * (n - 1)
		local i = math.min(n - 1, math.floor(f) + 1)
		return cr(pts[math.max(1, i - 1)], pts[i], pts[i + 1], pts[math.min(n, i + 2)], f - (i - 1))
	end
	local shake, shakeFloor = 0, 0
	S.every(function(dt) shake = math.max(shakeFloor, shake - dt * 1.6) end)
	local function breath(c)
		local t = os.clock()
		local s = shake
		local j = s > 0 and CFrame.new(math.noise(t * 17, 1) * 0.06 * s, math.noise(t * 19, 2) * 0.09 * s, 0) * CFrame.Angles(math.rad(math.noise(t * 15, 3) * 0.7 * s), math.rad(math.noise(t * 13, 4) * 0.5 * s), math.rad(math.noise(t * 11, 5) * 0.5 * s)) or CFrame.new()
		return c * CFrame.Angles(math.rad(math.sin(t * 0.7) * 0.2), math.rad(math.sin(t * 0.53 + 2) * 0.26), 0) * j
	end
	local function crane(ps, ts, T, ease)
		local t = 0
		while t < T do
			t += RunService.RenderStepped:Wait() * S.speed()
			local k = (ease or smooth)(math.min(1, t / T))
			S.camCF = breath(CFrame.lookAt(spline(ps, k), spline(ts, k)))
		end
	end
	local function shot(T, fn)
		local t = 0
		while t < T do
			t += RunService.RenderStepped:Wait() * S.speed()
			S.camCF = breath(fn(t))
		end
	end

	-- ================================== THE YARD ==================================
	P("Ground", Vector3.new(600, 2, 600), cf(0, -1, 0), Color3.fromRGB(78, 86, 58), Enum.Material.Grass)
	P("YardEarth", Vector3.new(80, 0.04, 56), cf(0, 0.02, 0), Color3.fromRGB(86, 74, 58), Enum.Material.Ground)
	P("Road", Vector3.new(200, 0.06, 9), cf(60, 0.03, 0), Color3.fromRGB(80, 68, 52), Enum.Material.Mud)
	for _, z in { -1.9, 1.9 } do P("Rut", Vector3.new(140, 0.07, 1.4), cf(40, 0.035, z), Color3.fromRGB(64, 54, 42), Enum.Material.Mud).CastShadow = false end
	for k = 1, 10 do
		local s = P("TrackMark", Vector3.new(rng:NextNumber(6, 14), 0.02, 1.1), cf(rng:NextNumber(-30, 20), 0.045, rng:NextNumber(-20, 20), rng:NextNumber(-40, 40)), Color3.fromRGB(70, 58, 46), Enum.Material.Mud)
		s.CastShadow = false
	end
	local PUD = { { 14, -1.9, 1.3 }, { 19, 1.9, 1.0 }, { 23.5, -2.2, 1.6 }, { 8, 5.6, 1.2 }, { -12, -6.5, 1.5 }, { 28, 3, 1.1 }, { -4, 9, 1.4 }, { 11, -8.5, 1.8 } }
	local puddles = {}
	for _, d in PUD do
		local x, z, r = d[1], d[2], d[3]
		local p = P("Puddle", Vector3.new(0.02, r * 2, r * 2), cf(x, 0.075, z) * A3(0, 0, 90), Color3.fromRGB(70, 74, 82), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		p.Reflectance = 0.12; p.Transparency = 0.1; p.Color = Color3.fromRGB(52, 54, 58); p.CastShadow = false
		table.insert(puddles, { P = at(x, 0.08, z), R = r })
	end
	local function ripple(pt, size)
		local r = P("Ripple", Vector3.new(0.01, 0.2, 0.2), CFrame.new(pt + Vector3.new(0, 0.012, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(214, 210, 206), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		r.Transparency = 0.5; r.CastShadow = false
		SCN.spawn(function()
			local t = 0
			while t < 1.4 and r.Parent do
				t += RunService.RenderStepped:Wait() * S.speed()
				local d = 0.2 + t * (size or 1.6)
				r.Size = Vector3.new(0.01, d, d); r.Transparency = 0.5 + t / 1.4 * 0.5
			end
			r:Destroy()
		end)
	end

	local STEEL = Color3.fromRGB(60, 62, 60)
	local GH, GW = 12.5, 17
	for _, gz in { -GW, GW } do
		for _, gx in { -2.6, 2.6 } do
			P("GantryPost", Vector3.new(0.45, GH, 0.45), cf(gx, GH / 2, gz), STEEL, Enum.Material.Metal)
		end
		local flip = 1
		for y = 1.2, GH - 1, 2.2 do
			P("GantryRung", Vector3.new(5.2, 0.18, 0.18), cf(0, y, gz), STEEL, Enum.Material.Metal)
			local len = math.sqrt(5.2 ^ 2 + 2.2 ^ 2)
			P("GantryBrace", Vector3.new(len, 0.14, 0.14), cf(0, y + 1.1, gz) * A3(0, 0, math.deg(math.atan2(2.2, 5.2)) * flip), STEEL, Enum.Material.Metal)
			flip = -flip
		end
		P("GantryFoot", Vector3.new(7, 0.6, 1.2), cf(0, 0.3, gz), STEEL, Enum.Material.Metal)
		P("Rail", Vector3.new(60, 0.16, 0.3), cf(0, 0.08, gz), Color3.fromRGB(84, 80, 74), Enum.Material.Metal)
		for x = -28, 28, 1.4 do P("Sleeper", Vector3.new(0.4, 0.08, 1.4), cf(x, 0.04, gz), Color3.fromRGB(76, 62, 46), Enum.Material.Wood).CastShadow = false end
	end
	for _, gx in { -2.6, 2.6 } do P("Girder", Vector3.new(0.6, 1.1, GW * 2 + 1.4), cf(gx, GH + 0.55, 0), Color3.fromRGB(82, 80, 66), Enum.Material.Metal) end
	for z = -GW + 1, GW - 1, 1.6 do P("GirderTie", Vector3.new(5.8, 0.16, 0.16), cf(0, GH + 1.05, z), STEEL, Enum.Material.Metal) end
	P("Crab", Vector3.new(4.2, 1.1, 2.2), cf(0, GH + 1.6, -1.5), Color3.fromRGB(90, 86, 70), Enum.Material.Metal)
	for _, gx in { -0.15, 0.15 } do P("HookRope", Vector3.new(0.06, 1.6, 0.06), cf(gx, GH + 0.25, -1.5), Color3.fromRGB(40, 40, 40), Enum.Material.Metal) end
	P("HookBlock", Vector3.new(0.7, 0.9, 0.5), cf(0, GH - 1.0, -1.5), Color3.fromRGB(150, 122, 44), Enum.Material.Metal)
	P("Hook", Vector3.new(0.18, 0.7, 0.5), cf(0, GH - 1.75, -1.5), Color3.fromRGB(46, 44, 42), Enum.Material.Metal)
	local SHOPX = -30
	P("Shop", Vector3.new(16, 14, 34), cf(SHOPX, 7, 0), Color3.fromRGB(96, 88, 78), Enum.Material.Brick)
	P("ShopRoof", Vector3.new(17, 0.5, 35), cf(SHOPX, 14.6, 0), Color3.fromRGB(62, 62, 60), Enum.Material.Metal)
	P("ShopDoor", Vector3.new(0.2, 11, 10), cf(SHOPX + 8.05, 5.5, 0), Color3.fromRGB(18, 18, 20), Enum.Material.SmoothPlastic)
	for _, s in { -1, 1 } do P("ShopDoorLeaf", Vector3.new(0.3, 11.4, 5.4), cf(SHOPX + 8.35, 5.7, s * 8), Color3.fromRGB(70, 74, 66), Enum.Material.Metal) end
	do
		local sign = P("ShopSign", Vector3.new(0.12, 1.4, 6), cf(SHOPX + 8.15, 12.4, 0), Color3.fromRGB(222, 214, 196), Enum.Material.WoodPlanks)
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Right; sg.CanvasSize = Vector2.new(600, 140); sg.LightInfluence = 1; sg.Parent = sign
		local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "三菱重工 東京機器製作所"; tl.TextScaled = true
		tl.Font = Enum.Font.SourceSansBold; tl.TextColor3 = Color3.fromRGB(30, 28, 26); tl.Parent = sg
	end
	P("Chimney", Vector3.new(2, 26, 2), cf(SHOPX - 6, 13, 12), Color3.fromRGB(110, 84, 70), Enum.Material.Brick)
	do
		local top = P("ChimneyTop", Vector3.new(1.6, 0.4, 1.6), cf(SHOPX - 6, 26.2, 12), Color3.fromRGB(60, 50, 46), Enum.Material.Brick)
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(150, 146, 144)); e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 7) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(10, 14); e.Speed = NumberRange.new(1.2, 1.8); e.Acceleration = Vector3.new(0.4, 0.1, 0.2); e.Rate = 2; e.RotSpeed = NumberRange.new(-10, 10); e.Parent = top
		e:Emit(16)
	end
	for k = 1, 6 do
		local x, z = rng:NextNumber(-90, -55), rng:NextNumber(-60, 60)
		P("FarWorks", Vector3.new(rng:NextNumber(14, 26), rng:NextNumber(8, 16), rng:NextNumber(14, 30)), cf(x, 5, z), Color3.fromRGB(104, 100, 96), Enum.Material.Concrete)
	end
	for k = 1, 6 do P("Drum", Vector3.new(1.2, 0.85, 0.85), cf(-15 + (k % 3) * 0.95, 0.6, 13 + math.floor(k / 3) * 0.95) * A3(0, 0, 90), Color3.fromRGB(64, 74, 58), Enum.Material.Metal, Enum.PartType.Cylinder) end
	for k = 1, 7 do P("TrackLinks", Vector3.new(1.4, 0.25, 1.1), cf(-14, 0.13 + (k - 1) * 0.25, -14, rng:NextNumber(-6, 6)), Color3.fromRGB(56, 50, 44), Enum.Material.DiamondPlate) end
	for k = 1, 5 do P("Crate", Vector3.new(1.4, 0.9, 1), cf(-19 + k * 1.6, 0.45, -17, rng:NextNumber(-8, 8)), Color3.fromRGB(116, 94, 64), Enum.Material.WoodPlanks) end
	for x = 30, 180, 15 do
		P("TelePole", Vector3.new(0.3, 9, 0.3), cf(x, 4.5, 7), Color3.fromRGB(90, 74, 56), Enum.Material.Wood)
		P("TeleArm", Vector3.new(0.2, 0.2, 1.8), cf(x, 8.4, 7), Color3.fromRGB(90, 74, 56), Enum.Material.Wood)
	end
	for k = 1, 28 do
		local x, z = rng:NextNumber(-40, 180), (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(36, 80)
		K.pine(at(x, 0, z), rng:NextNumber(18, 30))
	end
	for k = 1, 5 do P("Hill", Vector3.new(180, 50, 180), cf(320 + k * 30, -16, -240 + k * 110, rng:NextNumber(0, 90)), Color3.fromRGB(80, 90, 72), Enum.Material.Grass) end
	do
		local m = P("Mist", Vector3.new(90, 0.4, 70), cf(0, 0.5, 0), Color3.new(1, 1, 1)); m.Transparency = 1; m.CastShadow = false
		local e = Instance.new("ParticleEmitter"); e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(230, 224, 216)); e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 9) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.86), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(10, 16); e.Speed = NumberRange.new(0.1, 0.25); e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(0.06, 0.02, 0)
		e.Rate = 9; e.RotSpeed = NumberRange.new(-6, 6); e.Parent = m
		e:Emit(110)
	end

	-- ================================== THE O-I ==================================
	local XS, XE = 0, 5.5
	local function base(x) return cf(x, 0, 0, -90) end
	local T = S.tank("OI", base(XS))
	if not T then return end
	T.__dust = true
	if T.Turret then T.Turret.Pitch = 0; T.Turret.Yaw = 0 end
	for _, r in T.Subs do r.Yaw = 0 end
	T.place(base(XS))
	-- (lay the tracks round the running gear: over the idler and sprocket, under the road wheels, back over the rollers)
	for _, ch in T.Chains do for _, l in ch.Links do pcall(function() l[1]:Destroy(); l[2]:Destroy() end) end end
	table.clear(T.Chains)
	pcall(K.fitTracks, T, { wheelHull = true })
	-- (the links are only laid out when the tank rolls: roll it a hair forward and back)
	T.place(base(XS) * CFrame.new(0, 0, -0.01))
	T.place(base(XS))
	local B0 = base(XS)
	local function tk(x, y, z, B) return (B or T.Base or B0):PointToWorldSpace(Vector3.new(x, y, z)) end
	local HW, HL = T.Size.X / 2, T.Size.Z / 2
	local sub = {}
	for _, r in T.Subs do sub[r.Name] = r end
	local drv = { v = 0 }
	local A1, VM, DEC = 1.4, 2.3, 1.5
	local dA, dD = VM * VM / (2 * A1), VM * VM / (2 * DEC)
	local tA, tD = VM / A1, VM / DEC
	local tC = math.max(0, (XE - XS - dA - dD) / VM)
	local driveT = -1
	local function sAt(u)
		if u <= 0 then return 0, 0 end
		if u < tA then return 0.5 * A1 * u * u, A1 * u end
		u -= tA
		if u < tC then return dA + VM * u, VM end
		u -= tC
		if u < tD then return dA + VM * tC + VM * u - 0.5 * DEC * u * u, VM - DEC * u end
		return XE - XS, 0
	end
	local tStop = tA + tC + tD
	local stopped = false
	local onStop = {}
	S.every(function(dt)
		if driveT < 0 then return end
		driveT += dt
		local s, v = sAt(driveT)
		drv.v = v
		local pitch = 0
		if driveT < tA then pitch = math.rad(0.9) * math.sin(math.min(1, driveT / 0.5) * math.pi / 2) end
		local since = driveT - tStop
		if since > 0 then
			pitch = -math.rad(1.6) * math.exp(-2.4 * since) * math.sin(7 * since)
			if not stopped then stopped = true; for _, f in onStop do SCN.spawn(f) end end
		end
		T.place(base(XS + s) * CFrame.Angles(pitch, 0, 0))
	end)
	SCN.delay(0.3, function() K.engine(T, K.engineId(T), drv, 0.75) end)
	local trk = S.sound(K.ENG.Tracks, at(XS, 1, 0), 0, 0.62, true, 40)
	S.every(function()
		if not trk.Parent then return end
		trk.Parent.CFrame = CFrame.new(T.Base.Position)
		trk.Volume = math.min(1, drv.v / 2) * 0.65 * VOL
		trk.PlaybackSpeed = 0.55 + math.min(drv.v, 6) * 0.05
	end)
	local exh = {}
	for _, sx in { -1, 1 } do
		local p = P("Exhaust", Vector3.new(0.2, 0.2, 0.2), CFrame.new(), Color3.new(1, 1, 1)); p.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(64, 62, 60), Color3.fromRGB(140, 136, 132))
		e.LightInfluence = 1; e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(2.4, 3.6); e.Speed = NumberRange.new(1.4, 2.4); e.SpreadAngle = Vector2.new(20, 20)
		e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(0, 0.6, 0); e.Drag = 0.8; e.RotSpeed = NumberRange.new(-30, 30); e.Rate = 0; e.Parent = p
		table.insert(exh, { P = p, E = e, X = sx })
	end
	S.every(function()
		for _, x in exh do
			x.P.CFrame = T.Base * CFrame.new(x.X * HW * 0.5, T.Size.Y * 0.62, HL * 0.92)
			x.E.Rate = 2 + drv.v * 3
		end
	end)
	local plateDust = {}
	for _, d in { { -1, 0.3 }, { 1, 0.3 }, { -1, -0.4 }, { 1, -0.4 }, { 0, 0.85 } } do
		local p = P("PlateDust", Vector3.new(d[1] == 0 and HW * 1.6 or 0.4, 0.2, d[1] == 0 and 0.6 or HL * 0.7), CFrame.new(), Color3.new(1, 1, 1)); p.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Shape = Enum.ParticleEmitterShape.Box; e.Texture = TEX_SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(176, 160, 132)); e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(1.4, 2.4); e.Speed = NumberRange.new(0.2, 0.6); e.SpreadAngle = Vector2.new(40, 40); e.EmissionDirection = Enum.NormalId.Bottom
		e.Acceleration = Vector3.new(0, -3.5, 0); e.Drag = 1.2; e.Rate = 0; e.Parent = p
		table.insert(plateDust, { P = p, E = e, X = d[1], Z = d[2] })
	end
	S.every(function()
		for _, d in plateDust do
			d.P.CFrame = T.Base * CFrame.new(d.X * (HW - 0.3), d.X == 0 and T.Size.Y * 0.55 or T.Size.Y * 0.48, d.Z * HL)
		end
	end)
	local function shedDust(n) for _, d in plateDust do d.E:Emit(n) end end

	-- ================================== THE PEOPLE ==================================
	local tmpl = SQ.CrewSoldiers:FindFirstChild("Japan")
	local KIT = { "Helmet", "Star", "Havelock", "Pouch", "Canteen", "Bayonet", "BreadBag", "Strap", "Rifle", "Belt", "Puttee" }
	local function strip(m)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then for _, k in KIT do if d.Name:find(k, 1, true) then d:Destroy(); break end end end
		end
	end
	local function onHead(m, size, off, col, mat, shape)
		local head = m:FindFirstChild("Head"); if not head then return end
		local p = Instance.new("Part"); p.Name = "Hat"; p.Size = size; p.Color = col; p.Material = mat; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
		if shape then p.Shape = shape end
		p.CFrame = head.CFrame * off
		local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = p; w.Parent = p; p.Parent = m
	end
	local function headgear(m, kind)
		local head = m:FindFirstChild("Head"); if not head then return end
		local hs = head.Size
		local D = math.max(hs.X, hs.Z) * 1.06
		if kind == "cap" then
			onHead(m, Vector3.new(hs.Y * 0.34, D * 1.04, D * 1.04), CFrame.new(0, hs.Y * 0.45, 0) * A3(0, 0, 90), Color3.fromRGB(116, 106, 74), Enum.Material.Fabric, Enum.PartType.Cylinder)
			onHead(m, Vector3.new(D * 0.7, hs.Y * 0.04, D * 0.3), CFrame.new(0, hs.Y * 0.3, -D * 0.6) * A3(-10, 0, 0), Color3.fromRGB(104, 94, 64), Enum.Material.Fabric)
		elseif kind == "officer" then
			onHead(m, Vector3.new(hs.Y * 0.36, D * 1.12, D * 1.12), CFrame.new(0, hs.Y * 0.5, 0) * A3(0, 0, 90), Color3.fromRGB(110, 100, 66), Enum.Material.Fabric, Enum.PartType.Cylinder)
			onHead(m, Vector3.new(hs.Y * 0.14, D * 1.02, D * 1.02), CFrame.new(0, hs.Y * 0.34, 0) * A3(0, 0, 90), Color3.fromRGB(170, 30, 36), Enum.Material.Fabric, Enum.PartType.Cylinder)
			onHead(m, Vector3.new(D * 0.8, hs.Y * 0.04, D * 0.36), CFrame.new(0, hs.Y * 0.28, -D * 0.6) * A3(-12, 0, 0), Color3.fromRGB(20, 18, 16), Enum.Material.Leather)
		elseif kind == "helmet" then
			onHead(m, Vector3.new(D * 1.1, hs.Y * 0.5, D * 1.1), CFrame.new(0, hs.Y * 0.38, 0), Color3.fromRGB(84, 88, 62), Enum.Material.Metal, Enum.PartType.Ball)
		end
	end
	local KHAKI = Color3.fromRGB(116, 104, 70)
	local function person(feet, look, kind, cloth, h)
		local Ac = S.actor(CFrame.lookAt(feet, Vector3.new(look.X, feet.Y, look.Z)), h or rng:NextNumber(2.42, 2.58), tmpl)
		if not Ac then return end
		strip(Ac.Model)
		if cloth then
			for _, d in Ac.Model:GetDescendants() do
				if d:IsA("BasePart") and d.Name ~= "Hat" then
					if d.Name:match("Torso") or d.Name:match("Arm") or d.Name == "TunicSkirt" or d.Name == "Collar" or d.Name:match("Leg") then d.Color = cloth end
					if d.Name:match("Foot") then d.Color = Color3.fromRGB(34, 30, 26) end
				end
			end
		end
		headgear(Ac.Model, kind)
		Ac.Ph = rng:NextNumber(0, 6.28)
		return Ac
	end
	local walkers = {}
	for i, d in { { 2.0, 10.5, -1.6 }, { 2.9, 11.6, -2.8 } } do
		local A = person(tk(HW + d[1], 0, d[2], B0), tk(HW + d[1], 0, -20, B0), "cap", i == 1 and Color3.fromRGB(150, 148, 134) or Color3.fromRGB(132, 130, 116))
		if A then table.insert(walkers, { A = A, X = HW + d[1], Z0 = d[2], Z1 = d[3], Ph = i * 1.7 }) end
	end
	local officer = person(tk(-HW - 3.6, 0, -HL - 12.5, B0), tk(0, 0, -4, B0), "officer", KHAKI, 2.56)
	local aide = person(tk(-HW - 4.8, 0, -HL - 11.6, B0), tk(0, 0, -4, B0), "officer", KHAKI, 2.5)
	local sentries = {}
	for _, d in { { -HW - 6, -HL - 4 }, { -HW - 7.5, HL + 3 } } do
		local A = person(tk(d[1], 0, d[2], B0), tk(0, 0, 0, B0), "helmet"); if A then table.insert(sentries, A) end
	end
	local glass = officer and P("FieldGlass", Vector3.new(0.34, 0.16, 0.24), CFrame.new(), Color3.fromRGB(30, 30, 28), Enum.Material.Metal)
	local walkT = -1
	local lookUp = 0
	local fwd = (tk(0, 0, -1, B0) - tk(0, 0, 0, B0))
	S.every(function(dt)
		local t = os.clock()
		if walkT >= 0 then walkT += dt end
		for _, w in walkers do
			local k = walkT < 0 and 0 or math.clamp(walkT / 6.2, 0, 1)
			local z = w.Z0 + (w.Z1 - w.Z0) * k
			local moving = walkT >= 0 and k < 1
			local feet = tk(w.X, 0, z, B0)
			local turn = smooth(math.clamp((walkT - 6.2) / 0.8, 0, 1))
			w.A.place(CFrame.lookAt(feet, feet + fwd) * CFrame.Angles(0, math.rad(75 * turn), 0))
			local ph = math.max(0, walkT) * 6.4 + w.Ph
			local sw = moving and math.sin(ph) or 0
			local up = math.clamp((walkT - 5.2) / 1.2, 0, 1)
			w.A.pose({ RH = CFrame.Angles(math.rad(26 * sw), 0, 0), LH = CFrame.Angles(math.rad(-26 * sw), 0, 0),
				RK = CFrame.Angles(math.rad(-20 * math.max(0, -sw)), 0, 0), LK = CFrame.Angles(math.rad(-20 * math.max(0, sw)), 0, 0),
				RS = CFrame.Angles(math.rad(-20 * sw), 0, 0), LS = CFrame.Angles(math.rad(20 * sw), 0, 0),
				Neck = CFrame.Angles(math.rad(28 * up), 0, 0), Waist = CFrame.Angles(math.rad(-4 * up), 0, 0) })
		end
		if officer then
			officer.pose({ RS = CFrame.Angles(math.rad(62), 0, math.rad(-18)), RE = CFrame.Angles(math.rad(95), 0, 0), LS = CFrame.Angles(math.rad(62), 0, math.rad(18)), LE = CFrame.Angles(math.rad(95), 0, 0),
				Neck = CFrame.Angles(math.rad(8 + lookUp * 10), math.rad(math.sin(t * 0.3) * 2), 0) })
			local head = officer.Model:FindFirstChild("Head")
			if head and glass then glass.CFrame = head.CFrame * CFrame.new(0, 0.02, -head.Size.Z * 0.62) end
		end
		if aide then aide.pose({ Neck = CFrame.Angles(math.rad(10 + lookUp * 14), 0, 0), RS = CFrame.Angles(math.rad(14), 0, 0), Waist = CFrame.Angles(0, math.rad(math.sin(t * 0.4) * 4), 0) }) end
		for i, A in sentries do A.pose({ RS = CFrame.Angles(math.rad(8), 0, math.rad(-6)), Neck = CFrame.Angles(math.rad(6 + math.sin(t * 0.5 + i) * 3), 0, 0) }) end
	end)
	local crows = {}
	for k = 1, 6 do
		local body = P("Crow", Vector3.new(0.22, 0.22, 0.42), CFrame.new(), Color3.fromRGB(24, 24, 26))
		local wl = P("Wing", Vector3.new(0.45, 0.03, 0.26), CFrame.new(), Color3.fromRGB(24, 24, 26))
		local wr = P("Wing", Vector3.new(0.45, 0.03, 0.26), CFrame.new(), Color3.fromRGB(24, 24, 26))
		local perch = at((k % 2 == 0) and 2.6 or -2.6, GH + 1.22, -GW + 1.5 + k * 2.4)
		local far = perch + Vector3.new(rng:NextNumber(-30, 30), rng:NextNumber(16, 26), rng:NextNumber(-30, 30))
		table.insert(crows, { B = body, L = wl, R = wr, P = perch, F = far, D = rng:NextNumber(0, 0.5), Ph = rng:NextNumber(0, 6) })
	end
	local flyT = -1
	S.every(function(dt)
		if flyT >= 0 then flyT += dt end
		for _, c in crows do
			local k = flyT < 0 and 0 or math.clamp((flyT - c.D) / 7, 0, 1)
			local e = k * k
			local p = c.P:Lerp(c.F, e) + Vector3.new(0, math.sin(k * 3) * 2, 0)
			local dir = (c.F - c.P).Unit
			local look = k > 0 and CFrame.lookAt(p, p + dir) or CFrame.lookAt(p, p + H.XVector)
			local f = k > 0 and math.sin(os.clock() * 11 + c.Ph) * 45 or -70
			c.B.CFrame = look
			c.L.CFrame = look * CFrame.new(-0.1, 0.04, 0) * CFrame.Angles(0, 0, math.rad(f)) * CFrame.new(-0.22, 0, 0)
			c.R.CFrame = look * CFrame.new(0.1, 0.04, 0) * CFrame.Angles(0, 0, math.rad(-f)) * CFrame.new(0.22, 0, 0)
		end
	end)

	table.insert(onStop, function()
		shake = 1.3
		S.sound(SFX.Crash, T.Base.Position, 0.5 * VOL, 0.36, false, 60)
		shedDust(14)
		for _, pd in puddles do
			if (pd.P - T.Base.Position).Magnitude < 40 then ripple(pd.P, 1.1 + pd.R * 0.6) end
		end
	end)
	local rippleT = 0
	S.every(function(dt)
		if drv.v < 0.3 then return end
		rippleT -= dt
		if rippleT > 0 then return end
		rippleT = 0.28
		for _, pd in puddles do
			local d = (pd.P - T.Base.Position).Magnitude
			if d < 30 then ripple(pd.P + Vector3.new(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3)), 0.7 + pd.R * 0.3) end
		end
	end)

	S.sound(SND.Wind, at(0, 6, 0), 0.12 * VOL, 0.8, true, 80)
	S.sound(SFX.Thunder, at(200, 30, -200), 0.08 * VOL, 0.6, true, 400)
	SCN.delay(1.6, function() S.sound("rbxassetid://9114369509", at(SHOPX - 6, 24, 12), 0.5 * VOL, 0.92, false, 250) end)
	-- the commander, who climbs up out of the main turret's hatch at the end
	local cmdr = person(tk(0, 2, 0, B0), tk(0, 0, -10, B0), "cap", Color3.fromRGB(96, 92, 66), 2.45)
	local cmdrUp = -1
	local turTop, turOff
	if cmdr and T.Turret then
		local tmn, tmx = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, e in T.Turret.Parts do
			local p = e[1]
			if p.Transparency < 1 then
				local l = T.Base:PointToObjectSpace(p.Position)
				tmn = tmn:Min(l); tmx = tmx:Max(l)
			end
		end
		turTop = tmx.Y
		turOff = Vector3.new((tmn.X + tmx.X) / 2, 0, (tmn.Z + tmx.Z) / 2 + 0.35)
		for _, d in cmdr.Model:GetDescendants() do if d:IsA("BasePart") then d.Transparency = 1 end end
	end
	S.every(function(dt)
		if not cmdr or not turTop then return end
		if cmdrUp >= 0 then cmdrUp += dt end
		local k = cmdrUp < 0 and 0 or smooth(math.clamp(cmdrUp / 2.2, 0, 1))
		local feetY = turTop - 2.35 + 1.15 * k
		local p = T.Base:PointToWorldSpace(Vector3.new(turOff.X, feetY, turOff.Z))
		cmdr.place(CFrame.lookAt(p, p + (T.Base.LookVector * Vector3.new(1, 0, 1)).Unit) * CFrame.Angles(0, math.rad(-35), 0))
		cmdr.pose({ RS = CFrame.Angles(math.rad(20 + 40 * k), 0, math.rad(-20)), LS = CFrame.Angles(math.rad(20 + 40 * k), 0, math.rad(20)), Neck = CFrame.Angles(math.rad(-6 * k), math.rad(-14 * k), 0) })
		if cmdrUp >= 0 and cmdrUp < 0.1 then for _, d in cmdr.Model:GetDescendants() do if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then d.Transparency = 0 end end end
	end)

	-- ================================== THE FILM ==================================
	local trackW = tk(2.55, 0.28, -HL + 2.2, B0)
	-- 1. down in the mud at the front of the track: the links, the lower edge of the side armour, the engine idling above
	S.fov(36)
	S.focus(2.4, 1.2)
	S.unblack(2.2)
	K.card({ "SAGAMIHARA", "Dawn, 1945" }, 4.5)
	crane({ tk(HW + 0.9, 0.2, -HL - 1.6, B0), tk(HW + 1.0, 0.24, -HL - 1.1, B0) }, { trackW, trackW + (tk(0, 0.1, 0.6, B0) - B0.Position) }, 6.4, function(k) return k end)
	-- 2. back along the track run - wheel after wheel - as the forward turrets swing out
	S.fov(40)
	local gear = S.sound(SND.Gear, tk(0, 3, -HL, B0), 0, 0.7, true, 30)
	local aims = {}
	if sub.Gun47 then aims[#aims + 1] = { R = sub.Gun47, Y0 = sub.Gun47.Yaw, Y1 = T.aimYaw(sub.Gun47, tk(HW + 14, 2.5, -HL - 9, B0)) } end
	if sub.MGFront then aims[#aims + 1] = { R = sub.MGFront, Y0 = sub.MGFront.Yaw, Y1 = T.aimYaw(sub.MGFront, tk(-HW - 14, 2.5, -HL - 9, B0)) } end
	if sub.MGRear then aims[#aims + 1] = { R = sub.MGRear, Y0 = sub.MGRear.Yaw, Y1 = T.aimYaw(sub.MGRear, tk(HW + 10, 2.7, HL + 12, B0)) } end
	for _, a in aims do a.Y1 = a.Y0 + ((a.Y1 - a.Y0 + math.pi) % (2 * math.pi) - math.pi) end
	local clanked = false
	local p2 = { tk(HW + 1.0, 0.24, -HL - 1.1, B0), tk(HW + 2.4, 0.5, -HL + 1.5, B0), tk(HW + 6.0, 1.2, 2.5, B0), tk(HW + 10.5, 1.9, 6.4, B0) }
	local t2 = { trackW + (tk(0, 0.1, 0.6, B0) - B0.Position), tk(HW - 0.4, 0.6, -1.0, B0), tk(HW - 1, 1.3, -2.6, B0), tk(0, 1.9, -2.6, B0) }
	shot(7.6, function(t)
		local k = smooth(math.min(1, t / 7.6))
		S.focus(math.max(1.4, (spline(p2, k) - spline(t2, k)).Magnitude), 2 + 6 * k)
		for i, a in aims do
			local ui = smooth(math.clamp((t - 2.6 - (i - 1) * 0.35) / 3.0, 0, 1))
			a.R.Yaw = a.Y0 + (a.Y1 - a.Y0) * ui
		end
		T.place()
		gear.Volume = 0 -- the small turrets were laid by hand: no motor
		if t > 6.0 and not clanked then clanked = true; S.sound(SND.Clang, tk(HW - 1, 2.5, -HL + 1, B0), 0.2 * VOL, 1.2, false, 25) end
		return CFrame.lookAt(spline(p2, k), spline(t2, k))
	end)
	gear.Volume = 0
	-- 3. up its side past the two engineers, who stop to look up at it, to the main turret and the gun
	S.fov(46)
	walkT = 0
	S.focus(7, 7)
	crane({ tk(HW + 9.5, 1.4, 4.2, B0), tk(HW + 9.2, 3.8, 0.8, B0), tk(HW + 6.8, 8.4, -3.4, B0) },
		{ tk(HW + 1.5, 1.4, -1.5, B0), tk(HW - 1, 3.6, -2.4, B0), tk(0, 4.4, -HL - 1.5, B0) }, 7.2)
	-- 4. it opens up and lurches forward: the ground shakes, dust slides off it, the crows go up
	S.fov(44)
	S.focus(14, 10)
	local c4 = tk(HW * 0.5 + 1.4, 0.45, -HL - 10.5, B0)
	SCN.delay(0.9, function()
		driveT = 0
		shake = 0.9; shakeFloor = 0.25
		shedDust(18)
		for _, x in exh do x.E:Emit(10) end
		SCN.delay(0.25, function() flyT = 0; S.sound(SFX.Wings, at(0, GH, 0), 0.55 * VOL, 0.9, false, 60) end)
	end)
	table.insert(onStop, function() shakeFloor = 0; lookUp = 1 end)
	shot(6.6, function(t)
		local nose = T.Base * CFrame.new(0, 2.6, -HL * 0.4)
		return CFrame.lookAt(c4 + (tk(1, 0, 0, B0) - B0.Position) * 0.5 * smooth(t / 6.6), nose.Position)
	end)
	-- 5. low under its nose as it settles; the turret turns to look down at you
	S.fov(52)
	S.focus(6, 5)
	local B1 = base(XE)
	local c5a, c5b = tk(HW * 0.55, 0.5, -HL - 4.2, B1), tk(HW * 0.35, 0.42, -HL - 3.4, B1)
	local ty0 = T.Turret and T.Turret.Yaw or 0
	local ty1 = T.Turret and T.aimYaw(T.Turret, c5b) or 0
	ty1 = ty0 + ((ty1 - ty0 + math.pi) % (2 * math.pi) - math.pi)
	local tp0 = T.Turret and T.Turret.Pitch or 0
	local gear2 = S.sound(SND.Gear, tk(0, 4, -1, B1), 0, 0.62, true, 30)
	local clank2 = false
	shot(6.2, function(t)
		local u = smooth(math.clamp((t - 1.2) / 3.4, 0, 1))
		if T.Turret then
			T.Turret.Yaw = ty0 + (ty1 - ty0) * u
			-- (and the gun comes down to look at you, once the turret is most of the way round)
			local tp1 = math.clamp(T.aimPitch(T.Turret, c5a:Lerp(c5b, smooth(t / 6.2))), math.rad(-9), math.rad(15))
			local w = smooth(math.clamp((t - 2.6) / 2.4, 0, 1))
			T.Turret.Pitch = tp0 + (tp1 - tp0) * w
			T.place()
		end
		gear2.Volume = (t > 1.2 and t < 4.6) and 0.45 * VOL or 0
		if t > 4.6 and not clank2 then clank2 = true; S.sound(SND.Clang, tk(0, 4, -1, B1), 0.28 * VOL, 0.8, false, 25) end
		return CFrame.lookAt(c5a:Lerp(c5b, smooth(t / 6.2)), tk(0, 3.9, -HL * 0.3, B1))
	end)
	gear2.Volume = 0
	-- 6. the yard in the mist: the men, the gantry, the thing they built
	S.fov(46)
	S.focus(13, 14)
	SCN.delay(1.2, function() cmdrUp = 0 end)
	crane({ tk(HW + 8.5, 0.6, -HL - 8.5, B1), tk(HW + 11.5, 2.0, -HL - 6, B1) }, { tk(0, 2.4, -1.5, B1), tk(0, 3.0, 0.5, B1) }, 8.2)
	S.black(1.8)
	K.silence()
	S.wait(0.6)
end

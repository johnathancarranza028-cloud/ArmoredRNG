local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	CutsceneChiRi - "The prototype". Late afternoon, summer 1945, the proving ground behind the Sagami arsenal,
	just after a downpour: the concrete black with wet, puddles full of sky, the storm grumbling away over the
	hills, water still running off the hangar roof. In the dark mouth of the hangar an engine coughs and catches;
	the Type 5 Chi-Ri rolls out nose-first into the low sun, tracks squelching through the puddle at the door.
	Down alongside its eight road wheels as it goes, water streaming off them; it pulls up in front of the
	engineers with their stopwatches and settles on its springs. The long 75 and the 37 in the bow swing round
	together onto the target board down the range. The camera climbs from the wheels to the turret against the
	clearing sky; then the whole yard - the giant, the men, the hangar, the light on the water.
	No voices, no music: the engine, the tracks, water, the storm going away, birds.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1945)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local RunService = game:GetService("RunService")
	local Lighting = game:GetService("Lighting")
	local SQ = script.Parent
	local SFX = { Splash = "rbxassetid://9125703162", Thunder = "rbxassetid://9120018695", Drips = "rbxassetid://9118029218", Wings = "rbxassetid://9113444620" }
	local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
	local VOL = S.vol or 1

	S.light({ ClockTime = 17.15, Brightness = 2.6, Ambient = Color3.fromRGB(34, 36, 40), OutdoorAmbient = Color3.fromRGB(140, 140, 144),
		FogColor = Color3.fromRGB(178, 176, 170), FogStart = 120, FogEnd = 900, ExposureCompensation = 0.05, GeographicLatitude = 35,
		EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.7,
		Atmosphere = { Density = 0.38, Color = Color3.fromRGB(196, 190, 178), Decay = Color3.fromRGB(150, 128, 104), Haze = 1.8, Glare = 1.2, Offset = 0.05 } })
	S.grade({ Contrast = 0.18, Saturation = -0.06, Tint = Color3.fromRGB(255, 240, 222) })
	S.groundAt = function() return O.Y end

	-- the yard's frame: the drive runs along +X, toward the low sun
	local sd = Lighting:GetSunDirection()
	local hz = Vector3.new(sd.X, 0, sd.Z)
	hz = hz.Magnitude > 0.05 and hz.Unit or Vector3.xAxis
	local SA = math.rad(35)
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
	local function breath(c)
		local t = os.clock()
		return c * CFrame.Angles(math.rad(math.sin(t * 0.7) * 0.2), math.rad(math.sin(t * 0.53 + 2) * 0.26), 0)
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
	local WET = Color3.fromRGB(84, 78, 66)
	P("Ground", Vector3.new(500, 2, 500), cf(40, -1, 0), Color3.fromRGB(70, 84, 50), Enum.Material.Grass)
	P("YardEarth", Vector3.new(70, 0.04, 40), cf(14, 0.02, 0), WET, Enum.Material.Ground)
	local ap = P("Apron", Vector3.new(42, 0.1, 26), cf(15, 0.05, 0), Color3.fromRGB(92, 92, 88), Enum.Material.Concrete)
	ap.Reflectance = 0.04
	P("Road", Vector3.new(110, 0.06, 8.5), cf(91, 0.03, 0), Color3.fromRGB(76, 64, 50), Enum.Material.Mud)
	for _, z in { -1.6, 1.6 } do P("Rut", Vector3.new(110, 0.07, 1.0), cf(91, 0.035, z), Color3.fromRGB(62, 52, 42), Enum.Material.Mud).CastShadow = false end
	for k = 1, 12 do
		local s = P("WetPatch", Vector3.new(rng:NextNumber(2, 5), 0.02, rng:NextNumber(1.5, 4)), cf(rng:NextNumber(-3, 33), 0.11, rng:NextNumber(-12, 12), rng:NextNumber(0, 180)), Color3.fromRGB(70, 70, 68), Enum.Material.Concrete)
		s.Transparency = 0.45; s.CastShadow = false; s.Reflectance = 0.15
	end
	-- the puddles: skies in the concrete
	local PUD = { { -0.8, 1.4, 1.5 }, { 0.6, -1.7, 1.15 }, { 7.6, 1.6, 1.3 }, { 10.9, -1.5, 1.05 }, { 21.5, 2.4, 1.7 }, { 26, -3.6, 1.2 }, { 13, 6.6, 1.5 }, { 31, -7, 2.1 }, { 4.5, -6.6, 1.0 }, { 18, -11, 1.4 }, { 35, 4, 1.9 } }
	local puddles = {}
	for _, d in PUD do
		local x, z, r = d[1], d[2], d[3]
		for j = 0, 2 do
			local rr = j == 0 and r or r * rng:NextNumber(0.45, 0.7)
			local ox, oz = j == 0 and 0 or rng:NextNumber(-r * 0.6, r * 0.6), j == 0 and 0 or rng:NextNumber(-r * 0.6, r * 0.6)
			local p = P("Puddle", Vector3.new(0.02, rr * 2, rr * 2), cf(x + ox, 0.115 + j * 0.002, z + oz) * A3(0, 0, 90), Color3.fromRGB(46, 52, 58), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			p.Reflectance = 0.24; p.Transparency = 0.06; p.CastShadow = false
		end
		table.insert(puddles, { P = at(x, 0.12, z), X = x, Z = z, R = r })
	end
	-- the hangar: corrugated iron on a concrete plinth, the big doors run back, the dark inside
	local HX0, HX1, HZ, HHt = -44, -4, 15, 12
	local IRON = Color3.fromRGB(74, 80, 74)
	P("HangarFloor", Vector3.new(HX1 - HX0, 0.12, HZ * 2), cf((HX0 + HX1) / 2, 0.06, 0), Color3.fromRGB(70, 70, 66), Enum.Material.Concrete)
	for _, s in { -1, 1 } do
		P("HangarSide", Vector3.new(HX1 - HX0, HHt, 0.4), cf((HX0 + HX1) / 2, HHt / 2, s * HZ), IRON, Enum.Material.Metal)
		P("Plinth", Vector3.new(HX1 - HX0, 1.2, 0.6), cf((HX0 + HX1) / 2, 0.6, s * (HZ + 0.05)), Color3.fromRGB(118, 116, 108), Enum.Material.Concrete)
		P("Roof", Vector3.new(HX1 - HX0 + 1.2, 0.3, HZ + 1.4), cf((HX0 + HX1) / 2, HHt + 2.2, s * HZ / 2) * A3(s * 16.5, 0, 0), Color3.fromRGB(58, 60, 58), Enum.Material.Metal)
	end
	P("BackWall", Vector3.new(0.4, HHt + 4.4, HZ * 2), cf(HX0, (HHt + 4.4) / 2, 0), IRON, Enum.Material.Metal)
	local DW, DH = 11, 9
	P("FrontWall", Vector3.new(0.4, HHt, HZ - DW / 2), cf(HX1, HHt / 2, -(HZ + DW / 2) / 2), IRON, Enum.Material.Metal)
	P("FrontWall", Vector3.new(0.4, HHt, HZ - DW / 2), cf(HX1, HHt / 2, (HZ + DW / 2) / 2), IRON, Enum.Material.Metal)
	P("Lintel", Vector3.new(0.4, HHt - DH, DW), cf(HX1, (DH + HHt) / 2, 0), IRON, Enum.Material.Metal)
	P("Gable", Vector3.new(0.4, 4.4, HZ * 2 - 6), cf(HX1, HHt + 1.6, 0), IRON, Enum.Material.Metal)
	for _, s in { -1, 1 } do
		P("DoorLeaf", Vector3.new(0.3, DH + 0.4, DW / 2 + 0.3), cf(HX1 + 0.45, (DH + 0.4) / 2, s * (DW / 2 + DW / 4 + 0.2)), Color3.fromRGB(70, 76, 70), Enum.Material.Metal)
	end
	for z = -HZ + 0.6, HZ - 0.6, 1.2 do
		if math.abs(z) > DW / 2 + 0.3 then P("Rib", Vector3.new(0.12, HHt - 0.2, 0.12), cf(HX1 + 0.22, HHt / 2, z), Color3.fromRGB(66, 72, 66), Enum.Material.Metal) end
	end
	for x = HX0 + 1, HX1 - 1, 1.2 do P("Rib", Vector3.new(0.12, HHt - 0.2, 0.12), cf(x, HHt / 2, -HZ - 0.22), Color3.fromRGB(66, 72, 66), Enum.Material.Metal) end
	for x = HX0 + 3, HX1 - 3, 4 do
		local w = P("HighWin", Vector3.new(3, 1.4, 0.1), cf(x, HHt - 1.6, -HZ - 0.25), Color3.fromRGB(40, 46, 50), Enum.Material.Glass); w.Transparency = 0.15; w.Reflectance = 0.2
		P("HighWinFrame", Vector3.new(3.2, 0.12, 0.14), cf(x, HHt - 0.85, -HZ - 0.27), Color3.fromRGB(54, 58, 54), Enum.Material.Metal)
	end
	do
		local sign = P("WorksSign", Vector3.new(0.1, 1.6, 4.6), cf(HX1 + 0.3, DH + 1.6, 0), Color3.fromRGB(226, 220, 204), Enum.Material.WoodPlanks)
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Right; sg.CanvasSize = Vector2.new(460, 160); sg.LightInfluence = 1; sg.Parent = sign
		local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "第二組立工場"; tl.TextScaled = true
		tl.Font = Enum.Font.SourceSansBold; tl.TextColor3 = Color3.fromRGB(30, 28, 26); tl.Parent = sg
	end
	P("DoorTrack", Vector3.new(0.3, 0.3, HZ * 2 + 4), cf(HX1 + 0.55, DH + 0.5, 0), Color3.fromRGB(50, 50, 48), Enum.Material.Metal)
	P("Gutter", Vector3.new(0.35, 0.3, HZ * 2 + 1), cf(HX1 + 0.4, HHt + 0.1, 0), Color3.fromRGB(70, 72, 70), Enum.Material.Metal)
	P("DownPipe", Vector3.new(0.3, HHt, 0.3), cf(HX1 + 0.45, HHt / 2, HZ - 0.4), Color3.fromRGB(70, 72, 70), Enum.Material.Metal)
	-- water off the gutter in a curtain of drips, and gushing from the down-pipe
	do
		local g = P("Drips", Vector3.new(0.3, 0.1, HZ * 2), cf(HX1 + 0.5, HHt - 0.1, 0), Color3.new(1, 1, 1)); g.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Shape = Enum.ParticleEmitterShape.Box; e.Texture = TEX_SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(210, 220, 228)); e.LightEmission = 0.3; e.LightInfluence = 0.8
		e.Size = NumberSequence.new(0.05); e.Squash = NumberSequence.new(3); e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Transparency = NumberSequence.new(0.35); e.Lifetime = NumberRange.new(1.2, 1.5); e.Speed = NumberRange.new(0.5, 1); e.EmissionDirection = Enum.NormalId.Bottom
		e.Acceleration = Vector3.new(0, -20, 0); e.Rate = 70; e.Parent = g
		local p = P("PipeOut", Vector3.new(0.2, 0.2, 0.2), cf(HX1 + 0.5, 0.6, HZ - 0.4), Color3.new(1, 1, 1)); p.Transparency = 1
		local e2 = e:Clone(); e2.Shape = Enum.ParticleEmitterShape.Box; e2.Rate = 90; e2.Size = NumberSequence.new(0.08); e2.Speed = NumberRange.new(1.5, 2.5)
		e2.EmissionDirection = Enum.NormalId.Front; e2.SpreadAngle = Vector2.new(15, 15); e2.Lifetime = NumberRange.new(0.3, 0.5); e2.Parent = p
		p.CFrame = CFrame.lookAt(at(HX1 + 0.5, 0.6, HZ - 0.4), at(HX1 + 1.5, 0.2, HZ - 0.4))
		P("Splashpool", Vector3.new(0.02, 2.4, 2.4), cf(HX1 + 1.4, 0.115, HZ - 0.6) * A3(0, 0, 90), Color3.fromRGB(62, 70, 78), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder).Reflectance = 0.4
	end
	-- inside, deep in the dark: a work lamp or two, benches, another hull
	for _, d in { { -14, 6 }, { -26, -6 } } do
		P("LampFlex", Vector3.new(0.04, 3, 0.04), cf(d[1], HHt - 1.5, d[2]), Color3.fromRGB(30, 30, 30))
		local b = P("LampBulb", Vector3.new(0.35, 0.35, 0.35), cf(d[1], HHt - 3.1, d[2]), Color3.fromRGB(255, 196, 130), Enum.Material.Neon, Enum.PartType.Ball)
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 180, 110); l.Range = 18; l.Brightness = 0.8; l.Parent = b
		P("LampShade", Vector3.new(0.3, 1.1, 1.1), cf(d[1], HHt - 2.85, d[2]) * A3(0, 0, 90), Color3.fromRGB(46, 66, 52), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	for k = 1, 4 do P("Bench", Vector3.new(3, 1.1, 1.1), cf(-30 + k * 5, 0.55, -13.6), Color3.fromRGB(80, 64, 46), Enum.Material.WoodPlanks) end
	-- the timing table under its awning, the men round it
	P("Table", Vector3.new(2.4, 0.1, 1.2), cf(21.4, 1.05, -8.2), Color3.fromRGB(110, 86, 58), Enum.Material.WoodPlanks)
	for _, a in { -1.1, 1.1 } do for _, b in { -0.5, 0.5 } do P("TableLeg", Vector3.new(0.08, 1.0, 0.08), cf(21.4 + a, 0.5, -8.2 + b), Color3.fromRGB(90, 70, 46), Enum.Material.Wood) end end
	for k = 1, 3 do P("Paper", Vector3.new(0.5, 0.01, 0.36), cf(21 + k * 0.4, 1.11, -8.2 + rng:NextNumber(-0.2, 0.2), rng:NextNumber(-15, 15)), Color3.fromRGB(226, 220, 200)) end
	P("FieldPhone", Vector3.new(0.35, 0.25, 0.3), cf(22.3, 1.22, -8.3), Color3.fromRGB(70, 64, 46), Enum.Material.Leather)
	for _, a in { -1.5, 1.5 } do
		P("AwningPole", Vector3.new(0.1, 3, 0.1), cf(21.4 + a, 1.5, -9.2), Color3.fromRGB(150, 140, 120), Enum.Material.Wood)
		P("AwningPole", Vector3.new(0.1, 2.6, 0.1), cf(21.4 + a, 1.3, -7.0), Color3.fromRGB(150, 140, 120), Enum.Material.Wood)
	end
	local aw = P("Awning", Vector3.new(3.4, 0.05, 2.6), cf(21.4, 2.85, -8.1) * A3(10, 0, 0), Color3.fromRGB(150, 140, 106), Enum.Material.Fabric)
	-- drips off the awning's edge too
	do
		local g = P("AwnDrips", Vector3.new(3.2, 0.05, 0.1), cf(21.4, 2.6, -6.85), Color3.new(1, 1, 1)); g.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Shape = Enum.ParticleEmitterShape.Box; e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(210, 220, 228))
		e.Size = NumberSequence.new(0.04); e.Squash = NumberSequence.new(3); e.Orientation = Enum.ParticleOrientation.VelocityParallel; e.Transparency = NumberSequence.new(0.4)
		e.Lifetime = NumberRange.new(0.5, 0.7); e.Speed = NumberRange.new(0.2, 0.4); e.EmissionDirection = Enum.NormalId.Bottom; e.Acceleration = Vector3.new(0, -20, 0); e.Rate = 8; e.Parent = g
	end
	for k = 1, 5 do P("Drum", Vector3.new(1.2, 0.85, 0.85), cf(-1 + (k % 3) * 0.95, 0.6, -13 + math.floor(k / 3) * 0.95) * A3(0, 0, 90), Color3.fromRGB(64, 74, 58), Enum.Material.Metal, Enum.PartType.Cylinder) end
	S.tank("Truck", cf(4, 0, 11, 150), { Lite = true })
	for k = 1, 8 do P("Crate", Vector3.new(1.4, 0.8, 0.9), cf(rng:NextNumber(-2, 3), 0.4 + (k > 5 and 0.8 or 0), rng:NextNumber(-12.5, -9.5), rng:NextNumber(-12, 12)), Color3.fromRGB(116, 94, 64), Enum.Material.WoodPlanks) end
	for x = 40, 150, 14 do
		P("TelePole", Vector3.new(0.3, 9, 0.3), cf(x, 4.5, 6), Color3.fromRGB(90, 74, 56), Enum.Material.Wood)
		P("TeleArm", Vector3.new(0.2, 0.2, 1.8), cf(x, 8.4, 6), Color3.fromRGB(90, 74, 56), Enum.Material.Wood)
	end
	P("Shed", Vector3.new(10, 5, 8), cf(48, 2.5, 18), Color3.fromRGB(104, 84, 66), Enum.Material.WoodPlanks)
	P("ShedRoof", Vector3.new(11, 0.3, 9), cf(48, 5.3, 18) * A3(8, 0, 0), Color3.fromRGB(64, 66, 64), Enum.Material.Metal)
	-- the range: a target board far down it, the pine woods, the hills under the going storm
	local TGT = at(72, 2.2, -30)
	for _, a in { -1.2, 1.2 } do P("TgtPost", Vector3.new(0.2, 4, 0.2), CFrame.new(TGT + H.ZVector * a + Vector3.new(0, -0.2, 0)), Color3.fromRGB(120, 100, 70), Enum.Material.Wood) end
	local tb = P("TgtBoard", Vector3.new(0.15, 2.6, 2.6), CFrame.lookAt(TGT + Vector3.new(0, 0.6, 0), at(14, 2.8, 0)) * A3(0, 90, 0), Color3.fromRGB(226, 222, 210), Enum.Material.WoodPlanks)
	P("TgtRing", Vector3.new(0.17, 1.2, 1.2), tb.CFrame * A3(0, 0, 0) * CFrame.new(0, 0, 0) * A3(0, 0, 90) * A3(0, 0, 0), Color3.fromRGB(30, 28, 26), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	for k = 1, 26 do
		local x, z = rng:NextNumber(-60, 160), (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(34, 70)
		K.pine(at(x, 0, z), rng:NextNumber(18, 30))
	end
	for k = 1, 10 do K.pine(at(rng:NextNumber(120, 190), 0, rng:NextNumber(-40, 40)), rng:NextNumber(20, 34)) end
	for k = 1, 5 do
		P("Hill", Vector3.new(160, 40, 160), cf(260 + k * 30, -12, -200 + k * 90, rng:NextNumber(0, 90), 0, 0) * A3(0, 0, 0), Color3.fromRGB(70, 84, 62), Enum.Material.Grass)
	end
	-- mist lifting off the warm wet ground in the sun
	do
		local m = P("Mist", Vector3.new(50, 0.4, 30), cf(14, 0.4, 0), Color3.new(1, 1, 1)); m.Transparency = 1; m.CastShadow = false
		local e = Instance.new("ParticleEmitter"); e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(226, 222, 214)); e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 5) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.9), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(6, 10); e.Speed = NumberRange.new(0.1, 0.3); e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(0.05, 0.12, 0)
		e.Rate = 7; e.RotSpeed = NumberRange.new(-8, 8); e.Parent = m
		e:Emit(50)
	end

	-- ================================== THE CHI-RI ==================================
	local XS, XE = -14, 14
	local function base(x) return cf(x, 0, 0, -90) end
	local T = S.tank("ChiRi", base(XS))
	T.__dust = true
	if T.Turret then T.Turret.Pitch = 0; T.Turret.Yaw = 0; T.place() end
	-- (the chain S.tank traced from the track mesh lost its bottom run: lay it round the running gear instead -
	--  over the idler and sprocket, under the road wheels, back over the return rollers)
	for _, ch in T.Chains do for _, l in ch.Links do pcall(function() l[1]:Destroy(); l[2]:Destroy() end) end end
	table.clear(T.Chains)
	pcall(K.fitTracks, T, { wheelHull = true })
	T.place()                              -- (no dust off a wet yard; it gets water instead)
	local anchor, hgParts = nil, {}
	if T then
		for _, p in T.Model:GetDescendants() do
			if p:IsA("BasePart") then
				if p:IsA("MeshPart") then
					local id = p.MeshId:match("%d+$")
					if id == "129260578734767" then anchor = p end
					if id == "86556399383491" or id == "123611990768956" then table.insert(hgParts, p) end
				end
				if not p:FindFirstChildOfClass("SurfaceAppearance") then p.Reflectance = math.max(p.Reflectance, 0.05) end
			end
		end
	end
	-- the bow gun: its barrel swings on its ball mount (shown by copies we move; the originals ride the hull)
	local hg = {}
	if anchor and #hgParts > 0 then
		local main
		for _, p in hgParts do if not main or p.Size.Z > main.Size.Z then main = p end end
		local pivotW = main.Position + main.CFrame.LookVector * (main.Size.Z / 2)
		local pivotRel = anchor.CFrame:ToObjectSpace(CFrame.new(pivotW) * anchor.CFrame.Rotation)
		for _, p in hgParts do
			local c = p:Clone(); c:ClearAllChildren()
			for _, d in p:GetChildren() do if d:IsA("SurfaceAppearance") then d:Clone().Parent = c end end
			c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.Parent = S.folder
			p.Transparency = 1
			table.insert(hg, { Part = c, Rel = pivotRel:ToObjectSpace(anchor.CFrame:ToObjectSpace(p.CFrame)) })
		end
		hg.Pivot = pivotRel
	end
	local hgYaw = 0
	S.every(function()
		if not hg.Pivot or not anchor then return end
		local pv = anchor.CFrame * hg.Pivot * CFrame.Angles(0, hgYaw, 0)
		-- (ipairs: hg also holds hg.Pivot, a CFrame, which a plain loop would treat as a part)
		for _, e in ipairs(hg) do e.Part.CFrame = pv * e.Rel end
	end)

	-- the drive: out of the hangar, along the apron, a firm stop in front of the table; it rocks on its springs
	local drv = { v = 0 }
	local A1, VM, DEC, T0 = 1.3, 2.8, 1.0, 1.2
	local dA, dD = VM * VM / (2 * A1), VM * VM / (2 * DEC)
	local tA, tD = VM / A1, VM / DEC
	local tC = (XE - XS - dA - dD) / VM
	local tStop = T0 + tA + tC + tD
	local function sAt(t)
		if t <= T0 then return 0, 0 end
		local u = t - T0
		if u < tA then return 0.5 * A1 * u * u, A1 * u end
		u -= tA
		if u < tC then return dA + VM * u, VM end
		u -= tC
		if u < tD then return dA + VM * tC + VM * u - 0.5 * DEC * u * u, VM - DEC * u end
		return XE - XS, 0
	end
	local clockT = 0
	local rock = 0
	S.every(function(dt)
		clockT += dt
		if not T then return end
		local s, v = sAt(clockT)
		drv.v = v
		local p = 0
		local since = clockT - tStop
		if since > 0 then p = -math.rad(1.7) * math.exp(-2.6 * since) * math.sin(7.5 * since) end
		local acc = (clockT > T0 and clockT < T0 + tA) and 1 or 0
		T.place(base(XS + s) * CFrame.Angles(p + math.rad(0.6) * acc, 0, 0))
	end)
	SCN.delay(T0 * 0 + 0.6, function()
		if T then K.engine(T, K.engineId(T), drv, 0.6) end
	end)
	local trk = S.sound(K.ENG.Tracks, at(XS, 1, 0), 0, 0.82, true, 35)
	S.every(function()
		if not T or not trk.Parent then return end
		trk.Parent.CFrame = CFrame.new(T.Base.Position)
		trk.Volume = math.min(1, drv.v / 2.5) * 0.5 * VOL
		trk.PlaybackSpeed = 0.7 + math.min(drv.v, 6) * 0.05
	end)
	-- exhaust: a cough of black smoke as it fires up, then a steady grey breath that thickens when it pulls
	local exh = {}
	if T then
		for _, sx in { -1, 1 } do
			local p = P("Exhaust", Vector3.new(0.2, 0.2, 0.2), CFrame.new(), Color3.new(1, 1, 1)); p.Transparency = 1
			local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(70, 68, 66), Color3.fromRGB(130, 128, 124))
			e.LightInfluence = 1; e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 3.2) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(2.2, 3.4); e.Speed = NumberRange.new(1.2, 2.2); e.SpreadAngle = Vector2.new(20, 20)
			e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(0, 0.6, 0); e.Drag = 0.8; e.RotSpeed = NumberRange.new(-30, 30); e.Rate = 0; e.Parent = p
			table.insert(exh, { P = p, E = e, X = sx })
		end
		SCN.delay(0.6, function() for _, x in exh do x.E:Emit(16) end end)
	end
	S.every(function()
		if not T then return end
		for _, x in exh do
			x.P.CFrame = T.Base * CFrame.new(x.X * T.Size.X * 0.24, T.Size.Y * 0.42, T.Size.Z * 0.44)
			x.E.Rate = (clockT > 0.6) and (3 + drv.v * 2.5) or 0
		end
	end)
	-- water: streaming off the hull and tracks as it rolls, splashing up where the tracks cut a puddle
	local drip = {}
	if T then
		for _, sx in { -1, 1 } do
			local p = P("Drip", Vector3.new(0.3, 0.1, T.Size.Z * 0.85), CFrame.new(), Color3.new(1, 1, 1)); p.Transparency = 1
			local e = Instance.new("ParticleEmitter"); e.Shape = Enum.ParticleEmitterShape.Box; e.Texture = TEX_SMOKE
			e.Color = ColorSequence.new(Color3.fromRGB(196, 206, 214)); e.LightEmission = 0.2; e.LightInfluence = 0.9
			e.Size = NumberSequence.new(0.035)
			e.Transparency = NumberSequence.new(0.5); e.Lifetime = NumberRange.new(0.25, 0.45); e.Speed = NumberRange.new(0.2, 0.5)
			e.EmissionDirection = Enum.NormalId.Bottom; e.Acceleration = Vector3.new(0, -20, 0); e.Rate = 0; e.Parent = p
			table.insert(drip, { P = p, E = e, X = sx })
		end
	end
	local wet = 0.6
	local sprays = {}
	local function spray(pt)
		local p = P("Spray", Vector3.new(0.6, 0.1, 0.6), CFrame.new(pt), Color3.new(1, 1, 1)); p.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(190, 196, 200))
		e.LightInfluence = 1; e.LightEmission = 0.15; e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.07), NumberSequenceKeypoint.new(1, 0.04) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.8) })
		e.Lifetime = NumberRange.new(0.35, 0.7); e.Speed = NumberRange.new(1.5, 3.2); e.SpreadAngle = Vector2.new(50, 50)
		e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(0, -16, 0); e.Rate = 0; e.Parent = p
		return { P = p, E = e, Snd = 0 }
	end
	local function ripple(pt)
		local r = P("Ripple", Vector3.new(0.01, 0.3, 0.3), CFrame.new(pt + Vector3.new(0, 0.01, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(200, 210, 216), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		r.Transparency = 0.4; r.CastShadow = false
		SCN.spawn(function()
			local t = 0
			while t < 1.2 and r.Parent do
				t += RunService.RenderStepped:Wait() * S.speed()
				local d = 0.3 + t * 2.2
				r.Size = Vector3.new(0.01, d, d); r.Transparency = 0.4 + t / 1.2 * 0.6
			end
			r:Destroy()
		end)
	end
	S.every(function(dt)
		if not T then return end
		local v = drv.v
		for _, d in drip do
			d.P.CFrame = T.Base * CFrame.new(d.X * (T.Size.X / 2 - 0.15), 0.5, 0)
			d.E.Rate = 40 * wet * math.min(1, 0.25 + v)
		end
		wet = math.max(0.25, wet - dt * 0.04)
		-- the track contact patches against every puddle
		for side = -1, 1, 2 do
			local a = T.Base * CFrame.new(side * (T.Size.X / 2 - 0.45), 0, T.Size.Z * 0.4)
			local b = T.Base * CFrame.new(side * (T.Size.X / 2 - 0.45), 0, -T.Size.Z * 0.4)
			for i, pd in puddles do
				local ab = (b.Position - a.Position) * Vector3.new(1, 0, 1)
				local ap2 = (pd.P - a.Position) * Vector3.new(1, 0, 1)
				local u = math.clamp(ap2:Dot(ab) / ab:Dot(ab), 0, 1)
				local q = a.Position + ab * u
				local dist = ((pd.P - q) * Vector3.new(1, 0, 1)).Magnitude
				local key = i * 2 + side
				if dist < pd.R * 0.95 and v > 0.2 then
					sprays[key] = sprays[key] or spray(q)
					local s = sprays[key]
					-- (where the leading edge of the track meets the water)
					local f = T.Base * CFrame.new(side * (T.Size.X / 2 - 0.45), 0.1, -T.Size.Z * 0.42)
					local hit = ((pd.P - f.Position) * Vector3.new(1, 0, 1)).Magnitude < pd.R and f.Position or q
					s.P.CFrame = CFrame.new(Vector3.new(hit.X, O.Y + 0.15, hit.Z))
					s.E.Rate = 60 * math.min(1, v / 2)
					wet = 1
					s.Snd -= dt
					if s.Snd <= 0 then
						s.Snd = rng:NextNumber(0.35, 0.6)
						S.sound(SFX.Splash, hit, 0.35 * VOL, rng:NextNumber(0.7, 0.9), false, 20)
						ripple(Vector3.new(hit.X, O.Y + 0.12, hit.Z))
					end
				elseif sprays[key] then
					sprays[key].E.Rate = 0
				end
			end
		end
	end)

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
	local cast = {}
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
		table.insert(cast, Ac)
		return Ac
	end
	local KHAKI = Color3.fromRGB(116, 104, 70)
	-- the man with the stopwatch, the man with the clipboard, two engineers from the works, a flagman, sentries
	local watchMan = person(at(19.6, 0, -6.3), at(14, 0, 0), "officer", KHAKI, 2.56)
	local clipMan = person(at(21.2, 0, -7.0), at(14, 0, 0), "officer", KHAKI, 2.52)
	local eng1 = person(at(18.4, 0, -7.6), at(14, 0, 0), "cap", Color3.fromRGB(148, 146, 132))
	local eng2 = person(at(22.6, 0, 6.2), at(14, 0, 0), "cap", Color3.fromRGB(140, 138, 124))
	local flag = person(at(25.5, 0, 1.4), at(14, 0, 0), "cap", Color3.fromRGB(72, 76, 86))
	person(at(-2.4, 0, 7.0), at(4, 0, 7), "helmet")
	person(at(-2.4, 0, -7.0), at(4, 0, -7), "helmet")
	local watch, board, flagR, flagW
	if watchMan then watch = P("Stopwatch", Vector3.new(0.04, 0.14, 0.14), CFrame.new(), Color3.fromRGB(196, 196, 190), Enum.Material.Metal, Enum.PartType.Cylinder) end
	if clipMan then board = P("Clipboard", Vector3.new(0.34, 0.45, 0.03), CFrame.new(), Color3.fromRGB(150, 120, 80), Enum.Material.Wood) end
	if flag then
		flagR = P("FlagRed", Vector3.new(0.03, 0.5, 0.6), CFrame.new(), Color3.fromRGB(180, 30, 36), Enum.Material.Fabric)
		flagW = P("FlagWhite", Vector3.new(0.03, 0.5, 0.6), CFrame.new(), Color3.fromRGB(232, 228, 216), Enum.Material.Fabric)
	end
	local clicked = false
	S.every(function()
		local t = os.clock()
		if watchMan then
			local up = clicked and math.clamp(1 - (clockT - tStop - 5.5) / 1.5, 0, 1) or math.clamp((clockT - 6) / 1.5, 0, 1)
			watchMan.pose({ RS = CFrame.Angles(math.rad(40 + 50 * up), 0, math.rad(-8)), RE = CFrame.Angles(math.rad(70), 0, 0),
				Neck = CFrame.Angles(math.rad(-10 * up), math.rad(math.sin(t * 0.4) * 3), 0) })
			local hd = watchMan.Model:FindFirstChild("RightHand")
			if hd then watch.CFrame = hd.CFrame * CFrame.new(0, -0.08, -0.06) * A3(0, 90, 0) end
		end
		if clipMan then
			clipMan.pose({ LS = CFrame.Angles(math.rad(40), 0, math.rad(12)), LE = CFrame.Angles(math.rad(62), 0, 0), RS = CFrame.Angles(math.rad(30), 0, math.rad(-6)), RE = CFrame.Angles(math.rad(60), 0, 0),
				Neck = CFrame.Angles(math.rad(clockT > tStop + 0.5 and -14 or 2), 0, 0) })
			local hd = clipMan.Model:FindFirstChild("LeftHand")
			if hd then board.CFrame = hd.CFrame * CFrame.new(-0.12, -0.05, -0.15) * A3(-60, 0, 0) end
		end
		if eng1 then eng1.pose({ RS = CFrame.Angles(math.rad(30), 0, math.rad(30)), LS = CFrame.Angles(math.rad(30), 0, math.rad(-30)), RE = CFrame.Angles(math.rad(80), 0, 0), LE = CFrame.Angles(math.rad(80), 0, 0) }) end
		if eng2 then eng2.pose({ Waist = CFrame.Angles(0, math.rad(math.sin(t * 0.5) * 6), 0), Neck = CFrame.Angles(math.rad(4), 0, 0) }) end
		if flag then
			-- flags up and waving it on; both down crossed in front when it's to stop
			local stopSig = clockT > tStop - 2.2
			local w = math.sin(t * 5) * 18
			local RSa = stopSig and 140 or (160 + w)
			local LSa = stopSig and 140 or 160 - w
			flag.pose({ RS = CFrame.Angles(math.rad(RSa), 0, math.rad(stopSig and 20 or -6)), LS = CFrame.Angles(math.rad(LSa), 0, math.rad(stopSig and -20 or 6)) })
			local rh, lh = flag.Model:FindFirstChild("RightHand"), flag.Model:FindFirstChild("LeftHand")
			if rh then flagR.CFrame = rh.CFrame * CFrame.new(0, -0.35, -0.3) end
			if lh then flagW.CFrame = lh.CFrame * CFrame.new(0, -0.35, -0.3) end
		end
	end)
	-- crows going over at the end
	local birds = {}
	for k = 1, 4 do
		local body = P("Crow", Vector3.new(0.25, 0.22, 0.5), CFrame.new(), Color3.fromRGB(26, 26, 28))
		local wl = P("Wing", Vector3.new(0.5, 0.03, 0.3), CFrame.new(), Color3.fromRGB(26, 26, 28))
		local wr = P("Wing", Vector3.new(0.5, 0.03, 0.3), CFrame.new(), Color3.fromRGB(26, 26, 28))
		local a0 = at(rng:NextNumber(-30, -10), rng:NextNumber(14, 20), rng:NextNumber(-30, -10))
		local a1 = at(rng:NextNumber(40, 60), rng:NextNumber(16, 24), rng:NextNumber(10, 30))
		table.insert(birds, { B = body, L = wl, R = wr, A = a0, Z = a1, D = rng:NextNumber(0, 1.5), Ph = rng:NextNumber(0, 6) })
	end
	local birdT = -1
	S.every(function(dt)
		for _, b in birds do
			local k = birdT < 0 and 0 or math.clamp((birdT - b.D) / 9, 0, 1)
			local p = b.A:Lerp(b.Z, k) + Vector3.new(0, math.sin(k * 8 + b.Ph) * 0.6, 0)
			local c = CFrame.lookAt(p, p + (b.Z - b.A).Unit)
			local f = math.sin(os.clock() * 9 + b.Ph) * 40
			b.B.CFrame = c
			b.L.CFrame = c * CFrame.new(-0.12, 0.05, 0) * CFrame.Angles(0, 0, math.rad(f)) * CFrame.new(-0.25, 0, 0)
			b.R.CFrame = c * CFrame.new(0.12, 0.05, 0) * CFrame.Angles(0, 0, math.rad(-f)) * CFrame.new(0.25, 0, 0)
		end
		if birdT >= 0 then birdT += dt end
	end)

	-- the sound of the yard: the storm going away, the gutters running
	S.sound(SFX.Thunder, at(60, 20, -80), 0.35 * VOL, 1, true, 200)
	S.sound(SFX.Drips, at(HX1 + 0.5, 4, 0), 0.4 * VOL, 0.9, true, 20)
	S.sound(SFX.Drips, at(21.4, 2, -7), 0.15 * VOL, 1.1, true, 10)

	-- ================================== THE FILM ==================================
	local function front() return T and (T.Base * CFrame.new(0, 1.4, -T.Size.Z / 2)).Position or at(0, 1.4, 0) end
	-- 1. out of the dark: low on the wet concrete, the hangar mouth; the engine catches inside, and it comes
	S.fov(44)
	S.focus(9, 10)
	local c1 = at(7.8, 0.36, 5.2)
	local door = at(HX1 - 2, 2.6, 0)
	S.camCF = CFrame.lookAt(c1, door)
	S.unblack(1.6)
	K.card({ "SAGAMI PROVING GROUND", "Summer 1945" }, 4)
	shot(7.2, function(t)
		local f = front()
		local k = smooth(math.clamp(((f - at(HX1, 0, 0)):Dot(H.XVector) + 1) / 9, 0, 1))
		S.focus(math.max(2, (f - c1).Magnitude), 3)
		return CFrame.lookAt(c1 + H.XVector * 0.25 * t / 7.2, door:Lerp(f + Vector3.new(0, 0.6, 0), k))
	end)
	-- 2. alongside the road wheels, the water running off them
	S.fov(46)
	S.focus(3.8, 2.2)
	shot(5.2, function(t)
		local x = T and T.Base.Position or at(0, 0, 0)
		local xr = H:PointToObjectSpace(x).X
		local off = -4.6 + 8.6 * smooth(t / 5.2)
		return CFrame.lookAt(at(xr + off, 0.95, -4.7), at(xr + off + 1.8, 0.8, -1.8))
	end)
	-- 3. it pulls up in front of the table and rocks on its springs; the stopwatch clicks
	S.fov(42)
	S.focus(10, 6)
	local c3 = at(26, 1.7, -3.4)
	local tg3 = at(14.5, 1.7, -0.4)
	SCN.spawn(function()
		while clockT < tStop do RunService.RenderStepped:Wait() end
		clicked = true
		S.sound(SND.Clang, at(19.6, 1.6, -6.3), 0.06 * VOL, 2.4, false, 8)
	end)
	shot(5.4, function(t) return CFrame.lookAt(c3:Lerp(at(25.2, 1.55, -3.2), smooth(t / 5.4)), tg3) end)
	-- 3b. over the officer's shoulder: the stopwatch up in his hand, the tank settling beyond it
	if watchMan then
		local head = watchMan.Model:FindFirstChild("Head")
		local hand = watchMan.Model:FindFirstChild("RightHand")
		if head and hand then
			S.fov(38)
			local tank = at(14.5, 1.8, 0)
			shot(2.6, function(t)
				local hp = head.Position
				local back = (hp - tank) * Vector3.new(1, 0, 1)
				back = back.Unit
				-- (the side the stopwatch is on)
				local side = (hand.Position - hp) * Vector3.new(1, 0, 1)
				side = side - back * side:Dot(back)
				side = side.Magnitude > 1e-3 and side.Unit or back:Cross(Vector3.yAxis)
				local c = hp + back * (1.7 - 0.2 * smooth(t / 2.6)) + side * 1.15 + Vector3.new(0, 0.3, 0)
				S.focus((hand.Position - c).Magnitude, 0.6)
				return CFrame.lookAt(c, hand.Position:Lerp(tank, 0.18))
			end)
		end
	end
	-- 4. both guns swing round onto the target board down the range
	S.fov(44)
	S.focus(12, 7)
	local c4a, c4b = at(26.5, 2.8, -4.2), at(25.4, 2.6, -3.8)
	local tg4 = at(14, 2.4, -0.6)
	local gear = S.sound(SND.Gear, at(14, 3, 0), 0, 0.85, true, 25)
	local y0 = T and T.Turret and T.Turret.Yaw or 0
	local y1 = T and T.Turret and T.aimYaw(T.Turret, TGT) or 0
	y1 = y0 + ((y1 - y0 + math.pi) % (2 * math.pi) - math.pi)
	local clicked2 = false
	-- (the gun lifts onto the range as it comes round: the board's elevation and a little more for the drop)
	local p0 = T and T.Turret and T.Turret.Pitch or 0
	local p1 = T and T.Turret and math.clamp(T.aimPitch(T.Turret, TGT) + math.rad(2.2), math.rad(-5), math.rad(12)) or 0
	local hgMax = math.rad(13)
	local hgTgt = math.clamp(-(y1 - y0), -hgMax, hgMax)
	shot(7.0, function(t)
		local k = smooth(math.clamp((t - 0.8) / 3.2, 0, 1))
		if T and T.Turret then
			T.Turret.Yaw = y0 + (y1 - y0) * k
			T.Turret.Pitch = p0 + (p1 - p0) * smooth(math.clamp((t - 2.6) / 2.2, 0, 1))
			T.place()
		end
		hgYaw = -hgTgt * smooth(math.clamp((t - 1.1) / 2.0, 0, 1))
		gear.Volume = (t > 0.8 and t < 4.0) and 0.45 * VOL or 0
		if t > 4.0 and not clicked2 then clicked2 = true; S.sound(SND.Clang, at(14, 3, 0), 0.25 * VOL, 0.95, false, 20) end
		return CFrame.lookAt(c4a:Lerp(c4b, smooth(t / 7)), tg4)
	end)
	gear.Volume = 0
	-- 5. from the road wheels up to the turret against the clearing sky
	S.fov(46)
	S.focus(6, 6)
	crane({ at(17.5, 0.5, -3.6), at(18.6, 2.2, -5.6), at(19.6, 5.2, -8.4) }, { at(15.5, 0.6, -1.8), at(14.8, 2.0, -1.0), at(14, 3.6, 0) }, 6.0)
	-- 6. the yard: the giant at rest, the men, the hangar behind, the low sun on the water
	S.fov(50)
	S.focus(20, 18)
	birdT = 0
	crane({ at(36, 3.6, -2.6), at(30, 2.8, -1.9) }, { at(12, 2.7, 0), at(13, 2.4, 0) }, 8.8)
	S.black(1.5)
	K.silence()
	S.wait(0.6)
end

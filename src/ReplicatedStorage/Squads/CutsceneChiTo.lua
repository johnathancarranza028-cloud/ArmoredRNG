local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	CutsceneChiTo - "Sagami Arsenal". Early morning, 1945, the long assembly hall of the Sagami Army Arsenal.
	Cold blue shadow inside; low gold sunlight slanting through the tall steel windows in shafts full of dust.
	A welder's arc spits sparks at a primer-red hull on its trestles; the camera drifts down the hall past the
	columns, a crane's hook swinging, to a shape under canvas on a rail wagon. Three men take the edge of the
	tarpaulin and drag it off - it slides over the turret and down the side into a heap, dust rolling off it -
	and the new tank stands in the sunlight. Along the long 75 mm barrel to the mantlet; then the turret wakes
	and swings round to look straight at us, the gun dipping, dust sifting from the roof and the pigeons
	going up out of the rafters. Last, the whole hall: the Chi-To alone on its wagon in the light.
	No voices, no music: the arc's buzz, the hall's hum, a hammer somewhere, the chain, the canvas, the gears.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1945)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local RunService = game:GetService("RunService")
	local Lighting = game:GetService("Lighting")
	local SQ = script.Parent
	local SFX = { Weld = "rbxassetid://9119992534", Hum = "rbxassetid://9112838943", Chain = "rbxassetid://9113763639",
		Cloth = "rbxassetid://9119069215", Wings = "rbxassetid://9113444620" }
	local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
	local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local VOL = S.vol or 1

	S.light({ ClockTime = 7.3, Brightness = 2.2, Ambient = Color3.fromRGB(44, 50, 62), OutdoorAmbient = Color3.fromRGB(82, 90, 108),
		FogColor = Color3.fromRGB(150, 160, 178), FogStart = 80, FogEnd = 600, ExposureCompensation = 0, GeographicLatitude = 35,
		EnvironmentDiffuseScale = 0.15, EnvironmentSpecularScale = 0.35,
		Atmosphere = { Density = 0.34, Color = Color3.fromRGB(184, 190, 204), Decay = Color3.fromRGB(150, 120, 100), Haze = 1.4, Glare = 0.5, Offset = 0 } })
	S.grade({ Contrast = 0.2, Saturation = -0.14, Tint = Color3.fromRGB(238, 243, 255) })
	S.groundAt = function() return O.Y end

	local sd = Lighting:GetSunDirection()
	local hz = Vector3.new(sd.X, 0, sd.Z)
	hz = hz.Magnitude > 0.05 and hz.Unit or Vector3.zAxis
	local H = CFrame.fromMatrix(O, Vector3.yAxis:Cross(hz), Vector3.yAxis, hz)
	local elev = math.clamp(math.asin(math.clamp(sd.Y, -1, 1)), math.rad(12), math.rad(42))
	local beamDir = -(hz * math.cos(elev) + Vector3.yAxis * math.sin(elev))

	local function at(x, y, z) return H:PointToWorldSpace(Vector3.new(x, y, z)) end
	local function cf(x, y, z, ry, rx, rz) return H * CFrame.new(x, y, z) * A3(rx or 0, ry or 0, rz or 0) end
	local function P(name, size, c, col, mat, shape) return S.P(name, size, c, col, mat or Enum.Material.SmoothPlastic, shape) end
	local function smooth(k) return k * k * (3 - 2 * k) end
	local function cr(a, b, c, d, u)
		return 0.5 * ((2 * b) + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u * u * u)
	end
	local function spline(pts, k)
		local n = #pts
		if n == 1 then return pts[1] end
		local f = k * (n - 1)
		local i = math.min(n - 1, math.floor(f) + 1)
		local u = f - (i - 1)
		return cr(pts[math.max(1, i - 1)], pts[i], pts[i + 1], pts[math.min(n, i + 2)], u)
	end
	local breathe = 1
	local function breath(c)
		local t = os.clock()
		return c * CFrame.Angles(math.rad(math.sin(t * 0.7) * 0.22 * breathe), math.rad(math.sin(t * 0.53 + 2) * 0.28 * breathe), 0)
	end
	local function crane(ps, ts, T, ease)
		local t = 0
		while t < T do
			t += RunService.RenderStepped:Wait() * S.speed()
			local k = (ease or smooth)(math.min(1, t / T))
			S.camCF = breath(CFrame.lookAt(spline(ps, k), spline(ts, k)))
		end
	end

	-- ================================== THE HALL ==================================
	local HX, HZ, HH = 40, 15, 15
	local BRICK = Color3.fromRGB(112, 76, 60)
	local STEEL = Color3.fromRGB(56, 60, 62)
	local CONC = Color3.fromRGB(116, 114, 108)
	local winC = math.clamp(4.2 + 15 * math.tan(elev), 7.5, 12.5)
	local wy0, wy1 = winC - 3.2, winC + 3.2
	P("Floor", Vector3.new(HX * 2 + 4, 1, HZ * 2 + 4), cf(0, -0.5, 0), CONC, Enum.Material.Concrete)
	P("Apron", Vector3.new(160, 1, 160), cf(-HX - 82, -0.52, 0), Color3.fromRGB(122, 114, 98), Enum.Material.Ground)
	for k = 1, 16 do
		local s = P("Stain", Vector3.new(rng:NextNumber(1, 3.5), 0.02, rng:NextNumber(1, 3)), cf(rng:NextNumber(-36, 36), 0.012, rng:NextNumber(-13, 13), rng:NextNumber(0, 180)), Color3.fromRGB(64, 62, 58), Enum.Material.Concrete)
		s.Transparency = 0.4; s.CastShadow = false
	end
	for k = 1, 9 do P("FloorPlate", Vector3.new(2.4, 0.04, 1.6), cf(rng:NextNumber(-34, 34), 0.02, rng:NextNumber(-12, 12), rng:NextNumber(-4, 4)), Color3.fromRGB(78, 80, 80), Enum.Material.DiamondPlate) end
	for _, z in { -0.75, 0.75 } do P("Rail", Vector3.new(HX * 2 + 60, 0.1, 0.12), cf(-30, 0.05, z), Color3.fromRGB(96, 92, 88), Enum.Material.Metal) end
	for x = -HX - 58, -HX - 1, 1.6 do P("Sleeper", Vector3.new(0.35, 0.08, 2.3), cf(x, 0.02, 0), Color3.fromRGB(70, 58, 46), Enum.Material.Wood) end
	local bays = {}
	for x = -HX + 4, HX - 4, 8 do table.insert(bays, x) end
	for _, s in { -1, 1 } do
		local z = s * (HZ + 0.3)
		P("Wall", Vector3.new(HX * 2, wy0, 0.6), cf(0, wy0 / 2, z), BRICK, Enum.Material.Brick)
		P("WallTop", Vector3.new(HX * 2, HH + 2 - wy1, 0.5), cf(0, (wy1 + HH + 2) / 2, z), Color3.fromRGB(92, 96, 96), Enum.Material.CorrodedMetal)
		P("Sill", Vector3.new(HX * 2, 0.25, 1.0), cf(0, wy0, z - s * 0.2), Color3.fromRGB(130, 126, 118), Enum.Material.Concrete)
		for _, x in bays do
			P("Pier", Vector3.new(1.2, wy1 - wy0, 0.7), cf(x - 4, (wy0 + wy1) / 2, z), BRICK, Enum.Material.Brick)
			local g = P("Glazing", Vector3.new(6.8, wy1 - wy0, 0.05), cf(x, (wy0 + wy1) / 2, z), Color3.fromRGB(176, 186, 186), Enum.Material.Glass)
			g.Transparency = 0.82; g.CastShadow = false
			for k = 1, 5 do P("Glazebar", Vector3.new(0.07, wy1 - wy0, 0.1), cf(x - 3.4 + k * 6.8 / 6, (wy0 + wy1) / 2, z), STEEL, Enum.Material.Metal) end
			for k = 1, 3 do P("Glazebar", Vector3.new(6.8, 0.07, 0.1), cf(x, wy0 + k * (wy1 - wy0) / 4, z), STEEL, Enum.Material.Metal) end
		end
		P("Pier", Vector3.new(1.2, wy1 - wy0, 0.7), cf(HX - 0.6, (wy0 + wy1) / 2, z), BRICK, Enum.Material.Brick)
	end
	local DW, DH = 12, 11
	P("EndWall", Vector3.new(0.6, HH + 2, HZ - DW / 2), cf(-HX - 0.3, (HH + 2) / 2, -(HZ + DW / 2) / 2), BRICK, Enum.Material.Brick)
	P("EndWall", Vector3.new(0.6, HH + 2, HZ - DW / 2), cf(-HX - 0.3, (HH + 2) / 2, (HZ + DW / 2) / 2), BRICK, Enum.Material.Brick)
	P("EndLintel", Vector3.new(0.6, HH + 2 - DH, DW), cf(-HX - 0.3, (DH + HH + 2) / 2, 0), BRICK, Enum.Material.Brick)
	P("DoorTrack", Vector3.new(0.3, 0.3, HZ * 2), cf(-HX + 0.2, DH + 0.2, 0), STEEL, Enum.Material.Metal)
	P("DoorLeaf", Vector3.new(0.3, DH, DW / 2 + 0.2), cf(-HX + 0.3, DH / 2, -DW / 2 - DW / 4), Color3.fromRGB(78, 84, 80), Enum.Material.CorrodedMetal)
	P("DoorLeaf", Vector3.new(0.3, DH, DW / 2 + 0.2), cf(-HX + 0.3, DH / 2, DW / 4 + 1.2), Color3.fromRGB(78, 84, 80), Enum.Material.CorrodedMetal)
	P("EndWallNear", Vector3.new(0.6, HH + 2, HZ * 2), cf(HX + 0.3, (HH + 2) / 2, 0), BRICK, Enum.Material.Brick)
	for _, z in { -8, 0, 8 } do
		local g = P("EndWin", Vector3.new(0.05, 4, 5), cf(HX, HH - 2.5, z), Color3.fromRGB(176, 186, 186), Enum.Material.Glass); g.Transparency = 0.8; g.CastShadow = false
	end
	P("YardShed", Vector3.new(16, 7, 24), cf(-HX - 46, 3.5, -22), Color3.fromRGB(104, 84, 70), Enum.Material.Brick)
	for k = 1, 9 do K.pine(at(-HX - rng:NextNumber(60, 140), 0, rng:NextNumber(-40, 40)), rng:NextNumber(18, 30)) end
	local RH = 4.5
	local slope = math.atan2(RH, HZ)
	local rl = math.sqrt(HZ * HZ + RH * RH)
	for x = -HX, HX, 8 do
		P("Chord", Vector3.new(0.3, 0.4, HZ * 2), cf(x, HH, 0), STEEL, Enum.Material.Metal)
		for _, s in { -1, 1 } do
			P("Rafter", Vector3.new(0.3, 0.45, rl), cf(x, HH + 2 + RH / 2, s * HZ / 2) * A3(s * math.deg(slope), 0, 0), STEEL, Enum.Material.Metal)
			for k = 1, 3 do
				local z0 = s * HZ * k / 4
				local yTop = HH + 2 + RH * (1 - k / 4)
				P("Web", Vector3.new(0.18, yTop - HH, 0.18), cf(x, (HH + yTop) / 2, z0), STEEL, Enum.Material.Metal)
				local z1 = s * HZ * (k - 1) / 4
				local y1 = HH + 2 + RH * (1 - (k - 1) / 4)
				local a, b = at(x, HH, z0), at(x, y1, z1)
				P("Brace", Vector3.new(0.14, 0.14, (a - b).Magnitude), CFrame.lookAt((a + b) / 2, b), STEEL, Enum.Material.Metal)
			end
		end
		P("KingPost", Vector3.new(0.2, RH + 2, 0.2), cf(x, HH + 1 + RH / 2, 0), STEEL, Enum.Material.Metal)
		for _, s in { -1, 1 } do
			local z = s * (HZ - 0.7)
			P("ColWeb", Vector3.new(0.12, HH, 0.7), cf(x, HH / 2, z), STEEL, Enum.Material.Metal)
			for _, f in { -1, 1 } do P("ColFlange", Vector3.new(0.6, HH, 0.08), cf(x, HH / 2, z + f * 0.35), STEEL, Enum.Material.Metal) end
			P("ColFoot", Vector3.new(1.0, 0.3, 1.0), cf(x, 0.15, z), Color3.fromRGB(100, 98, 92), Enum.Material.Concrete)
		end
	end
	for _, s in { -1, 1 } do
		for x = -HX, HX - 8, 8 do
			for k = 0, 1 do
				local ln = k == 0 and rl * 0.62 or rl * 0.4
				local mid = s * (k == 0 and HZ * 0.66 or HZ * 0.17)
				local y = HH + 2 + RH * (1 - math.abs(mid) / HZ)
				if k == 0 then
					P("RoofSheet", Vector3.new(8.05, 0.12, ln), cf(x + 4, y + 0.3, mid) * A3(s * math.deg(slope), 0, 0), Color3.fromRGB(88, 92, 92), Enum.Material.CorrodedMetal)
				elseif not (s == 1 and x == 0) then
					local g = P("Skylight", Vector3.new(8.05, 0.08, ln), cf(x + 4, y + 0.3, mid) * A3(s * math.deg(slope), 0, 0), Color3.fromRGB(150, 160, 160), Enum.Material.Glass)
					g.Transparency = 0.55; g.CastShadow = false
				end
			end
		end
	end
	for _, s in { -1, 1 } do P("Runway", Vector3.new(HX * 2, 0.7, 0.5), cf(0, 11, s * (HZ - 1.4)), STEEL, Enum.Material.Metal) end
	local CX = -8
	P("Bridge", Vector3.new(1.1, 1.2, HZ * 2 - 2.8), cf(CX, 11.95, 0), Color3.fromRGB(150, 120, 40), Enum.Material.Metal)
	for _, s in { -1, 1 } do P("BridgeEnd", Vector3.new(2.6, 0.9, 0.8), cf(CX, 11.7, s * (HZ - 1.4)), Color3.fromRGB(150, 120, 40), Enum.Material.Metal) end
	local trolley = P("Trolley", Vector3.new(1.6, 0.8, 1.4), cf(CX, 11.0, -7), Color3.fromRGB(70, 70, 66), Enum.Material.Metal)
	local links = {}
	for k = 1, 22 do links[k] = P("Link", Vector3.new(0.05, 0.12, 0.24), CFrame.new(), Color3.fromRGB(60, 58, 54), Enum.Material.Metal) end
	local hook = P("Hook", Vector3.new(0.18, 0.7, 0.45), CFrame.new(), Color3.fromRGB(150, 120, 40), Enum.Material.Metal)
	local block = P("HookBlock", Vector3.new(0.45, 0.6, 0.5), CFrame.new(), Color3.fromRGB(140, 112, 40), Enum.Material.Metal)
	local cr8 = { z = -7, v = 0, th = 0, w = 0, target = -7 }
	S.every(function(dt)
		local a = math.clamp((cr8.target - cr8.z) * 0.8 - cr8.v * 1.6, -0.9, 0.9)
		cr8.v += a * dt; cr8.z += cr8.v * dt
		cr8.w += (-(9.8 / 5.4) * cr8.th - a / 5.4 - 0.12 * cr8.w) * dt
		cr8.th += cr8.w * dt
		trolley.CFrame = cf(CX, 11.0, cr8.z)
		local top = at(CX, 10.6, cr8.z)
		local down = H:VectorToWorldSpace(Vector3.new(0, -math.cos(cr8.th), math.sin(cr8.th)))
		for k, l in links do
			local p = top + down * (k - 0.5) * 0.22
			l.CFrame = CFrame.lookAt(p, p + down) * CFrame.Angles(0, 0, (k % 2) * math.pi / 2) * CFrame.Angles(math.pi / 2, 0, 0)
		end
		local e = top + down * (#links * 0.22)
		block.CFrame = CFrame.lookAt(e + down * 0.3, e + down) * CFrame.Angles(math.pi / 2, 0, 0)
		hook.CFrame = CFrame.lookAt(e + down * 0.9, e + down * 2) * CFrame.Angles(math.pi / 2, 0, 0)
	end)
	for i, x in { -24, -8, 8, 24 } do
		for _, z in { -6, 6 } do
			P("Flex", Vector3.new(0.04, HH - 10.8, 0.04), cf(x, (HH + 10.8) / 2, z), Color3.fromRGB(30, 30, 30))
			P("Shade", Vector3.new(0.35, 1.0, 1.0), cf(x, 10.6, z) * A3(0, 0, 90), Color3.fromRGB(46, 70, 56), Enum.Material.Metal, Enum.PartType.Cylinder)
			local on = (i == 2 and z == 6) or (i == 4 and z == -6)
			local b = P("Bulb", Vector3.new(0.3, 0.3, 0.3), cf(x, 10.35, z), on and Color3.fromRGB(255, 200, 140) or Color3.fromRGB(120, 116, 106), on and Enum.Material.Neon or Enum.Material.Glass, Enum.PartType.Ball)
			if on then local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 186, 120); l.Range = 16; l.Brightness = 0.9; l.Parent = b end
		end
	end
	do
		local b = P("Banner", Vector3.new(1.3, 4.2, 0.03), cf(-4, 6.4, -HZ + 1.15), Color3.fromRGB(232, 226, 210), Enum.Material.Fabric)
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.CanvasSize = Vector2.new(100, 320); sg.LightInfluence = 1; sg.Parent = b
		local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "必\n勝"; tl.TextScaled = true
		tl.Font = Enum.Font.SourceSansBold; tl.TextColor3 = Color3.fromRGB(150, 24, 30); tl.Parent = sg
	end
	local function bench(x, z)
		P("Bench", Vector3.new(3.2, 0.12, 1.1), cf(x, 1.05, z), Color3.fromRGB(92, 72, 50), Enum.Material.WoodPlanks)
		for _, a in { -1.45, 1.45 } do for _, b in { -0.45, 0.45 } do P("BenchLeg", Vector3.new(0.1, 1.0, 0.1), cf(x + a, 0.5, z + b), STEEL, Enum.Material.Metal) end end
		P("Vice", Vector3.new(0.3, 0.3, 0.4), cf(x - 1.1, 1.26, z), Color3.fromRGB(54, 74, 64), Enum.Material.Metal)
		for k = 1, 3 do P("Tool", Vector3.new(rng:NextNumber(0.2, 0.5), 0.04, 0.06), cf(x + rng:NextNumber(-0.6, 1.2), 1.13, z + rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 180)), Color3.fromRGB(70, 68, 64), Enum.Material.Metal) end
	end
	bench(-26, -13.2); bench(-34, -13.2); bench(26, -13.2); bench(-30, 13.2)
	for k, x in { -15.6, -15.2 } do
		P("GasBottle", Vector3.new(1.5, 0.34, 0.34), cf(x, 0.75, -4.3 - k * 0.1) * A3(0, 0, 90), k == 1 and Color3.fromRGB(40, 60, 50) or Color3.fromRGB(150, 60, 40), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	for k = 1, 3 do
		for j = 1, 4 do P("RoadWheel", Vector3.new(0.3, 0.78, 0.78), cf(24 + k * 1.0, 0.39, 12.4) * A3(0, 90, 0) * CFrame.new((j - 2.5) * 0.31, 0, 0), Color3.fromRGB(58, 60, 58), Enum.Material.Metal, Enum.PartType.Cylinder) end
	end
	for k = 1, 26 do P("TrackLink", Vector3.new(0.5, 0.1, 0.22), cf(11 + rng:NextNumber(-0.8, 0.8), 0.05 + rng:NextNumber(0, 0.35), 11.5 + rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 180), rng:NextNumber(-10, 10), rng:NextNumber(-10, 10)), Color3.fromRGB(52, 50, 48), Enum.Material.Metal) end
	for k = 1, 10 do
		P("Crate", Vector3.new(1.4, 0.8, 0.9), cf(rng:NextNumber(30, 37), 0.4, rng:NextNumber(-12, 12), rng:NextNumber(-10, 10)), Color3.fromRGB(118, 96, 64), Enum.Material.WoodPlanks)
	end
	for k = 1, 5 do P("Drum", Vector3.new(1.2, 0.85, 0.85), cf(-36 + k * 1.0, 0.6, 12.5) * A3(0, 0, 90), Color3.fromRGB(70, 78, 60), Enum.Material.Metal, Enum.PartType.Cylinder) end

	-- ================================== THE HULLS ON THE LINE ==================================
	local function shell(x, z)
		local T2 = S.tank("ChiTo", cf(x, 0, z, -90))
		if not T2 then return end
		for _, ch in (T2.Chains or {}) do for _, l in (ch.Links or {}) do pcall(function() l[1]:Destroy(); l[2]:Destroy() end) end end
		local m = T2.Model
		for _, n in { "Turret", "Secondary" } do local q = m:FindFirstChild(n); if q then q:Destroy() end end
		local b = T2.Base
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				local l = b:PointToObjectSpace(p.Position)
				if (l.Y < 1.2 and math.abs(l.X) > 1.05) or (p.Size.Magnitude < 0.9 and l.Y < 1.3) then p:Destroy()
				else
					if p:IsA("MeshPart") then p.TextureID = "" end
					for _, d in p:GetChildren() do if d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") then d:Destroy() end end
					p.Material = Enum.Material.SmoothPlastic
					p.Color = rng:NextNumber() < 0.12 and Color3.fromRGB(92, 92, 90) or Color3.fromRGB(96, 56, 46):Lerp(Color3.fromRGB(84, 50, 42), rng:NextNumber())
				end
			end
		end
		for _, a in { -3.2, 3.2 } do
			for _, s in { -1, 1 } do P("Trestle", Vector3.new(0.3, 1.05, 0.3), cf(x - a, 0.52, z + s * 0.8), Color3.fromRGB(86, 70, 52), Enum.Material.Wood) end
			P("TrestleBeam", Vector3.new(0.4, 0.25, 2.2), cf(x - a, 1.08, z), Color3.fromRGB(86, 70, 52), Enum.Material.Wood)
		end
		return T2
	end
	shell(-18, -8)
	shell(18, 9)

	-- ================================== THE CHI-TO ON ITS WAGON ==================================
	local DECK = 1.0
	P("WagonDeck", Vector3.new(11.6, 0.22, 3.9), cf(0, DECK - 0.11, 0), Color3.fromRGB(88, 72, 54), Enum.Material.WoodPlanks)
	for _, s in { -1, 1 } do
		P("Solebar", Vector3.new(11.8, 0.4, 0.22), cf(0, DECK - 0.4, s * 1.7), Color3.fromRGB(44, 44, 44), Enum.Material.Metal)
		P("Buffer", Vector3.new(0.4, 0.22, 0.22), cf(s * 6.05, DECK - 0.35, -1.1) * A3(0, 0, 90), Color3.fromRGB(54, 54, 54), Enum.Material.Metal, Enum.PartType.Cylinder)
		P("Buffer", Vector3.new(0.4, 0.22, 0.22), cf(s * 6.05, DECK - 0.35, 1.1) * A3(0, 0, 90), Color3.fromRGB(54, 54, 54), Enum.Material.Metal, Enum.PartType.Cylinder)
		for _, x in { -4.0, -2.8, 2.8, 4.0 } do
			P("WagonWheel", Vector3.new(0.1, 0.62, 0.62), cf(x, 0.36, s * 0.86) * A3(0, 90, 0), Color3.fromRGB(40, 40, 40), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		P("Axlebox", Vector3.new(2.0, 0.3, 0.25), cf(s * 3.4, 0.55, 1.2), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
		P("Axlebox", Vector3.new(2.0, 0.3, 0.25), cf(s * 3.4, 0.55, -1.2), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
	end
	for _, x in { -4.6, 4.6 } do for _, z in { -1.3, 1.3 } do P("Chock", Vector3.new(0.4, 0.3, 0.5), cf(x, DECK + 0.15, z), Color3.fromRGB(110, 88, 60), Enum.Material.Wood) end end
	local TCF = cf(0, DECK, 0, -90)
	local TF = TCF * CFrame.Angles(0, math.pi, 0)
	local T = S.tank("ChiTo", TCF)
	local aim0 = at(30, 2.6, 0)
	if T then
		for _, p in T.Model:GetDescendants() do
			if p:IsA("BasePart") then
				local s = p.Size
				local d = { s.X, s.Y, s.Z }; table.sort(d)
				if d[3] > 0.7 and d[2] < 0.1 then p.Transparency = 1 end
			end
		end
		if T.Turret then T.Turret.Yaw = T.aimYaw(T.Turret, aim0); T.Turret.Pitch = math.rad(1.5); T.place() end
	end

	-- ================================== THE TARPAULIN ==================================
	local function rayBox(o, d, p)
		local c, h = p.CFrame, p.Size / 2
		local lo, ld = c:PointToObjectSpace(o), c:VectorToObjectSpace(d)
		local tmin, tmax = -math.huge, math.huge
		local oo, dd, hh = { lo.X, lo.Y, lo.Z }, { ld.X, ld.Y, ld.Z }, { h.X, h.Y, h.Z }
		for i = 1, 3 do
			if math.abs(dd[i]) < 1e-6 then
				if math.abs(oo[i]) > hh[i] then return nil end
			else
				local t1, t2 = (-hh[i] - oo[i]) / dd[i], (hh[i] - oo[i]) / dd[i]
				if t1 > t2 then t1, t2 = t2, t1 end
				if t1 > tmin then tmin = t1 end
				if t2 < tmax then tmax = t2 end
				if tmin > tmax then return nil end
			end
		end
		if tmax < 0 then return nil end
		return math.max(tmin, 0)
	end
	local tarp = { Strips = {}, On = false }
	local FL = -DECK + 0.03
	if T then
		local parts = {}
		for _, p in T.Model:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 0.9 then table.insert(parts, p) end end
		for _, ch in (T.Chains or {}) do for _, l in (ch.Links or {}) do for i = 1, 2 do local q = l[i]; if typeof(q) == "Instance" and q:IsA("BasePart") then table.insert(parts, q) end end end end
		local US, WS = {}, {}
		for u = -5.7, 5.701, 0.6 do table.insert(US, u) end
		for w = -3.4, 3.401, 0.2 do table.insert(WS, w) end
		local Hm = {}
		for i = 1, #US do Hm[i] = {}; for j = 1, #WS do Hm[i][j] = -math.huge end end
		local down = TF:VectorToWorldSpace(Vector3.new(0, -1, 0))
		for _, p in parts do
			local c, h = p.CFrame, p.Size / 2
			local mnu, mxu, mnw, mxw, mxy = math.huge, -math.huge, math.huge, -math.huge, -math.huge
			for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
				local l = TF:PointToObjectSpace(c:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)))
				mnu = math.min(mnu, l.Z); mxu = math.max(mxu, l.Z); mnw = math.min(mnw, l.X); mxw = math.max(mxw, l.X); mxy = math.max(mxy, l.Y)
			end end end
			for i, u in US do
				if u >= mnu - 0.25 and u <= mxu + 0.25 then
					for j, w in WS do
						if w >= mnw - 0.1 and w <= mxw + 0.1 then
							local o = TF:PointToWorldSpace(Vector3.new(w, 12, u))
							local t = rayBox(o, down, p)
							if t and 12 - t > Hm[i][j] then Hm[i][j] = 12 - t end
						end
					end
				end
			end
		end
		for _, p in parts do
			local c, h = p.CFrame, p.Size / 2
			for _, sx in { -1, 0, 1 } do for _, sz in { -1, 0, 1 } do
				local l = TF:PointToObjectSpace(c:PointToWorldSpace(Vector3.new(sx * h.X, h.Y, sz * h.Z)))
				local top = -math.huge
				for _, sy in { -1, 1 } do top = math.max(top, TF:PointToObjectSpace(c:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))).Y) end
				local iu = math.floor((l.Z - US[1]) / 0.6 + 0.5) + 1
				local jw = math.floor((l.X - WS[1]) / 0.2 + 0.5) + 1
				if iu >= 1 and iu <= #US and jw >= 1 and jw <= #WS and top > Hm[iu][jw] then Hm[iu][jw] = top end
			end end
		end
		local Hd = {}
		for i = 1, #US do
			Hd[i] = {}
			for j = 1, #WS do
				local best = -math.huge
				for k = math.max(1, i - 8), math.min(#US, i + 8) do
					local v = Hm[k][j] - 0.58 * math.abs(US[k] - US[i])
					if v > best then best = v end
				end
				Hd[i][j] = best
			end
		end
		local canvas = Color3.fromRGB(104, 98, 72)
		for i, u in US do
			local src = (i == 1 and 2) or (i == #US and #US - 1) or i
			local drop = (src ~= i) and 1.25 or 0
			local pts = {}
			local wmax, wmin = 1.98, -1.98
			for j, w in WS do if Hd[src][j] - drop > 0.05 then table.insert(pts, Vector2.new(w, Hd[src][j] - drop + 0.07)); wmax = math.max(wmax, w); wmin = math.min(wmin, w) end end
			local fp, fm = math.max(2.45, wmax + 0.45), math.min(-2.45, wmin - 0.45)
			table.insert(pts, Vector2.new(fp, FL)); table.insert(pts, Vector2.new(fm, FL))
			table.insert(pts, Vector2.new(1.98, 0.03)); table.insert(pts, Vector2.new(-1.98, 0.03))
			table.sort(pts, function(a, b) return a.X < b.X end)
			local U = {}
			for _, p in pts do
				while #U >= 2 do
					local o, a = U[#U - 1], U[#U]
					if (a.X - o.X) * (p.Y - o.Y) - (a.Y - o.Y) * (p.X - o.X) >= 0 then table.remove(U) else break end
				end
				table.insert(U, p)
			end
			local path = { Vector2.new(fp + 0.85, FL) }
			for k = #U, 1, -1 do table.insert(path, U[k]) end
			local C = { 0 }
			for k = 2, #path do C[k] = C[k - 1] + (path[k] - path[k - 1]).Magnitude end
			table.insert(tarp.Strips, { U = u, Path = path, C = C, Lc = C[#C] + 0.45, Shift = 0, End = C[#C] + 0.2 })
		end
		-- the canvas is one sheet: every quad of the grid drawn as two triangles, each triangle two wedges
		tarp.NP = 20
		tarp.W = {}
		for i = 1, #tarp.Strips - 1 do
			tarp.W[i] = {}
			for k = 1, tarp.NP - 1 do
				local q = {}
				for m = 1, 4 do q[m] = S.W("Tarp", Vector3.new(0.04, 0.1, 0.1), CFrame.new(), canvas, Enum.Material.Fabric) end
				tarp.W[i][k] = q
			end
		end
	end
	local function onStrip(st, s)
		local C, path = st.C, st.Path
		if s <= 0 then return path[1] + Vector2.new(-s * 0.5, 0) end
		if s >= C[#C] then
			local d = s - C[#C]
			return Vector2.new(path[#path].X - d * 0.32, FL + 0.04 + (0.17 + 0.05 * math.sin(st.U * 0.5)) * (0.5 - 0.5 * math.cos(d * 2.4 + 0.5 * math.sin(st.U * 0.6))) * math.min(1, d * 2))
		end
		local lo, hi = 1, #C
		while hi - lo > 1 do local m = (lo + hi) // 2; if C[m] <= s then lo = m else hi = m end end
		local f = (s - C[lo]) / math.max(1e-6, C[hi] - C[lo])
		return path[lo]:Lerp(path[hi], f)
	end
	local TH = 0.035
	local function tri(a, b, c, w1, w2)
		local ab, ac, bc = b - a, c - a, c - b
		local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		if abd > acd and abd > bcd then c, a = a, c
		elseif acd > bcd and acd > abd then a, b = b, a end
		ab, ac, bc = b - a, c - a, c - b
		local r = ac:Cross(ab)
		if r.Magnitude < 1e-7 or bc.Magnitude < 1e-5 then w1.Transparency = 1; w2.Transparency = 1; return end
		r = r.Unit
		local up = bc:Cross(r).Unit
		local back = bc.Unit
		local h = math.abs(ab:Dot(up))
		w1.Transparency = 0; w2.Transparency = 0
		w1.Size = Vector3.new(TH, h, math.abs(ab:Dot(back)))
		w1.CFrame = CFrame.fromMatrix((a + b) / 2, r, up, back)
		w2.Size = Vector3.new(TH, h, math.abs(ac:Dot(back)))
		w2.CFrame = CFrame.fromMatrix((a + c) / 2, -r, up, -back)
	end
	local function drawTarp(t)
		if not tarp.NP then return end
		local NP = tarp.NP
		local G = {}
		for i, st in tarp.Strips do
			local row = {}
			local ds = st.Lc / (NP - 1)
			for k = 1, NP do
				local sv = st.Shift + (k - 1) * ds
				local q = onStrip(st, sv)
				local y = q.Y
				if st.Moving and sv < st.C[#st.C] then y += 0.06 * math.max(0, 1 - (k - 1) / 5) * math.sin(t * 11 + k + st.U * 2) end
				local dEnd = (NP - k) * ds
				if (tarp.Lift or 0) > 0 and dEnd < 1.3 then y = math.max(y, FL + tarp.Lift * (st.Hold or 0.5) * 1.3 * (1 - dEnd / 1.3) ^ 1.6) end
				row[k] = TF:PointToWorldSpace(Vector3.new(q.X, y, st.U))
			end
			G[i] = row
		end
		for i = 1, #G - 1 do
			for k = 1, NP - 1 do
				local q = tarp.W[i][k]
				local a, b, c, d = G[i][k], G[i + 1][k], G[i + 1][k + 1], G[i][k + 1]
				tri(a, b, c, q[1], q[2])
				tri(a, c, d, q[3], q[4])
			end
		end
	end
	drawTarp(0)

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
		return p
	end
	local function headgear(m, kind)
		local head = m:FindFirstChild("Head"); if not head then return end
		local hs = head.Size
		local D = math.max(hs.X, hs.Z) * 1.06
		if kind == "cap" then
			onHead(m, Vector3.new(hs.Y * 0.34, D * 1.04, D * 1.04), CFrame.new(0, hs.Y * 0.45, 0) * A3(0, 0, 90), Color3.fromRGB(116, 106, 74), Enum.Material.Fabric, Enum.PartType.Cylinder)
			onHead(m, Vector3.new(D * 0.7, hs.Y * 0.04, D * 0.3), CFrame.new(0, hs.Y * 0.3, -D * 0.6) * A3(-10, 0, 0), Color3.fromRGB(104, 94, 64), Enum.Material.Fabric)
		elseif kind == "band" then
			onHead(m, Vector3.new(hs.Y * 0.15, D * 1.02, D * 1.02), CFrame.new(0, hs.Y * 0.27, 0) * A3(0, 0, 90), Color3.fromRGB(236, 232, 222), Enum.Material.Fabric, Enum.PartType.Cylinder)
		elseif kind == "mask" then
			onHead(m, Vector3.new(hs.X * 1.06, hs.Y * 0.98, hs.Z * 0.22), CFrame.new(0, -hs.Y * 0.02, -hs.Z * 0.56), Color3.fromRGB(26, 26, 24), Enum.Material.SmoothPlastic)
			onHead(m, Vector3.new(hs.X * 0.55, hs.Y * 0.16, hs.Z * 0.04), CFrame.new(0, hs.Y * 0.1, -hs.Z * 0.68), Color3.fromRGB(20, 44, 32), Enum.Material.Glass)
			onHead(m, Vector3.new(hs.Y * 0.3, D * 1.04, D * 1.04), CFrame.new(0, hs.Y * 0.46, 0) * A3(0, 0, 90), Color3.fromRGB(58, 56, 50), Enum.Material.Leather, Enum.PartType.Cylinder)
		elseif kind == "officer" then
			onHead(m, Vector3.new(hs.Y * 0.36, D * 1.12, D * 1.12), CFrame.new(0, hs.Y * 0.5, 0) * A3(0, 0, 90), Color3.fromRGB(110, 100, 66), Enum.Material.Fabric, Enum.PartType.Cylinder)
			onHead(m, Vector3.new(hs.Y * 0.14, D * 1.02, D * 1.02), CFrame.new(0, hs.Y * 0.34, 0) * A3(0, 0, 90), Color3.fromRGB(170, 30, 36), Enum.Material.Fabric, Enum.PartType.Cylinder)
			onHead(m, Vector3.new(D * 0.8, hs.Y * 0.04, D * 0.36), CFrame.new(0, hs.Y * 0.28, -D * 0.6) * A3(-12, 0, 0), Color3.fromRGB(20, 18, 16), Enum.Material.Leather)
			onHead(m, Vector3.new(D * 0.14, D * 0.14, hs.Y * 0.03), CFrame.new(0, hs.Y * 0.36, -D * 0.52), Color3.fromRGB(214, 176, 70), Enum.Material.Metal)
		end
	end
	local cast = {}
	local function person(feet, look, kind, cloth, h)
		local Ac = S.actor(CFrame.lookAt(feet, Vector3.new(look.X, feet.Y, look.Z)), h or rng:NextNumber(2.42, 2.58), tmpl)
		if not Ac then return end
		strip(Ac.Model)
		cloth = cloth or Color3.fromRGB(62, 68, 82)
		for _, d in Ac.Model:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Hat" then
				if d.Name:match("Torso") or d.Name:match("Arm") or d.Name == "TunicSkirt" or d.Name == "Collar" or d.Name:match("Leg") then d.Color = cloth end
				if d.Name:match("Foot") then d.Color = Color3.fromRGB(34, 30, 26) end
			end
		end
		headgear(Ac.Model, kind)
		Ac.Ph = rng:NextNumber(0, 6.28)
		table.insert(cast, Ac)
		return Ac
	end
	local welds = {}
	local function welder(feet, torch, kneel, near)
		local Ac = person(feet, torch, "mask", Color3.fromRGB(56, 60, 70))
		if not Ac then return end
		Ac.Pose = function(t)
			local b = math.sin(t * 1.3 + Ac.Ph) * 1.5
			if kneel then
				return { Root = CFrame.new(0, -0.62, 0), RH = CFrame.Angles(0, 0, math.rad(3)), RK = CFrame.Angles(math.rad(-90), 0, 0),
					LH = CFrame.Angles(math.rad(88), 0, math.rad(-6)), LK = CFrame.Angles(math.rad(-86), 0, 0),
					Waist = CFrame.Angles(math.rad(-7 + b), 0, 0), Neck = CFrame.Angles(math.rad(-16), 0, 0),
					RS = CFrame.Angles(math.rad(62 + b), 0, math.rad(-4)), RE = CFrame.Angles(math.rad(28), 0, 0),
					LS = CFrame.Angles(math.rad(50), 0, math.rad(10)), LE = CFrame.Angles(math.rad(40), 0, 0) }
			end
			return { Waist = CFrame.Angles(math.rad(-10 + b), 0, 0), Neck = CFrame.Angles(math.rad(-6), 0, 0),
				RS = CFrame.Angles(math.rad(74 + b), 0, 0), RE = CFrame.Angles(math.rad(22), 0, 0),
				LS = CFrame.Angles(math.rad(58), 0, math.rad(8)), LE = CFrame.Angles(math.rad(34), 0, 0) }
		end
		local out = (feet + Vector3.new(0, torch.Y - feet.Y, 0) - torch).Unit
		P("TorchTip", Vector3.new(0.05, 0.05, 0.42), CFrame.lookAt(torch + out * 0.24, torch), Color3.fromRGB(46, 44, 40), Enum.Material.Metal)
		local src = P("ArcSrc", Vector3.new(0.05, 0.05, 0.05), CFrame.lookAt(torch, torch + (out + Vector3.new(0, 0.35, 0)).Unit), Color3.new(1, 1, 1))
		src.Transparency = 1; src.CastShadow = false
		local e = Instance.new("ParticleEmitter")
		e.Texture = TEX_SMOKE; e.LightEmission = 1; e.LightInfluence = 0; e.Brightness = 7
		e.Color = ColorSequence.new(Color3.fromRGB(255, 244, 210), Color3.fromRGB(255, 140, 60))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.035), NumberSequenceKeypoint.new(1, 0.01) })
		e.Squash = NumberSequence.new(4); e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Lifetime = NumberRange.new(0.25, 0.8); e.Speed = NumberRange.new(3, 9); e.SpreadAngle = Vector2.new(55, 55)
		e.EmissionDirection = Enum.NormalId.Front; e.Acceleration = Vector3.new(0, -26, 0); e.Drag = 0.8; e.Rate = 150; e.Enabled = false
		e.Parent = src
		local fl = P("ArcFloor", Vector3.new(0.4, 0.05, 0.4), CFrame.new(Vector3.new(torch.X, O.Y + 0.05, torch.Z) + out * 0.5), Color3.new(1, 1, 1))
		fl.Transparency = 1; fl.CastShadow = false
		local e2 = e:Clone(); e2.EmissionDirection = Enum.NormalId.Top; e2.SpreadAngle = Vector2.new(80, 80); e2.Speed = NumberRange.new(1, 3.5)
		e2.Lifetime = NumberRange.new(0.2, 0.6); e2.Rate = 50; e2.Acceleration = Vector3.new(0, -14, 0); e2.Parent = fl
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(176, 204, 255); l.Range = near and 13 or 10; l.Shadows = near == true; l.Brightness = 0; l.Parent = src
		local g = P("Arc", Vector3.new(0.12, 0.12, 0.12), CFrame.new(torch), Color3.fromRGB(226, 238, 255), Enum.Material.Neon, Enum.PartType.Ball)
		g.CastShadow = false
		local snd = S.sound(SFX.Weld, torch, 0, near and 0.82 or 0.9, true, near and 5 or 8)
		local W = { E = e, E2 = e2, L = l, G = g, Snd = snd, Vol = near and 0.42 or 0.22, On = true, T = rng:NextNumber(0, 1), Burn = true }
		table.insert(welds, W)
		return W
	end
	local TP1 = at(-17.1, 1.4, -6.15)
	welder(at(-17.75, 0, -5.25), TP1, true, true)
	welder(at(17.4, 0, 6.5), at(17.25, 2.05, 7.18), false, false)
	S.every(function(dt)
		for _, W in welds do
			W.T -= dt
			if W.T <= 0 then
				W.Burn = not W.Burn
				W.T = W.Burn and rng:NextNumber(1.4, 3.2) or rng:NextNumber(0.5, 1.1)
			end
			local on = W.Burn and W.On
			W.E.Enabled = on; W.E2.Enabled = on
			if on then
				W.L.Brightness = 2.5 + rng:NextNumber() * 4.5
				W.G.Transparency = rng:NextNumber() * 0.35
				local s = rng:NextNumber(0.08, 0.16); W.G.Size = Vector3.new(s, s, s)
				W.Snd.Volume = W.Vol * VOL * (0.85 + rng:NextNumber() * 0.15)
			else
				W.L.Brightness = math.max(0, W.L.Brightness - dt * 30)
				W.G.Transparency = 1
				W.Snd.Volume = 0
			end
		end
	end)
	local ham = person(at(-26, 0, -12.1), at(-26, 0, -13.2), "band", Color3.fromRGB(70, 74, 84))
	if ham then
		ham.Hit = 0
		ham.Pose = function(t)
			local c = (t * 1.25 + ham.Ph) % 1
			local a = c < 0.6 and 40 + 80 * smooth(c / 0.6) or 120 - 80 * ((c - 0.6) / 0.4) ^ 2
			if c > 0.97 and ham.Hit < t - 0.5 then
				ham.Hit = t
				S.sound(SND.Clang, at(-26, 1.1, -13.2), 0.12 * VOL, rng:NextNumber(1.25, 1.45), false, 10)
			end
			return { RS = CFrame.Angles(math.rad(a), 0, 0), RE = CFrame.Angles(math.rad(30), 0, 0), Waist = CFrame.Angles(math.rad(-12), 0, 0),
				LS = CFrame.Angles(math.rad(45), 0, math.rad(12)), LE = CFrame.Angles(math.rad(40), 0, 0), Neck = CFrame.Angles(math.rad(-14), 0, 0) }
		end
	end
	local insp = person(at(4.8, 0, -3.8), at(0.5, 0, -0.5), "officer", Color3.fromRGB(116, 104, 70), 2.56)
	local board
	if insp then
		board = P("Clipboard", Vector3.new(0.34, 0.45, 0.03), CFrame.new(), Color3.fromRGB(150, 120, 80), Enum.Material.Wood)
		insp.Pose = function(t)
			return { RS = CFrame.Angles(math.rad(42), 0, math.rad(-12)), RE = CFrame.Angles(math.rad(62), 0, 0), LS = CFrame.Angles(math.rad(6), 0, 0),
				Neck = CFrame.Angles(math.rad(insp.LookUp or -6), math.rad(math.sin(t * 0.4) * 4), 0) }
		end
	end
	local fore = person(at(7.4, 0, -2.6), at(1, 0, -0.4), "cap", Color3.fromRGB(78, 80, 88))
	if fore then fore.Pose = function(t) return { LS = CFrame.Angles(math.rad(8), 0, math.rad(8)), Neck = CFrame.Angles(math.rad(fore.LookUp or 0), 0, 0), Waist = CFrame.Angles(0, math.rad(math.sin(t * 0.3) * 3), 0) } end end
	local pullers = {}
	for i, u in { -3.4, 0.1, 3.5 } do
		local best, bi = math.huge, 1
		for k, st in tarp.Strips do if math.abs(st.U - u) < best then best, bi = math.abs(st.U - u), k end end
		local st = tarp.Strips[bi]
		if st then
			local Ac = person(at(0, 0, -4), at(0, 0, 0), i == 2 and "band" or "cap", i == 2 and Color3.fromRGB(70, 74, 84) or nil)
			if Ac then
				Ac.Strip = st; Ac.Phase = "wait"; Ac.G = 0; Ac.Walk = 0
				Ac.Pose = function(t)
					local g = Ac.G
					if Ac.Phase == "pull" then
						local ph = Ac.Walk * 4.2
						return { Waist = CFrame.Angles(math.rad(16), 0, 0), Root = CFrame.new(0, -0.1, 0),
							RS = CFrame.Angles(math.rad(64), 0, math.rad(-6)), LS = CFrame.Angles(math.rad(64), 0, math.rad(6)),
							RE = CFrame.Angles(math.rad(18), 0, 0), LE = CFrame.Angles(math.rad(18), 0, 0),
							RH = CFrame.Angles(math.rad(26 * math.sin(ph) + 10), 0, 0), LH = CFrame.Angles(math.rad(-26 * math.sin(ph) + 10), 0, 0),
							RK = CFrame.Angles(math.rad(-22 * math.max(0, math.sin(ph + 1.2)) - 8), 0, 0), LK = CFrame.Angles(math.rad(-22 * math.max(0, -math.sin(ph + 1.2)) - 8), 0, 0),
							Neck = CFrame.Angles(math.rad(-6), 0, 0) }
					elseif Ac.Phase == "done" then
						return { Neck = CFrame.Angles(math.rad(14), 0, 0), RS = CFrame.Angles(math.rad(6), 0, 0), LS = CFrame.Angles(math.rad(6), 0, 0),
							Waist = CFrame.Angles(math.rad(4), math.rad(math.sin(t * 0.5 + Ac.Ph) * 4), 0) }
					end
					return { Waist = CFrame.Angles(math.rad(-40 * g), 0, 0), Root = CFrame.new(0, -0.22 * g, 0),
						RS = CFrame.Angles(math.rad(48 * g), 0, 0), LS = CFrame.Angles(math.rad(48 * g), 0, 0),
						RH = CFrame.Angles(math.rad(30 * g), 0, 0), LH = CFrame.Angles(math.rad(30 * g), 0, 0),
						RK = CFrame.Angles(math.rad(-40 * g), 0, 0), LK = CFrame.Angles(math.rad(-40 * g), 0, 0) }
				end
				table.insert(pullers, Ac)
			end
		end
	end
	for _, st in tarp.Strips do
		local near = math.huge
		for _, Ac in pullers do near = math.min(near, math.abs(Ac.Strip.U - st.U)) end
		st.Hold = math.max(0.3, 1 - 0.7 * math.min(1, near / 3.0))
	end
	local function placePullers()
		for _, Ac in pullers do
			local st = Ac.Strip
			local e = onStrip(st, st.Shift + st.Lc)
			local feet = TF:PointToWorldSpace(Vector3.new(e.X - 0.62, -DECK, st.U))
			feet = Vector3.new(feet.X, O.Y, feet.Z)
			local face = TF.RightVector
			Ac.place(CFrame.lookAt(feet, feet + Vector3.new(face.X, 0, face.Z)))
		end
	end
	placePullers()
	S.every(function()
		local t = os.clock()
		for _, Ac in cast do
			if Ac.Pose then Ac.pose(Ac.Pose(t)) end
		end
		if board and insp and insp.Model:FindFirstChild("RightHand") then
			board.CFrame = insp.Model.RightHand.CFrame * CFrame.new(0.12, -0.05, -0.15) * A3(-60, 0, 0)
		end
	end)

	-- ================================== LIGHT AND AIR ==================================
	local function shaft(x)
		local wc = at(x, winC, HZ - 0.3)
		local L = (winC + 1) / math.sin(elev)
		local hold = P("BeamHold", Vector3.new(0.2, 0.2, 0.2), CFrame.new(wc), Color3.new(1, 1, 1)); hold.Transparency = 1; hold.CastShadow = false
		local a0 = Instance.new("Attachment"); a0.Parent = hold; a0.WorldPosition = wc
		local a1 = Instance.new("Attachment"); a1.Parent = hold; a1.WorldPosition = wc + beamDir * L
		for _, w in { { 5.6, 7.4, 0.8 }, { 3.2, 4.4, 0.72 } } do
			local b = Instance.new("Beam"); b.Attachment0 = a0; b.Attachment1 = a1; b.Width0 = w[1]; b.Width1 = w[2]; b.FaceCamera = true
			b.Texture = TEX_SMOKE; b.TextureMode = Enum.TextureMode.Stretch; b.TextureLength = 1; b.Segments = 2
			b.LightEmission = 1; b.LightInfluence = 0; b.Color = ColorSequence.new(Color3.fromRGB(255, 228, 186))
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, w[3]), NumberSequenceKeypoint.new(0.55, (w[3] + 1) / 2), NumberSequenceKeypoint.new(1, 1) })
			b.Parent = hold
		end
		local c = wc + beamDir * L / 2
		local up = H.YVector - beamDir * H.YVector:Dot(beamDir)
		local box = P("BeamDust", Vector3.new(6, (wy1 - wy0) * math.cos(elev) * 0.8, L * 0.9), CFrame.lookAt(c, c + beamDir, up), Color3.new(1, 1, 1))
		box.Transparency = 1; box.CastShadow = false
		local e = Instance.new("ParticleEmitter")
		e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Texture = TEX_SPARK; e.LightEmission = 0.8; e.LightInfluence = 0.2
		e.Color = ColorSequence.new(Color3.fromRGB(255, 236, 200)); e.Size = NumberSequence.new(0.045)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.5), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(6, 10); e.Speed = NumberRange.new(0.03, 0.1); e.SpreadAngle = Vector2.new(180, 180)
		e.Rate = 22; e.Acceleration = Vector3.new(0, -0.015, 0); e.RotSpeed = NumberRange.new(-20, 20); e.Parent = box
		e:Emit(120)
	end
	for _, x in { -28, -20, -4, 4, 12, 28 } do shaft(x) end
	do
		local hzp = P("Haze", Vector3.new(HX * 2 - 6, 5, HZ * 2 - 6), cf(0, 4, 0), Color3.new(1, 1, 1))
		hzp.Transparency = 1; hzp.CastShadow = false
		local e = Instance.new("ParticleEmitter")
		e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(170, 176, 186)); e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 9) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.94), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(14, 20); e.Speed = NumberRange.new(0.05, 0.2); e.Rate = 3; e.RotSpeed = NumberRange.new(-4, 4); e.Parent = hzp
		e:Emit(36)
	end
	local birds = {}
	for k = 1, 5 do
		local p0 = at(rng:NextNumber(-1, 7), HH + 0.33, rng:NextNumber(-5, 5))
		local body = P("Pigeon", Vector3.new(0.2, 0.2, 0.42), CFrame.new(p0), Color3.fromRGB(112, 114, 122), Enum.Material.SmoothPlastic)
		local hd = P("PigeonHead", Vector3.new(0.14, 0.14, 0.14), CFrame.new(), Color3.fromRGB(80, 90, 96), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		local wl = P("Wing", Vector3.new(0.34, 0.03, 0.26), CFrame.new(), Color3.fromRGB(100, 102, 110))
		local wr = P("Wing", Vector3.new(0.34, 0.03, 0.26), CFrame.new(), Color3.fromRGB(100, 102, 110))
		local yaw = rng:NextNumber(0, 360)
		table.insert(birds, { Body = body, Head = hd, WL = wl, WR = wr, P0 = p0, Yaw = yaw, T = -1, Delay = rng:NextNumber(0, 0.7),
			Out = at(rng:NextNumber(1, 7), HH + 13, HZ * 0.5 + rng:NextNumber(4, 10)) })
	end
	local exitP = at(4, HH + 6.2, 3.2)
	local birdsGo = false
	local function bez(B, k) return (1 - k) ^ 2 * B.P0 + 2 * (1 - k) * k * exitP + k * k * B.Out end
	S.every(function(dt)
		for _, B in birds do
			local c
			if birdsGo then
				B.T += dt
				local k = math.clamp((B.T - B.Delay) / 2.6, 0, 1)
				local p, q = bez(B, k), bez(B, math.min(1, k + 0.02))
				c = (q - p).Magnitude > 1e-3 and CFrame.lookAt(p, q) or CFrame.new(p)
				local f = k > 0 and math.sin(os.clock() * 70) * 60 or 0
				B.WL.CFrame = c * CFrame.new(-0.1, 0.05, 0) * CFrame.Angles(0, 0, math.rad(f)) * CFrame.new(-0.17, 0, 0)
				B.WR.CFrame = c * CFrame.new(0.1, 0.05, 0) * CFrame.Angles(0, 0, math.rad(-f)) * CFrame.new(0.17, 0, 0)
			else
				c = CFrame.new(B.P0) * CFrame.Angles(0, math.rad(B.Yaw + math.sin(os.clock() * 0.8 + B.Yaw) * 20), 0)
				B.WL.CFrame = c * CFrame.new(-0.1, 0.03, 0.02) * CFrame.Angles(0, 0, math.rad(-80))
				B.WR.CFrame = c * CFrame.new(0.1, 0.03, 0.02) * CFrame.Angles(0, 0, math.rad(80))
			end
			B.Body.CFrame = c
			B.Head.CFrame = c * CFrame.new(0, 0.1, -0.22)
		end
	end)
	local roofDust
	do
		local d = P("RoofDust", Vector3.new(6, 0.2, 5), cf(0, HH - 0.3, 0), Color3.new(1, 1, 1)); d.Transparency = 1; d.CastShadow = false
		local e1 = Instance.new("ParticleEmitter")
		e1.Shape = Enum.ParticleEmitterShape.Box; e1.Texture = TEX_SPARK; e1.LightInfluence = 0.6; e1.LightEmission = 0.4
		e1.Color = ColorSequence.new(Color3.fromRGB(230, 220, 200)); e1.Size = NumberSequence.new(0.06)
		e1.Lifetime = NumberRange.new(5, 8); e1.Speed = NumberRange.new(0, 0.2); e1.Acceleration = Vector3.new(0, -2.2, 0)
		e1.Drag = 0.6; e1.Rate = 0; e1.EmissionDirection = Enum.NormalId.Bottom; e1.Parent = d
		local e2 = Instance.new("ParticleEmitter")
		e2.Shape = Enum.ParticleEmitterShape.Box; e2.Texture = TEX_SMOKE; e2.LightInfluence = 1; e2.Color = ColorSequence.new(Color3.fromRGB(190, 182, 166))
		e2.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.4) })
		e2.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(1, 1) })
		e2.Lifetime = NumberRange.new(4, 6); e2.Speed = NumberRange.new(0, 0.3); e2.Acceleration = Vector3.new(0, -0.6, 0); e2.Rate = 0; e2.EmissionDirection = Enum.NormalId.Bottom; e2.Parent = d
		roofDust = { e1, e2 }
	end
	local tarpDust
	do
		local d = P("TarpDust", Vector3.new(0.2, 0.2, 9.5), TF * CFrame.new(-2.2, 0.4, 0), Color3.new(1, 1, 1)); d.Transparency = 1; d.CastShadow = false
		tarpDust = Instance.new("ParticleEmitter")
		tarpDust.Shape = Enum.ParticleEmitterShape.Box; tarpDust.Texture = TEX_SMOKE; tarpDust.LightInfluence = 1
		tarpDust.Color = ColorSequence.new(Color3.fromRGB(176, 166, 144))
		tarpDust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 3.4) })
		tarpDust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.78), NumberSequenceKeypoint.new(1, 1) })
		tarpDust.Lifetime = NumberRange.new(2.5, 4.5); tarpDust.Speed = NumberRange.new(0.4, 1.4); tarpDust.SpreadAngle = Vector2.new(70, 70)
		tarpDust.Acceleration = Vector3.new(0, 0.12, 0); tarpDust.Drag = 1.2; tarpDust.RotSpeed = NumberRange.new(-30, 30); tarpDust.Rate = 0
		tarpDust.EmissionDirection = Enum.NormalId.Left; tarpDust.Parent = d
	end

	S.sound(SFX.Hum, at(0, 6, 0), 0.16 * VOL, 0.8, true, 60)
	S.sound(SND.Wind, at(-HX, 5, 0), 0.08 * VOL, 0.7, true, 40)
	do
		local nextC = 1.5
		S.every(function(dt)
			nextC -= dt
			if nextC <= 0 then
				nextC = rng:NextNumber(2.5, 5.5)
				S.sound(SND.Clang, at(rng:NextNumber(-36, 36), 1, rng:NextNumber(-13, 13)), rng:NextNumber(0.05, 0.1) * VOL, rng:NextNumber(0.55, 0.8), false, 40)
			end
		end)
	end

	-- ================================== THE FILM ==================================
	local function look(p, q) return CFrame.lookAt(p, q) end
	-- 1. the arc
	S.fov(38)
	S.focus(1.9, 0.7)
	local tw = TP1:Lerp(at(-17.6, 1.9, -5.4), 0.4)
	S.camCF = look(at(-15.25, 1.05, -5.75), tw)
	S.unblack(1.4)
	K.card({ "SAGAMI ARMY ARSENAL", "Kanagawa, 1945" }, 4)
	crane({ at(-15.25, 1.05, -5.75), at(-15.1, 1.18, -5.5) }, { tw, tw + Vector3.new(0, 0.05, 0) }, 5.6, function(k) return k end)
	-- 2. down the hall
	S.fov(44)
	cr8.target = -2.5
	S.sound(SFX.Chain, at(CX, 9, -6), 0.32 * VOL, 0.75, false, 30)
	local tgt = TCF.Position + H.YVector * 1.6
	SCN.delay(2.6, function() S.focus(12, 7) end)
	S.focus(5, 4)
	crane({ at(-27, 2.4, -11.6), at(-19, 2.2, -11.4), at(-11, 2.6, -10.6) }, { at(-12, 2.0, -6), tgt + H.XVector * -4, tgt }, 7.8)
	-- 3. the canvas comes off
	S.fov(42)
	S.focus(10, 6)
	local p3a, p3b = at(11.6, 2.5, 6.6), at(10.3, 2.2, 5.8)
	local tg3 = TCF.Position + H.YVector * 1.4 + H.ZVector * 0.9 + H.XVector * -0.6
	S.camCF = look(p3a, tg3)
	local t0 = 0
	while t0 < 1.3 do
		t0 += RunService.RenderStepped:Wait() * S.speed()
		for _, Ac in pullers do Ac.G = smooth(math.min(1, t0 / 1.1)) end
		tarp.Lift = smooth(math.clamp((t0 - 0.6) / 0.7, 0, 1))
		drawTarp(t0)
		S.camCF = breath(look(p3a, tg3))
	end
	for _, Ac in pullers do Ac.Phase = "pull" end
	S.sound(SFX.Cloth, TCF.Position, 0.9 * VOL, 0.55, false, 25)
	SCN.delay(1.6, function() S.sound(SFX.Cloth, TCF.Position, 0.8 * VOL, 0.48, false, 25) end)
	SCN.delay(2.9, function() S.sound(SND.Whoosh, TCF.Position, 0.35 * VOL, 0.5, false, 25) end)
	local PULL = 4.6
	local tp, dusted = 0, false
	while tp < PULL + 1.0 do
		local dt = RunService.RenderStepped:Wait() * S.speed()
		tp += dt
		for _, st in tarp.Strips do
			local near = math.huge
			for _, Ac in pullers do near = math.min(near, math.abs(Ac.Strip.U - st.U)) end
			local k = math.clamp((tp - 0.18 * (math.abs(st.U) / 5.7) ^ 2) / PULL, 0, 1)
			local e = k < 0.15 and 0.5 * (k / 0.15) ^ 2 * 0.15 or (0.075 + (k - 0.15) * 1.0)
			e = math.min(1, e / 0.925)
			local old = st.Shift
			st.Shift = st.End * smooth(e)
			st.Moving = st.Shift - old > 1e-4
		end
		drawTarp(tp)
		for _, Ac in pullers do Ac.Walk += math.max(0, dt) end
		placePullers()
		local k = math.clamp(tp / PULL, 0, 1)
		if k > 0.45 and not dusted then dusted = true; tarpDust:Emit(46) end
		if k > 0.85 and dusted ~= 2 then dusted = 2; tarpDust:Emit(30) end
		S.camCF = breath(look(p3a:Lerp(p3b, smooth(math.min(1, tp / (PULL + 1.0)))), tg3))
	end
	for _, Ac in pullers do Ac.Phase = "done" end
	if insp then insp.LookUp = 10 end
	if fore then fore.LookUp = 8 end
	local hold = 0
	while hold < 1.6 do
		hold += RunService.RenderStepped:Wait() * S.speed()
		if tarp.Lift > 0 then tarp.Lift = math.max(0, 1 - hold / 0.45); drawTarp(hold) end
		S.camCF = breath(look(p3b, tg3))
	end
	-- 4. along the gun
	local barrel
	do
		local tur = T and T.Model:FindFirstChild("Turret")
		local gun = tur and tur:FindFirstChild("Gun")
		barrel = gun and gun:FindFirstChild("Barrel")
		if not barrel and gun then
			for _, p in gun:GetDescendants() do if p:IsA("BasePart") and (not barrel or p.Size.Z > barrel.Size.Z) then barrel = p end end
		end
	end
	if barrel then
		local bc, L = barrel.CFrame, barrel.Size.Z
		local tA, tB = bc.Position + bc.LookVector * L / 2, bc.Position - bc.LookVector * L / 2
		local ring = TCF.Position
		local tip, root = tA, tB
		if (tB - ring).Magnitude > (tA - ring).Magnitude then tip, root = tB, tA end
		local ax = (tip - root).Unit
		local side = ax:Cross(Vector3.yAxis).Unit
		if side:Dot(H.ZVector) < 0 then side = -side end
		S.fov(34)
		S.focus(1.0, 0.45)
		local ps = { tip + ax * 1.1 + side * 0.55 + Vector3.yAxis * 0.32, tip + ax * 0.1 + side * 0.65 + Vector3.yAxis * 0.3, root + ax * 2.6 + side * 1.35 + Vector3.yAxis * 0.6, root + ax * 2.9 + side * 2.5 + Vector3.yAxis * 1.25 }
		local ts = { tip, tip - ax * 0.8, root + ax * 1.0, root + ax * 0.4 + Vector3.yAxis * 0.1 }
		SCN.spawn(function()
			local t = 0
			while t < 6.4 do t += RunService.RenderStepped:Wait() * S.speed(); S.focus(0.8 + 0.5 * smooth(math.min(1, t / 6.4)), 0.45) end
		end)
		crane(ps, ts, 6.4)
	end
	-- 5. the turret wakes
	S.fov(46)
	S.focus(7, 5)
	local c5a, c5b = at(7.6, 1.6, 6.6), at(7.1, 3.15, 6.1)
	local tg5 = TCF.Position + H.YVector * 2.4
	S.camCF = look(c5a, tg5)
	local w0 = 0
	while w0 < 0.9 do w0 += RunService.RenderStepped:Wait() * S.speed(); S.camCF = breath(look(c5a, tg5)) end
	local gear = S.sound(SND.Gear, tg5, 0, 0.78, true, 25) -- silent: the turret was turned by hand
	birdsGo = true
	SCN.delay(0.4, function() S.sound(SFX.Wings, at(3, HH, 0), 0.5 * VOL, 1, false, 30) end)
	roofDust[1]:Emit(60); roofDust[2]:Emit(8); roofDust[1].Rate = 18; roofDust[2].Rate = 2
	local yaw0 = T and T.Turret and T.Turret.Yaw or 0
	local pit0 = T and T.Turret and T.Turret.Pitch or 0
	local yaw1, pit1 = yaw0, pit0
	if T and T.Turret then
		yaw1 = T.aimYaw(T.Turret, c5b)
		yaw1 = yaw0 + ((yaw1 - yaw0 + math.pi) % (2 * math.pi) - math.pi)
	end
	local TRAV = 3.4
	local tt, clanged = 0, false
	while tt < 5.4 do
		tt += RunService.RenderStepped:Wait() * S.speed()
		local k = math.clamp((tt - 0.2) / TRAV, 0, 1)
		if T and T.Turret then
			T.Turret.Yaw = yaw0 + (yaw1 - yaw0) * smooth(k)
			T.Turret.Pitch = pit0 + (pit1 - pit0) * smooth(math.clamp((k - 0.45) / 0.55, 0, 1))
			T.place()
		end
		gear.PlaybackSpeed = 0.68 + 0.22 * math.sin(math.pi * k)
		if k >= 1 and not clanged then
			clanged = true
			gear.Volume = 0
			S.sound(SND.Clang, tg5, 0.32 * VOL, 0.9, false, 20)
			if T then T.Shake = 0.1 end
		end
		S.camCF = breath(look(c5a:Lerp(c5b, smooth(math.min(1, tt / 4.6))), tg5:Lerp(tg5 + H.YVector * 0.5, smooth(math.min(1, tt / 4.6)))))
	end
	gear.Volume = 0
	roofDust[1].Rate = 0; roofDust[2].Rate = 0
	-- 6. the hall
	S.fov(50)
	S.focus(30, 26)
	if T and T.Turret then
		local yawA = T.Turret.Yaw
		local pitA = T.Turret.Pitch
		local yawB = T.aimYaw(T.Turret, at(40, 3, 1))
		SCN.spawn(function()
			local t = 0
			while t < 6 do
				t += RunService.RenderStepped:Wait() * S.speed()
				local k = smooth(math.clamp((t - 2.2) / 3.4, 0, 1))
				T.Turret.Yaw = yawA + (yawB - yawA) * k
				T.Turret.Pitch = pitA * (1 - k)
				T.place()
			end
		end)
	end
	crane({ at(31, 6.4, 6.5), at(16, 4.0, 3.0) }, { at(0, 2.6, 0.6), at(0, 2.3, 0.3) }, 9.4)
	S.black(1.4)
	K.silence()
	S.wait(0.6)
end

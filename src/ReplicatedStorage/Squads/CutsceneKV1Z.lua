local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	KV-1 (ZiS-5) - Leningrad, winter 1942. The siege. A bombed-out tram depot: roof girders open to the snowing sky,
	burnt-out trams on their rails, a frozen street beyond. The KV rolls in between the wrecks. A German anti-tank
	gun fires from the far end - the round smacks into the turret and goes spinning off - not a scratch. The turret
	turns, the ZiS-5 answers, and it rolls on out into the white street.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1942)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 12.5, Brightness = 1.0, Ambient = Color3.fromRGB(132, 136, 146), OutdoorAmbient = Color3.fromRGB(150, 156, 168),
		FogColor = Color3.fromRGB(150, 156, 166), FogStart = 30, FogEnd = 420, ExposureCompensation = -0.2, GeographicLatitude = 60,
		Atmosphere = { Density = 0.36, Color = Color3.fromRGB(160, 166, 176), Decay = Color3.fromRGB(110, 116, 126), Haze = 1.2, Glare = 0, Offset = 0.05 } })
	S.grade({ Contrast = 0.2, Saturation = -0.5, Tint = Color3.fromRGB(228, 236, 255) })
	S.overcast(Color3.fromRGB(132, 136, 146), 140)
	local SNOW = Color3.fromRGB(228, 232, 240)
	K.ground(SNOW, Enum.Material.Snow)
	S.groundAt = function() return O.Y end
	K.snowfall(300, 0.14)
	-- THE WIND off the frozen Neva, howling through the open roof and the empty window gaps: a low moan and a
	-- thinner whistle over it, gusting up and dying away - always round the camera, wherever the shot is
	local windLo = S.sound(SND.Wind, O, 0.9, 0.78, true, 400)
	local windHi = S.sound(SND.Wind, O, 0.4, 1.3, true, 400)
	local wt = 0
	S.every(function(dt)
		wt += dt
		local cp = (S.camCF and S.camCF.Position) or O
		for _, w in { windLo, windHi } do if w.Parent then w.Parent.CFrame = CFrame.new(cp + Vector3.new(0, 4, 0)) end end
		local gust = math.clamp(0.5 + math.noise(wt * 0.33, 1.7) * 1.4, 0.15, 1)
		windLo.Volume = (0.55 + 0.6 * gust) * S.vol
		windHi.Volume = 0.5 * gust * gust * S.vol
		windHi.PlaybackSpeed = (1.15 + 0.25 * gust) * (0.35 + 0.65 * (S.timeScale or 1))
	end)
	-- the bomb-damaged roof groans and ticks in the cold; now and then a loose sheet bangs
	local nextCreak = 2
	S.every(function(dt)
		nextCreak -= dt
		if nextCreak > 0 then return end
		nextCreak = rng:NextNumber(3, 6.5)
		local at = O + Vector3.new(rng:NextNumber(-14, 14), 15, rng:NextNumber(-80, -5))
		S.sound(SND.HeavyHit, at, 0.35, rng:NextNumber(0.35, 0.5), false, 60)
		if rng:NextNumber() < 0.4 then S.sound(SND.Clang, at, 0.25, rng:NextNumber(0.4, 0.55), false, 60) end
	end)

	-- THE DEPOT: a long shed along -Z, brick side walls with tall arched window gaps, steel roof trusses with the
	-- roof glazing blown out, snow drifted in over the floor and the rails
	local L, W, H = 90, 34, 14
	local BRICK = Color3.fromRGB(122, 74, 58)
	local STEEL = Color3.fromRGB(60, 62, 66)
	S.P("Floor", Vector3.new(W, 0.1, L), CFrame.new(O + Vector3.new(0, 0.05, -L / 2)), Color3.fromRGB(160, 162, 168), Enum.Material.Concrete)
	for _, sx in { -1, 1 } do
		local x = sx * W / 2
		for k = 0, 8 do
			local z = -5 - k * 10
			local pierH = H * (k % 3 == 1 and rng:NextNumber(0.5, 0.75) or 1)
			S.P("Pier", Vector3.new(1.6, pierH, 2.2), CFrame.new(O + Vector3.new(x, pierH / 2, z)), BRICK:Lerp(Color3.fromRGB(80, 56, 48), rng:NextNumber(0, 0.3)), Enum.Material.Brick)
			-- the wall between the piers: a low brick dado, and above it a big window gap (some still with frames)
			S.P("Dado", Vector3.new(1, 3, 7.8), CFrame.new(O + Vector3.new(x, 1.5, z - 5)), BRICK, Enum.Material.Brick)
			if rng:NextNumber() < 0.6 then
				for f = 0, 3 do S.P("Mullion", Vector3.new(0.2, H - 4, 0.2), CFrame.new(O + Vector3.new(x, 3 + (H - 4) / 2, z - 2 - f * 2)), STEEL, Enum.Material.Metal) end
				S.P("Transom", Vector3.new(0.2, 0.2, 7.8), CFrame.new(O + Vector3.new(x, H * 0.6, z - 5)), STEEL, Enum.Material.Metal)
			end
			S.P("Lintel", Vector3.new(1.2, 1.4, 8), CFrame.new(O + Vector3.new(x, H - 0.7, z - 5)), BRICK, Enum.Material.Brick).Transparency = (k % 3 == 1) and 1 or 0
		end
		-- snow drifted against the walls inside
		K.wedge(Vector3.new(L, 1.4, 4), CFrame.new(O + Vector3.new(x - sx * 2.6, 0.7, -L / 2)) * A3(0, sx * 90, 0) * CFrame.Angles(0, math.pi / 2 * 0, 0), SNOW, Enum.Material.Snow).CFrame =
			CFrame.lookAt(O + Vector3.new(x - sx * 2.6, 0.7, -L / 2), O + Vector3.new(x - sx * 2.6, 0.7, -L / 2) + Vector3.new(-sx, 0, 0))
	end
	-- roof trusses spanning the shed, purlins along it, a few panes of glazing left hanging
	for k = 0, 9 do
		local z = -k * 10
		if k ~= 4 and k ~= 7 then
			S.P("Chord", Vector3.new(W, 0.5, 0.5), CFrame.new(O + Vector3.new(0, H, z)), STEEL, Enum.Material.Metal)
			for _, sx in { -1, 1 } do
				S.P("Rafter", Vector3.new(W / 2 + 1, 0.5, 0.5), CFrame.new(O + Vector3.new(sx * W / 4, H + 3, z)) * A3(0, 0, -sx * 19), STEEL, Enum.Material.Metal)
				for d = 1, 3 do S.P("Web", Vector3.new(0.25, 3.2 * d / 3, 0.25), CFrame.new(O + Vector3.new(sx * d * W / 8, H + 1.6 * d / 3, z)), STEEL, Enum.Material.Metal) end
			end
		else
			-- a broken truss hanging down where a bomb came through
			S.P("Chord", Vector3.new(W * 0.5, 0.5, 0.5), CFrame.new(O + Vector3.new(-W / 4, H - 3, z)) * A3(0, 0, -20), STEEL, Enum.Material.Metal)
		end
	end
	for _, x in { -12, -6, 0, 6, 12 } do S.P("Purlin", Vector3.new(0.3, 0.3, L), CFrame.new(O + Vector3.new(x, H + 3 - math.abs(x) * 0.34, -L / 2)), STEEL, Enum.Material.Metal) end
	for _ = 1, 8 do S.P("Pane", Vector3.new(2.4, 0.08, 3), CFrame.new(O + Vector3.new(rng:NextNumber(-14, 14), H + 2.4, rng:NextNumber(-85, -5))) * A3(rng:NextNumber(-20, 20), 0, rng:NextNumber(-30, 30)), Color3.fromRGB(150, 160, 170), Enum.Material.Glass).Transparency = 0.5 end
	-- the far end: the doorway out to the street, a gap blown in the wall
	-- rails: four tracks down the shed, and the trams that were caught in the bombing
	-- (proper track: a rail head on a thin web, on timber sleepers half-buried in the drifted snow)
	for _, x in { -11, -4, 4, 11 } do
		for _, d in { -0.75, 0.75 } do
			S.P("Rail", Vector3.new(0.16, 0.1, L + 60), CFrame.new(O + Vector3.new(x + d, 0.27, -L / 2 + 20)), Color3.fromRGB(96, 92, 88), Enum.Material.Metal)
			S.P("RailWeb", Vector3.new(0.06, 0.12, L + 60), CFrame.new(O + Vector3.new(x + d, 0.16, -L / 2 + 20)), Color3.fromRGB(58, 50, 44), Enum.Material.CorrodedMetal)
		end
		for z = 28, -L - 38, -1.7 do
			local sl = S.P("Sleeper", Vector3.new(2.5, 0.08, 0.5), CFrame.new(O + Vector3.new(x + rng:NextNumber(-0.06, 0.06), 0.11, z)) * A3(0, rng:NextNumber(-2, 2), 0), Color3.fromRGB(64, 54, 46):Lerp(Color3.fromRGB(40, 36, 32), rng:NextNumber()), Enum.Material.Wood)
			sl.CastShadow = false
		end
	end
	-- a Leningrad LM-33 tram: red lower panels and cream window band, a clerestory roof, rounded ends with a
	-- three-pane cab front, open platforms with grab poles, a two-axle truck under each end, the trolley pole
	-- (the burnt ones gutted: soot-black and rust, windows empty, the roof sagging, still smoking)
	local function tram(x, z, yaw, burnt)
		local cf = CFrame.new(O + Vector3.new(x, 0, z)) * A3(0, yaw, 0)
		local RED = burnt and Color3.fromRGB(58, 44, 38) or Color3.fromRGB(150, 52, 42)
		local CREAM = burnt and Color3.fromRGB(46, 40, 36) or Color3.fromRGB(206, 190, 150)
		local DARK = Color3.fromRGB(30, 28, 26)
		local mat = burnt and Enum.Material.CorrodedMetal or Enum.Material.SmoothPlastic
		local BL, BW2 = 10, 2.5
		-- the body: lower panels, window band (pillars between open panes), letterboard, roof and clerestory
		S.P("TramSkirt", Vector3.new(BW2, 1.7, BL), cf * CFrame.new(0, 1.85, 0), RED, mat)
		S.P("TramRub", Vector3.new(BW2 + 0.08, 0.14, BL), cf * CFrame.new(0, 2.25, 0), DARK, Enum.Material.Metal)
		for k = 0, 6 do
			local pz = -BL / 2 + 0.2 + k * (BL - 0.4) / 6
			S.P("TramPillar", Vector3.new(BW2, 1.4, 0.22), cf * CFrame.new(0, 3.4, pz), CREAM, mat)
		end
		for k = 0, 5 do
			local pz = -BL / 2 + 0.2 + (k + 0.5) * (BL - 0.4) / 6
			local pane = S.P("TramPane", Vector3.new(BW2 - 0.12, 1.3, (BL - 0.4) / 6 - 0.22), cf * CFrame.new(0, 3.42, pz), burnt and DARK or Color3.fromRGB(70, 80, 90), burnt and Enum.Material.Slate or Enum.Material.Glass)
			if not burnt then pane.Transparency = 0.35 end
		end
		S.P("TramSill", Vector3.new(BW2 + 0.06, 0.12, BL), cf * CFrame.new(0, 2.72, 0), CREAM:Lerp(DARK, 0.3), mat)
		S.P("TramLetter", Vector3.new(BW2 + 0.02, 0.55, BL), cf * CFrame.new(0, 4.38, 0), CREAM, mat)
		S.P("TramRoof", Vector3.new(BW2 + 0.2, 0.18, BL + 0.6), cf * CFrame.new(0, 4.72, 0) * (burnt and A3(0, 0, 0) or CFrame.new()), Color3.fromRGB(70, 66, 62), Enum.Material.Metal)
		S.P("TramClere", Vector3.new(1.2, 0.4, BL - 2), cf * CFrame.new(0, 5.0, 0), Color3.fromRGB(64, 60, 56), Enum.Material.Metal)
		S.P("TramSnow", Vector3.new(1.1, 0.16, BL - 2.2), cf * CFrame.new(0, 5.28, 0), SNOW, Enum.Material.Snow).CastShadow = false
		for _, sz in { -1, 1 } do
			S.P("TramSnow", Vector3.new(0.6, 0.14, BL), cf * CFrame.new(sz * 0.95, 4.86, 0), SNOW, Enum.Material.Snow).CastShadow = false
			-- the ends: a cab with three front panes, a headlamp, a buffer and a platform step
			local e = cf * CFrame.new(0, 0, sz * (BL / 2 + 0.9))
			S.P("TramCab", Vector3.new(BW2 - 0.3, 1.7, 1.8), e * CFrame.new(0, 1.85, 0), RED, mat)
			for q = -1, 1 do S.P("TramFront", Vector3.new(0.7, 1.2, 0.08), e * CFrame.new(q * 0.74, 3.4, sz * 0.86), burnt and DARK or Color3.fromRGB(70, 80, 90), burnt and Enum.Material.Slate or Enum.Material.Glass).Transparency = burnt and 0 or 0.35 end
			for q = -1, 1, 2 do S.P("TramFrontPost", Vector3.new(0.14, 1.4, 0.14), e * CFrame.new(q * 1.12, 3.4, sz * 0.8), CREAM, mat) end
			S.P("TramFrontPost", Vector3.new(0.14, 1.4, 0.14), e * CFrame.new(-0.37, 3.4, sz * 0.88), CREAM, mat)
			S.P("TramFrontPost", Vector3.new(0.14, 1.4, 0.14), e * CFrame.new(0.37, 3.4, sz * 0.88), CREAM, mat)
			S.P("TramCabRoof", Vector3.new(BW2 - 0.1, 0.18, 1.9), e * CFrame.new(0, 4.7, 0), Color3.fromRGB(70, 66, 62), Enum.Material.Metal)
			S.P("TramCabLetter", Vector3.new(BW2 - 0.3, 0.5, 1.8), e * CFrame.new(0, 4.38, 0), CREAM, mat)
			local lamp = S.P("TramLamp", Vector3.new(0.1, 0.36, 0.36), e * CFrame.new(0, 2.3, sz * 0.92) * A3(0, 90, 0), burnt and DARK or Color3.fromRGB(200, 196, 180), Enum.Material.Glass, Enum.PartType.Cylinder)
			S.P("TramBuffer", Vector3.new(1.6, 0.3, 0.3), e * CFrame.new(0, 0.85, sz * 1.0), DARK, Enum.Material.Metal)
			S.P("TramFender", Vector3.new(2.0, 0.12, 0.5), e * CFrame.new(0, 0.42, sz * 1.0) * A3(sz * 18, 0, 0), DARK, Enum.Material.Metal)
			-- the running gear: a truck frame, two axles, spoked wheels on the rails
			local tz = sz * (BL / 2 - 2.2)
			S.P("TruckFrame", Vector3.new(1.2, 0.4, 3.0), cf * CFrame.new(0, 0.95, tz), DARK, Enum.Material.Metal)
			for _, ax in { -0.8, 0.8 } do for _, wx in { -0.75, 0.75 } do
				S.P("Wheel", Vector3.new(0.16, 1.1, 1.1), cf * CFrame.new(wx, 0.87, tz + ax), Color3.fromRGB(44, 40, 38), Enum.Material.Metal, Enum.PartType.Cylinder)
			end end
		end
		-- trolley pole, laid back, with its base on the roof
		S.P("PoleBase", Vector3.new(0.6, 0.3, 0.8), cf * CFrame.new(0, 5.35, 0.5), DARK, Enum.Material.Metal)
		S.P("Pole", Vector3.new(0.1, 0.1, 6), cf * CFrame.new(0, 5.9, 3.3) * A3(-12, 0, 0), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
		if burnt then K.column(cf.Position + Vector3.new(0, 4, 0), 2, true) end
	end
	tram(-11, -22, 0, true)
	tram(-11, -38, 2, false)
	tram(11, -30, -3, true)
	-- (everything here stands clear of the KV's line down the middle of the shed, |x| < 4: it never drives
	-- through a wreck or a heap - the only thing in its way is the gun it means to crush)
	tram(8.5, -57, 14, true)
	tram(11.5, -74, 0, false)
	S.rubble(O + Vector3.new(-8, 0, -50), 2.6, rng, Color3.fromRGB(130, 96, 80))
	S.rubble(O + Vector3.new(9, 0, -14), 2.2, rng, Color3.fromRGB(130, 96, 80))
	K.crater(O + Vector3.new(-7.5, 0, -47), 3.2, Color3.fromRGB(100, 90, 84), Color3.fromRGB(40, 38, 36))
	-- the street outside the far end: snowed-in facades, a burnt bus, frozen lamp posts
	K.street(O + Vector3.new(-80, 0, -L - 30), O + Vector3.new(80, 0, -L - 30), Vector3.new(0, 0, 1), { Cols = { Color3.fromRGB(176, 160, 130), Color3.fromRGB(160, 150, 140), Color3.fromRGB(190, 176, 150) }, FMin = 4, FMax = 6, Pitched = true, Snow = true, Holes = 0.5, Ruined = true, RuinK = 0.3 })
	-- the city all round the depot: blocks of flats along both sides, and across the square at the entrance
	local CITY = { Cols = { Color3.fromRGB(176, 160, 130), Color3.fromRGB(150, 140, 130), Color3.fromRGB(190, 176, 150), Color3.fromRGB(160, 120, 100) }, FMin = 4, FMax = 6, Pitched = true, Snow = true, Holes = 0.5, Ruined = true, RuinK = 0.25 }
	K.street(O + Vector3.new(-W / 2 - 16, 0, 40), O + Vector3.new(-W / 2 - 16, 0, -L - 10), Vector3.new(1, 0, 0), CITY)
	K.street(O + Vector3.new(W / 2 + 16, 0, 40), O + Vector3.new(W / 2 + 16, 0, -L - 10), Vector3.new(-1, 0, 0), CITY)
	K.street(O + Vector3.new(-60, 0, 60), O + Vector3.new(60, 0, 60), Vector3.new(0, 0, -1), CITY)
	-- snow drifted in over the depot floor in patches
	-- (soft-edged drifts, each a cluster of low mounds feathering out into the dirty floor - no hard discs)
	for _ = 1, 22 do
		local c = O + Vector3.new(rng:NextNumber(-15, 15), 0, rng:NextNumber(-88, -2))
		local r = rng:NextNumber(2.4, 4.5)
		for q = 1, 6 do
			local a, d = rng:NextNumber(0, 6.28), rng:NextNumber(0, r * 0.7)
			local s = r * rng:NextNumber(0.6, 1.1)
			local p = S.ball("SnowPatch", Vector3.new(s * 2, rng:NextNumber(0.18, 0.4), s * 2 * rng:NextNumber(0.5, 0.9)), CFrame.new(c + Vector3.new(math.cos(a) * d, 0.02, math.sin(a) * d)) * A3(0, rng:NextNumber(0, 180), 0), SNOW:Lerp(Color3.fromRGB(196, 198, 204), rng:NextNumber(0, 0.4)), Enum.Material.Snow)
			if p then p.CastShadow = false end
		end
	end
	-- the near end, behind the camera: the depot's entrance arch
	S.P("Arch", Vector3.new(W, 4, 1.4), CFrame.new(O + Vector3.new(0, H - 2, 6)), BRICK, Enum.Material.Brick)

	-- the besieged city: shell holes in the square and the street, the barrage on the far districts, smoke over the roofs
	K.battlefield({ At = O + Vector3.new(0, 0, -50), R0 = 0, R1 = 150, Craters = 14, Debris = 30, Columns = 6, Dir = Vector3.new(0, 0, -1),
		Barrage = { Min = 2, Max = 5, Vol = 0.85 }, Tracers = false, Ash = false, Snow = true,
		Keep = function(p) local x, z = math.abs(p.X - O.X), p.Z - O.Z; return (x > 19 and x < 30) or (z > 8 and z < 55) or (z < -98 and z > -118 and x > 14) end })
	-- THE GERMAN GUN in the rubble at the far doorway (a Pak 38)
	local PAKCF = CFrame.lookAt(O + Vector3.new(-6, 0, -L - 6), O + Vector3.new(0, 0, 0))
	local pak = S.tank("Pak38", PAKCF)
	local pakMuzzle = pak and select(1, pak.muzzle()) or (PAKCF * CFrame.new(0, 1.3, -3)).Position
	for k = -2, 2 do S.sandbag(PAKCF * CFrame.new(k * 1.3, 0.3, -2.5), rng); S.sandbag(PAKCF * CFrame.new(k * 1.3 + 0.6, 0.85, -2.5), rng) end
	-- a second Pak 38 pushed up into the depot itself, square in the KV's path behind a low wall of sandbags
	local PAK2CF = CFrame.lookAt(O + Vector3.new(0.6, 0, -62), O + Vector3.new(0.6, 0, 0))
	local pak2 = S.tank("Pak38", PAK2CF)
	local pak2Muzzle = pak2 and select(1, pak2.muzzle()) or (PAK2CF * CFrame.new(0, 1.3, -3)).Position
	local pak2Bags = {}
	do
		local before = {}
		for _, c in S.folder:GetChildren() do before[c] = true end
		for k = -2, 2 do S.sandbag(PAK2CF * CFrame.new(k * 1.3, 0.3, -2.4), rng) end
		for _, c in S.folder:GetChildren() do if not before[c] then table.insert(pak2Bags, c) end end
	end
	-- an MG 34 behind a wrecked tram, raking the tank
	local MG = O + Vector3.new(-8.6, 1.6, -58)
	for k = -1, 1 do S.sandbag(CFrame.lookAt(MG + Vector3.new(k * 1.2, -1.3, 0), MG + Vector3.new(k * 1.2, -1.3, 10)), rng) end
	-- the German crews, at their guns and ready: on each Pak the layer kneels on his left knee behind the shield,
	-- eye to the sight and both hands on the handwheels; the loader kneels by the breech with the next round in
	-- his hands. The MG gunner is down on both knees behind his gun, shoulder in the stock. Every man breathes and
	-- shifts; when his gun fires he flinches from the blast, and the loader swings the next round into the breech.
	-- (they break and run at the end - those still alive)
	local germans = {}
	local crewList = {}
	local POSE = {
		gunner = { Waist = A3(-16, -6, 0), Neck = A3(-8, 6, 0), RH = A3(86, 0, 0), RK = A3(-86, 0, 0), LH = A3(-4, 0, 0), LK = A3(-96, 0, 0),
			RS = A3(64, 0, -6), LS = A3(68, 0, 10), RE = A3(44, 0, 0), LE = A3(40, 0, 0) },
		loader = { Waist = A3(-22, 12, 0), Neck = A3(6, -10, 0), RH = A3(84, 0, 0), RK = A3(-86, 0, 0), LH = A3(-6, 0, 0), LK = A3(-98, 0, 0),
			RS = A3(46, 0, -16), LS = A3(44, 0, 16), RE = A3(72, 0, 0), LE = A3(72, 0, 0) },
		mg = { Waist = A3(-26, 0, 0), Neck = A3(12, 0, 0), RH = A3(8, 0, 0), RK = A3(-94, 0, 0), LH = A3(8, 0, 0), LK = A3(-94, 0, 0),
			RS = A3(82, 0, -10), LS = A3(88, 0, 20), RE = A3(26, 0, 0), LE = A3(16, 0, 0) },
	}
	local function legDrop(A)
		local ll, ft = A.Model:FindFirstChild("RightLowerLeg"), A.Model:FindFirstChild("RightFoot")
		return (ll and ll.Size.Y or 0.6) + (ft and ft.Size.Y * 0.5 or 0.1)
	end
	local function crew(cf, role, gun)
		local A = K.soldier(cf, 3.0, "DE")
		if not A then return nil end
		local g = { A = A, cf = cf, role = role, gun = gun, base = POSE[role], drop = legDrop(A), t = rng:NextNumber(0, 6), fireT = -10, alive = true }
		A.pose(g.base)
		A.place(cf * CFrame.new(0, -g.drop, 0))
		if role == "loader" then
			-- the next round: a 5 cm Pzgr. 39 - brass case, black-painted shot
			local hand = A.Model:FindFirstChild("RightHand")
			if hand then
				local cfR = hand.CFrame * CFrame.new(0.15, -0.15, -0.2) * A3(0, 90, 0)
				local case = S.cyl("Round", 0.7, 0.16, cfR * CFrame.new(0, 0, 0.12), Color3.fromRGB(176, 140, 70), Enum.Material.Metal)
				local shot = S.cyl("Round", 0.32, 0.13, cfR * CFrame.new(0, 0, -0.38), Color3.fromRGB(34, 34, 34), Enum.Material.Metal)
				for _, q in { case, shot } do
					q.Anchored = false; q.Massless = true; q.CastShadow = false
					local w = Instance.new("WeldConstraint"); w.Part0 = hand; w.Part1 = q; w.Parent = q
				end
			end
		end
		table.insert(germans, g); table.insert(crewList, g)
		return g
	end
	crew(PAKCF * CFrame.new(-1.0, 0, 1.4), "gunner", 1); crew(PAKCF * CFrame.new(1.1, 0, 1.8), "loader", 1)
	local g2a = crew(PAK2CF * CFrame.new(-1.1, 0, 1.4), "gunner", 2); local g2b = crew(PAK2CF * CFrame.new(1.2, 0, 1.9), "loader", 2)
	local mgMan = crew(CFrame.lookAt(MG + Vector3.new(0, -1.6, -0.9), MG + Vector3.new(0, -1.6, 10)), "mg", 3)
	S.every(function(dt)
		for _, g in crewList do
			if g.alive and not g.fleeing and g.A.Model.Parent then
				g.t += dt
				local br = math.sin(g.t * 1.7) * 1.3
				local since = g.t - g.fireT
				local flinch = (since >= 0 and since < 0.45) and math.sin(since / 0.45 * math.pi) or 0
				local reload = (g.role == "loader" and since > 0.3 and since < 1.5) and math.sin((since - 0.3) / 1.2 * math.pi) or 0
				local B = g.base
				local P = table.clone(B)
				P.Waist = B.Waist * A3(-br * 0.6 + flinch * 9 - reload * 16, reload * 14, 0)
				P.Neck = B.Neck * A3(flinch * 14 + math.sin(g.t * 0.7) * 3, flinch * 22 + math.sin(g.t * 0.45) * 6, 0)
				if g.role == "loader" then
					P.RS = B.RS * A3(reload * 36, 0, 0); P.LS = B.LS * A3(reload * 36, 0, 0)
					P.RE = B.RE * A3(-reload * 46, 0, 0); P.LE = B.LE * A3(-reload * 46, 0, 0)
				elseif g.role == "gunner" then
					-- (winding the handwheels, following the tank)
					P.RE = B.RE * A3(math.sin(g.t * 2.4) * 7, 0, 0); P.LE = B.LE * A3(math.cos(g.t * 2.1) * 7, 0, 0)
				elseif g.role == "mg" and since >= 0 and since < 0.9 then
					-- (the gun hammering into his shoulder)
					P.Waist = P.Waist * A3(math.sin(g.t * 70) * 1.5, 0, 0)
				end
				g.A.pose(P)
			end
		end
	end)
	-- a Pak fires: the carriage jolts back on its spades and runs forward again, the crew react
	local function gunFired(n)
		for _, g in crewList do if g.gun == n then g.fireT = g.t end end
		local gun = n == 1 and pak or n == 2 and pak2 or nil
		if not (gun and gun.Model and gun.Model.Parent) then return end
		local m = gun.Model
		local cf0 = m:GetPivot()
		local back = -(n == 1 and PAKCF or PAK2CF).LookVector
		local t = 0
		local stop
		stop = S.every(function(dt)
			t += dt
			if not m.Parent or m:GetAttribute("Wrecked") then stop() return end
			local k = t < 0.06 and t / 0.06 or math.max(0, 1 - (t - 0.06) / 0.45)
			m:PivotTo(cf0 + back * 0.32 * k + Vector3.new(0, 0.06 * k, 0))
			if t > 0.55 then m:PivotTo(cf0); stop() end
		end)
	end
	-- a man hit by a shell or a burst: thrown away from it, he falls on his back and lies still in the snow
	local function cutDown(g, from, throw)
		if not (g and g.alive and g.A.Model.Parent) then return end
		g.alive = false
		local A = g.A
		local r0 = A.Root.CFrame
		local away = Vector3.new(r0.X - from.X, 0, r0.Z - from.Z)
		away = away.Magnitude > 0.1 and away.Unit or -r0.LookVector
		local endP = Vector3.new(r0.X, O.Y + 0.38, r0.Z) + away * (throw or 2.2)
		local right = away:Cross(Vector3.new(0, -1, 0))
		local endR = CFrame.fromMatrix(Vector3.zero, right, away, Vector3.new(0, -1, 0))
		local DEAD = { Waist = A3(12, 0, 6), Neck = A3(24, 34, 0), RS = A3(24, 0, -64), LS = A3(36, 0, 72), RE = A3(36, 0, 0), LE = A3(12, 0, 0),
			RH = A3(12, 0, -12), LH = A3(34, 0, 14), RK = A3(-34, 0, 0), LK = A3(-12, 0, 0) }
		local t, landed = 0, false
		local stop
		stop = S.every(function(dt)
			t += dt
			local u = math.clamp(t / 0.6, 0, 1)
			local e = u * u * (3 - 2 * u)
			local pos = r0.Position:Lerp(endP, e) + Vector3.new(0, math.sin(u * math.pi) * (throw or 2.2) * 0.4, 0)
			A.Root.CFrame = r0.Rotation:Lerp(endR, math.min(1, e * 1.15)) + pos
			local P = {}
			for k, v in DEAD do P[k] = CFrame.identity:Lerp(v, e) end
			A.pose(P)
			if u >= 1 and not landed then
				landed = true
				S.smoke(endP, 6, 0.9, SNOW, 0.8, 1, Vector3.yAxis, 40)
				stop()
			end
		end)
	end
	-- where each of them runs when they break (from the set's origin): open floor down the shed, out of the far end
	-- and away along the street - clear of the walls, the trams, the sandbags and the first gun
	local ROUTES = {
		{ Vector3.new(-2, 0, -104), Vector3.new(30, 0, -109), Vector3.new(60, 0, -110) },      -- first gun, left man
		{ Vector3.new(-12, 0, -104), Vector3.new(-40, 0, -109), Vector3.new(-70, 0, -110) },   -- first gun, right man
		{ Vector3.new(4.5, 0, -74), Vector3.new(6, 0, -100), Vector3.new(40, 0, -108) },       -- second gun, past the camera
		{ Vector3.new(-3.5, 0, -72), Vector3.new(-1.5, 0, -104), Vector3.new(-36, 0, -109) },   -- second gun, the other side
		{ Vector3.new(-12, 0, -74), Vector3.new(-13, 0, -98), Vector3.new(-45, 0, -108) },     -- the MG gunner
	}

	-- THE KV-1
	local KZ0 = 18
	local KV = S.tank("KV1Z", CFrame.lookAt(O + Vector3.new(0, 0, KZ0), O + Vector3.new(0, 0, KZ0 - 1)))
	if not KV then return end
	K.tint(KV.Model, Color3.fromRGB(226, 230, 236), 0.1)
	-- its path down the shed; when it goes over the second gun the hull rides up on it (nose up while the gun is
	-- under the front half, nose down as it passes under the back half), lower and lower as the gun gives way
	local crushH = 0
	local straight = K.line(O + Vector3.new(0, 0, KZ0), O + Vector3.new(0, 0, -L))
	local function kvPath(s)
		local cf = straight(s)
		if crushH <= 0.01 then return cf end
		local lz = cf:PointToObjectSpace(PAK2CF.Position).Z
		local half = KV.Size.Z / 2
		if lz < -half or lz > half then return cf end
		local arm = lz <= 0 and (half - lz) or (half + lz)
		local pitch = math.atan2(crushH, arm) * (lz <= 0 and 1 or -1)
		return cf * CFrame.new(0, crushH * half / arm, 0) * CFrame.Angles(pitch, 0, 0)
	end
	local drv = K.drive(KV, kvPath, 3.2)
	-- the V-2 diesel: a deep, uneven bellow that fills the shed (heard from the start, the tank still out of sight)
	local eng = K.engine(KV, K.engineId(KV), drv, 1.5)
	local engLow = S.sound(K.ENG.SovietDiesel, KV.Base.Position, 0.9, 0.55, true, 90)
	local trk = S.sound(K.ENG.Tracks, KV.Base.Position, 0.5, 0.8, true, 60)
	-- (and the tracks' squeal and clatter on the frozen cobbles and the rails)
	local squeal = S.sound(K.ENG.Skid, KV.Base.Position, 0.3, 0.7, true, 50)
	S.every(function()
		local p = KV.Base.Position
		local mv = math.min(1, drv.v / 3)
		if trk.Parent then trk.Parent.CFrame = CFrame.new(p); trk.Volume = mv * 1.1 * S.vol end
		if engLow.Parent then engLow.Parent.CFrame = CFrame.new(p); engLow.Volume = (0.6 + 0.5 * mv) * S.vol end
		if squeal.Parent then squeal.Parent.CFrame = CFrame.new(p); squeal.Volume = mv * 0.45 * S.vol end
	end)

	local say = K.voices({
		depot = { "COMMANDER", "Through the depot. Slowly. Watch the far end." },
		gun = { "DRIVER", "Gun! In the doorway!" },
		both = { "DRIVER", "Two guns - and a machine gun on the left!" },
		ring = { "LOADER", "Like hail on a roof..." },
		nothing = { "COMMANDER", "Didn't even scratch the paint. Gunner, high explosive." },
		crush = { "COMMANDER", "The other one. Driver - straight over it." },
		fire = { "COMMANDER", "Fire!" },
		on = { "COMMANDER", "Forward. For Leningrad." },
	}, {
		COMMANDER = { Id = "1", Speed = 1.0, Pitch = -2 }, DRIVER = { Id = "3", Speed = 1.15, Pitch = -1 }, GUNNER = { Id = "5", Speed = 1.05, Pitch = -1 },
	})

	-- 1. inside the depot, low between the trams: snow falling through the open roof; the KV rolls in under the arch
	S.fov(52)
	S.focus(16, 12)
	local cpos = O + Vector3.new(-5.5, 1.5, -40)
	S.camCF = CFrame.lookAt(cpos, KV.Base.Position + Vector3.new(0, 2.5, 0))
	S.unblack(1.4)
	K.card({ "LENINGRAD", "February 1942" }, 4.5)
	local tr1 = S.every(function() S.camCF = CFrame.lookAt(cpos, KV.Base.Position + Vector3.new(0, 2.6, 0)) end)
	S.wait(1.6)
	local l = say("depot")
	S.wait(math.max(4.4, l + 0.4))
	tr1()
	-- 2. the gun in the far doorway fires: the round strikes the turret face and spins away - the KV doesn't stop
	S.fov(40)
	S.focus(40, 30)
	local pc = CFrame.lookAt(PAKCF.Position + Vector3.new(-4, 1.6, 3.5), KV.Base.Position + Vector3.new(0, 2, 0))
	S.camCF = pc
	S.wait(0.5)
	gunFired(1)
	K.bounce(KV, pakMuzzle, Vector3.new(0.3, KV.Size.Y * 0.78, -KV.Size.Z * 0.25), { Cal = 50, K = 0.6, Dust = SNOW, Speed = 700, Dent = true })
	S.wait(0.35)
	say("gun")
	S.wait(0.4)
	-- the next round misses high and wide and goes into the burnt tram beside it: the wreck blows apart in flame
	S.fov(44); S.focus(14, 10)
	local tramAt = O + Vector3.new(11, 2.6, -30)
	S.camCF = CFrame.lookAt(O + Vector3.new(-3, 1.8, -14), tramAt)
	S.wait(0.2)
	gunFired(1)
	S.gunBlast(pakMuzzle, (tramAt - pakMuzzle).Unit, 0.6, { Cal = 50, Smoke = 0.4, Dust = SNOW, Shake = false })
	S.sound(SND.G50, pakMuzzle, 0.8, 1, false, 300)
	S.tracer(pakMuzzle, tramAt, Color3.fromRGB(255, 150, 90), 700, 0.25)
	S.bigBlast(tramAt, 1.2, Color3.fromRGB(110, 100, 96))
	S.sound(SND.Expl2, tramAt, 1, 1, false, 400)
	S.debris(tramAt, 20, Color3.fromRGB(70, 56, 50), Enum.Material.Metal, 30, 0.8, 0.7)
	K.blaze(tramAt + Vector3.new(0, 1, 0), 1.8)
	S.shake = math.max(S.shake, 1.2)
	S.wait(1.0)
	-- (the camera on the KV's turret: the scar glowing, the tank still coming)
	S.fov(36)
	S.focus(9, 6)
	local trk2 = S.every(function() S.camCF = CFrame.lookAt((KV.Base * CFrame.new(-5.5, 3.4, -9)).Position, (KV.Base * CFrame.new(0, KV.Size.Y * 0.7, -1)).Position) end)
	S.wait(0.6)
	gunFired(1)
	K.bounce(KV, pakMuzzle, Vector3.new(-0.4, KV.Size.Y * 0.4, -KV.Size.Z * 0.5), { Cal = 50, K = 0.6, Dust = SNOW, Speed = 700, Dent = true })
	S.wait(1.0)
	trk2()
	-- THE HAIL: both guns and the MG pour it on. Low beside the track, looking up the front plates as round
	-- after round rings off the turret, the mantlet, the glacis, the hull side - and it just keeps coming.
	l = say("both")
	-- (it doesn't stop and it doesn't hurry: a steady crawl straight into the fire)
	drv.want = 1.3; drv.acc = 1
	S.fov(42); S.focus(6, 6)
	local low = S.every(function() S.camCF = CFrame.lookAt((KV.Base * CFrame.new(-3.6, 0.8, -6.5)).Position, (KV.Base * CFrame.new(0, KV.Size.Y * 0.62, -KV.Size.Z * 0.3)).Position) end)
	local mgOn = true
	SCN.spawn(function()
		while mgOn and S.folder.Parent do
			S.sound(SND.MG, MG, 0.6, 1.2, false, 120)
			for _ = 1, 9 do
				if not mgOn then break end
				local aim = (KV.Base * CFrame.new(rng:NextNumber(-1.5, 1.5), rng:NextNumber(1, KV.Size.Y * 0.9), -KV.Size.Z * rng:NextNumber(0.1, 0.5))).Position
				SCN.spawn(S.tracer, MG, aim, Color3.fromRGB(255, 120, 80), 700, 0.12)
				SCN.delay(0.1, function() if S.mgHit then S.mgHit(KV.Model, MG, aim, SNOW) end end)
				S.mgFlash(MG, (aim - MG).Unit, 0.5)
				if mgMan then mgMan.fireT = mgMan.t end
				task.wait(0.07)
			end
			task.wait(rng:NextNumber(0.35, 0.8))
		end
	end)
	local hits = {
		{ pak2Muzzle, Vector3.new(0.5, KV.Size.Y * 0.82, -KV.Size.Z * 0.22) },   -- turret face
		{ pakMuzzle, Vector3.new(-0.8, KV.Size.Y * 0.45, -KV.Size.Z * 0.5) },    -- glacis
		{ pak2Muzzle, Vector3.new(0.1, KV.Size.Y * 0.74, -KV.Size.Z * 0.3) },    -- mantlet
		{ pakMuzzle, Vector3.new(-1.3, KV.Size.Y * 0.55, -KV.Size.Z * 0.35) },   -- hull side, front corner
		{ pak2Muzzle, Vector3.new(1.0, KV.Size.Y * 0.3, -KV.Size.Z * 0.5) },     -- lower nose
	}
	for i, h in hits do
		-- (each one dents the plate; two of them don't even glance off - they stay stuck in it)
		gunFired(h[1] == pakMuzzle and 1 or 2)
		K.bounce(KV, h[1], h[2], { Cal = 50, K = 0.6, Dust = SNOW, Speed = 700, Rock = 0.3, Dent = true, Stick = (i == 2 or i == 4) })
		if i == 2 then say("ring") end
		S.wait(rng:NextNumber(0.55, 0.85))
	end
	S.wait(0.6)
	low()
	-- the scars, still glowing, along the turret front (the paint burnt off in rings round each one)
	S.fov(30); S.focus(4, 3)
	local sc0 = (KV.Base * CFrame.new(-2.6, KV.Size.Y * 0.95, -KV.Size.Z * 0.62)).Position
	local sc1 = (KV.Base * CFrame.new(1.8, KV.Size.Y * 0.9, -KV.Size.Z * 0.66)).Position
	local tgt = (KV.Base * CFrame.new(0, KV.Size.Y * 0.72, -KV.Size.Z * 0.3)).Position
	local t0 = os.clock()
	local pan = S.every(function()
		local k = math.clamp((os.clock() - t0) / 2.6, 0, 1)
		local b = KV.Base
		S.camCF = CFrame.lookAt(b * b:PointToObjectSpace(sc0):Lerp(b:PointToObjectSpace(sc1), k), (b * CFrame.new(0, KV.Size.Y * 0.72, -KV.Size.Z * 0.3)).Position)
	end)
	l = say("nothing")
	S.wait(math.max(2.4, l * 0.9))
	pan()
	mgOn = false
	-- 3. it halts, the turret comes round a touch, the 76 answers
	drv.want = 0; drv.acc = 4
	K.traverse(KV, pakMuzzle, 0.5)
	S.fov(44)
	S.focus(14, 10)
	local bk = S.every(function() S.camCF = CFrame.lookAt((KV.Base * CFrame.new(3, KV.Size.Y + 1.4, 7)).Position, pakMuzzle + Vector3.new(0, 1, 0)) end)
	S.wait(1.2)
	l = say("fire")
	S.wait(l * 0.6)
	-- (the moment it fires, time drags: the muzzle blast, the shell in the doorway, the gun and its crew thrown)
	S.slow(0.4)
	K.fire(KV, 76, { K = 1.1, Dust = SNOW })
	S.shake = math.max(S.shake or 0, 1.6)
	S.wait(0.12)
	K.shot(pakMuzzle, pakMuzzle, { Hit = "he", K = 1.0, Dirt = Color3.fromRGB(150, 140, 130) })
	S.sound(SND.Tail, pakMuzzle, 1.2, 0.9, false, 400)
	if pak then pak.Model:SetAttribute("Wrecked", true); K.char(pak.Model, 0.6); pak.Model:PivotTo(pak.Model:GetPivot() * CFrame.new(1, 0, 1) * A3(0, 30, 25)) end
	-- the 76 mm HE bursts in the gun pit: both men are thrown down and don't get up
	for _, g in crewList do if g.gun == 1 then cutDown(g, pakMuzzle - Vector3.new(0, 1, 0), 2.6) end end
	S.wait(0.6)
	S.slow(1)
	S.wait(1.0)
	-- the MG behind the tram is still firing: the KV's bow DT answers it, a long burst across the sandbags
	local dtAt = function() return (KV.Base * CFrame.new(-KV.Size.X * 0.22, KV.Size.Y * 0.42, -KV.Size.Z * 0.5)).Position end
	bk()
	S.fov(40); S.focus(8, 6)
	S.camCF = CFrame.lookAt(MG + Vector3.new(4.5, 1.4, -6), MG + Vector3.new(0, -0.6, 0))
	for b = 1, 16 do
		local from = dtAt()
		local aim = MG + Vector3.new(rng:NextNumber(-1.6, 1.6), rng:NextNumber(-1.4, 0.4), rng:NextNumber(-0.6, 0.6))
		SCN.spawn(S.tracer, from, aim, Color3.fromRGB(255, 120, 80), 700, 0.12)
		if b % 4 == 1 then S.sound(SND.MG, from, 0.7, 1.0, false, 120) end
		if S.mgHit then SCN.delay(0.08, function() S.mgHit(nil, from, aim, SNOW) end) end
		if b == 7 then cutDown(mgMan, from, 1.2) end
		S.wait(0.07)
	end
	S.wait(0.8)
	-- 4. on: straight at the second gun.
	--   A. from BEHIND the German gun: over the crew's shoulders, past the shield, the KV filling the doorway as
	--      it comes. They fire once more - the round sticks in its turret - and they break and run past us.
	--   B. down at the gun: the KV's nose climbs onto it, the carriage folds under the weight, the hull drops.
	--   C. the camera rises from the wreck under the tracks, up the glacis to the turret: every dent, every
	--      round still stuck in the plate.
	drv.want = 2.4; drv.acc = 2
	l = say("crush")
	S.fov(50); S.focus(12, 10)
	-- (a little to one side, at a standing man's eye height and well back: the crew crouched at the gun fill the
	-- bottom of the frame, the shield and the barrel point at the tank, and when they run they come past us)
	local povP = (PAK2CF * CFrame.new(0, 2.6, 7.4)).Position
	local pov = S.every(function(dt)
		S.camCF = CFrame.lookAt(povP, KV.Base.Position + Vector3.new(0, KV.Size.Y * 0.55, 0))
	end)
	S.wait(1.3)
	K.bounce(KV, pak2Muzzle, Vector3.new(-0.3, KV.Size.Y * 0.8, -KV.Size.Z * 0.25), { Cal = 50, K = 0.6, Dust = SNOW, Speed = 700, Stick = true })
	S.wait(0.7)
	-- the gun crews break: a flinch, a look at the tank, then they scramble up and run for the street - leaning
	-- into it, weaving, throwing looks back over their shoulders; two of them trip in the snow, catch themselves
	-- on their hands and scramble on. Every joint eases toward its target, so nothing ever snaps.
	local function smooth01(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
	local function bell(u) if u <= 0 or u >= 1 then return 0 end return math.sin(u * math.pi) end
	-- (the running itself is the keyframed Run clip - feet planted, knees driving, arms pumping - laid over
	--  each man's own crouch, flinch, looks back and stumble)
	local CP = require(game.ReplicatedStorage.Squads.ClipPlayer)
	local function flee(g, i)
		local A = g.A
		if not (A and A.Model.Parent) or not g.alive then return end
		g.fleeing = true
		local kneel = g.drop or 0
		local p = Vector3.new(g.cf.Position.X, O.Y, g.cf.Position.Z)
		-- his way out: open floor down the shed (never through a wall, a tram or a sandbag), out of the far end and
		-- off along the street
		local route = ROUTES[i] or { Vector3.new(p.X - O.X, 0, -106) }
		local wp = 1
		local side = (route[#route].X > p.X - O.X) and 1 or -1
		local lv = g.cf.LookVector
		local yaw0 = math.atan2(-lv.X, -lv.Z)
		local yaw = yaw0
		local stumbleAt = (i == 2 or i == 4) and rng:NextNumber(1.4, 2.1) or nil
		local looks = { rng:NextNumber(1.1, 1.5), rng:NextNumber(2.7, 3.4) }
		local lookSide = -side
		local TOP = rng:NextNumber(6.2, 7.2)
		local cur = {}
		local t, ph, spd = 0, rng:NextNumber(0, 6.28), 0
		local yA, stepAcc = 0, 0
		S.every(function(dt)
			if t > 9 or not A.Model.Parent then return end
			t += dt
			-- 0 - 0.35 s: the flinch (still crouched, head snapping up to the tank); 0.2 - 0.7 s: up and turning
			local rise = smooth01((t - 0.2) / 0.5)
			local flinch = bell(t / 0.45)
			-- looking back: a smooth swell and fall, and he slows a little while he does it
			local lk = 0
			for _, l0 in looks do lk = math.max(lk, bell((t - l0) / 0.95)) end
			lk = smooth01(lk * 1.15)
			-- the stumble: trip (0 - 0.25), down on his hands (0.25 - 0.55), scramble back up (0.55 - 1)
			local sw = 0
			if stumbleAt then
				local su = (t - stumbleAt) / 1.25
				if su > 0 and su < 1 then sw = smooth01(su < 0.25 and su / 0.25 or (su < 0.55 and 1 or 1 - (su - 0.55) / 0.45)) end
			end
			local want = TOP * smooth01((t - 0.4) / 0.8) * (1 - 0.28 * lk) * (1 - 0.8 * sw)
			spd += (want - spd) * (1 - math.exp(-dt * 5))
			-- stride: cadence follows the speed (a man sprinting takes quicker steps, not just longer ones)
			ph += dt * (spd * 1.45 + (spd > 0.3 and 2.2 or 0))
			local s = math.sin(ph)
			local run = smooth01(spd / 4)
			local amp = 42 * run * (1 - 0.65 * sw)
			-- a little crunch in the snow at each footfall
			local stepNow = math.floor(ph / math.pi)
			if stepNow ~= stepAcc and spd > 2 then stepAcc = stepNow; if rng:NextNumber() < 0.35 then S.smoke(p, 1, 0.25, SNOW, 0.4, 0.5, Vector3.yAxis, 20) end end
			-- the target angles (degrees): crouch at first, blending into the run
			local crouch = 1 - rise
			local T = {
				Waist = { -28 * crouch + (-14 - spd * 1.3) * rise - 38 * sw + 6 * flinch, s * 7 * run + lookSide * 28 * lk, 6 * sw * side },
				Neck = { 14 * flinch + 12 * crouch + 8 * run + 26 * sw - 6 * lk, lookSide * 88 * lk, 0 },
				RH = { 55 * crouch + (12 + s * amp) * rise + 28 * sw, 0, 0 },
				LH = { 15 * crouch + (12 - s * amp) * rise + 18 * sw, 0, 0 },
				RK = { -60 * crouch - (14 + math.max(0, -s) * 78 * run) * rise - 55 * sw, 0, 0 },
				LK = { -25 * crouch - (14 + math.max(0, s) * 78 * run) * rise - 80 * sw, 0, 0 },
				-- arms: pumping when he runs; flung forward to catch himself when he trips; up by the face in the flinch
				RS = { 40 * crouch + (14 - s * amp * 0.95) * rise + 78 * sw + 50 * flinch, 0, -8 - 18 * sw },
				LS = { 40 * crouch + (14 + s * amp * 0.95) * rise + 90 * sw + 35 * flinch, 0, 8 + 18 * sw },
				RE = { 50 * crouch + 78 * rise - 60 * sw + 30 * flinch, 0, 0 },
				LE = { 50 * crouch + 78 * rise - 60 * sw, 0, 0 },
			}
			local k = 1 - math.exp(-dt * 16)
			local P = {}
			for j, v in T do
				local c = cur[j] or v
				c = { c[1] + (v[1] - c[1]) * k, c[2] + (v[2] - c[2]) * k, c[3] + (v[3] - c[3]) * k }
				cur[j] = c
				P[j] = A3(c[1], c[2], c[3])
			end
			local gw = run * rise * (1 - sw) * (1 - 0.6 * flinch)
			-- (the clip leans the pelvis into the run: the waist gives that much back)
			if gw > 0 then P.Waist = P.Waist * A3(15 * gw, 0, 0) end
			local clipY = CP.Blend(P, "Run", ph / (2 * math.pi), gw, 3)
			A.pose(P)
			-- steering: once he's up, he turns toward the next point of his route (a turn rate, so it's a swing round,
			-- not a snap), with a slight weave as he runs
			local tgt = O + route[math.min(wp, #route)]
			local to = Vector3.new(tgt.X - p.X, 0, tgt.Z - p.Z)
			if to.Magnitude < 2.5 and wp < #route then wp += 1 end
			if t > 0.25 and to.Magnitude > 0.2 then
				local want2 = math.atan2(-to.X, -to.Z) + math.sin(t * 1.7 + i) * 0.08 * run
				local dy = (want2 - yaw + math.pi) % (2 * math.pi) - math.pi
				local rate = (t < 0.9 and 5.5 or 3.2) * dt
				yaw += math.clamp(dy, -rate, rate)
			end
			local fwd = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
			p += fwd * spd * dt
			-- the body: a bob with each stride, dropping low in the stumble
			local bob = math.abs(s) * 0.14 * run * (1 - gw) + clipY - 0.75 * sw - 0.25 * crouch
			yA += (0 - yA) * k
			A.place(CFrame.new(p + Vector3.new(0, bob + 0.25 * crouch - kneel * (1 - rise), 0)) * CFrame.Angles(0, yaw, 0))
		end)
	end
	for i, g in germans do
		SCN.delay(0.05 + i * 0.15 + rng:NextNumber(0, 0.1), function() flee(g, i) end)
	end
	-- (they come past the camera and away down the shed while the tank keeps coming)
	S.wait(2.6)
	pov()

	-- the crush: the gun gives way a little more with every link that rolls onto it - carriage and trails fold
	-- flat, the shield goes over, the sandbags burst and spread - while the hull rides up on it and drops back
	local crushed = false
	if pak2 then
		local gcf, gsize = pak2.Model:GetBoundingBox()
		local H0 = math.clamp(gsize.Y * 0.42, 0.5, 1.1)
		local parts = {}
		for _, p in pak2.Model:GetDescendants() do
			if p:IsA("BasePart") then
				local rel = gcf:ToObjectSpace(p.CFrame)
				local flatY = -gsize.Y * 0.5 + 0.08 + (rel.Y + gsize.Y * 0.5) * 0.14
				local tgt = gcf * CFrame.new(rel.X * 1.14, flatY, rel.Z * 1.06) * rel.Rotation * A3(rng:NextNumber(-22, 22), rng:NextNumber(-10, 10), rng:NextNumber(-22, 22))
				table.insert(parts, { p = p, a = p.CFrame, b = tgt })
			end
		end
		local bags = {}
		for _, b in pak2Bags do
			if b and b.Parent then
				if b:IsA("Model") then
					local pv = b:GetPivot()
					table.insert(bags, { m = b, a = pv, b = pv * CFrame.new(rng:NextNumber(-0.4, 0.4), -0.25, rng:NextNumber(-0.3, 0.3)) * A3(0, rng:NextNumber(-20, 20), rng:NextNumber(-25, 25)) })
				elseif b:IsA("BasePart") then
					table.insert(bags, { p = b, a = b.CFrame, s = b.Size })
				end
			end
		end
		local c1, c2 = false, false
		S.every(function()
			if crushed then return end
			local lz = KV.Base:PointToObjectSpace(PAK2CF.Position).Z
			local half = KV.Size.Z / 2
			-- (the hull starts to ride up as soon as the nose meets the gun)
			if crushH == 0 and lz > -half - 0.4 then crushH = H0 end
			local k = math.clamp((lz + half) / (half * 1.15), 0, 1)
			if k <= 0 then return end
			local e = k * k * (3 - 2 * k)
			crushH = math.max(0.1, H0 * (1 - e * 0.9))
			for _, q in parts do if q.p.Parent then q.p.CFrame = q.a:Lerp(q.b, e) end end
			for _, q in bags do
				if q.m and q.m.Parent then q.m:PivotTo(q.a:Lerp(q.b, e))
				elseif q.p and q.p.Parent then
					q.p.Size = Vector3.new(q.s.X * (1 + 0.25 * e), q.s.Y * (1 - 0.55 * e), q.s.Z * (1 + 0.25 * e))
					q.p.CFrame = q.a * CFrame.new(0, -q.s.Y * 0.27 * e, 0)
				end
			end
			if not c1 and k > 0.12 then
				c1 = true
				S.sound(SND.HeavyHit, PAK2CF.Position, 0.9, 0.55, false, 200)
				S.sparks(PAK2CF.Position + Vector3.new(0, 0.7, 0), Vector3.yAxis, 18, 12)
				KV.Shake = math.max(KV.Shake or 0, 0.45)
			end
			if not c2 and k > 0.55 then
				c2 = true
				S.sound(SND.Crumble, PAK2CF.Position, 1, 0.8, false, 200)
				S.sound(SND.HeavyHit, PAK2CF.Position, 1, 0.7, false, 200)
				S.sparks(PAK2CF.Position + Vector3.new(0, 0.5, 0), Vector3.yAxis, 30, 14)
				S.smoke(PAK2CF.Position, 14, 1.6, SNOW, 6, 2, Vector3.yAxis, 70)
				KV.Shake = math.max(KV.Shake or 0, 0.7)
			end
			if k >= 1 then crushed = true; crushH = 0 end
		end)
	else
		crushed = true
	end

	-- B. down at the gun, low beside it: the tracks come onto it
	S.fov(42); S.focus(6, 5)
	-- (waits counted in scene time, so a slowed or paused scene keeps its shots in step)
	local w0 = 0
	while KV.Base:PointToObjectSpace(PAK2CF.Position).Z < -KV.Size.Z / 2 - 6 and w0 < 8 do S.wait(0.05); w0 += 0.05 end
	local lowP = PAK2CF.Position + Vector3.new(-9.6, 1.4, -5.2)
	local low2 = S.every(function() S.camCF = CFrame.lookAt(lowP, PAK2CF.Position + Vector3.new(0, 0.7, 0.8)) end)
	w0 = 0
	while not crushed and w0 < 12 do S.wait(0.05); w0 += 0.05 end
	S.wait(0.5)
	low2()

	-- C. up from the wreck under the tracks, over the glacis to the turret: the marks of every hit
	drv.want = 1.0; drv.acc = 2
	S.fov(38); S.focus(5, 4)
	local half = KV.Size.Z / 2
	local H = KV.Size.Y
	local t0 = 0
	-- (it starts low beside the wreck sticking out from under the track, and rises and swings round to the front
	-- of the turret - the gun wreck stays where it lies, the tank keeps creeping on)
	local halfW = KV.Size.X / 2
	local pan = S.every(function(dt)
		t0 += dt
		local k = math.clamp(t0 / 4.4, 0, 1)
		k = k * k * (3 - 2 * k)
		-- low off the front corner, at track height, looking at the lower nose plate ...
		local camA = (KV.Base * CFrame.new(-(halfW + 4.2), 0.8, -half - 3.2)).Position
		local atA = (KV.Base * CFrame.new(0, H * 0.25, -half)).Position
		-- ... rising and swinging round to look the turret in the face
		local camB = (KV.Base * CFrame.new(-(halfW * 0.5 + 2.6), H * 1.15, -half - 5.8)).Position
		local atB = (KV.Base * CFrame.new(0, H * 0.8, -half * 0.35)).Position
		S.camCF = CFrame.lookAt(camA:Lerp(camB, k), atA:Lerp(atB, k))
	end)
	S.wait(1.6)
	l = say("on")
	S.wait(math.max(2.8, l * 0.9))
	pan()

	-- D. and on out toward the street
	drv.want = 3.2
	S.fov(46); S.focus(10, 8)
	local fp = O + Vector3.new(-5, 1.0, KV.Base.Position.Z - O.Z - 16)
	local fin = S.every(function() S.camCF = CFrame.lookAt(fp, KV.Base.Position + Vector3.new(0, 2.6, 0)) end)
	S.wait(2.6)
	S.black(1.0)
	fin()
	K.silence()
	S.wait(0.4)
end

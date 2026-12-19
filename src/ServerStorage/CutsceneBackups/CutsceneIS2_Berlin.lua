--[[
	IS-2 - Berlin, April 1945. 1) The IS-2 grinds past the ruined Reichstag, the camera following alongside. 2) Cut: we
	are a Tiger commander up in his hatch on a boulevard, looking round - smoke, ruins, quiet... 3) the IS-2 at the far
	end of the boulevard has already seen him: its 122 mm fires, and the Tiger goes up. 4) High above the IS-2's turret,
	the camera rides along as it rolls on past burnt-out Panthers and Tigers in the streets.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1945)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 15.0, Brightness = 1.3, Ambient = Color3.fromRGB(110, 102, 96), OutdoorAmbient = Color3.fromRGB(150, 140, 130),
		FogColor = Color3.fromRGB(150, 136, 124), FogStart = 70, FogEnd = 800, ExposureCompensation = -0.1, GeographicLatitude = 52,
		Atmosphere = { Density = 0.42, Color = Color3.fromRGB(170, 150, 134), Decay = Color3.fromRGB(100, 80, 70), Haze = 2.0, Glare = 0.2, Offset = 0.1 } })
	S.grade({ Contrast = 0.25, Saturation = -0.3, Tint = Color3.fromRGB(255, 236, 216) })
	S.overcast(Color3.fromRGB(120, 108, 100), 200)
	K.ground(Color3.fromRGB(116, 110, 104), Enum.Material.Pavement)
	S.groundAt = function() return O.Y end
	K.embers(O + Vector3.new(0, 10, -100), 200, 40)
	local COLS = { Color3.fromRGB(160, 150, 136), Color3.fromRGB(176, 166, 150), Color3.fromRGB(130, 110, 96), Color3.fromRGB(140, 136, 128) }
	local RUIN = { Cols = COLS, Ruined = true, RuinK = 0.75, FMin = 4, FMax = 6, Pitched = true, Holes = 0.7 }

	-- ===== THE REICHSTAG (set A, around O): the burnt-out parliament, its dome a skeleton of girders =====
	local RG = CFrame.new(O + Vector3.new(0, 0, -70))
	local STONE = Color3.fromRGB(140, 132, 118)
	S.P("Main", Vector3.new(120, 26, 60), RG * CFrame.new(0, 13, 0), STONE, Enum.Material.Sandstone)
	S.P("Plinth", Vector3.new(124, 4, 64), RG * CFrame.new(0, 2, 0), STONE:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Sandstone)
	for _, sx in { -1, 1 } do
		S.P("CornerTower", Vector3.new(18, 36, 18), RG * CFrame.new(sx * 58, 18, 28), STONE, Enum.Material.Sandstone)
		S.P("TowerTop", Vector3.new(20, 2, 20), RG * CFrame.new(sx * 58, 37, 28), STONE:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Sandstone)
	end
	-- the portico: columns, the pediment, the steps; scorched black above every window
	for k = -3, 3 do S.P("Column", Vector3.new(22, 2.6, 2.6), RG * CFrame.new(k * 5.2, 15, 32) * A3(0, 0, 90), STONE:Lerp(Color3.new(1, 1, 1), 0.08), Enum.Material.Sandstone, Enum.PartType.Cylinder) end
	S.P("Entablature", Vector3.new(38, 3, 4), RG * CFrame.new(0, 27.5, 32), STONE, Enum.Material.Sandstone)
	S.P("PorticoBack", Vector3.new(34, 22, 0.6), RG * CFrame.new(0, 15, 30.4), Color3.fromRGB(30, 28, 26), Enum.Material.Sandstone)
	K.wedge(Vector3.new(38, 7, 4), RG * CFrame.new(0, 29.5, 32), STONE, Enum.Material.Sandstone)
	S.P("Steps", Vector3.new(40, 4, 10), RG * CFrame.new(0, 2, 36), STONE:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Sandstone)
	for row = 0, 1 do for k = -10, 10 do
		if math.abs(k) > 4 then
			S.P("Win", Vector3.new(2.6, 6, 0.4), RG * CFrame.new(k * 5.4, 9 + row * 10, 30.1), Color3.fromRGB(14, 12, 12), Enum.Material.SmoothPlastic)
			S.P("Soot", Vector3.new(3.4, 4, 0.2), RG * CFrame.new(k * 5.4, 14 + row * 10, 30.05), Color3.fromRGB(40, 36, 34), Enum.Material.Concrete).Transparency = 0.4
		end
	end end
	-- the dome: only the iron ribs left
	local dome = RG * CFrame.new(0, 26, 0)
	for k = 0, 15 do
		local a = k * math.pi / 8
		for j = 0, 5 do
			local t0, t1 = j / 6 * math.pi / 2, (j + 1) / 6 * math.pi / 2
			local p0 = Vector3.new(math.cos(a) * math.cos(t0) * 18, math.sin(t0) * 16, math.sin(a) * math.cos(t0) * 18)
			local p1 = Vector3.new(math.cos(a) * math.cos(t1) * 18, math.sin(t1) * 16, math.sin(a) * math.cos(t1) * 18)
			local w0, w1 = (dome * CFrame.new(p0)).Position, (dome * CFrame.new(p1)).Position
			S.P("Rib", Vector3.new(0.4, 0.4, (w1 - w0).Magnitude), CFrame.lookAt((w0 + w1) / 2, w1), Color3.fromRGB(40, 38, 36), Enum.Material.Metal)
		end
	end
	for j = 1, 4 do
		local r = math.cos(j / 6 * math.pi / 2) * 18
		for k = 0, 15 do
			local a0, a1 = k * math.pi / 8, (k + 1) * math.pi / 8
			local y = math.sin(j / 6 * math.pi / 2) * 16
			local w0, w1 = (dome * CFrame.new(math.cos(a0) * r, y, math.sin(a0) * r)).Position, (dome * CFrame.new(math.cos(a1) * r, y, math.sin(a1) * r)).Position
			S.P("Ring", Vector3.new(0.3, 0.3, (w1 - w0).Magnitude), CFrame.lookAt((w0 + w1) / 2, w1), Color3.fromRGB(40, 38, 36), Enum.Material.Metal)
		end
	end
	-- a red banner on the roof
	S.P("FlagPole", Vector3.new(0.2, 8, 0.2), RG * CFrame.new(-58, 41, 28), Color3.fromRGB(60, 50, 40), Enum.Material.Wood)
	local flag = S.P("Flag", Vector3.new(0.05, 2.2, 3.4), RG * CFrame.new(-58, 43.6, 26.3), Color3.fromRGB(190, 26, 24), Enum.Material.Fabric)
	S.every(function() flag.CFrame = RG * CFrame.new(-58, 43.6, 26.3) * A3(0, math.sin(os.clock() * 3) * 12, 0) end)
	-- the square in front: shell holes, rubble, a wrecked Flak gun, trench lines
	for _ = 1, 10 do K.crater(O + Vector3.new(rng:NextNumber(-70, 70), 0, rng:NextNumber(-30, 30)), rng:NextNumber(2.5, 4.5), Color3.fromRGB(110, 100, 90), Color3.fromRGB(46, 40, 36)) end
	for _ = 1, 12 do S.rubble(O + Vector3.new(rng:NextNumber(-80, 80), 0, rng:NextNumber(-34, 30)), rng:NextNumber(1.2, 2.6), rng, COLS[rng:NextInteger(1, #COLS)]) end
	local flak = S.tank("Flak88", CFrame.lookAt(O + Vector3.new(30, 0, -20), O + Vector3.new(40, 0, 0)))
	if flak then K.char(flak.Model, 0.5); flak.Model:PivotTo(flak.Model:GetPivot() * A3(0, 0, 8)) end
	for _, p in { Vector3.new(-60, 30, -120), Vector3.new(50, 30, -140), Vector3.new(140, 30, -60) } do K.column(O + p, 7, true) end
	K.street(O + Vector3.new(-160, 0, 40), O + Vector3.new(160, 0, 40), Vector3.new(0, 0, -1), RUIN)
	K.street(O + Vector3.new(-130, 0, -140), O + Vector3.new(-130, 0, 30), Vector3.new(1, 0, 0), RUIN)
	K.street(O + Vector3.new(130, 0, 30), O + Vector3.new(130, 0, -140), Vector3.new(-1, 0, 0), RUIN)

	-- THE IS-2 (set A): rolling across in front of the Reichstag, left to right
	local IA0 = O + Vector3.new(-60, 0, 6)
	local I = S.tank("IS2", CFrame.lookAt(IA0, IA0 + Vector3.new(1, 0, 0)))
	if not I then return end
	local drvA = K.drive(I, K.line(IA0, IA0 + Vector3.new(400, 0, 0)), 3.2)
	local eng = K.engine(I, K.ENG.Soviet, drvA, 0.8)
	local trk = S.sound(K.ENG.Tracks, I.Base.Position, 0.5, 0.8, true, 50)
	S.every(function() if trk.Parent then trk.Parent.CFrame = CFrame.new(I.Base.Position); trk.Volume = math.min(1, drvA.v / 3) * 0.6 * S.vol end end)
	-- Soviet infantry walking alongside it
	local inf = {}
	for k = 1, 4 do
		local A = K.soldier(CFrame.new(IA0 + Vector3.new(-4 - k * 3, 0, 6 + (k % 2) * 2)), 3.0, "SU")
		if A then table.insert(inf, { A = A, off = Vector3.new(-6 - k * 3.4, 0, 5 + (k % 2) * 2), ph = rng:NextNumber(0, 6) }) end
	end
	local walk = S.every(function(dt)
		for _, f in inf do
			f.ph += dt * 6
			local p = I.Base.Position + f.off
			f.A.place(CFrame.lookAt(Vector3.new(p.X, O.Y, p.Z), Vector3.new(p.X + 1, O.Y, p.Z)) * CFrame.new(0, math.abs(math.sin(f.ph)) * 0.08, 0))
			local st = math.sin(f.ph)
			f.A.pose({ RH = A3(st * 28, 0, 0), LH = A3(-st * 28, 0, 0), RK = A3(-math.max(0, -st) * 40, 0, 0), LK = A3(-math.max(0, st) * 40, 0, 0),
				RS = A3(70, 0, -6), LS = A3(60, 20, 10), RE = A3(60, 0, 0), LE = A3(80, 0, 0), Waist = A3(8, 0, 0) })
		end
	end)

	-- ===== THE BOULEVARD (set B, 600 studs east): a wide avenue between gutted blocks; the Tiger on it =====
	local BO = O + Vector3.new(600, 0, 0)
	S.P("Avenue", Vector3.new(40, 0.1, 600), CFrame.new(BO + Vector3.new(0, 0.05, -200)), Color3.fromRGB(96, 92, 88), Enum.Material.Asphalt)
	for _, sx in { -1, 1 } do S.P("Walk", Vector3.new(6, 0.2, 600), CFrame.new(BO + Vector3.new(sx * 23, 0.1, -200)), Color3.fromRGB(130, 126, 120), Enum.Material.Pavement) end
	K.street(BO + Vector3.new(-80, 0, 80), BO + Vector3.new(80, 0, 80), Vector3.new(0, 0, -1), RUIN)
	K.street(BO + Vector3.new(-26, 0, 60), BO + Vector3.new(-26, 0, -480), Vector3.new(1, 0, 0), RUIN)
	K.street(BO + Vector3.new(26, 0, -480), BO + Vector3.new(26, 0, 60), Vector3.new(-1, 0, 0), RUIN)
	for z = 40, -460, -16 do for _, x in { -14, 14 } do
		if rng:NextNumber() < 0.7 then local t = K.deadTree(BO + Vector3.new(x + rng:NextNumber(-1, 1), 0, z), rng:NextNumber(10, 15)); K.char(t or Instance.new("Model"), 0.4) end
	end end
	for _ = 1, 16 do S.rubble(BO + Vector3.new(rng:NextNumber(-20, 20), 0, rng:NextNumber(-440, 30)), rng:NextNumber(1.2, 3), rng, COLS[rng:NextInteger(1, #COLS)]) end
	for _ = 1, 6 do K.crater(BO + Vector3.new(rng:NextNumber(-14, 14), 0, rng:NextNumber(-400, 0)), rng:NextNumber(2.5, 4), Color3.fromRGB(110, 100, 90), Color3.fromRGB(46, 40, 36)) end
	-- a barricade of overturned trams and rubble across part of the avenue behind the Tiger
	for k = 0, 4 do S.rubble(BO + Vector3.new(-16 + k * 8, 0, 34 + rng:NextNumber(-2, 2)), rng:NextNumber(2.5, 3.5), rng, COLS[rng:NextInteger(1, #COLS)]) end
	for _, z in { -60, -140, -210, -320 } do K.column(BO + Vector3.new(rng:NextNumber(-40, 40), 26, z), 5, true) end
	K.blaze(BO + Vector3.new(-30, 14, -90), 3); K.blaze(BO + Vector3.new(32, 18, -180), 3)
	local TP = BO + Vector3.new(4, 0, 0)
	local Tg = S.tank("Tiger", CFrame.lookAt(TP, TP + Vector3.new(0, 0, -1)))
	if Tg and Tg.Turret then Tg.Turret.Yaw = math.rad(-25); Tg.place() end
	local tigEng = S.sound(K.ENG.Maybach, TP + Vector3.new(0, 2, 0), 0.3, 0.7, true, 40)
	-- the IS-2's twin at the far end of the avenue (the same tank, cut into the boulevard set for this shot)
	local IB = BO + Vector3.new(-6, 0, -260)
	local I2 = S.tank("IS2", CFrame.lookAt(IB, IB + Vector3.new(0, 0, 1)))
	if I2 and I2.Turret then I2.Turret.Yaw = I2.aimYaw(I2.Turret, TP + Vector3.new(0, 2, 0)) + 0.3; I2.place() end

	-- ===== THE STREET OF WRECKS (set C, 1200 studs east): the IS-2 rolls past dead Panthers and Tigers =====
	local CO = O + Vector3.new(1200, 0, 0)
	S.P("Street", Vector3.new(24, 0.1, 500), CFrame.new(CO + Vector3.new(0, 0.05, -200)), Color3.fromRGB(96, 92, 88), Enum.Material.Asphalt)
	for _, sx in { -1, 1 } do S.P("Walk", Vector3.new(6, 0.2, 500), CFrame.new(CO + Vector3.new(sx * 15, 0.1, -200)), Color3.fromRGB(130, 126, 120), Enum.Material.Pavement) end
	K.street(CO + Vector3.new(-18, 0, 40), CO + Vector3.new(-18, 0, -440), Vector3.new(1, 0, 0), RUIN)
	K.street(CO + Vector3.new(18, 0, -440), CO + Vector3.new(18, 0, 40), Vector3.new(-1, 0, 0), RUIN)
	for _ = 1, 12 do S.rubble(CO + Vector3.new(rng:NextNumber(-14, 14) * (rng:NextNumber() < 0.5 and -1 or 1), 0, rng:NextNumber(-400, 30)), rng:NextNumber(1.2, 2.5), rng, COLS[rng:NextInteger(1, #COLS)]) end
	local WRECKS = { { "PantherG", -7, -40, 20 }, { "Tiger", 7, -80, -160 }, { "PantherA", -6, -130, -30 }, { "TigerII", 7, -185, 170 }, { "PzIVH", -7, -230, 10 }, { "Tiger", 6, -280, -20 } }
	for _, w in WRECKS do
		local p = CO + Vector3.new(w[2], 0, w[3])
		local V = S.tank(w[1], CFrame.new(p) * A3(0, w[4], 0))
		if V then
			K.char(V.Model, 0.65)
			if V.Turret then V.Turret.Yaw = math.rad(rng:NextNumber(-60, 60)); V.Turret.Pitch = -0.08; V.place() end
			if rng:NextNumber() < 0.6 then K.blaze(p + Vector3.new(0, V.Size.Y * 0.8, 0), 0.9) else K.column(p + Vector3.new(0, 4, 0), 2, true) end
		end
	end
	-- the last battle all round: kit and debris along the pavements, shell holes, the barrage and tracer over the
	-- roofs in every set
	K.battlefield({ At = O, R0 = 20, R1 = 90, Craters = 8, Debris = 30, Columns = 2, Dir = Vector3.new(0, 0, -1), Barrage = { Min = 2, Max = 5, Vol = 0.4 }, Tracers = true, Ash = false,
		Keep = function(p) return math.abs(p.Z - O.Z - 6) > 8 and p.Z > O.Z - 34 and p.Z < O.Z + 34 end })
	K.battlefield({ At = BO + Vector3.new(0, 0, -150), R0 = 0, R1 = 200, Craters = 6, Debris = 40, Columns = 0, Ash = false,
		Keep = function(p) local x = math.abs(p.X - BO.X); return x > 17 and x < 25.5 end })
	K.battlefield({ At = CO + Vector3.new(0, 0, -150), R0 = 0, R1 = 200, Craters = 6, Debris = 40, Columns = 0, Ash = false,
		Keep = function(p) local x = math.abs(p.X - CO.X); return x > 11 and x < 17.5 end })
	-- Katyusha salvos streaking over Berlin: rows of rocket trails arcing over the rooftops, a ripple of booms after
	local function salvo(at)
		task.spawn(function()
			S.sound(SND.Katyusha, (S.camCF * CFrame.new(0, 20, -40)).Position, 0.7, 1, false, 300)
			for k = 1, 16 do
				local a = at + Vector3.new(-300, 10, 120 + k * 2)
				local b = at + Vector3.new(300, 10, -260 + k * 3)
				local mid = (a + b) / 2 + Vector3.new(0, 140, 0)
				task.spawn(function()
					S.tracer(a, mid, Color3.fromRGB(255, 200, 140), 420, 0.5)
					S.tracer(mid, b, Color3.fromRGB(255, 200, 140), 420, 0.5)
					S.flash(b, 14, Color3.fromRGB(255, 180, 110), 0.15)
				end)
				task.wait(0.08)
			end
			task.wait(2.5)
			for _ = 1, 4 do S.sound(SND.Boom, (S.camCF * CFrame.new(0, 0, -60)).Position, 0.45, 0.8, false, 300); task.wait(0.25) end
		end)
	end
	local IC0 = CO + Vector3.new(0, 0, 20)
	local I3 = S.tank("IS2", CFrame.lookAt(IC0, IC0 + Vector3.new(0, 0, -1)))
	local drvC = I3 and K.drive(I3, K.line(IC0, IC0 + Vector3.new(0, 0, -400)), 0)

	local say = K.voices({
		reich = { "COMMANDER", "The Reichstag. Keep moving - the boulevard's ahead." },
		tig = { "TIGER", "Quiet... Too quiet. Where are they?" },
		tank = { "GUNNER", "Tiger! On the boulevard!" },
		fire = { "COMMANDER", "Fire!" },
		hit = { "COMMANDER", "Got him. Forward. To the end." },
	}, {
		COMMANDER = { Id = "1", Speed = 1.0, Pitch = -2 }, GUNNER = { Id = "5", Speed = 1.1, Pitch = -1 },
		TIGER = { Id = "3", Speed = 0.92, Pitch = -3, Radio = false, Vol = 1.2 },
	})

	-- 1. past the Reichstag: the camera tracks alongside the IS-2, the gutted building looming behind
	S.fov(42)
	S.focus(14, 12)
	S.fov(50)
	local trA = S.every(function()
		local b = I.Base.Position
		S.camCF = CFrame.lookAt(b + Vector3.new(10, 2.6, 26), b + Vector3.new(-14, 10, -40))
	end)
	S.unblack(1.4)
	K.card({ "BERLIN", "30 April 1945" }, 4.5)
	salvo(O + Vector3.new(0, 0, -100))
	S.wait(3.0)
	local l = say("reich")
	S.wait(math.max(4.0, l + 0.6))
	trA()
	walk()

	-- 2. the Tiger commander up in his hatch, looking round the boulevard: smoke, ruins, embers drifting
	S.slow(1)
	S.fov(58)
	S.focus(30, 30)
	local hatch = (Tg and (Tg.Base * CFrame.new(-0.6, Tg.Size.Y + 0.9, 0.8)).Position) or (TP + Vector3.new(0, 5.5, 0))
	-- the commander, head and shoulders out of the cupola, looking round; we watch over his shoulder
	local cmdr = K.soldier(CFrame.new(hatch - Vector3.new(0, 2.5, 0)), 3.0, "DE")
	local look = 0
	local lookStop = S.every(function(dt)
		look += dt
		local yaw = math.sin(look * 0.6) * 0.9 - 0.35
		local pitch = math.sin(look * 0.9) * 0.04 - 0.05
		local head = CFrame.new(hatch) * CFrame.Angles(0, yaw, 0)
		if cmdr then
			cmdr.place(CFrame.new(hatch - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, yaw * 0.4, 0))
			cmdr.pose({ Neck = CFrame.Angles(0, yaw * 0.6, 0), LS = A3(40, 0, 20), RS = A3(40, 0, -20), LE = A3(60, 0, 0), RE = A3(60, 0, 0) })
		end
		S.camCF = head * CFrame.new(0.9, 0.35, 2.4) * CFrame.Angles(pitch, 0, 0) * CFrame.new(math.sin(look * 1.7) * 0.03, math.sin(look * 2.3) * 0.03, 0)
	end)
	l = say("tig")
	S.wait(math.max(4.2, l + 1.4))
	lookStop()
	-- (his gaze settles down the avenue... a dark shape at the far end - the IS-2 already laid on him)
	local downAv = CFrame.lookAt(hatch, IB + Vector3.new(0, 2.5, 0))
	S.camCF = downAv
	S.fov(24, 1.4)
	S.wait(1.6)
	-- 3. the IS-2 fires: flash at the far end of the avenue -> the Tiger erupts
	if I2 then
		S.fov(18)
		S.focus(60, 40)
		local i2p = I2.Base.Position
		S.camCF = CFrame.lookAt(i2p + Vector3.new(-9, 2.6, -16), i2p + Vector3.new(4, 2.6, 30))
		l = say("fire")
		S.wait(l * 0.5)
		local mp = K.fire(I2, 122, { K = 2.2, Rock = 1.2 })
		S.wait(0.12)
		task.spawn(function() S.tracer(mp, TP + Vector3.new(0, 2, 0), Color3.fromRGB(255, 140, 80), 900, 0.5) end)
		S.wait(0.15)
	end
	S.fov(40)
	S.focus(30, 20)
	S.camCF = CFrame.lookAt(TP + Vector3.new(-14, 3, -22), TP + Vector3.new(0, 3, 0))
	S.wait(0.12)
	if Tg then K.kill(Tg) end
	if cmdr and cmdr.Model then cmdr.Model:Destroy(); cmdr = nil end
	tigEng:Stop()
	S.wait(2.6)
	-- 4. high above the IS-2: it rolls on past the dead Panthers and Tigers, the city burning round it
	if I3 and drvC then
		drvC.want = 3.4; drvC.acc = 1.4
		S.fov(48)
		S.focus(30, 40)
		local trC = S.every(function()
			local b = I3.Base.Position
			S.camCF = CFrame.lookAt(b + Vector3.new(4, 18, 12), b + Vector3.new(0, 0, -22))
		end)
		l = say("hit")
		task.delay(2, function() salvo(CO + Vector3.new(0, 0, -200)) end)
		S.wait(math.max(7.5, l + 2))
		trC()
	end
	S.black(1.2)
	K.silence()
	S.wait(0.4)
end

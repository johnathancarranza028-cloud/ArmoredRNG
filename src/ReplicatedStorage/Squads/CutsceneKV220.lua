local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	KV-220 - "Straight from the factory". Leningrad, October 1941. The front was a few kilometres from the Kirov
	Works: the one KV-220 - a stretched KV with an 85 mm gun and 100 mm of armour - went from the factory yard
	straight into the fighting.
	First snow on a shattered village street at dusk. A Panzer III fires - the round smacks off the turret and spins
	away, and through the smoke comes the KV-220. It keeps coming. A second round, a third - sparks and nothing.
	The 85 swings round and fires: the Panzer III brews up. An assault gun in a barn - it fires, it bounces - the
	KV-220 goes straight through the fence at it and fires again. Then on into the burning village.
	It went to the front from the factory gate. It did not come back.
	No music, no voices (subtitles only). Foliage is the real tree models, never balls.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1941)
	local E = require(script.Parent.CutsceneExtras)(S, X, K)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local at = E.at

	S.light({ ClockTime = 16.6, Brightness = 1.0, Ambient = Color3.fromRGB(104, 106, 116), OutdoorAmbient = Color3.fromRGB(134, 138, 152),
		FogColor = Color3.fromRGB(150, 154, 166), FogStart = 50, FogEnd = 480, ExposureCompensation = 0.3, GeographicLatitude = 60,
		Atmosphere = { Density = 0.42, Color = Color3.fromRGB(176, 180, 192), Decay = Color3.fromRGB(110, 104, 110), Haze = 2.2, Glare = 0, Offset = 0.06 } })
	S.grade({ Contrast = 0.2, Saturation = -0.32, Tint = Color3.fromRGB(236, 240, 255) })
	S.overcast(Color3.fromRGB(130, 134, 146), 130)
	local SNOW = Color3.fromRGB(214, 218, 226)
	K.ground(SNOW, Enum.Material.Snow)
	S.groundAt = function() return O.Y end
	K.snowfall(260, 0.14)
	S.sound(SND.Wind, at(0, 6, 0), 0.4, 0.8, true, 300)

	-- the village street runs along -Z: wooden izbas, burnt and smoking, fences, birches
	S.P("Road", Vector3.new(10, 0.1, 220), CFrame.new(at(0, 0.05, -80)), Color3.fromRGB(150, 146, 140), Enum.Material.Snow).CastShadow = false
	for _, sx in { -2, 2 } do S.P("Rut", Vector3.new(1, 0.12, 220), CFrame.new(at(sx, 0.07, -80)), Color3.fromRGB(110, 102, 94), Enum.Material.Mud).CastShadow = false end
	local WOOD = Color3.fromRGB(96, 78, 58)
	local BZ = -70
	for k = 0, 7 do
		for _, sx in { -1, 1 } do
			local z = 10 - k * 24 + rng:NextNumber(-3, 3)
			local burnt = rng:NextNumber() < 0.5
			-- (the barn stands on the right further down: no house there)
			if sx > 0 and z < -48 and z > -92 then continue end
			pcall(S.house, CFrame.new(at(sx * 17, 0, z)) * A3(0, sx > 0 and -90 or 90, 0), 10, 8, 4.5, rng, { Wall = burnt and Color3.fromRGB(50, 44, 40) or WOOD, Roof = Color3.fromRGB(210, 214, 222), Snow = true, Ruined = burnt })
			if burnt and rng:NextNumber() < 0.6 then K.blaze(at(sx * 17, 3, z), rng:NextNumber(1.5, 2.6)) end
			-- a picket fence along the street
			for f = -4, 4 do S.P("Paling", Vector3.new(0.12, 1.3, 0.12), CFrame.new(at(sx * 9.5, 0.65, z + f * 1.2)) * A3(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6)), WOOD, Enum.Material.Wood) end
		end
	end
	for _ = 1, 40 do
		local x = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(24, 90)
		K.prop(rng:NextNumber() < 0.6 and "Birch" .. rng:NextInteger(1, 6) or "SnowPine", at(x, 0, rng:NextNumber(-200, 40)), rng:NextNumber(18, 30), 3)
	end
	K.battlefield({ At = at(0, 0, -60), R0 = 8, R1 = 90, Craters = 10, Debris = 20, Columns = 4, Dir = Vector3.new(0, 0, -1),
		Barrage = { Min = 3, Max = 7, Vol = 0.4 }, Tracers = true, Snow = true,
		Keep = function(p) return math.abs(p.X - O.X) > 6 end })
	K.horizon(SNOW, Enum.Material.Snow, 0, { HR0 = 400, HR1 = 600, FarmN = 2 })
	-- a barn on the right further down, its doors open: an assault gun waits inside
	S.P("BarnWallL", Vector3.new(0.6, 6, 12), CFrame.new(at(12, 3, BZ)), WOOD, Enum.Material.WoodPlanks)
	S.P("BarnWallR", Vector3.new(0.6, 6, 12), CFrame.new(at(24, 3, BZ)), WOOD, Enum.Material.WoodPlanks)
	S.P("BarnBack", Vector3.new(12, 6, 0.6), CFrame.new(at(18, 3, BZ - 6)), WOOD, Enum.Material.WoodPlanks)
	for f = -6, 6 do S.P("Paling", Vector3.new(0.12, 1.3, 0.12), CFrame.new(at(9.5, 0.65, BZ + 12 + f * 1.2)) * A3(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6)), WOOD, Enum.Material.Wood) end
	for _, s2 in { -1, 1 } do S.P("BarnRoof", Vector3.new(7.4, 0.3, 13), CFrame.new(at(18 + s2 * 3.2, 7.4, BZ)) * A3(0, 0, -s2 * 34), Color3.fromRGB(214, 218, 226), Enum.Material.Snow) end

	-- ======================================== THE TANKS ========================================
	local path, PL = E.path({ at(-1, 0, 40), at(0, 0, 10), at(0, 0, -30), at(3, 0, -48), at(9, 0, -60) })
	local T = S.tank("KV220", path(0))
	if not T then return end
	local drv = K.drive(T, path, 0)
	drv.want = 0
	local P3P = at(-6, 0, -120)
	local P3 = S.tank("PzIIIJ1", CFrame.lookAt(P3P, P3P + Vector3.new(0.15, 0, 1)))
	local SGP = at(18, 0, BZ - 1)
	local SG = S.tank("StuG", CFrame.lookAt(SGP, at(4, 0, -40)))
	local function muzzle(V, fallback) return V and select(1, V.muzzle(V.Turret)) or fallback end

	local say = K.voices({
		go = { "COMMANDER", "Driver, forward. Don't stop." },
		hit = { "GUNNER", "Hit on the turret - nothing! It didn't go through!" },
		pz = { "COMMANDER", "Panzer, twelve o'clock. Fire!" },
		barn = { "DRIVER", "Assault gun - in the barn, right!" },
		ram = { "COMMANDER", "Through the fence. Get on top of it." },
	}, {})

	-- 1. (0-5) the street in the snow at dusk; a Panzer III fires - the round rings off something in the smoke
	S.fov(50)
	S.focus(30, 40)
	local c0 = at(5, 1.4, -20)
	S.camCF = CFrame.lookAt(c0, at(0, 3, 20))
	S.unblack(0.8)
	K.card({ "THE LENINGRAD FRONT", "October 1941" }, 3.2)
	S.smoke(at(0, 2, 18), 40, 5, Color3.fromRGB(170, 170, 176), 2, 8, Vector3.yAxis, 120)
	drv.s = 4; drv.want = 2.6; drv.acc = 1.4
	S.wait(1.4)
	K.bounce(T, muzzle(P3, P3P + Vector3.new(0, 2, 0)), Vector3.new(0.4, T.Size.Y * 0.78, -T.Size.Z * 0.2), { Cal = 50, K = 0.8, Dent = true })
	local stopC = E.watch(c0, T, Vector3.new(0, 2.6, 0))
	S.wait(1.8)
	local l = say("hit")
	S.wait(0.9)
	stopC()

	-- 2. (5-12) alongside it, low: the hull huge in frame, tracer and rounds glancing off
	S.fov(44)
	S.focus(9, 7)
	local side = E.ride(T, Vector3.new(-7.5, 1.4, -3), Vector3.new(0, 2.4, 1))
	say("go")
	local mgOn = true
	SCN.spawn(function()
		local mg = at(-14, 3.5, -40)
		while mgOn and S.folder.Parent do
			S.sound(SND.MG, mg, 0.5, 1.2, false, 120)
			for _ = 1, 9 do
				if not mgOn then break end
				local aim = (T.Base * CFrame.new(rng:NextNumber(-1.5, 1.5), rng:NextNumber(1, T.Size.Y * 0.9), rng:NextNumber(-3, 3))).Position
				SCN.spawn(S.tracer, mg, aim, Color3.fromRGB(255, 120, 80), 700, 0.12)
				SCN.delay(0.08, function() if S.mgHit then pcall(S.mgHit, T.Model, mg, aim, SNOW) end end)
				S.mgFlash(mg, (aim - mg).Unit, 0.5)
				task.wait(0.07)
			end
			task.wait(rng:NextNumber(0.4, 0.9))
		end
	end)
	S.wait(1.2)
	K.bounce(T, muzzle(P3, P3P + Vector3.new(0, 2, 0)), Vector3.new(-0.8, T.Size.Y * 0.4, -T.Size.Z * 0.46), { Cal = 50, K = 0.8, Dent = true })
	S.wait(1.6)
	K.bounce(T, muzzle(P3, P3P + Vector3.new(0, 2, 0)), Vector3.new(0.9, T.Size.Y * 0.55, -T.Size.Z * 0.44), { Cal = 50, K = 0.8, Dent = true })
	S.wait(1.8)
	side()

	-- 3. (12-18) it halts; the 85 comes round; fires; the Panzer III brews up
	drv.want = 0; drv.acc = 4
	local pzAim = P3 and (P3.Base * CFrame.new(0, 1.6, 0)).Position or P3P
	l = say("pz")
	S.fov(36)
	S.focus(60, 70)
	local ov = E.ride(T, Vector3.new(0.6, T.Size.Y + 2.4, 8.5), Vector3.new(-0.6, 1.4, -40))
	if T.Turret then K.traverse(T, pzAim, 0.6) end
	S.wait(2.2)
	K.fire(T, 85, { K = 1.2 })
	local mp = T.muzzle(T.Turret)
	SCN.spawn(function() S.tracer(mp, pzAim, Color3.fromRGB(255, 160, 90), 700, 0.3); if P3 then pcall(K.penetrate, P3, mp); S.wait(0.4); K.kill(P3) end end)
	S.wait(2.6)
	ov()

	-- 4. (18-25) the assault gun in the barn fires - bounce - and the KV-220 goes straight at it through the fence
	mgOn = false
	local sgM = muzzle(SG, SGP + Vector3.new(0, 1.8, 0))
	S.fov(48)
	S.focus(14, 14)
	drv.s = PL - 34; drv.v = 2; drv.want = 2
	T.place(path(drv.s))
	local bp = at(21.5, 3.0, BZ - 4)
	S.camCF = CFrame.lookAt(bp, T.Base.Position + Vector3.new(0, 2, 0))
	local stopB0 = E.watch(bp, T, Vector3.new(0, 2, 0))
	l = say("barn")
	S.wait(0.8)
	E.gunFlash(sgM, (T.Base.Position - sgM).Unit, 0.9)
	S.sound(SND.G75s, sgM, 1, 1, false, 200)
	K.bounce(T, sgM, Vector3.new(0.4, T.Size.Y * 0.8, -T.Size.Z * 0.18), { Cal = 75, K = 0, Blast = false, Dent = true })
	S.wait(0.8)
	say("ram")
	drv.want = 4.5; drv.acc = 3
	if T.Turret then K.traverse(T, function() return SGP + Vector3.new(0, 1.6, 0) end, 0.7) end
	stopB0()
	local stopB = E.watch(bp, T, Vector3.new(0, 2.2, 0))
	-- (the fence palings go flying where it crosses them)
	S.every(function()
		for _, p in S.folder:GetChildren() do
			if p.Name == "Paling" and not p:GetAttribute("Down") then
				local l2 = T.Base:PointToObjectSpace(p.Position)
				if math.abs(l2.X) < T.Size.X / 2 + 0.4 and math.abs(l2.Z) < T.Size.Z / 2 then
					p:SetAttribute("Down", true)
					p.CFrame = CFrame.new(p.Position.X, O.Y + 0.1, p.Position.Z) * A3(90, rng:NextNumber(0, 180), 0)
					S.smoke(p.Position, 4, 0.6, SNOW, 2, 1, Vector3.yAxis, 70)
				end
			end
		end
	end)
	local tr = 0
	while drv.s < PL - 6 and tr < 3.3 do S.wait(0.05); tr += 0.05 end
	drv.want = 0; drv.acc = 6
	S.wait(0.4)
	K.fire(T, 85, { K = 1.2 })
	mp = T.muzzle(T.Turret)
	SCN.spawn(function() S.tracer(mp, SGP + Vector3.new(0, 1.6, 0), Color3.fromRGB(255, 160, 90), 700, 0.3); if SG then pcall(K.penetrate, SG, mp); S.wait(0.3); K.kill(SG) end end)
	S.wait(0.25)
	stopB()
	-- (cut outside: the barn going up behind the KV-220, from across the street)
	local xp = (T.Base * CFrame.new(-5.5, 4.2, 11)).Position
	S.fov(50)
	S.focus(16, 20)
	S.camCF = CFrame.lookAt(xp, SGP + Vector3.new(-2, 2.5, 0))
	S.wait(2.0)

	-- 5. (25-31) on into the burning village, the snow coming down
	drv.want = 3; drv.acc = 2
	S.fov(46)
	S.focus(16, 30)
	local e0 = (T.Base * CFrame.new(-3, 1.6, 12)).Position
	local stopE = S.every(function() S.camCF = CFrame.lookAt(e0, T.Base.Position + Vector3.new(0, 2.6, 0)) end)
	S.wait(1.0)
	K.card({ "One KV-220 was built.", "It went to the front from the factory gate." }, 3.4)
	S.wait(3.6)
	S.black(0.8)
	stopE()
	K.silence()
	S.wait(0.3)
end

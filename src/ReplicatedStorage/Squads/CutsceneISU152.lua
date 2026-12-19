local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	ISU-152 "Zveroboy" - the beast-killer. Kursk salient, July 1943, late afternoon. A Tiger burns in a wheat field,
	turret skewed, ammunition cooking off. The camera pulls back along the line of the shot... over the wheat,
	into the treeline, past a smoking muzzle brake: the ISU-152 that killed it, dug in among the bushes.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 152)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 17.4, Brightness = 2.4, Ambient = Color3.fromRGB(96, 84, 70), OutdoorAmbient = Color3.fromRGB(150, 132, 108),
		FogColor = Color3.fromRGB(206, 186, 150), FogStart = 220, FogEnd = 1500, ExposureCompensation = 0, GeographicLatitude = 51,
		Atmosphere = { Density = 0.24, Color = Color3.fromRGB(220, 196, 160), Decay = Color3.fromRGB(150, 110, 80), Haze = 1.0, Glare = 0.5, Offset = 0.1 } })
	S.grade({ Contrast = 0.16, Saturation = -0.05, Tint = Color3.fromRGB(255, 236, 210) })
	K.ground(Color3.fromRGB(98, 108, 58))
	S.groundAt = function() return O.Y end

	-- THE FIELD: ripe wheat from the treeline out to the far hedges; a cart track across it
	local TIG = Vector3.new(4, 0, -118)
	K.wheat(-160, 160, -320, -9, function(x, z)
		-- stalks where the camera can see them close: along the line of the shot and round the Tiger
		local dT = (Vector3.new(x, 0, z) - TIG).Magnitude
		return dT > 9.5 and ((math.abs(x - 2) < 26 and z > -140) or dT < 34)
	end, 2.0)
	-- (the field's edge by the trees is ragged, not a ruled wall of stalks: tufts straggling out into the verge,
	-- shorter and thinner the further they stray, with weeds and thistles among them)
	for x = -48, 48, 3.0 do
		for k = 1, 1 do
			local z = -9 + rng:NextNumber(0, 1) ^ 1.6 * 6 * (k == 1 and 1 or 0.5)
			local h = 2.6 * (1 - (z + 9) / 9) * rng:NextNumber(0.75, 1.05)
			if rng:NextNumber() < 0.8 then K.prop("WheatTile", O + Vector3.new(x + rng:NextNumber(-1, 1), 0, z), math.max(1.2, h)) end
		end
		if rng:NextNumber() < 0.3 then K.weed(O + Vector3.new(x + rng:NextNumber(-1, 1), 0, rng:NextNumber(-9, -5)), rng:NextNumber(1.6, 2.6)) end
	end
	S.P("Track", Vector3.new(6, 0.08, 340), CFrame.new(O + Vector3.new(-60, 0.07, -150)) * A3(0, 12, 0), Color3.fromRGB(120, 100, 72), Enum.Material.Ground)
	-- the far side: a line of poplars, a village with a burning barn, the battle rolling on beyond the horizon
	K.wood(-300, 300, -360, -330, 40, { h = { 26, 38 } })
	S.house(CFrame.new(O + Vector3.new(120, 0, -300)) * A3(0, 20, 0), 14, 8, 5, rng, { Wall = Color3.fromRGB(200, 190, 170), Roof = Color3.fromRGB(150, 120, 80), RoofMat = Enum.Material.Grass })
	S.house(CFrame.new(O + Vector3.new(146, 0, -310)) * A3(0, -10, 0), 12, 7, 4.5, rng, { Wall = Color3.fromRGB(190, 180, 160), Ruined = true })
	K.blaze(O + Vector3.new(146, 3, -310), 3)
	S.onionChurch(CFrame.new(O + Vector3.new(170, 0, -340)), Color3.fromRGB(214, 206, 190))
	S.distantWar(O + Vector3.new(0, 0, -200), 520, 7, rng, 200, 340)
	for _, p in { Vector3.new(-120, 0, -330), Vector3.new(60, 0, -420), Vector3.new(-220, 0, -380) } do K.column(O + p, 7, true) end

	-- the battlefield: shell holes torn in the wheat, a burnt-out T-34 and a Panzer IV from the morning's
	-- attack, a barrage walking along the horizon, tracer arcing over the far hedges
	K.battlefield({ At = O + Vector3.new(0, 0, -150), R0 = 10, R1 = 150, Craters = 26, Debris = 24, Wrecks = { "T34", "PzIVH", "T34_1943" }, Columns = 4,
		Dir = Vector3.new(0, 0, -1), Barrage = { Min = 1.8, Max = 4.5, Vol = 0.45 }, Tracers = true, Ash = true,
		Keep = function(p) local x, z = p.X - O.X, p.Z - O.Z; return math.abs(x - 3) > 18 and (p - (O + TIG)).Magnitude > 16 and z < -20 end })
	-- THE TIGER, knocked out: broadside, turret slewed round, gun drooping, burning from the engine deck
	local T = S.tank("Tiger", CFrame.lookAt(O + TIG, O + TIG + Vector3.new(1, 0, 0.25)))
	if T then
		K.char(T.Model, 0.6)
		if T.Turret then T.Turret.Yaw = math.rad(38); T.Turret.Pitch = -0.08; T.place() end
		-- the hole: a black scar on the hull side where the 152 mm round went in
		S.P("Hole", Vector3.new(0.2, 1.6, 1.6), T.Base * CFrame.new(-T.Size.X * 0.5 - 0.05, T.Size.Y * 0.32, 0.4) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(10, 8, 8), Enum.Material.Slate, Enum.PartType.Cylinder)
		local deck = (T.Base * CFrame.new(0, T.Size.Y * 0.62, T.Size.Z * 0.28)).Position
		K.blaze(deck, 1.3)
		-- the wheat round it flattened and scorched
		-- (a ragged patch built of many small overlapping blotches - darkest by the hull, thinning out into the
		-- crop - and flattened, blackened stalks lying in it; never one hard-edged disc)
		for b = 1, 34 do
			local a, rr = rng:NextNumber(0, 6.28), rng:NextNumber(0, 1) ^ 0.7
			local dist = rr * 9
			local r = rng:NextNumber(0.9, 2.4) * (1.2 - rr * 0.5)
			local q = O + TIG + Vector3.new(math.cos(a) * dist * 1.3, 0.04 + b * 0.002, math.sin(a) * dist)
			local d = S.P("Burnt", Vector3.new(0.05, r * 2, r * 2 * rng:NextNumber(0.5, 1)), CFrame.new(q) * A3(0, rng:NextNumber(0, 180), 90), Color3.fromRGB(34, 30, 26):Lerp(Color3.fromRGB(104, 88, 60), rr), Enum.Material.Ground, Enum.PartType.Cylinder)
			d.CastShadow = false; d.Transparency = 0.2 + rr * 0.55
		end
		for _ = 1, 60 do
			local a, dist = rng:NextNumber(0, 6.28), rng:NextNumber(4, 10)
			local q = O + TIG + Vector3.new(math.cos(a) * dist * 1.3, 0.1, math.sin(a) * dist)
			S.P("Stalk", Vector3.new(0.06, 0.06, rng:NextNumber(1.4, 2.6)), CFrame.new(q) * A3(rng:NextNumber(-6, 6), rng:NextNumber(0, 180), 0), Color3.fromRGB(60, 50, 36):Lerp(Color3.fromRGB(170, 140, 70), rng:NextNumber()), Enum.Material.Wood).CastShadow = false
		end
		-- the furrow it ploughed through the wheat before it stopped
		S.P("Furrow", Vector3.new(5, 0.05, 30), CFrame.lookAt(O + TIG + Vector3.new(0, 0.04, 0), O + TIG - Vector3.new(1, 0, 0.25)) * CFrame.new(0, 0, -15), Color3.fromRGB(110, 92, 60), Enum.Material.Ground).CastShadow = false
		-- the ammunition cooking off: pops of flame and sparks out of the hatches
		local pop = 0.6
		S.every(function(dt)
			pop -= dt
			if pop > 0 then return end
			pop = rng:NextNumber(0.5, 1.6)
			local q = (T.Base * CFrame.new(rng:NextNumber(-1, 1), T.Size.Y * 0.85, rng:NextNumber(-1.2, 0.8))).Position
			S.flash(q, 4, Color3.fromRGB(255, 200, 120), 0.08)
			S.sparks(q, Vector3.yAxis, 18, 30)
			S.sound(SND.Clang, q, 0.25, 1.6, false, 120)
		end)
	end
	local fireSnd = S.sound(K.ENG.Fire, O + TIG + Vector3.new(0, 3, 0), 0.6, 1, true, 60)

	-- THE TREELINE and the ISU-152 dug in among the bushes, the hull nosed in under the branches
	local ISU = O + Vector3.new(0, 0, 2)
	K.wood(-200, 200, 14, 70, 110, { h = { 24, 34 }, under = 0.4, keep = function(x, z) return math.abs(x) > 9 or z > 26 end })
	for _ = 1, 70 do
		local x = rng:NextNumber(-200, 200)
		if math.abs(x) > 3.5 then
			local r = rng:NextNumber()
			local p = O + Vector3.new(x, 0, rng:NextNumber(-6, 10))
			if r < 0.55 then K.bush(p, rng:NextNumber(4.5, 6.5)) elseif r < 0.8 then K.smallTree(p, rng:NextNumber(9, 13)) else K.weed(p + Vector3.new(0, 0, -3), rng:NextNumber(2.5, 3.6)) end
		end
	end
	local I = S.tank("ISU152", CFrame.lookAt(ISU, ISU + Vector3.new(0.02, 0, -1)))
	-- branches cut and laid over the hull, bushes pulled close round the nose
	if I then
		-- (a few, at the back of the roof: enough to say "hidden in the trees" without hiding what it is)
		for k = 1, 3 do
			local sx = (k % 2 == 0) and 1 or -1
			local lp = Vector3.new(sx * I.Size.X * rng:NextNumber(0.25, 0.4), I.Size.Y * rng:NextNumber(0.75, 0.85), I.Size.Z * rng:NextNumber(0.3, 0.45))
			local sh = S.prop("Shrub" .. rng:NextInteger(3, 6), I.Base * CFrame.new(lp) * CFrame.Angles(math.rad(rng:NextNumber(-25, 25)), rng:NextNumber(0, 6.28), math.rad(sx * rng:NextNumber(10, 30))), rng:NextNumber(1.5, 2.1))
			-- (the cut branches ride on the hull when it swings round)
			if sh then I.__carry = I.__carry or {}; table.insert(I.__carry, { sh, I.Base:ToObjectSpace(sh:GetPivot()) }) end
		end
		for _, sx in { -1, 1 } do K.bush(ISU + Vector3.new(sx * (I.Size.X * 0.5 + 1.2), 0, -I.Size.Z * 0.3), rng:NextNumber(3.6, 4.6)) end
	end
	-- the muzzle still breathing smoke from the shot
	local mp, md = Vector3.zero, Vector3.new(0, 0, -1)
	if I then mp, md = I.muzzle(I.Turret) end
	local wisp = S.smoke(mp, 0, 0.25, Color3.fromRGB(176, 170, 160), 1.2, 4, (md + Vector3.new(0, 0.6, 0)).Unit, 25)
	wisp.Rate = 4; wisp.Enabled = true; wisp.Transparency = S.NS(0, 0.4, 0.6, 0.75, 1, 1)
	local wk = wisp.Parent:Clone(); wisp.Parent:Destroy(); wk.Parent = S.folder; wk:FindFirstChildOfClass("ParticleEmitter").Enabled = true
	-- spent case thrown out on the grass beside the hull
	if I then S.P("Case", Vector3.new(2.2, 0.62, 0.62), I.Base * CFrame.new(I.Size.X * 0.5 + 1.2, 0.3, I.Size.Z * 0.3) * A3(0, 70, 0), Color3.fromRGB(176, 136, 70), Enum.Material.Metal, Enum.PartType.Cylinder) end

	local say = K.voices({
		hit = { "COMMANDER", "Direct hit. He's burning." },
		third = { "GUNNER", "That's the third one today." },
		load = { "COMMANDER", "Load! Another one in the trees, left." },
		up = { "LOADER", "Loaded!" },
	}, {
		COMMANDER = { Id = "1", Speed = 1.0, Pitch = -2 }, GUNNER = { Id = "5", Speed = 1.05, Pitch = -1 }, LOADER = { Id = "7", Speed = 1.15, Pitch = 0 },
	})
	local idle = S.sound(K.ENG.SovietDiesel, ISU + Vector3.new(0, 2, 2), 0.18, 0.8, true, 40)

	-- 1. over the wheat, low, toward the burning Tiger
	S.fov(40)
	S.focus(20, 14)
	local tPos = O + TIG + Vector3.new(0, 3, 0)
	local c0 = CFrame.lookAt(O + Vector3.new(22, 3.6, -96), tPos)
	local c1 = CFrame.lookAt(O + Vector3.new(15, 3.2, -103), tPos + Vector3.new(0, 0.6, 0))
	S.camCF = c0
	S.unblack(1.4)
	K.card({ "KURSK SALIENT", "July 1943" }, 3.8)
	SCN.spawn(function() S.camMove(c0, c1, 4.5, "out") end)
	S.wait(4.2)
	-- 2. pull back along the line of the shot: over the wheat, the Tiger shrinking behind it, into the trees
	S.focus(70, 60)
	local path = {
		CFrame.lookAt(O + Vector3.new(13, 3.4, -100), tPos),
		CFrame.lookAt(O + Vector3.new(5, 3.6, -55), tPos),
		CFrame.lookAt(O + Vector3.new(1.6, 3.2, -12), tPos),
		CFrame.lookAt(mp + Vector3.new(-0.35, 0.8, 4.4), tPos + Vector3.new(-1, -1.2, 0)),
	}
	local T2 = 4.6
	local t = 0
	S.fov(40, 5)
	while t < T2 do
		t += game:GetService("RunService").RenderStepped:Wait() * S.speed()
		local k = math.min(1, t / T2)
		k = k * k * (3 - 2 * k)
		local f = k * (#path - 1)
		local i = math.min(#path - 1, math.floor(f) + 1)
		local a, b = path[i], path[i + 1]
		local u = f - (i - 1)
		S.camCF = a:Lerp(b, u)
	end
	-- 3. the ISU-152: the muzzle brake breathing smoke, the crew's voices from inside
	-- (the muzzle brake sits in the shade under the trees: a soft warm light off the field side so its steel and
	--  the slots read, not a black cut-out)
	do
		-- (and the gun's own steel a shade lighter: its texture is near-black, and in the shade it read as a hole)
		if I and I.Turret then for _, e in I.Turret.GunParts do if e[1]:IsA("MeshPart") then e[1].TextureID = ""; e[1].Color = Color3.fromRGB(84, 92, 66); e[1].Material = Enum.Material.Metal end end end
		local mf = S.P("MuzzleFill", Vector3.new(0.2, 0.2, 0.2), CFrame.new(mp + Vector3.new(2.2, 0.9, -1.2)), Color3.new(1, 1, 1))
		mf.Transparency = 1; mf.CastShadow = false
		local l = Instance.new("PointLight"); l.Range = 9; l.Brightness = 6; l.Color = Color3.fromRGB(255, 224, 180); l.Shadows = false; l.Parent = mf
	end
	S.focus(7, 4)
	S.wait(0.4)
	local l = say("hit")
	S.wait(l + 0.3)
	-- in close on the muzzle brake, the smoke curling out of it, the burning Tiger soft beyond
	local m0 = CFrame.lookAt(mp + Vector3.new(1.9, 0.5, 0.9), mp + md * 0.2)
	local m1 = CFrame.lookAt(mp + Vector3.new(1.4, 0.35, -0.5), mp)
	S.fov(34)
	SCN.spawn(function() S.camMove(m0, m1, 4.5, "linear") end)
	S.focus(1.8, 1.2)
	l = say("third")
	S.wait(l + 0.4)
	l = say("load")
	S.wait(l * 0.8)
	-- the breech: the loader rams a round, the hull settles
	S.sound(SND.Clang, ISU + Vector3.new(0, 2, 0), 0.6, 0.8, false, 40)
	SCN.delay(0.5, function() S.sound(SND.Clang, ISU + Vector3.new(0, 2, 0), 0.5, 1.1, false, 40) end)
	-- ANOTHER ONE: a second Tiger noses out of the poplars far across the field
	local T2p = O + Vector3.new(-70, 0, -200)
	local Tg2 = S.tank("Tiger", CFrame.lookAt(T2p, T2p + Vector3.new(0.5, 0, 1)))
	local d2 = Tg2 and K.drive(Tg2, K.line(T2p, T2p + Vector3.new(0.5, 0, 1).Unit * 200), 2.2)
	S.wait(0.9)
	say("up")
	-- the beast-killer can't swing its gun more than a few degrees: the driver slews the whole hull round on
	-- its tracks, crushing the bushes, until the gunner can lay on it
	-- (it sits in the shade of the trees: a warm fill light from the field side, and the exposure opened up, so
	--  the hull reads clearly as it swings round - the whole shape, the casemate, the big gun)
	local fill = S.P("FillLight", Vector3.new(0.2, 0.2, 0.2), CFrame.new(ISU + Vector3.new(-3, 4.6, -3.5)), Color3.new(1, 1, 1))
	fill.Transparency = 1; fill.CastShadow = false
	local fl = Instance.new("PointLight"); fl.Range = 11; fl.Brightness = 1.8; fl.Color = Color3.fromRGB(255, 226, 186); fl.Shadows = false; fl.Parent = fill
	local fill2 = S.P("FillLight", Vector3.new(0.2, 0.2, 0.2), CFrame.new(ISU + Vector3.new(3, 4, -2.5)), Color3.new(1, 1, 1))
	fill2.Transparency = 1; fill2.CastShadow = false
	local fl2 = Instance.new("PointLight"); fl2.Range = 9; fl2.Brightness = 1.0; fl2.Color = Color3.fromRGB(200, 210, 230); fl2.Shadows = false; fl2.Parent = fill2
	local Lt = game:GetService("Lighting")
	local exp0 = Lt.ExposureCompensation
	SCN.tween(Lt, TweenInfo.new(0.6), { ExposureCompensation = exp0 + 0.3 })
	-- (from up the edge of the field, above the wheat, three-quarters on: the whole hull in view as it swings)
	local w0 = CFrame.lookAt(ISU + Vector3.new(-7, 5.2, -6.5), ISU + Vector3.new(0, 1.2, -0.5))
	local w1 = CFrame.lookAt(ISU + Vector3.new(-8, 5.6, -7.5), ISU + Vector3.new(0, 1.1, -0.5))
	-- (nothing between the lens and the hull: the bushes and wheat on that line are taken out for this shot)
	do
		local from, to = w0.Position, ISU + Vector3.new(0, 1.2, 0)
		local ab = to - from
		local keep = {}
		if I then keep[I.Model] = true; for _, c in I.__carry or {} do keep[c[1]] = true end end
		for _, p in S.folder:GetDescendants() do
			if p:IsA("BasePart") then
				local skip = false
				for m in keep do if p:IsDescendantOf(m) or p == m then skip = true break end end
				if not skip then
					local t = math.clamp((p.Position - from):Dot(ab) / ab:Dot(ab), 0, 1)
					if t < 0.82 and (from + ab * t - p.Position).Magnitude < 2.2 + p.Size.Magnitude * 0.3 then p.LocalTransparencyModifier = 1 end
				end
			end
		end
	end
	S.fov(40)
	S.focus(11, 7)
	SCN.spawn(function() S.camMove(w0, w1, 3, "linear") end)
	idle.Volume = 0.35 * S.vol; idle.PlaybackSpeed = 1.0
	local done = I and Tg2 and select(1, K.traverse(I, function() return Tg2.Base.Position + Vector3.new(0, 2, 0) end, 0.25, I.Turret))
	S.wait(2.0)
	-- the telephoto across the wheat: the second Tiger, rolling, unaware
	if Tg2 then
		S.fov(9); S.focus(220, 80)
		SCN.tween(Lt, TweenInfo.new(0.4), { ExposureCompensation = exp0 })
		local tele = S.every(function() S.camCF = CFrame.lookAt(ISU + Vector3.new(-2, 3.2, -6), Tg2.Base.Position + Vector3.new(0, 2.2, 0)) end)
		S.wait(1.8)
		tele()
	end
	-- FIRE: 152 mm. The ground jumps, dust and leaves blown out of the bushes, the hull slams back
	Lt.ExposureCompensation = exp0
	S.fov(30); S.focus(9, 6)
	S.camCF = CFrame.lookAt(ISU + Vector3.new(7, 1.4, -11), ISU + Vector3.new(-1, 1.8, -6))
	S.wait(0.3)
	if I then
		local fm = K.fire(I, 152, { K = 2.2, Rock = 1.2, Smoke = 1.0, Boom = true })
		S.sound(SND.Tail, fm, 1, 0.8, false, 800)
		S.debris(fm + Vector3.new(0, -1, 0), 30, Color3.fromRGB(90, 110, 50), Enum.Material.Grass, 25, 0.5, 0.5)
		S.shake = 2.2
		S.wait(0.9)
		-- across the field, the Tiger simply comes apart
		if Tg2 then
			if d2 then d2.want = 0; d2.acc = 20 end
			S.fov(14); S.focus(200, 80)
			S.camCF = CFrame.lookAt(O + Vector3.new(-30, 2.6, -140), Tg2.Base.Position + Vector3.new(0, 3, 0))
			S.wait(0.15)
			Tg2.Dead = true; K.kill(Tg2)
			S.sound(SND.Expl2, Tg2.Base.Position, 1, 0.8, false, 900)
			S.wait(2.0)
		end
	end
	local l2 = say("hit")
	S.wait(l2 + 0.5)
	S.black(0.8)
	K.silence()
	S.wait(0.3)
end

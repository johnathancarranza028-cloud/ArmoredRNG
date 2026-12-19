local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	JAGDTIGER - the Ardennes, December 1944, night. Snow on the pines, a valley in darkness, a burning village far
	off. Across the valley the slit lights of an American column crawl along a road. Under the trees on the near
	ridge, the Jagdtiger: "Range three thousand." The 128 mm fires - the flash lights the snow and the trees for a
	moment - and the round crosses the valley in silence... three seconds... the lead Sherman goes up.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 128)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local Lighting = game:GetService("Lighting")
	-- (moonlit, not pitch black: the hero vehicle has to read as more than a silhouette - cold fill off the snow)
	local NIGHT = { ClockTime = 0.4, Brightness = 0.8, Ambient = Color3.fromRGB(50, 56, 76), OutdoorAmbient = Color3.fromRGB(86, 98, 130),
		FogColor = Color3.fromRGB(18, 22, 32), FogStart = 120, FogEnd = 1300, ExposureCompensation = 0.02, GeographicLatitude = 50,
		Atmosphere = { Density = 0.3, Color = Color3.fromRGB(60, 70, 96), Decay = Color3.fromRGB(30, 34, 50), Haze = 1.4, Glare = 0, Offset = 0.1 } }
	S.light(NIGHT)
	S.grade({ Contrast = 0.22, Saturation = -0.3, Tint = Color3.fromRGB(200, 214, 255) })
	local SNOW = Color3.fromRGB(214, 222, 236)
	K.ground(SNOW, Enum.Material.Snow, nil, -40)
	S.groundAt = function() return O.Y end

	-- THE NEAR RIDGE: the Jagdtiger's hide at its crest (the set's O), a long snow slope down into the valley
	S.P("Ridge", Vector3.new(700, 42, 260), CFrame.new(O + Vector3.new(0, -21, 120)), SNOW, Enum.Material.Snow)
	K.wedge(Vector3.new(700, 42, 120), CFrame.new(O + Vector3.new(0, -21, -70)), SNOW, Enum.Material.Snow)
	-- (a valley floor 40 below, the far side climbing again past the road)
	K.wedge(Vector3.new(3000, 60, 300), CFrame.new(O + Vector3.new(0, -10, -1250)) * CFrame.Angles(0, math.pi, 0), SNOW, Enum.Material.Snow)
	-- the wood along the crest, snow on every bough; the Jagdtiger's lane cut through it
	K.wood(-260, 260, -8, 130, 170, { kind = "snow", h = { 26, 40 }, keep = function(x, z) return math.abs(x) > 8 or z > 22 end })
	-- the valley: dark copses on the slopes, a frozen stream, the far road with its column
	K.wood(-500, -120, -700, -240, 60, { kind = "snow", h = { 24, 34 }, y = -40 })
	K.wood(160, 520, -760, -260, 60, { kind = "snow", h = { 24, 34 }, y = -40 })
	K.wood(-600, 600, -1150, -1050, 90, { kind = "snow", h = { 28, 40 }, y = -30 })
	local ROADZ = -640
	-- copses and lone trees across the valley floor, a fence and telegraph line along the road
	K.wood(-420, 420, -600, -150, 70, { kind = "snow", h = { 20, 30 }, y = -40, keep = function(x, z) return math.abs(z + 640) > 20 end })
	S.poles(O + Vector3.new(-700, -40, -626), O + Vector3.new(700, -40, -626), 20, rng)
	S.fence(O + Vector3.new(-300, -40, -654), O + Vector3.new(300, -40, -654), rng, true)
	S.P("Road", Vector3.new(3000, 0.2, 10), CFrame.new(O + Vector3.new(0, -39.85, ROADZ)), Color3.fromRGB(150, 150, 156), Enum.Material.Snow)
	-- the burning village beyond the road: the only warm light in the night
	for i = 0, 5 do
		local p = O + Vector3.new(-260 + i * 26 + rng:NextNumber(-6, 6), -40, ROADZ - 40 - (i % 2) * 22)
		S.house(CFrame.new(p) * A3(0, rng:NextNumber(-20, 20), 0), 14, 9, 6, rng, { Wall = Color3.fromRGB(150, 140, 126), Roof = Color3.fromRGB(70, 66, 64), Snow = true, Ruined = i % 2 == 0, Lit = true })
		if i % 2 == 0 then
			K.blaze(p + Vector3.new(0, 4, 0), 6)
			local g = S.P("Glow", Vector3.one * 0.2, CFrame.new(p + Vector3.new(0, 8, 0))); g.Transparency = 1
			local pl = Instance.new("PointLight"); pl.Range = 60; pl.Brightness = 3; pl.Color = Color3.fromRGB(255, 140, 60); pl.Parent = g
		end
	end
	-- (an Ardennes village church: stone tower and slate spire - not the onion dome of a Russian village)
	K.westChurch(CFrame.new(O + Vector3.new(-120, -40, ROADZ - 70)) * A3(0, 180, 0), Color3.fromRGB(150, 146, 138), true)
	K.snowfall(260, 0.16)

	-- THE COLUMN: Shermans and trucks with their slit blackout lights, crawling east along the far road
	local column = {}
	local ids = { "M4A3E8", "M4S", "M10", "M4S", "M4A3E8" }
	for i, id in ids do
		local p = O + Vector3.new(-40 - (i - 1) * 22, -40, ROADZ)
		local V = S.tank(id, CFrame.lookAt(p, p + Vector3.new(1, 0, 0)))
		if V then
			for _, sx in { -1, 1 } do
				local l = S.P("Slit", Vector3.new(0.5, 0.25, 0.12), V.Base * CFrame.new(sx * V.Size.X * 0.3, V.Size.Y * 0.35, -V.Size.Z * 0.5), Color3.fromRGB(255, 220, 160), Enum.Material.Neon)
				local pl = Instance.new("PointLight"); pl.Range = 16; pl.Brightness = 1.4; pl.Color = Color3.fromRGB(255, 210, 150); pl.Parent = l
				local rel = V.Base:ToObjectSpace(l.CFrame)
				S.every(function() if l.Parent then if V.Dead then l:Destroy() else l.CFrame = V.Base * rel end end end)
			end
			table.insert(column, { V = V, x = -40 - (i - 1) * 22 })
		end
	end
	local colV = 4
	S.every(function(dt)
		for _, c in column do
			if not c.V.Dead then
				c.x += colV * dt
				local p = O + Vector3.new(c.x, -40, ROADZ)
				c.V.place(CFrame.lookAt(p, p + Vector3.new(1, 0, 0)))
			end
		end
	end)
	local colEng = S.sound(K.ENG.Sherman, O + Vector3.new(-80, -38, ROADZ), 0.5, 0.8, true, 300)

	-- the valley floor: shell holes black in the snow, the wrecks of an earlier fight, the barrage beyond the village
	K.battlefield({ At = O + Vector3.new(0, -40, -560), Y = O.Y - 40, R0 = 0, R1 = 220, Craters = 30, Debris = 10, Wrecks = { "M4S", "M10" }, Columns = 3,
		Dir = Vector3.new(0, 0, -1), Barrage = { Min = 3, Max = 7, Vol = 0.35 }, Tracers = true, Ash = false, Snow = true,
		Keep = function(p) return math.abs(p.Z - (O.Z + ROADZ)) > 14 and p.Z > O.Z - 760 and p.Z < O.Z - 300 end })
	-- THE JAGDTIGER, nosed out of the trees at the crest, snow on its deck
	local JP = O + Vector3.new(0, 0, 6)
	local J = S.tank("Jagdtiger", CFrame.lookAt(JP, JP + Vector3.new(0, 0, -1)))
	if not J then return end
	K.tint(J.Model, Color3.fromRGB(200, 206, 214), 0.12)
	-- (moonlight off the snow in the clearing: a cold soft fill so the casemate's planes and the Zimmerit read)
	for _, off in { Vector3.new(-13, 9, 2), Vector3.new(13, 9, 2), Vector3.new(0, 14, -10) } do
		local moon = S.P("MoonFill", Vector3.one * 0.1, CFrame.new(JP + off)); moon.Transparency = 1
		local ml = Instance.new("PointLight"); ml.Color = Color3.fromRGB(150, 172, 230); ml.Range = 24; ml.Brightness = 0.4; ml.Shadows = false; ml.Parent = moon
	end
	local R = J.Turret
	local targetPt = function() return column[1] and (column[1].V.Base.Position + Vector3.new(0, 2, 0)) or (O + Vector3.new(0, -38, ROADZ)) end
	local idle = S.sound(K.ENG.Maybach, JP + Vector3.new(0, 2, 2), 0.16, 0.7, true, 40)
	local wind = S.sound(SND.Wind, O + Vector3.new(0, 4, 0), 0.35, 0.8, true, 200)

	local say = K.voices({
		col = { "COMMANDER", "There. Lights on the road. A column." },
		range = { "COMMANDER", "Range: three thousand. The lead Sherman." },
		on = { "GUNNER", "On target." },
		fire = { "COMMANDER", "Fire." },
		hit = { "GUNNER", "Hit." },
		next = { "COMMANDER", "Next one. Quickly, before they scatter." },
	}, {
		COMMANDER = { Id = "1", Speed = 0.95, Pitch = -3 }, GUNNER = { Id = "5", Speed = 1.0, Pitch = -2 },
	})

	-- 1. the valley at night: the column's tiny lights, the village burning beyond
	S.fov(26)
	S.focus(300, 400)
	local v0 = CFrame.lookAt(O + Vector3.new(15, 4.5, -9), O + Vector3.new(-90, -40, ROADZ))
	local v1 = CFrame.lookAt(O + Vector3.new(11, 4.2, -13), O + Vector3.new(-60, -40, ROADZ))
	S.camCF = v0
	S.unblack(2.0)
	K.card({ "THE ARDENNES", "December 1944" }, 4.2)
	SCN.spawn(function() S.camMove(v0, v1, 7, "linear") end)
	S.wait(2.4)
	local l = say("col")
	S.wait(math.max(3.0, l + 0.5))

	-- 2. the Jagdtiger at the edge of the trees: the gun comes onto the lead tank
	S.fov(42)
	S.focus(10, 6)
	local j0 = CFrame.lookAt(JP + Vector3.new(-8, 2.2, -12), JP + Vector3.new(0, 2.5, -2))
	local j1 = CFrame.lookAt(JP + Vector3.new(-7, 2.6, -14.5), JP + Vector3.new(0, 2.7, -3))
	S.camCF = j0
	SCN.spawn(function() S.camMove(j0, j1, 6, "linear") end)
	-- (a casemate gun: it only lays a few degrees; the barrel comes up a hair for the range)
	local whine = S.sound(SND.Gear, JP + Vector3.new(0, 3, 0), 0, 0.4, true, 30) -- silent: the gun was laid by hand, no motor
	local aimStop
	if R then
		local want = math.clamp(J.aimYaw(R, targetPt()), -0.15, 0.15)
		local wp = math.clamp(J.aimPitch(R, targetPt()) + 0.03, -0.09, 0.2)
		aimStop = S.every(function(dt)
			R.Yaw += math.clamp(want - R.Yaw, -0.04 * dt, 0.04 * dt)
			R.Pitch += math.clamp(wp - R.Pitch, -0.03 * dt, 0.03 * dt)
			J.place()
		end)
	end
	l = say("range")
	S.wait(l + 0.5)
	l = say("on")
	whine:Stop()
	S.wait(l + 0.6)
	l = say("fire")
	S.wait(l * 0.6)

	-- 3. FIRE: the flash lights the snow, the trees, the valley - for a moment
	local mp, md = K.fire(J, 128, { K = 2.4, Rock = 1.6, Rig = R, Smoke = 1.2, Dust = SNOW })
	S.sound(SND.Tiger88, mp, 1, 0.7, false, 600)
	S.shake = math.max(S.shake, 2.4)
	-- the whole hillside lit orange-white, then the dark coming back
	Lighting.OutdoorAmbient = Color3.fromRGB(255, 214, 170); Lighting.Ambient = Color3.fromRGB(190, 150, 110); Lighting.Brightness = 1.6
	Lighting.FogColor = Color3.fromRGB(120, 96, 70)
	local TS = game:GetService("TweenService")
	SCN.tween(Lighting, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { OutdoorAmbient = NIGHT.OutdoorAmbient, Ambient = NIGHT.Ambient, Brightness = NIGHT.Brightness, FogColor = NIGHT.FogColor })
	for _, off in { Vector3.new(0, 4, -10), Vector3.new(-25, 8, 5), Vector3.new(25, 8, 5), Vector3.new(0, 10, 30) } do
		local lp = S.P("FlashLight", Vector3.one * 0.2, CFrame.new(mp + off)); lp.Transparency = 1
		local pl = Instance.new("PointLight"); pl.Range = 60; pl.Brightness = 10; pl.Color = Color3.fromRGB(255, 200, 140); pl.Shadows = true; pl.Parent = lp
		TS:Create(pl, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
	end
	-- snow shaken off the branches by the blast, drifting down through the muzzle smoke
	S.emitter(CFrame.new(JP + Vector3.new(0, 18, 8)), {
		Texture = "rbxassetid://241594419", Color = ColorSequence.new(Color3.fromRGB(236, 240, 248)), Size = S.NS(0, 0.25, 1, 0.5),
		Transparency = S.NS(0, 0.1, 1, 1), Lifetime = NumberRange.new(2, 4), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -6, 0), Drag = 1.5, LightInfluence = 0.8,
	}, 400)
	S.wait(1.2)

	-- 4. across the valley: the column, the round on its way... three seconds of nothing... the lead Sherman
	local lead = column[1] and column[1].V
	if lead then
		S.fov(30)
		S.focus(40, 30)
		local lp = lead.Base.Position
		local c0 = CFrame.lookAt(lp + Vector3.new(26, 4, 30), lp + Vector3.new(-4, 2, 0))
		S.camCF = c0
		SCN.spawn(function() S.camMove(c0, CFrame.lookAt(lp + Vector3.new(32, 4.5, 34), lp + Vector3.new(4, 2, 0)), 3, "linear") end)
		-- (far off, a dull thud rolls across the valley a moment after the round arrives)
		S.wait(1.6)
		local a = mp
		local b = lead.Base.Position + Vector3.new(0, lead.Size.Y * 0.45, 0)
		-- the last stretch of the round's flight, a red point growing out of the dark
		S.tracer(b + (a - b).Unit * 140, b, Color3.fromRGB(255, 90, 60), 900, 0.5)
		colV = 0
		K.kill(lead)
		lead.Dead = true
		S.sound(SND.Expl2, b, 1, 0.85, false, 900)
		S.wait(0.4)
		S.sound(SND.Boom, b, 0.8, 0.7, false, 1500)
		S.wait(1.8)
	end

	-- 5. back on the ridge: the column scattering far below in the firelight; the gunner's quiet "Hit."
	S.fov(36)
	S.focus(14, 8)
	-- (from inside the cut lane behind it - clear of the pines, which put a trunk across a third of the frame)
	local e0 = CFrame.lookAt(JP + Vector3.new(2.6, 4.5, 15), O + Vector3.new(-40, -40, ROADZ))
	S.camCF = e0
	SCN.spawn(function() S.camMove(e0, CFrame.lookAt(JP + Vector3.new(3.2, 5.5, 19), O + Vector3.new(-40, -40, ROADZ)), 5, "linear") end)
	local wisp = S.smoke(mp, 0, 0.6, Color3.fromRGB(170, 170, 180), 1.6, 5, (md + Vector3.new(0, 0.6, 0)).Unit, 25); wisp.Rate = 6; wisp.Enabled = true
	S.wait(0.6)
	l = say("hit")
	S.wait(l + 0.6)
	S.sound(SND.Clang, JP + Vector3.new(0, 3, 0), 0.5, 0.6, false, 30)
	-- the column wakes up: Shermans fire blind up the slope, rounds burst in the snow below the hide, tracer
	-- climbs and falls over the trees
	SCN.spawn(function()
		for i = 2, #column do
			local V = column[i] and column[i].V
			if V and not V.Dead then
				local vp = V.Base.Position + Vector3.new(0, V.Size.Y * 0.8, 0)
				-- (a Sherman's 75 firing blind up the slope: the battlefield's muzzle blast at its own muzzle)
				local smp, smd = V.muzzle(V.Turret)
				S.gunBlast(smp, smd, 1, { Cal = 75, Tank = V, Dust = false, Shake = false, Smoke = 0.6 })
				SCN.delay(0.7, function() S.sound(SND.G75, vp, 0.5, 0.9, false, 900) end)
				local b = JP + Vector3.new(rng:NextNumber(-30, 30), rng:NextNumber(-14, -6), rng:NextNumber(-60, -18))
				SCN.delay(1.1, function()
					S.geyser(b, SNOW, 1.4); S.flash(b, 6, Color3.fromRGB(255, 190, 120), 0.12)
					S.sound(SND.Expl, b, 0.8, 1, false, 300); S.shake = math.max(S.shake, 0.5)
				end)
				for _ = 1, 6 do SCN.spawn(S.tracer, vp, JP + Vector3.new(rng:NextNumber(-40, 40), rng:NextNumber(10, 40), rng:NextNumber(-20, 10)), Color3.fromRGB(255, 120, 90), 500, 0.2); task.wait(0.08) end
			end
			task.wait(rng:NextNumber(0.5, 1.0))
		end
	end)
	l = say("next")
	S.wait(l + 0.2)
	-- the second shot: on the Jagdtiger's flank in the snow - the 128 again, the hillside lit again
	local second = column[2] and column[2].V
	if second and R then
		S.fov(34); S.focus(9, 6)
		S.camCF = CFrame.lookAt(JP + Vector3.new(-4.5, 1.7, -13), JP + Vector3.new(0.5, 2.3, -2))
		-- (a cold edge of moonlight off the snow, so the hull reads against the trees and isn't a black hole)
		local ml = S.P("MoonFill", Vector3.one * 0.2, CFrame.new(JP + Vector3.new(-9, 7, -10))); ml.Transparency = 1
		local mpl = Instance.new("PointLight"); mpl.Color = Color3.fromRGB(150, 170, 220); mpl.Range = 22; mpl.Brightness = 0.9; mpl.Shadows = true; mpl.Parent = ml
		local tgt2 = function() return second.Base.Position + Vector3.new(0, 2, 0) end
		if aimStop then aimStop() end
		local want = math.clamp(J.aimYaw(R, tgt2()), -0.15, 0.15)
		S.every(function(dt) R.Yaw += math.clamp(want - R.Yaw, -0.05 * dt, 0.05 * dt); J.place() end)
		S.wait(1.3)
		local m2 = K.fire(J, 128, { K = 2.4, Rock = 1.6, Rig = R, Smoke = 1.2, Dust = SNOW })
		S.sound(SND.Tiger88, m2, 1, 0.7, false, 600)
		S.shake = 2.0
		Lighting.OutdoorAmbient = Color3.fromRGB(255, 214, 170); Lighting.Brightness = 1.6
		SCN.tween(Lighting, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { OutdoorAmbient = NIGHT.OutdoorAmbient, Brightness = NIGHT.Brightness })
		S.wait(1.4)
		S.fov(18); S.focus(400, 300)
		S.camCF = CFrame.lookAt(JP + Vector3.new(4, 5, 4), second.Base.Position + Vector3.new(0, 2, 0))
		S.wait(1.0)
		second.Dead = true; K.kill(second)
		S.sound(SND.Expl2, second.Base.Position, 1, 0.85, false, 1500)
		S.wait(1.9)
	else
		S.wait(1.6)
	end
	S.black(0.8)
	K.silence()
	S.wait(0.3)
end

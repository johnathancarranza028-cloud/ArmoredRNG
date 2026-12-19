local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	PANTHER "SPERBER" - Hungary, Lake Balaton, March 1945. A moonless night: nothing to see at all. Then the view through
	the infrared sight - a grainy green world - and there, crossing the plain with no lights, a Soviet column. The Panther
	fires; the only real light in the whole scene is its own muzzle flash, gone in an instant. Back in the green: a T-34 burning white-hot.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1945)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local Lighting = game:GetService("Lighting")
	local TS = game:GetService("TweenService")
	local DARK = { ClockTime = 1.0, Brightness = 0.05, Ambient = Color3.fromRGB(6, 7, 10), OutdoorAmbient = Color3.fromRGB(10, 12, 16),
		FogColor = Color3.fromRGB(4, 5, 8), FogStart = 30, FogEnd = 700, ExposureCompensation = -0.6, GeographicLatitude = 47,
		Atmosphere = { Density = 0.25, Color = Color3.fromRGB(14, 16, 22), Decay = Color3.fromRGB(4, 4, 6), Haze = 0.5, Glare = 0, Offset = 0 } }
	-- the NV view: the IR sight sees the night as a dim green day
	local NV = { Brightness = 0.8, Ambient = Color3.fromRGB(150, 156, 150), OutdoorAmbient = Color3.fromRGB(170, 178, 170), FogColor = Color3.fromRGB(70, 90, 70),
		FogStart = 120, FogEnd = 1400, ExposureCompensation = 1.8 }
	S.light(DARK)
	local sky = Lighting:FindFirstChild("FilmSky"); if sky then sky.StarCount = 1500 end
	S.grade({ Contrast = 0.1, Saturation = -0.6, Tint = Color3.fromRGB(190, 200, 255) })
	K.ground(Color3.fromRGB(90, 86, 60), Enum.Material.Grass)
	S.groundAt = function() return O.Y end

	-- THE PUSZTA: flat plain, a raised road with poplars across it, a farmstead, haystacks, a canal with reeds
	local RZ = -260
	S.P("Road", Vector3.new(1200, 0.4, 9), CFrame.new(O + Vector3.new(0, 0.2, RZ)), Color3.fromRGB(110, 100, 80), Enum.Material.Ground)
	for x = -600, 600, 22 do K.prop("Oak3", O + Vector3.new(x + rng:NextNumber(-3, 3), 0, RZ - 9), rng:NextNumber(24, 32), 2) end
	for i = 0, 3 do S.house(CFrame.new(O + Vector3.new(80 + i * 18, 0, RZ - 50 - (i % 2) * 12)) * A3(0, rng:NextNumber(-10, 10), 0), 14, 7, 4, rng, { Wall = Color3.fromRGB(200, 196, 180), Roof = Color3.fromRGB(150, 120, 70), RoofMat = Enum.Material.Grass }) end
	for _ = 1, 10 do S.haystack(O + Vector3.new(rng:NextNumber(-200, 200), 0, rng:NextNumber(-220, -40)), rng) end
	for _ = 1, 80 do local x = rng:NextNumber(-80, 80); if math.abs(x) > 12 then K.weed(O + Vector3.new(x, 0, rng:NextNumber(-80, 10)), rng:NextNumber(1.2, 2)) end end
	K.wood(-300, -120, -120, -40, 30, { h = { 18, 26 } })
	-- the Panther's own position: behind a low bank on the edge of a vineyard
	for x = -40, 40, 3 do for z = 6, 30, 5 do S.P("Vine", Vector3.new(0.2, 1.8, 0.2), CFrame.new(O + Vector3.new(x + rng:NextNumber(-0.3, 0.3), 0.9, z)), Color3.fromRGB(60, 50, 40), Enum.Material.Wood) end end
	K.bank(O + Vector3.new(-30, 0, -6), O + Vector3.new(30, 0, -6), 1.6, 6)

	-- the plain after a week of fighting: shell holes, wrecks of both sides, the front flickering on the horizon
	K.battlefield({ At = O + Vector3.new(0, 0, -150), R0 = 20, R1 = 200, Craters = 26, Debris = 14, Wrecks = { "PantherG", "T3485", "SU76M" }, Columns = 3,
		Dir = Vector3.new(0, 0, -1), Barrage = { Min = 2, Max = 5, Vol = 0.35 }, Tracers = true, Ash = false,
		Keep = function(p) local z = p.Z - O.Z; return math.abs(z - RZ) > 16 and z < -40 end })
	-- THE SOVIET COLUMN: T-34-85s, an SU-76, trucks; no lights, crossing from left to right along the road
	local COL = {}
	for i, id in { "T3485", "ZiS5Truck", "T3485", "SU76M", "ZiS5Truck", "T3485" } do
		local V = S.tank(id, CFrame.new())
		if V then table.insert(COL, { V = V, x = -140 - (i - 1) * 20, dead = false }) end
	end
	local colV = 4
	S.every(function(dt)
		for _, c in COL do
			if not c.dead then c.x += colV * dt end
			local p = O + Vector3.new(c.x, 0.4, RZ)
			if not c.dead then c.V.place(CFrame.lookAt(p, p + Vector3.new(1, 0, 0))) end
		end
	end)
	local colSnd = S.sound(K.ENG.SovietDiesel, O + Vector3.new(-160, 2, RZ), 0.6, 0.8, true, 300)
	S.every(function() if colSnd.Parent and COL[1] then colSnd.Parent.CFrame = CFrame.new(COL[1].V.Base.Position) end end)

	-- THE PANTHER, hull down behind the bank, the IR searchlight on its cupola
	local PP = O + Vector3.new(0, 0, 0)
	local P = S.tank("PantherSperber", CFrame.lookAt(PP, PP + Vector3.new(0, 0, -1)))
	if not P then return end
	local R = P.Turret
	local idle = S.sound(K.ENG.Maybach, PP + Vector3.new(0, 2, 2), 0.14, 0.65, true, 40)

	-- the IR sight overlay: round eyepiece, green phosphor grain, scan lines, a simple stadia reticle
	local nvGui, grain
	do
		local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
		nvGui = Instance.new("ScreenGui"); nvGui.Name = "CutNV"; nvGui.IgnoreGuiInset = true; nvGui.DisplayOrder = 39; nvGui.Enabled = false; nvGui.Parent = pg
		table.insert(S.extras, nvGui)
		local vp = S.cam.ViewportSize
		local Rr = math.min(vp.X, vp.Y) * 0.47
		local c = Instance.new("Frame"); c.AnchorPoint = Vector2.new(0.5, 0.5); c.Position = UDim2.fromScale(0.5, 0.5); c.Size = UDim2.fromOffset(Rr * 2, Rr * 2); c.BackgroundTransparency = 1; c.Parent = nvGui
		Instance.new("UICorner", c).CornerRadius = UDim.new(0.5, 0)
		local st = Instance.new("UIStroke"); st.Thickness = math.max(vp.X, vp.Y) * 1.2; st.Color = Color3.new(0, 0, 0); st.Parent = c
		for i = 1, 8 do
			local ring = Instance.new("Frame"); ring.AnchorPoint = Vector2.new(0.5, 0.5); ring.Position = UDim2.fromScale(0.5, 0.5)
			local rr = Rr - i * Rr * 0.025
			ring.Size = UDim2.fromOffset(rr * 2, rr * 2); ring.BackgroundTransparency = 1; ring.Parent = nvGui
			Instance.new("UICorner", ring).CornerRadius = UDim.new(0.5, 0)
			local s2 = Instance.new("UIStroke"); s2.Thickness = Rr * 0.03; s2.Color = Color3.new(0, 0.02, 0); s2.Transparency = 0.2 + i * 0.1; s2.Parent = ring
		end
		-- scan lines
		for y = 0, vp.Y, 4 do
			local l = Instance.new("Frame"); l.BorderSizePixel = 0; l.BackgroundColor3 = Color3.new(0, 0, 0); l.BackgroundTransparency = 0.82
			l.Position = UDim2.fromOffset(0, y); l.Size = UDim2.new(1, 0, 0, 1); l.Parent = nvGui
		end
		-- the phosphor grain: specks that flicker every frame
		grain = {}
		for k = 1, 160 do
			local g = Instance.new("Frame"); g.BorderSizePixel = 0; g.Size = UDim2.fromOffset(2, 2); g.BackgroundColor3 = Color3.fromRGB(190, 255, 190); g.Parent = nvGui
			table.insert(grain, g)
		end
		-- the reticle: a post and stadia ticks
		local function line(x, y, w, h)
			local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.fromRGB(20, 60, 20)
			f.Position = UDim2.new(0.5, x, 0.5, y); f.Size = UDim2.fromOffset(w, h); f.Parent = nvGui
		end
		local u = Rr / 10
		line(0, u * 2.5, 3, u * 5)
		line(-u * 4, 0, u * 5, 2); line(u * 4, 0, u * 5, 2)
		for k = 1, 3 do line(-u * k * 1.6, -u * 0.3, 2, u * 0.6); line(u * k * 1.6, -u * 0.3, 2, u * 0.6) end
		S.every(function()
			if not nvGui.Enabled then return end
			for _, g in grain do
				g.Position = UDim2.fromOffset(math.random(0, vp.X), math.random(0, vp.Y)); g.BackgroundTransparency = math.random(30, 85) / 100
			end
		end)
	end
	local savedTint
	-- the image tube is soft: a blur over everything while looking through it, its own phosphor bloom
	local nvBlur = Instance.new("BlurEffect"); nvBlur.Name = "NVBlur"; nvBlur.Size = 0; nvBlur.Parent = Lighting
	table.insert(S.extras, nvBlur)
	local function nvOn()
		nvGui.Enabled = true
		nvBlur.Size = 11
		S.light(NV)
		S.grade({ Contrast = 0.45, Saturation = -1, Brightness = 0.05, Tint = Color3.fromRGB(110, 255, 120) })
		S.cc.Saturation = -1
		S.cc.TintColor = Color3.fromRGB(120, 255, 130)
		local bl = Lighting:FindFirstChild("FilmBloom"); if bl then bl.Intensity = 2.4; bl.Threshold = 0.65; bl.Size = 40 end
	end
	local function nvOff()
		nvGui.Enabled = false
		nvBlur.Size = 0
		S.light(DARK)
		S.grade({ Contrast = 0.1, Saturation = -0.6, Tint = Color3.fromRGB(190, 200, 255) })
		local bl = Lighting:FindFirstChild("FilmBloom"); if bl then bl.Intensity = 0.7; bl.Threshold = 0.92; bl.Size = 28 end
	end
	-- the hum of the IR set and its power supply
	local hum = S.sound("rbxassetid://9112889082", PP + Vector3.new(0, 3, 0), 0, 1.0, true, 20) -- steady transformer hum

	local say = K.voices({
		nothing = { "COMMANDER", "Nothing. Black as pitch." },
		sight = { "COMMANDER", "Switching on the infrared." },
		there = { "GUNNER", "There. Russian column, crossing left to right. No lights." },
		range = { "COMMANDER", "Range six hundred. The lead tank. Fire." },
		hit = { "GUNNER", "Hit. He's burning." },
		next = { "COMMANDER", "Next. They can't see us." },
	}, {
		COMMANDER = { Id = "1", Speed = 0.92, Pitch = -3, Vol = 1.2 }, GUNNER = { Id = "5", Speed = 0.95, Pitch = -2, Vol = 1.2 },
	})
	local eye = (P.Base * CFrame.new(0.8, P.Size.Y + 0.4, -1)).Position
	local aim = O + Vector3.new(-120, 2, RZ)
	local aimT = function() return aim end
	local follow = 2
	local sightStop
	local function sightView()
		sightStop = S.every(function(dt)
			aim = aim:Lerp(aimT(), 1 - math.exp(-dt * follow))
			S.camCF = CFrame.lookAt(eye, aim)
		end)
	end
	local function flash()
		-- the only light in the world: the Panther's muzzle flash, for an instant
		nvOff()
		local mp, md = K.fire(P, 75, { K = 1.4, Rock = 0.6, Smoke = 0.4, Dust = Color3.fromRGB(60, 56, 44) })
		S.sound(SND.G75L, mp, 1, 1, false, 300)
		local lp = S.P("Lit", Vector3.one * 0.2, CFrame.new(mp + Vector3.new(0, 1, 2))); lp.Transparency = 1
		local pl = Instance.new("PointLight"); pl.Range = 60; pl.Brightness = 16; pl.Color = Color3.fromRGB(255, 200, 130); pl.Shadows = true; pl.Parent = lp
		TS:Create(pl, TweenInfo.new(0.7 / math.max(0.25, S.speed()), Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
		Lighting.ExposureCompensation = 0.4
		SCN.tween(Lighting, TweenInfo.new(0.5), { ExposureCompensation = DARK.ExposureCompensation })
		return mp, md
	end
	local function killNext(c)
		if not c then return end
		local b = c.V.Base.Position + Vector3.new(0, c.V.Size.Y * 0.5, 0)
		SCN.delay(0.45, function()
			c.dead = true; K.kill(c.V); S.sound(SND.Boom, b, 0.7, 0.9, false, 2000)
			-- the fire lights the road, the poplars and the column around it
			local lp = S.P("FireLight", Vector3.one * 0.2, CFrame.new(b + Vector3.new(0, 4, 0))); lp.Transparency = 1
			local pl = Instance.new("PointLight"); pl.Range = 40; pl.Brightness = 3; pl.Color = Color3.fromRGB(255, 140, 60); pl.Shadows = true; pl.Parent = lp
			S.every(function() pl.Brightness = 2.4 + math.noise(os.clock() * 5, b.X) * 1.6 end)
		end)
	end

	-- 1. nothing: black. Engines muttering out there somewhere.
	S.fov(55)
	S.camCF = CFrame.lookAt((P.Base * CFrame.new(-7, 2.2, 7)).Position, (P.Base * CFrame.new(0, 2.4, -6)).Position)
	S.unblack(2.5)
	K.card({ "LAKE BALATON, HUNGARY", "March 1945, 02:00" }, 4)
	S.wait(2.2)
	local l = say("nothing")
	S.wait(l + 0.4)
	l = say("sight")
	hum.Volume = 0.18 * S.vol
	S.wait(l + 0.2)
	-- 2. through the infrared sight: the green world; the scope swings along the road and finds the column
	S.fov(12)
	S.focus(400, 300)
	nvOn()
	sightView()
	aimT = function() return O + Vector3.new(60, 2, RZ) end
	follow = 0.8
	S.wait(2.0)
	aimT = function() return COL[1] and COL[1].V.Base.Position + Vector3.new(0, 2, 0) or aim end
	follow = 1.4
	l = say("there")
	S.wait(l + 0.4)
	if R then K.traverse(P, function() return COL[1].V.Base.Position + Vector3.new(4, 1.5, 0) end, 0.4, R) end
	l = say("range")
	S.wait(l * 0.85)
	-- 3. FIRE: out of the sight, into the black - the flash lights the Panther and the vines for an instant
	sightStop()
	S.fov(48)
	S.focus(12, 8)
	S.camCF = CFrame.lookAt((P.Base * CFrame.new(-8, 1.8, 4)).Position, (P.Base * CFrame.new(0, 2.6, -5)).Position)
	flash()
	killNext(COL[1])
	S.wait(1.0)
	-- 4. back in the sight: the T-34 burning white-hot in the green; the column scattering
	S.fov(14)
	nvOn()
	sightView()
	aimT = function() return COL[1] and COL[1].V.Base.Position + Vector3.new(0, 2, 0) or aim end
	colV = 2
	S.wait(0.7)
	l = say("hit")
	S.wait(l + 0.3)
	l = say("next")
	aimT = function() return COL[3] and COL[3].V.Base.Position + Vector3.new(0, 2, 0) or aim end
	if R then K.traverse(P, function() return COL[3].V.Base.Position end, 0.4, R) end
	S.wait(l + 0.6)
	sightStop()
	-- (the second shot seen from far out on the plain: a pinprick of flash on the dark horizon, then the T-34 erupts)
	nvOff()
	S.fov(40)
	S.focus(60, 60)
	local c3 = COL[3] and COL[3].V.Base.Position or (O + Vector3.new(0, 0, RZ))
	S.camCF = CFrame.lookAt(c3 + Vector3.new(14, 2.4, 22), c3 + Vector3.new(-6, 1.5, 40))
	S.wait(0.6)
	flash()
	killNext(COL[3])
	S.wait(0.5)
	S.camCF = CFrame.lookAt(c3 + Vector3.new(14, 2.4, 22), c3 + Vector3.new(0, 2, 0))
	S.wait(0.8)
	-- the Russians put up a flare: a white star swinging down under its parachute, the plain suddenly lit, the
	-- column's machine guns spraying blind at the dark where the shots came from
	local fl = S.P("Flare", Vector3.one * 0.6, CFrame.new(c3 + Vector3.new(30, 2, 60)), Color3.fromRGB(255, 250, 230), Enum.Material.Neon)
	fl.CastShadow = false
	local flL = Instance.new("PointLight"); flL.Range = 60; flL.Brightness = 0; flL.Color = Color3.fromRGB(230, 236, 255); flL.Shadows = true; flL.Parent = fl
	S.sound(SND.Whoosh, fl.Position, 0.8, 1.4, false, 200)
	local ft = 0
	S.every(function(dt)
		if not fl.Parent then return end
		ft += dt
		local y = ft < 1.2 and (ft / 1.2) * 70 or 70 - (ft - 1.2) * 3
		fl.CFrame = CFrame.new(c3 + Vector3.new(30 + math.sin(ft * 1.3) * 3, 2 + y, 60 - ft * 4))
		flL.Brightness = ft < 1.2 and ft * 4 or math.max(0, 5 + math.noise(ft * 6) * 1.5)
	end)
	Lighting.OutdoorAmbient = Color3.fromRGB(70, 74, 86); Lighting.Brightness = 0.3
	SCN.spawn(function()
		for _ = 1, 8 do
			for _, c in COL do
				if not c.dead and rng:NextNumber() < 0.5 then
					local from = c.V.Base.Position + Vector3.new(0, c.V.Size.Y * 0.8, 0)
					SCN.spawn(S.tracer, from, O + Vector3.new(rng:NextNumber(-80, 80), rng:NextNumber(0, 12), rng:NextNumber(-40, 30)), Color3.fromRGB(150, 255, 150), 500, 0.18)
				end
			end
			S.sound(SND.MG, c3, 0.4, 1.1, false, 200)
			task.wait(0.25)
		end
	end)
	S.wait(1.2)
	-- 5. the last look through the sight: two fires burning on the plain, the column broken
	S.fov(10)
	nvOn()
	sightView()
	aimT = function() return O + Vector3.new(c3.X - O.X - 20, 2, RZ) end
	S.wait(2.2)
	sightStop()
	nvOff()
	S.black(0.6)
	K.silence()
	S.wait(0.3)
end

local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	BLACK PRINCE - "A week too late". Vauxhall Motors, Luton, May 1945. The 'Super Churchill': the Churchill's
	armour, wider, with the 17-pounder at last. Six prototypes, delivered as the war in Europe ran out.
	An armour proof trial: a 17-pounder down the range fires on the prototype - the rounds ring off its plate. Then
	it answers, at a captured Panther hulk set up as a target, and the Panther brews up. It drives out through the
	smoke - and the church bells start ringing. 8 May 1945.
	No music, no voices. Foliage is the real tree models, never balls.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1945)
	local E = require(script.Parent.CutsceneExtras)(S, X, K)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local at = E.at
	local BELLS = "rbxassetid://130139735590457"

	S.light({ ClockTime = 10.6, Brightness = 2.6, Ambient = Color3.fromRGB(120, 118, 112), OutdoorAmbient = Color3.fromRGB(156, 152, 140),
		FogColor = Color3.fromRGB(200, 210, 220), FogStart = 120, FogEnd = 1100, ExposureCompensation = 0.05, GeographicLatitude = 52,
		Atmosphere = { Density = 0.26, Color = Color3.fromRGB(206, 214, 224), Decay = Color3.fromRGB(150, 150, 140), Haze = 1.2, Glare = 0.3, Offset = 0.05 } })
	S.grade({ Contrast = 0.14, Saturation = -0.06, Tint = Color3.fromRGB(255, 248, 236) })
	local GRASS = Color3.fromRGB(92, 116, 62)
	K.ground(GRASS, Enum.Material.Grass, nil, nil, { TuftN = 140 })
	local rays = game:GetService("Lighting"):FindFirstChild("FilmRays"); if rays then rays.Intensity = 0.08 end
	S.sound(E.SFX.Birds, at(0, 6, 0), 0.35, 1, true, 200)

	-- the range runs along -Z from the firing point at the origin; the works behind (+Z)
	S.P("FiringPoint", Vector3.new(14, 0.15, 16), CFrame.new(at(0, 0.07, 2)), Color3.fromRGB(150, 146, 138), Enum.Material.Concrete).CastShadow = false
	S.P("Road", Vector3.new(8, 0.12, 60), CFrame.new(at(0, 0.06, 40)), Color3.fromRGB(70, 70, 72), Enum.Material.Asphalt).CastShadow = false
	S.P("Range", Vector3.new(30, 0.06, 260), CFrame.new(at(0, 0.03, -130)), GRASS:Lerp(Color3.fromRGB(140, 150, 90), 0.25), Enum.Material.Grass).CastShadow = false
	for k = 1, 5 do
		local z = -k * 40
		S.P("DistPost", Vector3.new(0.3, 2.4, 0.3), CFrame.new(at(-15, 1.2, z)), Color3.fromRGB(230, 228, 220), Enum.Material.Wood)
		local b = S.P("DistBoard", Vector3.new(1.6, 1, 0.1), CFrame.new(at(-15, 2.6, z)), Color3.fromRGB(230, 228, 220), Enum.Material.Wood)
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Back; g.CanvasSize = Vector2.new(160, 100); g.Parent = b
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBlack; t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(30, 30, 30); t.Text = tostring(k * 100); t.Parent = g
	end
	K.bank(at(-60, 0, -250), at(60, 0, -250), 14, 30, Color3.fromRGB(96, 104, 66), Enum.Material.Grass)
	local TGT = at(-2, 0, -205)
	local blocks = {}
	for _, dx in { -7, 0, 7 } do table.insert(blocks, S.P("TargetBlock", Vector3.new(4, 4, 4), CFrame.new(TGT + Vector3.new(dx, 2, 0)), Color3.fromRGB(176, 172, 160), Enum.Material.Concrete)) end
	local mark = S.P("TargetMark", Vector3.new(2.2, 2.2, 0.05), CFrame.new(TGT + Vector3.new(0, 2, 2.03)), Color3.fromRGB(196, 40, 36), Enum.Material.SmoothPlastic)
	for k = 0, 2 do E.hall(CFrame.new(at(-30 + k * 30, 0, 60)), 26, 34, 10, { Crane = false, Pitch = 22 }) end
	S.P("TowerLeg", Vector3.new(1, 22, 1), CFrame.new(at(30, 11, 30)), Color3.fromRGB(80, 80, 78), Enum.Material.Metal)
	S.P("WaterTank", Vector3.new(8, 6, 8), CFrame.new(at(30, 25, 30)), Color3.fromRGB(96, 96, 92), Enum.Material.Metal, Enum.PartType.Cylinder)
	K.westChurch(CFrame.new(at(-120, 0, 160)), Color3.fromRGB(150, 140, 124))
	local pole = at(9, 0, 10)
	S.P("FlagPole", Vector3.new(0.25, 12, 0.25), CFrame.new(pole + Vector3.new(0, 6, 0)), Color3.fromRGB(230, 230, 226), Enum.Material.Metal)
	for _ = 1, 26 do K.prop("Oak" .. rng:NextInteger(1, 6), at((rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(42, 150), 0, rng:NextNumber(-240, 20)), rng:NextNumber(24, 36), 3) end
	for _ = 1, 30 do K.bush(at((rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(24, 44), 0.8, rng:NextNumber(-200, 0)), rng:NextNumber(5, 8)) end
	K.horizon(GRASS, Enum.Material.Grass, 0, { HR0 = 500, HR1 = 700, FarmN = 4 })

	-- the Union flag: field blue, the crosses in white and red (built from strips on a cloth that flies)
	local function unionFlag(cf, w, h)
		local parts = {}
		local function F(n, s, c, col) local p = S.P(n, s, cf * c, col, Enum.Material.Fabric); p.CastShadow = false; table.insert(parts, { p, c }); return p end
		local BLUE, RED, WHITE = Color3.fromRGB(20, 36, 110), Color3.fromRGB(200, 24, 40), Color3.fromRGB(240, 240, 240)
		F("FlagField", Vector3.new(w, h, 0.02), CFrame.new(w / 2, -h / 2, 0), BLUE)
		local dlen = math.sqrt(w * w + h * h)
		local ang = math.deg(math.atan2(h, w))
		for _, sgn in { -1, 1 } do
			F("FlagSaltire", Vector3.new(dlen, h * 0.2, 0.025), CFrame.new(w / 2, -h / 2, 0) * A3(0, 0, sgn * ang), WHITE)
			F("FlagSaltireR", Vector3.new(dlen, h * 0.07, 0.03), CFrame.new(w / 2, -h / 2, 0) * A3(0, 0, sgn * ang), RED)
		end
		F("FlagCrossW", Vector3.new(w, h * 0.34, 0.035), CFrame.new(w / 2, -h / 2, 0), WHITE)
		F("FlagCrossW", Vector3.new(w * 0.2, h, 0.035), CFrame.new(w / 2, -h / 2, 0), WHITE)
		F("FlagCrossR", Vector3.new(w, h * 0.2, 0.04), CFrame.new(w / 2, -h / 2, 0), RED)
		F("FlagCrossR", Vector3.new(w * 0.12, h, 0.04), CFrame.new(w / 2, -h / 2, 0), RED)
		return parts
	end
	local function fly(parts, topFn)
		local t = rng:NextNumber(0, 5)
		return S.every(function(dt)
			t += dt
			local base = topFn() * A3(0, 90 + math.sin(t * 2.4) * 10 + math.sin(t * 5.3) * 3, math.sin(t * 3) * 2)
			for _, e in parts do e[1].CFrame = base * e[2] end
		end)
	end
	local yard = unionFlag(CFrame.new(), 3.6, 1.8)
	fly(yard, function() return CFrame.new(pole + Vector3.new(0, 11.8, 0)) end)

	-- ======================================== THE BLACK PRINCE ========================================
	-- a proof trial: the prototype parked at the firing point is shot at by a 17-pounder from a sandbagged
	-- emplacement down the range - then it shoots back at a captured Panther hulk dragged out as a target
	local T = S.tank("BlackPrince", CFrame.lookAt(at(0, 0, 2), at(0, 0, -10)))
	if not T then return end
	local PZ = at(10, 0, -150)
	local P = S.tank("PantherG", CFrame.lookAt(PZ, PZ + Vector3.new(-0.5, 0, 1)))
	if P then P.__eng = {} end
	-- the proof gun: a 17-pounder in a sandbag ring 120 studs down the range, aimed back at the prototype
	local GP = at(-14, 0, -120)
	for k = 0, 9 do local a2 = k / 10 * math.pi * 2; pcall(S.sandbag, CFrame.new(GP + Vector3.new(math.cos(a2) * 3.4, 0.4, math.sin(a2) * 3.4)) * A3(0, -math.deg(a2) + 90, 0), rng) end
	local gun = S.tank("M1AT57", CFrame.lookAt(GP, at(0, 0, 2)))
	local gunM = GP + (at(0, 1.6, 2) - GP).Unit * 3.5 + Vector3.new(0, 1.4, 0)
	-- the observers' bunker: a concrete pillbox with a slit, off to the side
	S.P("Bunker", Vector3.new(8, 3.2, 6), CFrame.new(at(-22, 1.6, -6)), Color3.fromRGB(150, 146, 138), Enum.Material.Concrete)
	S.P("BunkerRoof", Vector3.new(9, 0.6, 7), CFrame.new(at(-22, 3.5, -6)), Color3.fromRGB(140, 136, 128), Enum.Material.Concrete)
	S.P("BunkerSlit", Vector3.new(5, 0.4, 0.1), CFrame.new(at(-22, 2.6, -9.05)), Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic)
	local ENG = K.engineId(T)
	T.__eng = {}

	-- 1. (0-4) the range at morning: the prototype alone on the firing point, the proof gun far down the range
	S.fov(44)
	S.focus(60, 80)
	local c0, c1 = at(-26, 5, -20), at(-20, 4, -14)
	S.camCF = CFrame.lookAt(c0, T.Base.Position + Vector3.new(0, 2, 0))
	E.cranef({ c0, c1 }, { T.Base.Position + Vector3.new(0, 2, 0), T.Base.Position + Vector3.new(0, 2.4, -6) }, 3.4, nil)
	S.unblack(0.8)
	K.card({ "ARMOUR PROOF TRIAL - BLACK PRINCE", "England, May 1945" }, 3.0)
	S.wait(3.4)

	-- 2. (4-11) the proof gun fires on it - twice. Low, close on the front plate.
	local fp = (T.Base * CFrame.new(-3.2, 1.6, -7.5)).Position
	S.fov(40)
	S.focus(7, 5)
	S.camCF = CFrame.lookAt(fp, (T.Base * CFrame.new(0, 2.2, -2)).Position)
	S.wait(0.8)
	E.gunFlash(gunM, (at(0, 2, 2) - gunM).Unit, 1)
	S.wait(0.18)
	K.bounce(T, gunM, Vector3.new(0.6, T.Size.Y * 0.34, -T.Size.Z * 0.48), { Cal = 76, K = 0, Blast = false, Dent = true, Rock = 0.7 })
	S.wait(1.5)
	-- (from behind the gun shield of the proof gun: it fires again, at the turret)
	local gb = GP + (GP - at(0, 0, 2)).Unit * 10 + Vector3.new(4.5, 3.4, 0)
	S.fov(15)
	S.focus(110, 80)
	S.camCF = CFrame.lookAt(gb, T.Base.Position + Vector3.new(0, 3, 0))
	S.wait(0.7)
	E.gunFlash(gunM, (at(0, 2, 2) - gunM).Unit, 1.2)
	S.sound(SND.G75L, gunM, 1, 0.9, false, 200)
	S.wait(0.2)
	K.bounce(T, gunM, Vector3.new(-0.3, T.Size.Y * 0.8, -T.Size.Z * 0.15), { Cal = 76, K = 0, Blast = false, Dent = true, Rock = 0.6 })
	S.wait(1.6)

	-- 3. (11-14) it shrugs it off: the engine starts, the turret swings onto the Panther hulk
	S.fov(46)
	S.focus(10, 10)
	local tp = (T.Base * CFrame.new(6, 4.4, 5)).Position
	local stopT = S.every(function() S.camCF = CFrame.lookAt(tp, (T.Base * CFrame.new(0, 3.2, -6)).Position) end)
	S.sound(ENG, T.Base.Position, 1.0, 0.6, false, 60)
	T.__eng = nil
	K.engine(T, ENG, nil, 0.6)
	E.exhaust(T, Vector3.new(1.8, 2.0, 5), 1.2)
	local aim = P and (P.Base * CFrame.new(0, 1.8, 0)).Position or PZ + Vector3.new(0, 2, 0)
	if T.Turret then K.traverse(T, aim, 0.55) end
	S.wait(2.6)
	stopT()

	-- 4. (14-21) the 17-pounder fires: down the range, the round goes in, the Panther brews up
	local bp = (T.Base * CFrame.new(1.4, 4.4, 3.6)).Position
	S.fov(30)
	S.focus(200, 200)
	S.camCF = CFrame.lookAt(bp, aim)
	S.wait(0.4)
	K.fire(T, 76, { K = 1.4, Boom = true })
	local mp = T.muzzle(T.Turret)
	S.fov(8, 0.7)
	SCN.spawn(function()
		S.tracer(mp, aim, Color3.fromRGB(255, 170, 100), 700, 0.35)
		if P then
			pcall(K.penetrate, P, mp)
			S.wait(0.5)
			K.kill(P)
		else
			S.bigBlast(aim, 1, Color3.fromRGB(120, 110, 90))
		end
	end)
	S.wait(2.6)
	S.fov(30, 0.6)
	S.wait(1.0)
	-- (the hulk burning, from the range side)
	if P then
		local hp = (P.Base * CFrame.new(-14, 2, -10)).Position
		S.fov(44)
		S.focus(16, 14)
		S.camCF = CFrame.lookAt(hp, P.Base.Position + Vector3.new(0, 2, 0))
		SCN.spawn(function() S.camMove(S.camCF, CFrame.lookAt(hp + Vector3.new(1.5, 0.5, 2), P.Base.Position + Vector3.new(0, 3, 0)), 2.0, "linear") end)
		S.wait(2.0)
	end

	-- 5. (21-27) it drives out down the range past the camera, through the smoke
	local path = E.path({ T.Base.Position, at(0, 0, -20), at(2, 0, -50), at(6, 0, -80) })
	local drv = K.drive(T, path, 0)
	drv.want = 5.5; drv.acc = 2.4
	local lp = at(5, 0.8, -34)
	S.fov(56)
	S.focus(10, 10)
	S.smoke(at(3, 1, -30), 30, 4, Color3.fromRGB(120, 116, 108), 2, 6, Vector3.yAxis, 120)
	local stopL = E.watch(lp, T, Vector3.new(0, 1.8, 0))
	local tw = 0
	while tw < 5.2 do S.focus(math.max(4, (T.Base.Position - lp).Magnitude), 6); S.wait(0.05); tw += 0.05 end
	stopL()

	-- 6. (27-32) the bells: the war in Europe is over
	drv.want = 0
	local bells = S.sound(BELLS, at(-120, 30, 160), 0.1, 1, true, 600)
	SCN.spawn(function() for k = 1, 30 do bells.Volume = math.min(1, k / 30) * S.vol; S.wait(0.06) end end)
	if T.__eng then local e = T.__eng; SCN.spawn(function() S.wait(1.2); for k = 1, 20 do if e.Parent then e.Volume *= 0.85; e.PlaybackSpeed *= 0.97 end; S.wait(0.06) end; e:Stop() end) end
	S.fov(46)
	S.focus(40, 60)
	local e0, e1 = at(-18, 4, -64), at(-26, 11, -80)
	S.camCF = CFrame.lookAt(e0, T.Base.Position + Vector3.new(0, 2, 0))
	E.cranef({ e0, e1 }, { T.Base.Position + Vector3.new(0, 2, 0), T.Base.Position + Vector3.new(0, 3, -6) }, 6, "linear")
	S.wait(0.6)
	K.card({ "8 May 1945. Victory in Europe.", "Six Black Princes were built. None went to war." }, 3.3)
	S.wait(3.5)
	S.black(0.8)
	K.silence()
	S.wait(0.2)
end

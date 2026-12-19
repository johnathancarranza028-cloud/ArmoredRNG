local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	KV-2 - Raseiniai, Lithuania, June 1941. A single KV-2 sits square across the road, the German supply column it
	caught burning behind it. A dug-in gun in a log-and-concrete bunker hammers it - the shells ring off and spin
	away. The huge box turret grinds round, the 152 mm howitzer comes up... and the bunker is simply erased.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1941)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 15.2, Brightness = 2.6, Ambient = Color3.fromRGB(120, 118, 110), OutdoorAmbient = Color3.fromRGB(176, 170, 160),
		FogColor = Color3.fromRGB(190, 196, 196), FogStart = 260, FogEnd = 1600, ExposureCompensation = 0.05, GeographicLatitude = 55,
		Atmosphere = { Density = 0.22, Color = Color3.fromRGB(200, 206, 210), Decay = Color3.fromRGB(120, 120, 110), Haze = 0.8, Glare = 0.2, Offset = 0.1 } })
	S.grade({ Contrast = 0.14, Saturation = -0.22, Tint = Color3.fromRGB(252, 246, 232) })
	K.ground(Color3.fromRGB(92, 110, 60))
	S.groundAt = function() return O.Y end

	-- the road: a sandy track running north across flat meadow, birch groves and rye beyond
	S.P("Road", Vector3.new(9, 0.1, 900), CFrame.new(O + Vector3.new(0, 0.05, -150)), Color3.fromRGB(150, 128, 96), Enum.Material.Ground)
	for _, sx in { -1.8, 1.8 } do S.P("Rut", Vector3.new(1.1, 0.12, 900), CFrame.new(O + Vector3.new(sx, 0.07, -150)), Color3.fromRGB(118, 98, 74), Enum.Material.Mud) end
	for _, sx in { -1, 1 } do
		for z = -400, 200, 5 do
			if rng:NextNumber() < 0.45 and (z < -14 or z > 60) then K.weed(O + Vector3.new(sx * rng:NextNumber(5.5, 9), 0, z), rng:NextNumber(1.1, 1.8)) end
		end
	end
	K.wood(-260, -40, -320, 60, 70, { kind = "birch", h = { 22, 32 }, under = 0.3 })
	K.wood(120, 320, -360, -120, 60, { kind = "birch", h = { 22, 32 }, under = 0.3 })
	K.wood(-300, 300, -620, -520, 70, { h = { 26, 36 } })
	K.wheat(-150, -30, -420, -260, nil, 2.0)
	S.poles(O + Vector3.new(14, 0, 180), O + Vector3.new(14, 0, -500), 12, rng)
	-- a village behind the bunker's ridge, burning; smoke drifting over the plain
	for i = 0, 3 do S.house(CFrame.new(O + Vector3.new(160 + i * 22, 0, -170 - (i % 2) * 14)) * A3(0, rng:NextNumber(-20, 20), 0), 12, 8, 4.5, rng, { Wall = Color3.fromRGB(120, 96, 70), Mat = Enum.Material.WoodPlanks, Roof = Color3.fromRGB(130, 116, 84), RoofMat = Enum.Material.Grass, Ruined = i == 1 }) end
	K.blaze(O + Vector3.new(182, 3, -184), 2.2)
	K.column(O + Vector3.new(-200, 0, -480), 8, true)

	-- THE COLUMN it caught: trucks burning behind it on the road
	for i, z in { 16, 30, 50 } do
		local tr = S.tank("OpelBlitz", CFrame.lookAt(O + Vector3.new(rng:NextNumber(-2, 2) + (i == 2 and 6 or 0), 0, z), O + Vector3.new(0, 0, z - 10)) * A3(0, rng:NextNumber(-25, 25), i == 2 and 8 or 0))
		if tr then K.char(tr.Model, 0.7); K.blaze(tr.Base.Position + Vector3.new(0, 2.2, 0), 1.2) end
	end

	-- THE BUNKER: a log-and-concrete pillbox dug into a low rise, a gun's barrel in its slit
	local B = CFrame.lookAt(O + Vector3.new(72, 0, -64), O + Vector3.new(0, 0, 0))
	local bunkerParts = {}
	local function bp(p) table.insert(bunkerParts, p); return p end
	-- (built like the real thing: a cast casemate with a stepped embrasure, a thick roof slab with a log burster
	-- layer and earth heaped over it, angled wing walls, sandbagged trench either side, wire out in front)
	local CON, CON2, CON3 = Color3.fromRGB(86, 86, 78), Color3.fromRGB(74, 74, 66), Color3.fromRGB(56, 56, 50)
	local EARTH, SOD = Color3.fromRGB(104, 90, 64), Color3.fromRGB(88, 100, 58)
	local function con(name, size, rel, col) local p = bp(S.P(name, size, B * rel, col or CON, Enum.Material.Concrete)); return p end
	-- the earth heaped over and round it: low, broad, lumpy, grass on top and bare earth where it was dug
	bp(S.ball("Mound", Vector3.new(34, 8.4, 24), B * CFrame.new(0, 0.6, 5), SOD, Enum.Material.Grass))
	bp(S.ball("Mound", Vector3.new(16, 6, 14), B * CFrame.new(-11, 0.2, 0) * A3(0, 20, 0), SOD:Lerp(EARTH, 0.3), Enum.Material.Grass))
	bp(S.ball("Mound", Vector3.new(16, 6, 14), B * CFrame.new(11, 0.2, 0) * A3(0, -20, 0), SOD:Lerp(EARTH, 0.25), Enum.Material.Grass))
	bp(S.ball("Mound", Vector3.new(18, 3.4, 8), B * CFrame.new(0, 4.6, -1.5), SOD:Lerp(EARTH, 0.45), Enum.Material.Grass))
	for _, sx in { -1, 1 } do bp(S.ball("Mound", Vector3.new(10, 2.2, 7), B * CFrame.new(sx * 8.8, 0.1, -6.6) * A3(0, sx * 15, 0), SOD:Lerp(EARTH, 0.55), Enum.Material.Grass)) end
	-- the casemate front: two thick cheeks, a sill and a lintel round the embrasure, the edges chamfered
	for _, sx in { -1, 1 } do
		con("Face", Vector3.new(4.6, 4.6, 2.8), CFrame.new(sx * 3.5, 2.3, -6.4))
		con("Face", Vector3.new(0.5, 4.6, 2.8), CFrame.new(sx * 5.95, 2.3, -6.25), CON2)
		-- the stepped reveal: the opening narrows in two steps toward the gun
		con("Reveal", Vector3.new(0.45, 1.5, 0.9), CFrame.new(sx * 1.0, 2.3, -6.9), CON2)
		con("Reveal", Vector3.new(0.35, 1.1, 0.9), CFrame.new(sx * 0.72, 2.3, -6.0), CON3)
		-- angled wing walls holding the earth back, tops buried
		con("Wing", Vector3.new(1.0, 3.4, 6.5), CFrame.new(sx * 8.2, 1.4, -5.0) * A3(0, sx * 32, 0), CON2)
		con("WingCap", Vector3.new(1.2, 0.3, 6.7), CFrame.new(sx * 8.2, 3.2, -5.0) * A3(0, sx * 32, 0), CON)
	end
	con("Sill", Vector3.new(2.4, 1.5, 2.8), CFrame.new(0, 0.75, -6.4))
	con("Lintel", Vector3.new(2.4, 1.6, 2.8), CFrame.new(0, 3.8, -6.4))
	con("Splash", Vector3.new(12.1, 0.7, 2.86), CFrame.new(0, 0.35, -6.4), Color3.fromRGB(84, 80, 68))   -- mud thrown up on the foot of it
	-- the roof: a heavy slab with a chamfered lip, the burster layer of logs on it, earth over the logs
	con("Roof", Vector3.new(13.4, 1.3, 9.5), CFrame.new(0, 5.25, -2.6), CON)
	bp(K.wedge(Vector3.new(13.4, 0.7, 0.8), B * CFrame.new(0, 4.95, -7.75) * A3(0, 180, 0), CON2, Enum.Material.Concrete))
	-- (the logs run front to back, so the row of their cut ends shows over the lip)
	for k = 0, 13 do
		local x = -6.2 + k * 0.95
		local lg = bp(S.cyl("Log", 9 + rng:NextNumber(-0.2, 0.5), 0.9 + rng:NextNumber(-0.08, 0.1), B * CFrame.new(x, 6.32 + rng:NextNumber(-0.05, 0.05), -2.9 + rng:NextNumber(-0.25, 0.1)) * A3(0, rng:NextNumber(-1.5, 1.5), 0), Color3.fromRGB(72, 58, 44):Lerp(Color3.fromRGB(48, 40, 32), rng:NextNumber()), Enum.Material.Wood))
		lg.CastShadow = true
	end
	-- a concrete visor over the embrasure to stop rounds glancing down into it
	con("Visor", Vector3.new(3.2, 0.4, 0.9), CFrame.new(0, 3.2, -8.2), CON2)
	bp(S.ball("Mound", Vector3.new(15, 2.4, 7), B * CFrame.new(0, 6.6, -1.6), SOD:Lerp(EARTH, 0.2), Enum.Material.Grass))
	-- weathering: soot round the embrasure from its own gun, a dark wet band along the foot
	do
		local s = bp(S.P("Soot", Vector3.new(0.02, 3.2, 4.6), B * CFrame.new(0, 2.4, -7.82) * CFrame.Angles(0, math.rad(90), math.rad(90)), Color3.fromRGB(24, 22, 20), Enum.Material.Concrete, Enum.PartType.Cylinder))
		s.Transparency = 0.55; s.CastShadow = false
	end
	-- moss and grime creeping down from the earth on the roof, chips knocked out of the edges by earlier hits
	-- (chips knocked out of the corners by earlier hits: real notches, not painted on)
	for _, c in { { -5.9, 4.4 }, { 5.6, 0.9 }, { -1.3, 4.5 }, { 6.0, 3.9 } } do
		bp(K.wedge(Vector3.new(0.7, 0.5, 0.5), B * CFrame.new(c[1], c[2], -7.62) * A3(0, 0, rng:NextNumber(0, 360)), CON3, Enum.Material.Slate))
	end
	-- inside the embrasure: the dark chamber and the gun behind its shield
	bp(S.P("Slit", Vector3.new(2.0, 1.4, 2.0), B * CFrame.new(0, 2.3, -5.6), Color3.fromRGB(12, 12, 11), Enum.Material.Slate))
	bp(S.P("Shield", Vector3.new(1.4, 1.0, 0.12), B * CFrame.new(0, 2.3, -6.7), Color3.fromRGB(64, 70, 60), Enum.Material.Metal))
	-- the gun: a tapered tube with a reinforcing sleeve and a slotted muzzle brake
	local Y90 = CFrame.new()
	bp(S.cyl("Barrel", 1.6, 0.34, B * CFrame.new(0, 2.3, -7.3) * Y90, Color3.fromRGB(58, 62, 54), Enum.Material.Metal))
	bp(S.cyl("Barrel", 1.7, 0.26, B * CFrame.new(0, 2.3, -8.8) * Y90, Color3.fromRGB(62, 66, 58), Enum.Material.Metal))
	bp(S.cyl("Sleeve", 0.25, 0.38, B * CFrame.new(0, 2.3, -7.95) * Y90, Color3.fromRGB(50, 54, 48), Enum.Material.Metal))
	bp(S.P("Brake", Vector3.new(0.44, 0.36, 0.55), B * CFrame.new(0, 2.3, -9.85), Color3.fromRGB(46, 50, 44), Enum.Material.Metal))
	for _, sx in { -1, 1 } do bp(S.P("BrakeSlot", Vector3.new(0.02, 0.24, 0.1), B * CFrame.new(sx * 0.225, 2.3, -9.8), Color3.fromRGB(14, 14, 12), Enum.Material.Metal)) end
	-- cut branches over the roof and round the cheeks for camouflage
	for k = 1, 7 do bp(K.prop("Shrub" .. rng:NextInteger(3, 6), (B * CFrame.new(rng:NextNumber(-7, 7), 6.6, rng:NextNumber(-4, 2))).Position, rng:NextNumber(2.6, 4), 30)) end
	for _, sx in { -1, 1 } do bp(K.prop("Shrub" .. rng:NextInteger(3, 6), (B * CFrame.new(sx * 7.4, 3.2, -7.2)).Position, rng:NextNumber(3, 4), 30)) end
	-- the trench running off either side, sandbagged parapet, a firing step
	for _, sx in { -1, 1 } do
		for k = 0, 5 do
			local rel = CFrame.new(sx * (10.5 + k * 1.25), 0, -8.2 + k * 0.5) * A3(0, sx * -18, 0)
			for j = 0, 2 do S.sandbag(B * rel * CFrame.new((j % 2) * 0.3, 0.3 + j * 0.5, 0) * A3(0, rng:NextNumber(-8, 8), 0), rng) end
		end
		bp(S.P("Trench", Vector3.new(9, 0.1, 1.4), B * CFrame.new(sx * 13.5, 0.03, -7.0) * A3(0, sx * -18, 0), Color3.fromRGB(30, 26, 22), Enum.Material.Ground))
	end
	-- wire: pickets and strands staked out in front of it
	do
		local posts = {}
		for k = -5, 5 do
			local rel = CFrame.new(k * 2.6 + rng:NextNumber(-0.4, 0.4), 0, -19 + math.abs(k) * 0.5) * A3(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8))
			local pp = S.P("Picket", Vector3.new(0.12, 1.5, 0.12), B * rel * CFrame.new(0, 0.75, 0), Color3.fromRGB(78, 64, 48), Enum.Material.Wood)
			table.insert(posts, B * rel)
		end
		for i = 1, #posts - 1 do
			for _, h in { 0.5, 1.0, 1.4 } do
				local a, b = (posts[i] * CFrame.new(0, h, 0)).Position, (posts[i + 1] * CFrame.new(0, h - 0.1, 0)).Position
				S.P("Wire", Vector3.new(0.03, 0.03, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), Color3.fromRGB(70, 66, 60), Enum.Material.Metal)
			end
		end
	end
	-- spent cases thrown out of the side and an ammunition box
	for _ = 1, 10 do S.P("Case", Vector3.new(0.5, 0.15, 0.15), B * CFrame.new(rng:NextNumber(5.5, 7.5), 0.08, rng:NextNumber(-9.5, -8)) * A3(0, rng:NextNumber(0, 180), 0), Color3.fromRGB(170, 130, 64), Enum.Material.Metal, Enum.PartType.Cylinder) end
	local slit = (B * CFrame.new(0, 2.3, -9.6)).Position
	-- (a ridge of rye behind it and a few birches on the rise)
	for _ = 1, 8 do K.birch((B * CFrame.new(rng:NextNumber(-20, 20), 0, rng:NextNumber(14, 30))).Position, rng:NextNumber(18, 26)) end

	-- the meadow is a battlefield: the panzers that tried the road this morning lie knocked out in the grass,
	-- shell holes all round, the barrage still thumping beyond the woods
	K.battlefield({ At = O + Vector3.new(0, 0, -40), R0 = 14, R1 = 140, Craters = 24, Debris = 20, Wrecks = { "PzIVH", "Sdkfz251_22", "PzIVH" }, Columns = 4,
		Dir = Vector3.new(0, 0, -1), Barrage = { Min = 2, Max = 5, Vol = 0.4 }, Tracers = true, Ash = true,
		Keep = function(p) return math.abs(p.X - O.X) > 11 and (p - B.Position).Magnitude > 26 and not K.lane(p, O, B.Position, 12) and not K.lane(p, O + Vector3.new(-10, 0, 30), O, 10) end })
	-- THE KV-2, square across the road, its turret laid up the road
	local KV = S.tank("KV2", CFrame.lookAt(O, O + Vector3.new(0, 0, -1)))
	-- (the model's turret texture is pale and the summer sun bleached it to white: the whole tank in the 1941
	--  Soviet green, turret and hull alike)
	if KV then for _, p in KV.Model:GetDescendants() do if p:IsA("MeshPart") then p.Color = Color3.fromRGB(122, 132, 98) end end end
	if not KV then return end
	local R = KV.Turret
	if R then R.Yaw = 0; R.Pitch = 0.02; KV.place() end
	local idle = S.sound(K.ENG.Soviet, O + Vector3.new(0, 2, 2), 0.3, 0.75, true, 50)
	local say = K.voices({
		hold = { "COMMANDER", "Hold the road. Nothing gets past us today." },
		gun = { "GUNNER", "Anti-tank gun! The bunker, two o'clock!" },
		bounce = { "LOADER", "It didn't get through!" },
		trav = { "COMMANDER", "Traverse right. Load high explosive." },
		he = { "LOADER", "High explosive, loaded!" },
		fire = { "COMMANDER", "Fire!" },
		gone = { "GUNNER", "The bunker's gone." },
	}, {
		COMMANDER = { Id = "1", Speed = 1.0, Pitch = -2 }, GUNNER = { Id = "5", Speed = 1.08, Pitch = -1 }, LOADER = { Id = "7", Speed = 1.15, Pitch = 0 },
	})

	-- the bunker gun fires: a flash in the slit, a tracer, the round strikes the KV and goes spinning away
	local function bunkerShot(aimLocal)
		local aim = (KV.Base * CFrame.new(aimLocal)).Position
		S.gunBlast(slit, (aim - slit).Unit, 0.6, { Cal = 50, Smoke = 0.5, Dust = Color3.fromRGB(120, 110, 86) })
		S.sound(SND.G50, slit, 0.9, 1, false, 300)
		SCN.spawn(function()
			local h = S.strike(KV.Model, slit, aim)
			local hit = h and h.Position or aim
			S.tracer(slit, hit, Color3.fromRGB(255, 150, 90), 520, 0.25)
			local n = h and h.Normal or (slit - aim).Unit
			S.armourHit(hit, n, (hit - slit).Unit, true)
			if h then S.scar(hit, n, h.Instance) end
			S.sound(SND.Clang, hit, 1, 0.75, false, 300)
			S.sound(SND.Ric[rng:NextInteger(1, #SND.Ric)], hit, 1, 1, false, 300)
			KV.Shake = math.max(KV.Shake, 0.35)
			local inc = (hit - slit).Unit
			local out = (inc - 2 * inc:Dot(n) * n + Vector3.new(0, 0.5, 0)).Unit
			S.tracer(hit, hit + out * 120, Color3.fromRGB(255, 170, 110), 380, 0.16)
		end)
	end

	-- 1. the establishing shot: low on the road behind the burning trucks, the KV-2 a black block across it
	S.fov(50)
	S.focus(30, 30)
	local c0 = CFrame.lookAt(O + Vector3.new(-6, 1.6, 30), O + Vector3.new(0, 4, 0))
	local c1 = CFrame.lookAt(O + Vector3.new(-9, 2.2, 18), O + Vector3.new(0, 4.5, -2))
	S.camCF = c0
	S.unblack(1.2)
	K.card({ "RASEINIAI, LITHUANIA", "24 June 1941" }, 4.5)
	SCN.spawn(function() S.camMove(c0, c1, 6, "out") end)
	S.wait(1.4)
	local l = say("hold")
	S.wait(math.max(4.2, l + 0.4))

	-- 2. the bunker: the gun's barrel in its slit... flash
	S.fov(30)
	S.focus(14, 10)
	local b0 = CFrame.lookAt((B * CFrame.new(-14, 2.2, -16)).Position, (B * CFrame.new(0, 2.4, -6)).Position)
	S.camCF = b0
	SCN.spawn(function() S.camMove(b0, CFrame.lookAt((B * CFrame.new(-12, 2.0, -17.5)).Position, (B * CFrame.new(0, 2.4, -6)).Position), 2.4, "linear") end)
	S.wait(0.8)
	bunkerShot(Vector3.new(0.6, KV.Size.Y * 0.78, -KV.Size.Z * 0.2))
	S.wait(1.4)
	-- 3. on the KV: the next one strikes the turret face and spins off into the sky
	S.fov(42)
	S.focus(9, 6)
	local k0 = CFrame.lookAt(O + Vector3.new(-7, 2.0, -9), O + Vector3.new(0, KV.Size.Y * 0.62, -1))
	S.camCF = k0
	SCN.spawn(function() S.camMove(k0, CFrame.lookAt(O + Vector3.new(-6, 2.2, -8), O + Vector3.new(0, KV.Size.Y * 0.62, -1)), 3, "linear") end)
	S.wait(0.5)
	bunkerShot(Vector3.new(1.2, KV.Size.Y * 0.72, -KV.Size.Z * 0.12))
	S.wait(0.5)
	l = say("gun")
	S.wait(l * 0.6)
	bunkerShot(Vector3.new(1.6, KV.Size.Y * 0.35, -KV.Size.Z * 0.3))
	S.wait(0.6)
	l = say("bounce")
	S.wait(l + 0.2)

	-- 4. the turret comes round: the great box grinds right, a hit sparking off it as it turns
	l = say("trav")
	local whine = S.sound(SND.Gear, O + Vector3.new(0, 4, 0), 0.5, 0.45, true, 40)
	local turnDone, stopTurn = K.traverse(KV, (B * CFrame.new(0, 2, 0)).Position, 0.15)
	local piv = O + Vector3.new(0, KV.Size.Y * 0.7, 0)
	local ang0, ang1 = math.rad(200), math.rad(130)
	local t, T0 = 0, 6.5
	S.fov(46)
	S.focus(8, 6)
	local orbitStop = S.every(function(dt)
		t += dt
		local k = math.min(1, t / T0)
		local a = ang0 + (ang1 - ang0) * (k * k * (3 - 2 * k))
		local cp = piv + Vector3.new(math.sin(a) * 8.5, 1.4 - k * 0.8, math.cos(a) * 8.5)
		S.camCF = CFrame.lookAt(cp, piv + Vector3.new(0, 0.4, 0))
	end)
	S.wait(2.4)
	bunkerShot(Vector3.new(-0.4, KV.Size.Y * 0.8, -KV.Size.Z * 0.05))
	S.wait(1.6)
	l = say("he")
	S.sound(SND.Clang, O + Vector3.new(0, 3, 0), 0.6, 0.7, false, 30)
	while not turnDone() do S.wait(0.05) end
	orbitStop(); whine:Stop()
	S.sound(SND.Clang, O + Vector3.new(0, 4, 0), 0.4, 0.5, false, 40)

	-- 5. over the back of the turret toward the bunker: "Fire!"
	S.fov(38)
	S.focus(80, 60)
	local mp = KV.muzzle(R)
	local behind = CFrame.lookAt(O + (O + Vector3.new(0, 0, 0) - (B.Position)).Unit * 9 + Vector3.new(0, KV.Size.Y + 1.2, 0), (B * CFrame.new(0, 2, 0)).Position)
	S.camCF = behind
	S.wait(0.6)
	l = say("fire")
	S.wait(l * 0.7)
	local mpos, mdir = K.fire(KV, 152, { K = 2.2, Rock = 1.4, Rig = R })
	S.shake = math.max(S.shake, 2.2)
	S.wait(0.15)
	-- the round arrives: the bunker is erased
	S.fov(34)
	S.focus(40, 30)
	local bc = CFrame.lookAt((B * CFrame.new(-26, 6, -34)).Position, (B * CFrame.new(0, 3, 0)).Position)
	S.camCF = bc
	local hitAt = (B * CFrame.new(0, 2.6, -6)).Position
	S.wait(0.18)
	S.bigBlast(hitAt, 2.4, Color3.fromRGB(120, 108, 86))
	S.sound(SND.Expl2, hitAt, 1.0, 0.8, false, 900); S.sound(SND.Expl, hitAt, 1.0, 0.7, false, 900); S.sound(SND.Tail, hitAt, 0.9, 0.9, false, 1200)
	S.debris(hitAt + Vector3.new(0, 2, 0), 26, Color3.fromRGB(130, 124, 112), Enum.Material.Concrete, 70, 1.4, 2.2)
	-- the logs flung into the air, the concrete face gone, the mound torn open
	for _, p in bunkerParts do
		if p.Name == "Log" or p.Name == "Barrel" then
			local v = Vector3.new(rng:NextNumber(-20, 20), rng:NextNumber(30, 50), rng:NextNumber(-20, 20))
			local spin = Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(-4, 4), rng:NextNumber(-4, 4))
			local p0, cf0, tt = p.Position, p.CFrame, 0
			S.every(function(dt)
				if not p.Parent then return end
				tt += dt
				local pos = p0 + v * tt + Vector3.new(0, -40, 0) * 0.5 * tt * tt
				if pos.Y < O.Y + 0.5 then pos = Vector3.new(pos.X, O.Y + 0.5, pos.Z); v = Vector3.zero; p0 = pos; tt = 0; spin = Vector3.zero end
				p.CFrame = CFrame.new(pos) * cf0.Rotation * CFrame.Angles(spin.X * tt, spin.Y * tt, spin.Z * tt)
			end)
		elseif p:IsA("Model") then p:Destroy()
		elseif p.Name == "Mound" then
			-- (the earth cover is blown flat and spread: the heap slumps to a low torn spread of raw earth, its
			-- upper humps gone - not the same mounds left standing in a stack, recoloured)
			if p.Position.Y > O.Y + 3 then p:Destroy()
			else
				p.Size = Vector3.new(p.Size.X * 1.15, p.Size.Y * 0.4, p.Size.Z * 1.15)
				p.CFrame = p.CFrame - Vector3.new(0, p.Size.Y * 0.4, 0)
				p.Color = Color3.fromRGB(78, 66, 50):Lerp(Color3.fromRGB(52, 46, 38), rng:NextNumber()); p.Material = Enum.Material.Ground
			end
		else p:Destroy() end
	end
	-- the cloud of earth and smoke hangs over it
	local cloud = S.smoke(hitAt + Vector3.new(0, 4, 0), 30, 7, Color3.fromRGB(96, 86, 72), 6, 9, Vector3.yAxis, 60)
	K.column(hitAt + Vector3.new(0, 3, 0), 6, true)
	for _ = 1, 6 do
		S.cyl("BrokenLog", rng:NextNumber(2, 6), 0.8, CFrame.new(hitAt + Vector3.new(rng:NextNumber(-14, 14), -2.1, rng:NextNumber(-16, 6))) * A3(rng:NextNumber(-10, 10), rng:NextNumber(0, 180), 0), Color3.fromRGB(70, 54, 40), Enum.Material.Wood)
	end
	K.crater(hitAt - Vector3.new(0, 2.4, 0), 6, Color3.fromRGB(84, 72, 54), Color3.fromRGB(40, 34, 28))
	S.rubble(hitAt - Vector3.new(0, 2.2, -3), 3, rng, Color3.fromRGB(96, 90, 80))
	K.blaze(hitAt - Vector3.new(0, 1.5, 0), 1.6)
	S.wait(2.6)
	-- 6. back on the KV-2: smoke drifting from the howitzer's muzzle; the turret settles
	S.fov(40)
	S.focus(11, 8)
	local toB = (B.Position - O).Unit
	local side = toB:Cross(Vector3.yAxis)
	local e0 = CFrame.lookAt(O - toB * 13 + side * 4 + Vector3.new(0, 2.2, 0), B.Position + Vector3.new(0, 4, 0))
	S.camCF = e0
	S.focus(14, 9)
	SCN.spawn(function() S.camMove(e0, CFrame.lookAt(O - toB * 16 + side * 6 + Vector3.new(0, 3.2, 0), B.Position + Vector3.new(0, 5, 0)), 4, "linear") end)
	local wisp = S.smoke(mpos, 0, 0.4, Color3.fromRGB(180, 174, 164), 1.4, 4, (mdir + Vector3.new(0, 0.8, 0)).Unit, 25); wisp.Rate = 6; wisp.Enabled = true
	S.wait(0.6)
	l = say("gone")
	S.wait(math.max(2.4, l + 0.6))
	S.black(0.8)
	K.silence()
	S.wait(0.5)
end

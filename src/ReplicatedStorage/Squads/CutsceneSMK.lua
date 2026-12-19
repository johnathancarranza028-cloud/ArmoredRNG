local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	SMK - the Winter War, Finland, December 1939. A frozen birch forest, deep snow, low grey light. Through the trees
	a single small turret shows above the drifts - the rest of whatever it is lies hidden in the undergrowth. Its 45 mm
	barks. Finnish anti-tank rounds smack into it and whine away. Then it moves: the hull grinds forward out of the
	brush... and there's more of it. A second, bigger turret rises behind the first, swings round onto the camera - black.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1939)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 13.0, Brightness = 1.1, Ambient = Color3.fromRGB(120, 126, 136), OutdoorAmbient = Color3.fromRGB(160, 168, 182),
		FogColor = Color3.fromRGB(196, 204, 214), FogStart = 40, FogEnd = 520, ExposureCompensation = 0.15, GeographicLatitude = 61,
		Atmosphere = { Density = 0.45, Color = Color3.fromRGB(206, 214, 224), Decay = Color3.fromRGB(150, 158, 170), Haze = 2.0, Glare = 0, Offset = 0.1 } })
	S.grade({ Contrast = 0.16, Saturation = -0.45, Tint = Color3.fromRGB(230, 238, 255) })
	S.overcast(Color3.fromRGB(186, 192, 202), 120)
	local SNOW = Color3.fromRGB(232, 236, 244)
	K.ground(SNOW, Enum.Material.Snow)
	S.groundAt = function() return O.Y end
	K.snowfall(220, 0.14)

	-- THE FOREST: birches and snow-laden spruce all round, a gap where the camera (a Finnish position) looks out
	K.wood(-220, 220, -260, 120, 240, { kind = "snowbirch", h = { 22, 34 }, frost = 0.35, keep = function(x, z)
		if z > -6 and z < 30 and math.abs(x) < 14 then return false end      -- the Finnish foxhole
		if z < -2 and z > -60 and math.abs(x - 2) < 9 then return false end   -- the SMK's lane through the trees
		return true
	end })
	-- undergrowth: frosted juniper and drifts; heavy brush where the SMK hides
	for _ = 1, 110 do
		local x, z = rng:NextNumber(-140, 140), rng:NextNumber(-140, 60)
		if not (math.abs(x) < 10 and z > -6 and z < 30) and not (math.abs(x - 2) < 8 and z < -2 and z > -60) then
			K.snowPine(O + Vector3.new(x, 0, z), rng:NextNumber(3, 7))
		end
	end
	for _ = 1, 60 do K.snowMound(O + Vector3.new(rng:NextNumber(-120, 120), 0, rng:NextNumber(-140, 60)), rng:NextNumber(2, 5)) end
	-- the SMK's hide: a wall of brush and young spruce in front of its hull; only the front turret clears it
	-- a snow bank in front of the hull (only the low front turret clears it), young spruce either side
	local HIDE = {}
	-- (a drift banked up against brush: sloping toward us, its crest just under the little turret's gun)
	-- (a soft wind-blown drift: overlapping rounded mounds, never a box)
	for k2 = -3, 3 do
		local d = S.ball("Drift", Vector3.new(rng:NextNumber(5, 7), rng:NextNumber(3.4, 4.0), rng:NextNumber(6, 8)), CFrame.new(O + Vector3.new(2 + k2 * 2.4, 0.1, -28.6 + rng:NextNumber(-0.6, 0.6))) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), SNOW, Enum.Material.Snow)
		table.insert(HIDE, d)
	end
	for _, x in { -8, 12 } do K.snowMound(O + Vector3.new(x, 0.4, -28.6), rng:NextNumber(2.2, 2.8)) end
	for _, sx in { -1, 1 } do
		for k = 0, 2 do K.snowPine(O + Vector3.new(2 + sx * (5 + k * 2.4), 0, -29 - k * 2), rng:NextNumber(6, 9)) end
	end
	-- the Finnish side: a foxhole lined with logs, a Bofors 37 mm anti-tank gun in the trees to the right
	for k = -3, 3 do S.cyl("Log", 3, 0.6, CFrame.new(O + Vector3.new(k * 2.2, 0.3, 7)) * A3(0, 90, 0), Color3.fromRGB(110, 92, 72), Enum.Material.Wood) end
	for k2 = -3, 3 do S.ball("Drift", Vector3.new(4.5, 2.2, 3.6), CFrame.new(O + Vector3.new(k2 * 2.3, 0.1, 5.4 + rng:NextNumber(-0.3, 0.3))), SNOW, Enum.Material.Snow) end
	local AT = O + Vector3.new(26, 0, -2)
	local atBarrel = S.cyl("AT", 3.2, 0.22, CFrame.lookAt(AT + Vector3.new(0, 1.3, 0), O + Vector3.new(2, 2, -30)) * CFrame.new(0, 0, -1.4), Color3.fromRGB(150, 156, 160), Enum.Material.Metal)
	S.P("Shield", Vector3.new(2.2, 1.4, 0.12), CFrame.lookAt(AT + Vector3.new(0, 1.1, 0), O + Vector3.new(2, 1, -30)), Color3.fromRGB(226, 230, 236), Enum.Material.Metal)
	for _, sx in { -1, 1 } do S.P("Wheel", Vector3.new(0.25, 1.4, 1.4), CFrame.lookAt(AT + Vector3.new(0, 0.7, 0), O + Vector3.new(2, 0.7, -30)) * CFrame.new(sx * 0.9, 0, 0.3), Color3.fromRGB(60, 60, 60), Enum.Material.Rubber, Enum.PartType.Cylinder) end
	local atMuzzle = AT + (O + Vector3.new(2, 2, -30) - AT).Unit * 3 + Vector3.new(0, 1.3, 0)

	-- the Mannerheim line under fire: shell holes black in the snow, splintered trees, a knocked-out T-26 and
	-- a T-28 from the morning's attacks (stand-ins: the nearest Soviet hulls we have), the barrage behind the lines
	K.battlefield({ At = O + Vector3.new(0, 0, -30), R0 = 12, R1 = 110, Craters = 22, Debris = 14, Wrecks = { "T34", "SU76M" }, Columns = 3,
		Dir = Vector3.new(0, 0, -1), Barrage = { Min = 2.5, Max = 6, Vol = 0.4 }, Tracers = true, Ash = false, Snow = true,
		Keep = function(p) local x, z = p.X - O.X, p.Z - O.Z; return not (math.abs(x) < 16 and z > -64 and z < 34) and not K.lane(p, O + Vector3.new(-18, 0, -14), O + Vector3.new(2, 0, -36), 8) and not K.lane(p, O + Vector3.new(26, 0, -2), O + Vector3.new(2, 0, -30), 6) end })
	-- THE SMK, nose toward us down its lane, hull hidden by the brush: the front 45 mm turret shows above it
	local SP = O + Vector3.new(2, 0, -36)
	local T = S.tank("SMK", CFrame.lookAt(SP, SP + Vector3.new(0, 0, 1)))
	if not T then return end
	K.tint(T.Model, Color3.fromRGB(226, 232, 238), 0.18)
	-- (which rig is which: the small front turret is the one nearer the nose)
	local front, rear
	for _, r in T.Rigs do
		local p = (T.Base * CFrame.new(0, T.Lift or 0, 0) * r.Pivot).Position
		local z = T.Base:PointToObjectSpace(p).Z
		if not front or z < front.z then front = { r = r, z = z } end
		if not rear or z > rear.z then rear = { r = r, z = z } end
	end
	front, rear = front and front.r, rear and rear.r
	-- (the big rear turret already faces forward, its gun laid low, hidden under the boughs)
	if rear then rear.Yaw = 0; rear.Pitch = -0.05; T.place() end
	-- cut spruce boughs heaped over the big rear turret and the deck: from the front, it just looks like brush
	local BOUGHS = {}
	-- young snow-laden spruce cut and stood up round the main turret: from the front they read as a clump of
	-- undergrowth taller than the gun; only the little front turret shows
	local top, ringY, rz = 0, 0, T.Size.Z * 0.15
	if rear then
		local rpos = T.Base:PointToObjectSpace((T.Base * CFrame.new(0, T.Lift or 0, 0) * rear.Pivot).Position)
		ringY, rz = rpos.Y, rpos.Z
		for _, e in rear.Parts do top = math.max(top, T.Base:PointToObjectSpace(e[1].Position).Y + e[1].Size.Magnitude * 0.3) end
	end
	top = math.max(top, T.Size.Y)
	-- young spruce cut and stood up close round the turret (a thick clump, taller than its gun), and more cut
	-- boughs laid flat over the turret roof and the deck, so from the front there is nothing but snowy brush
	-- with a little turret poking out of it
	local spots = {
		{ -1.4, -0.6 }, { -0.5, -0.8 }, { 0.5, -0.8 }, { 1.4, -0.6 },                     -- a screen across the front, behind the small turret
		{ -2.0, 0 }, { 2.0, 0 }, { -2.2, 0.9 }, { 2.2, 0.9 },                            -- the flanks
		{ -1.7, 1.7 }, { 1.7, 1.7 }, { -0.6, 2.1 }, { 0.6, 2.1 },                        -- and behind
	}
	local deckH = ringY - 0.6
	for _, sp in spots do
		local h = (top - deckH) + rng:NextNumber(1.0, 1.8)
		local rel = CFrame.new(sp[1] + rng:NextNumber(-0.2, 0.2), deckH, rz + sp[2]) * A3(rng:NextNumber(-8, 8), rng:NextNumber(0, 360), rng:NextNumber(-8, 8))
		-- (all snow-laden spruce: a broadleaf bush in full green leaf gives the hide away in a Finnish December)
		local b = S.prop("SnowPine", T.Base * rel, h)
		if b then table.insert(BOUGHS, { m = b, rel = T.Base:ToObjectSpace(b:GetPivot()), side = (sp[1] < 0) and -1 or 1, h = h, lift = deckH, kind = "stood" }) end
	end
	-- boughs laid across the turret roof and the engine deck (on their sides, tips overhanging)
	for _, lay in { { -0.5, -0.2, 25 }, { 0.6, 0.3, -35 }, { 0, -0.9, 95 }, { -0.2, 1.1, 70 }, { 0.4, 2.0, 10 } } do
		local h = rng:NextNumber(2.4, 3.2)
		local rel = CFrame.new(lay[1], top - 0.25, rz + lay[2]) * A3(0, lay[3], 0) * CFrame.new(-h / 2, 0, 0) * A3(rng:NextNumber(-10, 10), 0, -86)
		local b = S.prop("SnowPine", T.Base * rel, h)
		if b then table.insert(BOUGHS, { m = b, rel = T.Base:ToObjectSpace(b:GetPivot()), side = (lay[1] < 0) and -1 or 1, h = h, lift = top - 0.25, kind = "laid" }) end
	end
	-- (until it moves they ride on the hull; once the hull lurches forward each one goes over the side - stood
	-- ones topple outward off the hull, laid ones slide back off the deck - and lands in the snow, where it
	-- stays as the tank drives on out from under them)
	local bough = S.every(function(dt)
		for _, b in BOUGHS do
			if not b.m.Parent then continue end
			if not b.falling then
				b.m:PivotTo(T.Base * b.rel)
			else
				if not b.w0 then
					b.w0 = b.m:GetPivot(); b.t = 0
					-- stood: topple sideways (about the hull's long axis); laid: roll back off the rear of the deck
					local fwd = Vector3.new(T.Base.LookVector.X, 0, T.Base.LookVector.Z).Unit
					local right = Vector3.yAxis:Cross(fwd).Unit * -1
					if b.kind == "stood" then b.out = right * b.side
					else b.out = (-fwd + right * b.side * 0.4).Unit end
					-- (turning about up x out tips the top over toward `out`)
					b.axis = Vector3.yAxis:Cross(b.out).Unit
					b.drop = b.lift + 0.1
				end
				b.t += dt
				local p = math.min(1, (b.t / 0.85) ^ 2)
				local ang = (b.kind == "stood" and math.rad(82) or math.rad(40)) * p
				local base = b.w0.Position
				local cf = CFrame.new(base + b.out * (b.kind == "stood" and 0.8 or 2.2) * p - Vector3.new(0, b.drop * p, 0))
					* CFrame.fromAxisAngle(b.axis, ang) * b.w0.Rotation
				b.m:PivotTo(cf)
				if p >= 1 and not b.landed then
					b.landed = true
					S.smoke(base + b.out * 1.5 - Vector3.new(0, b.drop - 0.4, 0), 10, 1.4, SNOW, 4, 2, Vector3.yAxis, 70)
				end
			end
		end
	end)
	local eye = O + Vector3.new(0, 1.4, 12)
	local idle = S.sound(K.ENG.Soviet, SP + Vector3.new(0, 2, 0), 0.2, 0.6, true, 50)
	local wind = S.sound(SND.Wind, O + Vector3.new(0, 4, 0), 0.4, 0.75, true, 200)

	local say = K.voices({
		what = { "FINN", "What is that? Only a small turret..." },
		fire = { "FINN", "Fire! Fire!" },
		again = { "FINN", "Hit it again!" },
		moving = { "FINN", "It's moving... There's another turret!" },
	}, {
		FINN = { Id = "5", Speed = 1.2, Pitch = 0, Radio = false, Vol = 1.3 },
	})
	local function atShot(local_)
		K.bounce(T, atMuzzle, local_, { Cal = 37, K = 0.45, Dust = SNOW })
	end
	local function frontFire()
		if not front then return end
		local mp, dir = T.muzzle(front)
		S.gunBlast(mp, dir, 0.6, { Cal = 45, Smoke = 0.6, Dust = SNOW })
		S.sound(SND.G45, mp, 1, 1, false, 200)
		SCN.spawn(function()
			local b = atMuzzle + Vector3.new(rng:NextNumber(-4, 4), -1, rng:NextNumber(-3, 3))
			S.tracer(mp, b, Color3.fromRGB(255, 150, 90), 600, 0.18)
			S.geyser(b, SNOW, 0.8)
			S.sound(SND.Expl, b, 0.6, 1.2, false, 200)
		end)
	end

	-- 1. the forest: low through the birches from the Finnish foxhole, snow falling; a little turret in the brush
	S.fov(48)
	S.focus(40, 30)
	local c0 = CFrame.lookAt(eye + Vector3.new(-3, 0.2, 0), SP + Vector3.new(0, 3, 0))
	S.camCF = c0
	S.unblack(1.6)
	K.card({ "SUMMA, KARELIAN ISTHMUS", "17 December 1939" }, 4.5)
	SCN.spawn(function() S.camMove(c0, CFrame.lookAt(eye + Vector3.new(-1, 0.3, 0), SP + Vector3.new(0, 3, 0)), 6, "linear") end)
	if front then K.traverse(T, eye, 0.15, front) end
	S.wait(2.0)
	local l = say("what")
	S.wait(l + 0.6)
	-- 2. the little 45 fires; the Bofors answers - the round sparks off and whines away
	frontFire()
	S.wait(0.9)
	l = say("fire")
	S.wait(l * 0.5)
	S.fov(30)
	S.focus(30, 20)
	S.camCF = CFrame.lookAt(eye + Vector3.new(2, 0.4, -2), SP + Vector3.new(0, 3, 0))
	atShot(Vector3.new(0.4, T.Size.Y * 0.85, -T.Size.Z * 0.3))
	S.wait(1.4)
	frontFire()
	S.wait(0.8)
	l = say("again")
	atShot(Vector3.new(-0.3, T.Size.Y * 0.8, -T.Size.Z * 0.4))
	S.wait(1.0)
	atShot(Vector3.new(0.6, T.Size.Y * 0.7, -T.Size.Z * 0.5))
	S.wait(1.4)

	-- 3. it moves: engine roars, the hull grinds forward through the brush, snow sliding off; there's MORE of it
	idle.Volume = 0.6 * S.vol; idle.PlaybackSpeed = 0.85
	local trk = S.sound(K.ENG.Tracks, SP + Vector3.new(0, 2, 0), 0.6, 0.7, true, 60)
	local drv = K.drive(T, K.line(SP, SP + Vector3.new(0, 0, 40)), 0)
	drv.want = 1.8; drv.acc = 1
	do
		local order = {}
		for _, b in BOUGHS do if b.kind == "laid" then table.insert(order, b) end end
		for _, b in BOUGHS do if b.kind == "stood" then table.insert(order, b) end end
		for i, b in order do SCN.delay(0.45 + i * 0.22 + rng:NextNumber(0, 0.15), function() b.falling = true end) end
	end
	-- the brush in its way gets pushed over and flattened as the hull reaches it
	S.every(function()
		for i = #HIDE, 1, -1 do
			local h = HIDE[i]
			if h and h.Parent then
				local hp = h:IsA("Model") and h:GetPivot().Position or h.Position
				if (T.Base.Position + T.Base.LookVector * T.Size.Z * 0.5 - hp).Magnitude < 3 then
					if h:IsA("Model") then h:PivotTo(h:GetPivot() * CFrame.new(0, -1, 1.5) * A3(70, 0, 0)) else h.Transparency = 1 end
					table.remove(HIDE, i)
					S.smoke(hp + Vector3.new(0, 1, 0), 10, 1.6, SNOW, 4, 2, Vector3.yAxis, 70)
				end
			end
		end
	end)
	S.fov(40)
	S.focus(18, 14)
	local side = CFrame.lookAt(O + Vector3.new(-18, 2.2, -14), SP + Vector3.new(0, 2.5, 6))
	S.camCF = side
	local sideTrack = S.every(function() S.camCF = CFrame.lookAt(side.Position, T.Base.Position + Vector3.new(0, 3, 2)) end)
	l = say("moving")
	-- the hull machine guns rake the Finnish line: tracer into the snow, puffs kicked up along the logs
	local rake = true
	SCN.spawn(function()
		while rake and S.folder.Parent do
			local from = (T.Base * CFrame.new(0.6, T.Size.Y * 0.55, -T.Size.Z * 0.45)).Position
			S.sound(SND.MG, from, 0.6, 1.0, false, 120)
			for _ = 1, 9 do
				local b = O + Vector3.new(rng:NextNumber(-10, 28), 0.3, rng:NextNumber(0, 10))
				SCN.spawn(S.tracer, from, b, Color3.fromRGB(255, 130, 90), 700, 0.12)
				SCN.delay(0.08, function() S.smoke(b, 4, 0.6, SNOW, 3, 1, Vector3.yAxis, 40) end)
				task.wait(0.07)
			end
			task.wait(rng:NextNumber(0.3, 0.7))
		end
	end)
	S.wait(4.6)
	rake = false
	sideTrack()
	-- 4. the big rear turret comes round onto us... the 76 lines up on the lens - black
	drv.want = 0; drv.acc = 3
	S.fov(16)
	S.focus(30, 10)
	local done = rear and select(1, K.traverse(T, eye, 0.5, rear))
	local whine = S.sound(SND.Gear, T.Base.Position + Vector3.new(0, 4, 0), 0.5, 0.6, true, 40)
	local face = S.every(function()
		local tgt = rear and (T.Base * CFrame.new(0, T.Lift or 0, 0) * rear.Pivot).Position or T.Base.Position
		S.camCF = CFrame.lookAt(eye + Vector3.new(0, 0.6, 0), tgt + Vector3.new(0, 0.4, 0))
	end)
	local w0 = os.clock()
	while done and not done() and os.clock() - w0 < 6 do S.wait(0.05) end
	whine:Stop()
	S.wait(0.6)
	if rear then
		local mp, dir = T.muzzle(rear)
		S.gunBlast(mp, dir, 1.2, { Cal = 76, Smoke = 0.4, Dust = SNOW })
		S.sound(SND.G76, mp, 1, 0.95, false, 300)
	end
	S.wait(0.06)
	face()
	S.black(0)
	K.silence()
	S.wait(1.4)
end

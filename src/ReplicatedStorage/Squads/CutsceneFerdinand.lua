local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	FERDINAND - Kursk, the northern face, July 1943. Ripe wheat to the horizon under a hot white sky. A line of
	Ferdinands wades through it abreast, casemates rocking. Two kilometres off, T-34s come over a low ridge.
	"Range two thousand two hundred." The 88s go off one after another - and far away, one by one, the T-34s stop and burn.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1943)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 11.4, Brightness = 3.0, Ambient = Color3.fromRGB(110, 102, 86), OutdoorAmbient = Color3.fromRGB(170, 160, 136),
		FogColor = Color3.fromRGB(222, 212, 184), FogStart = 300, FogEnd = 2200, ExposureCompensation = -0.05, GeographicLatitude = 51,
		Atmosphere = { Density = 0.28, Color = Color3.fromRGB(230, 220, 196), Decay = Color3.fromRGB(180, 160, 120), Haze = 1.6, Glare = 0.6, Offset = 0.1 } })
	S.grade({ Contrast = 0.14, Saturation = -0.06, Tint = Color3.fromRGB(255, 246, 228) })
	K.ground(Color3.fromRGB(176, 146, 72))
	S.groundAt = function() return O.Y end

	-- THE WHEAT: stalks wherever the camera goes close, a golden sea beyond
	K.wheat(-500, 500, -900, 300, function(x, z) return math.abs(x) < 58 and z > -60 and z < 62 end, 2.6)
	-- (further out: bigger stalk tiles, sparser, so the field keeps its texture into the distance)
	for x = -150, 150, 24 do for z = -84, -230, -24 do
		K.prop("WheatTile", O + Vector3.new(x + rng:NextNumber(-4, 4), 0, z + rng:NextNumber(-4, 4)), rng:NextNumber(3.0, 3.6))
	end end
	-- the plain beyond: strips of different crops and fallow, field margins, a gully of scrub
	local CROPS = { Color3.fromRGB(184, 152, 74), Color3.fromRGB(196, 166, 92), Color3.fromRGB(150, 140, 72), Color3.fromRGB(120, 124, 66), Color3.fromRGB(170, 132, 70) }
	for z = -240, -700, -46 do
		local x = -700
		while x < 700 do
			local w = rng:NextNumber(80, 220)
			local p = S.P("Strip", Vector3.new(w, 0.08, rng:NextNumber(38, 46)), CFrame.new(O + Vector3.new(x + w / 2, 0.1, z)) * A3(0, rng:NextNumber(-2, 2), 0), CROPS[rng:NextInteger(1, #CROPS)], Enum.Material.Grass)
			p.CastShadow = false
			x += w + rng:NextNumber(2, 6)
		end
	end
	for _ = 1, 40 do K.bush(O + Vector3.new(rng:NextNumber(-600, 600), 0, rng:NextNumber(-680, -260)), rng:NextNumber(3, 5)) end
	-- (tree belts along the ridge crest, standing on it - not floating over the slope)
	for x = -700, 700, 30 do
		if rng:NextNumber() < 0.6 then K.smallTree(O + Vector3.new(x + rng:NextNumber(-10, 10), 8, -880 + rng:NextNumber(-14, 14)), rng:NextNumber(12, 20)) end
	end
	-- a dirt track across the field, telegraph poles along it, a balka (gully) with scrub, a burnt village far off
	S.P("Track", Vector3.new(7, 0.08, 1200), CFrame.new(O + Vector3.new(110, 0.08, -300)) * A3(0, 8, 0), Color3.fromRGB(150, 126, 90), Enum.Material.Ground)
	S.poles(O + Vector3.new(120, 0, 200), O + Vector3.new(60, 0, -900), 26, rng)
	K.wood(-420, -260, -600, -380, 40, { h = { 18, 26 } })
	K.wood(260, 460, -760, -560, 40, { h = { 18, 26 } })
	for i = 0, 4 do S.house(CFrame.new(O + Vector3.new(-300 + i * 26, 0, -820)) * A3(0, rng:NextNumber(-20, 20), 0), 12, 8, 4.5, rng, { Wall = Color3.fromRGB(196, 186, 160), Roof = Color3.fromRGB(150, 130, 80), RoofMat = Enum.Material.Grass, Ruined = i % 2 == 1 }) end
	S.onionChurch(CFrame.new(O + Vector3.new(-200, 0, -840)), Color3.fromRGB(220, 214, 200))
	-- the ridge the T-34s come over, and the smoke of the battle all along the horizon
	local RZ = -720
	K.wedge(Vector3.new(1400, 8, 160), CFrame.new(O + Vector3.new(0, 4, RZ - 60)) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(150, 140, 74), Enum.Material.Grass)
	S.P("RidgeTop", Vector3.new(1400, 8, 300), CFrame.new(O + Vector3.new(0, 4, RZ - 290)), Color3.fromRGB(150, 140, 74), Enum.Material.Grass)
	-- (the ridge face is not one flat colour: patches of rank grass, sunflower and stubble, scrub along the crest)
	local RCOL = { Color3.fromRGB(128, 126, 66), Color3.fromRGB(168, 150, 84), Color3.fromRGB(112, 118, 62), Color3.fromRGB(176, 160, 96) }
	for x = -660, 660, 70 do
		for k = 0, 1 do
			local zc = RZ - 60 + (k == 0 and 30 or -30) + rng:NextNumber(-10, 10)
			local w = rng:NextNumber(50, 110)
			local patch = S.P("RidgePatch", Vector3.new(w, 0.12, rng:NextNumber(30, 60)), CFrame.new(O + Vector3.new(x + rng:NextNumber(-20, 20), 0, zc)), RCOL[rng:NextInteger(1, #RCOL)], Enum.Material.Grass)
			-- lay it on the wedge's slope (8 studs over 160)
			local rise = (RZ - 60 + 80 - zc) / 160
			patch.CFrame = CFrame.new(O + Vector3.new(patch.Position.X - O.X, 8 * math.clamp(rise, 0, 1) + 0.12, zc)) * CFrame.Angles(math.atan(8 / 160), 0, 0)
			patch.CastShadow = false
		end
		if rng:NextNumber() < 0.7 then K.bush(O + Vector3.new(x + rng:NextNumber(-25, 25), 8, RZ - 150 + rng:NextNumber(-6, 6)), rng:NextNumber(4, 7)) end
	end
	S.distantWar(O + Vector3.new(0, 0, -400), 900, 9, rng, 220, 320)
	for _, p in { Vector3.new(-380, 0, -760), Vector3.new(240, 0, -880), Vector3.new(500, 0, -700), Vector3.new(-600, 0, -600) } do K.column(O + p, 12, true) end
	-- the steppe's shelter belts: lines of poplar and acacia planted along the field edges (they break the plain
	-- into fields and give the eye something between the wheat and the ridge), with gaps where the tracks cross
	for _, bz in { -330, -470, -610 } do
		local x = -640
		while x < 640 do
			if rng:NextNumber() < 0.8 then
				local p = O + Vector3.new(x + rng:NextNumber(-3, 3), 0, bz + rng:NextNumber(-3, 3))
				if rng:NextNumber() < 0.55 then K.smallTree(p, rng:NextNumber(10, 16)) else K.bush(p, rng:NextNumber(4, 7)) end
			end
			x += rng:NextNumber(9, 16)
			if rng:NextNumber() < 0.04 then x += rng:NextNumber(30, 60) end
		end
	end
	-- haystacks and stooks left standing in the cut fields
	for _ = 1, 34 do
		local p = O + Vector3.new(rng:NextNumber(-500, 500), 0, rng:NextNumber(-700, -250))
		if math.abs(p.X - O.X) > 40 or p.Z < O.Z - 300 then S.haystack(p, rng) end
	end
	-- a T-34 knocked out earlier, burnt-out in the wheat closer in
	local old = S.tank("T34_1943", CFrame.lookAt(O + Vector3.new(-90, 0, -260), O + Vector3.new(-80, 0, -250)))
	if old then K.char(old.Model, 0.75); K.column(old.Base.Position + Vector3.new(0, 3, 0), 4, true) end

	-- the battle all over the plain: shell holes torn in the crops, a knocked-out Panzer IV and a burnt Soviet
	-- truck, the barrage rolling along the horizon, tracer over the far fields
	K.battlefield({ At = O + Vector3.new(0, 0, -330), R0 = 0, R1 = 260, Craters = 34, Debris = 4, Wrecks = { "PzIVH", "ZiS5Truck", "T34", "T34_1943", "PzIIIL" }, Columns = 6,
		Dir = Vector3.new(0, 0, -1), Barrage = { Min = 1.5, Max = 4, Vol = 0.45 }, Tracers = true, Ash = true, Dirt = Color3.fromRGB(150, 126, 80), Mud = Color3.fromRGB(80, 66, 46),
		Keep = function(p) return p.Z < O.Z - 90 and math.abs(p.X - O.X) < 300 end })
	-- THE LINE: three Ferdinands abreast, rolling slowly north through the wheat
	local LINE = {}
	for i, x in { -28, 0, 28 } do
		local z0 = 50 + (i == 2 and -8 or 0)
		local F = S.tank("Ferdinand", CFrame.lookAt(O + Vector3.new(x, 0, z0), O + Vector3.new(x, 0, z0 - 1)))
		if F then
			local c = K.drive(F, K.line(O + Vector3.new(x, 0, z0), O + Vector3.new(x, 0, z0 - 400)), 2.2)
			-- dust thrown up behind the tracks through the stalks
			local d = S.smoke(F.Base.Position, 0, 2.2, Color3.fromRGB(190, 170, 120), 2, 4, Vector3.new(0, 0.4, 1), 40); d.Rate = 5; d.Enabled = true
			local dk = d.Parent:Clone(); d.Parent:Destroy(); dk.Parent = S.folder; dk:FindFirstChildOfClass("ParticleEmitter").Enabled = true
			S.every(function() dk.CFrame = F.Base * CFrame.new(0, 0.6, F.Size.Z * 0.45) end)
			table.insert(LINE, { F = F, c = c })
		end
	end
	-- the wheat goes down under them: every stalk card the hull rolls over is pressed flat, laid over in the
	-- direction of travel and darkened, so each Ferdinand leaves a flattened lane through the field behind it
	do
		local cards = {}
		for _, m in S.folder:GetChildren() do
			if m.Name == "WheatTile" then
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") then
						for li, L in LINE do
							local lx = L.F.Base:PointToObjectSpace(p.Position).X
							if math.abs(lx) < L.F.Size.X * 0.5 + 1.2 then table.insert(cards, { p = p, L = L }) end
						end
					end
				end
			end
		end
		local Y = Vector3.yAxis
		S.every(function(dt)
			for i = #cards, 1, -1 do
				local c = cards[i]
				local p, F = c.p, c.L.F
				if not p.Parent then table.remove(cards, i)
				elseif not c.t then
					local l = F.Base:PointToObjectSpace(p.Position)
					if l.Z > -F.Size.Z * 0.55 and l.Z < F.Size.Z * 0.5 and math.abs(l.X) < F.Size.X * 0.5 + 0.6 then
						c.t = 0
						c.cf0 = p.CFrame
						c.bottom = p.Position - p.CFrame.UpVector * p.Size.Y / 2
						local fwd = Vector3.new(F.Base.LookVector.X, 0, F.Base.LookVector.Z).Unit
						c.axis = Y:Cross(fwd).Unit
						c.ang = math.rad(rng:NextNumber(74, 86))
						c.col = p.Color
					end
				else
					c.t = math.min(1, c.t + dt / 0.35)
					local k = 1 - (1 - c.t) ^ 2
					p.CFrame = CFrame.new(c.bottom - Vector3.new(0, 0.12 * k, 0)) * CFrame.fromAxisAngle(c.axis, c.ang * k) * c.cf0.Rotation * CFrame.new(0, p.Size.Y / 2, 0)
					p.Color = c.col:Lerp(Color3.fromRGB(130, 108, 60), 0.35 * k)
					if c.t >= 1 then table.remove(cards, i) end
				end
			end
		end)
	end
	local eng = S.sound(K.ENG.Maybach, O + Vector3.new(0, 2, 40), 0.7, 0.75, true, 120)
	S.every(function() if LINE[2] then eng.Parent.CFrame = CFrame.new(LINE[2].F.Base.Position) end end)
	local trk = S.sound(K.ENG.Tracks, O + Vector3.new(0, 2, 40), 0.5, 0.8, true, 60)
	if LINE[2] then LINE[2].F.__eng = eng; LINE[2].F.__trk = trk end
	S.every(function() if LINE[2] then trk.Parent.CFrame = CFrame.new(LINE[2].F.Base.Position) end end)

	-- THE T-34s on the ridge, coming down toward them
	local REDS = {}
	for i = 1, 5 do
		local x = -260 + i * 90 + rng:NextNumber(-20, 20)
		local z = RZ - 30 + rng:NextNumber(-20, 20)
		local T = S.tank(i % 2 == 0 and "T34_1943" or "T34", CFrame.new(), { Lite = 0.25 })
		if T then
			local p0 = O + Vector3.new(x, 0, z)
			local c = K.drive(T, K.line(p0, p0 + Vector3.new(rng:NextNumber(-20, 20), 0, 500)), 5)
			local d = S.smoke(p0, 0, 4, Color3.fromRGB(196, 180, 140), 2, 6, Vector3.new(0, 0.3, -1), 30); d.Rate = 6; d.Enabled = true
			local dk = d.Parent:Clone(); d.Parent:Destroy(); dk.Parent = S.folder; dk:FindFirstChildOfClass("ParticleEmitter").Enabled = true
			S.every(function() if c.v > 0.5 then dk.CFrame = T.Base * CFrame.new(0, 0.6, T.Size.Z * 0.5) else dk:FindFirstChildOfClass("ParticleEmitter").Enabled = false end end)
			table.insert(REDS, { T = T, c = c })
		end
	end
	local function lay(F, tgt) K.traverse(F, tgt, 0.1) end
	-- a long lens looks through 2 km of summer haze: thin it while we are on the telephoto so the ridge reads
	local function tele(on)
		local atm = game.Lighting:FindFirstChildOfClass("Atmosphere")
		if atm then atm.Density = on and 0.22 or 0.28; atm.Haze = on and 1.0 or 1.6; atm.Glare = on and 0.2 or 0.6 end
	end

	local say = K.voices({
		tanks = { "COMMANDER", "Russian tanks on the ridge. Eleven o'clock." },
		halt = { "COMMANDER", "All Ferdinands, halt! Range two thousand two hundred." },
		fire = { "COMMANDER", "Fire at will." },
		hit = { "GUNNER", "Hit. He's burning." },
		next = { "COMMANDER", "Next. The one on the right." },
		bounce = { "GUNNER", "Another one off the front plate. They can't get through." },
		hit2 = { "GUNNER", "Hit!" },
		advance = { "COMMANDER", "Advance. Panzer marsch." },
	}, {
		COMMANDER = { Id = "1", Speed = 0.98, Pitch = -2 }, GUNNER = { Id = "5", Speed = 1.02, Pitch = -2 },
	})

	-- 1. low in the wheat: the stalks sway, and the first Ferdinand comes looming through them
	S.fov(46)
	S.focus(26, 18)
	local F1 = LINE[2] and LINE[2].F
	local c0 = CFrame.lookAt(O + Vector3.new(9, 3.1, 14), O + Vector3.new(0, 3, 40))
	S.camCF = c0
	S.unblack(1.4)
	K.card({ "KURSK, PONYRI", "9 July 1943" }, 4.5)
	local track = S.every(function()
		if not F1 then return end
		S.camCF = CFrame.lookAt(O + Vector3.new(9, 3.1, 14), F1.Base.Position + Vector3.new(0, 3, 0))
	end)
	S.wait(5.0)
	track()
	-- 2. high, behind the line: three casemates wading through the gold, the ridge far ahead
	S.fov(40)
	S.focus(200, 300)
	local h0 = S.camCF
	local trackH = S.every(function()
		local b = F1 and F1.Base.Position or O
		S.camCF = CFrame.lookAt(b + Vector3.new(-16, 10, 30), b + Vector3.new(4, -4, -70))
	end)
	local l = say("tanks")
	S.wait(l + 1.0)
	-- 3. a telephoto on the ridge: the T-34s coming down through the haze
	trackH()
	S.fov(9)
	S.focus(600, 400)
	local rp = REDS[3] and REDS[3].T.Base.Position or (O + Vector3.new(0, 0, RZ))
	S.camCF = CFrame.lookAt(O + Vector3.new(4, 5, 0), rp + Vector3.new(0, 2, 0))
	tele(true)
	local teleTrack = S.every(function()
		local r = REDS[3] and REDS[3].T.Base.Position or rp
		S.camCF = CFrame.lookAt(O + Vector3.new(4, 5, 0), r + Vector3.new(0, 3, 0))
	end)
	S.wait(2.6)
	teleTrack()
	tele(false)
	-- 4. halt; the long guns come round
	for _, L in LINE do L.c.want = 0; L.c.acc = 2 end
	l = say("halt")
	S.fov(38)
	S.focus(10, 8)
	local F3 = LINE[3] and LINE[3].F
	if F3 then
		local fb = F3.Base
		local q0 = CFrame.lookAt((fb * CFrame.new(-6.5, 4.6, -8)).Position, (fb * CFrame.new(0, 2.4, 0)).Position)
		S.camCF = q0
		SCN.spawn(function() S.camMove(q0, CFrame.lookAt((fb * CFrame.new(-7.5, 4.8, -9.5)).Position, (fb * CFrame.new(0, 2.5, 0)).Position), 4, "linear") end)
	end
	for i, L in LINE do if REDS[i + 1] then lay(L.F, REDS[i + 1].T.Base.Position) end end
	S.wait(math.max(2.6, l + 0.4))
	l = say("fire")
	S.wait(l * 0.6)
	-- 5. they fire: each round 2 km downrange, ~2.5 s in flight; the T-34s stop and burn one by one
	local function volley(i, tgt)
		local L = LINE[i]
		if not (L and tgt) then return end
		local mp = K.fire(L.F, 88, { K = 1.6, Rock = 0.5, Smoke = 0.7, Dust = Color3.fromRGB(196, 176, 120) })
		local b = tgt.T.Base.Position + Vector3.new(0, 1.6, 0)
		SCN.delay(2.4, function()
			tgt.c.want = 0; tgt.c.v = 0
			K.kill(tgt.T)
			S.sound(SND.Boom, b, 0.8, 0.9, false, 3000)
		end)
	end
	volley(3, REDS[4])
	S.wait(0.7)
	volley(1, REDS[2])
	S.wait(0.5)
	volley(2, REDS[3])
	S.wait(1.4)
	-- (telephoto again: across the haze, the first one goes up... then the second... the third)
	S.fov(10)
	S.focus(600, 400)
	local mid = REDS[3] and REDS[3].T.Base.Position or (O + Vector3.new(0, 0, RZ + 80))
	-- (from out in front of the line and up on a hummock, clear of the dust the 88s just blew up off the field)
	local fz = (F1 and F1.Base.Position.Z or O.Z) - 30
	S.camCF = CFrame.lookAt(Vector3.new(O.X - 30, O.Y + 12, fz), mid + Vector3.new(0, 2, 0))
	tele(true)
	S.wait(2.4)
	l = say("hit")
	S.wait(l + 0.4)
	tele(false)
	-- the T-34s fire back on the move: flashes on the ridge, shells howling in and bursting in the wheat round
	-- the line, one smacking off a Ferdinand's 200 mm front and spinning away
	S.fov(40); S.focus(14, 10)
	local Fm = LINE[1] and LINE[1].F
	-- (the lens held just above the ears of the wheat, so the casemate stands clear of it)
	if Fm then S.camCF = CFrame.lookAt(Fm.Base.Position + Vector3.new(-11, 5.0, -15), Fm.Base.Position + Vector3.new(0, 2.4, 0)) end
	local aims = { Vector3.new(0.4, 0.5, -0.5), Vector3.new(-0.6, 0.78, -0.42), Vector3.new(0.2, 0.32, -0.5), Vector3.new(-0.3, 0.6, -0.46) }
	local ai = 0
	for k = 1, 7 do
		local R2 = REDS[(k % #REDS) + 1]
		if R2 and not R2.T.Dead then
			local rp2 = R2.T.Base.Position + Vector3.new(0, 2.4, 0)
			-- (the T-34's 76 firing at the casemate: the battlefield's muzzle blast at its own muzzle)
			local rmp, rmd = R2.T.muzzle(R2.T.Turret)
			S.gunBlast(rmp, rmd, 0.85, { Cal = 76, Tank = R2.T, Dust = false, Shake = false, Smoke = 0.6 })
			SCN.delay(1.4, function()
				if k % 2 == 1 and Fm then
					-- (a 76 mm round against 200 mm of armour: it rings off the casemate front and goes spinning away)
					ai = ai % #aims + 1
					local a = aims[ai]
					K.bounce(Fm, rp2, Vector3.new(a.X, Fm.Size.Y * a.Y, Fm.Size.Z * a.Z), { Blast = false, Rock = 0.4 })
					if ai == 2 then say("bounce") end
				else
					local b = O + Vector3.new(rng:NextNumber(-50, 50), 0, rng:NextNumber(-30, 30))
					S.geyser(b, Color3.fromRGB(170, 140, 80), 1.4); S.sound(SND.Expl, b, 0.9, 1, false, 300)
					S.shake = math.max(S.shake, 0.9)
				end
			end)
		end
		S.wait(rng:NextNumber(0.45, 0.75))
	end
	S.wait(2.2)
	l = say("next")
	S.wait(l * 0.6)
	volley(2, REDS[5])
	volley(1, REDS[1])
	S.wait(2.6)
	say("hit2")
	S.wait(1.6)
	-- 6. down in the wheat as the line rolls on past, the ridge burning
	for _, L in LINE do L.c.want = 2.2 end
	l = say("advance")
	S.fov(44)
	S.focus(12, 8)
	local fin = F1 and F1.Base.Position or O
	local e0 = CFrame.lookAt(fin + Vector3.new(-7, 4.8, 12), fin + Vector3.new(4, 2.5, -60))
	S.camCF = e0
	S.focus(40, 40)
	local estop = S.every(function() local b = (F1 and F1.Base.Position or fin); S.camCF = CFrame.lookAt(e0.Position, b:Lerp(O + Vector3.new(0, 4, RZ), 0.06) + Vector3.new(0, 2.5, 0)) end)
	S.wait(math.max(4.5, l + 1))
	S.black(1.0)
	estop()
	K.silence()
	S.wait(0.4)
end

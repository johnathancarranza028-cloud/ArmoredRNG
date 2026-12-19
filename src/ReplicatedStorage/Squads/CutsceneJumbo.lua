local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	M4A3E2 JUMBO - the Bastogne relief, Assenois, 26 December 1944. Snow on a shattered village street. An engine
	roars behind a brick garden wall... the Jumbo comes through it in a burst of bricks and snow, swings down the
	street - and the Germans at the far end open up. Round after round rings off its thick front plates and goes
	spinning into the sky. It keeps coming. Then it stops, lays its 76, and answers.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1226)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 15.6, Brightness = 1.3, Ambient = Color3.fromRGB(100, 104, 112), OutdoorAmbient = Color3.fromRGB(150, 156, 168),
		FogColor = Color3.fromRGB(176, 182, 192), FogStart = 80, FogEnd = 700, ExposureCompensation = 0.1, GeographicLatitude = 50,
		Atmosphere = { Density = 0.4, Color = Color3.fromRGB(190, 196, 206), Decay = Color3.fromRGB(110, 114, 124), Haze = 1.8, Glare = 0, Offset = 0.1 } })
	S.grade({ Contrast = 0.18, Saturation = -0.35, Tint = Color3.fromRGB(236, 242, 255) })
	S.overcast(Color3.fromRGB(176, 180, 188), 140)
	local SNOW = Color3.fromRGB(226, 230, 238)
	K.ground(SNOW, Enum.Material.Snow)
	S.groundAt = function() return O.Y end
	K.snowfall(320, 0.15)

	-- THE STREET: running away from the wall (-Z), stone and brick houses on both sides, shelled and burning
	S.P("Street", Vector3.new(14, 0.12, 260), CFrame.new(O + Vector3.new(0, 0.06, -120)), Color3.fromRGB(150, 150, 156), Enum.Material.Snow)
	for _, sx in { -2.2, 2.2 } do S.P("Track", Vector3.new(1.1, 0.14, 260), CFrame.new(O + Vector3.new(sx, 0.08, -120)), Color3.fromRGB(110, 106, 104), Enum.Material.Mud) end
	local COLS = { Color3.fromRGB(150, 140, 126), Color3.fromRGB(128, 84, 66), Color3.fromRGB(170, 164, 150), Color3.fromRGB(120, 116, 108) }
	K.street(O + Vector3.new(-8, 0, -6), O + Vector3.new(-8, 0, -200), Vector3.new(1, 0, 0), { Cols = COLS, Ruined = true, RuinK = 0.4, FMin = 2, FMax = 3, MinW = 10, MaxW = 16, Pitched = true, Snow = true, Holes = 0.6 })
	K.street(O + Vector3.new(8, 0, -6), O + Vector3.new(8, 0, -200), Vector3.new(-1, 0, 0), { Cols = COLS, Ruined = true, RuinK = 0.4, FMin = 2, FMax = 3, MinW = 10, MaxW = 16, Pitched = true, Snow = true, Holes = 0.6 })
	-- the street closes on the village church across its far end
	S.P("Nave", Vector3.new(30, 14, 14), CFrame.new(O + Vector3.new(0, 7, -214)), Color3.fromRGB(150, 144, 134), Enum.Material.Cobblestone)
	S.P("Tower", Vector3.new(8, 30, 8), CFrame.new(O + Vector3.new(0, 15, -206)), Color3.fromRGB(146, 140, 130), Enum.Material.Cobblestone)
	S.cone("Spire", 8.6, 14, CFrame.new(O + Vector3.new(0, 37, -206)), Color3.fromRGB(70, 74, 80), Enum.Material.Slate)
	S.P("NaveRoof", Vector3.new(31, 1, 15), CFrame.new(O + Vector3.new(0, 14.5, -214)), Color3.fromRGB(228, 232, 240), Enum.Material.Snow)
	K.blaze(O + Vector3.new(8, 15, -214), 2)
	-- snow on the rubble heaps, a burnt-out halftrack, a telegraph pole down across the gutter
	-- (heaped in the gutters against the house fronts - never out in the lane the tank drives down)
	for _ = 1, 8 do S.rubble(O + Vector3.new(rng:NextNumber(4.8, 6.6) * (rng:NextNumber() < 0.5 and -1 or 1), 0, rng:NextNumber(-180, -14)), rng:NextNumber(1.0, 1.8), rng, Color3.fromRGB(150, 146, 140)) end
	local ht = S.tank("Sdkfz251_22", CFrame.lookAt(O + Vector3.new(-5.2, 0, -78), O + Vector3.new(-6, 0, -68)) * A3(0, 0, -6))
	if ht then K.char(ht.Model, 0.6); K.blaze(ht.Base.Position + Vector3.new(0, 2, 0), 1) end
	K.blaze(O + Vector3.new(-12, 9, -150), 2.5)
	K.wood(-200, 200, 30, 120, 60, { kind = "snow", h = { 24, 34 } })

	-- the shelled street: craters in the snow along its edges, kit and debris, the artillery still falling on the
	-- far side of the village, tracer arcing over the roofs
	K.battlefield({ At = O + Vector3.new(0, 0, -100), R0 = 0, R1 = 110, Craters = 10, Debris = 30, Columns = 4, Dir = Vector3.new(0, 0, -1),
		Barrage = { Min = 2.5, Max = 6, Vol = 0.4 }, Tracers = true, Ash = false, Snow = true,
		Keep = function(p) local x, z = math.abs(p.X - O.X), p.Z - O.Z; return x > 3.4 and x < 7.5 and z < -8 and z > -190 and math.abs(z + 112) > 8 and math.abs(z + 124) > 8 end })
	-- THE GARDEN WALL across the head of the street, brick by brick (so it can come apart)
	local bricks = {}
	local BW, BH, BD = 0.95, 0.42, 1.0
	local ROWS = 17
	for row = 0, ROWS - 1 do
		for col = -15, 15 do
			local x = col * BW + (row % 2) * BW / 2
			if math.abs(x) < 13.5 then
				local c = Color3.fromRGB(132, 70, 52):Lerp(Color3.fromRGB(96, 56, 44), rng:NextNumber()):Lerp(Color3.fromRGB(150, 140, 130), rng:NextNumber(0, 0.15))
				-- (each one a single brick: a plain fired-clay surface, the mortar showing in the gaps behind)
				local b = S.P("Brick", Vector3.new(BW - 0.03, BH - 0.03, BD), CFrame.new(O + Vector3.new(x, BH / 2 + row * BH, 0)), c, Enum.Material.Concrete)
				-- (a skin of lime mortar just behind each brick, so the joints read as mortar and not as daylight)
				local m = S.P("Mortar", Vector3.new(BW, BH, 0.08), CFrame.new(O + Vector3.new(x, BH / 2 + row * BH, BD / 2 + 0.05)), Color3.fromRGB(158, 152, 142), Enum.Material.Sand)
				m.CastShadow = false
				table.insert(bricks, { P = b, M = m, x = x, y = BH / 2 + row * BH })
			end
		end
	end
	local cap = S.P("WallSnow", Vector3.new(27, 0.35, BD + 0.3), CFrame.new(O + Vector3.new(0, ROWS * BH + 0.15, 0)), SNOW, Enum.Material.Snow)
	local coping = S.P("Coping", Vector3.new(27.2, 0.22, BD + 0.24), CFrame.new(O + Vector3.new(0, ROWS * BH - 0.05, 0)), Color3.fromRGB(140, 134, 126), Enum.Material.Concrete)
	for _, sx in { -1, 1 } do S.P("Pier", Vector3.new(1.4, 8.2, 1.4), CFrame.new(O + Vector3.new(sx * 14, 4.1, 0)), Color3.fromRGB(150, 140, 126), Enum.Material.Cobblestone) end
	-- the garden beyond: snowy apple trees and a shed (seen as the tank comes through)
	for _ = 1, 6 do K.deadTree(O + Vector3.new(rng:NextNumber(-20, 20), 0, rng:NextNumber(12, 40)), rng:NextNumber(12, 18)) end

	-- THE GERMANS at the far end: a Pak 40 dug in on the left, a StuG III in a gap on the right
	local PAKCF = CFrame.lookAt(O + Vector3.new(-4.5, 0, -112), O + Vector3.new(-2, 0, 0))
	S.gunPit(PAKCF, rng)
	local pakMuzzle = (PAKCF * CFrame.new(0, 1.5, -4.5)).Position
	local SG = S.tank("StuGG", CFrame.lookAt(O + Vector3.new(4.5, 0, -124), O + Vector3.new(1.5, 0, -20)))
	local sgM = SG and select(1, SG.muzzle(SG.Turret)) or (O + Vector3.new(4.5, 2, -120))

	-- THE JUMBO behind the wall
	local JZ0 = 20
	local J = S.tank("Jumbo", CFrame.lookAt(O + Vector3.new(0, 0, JZ0), O + Vector3.new(0, 0, JZ0 - 1)))
	if not J then return end
	local line0 = K.line(O + Vector3.new(0, 0, JZ0), O + Vector3.new(0, 0, -100))
	local path = function(s) return line0(math.min(s, JZ0 + 52)) end
	local drv = K.drive(J, path, 0)
	drv.want = 0
	local eng = K.engine(J, K.ENG.Sherman, drv, 0.8)
	local trk = S.sound(K.ENG.Tracks, J.Base.Position, 0, 1, true, 50)
	S.every(function() if trk.Parent then trk.Parent.CFrame = CFrame.new(J.Base.Position); trk.Volume = math.min(1, drv.v / 4) * 0.6 * S.vol end end)
	-- loose rubble - lumps of masonry, chunks thrown by the shelling - never sits inside the hull: whatever the
	-- tank reaches is shoved aside out past its track, as the bricks are (it drove straight through them before)
	do
		local LOOSE = { Chunk = true, Rubble = true, Lump = true, Stone = true, Slab = true, Debris = true, Masonry = true }
		local loose = {}
		local function add(p) if p:IsA("BasePart") and LOOSE[p.Name] and p.Size.Magnitude < 4 then loose[p] = true end end
		for _, p in S.folder:GetDescendants() do add(p) end
		S.folder.DescendantAdded:Connect(add)
		local nextT = 0
		S.every(function()
			if os.clock() < nextT then return end
			nextT = os.clock() + 0.05
			local hx, hz = J.Size.X / 2 + 0.25, J.Size.Z / 2 + 0.25
			for p in loose do
				if not p.Parent then loose[p] = nil continue end
				local l = J.Base:PointToObjectSpace(p.Position)
				if math.abs(l.X) < hx and math.abs(l.Z) < hz and l.Y < J.Size.Y + 0.5 then
					local sx = (l.X >= 0) and 1 or -1
					local r = p.Size.Magnitude * 0.35
					p.CFrame = CFrame.new(J.Base:PointToWorldSpace(Vector3.new(sx * (hx + r), 0, l.Z)) + Vector3.new(0, p.Size.Y * 0.4, 0)) * p.CFrame.Rotation
				end
			end
		end)
	end
	-- loose rubble - lumps of masonry, chunks thrown by the shelling - never sits inside the hull: whatever the
	-- tank reaches is shoved aside out past its track, as the bricks are (it drove straight through them before)
	do
		local LOOSE = { Chunk = true, Rubble = true, Lump = true, Stone = true, Slab = true, Debris = true, Masonry = true }
		local loose = {}
		local function add(p) if p:IsA("BasePart") and LOOSE[p.Name] and p.Size.Magnitude < 4 then loose[p] = true end end
		for _, p in S.folder:GetDescendants() do add(p) end
		S.folder.DescendantAdded:Connect(add)
		local nextT = 0
		S.every(function()
			if os.clock() < nextT then return end
			nextT = os.clock() + 0.05
			local hx, hz = J.Size.X / 2 + 0.25, J.Size.Z / 2 + 0.25
			for p in loose do
				if not p.Parent then loose[p] = nil continue end
				local l = J.Base:PointToObjectSpace(p.Position)
				if math.abs(l.X) < hx and math.abs(l.Z) < hz and l.Y < J.Size.Y + 0.5 then
					local sx = (l.X >= 0) and 1 or -1
					local r = p.Size.Magnitude * 0.35
					p.CFrame = CFrame.new(J.Base:PointToWorldSpace(Vector3.new(sx * (hx + r), 0, l.Z)) + Vector3.new(0, p.Size.Y * 0.4, 0)) * p.CFrame.Rotation
				end
			end
		end)
	end
	local wallDown = false
	S.every(function()
		if wallDown then return end
		local noseZ = J.Base.Position.Z - O.Z - J.Size.Z * 0.5
		if noseZ < 1.0 then
			wallDown = true
			S.sound(SND.Crumble, O + Vector3.new(0, 3, 0), 1, 1, false, 300)
			S.sound(SND.HeavyHit, O + Vector3.new(0, 3, 0), 0.8, 0.7, false, 200)
			S.shake = math.max(S.shake, 1.2)
			S.smoke(O + Vector3.new(0, 3, -1), 30, 4, Color3.fromRGB(170, 150, 140), 8, 4, Vector3.new(0, 0.4, -1), 60)
			S.smoke(O + Vector3.new(0, 5, -1), 24, 3, Color3.fromRGB(236, 240, 246), 10, 3, Vector3.new(0, 0.6, -1), 70)
			cap:Destroy(); coping:Destroy()
			for _, b in bricks do
				local half = J.Size.X * 0.62 + 0.8
				local inPath = math.abs(b.x) < half
				-- (the broken edge steps down toward the hole: above the step everything comes down, so nothing hangs in the air)
				local edge = not inPath and b.y > (math.abs(b.x) - half) * 1.5 + rng:NextNumber(-0.3, 0.3)
				if inPath or edge then
					local v = Vector3.new(b.x * rng:NextNumber(0.4, 1.4) + rng:NextNumber(-2, 2), rng:NextNumber(3, 9) + (inPath and b.y * 0.6 or 0), -rng:NextNumber(inPath and 8 or 1, inPath and 18 or 5))
					local spin = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
					local p, t, rest = b.P.Position, 0, false
					local delay = inPath and (b.y / 12) * 0.25 or rng:NextNumber(0.1, 0.5)
					local rot = CFrame.new()
					S.every(function(dt)
						if not b.P.Parent then return end
						t += dt
						if t < delay then return end
						-- (the tank shoulders aside any brick in its way - lying in the road or still in the air -
						-- instead of driving through it: pushed out past the track, tumbling, onto the snow)
						local hx, hz = J.Size.X / 2 + 0.3, J.Size.Z / 2 + 0.3
						local l = J.Base:PointToObjectSpace(p)
						if math.abs(l.X) < hx and math.abs(l.Z) < hz and l.Y < J.Size.Y + 0.5 then
							local sx = (l.X >= 0) and 1 or -1
							p = J.Base:PointToWorldSpace(Vector3.new(sx * (hx + 0.05), l.Y, l.Z))
							v = J.Base:VectorToWorldSpace(Vector3.new(sx * rng:NextNumber(3, 6), rng:NextNumber(1.5, 3.5), -rng:NextNumber(0.5, 2)))
							spin = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), rng:NextNumber(-6, 6))
							rest = false
						end
						if rest then return end
						v += Vector3.new(0, -50 * dt, 0)
						p += v * dt
						rot = CFrame.Angles(spin.X * dt, spin.Y * dt, spin.Z * dt) * rot
						if p.Y < O.Y + 0.35 then
							p = Vector3.new(p.X, O.Y + 0.35, p.Z); v = Vector3.new(v.X * 0.35, -v.Y * 0.25, v.Z * 0.35); spin *= 0.4
							if v.Magnitude < 1.5 then
								rest = true
								-- (settle flat: a brick at rest lies on a face, not balanced on an edge in mid-air)
								local _, yaw = rot:ToEulerAnglesYXZ()
								rot = CFrame.Angles(0, yaw, 0)
							end
						end
						b.P.CFrame = CFrame.new(p) * rot
						if b.M then b.M.CFrame = b.P.CFrame * CFrame.new(0, 0, BD / 2 + 0.05) end
					end)
				end
			end
		end
	end)

	local say = K.voices({
		go = { "COMMANDER", "Driver, straight through it. Don't stop for anything." },
		gun = { "GUNNER", "Anti-tank gun, twelve o'clock! And an assault gun!" },
		hit1 = { "LOADER", "They hit us!" },
		ok = { "COMMANDER", "It bounced! Keep going. She can take it." },
		another = { "DRIVER", "Another one off the front!" },
		stop = { "COMMANDER", "Driver, halt! Gunner, the assault gun. Fire!" },
		otw = { "GUNNER", "On the way!" },
		he = { "COMMANDER", "H.E. on the gun pit. Fire!" },
		bast = { "COMMANDER", "Bastogne's two miles. Let's go get 'em." },
	}, {
		COMMANDER = { Id = "1", Speed = 1.08, Pitch = -1 }, GUNNER = { Id = "5", Speed = 1.12, Pitch = 0 }, LOADER = { Id = "7", Speed = 1.2, Pitch = 1 }, DRIVER = { Id = "3", Speed = 1.15, Pitch = -1 },
	})

	-- 1. the street side of the wall: snow falling, an engine roaring up behind it
	S.fov(52)
	S.focus(16, 10)
	local c0 = CFrame.lookAt(O + Vector3.new(3, 2.4, -17), O + Vector3.new(0, 3.2, 0))
	S.camCF = c0
	SCN.spawn(function() S.camMove(c0, CFrame.lookAt(O + Vector3.new(4, 2.0, -14), O + Vector3.new(0, 3.6, 0)), 4.4, "linear") end)
	S.unblack(1.2)
	K.card({ "ASSENOIS, near BASTOGNE", "26 December 1944" }, 3.8)
	eng.Volume = 0.3 * S.vol
	S.wait(1.0)
	local l = say("go")
	drv.want = 5; drv.acc = 2
	S.wait(math.max(2.0, l + 0.1))
	-- 2. THROUGH: the bricks burst out toward us
	while not wallDown do S.wait(0.03) end
	S.wait(1.0)

	-- 3. down the street, the Jumbo coming on; the Germans open fire
	S.fov(46)
	S.focus(10, 8)
	-- (the camera travels with the tank through the rubble: anything of the set that comes between the lens and
	-- the tank - a fallen beam, a lump of masonry - is faded out of shot instead of blacking out the frame)
	local faded = {}
	-- (set parts don't take part in queries, so the candidates - small things down the street - are listed once)
	local cands = {}
	for _, p in S.folder:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and not p:IsDescendantOf(J.Model) and p.Size.Magnitude < 40 then
			local q = p.Position - O
			if math.abs(q.X) < 12 and q.Y < 8 and q.Z < 4 and q.Z > -140 then table.insert(cands, p) end
		end
	end
	local trackStop = S.every(function()
		local b = J.Base
		local from, to = (b * CFrame.new(-6.5, 1.6, -9)).Position, (b * CFrame.new(0, 2.6, 0)).Position
		S.camCF = CFrame.lookAt(from, to)
		for p in faded do p.LocalTransparencyModifier = 0 end
		table.clear(faded)
		-- (a box filling the near part of the view, from the lens most of the way to the tank)
		local len = (to - from).Magnitude * 0.8
		local cf = S.camCF
		for _, p in cands do
			if p.Parent then
				local lp = cf:PointToObjectSpace(p.Position)
				local r = p.Size.Magnitude * 0.5
				if lp.Z < r and -lp.Z < len + r and math.abs(lp.X) < 3.5 + r and math.abs(lp.Y) < 3 + r then p.LocalTransparencyModifier = 1; faded[p] = true end
			end
		end
	end)
	-- an MG42 in an upstairs window rips at the hull: tracer streams, sparks dancing off the plates
	local mgPos = O + Vector3.new(7.4, 8.2, -70)
	local mgOn = true
	SCN.spawn(function()
		while mgOn and S.folder.Parent do
			S.sound(SND.MG, mgPos, 0.6, 1.25, false, 120)
			for _ = 1, 10 do
				if not mgOn then break end
				local aim = (J.Base * CFrame.new(rng:NextNumber(-1.4, 1.4), rng:NextNumber(1, J.Size.Y * 0.9), -J.Size.Z * rng:NextNumber(0.2, 0.5))).Position
				SCN.spawn(S.tracer, mgPos, aim, Color3.fromRGB(255, 120, 80), 700, 0.12)
				SCN.delay(0.1, function() if S.mgHit then S.mgHit(J.Model, mgPos, aim, SNOW) end end)
				S.mgFlash(mgPos, (aim - mgPos).Unit, 0.5)
				task.wait(0.06)
			end
			task.wait(rng:NextNumber(0.4, 1.0))
		end
	end)
	l = say("gun")
	S.wait(l * 0.6)
	K.bounce(J, pakMuzzle, Vector3.new(0.6, J.Size.Y * 0.42, -J.Size.Z * 0.5), { Cal = 75, K = 0.7 })
	S.wait(0.6)
	say("hit1")
	S.wait(0.7)
	K.bounce(J, sgM, Vector3.new(-0.5, J.Size.Y * 0.8, -J.Size.Z * 0.2), { Cal = 75, K = 0.8 })
	S.wait(0.5)
	l = say("ok")
	S.wait(0.8)
	K.bounce(J, pakMuzzle, Vector3.new(1.2, J.Size.Y * 0.3, -J.Size.Z * 0.5), { Cal = 75, K = 0.7 })
	S.wait(l * 0.6)
	trackStop()
	for p in faded do p.LocalTransparencyModifier = 0 end
	-- (from in front, low: the plates taking it head on)
	local f0 = CFrame.lookAt(J.Base.Position + Vector3.new(4, 1.2, -22), J.Base.Position + Vector3.new(0, 2.4, 0))
	S.camCF = f0
	S.fov(38)
	S.focus(20, 8)
	local fstop = S.every(function() S.camCF = CFrame.lookAt(f0.Position, J.Base.Position + Vector3.new(0, 2.4, 0)) end)
	S.wait(0.3)
	K.bounce(J, sgM, Vector3.new(0.3, J.Size.Y * 0.62, -J.Size.Z * 0.45), { Cal = 75, K = 0.8 })
	S.wait(0.3)
	say("another")
	S.wait(0.8)
	K.bounce(J, sgM, Vector3.new(0.9, J.Size.Y * 0.85, -J.Size.Z * 0.1), { Cal = 75, K = 0.8 })
	S.wait(0.7)
	fstop()

	mgOn = false
	-- 4. it halts, lays the 76 and answers: the StuG, then the gun pit
	l = say("stop")
	drv.want = 0; drv.acc = 6
	S.fov(40)
	S.focus(14, 10)
	local bk = CFrame.lookAt((J.Base * CFrame.new(-3.5, J.Size.Y + 1.6, 9)).Position, sgM)
	S.camCF = bk
	local bstop = S.every(function() S.camCF = CFrame.lookAt((J.Base * CFrame.new(-3.5, J.Size.Y + 1.6, 9)).Position, sgM) end)
	local laid = K.traverse(J, sgM, 0.6)
	S.wait(math.max(1.2, l - 0.4))
	say("otw")
	S.wait(0.4)
	K.fire(J, 76, { K = 1.2 })
	S.wait(0.12)
	if SG then K.kill(SG) end
	S.wait(1.4)
	l = say("he")
	K.traverse(J, pakMuzzle, 0.6)
	S.wait(math.max(1.4, l))
	K.fire(J, 76, { K = 1.2 })
	S.wait(0.12)
	K.shot(pakMuzzle, pakMuzzle, { Hit = "he", K = 1.2, Dirt = Color3.fromRGB(150, 140, 130) })
	S.wait(1.4)
	bstop()

	-- 5. on again: it rolls past the camera, snow and smoke, toward Bastogne
	drv.want = 3.5; drv.acc = 2
	local e0 = CFrame.lookAt(J.Base.Position + Vector3.new(6, 1.4, -18), J.Base.Position + Vector3.new(0, 2.4, -2))
	S.camCF = e0
	S.fov(42)
	local estop = S.every(function() S.camCF = CFrame.lookAt(e0.Position, J.Base.Position + Vector3.new(0, 2.4, 0)) end)
	S.wait(0.6)
	l = say("bast")
	S.wait(math.max(2.3, l + 0.4))
	S.black(1.0)
	estop()
	K.silence()
	S.wait(0.3)
end

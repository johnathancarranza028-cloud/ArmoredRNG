local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	TOG II - "The Old Gang". Fosters of Lincoln, the trials ground, 1941. The men who built the first tanks in
	1916 were asked to build another for a war they expected to look like the last one: mud, shell holes, trenches.
	Rain on a churned field. A shed door. Something comes out of it - and keeps coming out of it - and keeps coming.
	It grinds down into the anti-tank ditch it was built to cross, noses down, hangs there... and climbs out the far
	side. The turret swings onto the target board and the gun fires. The board goes over.
	One was built. It never left England.
	No music, no voices. Foliage is the real tree models, never balls.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1941)
	local E = require(script.Parent.CutsceneExtras)(S, X, K)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local at = E.at

	S.light({ ClockTime = 14.2, Brightness = 1.2, Ambient = Color3.fromRGB(116, 118, 122), OutdoorAmbient = Color3.fromRGB(140, 144, 150),
		FogColor = Color3.fromRGB(150, 154, 158), FogStart = 40, FogEnd = 500, ExposureCompensation = 0.25, GeographicLatitude = 53,
		Atmosphere = { Density = 0.42, Color = Color3.fromRGB(172, 176, 182), Decay = Color3.fromRGB(110, 114, 120), Haze = 2.4, Glare = 0, Offset = 0.05 } })
	S.grade({ Contrast = 0.18, Saturation = -0.3, Tint = Color3.fromRGB(236, 240, 246) })
	S.overcast(Color3.fromRGB(128, 132, 138), 120)
	local MUD, MUDW = Color3.fromRGB(86, 72, 54), Color3.fromRGB(62, 52, 40)
	K.ground(Color3.fromRGB(84, 92, 60), Enum.Material.Grass, nil, nil, { TuftN = 80 })
	K.dustCol = Color3.fromRGB(80, 66, 50)
	local rain = E.rain(900)
	local rainSnd = S.sound(SND.Wind, at(0, 4, 0), 0.35, 1.6, true, 300)

	-- ======================================== THE TRIALS GROUND ========================================
	-- the course runs along -Z: out of the shed (z = 30), across the churned field, through the ditch (z = -22)
	S.P("Course", Vector3.new(26, 0.1, 140), CFrame.new(at(0, 0.05, -20)), MUD, Enum.Material.Mud).CastShadow = false
	for _ = 1, 40 do
		local p = at(rng:NextNumber(-12, 12), 0.08, rng:NextNumber(-85, 28))
		S.P("Puddle", Vector3.new(0.04, rng:NextNumber(1.5, 4), rng:NextNumber(1.5, 4)), CFrame.new(p) * A3(0, rng:NextNumber(0, 180), 90), Color3.fromRGB(96, 100, 104), Enum.Material.Glass, Enum.PartType.Cylinder).Reflectance = 0.3
	end
	for _ = 1, 8 do pcall(K.crater, at(rng:NextNumber(-30, 30), 0, rng:NextNumber(-80, 10)), rng:NextNumber(1.5, 3), MUD, MUDW) end
	-- ruts the course has worn in, along the line the tank comes
	for _, x in { -1.75, 1.75 } do S.P("Rut", Vector3.new(1.1, 0.12, 120), CFrame.new(at(x, 0.08, -24)), MUDW, Enum.Material.Mud).CastShadow = false end
	-- THE DITCH: a 1916-style anti-tank trench, revetted with timber and corrugated iron, across the course
	local DZ, DW2, DD = -22, 5, 2.6          -- (centre, half width, depth)
	local function groundY(z)
		local d = math.abs(z - DZ)
		if d >= DW2 then return 0 end
		return -DD * (1 - (d / DW2) ^ 2)
	end
	for k = -6, 6 do
		local z0 = DZ + k * DW2 / 6
		local y = groundY(z0)
		S.P("DitchFloor", Vector3.new(60, 0.4, DW2 / 6 + 0.1), CFrame.new(at(0, y - 0.2, z0)) * A3(-math.deg(math.atan((groundY(z0 + 0.2) - groundY(z0 - 0.2)) / 0.4)), 0, 0), MUDW, Enum.Material.Mud)
	end
	-- (the plate under the ditch hidden: a dark hole the ground plate would otherwise cover)
	S.P("DitchWater", Vector3.new(60, 0.1, 2.2), CFrame.new(at(0, -DD + 0.15, DZ)), Color3.fromRGB(70, 74, 72), Enum.Material.Glass).Reflectance = 0.3
	for _, s in { -1, 1 } do
		for x = -28, 28, 2.2 do
			S.P("Revet", Vector3.new(0.2, 1.4, 0.15), CFrame.new(at(x, 0.4, DZ + s * (DW2 + 0.2))) * A3(s * 8, 0, 0), Color3.fromRGB(92, 78, 60), Enum.Material.Wood)
		end
		K.bank(at(-30, 0, DZ + s * (DW2 + 2.2)), at(30, 0, DZ + s * (DW2 + 2.2)), 0.7, 3.4, MUD, Enum.Material.Mud)
	end
	-- (the ground plate is cut away over the ditch: two plates either side instead of one)
	for _, d in S.folder:GetChildren() do if d.Name == "GroundPatch" and math.abs(d.Position.Z - (O.Z + DZ)) < DW2 + 8 then d:Destroy() end end
	for _, d in S.folder:GetChildren() do if d.Name == "Ground" then d.Size = Vector3.new(d.Size.X, d.Size.Y, 1); d.Transparency = 1 end end
	S.P("GroundN", Vector3.new(4000, 2, 2000), CFrame.new(at(0, -1.05, DZ + DW2 + 1000)), Color3.fromRGB(84, 92, 60), Enum.Material.Grass)
	S.P("GroundS", Vector3.new(4000, 2, 2000), CFrame.new(at(0, -1.05, DZ - DW2 - 1000)), Color3.fromRGB(84, 92, 60), Enum.Material.Grass)
	S.P("DitchFill", Vector3.new(4000, 2, DW2 * 2 + 2), CFrame.new(at(0, -DD - 1.1, DZ)), MUDW, Enum.Material.Mud)
	-- the target board down the range: a canvas screen on a timber frame
	local TB = at(-6, 0, -80)
	local board = {}
	table.insert(board, S.P("Board", Vector3.new(6, 4, 0.2), CFrame.new(TB + Vector3.new(0, 3, 0)), Color3.fromRGB(196, 188, 164), Enum.Material.Fabric))
	for _, dx in { -3, 3 } do table.insert(board, S.P("BoardPost", Vector3.new(0.3, 5.4, 0.3), CFrame.new(TB + Vector3.new(dx, 2.7, 0)), Color3.fromRGB(96, 80, 60), Enum.Material.Wood)) end
	table.insert(board, S.P("BoardRing", Vector3.new(0.05, 1.6, 1.6), CFrame.new(TB + Vector3.new(0, 3, -0.12)) * A3(0, 90, 0), Color3.fromRGB(40, 36, 32), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
	-- the works: brick sheds with tall doors, a chimney, the trials hut
	E.hall(CFrame.new(at(0, 0, 44)), 14, 26, 9, { DoorW = 8.5, Crane = false })
	S.P("Chimney", Vector3.new(3, 30, 3), CFrame.new(at(-22, 15, 60)), Color3.fromRGB(116, 74, 58), Enum.Material.Brick)
	K.column(at(-22, 31, 60), 4, false)
	E.hall(CFrame.new(at(-26, 0, 40)) * A3(0, 0, 0), 16, 22, 8, { Crane = false })
	E.hall(CFrame.new(at(26, 0, 44)) * A3(0, 0, 0), 14, 22, 8, { Crane = false })
	S.P("Hut", Vector3.new(5, 3, 4), CFrame.new(at(12, 1.5, -10)), Color3.fromRGB(70, 74, 62), Enum.Material.WoodPlanks)
	S.P("HutRoof", Vector3.new(5.6, 0.2, 4.6), CFrame.new(at(12, 3.1, -10)) * A3(6, 0, 0), Color3.fromRGB(56, 56, 54), Enum.Material.CorrodedMetal)
	local sign = S.P("TrialsBoard", Vector3.new(2.6, 1.6, 0.1), CFrame.new(at(9.2, 1.6, -8.5)) * A3(0, -60, 0), Color3.fromRGB(30, 32, 30), Enum.Material.Slate)
	do
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.CanvasSize = Vector2.new(260, 160); g.Parent = sign
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.PermanentMarker
		t.TextColor3 = Color3.fromRGB(226, 224, 214); t.TextScaled = true; t.Text = "TRIAL No. 4\nTRENCH 16 FT\nTOP SPEED 8¾ MPH"; t.Parent = g
	end
	for _ = 1, 30 do K.prop(rng:NextNumber() < 0.5 and "Oak" .. rng:NextInteger(1, 6) or "Birch" .. rng:NextInteger(1, 6), at(rng:NextNumber(-120, 120), 0, rng:NextNumber(-180, -110)), rng:NextNumber(22, 34), 3) end
	for _ = 1, 14 do
		local x = rng:NextNumber(-80, 80)
		if math.abs(x) > 30 then K.prop("Oak" .. rng:NextInteger(1, 6), at(x, 0, rng:NextNumber(-60, 20)), rng:NextNumber(20, 30), 3) end
	end
	K.horizon(Color3.fromRGB(84, 92, 60), Enum.Material.Grass, 0, { HR0 = 400, HR1 = 600, FarmN = 2 })
	E.mist(at(0, 1, -30), Vector3.new(160, 1, 100), 4, Color3.fromRGB(176, 180, 186), 0.88)

	-- ======================================== THE TOG ========================================
	-- its path: out of the shed, straight down the course, through the ditch - pitched to the ground under it
	local T
	local L = 16
	local function path(s)
		local zc = 40 - s
		local zf, zr = zc - L * 0.42, zc + L * 0.42
		-- the hull rests on whichever ends are higher (it bridges the ditch, then drops its nose in, then climbs)
		local yf, yr = groundY(zf), groundY(zr)
		local ym = groundY(zc)
		local y = math.max((yf + yr) / 2, ym + 0.0)
		if yf < -0.1 and yr > -0.1 and zf < DZ then yf = math.max(yf, yr - 3.2) end
		local pitch = math.atan((yr - yf) / (zr - zf))
		local p = at(0, math.max(y, (yf + yr) / 2), zc)
		return CFrame.new(p) * CFrame.Angles(0, 0, 0) * CFrame.Angles(-pitch, 0, 0) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, math.pi, 0)
	end
	T = S.tank("TOGII", path(0))
	if not T then return end
	local drv = K.drive(T, path, 0)
	drv.want = 0
	T.__eng = nil

	-- ======================================== 1. (0-5) THE GROUND ========================================
	S.fov(48)
	S.focus(10, 14)
	local c0, c1 = at(-6, 0.6, -12), at(-4, 1.4, -16)
	S.camCF = CFrame.lookAt(c0, at(0, -1, DZ))
	E.cranef({ c0, c1 }, { at(0, -1.5, DZ), at(0, 2, 20) }, 4, nil)
	S.unblack(1.0)
	K.card({ "FOSTERS OF LINCOLN - DEMONSTRATION FOR THE WAR OFFICE", "1941" }, 3.4)
	S.wait(3.8)

	-- ======================================== 2. (5-12) THROUGH THE WALL ========================================
	-- a demonstration for the brass: a brick wall across the course, barbed wire beyond it. Behind the wall, an
	-- engine. The wall bulges... and the TOG comes through it in a burst of bricks, straight at the lens.
	local WZ = 14
	local bricks = {}
	do
		local BW, BH = 1.0, 0.45
		for row = 0, 11 do
			for col = -9, 9 do
				local x = col * BW + (row % 2) * BW / 2
				local c = Color3.fromRGB(128, 70, 54):Lerp(Color3.fromRGB(96, 58, 46), rng:NextNumber())
				local p = S.P("Brick", Vector3.new(BW - 0.04, BH - 0.04, 0.9), CFrame.new(at(x, BH / 2 + row * BH, WZ)), c, Enum.Material.Brick)
				table.insert(bricks, { P = p, x = x, y = BH / 2 + row * BH })
			end
		end
		for _, sx in { -1, 1 } do S.P("WallPier", Vector3.new(1.2, 6, 1.2), CFrame.new(at(sx * 9.8, 3, WZ)), Color3.fromRGB(116, 70, 56), Enum.Material.Brick) end
		-- barbed wire on its pickets, beyond
		for x = -10, 10, 2.5 do
			S.P("Picket", Vector3.new(0.12, 1.6, 0.12), CFrame.new(at(x, 0.8, 4)), Color3.fromRGB(70, 60, 48), Enum.Material.Wood)
		end
		for _, y in { 0.5, 1.0, 1.45 } do S.P("Wire", Vector3.new(21, 0.04, 0.04), CFrame.new(at(0, y, 4)), Color3.fromRGB(60, 58, 54), Enum.Material.Metal).CastShadow = false end
	end
	local wallDown = false
	S.every(function()
		if wallDown then return end
		local nose = T.Base.Position.Z - O.Z - T.Size.Z / 2
		if nose < WZ + 0.6 then
			wallDown = true
			S.sound(SND.Crumble, at(0, 3, WZ), 1, 1, false, 300)
			S.sound(SND.HeavyHit, at(0, 3, WZ), 0.9, 0.7, false, 200)
			S.shake = math.max(S.shake or 0, 1.2)
			S.smoke(at(0, 2.5, WZ - 1), 30, 3.5, Color3.fromRGB(160, 130, 110), 8, 4, Vector3.new(0, 0.3, -1), 60)
			for _, b in bricks do
				local inPath = math.abs(b.x) < T.Size.X * 0.6 + 1
				if inPath or rng:NextNumber() < 0.25 then
					local v = Vector3.new(b.x * rng:NextNumber(0.3, 1.2) + rng:NextNumber(-2, 2), rng:NextNumber(3, 9), -rng:NextNumber(inPath and 8 or 1, inPath and 18 or 4))
					local sp = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
					local p, t, rest, rot = b.P.Position, 0, false, CFrame.new()
					local d = inPath and b.y * 0.02 or rng:NextNumber(0.1, 0.4)
					S.every(function(dt)
						if rest or not b.P.Parent then return end
						t += dt
						if t < d then return end
						v += Vector3.new(0, -50 * dt, 0); p += v * dt
						rot = CFrame.Angles(sp.X * dt, sp.Y * dt, sp.Z * dt) * rot
						if p.Y < O.Y + 0.25 then p = Vector3.new(p.X, O.Y + 0.25, p.Z); v = Vector3.new(v.X * 0.3, -v.Y * 0.2, v.Z * 0.3); sp *= 0.4
							if v.Magnitude < 1.5 then rest = true; local _, yaw = rot:ToEulerAnglesYXZ(); rot = CFrame.Angles(0, yaw, 0) end end
						-- (never left inside the hull: shoved aside past the track)
						local l = T.Base:PointToObjectSpace(p)
						if math.abs(l.X) < T.Size.X / 2 + 0.2 and math.abs(l.Z) < T.Size.Z / 2 and l.Y < T.Size.Y then
							p = T.Base:PointToWorldSpace(Vector3.new((l.X >= 0 and 1 or -1) * (T.Size.X / 2 + 0.3), math.max(l.Y, 0.3), l.Z)); rest = false
						end
						b.P.CFrame = CFrame.new(p) * rot
					end)
				end
			end
			-- the wire goes down under the tracks a moment later
			SCN.delay(1.4, function()
				for _, w in S.folder:GetChildren() do
					if w.Name == "Wire" then w.CFrame = w.CFrame - Vector3.new(0, w.Position.Y - O.Y - 0.08, 0) end
					if w.Name == "Picket" and math.abs(w.Position.X - O.X) < 4 then w.CFrame = w.CFrame * A3(80, 0, 0) - Vector3.new(0, 0.7, 0) end
				end
				S.sound(SND.Clang, at(0, 1, 4), 0.6, 0.6, false, 150)
			end)
		end
	end)
	-- the camera: low in front of the wall, between the wire, looking up at it
	drv.s = 4; drv.want = 3.6; drv.acc = 1.6
	local wp = at(-2.2, 0.9, -4)
	S.fov(60)
	S.focus(14, 14)
	local stopW = S.every(function() S.camCF = CFrame.lookAt(wp, at(0, 3.2, WZ)) end)
	-- (held until the wall goes, then long enough for the bricks to land - never a flat 7 s)
	local tW = 0
	while not wallDown and tW < 5 do S.wait(0.05); tW += 0.05 end
	S.wait(1.9)
	stopW()

	-- ======================================== 3. (12-21) THE DITCH ========================================
	-- low, side-on at the ditch: it reaches it, the nose dips in, hangs - and claws up the far side
	drv.s = math.max(drv.s, 44); drv.want = 3.2
	local sp = at(-5, 1.1, DZ - 15)
	S.fov(56)
	S.focus(15, 14)
	local stopS = S.every(function() S.camCF = CFrame.lookAt(sp, (T.Base * CFrame.new(0, 2, -T.Size.Z * 0.35)).Position:Lerp(at(0, 0, DZ), 0.4)) end)
	local mudE
	do
		local e = S.smoke(T.Base.Position, 0, 0.8, MUD, 5, 1.4, Vector3.new(0, 0.7, 1), 40)
		e.Rate = 26
		local ke, ka = E.keep(e); mudE = ke; ke.Acceleration = Vector3.new(0, -30, 0)
		S.every(function() ka.CFrame = CFrame.lookAt((T.Base * CFrame.new(0, 0.4, T.Size.Z / 2 - 1)).Position, (T.Base * CFrame.new(0, 3, T.Size.Z / 2 + 3)).Position); ke.Rate = drv.v > 0.5 and 26 or 0 end)
	end
	SCN.spawn(function() for k = 1, 4 do S.wait(1.6); local p = at(rng:NextNumber(-14, -6) * (k % 2 == 0 and -1 or 1), 0, DZ + rng:NextNumber(-12, 12)); S.geyser(p, MUD, 1.1); S.debris(p, 8, MUD, Enum.Material.Ground, 24, 1.2, 1); S.sound(SND.Expl, p, 0.9, 1, false, 250) end end)
	local tD = 0
	while tD < 7.7 do
		-- (in the ditch the engine labours, the tracks slip and throw mud)
		local inDitch = math.abs(T.Base.Position.Z - (O.Z + DZ)) < DW2 + 4
		drv.want = inDitch and 2.2 or 3.4
		if T.__eng and T.__eng.Parent then T.__eng.PlaybackSpeed = inDitch and 0.95 or T.__eng.PlaybackSpeed end
		S.wait(0.1); tD += 0.1
	end
	stopS()

	-- ======================================== 4. (21-26) THE GUN ========================================
	drv.want = 0; drv.acc = 3
	S.fov(54)
	S.focus(10, 60)
	-- (from the side and ahead: the long gun swinging round onto the board, the board in the background)
	local gp = (T.Base * CFrame.new(6.5, 3.6, 5)).Position
	local ov = S.every(function() S.camCF = CFrame.lookAt(gp, (T.Base * CFrame.new(-3, 3.2, -22)).Position) end)
	local tgt = TB + Vector3.new(0, 3, 0)
	if T.Turret then K.traverse(T, tgt, 0.5) end
	S.wait(1.9)
	K.fire(T, 76, { K = 1.1 })
	local mp = T.muzzle(T.Turret)
	SCN.spawn(function()
		S.tracer(mp, tgt, Color3.fromRGB(255, 160, 90), 500, 0.3)
		S.bigBlast(tgt, 0.5, MUD)
		S.sound(SND.Expl2, tgt, 0.8, 1, false, 300)
		-- the board goes over backwards
		local t = 0
		local rels = {}
		for _, p in board do rels[p] = CFrame.new(TB):ToObjectSpace(p.CFrame) end
		local st
		st = S.every(function(dt)
			t += dt
			local k = math.min(1, (t / 0.9) ^ 2)
			for p, r in rels do p.CFrame = CFrame.new(TB) * CFrame.Angles(math.rad(-88 * k), 0, 0) * r end
			if k >= 1 then st(); S.smoke(TB, 14, 1.6, MUD, 3, 2, Vector3.yAxis, 60) end
		end)
	end)
	S.wait(2.2)
	ov()

	-- ======================================== 5. (26-31) ONE BUILT ========================================
	S.fov(46)
	S.focus(40, 60)
	local e0, e1 = at(26, 6, -46), at(34, 9, -56)
	S.camCF = CFrame.lookAt(e0, T.Base.Position)
	E.cranef({ e0, e1 }, { T.Base.Position + Vector3.new(0, 2, 0), T.Base.Position + Vector3.new(0, 1, 6) }, 6, "linear")
	S.wait(0.8)
	K.card({ "One was built.", "It never left England." }, 3.0)
	S.wait(3.2)
	S.black(0.8)
	K.silence()
	S.wait(0.3)
end

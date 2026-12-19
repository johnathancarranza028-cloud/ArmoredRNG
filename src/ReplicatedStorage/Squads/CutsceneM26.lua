local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	M26 PERSHING - Cologne, 6 March 1945. The cathedral square, the twin spires black against a grey sky, rubble
	everywhere. A Panther sits at the far side of the square, by the cathedral. A Pershing noses round the corner.
	A stand-off: cut between them - the barrels, the commanders' eyes, the turrets creeping round, the dust drifting.
	The Pershing's turret is faster. Three rounds. The Panther burns at the foot of the cathedral.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1945)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 13.5, Brightness = 1.4, Ambient = Color3.fromRGB(110, 106, 102), OutdoorAmbient = Color3.fromRGB(150, 144, 136),
		FogColor = Color3.fromRGB(170, 164, 156), FogStart = 80, FogEnd = 900, ExposureCompensation = -0.25, GeographicLatitude = 51,
		Atmosphere = { Density = 0.38, Color = Color3.fromRGB(190, 182, 170), Decay = Color3.fromRGB(110, 100, 90), Haze = 1.6, Glare = 0, Offset = 0.1 } })
	S.grade({ Contrast = 0.25, Saturation = -0.4, Tint = Color3.fromRGB(255, 246, 232) })
	S.overcast(Color3.fromRGB(118, 116, 112), 220)
	K.ground(Color3.fromRGB(124, 118, 110), Enum.Material.Cobblestone)
	S.groundAt = function() return O.Y end

	-- THE CATHEDRAL (north side of the square, -Z): a long Gothic nave, flying-buttress piers, the west front with
	-- its two great towers and openwork spires, pointed windows, dark stone stained with soot
	local STONE = Color3.fromRGB(92, 88, 82)
	local C = CFrame.new(O + Vector3.new(20, 0, -100)) * A3(0, 90, 0)   -- (the west front faces the square, +Z)
	S.P("Nave", Vector3.new(120, 44, 44), C * CFrame.new(60, 22, 0), STONE, Enum.Material.Slate)
	K.wedge(Vector3.new(120, 20, 22), C * CFrame.new(60, 54, -11), Color3.fromRGB(60, 64, 66), Enum.Material.Slate)
	K.wedge(Vector3.new(120, 20, 22), C * CFrame.new(60, 54, 11) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(60, 64, 66), Enum.Material.Slate)
	for k = 0, 9 do
		local x = 8 + k * 12
		S.P("Buttress", Vector3.new(3, 36, 8), C * CFrame.new(x, 18, 26), STONE:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Slate)
		S.cone("Pinnacle", 3, 8, C * CFrame.new(x, 40, 26), STONE, Enum.Material.Slate)
		S.P("Window", Vector3.new(5, 22, 0.4), C * CFrame.new(x + 6, 24, 22.2), Color3.fromRGB(26, 28, 32), Enum.Material.Glass)
		S.cone("WinArch", 5, 4, C * CFrame.new(x + 6, 37, 22.2), Color3.fromRGB(26, 28, 32), Enum.Material.Glass)
	end
	-- the west front: two towers, each with stacked stages and a tall spire; the portal between them
	for _, tx in { -14, 14 } do
		local T0 = C * CFrame.new(-6, 0, tx)
		S.P("Tower", Vector3.new(22, 70, 22), T0 * CFrame.new(0, 35, 0), STONE, Enum.Material.Slate)
		S.P("Stage2", Vector3.new(18, 30, 18), T0 * CFrame.new(0, 85, 0), STONE, Enum.Material.Slate)
		S.P("Stage3", Vector3.new(14, 20, 14), T0 * CFrame.new(0, 110, 0), STONE, Enum.Material.Slate)
		S.cone("Spire", 14, 62, T0 * CFrame.new(0, 151, 0), STONE:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Slate)
		for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do S.cone("TowerPin", 3, 14, T0 * CFrame.new(sx * 9, 107, sz * 9), STONE, Enum.Material.Slate) end end
		for k = 0, 3 do
			for _, wz in { -5, 5 } do
				S.P("TowerWin", Vector3.new(0.4, 14, 3), T0 * CFrame.new(-11.2, 18 + k * 17, wz), Color3.fromRGB(24, 26, 30), Enum.Material.SmoothPlastic)
				S.cone("TowerArch", 3, 2.4, T0 * CFrame.new(-11.2, 26.2 + k * 17, wz), STONE, Enum.Material.Slate)
			end
			S.P("Course", Vector3.new(23, 0.8, 23), T0 * CFrame.new(0, 10 + k * 17, 0), STONE:Lerp(Color3.new(1, 1, 1), 0.06), Enum.Material.Slate)
		end
		for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do S.P("Corner", Vector3.new(3, 70, 3), T0 * CFrame.new(sx * 11, 35, sz * 11), STONE:Lerp(Color3.new(0, 0, 0), 0.08), Enum.Material.Slate) end end
		for k = 0, 1 do S.P("Belfry", Vector3.new(0.4, 18, 4), T0 * CFrame.new(-9.2, 85, (k == 0) and -4 or 4), Color3.fromRGB(24, 26, 30), Enum.Material.SmoothPlastic) end
		-- (the Gothic skin: a buttress rib up the middle of each tower face with a pinnacle at every stage, stone
		-- mullions and a transom in every lancet, a pointed gable hood over each pair, and soot streaked down the
		-- stone from the fires - so it reads as Cologne's west front and not a slab with slots in it)
		S.P("Rib", Vector3.new(1.0, 70, 1.6), T0 * CFrame.new(-11.5, 35, 0), STONE:Lerp(Color3.new(0, 0, 0), 0.05), Enum.Material.Slate)
		for k = 0, 3 do
			local y = 18 + k * 17
			S.cone("RibPin", 1.6, 4.5, T0 * CFrame.new(-11.7, y + 9.5, 0), STONE, Enum.Material.Slate)
			for _, wz in { -5, 5 } do
				S.P("Mullion", Vector3.new(0.25, 14, 0.3), T0 * CFrame.new(-11.45, y, wz), STONE:Lerp(Color3.new(1, 1, 1), 0.05), Enum.Material.Slate)
				S.P("Transom", Vector3.new(0.25, 0.3, 3), T0 * CFrame.new(-11.45, y + 2.5, wz), STONE:Lerp(Color3.new(1, 1, 1), 0.05), Enum.Material.Slate)
			end
			for _, sz in { -1, 1 } do
				K.wedge(Vector3.new(0.5, 3.4, 4.6), T0 * CFrame.new(-11.55, y + 9.4, sz * 2.4) * CFrame.Angles(0, sz > 0 and math.pi or 0, 0), STONE, Enum.Material.Slate)
			end
		end
		for _ = 1, 7 do
			local sz, len = rng:NextNumber(-10, 10), rng:NextNumber(14, 40)
			local sp = S.P("Soot", Vector3.new(0.06, len, rng:NextNumber(1.5, 4)), T0 * CFrame.new(-11.26, rng:NextNumber(20, 64) - len / 2, sz), Color3.fromRGB(34, 32, 30), Enum.Material.Slate)
			sp.Transparency = rng:NextNumber(0.4, 0.7); sp.CastShadow = false
		end
	end
	S.P("FrontWall", Vector3.new(4, 50, 10), C * CFrame.new(-15, 25, 0), STONE, Enum.Material.Slate)
	S.P("Rose", Vector3.new(0.6, 16, 6), C * CFrame.new(-17.2, 36, 0), Color3.fromRGB(24, 26, 30), Enum.Material.SmoothPlastic)
	S.cone("Gable", 10, 14, C * CFrame.new(-15, 57, 0), STONE, Enum.Material.Slate)
	S.P("Portal", Vector3.new(0.6, 22, 8), C * CFrame.new(-17.2, 11, 0), Color3.fromRGB(20, 18, 18), Enum.Material.Slate)
	S.cone("PortalArch", 10, 8, C * CFrame.new(-17.2, 26, 0), STONE, Enum.Material.Slate)
	S.P("Steps", Vector3.new(8, 1.2, 50), C * CFrame.new(-20, 0.6, 0), Color3.fromRGB(120, 116, 108), Enum.Material.Slate)

	-- THE SQUARE: shattered buildings round it, rubble, a burnt-out streetcar, wires down, a lamp post bent over
	local COLS = { Color3.fromRGB(150, 140, 126), Color3.fromRGB(170, 160, 146), Color3.fromRGB(128, 96, 80), Color3.fromRGB(140, 136, 130) }
	K.street(O + Vector3.new(-120, 0, 40), O + Vector3.new(120, 0, 40), Vector3.new(0, 0, -1), { Cols = COLS, Ruined = true, RuinK = 0.7, FMin = 3, FMax = 5, Pitched = true })
	K.street(O + Vector3.new(-60, 0, -110), O + Vector3.new(-60, 0, 30), Vector3.new(1, 0, 0), { Cols = COLS, Ruined = true, RuinK = 0.7, FMin = 3, FMax = 5, Pitched = true })
	K.street(O + Vector3.new(90, 0, 30), O + Vector3.new(90, 0, -70), Vector3.new(-1, 0, 0), { Cols = COLS, Ruined = true, RuinK = 0.6, FMin = 3, FMax = 5, Pitched = true })
	K.street(O + Vector3.new(50, 0, -130), O + Vector3.new(220, 0, -130), Vector3.new(0, 0, 1), { Cols = COLS, Ruined = true, RuinK = 0.6, FMin = 4, FMax = 6, Pitched = true })
	K.street(O + Vector3.new(-200, 0, -130), O + Vector3.new(-10, 0, -130), Vector3.new(0, 0, 1), { Cols = COLS, Ruined = true, RuinK = 0.6, FMin = 4, FMax = 6, Pitched = true })
	K.street(O + Vector3.new(130, 0, 40), O + Vector3.new(130, 0, -120), Vector3.new(-1, 0, 0), { Cols = COLS, Ruined = true, RuinK = 0.5, FMin = 4, FMax = 6, Pitched = true })
	-- a burnt-out tram on its rails across the square, sandbags, a knocked-over lamp post, a wrecked car
	for _, d in { -0.75, 0.75 } do S.P("Rail", Vector3.new(160, 0.15, 0.2), CFrame.new(O + Vector3.new(0, 0.08, -20 + d)), Color3.fromRGB(70, 68, 66), Enum.Material.Metal) end
	do
		local cf = CFrame.new(O + Vector3.new(58, 0, -20)) * A3(0, 94, 4)
		S.P("TramBody", Vector3.new(2.6, 3.2, 11), cf * CFrame.new(0, 2.6, 0), Color3.fromRGB(56, 48, 44), Enum.Material.Metal)
		S.P("TramRoof", Vector3.new(2.7, 0.3, 11.2), cf * CFrame.new(0, 4.35, 0), Color3.fromRGB(40, 36, 34), Enum.Material.Metal)
		for k = -2, 2 do S.P("TramWin", Vector3.new(2.66, 1.2, 1.4), cf * CFrame.new(0, 3.2, k * 2.1), Color3.fromRGB(16, 16, 18), Enum.Material.SmoothPlastic) end
	end
	-- a lamp post knocked askew, its lantern still on top
	do
		-- (off the line between the two tanks, so it never cuts through the gunner's view)
		local lp = CFrame.new(O + Vector3.new(-12, 0, -42)) * A3(0, 30, 14)
		S.P("LampPost", Vector3.new(0.35, 9, 0.35), lp * CFrame.new(0, 4.5, 0), Color3.fromRGB(40, 42, 44), Enum.Material.Metal)
		S.P("LampBase", Vector3.new(0.8, 1.2, 0.8), lp * CFrame.new(0, 0.6, 0), Color3.fromRGB(40, 42, 44), Enum.Material.Metal)
		-- (a cast-iron post: fluted shaft, a collar, a swan-neck arm and the four-sided lantern hanging from it,
		-- its glass broken out)
		S.P("LampCollar", Vector3.new(0.6, 0.3, 0.6), lp * CFrame.new(0, 2.4, 0), Color3.fromRGB(40, 42, 44), Enum.Material.Metal)
		S.P("LampCollar", Vector3.new(0.5, 0.25, 0.5), lp * CFrame.new(0, 8.6, 0), Color3.fromRGB(40, 42, 44), Enum.Material.Metal)
		S.P("LampArm", Vector3.new(0.14, 0.14, 1.6), lp * CFrame.new(0, 9.0, -0.7), Color3.fromRGB(40, 42, 44), Enum.Material.Metal)
		S.P("Lantern", Vector3.new(0.7, 0.9, 0.7), lp * CFrame.new(0, 8.4, -1.45), Color3.fromRGB(30, 32, 30), Enum.Material.Metal)
		S.P("LanternCap", Vector3.new(0.9, 0.15, 0.9), lp * CFrame.new(0, 8.92, -1.45), Color3.fromRGB(40, 42, 44), Enum.Material.Metal)
	end
	-- a burnt-out car and a horse cart abandoned in the square
	do
		local cc = CFrame.new(O + Vector3.new(14, 0, -10)) * A3(0, 70, 0)
		S.P("CarBody", Vector3.new(2.2, 1.2, 5), cc * CFrame.new(0, 1.0, 0), Color3.fromRGB(46, 40, 36), Enum.Material.Metal)
		S.P("CarCab", Vector3.new(2, 1, 2.4), cc * CFrame.new(0, 2.0, 0.3), Color3.fromRGB(40, 36, 32), Enum.Material.Metal)
		for _, sx in { -1, 1 } do for _, sz in { -1.6, 1.6 } do S.P("Rim", Vector3.new(0.3, 1.1, 1.1), cc * CFrame.new(sx * 1.1, 0.5, sz), Color3.fromRGB(30, 28, 26), Enum.Material.Metal, Enum.PartType.Cylinder) end end
	end
	-- (none of it on the Pershing's way round the corner and across the square - the tank never drives through a heap)
	local function clearOfPath(p)
		return not K.lane(p, O + Vector3.new(-42, 0, 18), O + Vector3.new(-30, 0, -6), 9) and not K.lane(p, O + Vector3.new(-30, 0, -6), O + Vector3.new(30, 0, -64), 9)
	end
	local placed = 0
	for _ = 1, 60 do
		if placed >= 16 then break end
		local p = O + Vector3.new(rng:NextNumber(-50, 80), 0, rng:NextNumber(-60, 30))
		if clearOfPath(p) then S.rubble(p, rng:NextNumber(1.2, 3), rng, COLS[rng:NextInteger(1, #COLS)]); placed += 1 end
	end
	placed = 0
	for _ = 1, 20 do
		if placed >= 4 then break end
		local p = O + Vector3.new(rng:NextNumber(-30, 60), 0, rng:NextNumber(-50, 20))
		if clearOfPath(p) then K.crater(p, rng:NextNumber(2.5, 4), Color3.fromRGB(110, 104, 96), Color3.fromRGB(50, 46, 42)); placed += 1 end
	end
	S.poles(O + Vector3.new(-50, 0, 24), O + Vector3.new(80, 0, 24), 6, rng)
	K.column(O + Vector3.new(160, 30, -260), 6, true)
	-- dust drifting across the square in the wind
	local dust = S.smoke(O + Vector3.new(-40, 1, -10), 0, 6, Color3.fromRGB(170, 160, 146), 6, 10, Vector3.new(1, 0.05, 0), 25); dust.Rate = 2; dust.Enabled = true
	local dk = dust.Parent:Clone(); dust.Parent:Destroy(); dk.Parent = S.folder; dk:FindFirstChildOfClass("ParticleEmitter").Enabled = true

	-- the dead city: more shell holes and kit across the square, a knocked-out Sherman, the barrage still
	-- pounding the far bank of the Rhine, smoke rising over the roofs
	K.battlefield({ At = O + Vector3.new(10, 0, -30), R0 = 0, R1 = 80, Craters = 10, Debris = 40, Wrecks = { "M4A1" }, Columns = 5,
		Dir = Vector3.new(1, 0, -1), Barrage = { Min = 2.5, Max = 6, Vol = 0.4 }, Tracers = true, Ash = true, Dirt = Color3.fromRGB(124, 118, 110), Mud = Color3.fromRGB(60, 56, 52),
		Keep = function(p) return not K.lane(p, O + Vector3.new(-42, 0, 18), O + Vector3.new(30, 0, -64), 12) and (p - (O + Vector3.new(30, 0, -64))).Magnitude > 14 and p.Z < O.Z + 32 and p.Z > O.Z - 84 and p.X > O.X - 52 and p.X < O.X + 84 end })
	-- THE PANTHER at the foot of the cathedral, broadside-ish, turret toward the street on the left
	local PP = O + Vector3.new(30, 0, -64)
	local P = S.tank("PantherA", CFrame.lookAt(PP, PP + Vector3.new(1, 0, 0.15)))
	-- THE PERSHING coming round the corner from the south-west
	local MP0 = O + Vector3.new(-42, 0, 18)
	local M = S.tank("M26", CFrame.lookAt(MP0, MP0 + Vector3.new(0.5, 0, -1)))
	if not (P and M) then return end
	if P.Turret then P.Turret.Yaw = P.aimYaw(P.Turret, O + Vector3.new(-60, 2, -50)); P.place() end
	local turnPt = O + Vector3.new(-30, 0, -6)
	local path = function(s)
		local a = MP0:Lerp(turnPt, math.min(1, s / 26))
		local d = (turnPt - MP0).Unit
		return CFrame.lookAt(a, a + d)
	end
	local drv = K.drive(M, path, 0)
	local mEng = K.engine(M, K.ENG.Sherman, drv, 0.6)
	local pEng = S.sound(K.ENG.Maybach, PP + Vector3.new(0, 2, 0), 0.25, 0.7, true, 60)
	local wind = S.sound(SND.Wind, O + Vector3.new(0, 5, 0), 0.4, 0.9, true, 200)
	-- the stand-off's music: a lone spaghetti-western theme over the empty square, and a hawk wheeling over it
	local WESTERN, HAWK = "rbxassetid://1838998447", "rbxassetid://9125598512"
	local music
	local function hawk(v) S.sound(HAWK, O + Vector3.new(rng:NextNumber(-20, 20), 40, -30), v or 0.7, rng:NextNumber(0.95, 1.05), false, 2000) end

	local say = K.voices({
		corner = { "COMMANDER", "Easy round the corner... Panther! By the cathedral!" },
		traverse = { "COMMANDER", "Gunner, traverse right. He's turning too." },
		on = { "GUNNER", "On him!" },
		ric = { "COMMANDER", "He bounced off us! Now!" },
		fire = { "COMMANDER", "Fire!" },
		again = { "COMMANDER", "Again!" },
		burn = { "GUNNER", "He's burning! He's burning!" },
	}, {
		COMMANDER = { Id = "1", Speed = 1.1, Pitch = -1 }, GUNNER = { Id = "5", Speed = 1.15, Pitch = 0 },
	})

	-- 1. the square: the cathedral looming, wind and dust, the Panther idling at its foot
	S.fov(44)
	S.focus(60, 50)
	local c0 = CFrame.lookAt(O + Vector3.new(-10, 3, 20), O + Vector3.new(20, 90, -100))
	local c1 = CFrame.lookAt(O + Vector3.new(-24, 2.6, 8), PP + Vector3.new(0, 4, 0))
	S.camCF = c0
	S.unblack(1.6)
	K.card({ "COLOGNE", "6 March 1945" }, 4.5)
	S.camMove(c0, c1, 5.5, "inout")
	-- 2. the Pershing creeps round the corner
	drv.want = 2.2; drv.acc = 1
	S.fov(40)
	S.focus(14, 10)
	local behind = S.every(function() S.camCF = CFrame.lookAt((M.Base * CFrame.new(3.5, 4.2, 11)).Position, (M.Base * CFrame.new(0, 2.5, -20)).Position) end)
	S.wait(3.0)
	local l = say("corner")
	S.wait(l * 0.7)
	drv.want = 0; drv.acc = 4
	S.wait(1.2)
	behind()
	-- 3. THE STAND-OFF: quick cuts. Both turrets swinging toward each other, the dust drifting between them
	local mDone = select(1, K.traverse(M, PP + Vector3.new(0, 2, 0), 0.32))
	local pDone = select(1, K.traverse(P, M.Base.Position + Vector3.new(0, 2, 0), 0.2))
	local whine = S.sound(SND.Gear, M.Base.Position + Vector3.new(0, 3, 0), 0.4, 0.6, true, 40)
	local whine2 = S.sound(SND.Gear, PP + Vector3.new(0, 3, 0), 0.4, 0.45, true, 40)
	S.slow(0.75)
	music = S.sound(WESTERN, O + Vector3.new(0, 10, 0), 0.55, 1, true, 4000)
	wind.Volume = 0.6 * S.vol
	hawk(0.8)
	-- (a) wide, low across the square: both tanks, the cathedral above
	S.fov(26)
	S.focus(60, 50)
	local mid = (M.Base.Position + PP) / 2
	local dMP = (PP - M.Base.Position).Unit
	local sideV = dMP:Cross(Vector3.yAxis)
	S.camCF = CFrame.lookAt(M.Base.Position - dMP * 9 + sideV * 3.5 + Vector3.new(0, 3.8, 0), PP + Vector3.new(0, 3, 0))
	l = say("traverse")
	S.wait(2.2)
	-- (b) close on the Panther's long barrel swinging toward us
	S.fov(24)
	S.focus(14, 6)
	local pTrack = S.every(function()
		local mp = select(1, P.muzzle())
		S.camCF = CFrame.lookAt(PP + (M.Base.Position - PP).Unit * 16 + Vector3.new(6, 2.4, 0), mp)
	end)
	S.wait(1.8)
	pTrack()
	-- (c) close on the Pershing's gun mantlet, the 90 coming round
	local mTrack = S.every(function()
		local mp = select(1, M.muzzle())
		S.camCF = CFrame.lookAt(M.Base.Position + (PP - M.Base.Position).Unit * 9 + Vector3.new(-5, 2.6, 2), mp + Vector3.new(0, -0.3, 0))
	end)
	S.wait(1.6)
	mTrack()
	-- (d) dust blowing between them, a sheet of newspaper tumbling across the cobbles
	S.fov(40)
	S.focus(8, 4)
	local paper = S.P("Paper", Vector3.new(1.2, 0.02, 0.9), CFrame.new(mid + Vector3.new(-8, 0.3, 4)), Color3.fromRGB(220, 214, 200), Enum.Material.SmoothPlastic)
	local pt = 0
	S.every(function(dt) pt += dt; if paper.Parent then paper.CFrame = CFrame.new(mid + Vector3.new(-8 + pt * 4, 0.3 + math.abs(math.sin(pt * 3)) * 0.8, 4 - pt * 0.6)) * A3(pt * 200, pt * 90, pt * 140) end end)
	S.camCF = CFrame.lookAt(mid + Vector3.new(-6, 0.6, 9), mid + Vector3.new(-2, 1.2, 0))
	S.wait(1.0)
	hawk(0.6)
	S.wait(0.8)
	-- (d2) the duel's beats: straight down each barrel in turn, the other tank far behind it - nobody blinks
	S.fov(14); S.focus(4, 3)
	for k = 1, 2 do
		local pm2, pd2 = P.muzzle()
		if pm2 then S.camCF = CFrame.lookAt(pm2 + (pd2 or (M.Base.Position - PP).Unit) * 3.5 + Vector3.new(0, 0.25, 0), pm2) end
		S.wait(0.9)
		local mm2, md2 = M.muzzle()
		if mm2 then S.camCF = CFrame.lookAt(mm2 + (md2 or (PP - M.Base.Position).Unit) * 3.5 + Vector3.new(0, 0.25, 0), mm2) end
		S.wait(0.9)
	end
	-- (e) the Pershing gunner's sight picture: the Panther, turret still coming round
	S.fov(10)
	S.focus(80, 40)
	local sight = S.every(function()
		S.camCF = CFrame.lookAt((M.Base * CFrame.new(0.6, M.Size.Y * 0.85, -1.5)).Position, PP + Vector3.new(0, 2.6, 0))
	end)
	l = say("on")
	S.wait(0.6)
	S.slow(1)
	sight()
	-- the Panther draws first: the music cuts dead, the 75 slams into the Pershing's turret cheek - and rings off,
	-- spinning away over the rooftops in a shower of sparks
	if music then music:Stop() end
	S.fov(38); S.focus(10, 8)
	S.camCF = CFrame.lookAt(M.Base.Position + Vector3.new(-9, 2.6, 8), (M.Base * CFrame.new(0, M.Size.Y * 0.8, -M.Size.Z * 0.1)).Position)
	local pMuz = select(1, P.muzzle()) or (PP + Vector3.new(0, 2.6, 0))
	K.bounce(M, pMuz, Vector3.new(-0.7, M.Size.Y * 0.82, -M.Size.Z * 0.12), { Cal = 75, K = 1.1, Rock = 0.7, Speed = 1200 })
	-- (his muzzle blast seen across the square)
	S.wait(0.12)
	S.shake = 1.2
	S.wait(0.5)
	l = say("ric")
	S.wait(math.max(0.9, l * 0.8))
	sight = S.every(function()
		S.camCF = CFrame.lookAt((M.Base * CFrame.new(0.6, M.Size.Y * 0.85, -1.5)).Position, PP + Vector3.new(0, 2.6, 0))
	end)
	S.fov(10); S.focus(80, 40)
	S.wait(0.5)
	whine:Stop()
	l = say("fire")
	S.wait(l * 0.5)
	sight()
	-- 4. FIRE: three rounds into its flank; the Panther brews up at the foot of the cathedral
	S.fov(36)
	S.focus(30, 20)
	S.camCF = CFrame.lookAt(M.Base.Position + Vector3.new(-14, 2.4, 10), PP + Vector3.new(0, 4, 0))
	local mp = K.fire(M, 90, { K = 1.5 })
	SCN.spawn(function() K.shot(mp, PP + Vector3.new(0, 2.4, 0), { Hit = "he", K = 0.7, Speed = 900 }) end)
	S.wait(0.2)
	whine2:Stop()
	if P.Turret then P.Turret.Yaw = P.Turret.Yaw end
	S.wait(1.6)
	say("again")
	S.wait(0.5)
	mp = K.fire(M, 90, { K = 1.5 })
	S.wait(0.15)
	K.kill(P)
	S.wait(0.8)
	-- the Panther burning under the towers
	S.fov(50)
	S.focus(40, 40)
	local e0 = CFrame.lookAt(O + Vector3.new(-6, 2.2, -12), PP + Vector3.new(-6, 16, -20))
	S.camMove(e0, CFrame.lookAt(O + Vector3.new(-12, 2.0, -4), PP + Vector3.new(-6, 20, -24)), 3, "linear")
	mp = K.fire(M, 90, { K = 1.5, Shake = false })
	S.wait(0.15)
	S.bigBlast(PP + Vector3.new(0, 2, 0), 0.8, Color3.fromRGB(140, 130, 120))
	l = say("burn")
	S.wait(math.max(2.6, l + 0.5))
	S.black(1.0)
	K.silence()
	S.wait(0.4)
end

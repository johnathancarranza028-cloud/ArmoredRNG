local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	T26E4 SUPER PERSHING - Dessau, Germany, April 1945. The only one that fought. A long straight street of shattered
	apartment blocks, white flags hanging from some windows, rubble heaped in the gutters. The Super Pershing eases up
	to a street corner, its absurdly long 90 mm poking out ahead of it. At the far end a German tank swings into the
	street. The long gun traverses... fires down the length of the street. A beat. The German tank erupts.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 4545)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 10.5, Brightness = 2.2, Ambient = Color3.fromRGB(108, 104, 98), OutdoorAmbient = Color3.fromRGB(156, 150, 140),
		FogColor = Color3.fromRGB(186, 182, 172), FogStart = 120, FogEnd = 1000, ExposureCompensation = -0.1, GeographicLatitude = 52,
		Atmosphere = { Density = 0.3, Color = Color3.fromRGB(200, 196, 186), Decay = Color3.fromRGB(130, 120, 110), Haze = 1.2, Glare = 0.2, Offset = 0.1 } })
	S.grade({ Contrast = 0.2, Saturation = -0.2, Tint = Color3.fromRGB(255, 248, 236) })
	K.ground(Color3.fromRGB(120, 116, 110), Enum.Material.Cobblestone)
	S.groundAt = function() return O.Y end

	-- THE STREET runs north (-Z) from the corner at O; the cross street runs east-west through O
	local W = 26          -- façade to façade
	local LEN = 420
	-- (granite setts, as a German town street was paved in 1945 - not smooth modern asphalt - filmed with dust)
	S.P("Road", Vector3.new(14, 0.1, LEN), CFrame.new(O + Vector3.new(0, 0.05, -LEN / 2)), Color3.fromRGB(104, 100, 96), Enum.Material.Cobblestone)
	S.P("CrossRoad", Vector3.new(300, 0.1, 14), CFrame.new(O + Vector3.new(0, 0.05, 0)), Color3.fromRGB(104, 100, 96), Enum.Material.Cobblestone)
	for _, sx in { -1, 1 } do
		S.P("Kerb", Vector3.new(0.5, 0.3, LEN), CFrame.new(O + Vector3.new(sx * 7.2, 0.15, -LEN / 2 - 7)), Color3.fromRGB(150, 146, 140), Enum.Material.Concrete)
		S.P("Pavement", Vector3.new(5.6, 0.25, LEN), CFrame.new(O + Vector3.new(sx * 10, 0.12, -LEN / 2 - 7)), Color3.fromRGB(140, 136, 130), Enum.Material.Pavement)
	end
	local COLS = { Color3.fromRGB(190, 176, 150), Color3.fromRGB(160, 150, 136), Color3.fromRGB(176, 140, 116), Color3.fromRGB(150, 150, 146), Color3.fromRGB(200, 190, 170) }
	-- (the RAF raid of 7 March 1945 burned out most of Dessau: more of the blocks are gutted than standing)
	local BLK = { Cols = COLS, Ruined = true, RuinK = 0.6, FMin = 4, FMax = 5, Pitched = true, Holes = 0.6, Shop = true }
	K.street(O + Vector3.new(-W / 2, 0, -10), O + Vector3.new(-W / 2, 0, -LEN), Vector3.new(1, 0, 0), BLK)
	K.street(O + Vector3.new(W / 2, 0, -10), O + Vector3.new(W / 2, 0, -LEN), Vector3.new(-1, 0, 0), BLK)
	-- the cross street: blocks on its far side, the corner building the tank hides behind
	K.street(O + Vector3.new(-160, 0, 10), O + Vector3.new(160, 0, 10), Vector3.new(0, 0, -1), BLK)
	K.street(O + Vector3.new(-160, 0, -10), O + Vector3.new(-W / 2 - 1, 0, -10), Vector3.new(0, 0, 1), BLK)
	K.street(O + Vector3.new(W / 2 + 1, 0, -10), O + Vector3.new(160, 0, -10), Vector3.new(0, 0, 1), BLK)
	-- (no shop awnings on the stretch of the cross street the Super Pershing drives along and swings its long gun
	--  across: the canvas hung out at gun height and the barrel swept straight through it)
	for _, p in S.folder:GetChildren() do
		if p:IsA("WedgePart") and p.Material == Enum.Material.Fabric then
			local r = p.Position - O
			if r.X > -4 and r.X < 40 and math.abs(r.Z) < 13 then p:Destroy() end
		end
	end
	-- white flags (bedsheets) hanging from windows; rubble heaps, a toppled tram pole, a burnt Volkswagen
	for _ = 1, 14 do
		local sx = rng:NextNumber() < 0.5 and -1 or 1
		local z = rng:NextNumber(-260, -20)
		local y = rng:NextInteger(1, 3) * 7 + 3.8
		local f = S.P("WhiteFlag", Vector3.new(0.05, 3.2, 1.6), CFrame.new(O + Vector3.new(sx * (W / 2 - 0.7), y, z)) * A3(0, 0, sx * rng:NextNumber(-6, 6)), Color3.fromRGB(236, 234, 228), Enum.Material.Fabric)
		f.CastShadow = false
	end
	for _ = 1, 26 do S.rubble(O + Vector3.new((rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(6.5, 11), 0, rng:NextNumber(-300, -14)), rng:NextNumber(1.2, 3.2), rng, COLS[rng:NextInteger(1, #COLS)]) end
	-- the cross street's gutters too, clear of the corner where the tank comes round
	for _ = 1, 12 do
		local x = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(34, 140)
		S.rubble(O + Vector3.new(x, 0, (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(6, 8)), rng:NextNumber(1.2, 2.8), rng, COLS[rng:NextInteger(1, #COLS)])
	end
	-- (the first pole starts well up the street, so none stands right in front of the gunner's view down it)
	S.poles(O + Vector3.new(7.6, 0, -48), O + Vector3.new(7.6, 0, -330), 9, rng)
	for _, p in { Vector3.new(-90, 0, -300), Vector3.new(120, 0, -380), Vector3.new(-30, 0, -520) } do K.column(O + p + Vector3.new(0, 30, 0), 6, true) end
	-- the street closes on a church and a block across its far end; the cross street ends in ruins both ways
	K.street(O + Vector3.new(-60, 0, -LEN - 24), O + Vector3.new(60, 0, -LEN - 24), Vector3.new(0, 0, 1), { Cols = COLS, FMin = 5, FMax = 6, Pitched = true, Holes = 0.6 })
	S.P("ChurchTower", Vector3.new(10, 48, 10), CFrame.new(O + Vector3.new(30, 24, -LEN - 50)), Color3.fromRGB(150, 120, 100), Enum.Material.Brick)
	S.cone("ChurchSpire", 10, 20, CFrame.new(O + Vector3.new(30, 58, -LEN - 50)), Color3.fromRGB(70, 90, 80), Enum.Material.Metal)
	K.street(O + Vector3.new(-172, 0, 40), O + Vector3.new(-172, 0, -40), Vector3.new(1, 0, 0), { Cols = COLS, FMin = 4, FMax = 5, Ruined = true, RuinK = 0.5 })
	K.street(O + Vector3.new(172, 0, -40), O + Vector3.new(172, 0, 40), Vector3.new(-1, 0, 0), { Cols = COLS, FMin = 4, FMax = 5, Ruined = true, RuinK = 0.5 })

	-- the war in the streets: craters in the cobbles, a burnt-out truck, kit dropped in the gutters, the barrage
	-- still rumbling away to the north, smoke over the rooftops
	K.battlefield({ At = O + Vector3.new(0, 0, -150), R0 = 0, R1 = 160, Craters = 10, Debris = 50, Wrecks = { "OpelBlitz" }, Columns = 5,
		Dir = Vector3.new(0, 0, -1), Barrage = { Min = 2.5, Max = 6, Vol = 0.4 }, Ash = true, Dirt = Color3.fromRGB(120, 116, 110), Mud = Color3.fromRGB(70, 66, 62),
		Keep = function(p) local x, z = math.abs(p.X - O.X), p.Z - O.Z; return x > 3.8 and x < 11 and z < -24 and z > -290 end })
	K.battlefield({ At = O, R0 = 30, R1 = 150, Craters = 6, Debris = 40, Columns = 0, Ash = false, Dirt = Color3.fromRGB(120, 116, 110), Mud = Color3.fromRGB(70, 66, 62),
		Keep = function(p) local x, z = math.abs(p.X - O.X), math.abs(p.Z - O.Z); return x > 30 and x < 150 and z > 3 and z < 9 end })
	-- THE SUPER PERSHING, nosing out from behind the corner building on the cross street (coming from the east)
	local SP0 = O + Vector3.new(26, 0, -1)
	local SP1 = O + Vector3.new(3, 0, -1)
	local T = S.tank("T26E4", CFrame.lookAt(SP0, SP1))
	if not T then return end
	local R = T.Turret
	if R then R.Yaw = T.aimYaw(R, O + Vector3.new(-30, 2, -1)); T.place() end
	local drv = K.drive(T, K.line(SP0, SP0 + (SP1 - SP0).Unit * 60), 0)
	local eng = K.engine(T, K.ENG.Sherman, drv, 0.7)
	local trk = S.sound(K.ENG.Tracks, T.Base.Position, 0.4, 0.9, true, 50)
	S.every(function() if trk.Parent then trk.Parent.CFrame = CFrame.new(T.Base.Position); trk.Volume = math.min(1, drv.v / 3) * 0.5 * S.vol end end)
	-- THE GERMAN TANK at the far end, swinging into the street
	local GZ = -300
	local G0 = O + Vector3.new(-30, 0, GZ)
	local G = S.tank("PantherG", CFrame.lookAt(G0, G0 + Vector3.new(1, 0, 0)))
	local gTurn = 0
	S.every(function(dt)
		if not G or G.Dead then return end
		if gTurn < 1 then
			gTurn = math.min(1, gTurn + dt * 0.12)
			local a = math.min(1, gTurn * 1.6)
			local p = G0 + Vector3.new(30 * math.sin(a * math.pi / 2), 0, -6 * (1 - math.cos(a * math.pi / 2)) + 10 * math.max(0, gTurn - 0.62))
			local look = Vector3.new(math.cos(a * math.pi / 2), 0, math.sin(a * math.pi / 2))
			G.place(CFrame.lookAt(p, p + look))
		end
	end)
	local gEng = S.sound(K.ENG.Maybach, G0 + Vector3.new(0, 2, 0), 0.6, 0.8, true, 160)

	local say = K.voices({
		ease = { "COMMANDER", "Driver, take us to the corner. Slowly." },
		tank = { "GUNNER", "Tank! End of the street! He's turning in!" },
		trav = { "COMMANDER", "Traverse right. Take him." },   -- (the street with the Panther opens to the tank's right)
		on = { "GUNNER", "On!" },
		fire = { "COMMANDER", "Fire!" },
		hit = { "GUNNER", "Got him! Got him!" },
		gun = { "COMMANDER", "Hell of a gun." },
	}, {
		COMMANDER = { Id = "1", Speed = 1.05, Pitch = -1 }, GUNNER = { Id = "5", Speed = 1.15, Pitch = 0 },
	})

	-- 1. down the long street from the corner, low: the ruins, white flags, the silence
	S.fov(40)
	S.focus(80, 80)
	local c0 = CFrame.lookAt(O + Vector3.new(-4, 1.2, -6), O + Vector3.new(0, 6, -300))
	S.camCF = c0
	S.unblack(1.4)
	K.card({ "DESSAU", "April 1945" }, 4.5)
	SCN.spawn(function() S.camMove(c0, CFrame.lookAt(O + Vector3.new(-4.5, 1.5, -3), O + Vector3.new(0, 6, -300)), 4, "linear") end)
	S.wait(2.2)
	-- 2. the extra-long 90 mm slides into frame, then the Super Pershing's hull, edging round the corner
	drv.want = 1.6; drv.acc = 1
	S.fov(36)
	S.focus(10, 8)
	local cp = O + Vector3.new(-6, 2.0, -9)
	local trackT = S.every(function() S.camCF = CFrame.lookAt(cp, (T.Base * CFrame.new(0, 2.6, -4)).Position) end)
	local l = say("ease")
	while (T.Base.Position - SP1).Magnitude > 1 do S.wait(0.05) end
	drv.want = 0; drv.acc = 4
	S.wait(0.6)
	trackT()
	-- 3. the far end: a Panther swings into the street
	S.fov(12)
	S.focus(300, 100)
	local tele = S.every(function() S.camCF = CFrame.lookAt(T.Base.Position + Vector3.new(-1.5, 3.4, -3), (G and G.Base.Position or G0) + Vector3.new(0, 2.4, 0)) end)
	l = say("tank")
	S.wait(math.max(2.0, l))
	-- he sees us first: the Panther's gun flashes at the far end; the round smashes into the corner above us
	if G and G.Turret then
		G.Turret.Yaw = G.aimYaw(G.Turret, T.Base.Position + Vector3.new(0, 3, 0)); G.place()
		local gm, gd = K.fire(G, 75, { K = 1.1, Rock = 0.5 })
		S.wait(0.5)
		tele()
		S.fov(34); S.focus(10, 10)
		local hitP = O + Vector3.new(15, 7.5, -10.4)
		S.fov(44)
		S.camCF = CFrame.lookAt(O + Vector3.new(-11, 1.6, 4.5), O + Vector3.new(9, 4.6, -6))
		S.tracer(gm, hitP, Color3.fromRGB(255, 150, 90), 900, 0.4)
		S.bigBlast(hitP, 1.1, Color3.fromRGB(196, 186, 168))
		S.sound(SND.Expl2, hitP, 1, 0.95, false, 400); S.sound(SND.Crumble, hitP, 0.9, 1, false, 200)
		S.debris(hitP, 26, Color3.fromRGB(190, 180, 160), Enum.Material.Concrete, 30, 0.6, 0.8)
		S.shake = 1.4
		S.wait(1.6)
	else
		S.wait(0.6)
		tele()
	end
	-- 4. the long gun comes round, down the street - from behind the turret, along the barrel
	l = say("trav")
	local tgt = function() return (G and G.Base.Position or G0) + Vector3.new(0, 2.2, 0) end
	local done = select(1, K.traverse(T, tgt, 0.35, R))
	local whine = S.sound(SND.Gear, T.Base.Position + Vector3.new(0, 3, 0), 0.4, 0.6, true, 40)
	S.fov(30)
	S.focus(40, 40)
	local over = S.every(function()
		local mp = select(1, T.muzzle(R))
		local piv = T.Base.Position + Vector3.new(0, T.Size.Y * 0.75, 0)
		local d = (mp - piv) * Vector3.new(1, 0, 1)
		d = d.Magnitude > 0.1 and d.Unit or T.Base.LookVector
		local side = d:Cross(Vector3.yAxis)
		S.camCF = CFrame.lookAt(piv - d * 6 + side * 1.2 + Vector3.new(0, 1.6, 0), piv + d * 120 + Vector3.new(0, 1, 0))
	end)
	local w0 = os.clock()
	while not done() and os.clock() - w0 < 8 do S.wait(0.05) end
	whine:Stop()
	S.wait(0.4)
	l = say("on")
	S.wait(l + 0.1)
	l = say("fire")
	S.wait(l * 0.5)
	-- FIRE: down the whole length of the street
	local mp, md = K.fire(T, 90, { K = 1.8, Rock = 0.8, Smoke = 0.8 })
	S.sound(SND.Tiger88b, mp, 0.8, 1.05, false, 400)
	S.wait(0.2)
	over()
	-- 5. the round goes down the street; at the far end the Panther erupts
	S.fov(16)
	S.focus(300, 100)
	local gp = (G and G.Base.Position or G0)
	S.camCF = CFrame.lookAt(O + Vector3.new(4, 3.4, -10), gp + Vector3.new(0, 3, 0))
	SCN.spawn(function() S.tracer(mp, gp + Vector3.new(0, 2, 0), Color3.fromRGB(255, 140, 80), 900, 0.5) end)
	S.wait(0.32)
	if G then G.Dead = true; K.kill(G) end
	gEng:Stop()
	S.wait(1.8)
	l = say("hit")
	S.wait(l + 0.4)
	-- 6. the Super Pershing at the corner, smoke drifting out of that long barrel; the commander's quiet line
	S.fov(38)
	S.focus(12, 10)
	local e0 = CFrame.lookAt(O + Vector3.new(-9, 1.6, -14), T.Base.Position + Vector3.new(0, 2.4, -2))
	S.camCF = e0
	SCN.spawn(function() S.camMove(e0, CFrame.lookAt(O + Vector3.new(-11, 1.8, -17), T.Base.Position + Vector3.new(0, 2.4, -2)), 4, "linear") end)
	local wisp = S.smoke(mp, 0, 0.3, Color3.fromRGB(190, 186, 176), 1.2, 4, (md + Vector3.new(0, 0.7, 0)).Unit, 20); wisp.Rate = 5; wisp.Enabled = true
	S.wait(0.8)
	l = say("gun")
	S.wait(math.max(2.4, l + 0.8))
	S.black(1.0)
	K.silence()
	S.wait(0.4)
end

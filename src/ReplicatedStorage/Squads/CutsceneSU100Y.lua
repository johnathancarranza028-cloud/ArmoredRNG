local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	SU-100Y - Moscow, November 1941. The Germans are at the gates. Dusk over a snowbound factory yard on the edge of
	the city: workers in padded coats, a red banner on the gate, searchlights fingering the clouds. The great steel
	gates swing open and the prototype grinds out - a T-100 hull with a naval 130 mm on it. It halts in the road,
	the long barrel rises, and it fires into the dusk toward the front - the flash lighting the whole street.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 130)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local Lighting = game:GetService("Lighting")
	local DUSK = { ClockTime = 17.3, Brightness = 0.8, Ambient = Color3.fromRGB(88, 84, 100), OutdoorAmbient = Color3.fromRGB(120, 112, 132),
		FogColor = Color3.fromRGB(150, 120, 120), FogStart = 80, FogEnd = 900, ExposureCompensation = -0.4, GeographicLatitude = 56,
		Atmosphere = { Density = 0.36, Color = Color3.fromRGB(200, 150, 140), Decay = Color3.fromRGB(80, 60, 90), Haze = 1.6, Glare = 0.6, Offset = 0.1 } }
	S.light(DUSK)
	S.grade({ Contrast = 0.2, Saturation = -0.15, Tint = Color3.fromRGB(255, 226, 214) })
	S.overcast(Color3.fromRGB(96, 84, 96), 170)
	local SNOW = Color3.fromRGB(184, 188, 202)
	K.ground(SNOW, Enum.Material.Snow)
	S.groundAt = function() return O.Y end
	K.snowfall(140, 0.12)

	-- THE FACTORY: a long brick works behind a wall, chimneys, a gatehouse with the double gates; the road outside
	local BRICK = Color3.fromRGB(128, 72, 56)
	local GZ = 0                          -- the gate line
	K.facade(CFrame.lookAt(O + Vector3.new(-48, 0, GZ + 30), O + Vector3.new(-48, 0, GZ - 30)), 50, { Floors = 3, FloorH = 8, Col = BRICK, Mat = Enum.Material.Brick, Lit = true, Depth = 30, Pitched = true, Snow = true })
	K.facade(CFrame.lookAt(O + Vector3.new(46, 0, GZ + 34), O + Vector3.new(46, 0, GZ - 30)), 46, { Floors = 2, FloorH = 9, Col = BRICK:Lerp(Color3.fromRGB(90, 60, 50), 0.3), Mat = Enum.Material.Brick, Lit = true, Depth = 30, Snow = true })
	for _, p in { Vector3.new(-30, 0, GZ + 60), Vector3.new(-10, 0, GZ + 64), Vector3.new(30, 0, GZ + 66) } do
		S.P("Chimney", Vector3.new(4, 50, 4), CFrame.new(O + p + Vector3.new(0, 25, 0)), BRICK:Lerp(Color3.fromRGB(70, 50, 44), 0.3), Enum.Material.Brick)
		local e = S.smoke(O + p + Vector3.new(0, 51, 0), 0, 5, Color3.fromRGB(60, 56, 56), 3, 16, Vector3.new(0.4, 1, 0), 10); e.Rate = 2; e.Enabled = true
		local ek = e.Parent:Clone(); e.Parent:Destroy(); ek.Parent = S.folder; ek:FindFirstChildOfClass("ParticleEmitter").Enabled = true
	end
	-- the yard wall with the gate in it
	for _, sx in { -1, 1 } do
		S.P("YardWall", Vector3.new(60, 6, 1.2), CFrame.new(O + Vector3.new(sx * 38, 3, GZ)), BRICK, Enum.Material.Brick)
		S.P("WallSnow", Vector3.new(60, 0.3, 1.4), CFrame.new(O + Vector3.new(sx * 38, 6.15, GZ)), SNOW, Enum.Material.Snow)
		S.P("GatePier", Vector3.new(2, 9, 2), CFrame.new(O + Vector3.new(sx * 8, 4.5, GZ)), BRICK, Enum.Material.Brick)
		S.P("PierCap", Vector3.new(2.4, 0.6, 2.4), CFrame.new(O + Vector3.new(sx * 8, 9.3, GZ)), SNOW, Enum.Material.Snow)
	end
	S.P("GateBeam", Vector3.new(18, 1.2, 1.2), CFrame.new(O + Vector3.new(0, 9.4, GZ)), Color3.fromRGB(60, 56, 54), Enum.Material.Metal)
	-- the banner over the gate
	local ban = S.P("Banner", Vector3.new(14, 2, 0.1), CFrame.new(O + Vector3.new(0, 11, GZ - 0.2)), Color3.fromRGB(176, 30, 28), Enum.Material.Fabric)
	local lab = Instance.new("SurfaceGui"); lab.Face = Enum.NormalId.Front; lab.CanvasSize = Vector2.new(700, 100); lab.Parent = ban
	local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "ВСЁ ДЛЯ ФРОНТА!"; tl.TextScaled = true
	tl.Font = Enum.Font.Oswald; tl.TextColor3 = Color3.fromRGB(240, 220, 160); tl.Parent = lab
	-- the two gate leaves (hinged at the piers; they swing inward... outward toward the road)
	local leaves = {}
	for _, sx in { -1, 1 } do
		local hinge = CFrame.new(O + Vector3.new(sx * 7, 4, GZ))
		local leaf = S.P("Gate", Vector3.new(7, 8, 0.4), hinge * CFrame.new(-sx * 3.5, 0, 0), Color3.fromRGB(70, 74, 70), Enum.Material.DiamondPlate)
		for k = 0, 2 do S.P("GateRib", Vector3.new(7, 0.3, 0.6), hinge * CFrame.new(-sx * 3.5, -3 + k * 3, 0), Color3.fromRGB(60, 62, 60), Enum.Material.Metal) end
		table.insert(leaves, { leaf = leaf, hinge = hinge, sx = sx, rel = hinge:ToObjectSpace(leaf.CFrame) })
	end
	local ribs = {}
	for _, p in S.folder:GetChildren() do if p.Name == "GateRib" then table.insert(ribs, p) end end
	local ang = 0
	local function setGate(a)
		ang = a
		for _, L in leaves do L.leaf.CFrame = L.hinge * CFrame.Angles(0, L.sx * a, 0) * L.rel end
		for _, r in ribs do
			local L = leaves[(r.Position.X < O.X) and 1 or 2]
			if not r:GetAttribute("rel") then r:SetAttribute("rel", true); r:SetAttribute("rx", L.hinge:PointToObjectSpace(r.Position).X); r:SetAttribute("ry", L.hinge:PointToObjectSpace(r.Position).Y) end
			r.CFrame = L.hinge * CFrame.Angles(0, L.sx * a, 0) * CFrame.new(r:GetAttribute("rx"), r:GetAttribute("ry"), -0.1)
		end
	end
	setGate(0)
	-- the road in front: churned snow, a tram line, tank traps (hedgehogs) pushed aside, lamp posts, people
	S.P("Road", Vector3.new(400, 0.1, 18), CFrame.new(O + Vector3.new(0, 0.05, GZ - 24)), Color3.fromRGB(150, 146, 150), Enum.Material.Snow)
	for _, sz in { -2, 2 } do S.P("Rut", Vector3.new(400, 0.12, 1.4), CFrame.new(O + Vector3.new(0, 0.07, GZ - 24 + sz)), Color3.fromRGB(110, 104, 106), Enum.Material.Mud) end
	-- (the real Soviet "ezh" of rolled I-beams, snow on the flanges: Squads.Hedgehog. Two staggered rows each side,
	--  dragged off the carriageway to let the column through. 11 Dec 2026: was three girders that didn't meet.)
	local Hog = require(script.Parent:WaitForChild("Hedgehog"))
	local function hedgehog(p)
		Hog.Build(CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), "Soviet", S.folder, { Snow = true, Collide = false })
	end
	for _, x in { -40, -32, -24, 24, 30, 38 } do
		local jx, jz = rng:NextNumber(-2, 2), rng:NextNumber(-2, 2)
		hedgehog(O + Vector3.new(x + jx * 0.4, 0, GZ - 36 + jz * 0.3))
		hedgehog(O + Vector3.new(x + jx * 0.4 + 3.6, 0, GZ - 39.6 + jz * 0.3))
	end
	local BLK = { Cols = { Color3.fromRGB(176, 160, 130), Color3.fromRGB(150, 140, 130), Color3.fromRGB(196, 186, 160) }, FMin = 3, FMax = 5, Pitched = true, Snow = true, Holes = 0.3 }
	K.street(O + Vector3.new(-140, 0, GZ - 52), O + Vector3.new(-26, 0, GZ - 52), Vector3.new(0, 0, 1), BLK)
	K.street(O + Vector3.new(26, 0, GZ - 52), O + Vector3.new(140, 0, GZ - 52), Vector3.new(0, 0, 1), BLK)
	-- across the road a boulevard runs off toward the front: bare lime trees in rows, an anti-aircraft gun in the snow
	S.P("Boulevard", Vector3.new(30, 0.1, 400), CFrame.new(O + Vector3.new(0, 0.05, GZ - 240)), Color3.fromRGB(150, 146, 150), Enum.Material.Snow)
	for z = -50, -420, -14 do for _, x in { -11, 11 } do K.deadTree(O + Vector3.new(x + rng:NextNumber(-1, 1), 0, GZ + z), rng:NextNumber(14, 18)) end end
	K.street(O + Vector3.new(-26, 0, GZ - 60), O + Vector3.new(-26, 0, GZ - 400), Vector3.new(1, 0, 0), BLK)
	K.street(O + Vector3.new(26, 0, GZ - 60), O + Vector3.new(26, 0, GZ - 400), Vector3.new(-1, 0, 0), BLK)
	-- searchlights sweeping the clouds
	for i, x in { -90, 70 } do
		local beam = S.P("Searchlight", Vector3.new(2, 2, 400), CFrame.new(O + Vector3.new(x, 200, GZ + 120)), Color3.fromRGB(220, 226, 240), Enum.Material.Neon)
		beam.Transparency = 0.86; beam.CastShadow = false
		local base = O + Vector3.new(x, 0, GZ + 120)
		S.every(function() local a = os.clock() * 0.15 + i * 2; beam.CFrame = CFrame.lookAt(base, base + Vector3.new(math.sin(a) * 0.5, 1, -0.6 + math.cos(a) * 0.3)) * CFrame.new(0, 0, -200) end)
	end
	-- the front over the horizon: flashes of the guns
	S.distantWar(O + Vector3.new(0, 0, -200), 900, 6, rng, 230, 310)
	-- an air raid on the city: anti-aircraft tracer climbing into the dusk past the searchlights, flak bursting
	-- black among the clouds, bombs falling on the districts beyond the boulevard
	local raid = 0
	S.every(function(dt)
		raid -= dt
		if raid > 0 or not S.folder.Parent then return end
		raid = rng:NextNumber(0.4, 1.1)
		local base = O + Vector3.new(rng:NextNumber(-160, 160), 0, GZ + rng:NextNumber(-260, 160))
		local top = base + Vector3.new(rng:NextNumber(-40, 40), rng:NextNumber(150, 220), rng:NextNumber(-40, 40))
		local col = rng:NextNumber() < 0.5 and Color3.fromRGB(255, 120, 90) or Color3.fromRGB(255, 220, 120)
		SCN.spawn(function() for _ = 1, 5 do SCN.spawn(S.tracer, base, top + Vector3.new(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8)), col, 260, 0.35); task.wait(0.12) end end)
		if rng:NextNumber() < 0.6 then
			local fp = top + Vector3.new(rng:NextNumber(-60, 60), rng:NextNumber(-20, 30), rng:NextNumber(-60, 60))
			SCN.delay(0.6, function() S.flash(fp, 10, Color3.fromRGB(255, 200, 140), 0.1); S.smoke(fp, 6, 6, Color3.fromRGB(30, 28, 28), 2, 6, Vector3.yAxis, 180) end)
			SCN.delay(1.4, function() S.sound(SND.Boom, (S.camCF * CFrame.new(0, 30, -60)).Position, 0.25, 1.3, false, 200) end)
		end
		if rng:NextNumber() < 0.25 then
			local bp = O + Vector3.new(rng:NextNumber(-260, 260), 0, GZ - rng:NextNumber(150, 420))
			S.flash(bp + Vector3.new(0, 6, 0), 24, Color3.fromRGB(255, 170, 100), 0.2)
			S.smoke(bp, 12, 10, Color3.fromRGB(70, 60, 58), 8, 9, Vector3.yAxis, 40)
			SCN.delay(1.2, function() S.sound(SND.Tail, (S.camCF * CFrame.new(0, 0, -40)).Position, 0.45, 0.7, false, 200) end)
		end
	end)
	K.battlefield({ At = O + Vector3.new(0, 0, GZ - 30), R0 = 0, R1 = 120, Craters = 8, Debris = 26, Columns = 5, Dir = Vector3.new(0, 0, -1), Ash = false, Snow = true,
		Keep = function(p) local x, z = math.abs(p.X - O.X), p.Z - (O.Z + GZ); return x > 18 and x < 120 and z < -12 and z > -48 end })
	-- the works at night: the assembly hall behind the yard, its doors open, work lamps hanging over the machine,
	-- a welder still finishing the last seam, the yard full of men who built it
	local YL = S.P("YardLight", Vector3.one * 0.2, CFrame.new(O + Vector3.new(0, 9, GZ + 34))); YL.Transparency = 1
	local yl = Instance.new("PointLight"); yl.Color = Color3.fromRGB(255, 196, 130); yl.Range = 46; yl.Brightness = 2.4; yl.Shadows = true; yl.Parent = YL
	S.P("HallBack", Vector3.new(40, 22, 1), CFrame.new(O + Vector3.new(0, 11, GZ + 44)), Color3.fromRGB(60, 52, 46), Enum.Material.Brick)
	S.P("HallFloor", Vector3.new(40, 0.2, 30), CFrame.new(O + Vector3.new(0, 0.1, GZ + 28)), Color3.fromRGB(70, 66, 62), Enum.Material.Concrete)
	for _, sx in { -1, 1 } do S.P("HallWall", Vector3.new(1, 22, 30), CFrame.new(O + Vector3.new(sx * 20, 11, GZ + 29)), Color3.fromRGB(96, 60, 48), Enum.Material.Brick) end
	S.P("HallRoof", Vector3.new(42, 1, 32), CFrame.new(O + Vector3.new(0, 22, GZ + 29)), Color3.fromRGB(54, 50, 48), Enum.Material.CorrodedMetal)
	-- the gantry crane over the bay
	for _, sx in { -1, 1 } do S.P("CraneRail", Vector3.new(0.8, 0.8, 30), CFrame.new(O + Vector3.new(sx * 16, 18, GZ + 29)), Color3.fromRGB(70, 64, 58), Enum.Material.Metal) end
	S.P("CraneBeam", Vector3.new(33, 1.4, 1.2), CFrame.new(O + Vector3.new(0, 17.5, GZ + 22)), Color3.fromRGB(150, 120, 40), Enum.Material.Metal)
	S.P("CraneHook", Vector3.new(0.12, 8, 0.12), CFrame.new(O + Vector3.new(3, 13.4, GZ + 22)), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
	-- work lamps over the machine: cone shades with hot bulbs and real light pools
	local lamps = {}
	for _, lp in { Vector3.new(-4, 9, GZ + 12), Vector3.new(4, 9.5, GZ + 17), Vector3.new(-3, 10, GZ + 23) } do
		S.P("LampWire", Vector3.new(0.05, 22 - lp.Y, 0.05), CFrame.new(O + lp + Vector3.new(0, (22 - lp.Y) / 2, 0)), Color3.fromRGB(20, 20, 20), Enum.Material.Metal)
		S.P("LampShade", Vector3.new(1.2, 0.5, 1.2), CFrame.new(O + lp), Color3.fromRGB(40, 50, 44), Enum.Material.Metal, Enum.PartType.Cylinder)
		local b = S.P("LampBulb", Vector3.one * 0.35, CFrame.new(O + lp - Vector3.new(0, 0.35, 0)), Color3.fromRGB(255, 214, 150), Enum.Material.Neon, Enum.PartType.Ball)
		local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Bottom; sl.Angle = 80; sl.Range = 18; sl.Brightness = 3; sl.Color = Color3.fromRGB(255, 206, 140); sl.Shadows = true; sl.Parent = b
		table.insert(lamps, b)
	end
	-- crates of 130 mm rounds, a workbench, drums
	for k = 0, 3 do S.P("ShellCrate", Vector3.new(2.6, 0.9, 1.4), CFrame.new(O + Vector3.new(-12 + (k % 2) * 0.2, 0.45 + math.floor(k / 2) * 0.9, GZ + 10 + (k % 2) * 1.5)), Color3.fromRGB(90, 84, 54), Enum.Material.WoodPlanks) end
	S.P("Bench", Vector3.new(5, 0.3, 2), CFrame.new(O + Vector3.new(12, 2.4, GZ + 14)), Color3.fromRGB(80, 62, 44), Enum.Material.Wood)
	for _, sx in { -1, 1 } do S.P("BenchLeg", Vector3.new(0.3, 2.4, 1.8), CFrame.new(O + Vector3.new(12 + sx * 2.2, 1.2, GZ + 14)), Color3.fromRGB(60, 50, 40), Enum.Material.Wood) end
	for k = 0, 2 do S.cyl("Drum", 2.2, 1.6, CFrame.new(O + Vector3.new(14 + k * 1.7, 1.1, GZ + 20)) * A3(90, 0, 0), Color3.fromRGB(70, 74, 60), Enum.Material.Metal) end
	-- the workers: factory hands in the yard and by the gate
	local men = {}
	for i, p in { Vector3.new(10, 0, GZ - 4), Vector3.new(12.5, 0, GZ - 7), Vector3.new(14, 0, GZ - 3.5), Vector3.new(-19, 0, GZ - 5), Vector3.new(-21, 0, GZ - 8),
		Vector3.new(-9, 0, GZ + 8), Vector3.new(9, 0, GZ + 10), Vector3.new(-10, 0, GZ + 16) } do
		local A = K.soldier(CFrame.lookAt(O + p, O + Vector3.new(0, 0, p.Z < GZ and GZ - 14 or GZ + 14)), 3.0, "WK")
		if A then
			A.pose({ LS = A3(10, 0, 8), RS = A3(10, 0, -8), Neck = A3(-6, 0, 0) })
			table.insert(men, A)
		end
	end

	-- THE SU-100Y, inside the yard behind the gate
	local Y0 = GZ + 15
	local T = S.tank("SU100Y", CFrame.lookAt(O + Vector3.new(0, 0, Y0), O + Vector3.new(0, 0, Y0 - 1)))
	if not T then return end
	local R = T.Turret
	-- the gun's elevation hinge: the model's Mantlet marker sits ~1.5 studs out in front of the casemate's
	-- mantlet face, so raising the gun swung the barrel out of its opening. Move the hinge back to the trunnion
	-- inside the mantlet (face at z -1.96 in the preview, barrel breech end at -1.38 -> hinge at -1.2)
	if R and R.GunRel then
		local scl = T.Size.Z / 14.8
		local dz = 2.28 * scl
		local sh = CFrame.new(0, 0, dz)
		R.GunRel = R.GunRel * sh
		for _, e in R.GunParts do e[2] = sh:Inverse() * e[2] end
		if R.Muzzle and R.Muzzle.Gun then R.Muzzle.Pos -= Vector3.new(0, 0, dz) end
		T.place()
	end
	local welder = K.soldier(T.Base * CFrame.new(-T.Size.X * 0.5 - 0.9, 0, T.Size.Z * 0.4) * A3(0, -90, 0), 3.0, "WK")
	if welder then
		-- a welding mask over his face
		local hd = welder.Model:FindFirstChild("Head")
		if hd then
			local mk = Instance.new("Part"); mk.Name = "Mask"; mk.Size = Vector3.new(hd.Size.X * 1.05, hd.Size.Y * 0.95, 0.12); mk.Color = Color3.fromRGB(30, 30, 28); mk.Material = Enum.Material.Metal
			mk.CanCollide = false; mk.CanQuery = false; mk.Massless = true; mk.CFrame = hd.CFrame * CFrame.new(0, 0, -hd.Size.Z * 0.55); mk.Parent = welder.Model
			local wc = Instance.new("WeldConstraint"); wc.Part0 = hd; wc.Part1 = mk; wc.Parent = mk
			local gl = Instance.new("Part"); gl.Name = "MaskGlass"; gl.Size = Vector3.new(hd.Size.X * 0.6, hd.Size.Y * 0.18, 0.04); gl.Color = Color3.fromRGB(20, 60, 40); gl.Material = Enum.Material.Glass
			gl.CanCollide = false; gl.CanQuery = false; gl.Massless = true; gl.CFrame = mk.CFrame * CFrame.new(0, hd.Size.Y * 0.1, -0.07); gl.Parent = welder.Model
			local wc2 = Instance.new("WeldConstraint"); wc2.Part0 = mk; wc2.Part1 = gl; wc2.Parent = gl
		end
	end
	if welder then welder.pose({ LS = A3(70, 0, 10), RS = A3(85, 0, -10), LE = A3(40, 0, 0), RE = A3(30, 0, 0), Waist = A3(-30, 0, 0), Neck = A3(-25, 0, 0) }) end
	local weldAt = (T.Base * CFrame.new(-T.Size.X * 0.42, T.Size.Y * 0.5, T.Size.Z * 0.4)).Position
	local weldE = S.sparks(weldAt, Vector3.new(-0.3, 0.7, 0.4), 0, 14); weldE.Rate = 70; weldE.Enabled = true
	local weldL = S.P("WeldLight", Vector3.one * 0.1, CFrame.new(weldAt)); weldL.Transparency = 1
	local wl = Instance.new("PointLight"); wl.Color = Color3.fromRGB(170, 200, 255); wl.Range = 14; wl.Brightness = 3; wl.Shadows = true; wl.Parent = weldL
	local weldOn = true
	S.every(function() if weldOn then wl.Brightness = 1.5 + math.random() * 4 else wl.Brightness = 0 end end)
	local weldSnd = S.sound("rbxassetid://132585245765788", weldAt, 0.35, 1, true, 20)
	local siren = S.sound("rbxassetid://9113073796", O + Vector3.new(-120, 30, GZ - 200), 0.0, 1, true, 400)

	local drv = K.drive(T, K.line(O + Vector3.new(0, 0, Y0), O + Vector3.new(0, 0, Y0 - 100)), 0)
	local eng = K.engine(T, K.ENG.Soviet, drv, 0.8)
	local trk = S.sound(K.ENG.Tracks, T.Base.Position, 0.5, 0.7, true, 50)
	S.every(function() if trk.Parent then trk.Parent.CFrame = CFrame.new(T.Base.Position); trk.Volume = math.min(1, drv.v / 3) * 0.6 * S.vol end end)
	local function barrel() local mp, md = T.muzzle(R); return mp, md end

	local say = K.voices({
		done = { "FOREMAN", "That's the last seam. She's finished." },
		open = { "FOREMAN", "Open the gates!" },
		go = { "ENGINEER", "Steady... steady... Bring her out." },
		load = { "COMMANDER", "Load! Elevation twelve. Toward the front." },
		fire = { "COMMANDER", "Fire!" },
		again = { "COMMANDER", "Again! Load!" },
		ura = { "WORKERS", "Hurrah!" },
	}, {
		FOREMAN = { Id = "1", Speed = 1.05, Pitch = -2, Radio = false, Vol = 1.3 }, ENGINEER = { Id = "5", Speed = 1.0, Pitch = -1, Radio = false, Vol = 1.2 },
		COMMANDER = { Id = "3", Speed = 1.0, Pitch = -2 }, WORKERS = { Id = "7", Speed = 0.9, Pitch = -1, Radio = false, Vol = 1.4 },
	})

	-- 1. IN THE HALL: close on the welder's arc on the rear deck, sparks pouring off, the lamps swinging; then the
	-- camera runs along the long naval gun toward the gate
	S.fov(38)
	S.focus(5, 4)
	-- (from the far side of the deck, low: the welder's silhouette across the engine deck behind the shower of sparks)
	local a0 = CFrame.lookAt((T.Base * CFrame.new(T.Size.X * 0.35, T.Size.Y * 0.62, T.Size.Z * 0.62)).Position, weldAt + Vector3.new(0, 0.6, 0))
	local a1 = CFrame.lookAt((T.Base * CFrame.new(T.Size.X * 0.3, T.Size.Y * 0.6, T.Size.Z * 0.48)).Position, weldAt + Vector3.new(0, 0.6, 0))
	S.camCF = a0
	S.unblack(2.0)
	-- (the Kirov Works is in Leningrad, where it was built; in 1941 the one SU-100Y stood in the workshops of the
	-- Kubinka armour proving ground west of Moscow, and was sent out from there to fight for the city)
	K.card({ "KUBINKA, OUTSIDE MOSCOW", "November 1941 - the Germans are at the gates" }, 5)
	SCN.spawn(function() S.camMove(a0, a1, 6.5, "linear") end)
	S.wait(5.4)
	local l = say("done")
	S.wait(l * 0.7)
	weldOn = false; weldE.Enabled = false; weldSnd:Stop()
	if welder then welder.pose({ LS = A3(10, 0, 8), RS = A3(30, 0, -8), RE = A3(30, 0, 0), Neck = A3(-6, 0, 0) }) end
	S.sound(SND.Clang, weldAt, 0.4, 1.2, false, 20)
	S.fov(34)
	S.focus(6, 6)
	local mp, md = barrel()
	local root = (T.Base * CFrame.new(0, T.Size.Y * 0.72, -T.Size.Z * 0.1)).Position
	local b0 = CFrame.lookAt(root + T.Base.RightVector * 1.8 + Vector3.new(0, 1.0, 0) + T.Base.LookVector * -1.5, mp)
	local b1 = CFrame.lookAt(mp + T.Base.RightVector * 1.5 + Vector3.new(0, 0.9, 0) - md * 5, mp + md * 2 + Vector3.new(0, 0.6, 0))
	S.camCF = b0
	S.camMove(b0, b1, 3.2)
	-- the siren starts up over the city
	game:GetService("TweenService"):Create(siren, TweenInfo.new(3), { Volume = 0.5 * S.vol }):Play()

	-- 2. OUTSIDE: the road at dusk, snow blowing, the searchlights up; the gates swing open and the light of the hall
	-- spills out across the snow - the machine stands in it, black against the glow
	S.fov(46)
	S.focus(24, 18)
	local c0 = CFrame.lookAt(O + Vector3.new(9, 1.4, GZ - 26), O + Vector3.new(0, 4.5, GZ))
	local c1 = CFrame.lookAt(O + Vector3.new(6, 1.3, GZ - 21), O + Vector3.new(0, 4.2, GZ + 6))
	S.camCF = c0
	SCN.spawn(function() S.camMove(c0, c1, 8, "linear") end)
	S.wait(0.6)
	l = say("open")
	S.wait(l * 0.7)
	S.sound("rbxassetid://9116799814", O + Vector3.new(0, 4, GZ), 0.7, 0.7, false, 60)
	local t = 0
	S.every(function(dt) t = math.min(1, t + dt / 3.6); local k = t * t * (3 - 2 * t); setGate(math.rad(100) * k) end)
	for _, sx in { -1, 1 } do
		local e = S.emitter(CFrame.new(O + Vector3.new(sx * 5, 4, GZ - 1)), {
			Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(230, 232, 240)),
			Size = S.NS(0, 0.6, 1, 2.6), Transparency = S.NS(0, 0.78, 1, 1), Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(1, -0.5, -1), LightInfluence = 1 })
		e.Rate = 14; e.Enabled = true; SCN.delay(3.5, function() e.Enabled = false end)
	end
	S.wait(1.8)
	-- the engine fires: a cough, a cloud of black exhaust, the roar filling the yard
	S.sound(SND.HeavyHit, T.Base.Position, 0.5, 0.5, false, 60)
	local ex = (T.Base * CFrame.new(0, T.Size.Y * 0.5, T.Size.Z * 0.5)).Position
	S.smoke(ex, 30, 2.4, Color3.fromRGB(30, 28, 28), 6, 4, Vector3.new(0, 1, 0.6), 30)
	S.shake = math.max(S.shake, 0.4)
	S.scoreTo(1.35, 3)
	S.wait(1.4)

	-- 3. OUT IT COMES: low in the snow beside the gateway - the long barrel slides out over the camera, then the
	-- tracks grind past at arm's length
	drv.want = 4.6; drv.acc = 1.8
	l = say("go")
	S.fov(52)
	S.focus(6, 10)
	local low = O + Vector3.new(4.6, 0.6, GZ - 9)
	S.camCF = CFrame.lookAt(low, O + Vector3.new(0, 4.5, GZ))
	local trackStop = S.every(function()
		local mp2 = barrel()
		local tgt = T.Base.Position.Z < O.Z + GZ - 4 and (T.Base * CFrame.new(-1, 1.2, 0)).Position or mp2
		S.camCF = S.camCF:Lerp(CFrame.lookAt(low, tgt), 0.12)
	end)
	local tw = os.clock()
	while T.Base.Position.Z > O.Z + GZ - 9 and os.clock() - tw < 20 do S.wait(0.05) end
	S.shake = math.max(S.shake, 0.6)
	S.wait(1.2)
	trackStop()
	-- (high and wide: the machine nosing out into the road, the workers spilling out of the gate behind it)
	S.fov(44)
	S.focus(30, 20)
	for i, A in men do if i > 5 then A.place(CFrame.lookAt(O + Vector3.new(7 + (i - 5) * 1.7, 0, GZ - 1.5 - (i % 2)), O + Vector3.new(0, 0, GZ - 20))) end end
	-- (a crane move: rising from the road as it rolls past, the factory and the banner coming into frame behind)
	local cr0 = O + Vector3.new(-12, 1.5, GZ - 30)
	local crT = 0
	local crane = S.every(function(dt)
		crT = math.min(1, crT + dt / 4)
		local k = crT * crT * (3 - 2 * crT)
		S.camCF = CFrame.lookAt(cr0 + Vector3.new(-3 * k, 7 * k, -3 * k), T.Base.Position + Vector3.new(0, 2.2 + k, 2))
	end)
	tw = os.clock()
	while T.Base.Position.Z > O.Z + GZ - 22 and os.clock() - tw < 6 do S.wait(0.03) end
	drv.want = 0; drv.acc = 3
	S.wait(1.0)
	crane()
	S.sound("rbxassetid://9116684830", T.Base.Position, 0.5, 0.5, false, 50) -- one metal clunk as it stops (not SND.Gear, which is now the turret motor)
	S.wait(1.2)

	-- 4. THE GUN COMES UP: under the barrel, looking up its length into the searchlights
	l = say("load")
	S.fov(40)
	S.focus(8, 10)
	local whine = S.sound(SND.Gear, T.Base.Position + Vector3.new(0, 3, 0), 0, 0.4, true, 40) -- silent: the gun was elevated by hand
	if R then
		local p0 = R.Pitch
		local pt = 0
		S.every(function(dt) if pt < 1 then pt = math.min(1, pt + dt / 3.6); R.Pitch = p0 + (math.rad(5) - p0) * (pt * pt * (3 - 2 * pt)); T.place() end end)
	end
	local under = S.every(function()
		local m3, d3 = barrel()
		local p = (T.Base * CFrame.new(1.3, T.Size.Y * 0.5, -T.Size.Z * 0.4)).Position
		S.camCF = CFrame.lookAt(p, m3 + d3 * 8 + Vector3.new(0, 2.5, 0))
	end)
	S.wait(1.6)
	S.sound(SND.Clang, T.Base.Position + Vector3.new(0, 2, 0), 0.7, 0.75, false, 40)
	S.wait(0.5)
	S.sound(SND.Clang, T.Base.Position + Vector3.new(0, 2, 0), 0.5, 1.1, false, 40)
	S.wait(math.max(1.4, l - 1.6))
	whine:Stop()
	under()
	S.scoreTo(0.25, 1.2)

	-- 5. FIRE: low behind the hull; the flash, slowed - the blast tearing the snow off the road in a ring, the
	-- street lit orange - then full speed again
	S.fov(48)
	S.focus(20, 20)
	S.camCF = CFrame.lookAt((T.Base * CFrame.new(-6, 1.6, 12)).Position, (T.Base * CFrame.new(1, 4, -30)).Position)
	l = say("fire")
	S.wait(l * 0.7)
	local m1, d1 = K.fire(T, 130, { K = 2.6, Rock = 1.5, Smoke = 1.2, Dust = SNOW })
	S.sound(SND.Boom, m1, 1, 0.55, false, 900)
	S.shockwave(Vector3.new(m1.X, O.Y, m1.Z) + d1 * 4, 30, Color3.fromRGB(230, 232, 240), 2.4)
	S.shake = math.max(S.shake, 2.4)
	local DUSK0 = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, FogColor = Lighting.FogColor }
	Lighting.Ambient = Color3.fromRGB(240, 200, 150); Lighting.OutdoorAmbient = Color3.fromRGB(255, 210, 160); Lighting.FogColor = Color3.fromRGB(220, 170, 120)
	SCN.tween(Lighting, TweenInfo.new(2.2, Enum.EasingStyle.Quad), DUSK0)
	for _, A in men do A.pose({ LS = A3(140, 0, 30), RS = A3(140, 0, -30), LE = A3(110, 0, 0), RE = A3(110, 0, 0), Waist = A3(20, 0, 0), Neck = A3(20, 0, 0) }) end
	S.slow(0.22)
	S.wait(0.32)
	-- (cut, still slowed: in front, the muzzle cloud rolling out toward the camera)
	S.camCF = CFrame.lookAt(m1 + d1 * 9 + T.Base.RightVector * 4.5 + Vector3.new(0, -1.4, 0), m1 - d1 * 4)
	S.wait(0.4)
	S.slow(1)
	S.scoreTo(1.5, 1.2)
	md = (d1 * Vector3.new(1, 0, 1)).Unit + Vector3.new(0, 0.09, 0)
	SCN.spawn(function() S.tracer(m1, m1 + md * 600 + Vector3.new(0, 80, 0), Color3.fromRGB(255, 140, 80), 500, 0.6) end)
	S.wait(1.3)

	-- 6. THE STREET: wide, the machine in the road under the banner, smoke rolling off it; far off over the
	-- rooftops the round lands - a flash under the clouds and, seconds later, the thud
	S.fov(40)
	S.focus(60, 50)
	local s0 = CFrame.lookAt(O + Vector3.new(24, 3, GZ - 44), T.Base.Position + Vector3.new(-6, 4, 10))
	S.camCF = s0
	SCN.spawn(function() S.camMove(s0, CFrame.lookAt(O + Vector3.new(20, 4, GZ - 50), T.Base.Position + Vector3.new(-6, 4.5, 10)), 6, "linear") end)
	for _, A in men do A.pose({ RS = A3(170, 0, -10), RE = A3(10, 0, 0), LS = A3(20, 0, 8), Neck = A3(-14, 0, 0) }) end
	say("ura")
	S.sound("rbxassetid://9114360476", O + Vector3.new(0, 2, GZ), 0.8, 1, false, 60)
	local wisp = S.smoke(m1, 0, 0.6, Color3.fromRGB(180, 174, 164), 1.6, 4, (md + Vector3.new(0, 0.8, 0)).Unit, 25); wisp.Rate = 6; wisp.Enabled = true
	S.wait(2.0)
	local far = O + Vector3.new(30, 0, GZ - 900)
	S.flash(far + Vector3.new(0, 30, 0), 70, Color3.fromRGB(255, 170, 100), 0.4)
	SCN.delay(1.6, function() S.sound(SND.Boom, (S.camCF * CFrame.new(0, 10, -80)).Position, 0.6, 0.6, false, 300) end)
	S.wait(1.6)
	l = say("again")
	S.wait(l + 1.0)
	S.sound(SND.Clang, T.Base.Position + Vector3.new(0, 2, 0), 0.5, 0.8, false, 40)
	S.wait(0.5)
	local m2, d2 = K.fire(T, 130, { K = 2.6, Rock = 1.5, Smoke = 1.2, Dust = SNOW })
	S.sound(SND.Boom, m2, 1, 0.55, false, 900)
	S.shockwave(Vector3.new(m2.X, O.Y, m2.Z) + d2 * 4, 30, Color3.fromRGB(230, 232, 240), 2.4)
	Lighting.Ambient = Color3.fromRGB(240, 200, 150); Lighting.OutdoorAmbient = Color3.fromRGB(255, 210, 160)
	SCN.tween(Lighting, TweenInfo.new(1.6, Enum.EasingStyle.Quad), DUSK0)
	S.shake = math.max(S.shake, 1.2)
	S.wait(1.4)

	-- 7. pull back high over the yard: the SU-100Y in the road, smoke rolling off it, the city, the searchlights,
	-- the siren wailing on
	S.fov(48)
	S.focus(80, 60)
	local h0 = CFrame.lookAt(O + Vector3.new(-26, 16, GZ + 26), T.Base.Position + Vector3.new(0, 2, -20))
	SCN.spawn(function() S.camMove(h0, CFrame.lookAt(O + Vector3.new(-36, 30, GZ + 44), T.Base.Position + Vector3.new(0, 2, -34)), 6, "out") end)
	S.wait(1.0)
	K.card({ "The SU-100Y went straight to the front at Moscow.", "It was the only one ever built." }, 4)
	S.wait(4.4)
	S.black(1.4)
	K.silence()
	S.wait(0.4)
end

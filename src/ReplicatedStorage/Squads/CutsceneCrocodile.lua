local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	CHURCHILL CROCODILE - "The wood south of Crepon". Normandy, 7 June 1944, first light.
	(141st Regiment RAC war diary, WO 171/877: at first light a battery hidden in a wood shelled C Squadron's harbour
	south of Crepon. Lt Shearman's two remaining Crocodiles of 13 Troop went in with the Westminster Dragoons'
	flails and RA signallers; after about eight shots of flame "the wood became white with flags" - some 150
	prisoners.)
	A quiet, wet dawn in a Norman field - mist, birdsong, a brew-can on a petrol fire - then the salvo. The
	Crocodile starts up and pulls out, its armoured fuel trailer swinging after it on the Link; it crosses the young
	wheat under fire, answers with the 75, halts, soaks the hedge with an unlit 'wet' shot, then lights it. Eight
	shots of flame, the wood burning, silence - and the white flags come up out of the smoke.
	No music, no voices (subtitles only). Foliage is the real tree/bush/wheat models, never balls.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 607)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local RunService = X.RunService
	local Lighting = game:GetService("Lighting")
	local Debris = game:GetService("Debris")
	local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
	local SFX = {
		Birds = "rbxassetid://9112831284",            -- morning birds (Pro Sound Effects)
		FlameLoop = "rbxassetid://89311124759426",    -- flamethrower firing loop
		FlameOn = "rbxassetid://113221086094495",     -- flamethrower ignite
		FlameOff = "rbxassetid://115406161169971",    -- flamethrower stop
		Burn = "rbxassetid://9112780462",             -- crackling fire (Pro Sound Effects)
		Incoming = "rbxassetid://9114158890",         -- a shell's rush coming in
	}
	-- keep a one-shot emitter alive for the whole film (S.emitter's parts are cleared after 20 s)
	local function keep(e)
		local a = e.Parent:Clone(); e.Parent:Destroy(); a.Parent = S.folder
		local k = a:FindFirstChildOfClass("ParticleEmitter"); k.Enabled = true
		return k, a
	end

	-- ======================================== LOOK ========================================
	-- first light under low cloud: cool and blue-grey, mist lying in the field - but light enough to see by
	S.light({ ClockTime = 5.8, Brightness = 1.6, Ambient = Color3.fromRGB(112, 118, 130), OutdoorAmbient = Color3.fromRGB(142, 150, 166),
		FogColor = Color3.fromRGB(156, 166, 178), FogStart = 50, FogEnd = 700, ExposureCompensation = 0.3, GeographicLatitude = 49,
		Atmosphere = { Density = 0.36, Color = Color3.fromRGB(176, 186, 200), Decay = Color3.fromRGB(110, 118, 134), Haze = 2.0, Glare = 0, Offset = 0.08 } })
	S.grade({ Contrast = 0.16, Saturation = -0.24, Tint = Color3.fromRGB(230, 238, 255) })
	S.overcast(Color3.fromRGB(126, 134, 146), 150)
	local rays = Lighting:FindFirstChild("FilmRays")
	if rays then rays.Intensity = 0.02 end

	local GRASS = Color3.fromRGB(70, 88, 50)
	K.ground(GRASS, Enum.Material.Grass, nil, nil, { TuftN = 120 })
	S.groundAt = function() return O.Y end
	K.dustCol = Color3.fromRGB(116, 108, 86)

	-- ======================================== THE SET ========================================
	-- North: the hedge the troop harboured under. South (-Z): the young wheat, and 105 studs off, the wood.
	local WOOD_Z = -105
	K.hedge(O + Vector3.new(-120, 0, 25), O + Vector3.new(-44, 0, 25), { oaks = 0.18 })
	K.hedge(O + Vector3.new(-34, 0, 25), O + Vector3.new(120, 0, 25), { oaks = 0.18 })
	K.hedge(O + Vector3.new(-122, 0, 22), O + Vector3.new(-122, 0, WOOD_Z + 4), { oaks = 0.2 })
	K.hedge(O + Vector3.new(122, 0, 22), O + Vector3.new(122, 0, WOOD_Z + 4), { oaks = 0.2 })
	S.P("Lane", Vector3.new(9, 0.1, 60), CFrame.new(O + Vector3.new(-39, 0.05, 52)), Color3.fromRGB(98, 84, 64), Enum.Material.Mud)
	-- the wood: a bank crowned with hedge along its edge, oaks and pines thick behind it
	K.hedge(O + Vector3.new(-118, 0, WOOD_Z), O + Vector3.new(118, 0, WOOD_Z), { oaks = 0.3, step = 2.6 })
	K.wood(-130, 130, WOOD_Z - 95, WOOD_Z - 9, 95, { kind = "mixed", h = { 26, 38 }, under = 0.35 })
	local function bankTop(z) return 2.4 * math.max(0, 1 - math.abs(z - WOOD_Z) / 3.5) end

	-- the young wheat: green in June. Stalk tiles laid in rows; the two Crocodiles' lanes are left as trampled
	-- strips exactly a hull wide (they flatten it as they go), the wheat standing right up to their tracks
	local WH = 1.7
	local TW = 27.6 * WH / 3.6                     -- (a WheatTile is 27.6 studs across at its 3.6 stud height)
	local LANE_A, LANE_B = { 5.0, 11.0 }, { -15.0, -9.0 }
	local carpet = S.P("WheatCarpet", Vector3.new(236, 0.06, -2 - (WOOD_Z + 6)), CFrame.new(O + Vector3.new(0, 0.03, (-2 + WOOD_Z + 6) / 2)), Color3.fromRGB(84, 104, 52), Enum.Material.Grass)
	carpet.CastShadow = false
	local function tile(x, z)
		local m = K.prop("WheatTile", O + Vector3.new(x, 0, z), WH * rng:NextNumber(0.94, 1.06), 0, math.rad(rng:NextInteger(0, 3) * 90))
		if m then
			for _, d in m:GetDescendants() do
				if d:IsA("Decal") then d.Color3 = Color3.fromRGB(88, 138, 78)
				elseif d:IsA("BasePart") then d.Color = Color3.fromRGB(78, 110, 50) end
			end
		end
	end
	local half = TW / 2
	-- rows next to the harbour, split round the lanes
	local cols = { (LANE_B[2] + LANE_A[1]) / 2 }
	for k = 0, 4 do table.insert(cols, LANE_A[2] + half + k * TW); table.insert(cols, LANE_B[1] - half - k * TW) end
	-- (tiles overlap a little: a WheatTile is clumps, and laid edge to edge its gaps show as a grid)
	local STEP = TW * 0.74
	local z = -2 - half * 0.8
	while z > -2 - 3 * TW + half * 0.6 do
		for _, x in cols do if math.abs(x) < 80 then tile(x, z) end end
		for _, x in { LANE_A[2] + half * 0.55, LANE_B[1] - half * 0.55 } do tile(x + (x > 0 and STEP * 0.5 or -STEP * 0.5), z + STEP * 0.5) end
		z -= STEP
	end
	-- beyond where they halt, the field runs unbroken to the wood
	while z - half > WOOD_Z + 3 do
		local off = (math.floor(z) % 2 == 0) and STEP * 0.5 or 0
		for x = -76 + off, 76, STEP do tile(x, z) end
		z -= STEP
	end
	local stalkEnd = z + half
	-- the trampled lanes: crushed stalks and churned earth, exactly where the tracks will go
	for _, l in { LANE_A, LANE_B } do
		local zl = -2 - 3 * TW
		S.P("Trampled", Vector3.new(l[2] - l[1], 0.08, -2 - zl), CFrame.new(O + Vector3.new((l[1] + l[2]) / 2, 0.06, (-2 + zl) / 2)), Color3.fromRGB(110, 106, 64), Enum.Material.Grass).CastShadow = false
		for _ = 1, 60 do
			local x, zz = rng:NextNumber(l[1], l[2]), rng:NextNumber(zl, -2)
			S.P("Straw", Vector3.new(0.05, 0.04, rng:NextNumber(0.8, 1.6)), CFrame.new(O + Vector3.new(x, 0.1, zz)) * A3(0, rng:NextNumber(-40, 40), 0), Color3.fromRGB(120, 136, 70), Enum.Material.Grass)
		end
	end
	-- the harbour: rough grass between the wheat and the hedge
	S.P("Headland", Vector3.new(236, 0.08, 24), CFrame.new(O + Vector3.new(0, 0.04, 10)), GRASS:Lerp(Color3.fromRGB(96, 98, 62), 0.3), Enum.Material.Grass).CastShadow = false
	K.meadow(O + Vector3.new(0, 0, 12), 6, 40, 40, 1.0, 1.8, function(p)
		local zz = p.Z - O.Z
		return zz > 2 and zz < 22 and not (math.abs(p.X - O.X + 4) < 26 and zz < 21)
	end, Color3.fromRGB(56, 74, 38))

	-- the ground mist: low banks of it drifting across the field
	local mists = {}
	local function mist(c, size, rate)
		local e, a = S.emitter(CFrame.new(c), {
			Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(200, 208, 218)),
			Size = S.NS(0, 9, 0.5, 15, 1, 18), Transparency = S.NS(0, 1, 0.3, 0.86, 0.7, 0.88, 1, 1),
			Lifetime = NumberRange.new(10, 14), Speed = NumberRange.new(0.3, 0.8), SpreadAngle = Vector2.new(180, 10),
			Acceleration = Vector3.new(0.35, 0, 0.05), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-4, 4),
			LightInfluence = 1, Rate = rate or 6,
		})
		a.Size = size; e.Shape = Enum.ParticleEmitterShape.Box
		local em = keep(e)
		em:Emit(math.floor((rate or 6) * 8))
		table.insert(mists, em)
	end
	mist(O + Vector3.new(0, 1.2, -50), Vector3.new(220, 1, 90), 9)
	mist(O + Vector3.new(0, 1.0, 12), Vector3.new(160, 1, 24), 4)
	mist(O + Vector3.new(0, 3, WOOD_Z - 6), Vector3.new(220, 2, 12), 4)

	-- ======================================== THE HARBOUR ========================================
	local OLIVE = Color3.fromRGB(78, 76, 52)
	-- the brew: a 'Benghazi burner' (a cut-down petrol tin of sand and petrol) under a dixie, mugs on an ammo box
	local STOVE = O + Vector3.new(-3, 0, 18.5)
	S.P("BurnerTin", Vector3.new(0.55, 0.4, 0.55), CFrame.new(STOVE + Vector3.new(0, 0.2, 0)), Color3.fromRGB(96, 84, 64), Enum.Material.Metal)
	S.P("BurnerSand", Vector3.new(0.5, 0.02, 0.5), CFrame.new(STOVE + Vector3.new(0, 0.33, 0)), Color3.fromRGB(70, 60, 46), Enum.Material.Sand)
	for _, dz in { -0.12, 0.12 } do S.P("BurnerBar", Vector3.new(0.75, 0.04, 0.04), CFrame.new(STOVE + Vector3.new(0, 0.42, dz)), Color3.fromRGB(40, 38, 36), Enum.Material.Metal) end
	local dixie = S.P("Dixie", Vector3.new(0.36, 0.42, 0.42), CFrame.new(STOVE + Vector3.new(0, 0.62, 0)) * A3(0, 0, 90), Color3.fromRGB(92, 94, 90), Enum.Material.Metal, Enum.PartType.Cylinder)
	local lid = S.P("DixieLid", Vector3.new(0.03, 0.44, 0.44), CFrame.new(STOVE + Vector3.new(0, 0.81, 0)) * A3(0, 0, 90), Color3.fromRGB(80, 82, 78), Enum.Material.Metal, Enum.PartType.Cylinder)
	local burner = S.fire(STOVE + Vector3.new(0, 0.36, 0), 0, 0.07, 0.45, 0.32, Vector3.yAxis, 20)
	burner.Rate = 34
	local burnerA
	burner, burnerA = keep(burner)
	burner.ZOffset = 0
	local bl = Instance.new("PointLight"); bl.Color = Color3.fromRGB(255, 160, 80); bl.Range = 6; bl.Brightness = 1.1; bl.Parent = burnerA
	S.every(function() if bl.Parent then bl.Brightness = 0.9 + math.noise(os.clock() * 6) * 0.5 end end)
	local steam = S.smoke(STOVE + Vector3.new(0, 0.9, 0), 0, 0.3, Color3.fromRGB(232, 234, 238), 1.4, 2.4, Vector3.yAxis, 18)
	steam.Rate = 7
	steam = keep(steam); steam.Transparency = S.NS(0, 0.55, 1, 1)
	local box = S.P("AmmoBox", Vector3.new(1.1, 0.5, 0.6), CFrame.new(STOVE + Vector3.new(1.4, 0.25, 0.3)) * A3(0, 12, 0), OLIVE, Enum.Material.Wood)
	local mugs = {}
	for i, dx in { -0.3, 0.05, 0.32 } do
		table.insert(mugs, S.P("Mug", Vector3.new(0.16, 0.14, 0.14), box.CFrame * CFrame.new(dx, 0.33, (i % 2) * 0.12 - 0.06) * A3(0, 0, 90), Color3.fromRGB(138, 140, 134), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
	end
	for i = 0, 2 do S.cyl("Bedroll", 1.6, 0.45, CFrame.new(STOVE + Vector3.new(-3.6 + i * 0.55, 0.22, 2.4)) * A3(0, 90, 0), Color3.fromRGB(104, 92, 66), Enum.Material.Fabric) end
	for i = 0, 3 do S.P("Jerrican", Vector3.new(0.5, 0.68, 0.24), CFrame.new(STOVE + Vector3.new(4.2 + i * 0.3, 0.34, 2.6)) * A3(0, rng:NextNumber(-8, 8), 0), Color3.fromRGB(66, 68, 46), Enum.Material.Metal) end

	-- ======================================== THE CROCODILES ========================================
	-- a path: straight along +X from a0 for `s1`, a left-hand quarter circle of radius R, then due south
	local function mkPath(a0, s1, R)
		local arc = math.pi / 2 * R
		return function(s)
			if s <= s1 then local p = a0 + Vector3.new(s, 0, 0); return CFrame.lookAt(p, p + Vector3.xAxis) end
			if s <= s1 + arc then
				local f = (s - s1) / R
				local c = a0 + Vector3.new(s1, 0, -R)
				local p = c + Vector3.new(math.sin(f), 0, math.cos(f)) * R
				return CFrame.lookAt(p, p + Vector3.new(math.cos(f), 0, -math.sin(f)))
			end
			local p = a0 + Vector3.new(s1 + R, 0, -R - (s - s1 - arc))
			return CFrame.lookAt(p, p - Vector3.zAxis)
		end
	end
	-- the armoured trailer rides on its own: it follows the tow hitch on the Link, its wheels roll the ground
	-- it covers, and it swings out behind on a turn instead of staying welded straight to the hull
	local function trailer(T)
		local tm = T.Model:FindFirstChild("Trailer")
		if not tm then return end
		local HITCH, AXLE, WR = Vector3.new(0, 0.95, 5.2), 8.6, 0.7
		local L = AXLE - HITCH.Z
		local pivF = function() return T.Base * CFrame.new(0, T.Lift, 0) end
		local F0 = pivF() * CFrame.new(HITCH)
		local parts = {}
		local function strip(list) for i = #list, 1, -1 do if list[i][1]:IsDescendantOf(tm) then table.remove(list, i) end end end
		strip(T.Hull); strip(T.Wheels)
		for _, p in tm:GetDescendants() do
			if p:IsA("BasePart") then
				local n = p.Name
				local spin = n:find("Wheel") or n == "TyreLug" or n == "WheelBolt"
				local ctr
				if spin then
					local l = F0:PointToObjectSpace(p.Position)
					ctr = Vector3.new(l.X > 0 and 1.43 or -1.43, 0.7 - HITCH.Y, L)
				end
				table.insert(parts, { p, F0:ToObjectSpace(p.CFrame), ctr })
			end
		end
		local A = (F0 * CFrame.new(0, 0, L)).Position
		local roll = 0
		local lastH
		local function update()
			local H = (pivF() * CFrame.new(HITCH)).Position
			if lastH and (H - lastH).Magnitude < 1e-5 then return end
			lastH = H
			local d = Vector3.new(A.X - H.X, 0, A.Z - H.Z)
			if d.Magnitude < 1e-3 then d = -pivF().LookVector end
			local A2 = Vector3.new(H.X, A.Y, H.Z) + d.Unit * L
			roll += (A2 - A):Dot(-d.Unit)
			A = A2
			local F = CFrame.lookAt(H, H - d.Unit)
			local list, cfs = table.create(#parts), table.create(#parts)
			local ang = -roll / WR
			for _, e in parts do
				table.insert(list, e[1])
				if e[3] then table.insert(cfs, F * CFrame.new(e[3]) * CFrame.Angles(ang, 0, 0) * CFrame.new(-e[3]) * e[2])
				else table.insert(cfs, F * e[2]) end
			end
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		local place = T.place
		T.place = function(...) place(...); update() end
		update()
		return update
	end
	local function flameRig(T) for _, r in T.Subs do if r.Name == "Flame" then return r end end end

	local pathA = mkPath(O + Vector3.new(-6, 0, 12), 4, 10)       -- (ends heading south at x = 8)
	local pathB = mkPath(O + Vector3.new(-26, 0, 12), 4, 10)      -- (ends heading south at x = -12)
	local A = S.tank("Crocodile", pathA(0))
	if not A then return end
	local B = S.tank("Crocodile", pathB(0))
	trailer(A); if B then trailer(B) end
	-- (engines off: they start when the shells land - nothing may give them an idling engine before that)
	A.__eng = {}; if B then B.__eng = {} end
	local FR = flameRig(A)
	-- the crew's sheet, rigged as a lean-to off the hero tank's side; it drops when the tank pulls out
	local tarpPivot = O + Vector3.new(-6, 0, 16.6)
	local tarp = S.P("Tarp", Vector3.new(6.5, 0.05, 4.3), CFrame.new(), Color3.fromRGB(66, 70, 50), Enum.Material.Fabric)
	tarp.CFrame = CFrame.new(tarpPivot) * A3(-34, 0, 0) * CFrame.new(0, 0, -2.15)
	for _, dx in { -3.1, 3.1 } do S.P("TarpPeg", Vector3.new(0.06, 0.4, 0.06), CFrame.new(tarpPivot + Vector3.new(dx, 0.1, 0.1)), Color3.fromRGB(90, 70, 50), Enum.Material.Wood) end

	-- the German battery's gun positions, hidden in the trees behind the bank
	local GUNS = { O + Vector3.new(-34, 2.6, WOOD_Z - 7), O + Vector3.new(-6, 2.6, WOOD_Z - 8), O + Vector3.new(22, 2.6, WOOD_Z - 6) }
	local function gunFlash(p)
		-- (the battlefield's muzzle blast: a 75 mm in the trees, firing out over the bank)
		S.gunBlast(p, Vector3.new(0, 0.15, 1).Unit, 1, { Cal = 75, Dust = false, Shake = false, Smoke = 0.8 })
		SCN.delay(0.3, function() S.sound(SND.Boom, p, 0.9, 0.85 + rng:NextNumber(-0.05, 0.05), false, 400) end)
	end
	local DIRT, MUD = Color3.fromRGB(96, 82, 62), Color3.fromRGB(58, 48, 38)
	local function shellLand(p, k)
		k = k or 1
		S.sound(SFX.Incoming, p + Vector3.new(0, 10, 0), 0.6, 0.7, false, 120)
		S.wait(0.55)
		S.geyser(p, DIRT, 1.1 * k)
		S.debris(p, 10, DIRT, Enum.Material.Ground, 26, 1.2, 1.2)
		S.sound(SND.Expl, p, 1, 0.95 + rng:NextNumber(-0.08, 0.05), false, 250)
		S.sound(SND.Tail, p, 0.5, 1, false, 500)
		pcall(K.crater, p, 1.5 * k, Color3.fromRGB(84, 72, 54), MUD)
		local d = (S.camCF.Position - p).Magnitude
		S.shake = math.max(S.shake or 0, math.clamp(30 / d, 0.15, 1.2))
	end

	-- crows in the tree tops: they lift off the wood when the guns fire
	local function crows(n)
		for _ = 1, n do
			local p = O + Vector3.new(rng:NextNumber(-60, 60), rng:NextNumber(16, 26), WOOD_Z - rng:NextNumber(10, 40))
			local body = S.P("Crow", Vector3.new(0.22, 0.16, 0.5), CFrame.new(p), Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic)
			local w1 = S.P("CrowWing", Vector3.new(0.6, 0.03, 0.26), CFrame.new(p), Color3.fromRGB(24, 24, 26), Enum.Material.SmoothPlastic)
			local w2 = S.P("CrowWing", Vector3.new(0.6, 0.03, 0.26), CFrame.new(p), Color3.fromRGB(24, 24, 26), Enum.Material.SmoothPlastic)
			local v = Vector3.new(rng:NextNumber(-7, 7), rng:NextNumber(3, 6), rng:NextNumber(-9, -3))
			local ph, t = rng:NextNumber(0, 6), 0
			local stop
			stop = S.every(function(dt)
				t += dt
				if t > 14 or not body.Parent then stop(); body:Destroy(); w1:Destroy(); w2:Destroy(); return end
				v = Vector3.new(v.X + math.sin(t * 0.7 + ph) * dt * 2, math.max(0.5, v.Y - dt * 0.4), v.Z)
				p += v * dt
				local cf = CFrame.lookAt(p, p + v)
				local fl = math.sin(t * 15 + ph) * 0.7
				body.CFrame = cf
				w1.CFrame = cf * CFrame.new(-0.05, 0, 0) * CFrame.Angles(0, 0, fl) * CFrame.new(-0.3, 0, 0)
				w2.CFrame = cf * CFrame.new(0.05, 0, 0) * CFrame.Angles(0, 0, -fl) * CFrame.new(0.3, 0, 0)
			end)
		end
	end

	-- ======================================== FLAME ========================================
	-- the jet: a stream of fuel thrown from the nozzle at ~80 studs/s in a long arc. It is drawn as a chain of
	-- gobs, each joined to the one ahead by a ribbon (so it reads as one continuous rod that thickens and wavers as
	-- it flies), with fire boiling off each gob and, as it slows, oily black smoke. Unlit (the 'wet shot') it is a
	-- dark brown stream. Where it lands it splashes and sticks: wet, it leaves a soaked patch; lit, the patch
	-- burns on, and soaked patches near it catch. The fire spreads along the hedge and scorches it black.
	local GRAV = 48
	local cells = {}           -- "x,z" -> { pos, wet, fire }
	local fires, fireEms = 0, {}
	local crackle
	local scorched = {}
	local FOL = { "Shrub", "Oak", "Fern", "Plant", "Pine", "Grass", "Birch" }
	local function cellOf(p) return math.floor((p.X - O.X) / 3) .. "," .. math.floor((p.Z - O.Z) / 3) end
	local function scorch(p)
		for _, m in S.folder:GetChildren() do
			if m:IsA("Model") and not scorched[m] then
				local pp = m:GetPivot().Position
				local fol = false
				for _, n in FOL do if m.Name:find(n) then fol = true break end end
				-- (the hedge itself chars; the big trees of the wood behind only scorch along their skirts)
				local tree = m.Name:find("Oak") or m.Name:find("Pine") or m.Name:find("Birch")
				local near = tree and (pp.Z > O.Z + WOOD_Z - 2.5) or not tree
				if fol and near and (Vector3.new(pp.X, p.Y, pp.Z) - p).Magnitude < 7 then
					scorched[m] = true
					-- (leaves are painted three ways: plain colour, a surface appearance, decals - each darkens its own way;
					--  a mesh with a baked texture can't be tinted, so it chars over to a bare burnt silhouette half-way)
					local BURNT = Color3.fromRGB(34, 28, 22)
					local cols, sas, decs, texd = {}, {}, {}, {}
					for _, q in m:GetDescendants() do
						if q:IsA("BasePart") then cols[q] = q.Color; if q:IsA("MeshPart") and q.TextureID ~= "" then texd[q] = true end
						elseif q:IsA("SurfaceAppearance") then sas[q] = q.Color
						elseif q:IsA("Decal") then decs[q] = q.Color3 end
					end
					local t = 0
					local stop
					stop = S.every(function(dt)
						t += dt
						local k = math.min(1, t / 5) * (tree and 0.5 or 0.85)
						for q, c in cols do if q.Parent then q.Color = c:Lerp(BURNT, k) end end
						for q, c in sas do if q.Parent then pcall(function() q.Color = c:Lerp(Color3.fromRGB(46, 40, 34), k) end) end end
						for q, c in decs do if q.Parent then q.Color3 = c:Lerp(Color3.fromRGB(40, 34, 28), k) end end
						if k > 0.45 and not tree then for q in texd do if q.Parent then q.TextureID = ""; q.Color = BURNT end end; table.clear(texd) end
						if t >= 5 then stop() end
					end)
				end
			end
		end
	end
	local burnCell
	local function newCell(p)
		local key = cellOf(p)
		local c = cells[key]
		if not c then c = { pos = p }; cells[key] = c end
		return c
	end
	burnCell = function(c)
		if c.fire then return end
		c.fire = true
		fires += 1
		-- (the fire burns on the face of the hedge, where it can be seen - not hidden inside the leaves)
		local p = Vector3.new(c.pos.X, math.max(c.pos.Y, O.Y + 0.6), math.max(c.pos.Z, O.Z + WOOD_Z + 2.4))
		local big = rng:NextNumber(2.0, 3.1)
		-- tall licking flames: a broad base, tongues rising and thinning
		local fe, fa = S.emitter(CFrame.lookAt(p, p + Vector3.yAxis), {
			Texture = TEX_FIRE, LightEmission = 0.75, LightInfluence = 0, Brightness = 1.3, ZOffset = 0.5,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 170)), ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 150, 46)), ColorSequenceKeypoint.new(1, Color3.fromRGB(130, 40, 14)) }),
			Size = S.NS(0, big * 0.9, 0.45, big * 1.25, 1, big * 0.3), Transparency = S.NS(0, 0.2, 0.25, 0.05, 0.8, 0.5, 1, 1),
			Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(big * 1.4, big * 2.8), SpreadAngle = Vector2.new(14, 14),
			EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0.4, 5, 0), Drag = 1.2,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90), Rate = 26,
			Shape = Enum.ParticleEmitterShape.Box,
		})
		fa.Size = Vector3.new(3.4, 0.5, 1.2)
		fe, fa = keep(fe)
		table.insert(fireEms, fe)
		if fires % 2 == 1 then
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 140, 60); l.Range = 32; l.Brightness = 2.6; l.Parent = fa
			local ph = rng:NextNumber(0, 10)
			S.every(function() if l.Parent then l.Brightness = 1.8 + math.noise(os.clock() * 5, ph) * 1.2 end end)
		end
		-- the fuel's thick black oily smoke
		if fires % 2 == 1 then
			local col = K.column(p + Vector3.new(0, 4, -1), 5, true)
			col.Rate = 7
			col.Color = ColorSequence.new(Color3.fromRGB(26, 24, 22), Color3.fromRGB(70, 66, 62))
		end
		-- burning drips falling out of the hedge
		if fires % 3 == 0 then
			local d = S.fire(p + Vector3.new(0, 3, 0), 0, 0.3, 1, 0.9, Vector3.yAxis, 60)
			d.Rate = 6; d.Acceleration = Vector3.new(0, -26, 0)
			keep(d)
		end
		if fires == 1 then K.embers(O + Vector3.new(p.X - O.X, 6, WOOD_Z), 22, 18) end
		if not crackle then crackle = S.sound(SFX.Burn, O + Vector3.new(p.X - O.X, 3, WOOD_Z + 2), 0.1, 1, true, 70) end
		crackle.Volume = math.min(1.0, 0.3 + fires * 0.04) * S.vol
		SCN.delay(1.0, function() scorch(p) end)
		-- soaked patches next to it catch
		for _, o in cells do
			if o.wet and not o.fire and (o.pos - p).Magnitude < 7 then
				SCN.delay(rng:NextNumber(0.15, 0.6), function() burnCell(o) end)
			end
		end
		-- and it runs along the hedge
		if fires < 34 then
			SCN.delay(rng:NextNumber(1.2, 2.6), function()
				if not S.folder.Parent or rng:NextNumber() > 0.85 then return end
				local dx = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(3, 4.5)
				local np = Vector3.new(p.X + dx, O.Y + rng:NextNumber(0.8, 4.2), O.Z + WOOD_Z + 2.4)
				if math.abs(np.X - O.X) < 50 then burnCell(newCell(np)) end
			end)
		end
	end
	local function splash(p, lit)
		local c = newCell(p)
		if not lit and not c.wet then
			c.wet = true
			local st = S.P("FuelSoak", Vector3.new(0.06, rng:NextNumber(2.4, 3.4), rng:NextNumber(2.4, 3.4)), CFrame.new(Vector3.new(p.X, O.Y + bankTop(p.Z - O.Z) + 0.05, p.Z)) * A3(0, rng:NextNumber(0, 180), 90), Color3.fromRGB(36, 30, 22), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			st.Reflectance = 0.2; st.Transparency = 0.2; st.CastShadow = false
			-- dark fuel dripping off the leaves
			S.emitter(CFrame.new(p), { Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(50, 40, 26)), Size = S.NS(0, 0.25, 1, 0.1),
				Transparency = S.NS(0, 0.3, 1, 1), Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(70, 70),
				Acceleration = Vector3.new(0, -40, 0), EmissionDirection = Enum.NormalId.Top }, 6)
		elseif lit then
			burnCell(c)
			S.fire(p + Vector3.new(0, 0.5, 0), 6, 1.2, 12, 0.5, Vector3.new(0, 1, 0.6), 60)
		end
	end
	local function gob(from, vel, lit, prev)
		local G = { w = lit and 0.3 or 0.2, alive = true }
		local g = S.P("Gob", Vector3.one * 0.2, CFrame.new(from)); g.Transparency = 1
		local a = Instance.new("Attachment"); a.Parent = g
		G.a = a
		local beam
		if prev and prev.alive then
			beam = Instance.new("Beam")
			beam.Attachment0 = a; beam.Attachment1 = prev.a
			beam.FaceCamera = true; beam.Segments = 1
			if lit then
				beam.Texture = TEX_FIRE; beam.TextureMode = Enum.TextureMode.Stretch; beam.TextureLength = 1
				beam.Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 150, 50))
				beam.LightEmission = 1; beam.LightInfluence = 0; beam.Brightness = 3
				beam.Transparency = NumberSequence.new(0.05)
			else
				-- (unlit fuel: a dark, glossy, soft-edged stream - a liquid, not a pole)
				beam.Color = ColorSequence.new(Color3.fromRGB(92, 76, 48), Color3.fromRGB(66, 54, 36))
				beam.LightEmission = 0.05; beam.LightInfluence = 1
				beam.Transparency = NumberSequence.new(0.3)
			end
			beam.Parent = g
		end
		local e = Instance.new("ParticleEmitter")
		if lit then
			e.Texture = TEX_FIRE
			e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 190)), ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 160, 50)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 40, 14)) })
			e.LightEmission = 0.8; e.LightInfluence = 0; e.Brightness = 1.4
			e.Transparency = S.NS(0, 0.1, 0.6, 0.45, 1, 1)
			e.Rate = 30
		else
			e.Texture = TEX_SMOKE
			e.Color = ColorSequence.new(Color3.fromRGB(70, 56, 34), Color3.fromRGB(48, 40, 28))
			e.LightEmission = 0; e.LightInfluence = 1
			e.Transparency = S.NS(0, 0.45, 1, 1)
			e.Rate = 10
		end
		e.Lifetime = NumberRange.new(0.25, 0.45); e.Speed = NumberRange.new(0.4, 1.6); e.SpreadAngle = Vector2.new(180, 180)
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-140, 140); e.Drag = 2
		e.Acceleration = Vector3.new(0, lit and 3 or -6, 0)
		e.Size = S.NS(0, 0.2, 1, 0.3)
		e.Parent = a
		local sm
		if lit then
			sm = Instance.new("ParticleEmitter"); sm.Texture = TEX_SMOKE
			sm.Color = ColorSequence.new(Color3.fromRGB(34, 30, 28), Color3.fromRGB(66, 62, 58))
			sm.Transparency = S.NS(0, 0.5, 1, 1); sm.Lifetime = NumberRange.new(1.4, 2.4); sm.Speed = NumberRange.new(1, 3)
			sm.Acceleration = Vector3.new(0.4, 2.8, 0); sm.Drag = 1.2; sm.Rotation = NumberRange.new(0, 360); sm.RotSpeed = NumberRange.new(-30, 30)
			sm.Size = S.NS(0, 0.6, 1, 2.6); sm.Rate = 0; sm.LightInfluence = 1; sm.Parent = a
		end
		local p, v, t = from, vel, 0
		local stop
		stop = S.every(function(dt)
			t += dt
			v += Vector3.new(0, -GRAV * dt, 0)
			v *= (1 - 0.1 * dt)
			local np = p + v * dt
			-- (a tight rod at the nozzle, opening into a rolling, wavering rope of fire by the target)
			G.w = lit and (0.55 + t * 2.0) or (0.16 + t * 0.55)
			local s = lit and (0.3 + t * 1.5) or (0.18 + t * 0.8)
			e.Size = S.NS(0, s, 1, s * 1.6)
			if beam then beam.Width0 = G.w; beam.Width1 = prev.w end
			if sm then sm.Rate = t > 0.35 and 5 or 0 end
			-- lands: the ground, the bank, or the hedge growing along its top
			local zr = np.Z - O.Z
			local hit = np.Y <= O.Y + 0.15 or (zr < WOOD_Z + 3.5 and np.Y < O.Y + bankTop(zr) + 0.1) or (zr < WOOD_Z + 2.2 and np.Y < O.Y + 7.5) or t > 2.5
			if hit then
				stop()
				G.alive = false
				g.CFrame = CFrame.new(np)
				splash(np, lit)
				e.Enabled = false; if sm then sm.Rate = 0 end
				SCN.delay(0.12, function() if beam then beam.Enabled = false end end)
				Debris:AddItem(g, 0.35)
				return
			end
			p = np
			g.CFrame = CFrame.new(p)
		end)
		return G
	end
	-- the launch angle that drops the stream onto `target` from `tip` at speed V (the low arc)
	local function aimAngle(tip, target, V)
		local flat = Vector3.new(target.X - tip.X, 0, target.Z - tip.Z)
		local R, dy = flat.Magnitude, target.Y - tip.Y
		local best, bestE = math.rad(10), math.huge
		for deg = 2, 40, 0.25 do
			local th = math.rad(deg)
			local vx, vy = V * math.cos(th) * 0.95, V * math.sin(th)
			local tt = R / vx
			local y = vy * tt - 0.5 * GRAV * tt * tt
			local err = math.abs(y - dy)
			if err < bestE then best, bestE = th, err end
		end
		return best, flat.Unit
	end
	-- one shot of the projector: dur seconds of jet at the point `target`
	local function jet(T, rig, target, dur, lit)
		local tip = T.muzzle(rig)
		local V = 80
		local th, fd = aimAngle(tip, target, V)
		local snd, on
		if lit then
			S.sound(SFX.FlameOn, tip, 1, 1, false, 60)
			snd = S.sound(SFX.FlameLoop, tip, 0.9, 0.9, true, 60)
			on = Instance.new("PointLight"); on.Color = Color3.fromRGB(255, 170, 80); on.Range = 28; on.Brightness = 4; on.Parent = snd.Parent
			S.flash(tip, 2.4, Color3.fromRGB(255, 200, 120), 0.2)
		else
			snd = S.sound(SFX.FlameLoop, tip, 0.35, 0.62, true, 40)
		end
		local t, prev = 0, nil
		local step = 0.022
		while t < dur do
			local tp = T.muzzle(rig)
			local dir = fd * math.cos(th) + Vector3.yAxis * math.sin(th)
			-- (a living jet: the nozzle's stream wavers a little, never a laser)
			local side = fd:Cross(Vector3.yAxis)
			local wob = side * math.noise(t * 1.4, 1.3) * 0.018 + Vector3.yAxis * math.noise(t * 1.7, 7.1) * 0.01
			prev = gob(tp, (dir + wob).Unit * V * rng:NextNumber(0.985, 1.015), lit, prev)
			if snd.Parent then snd.Parent.CFrame = CFrame.new(tp) end
			if on then on.Brightness = 3.4 + math.noise(t * 9) * 1.6 end
			S.wait(step); t += step
		end
		if snd.Parent then snd:Stop() end
		if on then on.Enabled = false end
		if lit then S.sound(SFX.FlameOff, tip, 0.8, 1, false, 60) end
	end
	-- after the shots: the nozzle drips and smoulders
	local function nozzleSmoulder(T, rig)
		local f = S.fire(T.muzzle(rig), 0, 0.14, 0.6, 0.45, Vector3.yAxis, 40)
		f.Rate = 14
		local fe, fa = keep(f)
		local sm = S.smoke(T.muzzle(rig), 0, 0.3, Color3.fromRGB(60, 56, 52), 1.2, 2.5, Vector3.yAxis, 20)
		sm.Rate = 5
		local _, sa = keep(sm)
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 150, 70); l.Range = 5; l.Brightness = 1; l.Parent = fa
		S.every(function()
			if not fa.Parent then return end
			local tp = T.muzzle(rig)
			fa.CFrame = CFrame.new(tp); sa.CFrame = CFrame.new(tp)
			l.Brightness = 0.8 + math.noise(os.clock() * 8) * 0.6
		end)
		return fe, l
	end

	-- the white flags, held up out of the bottom of the hedge and the smoke
	local function flag(x, delay)
		SCN.delay(delay, function()
			if not S.folder.Parent then return end
			-- (pushed out through the foot of the hedge, leaning out over the field: whoever holds it stays in cover)
			local base = O + Vector3.new(x, 0.4, WOOD_Z + rng:NextNumber(2.6, 3.4))
			local lean = math.rad(rng:NextNumber(18, 34))
			local len = rng:NextNumber(2.8, 5.2)
			local rifle = rng:NextNumber() < 0.4
			local stick = S.P("FlagStick", Vector3.new(0.08, len, 0.08), CFrame.new(base), rifle and Color3.fromRGB(58, 44, 32) or Color3.fromRGB(110, 92, 66), Enum.Material.Wood)
			local cw, ch = rng:NextNumber(0.8, 1.2), rng:NextNumber(1.0, 1.4)
			local turn = rng:NextNumber(-50, 50)
			local cloth = S.P("FlagCloth", Vector3.new(cw, ch, 0.03), CFrame.new(base), Color3.fromRGB(230, 228, 218):Lerp(Color3.fromRGB(200, 194, 176), rng:NextNumber()), Enum.Material.Fabric)
			local y0, y1 = -len * 0.75, 0
			local ph, t = rng:NextNumber(0, 6), 0
			local sway = rng:NextNumber(10, 22)
			S.every(function(dt)
				if not stick.Parent then return end
				t += dt
				local k = math.min(1, t / 1.1); k = 1 - (1 - k) ^ 3
				-- (it slides out along its own length from the hedge, then is waved side to side)
				local slide = y0 + (y1 - y0) * k
				local ang = math.rad(math.sin(t * 2.6 + ph) * sway * k)
				local cf = CFrame.new(base) * CFrame.Angles(lean, 0, 0) * CFrame.Angles(0, 0, ang) * CFrame.new(0, slide + len / 2, 0)
				stick.CFrame = cf
				local tipCF = CFrame.new((cf * CFrame.new(0, len / 2, 0)).Position)
				local flap = math.sin(t * 7 + ph) * 0.35
				-- (a rag tied at the tip, hanging and flapping, never square to the lens)
				cloth.CFrame = tipCF * CFrame.Angles(0, math.rad(turn) + flap, math.rad(6) * math.sin(t * 5 + ph)) * CFrame.new(cw / 2, -ch / 2 + 0.1, 0)
				-- (whatever of it is still inside the hedge isn't drawn)
				local vis = (cf * CFrame.new(0, len / 2, 0)).Position.Z > O.Z + WOOD_Z + 3.2
				stick.LocalTransparencyModifier = 0; cloth.LocalTransparencyModifier = vis and 0 or 1
			end)
		end)
	end

	-- the light changing over the film
	local function lerpLook(to, toGrade, T0)
		local from = { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, ExposureCompensation = Lighting.ExposureCompensation,
			Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient }
		local cc = S.cc
		local g0 = { Contrast = cc.Contrast, Saturation = cc.Saturation, Tint = cc.TintColor }
		local t = 0
		local stop
		stop = S.every(function(dt)
			t += dt
			local k = math.min(1, t / T0); k = k * k * (3 - 2 * k)
			for key, v in to do
				if typeof(v) == "Color3" then Lighting[key] = from[key]:Lerp(v, k)
				elseif from[key] then Lighting[key] = from[key] + (v - from[key]) * k end
			end
			if toGrade then
				cc.Contrast = g0.Contrast + ((toGrade.Contrast or g0.Contrast) - g0.Contrast) * k
				cc.Saturation = g0.Saturation + ((toGrade.Saturation or g0.Saturation) - g0.Saturation) * k
				cc.TintColor = g0.Tint:Lerp(toGrade.Tint or g0.Tint, k)
			end
			if k >= 1 then stop() end
		end)
	end

	local say = K.voices({
		mount = { "COMMANDER", "Battery in the wood! Mount up - start up!" },
		adv = { "COMMANDER", "Driver, advance. Gunner - H.E., the edge of the wood. Fire!" },
		wet = { "COMMANDER", "Driver, halt. Flame gunner - wet shot." },
		light = { "COMMANDER", "Driver, halt! Flame gunner - burn them out." },
		flags = { "DRIVER", "Sir... white flags. All along the wood." },
	}, {})

	-- sound bed
	local birds = S.sound(SFX.Birds, O + Vector3.new(0, 6, 10), 0.55, 1, true, 200)
	S.sound(SND.Wind, O + Vector3.new(0, 6, 0), 0.22, 0.9, true, 300)

	-- ======================================== THE FILM (about 32 seconds) ========================================
	-- 1. (0-4.5) dawn: the brew steaming, the focus racking back to the Crocodile asleep behind it
	S.fov(44)
	S.focus(4.5, 2.2)
	local c0 = CFrame.lookAt(STOVE + Vector3.new(-3.2, 0.75, 2.4), STOVE + Vector3.new(0.4, 0.55, -1.2))
	local c1 = CFrame.lookAt(STOVE + Vector3.new(-1.6, 0.85, 2.7), STOVE + Vector3.new(1.6, 0.8, -2.2))
	S.camCF = c0
	SCN.spawn(function() S.camMove(c0, c1, 3.6, "linear") end)
	S.unblack(1.0)
	K.card({ "SOUTH OF CRÉPON, NORMANDY", "7 June 1944 - first light" }, 3.2)
	SCN.spawn(function()
		S.wait(1.5)
		local t = 0
		while t < 1.6 do local dt = RunService.RenderStepped:Wait() * S.speed(); t += dt; local k = math.min(1, t / 1.6); S.focus(4.5 + 8.5 * k, 2.2 + 4 * k) end
	end)
	S.wait(3.4)

	-- 2. (4.5-8) the salvo: flashes in the wood, the birds stop, shells walk through the harbour - the brew goes up
	S.fov(56)
	S.focus(30, 40)
	local w0 = CFrame.lookAt(O + Vector3.new(-11, 2.6, 24), O + Vector3.new(3, 1.6, -20))
	S.camCF = w0
	SCN.spawn(function() S.camMove(w0, CFrame.lookAt(O + Vector3.new(-10.3, 2.5, 23.6), O + Vector3.new(4, 1.7, -20)), 4, "linear") end)
	for i, g in GUNS do SCN.delay((i - 1) * 0.3, function() gunFlash(g) end) end
	SCN.delay(0.3, function() crows(14) end)
	S.wait(0.7)
	SCN.spawn(function() local v0 = birds.Volume; for k = 1, 10 do birds.Volume = v0 * (1 - k / 10); S.wait(0.04) end; birds:Stop() end)
	SCN.spawn(shellLand, O + Vector3.new(4, 0, 1), 1.1)
	S.wait(0.35)
	SCN.spawn(shellLand, O + Vector3.new(-20, 0, 3), 1)
	S.wait(0.35)
	-- one right by the brew: the dixie goes flying, the mugs after it - and the lid, last, clangs down on the hull
	SCN.spawn(function()
		shellLand(STOVE + Vector3.new(3, 0, -4.2), 0.85)
		local p, v, sp = dixie.Position, Vector3.new(-5, 11, 4), Vector3.new(7, 3, 5)
		local lp, lv = lid.Position, Vector3.new(-2, 13, 5)
		burner.Rate = 70
		S.smoke(STOVE + Vector3.new(0, 0.7, 0), 20, 0.8, Color3.fromRGB(236, 236, 236), 3, 1.6, Vector3.yAxis, 70)
		steam.Enabled = false
		local t = 0
		local stop
		stop = S.every(function(dt)
			t += dt
			v += Vector3.new(0, -50 * dt, 0); lv += Vector3.new(0, -50 * dt, 0)
			p += v * dt; lp += lv * dt
			if p.Y < O.Y + 0.21 then p = Vector3.new(p.X, O.Y + 0.21, p.Z); v = Vector3.new(v.X * 0.3, -v.Y * 0.2, v.Z * 0.3); sp *= 0.3 end
			if lp.Y < O.Y + 0.02 then lp = Vector3.new(lp.X, O.Y + 0.02, lp.Z); lv = Vector3.zero end
			dixie.CFrame = CFrame.new(p) * CFrame.Angles(sp.X * t, sp.Y * t, sp.Z * t) * A3(0, 0, 90)
			lid.CFrame = CFrame.new(lp) * CFrame.Angles(t * 9 * math.max(0, 1 - t / 1.5), t * 4, 0) * A3(0, 0, 90)
			if t > 3 then stop(); burner.Rate = 34 end
		end)
		for i, m in mugs do
			local mp, mv = m.Position, Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(5, 8), rng:NextNumber(0, 4))
			local ms
			local mt = 0
			ms = S.every(function(dt)
				mt += dt; mv += Vector3.new(0, -50 * dt, 0); mp += mv * dt
				local still = false
				if mp.Y < O.Y + 0.09 then mp = Vector3.new(mp.X, O.Y + 0.09, mp.Z); mv = Vector3.zero; still = true end
				if not still then m.CFrame = CFrame.new(mp) * CFrame.Angles(mt * 6, mt * 3 + i, mt * 5) * A3(0, 0, 90)
				else m.CFrame = CFrame.new(mp) * A3(0, i * 50, 0) end
				if mt > 3 then ms() end
			end)
		end
	end)
	S.wait(0.6)
	say("mount")
	S.wait(1.1)

	-- 3. (8-12) start-up: exhaust coughs black, the sheet collapses, it swings out and the trailer follows round
	local ENG = K.engineId(A)
	local function exhaust(T, k)
		for _, sx in { -1, 1 } do
			local p = (T.Base * CFrame.new(sx * 1.95, T.Lift + 1.95, 3.7)).Position
			S.smoke(p, math.floor(14 * k), 0.9, Color3.fromRGB(46, 44, 42), 5, 2.4, (T.Base.RightVector * sx + Vector3.new(0, 0.6, 0)).Unit, 25)
		end
	end
	S.fov(48)
	local r0 = CFrame.lookAt((A.Base * CFrame.new(5.2, 0.9, 6.4)).Position, (A.Base * CFrame.new(0, 1.4, 1.0)).Position)
	S.camCF = r0
	S.focus(6.5, 4)
	S.sound(ENG, A.Base.Position, 1.1, 0.55, false, 60)
	exhaust(A, 1.4)
	A.Shake = 0.5
	local drvA = K.drive(A, pathA, 0)
	drvA.want = 5.5; drvA.acc = 2.2
	K.engine(A, ENG, drvA, 0.75)
	if B then
		local drvB = K.drive(B, pathB, 0)
		drvB.want = 5; drvB.acc = 2
		K.engine(B, ENG, drvB, 0.5)
		SCN.spawn(function() while drvB.s < 46 do S.wait(0.1) end; drvB.want = 0; drvB.acc = 3 end)
	end
	SCN.spawn(function()
		S.wait(0.4)
		local t = 0
		while t < 0.6 do
			t += RunService.RenderStepped:Wait() * S.speed()
			local k = math.min(1, t / 0.6); k = k * k
			tarp.CFrame = CFrame.new(tarpPivot) * A3(-34 + 32 * k, 0, 0) * CFrame.new(0, 0.03, -2.15)
		end
		S.smoke(tarpPivot + Vector3.new(0, 0.3, -2), 10, 1.2, Color3.fromRGB(150, 146, 130), 2, 2, Vector3.yAxis, 80)
	end)
	SCN.delay(0.7, function() exhaust(A, 0.8) end)
	local camP = r0.Position
	local fst = S.track(function() return camP end, function() return (A.Base * CFrame.new(0, 1.2, 4.6)).Position end)
	S.wait(2.8)
	fst()

	-- 4. (12-15) across the wheat under fire: a round bursts on the front plate - it doesn't even slow
	drvA.s = math.max(drvA.s, 34)
	S.fov(42)
	S.focus(13, 7)
	local side = S.track(function() return (A.Base * CFrame.new(12, 2.2, -5)).Position end, function() return (A.Base * CFrame.new(0, 1.6, -1.5)).Position end)
	gunFlash(GUNS[3])
	S.wait(0.6)
	do
		local hit = (A.Base * CFrame.new(0.9, A.Lift + 1.6, -4.3)).Position
		S.armourHit(hit, -A.Base.LookVector, A.Base.LookVector, true, 1.4)
		S.fire(hit, 16, 1.6, 16, 0.3, (-A.Base.LookVector + Vector3.yAxis).Unit, 60)
		S.smoke(hit, 18, 2.2, Color3.fromRGB(70, 64, 58), 5, 3, (-A.Base.LookVector + Vector3.yAxis).Unit, 50)
		S.sound(SND.Expl2, hit, 0.9, 1.1, false, 200); S.sound(SND.Clang, hit, 1, 0.8, false, 200)
		A.Shake = 0.8
		pcall(K.dent, hit, -A.Base.LookVector, A.Model:FindFirstChild("HullDetail6") or A.Model:FindFirstChild("Hull"), A.Base.LookVector, 1.2)
	end
	S.wait(0.8)
	say("light")
	S.wait(1.0)
	side()

	-- 5. (15-24) FLAME. It halts in the wheat; the projector lights - three shots, three angles
	drvA.s = 50; drvA.v = 0; drvA.want = 0
	A.place(pathA(50))
	local TGT = O + Vector3.new(8, 3.4, WOOD_Z + 1.5)
	if FR then local laid = K.traverse(A, TGT, 3, FR) end
	local ws = (A.Base * CFrame.new(-7.5, 3.2, 12.5)).Position
	local wl = (A.Base * CFrame.new(-0.5, 3.6, -34)).Position
	S.fov(50)
	S.focus(14, 60)
	S.camCF = CFrame.lookAt(ws, wl)
	S.wait(0.5)
	SCN.spawn(jet, A, FR, TGT, 2.2, true)
	lerpLook({ ExposureCompensation = 0.4 }, { Contrast = 0.2, Saturation = -0.1, Tint = Color3.fromRGB(255, 234, 210) }, 1.5)
	SCN.spawn(function() S.camMove(CFrame.lookAt(ws, wl), CFrame.lookAt(ws + A.Base.LookVector * 2.5 + Vector3.new(0, 0.6, 0), wl), 2.4, "out") end)
	S.wait(2.4)
	local fp = (A.Base * CFrame.new(-15, 5.5, -9)).Position
	local bh = CFrame.lookAt(fp, (A.Base * CFrame.new(-2, 3.5, -20)).Position)
	S.camCF = bh
	S.fov(50)
	S.focus(20, 20)
	SCN.spawn(jet, A, FR, TGT + Vector3.new(-9, 0, 0), 1.8, true)
	SCN.spawn(function() S.camMove(bh, CFrame.lookAt(fp + A.Base.LookVector * 2.5, (A.Base * CFrame.new(-2.5, 4, -30)).Position), 2.1, nil) end)
	S.wait(2.1)
	local nearT = O + Vector3.new(40, 2.6, WOOD_Z + 30)
	local n0 = CFrame.lookAt(nearT, O + Vector3.new(14, 5, WOOD_Z + 6))
	S.camCF = n0
	S.fov(50)
	S.focus(30, 30)
	SCN.spawn(function()
		-- (eight in all: these three, four more down the hedge, and one from the other Crocodile)
		jet(A, FR, TGT + Vector3.new(10, 0, 0), 1.4, true)
		for _, dx in { -18, 20, -2, 14 } do S.wait(0.25); jet(A, FR, TGT + Vector3.new(dx, 0, 0), 0.7, true) end
	end)
	if B then
		SCN.spawn(function()
			S.wait(0.6)
			local fb = flameRig(B)
			if fb then K.traverse(B, O + Vector3.new(-30, 3.4, WOOD_Z + 1.5), 3, fb); S.wait(0.3); jet(B, fb, O + Vector3.new(-30, 3.4, WOOD_Z + 1.5), 1.2, true) end
		end)
	end
	SCN.spawn(function() S.camMove(n0, CFrame.lookAt(nearT + Vector3.new(-2, 0.3, 0), O + Vector3.new(10, 5, WOOD_Z + 4)), 2.4, nil) end)
	S.wait(2.4)

	-- 6. (24-29) silence - and the white flags come out of the burning hedge
	nozzleSmoulder(A, FR)
	lerpLook({ ExposureCompensation = 0.6 }, nil, 1.5)
	SCN.spawn(function()
		for k = 1, 40 do for _, e in fireEms do if e.Parent then e.Rate = math.max(8, e.Rate * 0.975) end end; S.wait(0.2) end
	end)
	local d0 = CFrame.lookAt(O + Vector3.new(-34, 3.2, WOOD_Z + 42), O + Vector3.new(-18, 3.4, WOOD_Z))
	local d1 = CFrame.lookAt(O + Vector3.new(-8, 3.4, WOOD_Z + 40), O + Vector3.new(10, 3.4, WOOD_Z))
	S.camCF = d0
	S.fov(38)
	S.focus(44, 30)
	SCN.spawn(function() S.camMove(d0, d1, 4.5, "linear") end)
	S.wait(0.6)
	flag(-16, 0)
	S.wait(0.7)
	for i, x in { -26, -6, 4, 14 } do flag(x, i * 0.25) end
	S.wait(0.8)
	say("flags")
	for _ = 1, 26 do flag(rng:NextNumber(-60, 60), rng:NextNumber(0, 1.6)) end
	S.wait(2.0)

	-- 7. (29-35) the Crocodile in the wheat, the nozzle smouldering, the sun breaking through the smoke
	local tip = A.muzzle(FR)
	local h0 = (A.Base * CFrame.new(-7.6, 3.1, 4.4)).Position
	local h1 = (A.Base * CFrame.new(-7.0, 2.9, 1.6)).Position
	local look0 = (A.Base * CFrame.new(1.2, A.Lift + 0.8, -10)).Position
	local look1 = (A.Base * CFrame.new(1.0, A.Lift + 1.0, -13)).Position
	S.camCF = CFrame.lookAt(h0, look0)
	S.fov(42)
	S.focus((tip - h0).Magnitude, 6)
	SCN.spawn(function() S.camMove(CFrame.lookAt(h0, look0), CFrame.lookAt(h1, look1), 5, "linear") end)
	lerpLook({ ClockTime = 6.4, Brightness = 2.1, ExposureCompensation = 0.35, Ambient = Color3.fromRGB(132, 126, 118), OutdoorAmbient = Color3.fromRGB(170, 164, 152) }, { Contrast = 0.2, Saturation = -0.08, Tint = Color3.fromRGB(255, 240, 222) }, 4)
	if rays then SCN.spawn(function() for k = 1, 40 do rays.Intensity = 0.02 + 0.1 * k / 40; S.wait(0.08) end end) end
	for _, m in mists do m.Rate *= 0.4 end
	SCN.delay(1.5, function() if S.folder.Parent then S.sound(SFX.Birds, O + Vector3.new(0, 6, 30), 0.12, 1, true, 200) end end)
	S.wait(0.8)
	K.card({ "About 150 prisoners.", "Eight shots of flame." }, 3.0)
	S.wait(3.1)
	S.black(0.8)
	K.silence()
	S.wait(0.2)
end

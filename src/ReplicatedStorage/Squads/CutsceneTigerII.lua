local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	CutsceneTigerII — "Through the sight". Normandy, August 1944, at dawn. You are the gunner of a Sherman in a
	hedgerow gap, eye pressed to the M70 telescope. A King Tiger noses out of a forest track across the field, hull
	square on to you, its long 88 laid off to the left. You fire: the shot rings off the front plate and goes
	skyward. The turret starts to come round. The crew yell for the reload; you get one more off - it bounces too.
	The 88 comes onto you... flash.
	Called from LegendaryCutscenes as require(...)(S, ctx) with ctx = { A3, SND, RunService }.
	Foliage uses the real tree/bush models in Squads.CutsceneProps (Oak1-6, Shrub1-7, Fern2-3, Grass2, Plant2).
	Crew voices are Roblox text-to-speech run through an intercom filter (throat-mic crackle), with subtitles.
]]
return function(S, X)
	local A3, SND, RunService = X.A3, X.SND, X.RunService
	local O = S.O
	local rng = Random.new(1944)
	local inside = false        -- (true while the camera is cut inside the turret for a reload)
	-- dawn over the bocage: low warm sun behind you, mist lying in the fields, the woods still in shadow
	S.light({ ClockTime = 6.35, Brightness = 1.7, Ambient = Color3.fromRGB(78, 74, 70), OutdoorAmbient = Color3.fromRGB(132, 124, 112),
		FogColor = Color3.fromRGB(176, 170, 156), FogStart = 160, FogEnd = 1100, ExposureCompensation = -0.1, GeographicLatitude = 49,
		Atmosphere = { Density = 0.2, Color = Color3.fromRGB(206, 192, 170), Decay = Color3.fromRGB(130, 112, 96), Haze = 0.7, Glare = 0.3, Offset = 0.05 } })
	S.grade({ Contrast = 0.2, Saturation = -0.18, Tint = Color3.fromRGB(255, 240, 222) })
	S.P("Ground", Vector3.new(1400, 2, 1400), CFrame.new(O - Vector3.new(0, 1, 0)), Color3.fromRGB(78, 94, 52), Enum.Material.Grass)
	S.groundAt = function() return O.Y end

	-- FOLIAGE HELPERS: real tree and bush models, never balls
	local function prop(name, pos, h, tilt)
		local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		if tilt then cf = cf * CFrame.Angles(math.rad(rng:NextNumber(-tilt, tilt)), 0, math.rad(rng:NextNumber(-tilt, tilt))) end
		return S.prop(name, cf, h)
	end
	local function oak(pos, h) return prop("Oak" .. rng:NextInteger(1, 6), pos, h, 3) end
	local function smallTree(pos, h) return prop("Shrub" .. rng:NextInteger(3, 6), pos, h, 4) end
	local BUSH = { "Shrub1", "Shrub2", "Shrub7" }
	local function bush(pos, h) return prop(BUSH[rng:NextInteger(1, #BUSH)], pos, h, 6) end
	local GROUND = { "Fern2", "Fern3", "Plant2" }
	local function weed(pos, h) return prop(GROUND[rng:NextInteger(1, #GROUND)], pos, h, 8) end
	local function wedge(size, cf, col, mat)
		local w = Instance.new("WedgePart"); w.Size = size; w.CFrame = cf; w.Color = col; w.Material = mat
		w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.Parent = S.folder
		return w
	end
	-- an earth bank (a ridged prism, not a row of blobs) crowned with real hedge growth: the bocage
	local BANK = Color3.fromRGB(88, 76, 56)
	local function bank(a, b, h, w)
		local d = b - a
		local L = d.Magnitude
		local cf0 = CFrame.fromMatrix((a + b) / 2, d.Unit, Vector3.yAxis)
		wedge(Vector3.new(L, h, w / 2), cf0 * CFrame.new(0, h / 2, -w / 4), BANK, Enum.Material.Ground)
		wedge(Vector3.new(L, h, w / 2), cf0 * CFrame.new(0, h / 2, w / 4) * CFrame.Angles(0, math.pi, 0), BANK, Enum.Material.Ground)
		return cf0
	end
	local function hedge(a, b, opts)
		opts = opts or {}
		local d = b - a
		local L = d.Magnitude
		local side = d.Unit:Cross(Vector3.yAxis)
		bank(a, b, 2.4, 7)
		local n = math.floor(L / 3.2)
		local away = opts.away or Vector3.zero
		for i = 0, n do
			local p = a + d * (i / n) + side * rng:NextNumber(-0.9, 0.9)
			if opts.away then
				-- beside a road: lower, trimmed growth on the bank; the trees stand back on the field side
				bush(p + away * 1.0 + Vector3.new(0, 1.3, 0), rng:NextNumber(5.5, 7.5))
				if i % 3 == 0 then smallTree(p + away * 4.5 + Vector3.new(0, 0.6, 0), rng:NextNumber(11, 15)) end
				if rng:NextNumber() < (opts.oaks or 0.1) then oak(p + away * 9 + Vector3.new(0, 0.4, 0), rng:NextNumber(22, 30)) end
				if i % 2 == 1 then weed(p + away * rng:NextNumber(3.4, 4.6), rng:NextNumber(2.2, 3.4)) end
			else
				bush(p + Vector3.new(0, 1.3, 0), rng:NextNumber(6.5, 9.5))
				if i % 2 == 0 then smallTree(p + Vector3.new(0, 1.0, 0), rng:NextNumber(10, 15)) end
				if rng:NextNumber() < (opts.oaks or 0.1) then oak(p + Vector3.new(0, 0.8, 0), rng:NextNumber(20, 28)) end
				if i % 2 == 1 then
					local s = rng:NextNumber() < 0.5 and -1 or 1
					weed(p + side * s * rng:NextNumber(3.2, 4.4), rng:NextNumber(2.2, 3.6))
				end
			end
		end
	end

	-- the field ahead: a meadow with a farm track running from the wood straight toward you
	local TZ = -165            -- the wood's edge (the Tiger comes out of it)
	S.P("Track", Vector3.new(5.5, 0.1, 200), CFrame.new(O + Vector3.new(-2, 0.05, -90)), Color3.fromRGB(104, 88, 66), Enum.Material.Mud)
	for _, sx in { -1, 1 } do
		S.P("Rut", Vector3.new(0.9, 0.12, 200), CFrame.new(O + Vector3.new(-2 + sx * 1.6, 0.07, -90)), Color3.fromRGB(80, 66, 50), Enum.Material.Mud)
	end
	-- the sunken lane behind the field, which the road turns off
	S.P("Lane", Vector3.new(280, 0.1, 8), CFrame.new(O + Vector3.new(-14, 0.05, 10)), Color3.fromRGB(102, 86, 64), Enum.Material.Mud)
	for _, sz in { -1.5, 1.5 } do
		S.P("LaneRut", Vector3.new(280, 0.12, 0.9), CFrame.new(O + Vector3.new(-14, 0.07, 10 + sz)), Color3.fromRGB(80, 66, 50), Enum.Material.Mud)
	end
	-- at the far end the lane swings north past a farmstead
	S.P("LaneN", Vector3.new(8, 0.1, 200), CFrame.new(O + Vector3.new(-150, 0.05, 106)), Color3.fromRGB(102, 86, 64), Enum.Material.Mud)
	for _, sx in { -1.5, 1.5 } do
		S.P("LaneRutN", Vector3.new(0.9, 0.12, 196), CFrame.new(O + Vector3.new(-150 + sx, 0.07, 108)), Color3.fromRGB(80, 66, 50), Enum.Material.Mud)
	end
	-- the meadow isn't a billiard table: darker damp patches, tussocks, a few old shell holes
	for _ = 1, 26 do
		local p = O + Vector3.new(rng:NextNumber(-150, 150), 0.03, rng:NextNumber(-160, -15))
		local s = rng:NextNumber(10, 30)
		local patch = S.P("Patch", Vector3.new(s, 0.06, s * rng:NextNumber(0.5, 1)), CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			Color3.fromRGB(64, 80, 44):Lerp(Color3.fromRGB(96, 104, 58), rng:NextNumber()), Enum.Material.Grass)
		patch.CastShadow = false
	end
	for _ = 1, 160 do
		local x, z = rng:NextNumber(-140, 140), rng:NextNumber(-163, -30)
		if math.abs(x + 2) > 4 then prop(rng:NextNumber() < 0.5 and "Fern2" or "Fern3", O + Vector3.new(x, 0, z), rng:NextNumber(1.0, 1.8), 6) end
	end
	for _, c in { Vector3.new(-26, 0, -122), Vector3.new(18, 0, -88), Vector3.new(-52, 0, -66), Vector3.new(34, 0, -146), Vector3.new(-14, 0, -150) } do
		local p = O + c
		local r = rng:NextNumber(5, 8)
		local rim = S.P("CraterRim", Vector3.new(0.9, r * 2.2, r * 2.2), CFrame.new(p + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(92, 78, 58), Enum.Material.Ground, Enum.PartType.Cylinder)
		rim.CastShadow = false
		local pit = S.P("Crater", Vector3.new(0.9, r * 1.6, r * 1.6), CFrame.new(p + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(58, 48, 38), Enum.Material.Mud, Enum.PartType.Cylinder)
		pit.CastShadow = false
		for k = 1, 5 do
			local a = k * 1.25 + rng:NextNumber(-0.3, 0.3)
			S.P("Clod", Vector3.new(rng:NextNumber(0.6, 1.4), rng:NextNumber(0.4, 0.8), rng:NextNumber(0.6, 1.4)), CFrame.new(p + Vector3.new(math.cos(a) * r * 1.1, 0.3, math.sin(a) * r * 1.1)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), 0), Color3.fromRGB(74, 62, 46), Enum.Material.Ground)
		end
	end

	-- hedgerows boxing the fields
	hedge(O + Vector3.new(-160, 0, -40), O + Vector3.new(-9, 0, -40))
	hedge(O + Vector3.new(5, 0, -40), O + Vector3.new(160, 0, -40))
	hedge(O + Vector3.new(-70, 0, -42), O + Vector3.new(-70, 0, -150), { oaks = 0.16 })
	hedge(O + Vector3.new(80, 0, -42), O + Vector3.new(80, 0, -155), { oaks = 0.16 })
	-- a sunken lane off to the left with a gate gap, and a far field boundary across the back
	hedge(O + Vector3.new(-160, 0, -150), O + Vector3.new(-74, 0, -150), { oaks = 0.2 })
	hedge(O + Vector3.new(84, 0, -158), O + Vector3.new(170, 0, -158), { oaks = 0.2 })
	-- the sunken lane you come along, hedged both sides; the dirt road turns off it through a gap
	local S_, N_ = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1)
	hedge(O + Vector3.new(8, 0, 2.5), O + Vector3.new(120, 0, 2.5), { away = S_ })
	hedge(O + Vector3.new(-146, 0, 2.5), O + Vector3.new(-9, 0, 2.5), { away = S_ })
	hedge(O + Vector3.new(-143, 0, 18), O + Vector3.new(120, 0, 18), { oaks = 0.14, away = N_ })
	hedge(O + Vector3.new(-143, 0, 22), O + Vector3.new(-143, 0, 200), { oaks = 0.14, away = Vector3.new(1, 0, 0) })
	-- the end of the lane closes on the farmstead: a stone house and barn behind the bend, old oaks, a calvary
	do
		hedge(O + Vector3.new(-158, 0, -6), O + Vector3.new(-158, 0, 3), { oaks = 0.0, away = Vector3.new(-1, 0, 0) })
		hedge(O + Vector3.new(-158, 0, 19), O + Vector3.new(-158, 0, 34), { oaks = 0.0, away = Vector3.new(-1, 0, 0) })
		-- the farmyard opens off the end of the lane: a cobbled yard and the farmhouse facing you
		S.P("Yard", Vector3.new(16, 0.12, 15), CFrame.new(O + Vector3.new(-165, 0.06, 11)), Color3.fromRGB(120, 112, 98), Enum.Material.Cobblestone)
		for _, z in { 3.4, 18.6 } do
			S.P("GatePost", Vector3.new(1.2, 4, 1.2), CFrame.new(O + Vector3.new(-158, 2, z)), Color3.fromRGB(150, 142, 128), Enum.Material.Cobblestone)
		end
		S.P("Gate", Vector3.new(0.3, 3, 7), CFrame.new(O + Vector3.new(-160.5, 1.6, 7.5)) * A3(0, 55, 0), Color3.fromRGB(96, 80, 60), Enum.Material.WoodPlanks)
		hedge(O + Vector3.new(-158, 0, 47), O + Vector3.new(-158, 0, 200), { oaks = 0.12, away = Vector3.new(-1, 0, 0) })
		S.house(CFrame.new(O + Vector3.new(-180, 0, 11)) * A3(0, 90, 0), 18, 9, 6, rng, { Wall = Color3.fromRGB(170, 156, 132), Roof = Color3.fromRGB(86, 80, 76), Ruined = false, Smoke = true })
		S.house(CFrame.new(O + Vector3.new(-182, 0, 42)) * A3(0, 90, 0), 24, 10, 5, rng, { Wall = Color3.fromRGB(150, 134, 112), Roof = Color3.fromRGB(104, 70, 52), Ruined = false })
		S.house(CFrame.new(O + Vector3.new(-176, 0, -22)) * A3(0, 90, 0), 14, 7, 4.5, rng, { Wall = Color3.fromRGB(158, 144, 120), Roof = Color3.fromRGB(92, 84, 78), Ruined = true })
		for _ = 1, 6 do oak(O + Vector3.new(rng:NextNumber(-215, -190), 0, rng:NextNumber(-40, 60)), rng:NextNumber(30, 40)) end
		for _ = 1, 4 do smallTree(O + Vector3.new(rng:NextNumber(-170, -162), 0, rng:NextNumber(-30, 30)), rng:NextNumber(9, 12)) end
		-- the calvary at the bend: a stone plinth and a weathered cross
		local c = O + Vector3.new(-152, 0, 0)
		S.P("Plinth", Vector3.new(2.4, 1.6, 2.4), CFrame.new(c + Vector3.new(0, 0.8, 0)), Color3.fromRGB(150, 142, 128), Enum.Material.Cobblestone)
		S.P("Plinth2", Vector3.new(1.6, 1.2, 1.6), CFrame.new(c + Vector3.new(0, 2.2, 0)), Color3.fromRGB(150, 142, 128), Enum.Material.Limestone)
		S.P("Cross", Vector3.new(0.45, 6, 0.45), CFrame.new(c + Vector3.new(0, 5.8, 0)), Color3.fromRGB(70, 62, 54), Enum.Material.Wood)
		S.P("CrossArm", Vector3.new(0.45, 0.45, 2.8), CFrame.new(c + Vector3.new(0, 7.4, 0)), Color3.fromRGB(70, 62, 54), Enum.Material.Wood)
		-- a farm gate and a broken-down fence across the yard entrance
		for k = 0, 3 do
			S.P("Rail", Vector3.new(0.3, 0.3, 7), CFrame.new(O + Vector3.new(-157, 1 + k * 0.8, 40)) * A3(0, 0, k == 2 and 8 or 0), Color3.fromRGB(96, 82, 64), Enum.Material.Wood)
		end
	end

	-- the wood across the field: oaks, a few dark firs, an understory of hazel and fern; the track runs into it
	for _ = 1, 150 do
		local x = rng:NextNumber(-230, 230)
		local z = TZ - rng:NextNumber(5, 95)
		if math.abs(x + 2) > 7 or z < TZ - 70 then
			local r = rng:NextNumber()
			local p = O + Vector3.new(x, 0, z)
			if r < 0.62 then oak(p, rng:NextNumber(24, 36))
			elseif r < 0.8 then S.pine(p, rng:NextNumber(22, 32), rng, false)
			else smallTree(p, rng:NextNumber(12, 18)) end
		end
	end
	-- the wood's edge: a thick skirt of bushes, saplings and bracken - the Tiger shoulders out of it
	for _ = 1, 110 do
		local x = rng:NextNumber(-210, 210)
		if math.abs(x + 2) > 6.5 then
			local p = O + Vector3.new(x, 0, TZ - rng:NextNumber(-1.5, 7))
			local r = rng:NextNumber()
			if r < 0.5 then bush(p, rng:NextNumber(6, 10))
			elseif r < 0.75 then smallTree(p, rng:NextNumber(11, 17))
			else weed(p + Vector3.new(0, 0, 3), rng:NextNumber(2.6, 4)) end
		end
	end
	-- branches overhang the mouth of the track
	for _, sx in { -1, 1 } do
		oak(O + Vector3.new(-2 + sx * rng:NextNumber(8, 10), 0, TZ - rng:NextNumber(2, 6)), rng:NextNumber(28, 34))
	end
	-- an orchard to the right (cider apples), a Norman farm on the left, a church tower beyond the wood
	for row = 0, 3 do for col = 0, 4 do
		smallTree(O + Vector3.new(96 + col * 11 + rng:NextNumber(-1.5, 1.5), 0, -70 - row * 12 + rng:NextNumber(-1.5, 1.5)), rng:NextNumber(8.5, 11))
	end end
	S.house(CFrame.new(O + Vector3.new(-110, 0, -100)) * A3(0, 80, 0), 16, 9, 5.5, rng, { Wall = Color3.fromRGB(176, 160, 136), Roof = Color3.fromRGB(90, 84, 80), Ruined = false, Smoke = true })
	S.house(CFrame.new(O + Vector3.new(-128, 0, -122)) * A3(0, 10, 0), 20, 8, 4.6, rng, { Wall = Color3.fromRGB(160, 144, 120), Roof = Color3.fromRGB(96, 88, 80), Ruined = true })
	S.house(CFrame.new(O + Vector3.new(-96, 0, -128)) * A3(0, -15, 0), 10, 6, 4, rng, { Wall = Color3.fromRGB(150, 136, 114), Roof = Color3.fromRGB(110, 70, 52), Ruined = false })
	for _ = 1, 10 do bush(O + Vector3.new(rng:NextNumber(-140, -88), 0, rng:NextNumber(-138, -88)), rng:NextNumber(6, 9)) end
	for _ = 1, 4 do oak(O + Vector3.new(rng:NextNumber(-150, -90), 0, rng:NextNumber(-145, -90)), rng:NextNumber(24, 32)) end
	-- a cart abandoned by the farm gate, and a stone wall along the yard
	do
		local c = CFrame.new(O + Vector3.new(-84, 0, -96)) * A3(0, 35, 0)
		S.P("CartBed", Vector3.new(4, 0.4, 7), c * CFrame.new(0, 1.6, 0) * A3(-8, 0, 0), Color3.fromRGB(96, 74, 52), Enum.Material.Wood)
		for _, sx in { -1, 1 } do
			S.P("CartSide", Vector3.new(0.2, 1, 7), c * CFrame.new(sx * 1.9, 2.2, 0) * A3(-8, 0, 0), Color3.fromRGB(88, 68, 48), Enum.Material.Wood)
			S.P("Wheel", Vector3.new(0.3, 3.2, 3.2), c * CFrame.new(sx * 2.25, 1.6, 0.6), Color3.fromRGB(70, 54, 40), Enum.Material.Wood, Enum.PartType.Cylinder)
		end
		S.P("Shaft", Vector3.new(0.25, 0.25, 6), c * CFrame.new(0, 0.6, -5.8) * A3(10, 0, 0), Color3.fromRGB(80, 62, 44), Enum.Material.Wood)
		for k = 0, 9 do
			S.P("Wall", Vector3.new(4.2, rng:NextNumber(2.2, 2.8), 1.4), CFrame.new(O + Vector3.new(-136 + k * 4.1, 1.2, -86)) * A3(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), 0), Color3.fromRGB(150, 140, 122):Lerp(Color3.fromRGB(120, 112, 98), rng:NextNumber()), Enum.Material.Cobblestone)
		end
	end
	do
		local base = CFrame.new(O + Vector3.new(60, 0, -330))
		S.P("Tower", Vector3.new(7, 26, 7), base * CFrame.new(0, 13, 0), Color3.fromRGB(176, 166, 146), Enum.Material.Limestone)
		S.cone("Spire", 7.5, 16, base * CFrame.new(0, 34, 0), Color3.fromRGB(70, 68, 66), Enum.Material.Slate)
		S.P("Nave", Vector3.new(10, 12, 24), base * CFrame.new(0, 6, 15), Color3.fromRGB(168, 158, 140), Enum.Material.Limestone)
		S.P("NaveRoof", Vector3.new(11, 1, 25), base * CFrame.new(0, 13.5, 15), Color3.fromRGB(80, 78, 76), Enum.Material.Slate)
	end
	-- the far ridge: a line of poplars and hedged fields fading into the haze
	for k = 0, 30 do
		local x = -300 + k * 20 + rng:NextNumber(-4, 4)
		local p = O + Vector3.new(x, 0, -380 - rng:NextNumber(0, 30))
		if rng:NextNumber() < 0.5 then prop("Oak3", p, rng:NextNumber(34, 44), 2) else oak(p, rng:NextNumber(30, 40)) end
	end
	S.P("Ridge", Vector3.new(900, 40, 260), CFrame.new(O + Vector3.new(0, -12, -560)) * A3(-4, 0, 0), Color3.fromRGB(84, 96, 60), Enum.Material.Grass)

	-- mist lying low over the meadow, wrecks from the night's fighting still burning
	for _, p in { Vector3.new(-48, 1, -90), Vector3.new(40, 1, -110), Vector3.new(-60, 1, -60), Vector3.new(60, 1, -130), Vector3.new(-100, 1, -130) } do
		local e = S.smoke(O + p, 0, 12, Color3.fromRGB(214, 206, 192), 1.2, 12, Vector3.new(1, 0.08, 0), 30); e.Rate = 0.8; e.Enabled = true
	end
	local function wreck(id, p, look, yaw, burn)
		local W = S.tank(id, CFrame.lookAt(p, p + look))
		if not W then return end
		for _, part in W.Model:GetDescendants() do if part:IsA("BasePart") then part.Color = part.Color:Lerp(Color3.fromRGB(26, 24, 22), 0.75) end end
		if W.Turret then W.Turret.Yaw = yaw; W.Turret.Pitch = -0.1; W.place() end
		local sm = S.smoke(p + Vector3.new(0, 3, 0), 0, 5, Color3.fromRGB(30, 28, 26), 6, 14, Vector3.new(0.4, 1, 0), 10); sm.Rate = burn and 4 or 1.5; sm.Enabled = true
		if burn then local f = S.fire(p + Vector3.new(0, 2, 0), 0, 1.6, 4, 0.8, Vector3.yAxis, 25); f.Rate = 10; f.Enabled = true end
	end
	wreck("PzIVH", O + Vector3.new(46, 0, -120), Vector3.new(0.6, 0, 1), -0.7, true)
	-- one of ours, caught crossing the field last night: Easy Two
	wreck("M4S", O + Vector3.new(-38, 0, -104), Vector3.new(-0.3, 0, -1), 0.5, true)

	-- THE KING TIGER, in the mouth of the track: hull square on to you, the 88 laid off to your left
	local tzStart, tzStop = TZ - 14, TZ + 12
	local tz = tzStart
	local function pose(z) local p = O + Vector3.new(-2, 0, z); return CFrame.lookAt(p, p + Vector3.new(0, 0, 1)) end
	local T = S.tank("TigerII", pose(tz))
	if not T then return end
	local leftPt = O + Vector3.new(-160, 2, tzStop + 10)
	if T.Turret then T.Turret.Yaw = T.aimYaw(T.Turret, leftPt); T.place() end
	local armour = {}
	for _, p in T.Model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "Track" then p.CanQuery = true; table.insert(armour, p) end
	end
	local hitRP = RaycastParams.new(); hitRP.FilterType = Enum.RaycastFilterType.Include; hitRP.FilterDescendantsInstances = armour

	-- YOUR SHERMAN: rolling west along the lane, a right turn onto the dirt road... and there he is
	local L1, RT = 30, 6
	local LA = math.pi / 2 * RT
	local function hullAt(s)
		local pos, head
		if s <= L1 then pos = Vector3.new(36 - s, 0, 10); head = Vector3.new(-1, 0, 0)
		elseif s <= L1 + LA then
			local ph = (s - L1) / RT
			pos = Vector3.new(6 - RT * math.sin(ph), 0, 4 + RT * math.cos(ph)); head = Vector3.new(-math.cos(ph), 0, -math.sin(ph))
		else pos = Vector3.new(0, 0, 4 - (s - L1 - LA)); head = Vector3.new(0, 0, -1) end
		return CFrame.lookAt(O + pos, O + pos + head)
	end
	-- (starts 9 studs down the lane: a second and a half less of hedge before the turn - the 30 s cap)
	local ds, dv, braking, driving, tigerGo, bobT = 9, 5, false, true, false, 0
	local H = hullAt(0)
	-- the gunner's eye: the sight sits in the turret front, a little right of the gun (turret locked forward)
	local eye = (H * CFrame.new(0.45, 2.75, 0)).Position
	local muzzle = (H * CFrame.new(-0.15, 2.45, -4.2)).Position
	local aim = eye + H.LookVector * 150
	local aimTarget = function() return aim end
	local follow = 3.0
	local kick, kickV = 0, 0                            -- recoil: the sight jumps and settles
	local tigerAim, tigerRate, tigerV, holdPitch = nil, 0.17, 0, true
	local moving = true
	S.every(function(dt)
		-- your tank: lane, turn, road; the emergency stop
		if driving then
			if braking then dv = math.max(0, dv - 11 * dt)
			else
				local want = (ds > L1 - 7 and ds < L1 + LA) and 3.2 or (ds >= L1 + LA and 4.2 or 6)
				dv += math.clamp(want - dv, -3 * dt, 2.5 * dt)
			end
			ds += dv * dt
			if ds > L1 - 4 then tigerGo = true end
			H = hullAt(ds)
			bobT += dv * dt
			eye = (H * CFrame.new(0.45, 2.75, 0)).Position
			muzzle = (H * CFrame.new(-0.15, 2.45, -4.2)).Position
			aim = eye + H.LookVector * 150 + Vector3.new(0, 0.4, 0)
			if braking and dv <= 0 then driving = false end
		end
		-- the Tiger: creeps out of the wood, then stops
		if moving and tigerGo then
			tz = math.min(tz + 3.0 * dt, tzStop)
			if tz >= tzStop then moving = false end
		end
		if T.Shake > 0 then T.Shake = math.max(0, T.Shake - dt * 3) end
		if tigerAim and T.Turret then
			local want = T.aimYaw(T.Turret, tigerAim)
			local d = (want - T.Turret.Yaw + math.pi) % (2 * math.pi) - math.pi
			local vt = math.clamp(d * 1.1, -tigerRate, tigerRate)
			tigerV += (vt - tigerV) * math.min(1, dt * 1.8)
			T.Turret.Yaw += tigerV * dt
			if not holdPitch then
				local wp = math.clamp(T.aimPitch(T.Turret, tigerAim), math.rad(-8), math.rad(12))
				T.Turret.Pitch += math.clamp(wp - T.Turret.Pitch, -0.1 * dt, 0.1 * dt)
			end
		end
		T.place(pose(tz))
		-- the sight: hand-wheel traverse eases onto the mark; recoil kicks it up and it settles
		if not driving then
			local want = aimTarget()
			aim = aim:Lerp(want, 1 - math.exp(-dt * follow))
		end
		kickV += (-kick * 90 - kickV * 14) * dt
		kick += kickV * dt
		-- riding on the suspension: a slow pitch and roll over the ruts, the engine's buzz through the turret
		local a = math.min(1, dv / 4)
		local bob = CFrame.Angles(math.rad(math.sin(bobT * 1.9) * 0.28 * a + math.sin(os.clock() * 29) * 0.04 * a), 0, math.rad(math.sin(bobT * 1.2 + 1) * 0.3 * a))
		if not inside then S.camCF = CFrame.lookAt(eye, aim) * CFrame.Angles(math.rad(kick), 0, 0) * bob end
	end)

	-- THE SIGHT: a round field of view in black, the M70's reticle etched on the glass
	local gui, subtitle
	do
		local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
		gui = Instance.new("ScreenGui"); gui.Name = "GunSight"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 39
		gui.Parent = pg
		table.insert(S.extras, gui)
		local vp = S.cam.ViewportSize
		local R = math.min(vp.X, vp.Y) * 0.46
		local circle = Instance.new("Frame"); circle.AnchorPoint = Vector2.new(0.5, 0.5); circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromOffset(R * 2, R * 2); circle.BackgroundTransparency = 1; circle.Parent = gui
		Instance.new("UICorner", circle).CornerRadius = UDim.new(0.5, 0)
		local st = Instance.new("UIStroke"); st.Thickness = math.max(vp.X, vp.Y) * 1.2; st.Color = Color3.new(0, 0, 0); st.Parent = circle
		-- the soft dark rim of the eyepiece and a faint tint on the glass
		for i = 1, 6 do
			local ring = Instance.new("Frame"); ring.AnchorPoint = Vector2.new(0.5, 0.5); ring.Position = UDim2.fromScale(0.5, 0.5)
			local rr = R - i * R * 0.018
			ring.Size = UDim2.fromOffset(rr * 2, rr * 2); ring.BackgroundTransparency = 1; ring.Parent = gui
			Instance.new("UICorner", ring).CornerRadius = UDim.new(0.5, 0)
			local s2 = Instance.new("UIStroke"); s2.Thickness = R * 0.02; s2.Color = Color3.new(0, 0, 0); s2.Transparency = 0.25 + i * 0.12; s2.Parent = ring
		end
		local tint = Instance.new("Frame"); tint.AnchorPoint = Vector2.new(0.5, 0.5); tint.Position = UDim2.fromScale(0.5, 0.5)
		tint.Size = UDim2.fromOffset(R * 2, R * 2); tint.BackgroundColor3 = Color3.fromRGB(120, 150, 130); tint.BackgroundTransparency = 0.93; tint.BorderSizePixel = 0; tint.Parent = gui
		Instance.new("UICorner", tint).CornerRadius = UDim.new(0.5, 0)
		local ink = Color3.fromRGB(14, 14, 12)
		local function line(x, y, w, h)
			local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0; f.BackgroundColor3 = ink
			f.Position = UDim2.new(0.5, x, 0.5, y); f.Size = UDim2.fromOffset(math.max(1, w), math.max(1, h)); f.Parent = gui
		end
		local u = R / 10
		-- the horizontal mil scale (deflection) with its ticks, broken at the centre
		line(-R * 0.55, 0, R * 0.8, 2); line(R * 0.55, 0, R * 0.8, 2)
		for k = 1, 4 do
			for _, sx in { -1, 1 } do line(sx * (u * 0.6 + k * u * 1.6), -u * 0.25, 2, u * (k % 2 == 0 and 0.7 or 0.45)) end
		end
		-- the vertical range scale below the centre, with its range bars
		line(0, u * 4.4, 2, u * 8)
		for k = 1, 6 do line(0, u * 0.6 + k * u * 1.1, u * (k % 2 == 0 and 1.6 or 0.9), 2) end
		-- the aiming mark: a small inverted V over a dot
		line(-u * 0.22, -u * 0.35, 2, u * 0.6); line(u * 0.22, -u * 0.35, 2, u * 0.6)
		line(0, 0, 3, 3)
		-- subtitles for the crew's chatter, down in the black below the eyepiece
		subtitle = Instance.new("TextLabel"); subtitle.Name = "Subtitle"; subtitle.BackgroundTransparency = 1
		subtitle.AnchorPoint = Vector2.new(0.5, 1); subtitle.Position = UDim2.new(0.5, 0, 1, -18); subtitle.Size = UDim2.new(0.9, 0, 0, 40)
		subtitle.Font = Enum.Font.SpecialElite; subtitle.TextSize = math.clamp(math.floor(vp.Y / 30), 18, 34); subtitle.RichText = true
		subtitle.TextColor3 = Color3.fromRGB(232, 226, 210); subtitle.TextStrokeTransparency = 0.6; subtitle.Text = ""; subtitle.TextTransparency = 1
		-- (the subtitles get a screen of their own above everything - the preview's own letterbox bars included)
		local fg = S.ctx.Fade and S.ctx.Fade:FindFirstAncestorOfClass("ScreenGui")
		local sg = Instance.new("ScreenGui"); sg.Name = "GunSightSubs"; sg.IgnoreGuiInset = true; sg.ResetOnSpawn = false
		sg.DisplayOrder = math.max(60, (fg and fg.DisplayOrder or 0) + 5); sg.Parent = pg
		table.insert(S.extras, sg)
		subtitle.Parent = sg
	end
	S.fov(8)
	S.focus(150, 120)

	-- THE CREW on the intercom: commander, loader, and you (the gunner). Text-to-speech through a throat-mic
	-- filter (band-limited, a little crackle), loaded up front so each line is ready when it's needed.
	local LINES = {
		turn   = { "COMMANDER", "Driver, right turn ahead. Take the dirt road." },
		stop   = { "COMMANDER", "Tank! Driver, stop! Stop!" },
		tank   = { "COMMANDER", "Gunner! Tank! Twelve o'clock! A P!" },
		up1    = { "LOADER", "A-P loaded! Up!" },
		ident  = { "GUNNER", "Identified!" },
		fire   = { "COMMANDER", "Fire!" },
		otw    = { "GUNNER", "On the way!" },
		bounce = { "COMMANDER", "It bounced! Reload! Reload!" },
		up2    = { "LOADER", "Up!" },
		turret = { "COMMANDER", "He's turning on us! Fire! Fire!" },
		otw2   = { "GUNNER", "On the way!" },
		back   = { "COMMANDER", "Reload! Driver, back up! Back up!" },
		come   = { "LOADER", "Come on, come on..." },
		up3    = { "LOADER", "Up!" },
		loading = { "LOADER", "Loading! Loading!" },
	}
	local VOICE = {
		COMMANDER = { Id = "1", Speed = 1.12, Pitch = -1 },
		LOADER    = { Id = "7", Speed = 1.22, Pitch = 1 },
		GUNNER    = { Id = "5", Speed = 1.15, Pitch = 0 },
	}
	local tts, bus = {}, nil
	-- (no synthesised voices: the crew speak in subtitles only)
	if false then pcall(function()
		local dev = Instance.new("AudioDeviceOutput"); dev.Parent = S.folder
		local hp = Instance.new("AudioFilter"); hp.FilterType = Enum.AudioFilterType.Highpass12dB; hp.Frequency = 300; hp.Parent = dev
		local lp = Instance.new("AudioFilter"); lp.FilterType = Enum.AudioFilterType.Lowpass12dB; lp.Frequency = 3600; lp.Parent = dev
		local ds = Instance.new("AudioDistortion"); ds.Level = 0.3; ds.Parent = dev
		local fd = Instance.new("AudioFader"); fd.Volume = 1.6 * S.vol; fd.Parent = dev
		local function wire(a, b) local w = Instance.new("Wire"); w.SourceInstance = a; w.TargetInstance = b; w.Parent = b end
		wire(hp, lp); wire(lp, ds); wire(ds, fd); wire(fd, dev)
		bus = hp
		for key, L in LINES do
			local v = VOICE[L[1]]
			local t = Instance.new("AudioTextToSpeech")
			t.Text = L[2]; t.VoiceId = v.Id; t.Speed = v.Speed; t.Pitch = v.Pitch; t.Volume = 1
			t.Parent = S.folder
			wire(t, hp)
			tts[key] = t
			SCN.spawn(function() pcall(function() t:LoadAsync() end) end)
		end
	end) end
	local subGen = 0
	local function say(key)
		local L = LINES[key]
		local t = tts[key]
		local len = #L[2] * 0.06 + 0.6
		if t then
			if not t.IsLoaded then local w0 = os.clock(); while not t.IsLoaded and os.clock() - w0 < 0.25 do task.wait() end end
			if t.IsLoaded then pcall(function() t:Play() end); if t.TimeLength > 0 then len = t.TimeLength end end
		end
		if subtitle then
			subGen += 1
			local g = subGen
			subtitle.Text = string.format('<font color="#B9A97A">%s:</font>  %s', L[1], L[2])
			subtitle.TextTransparency = 0
			SCN.delay(len + 0.6, function() if subGen == g and subtitle.Parent then subtitle.TextTransparency = 1 end end)
		end
		return len
	end

	local function boom75(mp, dir)
		S.gunBlast(mp, dir, 0.7, { Cal = 75, Smoke = 0.18, Dust = Color3.fromRGB(150, 132, 100) })
		S.sound(SND.G75, eye, 0.9, 0.97 + rng:NextNumber(-0.03, 0.03), false, 80)
		S.sound(SND.HeavyHit, eye, 0.35, 1.4, false, 60)
		kickV = 260
	end
	local function shot(aimLocal)
		local tgt = (T.Base * CFrame.new(aimLocal)).Position
		local dir = (tgt - muzzle).Unit
		boom75(muzzle, dir)
		SCN.spawn(function()
			S.wait(0.05)
			local h = workspace:Raycast(muzzle, dir * 400, hitRP)
			local hitP = h and h.Position or tgt
			S.tracer(muzzle, hitP, Color3.fromRGB(255, 80, 60), 520, 0.22)
			if not h then return end
			local n, inc = h.Normal, dir
			S.armourHit(hitP, n, inc, true)
			S.scar(hitP, n, h.Instance)
			T.Shake = math.max(T.Shake, 0.35)
			S.sound("rbxassetid://127274763896736", hitP, 1.0, 0.9, false, 600)
			S.sound(SND.Ric[rng:NextInteger(1, #SND.Ric)], hitP, 0.9, 1, false, 600)
			S.sound(SND.Clang, hitP, 0.7, 0.8, false, 600)
			local out = (inc - 2 * inc:Dot(n) * n + Vector3.new(rng:NextNumber(-0.25, 0.25), 0.55, 0)).Unit
			S.tracer(hitP, hitP + out * 160, Color3.fromRGB(255, 120, 90), 420, 0.14)
		end)
	end
	-- INSIDE THE TURRET: the 75's breech, the recoil guard, the ready rack, the loader. Built away from the field
	-- (an enclosed set) and cut to for each reload: the gun slams back, the hot case spins out and clangs on the
	-- floor, the loader heaves the next round off the rack and rams it home, the breech block snaps shut.
	local K = require(script.Parent.CutsceneKit)(S, X, 75)
	local IO = O + Vector3.new(3000, 0, 0)
	local IC = CFrame.new(IO)
	local OLIVE, WHITE, STEEL, BRASS = Color3.fromRGB(70, 74, 54), Color3.fromRGB(168, 164, 148), Color3.fromRGB(92, 94, 90), Color3.fromRGB(196, 150, 72)
	local function ip(name, size, rel, col, mat, shape) return S.P(name, size, IC * rel, col, mat or Enum.Material.Metal, shape) end
	ip("Floor", Vector3.new(10, 0.2, 10), CFrame.new(0, -0.1, 0), Color3.fromRGB(52, 54, 44), Enum.Material.DiamondPlate)
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		local c = CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -4.2)
		ip("Wall", Vector3.new(1.75, 2.2, 0.2), c * CFrame.new(0, 2.7, 0), WHITE, Enum.Material.Plastic)
		ip("WallLow", Vector3.new(1.75, 1.6, 0.2), c * CFrame.new(0, 0.8, 0), OLIVE)
		if k % 2 == 0 then ip("Rib", Vector3.new(0.12, 3.8, 0.3), c * CFrame.new(0.7, 1.9, 0.1), Color3.fromRGB(170, 166, 150)) end
	end
	ip("Roof", Vector3.new(0.3, 9, 9), CFrame.new(0, 3.95, 0) * CFrame.Angles(0, 0, math.rad(90)), WHITE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	ip("HatchRing", Vector3.new(0.35, 1.5, 1.5), CFrame.new(1.4, 3.9, 0.9) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 30, 28), nil, Enum.PartType.Cylinder)
	local beam = ip("LightShaft", Vector3.new(1.1, 4, 1.1), CFrame.new(1.4, 2, 0.9), Color3.fromRGB(255, 236, 200), Enum.Material.Neon)
	beam.Transparency = 0.93; beam.CastShadow = false
	local lamp = ip("Lamp", Vector3.new(0.3, 0.2, 0.3), CFrame.new(-0.4, 3.75, 0.8), Color3.fromRGB(255, 220, 160), Enum.Material.Neon)
	local pl = Instance.new("PointLight"); pl.Range = 11; pl.Brightness = 2.6; pl.Color = Color3.fromRGB(255, 214, 160); pl.Shadows = true; pl.Parent = lamp
	local sun = Instance.new("SpotLight"); sun.Range = 8; sun.Brightness = 2.2; sun.Angle = 50; sun.Face = Enum.NormalId.Bottom; sun.Color = Color3.fromRGB(255, 240, 210); sun.Parent = ip("HatchSun", Vector3.one * 0.2, CFrame.new(1.4, 3.8, 0.9), WHITE)
	-- the gun: mantlet and cradle forward, the breech ring, the sliding block, the recoil guard behind
	ip("Cradle", Vector3.new(1.6, 1.6, 1.4), CFrame.new(0, 1.9, -2.6), OLIVE)
	ip("Recuperator", Vector3.new(0.35, 0.35, 2.2), CFrame.new(0.55, 2.45, -1.7) * CFrame.Angles(0, math.rad(90), 0), STEEL, nil, Enum.PartType.Cylinder)
	local GUN = {}
	local function gp(name, size, rel, col, mat, shape) local p = ip(name, size, rel, col, mat, shape); table.insert(GUN, { p = p, rel = rel }); return p end
	gp("Barrel", Vector3.new(2.2, 0.42, 0.42), CFrame.new(0, 1.9, -1.9) * CFrame.Angles(0, math.rad(90), 0), STEEL, nil, Enum.PartType.Cylinder)
	local ring = gp("BreechRing", Vector3.new(1.0, 1.0, 0.75), CFrame.new(0, 1.9, -0.6), STEEL); ring.Reflectance = 0.08
	gp("Bore", Vector3.new(0.05, 0.34, 0.34), CFrame.new(0, 1.9, -0.21) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(10, 10, 10), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	gp("Lever", Vector3.new(0.12, 0.7, 0.12), CFrame.new(0.58, 1.75, -0.35) * CFrame.Angles(math.rad(30), 0, 0), Color3.fromRGB(40, 40, 38))
	-- the breech in detail: a bevelled ring with its bolts, the chamber's lip, the firing mechanism housing, the
	-- extractor lugs, the elevation arc on top; machined faces catch the light
	do
		local R0 = CFrame.new(0, 1.9, -0.6)
		local edge = Color3.fromRGB(120, 122, 118)
		for _, e in { { 0.5, 0.5 }, { -0.5, 0.5 }, { 0.5, -0.5 }, { -0.5, -0.5 } } do
			gp("Bevel", Vector3.new(0.16, 0.16, 0.78), R0 * CFrame.new(e[1] * 0.98, e[2] * 0.98, 0) * CFrame.Angles(0, 0, math.rad(45)), edge)
		end
		gp("RingFace", Vector3.new(0.9, 0.9, 0.04), R0 * CFrame.new(0, 0, 0.39), Color3.fromRGB(104, 106, 102))
		for _, e in { { -0.36, 0.36 }, { 0.36, 0.36 }, { -0.36, -0.36 }, { 0.36, -0.36 } } do
			gp("RingBolt", Vector3.new(0.05, 0.09, 0.09), R0 * CFrame.new(e[1], e[2], 0.42) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(60, 60, 58), nil, Enum.PartType.Cylinder)
		end
		gp("ChamberLip", Vector3.new(0.05, 0.44, 0.44), R0 * CFrame.new(0, 0, 0.41) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(150, 152, 146), nil, Enum.PartType.Cylinder)
		gp("FiringHousing", Vector3.new(0.22, 0.3, 0.4), R0 * CFrame.new(-0.6, -0.2, 0.05), Color3.fromRGB(70, 72, 68))
		gp("Extractor", Vector3.new(0.1, 0.18, 0.12), R0 * CFrame.new(0.32, -0.42, 0.42), Color3.fromRGB(150, 152, 146))
		gp("Extractor", Vector3.new(0.1, 0.18, 0.12), R0 * CFrame.new(-0.32, -0.42, 0.42), Color3.fromRGB(150, 152, 146))
		gp("ElevationArc", Vector3.new(0.08, 0.5, 0.9), R0 * CFrame.new(-0.62, 0.35, -0.6), Color3.fromRGB(70, 72, 68))
		for k2 = 0, 8 do gp("ArcTooth", Vector3.new(0.1, 0.04, 0.05), R0 * CFrame.new(-0.62, 0.62, -1.0 + k2 * 0.1), Color3.fromRGB(110, 110, 104)) end
		gp("Stencil", Vector3.new(0.4, 0.08, 0.01), R0 * CFrame.new(0.18, 0.47, 0.39), Color3.fromRGB(220, 210, 170))
	end
	-- the deflector guard on the loader's side: a steel plate and a canvas case-bag slung under it
	ip("DeflectorPlate", Vector3.new(0.06, 0.62, 2.0), CFrame.new(0.66, 1.55, 0.95), Color3.fromRGB(84, 88, 70))
	ip("CaseBagCanvas", Vector3.new(1.1, 0.5, 1.4), CFrame.new(0.05, 1.05, 1.25), Color3.fromRGB(120, 112, 84), Enum.Material.Fabric)
	local block = ip("BreechBlock", Vector3.new(0.86, 0.5, 0.2), CFrame.new(0, 1.9, -0.13), Color3.fromRGB(82, 84, 80))
	for _, sx in { -1, 1 } do ip("Guard", Vector3.new(0.1, 0.1, 2.2), CFrame.new(sx * 0.6, 1.5, 0.9), Color3.fromRGB(40, 42, 40)) end
	ip("GuardBar", Vector3.new(1.3, 0.1, 0.1), CFrame.new(0, 1.5, 2.0), Color3.fromRGB(40, 42, 40))
	-- seats, the turret ring, the gunner's sight and traverse wheel
	ip("Ring", Vector3.new(0.3, 8.2, 8.2), CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(46, 48, 40), nil, Enum.PartType.Cylinder).Transparency = 0
	
	ip("Periscope", Vector3.new(0.3, 0.6, 0.4), CFrame.new(-1.0, 2.9, -1.1), Color3.fromRGB(40, 42, 38))
	ip("TraverseWheel", Vector3.new(0.08, 0.6, 0.6), CFrame.new(-1.0, 1.9, -0.9) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(36, 36, 34), nil, Enum.PartType.Cylinder)
	-- a round: brass case, olive shell, its ogive nose (axis along -Z)
	local function round(cf)
		local mdl = S.prop("Shell75", CFrame.new(), 1.38)
		local rel = CFrame.new(0, 0, 0.69) * CFrame.Angles(math.rad(-90), 0, 0)
		local r = {
			at = function(c) if mdl then mdl:PivotTo(c * rel) end end,
			hide = function() if mdl then mdl:Destroy(); mdl = nil end end,
		}
		r.at(cf)
		return r
	end
	-- the ready rack on the right wall: rounds standing nose-up in their clips
	local RACK = {}
	for k = 0, 5 do
		local rc = IC * CFrame.new(3.2, 0.95, -2.3 + k * 0.42) * CFrame.Angles(math.rad(-90), 0, 0)
		table.insert(RACK, { r = round(rc), cf = rc })
	end
	ip("RackFrame", Vector3.new(0.5, 0.15, 2.8), CFrame.new(3.2, 1.2, -1.25), OLIVE)
	ip("RackFrame", Vector3.new(0.5, 0.15, 2.8), CFrame.new(3.2, 0.35, -1.25), OLIVE)
	-- spent cases from the morning rolling about the floor
	for _ = 1, 5 do
		S.P("Spent", Vector3.new(0.9, 0.26, 0.26), IC * CFrame.new(rng:NextNumber(-1.8, 1.8), 0.13, rng:NextNumber(0.6, 2.6)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), BRASS:Lerp(Color3.fromRGB(90, 70, 40), 0.3), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	-- ===== the fittings of a working turret =====
	local BLACK, DARK, RED, RUBBER = Color3.fromRGB(26, 26, 24), Color3.fromRGB(44, 46, 40), Color3.fromRGB(150, 32, 26), Color3.fromRGB(30, 28, 26)
	local Y90, Z90 = CFrame.Angles(0, math.rad(90), 0), CFrame.Angles(0, 0, math.rad(90))
	local function cyl(name, len, dia, rel, col, mat) return ip(name, Vector3.new(len, dia, dia), rel, col, mat, Enum.PartType.Cylinder) end
	local function bolts(rel, w, h, n)
		for i = 1, n do for _, sy in { -1, 1 } do
			cyl("Bolt", 0.05, 0.07, rel * CFrame.new(-w / 2 + (i - 0.5) * w / n, sy * h / 2, -0.03) * Y90, DARK)
		end end
	end
	-- the coaxial .30 cal Browning beside the gun, its ammunition box and the belt feeding it
	cyl("CoaxBarrel", 1.4, 0.1, CFrame.new(0.72, 2.0, -1.5) * Y90, BLACK)
	cyl("CoaxJacket", 0.7, 0.16, CFrame.new(0.72, 2.0, -1.2) * Y90, DARK)
	ip("CoaxReceiver", Vector3.new(0.22, 0.26, 0.8), CFrame.new(0.72, 2.0, -0.55), DARK)
	ip("CoaxGrip", Vector3.new(0.08, 0.22, 0.1), CFrame.new(0.72, 1.82, -0.12) * CFrame.Angles(math.rad(-20), 0, 0), BLACK)
	ip("CoaxAmmo", Vector3.new(0.32, 0.42, 0.55), CFrame.new(1.02, 1.8, -0.55), OLIVE)
	for i = 0, 9 do ip("Belt", Vector3.new(0.05, 0.12, 0.05), CFrame.new(0.92 - i * 0.012, 1.98, -0.75 + i * 0.045) * CFrame.Angles(0, 0, math.rad(80)), BRASS) end
	-- the breech's working parts: operating handle, firing solenoid, the recoil cylinders either side
	ip("OperatingHandle", Vector3.new(0.08, 0.08, 0.7), CFrame.new(-0.58, 2.15, -0.35) * CFrame.Angles(math.rad(-25), 0, 0), BLACK)
	ip("HandleKnob", Vector3.new(0.14, 0.14, 0.14), CFrame.new(-0.58, 2.3, -0.02), BLACK, nil, Enum.PartType.Ball)
	ip("Solenoid", Vector3.new(0.22, 0.2, 0.3), CFrame.new(-0.55, 1.55, -0.7), Color3.fromRGB(70, 70, 64))
	for _, sx in { -1, 1 } do cyl("RecoilCyl", 1.6, 0.2, CFrame.new(sx * 0.42, 1.45, -1.4) * Y90, STEEL) end
	ip("Gyrostabilizer", Vector3.new(0.4, 0.35, 0.5), CFrame.new(-0.75, 1.3, -1.6), OLIVE)
	-- the gunner's station: telescope, periscope with its brow pad, the traverse and elevation handwheels, the
	-- power-traverse handle
	cyl("Telescope", 1.1, 0.14, CFrame.new(-0.75, 2.25, -1.3) * Y90, DARK)
	ip("BrowPad", Vector3.new(0.3, 0.14, 0.12), CFrame.new(-0.75, 2.36, -0.72), RUBBER, Enum.Material.Leather)
	ip("GunnerPeriscope", Vector3.new(0.24, 0.6, 0.3), CFrame.new(-1.0, 3.6, -1.2), DARK)
	ip("PeriscopeGlass", Vector3.new(0.24, 0.24, 0.04), CFrame.new(-1.0, 3.4, -1.04), Color3.fromRGB(140, 170, 160), Enum.Material.Neon).Transparency = 0.5
	cyl("ElevWheel", 0.06, 0.55, CFrame.new(-0.85, 1.65, -0.55) * Z90 * CFrame.Angles(0, 0, 0), BLACK)
	for k = 0, 2 do ip("Spoke", Vector3.new(0.04, 0.5, 0.04), CFrame.new(-0.85, 1.65, -0.55) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(k * 60)), BLACK) end
	ip("TraverseBox", Vector3.new(0.5, 0.55, 0.5), CFrame.new(-1.4, 1.4, -1.5), OLIVE)
	ip("TraverseGrip", Vector3.new(0.1, 0.4, 0.1), CFrame.new(-1.3, 1.8, -1.3) * CFrame.Angles(math.rad(15), 0, 0), BLACK)
	-- periscopes and the commander's vision cupola in the roof, the loader's hatch periscope
	for i, pp in { Vector3.new(1.9, 3.7, -1.6), Vector3.new(-2.9, 3.7, -0.4), Vector3.new(-2.3, 3.7, -1.9) } do
		ip("Periscope", Vector3.new(0.26, 0.5, 0.34), CFrame.new(pp) * CFrame.Angles(0, math.rad(i * 70), 0), DARK)
		ip("PeriscopeHead", Vector3.new(0.3, 0.14, 0.38), CFrame.new(pp + Vector3.new(0, -0.3, 0)) * CFrame.Angles(0, math.rad(i * 70), 0), OLIVE)
		local gl = ip("PeriscopeGlass", Vector3.new(0.2, 0.14, 0.04), CFrame.new(pp + Vector3.new(0, -0.16, 0)) * CFrame.Angles(0, math.rad(i * 70), 0) * CFrame.new(0, 0, -0.22), Color3.fromRGB(170, 200, 190), Enum.Material.Neon)
		gl.Transparency = 0.45
	end
	-- the radio: an SCR-508 set in the bustle, dials, switches, a lit tuning window, the handset and its coiled lead
	local RAD = CFrame.lookAt(Vector3.new(3.3, 1.55, -0.6), Vector3.new(0, 1.55, -0.2))
	ip("RadioShelf", Vector3.new(1.5, 0.1, 0.95), RAD * CFrame.new(0, -0.05, 0), DARK)
	for _, sx in { -0.68, 0.68 } do ip("ShelfStrut", Vector3.new(0.08, 0.08, 0.95), RAD * CFrame.new(sx, -0.35, 0.1) * CFrame.Angles(math.rad(-35), 0, 0), DARK) end
	local radio = S.prop("TurretRadio", IC * RAD, 1.35)
	local radio2 = S.prop("TurretRadio", IC * RAD * CFrame.new(0, 1.36, 0.05) * CFrame.Angles(0, math.rad(3), 0), 1.0)
	local fill = Instance.new("PointLight"); fill.Range = 6; fill.Brightness = 1.1; fill.Color = Color3.fromRGB(255, 220, 170); fill.Parent = ip("RadioFill", Vector3.one * 0.1, CFrame.new(2.0, 3.2, -0.4), WHITE)
	local win = ip("RadioGlow", Vector3.one * 0.1, RAD * CFrame.new(0, 0.9, -0.6), WHITE); win.Transparency = 1
	local glow = Instance.new("PointLight"); glow.Range = 2.5; glow.Brightness = 0.9; glow.Color = Color3.fromRGB(255, 200, 140); glow.Parent = win
	local hs = ip("Handset", Vector3.new(0.14, 0.14, 0.5), RAD * CFrame.new(-0.85, 0.6, -0.42) * CFrame.Angles(math.rad(70), 0, math.rad(20)), BLACK)
	for i = 0, 9 do cyl("Coil", 0.03, 0.12, RAD * CFrame.new(-0.8 + i * 0.05, 0.35 - math.sin(i) * 0.05, -0.45) * Y90, BLACK) end
	-- the modelled kit: crew seats, ammunition cans, the extinguisher, stowage racks of 75 mm rounds, binoculars
	S.prop("CrewSeat", IC * CFrame.new(-1.1, 0.35, 0.35), 1.35)
	S.prop("CrewSeat", IC * CFrame.new(-1.75, 1.35, 2.05) * CFrame.Angles(0, math.rad(15), 0), 1.3)
	for i, p in { Vector3.new(-2.7, 0, -2.2), Vector3.new(-2.62, 0.62, -2.15), Vector3.new(-2.2, 0, -2.75), Vector3.new(2.3, 0, 2.6), Vector3.new(2.75, 0, 2.15) } do
		S.prop("AmmoCan", IC * CFrame.lookAt(p, Vector3.new(0, p.Y, 0)) * CFrame.Angles(0, math.rad(i * 9), 0), 0.62)
	end
	S.prop("Extinguisher", IC * CFrame.lookAt(Vector3.new(-3.55, 0.5, 1.4), Vector3.new(0, 0.5, 1.2)), 1.05)
	for i, z in { -0.2, 0.55 } do
		S.prop("ShellRack", IC * CFrame.lookAt(Vector3.new(-3.4, 0, z), Vector3.new(0, 0, z)), 1.45)
	end
	for _, x in { -0.75, 0.0, 0.75 } do S.prop("ShellRack", IC * CFrame.lookAt(Vector3.new(x, 0, 3.55), Vector3.new(x, 0, 0)), 1.45) end
	S.prop("Binoculars", IC * CFrame.lookAt(Vector3.new(-2.85, 2.4, 2.35), Vector3.new(0, 2.4, 0)) * CFrame.Angles(math.rad(-8), 0, 0), 0.32)
	-- wiring: armoured conduit runs round the wall under the roof and drops to junction boxes, a cable to the gun
	for k = 0, 23 do
		local a1 = k / 24 * math.pi * 2
		local p1 = Vector3.new(math.sin(a1) * 4.02, 3.45, math.cos(a1) * 4.02)
		local a2 = (k + 1) / 24 * math.pi * 2
		local p2 = Vector3.new(math.sin(a2) * 4.02, 3.45, math.cos(a2) * 4.02)
		ip("Conduit", Vector3.new(0.07, 0.07, (p2 - p1).Magnitude + 0.02), CFrame.lookAt((p1 + p2) / 2, p2), DARK)
	end
	for _, a1 in { 0.6, 1.9, 2.6, 4.3, 5.4 } do
		local p1 = Vector3.new(math.sin(a1) * 4.0, 0, math.cos(a1) * 4.0)
		ip("Drop", Vector3.new(0.06, 1.2, 0.06), CFrame.new(p1 + Vector3.new(0, 2.85, 0)), DARK)
		local jb = ip("JunctionBox", Vector3.new(0.4, 0.34, 0.16), CFrame.lookAt(p1 + Vector3.new(0, 2.1, 0), Vector3.new(0, 2.1, 0)), Color3.fromRGB(64, 66, 58))
		bolts(CFrame.lookAt(p1 + Vector3.new(0, 2.1, 0), Vector3.new(0, 2.1, 0)) * CFrame.new(0, 0, -0.08), 0.32, 0.26, 2)
	end
	for i = 0, 7 do ip("Cable", Vector3.new(0.05, 0.05, 0.42), CFrame.new(1.4 - i * 0.18, 3.3 - math.sin(i / 7 * math.pi) * 0.45, -1.9 + i * 0.08) * CFrame.Angles(0, math.rad(-60), math.rad(i * 6)), BLACK) end
	-- the dome light in its wire cage
	local dome = ip("DomeLight", Vector3.new(0.3, 0.12, 0.3), CFrame.new(-0.4, 3.82, 0.8), Color3.fromRGB(255, 226, 170), Enum.Material.Neon)
	for k = 0, 3 do ip("Cage", Vector3.new(0.03, 0.2, 0.03), CFrame.new(-0.4 + math.cos(k * 1.57) * 0.18, 3.72, 0.8 + math.sin(k * 1.57) * 0.18), BLACK) end
	-- ammunition: the wet-stowage bin on the turret floor (rows of brass bases showing through the open lid), .30 cal
	-- ammunition boxes stacked by the wall, a round lying ready
	local BIN = CFrame.new(1.2, 0.45, -2.4) * CFrame.Angles(0, math.rad(15), 0)
	ip("AmmoBin", Vector3.new(1.8, 0.9, 1.0), BIN, OLIVE)
	ip("BinLid", Vector3.new(1.8, 0.06, 1.0), BIN * CFrame.new(0, 0.7, 0.72) * CFrame.Angles(math.rad(-70), 0, 0), OLIVE)
	for r = 0, 1 do for c = 0, 4 do
		cyl("RoundBase", 0.05, 0.28, BIN * CFrame.new(-0.68 + c * 0.34, 0.47, -0.22 + r * 0.42) * Z90, BRASS)
		cyl("Primer", 0.06, 0.08, BIN * CFrame.new(-0.68 + c * 0.34, 0.48, -0.22 + r * 0.42) * Z90, Color3.fromRGB(150, 110, 60))
	end end
	bolts(BIN * CFrame.new(0, 0, -0.5) * CFrame.Angles(0, math.rad(180), 0), 1.6, 0.7, 4)
	-- the sundries of the crew: fire extinguisher, first-aid kit, a helmet on a hook, a canteen, a map case

	ip("FirstAid", Vector3.new(0.6, 0.4, 0.2), CFrame.lookAt(Vector3.new(2.8, 2.4, -2.9), Vector3.new(0, 2.4, 0)), Color3.fromRGB(86, 92, 64))
	ip("Cross", Vector3.new(0.18, 0.18, 0.01), CFrame.lookAt(Vector3.new(2.78, 2.4, -2.88), Vector3.new(0, 2.4, 0)) * CFrame.new(0, 0, -0.11), Color3.fromRGB(240, 240, 236), Enum.Material.SmoothPlastic)
	ip("Helmet", Vector3.new(0.6, 0.34, 0.66), CFrame.new(3.6, 2.6, 0.9) * CFrame.Angles(0, 0, math.rad(80)), Color3.fromRGB(80, 86, 60), nil, Enum.PartType.Ball)
	cyl("Canteen", 0.18, 0.42, CFrame.new(3.75, 2.0, -1.0) * Z90 * CFrame.Angles(0, 0, 0), Color3.fromRGB(96, 92, 66), Enum.Material.Fabric)
	ip("MapCase", Vector3.new(0.7, 0.5, 0.08), CFrame.lookAt(Vector3.new(-2.9, 2.5, 2.4), Vector3.new(0, 2.5, 0)), Color3.fromRGB(110, 84, 54), Enum.Material.Leather)
	-- seat backs, the turret basket floor plates and its guard rail, grime and wear down the walls

	for k = 0, 3 do ip("FloorSeam", Vector3.new(9, 0.02, 0.05), CFrame.new(0, 0.01, -3 + k * 2), Color3.fromRGB(30, 32, 28)) end
	for k = 0, 11 do
		local a1 = k / 12 * math.pi * 2
		ip("BasketPost", Vector3.new(0.06, 1.0, 0.06), CFrame.new(math.sin(a1) * 3.6, 0.5, math.cos(a1) * 3.6), DARK)
	end
	for _ = 1, 14 do
		local a1 = rng:NextNumber(0, 6.3)
		local g = ip("Grime", Vector3.new(rng:NextNumber(0.3, 1.2), rng:NextNumber(0.3, 1.4), 0.02), CFrame.lookAt(Vector3.new(math.sin(a1) * 4.08, rng:NextNumber(0.6, 3.2), math.cos(a1) * 4.08), Vector3.new(0, 1.8, 0)), Color3.fromRGB(70, 66, 56), Enum.Material.SmoothPlastic)
		g.Transparency = rng:NextNumber(0.5, 0.75); g.CastShadow = false
	end
	-- the loader, standing right of the gun, facing it
	local loader = K.tanker(IC * CFrame.new(1.75, 0, 0.9) * CFrame.Angles(0, math.rad(90), 0), 3.0)
	-- the gunner: seated left of the gun, hunched into the telescope's brow pad, one hand on the elevation wheel,
	-- the other on the traverse grip
	local gunner = K.tanker(IC * CFrame.new(-1.15, 0, 0.2), 3.0, { Goggles = false })
	if gunner then
		gunner.place(IC * CFrame.new(-1.1, 1.55 - gunner.Hip, 0.25))
		local GP = { LH = A3(90, 0, 4), RH = A3(90, 0, -4), LK = A3(-95, 0, 0), RK = A3(-95, 0, 0), Waist = A3(-20, 0, 0), Neck = A3(-8, 0, 0),
			LS = A3(70, 0, 8), RS = A3(62, 0, -14), LE = A3(40, 0, 0), RE = A3(50, 0, 0) }
		local gt = 0
		S.every(function(dt)
			gt += dt
			-- (breathing, and the small corrections of a man laying a gun)
			local b = math.sin(gt * 1.6) * 1.2
			local p = table.clone(GP)
			-- (and the jolt of the gun firing: he's thrown back off the brow pad for a moment, then leans straight back in)
			local jolt = math.clamp(S.shake or 0, 0, 1.3)
			p.Waist = GP.Waist * A3(b * 0.5 + jolt * 9, 0, 0); p.Neck = GP.Neck * A3(jolt * 10, 0, 0)
			p.RE = GP.RE * A3(math.sin(gt * 2.7) * 6, 0, 0); p.LS = GP.LS * A3(math.sin(gt * 1.9) * 3 - jolt * 6, 0, 0)
			gunner.pose(p)
		end)
	end
	-- (the commander's legs and boots on his seat behind, just in shot)
	for _, sx in { -1, 1 } do
		S.P("CmdrBoot", Vector3.new(0.26, 0.9, 0.3), IC * CFrame.new(-1.6 + sx * 0.2, 1.55, 1.75), Color3.fromRGB(86, 86, 62), Enum.Material.Fabric)
		S.P("CmdrBootSole", Vector3.new(0.28, 0.22, 0.42), IC * CFrame.new(-1.6 + sx * 0.2, 1.2, 1.7), Color3.fromRGB(60, 44, 30), Enum.Material.Leather)
	end
	-- ===== light: warm dome light, the cold blade of daylight down through the open hatch, a dim bounce off the
	-- painted walls, the gun lit from above. Rivets and weld seams on every wall plate.
	do
		local dl = Instance.new("PointLight"); dl.Range = 9; dl.Brightness = 1.6; dl.Color = Color3.fromRGB(255, 210, 150); dl.Shadows = true; dl.Parent = dome
		local fillP = S.P("RoofFill", Vector3.new(4, 0.05, 4), IC * CFrame.new(0, 3.85, 0), WHITE); fillP.Transparency = 1
		local sl = Instance.new("SurfaceLight"); sl.Face = Enum.NormalId.Bottom; sl.Range = 9; sl.Brightness = 0.55; sl.Angle = 120; sl.Color = Color3.fromRGB(220, 226, 236); sl.Parent = fillP
		local flo = S.P("FloorBounce", Vector3.new(5, 0.05, 5), IC * CFrame.new(0, 0.1, 0), WHITE); flo.Transparency = 1
		local fb = Instance.new("SurfaceLight"); fb.Face = Enum.NormalId.Top; fb.Range = 5; fb.Brightness = 0.35; fb.Angle = 150; fb.Color = Color3.fromRGB(230, 190, 140); fb.Parent = flo
		local key = S.P("GunKey", Vector3.one * 0.1, IC * CFrame.new(0.3, 3.4, 0.6), WHITE); key.Transparency = 1
		local kl = Instance.new("SpotLight"); kl.Face = Enum.NormalId.Bottom; kl.Range = 6; kl.Brightness = 2.2; kl.Angle = 70; kl.Color = Color3.fromRGB(255, 226, 184); kl.Shadows = true; kl.Parent = key
		sun.Brightness = 4; sun.Angle = 60; sun.Range = 10
		local mp = S.P("Motes", Vector3.new(1.2, 3.2, 1.2), IC * CFrame.new(1.4, 2.1, 0.9), WHITE); mp.Transparency = 1
		local me = Instance.new("ParticleEmitter"); me.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		me.Color = ColorSequence.new(Color3.fromRGB(255, 236, 200)); me.LightEmission = 0.8; me.LightInfluence = 0.2
		me.Size = NumberSequence.new(0.03); me.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(0.7, 0.3), NumberSequenceKeypoint.new(1, 1) })
		me.Lifetime = NumberRange.new(4, 7); me.Rate = 40; me.Speed = NumberRange.new(0.05, 0.2); me.SpreadAngle = Vector2.new(180, 180)
		me.Shape = Enum.ParticleEmitterShape.Box; me.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume; me.Parent = mp
		local hz = S.P("Haze", Vector3.new(6, 2.5, 6), IC * CFrame.new(0, 2.6, 0), WHITE); hz.Transparency = 1
		local he = Instance.new("ParticleEmitter"); he.Texture = "rbxassetid://241594419"
		he.Color = ColorSequence.new(Color3.fromRGB(200, 196, 186)); he.LightInfluence = 1; he.Size = NumberSequence.new(1.6, 2.6)
		he.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.9), NumberSequenceKeypoint.new(1, 1) })
		he.Lifetime = NumberRange.new(5, 8); he.Rate = 3; he.Speed = NumberRange.new(0.05, 0.15); he.Rotation = NumberRange.new(0, 360); he.RotSpeed = NumberRange.new(-8, 8)
		he.Shape = Enum.ParticleEmitterShape.Box; he.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume; he.Parent = hz
		beam.Transparency = 1
		for k2 = 0, 15 do
			local a = k2 / 16 * math.pi * 2
			for _, y in { 0.4, 1.5, 2.2, 3.5 } do
				for _, off in { -0.62, 0.62 } do
					S.P("Rivet", Vector3.new(0.09, 0.09, 0.09), IC * CFrame.Angles(0, a, 0) * CFrame.new(off, y, -4.08), y < 1.6 and OLIVE or WHITE:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Metal, Enum.PartType.Ball).CastShadow = false
				end
			end
			S.P("Seam", Vector3.new(1.76, 0.05, 0.05), IC * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.6, -4.09), Color3.fromRGB(110, 106, 92), Enum.Material.Metal)
		end
	end
	local lcur, lwant = {}, "ready"
	local LP = {
		ready = { LS = A3(30, 0, 10), RS = A3(30, 0, -10), LE = A3(50, 0, 0), RE = A3(50, 0, 0), Waist = A3(-6, 0, 0), Neck = A3(4, 0, 0) },
		reach = { LS = A3(60, 0, 20), RS = A3(70, 0, -10), LE = A3(20, 0, 0), RE = A3(20, 0, 0), Waist = A3(-30, -60, 0), Neck = A3(-10, -20, 0) },
		hold  = { LS = A3(85, 0, 12), RS = A3(85, 0, -12), LE = A3(40, 0, 0), RE = A3(40, 0, 0), Waist = A3(-14, 0, 0), Neck = A3(6, 0, 0) },
		ram   = { LS = A3(100, 0, 8), RS = A3(100, 0, -8), LE = A3(5, 0, 0), RE = A3(5, 0, 0), Waist = A3(-24, 0, 0), Neck = A3(10, 0, 0) },
	}
	-- THE LOADER, through his whole body: he turns and steps to the ready rack, bends at the knees and the waist and
	-- takes the round in both hands (the hands hold the round itself - arm IK onto its case), swings it up and round
	-- to the breech, rams it home with his left fist following the base, then straightens and settles. His feet
	-- shuffle with the keyframed Walk clip's legs while he steps. Every value eases, so nothing snaps.
	local CP = require(game.ReplicatedStorage.Squads.ClipPlayer)
	local LHOME = IC * CFrame.new(1.75, 0, 0.9) * CFrame.Angles(0, math.rad(90), 0)
	local LD = { phase = "ready", t = 0, turn = 0, step = 0, bend = 0, ikw = 0, gait = 0, u = 0, rcf = nil, R0 = nil, sv = Vector3.zero }
	function LD.go(ph, R0) LD.phase = ph; LD.t = 0; if R0 then LD.R0 = R0; LD.rcf = R0.cf end end
	local IKA = {}
	if loader then
		for side in { R = 1, L = 1 } do
			local sh, el, wr = loader.J[side .. "S"], loader.J[side .. "E"], loader.J[side .. "W"]
			if sh and el and wr then
				IKA[side] = { sh = sh, el = el, wr = wr, L1 = (sh.C1.Position - el.C0.Position).Magnitude,
					L2 = (el.C1.Position - wr.C0.Position).Magnitude + wr.C1.Position.Magnitude * 0.8 }
			end
		end
	end
	-- 2-bone IK: shoulder and elbow rotations putting the hand on `target`, the elbow toward `pole` (torso space)
	local function armIK(UT, a, target, pole)
		local J = UT * a.sh.C0
		local d = target - J.Position
		local dist = math.clamp(d.Magnitude, 0.05, (a.L1 + a.L2) * 0.999)
		local u = d.Unit
		local pw = UT:VectorToWorldSpace(pole)
		local v = pw - u * pw:Dot(u)
		v = v.Magnitude > 1e-3 and v.Unit or -UT.UpVector
		local ang = math.acos(math.clamp((a.L1 * a.L1 + dist * dist - a.L2 * a.L2) / (2 * a.L1 * dist), -1, 1))
		local E = J.Position + (u * math.cos(ang) + v * math.sin(ang)) * a.L1
		local y = -J:VectorToObjectSpace(E - J.Position).Unit
		local w = J:VectorToObjectSpace(target - E)
		local zn = w - y * w:Dot(y)
		zn = zn.Magnitude > 1e-3 and zn.Unit or Vector3.new(0, 0, -1)
		local T1 = CFrame.fromMatrix(Vector3.zero, y:Cross(-zn), y)
		local J2 = J * T1 * a.sh.C1:Inverse() * a.el.C0
		local t2 = J2:VectorToObjectSpace(target - J2.Position)
		return T1, A3(math.deg(math.clamp(math.atan2(-t2.Z, -t2.Y), 0, 2.7)), 0, 0)
	end
	local function sm(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
	S.every(function(dt)
		if not (loader and loader.Model.Parent) then return end
		LD.t += dt
		local t, ph = LD.t, LD.phase
		-- where the rack round is from where he stands: the turn that faces it, and the step that brings it in reach
		local yawR, stepV = 0, Vector3.zero
		if LD.R0 then
			local rp = LHOME:PointToObjectSpace(LD.R0.cf.Position)
			yawR = math.atan2(-rp.X, -rp.Z)
			local flat = Vector3.new(rp.X, 0, rp.Z)
			stepV = flat.Unit * math.clamp(flat.Magnitude - 1.15, 0, 0.75)
		end
		local turn, step, bend, ikw, fist = 0, 0, 0, 0, 0
		if ph == "reach" then
			turn = yawR * sm(t / 0.45); step = sm((t - 0.05) / 0.45); bend = sm((t - 0.25) / 0.4); ikw = sm((t - 0.2) / 0.4)
		elseif ph == "carry" then
			local k = sm(t / 0.7)
			turn = yawR * (1 - k); step = 1 - k; bend = 1 - sm(t / 0.35); ikw = 1
		elseif ph == "ram" then
			bend = 0.35 * math.sin(math.min(1, t / 0.3) * math.pi); ikw = 1; fist = 1; step = -0.25 * sm(t / 0.2)
		else
			ikw = 0; step = -0.25 * (1 - sm(t / 0.4))
		end
		-- the springs
		local k2 = 1 - math.exp(-dt * 14)
		local stepPrev = LD.step
		LD.turn += (turn - LD.turn) * k2; LD.step += (step - LD.step) * k2; LD.bend += (bend - LD.bend) * k2; LD.ikw += (ikw - LD.ikw) * k2
		-- feet: stepping toward the rack and back (the step toward the breech in the ram is along -X: the gun)
		local sv = LD.step >= 0 and stepV * LD.step or Vector3.new(0, 0, -LD.step * -0.6)
		local feet = LHOME * CFrame.new(sv) * CFrame.Angles(0, LD.turn * 0.6, 0)
		local moving = math.abs(LD.step - stepPrev) / math.max(dt, 1e-3)
		LD.gait += ((math.clamp(moving * 1.2, 0, 1)) - LD.gait) * (1 - math.exp(-dt * 10))
		LD.u = (LD.u + dt * 1.8 * LD.gait) % 1
		loader.place(feet)
		local b = LD.bend
		local P = {
			Root = CFrame.new(0, -0.32 * b, 0.06 * b) * A3(-12 * b, 0, 0),
			Waist = A3(-32 * b - 4 + math.sin(os.clock() * 1.6) * 1, LD.turn * 0.4 * 57.3, 0),
			Neck = A3(-14 * b + 6, LD.turn * 0.15 * 57.3, 0),
			RH = A3(50 * b, 0, 0), RK = A3(-75 * b, 0, 0), LH = A3(38 * b, 0, 0), LK = A3(-70 * b, 0, 0),
		}
		if LD.gait > 0.02 then CP.Blend(P, "Walk", LD.u, LD.gait * 0.8, 3, { "RH", "RK", "LH", "LK" }) end
		P.Root = CFrame.new(0, -0.32 * b, 0.06 * b) * A3(-12 * b, 0, 0)
		-- arms: the resting ready pose, blended into the hands on the round
		local rest = LP.ready
		P.LS, P.RS, P.LE, P.RE = rest.LS, rest.RS, rest.LE, rest.RE
		loader.pose(P)
		if LD.ikw > 0.01 and LD.rcf and IKA.L and IKA.R then
			local J = loader.J
			local UT = loader.Root.CFrame * J.Root.C0 * P.Root * J.Root.C1:Inverse() * J.Waist.C0 * P.Waist * J.Waist.C1:Inverse()
			local c = LD.rcf
			-- (the round's centre is c; its base is +0.69 along c's Z. Left hand on the base, right under the body;
			--  ramming, the right hand lets go and the left fist follows the base in)
			local tl = (c * CFrame.new(0, -0.06, 0.62)).Position
			local tr = (c * CFrame.new(0, -0.14, -0.1)).Position
			if fist > 0 then tr = (UT * CFrame.new(0.45, -0.35, -0.35)).Position end
			for side, tg in { L = tl, R = tr } do
				local a = IKA[side]
				local s1, e1 = armIK(UT, a, tg, Vector3.new(side == "L" and -0.6 or 0.6, -1, 0.3))
				local fs, fe = rest[side .. "S"], rest[side .. "E"]
				a.sh.Transform = fs:Lerp(s1, LD.ikw); a.el.Transform = fe:Lerp(e1, LD.ikw); a.wr.Transform = CFrame.identity
			end
		end
	end)
	local function setGun(off) for _, e in GUN do e.p.CFrame = IC * CFrame.new(0, 0, off) * e.rel end end
	local blockCF = IC * CFrame.new(0, 1.9, -0.13)
	local function setBlock(d, off) block.CFrame = IC * CFrame.new(0, -d, off or 0) * CFrame.new(0, 1.9, -0.13) end
	local nextRack = 1
	local function interior()
		inside = true
		local saveFov = S.cam.FieldOfView
		local hidden = {}
		for _, c in gui:GetChildren() do if c ~= subtitle and c:IsA("GuiObject") and c.Visible then c.Visible = false; table.insert(hidden, c) end end
		S.fov(56); S.focus(3.8, 3)
		local camBase = IC * CFrame.new(0.95, 3.35, 3.1)
		local look = (IC * CFrame.new(-0.1, 1.7, -0.5)).Position
		local t = 0
		local camStop = S.every(function(dt)
			t += dt
			local sway = CFrame.Angles(math.noise(t * 0.8, 3) * 0.01, math.noise(t * 0.7, 7) * 0.012, 0)
			local k = math.min(1, t / 2.6); k = k * k * (3 - 2 * k)
			local cpos = (IC * CFrame.new(1.1, 3.5, 3.45)).Position:Lerp(camBase.Position, k)
			S.camCF = CFrame.lookAt(cpos, look) * sway
		end)
		-- the gun slams back in its cradle and runs out again; the block drops and the hot case spins out
		S.sound(SND.HeavyHit, IO + Vector3.new(0, 2, 0), 0.6, 0.8, false, 20)
		S.shake = 1.3
		local rt = 0
		local recoil = S.every(function(dt)
			rt += dt
			local off = rt < 0.06 and (rt / 0.06) * 0.8 or math.max(0, 0.8 * (1 - (rt - 0.06) / 0.45))
			setGun(off)
			setBlock(rt > 0.32 and math.min(0.42, (rt - 0.32) * 5) or 0, off)
		end)
		S.wait(0.38)
		local case = S.P("Ejected", Vector3.new(0.9, 0.26, 0.26), IC * CFrame.new(0, 1.9, 0.2) * CFrame.Angles(0, math.rad(90), 0), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
		case.Reflectance = 0.2
		local cp, cv, spin, ct, bounces = case.Position, (IC:VectorToWorldSpace(Vector3.new(rng:NextNumber(-0.6, 0.6), 2.2, 7.5))), rng:NextNumber(6, 10), 0, 0
		local rot0 = case.CFrame.Rotation
		local smk = S.smoke(IC * Vector3.new(0, 1.9, 0), 6, 0.5, Color3.fromRGB(180, 176, 168), 1.5, 2.5, IC.LookVector * -1 + Vector3.new(0, 0.6, 0), 30)
		S.every(function(dt)
			if not case.Parent or bounces > 3 then return end
			ct += dt
			cv += Vector3.new(0, -32 * dt, 0)
			cp += cv * dt
			if cp.Y < IO.Y + 0.14 then
				cp = Vector3.new(cp.X, IO.Y + 0.14, cp.Z); cv = Vector3.new(cv.X * 0.4, -cv.Y * 0.3, cv.Z * 0.4); spin *= 0.5; bounces += 1
				S.sound(SND.Clang, cp, 0.45 - bounces * 0.1, 1.9 + rng:NextNumber(-0.1, 0.1), false, 20)
			end
			case.CFrame = CFrame.new(cp) * rot0 * CFrame.Angles(0, ct * spin, ct * spin * 0.7)
		end)
		S.sound(SND.Clang, IC * Vector3.new(0, 1.9, 0.4), 0.4, 1.4, false, 20)
		-- "Loading!"
		SCN.delay(0.1, function()
			S.sound("rbxassetid://127055524955779", IC * Vector3.new(1.4, 2.6, 0.5), 1.3, 1.0, false, 30)
			say("loading")
		end)
		-- the loader swings to the rack, heaves a round out, swings back and rams it into the breech
		local R0 = RACK[nextRack]; nextRack = math.min(#RACK, nextRack + 1)
		LD.go("reach", R0)
		S.wait(0.62)
		recoil()
		setGun(0); setBlock(0.42)
		S.sound("rbxassetid://2721754456", IO + Vector3.new(0, 2, 0), 0.9, 1.0, false, 20)
		LD.go("carry")
		local hold = IC * CFrame.new(0.15, 1.9, 1.15)
		local mt = 0
		local from = R0.cf
		local carry = S.every(function(dt)
			mt += dt
			local k = math.min(1, mt / 0.7); k = k * k * (3 - 2 * k)
			local p = from.Position:Lerp(hold.Position, k) + Vector3.new(0, math.sin(k * math.pi) * 0.35, 0)
			local c = CFrame.new(p) * from.Rotation:Lerp(hold.Rotation, k)
			R0.r.at(c); LD.rcf = c
		end)
		S.wait(0.75)
		carry()
		LD.go("ram")
		local rt2 = 0
		local ram = S.every(function(dt)
			rt2 += dt
			local k = math.min(1, rt2 / 0.22); k = k * k
			local c = hold * CFrame.new(-0.15 * k, 0, -1.35 * k)
			R0.r.at(c); LD.rcf = c
		end)
		S.wait(0.24)
		ram(); R0.r.hide()
		-- the block snaps shut on its spring
		setBlock(0)
		S.sound("rbxassetid://74591582062201", IO + Vector3.new(0, 2, 0), 1.0, 1.0, false, 20)
		S.sound(SND.Clang, IO + Vector3.new(0, 2, 0), 0.5, 0.9, false, 20)
		S.shake = math.max(S.shake, 0.4)
		LD.go("ready"); LD.rcf = nil
		S.wait(0.5)
		camStop()
		for _, c in hidden do c.Visible = true end
		S.fov(saveFov); S.focus(150, 120)
		inside = false
	end
	local function breech()
		SCN.spawn(interior)
	end

	-- 1. fade up in the sight: rolling along the sunken lane, the hedges sliding past
	S.unblack(1.0)
	local myEng = S.sound("rbxassetid://87926551813528", eye, 0.5, 1.0, true, 60)
	local clank = S.sound("rbxassetid://108098948095554", eye, 0.4, 1.0, true, 60)
	local eng = S.sound(SND.Maybach, O + Vector3.new(-2, 2, tzStart), 0.0, 0.9, true, 700)
	local whine = { Volume = 0 } -- the gunner's handwheel: laid by hand, no motor
	S.every(function()
		if myEng.Parent then myEng.PlaybackSpeed = 0.85 + dv * 0.05; myEng.Volume = (0.3 + dv * 0.05) * S.vol end
		if clank.Parent then clank.Volume = math.min(1, dv / 5) * 0.45 * S.vol; clank.PlaybackSpeed = 0.8 + dv * 0.06 end
	end)
	S.wait(0.4)
	say("turn")
	-- the Tiger's engine coughs into life in the wood as you reach the turn
	while ds < L1 - 4 do S.wait(0.05) end
	SCN.spawn(function() for k = 1, 40 do if eng.Parent then eng.Volume = (0.05 + k * 0.016) * S.vol end; S.wait(0.08) end end)
	-- swinging right through the gap... lined up on the road - and there he is, nosing out of the wood
	while ds < L1 + LA + 0.5 do S.wait(0.03) end
	braking = true
	kickV = -170              -- the emergency stop: the hull dips on its springs and rocks back
	do -- a short squeal of the brakes, not a long skid: cut it as the hull stops
		local br = S.sound("rbxassetid://117138491481209", eye, 0.6, 0.8, false, 60)
		if typeof(br) == "Instance" and br:IsA("Sound") then
			SCN.delay(0.55, function() if br.Parent then game:GetService("TweenService"):Create(br, TweenInfo.new(0.35), { Volume = 0 }):Play() end end)
			SCN.delay(0.95, function() if br.Parent then br:Stop() end end)
		end
	end
	S.sound(SND.Clang, eye, 0.35, 0.7, false, 30)
	local l = say("stop")
	while driving do S.wait(0.03) end
	S.wait(math.max(0.4, l - 0.7))
	-- the traverse wheel spins: the sight comes onto the mouth of the track
	follow = 1.5
	whine.Volume = 0.22 * S.vol
	aimTarget = function() return T.Base.Position + Vector3.new(0, 3.2, 0) end
	l = say("tank")
	S.wait(1.0)
	whine.Volume = 0.08 * S.vol
	follow = 2.6
	S.wait(math.max(0.3, l - 1.2 + 0.2))
	l = say("up1")
	S.wait(math.max(0.8, l - 0.2))
	-- 2. laying on: the mark settles on the front plate as it rolls out and halts
	aimTarget = function() return (T.Base * CFrame.new(0, 2.1, -T.Size.Z * 0.42)).Position end
	follow = 3.5
	while moving do S.wait(0.05) end
	whine.Volume = 0
	S.wait(0.2)
	S.wait(say("ident") + 0.15)
	S.wait(say("fire") + 0.05)
	S.wait(say("otw") * 0.75)
	-- FIRE - the shot rings off the glacis and goes skyward
	shot(Vector3.new(0.3, 1.9, -T.Size.Z * 0.48))
	S.wait(0.7)
	-- 3. it has seen you: the long turret starts to come round; the crew shout for the reload
	breech()
	tigerAim = eye
	local hb = S.sound("rbxassetid://9043365842", eye, 0, 0.85, true, 50)
	hb.Volume = 0; hb:Play()
	local function heart(vol, speed, over)
		local v0, s0, t = hb.Volume, hb.PlaybackSpeed, 0
		SCN.spawn(function()
			while t < over and hb.Parent do
				t += RunService.RenderStepped:Wait()
				local k = math.min(1, t / over)
				hb.Volume = (v0 + (vol - v0) * k) * S.vol
				hb.PlaybackSpeed = s0 + (speed - s0) * k
			end
		end)
	end
	heart(0.85, 1.05, 1.0)
	local tr = S.sound(SND.Gear, T.Base.Position, 0.0, 0.55, true, 400)
	tr.Volume = 0.35 * S.vol
	-- the mark comes up onto the turret face
	aimTarget = function() return (T.Base * CFrame.new(0, 3.6, -0.6)).Position end
	follow = 2.2
	l = say("bounce")
	S.wait(math.max(1.3, l + 0.05))
	l = say("up2")
	S.wait(l)
	heart(1.0, 1.4, 0.8)
	S.wait(say("turret") + 0.05)
	S.wait(say("otw2") * 0.75)
	-- the second round: onto the turret front as it swings - and it bounces too
	if T.Turret then
		shot(T.Base:PointToObjectSpace(T.Base.Position + Vector3.new(0, 3.5, 0)) + Vector3.new(0.4, 0, -1.2))
	end
	S.wait(0.4)
	breech()
	heart(1.0, 1.8, 1.6)
	l = say("back")
	-- 4. the turret finishes its turn; the barrel drops, slowly, onto you
	local tries = 0
	while tries < 200 and T.Turret do
		local d = math.abs((T.aimYaw(T.Turret, eye) - T.Turret.Yaw + math.pi) % (2 * math.pi) - math.pi)
		if d < 0.02 then break end
		tries += 1; S.wait(0.03)
	end
	tr.Volume = 0
	holdPitch = false
	-- (the sight stays on him: the black bore of the 88 grows in the glass)
	aimTarget = function() return T.muzzle() end
	follow = 2.0
	local zt = 0
	local stopZoom = S.every(function(dt) zt += dt; S.fov(math.max(5.5, 8 - zt * 1.0)) end)
	heart(1.0, 2.2, 0.8)
	say("come")
	S.wait(0.9)
	S.wait(say("up3") * 0.6)
	-- the 88 answers
	local mp, dir = T.muzzle()
	S.gunBlast(mp, dir, 1.9, { Cal = 88, Tank = T, Smoke = 0.25 })
	S.sound(SND.Tiger88, mp, 1.0, 0.95, false, 700)
	stopZoom()
	S.wait(0.07)
	S.black(0)
	for _, d in S.folder:GetDescendants() do
		if d:IsA("Sound") then d:Stop() elseif d:IsA("AudioTextToSpeech") then pcall(function() d:Stop() end) end
	end
	if gui then gui:Destroy() end
	-- (in the black: only the ringing in your ears, fading)
	local ring = S.sound("rbxassetid://105803704355846", S.camCF.Position, 0.22, 1.0, false, 50)
	game:GetService("TweenService"):Create(ring, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Volume = 0 }):Play()
	S.wait(1.4)
end

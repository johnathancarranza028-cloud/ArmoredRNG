local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	CutsceneBattle - a ~30 second action film for one tank, from a spec. Used by the late-2026 legendary films that
	are battle scenes (real ones, or clearly-labelled "WHAT IF" ones for prototypes that never fought).
	require(SQ.CutsceneBattle)(S, X, spec)
	spec = {
		Seed, Hero = id, Cal = gun calibre (sound/blast size), HE = true (a howitzer: its targets are buildings),
		Look = "snow_dusk" | "summer" | "spring_mud" | "winter_forest" | "ruins_smoke" | "overcast" | "italy",
		Env = "village" | "town" | "field" | "forest" | "bridge" | "siegfried", Snow = bool,
		Card = { place, date }, WhatIf = "..." (prepends a WHAT IF card), End = { line1, line2 },
		First = { Id = enemy id, Cal = 75 } (fires first; dies in shot 3),
		Second = { Id = enemy id | "Building" | "Bunker" | "Gun", Cal = 75 } (shot 4),
		Lines = { hit=..., go=..., first=..., second=... } (subtitles; optional),
		Smash = "fence" | "wall" | "teeth" | nil (something it drives straight through in shot 4)
	}
	No music, no voices: subtitles only. Foliage is real tree models, never balls.
]]
return function(S, X, spec)
	local K = require(script.Parent.CutsceneKit)(S, X, spec.Seed or 1)
	local E = require(script.Parent.CutsceneExtras)(S, X, K)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local at = E.at
	local snow = spec.Snow

	-- ================================ LOOK ================================
	local LOOKS = {
		snow_dusk = { L = { ClockTime = 16.6, Brightness = 1.0, Ambient = Color3.fromRGB(104, 106, 116), OutdoorAmbient = Color3.fromRGB(134, 138, 152), FogColor = Color3.fromRGB(150, 154, 166), FogStart = 50, FogEnd = 480, ExposureCompensation = 0.3 },
			A = { Density = 0.42, Color = Color3.fromRGB(176, 180, 192), Decay = Color3.fromRGB(110, 104, 110), Haze = 2.2, Glare = 0, Offset = 0.06 }, G = { Contrast = 0.2, Saturation = -0.32, Tint = Color3.fromRGB(236, 240, 255) }, Over = Color3.fromRGB(130, 134, 146) },
		winter_forest = { L = { ClockTime = 10.5, Brightness = 1.4, Ambient = Color3.fromRGB(120, 124, 134), OutdoorAmbient = Color3.fromRGB(150, 156, 170), FogColor = Color3.fromRGB(176, 182, 194), FogStart = 40, FogEnd = 420, ExposureCompensation = 0.2 },
			A = { Density = 0.45, Color = Color3.fromRGB(196, 200, 210), Decay = Color3.fromRGB(130, 134, 144), Haze = 2.4, Glare = 0, Offset = 0.05 }, G = { Contrast = 0.16, Saturation = -0.3, Tint = Color3.fromRGB(238, 242, 255) }, Over = Color3.fromRGB(160, 164, 176) },
		summer = { L = { ClockTime = 15.5, Brightness = 2.6, Ambient = Color3.fromRGB(118, 110, 96), OutdoorAmbient = Color3.fromRGB(160, 150, 128), FogColor = Color3.fromRGB(206, 196, 170), FogStart = 150, FogEnd = 1000, ExposureCompensation = 0 },
			A = { Density = 0.3, Color = Color3.fromRGB(214, 200, 170), Decay = Color3.fromRGB(160, 130, 96), Haze = 1.4, Glare = 0.4, Offset = 0.05 }, G = { Contrast = 0.16, Saturation = -0.1, Tint = Color3.fromRGB(255, 242, 220) } },
		spring_mud = { L = { ClockTime = 11, Brightness = 1.6, Ambient = Color3.fromRGB(116, 114, 108), OutdoorAmbient = Color3.fromRGB(150, 148, 138), FogColor = Color3.fromRGB(170, 170, 164), FogStart = 70, FogEnd = 600, ExposureCompensation = 0.15 },
			A = { Density = 0.36, Color = Color3.fromRGB(190, 188, 180), Decay = Color3.fromRGB(126, 120, 108), Haze = 2, Glare = 0, Offset = 0.05 }, G = { Contrast = 0.18, Saturation = -0.22, Tint = Color3.fromRGB(246, 244, 236) }, Over = Color3.fromRGB(150, 150, 146) },
		ruins_smoke = { L = { ClockTime = 14, Brightness = 1.3, Ambient = Color3.fromRGB(116, 108, 100), OutdoorAmbient = Color3.fromRGB(150, 138, 124), FogColor = Color3.fromRGB(150, 136, 120), FogStart = 40, FogEnd = 420, ExposureCompensation = 0.15 },
			A = { Density = 0.45, Color = Color3.fromRGB(176, 160, 140), Decay = Color3.fromRGB(120, 96, 76), Haze = 2.4, Glare = 0, Offset = 0.05 }, G = { Contrast = 0.22, Saturation = -0.28, Tint = Color3.fromRGB(255, 236, 214) }, Over = Color3.fromRGB(126, 116, 106) },
		overcast = { L = { ClockTime = 12, Brightness = 1.5, Ambient = Color3.fromRGB(118, 120, 124), OutdoorAmbient = Color3.fromRGB(150, 152, 158), FogColor = Color3.fromRGB(170, 174, 180), FogStart = 70, FogEnd = 600, ExposureCompensation = 0.2 },
			A = { Density = 0.36, Color = Color3.fromRGB(190, 194, 200), Decay = Color3.fromRGB(126, 128, 134), Haze = 2, Glare = 0, Offset = 0.05 }, G = { Contrast = 0.18, Saturation = -0.2, Tint = Color3.fromRGB(242, 244, 250) }, Over = Color3.fromRGB(150, 154, 160) },
		italy = { L = { ClockTime = 8.6, Brightness = 2.0, Ambient = Color3.fromRGB(116, 108, 100), OutdoorAmbient = Color3.fromRGB(156, 146, 130), FogColor = Color3.fromRGB(190, 182, 166), FogStart = 80, FogEnd = 700, ExposureCompensation = 0.05 },
			A = { Density = 0.34, Color = Color3.fromRGB(206, 194, 170), Decay = Color3.fromRGB(150, 124, 96), Haze = 1.8, Glare = 0.2, Offset = 0.05 }, G = { Contrast = 0.18, Saturation = -0.16, Tint = Color3.fromRGB(255, 240, 222) } },
	}
	local LK = LOOKS[spec.Look or "overcast"]
	local L = table.clone(LK.L); L.GeographicLatitude = 50; L.Atmosphere = LK.A
	if spec.Env == "town" then
		-- (the street sits in the shade of the ruins: lift the shadows so the side shots read)
		L.ExposureCompensation = (L.ExposureCompensation or 0) + 0.35
		L.Ambient = L.Ambient:Lerp(Color3.fromRGB(172, 162, 150), 0.4)
		L.OutdoorAmbient = L.OutdoorAmbient:Lerp(Color3.fromRGB(190, 180, 166), 0.3)
	end
	S.light(L)
	S.grade(LK.G)
	if LK.Over then S.overcast(LK.Over, 130) end
	local GROUND = snow and Color3.fromRGB(214, 218, 226) or (spec.Env == "town" and Color3.fromRGB(110, 102, 92) or (spec.Look == "spring_mud" and Color3.fromRGB(96, 92, 66) or Color3.fromRGB(88, 104, 60)))
	K.ground(GROUND, snow and Enum.Material.Snow or (spec.Env == "town" and Enum.Material.Ground or Enum.Material.Grass))
	S.groundAt = function() return O.Y end
	if snow then K.snowfall(240, 0.14) end
	S.sound(SND.Wind, at(0, 6, 0), 0.35, 0.85, true, 300)
	local DIRT = snow and Color3.fromRGB(200, 204, 214) or Color3.fromRGB(110, 96, 74)

	-- ================================ SET ================================
	-- the road runs along -Z. The hero comes from +Z; the first enemy waits far down it (z = -120), the second
	-- off to the right at (16, -70).
	local ROADC = snow and Color3.fromRGB(150, 146, 140) or (spec.Env == "town" and Color3.fromRGB(116, 110, 102) or Color3.fromRGB(116, 100, 78))
	S.P("Road", Vector3.new(10, 0.1, 240), CFrame.new(at(0, 0.05, -80)), ROADC, spec.Env == "town" and Enum.Material.Cobblestone or (snow and Enum.Material.Snow or Enum.Material.Ground)).CastShadow = false
	for _, sx in { -2, 2 } do S.P("Rut", Vector3.new(1, 0.12, 240), CFrame.new(at(sx, 0.07, -80)), ROADC:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Mud).CastShadow = false end
	local SX2, SZ2 = 16, -70        -- the second target
	local function clear(x, z) return math.abs(x) < 7 or (math.abs(x - SX2) < 11 and math.abs(z - SZ2) < 10) end
	local env = spec.Env or "field"
	if env == "village" then
		local WOOD = snow and Color3.fromRGB(96, 78, 58) or Color3.fromRGB(176, 166, 146)
		for k = 0, 7 do
			for _, sx in { -1, 1 } do
				local z = 10 - k * 24 + rng:NextNumber(-3, 3)
				if not (sx > 0 and z < SZ2 + 22 and z > SZ2 - 22) then
					local burnt = rng:NextNumber() < 0.5
					pcall(S.house, CFrame.new(at(sx * 17, 0, z)) * A3(0, sx > 0 and -90 or 90, 0), 10, 8, 4.5, rng, { Wall = burnt and Color3.fromRGB(50, 44, 40) or WOOD, Roof = snow and Color3.fromRGB(210, 214, 222) or Color3.fromRGB(110, 76, 58), Snow = snow, Ruined = burnt })
					if burnt and rng:NextNumber() < 0.5 then K.blaze(at(sx * 17, 3, z), rng:NextNumber(1.5, 2.4)) end
					for f = -4, 4 do S.P("Paling", Vector3.new(0.12, 1.3, 0.12), CFrame.new(at(sx * 9.5, 0.65, z + f * 1.2)) * A3(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6)), Color3.fromRGB(96, 78, 58), Enum.Material.Wood) end
				end
			end
		end
		for _ = 1, 40 do
			local x = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(26, 90)
			K.prop(snow and (rng:NextNumber() < 0.5 and "SnowPine" or "Birch" .. rng:NextInteger(1, 6)) or (rng:NextNumber() < 0.5 and "Oak" .. rng:NextInteger(1, 6) or "Birch" .. rng:NextInteger(1, 6)), at(x, 0, rng:NextNumber(-200, 40)), rng:NextNumber(18, 30), 3)
		end
	elseif env == "town" then
		local cols = spec.Cols or { Color3.fromRGB(150, 140, 126), Color3.fromRGB(128, 96, 80), Color3.fromRGB(170, 162, 148), Color3.fromRGB(120, 114, 106) }
		K.street(at(-9, 0, 30), at(-9, 0, -200), Vector3.new(1, 0, 0), { Cols = cols, Ruined = true, RuinK = 0.75, FMin = 2, FMax = 4, MinW = 12, MaxW = 18, Holes = 0.7 })
		K.street(at(9, 0, 30), at(9, 0, SZ2 + 12), Vector3.new(-1, 0, 0), { Cols = cols, Ruined = true, RuinK = 0.75, FMin = 2, FMax = 4, MinW = 12, MaxW = 18, Holes = 0.7 })
		K.street(at(9, 0, SZ2 - 12), at(9, 0, -200), Vector3.new(-1, 0, 0), { Cols = cols, Ruined = true, RuinK = 0.75, FMin = 2, FMax = 4, MinW = 12, MaxW = 18, Holes = 0.7 })
		-- rubble spilled off the ruins: heaps of broken blocks and brick, not smooth mounds
		local function heap(p, r, col)
			for i = 1, math.floor(10 + r * 6) do
				local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, r)
				local s = Vector3.new(rng:NextNumber(0.4, 1.5), rng:NextNumber(0.25, 0.7), rng:NextNumber(0.4, 1.2))
				local h = (1 - d / r) * r * 0.42
				local cf = CFrame.new(p + Vector3.new(math.cos(a) * d, h + s.Y / 2 - 0.12, math.sin(a) * d)) * A3(rng:NextNumber(-22, 22), rng:NextNumber(0, 360), rng:NextNumber(-22, 22))
				local q = S.P("Rubble", s, cf, col:Lerp(i % 3 == 0 and Color3.fromRGB(120, 70, 56) or Color3.new(0, 0, 0), rng:NextNumber(0.05, 0.35)), i % 3 == 0 and Enum.Material.Brick or Enum.Material.Concrete)
				if q then q.CanCollide = false end
			end
		end
		for _ = 1, 16 do heap(at((rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(5.5, 7.5), 0, rng:NextNumber(-180, 20)), rng:NextNumber(1.4, 2.4), Color3.fromRGB(140, 130, 118)) end
		for _ = 1, 6 do K.blaze(at((rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(10, 14), rng:NextNumber(4, 10), rng:NextNumber(-180, 0)), rng:NextNumber(1.5, 3)) end
	elseif env == "forest" then
		K.wood(-110, -9, -220, 40, 90, { kind = snow and "snow" or "mixed", h = { 24, 36 }, under = 0.3, keep = function(x, z) return not clear(x, z) end })
		K.wood(9, 110, -220, 40, 90, { kind = snow and "snow" or "mixed", h = { 24, 36 }, under = 0.3, keep = function(x, z) return not clear(x, z) end })
	elseif env == "bridge" then
		-- a river across the road at z = -40, a stone bridge over it
		local RZ = -40
		S.P("River", Vector3.new(600, 0.4, 26), CFrame.new(at(0, -1.6, RZ)), Color3.fromRGB(62, 70, 66), Enum.Material.SmoothPlastic).Reflectance = 0.12
		for _, d in S.folder:GetChildren() do if d.Name == "GroundPatch" and math.abs(d.Position.Z - (O.Z + RZ)) < 16 then d:Destroy() end end
		for _, sx in { -1, 1 } do
			S.P("Parapet", Vector3.new(0.8, 1.2, 30), CFrame.new(at(sx * 5.6, 0.6, RZ)), Color3.fromRGB(150, 142, 128), Enum.Material.Cobblestone)
		end
		S.P("BridgeDeck", Vector3.new(10.4, 1.6, 30), CFrame.new(at(0, -0.75, RZ)), Color3.fromRGB(140, 132, 120), Enum.Material.Cobblestone)
		for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do if not (math.abs(sx * 18 - SX2) < 16 and math.abs(RZ + sz * 26 - SZ2) < 16) then pcall(S.house, CFrame.new(at(sx * 18, 0, RZ + sz * 26)) * A3(0, sx * 90, 0), 10, 8, 5, rng, { Ruined = rng:NextNumber() < 0.5 }) end end end
		K.wood(-120, -24, -220, 40, 40, { kind = snow and "snow" or "mixed", h = { 22, 32 } })
		K.wood(24, 120, -220, 40, 40, { kind = snow and "snow" or "mixed", h = { 22, 32 }, keep = function(x, z) return not clear(x, z) end })
	else
		-- field: hedges, a wood edge far down, the second target in a hedge corner
		K.hedge(at(-120, 0, -30), at(-9, 0, -30), { oaks = 0.2 })
		K.hedge(at(9, 0, -30), at(120, 0, -30), { oaks = 0.2 })
		K.hedge(at(-120, 0, -150), at(120, 0, -150), { oaks = 0.3 })
		K.wood(-130, 130, -240, -158, 60, { kind = snow and "snow" or "mixed", h = { 24, 34 } })
		if spec.Wheat then
			K.wheat(-100, -9, -145, -35, function(x, z) return x > -60 end, 2)
			K.wheat(9, 100, -145, -35, function(x, z) return x < 60 and not clear(x, z) end, 2)
		end
	end
	if spec.Lake then
		S.P("Lake", Vector3.new(900, 0.3, 300), CFrame.new(at(0, -0.1, -420)), Color3.fromRGB(110, 120, 124), Enum.Material.SmoothPlastic).Reflectance = 0.2
	end
	if spec.Teeth then
		-- the dragon's teeth of the Siegfried Line across the field, the road through a gap
		local TM = Instance.new("Model"); TM.Name = "Teeth"
		for row = 0, 2 do
			for x = -58, 58, 3.4 do
				if math.abs(x) > 11 then
					-- each tooth a truncated concrete pyramid (Hoeckerhindernis), taller towards the back rows
					local h = 1.4 + row * 0.35
					local b, t = 2.2, 0.7
					local w = (b - t) / 2
					local c0 = CFrame.new(at(x + (row % 2) * 1.5, h / 2, -52 - row * 2.6))
					local col = Color3.fromRGB(176, 172, 162):Lerp(Color3.fromRGB(120, 116, 104), rng:NextNumber(0, 0.3))
					for i = -1, 3 do
						local yaw = CFrame.Angles(0, math.rad(90 * i), 0)
						for _, d in (i < 0) and { { "Part", Vector3.new(t, h, t), CFrame.new() } } or { { "WedgePart", Vector3.new(t, h, w), CFrame.new(0, 0, -(t / 2 + w / 2)) }, { "CornerWedgePart", Vector3.new(w, h, w), CFrame.new(t / 2 + w / 2, 0, -(t / 2 + w / 2)) * CFrame.Angles(0, math.pi, 0) } } do
							local q = Instance.new(d[1]); q.Name = "Tooth"; q.Anchored = true; q.CanCollide = false; q.CanQuery = false
							q.Size = d[2]; q.CFrame = c0 * yaw * d[3]; q.Color = col; q.Material = Enum.Material.Concrete; q.Parent = TM
						end
					end
				end
			end
		end
		TM.Parent = S.folder
	end
	K.battlefield({ At = at(0, 0, -60), R0 = 8, R1 = 90, Craters = 10, Debris = 20, Columns = 4, Dir = Vector3.new(0, 0, -1),
		Barrage = { Min = 3, Max = 7, Vol = 0.4 }, Tracers = true, Snow = snow,
		Keep = function(p) local x, z = p.X - O.X, p.Z - O.Z; return not clear(x, z) and math.abs(x) > 8 end })
	K.horizon(GROUND, snow and Enum.Material.Snow or Enum.Material.Grass, 0, { HR0 = 400, HR1 = 600, FarmN = 2 })

	-- the second target
	local SP2 = at(SX2, 0, SZ2)
	local second = spec.Second or { Id = "Gun" }
	local T2, building = nil, {}
	if second.Id == "Building" or second.Id == "Bunker" then
		local before = {}
		for _, c in S.folder:GetChildren() do before[c] = true end
		if second.Id == "Bunker" then
			S.P("Bunker", Vector3.new(9, 4, 8), CFrame.new(SP2 + Vector3.new(0, 2, 0)), Color3.fromRGB(150, 146, 136), Enum.Material.Concrete)
			S.P("BunkerTop", Vector3.new(10, 1, 9), CFrame.new(SP2 + Vector3.new(0, 4.5, 0)), Color3.fromRGB(110, 118, 80), Enum.Material.Grass)
			S.P("Embrasure", Vector3.new(3, 0.7, 0.2), CFrame.lookAt(SP2 + Vector3.new(0, 2.6, 0), at(0, 2.6, 0)) * CFrame.new(0, 0, -4.05), Color3.fromRGB(14, 14, 14), Enum.Material.SmoothPlastic)
		else
			pcall(S.house, CFrame.lookAt(SP2, at(0, 0, SZ2)), 11, 9, 7, rng, { Wall = Color3.fromRGB(176, 164, 144), Roof = Color3.fromRGB(116, 76, 60) })
		end
		for _, c in S.folder:GetChildren() do if not before[c] and c:IsA("BasePart") then table.insert(building, c) end end
	elseif second.Id == "Gun" then
		pcall(S.gunPit, CFrame.lookAt(SP2, at(0, 0, SZ2 + 20)), rng)
	else
		T2 = S.tank(second.Id, CFrame.lookAt(SP2, at(2, 0, SZ2 + 34)))
		if T2 then T2.__eng = {} end
	end
	local function m2() if T2 then return select(1, T2.muzzle(T2.Turret)) end; return SP2 + (at(0, 0, SZ2 + 20) - SP2).Unit * 3 + Vector3.new(0, 1.8, 0) end

	-- ================================ TANKS ================================
	local path, PL = E.path({ at(-1, 0, 40), at(0, 0, 10), at(0, 0, -30), at(3, 0, -48), at(SX2 - 7, 0, SZ2 + 10) })
	local T = S.tank(spec.Hero, path(0))
	if not T then return end
	local drv = K.drive(T, path, 0)
	drv.want = 0
	local first = spec.First or { Id = "PzIVH", Cal = 75 }
	local P1P = at(-6, 0, -125)
	local T1
	if first.Id == "Gun" then pcall(S.gunPit, CFrame.lookAt(P1P, P1P + Vector3.new(0.15, 0, 1)), rng) else T1 = S.tank(first.Id, CFrame.lookAt(P1P, P1P + Vector3.new(0.15, 0, 1))) end
	if T1 then T1.__eng = {} end
	local function m1() return T1 and select(1, T1.muzzle(T1.Turret)) or P1P + Vector3.new(0, 2, 0) end
	local CAL = spec.Cal or 85
	local LN = spec.Lines or {}
	local say = K.voices({
		hit = { "GUNNER", LN.hit or "Hit! It didn't go through!" },
		go = { "COMMANDER", LN.go or "Driver, forward. Don't stop." },
		first = { "COMMANDER", LN.first or "Tank, twelve o'clock. Fire!" },
		second = { "DRIVER", LN.second or "Gun - on the right!" },
		smash = { "COMMANDER", LN.smash or "Straight through it!" },
	}, {})
	local function aimAt(V, fallback) return V and (V.Base * CFrame.new(0, V.Size.Y * 0.45, 0)).Position or fallback end

	-- the hero's shot at a target: tracer, then a kill (tank), a collapse (building/bunker) or a gun pit blown
	local function shoot(target, V, isBuilding)
		K.fire(T, CAL, { K = math.clamp(CAL / 70, 1, 2.2), Boom = CAL >= 120 })
		local mp = T.muzzle(T.Turret)
		SCN.spawn(function()
			S.tracer(mp, target, Color3.fromRGB(255, 160, 90), CAL >= 140 and 400 or 750, 0.32)
			if V then
				pcall(K.penetrate, V, mp); S.wait(0.35); K.kill(V)
			elseif isBuilding then
				S.bigBlast(target, spec.HE and 1.6 or 1, Color3.fromRGB(150, 140, 124))
				S.sound(SND.Crumble, target, 1, 0.9, false, 300)
				S.debris(target, 30, Color3.fromRGB(150, 140, 124), Enum.Material.Concrete, 40, 1.4, 2.4)
				-- it comes down: every part of it drops and tumbles into a heap
				for _, p in building do
					if p.Parent then
						local v = (p.Position - target) * rng:NextNumber(0.3, 0.9) + Vector3.new(0, rng:NextNumber(2, 8), 0)
						local sp = Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(-2, 2), rng:NextNumber(-2, 2))
						local pos, rot, t, rest = p.Position, p.CFrame.Rotation, 0, false
						S.every(function(dt)
							if rest or not p.Parent then return end
							t += dt
							v += Vector3.new(0, -50 * dt, 0); pos += v * dt
							rot = CFrame.Angles(sp.X * dt, sp.Y * dt, sp.Z * dt) * rot
							local floor = O.Y + math.min(p.Size.X, p.Size.Y, p.Size.Z) / 2
							if pos.Y < floor then
								-- (lies flat on its broadest face, never stood on an edge)
								local sz = p.Size
								local _, yaw = rot:ToEulerAnglesYXZ()
								if sz.X <= sz.Y and sz.X <= sz.Z then rot = CFrame.Angles(0, yaw, math.rad(90))
								elseif sz.Z <= sz.X and sz.Z <= sz.Y then rot = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(90), 0, 0)
								else rot = CFrame.Angles(0, yaw, 0) end
								pos = Vector3.new(pos.X, floor + rng:NextNumber(0, 0.5), pos.Z); rest = true
							end
							p.CFrame = CFrame.new(pos) * rot
						end)
					end
				end
				S.smoke(target, 40, 6, Color3.fromRGB(160, 150, 136), 4, 8, Vector3.yAxis, 120)
			else
				S.bigBlast(target, 0.9, DIRT)
				S.debris(target, 16, Color3.fromRGB(90, 86, 80), Enum.Material.Metal, 34, 1.2, 1.4)
			end
		end)
	end

	-- ================================ 1. (0-5) OUT OF THE SMOKE ================================
	local c0 = at(5, 1.4, -18)
	S.fov(50)
	S.focus(26, 30)
	S.camCF = CFrame.lookAt(c0, at(0, 3, 22))
	S.unblack(0.8)
	if spec.WhatIf then
		K.card({ "WHAT IF...", spec.WhatIf }, 2.8)
		SCN.delay(3.0, function() if S.folder.Parent then K.card(spec.Card, 2.8) end end)
	else
		K.card(spec.Card, 3.2)
	end
	for k = -2, 2 do S.smoke(at(k * 4 + rng:NextNumber(-1, 1), 1.2, 16 + rng:NextNumber(-3, 3)), 8, 2.6, snow and Color3.fromRGB(196, 198, 206) or Color3.fromRGB(150, 144, 136), 1.4, 7, Vector3.new(0.3, 0.4, 0), 60) end
	drv.s = 4; drv.want = 2.8; drv.acc = 1.4
	local stopC = E.watch(c0, T, Vector3.new(0, T.Size.Y * 0.55, 0))
	S.wait(1.6)
	E.gunFlash(m1(), (T.Base.Position - m1()).Unit, 0.8, first.Cal, T1)
	K.bounce(T, m1(), Vector3.new(0.4, T.Size.Y * 0.78, -T.Size.Z * 0.2), { Cal = first.Cal or 75, K = 0, Blast = false, Dent = true })
	S.wait(1.4)
	say("hit")
	S.wait(1.0)
	stopC()

	-- ================================ 2. (5-11) ALONGSIDE, UNDER FIRE ================================
	S.fov(44)
	S.focus(9, 7)
	local side = E.ride(T, Vector3.new(-T.Size.X * 1.5 - 1.5, 1.4, -T.Size.Z * 0.25), Vector3.new(0, T.Size.Y * 0.5, 1))
	say("go")
	local mgOn = true
	SCN.spawn(function()
		local mg = at(-14, 3.5, -40)
		while mgOn and S.folder.Parent do
			S.sound(SND.MG, mg, 0.5, 1.2, false, 120)
			for _ = 1, 9 do
				if not mgOn then break end
				local aim = (T.Base * CFrame.new(rng:NextNumber(-1.5, 1.5), rng:NextNumber(1, T.Size.Y * 0.9), rng:NextNumber(-3, 3))).Position
				SCN.spawn(S.tracer, mg, aim, Color3.fromRGB(255, 120, 80), 700, 0.12)
				SCN.delay(0.08, function() pcall(S.sparks, aim, (mg - aim).Unit, 6, 18) end)
				S.mgFlash(mg, (aim - mg).Unit, 0.5)
				task.wait(0.07)
			end
			task.wait(rng:NextNumber(0.4, 0.9))
		end
	end)
	-- (any secondary turrets swing round and rake the street ahead with their machine guns)
	for _, r in T.Subs or {} do
		SCN.spawn(function()
			local tgt = at(rng:NextNumber(-12, 12), 2, -60)
			K.traverse(T, tgt, 0.8, r)
			S.wait(0.8)
			for _ = 1, 3 do
				for _ = 1, 6 do
					local mp, dir = T.muzzle(r)
					S.mgFlash(mp, dir, 0.6)
					SCN.spawn(S.tracer, mp, mp + dir * 60 + Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(-1, 0.5), 0), Color3.fromRGB(255, 150, 90), 600, 0.12)
					S.wait(0.08)
				end
				S.sound(SND.MG, T.Base.Position, 0.5, 1.15, false, 100)
				S.wait(0.5)
			end
		end)
	end
	S.wait(1.2)
	E.gunFlash(m1(), (T.Base.Position - m1()).Unit, 0.8, first.Cal, T1)
	K.bounce(T, m1(), Vector3.new(-0.8, T.Size.Y * 0.4, -T.Size.Z * 0.46), { Cal = first.Cal or 75, K = 0, Blast = false, Dent = true })
	SCN.delay(0.9, function() local p = (T.Base * CFrame.new(-7, 0, -6)).Position; S.geyser(Vector3.new(p.X, O.Y, p.Z), DIRT, 1.1); S.sound(SND.Expl, p, 1, 1, false, 250) end)
	S.wait(1.6)
	E.gunFlash(m1(), (T.Base.Position - m1()).Unit, 0.8, first.Cal, T1)
	K.bounce(T, m1(), Vector3.new(0.9, T.Size.Y * 0.55, -T.Size.Z * 0.44), { Cal = first.Cal or 75, K = 0, Blast = false, Dent = true })
	S.wait(1.6)
	side()

	-- ================================ 3. (11-17) HALT, LAY, FIRE ================================
	drv.want = 0; drv.acc = 4
	say("first")
	S.fov(36)
	S.focus(60, 70)
	local ov = E.ride(T, Vector3.new(0.6, T.Size.Y + 2.4, T.Size.Z * 0.5 + 3.5), Vector3.new(-0.6, 1.4, -40))
	local a1 = aimAt(T1, P1P + Vector3.new(0, 2, 0))
	if T.Turret then K.traverse(T, a1, 0.6) end
	S.wait(2.0)
	shoot(a1, T1)
	S.wait(2.3)
	ov()

	-- ================================ 4. (17-25) THE SECOND: it fires, bounces; the hero goes at it ================================
	mgOn = false
	drv.s = PL - 34; drv.v = 2; drv.want = 2
	T.place(path(drv.s))
	local bp
	if building[1] then bp = at(SX2 - 15, 2.4, SZ2 - 12)
	elseif T2 then
		-- (over the enemy's engine deck, high enough to clear its turret, looking at the hero coming)
		local fwd = T2.Base.LookVector
		bp = SP2 - fwd * (T2.Size.Z * 0.5 + 5) + Vector3.new(0, T2.Size.Y + 1.4, 0) + T2.Base.RightVector * T2.Size.X * 0.7
	else bp = SP2 + Vector3.new(4, 3.2, -5) end
	local function look2() S.camCF = CFrame.lookAt(bp, T.Base.Position + Vector3.new(0, T.Size.Y * 0.5, 0)) end
	local stopB = S.every(look2)
	S.fov(48)
	S.focus(16, 16)
	say("second")
	S.wait(0.8)
	if not building[1] or second.Id == "Bunker" then
		E.gunFlash(m2(), (T.Base.Position - m2()).Unit, 0.9, second.Cal, T2)
		S.sound(SND.G75s, m2(), 1, 1, false, 200)
		K.bounce(T, m2(), Vector3.new(0.4, T.Size.Y * 0.8, -T.Size.Z * 0.18), { Cal = second.Cal or 75, K = 0, Blast = false, Dent = true })
	else
		-- (a building: an anti-tank rifle and an MG from its windows)
		local w = SP2 + Vector3.new(-3, 4, 4)
		for _ = 1, 3 do
			S.mgFlash(w, (T.Base.Position - w).Unit, 0.8)
			SCN.spawn(S.tracer, w, (T.Base * CFrame.new(0, T.Size.Y * 0.6, -T.Size.Z * 0.4)).Position, Color3.fromRGB(255, 140, 90), 600, 0.2)
			S.sound(SND.G37, w, 0.7, 1.1, false, 150)
			S.wait(0.35)
		end
	end
	S.wait(0.7)
	say("smash")
	drv.want = 4.5; drv.acc = 3
	local a2 = T2 and aimAt(T2, SP2) or (SP2 + Vector3.new(0, building[1] and 3 or 1.4, 0))
	if T.Turret then K.traverse(T, function() return a2 end, 0.7) end
	-- (fences, palings, teeth tops - anything small in its way goes flying)
	S.every(function()
		for _, p in S.folder:GetChildren() do
			if (p.Name == "Paling" or p.Name == "Rail" or p.Name == "ToothTop") and not p:GetAttribute("Down") then
				local l2 = T.Base:PointToObjectSpace(p.Position)
				if math.abs(l2.X) < T.Size.X / 2 + 0.4 and math.abs(l2.Z) < T.Size.Z / 2 then
					p:SetAttribute("Down", true)
					p.CFrame = CFrame.new(p.Position.X, O.Y + 0.1, p.Position.Z) * A3(90, rng:NextNumber(0, 180), 0)
					S.smoke(p.Position, 4, 0.6, DIRT, 2, 1, Vector3.yAxis, 70)
				end
			end
		end
	end)
	local tr = 0
	while drv.s < PL - 8 and tr < 3.0 do S.wait(0.05); tr += 0.05 end
	drv.want = 0; drv.acc = 6
	S.wait(0.5)
	shoot(a2, T2, building[1] ~= nil)
	S.wait(0.25)
	stopB()
	-- (cut: over the hero's shoulder at the target going up)
	local xp = (T.Base * CFrame.new(-T.Size.X - 1.2, T.Size.Y + 1.6, T.Size.Z * 0.5 + 4)).Position
	S.fov(50)
	S.focus(16, 20)
	S.camCF = CFrame.lookAt(xp, SP2 + Vector3.new(-2, 2.5, 0))
	S.wait(2.1)

	-- ================================ 5. (25-31) THE HERO ================================
	drv.want = 2.4; drv.acc = 2
	S.fov(46)
	S.focus(14, 30)
	local e0 = (T.Base * CFrame.new(-T.Size.X * 0.6, 1.0, -T.Size.Z * 0.5 - 7)).Position
	local stopE = S.every(function() S.camCF = CFrame.lookAt(e0, T.Base.Position + Vector3.new(0, T.Size.Y * 0.6, 0)) end)
	S.wait(1.0)
	K.card(spec.End, 3.0)
	S.wait(3.2)
	S.black(0.8)
	stopE()
	K.silence()
	S.wait(0.3)
end

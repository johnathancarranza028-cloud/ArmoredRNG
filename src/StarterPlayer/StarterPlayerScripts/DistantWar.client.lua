--[[
	DistantWar - the rest of the war, out past the edge of your battlefield, on your screen only:
	  * flak: barrages of black bursts hanging in the sky over the horizon (a flash, a puff, the thud
	    arriving later - sound travels), now and then right around a bomber formation
	  * bomber formations: a box of 9-15 bombers (yours and the enemy's, the types that front saw) droning across
	    the sky far off, the deep drone of their engines rolling in and out
	  * smoke: a few great columns from burning towns and fuel dumps on the horizon
	  * the rumble: distant artillery, booming somewhere off the map
	None of it can be reached or touches the battle; it all keeps well outside the battlefield (its furthest
	point + 300 studs out to ~1500) and moves with you from front to front.
]]
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local Defs = require(SQ:WaitForChild("AreaDefs"))
local S = require(SQ:WaitForChild("Support"))
local AudioMix = require(SQ:WaitForChild("AudioMix"))
local AF = SQ:WaitForChild("Aircraft")
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local BOOM = "rbxassetid://138278545827368"
local DRONE = "rbxassetid://7048400833"

local folder = Instance.new("Folder"); folder.Name = "DistantWar"; folder.Parent = workspace
local gen = 0
local C, R, GY = nil, 400, 0      -- the battlefield's middle, its reach, its ground height

local function anchor(p, life)
	local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false
	a.Transparency = 1; a.Size = Vector3.one * 0.2; a.CFrame = CFrame.new(p); a.Parent = folder
	if life then Debris:AddItem(a, life) end
	return a
end
-- a far-off sound: low, muffled (the highs don't carry), arriving after its travel time
local function farSound(id, p, v, pitch, cat, delay)
	task.delay(delay or 0, function()
		local a = anchor(p, 8)
		local s = Instance.new("Sound"); s.SoundId = id; s:SetAttribute("SndCat", cat or "Explosions"); s:SetAttribute("SndSelf", true)
		s.Volume = v * AudioMix.Get(cat or "Explosions"); s.PlaybackSpeed = pitch or 0.5
		s.RollOffMode = Enum.RollOffMode.InverseTapered; s.RollOffMinDistance = 250; s.RollOffMaxDistance = 4000
		local eq = Instance.new("EqualizerSoundEffect"); eq.HighGain = -40; eq.MidGain = -12; eq.LowGain = 4; eq.Parent = s
		s.Parent = a; s:Play()
	end)
end
local function camPos() local c = workspace.CurrentCamera; return c and c.CFrame.Position or Vector3.zero end
-- a spot out past the battlefield, in a random direction (dist from the middle), at height h above the ground
local function outside(minD, maxD, h)
	local a = math.random() * math.pi * 2
	local d = R + minD + math.random() * (maxD - minD)
	return C + Vector3.new(math.cos(a) * d, h, math.sin(a) * d), a
end

-- ---------- flak ----------
local function burst(p, big)
	local a = anchor(p, 14)
	local fl = Instance.new("PointLight"); fl.Color = Color3.fromRGB(255, 190, 110); fl.Range = big and 60 or 40; fl.Brightness = 6; fl.Parent = a
	task.delay(0.08, function() fl:Destroy() end)
	local f = Instance.new("Part"); f.Shape = Enum.PartType.Ball; f.Anchored = true; f.CanCollide = false; f.CanQuery = false; f.CanTouch = false
	f.Material = Enum.Material.Neon; f.Color = Color3.fromRGB(255, 205, 130); f.Size = Vector3.one * (big and 7 or 5); f.CFrame = CFrame.new(p)
	f.CastShadow = false; f.Parent = folder
	Debris:AddItem(f, 0.09)
	local e = Instance.new("ParticleEmitter"); e.Enabled = false; e.Texture = TEX_SMOKE
	e.Color = ColorSequence.new(Color3.fromRGB(28, 26, 24))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, big and 9 or 6), NumberSequenceKeypoint.new(1, big and 22 or 15) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(6, 10); e.Speed = NumberRange.new(0.5, 2); e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 1; e.LightEmission = 0; e.LightInfluence = 1; e.Parent = a
	e:Emit(big and 4 or 3)
	-- (the thud reaches you seconds later)
	local d = (p - camPos()).Magnitude
	farSound(BOOM, p, big and 1.6 or 1.1, 0.45 + math.random() * 0.12, "Explosions", d / 650)
end
local function barrage(around)
	-- a box barrage: 4-10 bursts a few seconds apart, scattered round one patch of sky
	local centre = around or outside(350, 1100, 220 + math.random() * 260)
	for k = 1, math.random(4, 10) do
		task.delay(k * (0.25 + math.random() * 0.9), function()
			burst(centre + Vector3.new((math.random() - 0.5) * 140, (math.random() - 0.5) * 60, (math.random() - 0.5) * 140), math.random() < 0.3)
		end)
	end
end

-- ---------- bomber formations ----------
local function formation(g)
	local d = Defs.Get(player:GetAttribute("Campaign") or player:GetAttribute("Area") or "")
	if not d then return end
	-- whose: yours or theirs
	local side = math.random() < 0.5 and d.Player or d.Enemy
	local fac = (S.BomberFaction and (S.BomberFaction[side] or S.BomberFaction[(side or ""):gsub("Winter", ""):gsub("DAK", "")])) or side
	local name = S.BomberFor and S.BomberFor(fac, d.Year, math.random() < 0.5 and "Heavy" or "Light")
	local src = name and AF:FindFirstChild(name)
	if not src then return end
	-- across the sky, far out: a straight line past the battlefield (never over it)
	local a = math.random() * math.pi * 2
	local off = R + 600 + math.random() * 700
	local mid = C + Vector3.new(math.cos(a) * off, 0, math.sin(a) * off)
	local dir = Vector3.new(-math.sin(a), 0, math.cos(a)) * (math.random() < 0.5 and 1 or -1)
	local alt = 380 + math.random() * 220
	local L = 2600
	local speed = 70
	local T = L / speed
	local n = math.random(9, 15)
	local planes = {}
	for k = 1, n do
		-- the combat box: vics of three, stepped back and stepped up / down
		local row, col = math.floor((k - 1) / 3), (k - 1) % 3
		local o = Vector3.new((col - 1) * 26 + (row % 2) * 8, ((row % 3) - 1) * 12, -row * 34 - (col == 1 and 0 or 14))
		local m = src:Clone()
		for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false; q.CastShadow = false end end
		m.Parent = folder
		-- (every part's place in the plane, kept: the whole box is moved in one bulk call)
		local piv = m:GetPivot()
		local parts, offs = {}, {}
		for _, q in m:GetDescendants() do if q:IsA("BasePart") then table.insert(parts, q); table.insert(offs, piv:ToObjectSpace(q.CFrame)) end end
		table.insert(planes, { M = m, O = o, P = parts, Off = offs })
	end
	local drone = Instance.new("Sound"); drone.SoundId = DRONE; drone.Looped = true; drone:SetAttribute("SndCat", "Aircraft"); drone:SetAttribute("SndSelf", true)
	drone.PlaybackSpeed = 0.55; drone.RollOffMode = Enum.RollOffMode.InverseTapered; drone.RollOffMinDistance = 300; drone.RollOffMaxDistance = 4000
	local eq = Instance.new("EqualizerSoundEffect"); eq.HighGain = -30; eq.MidGain = -6; eq.LowGain = 4; eq.Parent = drone
	local holder = anchor(mid)
	drone.Parent = holder; drone.Volume = 0; drone:Play()
	local t0 = os.clock()
	local nextFlak = os.clock() + 6
	while gen == g and os.clock() - t0 < T do
		local t = os.clock() - t0
		local p = mid + dir * (t * speed - L / 2) + Vector3.new(0, GY + alt, 0)
		local cf = CFrame.lookAt(p, p + dir)
		local allP, allCF = {}, {}
		for _, pl in planes do
			local pcf = cf * CFrame.new(pl.O + Vector3.new(0, math.sin(t * 0.7 + pl.O.X) * 0.8, 0))
			for i, q in pl.P do allP[#allP + 1] = q; allCF[#allCF + 1] = pcf * pl.Off[i] end
		end
		workspace:BulkMoveTo(allP, allCF, Enum.BulkMoveMode.FireCFrameChanged)
		holder.CFrame = CFrame.new(p)
		drone.Volume = 2.2 * AudioMix.Get("Aircraft") * math.clamp(math.min(t, T - t) / 8, 0, 1)
		-- the flak comes up to meet them
		if os.clock() > nextFlak then
			nextFlak = os.clock() + 4 + math.random() * 6
			if math.random() < 0.7 then barrage(p + dir * 60 + Vector3.new(0, math.random(-20, 30), 0)) end
		end
		-- (a box over a thousand studs off: twenty moves a second look the same as every frame)
		task.wait(0.05)
	end
	for _, pl in planes do pl.M:Destroy() end
	holder:Destroy()
end

-- ---------- smoke on the horizon ----------
local function columns()
	for _ = 1, math.random(3, 5) do
		local p = outside(500, 1300, 0)
		p = Vector3.new(p.X, GY, p.Z)
		local a = anchor(p)
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE
		local dark = math.random() < 0.5
		e.Color = ColorSequence.new(dark and Color3.fromRGB(30, 28, 26) or Color3.fromRGB(70, 66, 60), Color3.fromRGB(110, 106, 100))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 30), NumberSequenceKeypoint.new(0.5, 70), NumberSequenceKeypoint.new(1, 120) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(22, 30); e.Rate = 0.7; e.Speed = NumberRange.new(10, 14)
		e.EmissionDirection = Enum.NormalId.Top; e.SpreadAngle = Vector2.new(8, 8)
		-- (the wind leans the column over)
		e.Acceleration = Vector3.new(2.5, 0.6, 1.2); e.Drag = 0.2; e.LightInfluence = 1
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-6, 6)
		-- (SmokeBudget: horizon scenery - always drawn, and never takes a battlefield smoke slot)
		e:SetAttribute("SBDecor", "Horizon")
		e.Parent = a
		-- (and at its foot, the fire's glow)
		local gl = Instance.new("PointLight"); gl.Color = Color3.fromRGB(255, 140, 60); gl.Range = 40; gl.Brightness = 2; gl.Parent = a
	end
end

-- ---------- the front you're on ----------
local function setup()
	gen += 1
	local g = gen
	folder:ClearAllChildren()
	local area = player:GetAttribute("Area")
	local A = area and workspace:FindFirstChild("Areas") and workspace.Areas:WaitForChild(area, 30)
	local Z = A and A:WaitForChild("Zones", 30)
	if not Z or gen ~= g then return end
	local c, n, lo = Vector3.zero, 0, math.huge
	for _, z in Z:GetChildren() do
		if z:IsA("Model") and z:GetAttribute("Id") then local p = z:GetPivot().Position; c += p; n += 1; lo = math.min(lo, p.Y) end
	end
	if n == 0 then return end
	c /= n
	local r = 0
	for _, z in Z:GetChildren() do
		if z:IsA("Model") and z:GetAttribute("Id") then local p = z:GetPivot().Position; r = math.max(r, Vector3.new(p.X - c.X, 0, p.Z - c.Z).Magnitude) end
	end
	C, R, GY = Vector3.new(c.X, 0, c.Z), r + 300, lo
	C = Vector3.new(C.X, GY, C.Z)
	local def = Defs.Get(player:GetAttribute("Campaign") or area)
	if def and def.Tutorial then return end
	if not (function() local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage"); return g and g:GetAttribute("Potato") end)() then columns() end
	-- the flak, the bombers, the guns: on their own clocks
	task.spawn(function()
		task.wait(4 + math.random() * 6)
		while gen == g do
			if not (function() local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage"); return g and g:GetAttribute("Potato") end)() then barrage() end
			task.wait(6 + math.random() * 14)
		end
	end)
	task.spawn(function()
		task.wait(20 + math.random() * 30)
		while gen == g do
			if not (function() local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage"); return g and g:GetAttribute("Potato") end)() then pcall(formation, g) end
			task.wait(50 + math.random() * 80)
		end
	end)
	task.spawn(function()
		while gen == g do
			task.wait(3 + math.random() * 9)
			-- a far battery firing: the booms rolling in off the map
			local p = outside(600, 1500, 0)
			for k = 1, math.random(1, 4) do farSound(BOOM, Vector3.new(p.X, GY, p.Z), 1.4, 0.32 + math.random() * 0.1, "Explosions", k * (0.3 + math.random() * 0.8)) end
		end
	end)
end
player:GetAttributeChangedSignal("Area"):Connect(function() task.delay(2, setup) end)
task.delay(5, setup)

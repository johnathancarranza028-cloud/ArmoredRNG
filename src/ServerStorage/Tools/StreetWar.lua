--[[
	StreetWar - battle damage for the streets of a city area: shell craters, burnt-out lorries / cars / a tram,
	Czech hedgehogs, leaning telegraph poles, broken lamps, burning ruins and smoke columns.
	EVERYTHING here is ghosted (CanCollide / CanQuery / CanTouch false): the nav-mesh and the hull / LOS
	checks see the streets exactly as before. Nothing is placed inside a TankNoGo footprint or near a flag.
	W.Run(areaName, opts)
]]
local RD = require(script.Parent.RuinDress)
local W = {}
local TEX = RD.TEX
local mk, ghost, card, flatCard, rayDown = RD.mk, RD.ghost, RD.card, RD.flatCard, RD.rayDown

local RUST = Color3.fromRGB(92, 56, 38)
local BURNT = Color3.fromRGB(46, 40, 36)
local ASH = Color3.fromRGB(84, 80, 74)
local DIRT = Color3.fromRGB(96, 80, 62)

local function P(parent, size, cf, color, mat, cls)
	local p = mk(cls or "Part", parent, size, cf, color, mat or Enum.Material.CorrodedMetal)
	ghost(p)
	return p
end
local function cyl(parent, r, len, cf, color, mat)
	local p = P(parent, Vector3.new(len, r * 2, r * 2), cf, color, mat)
	p.Shape = Enum.PartType.Cylinder
	return p
end
W.P = P; W.cyl = cyl

function W.Lorry(parent, base, rng)
	local m = Instance.new("Model"); m.Name = "Wreck_GAZAA"
	local tilt = base * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-4, 4)))
	local wheelR = 0.62
	for _, x in { -0.75, 0.75 } do P(m, Vector3.new(0.16, 0.28, 6.8), tilt * CFrame.new(x, wheelR + 0.2, 0), BURNT) end
	local missing = rng:NextInteger(1, 4)
	local k = 0
	for _, z in { -2.4, 2.0 } do
		for _, x in { -1.05, 1.05 } do
			k += 1
			if k ~= missing then
				local burnt = rng:NextNumber() < 0.6
				cyl(m, burnt and wheelR * 0.8 or wheelR, 0.34, tilt * CFrame.new(x, wheelR, z), burnt and RUST or Color3.fromRGB(28, 26, 24), burnt and Enum.Material.CorrodedMetal or Enum.Material.Rubber)
			end
		end
	end
	P(m, Vector3.new(1.2, 0.9, 1.5), tilt * CFrame.new(0, wheelR + 0.8, -2.7), RUST)
	P(m, Vector3.new(1.3, 1.0, 0.12), tilt * CFrame.new(0, wheelR + 0.75, -3.5), BURNT)
	local cz = -1.35
	P(m, Vector3.new(1.9, 0.12, 1.2), tilt * CFrame.new(0, wheelR + 0.42, cz), BURNT)
	P(m, Vector3.new(0.08, 1.2, 1.2), tilt * CFrame.new(-0.91, wheelR + 1.08, cz), RUST)
	P(m, Vector3.new(0.08, 1.2, 1.2), tilt * CFrame.new(0.91, wheelR + 1.08, cz), RUST)
	P(m, Vector3.new(1.9, 1.7, 0.1), tilt * CFrame.new(0, wheelR + 1.33, cz + 0.6), BURNT)
	P(m, Vector3.new(1.9, 0.12, 0.1), tilt * CFrame.new(0, wheelR + 1.7, cz - 0.6), RUST)
	if rng:NextNumber() < 0.5 then
		P(m, Vector3.new(1.9, 0.08, 1.3), tilt * CFrame.new(0, wheelR + 2.2, cz), RUST)
	end
	local bz = 1.35
	P(m, Vector3.new(2.1, 0.12, 3.6), tilt * CFrame.new(0, wheelR + 0.48, bz), BURNT, Enum.Material.Wood)
	for i = 1, 4 do
		if rng:NextNumber() < 0.65 then
			local pl = P(m, Vector3.new(0.08, 0.28, 3.6), tilt * CFrame.new(-1.02, wheelR + 0.7 + i * 0.3 - 0.3, bz), BURNT, Enum.Material.Wood)
			local dc = Instance.new("Texture"); dc.Texture = TEX.charwood; dc.Face = Enum.NormalId.Left; dc.StudsPerTileU = 2; dc.StudsPerTileV = 2; dc.Parent = pl
		end
		if rng:NextNumber() < 0.45 then P(m, Vector3.new(0.08, 0.28, 3.6), tilt * CFrame.new(1.02, wheelR + 0.7 + i * 0.3 - 0.3, bz), BURNT, Enum.Material.Wood) end
	end
	if rng:NextNumber() < 0.6 then
		P(m, Vector3.new(0.8, 0.6, 0.8), base * CFrame.new(rng:NextNumber(-1.6, 1.6), 0.3, 3.9) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), Color3.fromRGB(70, 58, 44), Enum.Material.WoodPlanks)
	end
	cyl(m, 0.3, 0.9, base * CFrame.new(rng:NextNumber(1.6, 1.9) * (rng:NextNumber() < 0.5 and -1 or 1), 0.45, rng:NextNumber(-2, 3)) * CFrame.Angles(0, rng:NextNumber(0, 3), math.rad(90)), RUST)
	m.Parent = parent
	return m
end

function W.Car(parent, base, rng)
	local m = Instance.new("Model"); m.Name = "Wreck_GAZM1"
	local tilt = base * CFrame.Angles(math.rad(rng:NextNumber(-3, 3)), 0, math.rad(rng:NextNumber(-5, 5)))
	for _, z in { -1.9, 1.7 } do for _, x in { -0.85, 0.85 } do cyl(m, 0.45, 0.28, tilt * CFrame.new(x, 0.42, z), RUST) end end
	P(m, Vector3.new(1.75, 0.55, 5.8), tilt * CFrame.new(0, 0.85, 0), RUST)
	P(m, Vector3.new(1.4, 0.45, 1.6), tilt * CFrame.new(0, 1.35, -2.0), BURNT)
	P(m, Vector3.new(1.6, 0.08, 2.4), tilt * CFrame.new(0, 1.95, 0.4), RUST)
	for _, x in { -0.75, 0.75 } do for _, z in { -0.75, 1.55 } do P(m, Vector3.new(0.1, 0.8, 0.1), tilt * CFrame.new(x, 1.52, z), BURNT) end end
	P(m, Vector3.new(1.5, 0.45, 1.4), tilt * CFrame.new(0, 1.35, 2.25), BURNT)
	m.Parent = parent
	return m
end

function W.Tram(parent, base, rng)
	local m = Instance.new("Model"); m.Name = "Wreck_Tram"
	local L, Wd = 13, 3.0
	local body = base * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-3, 3)))
	local cream, red = Color3.fromRGB(150, 140, 112), Color3.fromRGB(112, 46, 36)
	P(m, Vector3.new(Wd, 0.3, L), body * CFrame.new(0, 0.95, 0), BURNT)
	for _, z in { -3.5, 3.5 } do for _, x in { -1.1, 1.1 } do cyl(m, 0.5, 0.25, body * CFrame.new(x, 0.5, z), RUST) end end
	P(m, Vector3.new(Wd, 1.0, L), body * CFrame.new(0, 1.6, 0), red, Enum.Material.Metal)
	local n = 7
	for i = 0, n do
		local z = -L / 2 + 0.2 + i * (L - 0.4) / n
		for _, x in { -Wd / 2 + 0.06, Wd / 2 - 0.06 } do P(m, Vector3.new(0.12, 1.3, 0.18), body * CFrame.new(x, 2.85, z), cream, Enum.Material.Metal) end
	end
	P(m, Vector3.new(Wd, 0.1, L), body * CFrame.new(0, 2.15, 0), cream, Enum.Material.Metal)
	for i = 0, 5 do
		if rng:NextNumber() < 0.55 then P(m, Vector3.new(Wd + 0.2, 0.12, 1.9), body * CFrame.new(0, 3.56, -L / 2 + 1.2 + i * 2.15), BURNT) end
	end
	for _, z in { -L / 2 - 0.1, L / 2 + 0.1 } do P(m, Vector3.new(Wd, 1.3, 0.2), body * CFrame.new(0, 2.85, z), cream, Enum.Material.Metal) end
	cyl(m, 0.06, 5, base * CFrame.new(Wd, 0.1, rng:NextNumber(-3, 3)) * CFrame.Angles(0, math.rad(rng:NextNumber(60, 120)), 0), BURNT)
	m.Parent = parent
	return m
end

function W.Hedgehog(parent, base, rng)
	local m = Instance.new("Model"); m.Name = "Hedgehog"
	local c = base * CFrame.new(0, 0.82, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	local col = Color3.fromRGB(70, 62, 56)
	P(m, Vector3.new(0.14, 0.14, 2.3), c * CFrame.Angles(math.rad(45), 0, 0), col)
	P(m, Vector3.new(2.3, 0.14, 0.14), c * CFrame.new(0, 0, 0.15) * CFrame.Angles(0, 0, math.rad(45)), col)
	P(m, Vector3.new(0.14, 2.3, 0.14), c * CFrame.new(0.15, 0, 0) * CFrame.Angles(math.rad(45), 0, math.rad(90)), col)
	m.Parent = parent
	return m
end

function W.Pole(parent, base, rng)
	local m = Instance.new("Model"); m.Name = "Pole"
	local lean = base * CFrame.Angles(math.rad(rng:NextNumber(6, 22)), rng:NextNumber(0, 6.28), 0)
	local h = 9
	cyl(m, 0.17, h, lean * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(62, 50, 40), Enum.Material.Wood)
	P(m, Vector3.new(2.4, 0.18, 0.18), lean * CFrame.new(0, h - 0.6, 0.27), Color3.fromRGB(62, 50, 40), Enum.Material.Wood)
	for _, x in { -1, -0.4, 0.4, 1 } do P(m, Vector3.new(0.1, 0.18, 0.1), lean * CFrame.new(x, h - 0.42, 0.27), Color3.fromRGB(200, 200, 190), Enum.Material.SmoothPlastic) end
	local top = (lean * CFrame.new(1, h - 0.6, 0.27)).Position
	local foot = Vector3.new(top.X + rng:NextNumber(-1, 1), base.Position.Y + 0.05, top.Z + rng:NextNumber(-1, 1))
	local len = (top - foot).Magnitude
	P(m, Vector3.new(0.04, 0.04, len), CFrame.lookAt((top + foot) / 2, foot), Color3.fromRGB(30, 30, 30), Enum.Material.Metal)
	m.Parent = parent
	return m
end

function W.Lamp(parent, base, rng)
	local m = Instance.new("Model"); m.Name = "BrokenLamp"
	local col = Color3.fromRGB(40, 42, 40)
	cyl(m, 0.3, 0.6, base * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.Metal)
	local bend = base * CFrame.new(0, 0.6, 0) * CFrame.Angles(math.rad(rng:NextNumber(25, 70)), rng:NextNumber(0, 6.28), 0)
	cyl(m, 0.1, 5, bend * CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.Metal)
	P(m, Vector3.new(0.6, 0.5, 0.6), bend * CFrame.new(0, 5.25, 0), col, Enum.Material.Metal)
	m.Parent = parent
	return m
end

function W.Crater(parent, pos, r, rng)
	local m = Instance.new("Model"); m.Name = "ShellCrater"
	flatCard(m, pos + Vector3.new(0, 0.06, 0), r * 3.2, r * 3.2, TEX.scorch, 0.25, rng:NextNumber(0, 6.28))
	flatCard(m, pos + Vector3.new(0, 0.08, 0), r * 2, r * 2, TEX.crater, 0, rng:NextNumber(0, 6.28))
	local n = math.floor(r * 3.2)
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local rr = r * rng:NextNumber(0.92, 1.12)
		local w = 2 * math.pi * r / n * rng:NextNumber(1.0, 1.4)
		local h = rng:NextNumber(0.22, 0.5) * math.min(1.4, r / 3)
		local d = rng:NextNumber(0.8, 1.3) * math.min(1.5, r / 3)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = pos + out * rr + Vector3.new(0, h / 2, 0)
		local wdg = mk("WedgePart", m, Vector3.new(w, h, d), CFrame.lookAt(at, at + out), DIRT:Lerp(ASH, rng:NextNumber(0, 0.5)), Enum.Material.Ground)
		ghost(wdg); wdg.CastShadow = false
	end
	for i = 1, math.floor(r * 2.5) do
		local a = rng:NextNumber(0, 6.28)
		local rr = r * rng:NextNumber(1.25, 2.2)
		local s = rng:NextNumber(0.2, 0.5)
		local c = mk("Part", m, Vector3.new(s, s * 0.6, s * rng:NextNumber(0.8, 1.4)), CFrame.new(pos + Vector3.new(math.cos(a) * rr, s * 0.3, math.sin(a) * rr)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
			rng:NextNumber() < 0.5 and Color3.fromRGB(90, 86, 80) or DIRT, rng:NextNumber() < 0.5 and Enum.Material.Cobblestone or Enum.Material.Ground)
		ghost(c); c.CastShadow = false
	end
	m.Parent = parent
	return m
end

local CS = game:GetService("CollectionService")
function W.Fire(parent, pos, scale, rng, smokeH)
	local m = Instance.new("Model"); m.Name = "Fire"
	local src = mk("Part", m, Vector3.new(1.5 * scale, 0.2, 1.5 * scale), CFrame.new(pos + Vector3.new(0, 0.1, 0)), BURNT)
	src.Transparency = 1; ghost(src); src.Name = "FireSource"
	local fl = Instance.new("ParticleEmitter"); fl.Name = "Flames"
	fl.Texture = "rbxasset://textures/particles/fire_main.dds"
	fl.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 120)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 120, 40)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 40, 20)) })
	fl.LightEmission = 1; fl.LightInfluence = 0
	fl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4 * scale), NumberSequenceKeypoint.new(0.6, 1.0 * scale), NumberSequenceKeypoint.new(1, 0.2) })
	fl.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) })
	fl.Lifetime = NumberRange.new(0.6, 1.1); fl.Rate = 22 * scale; fl.Speed = NumberRange.new(2, 4 * scale)
	fl.SpreadAngle = Vector2.new(12, 12); fl.Rotation = NumberRange.new(0, 360); fl.RotSpeed = NumberRange.new(-40, 40)
	fl.EmissionDirection = Enum.NormalId.Top; fl.Parent = src
	local sm = Instance.new("ParticleEmitter"); sm.Name = "Smoke"
	sm.Texture = "rbxasset://textures/particles/smoke_main.dds"
	sm.Color = ColorSequence.new(Color3.fromRGB(40, 38, 36), Color3.fromRGB(110, 106, 100))
	sm.LightInfluence = 0.6
	sm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5 * scale), NumberSequenceKeypoint.new(1, 7 * scale * (smokeH or 1)) })
	sm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) })
	sm.Lifetime = NumberRange.new(5 * (smokeH or 1), 8 * (smokeH or 1)); sm.Rate = 5 * scale; sm.Speed = NumberRange.new(3, 5)
	sm.Acceleration = Vector3.new(1.2, 0.4, 0.5); sm.Rotation = NumberRange.new(0, 360); sm.RotSpeed = NumberRange.new(-15, 15)
	sm.SpreadAngle = Vector2.new(8, 8); sm.EmissionDirection = Enum.NormalId.Top; sm.Parent = src
	local em = Instance.new("ParticleEmitter"); em.Name = "Embers"
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(Color3.fromRGB(255, 170, 60)); em.LightEmission = 1; em.LightInfluence = 0
	em.Size = NumberSequence.new(0.12); em.Lifetime = NumberRange.new(1.5, 3); em.Rate = 6 * scale
	em.Speed = NumberRange.new(3, 7); em.SpreadAngle = Vector2.new(30, 30); em.Acceleration = Vector3.new(0.8, 1, 0.3)
	em.EmissionDirection = Enum.NormalId.Top; em.Parent = src
	local lt = Instance.new("PointLight"); lt.Color = Color3.fromRGB(255, 140, 60); lt.Range = 12 + 6 * scale; lt.Brightness = 2.2; lt.Shadows = false
	lt.Parent = src
	CS:AddTag(lt, "FireLight")
	for i = 1, 4 + math.floor(scale * 3) do
		local a = rng:NextNumber(0, 6.28)
		local len = rng:NextNumber(1.2, 2.6) * scale
		local c = CFrame.new(pos + Vector3.new(math.cos(a) * 0.5 * scale, 0.16 + i * 0.3, math.sin(a) * 0.5 * scale)) * CFrame.Angles(0, a + rng:NextNumber(-0.5, 0.5), math.rad(rng:NextNumber(-12, 12)))
		local b = mk("Part", m, Vector3.new(len, 0.28, 0.28), c, BURNT, Enum.Material.Wood)
		ghost(b)
		local tx = Instance.new("Texture"); tx.Texture = TEX.charwood; tx.Face = Enum.NormalId.Top; tx.StudsPerTileU = 2; tx.StudsPerTileV = 2; tx.Parent = b
	end
	flatCard(m, pos + Vector3.new(0, 0.03, 0), 4 * scale, 4 * scale, TEX.scorch, 0, rng:NextNumber(0, 6.28))
	m.Parent = parent
	return m
end

function W.SmokeColumn(parent, pos, scale)
	local src = mk("Part", parent, Vector3.new(4, 0.2, 4), CFrame.new(pos), BURNT)
	src.Transparency = 1; ghost(src); src.Name = "SmokeColumn"
	local sm = Instance.new("ParticleEmitter")
	sm.Texture = "rbxasset://textures/particles/smoke_main.dds"
	sm.Color = ColorSequence.new(Color3.fromRGB(24, 22, 20), Color3.fromRGB(90, 86, 82))
	sm.LightInfluence = 0.5
	sm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5 * scale), NumberSequenceKeypoint.new(1, 30 * scale) })
	sm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) })
	sm.Lifetime = NumberRange.new(14, 20); sm.Rate = 3; sm.Speed = NumberRange.new(5, 8)
	sm.Acceleration = Vector3.new(1.6, 0.3, 0.8); sm.Rotation = NumberRange.new(0, 360); sm.RotSpeed = NumberRange.new(-6, 6)
	sm.SpreadAngle = Vector2.new(6, 6); sm.EmissionDirection = Enum.NormalId.Top
	sm.Parent = src
	return src
end

local function blockers(area)
	local boxes = {}
	for _, b in area.TankNoGo:GetChildren() do if b:IsA("BasePart") then table.insert(boxes, b) end end
	local flags = {}
	for _, z in area.Zones:GetDescendants() do if z:IsA("BasePart") then table.insert(flags, z.Position) end end
	return boxes, flags
end
local function free(p, boxes, flags, pad, flagPad, taken)
	for _, b in boxes do
		local l = b.CFrame:PointToObjectSpace(p)
		if math.abs(l.X) < b.Size.X / 2 + pad and math.abs(l.Z) < b.Size.Z / 2 + pad then return false end
	end
	for _, f in flags do if (Vector3.new(f.X, p.Y, f.Z) - p).Magnitude < flagPad then return false end end
	for _, t in taken do if (t[1] - p).Magnitude < t[2] + pad then return false end end
	return true
end
W.free = free; W.blockers = blockers

function W.Run(areaName, opts)
	local area = workspace.Areas[areaName]
	opts = opts or {}
	local rng = Random.new(opts.Seed or 1942)
	local old = area:FindFirstChild("WarDressing"); if old then old:Destroy() end
	local root = Instance.new("Folder"); root.Name = "WarDressing"
	local boxes, flags = blockers(area)
	local ground = { area.Ground, workspace.Terrain }
	local bmin, bmax = opts.Min, opts.Max
	local roads = {}
	for _, r in area.Ground:GetChildren() do
		if r.Name == "Road" and r:IsA("BasePart") then
			local p = r.Position
			if not bmin or (p.X > bmin.X and p.X < bmax.X and p.Z > bmin.Z and p.Z < bmax.Z) then table.insert(roads, r) end
		end
	end
	local taken = {}
	local function onRoad(edge)
		for _ = 1, 40 do
			local r = roads[rng:NextInteger(1, #roads)]
			local hw = r.Size.X / 2
			local lx = edge and (rng:NextNumber() < 0.5 and -1 or 1) * (hw - edge) or rng:NextNumber(-hw + 1.5, hw - 1.5)
			local lz = rng:NextNumber(-r.Size.Z / 2 + 4, r.Size.Z / 2 - 4)
			local p = r.CFrame:PointToWorldSpace(Vector3.new(lx, 0, lz))
			if not bmin or (p.X > bmin.X and p.X < bmax.X and p.Z > bmin.Z and p.Z < bmax.Z) then
				local hit = rayDown(p + Vector3.new(0, 10, 0), ground, 30)
				if hit then return hit.Position, r, lx end
			end
		end
	end
	local counts = { craters = 0, wrecks = 0, hedgehogs = 0, poles = 0, lamps = 0 }
	for i = 1, opts.Craters or 26 do
		local p = onRoad()
		local r = rng:NextNumber(1.8, 3.6)
		if p and free(p, boxes, flags, 1, 9, taken) then
			W.Crater(root, p, r, rng); table.insert(taken, { p, r * 1.6 }); counts.craters += 1
		end
		if i % 6 == 0 then task.wait() end
	end
	local kinds = { W.Lorry, W.Lorry, W.Car, W.Lorry, W.Car, W.Lorry, W.Car }
	for i = 1, opts.Wrecks or 7 do
		local p, r, lx = onRoad(1.6)
		if p and free(p, boxes, flags, 1.5, 12, taken) then
			local dir = r.CFrame.LookVector * (rng:NextNumber() < 0.5 and 1 or -1)
			local base = CFrame.lookAt(p, p + dir) * CFrame.Angles(0, math.rad(rng:NextNumber(-12, 12)), 0)
			kinds[(i - 1) % #kinds + 1](root, base, rng)
			table.insert(taken, { p, 5 }); counts.wrecks += 1
		end
	end
	if opts.Tram then
		for _ = 1, 30 do
			local p, r = onRoad(2.2)
			if p and r.Size.X >= 12 and free(p, boxes, flags, 2, 14, taken) then
				W.Tram(root, CFrame.lookAt(p, p + r.CFrame.LookVector) * CFrame.Angles(0, math.rad(rng:NextNumber(-10, 10)), 0), rng)
				table.insert(taken, { p, 8 }); counts.wrecks += 1
				break
			end
		end
	end
	for i = 1, opts.Hedgehogs or 6 do
		local p, r, lx = onRoad(1.4)
		if p and free(p, boxes, flags, 1, 10, taken) then
			for k = 0, rng:NextInteger(1, 3) do
				local q = p + r.CFrame.LookVector * (k * 2.6)
				local hit = rayDown(q + Vector3.new(0, 10, 0), ground, 30)
				if hit then W.Hedgehog(root, CFrame.new(hit.Position), rng); counts.hedgehogs += 1 end
			end
			table.insert(taken, { p, 6 })
		end
	end
	for i = 1, opts.Poles or 10 do
		local p, r = onRoad(0.5)
		if p and free(p, boxes, flags, 0.5, 8, taken) then W.Pole(root, CFrame.new(p), rng); table.insert(taken, { p, 2 }); counts.poles += 1 end
	end
	for i = 1, opts.Lamps or 8 do
		local p, r = onRoad(0.6)
		if p and free(p, boxes, flags, 0.5, 8, taken) then W.Lamp(root, CFrame.new(p), rng); table.insert(taken, { p, 2 }); counts.lamps += 1 end
	end
	root.Parent = area
	return counts, root
end

return W

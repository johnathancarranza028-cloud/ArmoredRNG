--[[
	TankDeath — what a knocked-out tank looks like (friendly and enemy alike).
	  Wreck(u, Battle, opts)
	    · the paint burns off: every part goes charred black-brown with rusty, uneven patches, textures gone
	    · fire in the hull and a column of black smoke
	    · opts.AmmoRack: the ammunition goes up — a fireball, a jet of flame out of the hatches, the turret
	      is blown off its ring and thrown into the air, and the rounds keep cooking off for a few seconds
	      (a casemate gun - StuG, ISU-152, SU-76M: model attribute Casemate - has no turret to throw: fireball and
	      flames only, the gun stays where it was laid; owner 11 Dec 2026)
]]
local D = {}
local CHAR = Color3.fromRGB(32, 29, 26)
local RUST = Color3.fromRGB(96, 54, 30)
local ASH = Color3.fromRGB(70, 66, 60)

-- the burn spreads: out from the fire over the hull, plate by plate. Each part first blisters and darkens (its
-- paint still on, tinted down), then a second or two later the paint is gone and it's soot-black steel.
-- Over `dur` seconds in all - a tank burning, not a switch flipped to black.
local function burnPaint(model, from, dur)
	local rng = Random.new()
	dur = dur or 15
	local list, far = {}, 0.01
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local d = (p.Position - from).Magnitude
			far = math.max(far, d)
			table.insert(list, { p, d })
		end
	end
	local function final(p)
		if not p.Parent then return end
		for _, c in p:GetChildren() do if c:IsA("SurfaceAppearance") or c:IsA("Decal") or c:IsA("Texture") then c:Destroy() end end
		if p:IsA("MeshPart") then pcall(function() p.TextureID = "" end) end
		-- soot-black steel, only a hint of brown where the paint blistered, a little grey ash
		-- (owner: burnt wrecks must NOT go rust-orange - under a warm sky CorrodedMetal reads as bright rust)
		local r = rng:NextNumber()
		local c = CHAR:Lerp(RUST, r < 0.15 and rng:NextNumber(0.15, 0.35) or rng:NextNumber(0, 0.08))
		if r > 0.88 then c = c:Lerp(ASH, 0.4) end
		p.Color = c
		p.Material = Enum.Material.Slate; p.Reflectance = 0
	end
	for _, e in list do
		local p = e[1]
		local t0 = (e[2] / far) ^ 0.8 * dur * 0.85 + rng:NextNumber(0, dur * 0.12)
		task.delay(t0, function()
			if not p.Parent then return end
			-- blistering: darker, the paint still there under the soot
			p.Color = p.Color:Lerp(CHAR, 0.5)
			for _, c in p:GetChildren() do
				if c:IsA("SurfaceAppearance") then pcall(function() c.Color = Color3.fromRGB(120, 104, 92) end)
				elseif c:IsA("Decal") or c:IsA("Texture") then pcall(function() c.Color3 = Color3.fromRGB(100, 90, 80) end) end
			end
			task.delay(1.2 + rng:NextNumber(0, 1.6), function() final(p) end)
		end)
	end
end

-- Wreck fires burn out: a battlefield of wrecks that all smoked forever dragged frame rates down.
-- Fire for ~14 s, then smaller, out at ~40 s; the smoke thins and is gone by ~75 s. Only the newest
-- MAX_BURNING wrecks smoke at all - an older one stops the moment a new tank brews up.
local MAX_BURNING = 5
local burning = {}
local function douse(rec)
	for _, i in rec do if i.Parent then i:Destroy() end end
	table.clear(rec)
end
local function fireAndSmoke(u)
	local root = u.Root or u.Model:FindFirstChild("Root")
	if not root then return end
	local fire = Instance.new("Fire"); fire.Size = 5; fire.Heat = 9; fire.Color = Color3.fromRGB(255, 120, 40); fire.SecondaryColor = Color3.fromRGB(255, 200, 80)
	fire.Parent = root
	local smoke = Instance.new("Smoke"); smoke.Color = Color3.fromRGB(24, 22, 20); smoke.Size = 5; smoke.RiseVelocity = 8; smoke.Opacity = 0.55
	smoke.Parent = root
	local rec = { fire, smoke }
	table.insert(burning, rec)
	while #burning > MAX_BURNING do douse(table.remove(burning, 1)) end
	task.delay(14, function() if fire.Parent then fire.Size = 2.5 end end)
	task.delay(40, function() if fire.Parent then fire:Destroy() end end)
	task.delay(45, function() if smoke.Parent then smoke.Opacity = 0.3; smoke.Size = 3.5 end end)
	task.delay(60, function() if smoke.Parent then smoke.Opacity = 0.12 end end)
	task.delay(75, function()
		douse(rec)
		local i = table.find(burning, rec); if i then table.remove(burning, i) end
	end)
end

-- turret off its ring and up into the air
local function throwTurret(u, dir)
	local m = u.Model
	local tur = m:FindFirstChild("Turret")
	local tb = tur and tur:FindFirstChild("TurretBase")
	if not tb then return end
	for _, j in m:GetDescendants() do
		if j:IsA("Motor6D") and j.Name == "TurretMotor" then j:Destroy() end
	end
	-- anything still holding the turret to the hull lets go
	for _, j in m:GetDescendants() do
		if (j:IsA("WeldConstraint") or j:IsA("Weld")) and j.Part0 and j.Part1 then
			local a, b = j.Part0:IsDescendantOf(tur), j.Part1:IsDescendantOf(tur)
			if a ~= b then j:Destroy() end
		end
	end
	for _, p in tur:GetDescendants() do
		if p:IsA("BasePart") then p.Anchored = false end
	end
	tb.Massless = false
	tb.CanCollide = true
	pcall(function() tb:SetNetworkOwner(nil) end)
	local side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 18
	local push = dir and Vector3.new(dir.X, 0, dir.Z) * 10 or Vector3.zero
	tb.AssemblyLinearVelocity = Vector3.new(0, 70 + math.random() * 25, 0) + side + push
	tb.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 9
end

function D.Wreck(u, Battle, opts)
	opts = opts or {}
	local m = u.Model
	if not m then return end
	local pos = u.Pos or (m.PrimaryPart and m.PrimaryPart.Position) or m:GetPivot().Position
	if opts.AmmoRack then
		m:SetAttribute("AmmoRacked", true)
		Battle.Fx("AmmoRack", pos + Vector3.new(0, 2.2, 0), m)
		Battle.Text(pos + Vector3.new(0, 6, 0), "AMMO RACK!", Color3.fromRGB(255, 90, 40))
		if not m:GetAttribute("Casemate") then throwTurret(u, opts.Dir) end
	else
		Battle.Fx("Explosion", pos + Vector3.new(0, 2, 0), Vector3.yAxis, 3.5)
	end
	-- (from where the fire is: the engine deck / the hatches; an ammo-rack fire goes through it much faster)
	local cf, size = m:GetBoundingBox()
	burnPaint(m, cf.Position + Vector3.new(0, size.Y * 0.4, 0), opts.AmmoRack and 6 or 15)
	fireAndSmoke(u)
end

return D

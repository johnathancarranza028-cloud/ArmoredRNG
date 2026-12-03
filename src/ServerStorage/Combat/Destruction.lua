--[[
	Destruction — what a shell does to whatever it hits.
	  Window glass  -> shatters, and the wall around it is blasted into a ragged gaping hole
	  Shell wall    -> a jagged hole is punched through
	  Interior      -> the floor around/above the blast collapses, furniture is thrown, positions there are lost
	  Solid blocks  -> scorch + chunks;  small props -> knocked flying;  ground -> crater
]]
local Debris = game:GetService("Debris")
local Battle = require(script.Parent.Battle)
local D = {}
local BUILDINGS = Battle.Area():FindFirstChild("Buildings")
workspace.Areas:GetAttributeChangedSignal("Active"):Connect(function() BUILDINGS = Battle.Area():FindFirstChild("Buildings") end)

local function buildingOf(p: Instance)
	local x = p
	while x and x.Parent ~= BUILDINGS do x = x.Parent end
	return x
end
local function chunks(pos: Vector3, normal: Vector3, color: Color3, mat: Enum.Material, n: number)
	for _ = 1, n do
		local s = math.random() * 0.45 + 0.2
		local c = Instance.new("Part"); c.Name = "Chunk"; c.Size = Vector3.new(s, s * 0.7, s * 0.9); c.Color = color; c.Material = mat
		c.CFrame = CFrame.new(pos + normal * 0.4) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		c.CollisionGroup = "Debris"; c.CanTouch = false; c.CanQuery = false
		c.Parent = workspace
		c.AssemblyLinearVelocity = normal * (math.random() * 12 + 6) + Vector3.new(math.random() * 8 - 4, math.random() * 7 + 3, math.random() * 8 - 4)
		c.AssemblyAngularVelocity = Vector3.new(math.random() * 10, math.random() * 10, math.random() * 10)
		Debris:AddItem(c, 7)
	end
end

-- punch a ragged hole of radius r through a wall slab
local function carve(wall: BasePart, center: Vector3, r: number)
	local cf, size = wall.CFrame, wall.Size
	local dims = { size.X, size.Y, size.Z }
	local thin = 1
	for i = 2, 3 do if dims[i] < dims[thin] then thin = i end end
	local A, B = (thin == 1) and 2 or 1, (thin == 3) and 2 or 3
	local lc = cf:PointToObjectSpace(center)
	local lv = { lc.X, lc.Y, lc.Z }
	local ca, cb = lv[A], lv[B]
	local sa, sb = dims[A], dims[B]
	local a0, a1 = math.max(-sa / 2, ca - r), math.min(sa / 2, ca + r)
	local b0, b1 = math.max(-sb / 2, cb - r), math.min(sb / 2, cb + r)
	if a0 >= a1 or b0 >= b1 then return false end
	local parent = wall.Parent
	local function piece(pa0, pa1, pb0, pb1)
		if pa1 - pa0 < 0.06 or pb1 - pb0 < 0.06 then return end
		local sz = { 0, 0, 0 }; sz[A] = pa1 - pa0; sz[B] = pb1 - pb0; sz[thin] = dims[thin]
		local off = { 0, 0, 0 }; off[A] = (pa0 + pa1) / 2; off[B] = (pb0 + pb1) / 2
		local p = wall:Clone()
		for _, c in p:GetChildren() do c:Destroy() end
		p.Size = Vector3.new(sz[1], sz[2], sz[3])
		p.CFrame = cf * CFrame.new(off[1], off[2], off[3])
		p.Parent = parent
	end
	piece(-sa / 2, a0, -sb / 2, sb / 2)
	piece(a1, sa / 2, -sb / 2, sb / 2)
	piece(a0, a1, -sb / 2, b0)
	piece(a0, a1, b1, sb / 2)
	-- ragged rim inside the square
	local step = 0.45
	local a = a0
	while a < a1 - 0.01 do
		local na = math.min(a + step, a1)
		local b = b0
		while b < b1 - 0.01 do
			local nb = math.min(b + step, b1)
			local dx, dy = (a + na) / 2 - ca, (b + nb) / 2 - cb
			if math.sqrt(dx * dx + dy * dy) > r * (0.68 + math.random() * 0.32) then piece(a, na, b, nb) end
			b = nb
		end
		a = na
	end
	local col, mat = wall.Color, wall.Material
	wall:Destroy()
	return true, col, mat
end
D.Carve = carve

local function carveAround(b: Instance, pos: Vector3, r: number, normal: Vector3)
	local shell = b:FindFirstChild("Shell")
	if not shell then return end
	local col, mat
	for _, w in shell:GetChildren() do
		if w:IsA("BasePart") and (w.Name == "Wall" or w.Name == "SnowCap") then
			-- distance from pos to the slab
			local lp = w.CFrame:PointToObjectSpace(pos)
			local h = w.Size / 2
			local q = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
			if (lp - q).Magnitude < r then
				local ok, c, m = carve(w, pos, r)
				if ok then col, mat = c, m end
			end
		end
	end
	if col then chunks(pos, normal, col, mat, 7) end
end

-- the floor around a blast inside a building gives way
local function collapse(b: Instance, pos: Vector3, power: number)
	local interior = b:FindFirstChild("Interior")
	if not interior then return end
	local fallen = {}
	for _, p in interior:GetChildren() do
		if p:IsA("BasePart") and p.Anchored then
			local top = p.Position.Y + p.Size.Y / 2
			local lp = p.CFrame:PointToObjectSpace(pos)
			local inside = math.abs(lp.X) < p.Size.X / 2 + 2 and math.abs(lp.Z) < p.Size.Z / 2 + 2
			if (p.Name == "Floor" or p.Name == "Stairs") and inside and top > pos.Y - 1.2 and top < pos.Y + 6.5 then
				p.Anchored = false; p.CollisionGroup = "Debris"
				p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.5
				table.insert(fallen, p)
			elseif p.Name ~= "Floor" and p.Name ~= "Floorboards" and (p.Position - pos).Magnitude < 3.5 * power then
				p.Anchored = false; p.CollisionGroup = "Debris"
				p.AssemblyLinearVelocity = ((p.Position - pos).Unit + Vector3.new(0, 0.6, 0)) * (10 + math.random() * 10)
				table.insert(fallen, p)
			end
		end
	end
	for s in Battle.Soldiers do
		if not s.Dead and s.Root then
			for _, f in fallen do
				if f.Name == "Floor" or f.Name == "Stairs" then
					local lp = f.CFrame:PointToObjectSpace(s.Root.Position)
					local top = f.Position.Y + f.Size.Y / 2
					if math.abs(lp.X) < f.Size.X / 2 + 0.5 and math.abs(lp.Z) < f.Size.Z / 2 + 0.5 and s.Root.Position.Y - top > -0.5 and s.Root.Position.Y - top < 3.5 then
						Battle.DamageSoldier(s, 150)
						break
					end
				end
			end
		end
	end
	-- positions standing on what fell are lost
	local nav = b:FindFirstChild("Nav")
	if nav then
		for _, n in nav:GetChildren() do
			for _, f in fallen do
				if f.Name == "Floor" or f.Name == "Stairs" then
					local lp = f.CFrame:PointToObjectSpace(n.Position)
					if math.abs(lp.X) < f.Size.X / 2 + 0.3 and math.abs(lp.Z) < f.Size.Z / 2 + 0.3 and math.abs(n.Position.Y - (f.Position.Y + f.Size.Y / 2)) < 1.5 then
						n:SetAttribute("Broken", true)
					end
				end
			end
		end
	end
	Battle.Fx("Collapse", pos)
	-- settle into static rubble after it lands
	task.delay(5, function()
		for _, f in fallen do
			if f.Parent then f.Anchored = true; f.CollisionGroup = "Default" end
		end
	end)
	b:SetAttribute("Damage", (b:GetAttribute("Damage") or 0) + 1)
end

function D.Hit(part: BasePart, pos: Vector3, normal: Vector3, dir: Vector3, power: number)
	if not part or not part.Parent then return end
	local b = buildingOf(part)
	if b then
		if part.Name == "Window" then
			Battle.Fx("Glass", part.Position, normal)
			local c = part.Position
			part:Destroy()
			-- tape and sill go with it
			for _, q in b:GetChildren() do
				if q:IsA("BasePart") and (q.Name == "Tape" or q.Name == "Sill") and (q.Position - c).Magnitude < 2.2 then q:Destroy() end
			end
			Battle.RefreshGlass()
			carveAround(b, c, 1.9 + 0.6 * power, normal)
			-- the shell carries on into the room
			collapse(b, c + dir.Unit * 2.5, power * 0.7)
		elseif part:IsDescendantOf(b:FindFirstChild("Shell") or b) and (part.Name == "Wall" or part.Name == "SnowCap" or part.Name == "Band") and part.Parent.Name == "Shell" then
			carveAround(b, pos, 1.3 + 0.6 * power, normal)
			if power >= 1 then collapse(b, pos + dir.Unit * 2.2, 0.7) end
			for _, q in b:GetChildren() do
				if q:IsA("BasePart") and (q.Name == "Tape" or q.Name == "Sill" or q.Name == "Window") and (q.Position - pos).Magnitude < 2.0 then q:Destroy() end
			end
		elseif b:FindFirstChild("Interior") and part:IsDescendantOf(b.Interior) then
			collapse(b, pos, power)
		else
			-- solid facade: scorch and chips
			local s = Instance.new("Part"); s.Name = "Scorch"; s.Anchored = true; s.CanCollide = false; s.CanQuery = false
			s.Shape = Enum.PartType.Cylinder; s.Size = Vector3.new(0.04, 1.6 * power, 1.6 * power)
			s.CFrame = CFrame.lookAt(pos + normal * 0.03, pos + normal * 2) * CFrame.Angles(0, math.rad(90), 0)
			s.Color = Color3.fromRGB(28, 26, 24); s.Transparency = 0.25; s.Parent = b
			chunks(pos, normal, part.Color, part.Material, 5)
		end
		return
	end
	-- burst inside a building (e.g. the shell struck a man at a window): the interior takes it
	for _, bb in BUILDINGS:GetChildren() do
		local pl = bb:FindFirstChild("Plinth")
		if pl and bb:FindFirstChild("Interior") then
			local lp = pl.CFrame:PointToObjectSpace(pos)
			if math.abs(lp.X) < pl.Size.X / 2 - 0.4 and math.abs(lp.Z) < pl.Size.Z / 2 - 0.4 and pos.Y > pl.Position.Y and pos.Y < pl.Position.Y + 32 then
				collapse(bb, pos, power)
				return
			end
		end
	end
	-- small props get knocked about
	if not part.Anchored then
		part.AssemblyLinearVelocity += dir.Unit * 20 + Vector3.new(0, 10, 0)
	elseif part.CollisionGroup == "Small" and part.Size.Magnitude < 5 then
		part.Anchored = false; part.CollisionGroup = "Debris"
		part.AssemblyLinearVelocity = dir.Unit * 18 + Vector3.new(0, 12, 0)
		Debris:AddItem(part, 12)
	elseif normal.Y > 0.7 then
		local c = Instance.new("Part"); c.Name = "Crater"; c.Anchored = true; c.CanCollide = false; c.CanQuery = false
		c.Shape = Enum.PartType.Cylinder; c.Size = Vector3.new(0.05, 2.4 * power, 2.4 * power)
		c.CFrame = CFrame.new(pos + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90))
		c.Color = Color3.fromRGB(40, 36, 32); c.Material = Enum.Material.Ground; c.Transparency = 0.15
		c.Parent = workspace
		Debris:AddItem(c, 90)
	end
end

return D

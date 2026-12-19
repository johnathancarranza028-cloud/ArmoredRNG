--[[
	GroundDetail — ground that reads as ground, not as flat discs and green balls.
	  GD.Craters(areaId)  every flat crater disc (AreaBuilder's "Crater", AreaDressing's "Crater" + its "Spoil" chips)
	                      becomes a shell hole: a raised lip of thrown-up earth all the way round (a ring of sloped
	                      wedges, inner and outer face), a scorched bowl inside, clods flung out over the outer slope.
	                      The lip is felt, not blocked: CanCollide off (PathfindingService routes straight through,
	                      nothing snags) but CanQuery on, so the tank's suspension rays ride up over the lip and the
	                      hull drops into the hole. Its colour and material come from the ground it was dug out of.
	  GD.Shrubs(areaId)   bushes built from stacked balls (BushDetail's shrubs, AreaDressing's bushes) become real
	                      shrub / fern meshes from Squads.CutsceneProps at the same spot and size (no collision).
	Both return a summary and are safe to run again.
]]
local GD = {}
local function rgbMul(c, k) return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1)) end

local function part(parent, name, size, cf, col, mat, class, shape)
	local p = Instance.new(class or "Part")
	p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false; p.CanTouch = false
	p.Parent = parent
	return p
end

-- one shell hole at ground point g (world), lip radius R, in colour col / material mat
function GD.Crater(parent, g: Vector3, R, col, mat, rng)
	local m = Instance.new("Model"); m.Name = "ShellCrater"
	local H = math.clamp(R * 0.32, 0.55, 1.2)
	local wi, wo = R * 0.5, R * 0.62
	local N = math.clamp(math.floor(2 * math.pi * R / 0.7), 16, 36)
	local lip = rgbMul(col, 0.86)
	local inner = rgbMul(col, 0.62)
	local rot = rng:NextNumber(0, math.pi * 2)
	for k = 0, N - 1 do
		local a = rot + k / N * math.pi * 2
		local f = CFrame.new(g) * CFrame.Angles(0, a, 0)
		local h = H * (1 + 0.12 * math.sin(a * 3 + rot) + rng:NextNumber(-0.04, 0.04))
		-- outer face: from the lip down to the untouched ground (unrotated wedge: high end toward +Z = inward)
		-- (each face is cut a little wider than its share of the ring so neighbours close up without a gap)
		local two = 2 * math.pi * (R + wo) / N * 1.04
		local o = part(m, "Lip", Vector3.new(two, h, wo), f * CFrame.new(0, h / 2, -(R + wo / 2)), lip:Lerp(col, rng:NextNumber(0, 0.12)), mat, "WedgePart")
		-- inner face: from the lip down into the hole (turned round: high end outward)
		local twi = 2 * math.pi * R / N * 1.04
		local i = part(m, "Lip", Vector3.new(twi, h, wi), f * CFrame.new(0, h / 2, -(R - wi / 2)) * CFrame.Angles(0, math.pi, 0), inner:Lerp(lip, rng:NextNumber(0.1, 0.2)), mat, "WedgePart")
		o.CanQuery = true; i.CanQuery = true
	end
	-- the scorched bowl floor
	local fl = part(m, "Floor", Vector3.new(0.06, (R - wi * 0.55) * 2, (R - wi * 0.55) * 2), CFrame.new(g + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90)), rgbMul(col, 0.45), Enum.Material.Ground, "Part", Enum.PartType.Cylinder)
	fl.CanQuery = false; fl.CastShadow = false
	-- clods and stones thrown out over the outer slope
	for k = 1, rng:NextInteger(4, 8) do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = R + wo * rng:NextNumber(0.6, 1.8)
		local s = rng:NextNumber(0.14, 0.36)
		local c = part(m, "Clod", Vector3.new(s * 1.3, s * 0.8, s), CFrame.new(g + Vector3.new(math.cos(a) * d, s * 0.3, math.sin(a) * d)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6), rng:NextNumber(-0.5, 0.5)), rgbMul(col, rng:NextNumber(0.6, 0.9)), mat)
		c.CanQuery = false; c.CastShadow = false
	end
	m:SetAttribute("R", R); m:SetAttribute("At", g)
	m.Parent = parent
	return m
end

function GD.Craters(id)
	local A = workspace.Areas:FindFirstChild(id)
	if not A then return id .. ": no area" end
	local D = A:FindFirstChild("Dressing") or Instance.new("Folder", A)
	D.Name = "Dressing"
	local holder = D:FindFirstChild("Craters") or Instance.new("Folder"); holder.Name = "Craters"; holder.Parent = D
	local rng = Random.new(#id * 4111)
	-- 1. collect the flat discs (and throw away the old spoil chips)
	local spots = {}
	local function take(p)
		if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
			table.insert(spots, { P = p.Position, R = math.max(p.Size.Y, p.Size.Z) / 2 })
			p:Destroy()
		end
	end
	for _, p in A.Ground:GetChildren() do if p.Name == "Crater" then take(p) end end
	-- (a re-run rebuilds the holes already made)
	for _, c in holder:GetChildren() do
		if c:GetAttribute("At") then table.insert(spots, { P = c:GetAttribute("At"), R = c:GetAttribute("R") / 0.95 }) end
		c:Destroy()
	end
	for _, p in D:GetChildren() do
		if p.Name == "Crater" then take(p) elseif p.Name == "Spoil" and p:IsA("BasePart") then p:Destroy() end
	end
	-- 2. one hole per spot (spots inside a bigger neighbour merge into it)
	table.sort(spots, function(a, b) return a.R > b.R end)
	local kept = {}
	for _, s in spots do
		local ok = true
		for _, k in kept do if (Vector3.new(s.P.X - k.P.X, 0, s.P.Z - k.P.Z)).Magnitude < (s.R + k.R) * 1.25 then ok = false break end end
		if ok then table.insert(kept, s) end
	end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { A.Ground, workspace.Terrain }
	local blockers = {}
	for _, n in { "Buildings", "Barricades", "TankNoGo" } do local f = A:FindFirstChild(n); if f then table.insert(blockers, f) end end
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = blockers
	local made, skipped = 0, 0
	for i, s in kept do
		local R = math.clamp(s.R * 0.95, 1.6, 4.2)
		local hit = workspace:Raycast(s.P + Vector3.new(0, 8, 0), Vector3.new(0, -20, 0), rp)
		local roadish = hit and hit.Instance:IsA("BasePart") and (hit.Instance.Name:find("Road") or hit.Instance.Name == "RunwayCap")
		local crowded = #workspace:GetPartBoundsInBox(CFrame.new(s.P + Vector3.new(0, 2, 0)), Vector3.new(R * 2.6, 3, R * 2.6), op) > 0
		if hit and not roadish and not crowded then
			local col, mat
			if hit.Instance == workspace.Terrain then
				mat = hit.Material; local ok, c = pcall(function() return workspace.Terrain:GetMaterialColor(hit.Material) end); col = ok and c or Color3.fromRGB(90, 80, 64)
				if mat == Enum.Material.LeafyGrass or mat == Enum.Material.Grass then mat = Enum.Material.Ground; col = rgbMul(col, 0.8) end
			else
				col, mat = hit.Instance.Color, hit.Instance.Material
				-- turf is torn open: the lip is the earth under it
				if mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass then col = col:Lerp(Color3.fromRGB(96, 78, 56), 0.55); mat = Enum.Material.Ground end
			end
			GD.Crater(holder, hit.Position, R, col, mat, rng)
			made += 1
		else
			skipped += 1
		end
		if i % 40 == 0 then task.wait() end
	end
	return string.format("%s: %d shell holes (%d discs merged, %d left out on roads / against buildings)", id, made, #spots - #kept, skipped)
end

-- ---------------- shrubs ----------------
local SHRUBS = { "Shrub1", "Shrub2", "Shrub3", "Shrub4", "Shrub5", "Shrub6", "Shrub7", "Fern1", "Fern2", "Fern3", "Plant1", "Plant2" }
local DRY = { "Shrub2", "Shrub4", "Shrub5", "Grass2", "Plant2" }       -- (Grass1 is in flower: not on a burnt island)
local function isBallBush(m)
	local balls, other = 0, 0
	for _, q in m:GetDescendants() do
		if q:IsA("Part") and q.Shape == Enum.PartType.Ball then balls += 1 elseif q:IsA("BasePart") then other += 1 end
	end
	return balls > 0 and balls >= other
end
function GD.Shrubs(id, opts)
	opts = opts or {}
	local A = workspace.Areas:FindFirstChild(id)
	if not A then return id .. ": no area" end
	local PR = game.ReplicatedStorage.Squads.CutsceneProps
	local pool = opts.Dry and DRY or SHRUBS
	local rng = Random.new(#id * 733)
	local list = {}
	for _, f in { A:FindFirstChild("Dressing"), A:FindFirstChild("Props"), A:FindFirstChild("Barricades"), A:FindFirstChild("Buildings") } do
		if f then
			for _, d in f:GetDescendants() do
				if d:IsA("Model") and (d.Name == "Shrub" or d.Name == "Bush") and isBallBush(d) then table.insert(list, d)
				-- (11 Dec 2026: hedgerow ball bushes are converted too; B.Hedge now builds real bocage, no balls)
				elseif d:IsA("Part") and d.Name == "Bush" and d.Shape == Enum.PartType.Ball then table.insert(list, d) end
			end
		end
	end
	local n = 0
	for i, old in list do
		local cf, size
		if old:IsA("Model") then cf, size = old:GetBoundingBox() else cf, size = old.CFrame, old.Size end
		local src = PR:FindFirstChild(pool[rng:NextInteger(1, #pool)])
		if src then
			local m = src:Clone(); m.Name = "Shrub"
			local _, s0 = m:GetBoundingBox()
			local want = math.clamp(size.Y * rng:NextNumber(1.05, 1.35), 1.4, 5)
			m:ScaleTo(m:GetScale() * want / math.max(0.1, s0.Y))
			m:PivotTo(m:GetPivot() * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			local c2, s2 = m:GetBoundingBox()
			local footY = cf.Position.Y - size.Y / 2
			m:PivotTo(m:GetPivot() + (Vector3.new(cf.Position.X, footY + s2.Y / 2 - 0.15, cf.Position.Z) - c2.Position))
			for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false; q.CastShadow = false end end
			for k, v in old:GetAttributes() do m:SetAttribute(k, v) end
			m.Parent = old.Parent
			old:Destroy()
			n += 1
		end
		if i % 60 == 0 then task.wait() end
	end
	return id .. ": " .. n .. " ball bushes -> mesh shrubs"
end

return GD

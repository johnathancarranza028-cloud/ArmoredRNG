local Kit = require(script.Parent.Kit)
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
-- this player's own copy of the map's buildings (nobody else sees what happens to it)
local BUILDINGS = Kit.Map("Buildings")
require(script.Parent.ZoneMap).Changed:Connect(function() BUILDINGS = Kit.Map("Buildings") end)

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
		c.Parent = Kit.Junk()
		pcall(function() c:SetNetworkOwner(Kit.Player) end)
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
				pcall(function() p:SetNetworkOwner(Kit.Player) end)
				table.insert(fallen, p)
			elseif p.Name ~= "Floor" and p.Name ~= "Floorboards" and (p.Position - pos).Magnitude < 3.5 * power then
				p.Anchored = false; p.CollisionGroup = "Debris"
				p.AssemblyLinearVelocity = ((p.Position - pos).Unit + Vector3.new(0, 0.6, 0)) * (10 + math.random() * 10)
				pcall(function() p:SetNetworkOwner(Kit.Player) end)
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
			if f.Parent then f.Anchored = true; f.CollisionGroup = Kit.R end
		end
	end)
	b:SetAttribute("Damage", (b:GetAttribute("Damage") or 0) + 1)
end

-- ---------- field cover: how many shell-hits each kind takes (a light gun does ~1, a big HE shell 1.5-2) ----------
-- Every map uses the same table, by the object's name; anything unnamed falls back on its material.
local COVER_FOLDERS = { Barricades = true, Props = true, Dressing = true, Nature = true }
local COVER_HP = {
	-- soft: one hit
	Bush = 0.5, Bale = 0.6, Haystack = 0.6, Wheat = 0.4, Chair = 0.4, Table = 0.6, Lantern = 0.3, Crate = 0.8, AmmoCrate = 0.8,
	Drum = 0.8, Firewood = 0.8, Tent = 0.8, Post = 0.8, Picket = 0.8, Rail = 0.8, Strand = 0.6, Crossarm = 0.6, StreetSign = 0.5,
	ShellingWarning = 0.5, Poster_Occupiers = 0.5, Leg = 0.8,
	-- sandbags: easy, one or two hits
	Sandbags = 1.5,
	-- trees, poles, light kit
	Tree = 1.4, Palm = 1.4, Pine = 1.6, Birch = 1.3, BareTree = 1.3, PalmStump = 1.0, TelegraphPole = 1.2, LampPost = 1.2,
	MorrisColumn = 2.5, Searchlight = 2, ParkedFighter = 2, WreckedFighter = 2, Windsock = 0.8,
	-- walls: harder
	Revet = 2.2, LogWall = 3, Rubble = 3, Chimney = 3, RuinWall = 4, AbandonedCar = 3, BurntTruck = 3, AAGun = 4,
	-- concrete & steel: hard
	Parapet = 5, Embrasure = 6, Hedgehog = 6, HedgehogProto = 6, BelgianGate = 8, Beam = 6, Tram = 7, Pillbox = 12, PillboxSnow = 12,
}
local MATERIAL_HP = {
	[Enum.Material.Grass] = 0.6, [Enum.Material.Fabric] = 1.5, [Enum.Material.Glass] = 0.4, [Enum.Material.Snow] = 1,
	[Enum.Material.Wood] = 2, [Enum.Material.WoodPlanks] = 1.5, [Enum.Material.Brick] = 4, [Enum.Material.Cobblestone] = 4,
	[Enum.Material.Concrete] = 6, [Enum.Material.Metal] = 5, [Enum.Material.CorrodedMetal] = 5, [Enum.Material.DiamondPlate] = 5,
}
-- ground marks, terrain features and big set pieces never break
local NOT_COVER = { Sea = true, Surf = true, LST = true, LandingCraft = true, RadioMast = true, Crater = true, Scorch = true,
	Spoil = true, TrackMark = true, Trench = true, Drift = true, SnowMound = true, Rocks = true, Debris = true }
D.COVER_HP = COVER_HP
local function own(p) pcall(function() p:SetNetworkOwner(Kit.Player) end) end
function D.HitCover(part: BasePart, pos: Vector3, normal: Vector3, dir: Vector3, power: number)
	local A = Battle.Area()
	if not A then return false end
	local function isCoverFolder(f) return f and f.Parent == A and COVER_FOLDERS[(f.Name:match("^(%a+)_%d+$") or f.Name)] end
	local m = part
	while m.Parent and not isCoverFolder(m.Parent) do
		m = m.Parent
		if m == A or m == workspace then return false end
	end
	if not m.Parent or NOT_COVER[m.Name] or m.Name:find("^Wreck") then return false end
	local size
	if m:IsA("Model") then local _, s = m:GetBoundingBox(); size = s else size = m.Size end
	if size.Magnitude > 90 then return false end
	local hp = m:GetAttribute("CoverHP")
	if hp == nil then
		hp = COVER_HP[m.Name] or MATERIAL_HP[part.Material] or 2
		-- long runs of wall soak up a little more
		if not COVER_HP[m.Name] then hp *= math.clamp(math.max(size.X, size.Z) / 10, 0.6, 1.6) end
	end
	hp -= math.max(0.9, power or 1)
	chunks(pos, normal, part.Color, part.Material, 5)
	if hp > 0 then
		m:SetAttribute("CoverHP", hp)
		-- battered: scorched darker, knocked a little askew
		part.Color = part.Color:Lerp(Color3.fromRGB(30, 28, 26), 0.18)
		if m:IsA("Model") and size.Magnitude < 30 then
			local tilt = CFrame.Angles((math.random() - 0.5) * 0.08, (math.random() - 0.5) * 0.1, (math.random() - 0.5) * 0.08)
			local pv = m:GetPivot()
			m:PivotTo(pv * tilt + dir.Unit * Vector3.new(1, 0, 1) * 0.15)
		end
		return true
	end
	-- blown apart: every piece flies, tumbles and lands, then is cleared away
	Battle.Fx("Collapse", pos)
	local parts = m:IsA("BasePart") and { m } or {}
	if m:IsA("Model") then for _, q in m:GetDescendants() do if q:IsA("BasePart") then table.insert(parts, q) end end end
	m.Parent = Kit.Junk()
	for _, q in parts do
		q.Anchored = false; q.CanQuery = false; q.CollisionGroup = "Debris"
		local away = (q.Position - pos)
		away = away.Magnitude > 0.01 and away.Unit or dir.Unit
		q.AssemblyLinearVelocity = (dir.Unit * 0.6 + away * 0.6) * (10 + math.random() * 14) + Vector3.new((math.random() - 0.5) * 8, 8 + math.random() * 12, (math.random() - 0.5) * 8)
		q.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 14
		own(q)
	end
	chunks(pos, normal, part.Color, part.Material, 8)
	Debris:AddItem(m, 8)
	return true
end
-- =====================================================================================================
-- Big blasts: craters in the ground, bites blown out of buildings, and buildings that come down
-- =====================================================================================================
local RunService = game:GetService("RunService")
local BIG = 1.6            -- power from here up (field artillery, bombs, rockets, heavy HE) hits structure
local GROUND = Kit.Map("Ground")
require(script.Parent.ZoneMap).Changed:Connect(function() GROUND = Kit.Map("Ground") end)
local function isGround(p: Instance?, normal: Vector3)
	-- only the map's ground itself: terrain, or the Ground parts (roads, fields, plazas). A roof, a bunker top,
	-- a slab or a crate is never "ground", however flat and wide - a bomb on a roof blows the roof apart instead
	if not p then return false end
	if p:IsA("Terrain") then return normal.Y > 0.5 end
	if GROUND and p:IsDescendantOf(GROUND) then return normal.Y > 0.55 end
	return false
end

-- ---------- craters ----------
local craterList = {}
local MAX_CRATERS = 150
local DIRT = Color3.fromRGB(78, 62, 46)
local function bit(parent, size, cf, col, mat, ell, shadow)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.CastShadow = shadow or false; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if ell then local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = p end
	p.Parent = parent
	return p
end
local function disc(parent, d, y, at, col, mat, tr)
	local p = bit(parent, Vector3.new(0.04, d, d), CFrame.new(at + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)), col, mat)
	p.Shape = Enum.PartType.Cylinder; p.Transparency = tr or 0
	return p
end
-- R: crater radius in studs. The server keeps a light record of each crater - where, how big, the ground it
-- was dug in - and throws the clods; every client builds the crater itself from that record as one smooth mesh
-- (Squads.CraterMesh, in CraterClient): a scorched bowl inside a heaped rim of fresh earth, fading out through
-- an apron of thrown soil into the ground.
local craterSeq = 0
function D.Crater(pos: Vector3, R: number, groundPart: Instance?)
	-- already a crater here? leave it (a fresh one only when this blast is clearly bigger)
	for _, c in craterList do
		if c.Parent and (c:GetPivot().Position - pos).Magnitude < (c:GetAttribute("R") or 2) * 0.55 and (c:GetAttribute("R") or 0) >= R * 0.8 then return c end
	end
	local gcol = (groundPart and groundPart:IsA("BasePart")) and groundPart.Color or Color3.fromRGB(110, 100, 80)
	local gmat = (groundPart and groundPart:IsA("BasePart")) and groundPart.Material or Enum.Material.Ground
	local snow = gmat == Enum.Material.Snow or gmat == Enum.Material.Glacier
	local sand = gmat == Enum.Material.Sand
	local paved = gmat == Enum.Material.Cobblestone or gmat == Enum.Material.Pavement or gmat == Enum.Material.Asphalt or gmat == Enum.Material.Concrete or gmat == Enum.Material.Brick
	local soil = sand and Color3.fromRGB(150, 124, 86) or (snow and Color3.fromRGB(84, 70, 56)) or DIRT
	craterSeq += 1
	local m = Instance.new("Model"); m.Name = "Crater"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("R", R)
	m:SetAttribute("V", craterSeq % 6 + 1)                 -- which of the crater shapes
	m:SetAttribute("Ground", gcol); m:SetAttribute("Soil", soil); m:SetAttribute("Snow", snow)
	local rng = Random.new()
	m:SetAttribute("Yaw", rng:NextNumber(0, math.pi * 2))
	local anchor = bit(m, Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), soil, Enum.Material.Ground)
	anchor.Name = "At"; anchor.Transparency = 1
	m.PrimaryPart = anchor
	-- clods and (on a road) broken paving thrown round it
	for _ = 1, math.floor(3 + R * 2.2) do
		local a = rng:NextNumber(0, math.pi * 2)
		local at = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * R * rng:NextNumber(1.2, 2.3)
		local sz = rng:NextNumber(0.2, 0.25 + R * 0.1)
		if paved and rng:NextNumber() < 0.5 then
			bit(m, Vector3.new(sz * 1.2, sz * 0.35, sz), CFrame.new(at + Vector3.new(0, sz * 0.15, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)), gcol:Lerp(Color3.new(0, 0, 0), 0.15), gmat, false, false)
		else
			bit(m, Vector3.new(sz, sz * 0.6, sz * 0.9), CFrame.new(at + Vector3.new(0, sz * 0.2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), soil:Lerp(gcol, 0.3), snow and Enum.Material.Snow or Enum.Material.Ground, true, false)
		end
	end
	m.Parent = Kit.Junk()
	table.insert(craterList, m)
	if #craterList > MAX_CRATERS then local old = table.remove(craterList, 1); if old then old:Destroy() end end
	return m
end

-- ---------- bites out of solid parts ----------
-- Split a block part round a sphere (c, r): six slabs keep everything outside the sphere's box; the box is cut
-- into cells and the ones inside a ragged sphere are blown out (some fly off as real chunks). The cells
-- left round the hole are scorched. Works for thin walls and solid building bodies alike.
local function charred(col) return col:Lerp(Color3.fromRGB(30, 27, 24), 0.4) end
local function bite(p: BasePart, c: Vector3, r: number, budget)
	if not p:IsA("Part") or p.Shape ~= Enum.PartType.Block then return false end
	local cf, s = p.CFrame, p.Size
	local lc = cf:PointToObjectSpace(c)
	local h = s / 2
	local lo, hi, L = { -h.X, -h.Y, -h.Z }, { h.X, h.Y, h.Z }, { lc.X, lc.Y, lc.Z }
	local q = Vector3.new(math.clamp(lc.X, -h.X, h.X), math.clamp(lc.Y, -h.Y, h.Y), math.clamp(lc.Z, -h.Z, h.Z))
	if (lc - q).Magnitude >= r * 0.85 then return false end
	local a0, a1 = {}, {}
	for i = 1, 3 do
		a0[i] = math.max(lo[i], L[i] - r); a1[i] = math.min(hi[i], L[i] + r)
		if a1[i] - a0[i] < 0.1 then return false end
	end
	local parent = p.Parent
	local keepKids = {}
	for _, ch in p:GetChildren() do if ch:IsA("Texture") then table.insert(keepKids, ch) end end
	local made = 0
	local function box(x0, x1, y0, y1, z0, z1, col)
		if x1 - x0 < 0.08 or y1 - y0 < 0.08 or z1 - z0 < 0.08 then return end
		local n = p:Clone()
		for _, ch in n:GetChildren() do if not ch:IsA("Texture") then ch:Destroy() end end
		n.Size = Vector3.new(x1 - x0, y1 - y0, z1 - z0)
		n.CFrame = cf * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		if col then n.Color = col end
		n.Parent = parent
		made += 1
	end
	box(lo[1], a0[1], lo[2], hi[2], lo[3], hi[3])
	box(a1[1], hi[1], lo[2], hi[2], lo[3], hi[3])
	box(a0[1], a1[1], lo[2], a0[2], lo[3], hi[3])
	box(a0[1], a1[1], a1[2], hi[2], lo[3], hi[3])
	box(a0[1], a1[1], a0[2], a1[2], lo[3], a0[3])
	box(a0[1], a1[1], a0[2], a1[2], a1[3], hi[3])
	-- the cells (merged along Z into runs)
	local cell = math.max(0.55, r / 2.4)
	local n = {}
	for i = 1, 3 do n[i] = math.clamp(math.ceil((a1[i] - a0[i]) / cell), 1, 5) end
	local d = { (a1[1] - a0[1]) / n[1], (a1[2] - a0[2]) / n[2], (a1[3] - a0[3]) / n[3] }
	local burnt = charred(p.Color)
	local flying = 0
	for ix = 0, n[1] - 1 do
		for iy = 0, n[2] - 1 do
			local runStart = nil
			for iz = 0, n[3] do
				local keep = false
				if iz < n[3] then
					local cc = Vector3.new(a0[1] + (ix + 0.5) * d[1], a0[2] + (iy + 0.5) * d[2], a0[3] + (iz + 0.5) * d[3])
					local dist = (cc - lc).Magnitude
					keep = dist > r * (0.62 + math.random() * 0.38)
					if not keep and flying < budget.Chunks and math.random() < 0.5 then
						-- a piece of the wall flies off
						flying += 1; budget.Chunks -= 1
						local ch = Instance.new("Part"); ch.Name = "Chunk"
						ch.Size = Vector3.new(d[1], d[2], d[3]) * (0.55 + math.random() * 0.35)
						ch.Color = math.random() < 0.5 and burnt or p.Color; ch.Material = p.Material
						ch.CFrame = cf * CFrame.new(cc) * CFrame.Angles(math.random(), math.random(), math.random())
						ch.CollisionGroup = "Debris"; ch.CanTouch = false; ch.CanQuery = false
						ch.Parent = Kit.Junk()
						own(ch)
						local away = (cf:PointToWorldSpace(cc) - c)
						away = away.Magnitude > 0.05 and away.Unit or Vector3.yAxis
						ch.AssemblyLinearVelocity = away * (14 + math.random() * 18) + Vector3.new(0, 6 + math.random() * 10, 0)
						ch.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16
						Debris:AddItem(ch, 9)
					end
				end
				if keep and not runStart then runStart = iz end
				if (not keep) and runStart then
					local x0, y0 = a0[1] + ix * d[1], a0[2] + iy * d[2]
					box(x0, x0 + d[1], y0, y0 + d[2], a0[3] + runStart * d[3], a0[3] + iz * d[3], math.random() < 0.7 and burnt or nil)
					runStart = nil
				end
			end
		end
	end
	p:Destroy()
	return true, made
end
D.Bite = bite

-- ---------- buildings ----------
local bbox = setmetatable({}, { __mode = "k" })
local function boxOf(b)
	local e = bbox[b]
	if not e then
		local ok, cf, size = pcall(function() return b:GetBoundingBox() end)
		if not ok then return nil end
		e = { CF = cf, Size = size, R = size.Magnitude / 2 }
		bbox[b] = e
	end
	return e
end
local function structParts(b)
	local nav = b:FindFirstChild("Nav")
	local t = {}
	for _, p in b:GetDescendants() do
		if p:IsA("BasePart") and p.Anchored and p.Name ~= "Plinth" and p.Transparency < 0.99 and not (nav and p:IsDescendantOf(nav)) then
			table.insert(t, p)
		end
	end
	return t
end
local function distToPart(p: BasePart, pos: Vector3)
	local lp = p.CFrame:PointToObjectSpace(pos)
	local h = p.Size / 2
	local q = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
	return (lp - q).Magnitude
end
local function hpOf(b)
	local e = boxOf(b)
	if not e then return 8 end
	local v = e.Size.X * e.Size.Y * e.Size.Z
	return math.clamp(v ^ (1 / 3) * 0.75, 4, 26)
end
local function killInside(e, extra)
	local function check(s)
		if not s.Dead and s.Root then
			local lp = e.CF:PointToObjectSpace(s.Root.Position)
			local h = e.Size / 2 + Vector3.one * (extra or 0.5)
			if math.abs(lp.X) < h.X and math.abs(lp.Y) < h.Y + 2 and math.abs(lp.Z) < h.Z then Battle.DamageSoldier(s, 250) end
		end
	end
	for s in Battle.Soldiers do check(s) end
	for s in Battle.Allies do check(s) end
end

-- ---------- buildings coming down ----------
-- Four ways a building goes, picked by its height and how it was hit (WeakSide = where the blasts landed):
--   Cave    the floors give way and it pancakes onto its ground floor (stumps of wall out of a heap)
--   Split   it breaks in two across the middle: the half that took the hits falls away outwards, the other
--           half stays up with its floors hanging open at a ragged break
--   Blown   a whole corner (the upper floors on the weak side) is blown off and flung into the street; the
--           rest stands, gaping
--   Topple  the lower floors crush down and the upper half comes down on top of them in one piece, tipped
--           over towards the weak side
-- Firing positions only go where the building actually came down; the rest keep working.

local function splitAt(p: BasePart, nrm: Vector3, point: Vector3, gap: number?)
	if not (p:IsA("Part") and p.Shape == Enum.PartType.Block) then return { p } end
	local cf, s = p.CFrame, p.Size
	local axes = { cf.RightVector, cf.UpVector, cf.LookVector }
	local best, bi = 0, 1
	for i, a in axes do local d = math.abs(a:Dot(nrm)); if d > best then best, bi = d, i end end
	if best < 0.95 then return { p } end
	local dims = { s.X, s.Y, s.Z }
	local lc = cf:PointToObjectSpace(point)
	local c = ({ lc.X, lc.Y, lc.Z })[bi]
	local h = dims[bi] / 2
	if c <= -h + 0.12 or c >= h - 0.12 then return { p } end
	local g = (gap or 0) / 2
	local out = {}
	for _, seg in { { -h, c - g }, { c + g, h } } do
		if seg[2] - seg[1] > 0.06 then
			local q = p:Clone()
			for _, ch in q:GetChildren() do if not ch:IsA("Texture") then ch:Destroy() end end
			local nd = { s.X, s.Y, s.Z }; nd[bi] = seg[2] - seg[1]
			local off = { 0, 0, 0 }; off[bi] = (seg[1] + seg[2]) / 2
			q.Size = Vector3.new(nd[1], nd[2], nd[3]); q.CFrame = cf * CFrame.new(off[1], off[2], off[3])
			q.Parent = p.Parent
			table.insert(out, q)
		end
	end
	p:Destroy()
	return out
end
local function splitAll(b, nrm: Vector3, point: Vector3, gap: number?)
	for _, p in structParts(b) do if p.Parent then splitAt(p, nrm, point, gap) end end
end

local function animate(list, T: number, pose, done)
	local cf0 = {}
	for i, p in list do cf0[i] = p.CFrame end
	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local t = math.min(os.clock() - t0, T)
		local f = (t / T) ^ 2
		local ps, cfs = {}, {}
		for i, p in list do if p.Parent then table.insert(ps, p); table.insert(cfs, pose(i, cf0[i], f)) end end
		if #ps > 0 then workspace:BulkMoveTo(ps, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
		if t >= T then
			conn:Disconnect()
			if done then done(cf0) end
		end
	end)
end

local function heap(folder, palette, cf: CFrame, sx: number, sz: number, base: number, pile: number, lean: Vector3, spill: number)
	local count = math.clamp(math.floor(sx * sz / 10), 10, 80)
	local rot = cf.Rotation
	for k = 1, count do
		local u = (math.random() + math.random() - 1)
		local v = (math.random() + math.random() - 1)
		local hh = math.max(0.6, pile * (1 - math.max(math.abs(u), math.abs(v)) ^ 1.6) * (0.6 + math.random() * 0.5))
		local pal = palette[math.random(#palette)]
		local w = math.random() * 4 + 2
		local at = cf:PointToWorldSpace(Vector3.new(u * sx * 0.48, 0, v * sz * 0.48)) + lean * (math.random() * spill)
		local p = Instance.new(math.random() < 0.55 and "WedgePart" or "Part")
		p.Anchored = true; p.Size = Vector3.new(w, hh, w * (0.7 + math.random() * 0.8))
		p.Color = pal[1]:Lerp(Color3.fromRGB(60, 56, 50), math.random() * 0.4); p.Material = pal[2]
		p.CFrame = CFrame.new(at.X, base + hh / 2 - 0.2, at.Z) * rot * CFrame.Angles(math.rad(math.random(-14, 14)), math.random() * 6.28, math.rad(math.random(-14, 14)))
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = folder
	end
	for k = 1, math.clamp(math.floor(count / 8), 2, 8) do
		local at = cf:PointToWorldSpace(Vector3.new((math.random() - 0.5) * sx * 0.7, 0, (math.random() - 0.5) * sz * 0.7))
		local L = math.random() * 4 + 3
		local p = Instance.new("Part"); p.Anchored = true; p.Size = Vector3.new(0.35, 0.35, L)
		p.Color = math.random() < 0.5 and Color3.fromRGB(70, 52, 36) or Color3.fromRGB(64, 60, 56)
		p.Material = p.Color.R > 0.27 and Enum.Material.Wood or Enum.Material.CorrodedMetal
		p.CFrame = CFrame.new(at.X, base + pile * 0.6, at.Z) * CFrame.Angles(math.rad(math.random(15, 45)), math.random() * 6.28, 0)
		p.Parent = folder
	end
end

local function stumpOrDrop(p, cf0, bottomRel, base, stumpTop)
	if bottomRel < 1.5 and p:IsA("Part") and p.Shape == Enum.PartType.Block and math.min(p.Size.X, p.Size.Z) < 3.5 and p.Size.Y > 2.5 and math.abs(cf0.UpVector.Y) > 0.9 then
		local hgt = math.random() * (stumpTop - 1.2) + 1.2
		p.Size = Vector3.new(p.Size.X, hgt, p.Size.Z)
		p.CFrame = CFrame.new(cf0.Position.X, base + hgt / 2, cf0.Position.Z) * cf0.Rotation
		p.Color = p.Color:Lerp(Color3.fromRGB(40, 36, 32), 0.25)
	else
		p:Destroy()
	end
end

local function crush(b, cf: CFrame, size: Vector3)
	killInside({ CF = cf, Size = size }, 0.3)
	local nav = b:FindFirstChild("Nav")
	if nav then
		for _, n in nav:GetChildren() do
			local l = cf:PointToObjectSpace(n.Position)
			if math.abs(l.X) < size.X / 2 + 0.5 and math.abs(l.Z) < size.Z / 2 + 0.5 then n:SetAttribute("Broken", true) end
		end
	end
end

function D.CollapseBuilding(b: Instance, mode: string?)
	if b:GetAttribute("Collapsed") then return end
	b:SetAttribute("Collapsed", true)
	bbox[b] = nil
	local e = boxOf(b)
	if not e then return end
	local parts = structParts(b)
	local plinth = b:FindFirstChild("Plinth")
	local base = plinth and (plinth.Position.Y + plinth.Size.Y / 2) or (e.CF.Position.Y - e.Size.Y / 2)
	local H = math.max(4, e.CF.Position.Y + e.Size.Y / 2 - base)
	local palette = {}
	for _, p in parts do
		local w = p.Size.X * p.Size.Y + p.Size.Y * p.Size.Z
		if w > 6 and p.Material ~= Enum.Material.Glass then table.insert(palette, { p.Color, p.Material }) end
	end
	if #palette == 0 then palette = { { Color3.fromRGB(150, 140, 125), Enum.Material.Brick } } end
	local weak = b:GetAttribute("WeakSide")
	local lean = (typeof(weak) == "Vector3" and weak.Magnitude > 0.5) and weak.Unit
		or Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
	local ax, az = e.CF.RightVector, e.CF.LookVector
	ax = Vector3.new(ax.X, 0, ax.Z).Unit; az = Vector3.new(az.X, 0, az.Z).Unit
	local useX = math.abs(lean:Dot(ax)) >= math.abs(lean:Dot(az))
	local n = useX and ax * (lean:Dot(ax) >= 0 and 1 or -1) or az * (lean:Dot(az) >= 0 and 1 or -1)
	local perp = Vector3.yAxis:Cross(n)
	local half = (useX and e.Size.X or e.Size.Z) / 2
	local wide = useX and e.Size.Z or e.Size.X
	local centre = Vector3.new(e.CF.Position.X, base, e.CF.Position.Z)
	local footCF = CFrame.fromMatrix(centre, perp, Vector3.yAxis)
	if not mode then
		if H < 6.5 then mode = "Cave"
		else
			local r = math.random()
			mode = (r < 0.28 and "Cave") or (r < 0.53 and "Split") or (r < 0.76 and "Blown") or "Topple"
		end
	end
	b:SetAttribute("CollapseMode", mode)
	for _, p in parts do if p.Parent and (p.Name == "Window" or p.Name == "Pane" or p.Material == Enum.Material.Glass) then p.Transparency = 1 end end
	pcall(Battle.RefreshGlass)
	local folder = Instance.new("Model"); folder.Name = "Rubble"
	local stumpTop = math.min(7, H * 0.3)

	if mode == "Cave" then
		Battle.Fx("BuildingCollapse", e.CF.Position + lean * math.min(e.Size.X, e.Size.Z) * 0.2, e.Size, base)
		crush(b, e.CF, e.Size)
		crush(b, e.CF + lean * (math.max(e.Size.X, e.Size.Z) * 0.5), Vector3.new(H * 0.9 + 4, e.Size.Y, H * 0.9 + 4))
		local bottom = {}
		for i, p in parts do bottom[i] = p.Position.Y - base end
		animate(parts, 2.3, function(i, c0, f)
			local dd = math.min(H * 0.9 * f, math.max(0, bottom[i] - 0.3))
			local tilt = CFrame.fromAxisAngle(Vector3.yAxis:Cross(lean).Unit, math.rad(16) * f * (bottom[i] / H))
			local sway = lean * (bottom[i] / H) * H * 0.35 * f
			return CFrame.new(c0.Position - Vector3.new(0, dd, 0) + sway) * tilt * c0.Rotation
		end, function(cf0)
			for i, p in parts do if p.Parent then stumpOrDrop(p, cf0[i], bottom[i], base, stumpTop) end end
			heap(folder, palette, e.CF - e.CF.Position + centre, e.Size.X, e.Size.Z, base, math.clamp(H * 0.32, 2.5, 11), lean, H * 0.3)
			folder.Parent = b; b:SetAttribute("Damage", 99)
		end)
		return
	end

	if mode == "Split" then
		local cut = (math.random() - 0.5) * half * 0.5
		local cutPt = centre + n * cut
		splitAll(b, n, cutPt, 0.5)
		local falling, standing = {}, {}
		for _, p in structParts(b) do
			if (p.Position - cutPt):Dot(n) > 0 then table.insert(falling, p) else table.insert(standing, p) end
		end
		for _, p in standing do
			if p.Parent and (cutPt - p.Position):Dot(n) < 1.2 and p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Size.Y > 2 then
				local top = base + H * (0.25 + math.random() * 0.6)
				local bot = p.Position.Y - p.Size.Y / 2
				if bot >= top then p:Destroy()
				elseif p.Position.Y + p.Size.Y / 2 > top and math.abs(p.CFrame.UpVector.Y) > 0.9 then
					local h = top - bot
					p.Size = Vector3.new(p.Size.X, h, p.Size.Z); p.CFrame = CFrame.new(p.Position.X, bot + h / 2, p.Position.Z) * p.CFrame.Rotation
				end
			end
		end
		local fallLen = half - cut
		local fallCentre = cutPt + n * (fallLen / 2)
		local fallCF = footCF - footCF.Position + fallCentre + Vector3.new(0, e.CF.Position.Y - base, 0)
		Battle.Fx("BuildingCollapse", fallCentre + n * 2, Vector3.new(wide, e.Size.Y, fallLen), base)
		crush(b, fallCF, Vector3.new(wide, e.Size.Y, fallLen))
		crush(b, fallCF + n * (fallLen / 2 + H * 0.3), Vector3.new(wide + 2, e.Size.Y, H * 0.6))
		local bottom = {}
		for i, p in falling do bottom[i] = p.Position.Y - base end
		animate(falling, 2.0, function(i, c0, f)
			local dd = math.min(H * 0.85 * f, math.max(0, bottom[i] - 0.3))
			local tilt = CFrame.fromAxisAngle(Vector3.yAxis:Cross(n).Unit, math.rad(28) * f * (bottom[i] / H))
			local sway = n * (bottom[i] / H) * H * 0.5 * f
			return CFrame.new(c0.Position - Vector3.new(0, dd, 0) + sway) * tilt * c0.Rotation
		end, function(cf0)
			for i, p in falling do if p.Parent then stumpOrDrop(p, cf0[i], bottom[i], base, stumpTop) end end
			heap(folder, palette, footCF - footCF.Position + cutPt + n * (fallLen * 0.6), wide, fallLen + H * 0.3, base, math.clamp(H * 0.3, 2.2, 9), n, H * 0.2)
			folder.Parent = b; b:SetAttribute("Damage", 99)
		end)
		return
	end

	if mode == "Blown" then
		local side = math.random() < 0.5 and 1 or -1
		local cornerW = wide * (0.4 + math.random() * 0.25)
		local depth = half * 2 * (0.4 + math.random() * 0.25)
		local hCut = base + H * (0.3 + math.random() * 0.25)
		local planeA = centre + n * (half - depth)
		local planeB = centre + perp * side * (wide / 2 - cornerW)
		splitAll(b, n, planeA, 0.3)
		splitAll(b, perp, planeB, 0.3)
		splitAll(b, Vector3.yAxis, Vector3.new(0, hCut, 0), 0)
		local gone = {}
		for _, p in structParts(b) do
			local rel = p.Position - centre
			if rel:Dot(n) > half - depth and rel:Dot(perp) * side > wide / 2 - cornerW and p.Position.Y > hCut then table.insert(gone, p) end
		end
		local cornerPt = centre + n * (half - depth / 2) + perp * side * (wide / 2 - cornerW / 2) + Vector3.new(0, (hCut - base) + (H - (hCut - base)) / 2, 0)
		Battle.Fx("BuildingCollapse", cornerPt, Vector3.new(cornerW, H - (hCut - base), depth), hCut)
		Battle.Fx("Explosion", cornerPt, n, 4)
		for _, p in gone do
			p.Anchored = false; p.CollisionGroup = "Debris"; p.CanQuery = false
			p.Parent = Kit.Junk()
			pcall(function() p:SetNetworkOwner(Kit.Player) end)
			local away = (p.Position - (cornerPt - n * 2)); away = away.Magnitude > 0.05 and away.Unit or n
			p.AssemblyLinearVelocity = (n * 0.7 + away * 0.5) * (14 + math.random() * 16) + Vector3.new(0, 6 + math.random() * 10, 0)
			p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 10
			Debris:AddItem(p, 8)
		end
		local cf = footCF - footCF.Position + centre + n * (half - depth / 2) + perp * side * (wide / 2 - cornerW / 2) + Vector3.new(0, e.CF.Position.Y - base, 0)
		crush(b, cf + Vector3.new(0, hCut - base, 0), Vector3.new(cornerW, H, depth))
		heap(folder, palette, footCF - footCF.Position + centre + n * (half + 2) + perp * side * (wide / 2 - cornerW / 2), cornerW + 2, 5, base, math.clamp(H * 0.18, 1.5, 5), n, 3)
		folder.Parent = b; b:SetAttribute("Damage", 99)
		return
	end

	-- Topple
	local hSplit = base + H * (0.4 + math.random() * 0.15)
	splitAll(b, Vector3.yAxis, Vector3.new(0, hSplit, 0), 0)
	local lower, upper = {}, {}
	for _, p in structParts(b) do if p.Position.Y < hSplit then table.insert(lower, p) else table.insert(upper, p) end end
	local pile = math.clamp((hSplit - base) * 0.45, 1.8, 7)
	local drop = (hSplit - base) - pile
	local tiltAng = math.rad(14 + math.random() * 12)
	local hinge = centre - n * half + Vector3.new(0, hSplit - base, 0)
	local axis = Vector3.yAxis:Cross(n).Unit
	Battle.Fx("BuildingCollapse", e.CF.Position, e.Size, base)
	crush(b, e.CF, e.Size)
	crush(b, e.CF + n * (half + H * 0.25), Vector3.new(wide + 2, e.Size.Y, H * 0.5))
	local bottom = {}
	for i, p in lower do bottom[i] = p.Position.Y - base end
	animate(lower, 1.6, function(i, c0, f)
		local dd = math.min(drop * 1.05 * f, math.max(0, bottom[i] - 0.3))
		return c0 - Vector3.new(0, dd, 0)
	end, function(cf0)
		for i, p in lower do if p.Parent then stumpOrDrop(p, cf0[i], bottom[i], base, math.min(stumpTop, pile)) end end
		heap(folder, palette, e.CF - e.CF.Position + centre, e.Size.X, e.Size.Z, base, pile, n, 1.5)
		folder.Parent = b; b:SetAttribute("Damage", 99)
	end)
	animate(upper, 2.2, function(i, c0, f)
		local fDrop = math.min(1, f * 1.6)
		local fTilt = math.clamp((f - 0.35) / 0.65, 0, 1)
		local down = Vector3.new(0, -drop * fDrop, 0)
		local pivot = hinge + down
		local rot = CFrame.new(pivot) * CFrame.fromAxisAngle(axis, tiltAng * fTilt) * CFrame.new(-pivot)
		return rot * (c0 + down)
	end)
end
D.Split = splitAt

-- a blast of `power` at pos: bites out of every building within reach, adds to their damage, and
-- brings down any that have taken enough. Returns true if it touched a building.
function D.Blast(pos: Vector3, normal: Vector3, power: number, dir: Vector3?, hitPart: Instance?)
	if not BUILDINGS then return false end
	local rb = 0.9 + 1.2 * power
	local touched = false
	local budget = { Chunks = math.floor(6 + power * 3) }
	for _, b in BUILDINGS:GetChildren() do
		local e = boxOf(b)
		if e and not b:GetAttribute("Collapsed") and (e.CF.Position - pos).Magnitude < e.R + rb then
			local hitAny = false
			local many = #b:GetDescendants() > 2600
			for _, p in structParts(b) do
				if p.Parent and distToPart(p, pos) < rb then
					local big = math.max(p.Size.X, p.Size.Y, p.Size.Z) > 4
					if big and not many and p:IsA("Part") and p.Shape == Enum.PartType.Block then
						if bite(p, pos, rb, budget) then hitAny = true end
					elseif distToPart(p, pos) < rb * 0.9 then
						-- trim, frames, glass, balconies, signs: blown off
						hitAny = true
						if p.Material == Enum.Material.Glass or p.Name == "Pane" or p.Name == "Window" then
							Battle.Fx("Glass", p.Position, normal)
							p:Destroy()
						else
							p.Anchored = false; p.CollisionGroup = "Debris"; p.CanQuery = false
							p.Parent = Kit.Junk()
							own(p)
							local away = (p.Position - pos); away = away.Magnitude > 0.05 and away.Unit or Vector3.yAxis
							p.AssemblyLinearVelocity = away * (16 + math.random() * 16) + Vector3.new(0, 8 + math.random() * 8, 0)
							p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 12
							Debris:AddItem(p, 8)
						end
					end
				end
			end
			if hitAny then
				touched = true
				bbox[b] = nil
				pcall(Battle.RefreshGlass)
				-- firing positions in the blown-out part are lost
				local nav = b:FindFirstChild("Nav")
				if nav then for _, n in nav:GetChildren() do if n:IsA("BasePart") and (n.Position - pos).Magnitude < rb * 1.1 then n:SetAttribute("Broken", true) end end end
				local dmg = (b:GetAttribute("BlastDmg") or 0) + power
				b:SetAttribute("BlastDmg", dmg)
				-- the weak side: every blast pulls it toward where it struck
				do
					local off = Vector3.new(pos.X - e.CF.Position.X, 0, pos.Z - e.CF.Position.Z)
					if off.Magnitude > 0.1 then
						b:SetAttribute("WeakSide", (b:GetAttribute("WeakSide") or Vector3.zero) + off.Unit * power)
					end
				end
				if dmg >= hpOf(b) then
					D.CollapseBuilding(b)
				elseif b:FindFirstChild("Interior") then
					collapse(b, pos + (dir and dir.Unit or -normal) * 1.5, math.min(power * 0.6, 2))
				end
			end
		end
	end
	if touched then Battle.Fx("Collapse", pos) end
	return touched
end

-- crater under a blast, if it went off on (or just above) open ground
local function craterAt(pos: Vector3, normal: Vector3, power: number, part: Instance?)
	if power < 0.6 then return end
	local R = 0.7 + 0.85 * power
	if part and isGround(part, normal) then D.Crater(pos, R, part) return end
	-- a big one bursting on a tank, a wall's foot or a crate: is the ground right under it?
	if power >= 1.4 then
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
		local inc = {}
		if GROUND then table.insert(inc, GROUND) end
		table.insert(inc, workspace.Terrain)
		rp.FilterDescendantsInstances = inc
		local h = workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -4, 0), rp)
		if h then D.Crater(h.Position, R * 0.9, h.Instance) end
	end
end
D.CraterAt = craterAt

function D.Hit(part: BasePart, pos: Vector3, normal: Vector3, dir: Vector3, power: number)
	if not part or not part.Parent then return end
	power = power or 1
	dir = (dir and dir.Magnitude > 0.01) and dir or -normal
	local b = buildingOf(part)
	-- big HE: structure, craters
	if power >= BIG then
		D.Blast(pos, normal, power, dir, part)
		craterAt(pos, normal, power, part)
		if b then return end
		if part.Parent and D.HitCover(part, pos, normal, dir, power) then return end
		if part.Parent and not part.Anchored then part.AssemblyLinearVelocity += dir.Unit * 26 + Vector3.new(0, 14, 0) end
		return
	end
	if b then
		if b:GetAttribute("Collapsed") then return end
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
		elseif power >= 0.9 and part:IsA("Part") and part.Shape == Enum.PartType.Block and part.Name ~= "Plinth" then
			-- a solid facade (a block of flats, a church): an HE shell knocks a ragged pit out of it
			local budget = { Chunks = 4 }
			if bite(part, pos - normal * 0.3, 0.7 + 0.7 * power, budget) then
				local dmg = (b:GetAttribute("BlastDmg") or 0) + power * 0.35
				b:SetAttribute("BlastDmg", dmg)
				local e0 = boxOf(b)
				if e0 then
					local off = Vector3.new(pos.X - e0.CF.Position.X, 0, pos.Z - e0.CF.Position.Z)
					if off.Magnitude > 0.1 then b:SetAttribute("WeakSide", (b:GetAttribute("WeakSide") or Vector3.zero) + off.Unit * power * 0.35) end
				end
				if dmg >= hpOf(b) then D.CollapseBuilding(b) end
			end
			chunks(pos, normal, part.Color, part.Material, 4)
		else
			-- scorch and chips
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
	-- field cover (sandbags, log walls, crates, trees, bushes, tents) takes a hit or two, then is blown apart
	if D.HitCover(part, pos, normal, dir, power) then return end
	-- small props get knocked about
	if not part.Anchored then
		part.AssemblyLinearVelocity += dir.Unit * 20 + Vector3.new(0, 10, 0)
	elseif (part:GetAttribute("Small") or part.CollisionGroup == "Small") and part.Size.Magnitude < 5 then
		part.Anchored = false; part.CollisionGroup = "Debris"
		pcall(function() part:SetNetworkOwner(Kit.Player) end)
		part.AssemblyLinearVelocity = dir.Unit * 18 + Vector3.new(0, 12, 0)
		Debris:AddItem(part, 12)
	else
		craterAt(pos, normal, power, part)
	end
end
-- a big blast with nothing particular struck (a direct hit on a tank, an air burst near the ground)
function D.BigBlast(pos: Vector3, normal: Vector3, power: number, dir: Vector3?)
	if (power or 0) < BIG then return end
	D.Blast(pos, normal, power, dir, nil)
	craterAt(pos, normal, power, nil)
end

return D

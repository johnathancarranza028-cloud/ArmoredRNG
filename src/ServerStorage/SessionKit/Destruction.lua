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
	Spoil = true, TrackMark = true, Trench = true, Drift = true, SnowMound = true, Rocks = true, Debris = true,
	Craters = true, ShellCrater = true }
D.COVER_HP = COVER_HP
local function own(p) pcall(function() p:SetNetworkOwner(Kit.Player) end) end
function D.HitCover(part: BasePart, pos: Vector3, normal: Vector3, dir: Vector3, power: number)
	local A = Battle.Area()
	if not A then return false end
	local function isCoverFolder(f) return f and f.Parent == A and COVER_FOLDERS[(f.Name:match("^(%a+)_%d+$") or f.Name)] end
	-- find the object: climb to the cover folder, then take the first Model/part below it on the way back down.
	-- Plain Folders that group objects inside a cover folder (Dressing.Craters, Dressing.BankHedge,
	-- Props.AirfieldPlanes) are skipped: a Folder has no Size, and breaking it would blow away everything in it.
	local chain = {}
	local c = part
	while c and not isCoverFolder(c.Parent) do
		table.insert(chain, c)
		c = c.Parent
		if c == nil or c == A or c == workspace then return false end
	end
	if not c then return false end
	table.insert(chain, c)
	local m
	for i = #chain, 1, -1 do
		local x = chain[i]
		if NOT_COVER[x.Name] then return false end
		if x:IsA("Model") or x:IsA("BasePart") then m = x; break end
	end
	if not m or m.Name:find("^Wreck") then return false end
	local size
	if m:IsA("Model") then size = m:GetExtentsSize() elseif m:IsA("BasePart") then size = m.Size else return false end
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
-- ---------- crushed under the tracks ----------
-- Light field cover - sandbag walls, crates and drums, bales and haystacks, bushes, tents, fences, chairs and
-- tables - doesn't stop a tank: it drives straight over it and leaves it flattened in the dirt. The man who was
-- crouching behind it has lost his cover (and is under the tracks himself if he stayed put).
local CRUSHABLE = {
	Sandbags = "Soft", Bale = "Soft", Haystack = "Soft", Shrub = "Soft", Wheat = "Soft", Tent = "Soft", PricklyPear = "Soft",
	Crate = "Wood", AmmoCrate = "Wood", Chair = "Wood", Table = "Wood", Leg = "Wood", Firewood = "Wood", Picket = "Wood",
	Post = "Wood", Rail = "Wood", Lantern = "Metal", Drum = "Metal", Strand = "Wire", Wire = "Wire",
}
D.CRUSHABLE = CRUSHABLE
-- the field cover a tank can run down: one of the light kinds, low and small enough to go under a hull
function D.Crushable(m: Instance): boolean
	if not CRUSHABLE[m.Name] or m:GetAttribute("Crushed") then return false end
	local size
	if m:IsA("Model") then local _, sz = m:GetBoundingBox(); size = sz elseif m:IsA("BasePart") then size = m.Size else return false end
	return size.Y < 6.5 and math.max(size.X, size.Z) < 26
end
local CRUSH_SND = { Soft = "rbxassetid://9117074262", Wood = "rbxassetid://9120801590", Metal = "rbxassetid://9120801590", Wire = "rbxassetid://9120801590" }
local DIRT_DARK = Color3.fromRGB(70, 60, 48)
local crushRP = Kit.RP(); crushRP.FilterType = Enum.RaycastFilterType.Exclude
function D.Crush(m: Instance, dir: Vector3?)
	if m:GetAttribute("Crushed") then return end
	local kind = CRUSHABLE[m.Name] or "Soft"
	m:SetAttribute("Crushed", true); m:SetAttribute("Broken", true)
	local parts = m:IsA("BasePart") and { m } or {}
	if m:IsA("Model") then for _, q in m:GetDescendants() do if q:IsA("BasePart") then table.insert(parts, q) end end end
	crushRP.FilterDescendantsInstances = { m, workspace:FindFirstChild("Squads"), Kit.Junk() }
	local centre, n = Vector3.zero, 0
	local flat = (dir and Vector3.new(dir.X, 0, dir.Z).Magnitude > 0.01) and Vector3.new(dir.X, 0, dir.Z).Unit or nil
	for _, p in parts do
		local cf, sz = p.CFrame, p.Size
		centre += p.Position; n += 1
		-- which of the part's axes stands up: that one is squashed, the other two lie flat and spread a little
		local axes, sizes = { cf.RightVector, cf.UpVector, cf.LookVector }, { sz.X, sz.Y, sz.Z }
		local vi, best = 2, -1
		for k = 1, 3 do if math.abs(axes[k].Y) > best then best, vi = math.abs(axes[k].Y), k end end
		local h1, h2 = (vi == 1) and 2 or 1, (vi == 3) and 2 or 3
		local a1 = Vector3.new(axes[h1].X, 0, axes[h1].Z)
		a1 = a1.Magnitude > 0.05 and a1.Unit or Vector3.xAxis
		local hit = workspace:Raycast(p.Position + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), crushRP)
		local gy = hit and hit.Position.Y or (p.Position.Y - sizes[vi] / 2)
		local k = kind == "Soft" and 0.3 or (kind == "Wire" and 0.15 or 0.22)
		local newH = math.max(0.1, sizes[vi] * k)
		local spread = kind == "Wire" and 1 or 1.12
		local w1, w2 = sizes[h1] * spread, sizes[h2] * spread
		local isRound = p:IsA("Part") and p.Shape ~= Enum.PartType.Block
		local fm = p:FindFirstChildOfClass("SpecialMesh")
		if fm and fm.MeshType == Enum.MeshType.FileMesh then
			-- (a file mesh doesn't follow the part's size: squash the mesh itself, upright, in place)
			fm.Scale = fm.Scale * Vector3.new(spread, k, spread)
			p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
			p.CFrame = CFrame.new(p.Position.X, gy + sizes[vi] * k / 2 + 0.01, p.Position.Z) * CFrame.fromMatrix(Vector3.zero, a1, Vector3.yAxis)
			p.Color = p.Color:Lerp(DIRT_DARK, 0.25); p.CastShadow = false
			continue
		end
		if isRound then
			-- (a drum or a round bush: pressed into a disc / a flat mound, not a box)
			local shape = p.Shape
			p.Shape = Enum.PartType.Block
			local sm = p:FindFirstChildOfClass("SpecialMesh") or Instance.new("SpecialMesh")
			sm.MeshType = shape == Enum.PartType.Ball and Enum.MeshType.Sphere or Enum.MeshType.Cylinder
			sm.Scale = Vector3.one; sm.Parent = p
			local d = math.max(w1, w2)
			w1, w2 = d, d
		end
		-- (pushed along the way the tank was going, as the tracks drag it)
		local push = flat and flat * (math.random() * 0.25) or Vector3.zero
		local pos = Vector3.new(p.Position.X, gy + newH / 2 + 0.01, p.Position.Z) + push
		p.Anchored = true
		p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Size = Vector3.new(w1, newH, w2)
		p.CFrame = CFrame.fromMatrix(pos, a1, Vector3.yAxis) * CFrame.Angles(0, math.rad(math.random(-8, 8)), 0)
		p.Color = p.Color:Lerp(DIRT_DARK, kind == "Soft" and 0.22 or 0.3)
		p.CastShadow = false
	end
	if n == 0 then return end
	centre /= n
	local c0 = parts[1]
	if kind ~= "Soft" then chunks(centre + Vector3.new(0, 0.3, 0), Vector3.yAxis, c0.Color, c0.Material, 4) end
	Battle.Fx("Crush", centre, CRUSH_SND[kind], kind)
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
-- (11 Dec 2026, road and crater remodel step 2) crater size from the round - calibre or bomb weight - and the
-- soil, not from the blast power: Squads.CraterShape, shared with the client mesh
local CS = require(game.ReplicatedStorage.Squads.CraterShape)
local GroundSys = require(script.Parent.Ground)
-- the crater palette's key: the player's own front when CraterShape has a palette for it (UKAlamein is fought on the
-- Tunisia map, October 1942 desert, not Kasserine's February mud: 13 Dec 2026), else the map's name
local ZMap = require(script.Parent.ZoneMap)
local FLight = require(game.ReplicatedStorage.Squads.FrontLight)
local function frontName()
	local area = GROUND and GROUND.Parent and GROUND.Parent.Name or nil
	local ok, id = pcall(FLight.FrontOf, ZMap.Area, ZMap.Campaign)
	if ok and id and id ~= area and CS.Palettes[id] then return id end
	return area
end
D.FrontKey = frontName
D.CraterShape = CS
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
-- info (optional, v2): { D = depth studs, Material = the ground's material (terrain), Yaw = the shell's line }
-- (step 6, 11 Dec 2026) info.Map = true: one of the map's own craters (SessionKit.MapCraters, laid when the session
-- arrives on a front): kept in its own list, outside the 150 cap, so the battle never wears the map's story away;
-- info.V picks its shape. A battle shell landing in a map crater that is as big is absorbed like any other.
local mapCraters = {}
D.MapCraterList = mapCraters
function D.Crater(pos: Vector3, R: number, groundPart: Instance?, info)
	info = info or {}
	-- already a crater here? leave it (a fresh one only when this blast is clearly bigger)
	if not info.Map then
		for _, list in { craterList, mapCraters } do
			for _, c in list do
				if c.Parent and (c:GetPivot().Position - pos).Magnitude < (c:GetAttribute("R") or 2) * 0.55 and (c:GetAttribute("R") or 0) >= R * 0.8 then return c end
			end
		end
	end
	local gcol = (groundPart and groundPart:IsA("BasePart")) and groundPart.Color or Color3.fromRGB(110, 100, 80)
	local gmat = info.Material or ((groundPart and groundPart:IsA("BasePart")) and groundPart.Material) or Enum.Material.Ground
	local snow = gmat == Enum.Material.Snow or gmat == Enum.Material.Glacier
	local sand = gmat == Enum.Material.Sand
	local paved = gmat == Enum.Material.Cobblestone or gmat == Enum.Material.Pavement or gmat == Enum.Material.Asphalt or gmat == Enum.Material.Concrete or gmat == Enum.Material.Brick
	local soil = sand and Color3.fromRGB(150, 124, 86) or (snow and Color3.fromRGB(84, 70, 56)) or DIRT
	craterSeq += 1
	local m = Instance.new("Model"); m.Name = "Crater"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("R", R)
	m:SetAttribute("D", info.D or R * 0.6)              -- bowl depth below the old ground (v2)
	if info.Kg then m:SetAttribute("Kg", info.Kg) end
	m:SetAttribute("V", info.V or (craterSeq % 6 + 1))     -- which of the crater shapes
	if info.Map then m:SetAttribute("Map", true) end
	m:SetAttribute("Front", frontName())                 -- (the palette key, for CraterClient)
	m:SetAttribute("Ground", gcol); m:SetAttribute("Soil", soil); m:SetAttribute("Snow", snow)
	local rng = Random.new()
	-- (v2: the mesh's spoil fan is thrown out along local +X = (cos Yaw, 0, sin Yaw), the shell's line)
	m:SetAttribute("Yaw", info.Yaw or rng:NextNumber(0, math.pi * 2))
	local anchor = bit(m, Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), soil, Enum.Material.Ground)
	anchor.Name = "At"; anchor.Transparency = 1
	m.PrimaryPart = anchor
	-- clods and (on a road) broken paving thrown round it - each set down on the ground where it lands (at the
	-- burst's own height they hung in the air downhill of it: "floating craters")
	local crp = RaycastParams.new(); crp.FilterType = Enum.RaycastFilterType.Include
	crp.FilterDescendantsInstances = GROUND and { workspace.Terrain, GROUND } or { workspace.Terrain }
	-- (crater look pass, VFX Artist, 11 Dec 2026: clods in the front's crater palette - moist lumps from the lip,
	--  drier ones further out, subsoil lumps round a bomb crater - most of them broken, tilted lumps rather than
	--  the flat ellipsoid "buttons" they were, thickest near the lip and thinning out to about 2.6 R; the same count)
	local pal = CS.PaletteFor(frontName())
	local deepSoil = R >= (CS.DEEP_R or 2.4) and pal.Sub or nil
	local cmat = Enum.Material.Ground      -- (thrown earth, also on snow: the dark fan on the white)
	for _ = 1, math.min(28, math.floor(3 + R * 2.2)) do
		local a = rng:NextNumber(0, math.pi * 2)
		local u = rng:NextNumber()
		local dr = 1.15 + 1.45 * u ^ 1.6
		local at = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * R * dr
		local gh = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -10, 0), crp)
		if gh then at = gh.Position end
		local sz = rng:NextNumber(0.2, 0.25 + R * 0.1) * (1.15 - 0.35 * u)
		if paved and rng:NextNumber() < 0.5 then
			bit(m, Vector3.new(sz * 1.2, sz * 0.35, sz), CFrame.new(at + Vector3.new(0, sz * 0.12, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)), gcol:Lerp(Color3.new(0, 0, 0), 0.15), gmat, false, false)
		else
			-- (lumps dry on top in the sun: Fresh to Dry, drier the further out; near-black Clod only as a tinge)
			local col = pal.Fresh:Lerp(pal.Clod, rng:NextNumber(0, 0.35)):Lerp(pal.Dry or pal.Spoil, 0.2 + 0.55 * CS.smooth(0, 1, u) + rng:NextNumber(0, 0.15))
			if deepSoil and rng:NextNumber() < 0.35 then col = deepSoil:Lerp(pal.Fresh, rng:NextNumber(0, 0.3)) end
			if rng:NextNumber() < 0.4 then
				-- a broken lump, tilted, half sunk
				bit(m, Vector3.new(sz, sz * rng:NextNumber(0.55, 0.8), sz * rng:NextNumber(0.7, 1.0)), CFrame.new(at + Vector3.new(0, sz * 0.08, 0)) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 6.28), rng:NextNumber(-0.6, 0.6)), col, cmat, false, false)
			else
				bit(m, Vector3.new(sz, sz * 0.6, sz * 0.9), CFrame.new(at + Vector3.new(0, sz * 0.1, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)), col, cmat, true, false)
			end
		end
	end
	m.Parent = Kit.Junk()
	table.insert(info.Map and mapCraters or craterList, m)
	-- (step 3, 11 Dec 2026: the server's crater grid - tanks dip, tilt and crawl in it; rays go down into it)
	pcall(GroundSys.AddCrater, m)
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

local Pose = require(game:GetService("ReplicatedStorage"):WaitForChild("CollapsePose"))
local AnimEv = game:GetService("ReplicatedStorage"):WaitForChild("CollapseAnim")
-- every client plays the motion itself (smooth at its own frame rate); the server leaves the parts where they
-- are until the motion is over, then sets the final pose once and carries on (stumps, clean-up).
local function animate(list, spec, per, done, cf0)
	if not cf0 then cf0 = {}; for i, p in list do cf0[i] = p.CFrame end end
	spec.N = #list
	AnimEv:FireAllClients(list, cf0, per, spec)
	task.delay(spec.T + 0.35, function()
		local ps, cfs = {}, {}
		for i, p in list do if p.Parent then table.insert(ps, p); table.insert(cfs, Pose.pose(spec, per[i] or 0, cf0[i], 1)) end end
		if #ps > 0 then workspace:BulkMoveTo(ps, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
		if done then done(cf0) end
	end)
end

-- the rubble heap is built at the start, sunk into the ground, and grows up as the building comes down
local function riseHeap(folder, b, base: number, T: number, d0: number)
	local list, per, cf0 = {}, {}, {}
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			local top = p.Position.Y + math.abs(p.CFrame.RightVector.Y) * p.Size.X / 2 + math.abs(p.CFrame.UpVector.Y) * p.Size.Y / 2 + math.abs(p.CFrame.LookVector.Y) * p.Size.Z / 2
			table.insert(list, p); table.insert(cf0, p.CFrame); table.insert(per, math.max(0, top - base) + 0.4)
		end
	end
	for i, p in list do p.CFrame = cf0[i] - Vector3.new(0, per[i], 0) end
	folder.Parent = b
	animate(list, { k = "rise", T = T, d0 = d0 }, per, nil, cf0)
	-- (G8, 11 Dec 2026: a heap spilled across a road may close it to tanks - SessionKit.CraterUse, once it has settled)
	task.delay(T + 0.3, function()
		if folder.Parent then pcall(function() require(script.Parent.CraterUse).AddRubble(folder) end) end
	end)
end

local DUST = Color3.fromRGB(98, 92, 84)
local function heap(folder, palette, cf: CFrame, sx: number, sz: number, base: number, pile: number, lean: Vector3, spill: number)
	local rot = cf.Rotation
	local function mound(u, v) return pile * math.max(0, 1 - math.max(math.abs(u), math.abs(v)) ^ 1.6) end
	-- the body of the heap: a few broad, low slabs of dust and broken masonry
	for k = 1, 4 do
		local f = 1 - (k - 1) * 0.22
		local hh = math.max(0.4, pile * 0.55 * (k / 4) + 0.3)
		local p = Instance.new("Part"); p.Anchored = true
		p.Size = Vector3.new(sx * f * (0.85 + math.random() * 0.2), hh, sz * f * (0.85 + math.random() * 0.2))
		p.Color = DUST:Lerp(palette[math.random(#palette)][1], 0.25); p.Material = Enum.Material.Slate
		p.CFrame = CFrame.new(cf.Position.X, base + hh / 2 - 0.25, cf.Position.Z) * rot * CFrame.Angles(math.rad(math.random(-4, 4)), math.rad(math.random(-8, 8)), math.rad(math.random(-4, 4)))
			+ lean * (spill * 0.25 * (1 - f))
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = folder
	end
	-- loose masonry on top: lots of small, dust-covered pieces in the building's own colours
	local count = math.clamp(math.floor(sx * sz / 3.5), 24, 150)
	for k = 1, count do
		local u = (math.random() + math.random() - 1)
		local v = (math.random() + math.random() - 1)
		local pal = palette[math.random(#palette)]
		local w = math.random() * 1.8 + 0.8
		local hh = math.random() * 0.9 + 0.4
		local at = cf:PointToWorldSpace(Vector3.new(u * sx * 0.5, 0, v * sz * 0.5)) + lean * (math.random() * spill * math.max(0, u * (lean:Dot(cf.RightVector) >= 0 and 1 or -1) + 0.4))
		local p = Instance.new(math.random() < 0.3 and "WedgePart" or "Part")
		p.Anchored = true; p.Size = Vector3.new(w, hh, w * (0.6 + math.random() * 0.8))
		p.Color = pal[1]:Lerp(DUST, 0.25 + math.random() * 0.35); p.Material = pal[2]
		p.CFrame = CFrame.new(at.X, base + mound(u, v) + hh * 0.2, at.Z) * CFrame.Angles(math.rad(math.random(-25, 25)), math.random() * 6.28, math.rad(math.random(-25, 25)))
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = folder
	end
	-- joists and girders sticking out
	for k = 1, math.clamp(math.floor(count / 12), 3, 10) do
		local u, v = (math.random() - 0.5) * 1.4, (math.random() - 0.5) * 1.4
		local at = cf:PointToWorldSpace(Vector3.new(u * sx * 0.5, 0, v * sz * 0.5))
		local L = math.random() * 4 + 3
		local p = Instance.new("Part"); p.Anchored = true; p.Size = Vector3.new(0.35, 0.35, L)
		p.Color = math.random() < 0.6 and Color3.fromRGB(62, 46, 32) or Color3.fromRGB(64, 60, 56)
		p.Material = p.Color.R > 0.25 and Enum.Material.Wood or Enum.Material.CorrodedMetal
		p.CFrame = CFrame.new(at.X, base + mound(u, v) + 0.6, at.Z) * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.Angles(math.rad(math.random(12, 40)), 0, 0)
		p.Parent = folder
	end
end

-- what's left of the ground floor: the lower walls snap off at uneven heights
local function stumpOrDrop(p, cf0, bottomRel, base, stumpTop)
	if not (bottomRel < 1.5 and p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Size.Y > 2.5 and math.abs(cf0.UpVector.Y) > 0.9 and stumpTop > 1.2) then
		p:Destroy(); return
	end
	p.CFrame = cf0
	local long = p.Size.X >= p.Size.Z and cf0.RightVector or cf0.LookVector
	local L = math.max(p.Size.X, p.Size.Z)
	local k = math.clamp(math.floor(L / 3), 1, 5)
	local pieces = { p }
	for i = 1, k - 1 do
		local pt = cf0.Position + long * (-L / 2 + L * i / k + (math.random() - 0.5) * L / k * 0.5)
		local nxt = {}
		for _, q in pieces do if q.Parent then for _, r in splitAt(q, long, pt, 0) do table.insert(nxt, r) end end end
		pieces = nxt
	end
	for _, q in pieces do
		if #pieces > 1 and math.random() < 0.25 then q:Destroy()
		else
			local hgt = 0.8 + math.random() * (stumpTop - 0.8)
			local pos = q.Position
			q.Size = Vector3.new(q.Size.X, hgt, q.Size.Z)
			q.CFrame = CFrame.new(pos.X, base + hgt / 2, pos.Z) * cf0.Rotation
			q.Color = q.Color:Lerp(Color3.fromRGB(40, 36, 32), 0.25)
		end
	end
end

local function extentAlong(p: BasePart, dir: Vector3)
	local cf, s = p.CFrame, p.Size
	return math.abs(cf.RightVector:Dot(dir)) * s.X / 2 + math.abs(cf.UpVector:Dot(dir)) * s.Y / 2 + math.abs(cf.LookVector:Dot(dir)) * s.Z / 2
end

-- small fittings (lamps, sills, frames, signs) left hanging in the air once what held them is gone
local function sweepOrphans(b, base: number)
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude
	for pass = 1, 25 do
		local gone = 0
		for _, p in structParts(b) do
			if p.Parent and (p.Size.X * p.Size.Y * p.Size.Z < 12 or p.Name == "Eave" or (p:FindFirstAncestor("Interior") and p.Size.X * p.Size.Y * p.Size.Z < 60)) and p.Position.Y - extentAlong(p, Vector3.yAxis) > base + 0.6 then
				op.FilterDescendantsInstances = { p }
				local held = false
				for _, h in workspace:GetPartBoundsInBox(p.CFrame, p.Size + Vector3.new(0.25, 0.25, 0.25), op) do
					if h.Anchored and h.Transparency < 0.9 and h.Position.Y - extentAlong(h, Vector3.yAxis) < p.Position.Y - extentAlong(p, Vector3.yAxis) - 0.05 and not h:FindFirstAncestor("Nav") then held = true break end
				end
				if not held then p:Destroy(); gone += 1 end
			end
		end
		if gone == 0 then break end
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
		if w > 6 and p.Size.Y > 1.5 and p.Transparency < 0.5 and p.Material ~= Enum.Material.Glass and not p:FindFirstAncestor("Interior") and not p.Name:find("Roof") then table.insert(palette, { p.Color, p.Material }) end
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
		heap(folder, palette, e.CF - e.CF.Position + centre, e.Size.X, e.Size.Z, base, math.clamp(H * 0.32, 2.5, 11), lean, H * 0.3)
		riseHeap(folder, b, base, 2.4, 0.25)
		animate(parts, { k = "sag", T = 2.3, D = H * 0.9, H = H, L = lean, S = 0.35, A = math.rad(16), ax = Vector3.yAxis:Cross(lean).Unit }, bottom, function(cf0)
			for i, p in parts do if p.Parent then stumpOrDrop(p, cf0[i], bottom[i], base, stumpTop) end end
			b:SetAttribute("Damage", 99)
		end)
		return
	end

	if mode == "Split" then
		-- a long block breaks across its length (two real halves); only near-square ones break towards the hits
		local sxw, szw = e.Size.X, e.Size.Z
		if math.max(sxw, szw) > 1.3 * math.min(sxw, szw) then
			local longIsX = sxw > szw
			local ax2 = longIsX and ax or az
			n = ax2 * (lean:Dot(ax2) >= 0 and 1 or -1)
			perp = Vector3.yAxis:Cross(n)
			half = (longIsX and sxw or szw) / 2
			wide = longIsX and szw or sxw
			footCF = CFrame.fromMatrix(centre, perp, Vector3.yAxis)
		end
		local cut = (math.random() - 0.5) * half * 0.5
		local cutPt = centre + n * cut
		splitAll(b, n, cutPt, 0.5)
		local falling, standing = {}, {}
		for _, p in structParts(b) do
			if (p.Position - cutPt):Dot(n) > 0 then table.insert(falling, p) else table.insert(standing, p) end
		end
		-- the break line: a strip along the cut, stepped into columns of different heights so it reads as torn
		-- brickwork with floors hanging out, not a clean slice. Every part in a column is cut to that column's
		-- height, so nothing is left above what holds it.
		local K = math.clamp(math.floor(wide / 2.2), 4, 8)
		-- two layers back from the break: the front one crumbled low, the one behind it a little higher
		local d1 = 1.2 + math.random() * 1.0
		local d2 = d1 + 1.6 + math.random() * 1.6
		local hs1, hs2 = {}, {}
		for k = 1, K do
			hs1[k] = base + H * (0.12 + math.random() * 0.5)
			hs2[k] = math.max(hs1[k] + 1, base + H * (0.35 + math.random() * 0.55))
		end
		hs2[math.random(K)] = base + H * (0.9 + math.random() * 0.1)
		local edge = {}
		for _, p in standing do
			if p.Parent and (cutPt - p.Position):Dot(n) - extentAlong(p, n) < 0.6 then
				local pieces = { p }
				for _, d in { d2, d1 } do
					local nxt = {}
					for _, q in pieces do
						if q.Parent and extentAlong(q, n) * 2 > 0.5 then for _, r in splitAt(q, n, cutPt - n * d, 0) do table.insert(nxt, r) end
						elseif q.Parent then table.insert(nxt, q) end
					end
					pieces = nxt
				end
				for _, q in pieces do
					if q.Parent and (cutPt - q.Position):Dot(n) < d2 then table.insert(edge, q)
					elseif q.Parent and #pieces == 1 and q.Position.Y + extentAlong(q, Vector3.yAxis) > base + H * 0.5 then
						q:Destroy() -- roofs, cornices and anything else that can't be cut cleanly go down with the other half
					end
				end
			end
		end
		local cuts = {}
		for k = 1, K - 1 do cuts[k] = -wide / 2 + wide * k / K + (math.random() - 0.5) * wide / K * 0.5 end
		local strips = edge
		for _, c in cuts do
			local nxt = {}
			for _, q in strips do if q.Parent then for _, r in splitAt(q, perp, centre + perp * c, 0) do table.insert(nxt, r) end end end
			strips = nxt
		end
		for _, q in strips do
			if q.Parent then
				local a = (q.Position - centre):Dot(perp)
				local k = 1
				for i, c in cuts do if a > c then k = i + 1 end end
				local d = (cutPt - q.Position):Dot(n)
				local top = d < d1 and hs1[k] - (d1 - d) * 0.5 or hs2[k]
				local up = extentAlong(q, Vector3.yAxis)
				local bot = q.Position.Y - up
				if bot >= top - 0.15 then q:Destroy()
				elseif q.Position.Y + up > top then
					if q:IsA("Part") and q.Shape == Enum.PartType.Block and math.abs(q.CFrame.UpVector.Y) > 0.9 then
						local h = top - bot
						q.Size = Vector3.new(q.Size.X, h, q.Size.Z); q.CFrame = CFrame.new(q.Position.X, bot + h / 2, q.Position.Z) * q.CFrame.Rotation
						q.Color = q.Color:Lerp(Color3.fromRGB(58, 52, 46), 0.12)
					else q:Destroy() end
				elseif not (q:IsA("Part") and q.Shape == Enum.PartType.Block) and q.Position.Y + up > base + H * 0.5 then
					q:Destroy()
				end
			end
		end
		sweepOrphans(b, base)
		local fallLen = half - cut
		local fallCentre = cutPt + n * (fallLen / 2)
		local fallCF = footCF - footCF.Position + fallCentre + Vector3.new(0, e.CF.Position.Y - base, 0)
		Battle.Fx("BuildingCollapse", fallCentre + n * 2, Vector3.new(wide, e.Size.Y, fallLen), base)
		crush(b, fallCF, Vector3.new(wide, e.Size.Y, fallLen))
		crush(b, fallCF + n * (fallLen / 2 + H * 0.3), Vector3.new(wide + 2, e.Size.Y, H * 0.6))
		local bottom = {}
		for i, p in falling do bottom[i] = p.Position.Y - base end
		heap(folder, palette, footCF - footCF.Position + cutPt + n * (fallLen * 0.6), wide, fallLen + H * 0.3, base, math.clamp(H * 0.3, 2.2, 9), n, H * 0.2)
		riseHeap(folder, b, base, 2.1, 0.3)
		animate(falling, { k = "sag", T = 2.0, D = H * 0.85, H = H, L = n, S = 0.5, A = math.rad(28), ax = Vector3.yAxis:Cross(n).Unit }, bottom, function(cf0)
			for i, p in falling do if p.Parent then stumpOrDrop(p, cf0[i], bottom[i], base, stumpTop) end end
			b:SetAttribute("Damage", 99)
			sweepOrphans(b, base)
		end)
		return
	end

	if mode == "Blown" then
		local side = math.random() < 0.5 and 1 or -1
		local cornerW = wide * (0.32 + math.random() * 0.2)
		local depth = half * 2 * (0.32 + math.random() * 0.2)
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
		sweepOrphans(b, base)
		heap(folder, palette, footCF - footCF.Position + centre + n * (half + 2) + perp * side * (wide / 2 - cornerW / 2), cornerW + 2, 5, base, math.clamp(H * 0.18, 1.5, 5), n, 3)
		riseHeap(folder, b, base, 1.4, 0.2)
		b:SetAttribute("Damage", 99)
		return
	end

	-- Topple
	local hSplit = base + H * (0.4 + math.random() * 0.15)
	splitAll(b, Vector3.yAxis, Vector3.new(0, hSplit, 0), 0)
	local lower, upper = {}, {}
	for _, p in structParts(b) do if p.Position.Y < hSplit then table.insert(lower, p) else table.insert(upper, p) end end
	local pile = math.clamp((hSplit - base) * 0.55, 2, 8)
	local drop = (hSplit - base) - pile
	local tiltAng = math.rad(18 + math.random() * 14)
	local hinge = centre - n * half + Vector3.new(0, hSplit - base, 0)
	local axis = Vector3.yAxis:Cross(n).Unit
	Battle.Fx("BuildingCollapse", e.CF.Position, e.Size, base)
	crush(b, e.CF, e.Size)
	crush(b, e.CF + n * (half + H * 0.25), Vector3.new(wide + 2, e.Size.Y, H * 0.5))
	local bottom = {}
	for i, p in lower do bottom[i] = p.Position.Y - base end
	heap(folder, palette, e.CF - e.CF.Position + centre, e.Size.X, e.Size.Z, base, pile, n, 1.5)
	riseHeap(folder, b, base, 1.7, 0.15)
	animate(lower, { k = "drop", T = 1.6, D = drop * 1.05 }, bottom, function(cf0)
		for i, p in lower do if p.Parent then stumpOrDrop(p, cf0[i], bottom[i], base, math.min(stumpTop, pile)) end end
		b:SetAttribute("Damage", 99)
	end)
	local zeros = {}
	for i = 1, #upper do zeros[i] = 0 end
	animate(upper, { k = "tip", T = 2.2, D = drop, P = hinge, ax = axis, A = tiltAng }, zeros)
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
-- round (v2, optional): { Cal = mm } or { Kg = bomb } (+ Fuze, AP, Mortar) - the size comes from it
-- (Squads.CraterShape); without it (an older caller) the size is guessed from the blast power as before
local function craterSpec(power, round, part, material, dir)
	local mat = material or ((part and part:IsA("BasePart")) and part.Material) or nil
	local info = { Material = material }
	if dir and Vector3.new(dir.X, 0, dir.Z).Magnitude > 0.2 then info.Yaw = math.atan2(dir.Z, dir.X) end
	if round then
		local s = CS.size(round, CS.SoilFor(frontName(), mat))
		info.D = s.D
		info.Kg = type(round) == "table" and round.Kg or nil   -- (bombs: CraterUse's hull-down and road-block size test)
		return s.R, info
	end
	local R = 0.7 + 0.85 * power
	info.D = R * 0.6
	return R, info
end
local function craterAt(pos: Vector3, normal: Vector3, power: number, part: Instance?, round, dir)
	if power < 0.6 then return end
	if part and isGround(part, normal) then
		local R, info = craterSpec(power, round, part, nil, dir)
		D.Crater(pos, R, part, info)
		return
	end
	-- a big one bursting on a tank, a wall's foot or a crate: is the ground right under it?
	if power >= 1.4 then
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
		local inc = {}
		if GROUND then table.insert(inc, GROUND) end
		table.insert(inc, workspace.Terrain)
		rp.FilterDescendantsInstances = inc
		local h = workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -4, 0), rp)
		if h then
			local R, info = craterSpec(power, round, h.Instance, h.Instance:IsA("Terrain") and h.Material or nil, dir)
			info.D *= 0.9
			D.Crater(h.Position, R * 0.9, h.Instance, info)
		end
	end
end
D.CraterAt = craterAt

function D.Hit(part: BasePart, pos: Vector3, normal: Vector3, dir: Vector3, power: number, round)
	if not part or not part.Parent then return end
	power = power or 1
	dir = (dir and dir.Magnitude > 0.01) and dir or -normal
	local b = buildingOf(part)
	-- big HE: structure, craters
	if power >= BIG then
		D.Blast(pos, normal, power, dir, part)
		craterAt(pos, normal, power, part, round, dir)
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
		craterAt(pos, normal, power, part, round, dir)
	end
end
-- a big blast with nothing particular struck (a direct hit on a tank, an air burst near the ground)
function D.BigBlast(pos: Vector3, normal: Vector3, power: number, dir: Vector3?, round)
	if (power or 0) < BIG then return end
	D.Blast(pos, normal, power, dir, nil)
	craterAt(pos, normal, power, nil, round, dir)
end

-- the map's own craters (step 6): after this module has loaded (MapCraters requires it)
task.defer(function()
	local m = script.Parent:FindFirstChild("MapCraters")
	if m then
		local ok, err = pcall(require, m)
		if not ok then warn("[MapCraters] " .. tostring(err)) end
	end
end)

return D

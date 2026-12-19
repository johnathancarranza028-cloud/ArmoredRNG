--[[
	AreaDressing — period set-dressing for each battle, added to workspace.Areas.<Id>.Dressing (rebuilt each run).
	Everything is placed only on open ground: off roads/streets/ice, clear of zone flags (so formations and
	captures aren't affected), clear of buildings and existing cover, spaced apart. Big pieces (wrecks, rocks,
	boats, haystacks) get an invisible collision box so tanks and the path-finder go round them; small debris
	doesn't collide at all.
	D.Dress(id) -> count
]]
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local D = {}
-- the winter fronts (bare trees): Outskirts' own list, so the two never disagree
local WINTER = (function()
	local ok, O = pcall(require, game.ReplicatedStorage.Squads.Outskirts)
	return (ok and type(O) == "table" and O.WINTER) or { Moscow = true, Bastogne = true, Bulge = true }
end)()
local Y0 = 4
local BAD = { "Road", "Street", "Avenue", "Walk", "Deck", "Embankment", "Ice", "River", "Rail", "Pier", "Parapet", "Girder", "Camp" }

local function part(parent, name, size, cf, color, mat, shape, collide)
	local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic; p.TopSurface = 0; p.BottomSurface = 0
	if shape then p.Shape = shape end
	p.CanCollide = collide == true; p.CanTouch = false
	p.Parent = parent
	return p
end
local function blocker(parent, size, cf)
	local b = part(parent, "Blocker", size, cf, Color3.new(), nil, nil, true)
	b.Transparency = 1; b.CastShadow = false
	-- (Collider: it only keeps tanks off - shells and sight lines look past it, SessionKit Battle.Colliders)
	b:SetAttribute("Collider", true)
	return b
end
local function shade(c, k) return c:Lerp(Color3.new(0, 0, 0), k) end
local function inWreck(p)
	local a = p.Parent
	while a and a ~= workspace do
		if a.Name:sub(1, 6) == "Wreck_" or a.Name == "ZeroWreck" or a.Name == "BettyWreck" then return true end
		a = a.Parent
	end
	return false
end

-- ---------- placement ----------
local Ctx = {}
Ctx.__index = Ctx
function Ctx:free(x, z, r)
	local w = self.O + Vector3.new(x, 0, z)
	if math.abs(x) > (self.XB or 96) or z < (self.ZB or -104) or z > 100 then return nil end
	for _, f in self.Flags do if (Vector3.new(f.X, 0, f.Z) - Vector3.new(w.X, 0, w.Z)).Magnitude < 13 + r then return nil end end
	for _, q in self.Used do if (q.p - w).Magnitude < q.r + r + 1.5 then return nil end end
	-- ground under the centre and round the edge: open ground only, nothing built on it
	for _, off in { Vector3.zero, Vector3.new(r + 2, 0, 0), Vector3.new(-r - 2, 0, 0), Vector3.new(0, 0, r + 2), Vector3.new(0, 0, -r - 2) } do
		local h = workspace:Raycast(w + off + Vector3.new(0, 40, 0), Vector3.new(0, -60, 0), self.Rp)
		if not h or math.abs(h.Position.Y - Y0) > 0.6 then return nil end
		local n = h.Instance.Name
		for _, b in BAD do if n:find(b) then return nil end end
		if not h.Instance:IsDescendantOf(self.A.Ground) then return nil end
	end
	local box = workspace:GetPartBoundsInBox(CFrame.new(w + Vector3.new(0, 3, 0)), Vector3.new(r * 2 + 3, 5, r * 2 + 3), self.Op)
	for _, q in box do if q.CanCollide or q:IsDescendantOf(self.A.Buildings) then return nil end end
	return CFrame.new(Vector3.new(w.X, Y0, w.Z))
end
-- try `n` random spots for an item of radius r; build(cf) places it
function Ctx:scatter(n, r, build)
	-- bigger (expanded) fields get proportionally more of everything except the one-off wrecks
	if n > 2 then n = math.ceil(n * (self.Mul or 1)) end
	local placed, tries = 0, 0
	while placed < n and tries < n * 30 do
		tries += 1
		local x, z = self.Rng:NextNumber(-(self.XB or 96) + 2, (self.XB or 96) - 2), self.Rng:NextNumber((self.ZB or -104) + 2, 98)
		local cf = self:free(x, z, r)
		if cf then
			cf = cf * CFrame.Angles(0, self.Rng:NextNumber(0, math.pi * 2), 0)
			build(cf, self.Rng)
			table.insert(self.Used, { p = cf.Position, r = r })
			placed += 1
		end
	end
	self.Count += placed
	return placed
end

-- ---------- props ----------
local P = {}
-- a short horseshoe of sandbags (a dug-in rifle or MG position)
function P.Sandbags(F, cf, R)
	local m = Instance.new("Model"); m.Name = "Sandbags"; m.Parent = F
	local col = Color3.fromRGB(150, 132, 96)
	local n = R:NextInteger(5, 7)
	for k = 1, n do
		local c = cf * CFrame.Angles(0, (k - (n + 1) / 2) * 0.34, 0) * CFrame.new(0, 0, -2.6)
		part(m, "Bag", Vector3.new(1.25, 0.5, 0.7), c * CFrame.new(0, 0.25, 0), shade(col, R:NextNumber(0, 0.22)), Enum.Material.Fabric)
		if k > 1 and k < n then part(m, "Bag", Vector3.new(1.25, 0.5, 0.7), c * CFrame.new(0.3, 0.74, 0) * CFrame.Angles(0, 0.12, 0), shade(col, R:NextNumber(0, 0.22)), Enum.Material.Fabric) end
	end
	blocker(m, Vector3.new(5.6, 1.1, 1.6), cf * CFrame.new(0, 0.55, -2.4))
end
-- churned tank tracks across the field (two treads, one gentle bend)
function P.Tracks(F, cf, R)
	local h = workspace:Raycast(cf.Position + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0))
	local col = shade(h and h.Instance.Color or Color3.fromRGB(90, 80, 60), 0.3)
	local half = R:NextNumber(5, 8)
	local c2 = cf * CFrame.new(0, 0, -half) * CFrame.Angles(0, R:NextNumber(-0.4, 0.4), 0)
	for _, c in { cf, c2 } do
		for _, x in { -1.55, 1.55 } do
			part(F, "TrackMark", Vector3.new(0.75, 0.05, half + 0.25), c * CFrame.new(x, 0.03, -half / 2), col, Enum.Material.Ground)
		end
	end
end
-- burnt ground where a shell or a vehicle burned
function P.Scorch(F, cf, R)
	local r = R:NextNumber(1.4, 2.8)
	part(F, "Scorch", Vector3.new(0.1, r * 2, r * 2), cf * CFrame.new(0, 0.025, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 27, 24), Enum.Material.Ground, Enum.PartType.Cylinder)
	for k = 1, 2 do
		part(F, "Debris", Vector3.new(R:NextNumber(0.3, 0.7), 0.2, R:NextNumber(0.3, 0.7)), cf * CFrame.new(R:NextNumber(-r, r) * 0.6, 0.1, R:NextNumber(-r, r) * 0.6) * CFrame.Angles(0, R:NextNumber(0, 6), 0), Color3.fromRGB(44, 40, 36), Enum.Material.Metal)
	end
end
function P.Crater(F, cf, R, col)
	local r = R:NextNumber(1.8, 3.6)
	part(F, "Crater", Vector3.new(0.2, r * 2, r * 2), cf * CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, math.rad(90)), col or Color3.fromRGB(58, 50, 42), Enum.Material.Ground, Enum.PartType.Cylinder)
	for k = 1, 5 do
		local a = k / 5 * math.pi * 2
		part(F, "Spoil", Vector3.new(R:NextNumber(0.6, 1.2), 0.35, R:NextNumber(0.6, 1.2)), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.12, -r) * CFrame.Angles(math.rad(R:NextNumber(-12, 12)), 0, 0), shade(col or Color3.fromRGB(96, 82, 64), -0.1), Enum.Material.Ground)
	end
end
function P.Rubble(F, cf, R, col)
	local m = Instance.new("Model"); m.Name = "Rubble"; m.Parent = F
	for k = 1, 9 do
		local s = R:NextNumber(0.5, 1.6)
		part(m, "Chunk", Vector3.new(s * 1.4, s * 0.7, s), cf * CFrame.new(R:NextNumber(-2.4, 2.4), s * 0.25, R:NextNumber(-2.4, 2.4)) * CFrame.Angles(R:NextNumber(-0.5, 0.5), R:NextNumber(0, 6), R:NextNumber(-0.5, 0.5)), shade(col, R:NextNumber(0, 0.35)), Enum.Material.Brick)
	end
	for k = 1, 3 do part(m, "Plank", Vector3.new(0.2, 0.15, R:NextNumber(1.5, 3)), cf * CFrame.new(R:NextNumber(-2, 2), 0.3, R:NextNumber(-2, 2)) * CFrame.Angles(R:NextNumber(-0.3, 0.3), R:NextNumber(0, 6), 0), Color3.fromRGB(88, 66, 46), Enum.Material.Wood) end
	blocker(m, Vector3.new(4, 1.6, 4), cf * CFrame.new(0, 0.8, 0))
end
function P.Drums(F, cf, R)
	for k = 1, R:NextInteger(2, 4) do
		local c = ({ Color3.fromRGB(70, 74, 52), Color3.fromRGB(110, 40, 30), Color3.fromRGB(60, 62, 64) })[R:NextInteger(1, 3)]
		local tipped = R:NextNumber() < 0.3
		local p = part(F, "Drum", Vector3.new(1.4, 0.95, 0.95), cf * CFrame.new(R:NextNumber(-1.2, 1.2), tipped and 0.48 or 0.7, R:NextNumber(-1.2, 1.2)) * (tipped and CFrame.Angles(0, R:NextNumber(0, 6), 0) or CFrame.Angles(0, 0, math.rad(90))), c, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
end
function P.Crates(F, cf, R, col)
	local c = col or Color3.fromRGB(112, 92, 60)
	for k = 1, R:NextInteger(2, 4) do
		local s = R:NextNumber(0.9, 1.4)
		local stack = k > 2 and 1 or 0
		part(F, "Crate", Vector3.new(s, s, s * 1.3), cf * CFrame.new((k - 2) * 1.0, s / 2 + stack * s, R:NextNumber(-0.4, 0.4)) * CFrame.Angles(0, R:NextNumber(-0.3, 0.3), 0), shade(c, R:NextNumber(0, 0.2)), Enum.Material.WoodPlanks)
	end
end
function P.Palm(F, cf, R, broken)
	local m = Instance.new("Model"); m.Name = broken and "PalmStump" or "Palm"; m.Parent = F
	local h = broken and R:NextNumber(2.5, 5) or R:NextNumber(9, 13)
	local lean = CFrame.Angles(math.rad(R:NextNumber(-8, 8)), 0, math.rad(R:NextNumber(-8, 8)))
	part(m, "Trunk", Vector3.new(0.7, h, 0.7), cf * lean * CFrame.new(0, h / 2, 0), Color3.fromRGB(120, 98, 70), Enum.Material.Wood, nil, true)
	if broken then
		part(m, "Splinters", Vector3.new(0.8, 0.6, 0.8), cf * lean * CFrame.new(0, h + 0.2, 0) * CFrame.Angles(0.4, 0.6, 0.3), Color3.fromRGB(150, 128, 92), Enum.Material.Wood)
		part(m, "Fallen", Vector3.new(0.6, 0.6, R:NextNumber(5, 8)), cf * CFrame.new(1.5, 0.3, 2) * CFrame.Angles(0, R:NextNumber(0, 6), 0), Color3.fromRGB(110, 90, 64), Enum.Material.Wood)
	else
		for k = 0, 6 do
			part(m, "Frond", Vector3.new(0.3, 0.12, 4.4), cf * lean * CFrame.new(0, h, 0) * CFrame.Angles(0, k / 7 * math.pi * 2, 0) * CFrame.new(0, 0, -1.9) * CFrame.Angles(math.rad(-28), 0, 0), Color3.fromRGB(64, 116, 50):Lerp(Color3.fromRGB(110, 120, 60), R:NextNumber() * 0.4), Enum.Material.Grass)
		end
	end
end
function P.Pine(F, cf, R, snow)
	local m = Instance.new("Model"); m.Name = "Pine"; m.Parent = F
	local h = R:NextNumber(10, 15)
	part(m, "Trunk", Vector3.new(0.8, h * 0.55, 0.8), cf * CFrame.new(0, h * 0.27, 0), Color3.fromRGB(76, 58, 42), Enum.Material.Wood, nil, true)
	for k = 0, 3 do
		local s = (5.2 - k * 1.2)
		local c = Color3.fromRGB(42, 70, 46)
		if snow then c = c:Lerp(Color3.fromRGB(235, 238, 240), 0.3 + k * 0.1) end
		local p = part(m, "Crown", Vector3.new(s, h * 0.26, s), cf * CFrame.new(0, h * (0.32 + k * 0.19), 0) * CFrame.Angles(0, k * 0.5, 0), c, snow and Enum.Material.Snow or Enum.Material.Grass)
		local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.FileMesh; mesh.MeshId = "rbxassetid://1033714"; mesh.Scale = Vector3.new(s * 0.9, h * 0.28, s * 0.9); mesh.Parent = p
	end
end
-- a birch: a real birch model (ReplicatedStorage.Squads.CutsceneProps.Birch1-6) on an invisible trunk.
--   bare = true (the winter fronts, Outskirts' O.WINTER): the leaf mesh is taken off (its SurfaceAppearance is
--   the one with AlphaMode Transparency), as the Builder did by hand on Moscow on 11 Dec 2026.
--   Height: (the old ball tree's top, h + 1.75) x 1.5-1.75, standing on the ground at the trunk.
--   Built in two steps so a front's dressing lands exactly where the old ball-crown code put it:
--   P.Birch places the trunk and an invisible stand-in the size of the old crown (the placement checks of every
--   later prop see the same solids as before), and only ONE draw (h) comes from the recipe's random stream;
--   P.FinishBirches (D.Dress calls it after the recipe) swaps the stand-in for the mesh and turns the Trunk into
--   the invisible, non-colliding, CanQuery collider every map tree has (shells and sight lines hit it, TreeFell
--   finds the tree by it; trees never block anyone). The model, its size and lean come from a stream seeded by
--   the spot. Anyone calling P.Birch outside D.Dress must call P.FinishBirches(folder) afterwards.
local BIRCH_LEAN = 0.04
local BIRCH_SPACE = "_BirchCrownSpace"
function P.Birch(F, cf, R, bare)
	local m = Instance.new("Model"); m.Name = "Birch"
	local h = R:NextNumber(8, 12)
	part(m, "Trunk", Vector3.new(0.45, h, 0.45), cf * CFrame.new(0, h / 2, 0), Color3.fromRGB(226, 222, 212), Enum.Material.Wood, nil, true)
	local sp = part(m, BIRCH_SPACE, Vector3.new(3.5, 4.5, 3.5), cf * CFrame.new(0, h - 0.5, 0), Color3.new(), nil, Enum.PartType.Ball)
	sp.Transparency = 1; sp.CastShadow = false
	m:SetAttribute("BirchBare", bare == true)
	m.Parent = F
	return m
end
local function birchMesh(m, bare)
	local trunk = m:FindFirstChild("Trunk")
	if not trunk then return end
	local h = trunk.Size.Y
	local cf = trunk.CFrame * CFrame.new(0, -h / 2, 0)
	local props = game.ReplicatedStorage.Squads:FindFirstChild("CutsceneProps")
	local r2 = Random.new(math.floor(cf.X * 31 + cf.Z * 17 + 0.5))
	local src = props and props:FindFirstChild("Birch" .. r2:NextInteger(1, 6))
	if not src then return end
	local t = src:Clone()
	for _, q in t:GetDescendants() do
		if q:IsA("JointInstance") or q:IsA("WeldConstraint") then q:Destroy()
		elseif bare and q:IsA("MeshPart") then
			local sa = q:FindFirstChildOfClass("SurfaceAppearance")
			if sa and sa.AlphaMode == Enum.AlphaMode.Transparency then q:Destroy() end
		end
	end
	-- world-space extent of what's left (each part's oriented box)
	local function extent()
		local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, q in t:GetDescendants() do
			if q:IsA("BasePart") then
				local c, s = q.CFrame, q.Size / 2
				local e = Vector3.new(
					math.abs(c.RightVector.X) * s.X + math.abs(c.UpVector.X) * s.Y + math.abs(c.LookVector.X) * s.Z,
					math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z,
					math.abs(c.RightVector.Z) * s.X + math.abs(c.UpVector.Z) * s.Y + math.abs(c.LookVector.Z) * s.Z)
				lo = lo:Min(c.Position - e); hi = hi:Max(c.Position + e)
			end
		end
		return lo, hi
	end
	local lo, hi = extent()
	local want = (h + 1.75) * r2:NextNumber(1.5, 1.75)
	if hi.Y > lo.Y then t:ScaleTo(t:GetScale() * want / (hi.Y - lo.Y)) end
	-- upright as stored, turned to the spot's heading, a slight natural lean, its foot on the ground at the trunk
	local pv = t:GetPivot()
	t:PivotTo(CFrame.new(pv.Position) * (cf - cf.Position) * CFrame.Angles(r2:NextNumber(-BIRCH_LEAN, BIRCH_LEAN), 0, r2:NextNumber(-BIRCH_LEAN, BIRCH_LEAN)) * (pv - pv.Position))
	lo, hi = extent()
	t:PivotTo(t:GetPivot() + Vector3.new(cf.X - (lo.X + hi.X) / 2, cf.Y - lo.Y, cf.Z - (lo.Z + hi.Z) / 2))
	for _, q in t:GetDescendants() do
		if q:IsA("BasePart") then q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false; q.CastShadow = true end
	end
	t.Name = "Mesh"; t:SetAttribute("H", src:GetAttribute("H"))
	t.Parent = m
	trunk.Transparency = 1; trunk.CastShadow = false; trunk.CanCollide = false; trunk.CanQuery = true
	m:SetAttribute("Meshed", true)
end
function P.FinishBirches(F)
	local n = 0
	for _, m in F:GetDescendants() do
		if m:IsA("Model") and m.Name == "Birch" and m:GetAttribute("BirchBare") ~= nil then
			local sp = m:FindFirstChild(BIRCH_SPACE); if sp then sp:Destroy() end
			birchMesh(m, m:GetAttribute("BirchBare"))
			m:SetAttribute("BirchBare", nil)
			n += 1
		end
	end
	return n
end
-- every tree's trunk ends up as the map-wide kind: CanQuery (shells, sight lines, TreeFell) but never CanCollide.
-- P.Palm / P.Pine / P.Birch build theirs solid so the recipe's later placement checks (Ctx:free) keep props off
-- them exactly as before; D.Dress calls this once the recipe is done (11 Dec: Palm and Pine trunks stayed solid,
-- so tanks stopped dead at them on some fronts and drove through birches on others)
local TREE_MODEL = { Palm = true, PalmStump = true, Pine = true, Birch = true, Tree = true, BareTree = true, LeafTree = true }
function P.FinishTrunks(F)
	local n = 0
	for _, q in F:GetDescendants() do
		if q.Name == "Trunk" and q:IsA("BasePart") and q.Parent and TREE_MODEL[q.Parent.Name] then
			q.CanCollide = false; q.CanQuery = true; q.CanTouch = false
			n += 1
		end
	end
	return n
end
-- (11 Dec 2026) real shrub models (Squads.Bocage.Plant), not Ball parts; the same random draws as before, so the
-- rest of each recipe lands where it always did
local BUSHES = { "Shrub7", "Plant2", "Shrub1", "Shrub7" }
function P.Bush(F, cf, R, col)
	local Bocage = require(game.ReplicatedStorage.Squads.Bocage)
	for k = 1, R:NextInteger(1, 3) do
		local s = R:NextNumber(1.2, 2.4)
		local dx, dz = R:NextNumber(-1, 1), R:NextNumber(-1, 1)
		local pick = R:NextNumber()
		local m = Instance.new("Model"); m.Name = "Shrub"
		local r2 = Random.new(math.floor(s * 1000 + pick * 777))
		Bocage.Plant(m, BUSHES[1 + math.floor(pick * 3.999)], (cf * CFrame.new(dx, -0.1, dz)).Position, s * 1.4, r2:NextNumber(0, 6.28), 8, r2)
		m.Parent = F
	end
end
function P.BallBush_old(F, cf, R, col)
	for k = 1, R:NextInteger(1, 3) do
		local s = R:NextNumber(1.2, 2.4)
		part(F, "Bush", Vector3.new(s * 1.3, s, s * 1.3), cf * CFrame.new(R:NextNumber(-1, 1), s * 0.35, R:NextNumber(-1, 1)), (col or Color3.fromRGB(70, 96, 50)):Lerp(Color3.fromRGB(96, 110, 60), R:NextNumber() * 0.5), Enum.Material.Grass, Enum.PartType.Ball)
	end
end
function P.Rock(F, cf, R, col)
	local m = Instance.new("Model"); m.Name = "Rocks"; m.Parent = F
	local s = R:NextNumber(1.6, 3.2)
	part(m, "Rock", Vector3.new(s * 1.5, s, s * 1.2), cf * CFrame.new(0, s * 0.35, 0) * CFrame.Angles(R:NextNumber(-0.3, 0.3), R:NextNumber(0, 6), R:NextNumber(-0.3, 0.3)), shade(col, R:NextNumber(0, 0.25)), Enum.Material.Rock, nil, true)
	for k = 1, 3 do local t = s * R:NextNumber(0.3, 0.55); part(m, "Stone", Vector3.new(t * 1.3, t, t), cf * CFrame.new(R:NextNumber(-2, 2), t * 0.3, R:NextNumber(-2, 2)) * CFrame.Angles(R:NextNumber(0, 1), R:NextNumber(0, 6), 0), shade(col, R:NextNumber(0, 0.3)), Enum.Material.Rock) end
end
function P.SnowDrift(F, cf, R)
	local s = R:NextNumber(2.5, 5)
	part(F, "Drift", Vector3.new(s * 1.8, s * 0.45, s), cf * CFrame.new(0, 0.05, 0), Color3.fromRGB(238, 242, 246), Enum.Material.Snow, Enum.PartType.Ball)
end
-- a small rick of twine-tied straw bales, laid in courses like brickwork (each course offset half a bale), the
-- top course with a bale or two already taken (small pick-up balers were working on farms all through the war)
local HAY_STRAW = "rbxassetid://4707302004"
function P.Haystack(F, cf, R)
	local m = Instance.new("Model"); m.Name = "Haystack"; m.Parent = F
	local L, H, W, gap = 1.7, 0.78, 0.9, 0.07
	local cols, rows, layers = R:NextInteger(2, 3), 2, R:NextInteger(2, 3)
	local gold = Color3.fromRGB(214, 186, 118):Lerp(Color3.fromRGB(150, 136, 108), R:NextNumber(0, 0.45))
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = { m }
	-- (built straight up like the farmers stack them: bale on bale in columns; on a slope each column stands on
	--  its own patch of ground, bedded a little into it)
	local gone = (layers > 1 and R:NextNumber() < 0.6) and R:NextInteger(1, cols) or nil
	for c = 0, cols - 1 do
		for r = 0, rows - 1 do
			local x = (c - (cols - 1) / 2) * (L + gap)
			local z = (r - (rows - 1) / 2) * (W + gap)
			local top = cf * CFrame.new(x, 0, z)
			local hit = workspace:Raycast(top.Position + Vector3.new(0, 8, 0), Vector3.new(0, -20, 0), rp)
			local y0 = hit and (hit.Position.Y - top.Position.Y - 0.08) or 0
			local n = layers - ((gone == c + 1 and r == 0) and 1 or 0)
			for lay = 0, n - 1 do
				local b = part(m, "Bale", Vector3.new(L, H, W), cf * CFrame.new(x + R:NextNumber(-0.03, 0.03), y0 + H / 2 + lay * (H + 0.02), z) * CFrame.Angles(0, math.rad(R:NextNumber(-1.5, 1.5)), 0),
					gold:Lerp(R:NextNumber() < 0.5 and Color3.fromRGB(226, 204, 140) or Color3.fromRGB(150, 128, 84), R:NextNumber(0, 0.4)), Enum.Material.Fabric, nil, true)
				for _, face in { Enum.NormalId.Top, Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
					local isEnd = face == Enum.NormalId.Left or face == Enum.NormalId.Right
					local t = Instance.new("Texture"); t.Texture = HAY_STRAW; t.Face = face
					t.StudsPerTileU = isEnd and 0.7 or 1.2; t.StudsPerTileV = isEnd and 0.7 or 0.9
					t.OffsetStudsU = R:NextNumber(0, 1.2); t.OffsetStudsV = R:NextNumber(0, 0.9)
					t.Color3 = isEnd and Color3.fromRGB(200, 182, 146) or Color3.new(1, 1, 1); t.Parent = b
				end
			end
		end
	end
end
function P.Bales(F, cf, R)
	for k = 1, R:NextInteger(2, 4) do
		part(F, "Bale", Vector3.new(1.4, 1.0, 1.0), cf * CFrame.new(R:NextNumber(-2, 2), 0.5, R:NextNumber(-2, 2)) * CFrame.Angles(0, R:NextNumber(0, 6), 0), Color3.fromRGB(204, 176, 98), Enum.Material.Grass)
	end
end
function P.Fence(F, cf, R)
	local len = R:NextNumber(6, 10)
	for k = 0, math.floor(len / 2) do part(F, "Post", Vector3.new(0.2, 1.4, 0.2), cf * CFrame.new(-len / 2 + k * 2, 0.7, 0), Color3.fromRGB(96, 74, 50), Enum.Material.Wood) end
	for _, y in { 0.6, 1.1 } do part(F, "Rail", Vector3.new(len, 0.12, 0.1), cf * CFrame.new(0, y, 0), Color3.fromRGB(110, 86, 58), Enum.Material.Wood) end
end
function P.Pole(F, cf, R)
	part(F, "TelegraphPole", Vector3.new(0.3, 8, 0.3), cf * CFrame.new(0, 4, 0) * CFrame.Angles(math.rad(R:NextNumber(-6, 6)), 0, 0), Color3.fromRGB(84, 64, 44), Enum.Material.Wood, nil, true)
	part(F, "Crossarm", Vector3.new(2.2, 0.18, 0.18), cf * CFrame.new(0, 7.4, 0), Color3.fromRGB(84, 64, 44), Enum.Material.Wood)
end
-- (11 Dec 2026) hedgehogs are never scattered about a field in little groups any more: they stand in belts across
-- the approaches (AreaBuilder.B.HedgehogBelt / Squads.Hedgehog.Belt), and only on the fronts where they stood.
-- This used to build 2-4 loose "Beam" parts per group, two of each three on the same axis (an X, not a hedgehog).
-- It still draws the same random numbers, so every later prop in a recipe lands where it always did.
function P.Hedgehogs(F, cf, R)
	for k = 1, R:NextInteger(2, 4) do
		R:NextNumber(-0.8, 0.8); R:NextNumber(0, 6)
	end
end
function P.BelgianGate(F, cf, R)
	local m = Instance.new("Model"); m.Name = "BelgianGate"; m.Parent = F
	local c = Color3.fromRGB(86, 70, 56)
	part(m, "Frame", Vector3.new(5, 0.25, 0.25), cf * CFrame.new(0, 3, 0), c, Enum.Material.CorrodedMetal)
	for _, x in { -2.4, 0, 2.4 } do part(m, "Upright", Vector3.new(0.25, 3, 0.25), cf * CFrame.new(x, 1.5, 0), c, Enum.Material.CorrodedMetal) end
	part(m, "Brace", Vector3.new(0.25, 0.25, 3), cf * CFrame.new(0, 1.2, 1.3) * CFrame.Angles(math.rad(-35), 0, 0), c, Enum.Material.CorrodedMetal)
	blocker(m, Vector3.new(5, 3, 1), cf * CFrame.new(0, 1.5, 0))
end
function P.Wire(F, cf, R)
	local len = R:NextNumber(6, 12)
	for k = 0, math.floor(len / 2) do part(F, "Picket", Vector3.new(0.12, 1.2, 0.12), cf * CFrame.new(-len / 2 + k * 2, 0.6, 0), Color3.fromRGB(70, 60, 48), Enum.Material.Metal) end
	for _, y in { 0.4, 0.8, 1.1 } do part(F, "Strand", Vector3.new(len, 0.04, 0.04), cf * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(R:NextNumber(-2, 2))), Color3.fromRGB(80, 80, 80), Enum.Material.Metal) end
end
function P.Trench(F, cf, R)
	local len = R:NextNumber(10, 16)
	part(F, "Trench", Vector3.new(len, 0.1, 1.6), cf * CFrame.new(0, 0.04, 0), Color3.fromRGB(64, 54, 40), Enum.Material.Ground)
	part(F, "Parapet", Vector3.new(len, 0.6, 0.9), cf * CFrame.new(0, 0.3, -1.3), Color3.fromRGB(104, 90, 66), Enum.Material.Ground)
	for k = 0, math.floor(len / 3) - 1 do part(F, "Revet", Vector3.new(0.14, 0.9, 0.14), cf * CFrame.new(-len / 2 + 1.5 + k * 3, 0.45, -0.75), Color3.fromRGB(90, 70, 48), Enum.Material.Wood) end
end
function P.Wheat(F, cf, R)
	local s = R:NextNumber(10, 18)
	part(F, "Wheat", Vector3.new(s, 0.5, s * R:NextNumber(0.6, 1)), cf * CFrame.new(0, 0.25, 0), Color3.fromRGB(196, 170, 92):Lerp(Color3.fromRGB(170, 160, 80), R:NextNumber()), Enum.Material.Grass)
end
function P.Lamp(F, cf, R)
	part(F, "LampPost", Vector3.new(0.25, 6, 0.25), cf * CFrame.new(0, 3, 0), Color3.fromRGB(40, 44, 40), Enum.Material.Metal, nil, true)
	part(F, "Lantern", Vector3.new(0.6, 0.8, 0.6), cf * CFrame.new(0, 6.2, 0), Color3.fromRGB(230, 220, 170), Enum.Material.Glass)
end
function P.MorrisColumn(F, cf, R)
	local m = Instance.new("Model"); m.Name = "MorrisColumn"; m.Parent = F
	part(m, "Column", Vector3.new(4.5, 1.8, 1.8), cf * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(200, 190, 160), Enum.Material.Fabric, Enum.PartType.Cylinder, true)
	part(m, "Cap", Vector3.new(0.6, 2.2, 2.2), cf * CFrame.new(0, 4.7, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(46, 70, 52), Enum.Material.Metal, Enum.PartType.Cylinder)
end
function P.Cafe(F, cf, R)
	for k = 1, R:NextInteger(2, 3) do
		local c = cf * CFrame.new((k - 2) * 2.2, 0, R:NextNumber(-0.6, 0.6))
		part(F, "Table", Vector3.new(0.12, 1.1, 1.1), c * CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 70, 66), Enum.Material.Metal, Enum.PartType.Cylinder)
		part(F, "Leg", Vector3.new(0.12, 1, 0.12), c * CFrame.new(0, 0.5, 0), Color3.fromRGB(50, 50, 48), Enum.Material.Metal)
		for _, s in { -1, 1 } do part(F, "Chair", Vector3.new(0.6, 0.9, 0.6), c * CFrame.new(s * 0.9, 0.45, 0) * CFrame.Angles(0, 0, s * (R:NextNumber() < 0.25 and 1.4 or 0)), Color3.fromRGB(120, 86, 54), Enum.Material.Wood) end
	end
end
function P.Car(F, cf, R)
	local m = Instance.new("Model"); m.Name = "AbandonedCar"; m.Parent = F
	local c = ({ Color3.fromRGB(40, 40, 44), Color3.fromRGB(70, 30, 26), Color3.fromRGB(40, 56, 46) })[R:NextInteger(1, 3)]
	part(m, "Body", Vector3.new(2.2, 1.0, 5), cf * CFrame.new(0, 1.0, 0), c, Enum.Material.Metal)
	part(m, "Cabin", Vector3.new(2.0, 0.9, 2.4), cf * CFrame.new(0, 1.95, 0.4), shade(c, 0.1), Enum.Material.Metal)
	for _, x in { -1.1, 1.1 } do for _, z in { -1.6, 1.6 } do part(m, "Wheel", Vector3.new(0.35, 1.0, 1.0), cf * CFrame.new(x, 0.5, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(26, 26, 26), Enum.Material.Rubber, Enum.PartType.Cylinder) end end
	blocker(m, Vector3.new(2.4, 2.2, 5.2), cf * CFrame.new(0, 1.1, 0))
end
function P.LandingCraft(F, cf, R)
	local m = Instance.new("Model"); m.Name = "LCVP"; m.Parent = F
	local c = Color3.fromRGB(96, 104, 92)
	part(m, "Hull", Vector3.new(3.4, 1.8, 11), cf * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(6)), c, Enum.Material.Wood)
	part(m, "Ramp", Vector3.new(3.2, 0.25, 2.6), cf * CFrame.new(0, 0.3, -6.6) * CFrame.Angles(math.rad(14), 0, 0), shade(c, 0.15), Enum.Material.Metal)
	part(m, "Wheelhouse", Vector3.new(1.4, 1.2, 1.4), cf * CFrame.new(0, 2.2, 4), shade(c, 0.1), Enum.Material.Wood)
	blocker(m, Vector3.new(3.6, 2.2, 13), cf * CFrame.new(0, 1.1, -0.6))
end
function P.Chimney(F, cf, R, col)
	local h = R:NextNumber(12, 20)
	part(F, "Chimney", Vector3.new(2.4, h, 2.4), cf * CFrame.new(0, h / 2, 0), shade(col, R:NextNumber(0, 0.2)), Enum.Material.Brick, nil, true)
end
function P.RuinWall(F, cf, R, col)
	local m = Instance.new("Model"); m.Name = "RuinWall"; m.Parent = F
	local len = R:NextNumber(4, 8)
	local x = -len / 2
	while x < len / 2 do
		local w = R:NextNumber(0.8, 1.6)
		local h = R:NextNumber(1, 5)
		part(m, "Wall", Vector3.new(w, h, 0.8), cf * CFrame.new(x + w / 2, h / 2, 0), shade(col, R:NextNumber(0, 0.25)), Enum.Material.Brick, nil, true)
		x += w
	end
	for k = 1, 4 do part(m, "Brick", Vector3.new(0.9, 0.5, 0.6), cf * CFrame.new(R:NextNumber(-len / 2, len / 2), 0.25, R:NextNumber(0.8, 2)) * CFrame.Angles(0, R:NextNumber(0, 6), R:NextNumber(-0.4, 0.4)), shade(col, 0.2), Enum.Material.Brick) end
end
-- burnt-out vehicle from a real template (era-appropriate), turret left a little off the hull's line (at most
-- 30 deg); a casemate gun (StuG, ISU-152, SU-76M, the Lee's sponson) stays straight: it can't traverse
-- that far (owner 11 Dec 2026)
function P.Wreck(F, cf, R, templateName, smoke)
	local tpl = game.ServerStorage.TankTemplates:FindFirstChild(templateName) or game.ServerStorage.VehicleTemplates:FindFirstChild(templateName)
	if not tpl then return end
	local w = tpl:Clone(); w.Name = "Wreck_" .. templateName
	for _, x in w:GetDescendants() do if x:IsA("Folder") and x.Name == "Secondary" then for _, c in x:GetDescendants() do if c:IsA("BasePart") then c.Parent = w end end end end
	w.Parent = F
	w:PivotTo(cf * CFrame.Angles(math.rad(R:NextNumber(-3, 3)), 0, math.rad(R:NextNumber(-4, 4))))
	local tur = w:FindFirstChild("Turret")
	if tur and tur:FindFirstChild("TurretBase") and not tpl:GetAttribute("Casemate") then
		local tb = tur.TurretBase
		local piv = CFrame.new(tb.Position)
		local rot = piv * CFrame.Angles(0, R:NextNumber(-0.52, 0.52), 0) * piv:Inverse()
		for _, q in tur:GetDescendants() do if q:IsA("BasePart") then q.CFrame = rot * q.CFrame end end
	end
	for _, q in w:GetDescendants() do
		if q:IsA("BasePart") then
			q.Anchored = true; q.CanCollide = false; q.CanTouch = false
			-- (the rig's invisible joints and armour zones: nothing for a shell to hit on a wreck)
			if q.Name == "Root" or q.Name == "Track" or q.Name == "Mantlet" or q.Transparency >= 0.99 then q.Transparency = 1; q.CanQuery = false end
			-- burnt out: soot black with rust patches, whatever the paint was
			q.Color = Color3.fromRGB(30, 28, 26):Lerp(Color3.fromRGB(74, 50, 36), R:NextNumber() * 0.35)
			q.Material = Enum.Material.Metal
			if q:IsA("MeshPart") then q.TextureID = "" end
		elseif q:IsA("SurfaceAppearance") or q:IsA("Decal") or q:IsA("Texture") then q:Destroy() end
	end
	local hs = tpl:GetAttribute("HullSize") or Vector3.new(3.5, 3, 7)
	blocker(w, Vector3.new(hs.X, hs.Y * 0.8, hs.Z * 0.9), cf * CFrame.new(0, hs.Y * 0.4, 0))
	-- (the gun sticks out past the hull, swung round with the turret: it gets its own box, or a passing tank
	--  drives its hull through the barrel)
	for _, q in w:GetDescendants() do
		if q:IsA("BasePart") and q.Name == "Barrel" then blocker(w, q.Size + Vector3.new(0.4, 0.4, 0.4), q.CFrame).Name = "GunBlocker" end
	end
	if smoke and w.PrimaryPart then
		local s = Instance.new("Smoke"); s.Color = Color3.fromRGB(40, 38, 36); s.Size = 2.5; s.RiseVelocity = 5; s.Opacity = 0.25; s.Parent = w.PrimaryPart
	end
end

-- ---------- per-battle recipes ----------
local BOX_WRECKS = {
	Pacific = { "HaGo_Small", "ChiHa_Small" },
	Stalingrad = { "T34_Small", "PzIIIL_Small", "T60_Small" },
	Tunisia = { "PzIIIL_Small", "M3Stuart_Small" },
	Kursk = { "T34_Small", "PzIV_Small", "T34_Small", "StuG_Small" },
	Berlin = { "T34_Small", "PzIVG_Small", "StuGG_Small" },
	Okinawa = { "ChiHa_Small", "M4S_Small", "HaGo_Small" },
	JSaipan = { "ChiHa_Small", "ChiHaKai_Small", "M4A2_Small" },
	NewGuinea = { "HaGo_Small", "M3Stuart_Small", "HaGo_Small" },
	Vienna = { "T34_Small", "PzIVH_Small", "PantherG_Small" },
}
BOX_WRECKS.JLuzon = { "ChiHaKai_Small", "ChiHa_Small", "M4S_Small" }
BOX_WRECKS.JKyushu = { "ChiHe_Small", "ChiNu_Small", "M4A3E8_Small" }
BOX_WRECKS.JNagasaki = { "ChiNu_Small", "ChiHe_Small", "M26_Small" }
BOX_WRECKS.JHiroshima = { "ChiNu_Small", "ChiTo_Small", "M4A3E8_Small" }
BOX_WRECKS.JTokyo = { "ChiTo_Small", "ChiRi_Small", "M26_Small" }
BOX_WRECKS.JIwoJima = { "ChiHaKai_Small", "ChiHa_Small", "M4S_Small" }
BOX_WRECKS.JLeyte = { "HaGo_Small", "ChiHa_Small", "M4A1_Small" }
BOX_WRECKS.JPeleliu = { "HaGo_Small", "ChiHa_Small", "M4A2_Small" }
local RECIPES = {
	Pacific = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "HaGo_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "Type94Truck", false) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M2A4_Small", false) end)
		c:scatter(18, 2, function(cf, R) P.Palm(c.F, cf, R, R:NextNumber() < 0.45) end)
		c:scatter(14, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(150, 128, 92)) end)
		c:scatter(10, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(60, 110, 50)) end)
		c:scatter(5, 2, function(cf, R) P.Drums(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Crates(c.F, cf, R) end)
		c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(5, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Leningrad = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "T26_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "PzII_Small", false) end)
		c:scatter(10, 3, function(cf, R) P.Rubble(c.F, cf, R, Color3.fromRGB(150, 120, 104)) end)
		c:scatter(12, 3, function(cf, R) P.SnowDrift(c.F, cf, R) end)
		c:scatter(8, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(70, 64, 58)) end)
		c:scatter(5, 4, function(cf, R) P.Hedgehogs(c.F, cf, R) end)
		c:scatter(3, 2, function(cf, R) P.Lamp(c.F, cf, R) end)
		c:scatter(5, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(5, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Paris = function(c)
		c:scatter(10, 2, function(cf, R) P.Lamp(c.F, cf, R) end)
		c:scatter(5, 2, function(cf, R) P.MorrisColumn(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Cafe(c.F, cf, R) end)
		c:scatter(10, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(70, 110, 50)) end)
		c:scatter(4, 4, function(cf, R) P.Car(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Crates(c.F, cf, R) end)
		c:scatter(3, 3, function(cf, R) P.Rubble(c.F, cf, R, Color3.fromRGB(196, 184, 160)) end)
		c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(3, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(3, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Moscow = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "PzIIIE_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "T26_Small", false) end)
		c:scatter(16, 2, function(cf, R) P.Pine(c.F, cf, R, true) end)
		c:scatter(8, 2, function(cf, R) P.Birch(c.F, cf, R, WINTER[c.Id] == true) end)
		c:scatter(14, 3, function(cf, R) P.SnowDrift(c.F, cf, R) end)
		c:scatter(6, 4, function(cf, R) P.Hedgehogs(c.F, cf, R) end)
		c:scatter(4, 6, function(cf, R) P.Trench(c.F, cf, R) end)
		c:scatter(3, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(8, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Stalingrad = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "T34_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "PzIIIL_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "T60_Small", false) end)
		c:scatter(16, 3, function(cf, R) P.Rubble(c.F, cf, R, Color3.fromRGB(140, 110, 92)) end)
		c:scatter(8, 4, function(cf, R) P.RuinWall(c.F, cf, R, Color3.fromRGB(150, 118, 96)) end)
		c:scatter(14, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(52, 46, 40)) end)
		c:scatter(3, 2, function(cf, R) P.Chimney(c.F, cf, R, Color3.fromRGB(132, 74, 58)) end)
		c:scatter(6, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(6, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(4, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Tunisia = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M3Stuart_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "PzIV_Small", false) end)
		c:scatter(12, 3, function(cf, R) P.Rock(c.F, cf, R, Color3.fromRGB(170, 140, 100)) end)
		c:scatter(14, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(120, 120, 70)) end)
		c:scatter(6, 2, function(cf, R) P.Palm(c.F, cf, R, false) end)
		c:scatter(6, 2, function(cf, R) P.Drums(c.F, cf, R) end)
		c:scatter(5, 2, function(cf, R) P.Pole(c.F, cf, R) end)
		c:scatter(8, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(150, 122, 86)) end)
		c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(10, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Kursk = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "Tiger_Small", true) end)
		c:scatter(2, 4, function(cf, R) P.Wreck(c.F, cf, R, "T34_Small", false) end)
		c:scatter(8, 8, function(cf, R) P.Wheat(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Haystack(c.F, cf, R) end)
		c:scatter(6, 7, function(cf, R) P.Trench(c.F, cf, R) end)
		c:scatter(16, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(70, 60, 44)) end)
		c:scatter(5, 2, function(cf, R) P.Pole(c.F, cf, R) end)
		c:scatter(3, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(6, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(10, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	DDay = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4S_Small", true) end)
		c:scatter(14, 4, function(cf, R) P.Hedgehogs(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.BelgianGate(c.F, cf, R) end)
		c:scatter(8, 4, function(cf, R) P.Wire(c.F, cf, R) end)
		c:scatter(14, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(150, 130, 96)) end)
		c:scatter(2, 7, function(cf, R) P.LandingCraft(c.F, cf, R) end)
		c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(6, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Normandy = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4S_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "StuG_Small", false) end)
		c:scatter(10, 2, function(cf, R) P.Bush(c.F, cf, R) end)
		c:scatter(8, 2, function(cf, R) P.Pine(c.F, cf, R, false) end)
		c:scatter(5, 3, function(cf, R) P.Bales(c.F, cf, R) end)
		c:scatter(6, 5, function(cf, R) P.Fence(c.F, cf, R) end)
		c:scatter(10, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(80, 66, 46)) end)
		c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Bastogne = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "PzIV_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4S_Small", false) end)
		c:scatter(10, 3, function(cf, R) P.Rubble(c.F, cf, R, Color3.fromRGB(160, 140, 120)) end)
		c:scatter(14, 3, function(cf, R) P.SnowDrift(c.F, cf, R) end)
		c:scatter(8, 2, function(cf, R) P.Pine(c.F, cf, R, true) end)
		c:scatter(6, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(90, 84, 78)) end)
		c:scatter(3, 4, function(cf, R) P.Car(c.F, cf, R) end)
		c:scatter(5, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Bulge = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "StuG_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4S_Small", false) end)
		c:scatter(10, 2, function(cf, R) P.Pine(c.F, cf, R, true) end)
		c:scatter(16, 3, function(cf, R) P.SnowDrift(c.F, cf, R) end)
		c:scatter(6, 6, function(cf, R) P.Trench(c.F, cf, R) end)
		c:scatter(8, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(90, 84, 78)) end)
		c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(8, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Berlin = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "T34_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "TigerE_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "PzIVG_Small", false) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "ISU152_Small", false) end)
		c:scatter(18, 3, function(cf, R) P.Rubble(c.F, cf, R, Color3.fromRGB(150, 140, 128)) end)
		c:scatter(10, 4, function(cf, R) P.RuinWall(c.F, cf, R, Color3.fromRGB(160, 150, 136)) end)
		c:scatter(14, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(60, 56, 52)) end)
		c:scatter(4, 4, function(cf, R) P.Car(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Lamp(c.F, cf, R) end)
		c:scatter(5, 4, function(cf, R) P.Hedgehogs(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(6, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(5, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	JSaipan = function(c)
		-- the morning after the night attack: burnt-out Chi-Ha among the cane, a knocked-out Sherman and LVT
		c:scatter(2, 4, function(cf, R) P.Wreck(c.F, cf, R, "ChiHa_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "ChiHaKai_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4A2_Small", false) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "LVT_Small", false) end)
		c:scatter(12, 2, function(cf, R) P.Palm(c.F, cf, R, R:NextNumber() < 0.5) end)
		c:scatter(14, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(70, 112, 46)) end)
	end,
	Okinawa = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "ChiHa_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4S_Small", false) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "LVT_Small", false) end)
		c:scatter(14, 2, function(cf, R) P.Palm(c.F, cf, R, R:NextNumber() < 0.5) end)
		c:scatter(14, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(58, 108, 46)) end)
		c:scatter(18, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(88, 72, 52)) end)
		c:scatter(8, 3, function(cf, R) P.Rock(c.F, cf, R, Color3.fromRGB(150, 146, 132)) end)
		c:scatter(4, 2, function(cf, R) P.Drums(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Crates(c.F, cf, R) end)
		c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(5, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	NewGuinea = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "HaGo_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M3Stuart_Small", false) end)
		c:scatter(18, 2, function(cf, R) P.Palm(c.F, cf, R, R:NextNumber() < 0.6) end)
		c:scatter(22, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(48, 100, 40)) end)
		c:scatter(16, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(64, 54, 40)) end)
		c:scatter(4, 2, function(cf, R) P.Drums(c.F, cf, R) end)
		c:scatter(4, 2, function(cf, R) P.Crates(c.F, cf, R) end)
		c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
	Vienna = function(c)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "PantherG_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "T34_Small", true) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "TuranII_Small", false) end)
		c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "SU76M_Small", false) end)
		c:scatter(16, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(70, 60, 44)) end)
		c:scatter(6, 7, function(cf, R) P.Trench(c.F, cf, R) end)
		c:scatter(6, 3, function(cf, R) P.Haystack(c.F, cf, R) end)
		c:scatter(6, 5, function(cf, R) P.Fence(c.F, cf, R) end)
		c:scatter(5, 2, function(cf, R) P.Pole(c.F, cf, R) end)
		c:scatter(8, 2, function(cf, R) P.Bush(c.F, cf, R) end)
		c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
		c:scatter(6, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
		c:scatter(14, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
	end,
}
-- Manila: Japanese tanks dug in as pillboxes at the street corners, rubble everywhere, burnt cars and carts
RECIPES.JLuzon = function(c)
	c:scatter(2, 4, function(cf, R) P.Wreck(c.F, cf, R, "ChiHaKai_Small", true) end)
	c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4S_Small", false) end)
	c:scatter(12, 3, function(cf, R) P.Rubble(c.F, cf, R, Color3.fromRGB(170, 160, 140)) end)
	c:scatter(14, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(80, 72, 60)) end)
	c:scatter(3, 4, function(cf, R) P.Car(c.F, cf, R) end)
	c:scatter(5, 2, function(cf, R) P.Drums(c.F, cf, R) end)
	c:scatter(6, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
	c:scatter(6, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
	c:scatter(8, 2, function(cf, R) P.Palm(c.F, cf, R, R:NextNumber() < 0.4) end)
end
-- Kyushu: the first day inland - knocked-out Shermans and Chi-He in the paddies, shell holes, carts and straw
RECIPES.JKyushu = function(c)
	c:scatter(2, 4, function(cf, R) P.Wreck(c.F, cf, R, "ChiHe_Small", true) end)
	c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4A3E8_Small", false) end)
	c:scatter(16, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(84, 70, 52)) end)
	c:scatter(10, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(70, 96, 46)) end)
	c:scatter(4, 2, function(cf, R) P.Crates(c.F, cf, R) end)
	c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
	c:scatter(8, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
end
local function jcity(c, wrecks)
	for _, w in wrecks do c:scatter(w[2], 4, function(cf, R) P.Wreck(c.F, cf, R, w[1], w[3]) end) end
	c:scatter(10, 3, function(cf, R) P.Rubble(c.F, cf, R, Color3.fromRGB(110, 96, 80)) end)
	c:scatter(12, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(70, 62, 54)) end)
	c:scatter(4, 2, function(cf, R) P.Drums(c.F, cf, R) end)
	c:scatter(6, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
	c:scatter(6, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
	c:scatter(6, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
end
RECIPES.JNagasaki = function(c) jcity(c, { { "ChiNu_Small", 2, true }, { "M26_Small", 1, false } }) end
RECIPES.JHiroshima = function(c) jcity(c, { { "ChiNu_Small", 1, true }, { "ChiTo_Small", 1, true }, { "M4A3E8_Small", 1, false } }) end
RECIPES.JTokyo = function(c)
	jcity(c, { { "ChiTo_Small", 1, true }, { "ChiRi_Small", 1, true }, { "M26_Small", 1, false } })
	c:scatter(16, 3, function(cf, R) P.Rubble(c.F, cf, R, Color3.fromRGB(60, 54, 50)) end)      -- (the burnt districts: charred timber and ash)
end
-- Iwo Jima: dug-in Chi-Ha burnt out by flamethrower tanks, a Sherman blown up on a mine, shell holes and
-- boulders, ammunition and water cans the Marines left
RECIPES.JIwoJima = function(c)
	c:scatter(2, 4, function(cf, R) P.Wreck(c.F, cf, R, "ChiHaKai_Small", true) end)
	c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4S_Small", false) end)
	c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "LVT_Small", false) end)
	c:scatter(28, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(44, 42, 40)) end)
	c:scatter(14, 3, function(cf, R) P.Rock(c.F, cf, R, Color3.fromRGB(60, 56, 54)) end)
	c:scatter(8, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(86, 86, 58)) end)
	c:scatter(5, 2, function(cf, R) P.Drums(c.F, cf, R) end)
	c:scatter(5, 2, function(cf, R) P.Crates(c.F, cf, R) end)
	c:scatter(6, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
	c:scatter(8, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
end
-- Leyte: Japanese light tanks knocked out on the Dagami road, a Sherman bogged in a paddy, abandoned carts
RECIPES.JLeyte = function(c)
	c:scatter(2, 4, function(cf, R) P.Wreck(c.F, cf, R, "HaGo_Small", true) end)
	c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "ChiHa_Small", true) end)
	c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4A1_Small", false) end)
	c:scatter(16, 2, function(cf, R) P.Palm(c.F, cf, R, R:NextNumber() < 0.25) end)
	c:scatter(24, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(52, 100, 40)) end)
	c:scatter(12, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(70, 58, 42)) end)
	c:scatter(4, 2, function(cf, R) P.Drums(c.F, cf, R) end)
	c:scatter(4, 2, function(cf, R) P.Crates(c.F, cf, R) end)
	c:scatter(4, 3, function(cf, R) P.Sandbags(c.F, cf, R) end)
	c:scatter(8, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
end
-- Peleliu, the evening of D-Day: the Japanese tank attack broken on the airfield - burnt-out Ha-Go all over
-- the coral, the Shermans that stopped them, an amtrac, shell holes, scrub and stumps, Marine supplies
RECIPES.JPeleliu = function(c)
	c:scatter(3, 4, function(cf, R) P.Wreck(c.F, cf, R, "HaGo_Small", true) end)
	c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "M4A2_Small", false) end)
	c:scatter(1, 4, function(cf, R) P.Wreck(c.F, cf, R, "LVT_Small", false) end)
	c:scatter(16, 2, function(cf, R) P.Palm(c.F, cf, R, R:NextNumber() < 0.75) end)
	c:scatter(10, 2, function(cf, R) P.Bush(c.F, cf, R, Color3.fromRGB(104, 112, 66)) end)
	c:scatter(24, 3, function(cf, R) P.Crater(c.F, cf, R, Color3.fromRGB(150, 144, 126)) end)
	c:scatter(10, 3, function(cf, R) P.Rock(c.F, cf, R, Color3.fromRGB(176, 172, 158)) end)
	c:scatter(5, 2, function(cf, R) P.Drums(c.F, cf, R) end)
	c:scatter(4, 2, function(cf, R) P.Crates(c.F, cf, R) end)
	c:scatter(6, 2, function(cf, R) P.Scorch(c.F, cf, R) end)
	c:scatter(6, 3, function(cf, R) P.Tracks(c.F, cf, R) end)
end

-- Rendering/physics clean-up for a whole area: nothing listens for touches, tiny/flat/hidden parts
-- don't need to cast shadows, decorative glass panes don't need the costly Glass material,
-- non-colliding meshes get the cheapest collision shape, and lights don't cast shadows.
local NO_SHADOW_FOLDERS = { Ground = true, Zones = true, Boundary = true, TankNoGo = true, TankWalls = true, FirePoints = true }
function D.Optimize(A)
	local n = 0
	for _, p in A:GetDescendants() do
		if p:IsA("BasePart") then
			n += 1
			p.CanTouch = false
			if p.CastShadow then
				local s = p.Size
				local top = p; while top.Parent ~= A and top.Parent do top = top.Parent end
				if math.max(s.X, s.Y, s.Z) < 3 or p.Transparency > 0.9 or NO_SHADOW_FOLDERS[top.Name]
					or p.Name == "TrackMark" or p.Name == "Scorch" or p.Name == "Crater" then
					p.CastShadow = false
				end
			end
			if p.Name == "Pane" and p.Material == Enum.Material.Glass then
				p.Material = Enum.Material.SmoothPlastic; p.Reflectance = 0
			end
			-- (not a wreck's meshes: a shell has to meet its real shape, not its box - owner 11 Dec 2026)
			if p:IsA("MeshPart") and not p.CanCollide and p.CollisionFidelity ~= Enum.CollisionFidelity.Box
				and not inWreck(p) then
				pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.Box end)
			end
			if (p.Name == "TrackMark" or p.Name == "Scorch" or p.Name == "Debris") then p.CanQuery = false end
		elseif p:IsA("Light") then
			p.Shadows = false
		end
	end
	return n
end
function D.Dress(id)
	local A = workspace.Areas:FindFirstChild(id)
	local def = Defs.Get(id)
	if not A or not def or not RECIPES[id] then return 0 end
	local old = A:FindFirstChild("Dressing"); if old then old:Destroy() end
	local F = Instance.new("Folder"); F.Name = "Dressing"; F.Parent = A
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { A }
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = { A.Buildings, A:FindFirstChild("Barricades"), A:FindFirstChild("Props"), F, A:FindFirstChild("ExitGate"), A:FindFirstChild("Nature"), A:FindFirstChild("BaseCamp"), A:FindFirstChild("SupplyDepot") }
	local flags = {}
	local ok, map = pcall(function() return require(game.ReplicatedStorage.Squads.Maps[id]:Clone()) end)
	if ok then for _, z in map.Zones do if not z.home then table.insert(flags, Vector3.new(z.x, 0, z.z)) end end end
	local xb = A:GetAttribute("FieldXN") and (A:GetAttribute("FieldXN") - 4) or 96
	local zb = A:GetAttribute("FieldZN") and (A:GetAttribute("FieldZN") + 6) or -104
	local mul = math.clamp((xb * 2 * (100 - zb)) / (192 * 204), 1, 2.4)
	local c = setmetatable({ Id = id, A = A, F = F, O = def.Origin, Rp = rp, Op = op, Flags = flags, Used = {}, Rng = Random.new(#id * 1013 + 7), Count = 0, XB = xb, ZB = zb, Mul = mul }, Ctx)
	-- the map's old box-shaped barricade wrecks: keep their collision, hide the boxes, show a real burnt-out tank instead
	local swaps = BOX_WRECKS[id] or { "PzIV_Small" }
	local bar = A:FindFirstChild("Barricades")
	if bar then
		local k = 0
		for _, w in bar:GetChildren() do
			if w:IsA("Model") and w.Name == "Wreck" then
				k += 1
				for _, q in w:GetDescendants() do if q:IsA("BasePart") then q.Transparency = 1; q.CastShadow = false; q:SetAttribute("Collider", true) end end
				local pv = w:GetPivot()
				local _, yaw = pv:ToEulerAnglesYXZ()
				P.Wreck(F, CFrame.new(pv.X, Y0, pv.Z) * CFrame.Angles(0, yaw, 0), c.Rng, swaps[(k - 1) % #swaps + 1], k == 1)
			end
		end
	end
	RECIPES[id](c)
	P.FinishBirches(F)
	P.FinishTrunks(F)
	D.Optimize(A)
	return c.Count
end
D.P = P
return D

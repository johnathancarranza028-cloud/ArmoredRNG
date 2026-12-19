--[[
	SaipanVeg - JSaipan's June 1944 vegetation (Builder, 11 Dec 2026). Spec: vault note
	"07 Maps and World/Saipan Vegetation 2026-12-11" (Historian), owner's call of 11 Dec.
	Builders for the Saipan tree mix and ground cover, used by hand on the map; kept so a rebuild can put it back.
	  V.Palm(base, h, rng[, lean])   coconut palm: TreeLibrary.Palm.Palm1, tall and leaning
	  V.FallenPalm(base, h, rng)     a palm crown blown off by shellfire, lying by its stump
	  V.Flame(base, h, rng)          flame tree (Delonix regia) in June bloom: CutsceneProps Oak4/Oak6 spread wide
	                                 and flat, plus a scarlet "Bloom" copy of the leaf mesh (see V.BLOOM)
	  V.Fruit(base, h, rng)          village fruit tree: oak mesh, dark glossy green
	  V.Forest(base, h, rng)         native limestone forest: oak mesh, darker
	  V.Ironwood(base, h, rng)       ironwood (Casuarina): the slim CutsceneProps Pine1/Pine7, grey-green
	  V.Banana(base, h, rng)         papaya / banana plant by a house
	  V.CaneField(cf, sx, sz, state, rng)  a sugar-cane field on its soil patch (cf = patch top centre, rows along
	                                 its Z): "Standing" (4-5.5 studs, green tops over dry straw-coloured leaves at the
	                                 base), "Cut" (stubble and knee-high regrowth) or "Burnt" (charred stalks)
	  V.Reeds(base, h, rng)          a clump of marsh reeds (Lake Susupe)
	  V.Garden(cf, sx, sz, rng)      a house garden: dug soil with low rows of sweet potato and taro
	Every tree is a Model "Tree" = the invisible "Trunk" (CanQuery: shells, sight lines and TreeFell use it; NOT
	CanCollide: trees never block, a tank knocks them flat) + a Model "Mesh" whose parts neither collide nor take
	raycasts, as TreeMesh builds them. V.Trunk(m, base, h, r) adds that trunk to a new tree model.
	Flame-tree tint: a leaf MeshPart's SurfaceAppearance.Color only multiplies (clamped to 1), so a dark green
	leaf texture can only go dark maroon. The bloom is a Part + SpecialMesh (FileMesh) with the same MeshId and the
	leaf's ColorMap as TextureId: SpecialMesh.VertexColor multiplies too but may go above 1, which lifts the red
	channel to a bright scarlet-orange. The part needs Transparency 0.02: with 0 the texture's alpha cut-out is
	ignored and every leaf card draws as a solid sheet.
]]
local V = {}
local CP = game.ReplicatedStorage.Squads.CutsceneProps
local TL = game.ServerStorage.TreeLibrary

V.BLOOM = Vector3.new(4.4, 0.72, 0.26)        -- scarlet-orange (Delonix regia in flower)
V.FRUIT_TINT = Color3.new(0.72, 0.86, 0.68)    -- dark glossy green (breadfruit, mango)
V.FOREST_TINT = Color3.new(0.6, 0.72, 0.56)   -- dark native forest
V.IRON_TINT = Vector3.new(1.18, 1.12, 1.08)   -- ironwood: the pine texture lifted toward grey-green

local function finish(m, h)
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false
			q.CastShadow = h > 9
		end
	end
end

-- the invisible trunk every map tree stands on (see the header)
function V.Trunk(m, base, h, r)
	local tr = Instance.new("Part"); tr.Name = "Trunk"; tr.Anchored = true
	tr.Size = Vector3.new(r * 2, h, r * 2); tr.CFrame = CFrame.new(base + Vector3.new(0, h / 2, 0))
	tr.Transparency = 1; tr.CastShadow = false; tr.CanCollide = false; tr.CanQuery = true; tr.CanTouch = false
	tr.Parent = m
	return tr
end

local function leafOf(m)
	local best, bv = nil, 0
	for _, q in m:GetDescendants() do
		if q:IsA("MeshPart") then
			local sa = q:FindFirstChildOfClass("SurfaceAppearance")
			local v = q.Size.X * q.Size.Y * q.Size.Z
			if sa and sa.AlphaMode == Enum.AlphaMode.Transparency and v > bv then best, bv = q, v end
		end
	end
	return best
end
V.LeafOf = leafOf

-- stretch a model about its pivot: kh across, kv up (these trees' parts only turn about Y, so it is exact)
local function stretch(m, kh, kv)
	local pv = m:GetPivot()
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			local rel = pv:ToObjectSpace(q.CFrame)
			local function f(axis)
				local a = rel:VectorToWorldSpace(axis)
				return math.sqrt((a.X * kh) ^ 2 + (a.Y * kv) ^ 2 + (a.Z * kh) ^ 2)
			end
			q.Size = Vector3.new(q.Size.X * f(Vector3.xAxis), q.Size.Y * f(Vector3.yAxis), q.Size.Z * f(Vector3.zAxis))
			local p = rel.Position
			q.CFrame = pv * CFrame.new(p.X * kh, p.Y * kv, p.Z * kh) * rel.Rotation
		end
	end
end

-- a copy of a leaf MeshPart drawn as a SpecialMesh, so VertexColor can tint it above 1
local function tinted(leaf, vc, cf, k)
	local p = Instance.new("Part")
	p.Size = Vector3.one
	p.Transparency = 0.02
	p.CFrame = cf
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.FileMesh
	sm.MeshId = leaf.MeshId
	sm.TextureId = leaf:FindFirstChildOfClass("SurfaceAppearance").ColorMap
	sm.Scale = leaf.Size / leaf.MeshSize * (k or 1)
	sm.VertexColor = vc
	sm.Parent = p
	return p
end

local function place(t, base, rng, sink)
	t:PivotTo(CFrame.new(base - Vector3.new(0, sink or 0.25, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
end

local function wrap(t, h, style)
	local _, sz = t:GetBoundingBox()
	t.Name = "Mesh"
	t:SetAttribute("H", h); t:SetAttribute("W", math.max(sz.X, sz.Z)); t:SetAttribute("Style", style)
	finish(t, h)
	return t
end

function V.Palm(base, h, rng, lean)
	local src = TL.Palm.Palm1
	local t = src:Clone()
	t:ScaleTo(h / (src:GetAttribute("H") or 45.74))
	lean = lean or math.rad(rng:NextNumber(2, 11))
	local dir, yaw = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, math.pi * 2)
	t:PivotTo(CFrame.new(base - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, dir, 0) * CFrame.Angles(lean, 0, 0) * CFrame.Angles(0, yaw, 0))
	return wrap(t, h, "Palm")
end

-- the crown and upper trunk of a palm snapped by a shell, lying beside its stump (top end propped on the fronds)
function V.FallenPalm(base, h, rng, dirAngle)
	local src = TL.Palm.Palm1
	local t = src:Clone()
	t:ScaleTo(h / (src:GetAttribute("H") or 45.74))
	local dir = dirAngle or rng:NextNumber(0, math.pi * 2)
	t:PivotTo(CFrame.new(base + Vector3.new(0, 0.55, 0)) * CFrame.Angles(0, dir, 0) * CFrame.Angles(math.rad(-84), 0, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
	return wrap(t, h, "PalmFallen")
end

function V.Flame(base, h, rng)
	-- (Oak6 and Oak1: crowns that start a third of the way up, over a clear trunk; Oak4's skirt reaches the ground)
	local src = rng:NextNumber() < 0.7 and CP.Oak6 or CP.Oak1
	local t = src:Clone()
	local kh, kv = 1.06, 0.9
	t:ScaleTo(h / (src:GetAttribute("H") * kv))
	place(t, base, rng, 0.2)
	stretch(t, kh, kv)
	local leaf = leafOf(t)
	-- the bloom: the same crown turned a quarter round, a touch smaller and higher, so scarlet and green mix
	local pv = t:GetPivot()
	local rel = pv:ToObjectSpace(leaf.CFrame)
	local k = rng:NextNumber(0.98, 1.04)
	local a = math.rad(rng:NextNumber(70, 110)) * (rng:NextNumber() < 0.5 and -1 or 1)
	local cf = pv * CFrame.Angles(0, a, 0) * CFrame.new(rel.Position.X * k, rel.Position.Y * k + h * 0.03, rel.Position.Z * k) * rel.Rotation
	local b = tinted(leaf, V.BLOOM, cf, k)
	b.Name = "Bloom"; b.Parent = t
	-- an umbrella on a clear trunk: lift the crown a tenth of the height and draw the trunk and limbs up after it
	for _, q in t:GetDescendants() do
		if q:IsA("BasePart") then
			if q == leaf or q == b then q.CFrame += Vector3.new(0, h * 0.1, 0)
			else
				local r = pv:ToObjectSpace(q.CFrame)
				q.Size = Vector3.new(q.Size.X, q.Size.Y * 1.14, q.Size.Z)
				q.CFrame = pv * CFrame.new(r.Position.X, r.Position.Y * 1.14, r.Position.Z) * r.Rotation
			end
		end
	end
	-- the leaves themselves a fresher, lighter green than an oak's
	leaf:FindFirstChildOfClass("SurfaceAppearance").Color = Color3.new(0.9, 1, 0.82)
	return wrap(t, h, "Flame")
end

local FRUIT = { CP.Oak5, CP.Oak2, CP.Oak1 }
function V.Fruit(base, h, rng)
	local src = FRUIT[rng:NextInteger(1, #FRUIT)]
	local t = src:Clone()
	t:ScaleTo(h / src:GetAttribute("H"))
	place(t, base, rng)
	-- breadfruit and mango: round, dense, dark
	stretch(t, 1.12, 1)
	for _, q in t:GetDescendants() do
		if q:IsA("SurfaceAppearance") and q.AlphaMode == Enum.AlphaMode.Transparency then q.Color = V.FRUIT_TINT end
	end
	return wrap(t, h, "Fruit")
end

-- (not TreeLibrary.Leaf: its leaf textures read near-black from above and against the light)
local FOREST = { CP.Oak2, CP.Oak3, CP.Oak5 }
function V.Forest(base, h, rng)
	local src = FOREST[rng:NextInteger(1, #FOREST)]
	local t = src:Clone()
	t:ScaleTo(h / src:GetAttribute("H"))
	place(t, base, rng)
	for _, q in t:GetDescendants() do
		-- (TreeLibrary's leaf textures are already dark: only the CutsceneProps oaks are darkened)
		if q:IsA("SurfaceAppearance") and q.AlphaMode == Enum.AlphaMode.Transparency and src.Parent == CP then q.Color = V.FOREST_TINT end
	end
	return wrap(t, h, "Forest")
end

local IRON = { CP.Pine1, CP.Pine7 }
function V.Ironwood(base, h, rng)
	local src = IRON[rng:NextInteger(1, #IRON)]
	local t = src:Clone()
	local _, sz = src:GetBoundingBox()
	t:ScaleTo(h / sz.Y)
	place(t, base, rng)
	-- the needles: a lighter, greyer green (SpecialMesh copy, same trick as the bloom)
	for _, q in t:GetDescendants() do
		if q:IsA("MeshPart") then
			local sa = q:FindFirstChildOfClass("SurfaceAppearance")
			if sa and sa.AlphaMode == Enum.AlphaMode.Transparency then
				local p = tinted(q, V.IRON_TINT, q.CFrame, 1)
				p.Name = q.Name; p.Parent = t
				q:Destroy()
			end
		end
	end
	return wrap(t, h, "Ironwood")
end

-- papaya / banana: CutsceneProps.Plant2 scaled up
function V.Banana(base, h, rng)
	local src = CP.Plant2
	local t = src:Clone()
	t:ScaleTo(h / src:GetAttribute("H"))
	place(t, base, rng, 0.1)
	for _, q in t:GetDescendants() do
		if q:IsA("BasePart") then q.Color = Color3.fromRGB(rng:NextInteger(92, 110), rng:NextInteger(132, 150), rng:NextInteger(58, 70)) end
	end
	t.Name = "Banana"
	finish(t, h)
	t:SetAttribute("H", h)
	return t
end

-- ---------- sugar cane ----------
local GRASS = CP.Grass2:FindFirstChildWhichIsA("MeshPart")   -- tall blades: the cane's leaves
local function bit(m, sz, cf, col, mat)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = sz; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.Grass
	p.Parent = m
	return p
end
-- (the blades' colour is in the mesh's texture, so Color does nothing: drawn as a SpecialMesh whose VertexColor
--  tints the texture - below 1 darkens it, above 1 lifts it toward yellow-green or straw)
local function blades(m, sz, cf, vc, shadow)
	local p = Instance.new("Part")
	p.Name = "Blades"
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = shadow or false
	p.Size = Vector3.new(math.min(sz.X, 2), math.min(sz.Y, 2), math.min(sz.Z, 2)); p.CFrame = cf; p.Transparency = 0.02
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.FileMesh; sm.MeshId = GRASS.MeshId; sm.TextureId = GRASS.TextureID
	sm.Scale = sz / GRASS.MeshSize; sm.VertexColor = vc
	sm.Parent = p
	p.Parent = m
	return p
end
local function vc(r, g, b, rng, j) j = j or 0.06 return Vector3.new(r + rng:NextNumber(-j, j), g + rng:NextNumber(-j, j), b + rng:NextNumber(-j, j)) end
V.SOIL = { Standing = Color3.fromRGB(140, 96, 64), Cut = Color3.fromRGB(146, 102, 70), Burnt = Color3.fromRGB(38, 33, 29) }
-- (the field is decoration: no collision, no raycasts - it hides nothing from the game's sight and shot checks)
function V.CaneField(cf, sx, sz, state, rng)
	local m = Instance.new("Model")
	m.Name = "CaneField"
	m:SetAttribute("State", state)
	local rows = math.max(2, math.floor((sx - 1) / 2))
	local pitch = (sx - 1) / rows
	for r = 0, rows - 1 do
		local x = -sx / 2 + 0.5 + pitch * (r + 0.5)
		local len = sz - 1.4 - rng:NextNumber(0, 0.8)
		local zc = rng:NextNumber(-0.3, 0.3)
		local seg = math.max(1, math.floor(len / 6 + 0.5))
		local sl = len / seg
		if state == "Standing" then
			local H = rng:NextNumber(4.3, 5.3)
			-- the dry, straw-coloured trash leaves round the foot of the stalks
			blades(m, Vector3.new(pitch * 1.05, 1.5, len), cf * CFrame.new(x, 0.72, zc), vc(2.0, 1.42, 0.86, rng, 0.07))
			for k = 0, seg - 1 do
				local h = H - 0.95 + rng:NextNumber(-0.15, 0.15)
				local z = zc - len / 2 + sl * (k + 0.5)
				blades(m, Vector3.new(pitch, h, sl), cf * CFrame.new(x, 0.95 + h / 2, z),
					vc(1.3, 1.28, 0.8, rng), k % 2 == 0)
			end
		elseif state == "Cut" then
			-- stubble, the cut trash raked along the row, and knee-high ratoon regrowth here and there
			bit(m, Vector3.new(1.1, 0.35, len), cf * CFrame.new(x, 0.175, zc), Color3.fromRGB(rng:NextInteger(170, 186), rng:NextInteger(152, 164), rng:NextInteger(100, 112)))
			for k = 0, seg - 1 do
				if rng:NextNumber() < 0.7 then
					local h = rng:NextNumber(0.6, 1.5)
					local z = zc - len / 2 + sl * (k + 0.5)
					blades(m, Vector3.new(1.4, h, sl * rng:NextNumber(0.6, 0.95)), cf * CFrame.new(x, 0.35 + h / 2, z), vc(1.45, 1.35, 0.8, rng))
				end
			end
		else -- Burnt
			bit(m, Vector3.new(1.3, 0.3, len), cf * CFrame.new(x, 0.15, zc), Color3.fromRGB(rng:NextInteger(58, 70), rng:NextInteger(55, 64), rng:NextInteger(52, 60)), Enum.Material.Ground)
			for k = 0, seg - 1 do
				local h = rng:NextNumber(1.8, 3.4)
				local z = zc - len / 2 + sl * (k + 0.5)
				local c = rng:NextNumber(0.22, 0.34)
				blades(m, Vector3.new(1.6, h, sl + 0.1), cf * CFrame.new(x, 0.3 + h / 2, z) * CFrame.Angles(rng:NextNumber(-0.05, 0.05), 0, rng:NextNumber(-0.05, 0.05)), Vector3.new(c, c * 0.92, c * 0.86))
			end
		end
	end
	return m
end

-- a village garden: hoed soil, low leafy rows (sweet potato vines, taro), one row gone to weeds
function V.Garden(cf, sx, sz, rng)
	local m = Instance.new("Model")
	m.Name = "Garden"
	bit(m, Vector3.new(sx, 0.14, sz), cf * CFrame.new(0, -0.07 + 0.07, 0), Color3.fromRGB(rng:NextInteger(118, 132), rng:NextInteger(86, 96), rng:NextInteger(60, 68)), Enum.Material.Ground)
	local rows = math.max(2, math.floor(sx / 1.5))
	local pitch = sx / rows
	for r = 0, rows - 1 do
		local x = -sx / 2 + pitch * (r + 0.5)
		local h = rng:NextNumber(0.5, 0.95)
		local weeds = rng:NextNumber() < 0.15
		blades(m, Vector3.new(pitch * 0.8, h, sz - 0.6), cf * CFrame.new(x, 0.14 + h / 2, 0),
			weeds and vc(1.35, 1.3, 0.85, rng) or vc(0.95, 1.15, 0.7, rng))
	end
	return m
end

-- marsh reeds: a clump of tall thin blades, olive and khaki
function V.Reeds(base, h, rng)
	local m = Instance.new("Model")
	m.Name = "Reeds"
	local w = rng:NextNumber(1.6, 2.6)
	blades(m, Vector3.new(w, h, w * rng:NextNumber(0.8, 1.2)), CFrame.new(base + Vector3.new(0, h / 2 - 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
		vc(1.2, 1.12, 0.78, rng))
	return m
end

return V

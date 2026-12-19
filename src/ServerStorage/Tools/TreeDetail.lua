--[[
	TreeDetail — replaces the old block trees with more detailed ones that fit each front, on exactly the
	same spot and at the same height. Nothing collides: the trunk takes raycasts (shells, sight lines, TreeFell)
	but tanks and men pass it, and a tank that drives into a tree knocks it flat (SessionKit.TreeFell).
	  PINE      snowy spruce / fir: tapered trunk, 4 alternating pyramid tiers, snow on the tiers (winter maps)
	  LEAF      broad-leaf: trunk, forked limbs, 6–8 clustered leaf balls in mixed greens (summer maps)
	  PALM      curved, segmented trunk, drooping two-part fronds, coconuts (Pacific) / dates (Tunisia)
	  BARE      dead, shell-shattered tree with forked limbs and twigs (Leningrad)
	T.Run(areaName) -> count   (idempotent: rebuilt trees carry the "Detailed" attribute)
]]
local T = {}

local STYLE = {
	Bastogne = "Pine", Bulge = "Pine", Moscow = "Pine",
	Normandy = "Leaf", Kursk = "Leaf", Vienna = "Leaf", Paris = "Leaf", DDay = "Leaf", Stalingrad = "Leaf",
	Pacific = "Palm", Tunisia = "Palm", Okinawa = "Palm", NewGuinea = "Palm", JSaipan = "Palm",
	Leningrad = "Bare", Berlin = "Bare",
}
STYLE.JLuzon = "Palm"; STYLE.JKyushu = "Pine"; STYLE.JNagasaki = "Leaf"; STYLE.JHiroshima = "Leaf"; STYLE.JTokyo = "Bare"
STYLE.JIwoJima = "Bare"
STYLE.JLeyte = "Palm"
STYLE.JPeleliu = "Palm"
local SNOW = { Bastogne = true, Bulge = true, Moscow = true, Leningrad = true }

local rng = Random.new(1944)
local function part(m, name, size, cf, color, mat, shape, collide, cls)
	local p = Instance.new(cls or "Part")
	p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = color
	p.Material = mat; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape and p:IsA("Part") then p.Shape = shape end
	p.CanCollide = collide == true; p.CanTouch = false
	p.Parent = m
	return p
end
local function jitter(c, a)
	local h, s, v = c:ToHSV()
	return Color3.fromHSV((h + rng:NextNumber(-0.02, 0.02)) % 1, math.clamp(s * rng:NextNumber(1 - a, 1 + a), 0, 1), math.clamp(v * rng:NextNumber(1 - a, 1 + a), 0, 1))
end
-- a cylinder between two points (Roblox cylinders run along X)
local function limb(m, name, a, b, r, color, collide)
	local d = b - a
	return part(m, name, Vector3.new(d.Magnitude, r * 2, r * 2), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), color, Enum.Material.Wood, Enum.PartType.Cylinder, collide)
end

local BARK = Color3.fromRGB(78, 58, 42)

local function pine(m, base, h, snow)
	local bark = jitter(Color3.fromRGB(74, 54, 40), 0.1)
	limb(m, "Trunk", base, base + Vector3.new(0, h * 0.55, 0), math.max(0.35, h * 0.035), bark, true)
	local needle = jitter(snow and Color3.fromRGB(40, 66, 50) or Color3.fromRGB(38, 74, 46), 0.12)
	local tiers = 5
	for k = 1, tiers do
		local f = (k - 1) / (tiers - 1)
		-- smooth cone tiers (classic cone mesh), widest at the bottom, each overlapping the one below
		local w = h * (0.56 - f * 0.4) * rng:NextNumber(0.94, 1.06)
		local th = h * (0.28 - f * 0.08)
		local y = h * (0.2 + f * 0.6)
		local cf = CFrame.new(base + Vector3.new(rng:NextNumber(-0.1, 0.1), y + th / 2, rng:NextNumber(-0.1, 0.1))) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		local col = needle:Lerp(Color3.fromRGB(56, 92, 60), f * 0.35)
		local c = part(m, "Needles", Vector3.new(w, th, w), cf, col, Enum.Material.Grass, nil, false)
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.FileMesh; sm.MeshId = "rbxassetid://1033714"
		sm.Scale = Vector3.new(w * 0.9, th * 1.077, w * 0.9); sm.Parent = c
		if snow then
			-- a thinner, paler cone just above = snow lying on the branches
			local s = part(m, "Snow", Vector3.new(w * 0.86, th * 0.6, w * 0.86), cf * CFrame.new(0, th * 0.24, 0), Color3.fromRGB(232, 238, 246), Enum.Material.Snow, nil, false)
			local sm2 = Instance.new("SpecialMesh"); sm2.MeshType = Enum.MeshType.FileMesh; sm2.MeshId = "rbxassetid://1033714"
			sm2.Scale = Vector3.new(w * 0.86 * 0.9, th * 0.6 * 1.077, w * 0.86 * 0.9); sm2.Parent = s
		end
	end
end

local LEAFMAT = Enum.Material.Grass
local function leaf(m, base, h)
	local bark = jitter(BARK, 0.12)
	local r = math.max(0.35, h * 0.045)
	local lean = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * h * 0.04
	local fork = base + Vector3.new(0, h * 0.45, 0) + lean
	limb(m, "Trunk", base, fork, r, bark, true)
	part(m, "Roots", Vector3.new(r * 3.2, r * 1.2, r * 3.2), CFrame.new(base + Vector3.new(0, r * 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), bark, Enum.Material.Wood, nil, false)
	local greens = { Color3.fromRGB(58, 92, 44), Color3.fromRGB(74, 108, 50), Color3.fromRGB(46, 78, 40), Color3.fromRGB(88, 116, 56) }
	local n = rng:NextInteger(3, 4)
	local tips = {}
	for k = 1, n do
		local a = math.rad(k * 360 / n + rng:NextNumber(-25, 25))
		local tip = fork + Vector3.new(math.cos(a) * h * 0.2, h * rng:NextNumber(0.2, 0.32), math.sin(a) * h * 0.2)
		limb(m, "Branch", fork, tip, r * 0.55, bark)
		table.insert(tips, tip)
	end
	-- the canopy: one big centre mass and a ball over each limb
	local top = fork + Vector3.new(0, h * 0.32, 0)
	part(m, "Crown", Vector3.new(h * 0.5, h * 0.4, h * 0.5), CFrame.new(top), jitter(greens[1], 0.1), LEAFMAT, Enum.PartType.Ball, false)
	for k, tip in tips do
		local s = h * rng:NextNumber(0.3, 0.4)
		part(m, "Crown", Vector3.new(s, s * 0.8, s), CFrame.new(tip + Vector3.new(0, s * 0.15, 0)), jitter(greens[(k % #greens) + 1], 0.12), LEAFMAT, Enum.PartType.Ball, false)
	end
	part(m, "Crown", Vector3.new(h * 0.3, h * 0.26, h * 0.3), CFrame.new(top + Vector3.new(rng:NextNumber(-1, 1), h * 0.18, rng:NextNumber(-1, 1))), jitter(greens[4], 0.1), LEAFMAT, Enum.PartType.Ball, false)
end

local function palm(m, base, h, fruit)
	local bark = jitter(Color3.fromRGB(128, 104, 74), 0.1)
	local bend = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit * h * 0.18
	local prev = base
	local segs = 4
	for k = 1, segs do
		local f = k / segs
		local p = base + Vector3.new(0, h * 0.9 * f, 0) + bend * (f * f)
		limb(m, k == 1 and "Trunk" or "TrunkSeg", prev, p, math.max(0.28, h * 0.035) * (1.15 - f * 0.3), bark:Lerp(Color3.fromRGB(90, 72, 52), (k % 2) * 0.35), k == 1)
		prev = p
	end
	local crown = prev
	part(m, "Heart", Vector3.new(h * 0.07, h * 0.06, h * 0.07), CFrame.new(crown), Color3.fromRGB(96, 110, 52), Enum.Material.Grass, Enum.PartType.Ball, false)
	local frond = jitter(Color3.fromRGB(62, 118, 46), 0.1)
	local n = 8
	local L = h * 0.42
	for k = 1, n do
		local a = math.rad(k * 360 / n + rng:NextNumber(-12, 12))
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		-- inner half rises a little, outer half droops
		local mid = crown + dir * L * 0.5 + Vector3.new(0, L * 0.12, 0)
		local tip = crown + dir * L + Vector3.new(0, -L * rng:NextNumber(0.25, 0.45), 0)
		for s, seg in { { crown, mid }, { mid, tip } } do
			local d = seg[2] - seg[1]
			local cf = CFrame.lookAt((seg[1] + seg[2]) / 2, seg[2])
			local col = frond:Lerp(Color3.fromRGB(120, 128, 64), (s - 1) * 0.3)
			if s == 1 then
				part(m, "Frond", Vector3.new(L * 0.2, 0.08, d.Magnitude), cf, col, Enum.Material.Grass, nil, false)
			else
				-- the outer half tapers to a point: two thin wedges back to back
				for sd = -1, 1, 2 do
					part(m, "Frond", Vector3.new(0.08, L * 0.1, d.Magnitude), cf * CFrame.new(sd * L * 0.05, 0, 0) * CFrame.Angles(0, 0, math.rad(90 * sd)), col, Enum.Material.Grass, nil, false, "WedgePart")
				end
			end
		end
		-- the midrib
		limb(m, "Rib", crown, mid, 0.05, Color3.fromRGB(110, 100, 60))
	end
	if fruit then
		for k = 1, 3 do
			local a = math.rad(k * 120)
			part(m, "Fruit", Vector3.one * h * (fruit == "Coco" and 0.05 or 0.035), CFrame.new(crown + Vector3.new(math.cos(a), -0.6, math.sin(a)) * h * 0.04 - Vector3.new(0, h * 0.02, 0)), fruit == "Coco" and Color3.fromRGB(88, 70, 40) or Color3.fromRGB(150, 90, 40), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
		end
	end
end

local function bare(m, base, h)
	local bark = jitter(Color3.fromRGB(58, 50, 44), 0.12)
	local r = math.max(0.3, h * 0.05)
	local top = base + Vector3.new(rng:NextNumber(-0.4, 0.4), h * 0.7, rng:NextNumber(-0.4, 0.4))
	limb(m, "Trunk", base, top, r, bark, true)
	-- snapped crown
	part(m, "Splinter", Vector3.new(r * 1.4, h * 0.12, r * 1.2), CFrame.new(top + Vector3.new(0, h * 0.05, 0)) * CFrame.Angles(math.rad(rng:NextNumber(-20, 20)), 0, math.rad(rng:NextNumber(-25, 25))), Color3.fromRGB(150, 128, 100), Enum.Material.Wood, nil, false, "WedgePart")
	for k = 1, rng:NextInteger(4, 6) do
		local from = base + Vector3.new(0, h * rng:NextNumber(0.35, 0.68), 0)
		local a = math.rad(rng:NextNumber(0, 360))
		local tip = from + Vector3.new(math.cos(a) * h * 0.25, h * rng:NextNumber(0.08, 0.28), math.sin(a) * h * 0.25)
		limb(m, "Branch", from, tip, r * 0.4, bark)
		if rng:NextNumber() < 0.6 then
			local tw = tip + Vector3.new(math.cos(a + 0.8) * h * 0.1, h * 0.1, math.sin(a + 0.8) * h * 0.1)
			limb(m, "Twig", tip, tw, r * 0.2, bark)
		end
	end
end

function T.Run(areaName, force)
	local area = workspace.Areas:FindFirstChild(areaName)
	if not area then return 0 end
	local style = STYLE[areaName] or "Leaf"
	local snow = SNOW[areaName]
	local fruit = areaName == "Pacific" and "Coco" or (areaName == "Tunisia" and "Date" or nil)
	local list = {}
	for _, d in area:GetDescendants() do
		if d:IsA("Model") and (d.Name == "Tree" or d.Name == "BareTree" or d.Name == "Pine" or d.Name == "LeafTree") and (force or not d:GetAttribute("Detailed")) then table.insert(list, d) end
	end
	local n = 0
	for i, old in list do
		local trunk = old:FindFirstChild("Trunk")
		local cf, size = old:GetBoundingBox()
		local base = trunk and (trunk.Position - Vector3.new(0, trunk.Size.Y / 2, 0)) or (cf.Position - Vector3.new(0, size.Y / 2, 0))
		if trunk and trunk:IsA("Part") and trunk.Shape == Enum.PartType.Cylinder then base = trunk.Position - Vector3.new(0, math.max(trunk.Size.X, trunk.Size.Y) / 2, 0) end
		local h = math.max(4, (cf.Position.Y + size.Y / 2) - base.Y)
		local s = old.Name == "BareTree" and "Bare" or (old.Name == "Pine" and "Pine" or (old.Name == "LeafTree" and "Leaf" or style))
		if old:GetAttribute("TBase") then
			base, h = old:GetAttribute("TBase"), old:GetAttribute("TH")
		elseif not old:GetAttribute("Detailed") then
			h *= (s == "Pine" and 1.15 or 1.08) * rng:NextNumber(0.92, 1.1)
		end
		local m = Instance.new("Model"); m.Name = old.Name
		for k, v in old:GetAttributes() do m:SetAttribute(k, v) end
		m:SetAttribute("TBase", base); m:SetAttribute("TH", h)
		if s == "Pine" then pine(m, base, h, snow)
		elseif s == "Palm" then palm(m, base, h, fruit)
		elseif s == "Bare" then bare(m, base, h)
		else leaf(m, base, h) end
		m:SetAttribute("Detailed", true)
		-- (the trunk is built solid for its shape; every map tree's trunk is non-colliding but CanQuery)
		for _, q in m:GetChildren() do if q:IsA("BasePart") and q.Name == "Trunk" then q.CanCollide = false; q.CanQuery = true end end
		m.Parent = old.Parent
		old:Destroy()
		n += 1
		if i % 100 == 0 then task.wait() end
	end
	return n
end

return T

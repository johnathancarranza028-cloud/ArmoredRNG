--[[
	InteriorBuilder — turns a solid Leningrad building block into an enterable shell with furnished
	rooms and a hostile mini-man garrison (scale: doors 3.5 studs, floors 5.5 studs, mini-men ~2.7 studs).

	B.Build(model, seed)  -- intact blocks (Body + Window/Door/Band parts) or ruins (Wall slices + BlownWindow)
	B.MiniMan(parent, cf, pose) -- cf at the feet, facing LookVector; pose "stand" | "crouch"
]]
local B = {}
local T = 0.6
local FLOOR_H = 5.5
local GREY = Color3.fromRGB(92, 98, 86)
local HELM = Color3.fromRGB(64, 68, 60)
local SKIN = Color3.fromRGB(214, 176, 140)
local BOOT = Color3.fromRGB(34, 31, 28)
local WOOD = Color3.fromRGB(105, 76, 52)
local DARKWOOD = Color3.fromRGB(70, 50, 36)
local SAND = Color3.fromRGB(150, 132, 96)
local PAPERS = { Color3.fromRGB(150, 128, 96), Color3.fromRGB(118, 132, 110), Color3.fromRGB(150, 110, 100), Color3.fromRGB(120, 116, 140), Color3.fromRGB(160, 150, 120) }
local FABRIC = { Color3.fromRGB(120, 40, 36), Color3.fromRGB(60, 72, 96), Color3.fromRGB(110, 96, 60), Color3.fromRGB(80, 90, 70) }

local function mk(parent, name, size, cf, color, mat, shape, collide)
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.CanCollide = collide ~= false
	p.Parent = parent
	return p
end
local function halfExtent(p: BasePart, axis: Vector3)
	local c = p.CFrame
	return 0.5 * (math.abs(c.RightVector:Dot(axis)) * p.Size.X + math.abs(c.UpVector:Dot(axis)) * p.Size.Y + math.abs(c.LookVector:Dot(axis)) * p.Size.Z)
end

-- ---------------- mini-men ----------------
function B.MiniMan(parent, cf: CFrame, pose: string?)
	local m = Instance.new("Model"); m.Name = "Grenadier"
	local crouch = pose == "crouch"
	local dy = crouch and -0.45 or 0
	local function part(name, size, off, color, mat, shape)
		local p = mk(m, name, size, cf * off, color, mat, shape, false)
		p.CanTouch = false; p.CastShadow = true
		return p
	end
	if crouch then
		part("LegL", Vector3.new(0.36, 0.5, 0.95), CFrame.new(-0.22, 0.25, -0.15), GREY, Enum.Material.Fabric)
		part("LegR", Vector3.new(0.36, 0.95, 0.4), CFrame.new(0.22, 0.47, 0.25), GREY, Enum.Material.Fabric)
	else
		part("BootL", Vector3.new(0.38, 0.28, 0.5), CFrame.new(-0.22, 0.14, -0.05), BOOT)
		part("BootR", Vector3.new(0.38, 0.28, 0.5), CFrame.new(0.22, 0.14, -0.05), BOOT)
		part("LegL", Vector3.new(0.36, 0.85, 0.4), CFrame.new(-0.22, 0.7, 0), GREY, Enum.Material.Fabric)
		part("LegR", Vector3.new(0.36, 0.85, 0.4), CFrame.new(0.22, 0.7, 0), GREY, Enum.Material.Fabric)
	end
	part("Torso", Vector3.new(0.9, 1.0, 0.5), CFrame.new(0, 1.62 + dy, 0), GREY, Enum.Material.Fabric)
	part("Belt", Vector3.new(0.92, 0.12, 0.52), CFrame.new(0, 1.2 + dy, 0), BOOT)
	part("Pouches", Vector3.new(0.6, 0.18, 0.12), CFrame.new(0, 1.3 + dy, -0.3), BOOT)
	part("ArmL", Vector3.new(0.27, 0.9, 0.3), CFrame.new(-0.55, 1.68 + dy, -0.2) * CFrame.Angles(math.rad(50), 0, math.rad(-12)), GREY, Enum.Material.Fabric)
	part("ArmR", Vector3.new(0.27, 0.9, 0.3), CFrame.new(0.52, 1.62 + dy, -0.12) * CFrame.Angles(math.rad(35), 0, math.rad(8)), GREY, Enum.Material.Fabric)
	part("Rifle", Vector3.new(0.09, 0.13, 1.45), CFrame.new(0.12, 1.85 + dy, -0.55) * CFrame.Angles(math.rad(6), math.rad(-8), 0), DARKWOOD, Enum.Material.Wood)
	part("Head", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 2.38 + dy, 0), SKIN, nil, Enum.PartType.Ball)
	part("Helmet", Vector3.new(0.64, 0.64, 0.64), CFrame.new(0, 2.5 + dy, 0.02), HELM, Enum.Material.Metal, Enum.PartType.Ball)
	part("HelmetBrim", Vector3.new(0.06, 0.76, 0.8), CFrame.new(0, 2.36 + dy, 0.04) * CFrame.Angles(0, 0, math.rad(90)), HELM, Enum.Material.Metal, Enum.PartType.Cylinder)
	m:SetAttribute("Team", "Axis"); m:SetAttribute("Hostile", true); m:SetAttribute("Kind", "Infantry")
	m.PrimaryPart = m.Torso
	m.Parent = parent
	return m
end
local function mg(parent, cf: CFrame)
	local f = Instance.new("Model"); f.Name = "MG34"
	mk(f, "Receiver", Vector3.new(0.22, 0.24, 0.9), cf * CFrame.new(0, 0.12, 0), Color3.fromRGB(40, 40, 42), Enum.Material.Metal, nil, false)
	mk(f, "Barrel", Vector3.new(0.12, 0.12, 0.9), cf * CFrame.new(0, 0.14, -0.85), Color3.fromRGB(34, 34, 36), Enum.Material.Metal, nil, false)
	mk(f, "Stock", Vector3.new(0.14, 0.2, 0.45), cf * CFrame.new(0, 0.08, 0.62), DARKWOOD, Enum.Material.Wood, nil, false)
	mk(f, "Bipod", Vector3.new(0.4, 0.04, 0.04), cf * CFrame.new(0, -0.02, -0.75), Color3.fromRGB(34, 34, 36), Enum.Material.Metal, nil, false)
	mk(f, "Belt", Vector3.new(0.3, 0.04, 0.14), cf * CFrame.new(-0.22, 0.08, -0.05), Color3.fromRGB(150, 120, 60), Enum.Material.Metal, nil, false)
	f.Parent = parent
end

-- ---------------- furniture (item frame: origin on the floor, back against the wall, +Z = into the room) ----------------
local FURN = {}
function FURN.table(f, cf, rng)
	mk(f, "Table", Vector3.new(2.2, 0.15, 1.3), cf * CFrame.new(0, 1.05, 0.7), WOOD, Enum.Material.WoodPlanks)
	mk(f, "TableLeg", Vector3.new(0.15, 1.0, 1.1), cf * CFrame.new(-0.95, 0.5, 0.7), DARKWOOD, Enum.Material.Wood)
	mk(f, "TableLeg", Vector3.new(0.15, 1.0, 1.1), cf * CFrame.new(0.95, 0.5, 0.7), DARKWOOD, Enum.Material.Wood)
	mk(f, "Papers", Vector3.new(0.7, 0.03, 0.5), cf * CFrame.new(rng:NextNumber(-0.6, 0.6), 1.14, 0.6) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0), Color3.fromRGB(226, 218, 196), nil, nil, false)
	mk(f, "Bottle", Vector3.new(0.4, 0.14, 0.14), cf * CFrame.new(0.7, 1.32, 0.9) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 70, 46), Enum.Material.Glass, Enum.PartType.Cylinder, false)
	for _, x in { -0.6, 0.6 } do
		mk(f, "ChairSeat", Vector3.new(0.65, 0.12, 0.65), cf * CFrame.new(x, 0.62, 1.75), WOOD, Enum.Material.Wood)
		mk(f, "ChairBase", Vector3.new(0.5, 0.56, 0.5), cf * CFrame.new(x, 0.28, 1.75), DARKWOOD, Enum.Material.Wood)
		mk(f, "ChairBack", Vector3.new(0.65, 0.8, 0.1), cf * CFrame.new(x, 1.05, 2.05), WOOD, Enum.Material.Wood)
	end
	return 2.4
end
function FURN.bed(f, cf, rng)
	mk(f, "BedFrame", Vector3.new(1.5, 0.45, 2.8), cf * CFrame.new(0, 0.23, 1.45), DARKWOOD, Enum.Material.Wood)
	mk(f, "Headboard", Vector3.new(1.5, 1.1, 0.12), cf * CFrame.new(0, 0.55, 0.08), DARKWOOD, Enum.Material.Wood)
	mk(f, "Mattress", Vector3.new(1.4, 0.22, 2.6), cf * CFrame.new(0, 0.56, 1.45), Color3.fromRGB(200, 196, 180), Enum.Material.Fabric)
	mk(f, "Pillow", Vector3.new(1.1, 0.18, 0.45), cf * CFrame.new(0, 0.76, 0.45), Color3.fromRGB(226, 222, 210), Enum.Material.Fabric)
	mk(f, "Blanket", Vector3.new(1.45, 0.06, 1.6), cf * CFrame.new(0, 0.7, 1.95), FABRIC[rng:NextInteger(1, #FABRIC)], Enum.Material.Fabric)
	return 1.7
end
function FURN.wardrobe(f, cf, rng)
	mk(f, "Wardrobe", Vector3.new(1.8, 2.7, 0.8), cf * CFrame.new(0, 1.35, 0.42), DARKWOOD, Enum.Material.WoodPlanks)
	mk(f, "WardrobeSeam", Vector3.new(0.04, 2.4, 0.04), cf * CFrame.new(0, 1.35, 0.84), Color3.fromRGB(40, 28, 20), nil, nil, false)
	mk(f, "Knob", Vector3.new(0.08, 0.08, 0.08), cf * CFrame.new(0.15, 1.4, 0.86), Color3.fromRGB(180, 150, 80), Enum.Material.Metal, nil, false)
	return 2.0
end
function FURN.stove(f, cf, rng, ceiling)
	mk(f, "Stove", Vector3.new(1.0, 1.3, 1.0), cf * CFrame.new(0, 0.65, 0.6), Color3.fromRGB(40, 38, 36), Enum.Material.Metal)
	mk(f, "StoveDoor", Vector3.new(0.5, 0.4, 0.04), cf * CFrame.new(0, 0.5, 1.11), Color3.fromRGB(70, 40, 24), Enum.Material.Metal, nil, false)
	local h = (ceiling or 5) - 1.3
	mk(f, "StovePipe", Vector3.new(h, 0.25, 0.25), cf * CFrame.new(0, 1.3 + h / 2, 0.45) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(46, 44, 42), Enum.Material.Metal, Enum.PartType.Cylinder, false)
	return 1.4
end
function FURN.shelf(f, cf, rng)
	mk(f, "Shelf", Vector3.new(2.0, 2.4, 0.5), cf * CFrame.new(0, 1.2, 0.27), WOOD, Enum.Material.Wood)
	for _, y in { 0.75, 1.55 } do
		local x = -0.85
		while x < 0.8 do
			local w = rng:NextNumber(0.12, 0.28)
			mk(f, "Book", Vector3.new(w, rng:NextNumber(0.45, 0.6), 0.36), cf * CFrame.new(x + w / 2, y + 0.27, 0.6), PAPERS[rng:NextInteger(1, #PAPERS)], Enum.Material.Fabric, nil, false)
			x += w + 0.02
		end
	end
	return 2.2
end
function FURN.crates(f, cf, rng)
	mk(f, "Crate", Vector3.new(1.0, 0.9, 0.9), cf * CFrame.new(-0.3, 0.45, 0.55), Color3.fromRGB(110, 92, 60), Enum.Material.WoodPlanks)
	mk(f, "Crate", Vector3.new(0.9, 0.8, 0.8), cf * CFrame.new(0.65, 0.4, 0.6) * CFrame.Angles(0, 0.3, 0), Color3.fromRGB(96, 84, 56), Enum.Material.WoodPlanks)
	mk(f, "AmmoBox", Vector3.new(0.6, 0.35, 0.3), cf * CFrame.new(-0.3, 1.08, 0.55), Color3.fromRGB(70, 74, 60), Enum.Material.Metal)
	return 1.9
end
function FURN.dresser(f, cf, rng)
	mk(f, "Dresser", Vector3.new(1.6, 1.1, 0.7), cf * CFrame.new(0, 0.55, 0.37), WOOD, Enum.Material.Wood)
	for _, y in { 0.35, 0.75 } do mk(f, "Drawer", Vector3.new(1.4, 0.04, 0.02), cf * CFrame.new(0, y, 0.73), DARKWOOD, nil, nil, false) end
	mk(f, "Frame", Vector3.new(1.0, 0.8, 0.06), cf * CFrame.new(0, 2.3, 0.05), Color3.fromRGB(140, 110, 60), Enum.Material.Wood, nil, false)
	mk(f, "Picture", Vector3.new(0.85, 0.65, 0.02), cf * CFrame.new(0, 2.3, 0.09), PAPERS[rng:NextInteger(1, #PAPERS)], nil, nil, false)
	return 1.8
end
local FURN_LIST = { "bed", "wardrobe", "stove", "shelf", "crates", "dresser" }
local function rubble(f, cf, rng, n)
	for _ = 1, n do
		local s = rng:NextNumber(0.3, 0.9)
		mk(f, "Rubble", Vector3.new(s, s * rng:NextNumber(0.4, 0.8), s * rng:NextNumber(0.6, 1.2)),
			cf * CFrame.new(rng:NextNumber(-1, 1), s * 0.25, rng:NextNumber(-1, 1)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)),
			rng:NextNumber() < 0.5 and Color3.fromRGB(150, 140, 128) or Color3.fromRGB(128, 76, 60), Enum.Material.Concrete)
	end
end
local function sandbags(f, cf, width)
	local n = math.max(2, math.floor(width / 0.72))
	for layer = 0, 1 do
		for i = 0, n - 1 - layer do
			local x = (i - (n - 1 - layer) / 2) * 0.72
			mk(f, "Sandbag", Vector3.new(0.72, 0.34, 0.44), cf * CFrame.new(x, 0.17 + layer * 0.32, 0) * CFrame.Angles(0, (i % 2) * 0.08, 0), SAND, Enum.Material.Fabric)
		end
	end
end

-- ---------------- shell + interior ----------------
function B.Build(b: Model, seed: number, opts)
	opts = opts or {}
	-- other maps' (Architect) buildings: storeys from their window rows, the floor at the foot of the Body, panes as windows
	FLOOR_H = opts.FloorH or 5.5
	local rng = Random.new(seed)
	local plinth = b:FindFirstChild("Plinth")
	local body = b:FindFirstChild("Body")
	local intact = body ~= nil
	local y0 = opts.FloorY or (plinth.Position.Y + plinth.Size.Y / 2)
	local frame = CFrame.new(plinth.Position.X, y0, plinth.Position.Z) * plinth.CFrame.Rotation
	local ax, az = frame.RightVector, frame.LookVector
	local ref = body or b:FindFirstChild("Wall")
	local Lx = intact and 2 * halfExtent(body, ax) or 2 * halfExtent(plinth, ax) - 0.3
	local Dz = intact and 2 * halfExtent(body, az) or 2 * halfExtent(plinth, az) - 0.3
	local wallColor, wallMat = ref.Color, ref.Material
	local Htop = intact and (body.Position.Y + body.Size.Y / 2 - y0) or 0
	local backup = game.ServerStorage:FindFirstChild("BuildingBackups") or Instance.new("Folder")
	backup.Name = "BuildingBackups"; backup.Parent = game.ServerStorage
	local bk = Instance.new("Folder"); bk.Name = b.Name; bk.Parent = backup

	-- ruin height profile from the wall slices
	local slices = {}
	for _, w in b:GetChildren() do
		if w:IsA("BasePart") and w.Name == "Wall" then
			local lp = frame:PointToObjectSpace(w.Position)
			local hx, hz = halfExtent(w, ax), halfExtent(w, az)
			table.insert(slices, { u0 = lp.X - hx, u1 = lp.X + hx, z0 = lp.Z - hz, z1 = lp.Z + hz, top = w.Position.Y + w.Size.Y / 2 - y0 })
		end
	end
	local function hAt(u, z)
		if intact then return Htop end
		local best = 0
		for _, s in slices do
			if u >= s.u0 - 0.01 and u <= s.u1 + 0.01 and z >= s.z0 - 0.7 and z <= s.z1 + 0.7 and s.top > best then best = s.top end
		end
		return best
	end
	local Hmax = Htop
	for _, s in slices do Hmax = math.max(Hmax, s.top) end

	-- openings
	local facades = {
		zp = { holes = {}, u0 = -Lx / 2, u1 = Lx / 2 }, zn = { holes = {}, u0 = -Lx / 2, u1 = Lx / 2 },
		xp = { holes = {}, u0 = -Dz / 2 + T, u1 = Dz / 2 - T }, xn = { holes = {}, u0 = -Dz / 2 + T, u1 = Dz / 2 - T },
	}
	local frontSign, doorU = 1, nil
	for _, p in b:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "Window" or p.Name == "BlownWindow" or p.Name == "Door" or p.Name == "Pane") and p.Parent == b then
			local lp = frame:PointToObjectSpace(p.Position)
			local key, u
			if intact and p.Name ~= "Door" and lp.Y + p.Size.Y / 2 > Htop - 0.3 then continue end   -- (no lintel left above it: stays a blind window)
			if math.abs(lp.Z - Dz / 2) < 1 then key, u = "zp", lp.X
			elseif math.abs(lp.Z + Dz / 2) < 1 then key, u = "zn", lp.X
			elseif math.abs(lp.X - Lx / 2) < 1 then key, u = "xp", lp.Z
			elseif math.abs(lp.X + Lx / 2) < 1 then key, u = "xn", lp.Z end
			if key then
				local w, h = p.Size.X, p.Size.Y
				local kind = p.Name
				if kind == "Pane" then kind = (p:GetAttribute("Polished") == "Broken") and "BlownWindow" or "Window" end
				table.insert(facades[key].holes, { u0 = u - w / 2 - 0.05, u1 = u + w / 2 + 0.05, v0 = lp.Y - h / 2 - 0.05, v1 = lp.Y + h / 2 + 0.05, kind = kind, part = p, u = u, v = lp.Y })
				if p.Name == "Door" and (key == "zp" or key == "zn") then frontSign = key == "zp" and 1 or -1; doorU = u end
			end
		end
	end

	local shell = Instance.new("Model"); shell.Name = "Shell"; shell.Parent = b
	local interior = Instance.new("Model"); interior.Name = "Interior"; interior.Parent = b
	local garrison = Instance.new("Model"); garrison.Name = "Garrison"; garrison.Parent = b
	local function L(x, y, z) return frame * CFrame.new(x, y, z) end

	-- facade walls by grid decomposition around the openings, following the (ruined) height profile
	for key, f in facades do
		local isZ = key == "zp" or key == "zn"
		local sgn = (key == "zp" or key == "xp") and 1 or -1
		local function hF(u)
			if key == "zp" then return hAt(u, Dz / 2 - 0.3) elseif key == "zn" then return hAt(u, -Dz / 2 + 0.3)
			elseif key == "xp" then return hAt(Lx / 2 - 0.5, u) else return hAt(-Lx / 2 + 0.5, u) end
		end
		local ub, vb = { f.u0, f.u1 }, { 0, Hmax }
		for _, h in f.holes do table.insert(ub, h.u0); table.insert(ub, h.u1); table.insert(vb, h.v0); table.insert(vb, h.v1) end
		for _, s in slices do
			if isZ then table.insert(ub, s.u0); table.insert(ub, s.u1) else table.insert(ub, s.z0); table.insert(ub, s.z1) end
			table.insert(vb, s.top)
		end
		local function clean(t, lo, hi)
			local o = {}
			for _, x in t do x = math.clamp(x, lo, hi); table.insert(o, x) end
			table.sort(o)
			local r = {}
			for _, x in o do if #r == 0 or x - r[#r] > 0.02 then table.insert(r, x) end end
			return r
		end
		ub = clean(ub, f.u0, f.u1); vb = clean(vb, 0, Hmax)
		local function inHole(u, v)
			for _, h in f.holes do if u > h.u0 and u < h.u1 and v > h.v0 and v < h.v1 then return true end end
			return false
		end
		local function emit(ua, ub_, va, vb_)
			local um, vm = (ua + ub_) / 2, (va + vb_) / 2
			local len, ht = ub_ - ua, vb_ - va
			local cf, size
			if isZ then cf, size = L(um, vm, sgn * (Dz / 2 - T / 2)), Vector3.new(len, ht, T)
			else cf, size = L(sgn * (Lx / 2 - T / 2), vm, um), Vector3.new(T, ht, len) end
			mk(shell, "Wall", size, cf, wallColor, wallMat)
			-- snow on broken wall tops
			if not intact and math.abs(vb_ - hF(um)) < 0.05 then
				local scf = isZ and L(um, vb_ + 0.1, sgn * (Dz / 2 - T / 2)) or L(sgn * (Lx / 2 - T / 2), vb_ + 0.1, um)
				local ss = isZ and Vector3.new(len, 0.2, T + 0.1) or Vector3.new(T + 0.1, 0.2, len)
				mk(shell, "SnowCap", ss, scf, Color3.fromRGB(235, 238, 242), Enum.Material.Snow)
			end
		end
		for j = 1, #vb - 1 do
			local va, vb_ = vb[j], vb[j + 1]
			local vc = (va + vb_) / 2
			local runA, runB
			for i = 1, #ub - 1 do
				local ua, ub_ = ub[i], ub[i + 1]
				local uc = (ua + ub_) / 2
				local solid = vc < hF(uc) and not inHole(uc, vc)
				if solid then
					if runA then runB = ub_ else runA, runB = ua, ub_ end
				elseif runA then
					emit(runA, runB, va, vb_); runA = nil
				end
			end
			if runA then emit(runA, runB, va, vb_) end
		end
	end

	-- facade dressing: intact windows become glass, blown windows open up, the door swings open
	for _, f in facades do
		for _, h in f.holes do
			local p = h.part
			if h.kind == "BlownWindow" then p.Parent = bk
			elseif h.kind == "Window" and p:GetAttribute("Polished") ~= "Boarded" then
				p.Transparency = intact and 0.62 or 0.75; p.Material = Enum.Material.Glass; p.Color = Color3.fromRGB(120, 140, 150)
			elseif h.kind == "Door" then
				local hinge = p.CFrame * CFrame.new(-p.Size.X / 2, 0, 0)
				p.CFrame = hinge * CFrame.Angles(0, math.rad(-75) * frontSign, 0) * CFrame.new(p.Size.X / 2, 0, 0)
				p.CanCollide = false
			end
		end
	end
	-- remove the solid volume; decorative bands become perimeter trims
	if body then body.Parent = bk end
	for _, w in b:GetChildren() do
		if w:IsA("BasePart") and (w.Name == "Wall" or w.Name == "SnowCap") then w.Parent = bk end
		if w:IsA("BasePart") and w.Name == "Band" then
			local v = w.Position.Y - y0
			for _, side in { 1, -1 } do
				mk(shell, "Band", Vector3.new(Lx + 0.2, 0.3, 0.12), L(0, v, side * (Dz / 2 + 0.04)), w.Color, w.Material, nil, false)
				mk(shell, "Band", Vector3.new(0.12, 0.3, Dz + 0.2), L(side * (Lx / 2 + 0.04), v, 0), w.Color, w.Material, nil, false)
			end
			w.Parent = bk
		end
	end

	-- floors, stairs, rooms
	local inX0, inX1 = -Lx / 2 + T, Lx / 2 - T
	local inZ0, inZ1 = -Dz / 2 + T, Dz / 2 - T
	local backZ = frontSign > 0 and inZ0 or inZ1      -- inner face of the back wall
	local frontZ = frontSign > 0 and inZ1 or inZ0     -- inner face of the street wall
	local nFloors = intact and math.floor(Htop / FLOOR_H + 0.01) or math.max(1, math.floor(Hmax / FLOOR_H))
	local stairs = intact and Lx >= 20
	local ua_, ub_ = inX1 - 2.0 - 8, inX1 - 2.0
	-- switchback stair: two lanes along the back wall; flight k uses lane A (k odd, rising +X) or lane B (k even, rising -X)
	local function lane(k)
		local a = backZ + frontSign * ((k % 2 == 1) and 0 or 2.2)
		local b2 = a + frontSign * 2.2
		return math.min(a, b2), math.max(a, b2)
	end
	mk(interior, "Floorboards", Vector3.new(inX1 - inX0, 0.1, inZ1 - inZ0), L(0, 0.05, 0), Color3.fromRGB(96, 74, 54), Enum.Material.WoodPlanks)
	local function slab(x0, x1, z0, z1, v)
		if x1 - x0 < 0.2 or z1 - z0 < 0.2 then return end
		mk(interior, "Floor", Vector3.new(x1 - x0, 0.35, z1 - z0), L((x0 + x1) / 2, v - 0.175, (z0 + z1) / 2), Color3.fromRGB(96, 74, 54), Enum.Material.WoodPlanks)
	end
	local upperOK = {} -- floors a mini-man can stand on, per level
	if intact then
		for k = 1, nFloors - 1 do
			local v = k * FLOOR_H
			if stairs then
				local l0, l1 = lane(k)
				slab(inX0, ua_, inZ0, inZ1, v)
				slab(ub_, inX1, inZ0, inZ1, v)
				slab(ua_, ub_, inZ0, l0, v)       -- stairwell opening only above the flight arriving here
				slab(ua_, ub_, l1, inZ1, v)
				local ramp = Instance.new("WedgePart"); ramp.Name = "Stairs"; ramp.Anchored = true
				ramp.Size = Vector3.new(l1 - l0, FLOOR_H, ub_ - ua_); ramp.Material = Enum.Material.WoodPlanks; ramp.Color = Color3.fromRGB(84, 64, 46)
				ramp.CFrame = L((ua_ + ub_) / 2, v - FLOOR_H / 2, (l0 + l1) / 2) * CFrame.Angles(0, (k % 2 == 1) and math.rad(90) or math.rad(-90), 0)
				ramp.Parent = interior
				mk(interior, "Rail", Vector3.new(ub_ - ua_, 1.0, 0.12), L((ua_ + ub_) / 2, v + 0.5, (l1 + l0) / 2 + frontSign * 1.1 * ((k % 2 == 1) and 1 or 1)), DARKWOOD, Enum.Material.Wood, nil, false)
			else
				slab(inX0, inX1, inZ0, inZ1, v)
			end
			upperOK[k] = true
		end
		-- ceiling under the attic
		if Htop - nFloors * FLOOR_H > 0.5 then slab(inX0, inX1, inZ0, inZ1, nFloors * FLOOR_H) end
	else
		-- ruins: each wall slice keeps a floor where it still stands; some are holed or collapsed
		for k = 1, nFloors - 1 do
			local v = k * FLOOR_H
			for _, s in slices do
				if s.z1 - s.z0 > Dz * 0.8 and s.top > v + 1.2 then
					local r = rng:NextNumber()
					local x0, x1 = math.max(s.u0, inX0), math.min(s.u1, inX1)
					if r < 0.25 then
						-- missing
					elseif r < 0.45 then
						local p = mk(interior, "CollapsedFloor", Vector3.new(x1 - x0, 0.35, inZ1 - inZ0), L((x0 + x1) / 2, v - 1.6, 0) * CFrame.Angles(math.rad(rng:NextNumber(14, 24)) * (rng:NextNumber() < 0.5 and 1 or -1), 0, math.rad(rng:NextNumber(-6, 6))), Color3.fromRGB(88, 68, 50), Enum.Material.WoodPlanks)
						rubble(interior, L((x0 + x1) / 2, 0, 0), rng, 4)
					else
						slab(x0, x1, inZ0, inZ1, v)
						upperOK[k] = upperOK[k] or {}
						if type(upperOK[k]) == "table" then table.insert(upperOK[k], { x0, x1 }) end
					end
				end
			end
		end
	end

	-- rooms and furniture per floor
	local up = inX0 + (inX1 - inX0) * 0.45
	if stairs then up = math.min(up, ua_ - 3) end
	if doorU and math.abs(doorU - up) < 2.2 then up = doorU - 2.4 end
	local lamps = 0
	for k = 0, nFloors - 1 do
		local v = k * FLOOR_H
		local roomH = FLOOR_H - 0.35
		if k == 0 or upperOK[k] then
			if intact then
				-- partition with a doorway
				local dz0, dz1 = -1.15, 1.15
				mk(interior, "Partition", Vector3.new(0.3, roomH, dz0 - inZ0), L(up, v + roomH / 2, (inZ0 + dz0) / 2), Color3.fromRGB(176, 166, 146), Enum.Material.Plaster)
				mk(interior, "Partition", Vector3.new(0.3, roomH, inZ1 - dz1), L(up, v + roomH / 2, (dz1 + inZ1) / 2), Color3.fromRGB(176, 166, 146), Enum.Material.Plaster)
				mk(interior, "Lintel", Vector3.new(0.3, roomH - 3.6, dz1 - dz0), L(up, v + 3.6 + (roomH - 3.6) / 2, 0), Color3.fromRGB(176, 166, 146), Enum.Material.Plaster)
				local rooms = { { inX0, up }, { up, stairs and (ua_ - 2.8) or inX1 } }
				for ri, rm in rooms do
					local x0, x1 = rm[1] + 0.3, rm[2] - 0.3
					-- wallpaper on the back wall
					mk(interior, "Wallpaper", Vector3.new(x1 - x0, roomH - 0.6, 0.05), L((x0 + x1) / 2, v + roomH / 2, backZ + frontSign * 0.03), PAPERS[rng:NextInteger(1, #PAPERS)], Enum.Material.Fabric, nil, false)
					-- furniture along the back wall
					local x = x0 + 0.2
					while x < x1 - 1.6 do
						local name = FURN_LIST[rng:NextInteger(1, #FURN_LIST)]
						local itemCF = L(x + 1.0, v, backZ) * (frontSign > 0 and CFrame.new() or CFrame.Angles(0, math.pi, 0))
						if frontSign < 0 then itemCF = L(x + 1.0, v, backZ) * CFrame.Angles(0, math.pi, 0) end
						local w = FURN[name](interior, itemCF * (frontSign > 0 and CFrame.new() or CFrame.new()), rng, roomH)
						x += (w or 2) + rng:NextNumber(0.3, 1.0)
					end
					-- a table set in the middle of the first room, a rug in the second
					if ri == 1 then
						FURN.table(interior, L((x0 + x1) / 2, v, -0.7 * frontSign) * (frontSign > 0 and CFrame.new() or CFrame.Angles(0, math.pi, 0)), rng)
					else
						mk(interior, "Rug", Vector3.new(math.min(3.2, x1 - x0 - 0.6), 0.04, 2.0), L((x0 + x1) / 2, v + 0.02, 0), FABRIC[rng:NextInteger(1, #FABRIC)], Enum.Material.Fabric, nil, false)
					end
					if rng:NextNumber() < 0.45 and lamps < 4 then
						lamps += 1
						local lamp = mk(interior, "Lamp", Vector3.new(0.4, 0.3, 0.4), L((x0 + x1) / 2, v + roomH - 0.5, 0), Color3.fromRGB(255, 214, 150), Enum.Material.Neon, nil, false)
						local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(255, 196, 130); pl.Range = 9; pl.Brightness = 0.7; pl.Shadows = true; pl.Parent = lamp
					end
				end
			else
				-- ruin floor: rubble, wrecked furniture, sandbags at the gaps
				if k == 0 then
					for _ = 1, 6 do rubble(interior, L(rng:NextNumber(inX0 + 1, inX1 - 1), v, rng:NextNumber(inZ0 + 1, inZ1 - 1)), rng, 3) end
					for _ = 1, 3 do
						local name = FURN_LIST[rng:NextInteger(1, #FURN_LIST)]
						local cf = L(rng:NextNumber(inX0 + 1.5, inX1 - 1.5), v, backZ) * (frontSign > 0 and CFrame.new() or CFrame.Angles(0, math.pi, 0)) * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0)
						FURN[name](interior, cf, rng, roomH)
					end
				end
			end
		end
	end

	-- ---------- navigation graph + firing positions ----------
	local nav = Instance.new("Folder"); nav.Name = "Nav"; nav.Parent = b
	local fs = frontSign
	local zc = frontZ - fs * 1.6               -- corridor line just inside the street wall
	local nodes = {}
	local function node(id, u, v, z, floor)
		local p = Instance.new("Part"); p.Name = "Nav"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Transparency = 1; p.Size = Vector3.new(0.4, 0.4, 0.4); p.CFrame = L(u, v + 0.2, z); p.Parent = nav
		p:SetAttribute("Id", id); p:SetAttribute("Floor", floor); p:SetAttribute("Links", "")
		nodes[id] = p
		return p
	end
	local function link(a, c)
		if not (nodes[a] and nodes[c]) then return end
		local la, lc = nodes[a]:GetAttribute("Links"), nodes[c]:GetAttribute("Links")
		nodes[a]:SetAttribute("Links", la == "" and c or (la .. "," .. c))
		nodes[c]:SetAttribute("Links", lc == "" and a or (lc .. "," .. a))
	end
	local corridor = {}  -- [floor] = { {u=, id=, room=} }
	local walkable = {}
	if intact then
		for k = 0, nFloors - 1 do walkable[k] = (k == 0) or upperOK[k] == true end
		for k = 0, nFloors - 1 do
			if walkable[k] then
				local v = k * FLOOR_H
				corridor[k] = {}
				local function addRoom(a, c, room, extra)
					local us = {}
					local n = math.max(1, math.ceil((c - a) / 4))
					for i = 0, n do table.insert(us, a + (c - a) * i / n) end
					for _, e in extra or {} do if e > a - 0.01 and e < c + 0.01 then table.insert(us, e) end end
					table.sort(us)
					local prev
					for _, u in us do
						if not prev or u - prev.u > 0.6 then
							local id = string.format("C%d_%s_%d", k, room, #corridor[k] + 1)
							node(id, u, v, zc, k)
							local rec = { u = u, id = id, room = room }
							table.insert(corridor[k], rec)
							if prev then link(prev.id, id) end
							prev = rec
						end
					end
				end
				addRoom(inX0 + 1.0, up - 0.8, "A", { doorU })
				addRoom(up + 0.8, inX1 - 1.0, "B", stairs and { ua_ - 1.0, ub_ + 1.0, doorU } or { doorU })
				-- through the partition doorway
				node("DA" .. k, up - 0.9, v, 0, k); node("DB" .. k, up + 0.9, v, 0, k)
				link("DA" .. k, "DB" .. k)
				local lastA, firstB
				for _, c in corridor[k] do
					if c.room == "A" and (not lastA or c.u > lastA.u) then lastA = c end
					if c.room == "B" and (not firstB or c.u < firstB.u) then firstB = c end
				end
				if lastA then link("DA" .. k, lastA.id) end
				if firstB then link("DB" .. k, firstB.id) end
			end
		end
		local function corridorAt(k, u)
			local best, bd
			for _, c in corridor[k] or {} do
				local d = math.abs(c.u - u)
				if not bd or d < bd then best, bd = c, d end
			end
			return best
		end
		-- front door
		if doorU then
			node("Out", doorU, 0, fs * (Dz / 2 + 1.8), 0)
			node("In", doorU, 0, zc, 0)
			link("Out", "In")
			local c = corridorAt(0, doorU); if c then link("In", c.id) end
		end
		-- stair flights
		if stairs then
			for k = 1, nFloors - 1 do
				if walkable[k - 1] and walkable[k] then
					local l0, l1 = lane(k)
					local zl = (l0 + l1) / 2
					local odd = k % 2 == 1
					local footU, topU = odd and (ua_ - 1.0) or (ub_ + 1.0), odd and (ub_ + 1.0) or (ua_ - 1.0)
					node("SF" .. k, footU, (k - 1) * FLOOR_H, zl, k - 1)
					node("ST" .. k, topU, k * FLOOR_H, zl, k)
					link("SF" .. k, "ST" .. k)
					local a = corridorAt(k - 1, footU); if a then link("SF" .. k, a.id) end
					local c = corridorAt(k, topU); if c then link("ST" .. k, c.id) end
				end
			end
		end
	end
	-- firing positions at the street openings
	local front = facades[fs > 0 and "zp" or "zn"]
	local openings = {}
	for _, h in front.holes do if h.kind ~= "Door" then table.insert(openings, h) end end
	if not intact then
		for _, s in slices do
			if s.top < 3 then table.insert(openings, { u = (s.u0 + s.u1) / 2, v = 0.5, kind = "Gap", u0 = s.u0, u1 = s.u1 }) end
		end
	end
	local function standOK(k, u)
		if k == 0 then return true end
		local o = upperOK[k]
		if o == true then return not (stairs and u > ua_ - 2.5) end
		if type(o) == "table" then for _, r in o do if u > r[1] + 0.6 and u < r[2] - 0.6 then return true end end end
		return false
	end
	local usedMG, nFire = false, 0
	for _, h in openings do
		local k = math.max(0, math.floor((h.v + 0.5) / FLOOR_H))
		if standOK(k, h.u) and h.u > inX0 + 0.6 and h.u < inX1 - 0.6 then
			local v = k * FLOOR_H
			local pos = L(h.u, v, frontZ - fs * 0.75).Position
			nFire += 1
			local fp = Instance.new("Part"); fp.Name = "FiringPos"; fp.Anchored = true; fp.CanCollide = false; fp.CanQuery = false; fp.CanTouch = false
			fp.Transparency = 1; fp.Size = Vector3.new(0.5, 0.2, 0.5)
			fp.CFrame = CFrame.lookAt(pos, pos + az * fs); fp.Parent = nav
			local kind = (h.kind == "Gap") and "Gap" or "Window"
			if not usedMG and (h.kind == "BlownWindow" or h.kind == "Gap" or k >= 1) and (h.u1 - h.u0) > 1 then
				usedMG = true; kind = "MG"
				local sb = CFrame.lookAt(L(h.u, v, frontZ - fs * 0.3).Position, L(h.u, v, frontZ - fs * 0.3).Position + az * fs)
				sandbags(interior, sb, math.min(2.4, (h.u1 - h.u0) + 0.8))
				mg(interior, CFrame.lookAt(pos, pos + az * fs) * CFrame.new(0, 0.8, -0.35))
				fp.CFrame = fp.CFrame * CFrame.new(0, 0, 0.6)
			end
			fp:SetAttribute("Id", "F" .. nFire); fp:SetAttribute("Floor", k); fp:SetAttribute("Kind", kind)
			fp:SetAttribute("Crouch", kind == "Gap" or kind == "MG" or (h.v - v) < 1.6)
			-- how to get there: through the building graph (intact), straight pathfinding (ruin ground floor), or spawn-only
			local linkId = ""
			if intact and corridor[k] then
				local best, bd
				for _, c in corridor[k] do
					local sameRoom = (h.u < up) == (c.room == "A")
					local d = math.abs(c.u - h.u)
					if sameRoom and (not bd or d < bd) then best, bd = c, d end
				end
				if best then linkId = best.id end
			end
			fp:SetAttribute("Link", linkId)
			fp:SetAttribute("Access", intact and (linkId ~= "" and "Graph" or "Spawn") or (k == 0 and "Path" or "Spawn"))
		end
	end
	-- firing positions at the windows of the other three sides too (opts.AllSides): men placed there at the start
	-- (Access "Spawn"), so a building covers whichever way the attack comes from, not only its street front
	if opts.AllSides and intact then
		for key, f in facades do
			if f ~= front then
				local isZ = key == "zp" or key == "zn"
				local sgn = (key == "zp" or key == "xp") and 1 or -1
				for _, h in f.holes do
					if h.kind ~= "Door" then
						local k = math.max(0, math.floor((h.v + 0.5) / FLOOR_H))
						local okFloor = (k == 0) or (upperOK[k] == true and not (stairs and isZ and h.u > ua_ - 2.5))
						if okFloor and k < nFloors + 1 then
							local v = k * FLOOR_H
							local pos, look
							if isZ then pos, look = L(h.u, v, sgn * (Dz / 2 - T - 0.75)).Position, az * sgn
							else pos, look = L(sgn * (Lx / 2 - T - 0.75), v, h.u).Position, ax * sgn end
							nFire += 1
							local fp = Instance.new("Part"); fp.Name = "FiringPos"; fp.Anchored = true; fp.CanCollide = false; fp.CanQuery = false; fp.CanTouch = false
							fp.Transparency = 1; fp.Size = Vector3.new(0.5, 0.2, 0.5)
							fp.CFrame = CFrame.lookAt(pos, pos + look); fp.Parent = nav
							fp:SetAttribute("Id", "F" .. nFire); fp:SetAttribute("Floor", k); fp:SetAttribute("Kind", "Window")
							fp:SetAttribute("Crouch", (h.v - v) < 1.6)
							fp:SetAttribute("Link", ""); fp:SetAttribute("Access", "Spawn")
						end
					end
				end
			end
		end
	end
	b:SetAttribute("Enterable", true); b:SetAttribute("Garrisoned", true)
	return #shell:GetChildren(), #interior:GetDescendants(), nFire
end

return B

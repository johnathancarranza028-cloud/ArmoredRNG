--[[
	CraterClient — turns the server's crater records (Model "Crater" with R / V / Ground / Soil / Snow in this
	player's Junk folder) into smooth mesh craters (Squads.CraterMesh), sat on the ground under them and tilted
	to its slope. They punch open with the blast (a quick grow from a third of their size), and if this device
	can't build meshes, a crater of overlapping discs and earth mounds stands in.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local CM = require(SQ:WaitForChild("CraterMesh"))
local player = Players.LocalPlayer
local MINE = "Junk_" .. player.UserId

local function piece(parent, size, cf, col, mat, ball)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.CastShadow = false; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat
	if ball then local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = p end
	p.Parent = parent
	return p
end
-- the stand-in when this device can't build meshes. Dug (the ground cut away over it): a funnel of tilted
-- earth planks running down from the ground to a burnt floor, darker the deeper they go, inside a lip of
-- heaped earth mounds. Not dug (a slope): rings of darker discs on the ground inside the mounds.
local function fallback(m, at, R, ground, soil, snow, yaw, dug, up)
	local burnt = Color3.fromRGB(20, 16, 13)
	local dark = soil:Lerp(burnt, 0.5)
	local fresh = snow and ground:Lerp(soil, 0.4) or soil:Lerp(Color3.fromRGB(150, 122, 92), 0.35)
	local base = CFrame.lookAt(at, at + Vector3.new(math.sin(yaw), 0, math.cos(yaw)):Cross(up):Cross(up) * -1 + Vector3.new(0, 0, 0.0001), up)
	if dug then
		local D = 0.4 * R
		local rIn, rOut = 0.16 * R, CM.HOLE * R * 1.04
		local N = math.clamp(math.floor(R * 4.5), 14, 28)
		for k = 0, N - 1 do
			local a = yaw + (k + 0.5) / N * math.pi * 2
			-- two rows: the upper slope (lighter soil) and the lower slope (dark), meeting halfway down
			for row = 1, 2 do
				local r0, r1 = row == 1 and rOut or (rIn + rOut) / 2, row == 1 and (rIn + rOut) / 2 or rIn
				local d0, d1 = row == 1 and -0.02 or -D * 0.55, row == 1 and -D * 0.55 or -D
				local p0 = Vector3.new(math.cos(a) * r0, d0, math.sin(a) * r0)
				local p1 = Vector3.new(math.cos(a) * r1, d1, math.sin(a) * r1)
				local mid = (p0 + p1) / 2
				local len = (p1 - p0).Magnitude
				local w = 2 * math.pi * r0 / N * 1.2
				local cf = base * CFrame.lookAt(mid, mid + (p1 - p0)) * CFrame.new(0, -0.1, 0)
				piece(m, Vector3.new(w, 0.2, len + 0.3), cf, row == 1 and soil:Lerp(fresh, 0.3):Lerp(dark, 0.2) or dark, snow and Enum.Material.Snow or Enum.Material.Ground)
			end
		end
		local floor = piece(m, Vector3.new(0.2, rIn * 2.6, rIn * 2.6), base * CFrame.new(0, -D + 0.02, 0) * CFrame.Angles(0, 0, math.rad(90)), burnt, Enum.Material.Ground)
		floor.Shape = Enum.PartType.Cylinder
	else
		local function disc(d, y, col)
			local p = piece(m, Vector3.new(0.04, d, d), base * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.Ground)
			p.Shape = Enum.PartType.Cylinder
		end
		disc(R * 2.4, 0.03, ground:Lerp(Color3.fromRGB(26, 22, 18), 0.6))
		for k, rg in { { 1.85, 0.25 }, { 1.35, 0.45 }, { 0.85, 0.65 }, { 0.4, 0.82 } } do disc(R * rg[1], 0.04 + k * 0.01, soil:Lerp(Color3.fromRGB(16, 13, 10), rg[2])) end
	end
	-- the lip: half-sunk, uneven heaps of thrown-up earth, overlapping all the way round (they cover the cut's
	-- corners) - two staggered rows, the inner one fresher and higher
	local rng = Random.new(math.floor(yaw * 1000))
	local n = math.clamp(math.floor(R * 3), 9, 16)
	for row = 1, 2 do
		for k = 1, n do
			local a = yaw + (k + (row == 2 and 0.5 or 0)) / n * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
			local rr = R * (row == 1 and 0.95 or 1.12) * rng:NextNumber(0.96, 1.05)
			local p = Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
			local col = (row == 1 and fresh or fresh:Lerp(ground, 0.35)):Lerp(dark, rng:NextNumber(0, 0.25))
			local h = R * (row == 1 and rng:NextNumber(0.2, 0.32) or rng:NextNumber(0.1, 0.18))
			piece(m, Vector3.new(2 * math.pi * rr / n * rng:NextNumber(1.6, 2.2), h, R * (row == 1 and rng:NextNumber(0.5, 0.65) or rng:NextNumber(0.45, 0.6))),
				base * CFrame.new(p) * CFrame.Angles(0, -a + math.pi / 2 + rng:NextNumber(-0.15, 0.15), 0), col, snow and Enum.Material.Snow or Enum.Material.Ground, true)
		end
	end
end

-- the ground under a crater - the map's Ground only (flying debris, clods and bodies right over the spot at the
-- moment it's dug must not fool it)
local GROUND_RP = RaycastParams.new(); GROUND_RP.FilterType = Enum.RaycastFilterType.Include
local function groundNormal(m, at)
	local area = m:FindFirstAncestorWhichIsA("Model") or m.Parent and m.Parent.Parent
	local g = area and area:FindFirstChild("Ground")
	local inc = { workspace.Terrain }
	if g then table.insert(inc, g) end
	GROUND_RP.FilterDescendantsInstances = inc
	local h = workspace:Raycast(at + Vector3.new(0, 1.5, 0), Vector3.new(0, -4, 0), GROUND_RP)
	if h and h.Normal.Y > 0.5 then return h.Position, h.Normal, h.Instance end
	return at, Vector3.yAxis
end

local GC = require(SQ:WaitForChild("GroundCut"))
local live = {}           -- crater model -> { At, R, Holes = { {slab, id} }, Mesh }
-- the flat ground under a crater: big slabs and the road / plaza overlays on them, their tops at the crater's level
local OP = OverlapParams.new(); OP.FilterType = Enum.RaycastFilterType.Exclude
local function slabsAt(m, at, half)
	OP.FilterDescendantsInstances = { m, player.Character, workspace:FindFirstChild("GroundCut") }
	local out = {}
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(at), Vector3.new(half * 2 + 0.2, 1.4, half * 2 + 0.2), OP) do
		if p.Anchored and GC.Flat(p) and p.Size.X >= 6 and p.Size.Z >= 6 and p.Size.Y <= 16 and p.Transparency < 1 then
			local top = p.Position.Y + p.Size.Y / 2
			if top > at.Y - 0.6 and top < at.Y + 0.35 and p:FindFirstAncestor("Ground") then table.insert(out, p) end
		end
	end
	return out
end
local function remove(m)
	local L = live[m]
	if not L then return end
	live[m] = nil
	for _, h in L.Holes do GC.Fill(h[1], h[2]) end
	if L.Mesh then L.Mesh:Destroy() end
end

local function build(m)
	if live[m] or not m:GetAttribute("V") then return end
	local at0 = m.PrimaryPart or m:FindFirstChild("At")
	if not at0 then return end
	local R = m:GetAttribute("R") or 2
	local ground = m:GetAttribute("Ground") or Color3.fromRGB(110, 100, 80)
	local soil = m:GetAttribute("Soil") or Color3.fromRGB(78, 62, 46)
	local snow = m:GetAttribute("Snow") == true
	local yaw = m:GetAttribute("Yaw") or 0
	local at, n = groundNormal(m, at0.Position)
	-- a big new crater swallows the older, smaller ones it lands on
	for o, L in live do
		if (L.At - at).Magnitude < R * 0.9 and L.R <= R * 1.05 then remove(o) end
	end
	local L = { At = at, R = R, Holes = {} }
	live[m] = L
	m.Destroying:Connect(function() remove(m) end)
	m.AncestryChanged:Connect(function(_, parent) if not parent then remove(m) end end)
	-- dig: cut the ground away over the bowl (flat ground only; on a slope the crater sits on top)
	local half = CM.HOLE * R
	local dug = false
	if n.Y > 0.995 then
		for _, slab in slabsAt(m, at, half) do
			local id = GC.Hole(slab, at, half)
			if id then table.insert(L.Holes, { slab, id }); dug = true end
		end
	end
	local mp, cy = CM.Build(m:GetAttribute("V"), ground, soil, snow)
	if not mp then
		local f = Instance.new("Model"); f.Name = "CraterParts"; f.Parent = m
		fallback(f, at, R, ground, soil, snow, yaw, dug, n.Unit)
		L.Mesh = f
		return
	end
	local full = mp.Size * R
	local up = n.Unit
	local look = CFrame.Angles(0, yaw, 0).LookVector
	local fwd = (look - up * look:Dot(up)).Unit
	-- (nothing to dig? the bowl's floor sits on the ground instead, the lip heaped up round it)
	local lift = dug and 0 or -(cy * R - full.Y / 2)
	local base = CFrame.lookAt(at, at + fwd, up)
	local function place(s)
		mp.Size = full * s
		mp.CFrame = base * CFrame.new(0, (cy * R + lift) * s + 0.006, 0)
	end
	place(0.3)
	mp.Parent = m
	L.Mesh = mp
	-- the blast punches it open
	local t0 = os.clock()
	local con
	con = RunService.RenderStepped:Connect(function()
		local t = math.min(1, (os.clock() - t0) / 0.3)
		place(0.3 + 0.7 * (1 - (1 - t) ^ 3))
		if t >= 1 or not mp.Parent then con:Disconnect() end
	end)
end

local watched = setmetatable({}, { __mode = "k" })
local function watch(f)
	if watched[f] then return end
	watched[f] = true
	for _, m in f:GetChildren() do if m.Name == "Crater" then task.spawn(build, m) end end
	f.ChildAdded:Connect(function(m)
		if m.Name ~= "Crater" then return end
		-- (the record's parts stream in with it)
		task.defer(function() if not m.PrimaryPart then m:GetPropertyChangedSignal("PrimaryPart"):Wait() end build(m) end)
	end)
end
-- this player's battle junk folder: Junk_<id>, renamed to plain "Junk" by SessionView (other players' are
-- taken out of the world, so any Junk folder still in it is ours)
local function mine(c) return c:IsA("Folder") and (c.Name == MINE or c.Name == "Junk") end
local function scan(a)
	for _, c in a:GetChildren() do if mine(c) then watch(c) end end
	a.ChildAdded:Connect(function(c)
		if mine(c) then watch(c) return end
		if c:IsA("Folder") and c.Name:sub(1, 5) == "Junk_" then
			c:GetPropertyChangedSignal("Name"):Connect(function() if mine(c) then watch(c) end end)
		end
	end)
end
local areas = workspace:WaitForChild("Areas")
for _, a in areas:GetChildren() do scan(a) end
areas.ChildAdded:Connect(scan)
scan(workspace)

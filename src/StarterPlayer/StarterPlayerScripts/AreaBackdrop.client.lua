--[[
	AreaBackdrop - what lies beyond the edge of the front you're on, built on YOUR screen only.
	Every front shares one world, side by side, so from some of them you could see the next one's hills and the
	bare baseplate past the edge of the sea. While you're on a front listed here, this builds its horizon locally
	(nothing on the server, nobody else sees it) and takes it away when you move on.
	  Pacific (Guadalcanal): open sea out to the horizon on every side, and the island's jungle-covered
	  mountains rising along the east edge - which also hides the Leningrad front just past it.
]]
local Areas = workspace:WaitForChild("Areas")
local holder
local restore = {}

local function P(size, cf, col, mat, shape)
	local p = Instance.new(shape and "Part" or "Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth; p.CastShadow = false
	if shape then p.Shape = shape end
	p.Parent = holder
	return p
end
local function W(size, cf, col, mat)
	local p = Instance.new("WedgePart"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.Grass; p.CastShadow = false
	p.Parent = holder
	return p
end
-- a mountain: a four-sided peak (two wedge pairs crossed), its foot at y0
local function peak(x, z, y0, h, w, d, col, mat)
	local base = CFrame.new(x, y0 + h / 2, z)
	-- the ridge line along Z: two wedges back to back across X
	W(Vector3.new(d, h, w / 2), base * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, 0, -w / 4), col, mat)
	W(Vector3.new(d, h, w / 2), base * CFrame.Angles(0, math.rad(-90), 0) * CFrame.new(0, 0, -w / 4), col, mat)
	-- and the ends, so it tapers to a peak instead of a long roof
	W(Vector3.new(w * 0.7, h, d / 2), base * CFrame.new(0, 0, -d / 4), col, mat)
	W(Vector3.new(w * 0.7, h, d / 2), base * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, -d / 4), col, mat)
end

local BUILD = {}
BUILD.Pacific = function(area)
	local props = area:FindFirstChild("Props")
	local sea = props and props:FindFirstChild("Sea")
	local seaTop = sea and (sea.Position.Y + sea.Size.Y / 2) or 2
	local seaCol = sea and sea.Color or Color3.fromRGB(56, 112, 168)
	local seaMat = sea and sea.Material or Enum.Material.Glass
	local seaTr = sea and sea.Transparency or 0.15
	-- the open sea: tiles out to the horizon (the island's own ground stands above it; the old bay piece and the
	-- grey baseplate under everything are hidden on this screen while you're here)
	local T = 2000
	for ix = -3, 0 do
		for iz = -2, 2 do
			local cx = -342 + 40 - T / 2 + ix * T
			local cz = -75 + iz * T
			local t = P(Vector3.new(T, 1, T), CFrame.new(cx, seaTop - 0.5, cz), seaCol, seaMat)
			t.Transparency = seaTr; t.Name = "Ocean"
		end
	end
	if sea then restore[sea] = sea.LocalTransparencyModifier; sea.LocalTransparencyModifier = 1 end
	local bp = workspace:FindFirstChild("Baseplate")
	if bp then restore[bp] = bp.LocalTransparencyModifier; bp.LocalTransparencyModifier = 1 end
	-- the mountains: a range along the east edge (between this front and the next). Real sculpted mountain
	-- meshes (Squads.BackdropMeshes: an eroded peak with ravines down its flanks, and a long rolling ridge),
	-- dressed in jungle, each one sized, turned and tinted a little differently: a row of jungle ridges in front,
	-- the main peaks behind them, and the high peaks behind those going pale and blue in the haze.
	local MESH = game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("BackdropMeshes", 10)
	local PEAK, RIDGE = MESH and MESH:FindFirstChild("Peak"), MESH and MESH:FindFirstChild("Ridge")
	if not (PEAK and RIDGE) then return end
	local rng = Random.new(1942)
	local JUNGLE = { Color3.fromRGB(40, 70, 34), Color3.fromRGB(34, 62, 30), Color3.fromRGB(48, 78, 36), Color3.fromRGB(30, 56, 28) }
	local HAZE = Color3.fromRGB(150, 172, 190)
	local foot = seaTop - 3
	local function place(src, x, z, w, h, d, col, name)
		local m = src:Clone()
		m.Size = Vector3.new(w, h, d)
		m.CFrame = CFrame.new(x, foot + h / 2, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		m.Color = col; m.Name = name
		m.Parent = holder
		return m
	end
	-- the jungle ridges along the edge of the map (they also cover the bare terrain lumps at the corners)
	for z = -840, 720, 110 do
		local big = (z < -330 or z > 180) and 1.2 or 1
		place(RIDGE, -316 + rng:NextNumber(-6, 8), z + rng:NextNumber(-15, 15),
			rng:NextNumber(190, 240), rng:NextNumber(44, 66) * big, rng:NextNumber(170, 220), JUNGLE[rng:NextInteger(1, #JUNGLE)], "Foothill")
	end
	-- the main range, then the high peaks behind it
	local rows = {
		{ X = -296, W = { 170, 230 }, H = { 105, 150 }, Step = 95, Haze = 0.08 },
		{ X = -252, W = { 240, 310 }, H = { 160, 215 }, Step = 135, Haze = 0.3 },
	}
	for _, r in rows do
		for z = -800, 680, r.Step do
			local w = rng:NextNumber(r.W[1], r.W[2])
			local h = rng:NextNumber(r.H[1], r.H[2])
			local col = JUNGLE[rng:NextInteger(1, #JUNGLE)]:Lerp(HAZE, r.Haze)
			place(PEAK, r.X + rng:NextNumber(-10, 10), z + rng:NextNumber(-20, 20), w, h, w * rng:NextNumber(0.85, 1.1), col, "Peak")
		end
	end
	-- the range runs down into the sea at both ends (so the coast doesn't just stop)
	for _, e in { { -820, -1 }, { 700, 1 } } do
		for k = 0, 3 do
			place(RIDGE, -305 - k * 28, e[1] + e[2] * k * 60, 180 - k * 20, 50 - k * 10, 160 - k * 15, JUNGLE[(k % #JUNGLE) + 1], "Headland")
		end
	end
end

local current
local function apply()
	local want = Areas:GetAttribute("Active")
	if want == current then return end
	current = want
	if holder then holder:Destroy(); holder = nil end
	for inst, v in restore do if inst.Parent then inst.LocalTransparencyModifier = v end end
	table.clear(restore)
	local area = want and Areas:FindFirstChild(want)
	if area and BUILD[want] then
		holder = Instance.new("Folder"); holder.Name = "AreaBackdrop"; holder.Parent = workspace
		local ok, err = pcall(BUILD[want], area)
		if not ok then warn("[AreaBackdrop] " .. tostring(err)) end
	end
end
Areas:GetAttributeChangedSignal("Active"):Connect(apply)
apply()

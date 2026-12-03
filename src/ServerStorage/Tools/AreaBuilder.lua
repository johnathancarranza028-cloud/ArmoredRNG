--[[
	AreaBuilder — lays out a campaign area in its own frame (AreaDefs Origin). Local frame matches Leningrad:
	  battle area x -100..100, z -110..102 (north = -Z), staging camp south of it (z 104..186), ground top y = 4.
	  Exit gate at the north edge. Builds Ground/Buildings/Barricades/Props/FirePoints/Zones/TankNoGo/TankWalls,
	  then bakes ReplicatedStorage.Squads.Maps.<Id> (zones = nearest flag, camp = home zone).
]]
local B = {}
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local GateBuilder = require(script.Parent.GateBuilder)
local GROUND_Y = 4
B.THEMES = {
	Beach   = { Ground = Color3.fromRGB(214, 196, 148), GroundMat = Enum.Material.Sand, Road = Color3.fromRGB(150, 128, 92), RoadMat = Enum.Material.Ground, Gate = "Wood", Sky = "Day" },
	City    = { Ground = Color3.fromRGB(150, 146, 136), GroundMat = Enum.Material.Pavement, Road = Color3.fromRGB(84, 84, 86), RoadMat = Enum.Material.Cobblestone, Gate = "City" },
	Snow    = { Ground = Color3.fromRGB(232, 236, 240), GroundMat = Enum.Material.Snow, Road = Color3.fromRGB(120, 112, 100), RoadMat = Enum.Material.Mud, Gate = "Snow" },
	Ruins   = { Ground = Color3.fromRGB(118, 106, 92), GroundMat = Enum.Material.Ground, Road = Color3.fromRGB(86, 80, 74), RoadMat = Enum.Material.Mud, Gate = "City" },
	Desert  = { Ground = Color3.fromRGB(210, 180, 128), GroundMat = Enum.Material.Sand, Road = Color3.fromRGB(176, 150, 106), RoadMat = Enum.Material.Ground, Gate = "Sand" },
	Steppe  = { Ground = Color3.fromRGB(116, 132, 70), GroundMat = Enum.Material.Grass, Road = Color3.fromRGB(122, 100, 70), RoadMat = Enum.Material.Ground, Gate = "Wood" },
	Bocage  = { Ground = Color3.fromRGB(92, 128, 62), GroundMat = Enum.Material.Grass, Road = Color3.fromRGB(116, 98, 72), RoadMat = Enum.Material.Ground, Gate = "Wood" },
	SnowTown= { Ground = Color3.fromRGB(226, 230, 234), GroundMat = Enum.Material.Snow, Road = Color3.fromRGB(96, 92, 88), RoadMat = Enum.Material.Cobblestone, Gate = "Snow" },
	Forest  = { Ground = Color3.fromRGB(228, 232, 236), GroundMat = Enum.Material.Snow, Road = Color3.fromRGB(110, 100, 90), RoadMat = Enum.Material.Mud, Gate = "Wood" },
	-- the Philippines in the rains: dark wet grass, red-brown mud roads
	Jungle  = { Ground = Color3.fromRGB(78, 104, 50), GroundMat = Enum.Material.LeafyGrass, Road = Color3.fromRGB(104, 84, 60), RoadMat = Enum.Material.Mud, Gate = "Wood" },
	-- Iwo Jima: black volcanic sand and ash, grey-brown sulphur-stained tracks
	Ash     = { Ground = Color3.fromRGB(42, 40, 40), GroundMat = Enum.Material.Sand, Road = Color3.fromRGB(92, 86, 78), RoadMat = Enum.Material.Ground, Gate = "Wood" },
}

-- ---------- context ----------
function B.Begin(id: string)
	local def = Defs.Get(id)
	local areas = workspace.Areas
	local old = areas:FindFirstChild(id); if old then old:Destroy() end
	local f = Instance.new("Model"); f.Name = id
	f:SetAttribute("AreaName", def.Name)
	local ctx = { Id = id, Def = def, O = def.Origin, F = f, Theme = B.THEMES[def.Theme] or B.THEMES.City, ZoneList = {}, Seed = #id * 7919 }
	for _, n in { "Ground", "Buildings", "Barricades", "Props", "FirePoints", "Zones", "TankNoGo", "TankWalls", "Boundary" } do
		local x = Instance.new("Folder"); x.Name = n; x.Parent = f; ctx[n] = x
	end
	ctx.Rng = Random.new(ctx.Seed)
	f.Parent = areas
	return ctx
end
local function W(ctx, v: Vector3) return ctx.O + v end
function B.CF(ctx, x, y, z, yaw) return CFrame.new(ctx.O + Vector3.new(x, y, z)) * CFrame.Angles(0, math.rad(yaw or 0), 0) end
function B.Part(ctx, folder, name, size: Vector3, cf: CFrame, color, mat, shape, class)
	local p = Instance.new(class or "Part"); p.Name = name
	if shape then p.Shape = shape end
	p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = color or Color3.new(0.5, 0.5, 0.5)
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = typeof(folder) == "string" and ctx[folder] or folder
	return p
end

-- ---------- ground & edges ----------
function B.Ground(ctx, opts)
	opts = opts or {}
	local th = ctx.Theme
	B.Part(ctx, "Ground", "Battlefield", Vector3.new(220, 4, 232), B.CF(ctx, 0, GROUND_Y - 2, -6), opts.Color or th.Ground, opts.Mat or th.GroundMat)
	B.Part(ctx, "Ground", "CampGround", Vector3.new(170, 4, 92), B.CF(ctx, 0, GROUND_Y - 2, 150), opts.CampColor or th.Ground, opts.CampMat or th.GroundMat)
	-- edge berms keep everyone inside; backdrop blocks hide the void
	local edge = opts.EdgeColor or (th.Ground:Lerp(Color3.new(0, 0, 0), 0.25))
	for _, e in { { -62, -116, 104, 6 }, { 62, -116, 104, 6 }, { -113, 0, 6, 240 }, { 113, 0, 6, 240 } } do
		B.Part(ctx, "Boundary", "Berm", Vector3.new(e[3], 8, e[4]), B.CF(ctx, e[1], GROUND_Y + 2, e[2]), edge, th.GroundMat)
	end
	for _, e in { { -88, 150, 6, 96 }, { 88, 150, 6, 96 }, { 0, 199, 180, 6 } } do
		B.Part(ctx, "Boundary", "Berm", Vector3.new(e[3], 8, e[4]), B.CF(ctx, e[1], GROUND_Y + 2, e[2]), edge, th.GroundMat)
	end
	-- outer silhouettes (distant terrain), deterministic
	local r = Random.new(ctx.Seed + 1)
	for k = 1, 26 do
		local a = k / 26 * math.pi * 2
		local d = 170 + r:NextNumber() * 30
		local x, z = math.cos(a) * d, math.sin(a) * d * 1.15 + 30
		local h = opts.SilhouetteH or (14 + r:NextNumber() * 22)
		B.Part(ctx, "Boundary", "Silhouette", Vector3.new(30 + r:NextNumber() * 30, h, 20 + r:NextNumber() * 20), B.CF(ctx, x, GROUND_Y + h / 2 - 1, z, r:NextNumber() * 90),
			opts.SilhouetteColor or Color3.fromRGB(96, 104, 118), Enum.Material.Concrete)
	end
end
function B.Road(ctx, a: Vector2, b: Vector2, width, opts)
	opts = opts or {}
	local d = b - a
	local len = d.Magnitude
	local mid = (a + b) / 2
	local yaw = math.deg(math.atan2(d.X, d.Y))
	return B.Part(ctx, "Ground", opts.Name or "Road", Vector3.new(width, 0.2, len + width * 0.5), B.CF(ctx, mid.X, GROUND_Y + 0.1, mid.Y, yaw),
		opts.Color or ctx.Theme.Road, opts.Mat or ctx.Theme.RoadMat)
end
function B.Patch(ctx, x, z, sx, sz, color, mat, yaw)
	return B.Part(ctx, "Ground", "Patch", Vector3.new(sx, 0.16, sz), B.CF(ctx, x, GROUND_Y + 0.08, z, yaw), color, mat)
end

-- ---------- buildings ----------
-- style: "Block" (city), "Paris", "Ruin", "Izba" (log house), "Mud" (desert), "Farm" (stone farmhouse),
--        "Hut" (pacific nipa hut), "Bunker" (concrete), "Factory", "Church"
local STY = {
	Block  = { wall = Color3.fromRGB(176, 164, 138), mat = Enum.Material.Concrete, roof = Color3.fromRGB(90, 88, 86), win = true, floors = 3 },
	Paris  = { wall = Color3.fromRGB(214, 198, 168), mat = Enum.Material.Limestone, roof = Color3.fromRGB(92, 98, 110), win = true, floors = 4, mansard = true },
	Ruin   = { wall = Color3.fromRGB(150, 110, 92), mat = Enum.Material.Brick, roof = nil, win = true, floors = 3, ruin = true },
	Izba   = { wall = Color3.fromRGB(110, 82, 56), mat = Enum.Material.WoodPlanks, roof = Color3.fromRGB(80, 74, 66), win = true, floors = 1, gable = true },
	Mud    = { wall = Color3.fromRGB(200, 170, 124), mat = Enum.Material.Sandstone, roof = nil, win = true, floors = 1, flat = true },
	Farm   = { wall = Color3.fromRGB(170, 160, 140), mat = Enum.Material.Cobblestone, roof = Color3.fromRGB(120, 70, 52), win = true, floors = 2, gable = true },
	Hut    = { wall = Color3.fromRGB(150, 126, 82), mat = Enum.Material.Fabric, roof = Color3.fromRGB(176, 150, 92), win = false, floors = 1, gable = true, stilts = true },
	Bunker = { wall = Color3.fromRGB(140, 138, 128), mat = Enum.Material.Concrete, roof = nil, win = false, floors = 1, bunker = true },
	Factory= { wall = Color3.fromRGB(128, 92, 76), mat = Enum.Material.Brick, roof = Color3.fromRGB(70, 70, 72), win = true, floors = 2, chimney = true },
	Brick  = { wall = Color3.fromRGB(146, 96, 80), mat = Enum.Material.Brick, roof = Color3.fromRGB(70, 66, 64), win = true, floors = 3, gable = true },
}
B.STY = STY
function B.Building(ctx, x, z, sx, sz, yaw, style, opts)
	opts = opts or {}
	local st = STY[style] or STY.Block
	local m = Instance.new("Model"); m.Name = opts.Name or (style .. "_" .. #ctx.Buildings:GetChildren())
	local floors = opts.Floors or st.floors
	local h = floors * 4.2
	if st.bunker then h = 3.4 end
	local base = B.CF(ctx, x, GROUND_Y, z, yaw)
	local wall = opts.Color or st.wall
	local function p(name, size, cf, color, mat, shape, class)
		local q = B.Part(ctx, m, name, size, cf, color, mat, shape, class); return q
	end
	if st.stilts then
		for _, cx in { -1, 1 } do for _, cz in { -1, 1 } do p("Stilt", Vector3.new(0.4, 1.6, 0.4), base * CFrame.new(cx * (sx / 2 - 0.3), 0.8, cz * (sz / 2 - 0.3)), Color3.fromRGB(96, 74, 50), Enum.Material.Wood) end end
		p("Floor", Vector3.new(sx, 0.4, sz), base * CFrame.new(0, 1.8, 0), Color3.fromRGB(120, 96, 62), Enum.Material.WoodPlanks)
		p("Body", Vector3.new(sx, 3, sz), base * CFrame.new(0, 3.5, 0), wall, st.mat)
		h = 5
	elseif st.ruin then
		-- broken shell: walls of uneven height, gaps, rubble heap inside
		local r = Random.new(math.floor(x * 13 + z * 7))
		local segs = math.max(2, math.floor(sx / 5))
		for side = 0, 3 do
			local len = (side % 2 == 0) and sx or sz
			local n = math.max(2, math.floor(len / 5))
			for k = 0, n - 1 do
				if r:NextNumber() > 0.18 then
					local hh = h * (0.35 + r:NextNumber() * 0.65)
					local seg = len / n
					local off = -len / 2 + seg * (k + 0.5)
					local cf
					if side == 0 then cf = base * CFrame.new(off, hh / 2, -sz / 2 + 0.5)
					elseif side == 1 then cf = base * CFrame.new(sx / 2 - 0.5, hh / 2, off)
					elseif side == 2 then cf = base * CFrame.new(off, hh / 2, sz / 2 - 0.5)
					else cf = base * CFrame.new(-sx / 2 + 0.5, hh / 2, off) end
					local size = (side % 2 == 0) and Vector3.new(seg + 0.02, hh, 1) or Vector3.new(1, hh, seg + 0.02)
					p("Wall", size, cf, wall, st.mat)
				end
			end
		end
		p("Rubble", Vector3.new(sx * 0.8, 2.2, sz * 0.7), base * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(4)), wall:Lerp(Color3.fromRGB(90, 84, 78), 0.4), Enum.Material.Slate, nil, "WedgePart")
		p("Rubble", Vector3.new(sx * 0.6, 1.6, sz * 0.5), base * CFrame.new(sx * 0.1, 0.5, sz * 0.1) * CFrame.Angles(0, math.rad(180), 0), wall:Lerp(Color3.fromRGB(90, 84, 78), 0.5), Enum.Material.Slate, nil, "WedgePart")
	elseif st.bunker then
		p("Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), wall, st.mat)
		p("Roof", Vector3.new(sx + 1.2, 0.8, sz + 1.2), base * CFrame.new(0, h + 0.4, 0), wall:Lerp(Color3.new(0, 0, 0), 0.1), st.mat)
		p("Slit", Vector3.new(sx * 0.6, 0.45, 0.2), base * CFrame.new(0, h * 0.62, -sz / 2 - 0.05), Color3.fromRGB(16, 16, 16), Enum.Material.SmoothPlastic)
		-- earth banked up the sides
		for _, s in { -1, 1 } do p("Berm", Vector3.new(2.4, h * 0.8, sz + 1), base * CFrame.new(s * (sx / 2 + 1.0), h * 0.4, 0) * CFrame.Angles(0, s > 0 and 0 or math.rad(180), 0), ctx.Theme.Ground:Lerp(Color3.new(0, 0, 0), 0.15), ctx.Theme.GroundMat, nil, "WedgePart") end
	else
		p("Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), wall, st.mat)
		p("Plinth", Vector3.new(sx + 0.4, 0.8, sz + 0.4), base * CFrame.new(0, 0.4, 0), wall:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Concrete)
		if st.flat then
			p("Parapet", Vector3.new(sx + 0.3, 0.6, sz + 0.3), base * CFrame.new(0, h + 0.3, 0), wall:Lerp(Color3.new(1, 1, 1), 0.08), st.mat)
		elseif st.mansard then
			p("Mansard", Vector3.new(sx - 1, 2.6, sz - 1), base * CFrame.new(0, h + 1.3, 0), st.roof, Enum.Material.Slate)
			p("Cornice", Vector3.new(sx + 0.6, 0.4, sz + 0.6), base * CFrame.new(0, h, 0), wall:Lerp(Color3.new(1, 1, 1), 0.15), st.mat)
		elseif st.gable then
			local rh = math.min(sx, sz) * 0.45
			local along = sx >= sz
			for s = -1, 1, 2 do
				local cf = along and base * CFrame.new(0, h + rh / 2, s * sz / 4) * CFrame.Angles(0, s > 0 and 0 or math.rad(180), 0)
					or base * CFrame.new(s * sx / 4, h + rh / 2, 0) * CFrame.Angles(0, s > 0 and math.rad(90) or math.rad(-90), 0)
				p("Roof", along and Vector3.new(sx + 0.8, rh, sz / 2 + 0.4) or Vector3.new(sz + 0.8, rh, sx / 2 + 0.4), cf, st.roof, Enum.Material.Slate, nil, "WedgePart")
			end
		else
			p("Roof", Vector3.new(sx + 0.3, 0.5, sz + 0.3), base * CFrame.new(0, h + 0.25, 0), st.roof, Enum.Material.Slate)
		end
		if st.chimney then p("Chimney", Vector3.new(2, h * 2.2, 2), base * CFrame.new(sx / 2 - 2, h * 1.1, sz / 2 - 2), Color3.fromRGB(120, 70, 56), Enum.Material.Brick) end
		-- window rows (dark panes with taped crosses on the long faces)
		if st.win then
			for f = 0, floors - 1 do
				local y = f * 4.2 + 2.4
				for _, side in { -1, 1 } do
					local n = math.max(1, math.floor(sx / 4))
					for k = 0, n - 1 do
						local off = -sx / 2 + (k + 0.5) * sx / n
						p("Pane", Vector3.new(1.3, 1.8, 0.1), base * CFrame.new(off, y, side * (sz / 2 + 0.03)), Color3.fromRGB(34, 40, 46), Enum.Material.Glass)
					end
					local n2 = math.max(1, math.floor(sz / 4))
					for k = 0, n2 - 1 do
						local off = -sz / 2 + (k + 0.5) * sz / n2
						p("Pane", Vector3.new(0.1, 1.8, 1.3), base * CFrame.new(side * (sx / 2 + 0.03), y, off), Color3.fromRGB(34, 40, 46), Enum.Material.Glass)
					end
				end
			end
			p("Door", Vector3.new(1.6, 2.6, 0.12), base * CFrame.new(0, 1.3 + 0.8, -sz / 2 - 0.05), Color3.fromRGB(70, 52, 36), Enum.Material.Wood)
		end
	end
	for _, q in m:GetDescendants() do if q:IsA("BasePart") and (q.Name == "Pane" or q.Name == "Door") then q.CanCollide = false; q.CanQuery = false end end
	m.Parent = ctx.Buildings
	return m
end

-- ---------- cover & obstacles ----------
function B.Sandbags(ctx, x, z, len, yaw, h)
	local m = Instance.new("Model"); m.Name = "Sandbags"
	B.Part(ctx, m, "Bags", Vector3.new(len, h or 1.6, 1.4), B.CF(ctx, x, GROUND_Y + (h or 1.6) / 2, z, yaw), Color3.fromRGB(150, 138, 104), Enum.Material.Fabric)
	B.Part(ctx, m, "Top", Vector3.new(len - 0.3, 0.3, 1.0), B.CF(ctx, x, GROUND_Y + (h or 1.6) + 0.15, z, yaw), Color3.fromRGB(162, 150, 114), Enum.Material.Fabric)
	m.Parent = ctx.Barricades
	return m
end
function B.Hedgehog(ctx, x, z, yaw)
	local m = Instance.new("Model"); m.Name = "Hedgehog"
	local c = B.CF(ctx, x, GROUND_Y + 1.1, z, yaw)
	for k, a in { { 45, 0, 0 }, { 0, 0, 45 }, { 0, 90, 45 } } do
		B.Part(ctx, m, "Beam", Vector3.new(0.35, 3.2, 0.35), c * CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3])), Color3.fromRGB(96, 70, 52), Enum.Material.CorrodedMetal)
	end
	m.Parent = ctx.Barricades
	return m
end
function B.Wire(ctx, x, z, len, yaw)
	local m = Instance.new("Model"); m.Name = "Wire"
	local c = B.CF(ctx, x, GROUND_Y, z, yaw)
	for k = 0, math.floor(len / 2) do
		B.Part(ctx, m, "Post", Vector3.new(0.15, 1.4, 0.15), c * CFrame.new(-len / 2 + k * 2, 0.7, 0), Color3.fromRGB(80, 64, 46), Enum.Material.Wood).CanCollide = false
	end
	local w = B.Part(ctx, m, "Strand", Vector3.new(len, 0.05, 0.05), c * CFrame.new(0, 1.0, 0), Color3.fromRGB(70, 70, 70), Enum.Material.Metal); w.CanCollide = false
	m.Parent = ctx.Props
	return m
end
function B.Logs(ctx, x, z, len, yaw)
	local m = Instance.new("Model"); m.Name = "LogWall"
	for k = 0, 2 do
		B.Part(ctx, m, "Log", Vector3.new(len, 0.7, 0.7), B.CF(ctx, x, GROUND_Y + 0.35 + k * 0.62, z, yaw) * CFrame.Angles(0, 0, 0), Color3.fromRGB(104, 80, 54), Enum.Material.Wood, Enum.PartType.Cylinder)
	end
	m.Parent = ctx.Barricades
	return m
end
-- trench / foxhole line: a low sandbag lip plus FirePoints behind it
function B.FirePoint(ctx, x, z, faceX, faceZ, kind)
	local p = B.Part(ctx, "FirePoints", "FirePoint", Vector3.new(1, 0.2, 1), CFrame.lookAt(W(ctx, Vector3.new(x, GROUND_Y + 0.1, z)), W(ctx, Vector3.new(faceX, GROUND_Y + 0.1, faceZ))))
	p.Transparency = 1; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	if kind then p:SetAttribute("Kind", kind) end
	return p
end
function B.Foxhole(ctx, x, z, faceX, faceZ)
	local dir = Vector3.new(faceX - x, 0, faceZ - z).Unit
	local yaw = math.deg(math.atan2(-dir.X, -dir.Z))
	B.Sandbags(ctx, x + dir.X * 1.3, z + dir.Z * 1.3, 2.6, yaw, 1.2)
	B.FirePoint(ctx, x, z, faceX, faceZ, "Barricade")
end

-- ---------- vegetation / props ----------
function B.Tree(ctx, x, z, kind, scale)
	scale = scale or 1
	local m = Instance.new("Model"); m.Name = "Tree"
	local trunkCol, leaf = Color3.fromRGB(86, 64, 44), Color3.fromRGB(58, 92, 46)
	if kind == "Palm" then
		local h = 11 * scale
		B.Part(ctx, m, "Trunk", Vector3.new(0.7, h, 0.7), B.CF(ctx, x, GROUND_Y + h / 2, z) * CFrame.Angles(math.rad(6), 0, math.rad(4)), Color3.fromRGB(122, 100, 70), Enum.Material.Wood)
		for k = 0, 5 do
			local a = k * 60
			B.Part(ctx, m, "Frond", Vector3.new(0.3, 0.15, 4.2 * scale), B.CF(ctx, x, GROUND_Y + h, z, a) * CFrame.new(0, 0, -1.8 * scale) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(70, 120, 52), Enum.Material.Grass)
		end
	elseif kind == "Pine" or kind == "SnowPine" then
		local h = 12 * scale
		B.Part(ctx, m, "Trunk", Vector3.new(0.8, h * 0.5, 0.8), B.CF(ctx, x, GROUND_Y + h * 0.25, z), trunkCol, Enum.Material.Wood)
		for k = 0, 2 do
			local s = (5 - k * 1.4) * scale
			local c = kind == "SnowPine" and Color3.fromRGB(70, 92, 74):Lerp(Color3.new(1, 1, 1), 0.25 + k * 0.1) or Color3.fromRGB(44, 74, 46)
			B.Part(ctx, m, "Crown", Vector3.new(s, h * 0.32, s), B.CF(ctx, x, GROUND_Y + h * (0.35 + k * 0.22), z, k * 30) * CFrame.Angles(0, 0, 0), c, Enum.Material.Grass, nil, "Part")
		end
	elseif kind == "Birch" then
		local h = 10 * scale
		B.Part(ctx, m, "Trunk", Vector3.new(0.5, h, 0.5), B.CF(ctx, x, GROUND_Y + h / 2, z), Color3.fromRGB(226, 222, 212), Enum.Material.Wood)
		B.Part(ctx, m, "Crown", Vector3.new(4 * scale, 4 * scale, 4 * scale), B.CF(ctx, x, GROUND_Y + h, z), Color3.fromRGB(150, 140, 110), Enum.Material.Grass, Enum.PartType.Ball)
	elseif kind == "Dead" then
		local h = 8 * scale
		B.Part(ctx, m, "Trunk", Vector3.new(0.6, h, 0.6), B.CF(ctx, x, GROUND_Y + h / 2, z), Color3.fromRGB(56, 48, 40), Enum.Material.Wood)
		B.Part(ctx, m, "Branch", Vector3.new(0.3, 3, 0.3), B.CF(ctx, x + 0.8, GROUND_Y + h * 0.8, z) * CFrame.Angles(0, 0, math.rad(-40)), Color3.fromRGB(56, 48, 40), Enum.Material.Wood)
	else
		local h = 8 * scale
		B.Part(ctx, m, "Trunk", Vector3.new(0.8, h, 0.8), B.CF(ctx, x, GROUND_Y + h / 2, z), trunkCol, Enum.Material.Wood)
		B.Part(ctx, m, "Crown", Vector3.new(6 * scale, 5 * scale, 6 * scale), B.CF(ctx, x, GROUND_Y + h + 1, z), leaf, Enum.Material.Grass, Enum.PartType.Ball)
	end
	-- trunks stop tanks; crowns don't
	for _, q in m:GetChildren() do if q.Name ~= "Trunk" then q.CanCollide = false end end
	m.Parent = ctx.Props
	return m
end
-- a hedgerow (bocage): earth bank + bushes; tanks can't cross it, only gaps
function B.Hedge(ctx, a: Vector2, b: Vector2)
	local d = b - a; local len = d.Magnitude; local mid = (a + b) / 2
	local yaw = math.deg(math.atan2(d.X, d.Y))
	local m = Instance.new("Model"); m.Name = "Hedgerow"
	B.Part(ctx, m, "Bank", Vector3.new(2.6, 2.2, len), B.CF(ctx, mid.X, GROUND_Y + 1.1, mid.Y, yaw), Color3.fromRGB(96, 80, 58), Enum.Material.Ground)
	local r = Random.new(math.floor(a.X * 3 + b.Y * 5))
	for k = 0, math.floor(len / 3) do
		local t = (k + 0.5) / (math.floor(len / 3) + 1)
		local p = a + d * t
		local s = 3 + r:NextNumber() * 1.6
		local bush = B.Part(ctx, m, "Bush", Vector3.new(s, s, s), B.CF(ctx, p.X, GROUND_Y + 2.6, p.Y), Color3.fromRGB(52, 86, 40):Lerp(Color3.fromRGB(80, 110, 50), r:NextNumber()), Enum.Material.Grass, Enum.PartType.Ball)
		bush.CanCollide = false
	end
	m.Parent = ctx.Buildings
	m:SetAttribute("Hedge", true)
	return m
end
function B.Crater(ctx, x, z, r)
	B.Part(ctx, "Ground", "Crater", Vector3.new(0.2, r * 2, r * 2), B.CF(ctx, x, GROUND_Y + 0.02, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(60, 52, 44), Enum.Material.Ground, Enum.PartType.Cylinder)
end
function B.Wreck(ctx, x, z, yaw, color)
	local m = Instance.new("Model"); m.Name = "Wreck"
	local c = B.CF(ctx, x, GROUND_Y, z, yaw)
	B.Part(ctx, m, "Hull", Vector3.new(3.6, 1.6, 7), c * CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, math.rad(4)), color or Color3.fromRGB(46, 44, 40), Enum.Material.CorrodedMetal)
	B.Part(ctx, m, "Turret", Vector3.new(2.2, 1.0, 2.4), c * CFrame.new(0.6, 2.2, 0.4) * CFrame.Angles(0, math.rad(30), math.rad(-12)), color or Color3.fromRGB(46, 44, 40), Enum.Material.CorrodedMetal)
	m.Parent = ctx.Barricades
	return m
end

-- ---------- zones ----------
function B.Zone(ctx, id, name, x, z, opts)
	opts = opts or {}
	table.insert(ctx.ZoneList, { id = id, name = name, x = x, z = z, home = opts.home or false, troops = opts.troops })
end
local function zoneModel(ctx, i, zd)
	local m = Instance.new("Model"); m.Name = "Zone_" .. i
	m:SetAttribute("Index", i); m:SetAttribute("Id", zd.id); m:SetAttribute("DisplayName", zd.name)
	m:SetAttribute("Home", zd.home); m:SetAttribute("Owner", zd.home and "Allied" or "Axis"); m:SetAttribute("Capture", zd.home and 1 or 0)
	local base = ctx.O + Vector3.new(zd.x, GROUND_Y, zd.z)
	local anchor = B.Part(ctx, m, "Anchor", Vector3.new(1, 1, 1), CFrame.new(base)); anchor.Transparency = 1; anchor.CanCollide = false; anchor.CanQuery = false
	if not zd.home then
		local RED = Color3.fromRGB(176, 42, 36)
		local pole = B.Part(ctx, m, "Pole", Vector3.new(10, 0.3, 0.3), CFrame.new(base + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 70, 50), Enum.Material.Wood, Enum.PartType.Cylinder)
		local flag = B.Part(ctx, m, "Flag", Vector3.new(3.2, 2, 0.08), CFrame.new(base + Vector3.new(1.75, 8.8, 0)), RED, Enum.Material.Fabric)
		local foot = B.Part(ctx, m, "Foot", Vector3.new(0.2, 6, 6), CFrame.new(base + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)), RED, Enum.Material.Neon, Enum.PartType.Cylinder)
		foot.Transparency = 0.55
		for _, q in { pole, flag, foot } do q.CanCollide = false; q.CanQuery = false end
		local bb = Instance.new("BillboardGui"); bb.Name = "Label"; bb.Size = UDim2.fromOffset(180, 40); bb.StudsOffset = Vector3.new(0, 11.5, 0)
		bb.MaxDistance = 220; bb.AlwaysOnTop = false; bb.Parent = anchor
		local t = Instance.new("TextLabel"); t.Name = "Text"; t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBold
		t.TextScaled = true; t.TextColor3 = Color3.fromRGB(240, 235, 220); t.TextStrokeTransparency = 0.4; t.Text = zd.name ~= "" and zd.name or ""; t.Parent = bb
	end
	m.PrimaryPart = anchor
	m.Parent = ctx.Zones
	return m
end

-- ---------- camp ----------
function B.Camp(ctx, opts)
	opts = opts or {}
	local Z = ctx.Zones
	local function marker(name, size, cf)
		local p = B.Part(ctx, Z, name, size, cf); p.Transparency = 1; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		return p
	end
	marker("BaseCampArea", Vector3.new(160, 40, 80), B.CF(ctx, 0, 20, 146))
	marker("RallyPoint", Vector3.new(1, 1, 1), B.CF(ctx, 0, GROUND_Y + 0.2, 100))
	marker("CampAssembly", Vector3.new(1, 1, 1), B.CF(ctx, 0, GROUND_Y + 0.2, 134))
	marker("Entry", Vector3.new(4, 1, 4), B.CF(ctx, 0, GROUND_Y + 0.6, 156))
	B.Road(ctx, Vector2.new(0, 170), Vector2.new(0, 95), 18, { Name = "CampRoad" })
	if not opts.NoTents then
		for k = -2, 2 do
			if k ~= 0 then
				local tx = k * 22
				local tent = Instance.new("Model"); tent.Name = "Tent"
				for s = -1, 1, 2 do
					B.Part(ctx, tent, "Canvas", Vector3.new(7, 3.2, 3.6), B.CF(ctx, tx, GROUND_Y + 1.6, 172 + s * 1.8) * CFrame.Angles(0, s > 0 and 0 or math.rad(180), 0), opts.TentColor or Color3.fromRGB(110, 112, 80), Enum.Material.Fabric, nil, "WedgePart")
				end
				tent.Parent = ctx.Props
			end
		end
		for k = 1, 6 do B.Part(ctx, "Props", "Crate", Vector3.new(2, 1.6, 2), B.CF(ctx, -40 + k * 2.4, GROUND_Y + 0.8, 120 + (k % 2) * 2.5, k * 13), Color3.fromRGB(110, 90, 60), Enum.Material.WoodPlanks) end
	end
	table.insert(ctx.ZoneList, 1, { id = "Camp", name = opts.Name or "Staging Camp", x = 0, z = 134, home = true })
end

-- ---------- bake ----------
function B.Finish(ctx, opts)
	opts = opts or {}
	-- zone models
	for i, zd in ctx.ZoneList do zoneModel(ctx, i, zd) end
	-- map grid: home zone = camp (z > 102), others = nearest flag inside the battle rectangle
	local CH = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
	local CELL, X0L, Z0L, COLS, ROWS = 4, -100, -112, 51, 76
	local grid = {}
	for r = 1, ROWS do
		local row = {}
		for c = 1, COLS do
			local x = X0L + (c - 0.5) * CELL
			local z = Z0L + (r - 0.5) * CELL
			local v = "."
			if z > 102 then
				if z < 186 and math.abs(x) < 84 then v = "A" end
			elseif z > -110 and math.abs(x) < 102 then
				local best, bd
				for i, zd in ctx.ZoneList do
					if not zd.home then
						local d = (x - zd.x) ^ 2 + (z - zd.z) ^ 2
						if not bd or d < bd then best, bd = i, d end
					end
				end
				v = CH:sub(best, best)
			end
			row[c] = v
		end
		grid[r] = table.concat(row)
	end
	-- adjacency from the grid
	local idx = {}; for i = 1, #CH do idx[CH:sub(i, i)] = i end
	local seen, adj = {}, {}
	for r = 1, ROWS do for c = 1, COLS do
		local a = idx[grid[r]:sub(c, c)]
		if a then
			for _, d in { { 0, 1 }, { 1, 0 } } do
				local rr, cc = r + d[1], c + d[2]
				local b = grid[rr] and idx[grid[rr]:sub(cc, cc)]
				if b and b ~= a then
					local k = math.min(a, b) .. "," .. math.max(a, b)
					if not seen[k] then seen[k] = true; table.insert(adj, "{" .. math.min(a, b) .. "," .. math.max(a, b) .. "}") end
				end
			end
		end
	end end
	-- the camp only opens onto the zone(s) touching its mouth (grid adjacency handles it)
	local L = { "-- " .. ctx.Def.Name .. " map data (baked by AreaBuilder). Grid cell = 4 studs; char index into CH = zone index; '.' = off-map.", "return {" }
	table.insert(L, string.format('CH = "%s",', CH))
	table.insert(L, string.format("CELL = %d, X0 = %d, Z0 = %d, COLS = %d, ROWS = %d,", CELL, ctx.O.X + X0L, ctx.O.Z + Z0L, COLS, ROWS))
	table.insert(L, "Grid = {")
	for r, row in grid do table.insert(L, '\t"' .. row .. '"' .. (r < ROWS and "," or "")) end
	table.insert(L, "},\nZones = {")
	for i, zd in ctx.ZoneList do
		local tr = zd.troops and (", troops = " .. zd.troops) or ""
		table.insert(L, string.format('\t{ id = "%s", name = "%s", x = %.1f, y = %.2f, z = %.1f, home = %s%s }%s', zd.id, zd.name, ctx.O.X + zd.x, GROUND_Y + 0.1, ctx.O.Z + zd.z, tostring(zd.home), tr, i < #ctx.ZoneList and "," or ""))
	end
	table.insert(L, "},")
	table.insert(L, "Adjacent = { " .. table.concat(adj, ", ") .. " },")
	table.insert(L, "Buildings = {")
	local blist = {}
	for _, b in ctx.Buildings:GetChildren() do
		if b:IsA("Model") then
			local cf, size = b:GetBoundingBox()
			local _, ry = cf:ToOrientation()
			table.insert(blist, string.format('\t{%.1f,%.1f,%.1f,%.1f,%.3f,"%s"}', cf.X, cf.Z, size.X, size.Z, ry, b.Name))
		end
	end
	table.insert(L, table.concat(blist, ",\n"))
	table.insert(L, "},\n}")
	local maps = game.ReplicatedStorage.Squads.Maps
	local mod = maps:FindFirstChild(ctx.Id) or Instance.new("ModuleScript")
	mod.Name = ctx.Id; mod.Source = table.concat(L, "\n"); mod.Parent = maps
	-- tank path-finder no-go volumes over buildings (and anything listed in opts.NoGo)
	local function vol(name, cf, size, label)
		local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanQuery = true; p.CanTouch = false
		p.Transparency = 1; p.CFrame = cf; p.Size = size; p.CollisionGroup = "NoGoVolume"
		local pm = Instance.new("PathfindingModifier"); pm.Label = label or "TankNoGo"; pm.Parent = p
		p.Parent = ctx.TankNoGo
	end
	for _, b in ctx.Buildings:GetChildren() do
		if b:IsA("Model") then
			local cf, size = b:GetBoundingBox()
			vol("B_" .. b.Name, CFrame.new(cf.Position.X, 6, cf.Position.Z) * cf.Rotation, Vector3.new(size.X + 5, 12, size.Z + 5))
		end
	end
	-- hand-placed no-go volumes (swamps, creeks, rivers, moats) only steer the path-finder once they carry a
	-- modifier: water you can't drive through is TankRiver (never routed over), mire is TankNoGo (avoided)
	for _, q in ctx.TankNoGo:GetChildren() do
		if q:IsA("BasePart") and not q:FindFirstChildOfClass("PathfindingModifier") then
			local wet = q.Name == "River" or q.Name == "Creek" or q.Name == "Moat" or q.Name == "Sea" or q.Name == "Harbour"
			local pm = Instance.new("PathfindingModifier"); pm.Label = wet and "TankRiver" or "TankNoGo"; pm.Parent = q
			q.CanQuery = true; q.CanCollide = false; q.CollisionGroup = "NoGoVolume"
		end
	end
	for _, w in opts.Water or {} do vol("Water", B.CF(ctx, w[1], 2.5, w[2]), Vector3.new(w[3], 5, w[4]), "TankRiver") end
	-- exit gate on the north edge
	GateBuilder.Build(ctx.F, B.CF(ctx, opts.GateX or 0, GROUND_Y, -113, 0), ctx.Theme.Gate, 16)
	return ctx
end
return B

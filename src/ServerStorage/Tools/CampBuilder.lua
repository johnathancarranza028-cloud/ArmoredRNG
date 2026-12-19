--[[
	CampBuilder — turns a bare staging camp into a lived-in base camp (the safe zone where players spawn),
	like Leningrad's: wire fence and pickets, gun pits flanking the way out, a watchtower, a motor pool under
	camouflage netting, a repair bay with an A-frame gantry, a command tent with a radio mast, ammunition and
	fuel dumps, the nation's flag and a SAFE ZONE sign. Themed per front (palette, palms / snow / ruins).
	The middle of the camp (|x| < 34) and the road stay clear so the platoon can form up and roll out.
	C.Build(id) -> parts placed. Rebuilds BaseCamp.CampDetail each run; leaves Leningrad's hand-built camp alone.
]]
local C = {}
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local GY = 4

local NATION = {
	US      = { veh = Color3.fromRGB(86, 92, 58),  flag = "US" },
	USSR    = { veh = Color3.fromRGB(76, 92, 52),  flag = "USSR" },
	Germany = { veh = Color3.fromRGB(92, 96, 96),  flag = "Germany" },
	Japan   = { veh = Color3.fromRGB(104, 100, 66), flag = "Japan" },
	UK      = { veh = Color3.fromRGB(84, 84, 62), flag = "UK" },
}
local THEME = {
	Beach    = { canvas = Color3.fromRGB(150, 140, 100), pad = Color3.fromRGB(150, 132, 100), padMat = Enum.Material.WoodPlanks, net = Color3.fromRGB(96, 104, 60), extra = "Palms" },
	City     = { canvas = Color3.fromRGB(104, 106, 92),  pad = Color3.fromRGB(120, 118, 112), padMat = Enum.Material.Concrete, net = Color3.fromRGB(86, 90, 80), extra = "Ruins" },
	Ruins    = { canvas = Color3.fromRGB(110, 104, 88),  pad = Color3.fromRGB(110, 104, 96), padMat = Enum.Material.Concrete, net = Color3.fromRGB(96, 90, 76), extra = "Ruins" },
	Snow     = { canvas = Color3.fromRGB(206, 206, 200), pad = Color3.fromRGB(150, 140, 120), padMat = Enum.Material.WoodPlanks, net = Color3.fromRGB(220, 224, 228), extra = "Snow" },
	SnowTown = { canvas = Color3.fromRGB(200, 200, 194), pad = Color3.fromRGB(130, 128, 122), padMat = Enum.Material.Concrete, net = Color3.fromRGB(214, 218, 222), extra = "Snow" },
	Forest   = { canvas = Color3.fromRGB(196, 198, 192), pad = Color3.fromRGB(140, 128, 106), padMat = Enum.Material.WoodPlanks, net = Color3.fromRGB(70, 90, 64), extra = "Snow" },
	Desert   = { canvas = Color3.fromRGB(184, 162, 118), pad = Color3.fromRGB(176, 152, 110), padMat = Enum.Material.Sandstone, net = Color3.fromRGB(186, 160, 112), extra = "Palms" },
	Steppe   = { canvas = Color3.fromRGB(116, 116, 82),  pad = Color3.fromRGB(126, 112, 84), padMat = Enum.Material.WoodPlanks, net = Color3.fromRGB(90, 104, 62), extra = nil },
	Jungle   = { canvas = Color3.fromRGB(110, 108, 74),  pad = Color3.fromRGB(116, 98, 72), padMat = Enum.Material.WoodPlanks, net = Color3.fromRGB(70, 92, 48), extra = "Palms" },
	Ash      = { canvas = Color3.fromRGB(120, 114, 92),  pad = Color3.fromRGB(96, 90, 82), padMat = Enum.Material.WoodPlanks, net = Color3.fromRGB(92, 88, 76), extra = nil },
	Bocage   = { canvas = Color3.fromRGB(112, 114, 80),  pad = Color3.fromRGB(122, 110, 84), padMat = Enum.Material.WoodPlanks, net = Color3.fromRGB(80, 100, 58), extra = "Hedges" },
}

function C.Build(id)
	if id == "Leningrad" then return 0 end
	local def = Defs.Get(id)
	local A = workspace.Areas:FindFirstChild(id)
	if not A or not def then return 0 end
	local O = def.Origin
	local th = THEME[def.Theme] or THEME.Steppe
	local nat = NATION[def.Player] or NATION.US
	local holder = A:FindFirstChild("BaseCamp") or Instance.new("Folder")
	holder.Name = "BaseCamp"; holder.Parent = A
	local old = holder:FindFirstChild("CampDetail"); if old then old:Destroy() end
	local F = Instance.new("Folder"); F.Name = "CampDetail"; F.Parent = holder
	local r = Random.new(#id * 331 + 17)
	local n = 0
	local function cf(x, y, z, yaw) return CFrame.new(O + Vector3.new(x, y, z)) * CFrame.Angles(0, math.rad(yaw or 0), 0) end
	local function P(parent, name, size, c, col, mat, opts)
		opts = opts or {}
		local p = Instance.new(opts.Class or "Part"); p.Name = name; p.Size = size; p.CFrame = c; p.Color = col
		p.Material = mat or Enum.Material.SmoothPlastic; p.Anchored = true; p.TopSurface = 0; p.BottomSurface = 0
		p.CanCollide = opts.Collide == true; p.CanTouch = false; p.CanQuery = opts.Collide == true
		p.CastShadow = math.max(size.X, size.Y, size.Z) >= 3 and opts.Shadow ~= false
		if opts.Shape then p.Shape = opts.Shape end
		if opts.T then p.Transparency = opts.T end
		p.Parent = parent; n += 1
		return p
	end
	local function model(name) local m = Instance.new("Model"); m.Name = name; m.Parent = F; return m end
	local WOOD, STEEL, SAND = Color3.fromRGB(104, 80, 56), Color3.fromRGB(66, 68, 66), Color3.fromRGB(150, 136, 100)

	local fence = model("Fence")
	local function wireRun(x1, z1, x2, z2)
		local a, b = Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z2)
		local len = (b - a).Magnitude
		local steps = math.floor(len / 6)
		local yaw = math.deg(math.atan2(b.X - a.X, b.Z - a.Z))
		for k = 0, steps do
			local p = a + (b - a) * (k / steps)
			P(fence, "Picket", Vector3.new(0.25, 2.6, 0.25), cf(p.X, GY + 1.3, p.Z) * CFrame.Angles(math.rad(r:NextNumber(-4, 4)), 0, math.rad(r:NextNumber(-4, 4))), WOOD, Enum.Material.Wood)
		end
		local mid = (a + b) / 2
		for _, h in { 1.0, 1.9 } do P(fence, "Wire", Vector3.new(0.05, 0.05, len), cf(mid.X, GY + h, mid.Z, yaw), Color3.fromRGB(70, 66, 60), Enum.Material.Metal) end
	end
	wireRun(-83, 112, -83, 192); wireRun(83, 112, 83, 192); wireRun(-83, 192, 83, 192)
	for _, s in { -1, 1 } do
		for x = 48, 80, 4 do
			P(fence, "Coil", Vector3.new(1.6, 1.4, 1.4), cf(s * x, GY + 0.7, 108) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(80, 74, 66), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder, T = 0.55 })
		end
	end

	local function gunPit(x, z, face)
		local m = model("GunPit")
		for k = -3, 3 do
			local a = math.rad(face + k * 26)
			local c = cf(x, GY, z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -3.2)
			P(m, "Bags", Vector3.new(2.6, 0.7, 1.1), c * CFrame.new(0, 0.35, 0), SAND:Lerp(Color3.new(0, 0, 0), r:NextNumber(0, 0.15)), Enum.Material.Fabric, { Collide = true })
			-- (upper course 0.65 high, from 0.7 to 1.35: it sits on the lower course without overlapping it)
			P(m, "Bags", Vector3.new(2.4, 0.65, 1.0), c * CFrame.new(0, 1.025, 0.05), SAND:Lerp(Color3.new(0, 0, 0), r:NextNumber(0, 0.15)), Enum.Material.Fabric, { Collide = true })
		end
		local g = cf(x, GY, z, face)
		-- (tripod 1.21 high: its top meets the MG's underside at 1.21)
		P(m, "Tripod", Vector3.new(0.2, 1.21, 0.2), g * CFrame.new(0, 0.605, -1.2), STEEL, Enum.Material.Metal)
		P(m, "MG", Vector3.new(0.25, 0.28, 2.0), g * CFrame.new(0, 1.35, -1.6), Color3.fromRGB(40, 40, 38), Enum.Material.Metal)
	end
	gunPit(-38, 112, 0); gunPit(38, 112, 0)

	do
		local m = model("Watchtower")
		local x, z = -54, 116
		for _, o in { { -1.6, -1.6 }, { 1.6, -1.6 }, { -1.6, 1.6 }, { 1.6, 1.6 } } do
			P(m, "Leg", Vector3.new(0.4, 9, 0.4), cf(x + o[1], GY + 4.5, z + o[2]), WOOD, Enum.Material.Wood, { Collide = true })
		end
		for _, h in { 3, 6 } do
			P(m, "Brace", Vector3.new(3.6, 0.25, 0.25), cf(x, GY + h, z - 1.6), WOOD, Enum.Material.Wood)
			P(m, "Brace", Vector3.new(3.6, 0.25, 0.25), cf(x, GY + h, z + 1.6), WOOD, Enum.Material.Wood)
		end
		P(m, "Platform", Vector3.new(4.4, 0.35, 4.4), cf(x, GY + 9, z), WOOD, Enum.Material.WoodPlanks, { Collide = true })
		for _, o in { { 0, -2.1, 4.4, 0.25 }, { 0, 2.1, 4.4, 0.25 }, { -2.1, 0, 0.25, 4.4 }, { 2.1, 0, 0.25, 4.4 } } do
			P(m, "Rail", Vector3.new(o[3], 1.1, o[4]), cf(x + o[1], GY + 9.7, z + o[2]), WOOD, Enum.Material.WoodPlanks)
		end
		P(m, "Roof", Vector3.new(5.2, 0.3, 5.2), cf(x, GY + 12.2, z) * CFrame.Angles(math.rad(8), 0, 0), th.canvas, Enum.Material.Fabric)
		for _, o in { { -2, -2 }, { 2, -2 }, { -2, 2 }, { 2, 2 } } do P(m, "RoofPost", Vector3.new(0.2, 2.9, 0.2), cf(x + o[1], GY + 10.7, z + o[2]), WOOD, Enum.Material.Wood) end
		P(m, "Ladder", Vector3.new(1.2, 9.4, 0.2), cf(x, GY + 4.6, z + 2.3) * CFrame.Angles(math.rad(-12), 0, 0), WOOD, Enum.Material.WoodPlanks)
		local lamp = P(m, "Searchlight", Vector3.new(0.9, 0.9, 1.2), cf(x + 1.4, GY + 10.1, z - 1.4, 200), Color3.fromRGB(60, 60, 58), Enum.Material.Metal)
		P(m, "Lens", Vector3.new(0.7, 0.7, 0.1), lamp.CFrame * CFrame.new(0, 0, -0.62), Color3.fromRGB(255, 240, 200), Enum.Material.Neon)
	end

	do
		local m = model("MotorPool")
		P(m, "Pad", Vector3.new(30, 0.2, 36), cf(-62, GY + 0.1, 146), th.pad, th.padMat)
		local tpl = game.ServerStorage:FindFirstChild("VehicleTemplates") and game.ServerStorage.VehicleTemplates:FindFirstChild("Type94Truck")
		for k, z in { 136, 156 } do
			if tpl then
				local t = tpl:Clone()
				t.Parent = m
				local bcf, size = t:GetBoundingBox()
				t:PivotTo(cf(-62 + (k == 1 and -5 or 5), GY + size.Y / 2, z, k == 1 and 180 or 0) * (bcf:Inverse() * t:GetPivot()))
				for _, q in t:GetDescendants() do
					if q:IsA("BasePart") then
						q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false
						if q.Color.R > 0.25 or q.Color.G > 0.25 then q.Color = nat.veh:Lerp(q.Color, 0.25) end
					elseif q:IsA("LuaSourceContainer") or q:IsA("JointInstance") then q:Destroy() end
				end
				P(m, "Blocker", Vector3.new(3.2, 3, 7.6), cf(-62 + (k == 1 and -5 or 5), GY + 1.5, z), Color3.new(), nil, { Collide = true, T = 1 })
			end
		end
		for k = 1, 4 do
			P(m, "NetPost", Vector3.new(0.3, 6.5, 0.3), cf(-62 + (k <= 2 and -14 or 14), GY + 3.2, 146 + ((k % 2 == 0) and -17 or 17)), WOOD, Enum.Material.Wood)
		end
		local net = P(m, "CamoNet", Vector3.new(30, 0.15, 36), cf(-62, GY + 6.4, 146), th.net, Enum.Material.Fabric, { T = 0.35 })
		net.CastShadow = true
		for k = 1, 8 do P(m, "NetTuft", Vector3.new(r:NextNumber(2, 4), 0.4, r:NextNumber(2, 4)), cf(-62 + r:NextNumber(-13, 13), GY + 6.55, 146 + r:NextNumber(-16, 16), r:NextNumber(0, 90)), th.net:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Fabric) end
		for k = 1, 9 do
			P(m, "Drum", Vector3.new(1.3, 1.0, 1.0), cf(-78 + (k % 3) * 1.1, GY + 0.65 + (k > 6 and 1.3 or 0), 122 + math.floor((k - 1) / 3) % 2 * 1.1) * CFrame.Angles(0, 0, math.rad(90)), (k % 2 == 0) and Color3.fromRGB(70, 74, 52) or Color3.fromRGB(110, 40, 30), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		end
		for k = 1, 6 do P(m, "Jerrycan", Vector3.new(0.5, 0.7, 0.32), cf(-72 + k * 0.6, GY + 0.35, 125), nat.veh, Enum.Material.Metal) end
	end

	do
		local m = model("RepairBay")
		P(m, "Pad", Vector3.new(30, 0.2, 26), cf(63, GY + 0.1, 132), th.pad, th.padMat)
		for _, x in { 52, 74 } do
			for _, s in { -1, 1 } do
				P(m, "ALeg", Vector3.new(0.5, 10.4, 0.5), cf(x, GY + 4.9, 132 + s * 2.4) * CFrame.Angles(math.rad(-s * 14), 0, 0), STEEL, Enum.Material.Metal, { Collide = true })
			end
		end
		P(m, "Beam", Vector3.new(23, 0.8, 0.8), cf(63, GY + 10, 132), Color3.fromRGB(196, 150, 40), Enum.Material.Metal)
		P(m, "Trolley", Vector3.new(1.6, 0.8, 1.4), cf(60, GY + 9.3, 132), STEEL, Enum.Material.Metal)
		P(m, "Chain", Vector3.new(0.12, 4.6, 0.12), cf(60, GY + 6.6, 132), Color3.fromRGB(50, 50, 48), Enum.Material.Metal)
		P(m, "Hook", Vector3.new(0.5, 0.6, 0.5), cf(60, GY + 4.1, 132), STEEL, Enum.Material.Metal)
		P(m, "Bench", Vector3.new(5, 1.1, 1.6), cf(70, GY + 0.55, 143), WOOD, Enum.Material.WoodPlanks, { Collide = true })
		P(m, "Vice", Vector3.new(0.5, 0.5, 0.6), cf(68.5, GY + 1.35, 143), STEEL, Enum.Material.Metal)
		for k = 1, 5 do P(m, "RoadWheel", Vector3.new(0.5, 1.6, 1.6), cf(76, GY + 0.8 + (k - 1) * 0.52, 124) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(46, 46, 44), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder }) end
		for k = 1, 6 do P(m, "TrackLink", Vector3.new(2.2, 0.18, 0.7), cf(52 + k * 0.1, GY + 0.1 + k * 0.18, 122 + k * 0.05, k * 4), Color3.fromRGB(56, 52, 48), Enum.Material.DiamondPlate) end
		for k = 1, 4 do P(m, "OilDrum", Vector3.new(1.2, 1.0, 1.0), cf(77, GY + 0.6, 138 + k * 1.1) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(46, 50, 60), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder }) end
	end

	do
		local m = model("CommandPost")
		local x, z = 58, 176
		for _, s in { -1, 1 } do
			P(m, "Canvas", Vector3.new(12, 4.4, 4.4), cf(x, GY + 2.2, z + s * 2.2) * CFrame.Angles(0, s > 0 and 0 or math.rad(180), 0), th.canvas, Enum.Material.Fabric, { Class = "WedgePart", Collide = true })
		end
		P(m, "Table", Vector3.new(4, 0.25, 2), cf(x - 7.5, GY + 1.3, z), WOOD, Enum.Material.WoodPlanks)
		for _, o in { { -1.8, -0.8 }, { 1.8, -0.8 }, { -1.8, 0.8 }, { 1.8, 0.8 } } do P(m, "TableLeg", Vector3.new(0.15, 1.2, 0.15), cf(x - 7.5 + o[1], GY + 0.6, z + o[2]), WOOD, Enum.Material.Wood) end
		P(m, "Map", Vector3.new(2.4, 0.03, 1.5), cf(x - 7.5, GY + 1.44, z, 6), Color3.fromRGB(214, 204, 170), Enum.Material.SmoothPlastic)
		P(m, "Radio", Vector3.new(1, 0.7, 0.6), cf(x - 6.2, GY + 1.78, z + 0.4), Color3.fromRGB(70, 74, 60), Enum.Material.Metal)
		local mx, mz = 74, 184
		P(m, "Mast", Vector3.new(0.18, 16, 0.18), cf(mx, GY + 8, mz), STEEL, Enum.Material.Metal)
		for _, o in { { 5, 0 }, { -2.5, 4.3 }, { -2.5, -4.3 } } do
			local top, foot = Vector3.new(mx, GY + 15, mz), Vector3.new(mx + o[1], GY, mz + o[2])
			local mid, len = (top + foot) / 2, (top - foot).Magnitude
			P(m, "GuyWire", Vector3.new(0.04, 0.04, len), CFrame.lookAt(O + mid, O + top), Color3.fromRGB(60, 60, 58), Enum.Material.Metal)
		end
	end

	do
		local m = model("AmmoDump")
		for k = 1, 12 do
			local row, col = math.floor((k - 1) / 4), (k - 1) % 4
			P(m, "AmmoCrate", Vector3.new(1.8, 0.9, 1.1), cf(-36 + col * 2.0, GY + 0.45 + (row == 2 and 0.9 or 0), 184 + (row % 2) * 1.3, r:NextNumber(-3, 3)), Color3.fromRGB(92, 98, 62), Enum.Material.WoodPlanks)
		end
		for k = 1, 8 do P(m, "Shell", Vector3.new(1.1, 0.26, 0.26), cf(-26, GY + 0.15 + math.floor((k - 1) / 4) * 0.27, 186 + ((k - 1) % 4) * 0.28) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(190, 160, 70), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder }) end
		for k = 1, 6 do P(m, "Sandbag", Vector3.new(2.6, 0.7, 1.1), cf(-30, GY + 0.35, 181) * CFrame.new(-6 + k * 2.4, 0, 0), SAND, Enum.Material.Fabric, { Collide = true }) end
	end
	gunPit(-66, 180, 30)

	do
		local m = model("Flag")
		P(m, "Pole", Vector3.new(0.3, 14, 0.3), cf(-20, GY + 7, 118), Color3.fromRGB(200, 200, 196), Enum.Material.Metal)
		P(m, "Finial", Vector3.new(0.5, 0.5, 0.5), cf(-20, GY + 14.2, 118), Color3.fromRGB(200, 170, 70), Enum.Material.Metal, { Shape = Enum.PartType.Ball })
		local fx, fy = -17.6, GY + 12.4
		if nat.flag == "US" then
			for k = 0, 6 do P(m, "Stripe", Vector3.new(4.6, 0.43, 0.06), cf(fx, fy + 1.3 - k * 0.43, 118), (k % 2 == 0) and Color3.fromRGB(178, 34, 52) or Color3.fromRGB(240, 240, 236), Enum.Material.Fabric) end
			P(m, "Canton", Vector3.new(2.0, 1.32, 0.08), cf(fx - 1.3, fy + 0.86, 118), Color3.fromRGB(40, 50, 110), Enum.Material.Fabric)
		elseif nat.flag == "Japan" then
			-- the Hinomaru: a red disc on white, the disc painted on both faces (thin discs just proud of the cloth)
			P(m, "Banner", Vector3.new(4.6, 3.0, 0.06), cf(fx, fy, 118), Color3.fromRGB(238, 236, 228), Enum.Material.Fabric)
			for _, sd in { -1, 1 } do
				P(m, "Disc", Vector3.new(0.01, 1.8, 1.8), cf(fx, fy, 118 + sd * 0.035) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(188, 0, 45), Enum.Material.Fabric, { Shape = Enum.PartType.Cylinder })
			end
		elseif nat.flag == "USSR" then
			P(m, "Banner", Vector3.new(4.6, 3.0, 0.06), cf(fx, fy, 118), Color3.fromRGB(196, 30, 26), Enum.Material.Fabric)
			P(m, "Star", Vector3.new(0.5, 0.5, 0.08), cf(fx - 1.6, fy + 0.9, 118, 45), Color3.fromRGB(240, 200, 60), Enum.Material.Fabric)
		else
			P(m, "Banner", Vector3.new(4.6, 3.0, 0.06), cf(fx, fy, 118), Color3.fromRGB(120, 124, 120), Enum.Material.Fabric)
			P(m, "CrossW1", Vector3.new(2.2, 0.7, 0.07), cf(fx, fy, 118), Color3.fromRGB(240, 240, 236), Enum.Material.Fabric)
			P(m, "CrossW2", Vector3.new(0.7, 2.2, 0.07), cf(fx, fy, 118), Color3.fromRGB(240, 240, 236), Enum.Material.Fabric)
			P(m, "CrossB1", Vector3.new(1.8, 0.36, 0.08), cf(fx, fy, 118), Color3.fromRGB(20, 20, 20), Enum.Material.Fabric)
			P(m, "CrossB2", Vector3.new(0.36, 1.8, 0.08), cf(fx, fy, 118), Color3.fromRGB(20, 20, 20), Enum.Material.Fabric)
		end
		local board = P(m, "SafeSign", Vector3.new(8, 2.2, 0.3), cf(14, GY + 3.6, 110), Color3.fromRGB(40, 64, 40), Enum.Material.WoodPlanks)
		for _, x in { 10.6, 17.4 } do P(m, "SignPost", Vector3.new(0.3, 3.6, 0.3), cf(x, GY + 1.8, 110), WOOD, Enum.Material.Wood) end
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 40; g.Parent = board
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBlack
		t.TextScaled = true; t.TextColor3 = Color3.fromRGB(220, 240, 200); t.Text = "BASE CAMP · SAFE ZONE"; t.Parent = g
		local g2 = g:Clone(); g2.Face = Enum.NormalId.Back; g2.Parent = board
	end

	if th.extra == "Palms" then
		for k = 1, 8 do
			local x, z = (k % 2 == 0 and -79 or 79), 118 + k * 9
			local h = r:NextNumber(7, 10)
			P(F, "PalmTrunk", Vector3.new(0.7, h, 0.7), cf(x, GY + h / 2, z) * CFrame.Angles(math.rad(r:NextNumber(-8, 8)), 0, math.rad(r:NextNumber(-8, 8))), Color3.fromRGB(110, 86, 60), Enum.Material.Wood)
			for j = 1, 5 do
				P(F, "Frond", Vector3.new(0.3, 0.2, 4.6), cf(x, GY + h + 0.2, z) * CFrame.Angles(0, math.rad(j * 72), 0) * CFrame.Angles(math.rad(-22), 0, 0) * CFrame.new(0, 0, -2), Color3.fromRGB(70, 120, 50), Enum.Material.Grass)
			end
		end
	elseif th.extra == "Snow" then
		for k = 1, 12 do
			local x = (k % 2 == 0) and r:NextNumber(-82, -70) or r:NextNumber(70, 82)
			P(F, "Drift", Vector3.new(r:NextNumber(5, 9), r:NextNumber(1.2, 2), r:NextNumber(4, 6)), cf(x, GY + 0.4, r:NextNumber(116, 190), r:NextNumber(0, 90)), Color3.fromRGB(236, 240, 244), Enum.Material.Snow)
		end
	elseif th.extra == "Ruins" then
		for k = 1, 6 do
			local x = (k % 2 == 0) and -80 or 80
			local h = r:NextNumber(4, 9)
			P(F, "RuinWall", Vector3.new(1.2, h, r:NextNumber(6, 12)), cf(x, GY + h / 2, 120 + k * 11), Color3.fromRGB(140, 112, 92), Enum.Material.Brick, { Collide = true })
		end
	elseif th.extra == "Hedges" then
		-- (11 Dec 2026) the camp's flanks are real bocage (Squads.Bocage: bank, ditch, hedge, pollards and oaks), in
		-- three lengths each side with field openings of 6 studs; were flat green Grass boxes
		local Bocage = require(game.ReplicatedStorage.Squads.Bocage)
		for _, x in { -80, 80 } do
			for _, seg in { { 113, 135 }, { 141, 163 }, { 169, 191 } } do
				local a, b = cf(x, GY, seg[1]).Position, cf(x, GY, seg[2]).Position
				Bocage.Segment(F, a, b, { Rng = Random.new(math.floor(x + seg[1])), Ditch = x < 0 and 1 or -1 })
			end
		end
	end
	return n
end
return C

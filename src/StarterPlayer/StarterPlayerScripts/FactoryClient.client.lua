--[[
	FactoryClient — UPGRADES. Opens a tank factory (built on this client only, far from the battlefields),
	freezes the player and drives the camera between fixed shots:
	  overview  the assembly hall from the gallery
	  MAIN      outside: the factory front, chimneys and the yard
	  LIGHT     the light-tank line (T-26, T-60, M2A4, Stuart on their jigs)
	  MEDIUM    the medium line: an M4, a T-34 and a Panzer IV being built, a turret on the crane hook
	  HEAVY     three KV-1s lined up side by side, seen from above at an angle
	  ARTILLERY a battery of M7 Priests in sandbagged gun pits west of the works, howitzers raised, firing
	            salvos in high arcs onto an impact area far out over the fields
	The panel on the right lists the chosen path's upgrades (Upgrades module) and buys them
	(Garage remote "BuyUpgrade"). Opened by PlayerGui.Garage.OpenUpgrades (menu button / U key).
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local Upg = require(SQ:WaitForChild("Upgrades"))
local Life = require(SQ:WaitForChild("WorkshopLife"))
local Garage = SQ:WaitForChild("Garage")
local Previews = SQ:WaitForChild("TankPreviews")
local player = Players.LocalPlayer
local cam = workspace.CurrentCamera

local O = Vector3.new(0, 0, 2600)          -- far south of every battlefield
local scene
local COL = {
	Panel = Color3.fromRGB(28, 30, 26), Panel2 = Color3.fromRGB(40, 43, 37), Text = Color3.fromRGB(235, 232, 220),
	Dim = Color3.fromRGB(150, 150, 140), Gold = Color3.fromRGB(240, 200, 90), Accent = Color3.fromRGB(120, 140, 70),
}

-- ---------------- the factory (built once, kept in nil while closed) ----------------
local function P(parent, name, size, cf, color, mat, shape)
	local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
local function at(x, y, z, yaw) return CFrame.new(O + Vector3.new(x, y, z)) * CFrame.Angles(0, math.rad(yaw or 0), 0) end
local DISPLAY_SCALE = 1.4          -- one size for every displayed vehicle
-- the works are life-size: everything built here (the hall, the lines, every vehicle, the outdoor ranges) is
-- scaled up by LAYOUT_K at the end of build(), so a tank stands as big against a man as the real thing. The
-- people and their kit (WorkshopLife) are added afterwards at their own size into the bigger layout.
local LAYOUT_K = 1.6
local function tank(parent, id, cf, opts)
	local src = Previews:FindFirstChild(id)
	if not src then return end
	local m = src:Clone()
	m.Parent = parent
	-- every vehicle at the SAME scale (the previews are already in proportion to each other), so an M2A4
	-- stands small next to a KV-1; only a stripped turret on the crane hook is sized to fit (opts.Len)
	local _, s0 = m:GetBoundingBox()
	if opts and opts.Len then m:ScaleTo(m:GetScale() * opts.Len / math.max(s0.X, s0.Z))
	else m:ScaleTo(m:GetScale() * DISPLAY_SCALE) end
	local bcf, size = m:GetBoundingBox()
	m:PivotTo(cf * CFrame.new(0, size.Y / 2, 0) * (bcf:Inverse() * m:GetPivot()))
	if opts and opts.FaceGun then
		-- turn the vehicle so its gun points along cf's look direction (previews don't share a 'front')
		-- (every preview's Root looks along the hull's front; a 'Barrel' part's position isn't reliable - the
		-- StuG G's sits in the middle of the casemate, which turned it sideways)
		local root = m:FindFirstChild("Root")
		local b = m:FindFirstChild("Turret") and m.Turret:FindFirstChild("Gun") and m.Turret.Gun:FindFirstChild("Barrel")
		if root or b then
			local c = m:GetBoundingBox().Position
			local d = root and root.CFrame.LookVector * Vector3.new(1, 0, 1) * 5 or (b.Position - c) * Vector3.new(1, 0, 1)
			if d.Magnitude > 0.2 then
				local want = cf.LookVector * Vector3.new(1, 0, 1)
				local ang = math.atan2(want.X, want.Z) - math.atan2(d.X, d.Z)
				m:PivotTo(CFrame.new(c) * CFrame.Angles(0, ang, 0) * CFrame.new(-c) * m:GetPivot())
			end
		end
	end
	-- sit it ON the stand: bounding boxes of tilted / odd previews aren't level, so measure the lowest
	-- visible point (tracks, wheels) and drop the whole tank onto cf's height
	local lo = math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local h = d.Size / 2
			for _, c in { Vector3.new(1, 1, 1), Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(-1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, -1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, 1) } do
				lo = math.min(lo, d.CFrame:PointToWorldSpace(h * c).Y)
			end
		end
	end
	if lo < math.huge then m:PivotTo(m:GetPivot() - Vector3.new(0, lo - cf.Position.Y, 0)) end
	opts = opts or {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false; d.CanTouch = false
			if opts.Primer then d.Color = d.Color:Lerp(Color3.fromRGB(96, 100, 96), 0.75) end
		elseif opts.Primer and d:IsA("SurfaceAppearance") then d:Destroy() end
	end
	if opts.NoTurret then local t = m:FindFirstChild("Turret"); if t then t:Destroy() end end
	m.Parent = parent
	return m
end
local function build()
	local f = Instance.new("Model"); f.Name = "TankFactory"; f.Parent = workspace
	local STEEL, BRICK = Color3.fromRGB(70, 74, 76), Color3.fromRGB(122, 74, 56)
	P(f, "Yard", Vector3.new(260, 2, 200), at(0, -1, 30), Color3.fromRGB(96, 92, 86), Enum.Material.Concrete)
	P(f, "Grass", Vector3.new(700, 1, 700), at(0, -1.6, 30), Color3.fromRGB(86, 104, 62), Enum.Material.Grass)
	local W, D, H = 140, 84, 24
	P(f, "Floor", Vector3.new(W, 0.4, D), at(0, 0.2, 0), Color3.fromRGB(92, 92, 90), Enum.Material.Concrete)
	P(f, "WallBack", Vector3.new(W, H, 1.2), at(0, H / 2, -D / 2), BRICK, Enum.Material.Brick)
	P(f, "WallL", Vector3.new(1.2, H, D), at(-W / 2, H / 2, 0), BRICK, Enum.Material.Brick)
	P(f, "WallR", Vector3.new(1.2, H, D), at(W / 2, H / 2, 0), BRICK, Enum.Material.Brick)
	for _, seg in { { -61, 18 }, { -26, 16 }, { 26, 16 }, { 61, 18 } } do P(f, "WallFront", Vector3.new(seg[2], H, 1.2), at(seg[1], H / 2, D / 2), BRICK, Enum.Material.Brick) end
	for _, x in { -43, 0, 43 } do
		P(f, "Lintel", Vector3.new(18, H - 14, 1.2), at(x, 14 + (H - 14) / 2, D / 2), BRICK, Enum.Material.Brick)
		P(f, "DoorFrame", Vector3.new(18.6, 0.8, 1.6), at(x, 14, D / 2), STEEL, Enum.Material.Metal)
	end
	local sign = P(f, "Sign", Vector3.new(44, 4.5, 0.6), at(0, H - 4, D / 2 + 0.9), Color3.fromRGB(150, 36, 30), Enum.Material.SmoothPlastic)
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 30; sg.Parent = sign
	local st = Instance.new("TextLabel"); st.Size = UDim2.fromScale(1, 1); st.BackgroundTransparency = 1; st.Text = "TANK WORKS No. 1"
	st.Font = Enum.Font.GothamBlack; st.TextScaled = true; st.TextColor3 = Color3.fromRGB(240, 226, 196); st.Parent = sg
	for x = -60, 60, 12 do
		P(f, "Window", Vector3.new(8, 6, 0.3), at(x, H - 7, -D / 2 + 0.7), Color3.fromRGB(180, 200, 210), Enum.Material.Glass).Transparency = 0.3
	end
	for x = -W / 2 + 7, W / 2 - 7, 14 do
		P(f, "Truss", Vector3.new(0.8, 1.2, D), at(x, H, 0), STEEL, Enum.Material.Metal)
		P(f, "RoofA", Vector3.new(14.2, 0.6, D + 1), at(x, H + 2.5, 0) * CFrame.Angles(0, 0, math.rad(20)), Color3.fromRGB(64, 62, 60), Enum.Material.Metal)
		local sky = P(f, "Skylight", Vector3.new(0.3, 4.6, D + 1), at(x + 6.9, H + 2.6, 0), Color3.fromRGB(200, 214, 220), Enum.Material.Glass); sky.Transparency = 0.25
	end
	for z = -D / 2 + 8, D / 2 - 8, 16 do P(f, "Purlin", Vector3.new(W, 0.6, 0.6), at(0, H - 0.4, z), STEEL, Enum.Material.Metal) end
	for x = -56, 56, 28 do
		for _, z in { -16, 16 } do
			local lamp = P(f, "Lamp", Vector3.new(6, 0.3, 0.8), at(x, H - 2, z), Color3.fromRGB(255, 236, 190), Enum.Material.Neon)
			local pl = Instance.new("PointLight"); pl.Range = 26; pl.Brightness = 1.4; pl.Shadows = false; pl.Color = Color3.fromRGB(255, 230, 190); pl.Parent = lamp
		end
	end
	for _, x in { -8, 12 } do P(f, "CraneRail", Vector3.new(0.8, 0.8, D - 4), at(x, H - 3, 0), Color3.fromRGB(196, 150, 40), Enum.Material.Metal) end
	P(f, "CraneBridge", Vector3.new(21, 1.4, 1.4), at(2, H - 3.6, -2), Color3.fromRGB(210, 160, 40), Enum.Material.Metal)
	P(f, "Hoist", Vector3.new(2.4, 1.6, 2.4), at(2, H - 5, -2), Color3.fromRGB(60, 60, 60), Enum.Material.Metal)
	P(f, "Cable", Vector3.new(0.12, 6, 0.12), at(2, H - 8.6, -2), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
	local LINES = {
		Light  = { x = -46, label = "LIGHT TANKS", ids = { "T26", "T60", "M2A4", "M3Stuart" } },
		Medium = { x = 2, label = "MEDIUM TANKS", ids = { "M4S", "T34", "PzIV" } },
		Heavy  = { x = 48, label = "HEAVY TANKS", ids = { "KV1", "KV1", "KV1" } },
	}
	for name, L in LINES do
		P(f, "Lane_" .. name, Vector3.new(16, 0.05, D - 8), at(L.x, 0.43, 0), Color3.fromRGB(78, 78, 76), Enum.Material.Concrete)
		for _, dx in { -8, 8 } do P(f, "Stripe", Vector3.new(0.5, 0.06, D - 8), at(L.x + dx, 0.44, 0), Color3.fromRGB(220, 180, 40), Enum.Material.SmoothPlastic) end
		local board = P(f, "Board_" .. name, Vector3.new(14, 2.6, 0.4), at(L.x, 12, -D / 2 + 1), Color3.fromRGB(30, 40, 30), Enum.Material.SmoothPlastic)
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Back; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 30; g.Parent = board
		local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = L.label
		tl.Font = Enum.Font.GothamBlack; tl.TextScaled = true; tl.TextColor3 = Color3.fromRGB(230, 220, 190); tl.Parent = g
	end
	for k, id in LINES.Light.ids do
		local z = -30 + (k - 1) * 19
		P(f, "Jig", Vector3.new(9, 0.8, 14), at(LINES.Light.x, 0.8, z), Color3.fromRGB(56, 60, 62), Enum.Material.Metal)
		tank(f, id, at(LINES.Light.x, 1.2, z, 180), { Primer = k == 1, NoTurret = k == 1 })
	end
	for k, id in LINES.Medium.ids do
		local z = -24 + (k - 1) * 22
		P(f, "Stand", Vector3.new(10, 1.2, 15), at(LINES.Medium.x, 1, z), Color3.fromRGB(56, 60, 62), Enum.Material.Metal)
		local tm = tank(f, id, at(LINES.Medium.x, 1.6, z, 180), { Primer = k == 2, NoTurret = k == 2 })
		if tm and k ~= 2 then tm:SetAttribute("KitType", "Medium") end
		-- a welder at work on the hull side: gas-bottle trolley on the floor, hose up to a torch whose tip
		-- actually touches the armour (found with a ray), sparks and a flickering blue-white glare there
		local cartX = LINES.Medium.x + 6.6
		local cart = at(cartX, 0.4, z + 2.5)
		P(f, "TrolleyBase", Vector3.new(1.4, 0.2, 0.9), cart * CFrame.new(0, 0.2, 0), Color3.fromRGB(60, 62, 58), Enum.Material.Metal)
		for _, dz in { -0.22, 0.22 } do
			P(f, "GasBottle", Vector3.new(2.2, 0.4, 0.4), cart * CFrame.new(-0.25, 1.4, dz) * CFrame.Angles(0, 0, math.rad(90)), dz < 0 and Color3.fromRGB(40, 70, 130) or Color3.fromRGB(150, 40, 34), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		local tip
		if tm then
			local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { tm }
			for _, d in tm:GetDescendants() do if d:IsA("BasePart") then d.CanQuery = true end end
			local hit = workspace:Raycast((at(LINES.Medium.x + 9, 2.8, z)).Position, Vector3.new(-9, 0, 0), rp)
			for _, d in tm:GetDescendants() do if d:IsA("BasePart") then d.CanQuery = false end end
			tip = hit and hit.Position + Vector3.new(0.25, 0, 0)
		end
		tip = tip or (at(LINES.Medium.x + 4.5, 2.8, z)).Position
		-- hose from the bottles to the torch
		local from = (cart * CFrame.new(-0.25, 2.4, 0)).Position
		local mid = (from + tip) / 2 - Vector3.new(0, 0.8, 0)
		for _, seg in { { from, mid }, { mid, tip + Vector3.new(0.6, 0, 0) } } do
			local a, b = seg[1], seg[2]
			P(f, "Hose", Vector3.new((b - a).Magnitude, 0.08, 0.08), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(30, 30, 30), Enum.Material.Rubber, Enum.PartType.Cylinder)
		end
		local torch = P(f, "Torch", Vector3.new(0.6, 0.1, 0.1), CFrame.new(tip + Vector3.new(0.3, 0, 0)), Color3.fromRGB(150, 130, 70), Enum.Material.Metal, Enum.PartType.Cylinder)
		local w = P(f, "Welder", Vector3.new(0.12, 0.12, 0.12), CFrame.new(tip), Color3.fromRGB(200, 220, 255), Enum.Material.Neon, Enum.PartType.Ball)
		local pe = Instance.new("ParticleEmitter"); pe.Rate = 26; pe.Lifetime = NumberRange.new(0.2, 0.5); pe.Speed = NumberRange.new(4, 8)
		pe.SpreadAngle = Vector2.new(60, 60); pe.Size = NumberSequence.new(0.08); pe.LightEmission = 1; pe.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120))
		pe.EmissionDirection = Enum.NormalId.Right; pe.Acceleration = Vector3.new(0, -25, 0); pe.Parent = w
		local gl = Instance.new("PointLight"); gl.Name = "WeldGlare"; gl.Range = 9; gl.Brightness = 3; gl.Color = Color3.fromRGB(190, 210, 255); gl.Parent = w
	end
	local hook = tank(f, "T34", at(2, 8.5, -2, 180), { Primer = true, Len = 12 })
	if hook then for _, c in hook:GetChildren() do if c.Name ~= "Turret" and (c:IsA("BasePart") or c:IsA("Model")) then c:Destroy() end end; hook.Name = "CraneLoad" end
	for k = -1, 1 do
		P(f, "Bay", Vector3.new(10, 0.3, 17), at(LINES.Heavy.x + k * 11.5, 0.55, 2), Color3.fromRGB(70, 72, 70), Enum.Material.Concrete)
		local kv = tank(f, "KV1", at(LINES.Heavy.x + k * 11.5, 0.7, 2, 180))
		if kv then kv:SetAttribute("KitType", "Heavy") end
	end
	for k = 1, 6 do
		P(f, "Crate", Vector3.new(3, 2, 3), at(-64 + (k % 2) * 3.4, 1.2, -26 + k * 3.6, k * 7), Color3.fromRGB(116, 92, 60), Enum.Material.WoodPlanks)
		P(f, "Wheel", Vector3.new(0.8, 2.6, 2.6), at(26, 1.5 + (k - 1) * 0.85, -27, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(50, 52, 50), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	for _, x in { -52, -38 } do
		P(f, "Chimney", Vector3.new(5, 46, 5), at(x, 23, -D / 2 - 6), BRICK, Enum.Material.Brick)
		local topP = P(f, "ChimneyTop", Vector3.new(5.6, 1, 5.6), at(x, 46.5, -D / 2 - 6), Color3.fromRGB(60, 50, 44), Enum.Material.Brick)
		local sm = Instance.new("Smoke"); sm.Color = Color3.fromRGB(70, 68, 66); sm.Size = 6; sm.RiseVelocity = 7; sm.Opacity = 0.25; sm.Parent = topP
	end
	P(f, "FlagPole", Vector3.new(0.5, 26, 0.5), at(74, 13, D / 2 + 14), Color3.fromRGB(200, 200, 200), Enum.Material.Metal)
	P(f, "Flag", Vector3.new(7, 4.4, 0.1), at(77.6, 23.6, D / 2 + 14), Color3.fromRGB(160, 34, 30), Enum.Material.Fabric)
	for k, id in { "M4S", "T34", "KV1", "T60", "M2A4" } do
		tank(f, id, at(-48 + (k - 1) * 24, 0.2, D / 2 + 36, 0))
	end
	P(f, "Fence", Vector3.new(250, 3, 0.4), at(0, 1.5, D / 2 + 70), Color3.fromRGB(80, 80, 78), Enum.Material.DiamondPlate).Transparency = 0.4

	-- ---- ASSAULT GUNS: the firing line on the ridge east of the works ----
	-- a row of SPGs dug in hull-down behind a sandbagged parapet on a grassy crest, guns laid out over the
	-- valley toward the target range (old hulks, boards, flags)
	local RX = 250
	local GRASS, EARTH = Color3.fromRGB(104, 122, 70), Color3.fromRGB(110, 92, 66)
	P(f, "Crest", Vector3.new(110, 8, 46), at(RX, 3, 22), GRASS, Enum.Material.Grass)                 -- top at y 7
	local slope = Instance.new("WedgePart"); slope.Name = "Slope"; slope.Anchored = true; slope.CanCollide = false; slope.CanQuery = false
	slope.Size = Vector3.new(110, 8, 30); slope.CFrame = at(RX, 3, -16); slope.Color = GRASS; slope.Material = Enum.Material.Grass; slope.Parent = f
	P(f, "BackSlope", Vector3.new(110, 4, 20), at(RX, 1, 52), GRASS, Enum.Material.Grass)
	P(f, "Valley", Vector3.new(220, 1, 260), at(RX, -1.4, -150), Color3.fromRGB(122, 118, 74), Enum.Material.Grass)
	-- parapet: earth bank + sandbags along the front of the crest
	P(f, "Parapet", Vector3.new(104, 1.6, 3.4), at(RX, 7.6, 1.2), EARTH, Enum.Material.Ground)
	for x = -50, 50, 2.4 do
		P(f, "Sandbag", Vector3.new(2.3, 0.8, 1.2), at(RX + x, 8.8, 0.4, math.random(-4, 4)), Color3.fromRGB(150, 136, 100), Enum.Material.Fabric)
		if math.random() < 0.6 then P(f, "Sandbag", Vector3.new(2.2, 0.75, 1.15), at(RX + x + 1.2, 9.55, 0.5, math.random(-4, 4)), Color3.fromRGB(140, 128, 94), Enum.Material.Fabric) end
	end
	local spgs = { "StuGF", "StuGG", "M3GMC", "StuG" }
	local guns = {}
	for k, id in spgs do
		local x = RX - 39 + (k - 1) * 26
		-- each gun in its own scraped-out emplacement
		P(f, "Emplacement", Vector3.new(14, 0.3, 18), at(x, 7.1, 10), EARTH, Enum.Material.Mud)
		local t = tank(f, id, at(x, 7.2, 10, 0), { FaceGun = true })
		if t then table.insert(guns, t) end
		-- ready rounds and spent cases behind each gun
		for c = 1, 3 do P(f, "AmmoBox", Vector3.new(1.6, 1, 2.6), at(x - 4 + c * 2, 7.7, 22 + (c % 2), c * 9), Color3.fromRGB(86, 92, 62), Enum.Material.WoodPlanks) end
		for c = 1, 5 do
			P(f, "Case", Vector3.new(0.5, 0.5, 1.8), at(x + math.random(-3, 3), 7.4, 20 + math.random(-2, 2), math.random(0, 180)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(196, 160, 70), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	-- a camo net strung over two of the guns
	for _, k in { 1, 3 } do
		local x = RX - 39 + (k - 1) * 26
		local net = P(f, "CamoNet", Vector3.new(15, 0.15, 17), at(x, 13.2, 11) * CFrame.Angles(math.rad(-6), 0, 0), Color3.fromRGB(78, 96, 54), Enum.Material.Fabric)
		net.Transparency = 0.25
		for _, c in { { -7, -8 }, { 7, -8 }, { -7, 8 }, { 7, 8 } } do P(f, "NetPole", Vector3.new(0.25, 6, 0.25), at(x + c[1], 10, 11 + c[2]), Color3.fromRGB(90, 70, 48), Enum.Material.Wood) end
	end
	-- the target range down in the valley
	local rangeMarks = {}
	for k = 1, 6 do
		local tx, tz = RX - 70 + k * 22 + math.random(-6, 6), -110 - math.random(0, 70)
		table.insert(rangeMarks, Vector2.new(tx + 2, tz))
		if k % 2 == 0 then
			P(f, "Hulk", Vector3.new(6, 3, 9), at(tx, 0.6, tz, math.random(0, 360)), Color3.fromRGB(58, 54, 48), Enum.Material.CorrodedMetal)
			P(f, "HulkTurret", Vector3.new(3.6, 1.6, 3.6), at(tx, 2.9, tz, math.random(0, 360)), Color3.fromRGB(52, 48, 44), Enum.Material.CorrodedMetal)
		else
			local b = P(f, "TargetBoard", Vector3.new(7, 5, 0.4), at(tx, 2.5, tz), Color3.fromRGB(230, 226, 210), Enum.Material.WoodPlanks)
			for r, ring in { { 4, Color3.fromRGB(30, 30, 30) }, { 3, Color3.fromRGB(230, 226, 210) }, { 2, Color3.fromRGB(30, 30, 30) }, { 0.9, Color3.fromRGB(230, 226, 210) } } do
				P(f, "Ring", Vector3.new(0.42 + r * 0.04, ring[1], ring[1]), at(tx, 2.6, tz) * CFrame.Angles(0, math.rad(90), 0), ring[2], Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			end
		end
		P(f, "RangeFlag", Vector3.new(0.2, 4, 0.2), at(tx + 5, 1.5, tz), Color3.fromRGB(200, 200, 200), Enum.Material.Metal)
		P(f, "RangeFlagCloth", Vector3.new(1.6, 1, 0.05), at(tx + 5.8, 3.1, tz), Color3.fromRGB(220, 60, 40), Enum.Material.Fabric)
	end
	-- the valley's trees: real birches and oaks (ReplicatedStorage.Squads.CutsceneProps), never ball-topped ones
	-- (house rule: foliage is real tree models; 11 Dec 2026, batch 7). Same scatter and size as the old ball trees
	-- (22 over the valley floor, 12-16 studs tall before LAYOUT_K), each on an invisible trunk, with its crown kept
	-- clear of the other trees and the targets so nothing overlaps. (WorkshopExtras "rangesGreen" used to swap the
	-- old ball trees for meshes once the works were built; there are none left for it to swap, it adds its copses.)
	local CP = SQ:FindFirstChild("CutsceneProps")
	local VALLEY_TOP = -0.9
	local placed = {}
	local function clearOf(x, z, r)
		for _, q in placed do if (q.X - x) ^ 2 + (q.Y - z) ^ 2 < (r + q.Z) ^ 2 then return false end end
		for _, q in rangeMarks do if (q.X - x) ^ 2 + (q.Y - z) ^ 2 < (r + 7) ^ 2 then return false end end
		return true
	end
	for _ = 1, 22 do
		local src = CP and CP:FindFirstChild(math.random() < 0.6 and ("Birch" .. math.random(1, 6)) or ("Oak" .. math.random(1, 3)))
		if not src then continue end
		local _, s0 = src:GetBoundingBox()
		local hgt = math.random(120, 160) / 10
		local k = hgt / s0.Y
		local r = math.max(s0.X, s0.Z) * k / 2
		local x, z
		for _ = 1, 16 do
			local cx, cz = RX - 110 + math.random(0, 220), -60 - math.random(0, 200)
			if clearOf(cx, cz, r) then x, z = cx, cz; break end
		end
		if not x then continue end
		table.insert(placed, Vector3.new(x, z, r))
		local m = src:Clone(); m.Name = "RangeTree"
		m:ScaleTo(m:GetScale() * k)
		for _, d in m:GetDescendants() do
			if d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy()
			elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end
		end
		-- upright, turned at random, its foot just into the valley floor, the trunk on the spot
		local pv = m:GetPivot()
		m:PivotTo(CFrame.new(pv.Position) * CFrame.Angles(0, math.rad(math.random(0, 359)), 0) * pv.Rotation)
		local bcf, bs = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + (O + Vector3.new(x, VALLEY_TOP - 0.15, z) - Vector3.new(bcf.X, bcf.Y - bs.Y / 2, bcf.Z)))
		local tr = P(m, "Trunk", Vector3.new(1, hgt * 0.45, 1), at(x, VALLEY_TOP + hgt * 0.225, z), Color3.fromRGB(86, 66, 46), Enum.Material.Wood)
		tr.Transparency = 1; tr.CastShadow = false
		m.Parent = f
	end
	f:SetAttribute("SPGCount", #guns)
	for k, g in guns do g.Name = "FiringGun_" .. k end

	-- ---- ARTILLERY: a battery position west of the works ----
	-- three Priests in sandbagged gun pits, howitzers laid high; behind them the fire-direction post (tent,
	-- plotting table, radio mast) and aiming stakes in front; the impact area is far out over the fields
	local AX = -260
	local SAND = Color3.fromRGB(150, 136, 100)
	local function elevate(t, deg)
		local gun = t:FindFirstChild("Turret") and t.Turret:FindFirstChild("Gun")
		local man = gun and gun:FindFirstChild("Mantlet")
		local b = gun and gun:FindFirstChild("Barrel")
		if not (man and b) then return end
		local d = (b.Position - man.Position) * Vector3.new(1, 0, 1)
		if d.Magnitude < 0.05 then return end
		local axis = d.Unit:Cross(Vector3.yAxis)
		local rot = CFrame.new(man.Position) * CFrame.fromAxisAngle(axis, math.rad(deg)) * CFrame.new(-man.Position)
		for _, p in gun:GetDescendants() do if p:IsA("BasePart") then p.CFrame = rot * p.CFrame end end
	end
	local battery = {}
	for k = 1, 3 do
		local x = AX - 30 + (k - 1) * 30
		P(f, "GunPit", Vector3.new(16, 0.3, 20), at(x, -0.95, 8), EARTH, Enum.Material.Mud)
		-- a ring of sandbags, open at the back for the ammunition party
		for a = 40, 320, 20 do
			local cx, cz = x + math.sin(math.rad(a)) * 9.5, 8 + math.cos(math.rad(a)) * 11.5
			P(f, "Sandbag", Vector3.new(3.2, 1, 1.4), at(cx, -0.5, cz, a + 90), SAND, Enum.Material.Fabric)
			if a % 40 == 0 then P(f, "Sandbag", Vector3.new(3, 0.9, 1.3), at(cx, 0.45, cz, a + 96), Color3.fromRGB(140, 128, 94), Enum.Material.Fabric) end
		end
		local t = tank(f, "M7", at(x, -0.8, 8, 0), { FaceGun = true })
		if t then elevate(t, 30 + k * 3); t.Name = "BatteryGun_" .. k; table.insert(battery, t) end
		-- ready rounds: brass cases stood on end, crates, a pile of empties
		for c = 1, 6 do
			P(f, "Round", Vector3.new(2.2, 0.55, 0.55), at(x + 5 + (c % 3) * 0.7, 0.2, 18 + math.floor(c / 3) * 0.7) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(196, 160, 70), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		for c = 1, 2 do P(f, "AmmoCrate", Vector3.new(2.6, 1.2, 1.6), at(x - 5, -0.3 + (c - 1) * 1.2, 19, 8 * c), Color3.fromRGB(86, 92, 62), Enum.Material.WoodPlanks) end
		for c = 1, 7 do
			P(f, "Case", Vector3.new(0.55, 0.55, 2), at(x + math.random(-4, 4), -0.65, 22 + math.random(-2, 2), math.random(0, 180)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(196, 160, 70), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		-- red-and-white aiming stake out in front of each gun
		P(f, "AimingStake", Vector3.new(0.25, 4, 0.25), at(x, 1, -14), Color3.fromRGB(200, 50, 40), Enum.Material.Wood)
		P(f, "AimingStakeBand", Vector3.new(0.3, 1, 0.3), at(x, 2.4, -14), Color3.fromRGB(235, 232, 220), Enum.Material.Wood)
	end
	-- (off to the left of the guns, where the camera sees it beside the battery)
	local function atT(x, y, z, yaw) return at(x - 52, y, z - 20, yaw) end
	-- fire-direction post: a canvas tent with the plotting table, field telephone wire, radio mast
	local CANVAS = Color3.fromRGB(112, 108, 74)
	P(f, "TentRoofL", Vector3.new(12, 0.2, 5.6), atT(AX, 3.1, 40.6) * CFrame.Angles(math.rad(-38), 0, 0), CANVAS, Enum.Material.Fabric)
	P(f, "TentRoofR", Vector3.new(12, 0.2, 5.6), atT(AX, 3.1, 49.4) * CFrame.Angles(math.rad(38), 0, 0), CANVAS, Enum.Material.Fabric)
	P(f, "TentBack", Vector3.new(0.2, 4.8, 9), atT(AX - 6, 1.4, 45), CANVAS, Enum.Material.Fabric)
	P(f, "PlotTable", Vector3.new(5, 0.3, 3), atT(AX + 1, 1.6, 45), Color3.fromRGB(110, 84, 56), Enum.Material.WoodPlanks)
	for _, c in { { -2.2, -1.2 }, { 2.2, -1.2 }, { -2.2, 1.2 }, { 2.2, 1.2 } } do P(f, "TableLeg", Vector3.new(0.25, 2.5, 0.25), atT(AX + 1 + c[1], 0.2, 45 + c[2]), Color3.fromRGB(90, 70, 48), Enum.Material.Wood) end
	P(f, "FiringChart", Vector3.new(4.4, 0.05, 2.6), atT(AX + 1, 1.78, 45), Color3.fromRGB(226, 216, 180), Enum.Material.SmoothPlastic)
	P(f, "RadioSet", Vector3.new(1.4, 1, 1), atT(AX + 5, 0, 44), Color3.fromRGB(70, 78, 56), Enum.Material.Metal)
	P(f, "RadioMast", Vector3.new(0.18, 16, 0.18), atT(AX + 6, 7, 47), Color3.fromRGB(120, 120, 116), Enum.Material.Metal)
	-- the impact area: scorched craters far out over the fields
	for k = 1, 10 do
		P(f, "Crater", Vector3.new(0.4, 6 + math.random(0, 5), 6 + math.random(0, 5)), at(AX - 60 + math.random(0, 120), -1.1, -230 - math.random(0, 90)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(64, 56, 46), Enum.Material.Ground, Enum.PartType.Cylinder)
	end
	f:SetAttribute("BatteryX", AX)
	-- the hall at work: crane, mechanics, fork truck, radio, night lamps (WorkshopLife)
	f:SetAttribute("Origin", O)
	-- the building itself: brick, steel and glass, inside and out (WorkshopHall)
	local okH, errH = pcall(require(SQ:WaitForChild("WorkshopHall")).Build, f, at, W, D, H)
	if not okH then warn("[Factory] hall: " .. tostring(errH)) end
	f.WorldPivot = CFrame.new(O)
	f:ScaleTo(LAYOUT_K)
	f:SetAttribute("LayoutK", LAYOUT_K)
	local okL, errL = pcall(Life.Build, f, at)
	if not okL then warn("[Factory] life: " .. tostring(errL)) end
	f.Parent = nil
	return f
end
-- the SPG line fires now and then while you're looking at it: muzzle blast and report, the barrel recoils
-- into the mount and runs out again, the whole vehicle rocks back on its suspension, a tracer arcs out over
-- the valley and the shell bursts among the targets
local RunService = game:GetService("RunService")
local GUN_SND = { ["75"] = "rbxassetid://18245885467", Far = "rbxassetid://18304900722", Boom = "rbxassetid://138278545827368" }
local function vol()
	local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage")
	return (g and g:GetAttribute("Volume")) or 1
end
local function sound(id, pos, v, pitch, parent)
	local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.Transparency = 1; a.Size = Vector3.one * 0.2
	a.CFrame = CFrame.new(pos); a.Parent = parent
	local s = Instance.new("Sound"); s.SoundId = id; s.Volume = v * vol(); s.PlaybackSpeed = pitch or 1; s.RollOffMaxDistance = 600; s.RollOffMinDistance = 20
	s:SetAttribute("BaseVol", v); s.Parent = a; s:Play()
	game:GetService("Debris"):AddItem(a, 6)
end
local function spgVolley(f)
	local list = {}
	for _, c in f:GetChildren() do if c.Name:find("^FiringGun_") and not c:GetAttribute("Firing") then table.insert(list, c) end end
	local g = list[math.random(math.max(1, #list))]
	if not g then return end
	g:SetAttribute("Firing", true)
	local gun = g:FindFirstChild("Turret") and g.Turret:FindFirstChild("Gun")
	local b = gun and gun:FindFirstChild("Barrel")
	local tip = b and b.Position or g:GetPivot().Position
	local ax = Vector3.new(0, 0, -1)
	local len = 1
	if b then
		local s = b.Size
		ax = (s.X >= s.Y and s.X >= s.Z) and b.CFrame.RightVector or (s.Y >= s.Z and b.CFrame.UpVector or b.CFrame.LookVector)
		if ax.Z > 0 then ax = -ax end
		len = math.max(s.X, s.Y, s.Z)
		tip = b.Position + ax * len / 2
	end
	-- report: the 75 mm sample, pitched a little per vehicle; the far echo follows
	sound(GUN_SND["75"], tip, 1.8, 0.94 + math.random() * 0.1, f)
	task.delay(0.25, function() if f.Parent then sound(GUN_SND.Far, tip, 0.7, 0.8, f) end end)
	-- recoil + rock: the gun parts slide back along the bore and run out; the hull pitches nose-up and settles
	local gunParts, orig = {}, {}
	if gun then for _, p in gun:GetDescendants() do if p:IsA("BasePart") then table.insert(gunParts, p); orig[p] = p.CFrame end end end
	local pivot0 = g:GetPivot()
	local kick = math.clamp(len * 0.35, 0.4, 1.4)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		-- gun: back fast (0.06 s), out again slower (to 0.6 s)
		local r = t < 0.06 and (t / 0.06) or math.max(0, 1 - (t - 0.06) / 0.54) ^ 2
		-- hull: a damped rock back and forth on the springs
		local rock = math.rad(2.2) * math.exp(-t * 4.5) * math.sin(t * 15)
		local pv = pivot0 * CFrame.Angles(-rock, 0, 0)
		g:PivotTo(pv)
		local moved = pv * pivot0:Inverse()
		for _, p in gunParts do p.CFrame = (moved * orig[p]) - ax * kick * r end
		if t > 1.1 then
			conn:Disconnect()
			g:PivotTo(pivot0)
			for _, p in gunParts do p.CFrame = orig[p] end
			g:SetAttribute("Firing", nil)
		end
	end)
	-- blast dust thrown up off the parapet in front of the muzzle
	local dust = Instance.new("Part"); dust.Anchored = true; dust.CanCollide = false; dust.CanQuery = false; dust.Transparency = 1; dust.Size = Vector3.one * 0.2
	dust.CFrame = CFrame.new(tip + ax * 2 - Vector3.new(0, 1.5, 0)); dust.Parent = f
	local de = Instance.new("ParticleEmitter"); de.Texture = "rbxasset://textures/particles/smoke_main.dds"; de.Color = ColorSequence.new(Color3.fromRGB(150, 132, 100))
	de.Size = NumberSequence.new(1.5, 5); de.Transparency = NumberSequence.new(0.3, 1); de.Lifetime = NumberRange.new(1, 2); de.Speed = NumberRange.new(6, 12)
	de.SpreadAngle = Vector2.new(70, 20); de.EmissionDirection = Enum.NormalId.Top; de.Enabled = false; de.Parent = dust; de:Emit(16)
	game:GetService("Debris"):AddItem(dust, 3)
	-- where the shell is going (out over the valley, in line with the gun) and its glowing tracer
	local target = O + Vector3.new(tip.X - O.X + (ax.X * 80 + math.random(-15, 15)) * LAYOUT_K, 0, (-110 - math.random(0, 70)) * LAYOUT_K)
	local flight = 0.55 + (target - tip).Magnitude / 400
	-- (the range officers and the clerk on the ridge follow each shot: WorkshopExtras)
	f:SetAttribute("SPGShot", g.Name .. "|" .. tostring(os.clock() + flight))
	local tr = Instance.new("Part"); tr.Anchored = true; tr.CanCollide = false; tr.CanQuery = false; tr.CastShadow = false
	tr.Material = Enum.Material.Neon; tr.Color = Color3.fromRGB(255, 170, 80); tr.Size = Vector3.new(0.25, 0.25, 4); tr.Parent = f
	local tl = Instance.new("PointLight"); tl.Range = 8; tl.Brightness = 2; tl.Color = tr.Color; tl.Parent = tr
	local t1 = os.clock()
	local tconn
	tconn = RunService.RenderStepped:Connect(function()
		local k = math.min(1, (os.clock() - t1) / flight)
		local p = tip:Lerp(target, k) + Vector3.new(0, math.sin(k * math.pi) * 6, 0)       -- a shallow arc
		local p2 = tip:Lerp(target, math.min(1, k + 0.02)) + Vector3.new(0, math.sin(math.min(1, k + 0.02) * math.pi) * 6, 0)
		if (p2 - p).Magnitude > 0.01 then tr.CFrame = CFrame.lookAt(p, p2) end
		if k >= 1 then tconn:Disconnect(); tr:Destroy() end
	end)
	local fl = Instance.new("Part"); fl.Anchored = true; fl.CanCollide = false; fl.CanQuery = false; fl.Shape = Enum.PartType.Ball
	fl.Material = Enum.Material.Neon; fl.Color = Color3.fromRGB(255, 190, 90); fl.Size = Vector3.one * 2; fl.CFrame = CFrame.new(tip); fl.Parent = f
	local pl = Instance.new("PointLight"); pl.Range = 26; pl.Brightness = 4; pl.Color = fl.Color; pl.Parent = fl
	TweenService:Create(fl, TweenInfo.new(0.18), { Size = Vector3.one * 5, Transparency = 1 }):Play()
	local sm = Instance.new("Part"); sm.Anchored = true; sm.CanCollide = false; sm.Transparency = 1; sm.Size = Vector3.one * 0.2; sm.CFrame = CFrame.new(tip); sm.Parent = f
	local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/smoke_main.dds"; e.Color = ColorSequence.new(Color3.fromRGB(170, 165, 155))
	e.Size = NumberSequence.new(1, 4); e.Transparency = NumberSequence.new(0.35, 1); e.Lifetime = NumberRange.new(1.5, 2.6); e.Speed = NumberRange.new(2, 6)
	e.SpreadAngle = Vector2.new(40, 40); e.Enabled = false; e.Parent = sm; e:Emit(18)
	-- the shell lands where the tracer went
	task.delay(flight, function()
		if not f.Parent then return end
		local hit = Instance.new("Part"); hit.Anchored = true; hit.CanCollide = false; hit.Transparency = 1; hit.Size = Vector3.one * 0.2
		hit.CFrame = CFrame.new(target); hit.Parent = f
		local fb = Instance.new("Part"); fb.Anchored = true; fb.CanCollide = false; fb.CanQuery = false; fb.Shape = Enum.PartType.Ball; fb.Material = Enum.Material.Neon
		fb.Color = Color3.fromRGB(255, 160, 70); fb.Size = Vector3.one * 2; fb.CFrame = CFrame.new(target + Vector3.new(0, 1, 0)); fb.Parent = f
		TweenService:Create(fb, TweenInfo.new(0.25), { Size = Vector3.one * 7, Transparency = 1 }):Play()
		game:GetService("Debris"):AddItem(fb, 0.3)
		sound(GUN_SND.Boom, target, 1.2, 0.9 + math.random() * 0.15, f)
		local d = Instance.new("ParticleEmitter"); d.Texture = "rbxasset://textures/particles/smoke_main.dds"; d.Color = ColorSequence.new(Color3.fromRGB(120, 104, 80))
		d.Size = NumberSequence.new(2, 7); d.Transparency = NumberSequence.new(0.2, 1); d.Lifetime = NumberRange.new(1.5, 3); d.Speed = NumberRange.new(6, 14)
		d.SpreadAngle = Vector2.new(30, 30); d.EmissionDirection = Enum.NormalId.Top; d.Enabled = false; d.Parent = hit; d:Emit(26)
		game:GetService("Debris"):AddItem(hit, 4)
	end)
	game:GetService("Debris"):AddItem(fl, 0.3); game:GetService("Debris"):AddItem(sm, 3)
end
-- the battery's salvo: each Priest fires in turn, the howitzer recoils and the hull rocks; the shells climb
-- in a high arc (tracer) and burst together far out on the impact area
local function artySalvo(f)
	local AX = f:GetAttribute("BatteryX") or -260
	local guns = {}
	for _, c in f:GetChildren() do if c.Name:find("^BatteryGun_") then table.insert(guns, c) end end
	table.sort(guns, function(a, b) return a.Name < b.Name end)
	local centre = O + Vector3.new(AX - 40 + math.random(0, 80), 0, -240 - math.random(0, 70)) * LAYOUT_K
	f:SetAttribute("ArtySalvo", os.clock())
	for k, g in guns do
		task.delay((k - 1) * 0.5, function()
			if not f.Parent or g:GetAttribute("Firing") then return end
			local gun = g:FindFirstChild("Turret") and g.Turret:FindFirstChild("Gun")
			local b = gun and gun:FindFirstChild("Barrel")
			if not b then return end
			g:SetAttribute("Firing", true)
			local s = b.Size
			local ax = (s.X >= s.Y and s.X >= s.Z) and b.CFrame.RightVector or (s.Y >= s.Z and b.CFrame.UpVector or b.CFrame.LookVector)
			if ax.Y < 0 then ax = -ax end
			local len = math.max(s.X, s.Y, s.Z)
			local tip = b.Position + ax * len / 2
			sound(GUN_SND["75"], tip, 2.2, 0.7 + math.random() * 0.08, f)
			task.delay(0.35, function() if f.Parent then sound(GUN_SND.Far, tip, 1, 0.65, f) end end)
			-- recoil + rock
			local parts, orig = {}, {}
			for _, p in gun:GetDescendants() do if p:IsA("BasePart") then table.insert(parts, p); orig[p] = p.CFrame end end
			local pivot0 = g:GetPivot()
			local t0 = os.clock()
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local t = os.clock() - t0
				local r = t < 0.07 and (t / 0.07) or math.max(0, 1 - (t - 0.07) / 0.8) ^ 2
				local rock = math.rad(1.8) * math.exp(-t * 4) * math.sin(t * 13)
				local pv = pivot0 * CFrame.Angles(-rock, 0, 0)
				g:PivotTo(pv)
				local moved = pv * pivot0:Inverse()
				for _, p in parts do p.CFrame = (moved * orig[p]) - ax * 1.1 * r end
				if t > 1.3 then
					conn:Disconnect(); g:PivotTo(pivot0)
					for _, p in parts do p.CFrame = orig[p] end
					g:SetAttribute("Firing", nil)
				end
			end)
			-- muzzle flash and a big grey cloud
			local fl = Instance.new("Part"); fl.Anchored = true; fl.CanCollide = false; fl.CanQuery = false; fl.Shape = Enum.PartType.Ball
			fl.Material = Enum.Material.Neon; fl.Color = Color3.fromRGB(255, 190, 90); fl.Size = Vector3.one * 2.5; fl.CFrame = CFrame.new(tip); fl.Parent = f
			local pl = Instance.new("PointLight"); pl.Range = 30; pl.Brightness = 5; pl.Color = fl.Color; pl.Parent = fl
			TweenService:Create(fl, TweenInfo.new(0.2), { Size = Vector3.one * 7, Transparency = 1 }):Play()
			game:GetService("Debris"):AddItem(fl, 0.3)
			local sm = Instance.new("Part"); sm.Anchored = true; sm.CanCollide = false; sm.Transparency = 1; sm.Size = Vector3.one * 0.2; sm.CFrame = CFrame.new(tip); sm.Parent = f
			local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/smoke_main.dds"; e.Color = ColorSequence.new(Color3.fromRGB(176, 170, 158))
			e.Size = NumberSequence.new(1.5, 6); e.Transparency = NumberSequence.new(0.3, 1); e.Lifetime = NumberRange.new(2, 3.2); e.Speed = NumberRange.new(3, 8)
			e.SpreadAngle = Vector2.new(45, 45); e.Enabled = false; e.Parent = sm; e:Emit(26)
			game:GetService("Debris"):AddItem(sm, 4)
			-- the shell: a high arc out to the impact area
			local target = centre + Vector3.new(math.random(-10, 10), 0, math.random(-10, 10))
			local flight = 3.2
			local tr = Instance.new("Part"); tr.Anchored = true; tr.CanCollide = false; tr.CanQuery = false; tr.CastShadow = false
			tr.Material = Enum.Material.Neon; tr.Color = Color3.fromRGB(255, 170, 80); tr.Size = Vector3.new(0.3, 0.3, 4); tr.Parent = f
			local t1 = os.clock()
			local tconn
			local function arc(k) return tip:Lerp(target, k) + Vector3.new(0, math.sin(k * math.pi) * 75, 0) end
			tconn = RunService.RenderStepped:Connect(function()
				local k = math.min(1, (os.clock() - t1) / flight)
				local p, p2 = arc(k), arc(math.min(1, k + 0.01))
				if (p2 - p).Magnitude > 0.01 then tr.CFrame = CFrame.lookAt(p, p2) end
				if k >= 1 then tconn:Disconnect(); tr:Destroy() end
			end)
			task.delay(flight, function()
				if not f.Parent then return end
				local hit = Instance.new("Part"); hit.Anchored = true; hit.CanCollide = false; hit.Transparency = 1; hit.Size = Vector3.one * 0.2
				hit.CFrame = CFrame.new(target); hit.Parent = f
				local fb = Instance.new("Part"); fb.Anchored = true; fb.CanCollide = false; fb.CanQuery = false; fb.Shape = Enum.PartType.Ball; fb.Material = Enum.Material.Neon
				fb.Color = Color3.fromRGB(255, 150, 60); fb.Size = Vector3.one * 3; fb.CFrame = CFrame.new(target + Vector3.new(0, 1.5, 0)); fb.Parent = f
				TweenService:Create(fb, TweenInfo.new(0.3), { Size = Vector3.one * 12, Transparency = 1 }):Play()
				game:GetService("Debris"):AddItem(fb, 0.35)
				sound(GUN_SND.Boom, target, 1.6, 0.8 + math.random() * 0.1, f)
				local d = Instance.new("ParticleEmitter"); d.Texture = "rbxasset://textures/particles/smoke_main.dds"; d.Color = ColorSequence.new(Color3.fromRGB(110, 96, 74))
				d.Size = NumberSequence.new(3, 11); d.Transparency = NumberSequence.new(0.15, 1); d.Lifetime = NumberRange.new(2, 3.6); d.Speed = NumberRange.new(8, 18)
				d.SpreadAngle = Vector2.new(25, 25); d.EmissionDirection = Enum.NormalId.Top; d.Enabled = false; d.Parent = hit; d:Emit(34)
				game:GetService("Debris"):AddItem(hit, 5)
			end)
		end)
	end
end

local SHOTS = {
	Overview = { Vector3.new(0, 19, 40), Vector3.new(0, 0, -16) },
	-- the platoon handover yard west of the hall (WorkshopExtras): your platoon drawn up with its crews
	Main     = { Vector3.new(-99, 5.6, 90), Vector3.new(-96, 2, 52.5) },
	Light    = { Vector3.new(-28, 11, 36), Vector3.new(-46, 3, -14) },
	Medium   = { Vector3.new(20, 12, 34), Vector3.new(2, 4, -6) },
	Heavy    = { Vector3.new(30, 21.5, 24), Vector3.new(48, 0, 1) },
	-- behind and above the SPG line on the ridge, looking out over the guns to the range
	SPG      = { Vector3.new(232, 21, 58), Vector3.new(256, 4, -60) },
	-- behind the fire-direction tent, over the battery's shoulder toward the impact area
	Arty     = { Vector3.new(-300, 17, 66), Vector3.new(-250, 2, -50) },
	-- the light line's test track behind the hall, from over the back corner
	Track    = { Vector3.new(20, 12, -70), Vector3.new(-14, 0, -102) },
}
for _, v in SHOTS do v[1] *= LAYOUT_K; v[2] *= LAYOUT_K end      -- (the works are built LAYOUT_K times life-size)

local ui = Instance.new("ScreenGui"); ui.Name = "FactoryUI"; ui.ResetOnSpawn = false; ui.IgnoreGuiInset = true; ui.DisplayOrder = 6; ui.Enabled = false
ui.Parent = player:WaitForChild("PlayerGui")
-- (a menu window opened in the works must sit on top of the production-line panels)
task.spawn(function()
	while true do
		local g = player.PlayerGui:FindFirstChild("Garage")
		ui.DisplayOrder = (g and g:GetAttribute("Open")) and 4 or 6
		task.wait(0.2)
	end
end)
local function corner(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o end
local function frame(parent, size, pos, col, tr)
	local f = Instance.new("Frame"); f.Size = size; f.Position = pos or UDim2.new(); f.BackgroundColor3 = col or COL.Panel
	f.BackgroundTransparency = tr or 0; f.BorderSizePixel = 0; f.Parent = parent; return f
end
local function label(parent, text, size, pos, ts, col, font)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = size; l.Position = pos or UDim2.new()
	l.Text = text; l.TextSize = ts or 14; l.TextColor3 = col or COL.Text; l.Font = font or Enum.Font.GothamBold
	l.TextWrapped = true; l.Parent = parent; return l
end
local function button(parent, text, size, pos, col)
	local b = Instance.new("TextButton"); b.Size = size; b.Position = pos or UDim2.new(); b.BackgroundColor3 = col or COL.Accent
	b.Text = text; b.TextColor3 = COL.Text; b.Font = Enum.Font.GothamBold; b.TextSize = 14; b.AutoButtonColor = true
	b.BorderSizePixel = 0; b.Parent = parent; corner(b, 5)
	-- the HQ dock's look: a soft top-lit bevel and a dark edge on the text
	local g = Instance.new("UIGradient"); g.Rotation = 90
	g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(232, 232, 232)), ColorSequenceKeypoint.new(1, Color3.fromRGB(188, 188, 188)) })
	g.Parent = b
	b.TextStrokeColor3 = Color3.new(0, 0, 0); b.TextStrokeTransparency = 0.8
	return b
end
local function goldHeader(parent, text, y)
	local h = label(parent, text, UDim2.new(1, -6, 0, 12), UDim2.fromOffset(3, y or 4), 10, COL.Gold, Enum.Font.GothamBlack)
	h.TextWrapped = false
	return h
end
-- one colour per production line (the HQ dock's palette)
local PATHCOL = {
	Main = Color3.fromRGB(150, 110, 40), Light = Color3.fromRGB(70, 90, 60), Medium = Color3.fromRGB(60, 78, 96),
	Heavy = Color3.fromRGB(120, 70, 46), SPG = Color3.fromRGB(128, 104, 40), Arty = Color3.fromRGB(128, 52, 42),
}
-- the heading on a dark panel like the HQ's (it was unreadable over the bright brick walls)
local topBox = frame(ui, UDim2.fromOffset(560, 66), UDim2.new(0.5, -280, 0, 10), COL.Panel, 0.2); corner(topBox, 8)
local topL = label(topBox, "TANK WORKS · UPGRADES", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 6), 22, COL.Text, Enum.Font.GothamBlack)
topL.TextStrokeTransparency = 0.7
local sub = label(topBox, "Choose a production line", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 38), 13, Color3.fromRGB(215, 212, 196), Enum.Font.GothamMedium)
sub.TextScaled = true
do local c = Instance.new("UITextSizeConstraint"); c.MaxTextSize = 13; c.MinTextSize = 9; c.Parent = sub end
local left = frame(ui, UDim2.fromOffset(200, (#Upg.Trees + 1) * 54 + 30), UDim2.new(0, 16, 0.5, 0), COL.Panel, 0.2); left.AnchorPoint = Vector2.new(0, 0.5); corner(left, 8)
goldHeader(left, "PRODUCTION LINES", 5)
local paths, pathMarks = {}, {}
for k, id in Upg.Trees do
	local ti = Upg.TreeInfo[id]
	local b = button(left, "", UDim2.fromOffset(184, 46), UDim2.fromOffset(8, 22 + (k - 1) * 54), PATHCOL[id] or COL.Panel2)
	b.Name = id
	local nm = label(b, ti.Name, UDim2.new(1, -20, 0, 22), UDim2.fromOffset(12, 5), 14, COL.Text, Enum.Font.GothamBlack)
	nm.TextXAlignment = Enum.TextXAlignment.Left; nm.TextStrokeTransparency = 0.8
	local sb = label(b, ti.Sub or "", UDim2.new(1, -20, 0, 14), UDim2.fromOffset(12, 26), 10, Color3.fromRGB(225, 222, 205), Enum.Font.GothamMedium)
	sb.TextXAlignment = Enum.TextXAlignment.Left; sb.TextWrapped = false; sb.TextTruncate = Enum.TextTruncate.AtEnd
	-- the line you're looking at: the HQ dock's gold bar on the left edge
	local mark = frame(b, UDim2.new(0, 3, 1, -10), UDim2.fromOffset(0, 5), COL.Gold); corner(mark, 2); mark.Visible = false
	paths[id] = b; pathMarks[id] = mark
end
local exitBtn = button(left, "LEAVE FACTORY", UDim2.fromOffset(184, 40), UDim2.fromOffset(8, 22 + #Upg.Trees * 54 + 4), Color3.fromRGB(120, 50, 40))
exitBtn.Font = Enum.Font.GothamBlack
-- on the light line: a look out at the test track behind the hall
local trackBtn = button(ui, "VIEW TEST TRACK", UDim2.fromOffset(210, 40), UDim2.new(0.5, -105, 1, -64), Color3.fromRGB(70, 92, 58))
trackBtn.Font = Enum.Font.GothamBlack; trackBtn.Visible = false
local onTrack = false
local function paintPaths(tree)
	for id, b in paths do
		local c = PATHCOL[id] or COL.Panel2
		b.BackgroundColor3 = (tree == nil or id == tree) and c or c:Lerp(COL.Panel2, 0.5)
		pathMarks[id].Visible = id == tree
	end
end
local right = frame(ui, UDim2.fromOffset(380, 470), UDim2.new(1, -396, 0.5, 0), COL.Panel, 0.2); right.AnchorPoint = Vector2.new(0, 0.5); corner(right, 8)
right.Visible = false
-- a title band in the line's colour, bevelled like the HQ buttons
local rBand = frame(right, UDim2.new(1, 0, 0, 38), nil, COL.Panel2); corner(rBand, 8)
local rBandSq = frame(rBand, UDim2.new(1, 0, 0, 8), UDim2.new(0, 0, 1, -8), COL.Panel2)
do local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 196, 196)); g.Parent = rBand end
local rTitle = label(rBand, "", UDim2.new(1, -150, 1, 0), UDim2.fromOffset(12, 0), 18, COL.Text, Enum.Font.GothamBlack); rTitle.TextXAlignment = Enum.TextXAlignment.Left
rTitle.TextStrokeTransparency = 0.7; rTitle.TextScaled = true
do local c = Instance.new("UITextSizeConstraint"); c.MaxTextSize = 18; c.MinTextSize = 11; c.Parent = rTitle end
local rSup = label(rBand, "", UDim2.fromOffset(96, 38), UDim2.new(1, -104, 0, 0), 15, COL.Gold, Enum.Font.GothamBlack); rSup.TextXAlignment = Enum.TextXAlignment.Right
rSup.TextStrokeTransparency = 0.6
require(game.ReplicatedStorage.Squads:WaitForChild("SupplyIcon")).Make(rBand, 20, UDim2.new(1, -128, 0, 9))
local list = Instance.new("ScrollingFrame"); list.Size = UDim2.new(1, -14, 1, -52); list.Position = UDim2.fromOffset(10, 46)
list.BackgroundTransparency = 1; list.BorderSizePixel = 0; list.ScrollBarThickness = 5; list.ScrollBarImageColor3 = COL.Gold
list.CanvasSize = UDim2.new(); list.ScrollingDirection = Enum.ScrollingDirection.Y; list.Parent = right
local sizer = Instance.new("UIScale"); sizer.Parent = right
local sizer2 = Instance.new("UIScale"); sizer2.Parent = left
local function fit()
	local vp = cam.ViewportSize
	local inset = game:GetService("GuiService"):GetGuiInset().Y
	local s = math.min(1, (vp.Y - inset - 20) / 520, (vp.X - 40) / 1100)
	sizer.Scale = s; sizer2.Scale = s
end
cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit); fit()

local current = nil
local function levels()
	local ok, t = pcall(function() return HttpService:JSONDecode(player:GetAttribute("Upgrades") or "{}") end)
	return ok and t or {}
end
-- the display tanks on the heavy and medium lines carry what you've bought (UpgradeKit), like your own do in battle
local Kit = require(SQ:WaitForChild("UpgradeKit"))
local function applyKits()
	if not scene then return end
	local lv = levels()
	for _, m in scene:GetChildren() do
		local kt = m:IsA("Model") and m:GetAttribute("KitType")
		if kt then pcall(Kit.Build, m, kt, lv) end
	end
end
local showTree
function showTree(tree)
	current = tree
	paintPaths(tree)
	trackBtn.Visible = tree == "Light"
	right.Visible = true
	local ti = Upg.TreeInfo[tree]
	rTitle.Text = ti.Name .. " UPGRADES"
	rBand.BackgroundColor3 = PATHCOL[tree] or COL.Panel2; rBandSq.BackgroundColor3 = rBand.BackgroundColor3
	rSup.Text = tostring(player:GetAttribute("Supplies") or 0)
	sub.Text = ti.Blurb
	list:ClearAllChildren()
	local lv = levels()
	local y = 0
	for _, u in Upg.List do
		if u.Tree == tree then
			local l = lv[u.Id] or 0
			local row = frame(list, UDim2.new(1, -6, 0, 92), UDim2.fromOffset(0, y), COL.Panel2); corner(row, 6)
			do local st = Instance.new("UIStroke"); st.Color = (PATHCOL[tree] or COL.Panel2):Lerp(Color3.new(0, 0, 0), 0.2); st.Thickness = 1.2; st.Transparency = l >= u.Max and 0.6 or 0; st.Parent = row end
			label(row, u.Name, UDim2.new(1, -120, 0, 20), UDim2.fromOffset(10, 6), 15).TextXAlignment = Enum.TextXAlignment.Left
			for k = 1, u.Max do
				local pip = frame(row, UDim2.fromOffset(14, 6), UDim2.fromOffset(10 + (k - 1) * 17, 30), k <= l and COL.Gold or Color3.fromRGB(70, 70, 66)); corner(pip, 2)
			end
			local desc = u.Desc
			if u.Levels and l < u.Max then desc = "Next: " .. u.Levels[l + 1] end
			if Upg.Effect and l > 0 then
				local okE, now = pcall(Upg.Effect, u.Id, l)
				if okE and now and now ~= "" then
					local nl = label(row, "Now: " .. now, UDim2.new(1, -130, 0, 14), UDim2.fromOffset(10 + u.Max * 17 + 6, 26), 11, Color3.fromRGB(150, 200, 120), Enum.Font.GothamMedium)
					nl.TextXAlignment = Enum.TextXAlignment.Left; nl.TextWrapped = false; nl.TextTruncate = Enum.TextTruncate.AtEnd
				end
			end
			local dl = label(row, desc, UDim2.new(1, -130, 0, 48), UDim2.fromOffset(10, 40), 12, COL.Dim, Enum.Font.Gotham)
			dl.TextXAlignment = Enum.TextXAlignment.Left; dl.TextYAlignment = Enum.TextYAlignment.Top
			local cost = Upg.Cost(u.Id, l)
			local b = button(row, cost and ("BUY  " .. cost) or "MAX", UDim2.fromOffset(104, 36), UDim2.new(1, -114, 0, 10), cost and Color3.fromRGB(40, 130, 70) or Color3.fromRGB(60, 62, 56))
			b.Font = Enum.Font.GothamBlack
			b.Name = "Buy_" .. u.Id; b.TextSize = 13
			label(row, "Lv " .. l .. " / " .. u.Max, UDim2.fromOffset(104, 16), UDim2.new(1, -114, 0, 50), 12, COL.Text, Enum.Font.Gotham)
			if cost then
				if (player:GetAttribute("Supplies") or 0) < cost then b.BackgroundColor3 = Color3.fromRGB(80, 70, 56) end
				b.Activated:Connect(function()
					b.Text = "…"
					local ok, res = pcall(function() return Garage:InvokeServer("BuyUpgrade", u.Id) end)
					if ok and res and not res.Error then
						-- a weld flash on this line's tank and the upgrade stencilled on it (WorkshopExtras)
						if scene then scene:SetAttribute("UpgradeFx", tree .. "|" .. u.Name .. "|" .. tostring(os.clock())) end
						task.wait(0.15)
						showTree(tree)
					else
						b.Text = (ok and res and res.Error and res.Error:find("Not enough")) and ("NEED " .. cost) or "—"
						task.delay(1.6, function() if current == tree then showTree(tree) end end)
					end
				end)
			end
			y += 98
		end
	end
	list.CanvasSize = UDim2.fromOffset(0, y)
	list.CanvasPosition = Vector2.zero
end

local open = false
local hiddenGuis = {}
local saved = {}
local camTween
local lastShot = CFrame.identity
local function shot(name, instant)
	local s = SHOTS[name]
	-- the line you're looking at comes alive (its lamps, the foreman): WorkshopExtras / WorkshopLife
	if scene then scene:SetAttribute("SelectedLine", (name == "Track" and "Light") or (name ~= "Overview" and name) or nil) end
	if name ~= "Track" then onTrack = false; trackBtn.Text = "VIEW TEST TRACK" end
	cam.CameraType = Enum.CameraType.Scriptable
	local from = s[1]
	if name == "Main" and scene then
		-- the platoon yard: stand back far enough to take in however many tanks your platoon has
		local n = scene:GetAttribute("PlatoonCount") or 3
		local rows = scene:GetAttribute("PlatoonRows") or 1
		from = s[2] + (s[1] - s[2]) * (0.86 + n * 0.07 + (rows - 1) * 0.03)
		-- (with a second rank behind, from a little higher so it shows over the first)
		if rows > 1 then from += Vector3.new(0, 6, 0) end
	end
	local target = CFrame.lookAt(O + from, O + s[2])
	if camTween then camTween:Cancel() end
	if instant then cam.CFrame = target return end
	camTween = TweenService:Create(cam, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = target })
	camTween:Play()
	lastShot = target
end
local function controls(on)
	local ps = player:FindFirstChild("PlayerScripts")
	local mod = ps and ps:FindFirstChild("PlayerModule")
	local ok, pm = false, nil
	if mod then ok, pm = pcall(require, mod) end
	if ok and pm then pcall(function() if on then pm:GetControls():Enable() else pm:GetControls():Disable() end end) end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		if not on then saved.Walk, saved.Jump, saved.JH = (hum.WalkSpeed > 0.5 and hum.WalkSpeed or game:GetService("StarterPlayer").CharacterWalkSpeed), math.max(hum.JumpPower, 50), math.max(hum.JumpHeight, 7.2); hum.WalkSpeed = 0; hum.JumpPower = 0; hum.JumpHeight = 0
		elseif saved.Walk then hum.WalkSpeed = saved.Walk; hum.JumpPower = saved.Jump or 50; hum.JumpHeight = saved.JH or 7.2 end
	end
end
local function enter()
	if open then return end
	open = true
	scene = scene or build()
	scene.Parent = workspace
	applyKits()
	pcall(Life.SetActive, scene, true)
	saved.Type, saved.FOV = cam.CameraType, cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 60
	controls(false)
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= ui and g.Enabled and g.Name ~= "Garage" and g.Name ~= "FPSCounter" then hiddenGuis[g] = true; g.Enabled = false end
	end
	local garage = player.PlayerGui:FindFirstChild("Garage"); if garage then garage:SetAttribute("InFactory", true) end
	ui.Enabled = true
	right.Visible = false
	trackBtn.Visible = false
	sub.Text = "Choose a production line"
	paintPaths(nil)
	current = nil
	shot("Overview", true)
	lastShot = CFrame.lookAt(O + SHOTS.Overview[1], O + SHOTS.Overview[2])
	cam.CFrame = cam.CFrame * CFrame.new(0, 1, 1.5)
	shot("Overview")
end
local function leave()
	if not open then return end
	open = false
	if camTween then camTween:Cancel() end
	ui.Enabled = false
	if scene then pcall(Life.SetActive, scene, false); scene.Parent = nil end
	cam.CameraType = saved.Type or Enum.CameraType.Custom
	cam.FieldOfView = saved.FOV or 70
	controls(true)
	for g in hiddenGuis do g.Enabled = true end
	table.clear(hiddenGuis)
	local garage = player.PlayerGui:FindFirstChild("Garage"); if garage then garage:SetAttribute("InFactory", false) end
end
for id, b in paths do
	b.Activated:Connect(function() shot(id); showTree(id) end)
end
exitBtn.Activated:Connect(leave)
trackBtn.Activated:Connect(function()
	if not open then return end
	local go = not onTrack
	shot(go and "Track" or "Light")
	onTrack = go
	trackBtn.Text = go and "BACK TO THE LINE" or "VIEW TEST TRACK"
end)
-- the assault-gun line fires every few seconds while you're looking at it
task.spawn(function()
	while true do
		task.wait(2.2 + math.random() * 2.5)
		if open and current == "SPG" and scene and scene.Parent then pcall(spgVolley, scene) end
	end
end)
-- the artillery battery fires a salvo (one gun after another) every few seconds
task.spawn(function()
	while true do
		task.wait(5.5 + math.random() * 3)
		if open and current == "Arty" and scene and scene.Parent then pcall(artySalvo, scene) end
	end
end)
-- welding torches crackle: the glare flickers while the hall is open
task.spawn(function()
	while true do
		task.wait(0.06)
		if open and scene and scene.Parent then
			for _, w in scene:GetChildren() do
				if w.Name == "Welder" then
					local on = math.random() < 0.8
					local l = w:FindFirstChild("WeldGlare")
					if l then l.Brightness = on and (2 + math.random() * 3) or 0 end
					w.Transparency = on and 0 or 0.8
				end
			end
		end
	end
end)
-- keep the factory camera even if something else resets the camera while we're inside
game:GetService("RunService").RenderStepped:Connect(function()
	if open and cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
		if not (camTween and camTween.PlaybackState == Enum.PlaybackState.Playing) then cam.CFrame = lastShot end
	end
end)
-- other UI (tutorial) can pick a line: PlayerGui.FactoryUI.Select:Fire("Main" | "Light" | "Medium" | "Heavy")
local sel = Instance.new("BindableEvent"); sel.Name = "Select"; sel.Parent = ui
sel.Event:Connect(function(id) if open and paths[id] then shot(id); showTree(id) end end)
player:GetAttributeChangedSignal("Supplies"):Connect(function() if open and current then rSup.Text = tostring(player:GetAttribute("Supplies") or 0) end end)
player:GetAttributeChangedSignal("Upgrades"):Connect(function() if open then applyKits() end if open and current then showTree(current) end end)
UIS.InputBegan:Connect(function(input, gp)
	if not open then return end
	if input.KeyCode == Enum.KeyCode.ButtonB then leave() return end   -- (controller B, even with the cursor up)
	-- (Escape comes in game-processed - Roblox's own menu takes it too - so it's checked before that test)
	if input.KeyCode == Enum.KeyCode.Escape then leave() return end
	if gp then return end
end)
player.CharacterAdded:Connect(function() if open then leave() end end)
-- climbing into a tank (F) while the hall is open: leave it, or its menu stayed on screen over the gunsight
player:GetAttributeChangedSignal("Driving"):Connect(function() if open and player:GetAttribute("Driving") then leave() end end)
task.spawn(function()
	local garage = player:WaitForChild("PlayerGui"):WaitForChild("Garage", 30)
	local ev = garage and garage:WaitForChild("OpenUpgrades", 10)
	if ev then ev.Event:Connect(function() if open then leave() else enter() end end) end
end)

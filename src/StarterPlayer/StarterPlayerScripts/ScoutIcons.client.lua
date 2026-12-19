-- ScoutIcons — a pair of binoculars over every enemy your platoon currently has spotted
-- (server sets "SpottedAt" when a tank picks a target out; "Scouted" when a recon light tank did).
-- Gold binoculars = scouted by recon (the whole platoon can engage it).
local RunService = game:GetService("RunService")
local KEEP = 3.5          -- seconds an icon stays after the last sighting
local icons = {}

local RED = Color3.fromRGB(225, 38, 38)
local WHITE = Color3.fromRGB(250, 250, 248)
-- red line-art binoculars with three "spotted" rays above (drawn from frames, so no image upload)
local function make(model)
	local bb = Instance.new("BillboardGui")
	-- a small world-sized marker that shrinks with distance; seen through cover (owner, 5 Dec 2026: spotting is what
	-- shows you the enemy, so a spotted gun behind a wall or hedge still gets its binoculars)
	bb.Name = "ScoutIcon"; bb.Size = UDim2.fromOffset(44, 38); bb.AlwaysOnTop = true; bb.LightInfluence = 0
	bb.StudsOffsetWorldSpace = Vector3.new(0, 5.4, 0); bb.MaxDistance = 260; bb.ResetOnSpawn = false
	local function f(size, pos, rot, z)
		local x = Instance.new("Frame"); x.Size = size; x.Position = pos; x.AnchorPoint = Vector2.new(0.5, 0.5)
		x.Rotation = rot or 0; x.BorderSizePixel = 0; x.BackgroundColor3 = RED; x.ZIndex = z or 1; x.Parent = bb
		return x
	end
	local function ring(cx, cy, d, th, fill, z)
		local x = f(UDim2.fromOffset(d, d), UDim2.fromOffset(cx, cy), 0, z)
		x.BackgroundColor3 = WHITE; x.BackgroundTransparency = fill and 0 or 1
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = x
		local st = Instance.new("UIStroke"); st.Color = RED; st.Thickness = th; st.Parent = x
		return x
	end
	-- rays
	f(UDim2.fromOffset(2.5, 7), UDim2.fromOffset(22, 4.5), 0, 3)
	f(UDim2.fromOffset(2.5, 6), UDim2.fromOffset(13, 7.5), -45, 3)
	f(UDim2.fromOffset(2.5, 6), UDim2.fromOffset(31, 7.5), 45, 3)
	-- body over the two barrels
	local body = f(UDim2.fromOffset(30, 9), UDim2.fromOffset(22, 18), 0, 1)
	body.BackgroundColor3 = WHITE
	local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 5); bc.Parent = body
	local bs = Instance.new("UIStroke"); bs.Color = RED; bs.Thickness = 2.2; bs.Parent = body
	ring(22, 16.5, 5, 1.8, true, 4)            -- focus wheel
	-- the two lenses: outer barrel, inner glass, a glint
	for _, cx in { 11, 33 } do
		ring(cx, 26, 19, 2.6, true, 2)
		ring(cx, 26, 12, 1.8, true, 3)
		local g = f(UDim2.fromOffset(4, 1.6), UDim2.fromOffset(cx - 2.6, 23.2), -40, 4)
	end
	local us = Instance.new("UIScale"); us.Name = "Scale"; us.Parent = bb
	bb.Adornee = model.PrimaryPart or model:FindFirstChild("Root") or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
	bb.Parent = model
	return bb
end
-- recon-scouted targets pulse
local function tint(bb, scouted) bb:SetAttribute("Pulse", scouted) end
local function scan(folder, now, seen)
	if not folder then return end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") then
			local t = m:GetAttribute("SpottedAt")
			local sc = m:GetAttribute("Scouted")
			local dead = m:GetAttribute("Destroyed") or m:GetAttribute("Dead")
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health <= 0 then dead = true end
			if not dead and t and now - t < KEEP then
				seen[m] = true
				local bb = icons[m]
				if not bb or not bb.Parent then bb = make(m); icons[m] = bb end
				local isSc = sc ~= nil and now - sc < KEEP
				if bb:GetAttribute("Sc") ~= isSc then bb:SetAttribute("Sc", isSc); tint(bb, isSc) end
				-- just above a soldier's head / a tank's turret
				bb.StudsOffsetWorldSpace = hum and Vector3.new(0, 3.6, 0) or Vector3.new(0, 5.2, 0)
			end
		end
	end
end
local WORLD_W = 1.4        -- studs across (about a head's width)
local MAX_S = 0.7          -- never more than ~31 px, even up close
-- never less than ~13 px either: the icon used to switch off past ~125 studs, which is just where the guns on
-- a point's flanks sit (Seregelyes, owner 5 Dec 2026). It shows through cover (AlwaysOnTop on).
local MIN_S = 0.3
local acc = 0
RunService.RenderStepped:Connect(function()
	-- size each icon like a world object: px = studs * viewportH / (2 d tan(fov/2)), never bigger than the old icon
	local cam = workspace.CurrentCamera
	if not cam then return end
	local k = cam.ViewportSize.Y / (2 * math.tan(math.rad(cam.FieldOfView) / 2))
	for m, bb in icons do
		local a = bb.Adornee
		if a and a.Parent then
			local d = (a.Position + bb.StudsOffsetWorldSpace - cam.CFrame.Position).Magnitude
			local s = math.clamp(WORLD_W * k / math.max(d, 1) / 44, MIN_S, MAX_S)
			if bb:GetAttribute("Pulse") then s *= 1 + 0.12 * math.sin(os.clock() * 8) end
			bb.Enabled = true
			bb.Size = UDim2.fromOffset(44 * s, 38 * s)
			local us = bb:FindFirstChild("Scale"); if us then us.Scale = s end
		end
	end
end)
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	local now = workspace:GetServerTimeNow()
	local seen = {}
	local sq = workspace:FindFirstChild("Squads")
	scan(sq and sq:FindFirstChild("_Axis"), now, seen)
	scan(workspace:FindFirstChild("Enemies"), now, seen)
	for m, bb in icons do
		if not seen[m] then bb:Destroy(); icons[m] = nil end
	end
end)

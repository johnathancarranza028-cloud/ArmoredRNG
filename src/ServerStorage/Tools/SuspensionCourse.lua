--[[
	SuspensionCourse — an admin test lane, far away from every front, for watching the running gear work:
	the hull pitches and rolls over the ground, each road wheel rides up on its arm (TankFX), and the link-by-link
	tracks wrap round the wheels as they move.
	  Start(player, tankId, speed) -> ok, msg   builds the lane (once), puts that tank on it and drives it end to
	                                           end and back again, over and over, until Stop
	  Stop(player)                             takes the tank away and puts the player back where they were
	  Speed(n)                                 changes the driving speed while it runs
	Obstacles, in the order the tank meets them: washboard ripples, speed bumps, bumps under one track at a
	time (roll), logs, a rock garden, a ramp with a plateau, a side slope, a step with a drop.
	Everything sits ON the floor (nothing is sunk into anything).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local C = require(game.ReplicatedStorage.Squads.TankCatalog)

local M = {}
local ORIGIN = Vector3.new(4200, 150, 2600)       -- (well clear of every front and its backdrop)
local LEN, WID = 260, 12                           -- lane: runs from ORIGIN toward -Z
local FLOOR_T = 1

local course, run
local function part(cls, size, cf, color, mat, parent, name)
	local p = Instance.new(cls)
	p.Anchored = true; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	p.Name = name or "Part"
	p.Parent = parent
	return p
end
local DIRT = Color3.fromRGB(116, 98, 74)
local CONC = Color3.fromRGB(150, 146, 136)
local WOOD = Color3.fromRGB(104, 74, 46)
local ROCK = Color3.fromRGB(128, 122, 110)
local YEL = Color3.fromRGB(214, 176, 54)

-- a world point on the lane: x across (+ = the tank's right as it drives out), z = distance along it, y up from the floor
local function L(x, y, z) return ORIGIN + Vector3.new(x, y, -z) end

local function sign(parent, z, text)
	local post = part("Part", Vector3.new(0.3, 3.4, 0.3), CFrame.new(L(-WID / 2 - 1.2, 1.7, z)), WOOD, Enum.Material.Wood, parent, "SignPost")
	local board = part("Part", Vector3.new(0.2, 1.4, 5), CFrame.new(L(-WID / 2 - 1.2, 3.4 + 0.7, z)), Color3.fromRGB(40, 44, 38), nil, parent, "Sign")
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local g = Instance.new("SurfaceGui"); g.Face = face; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 60
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(236, 226, 196); t.Text = text
		local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0.05, 0); pad.PaddingRight = UDim.new(0.05, 0); pad.PaddingTop = UDim.new(0.12, 0); pad.PaddingBottom = UDim.new(0.12, 0); pad.Parent = t
		t.Parent = g; g.Parent = board
	end
	return post
end

-- a wedge from height h0 (at z0) to h1 (at z1) across x0..x1, sitting on the floor
local function slope(parent, x0, x1, z0, z1, h0, h1, color, mat)
	local lo, hi = math.min(h0, h1), math.max(h0, h1)
	local w, d = x1 - x0, z1 - z0
	if lo > 0 then part("Part", Vector3.new(w, lo, d), CFrame.new(L((x0 + x1) / 2, lo / 2, (z0 + z1) / 2)), color, mat, parent, "Base") end
	local rise = hi - lo
	if rise < 1e-3 then return end
	-- WedgePart: tallest at local +Z. Along the lane +z is world -Z, so a wedge rising along the lane is turned round
	local cf = CFrame.new(L((x0 + x1) / 2, lo + rise / 2, (z0 + z1) / 2))
	if h1 > h0 then cf *= CFrame.Angles(0, math.pi, 0) end
	part("WedgePart", Vector3.new(w, rise, d), cf, color, mat, parent, "Slope")
end
-- a wedge rising across the lane (for the side slope): low at x0, high at x1
local function cross(parent, x0, x1, z0, z1, h, color, mat)
	local cf = CFrame.new(L((x0 + x1) / 2, h / 2, (z0 + z1) / 2)) * CFrame.Angles(0, -math.pi / 2, 0)
	part("WedgePart", Vector3.new(z1 - z0, h, x1 - x0), cf, color, mat, parent, "CrossSlope")
end

local function build()
	if course and course.Parent then return course end
	local f = Instance.new("Model"); f.Name = "SuspensionCourse"
	f.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local half = WID / 2
	-- the lane, its kerbs and a walkway alongside to watch from
	part("Part", Vector3.new(WID, FLOOR_T, LEN + 20), CFrame.new(L(0, -FLOOR_T / 2, LEN / 2)), DIRT, Enum.Material.Ground, f, "Floor")
	for _, sx in { -1, 1 } do
		part("Part", Vector3.new(0.6, FLOOR_T + 0.3, LEN + 20), CFrame.new(L(sx * (half + 0.3), (0.3 - FLOOR_T) / 2, LEN / 2)), CONC, Enum.Material.Concrete, f, "Kerb")
	end
	part("Part", Vector3.new(6, FLOOR_T, LEN + 20), CFrame.new(L(half + 3.6, -FLOOR_T / 2, LEN / 2)), CONC, Enum.Material.Concrete, f, "Walkway")
	part("Part", Vector3.new(6, FLOOR_T, LEN + 20), CFrame.new(L(-half - 3.6, -FLOOR_T / 2, LEN / 2)), Color3.fromRGB(86, 104, 62), Enum.Material.Grass, f, "Verge")
	-- (walkway rail)
	for z = -8, LEN + 8, 8 do
		part("Part", Vector3.new(0.25, 1.2, 0.25), CFrame.new(L(half + 6.4, 0.6, z)), Color3.fromRGB(70, 70, 66), Enum.Material.Metal, f, "RailPost")
	end
	part("Part", Vector3.new(0.2, 0.2, LEN + 16), CFrame.new(L(half + 6.4, 1.3, LEN / 2)), Color3.fromRGB(70, 70, 66), Enum.Material.Metal, f, "Rail")
	-- start / finish lines
	for _, z in { 6, LEN - 6 } do part("Part", Vector3.new(WID, 0.02, 0.4), CFrame.new(L(0, 0.01, z)), Color3.fromRGB(230, 230, 224), nil, f, "Line") end

	local ob = Instance.new("Folder"); ob.Name = "Obstacles"; ob.Parent = f
	-- 1 washboard: low ridges every 1.3 studs
	sign(f, 18, "1  WASHBOARD")
	for i = 0, 13 do
		local z = 20 + i * 1.3
		slope(ob, -half, half, z, z + 0.65, 0, 0.16, DIRT, Enum.Material.Ground)
		slope(ob, -half, half, z + 0.65, z + 1.3, 0.16, 0, DIRT, Enum.Material.Ground)
	end
	-- 2 speed bumps (round, lying on the floor)
	sign(f, 44, "2  SPEED BUMPS")
	for i = 0, 2 do
		local z = 48 + i * 9
		part("Part", Vector3.new(WID, 0.6, 0.6), CFrame.new(L(0, 0.3, z)), YEL, nil, ob, "Bump").Shape = Enum.PartType.Cylinder
	end
	-- 3 one track at a time: bumps under the left, then the right (the hull rolls)
	sign(f, 72, "3  ONE-SIDE BUMPS")
	for i = 0, 5 do
		local z = 76 + i * 4.5
		local sx = (i % 2 == 0) and -1 or 1
		local x0, x1 = sx < 0 and -half or 0.5, sx < 0 and -0.5 or half
		slope(ob, x0, x1, z, z + 1.3, 0, 0.55, DIRT, Enum.Material.Ground)
		slope(ob, x0, x1, z + 1.3, z + 2.6, 0.55, 0, DIRT, Enum.Material.Ground)
	end
	-- 4 logs
	sign(f, 104, "4  LOGS")
	for i = 0, 2 do
		local z = 108 + i * 10
		local d = 0.7 + i * 0.12
		part("Part", Vector3.new(WID - 0.6, d, d), CFrame.new(L(0, d / 2, z)), WOOD, Enum.Material.Wood, ob, "Log").Shape = Enum.PartType.Cylinder
	end
	-- 5 rock garden (fixed seed, so it's the same course every time; no rock touches another)
	sign(f, 134, "5  ROCKS")
	local rng = Random.new(1944)
	local placed = {}
	local tries = 0
	while #placed < 28 and tries < 800 do
		tries += 1
		local sx, sz = rng:NextNumber(0.4, 0.9), rng:NextNumber(0.4, 0.9)
		local h = rng:NextNumber(0.18, 0.5)
		-- (two in three on the lines the tracks run, so every tank really goes over them)
		local x = rng:NextNumber() < 0.67 and ((rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(1.1, 2.2)) or rng:NextNumber(-half + 0.8, half - 0.8)
		local z = rng:NextNumber(137, 158)
		local r = math.max(sx, sz) * 0.95
		local clear = true
		for _, q in placed do if (Vector2.new(x, z) - q[1]).Magnitude < r + q[2] + 0.15 then clear = false break end end
		if clear then
			table.insert(placed, { Vector2.new(x, z), r })
			local cf = CFrame.new(L(x, h / 2, z)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			local col = ROCK:Lerp(Color3.fromRGB(62, 58, 52), rng:NextNumber(0.2, 0.8))
			-- a rounded boulder: an ellipsoid resting on the floor
			local s = part("Part", Vector3.new(sx * 1.3, h, sz * 1.3), cf, col, Enum.Material.Rock, ob, "Rock")
			local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = s
		end
	end
	-- 6 ramp up, plateau, ramp down
	sign(f, 164, "6  RAMP")
	slope(ob, -half, half, 168, 176, 0, 1.6, CONC, Enum.Material.Concrete)
	slope(ob, -half, half, 176, 184, 1.6, 1.6, CONC, Enum.Material.Concrete)
	slope(ob, -half, half, 184, 189, 1.6, 0, CONC, Enum.Material.Concrete)
	-- 7 side slope: the left track rides high
	sign(f, 194, "7  SIDE SLOPE")
	cross(ob, -half, half, 200, 214, 1.1, DIRT, Enum.Material.Ground)
	-- 8 a step up and a drop off it
	sign(f, 220, "8  STEP + DROP")
	slope(ob, -half, half, 224, 224.6, 0, 0.5, CONC, Enum.Material.Concrete)
	slope(ob, -half, half, 224.6, 236, 0.5, 0.5, CONC, Enum.Material.Concrete)
	f.Parent = workspace
	course = f
	return f
end
M.Build = build

-- ---------- driving ----------
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
local function ground(x, z)
	local o = L(x, 6, z)
	local h = workspace:Raycast(o, Vector3.new(0, -12, 0), rp)
	return h and (h.Position.Y - ORIGIN.Y) or 0
end
-- how high one track's front and back halves sit: on the bumps under it, the road wheels on their springs take
-- up to `give` of a bump before the hull itself has to rise
local function trackLine(x, zc, len, give)
	local n = 9
	local front, back = {}, {}
	for i = 0, n - 1 do
		local z = zc - len / 2 + len * i / (n - 1)
		local y = ground(x, z)
		table.insert(i < n / 2 and back or front, y)
	end
	local function settle(t)
		local mx, sum = -1e9, 0
		for _, y in t do mx = math.max(mx, y); sum += y end
		return math.max(sum / #t, mx - give)
	end
	return settle(front), settle(back)
end

-- the ground under one track's road wheels, front to back: { height, along (+ toward the front), side }
-- (side + = the tank's left, as the course's Roll)
local function trackPts(x, zc, len, out)
	local n = 9
	for i = 0, n - 1 do
		local a = -len / 2 + len * i / (n - 1)
		table.insert(out, { ground(x, zc + a), a, -x })
	end
end

function M.Stop(p)
	local r = run
	run = nil
	if not r then return false, "Nothing running" end
	if r.Conn then r.Conn:Disconnect() end
	if r.Model then r.Model:Destroy() end
	local pl = r.Player
	if pl and pl.Parent then
		pl:SetAttribute("SuspCourse", nil)
		local hrp = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
		if hrp and r.Back then pl.Character:PivotTo(r.Back) end
	end
	return true, "Suspension course stopped"
end

function M.Speed(n)
	n = tonumber(n)
	if not (run and n) then return false, "Nothing running" end
	run.Speed = math.clamp(n, 0, 20)
	return true, string.format("Course speed %d studs/s", run.Speed)
end

-- how the hull itself rides on each kind of suspension (the template's "Susp" attribute, as TankFX's wheels):
--   K / C   the pitch and roll spring (soft Christie springs let a T-34 pitch and bob, leaf springs hardly move)
--   Give    how much of a bump the road wheels swallow before the hull has to rise (their upward travel)
--   Squat   how far the hull sits back on its springs pulling away and dips its nose braking
-- (the same table the battles use: ServerStorage.Combat.HullRide)
local HullRide = require(game.ServerStorage.Combat.HullRide)
local HULL = HullRide.HULL
local ACCEL, BRAKE = 4, 5          -- studs/s²

function M.Start(p, id, speed)
	if run then M.Stop() end
	local spec = C.Tanks[id]
	if not spec then return false, "No tank called '" .. tostring(id) .. "'" end
	if spec.Soft then return false, spec.Name .. " has wheels, not tracks" end
	local tpl = game.ServerStorage.TankTemplates:FindFirstChild(spec.Template)
	if not tpl then return false, "No model for " .. spec.Name end
	local f = build()
	rp.FilterDescendantsInstances = { f }
	local sq = workspace:FindFirstChild("Squads") or Instance.new("Folder")
	sq.Name = "Squads"; sq.Parent = workspace
	local holder = sq:FindFirstChild("SuspTest") or Instance.new("Folder")
	holder.Name = "SuspTest"; holder.Parent = sq
	local m = tpl:Clone()
	m.Name = id .. "_Course"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local ext = m:GetExtentsSize()
	local z0, z1 = 6 + ext.Z / 2, LEN - 6 - ext.Z / 2
	m:PivotTo(CFrame.new(L(0, 0.2, z0)))
	local root = require(game.ServerStorage.Combat.TankRig).Rig(m)
	for _, d in root:GetChildren() do if d:IsA("AlignPosition") or d:IsA("AlignOrientation") then d.Enabled = false end end
	root.Anchored = true
	-- (the Root above the bottom of the tracks: the recorded track profile's lowest point - not the model's
	--  bounding box, which the Root block itself pokes below and set every tank 0.16 studs up in the air)
	local rootUp
	for _, t in m:GetChildren() do
		if t.Name == "Track" and t:IsA("BasePart") then
			local bot = t:GetAttribute("ProfBot")
			if typeof(bot) == "string" then
				for _, v in bot:split(",") do local y = tonumber(v); if y then rootUp = math.max(rootUp or -math.huge, -y) end end
			else
				local c = root.CFrame:PointToObjectSpace(t.Position)
				rootUp = math.max(rootUp or -math.huge, -(c.Y - t.Size.Y / 2))
			end
		end
	end
	rootUp = rootUp or 0
	m:SetAttribute("Owner", 0); m:SetAttribute("Short", spec.Short); m:SetAttribute("Speed", 0)
	m.Parent = holder
	-- the watcher stands on the walkway, level with the start
	local back
	local ch = p and p.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if hrp then
		back = ch:GetPivot()
		ch:PivotTo(CFrame.lookAt(L(WID / 2 + 3.6, 3, z0 + 4), L(0, 1, z0 + 4)))
	end
	if p then p:SetAttribute("SuspCourse", m.Name) end
	local hs = HULL[tpl:GetAttribute("Susp") or ""] or HULL.Torsion
	local r = { Model = m, Root = root, Player = p, Back = back, Speed = math.clamp(tonumber(speed) or 5, 1, 20), Z = z0, Dir = 1,
		Pitch = 0, Roll = 0, Y = 0, VP = 0, VR = 0, VY = 0, Pause = 1.5, V = 0, LastV = 0, Acc = 0 }
	run = r
	-- each track's centre line and the length of it on the ground (from the Track boxes, not the gun's reach)
	local trackX, len = HullRide.Footprint(m, root)
	r.Conn = RunService.Heartbeat:Connect(function(dt)
		if run ~= r or not m.Parent then if r.Conn then r.Conn:Disconnect() end return end
		if not (dt and dt > 1e-4) then return end
		dt = math.min(dt, 1 / 20)
		-- drive: pull away, hold the set speed, brake to a stop at the end, wait, then back down the lane
		if r.Pause > 0 then
			r.Pause -= dt
			r.V = 0
		else
			local left = r.Dir > 0 and (z1 - r.Z) or (r.Z - z0)
			local target = math.min(r.Speed, math.sqrt(2 * BRAKE * math.max(left, 0)))
			local sp = math.abs(r.V)
			if sp < target then sp = math.min(target, sp + ACCEL * dt) else sp = math.max(target, sp - BRAKE * dt) end
			r.V = sp * r.Dir
			r.Z += r.V * dt
			if left <= 0.02 or (sp < 0.05 and left < 0.3) then
				r.Z = r.Dir > 0 and z1 or z0
				r.V = 0; r.Dir = -r.Dir; r.Pause = 1.6
			end
		end
		local v = r.V
		-- (forward acceleration, smoothed: + = gaining speed toward the front)
		r.Acc += (((v - r.LastV) / dt) - r.Acc) * math.min(1, dt * 8)
		r.LastV = v
		local s10 = math.floor(v * 10 + 0.5) / 10
		if m:GetAttribute("Speed") ~= s10 then m:SetAttribute("Speed", s10) end
		-- the four corners the hull rests on
		local lf, lb = trackLine(-trackX, r.Z, len, hs.Give)
		local rf, rb = trackLine(trackX, r.Z, len, hs.Give)
		-- the weight shifts back when it pulls away (nose up) and forward when it brakes (nose down)
		local squat = math.clamp(r.Acc * 0.0075 * hs.Squat, -0.07, 0.07)
		-- the hull on its four spring corners under gravity (HullRide.Body): the springs only push it up, its own
		-- weight brings it down - no fixed ride height pulling it back, so no bounce and no floating
		if not r.Body then
			r.Body = { Y = (lf + lb + rf + rb) / 4, VY = 0, P = math.atan2(((lf + rf) - (lb + rb)) / 2, len / 2), VP = 0,
				Ro = math.atan2(((lf + lb) - (rf + rb)) / 2, trackX * 2), VR = 0 }
		end
		-- (each road wheel on its own spring: the hull rests on whatever is highest under the tracks)
		local pts = {}
		trackPts(-trackX, r.Z, len, pts)
		trackPts(trackX, r.Z, len, pts)
		local b = HullRide.Body(r.Body, dt, hs, pts, nil, nil, squat)
		r.Y, r.Pitch, r.Roll = b.Y, b.P, b.Ro
		local pos = L(0, r.Y + rootUp, r.Z)
		-- the tank faces down the lane (world -Z): pitch up = nose up as it climbs
		root.CFrame = CFrame.new(pos) * CFrame.Angles(r.Pitch, 0, -r.Roll)
	end)
	return true, spec.Name .. " is on the suspension course"
end

Players.PlayerRemoving:Connect(function(p) if run and run.Player == p then M.Stop() end end)
return M

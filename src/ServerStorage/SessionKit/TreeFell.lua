--[[
	TreeFell (session) — tanks drive trees over.
	Trees don't block anyone physically (their trunks don't collide: you walk past them, vehicles' paths go
	through them) but shells and sight lines still hit them. A vehicle that drives into one knocks it flat: it
	topples away from the tank in under a second with a crack and a puff of dust and lies there, no longer cover.
	Works on this player's own copy of the map (Props / Dressing / Nature), so nobody else's trees fall.
]]
local Kit = require(script.Parent.Kit)
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local RunService = game:GetService("RunService")

-- (LeafTree: JKyushu's and JLeyte's broad-leaf trees, which never fell before 11 Dec)
local TREE = { Tree = true, Pine = true, Birch = true, BareTree = true, Palm = true, PalmStump = true, LeafTree = true }
local trees = {}         -- { m = model, pos = base position, r = trunk radius }
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

local function scan()
	table.clear(trees)
	for _, n in { "Props", "Dressing", "Nature" } do
		local f = Kit.Map(n)
		if f then
			for _, m in f:GetChildren() do
				if m:IsA("Model") and TREE[m.Name] and not m:GetAttribute("Felled") then
					local trunk = m:FindFirstChild("Trunk")
					local cf, size = m:GetBoundingBox()
					local base = trunk and (trunk.Position - Vector3.new(0, trunk.Size.Y / 2, 0)) or (cf.Position - Vector3.new(0, size.Y / 2, 0))
					local r = trunk and math.min(trunk.Size.X, trunk.Size.Z) / 2 or 0.5
					table.insert(trees, { m = m, pos = base, r = r })
				end
			end
		end
	end
end

-- topple the tree away from the vehicle, pivoting on its foot
local function fell(t, dir: Vector3, speed: number)
	local m = t.m
	if m:GetAttribute("Felled") then return end
	m:SetAttribute("Felled", true)
	local parts = {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then p.CanCollide = false; p.CanQuery = false; table.insert(parts, p) end
	end
	dir = flat(dir); dir = dir.Magnitude > 0.05 and dir.Unit or Vector3.xAxis
	local axis = Vector3.yAxis:Cross(dir).Unit     -- tipping about this axis lays it down along dir
	local pivot = t.pos
	local start = {}
	for i, p in parts do start[i] = p.CFrame end
	local fallTo = math.rad(84 + math.random() * 6)
	local twist = (math.random() - 0.5) * 0.4
	local T = math.clamp(1.1 - speed * 0.03, 0.55, 1.0)
	Battle.Fx("Collapse", pivot + Vector3.new(0, 0.5, 0))
	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local k = math.min(1, (os.clock() - t0) / T)
		local a = fallTo * (k * k)                 -- slow to start, then it goes
		local rot = CFrame.new(pivot) * CFrame.fromAxisAngle(axis, a) * CFrame.Angles(0, twist * k, 0) * CFrame.new(-pivot)
		local list, cfs = {}, {}
		for i, p in parts do if p.Parent then table.insert(list, p); table.insert(cfs, rot * start[i]) end end
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		if k >= 1 then conn:Disconnect() end
	end)
	-- it lies there a while, then is cleared away
	task.delay(60, function()
		if m.Parent then
			for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.Transparency = 1 end end
		end
	end)
end

ZoneMap.Changed:Connect(function() task.delay(3, scan) end)
task.delay(3, scan)

local lastScan = os.clock()
local lastPos = setmetatable({}, { __mode = "k" })
while Kit.Alive() do
	-- (the private map copy arrives a folder a frame: look again now and then)
	if os.clock() - lastScan > 8 then lastScan = os.clock(); scan() end
	for u in Battle.Tanks do
		if not u.Destroyed and u.Pos and u.Model and u.Model.Parent and not (u.Spec and u.Spec.Static) then
			-- moving? (from its own motion: not every driver keeps a speed figure)
			local prev = lastPos[u]
			lastPos[u] = u.Pos
			local mv = prev and flat(u.Pos - prev) or Vector3.zero
			-- (on the move, or pressing on toward a destination: the drivers' obstacle probes see the trunk and
			-- pull up just short of it, so a tank that wants to go on knocks it down from there)
			local wants = u.Final ~= nil or u.Path ~= nil or u.Goal ~= nil
			if mv.Magnitude > 0.08 or wants then
				local hs = u.Model:GetAttribute("HullSize") or Vector3.new(4, 3, 7)
				local yaw = u.Yaw or 0
				local look = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
				local right = look:Cross(Vector3.yAxis)
				local moveDir = mv.Magnitude > 0.08 and mv.Unit or look
				for i = #trees, 1, -1 do
					local t = trees[i]
					if not t.m.Parent or t.m:GetAttribute("Felled") then table.remove(trees, i)
					else
						local v = flat(t.pos - u.Pos)
						if v.Magnitude < hs.Z + 4 and math.abs(t.pos.Y - u.Pos.Y) < 6 then
							local along, side = v:Dot(look), v:Dot(right)
							-- touching it, or right in front of the bow (within a few studs) as it drives on
							local reach = (along > 0) and (hs.Z / 2 + t.r + 3.2) or (hs.Z / 2 + t.r + 0.5)
							if moveDir:Dot(look) < 0 then reach = (along < 0) and (hs.Z / 2 + t.r + 3.2) or (hs.Z / 2 + t.r + 0.5) end
							if math.abs(along) < reach and math.abs(side) < hs.X / 2 + t.r + 0.25 then
								-- away from the hull, mostly the way it's driving
								local away = moveDir * 1.5 + (v.Magnitude > 0.05 and v.Unit * 0.6 or Vector3.zero)
								fell(t, away, mv.Magnitude / 0.15)
								table.remove(trees, i)
							end
						end
					end
				end
			end
		end
	end
	task.wait(0.15)
end
return true

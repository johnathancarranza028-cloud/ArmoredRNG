--[[
	EnemyArmor — enemy tanks, assault guns and trucks for the active area.
	  Spawn(id, cf, opts)     put a vehicle down (opts.Zone = zone it defends, opts.Route = {Vector3} for trucks)
	  DeployArea()            place the area's era-accurate armour (AreaDefs.Armour) on tactical positions
	  Clear()                 remove everything (area change)
	Behaviour:
	  · picks a defensive position near its zone: line of sight down the approach from the player's camp,
	    cover beside it, away from other tanks; parks with the hull angled ~30° to the threat (more effective
	    armour) — a casemate StuG faces it square so the gun bears
	  · holds that position; turns to angle its hull at any tank it spots, and if it is being hit from the
	    flank or rear, relocates once to a new position covering that direction, then holds again
	  · same sight / spotting / gunnery rules as the player's tanks (TankCombat), on side "Axis"
	  · trucks drive their route and are soft targets
]]
local PFS = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local Battle = require(game.ServerStorage.Combat.Battle)
local TankRig = require(game.ServerStorage.Combat.TankRig)
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local ZoneMap = require(game.ReplicatedStorage.Squads.ZoneMap)
local TC = require(game.ServerScriptService.SquadServer.TankCombat)

local E = {}
E.Units = {}
local folder
local function getFolder()
	local sq = workspace:FindFirstChild("Squads") or Instance.new("Folder")
	sq.Name = "Squads"; sq.Parent = workspace
	folder = sq:FindFirstChild("_Axis") or Instance.new("Folder")
	folder.Name = "_Axis"; folder.Parent = sq
	return folder
end
local TURN = math.rad(45)
local Steer = require(script.Parent.Steer)   -- no neutral steering
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function yawOf(v) return math.atan2(-v.X, -v.Z) end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.CollisionGroup = "Units"
local function refreshParams()
	local A = Battle.Area()
	local ex = { getFolder().Parent }
	if A:FindFirstChild("Zones") then table.insert(ex, A.Zones) end
	rp.FilterDescendantsInstances = ex
end
local function groundAt(x, z, nearY)
	-- probe from just above wheel height (not from high up, where tree canopies and roofs would be found)
	local h = workspace:Raycast(Vector3.new(x, nearY + 2.6, z), Vector3.new(0, -9, 0), rp)
	return h and h.Position
end
local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.CollisionGroup = "Units"
local function open(p, yaw)
	op.FilterDescendantsInstances = rp.FilterDescendantsInstances
	local cf = CFrame.new(p + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, yaw, 0)
	for _, q in workspace:GetPartBoundsInBox(cf, Vector3.new(5, 3, 9.5), op) do if q.CanCollide then return false end end
	return true
end

-- ---------- units ----------
local killed = Instance.new("BindableEvent")
E.Killed = killed.Event          -- (tankId)
local function onDestroyed(u, shooter)
	if u.Destroyed then return end
	u.Destroyed = true
	u.Path = nil; u.Speed = 0
	TC.Remove(u)
	Battle.Fx("Explosion", u.Pos + Vector3.new(0, 2, 0), Vector3.yAxis, u.Spec.Soft and 2.5 or 3.5)
	Battle.Text(u.Pos + Vector3.new(0, 5, 0), (u.Spec.Name or "Enemy tank") .. " destroyed!", Color3.fromRGB(150, 240, 130))
	for _, p in u.Model:GetDescendants() do
		if p:IsA("BasePart") then p.Color = p.Color:Lerp(Color3.fromRGB(20, 18, 16), 0.75) end
		if p:IsA("SurfaceAppearance") then p:Destroy() end
		if p:IsA("MeshPart") then p.TextureID = "" end
	end
	local fire = Instance.new("Fire"); fire.Size = 4; fire.Heat = 8; fire.Parent = u.Root
	local smoke = Instance.new("Smoke"); smoke.Color = Color3.fromRGB(30, 30, 30); smoke.Size = 3; smoke.RiseVelocity = 6; smoke.Opacity = 0.4; smoke.Parent = u.Root
	u.Model:SetAttribute("Destroyed", true)
	local ok, Profiles = pcall(require, game.ServerStorage.Profiles)
	if ok then Profiles.VehicleKilled(u.Spec) end
	killed:Fire(u.TankId)
end

local function rigSoft(m)
	local root = m.Root
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			q.Anchored = false; q.CanCollide = false; q.CanTouch = false; q.Massless = q ~= root; q.CollisionGroup = "Units"
			if q ~= root then local w = Instance.new("WeldConstraint"); w.Part0 = root; w.Part1 = q; w.Parent = q end
		end
	end
	require(script.Parent.WheelRig).Rig(m, root)
	root.CanQuery = false
	local a = Instance.new("Attachment"); a.Name = "Drive"; a.Parent = root
	local ap = Instance.new("AlignPosition"); ap.Mode = Enum.PositionAlignmentMode.OneAttachment; ap.Attachment0 = a; ap.RigidityEnabled = true; ap.Position = root.Position; ap.Parent = root
	local ao = Instance.new("AlignOrientation"); ao.Mode = Enum.OrientationAlignmentMode.OneAttachment; ao.Attachment0 = a; ao.RigidityEnabled = true; ao.CFrame = root.CFrame.Rotation; ao.Parent = root
	return root, ap, ao
end

function E.Spawn(id, cf, opts)
	opts = opts or {}
	local spec = C.Tanks[id]
	if not spec then warn("[EnemyArmor] unknown vehicle " .. tostring(id)) return end
	local tpl = game.ServerStorage.TankTemplates:FindFirstChild(spec.Template) or game.ServerStorage.VehicleTemplates:FindFirstChild(spec.Template)
	if not tpl then warn("[EnemyArmor] no template " .. spec.Template) return end
	refreshParams()
	local m = tpl:Clone()
	m.Name = id .. "_" .. (#E.Units + 1)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m:PivotTo(cf)
	local root, ap, ao, secs
	if spec.Soft then root, ap, ao = rigSoft(m) else root, ap, ao, secs = TankRig.Rig(m) end
	m:SetAttribute("Owner", 0); m:SetAttribute("State", "Holding"); m:SetAttribute("Short", spec.Short)
	m.Parent = getFolder()
	root:SetNetworkOwner(nil)
	local u = { Model = m, Root = root, AP = ap, AO = ao, Pos = cf.Position, Yaw = select(2, cf:ToOrientation()), Pitch = 0, Speed = 0,
		Side = "Axis", Index = #E.Units + 1, Short = spec.Short, Arrived = true, Secondaries = secs, Zone = opts.Zone, Route = opts.Route,
		Home = cf.Position, Threat = opts.Threat }
	if spec.Soft then
		u.Model:SetAttribute("TankId", id)
		local A = require(game.ServerStorage.Combat.Armor)
		A.Setup(u)
		u.Health = spec.Health; u.MaxHealth = spec.Health
		m:SetAttribute("Health", u.Health); m:SetAttribute("MaxHealth", u.MaxHealth); m:SetAttribute("Side", "Axis")
		Battle.Tanks[u] = true; Battle.TankByModel[m] = u
	else
		TC.Init(u)
		if u.Threat then u.WatchBearing = yawOf(u.Threat); u.WatchHalf = math.rad(55) end
	end
	u.OnDestroyed = onDestroyed
	u.TankId = id
	if opts.Route and #opts.Route > 0 then
		u.Path = { opts.Route[1] }; u.RouteI = 1; u.Arrived = false; u.Goal = opts.Route[1]
		m:SetAttribute("State", "Driving")
	end
	table.insert(E.Units, u)
	return u
end

function E.Clear()
	for _, u in E.Units do
		if not u.Destroyed then TC.Remove(u); u.Destroyed = true end
		if u.Model then u.Model:Destroy() end
	end
	table.clear(E.Units)
	if folder then folder:ClearAllChildren() end
end

-- ---------- tactical positions ----------
local function campPos()
	local Z = Battle.Area():FindFirstChild("Zones")
	local a = Z and Z:FindFirstChild("CampAssembly")
	return a and a.Position or Vector3.zero
end
-- best spot near `centre` to cover `threatDir` (unit, flat) from: sight down the approach, cover, spacing
function E.FindPosition(centre: Vector3, threatDir: Vector3, zone, avoid, radius)
	refreshParams()
	local best, bs, byaw
	local sightRp = RaycastParams.new(); sightRp.FilterType = Enum.RaycastFilterType.Exclude; sightRp.FilterDescendantsInstances = rp.FilterDescendantsInstances
	for ring = 0, 4 do
		local r = ring * (radius or 22) / 4
		local n = ring == 0 and 1 or ring * 7
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2 + ring * 0.37
			local x, z = centre.X + math.cos(a) * r, centre.Z + math.sin(a) * r
			local g = groundAt(x, z, centre.Y)
			if g and g.Y > 2.6 then
				local yaw = yawOf(threatDir)
				if open(g, yaw) and (not zone or ZoneMap.ZoneAt(g) == zone or r < 8) then
					local spaced = true
					for _, o in avoid or {} do if flat(o - g).Magnitude < 10 then spaced = false break end end
					if spaced then
						local eye = g + Vector3.new(0, 3, 0)
						local los = 0
						for _, dd in { 25, 45, 70 } do
							for _, side in { -0.35, 0, 0.35 } do
								local dir = (CFrame.Angles(0, side, 0) * CFrame.lookAt(Vector3.zero, threatDir)).LookVector
								local h = workspace:Raycast(eye, dir * dd, sightRp)
								if not h then los += 1 end
							end
						end
						local cover = 0
						local right = threatDir:Cross(Vector3.yAxis)
						for _, side in { -1, 1 } do
							local h = workspace:Raycast(g + Vector3.new(0, 1.5, 0), right * side * 7, sightRp)
							if h then cover += 1 end
						end
						-- something low in front (hull-down) is a bonus
						local front = workspace:Raycast(g + Vector3.new(0, 1.0, 0), threatDir * 6, sightRp)
						local score = los * 3 + cover * 2 + (front and 2 or 0) - r * 0.08
						if not bs or score > bs then best, bs, byaw = g, score, yaw end
					end
				end
			end
		end
	end
	return best, byaw
end

function E.DeployArea(list)
	E.Clear()
	refreshParams()
	local camp = campPos()
	local zones = {}
	for zi, z in ZoneMap.Data.Zones do if not z.home then table.insert(zones, zi) end end
	-- deeper zones (farther from camp) first for the heavier vehicles
	table.sort(zones, function(a, b) return flat(ZoneMap.FlagPos(a) - camp).Magnitude > flat(ZoneMap.FlagPos(b) - camp).Magnitude end)
	-- the point nearest the base camp is no-man's land at the start: nobody holds it
	if #zones > 1 then table.remove(zones) end
	local used = {}
	for i, id in list do
		local spec = C.Tanks[id]
		if spec then
			-- light tanks forward, heavies and assault guns at the back
			local heavy = spec.Type == "Heavy" or spec.Type == "SPG"
			local zi = heavy and zones[math.min(i, #zones)] or zones[math.max(1, #zones - (i - 1) % #zones)]
			zi = zi or zones[1]
			if zi then
				local flag = ZoneMap.FlagPos(zi)
				local threat = flat(camp - flag)
				threat = threat.Magnitude > 1 and threat.Unit or Vector3.new(0, 0, 1)
				local p, yaw = E.FindPosition(flag, threat, zi, used)
				if p then
					-- angle the hull ~30° off the threat (turreted tanks); square on for casemates
					local angle = spec.Casemate and 0 or math.rad(28) * (math.random() < 0.5 and -1 or 1)
					table.insert(used, p)
					E.Spawn(id, CFrame.new(p) * CFrame.Angles(0, yaw + angle, 0), { Zone = zi, Threat = threat })
				end
			end
		end
	end
	return #E.Units
end

-- ---------- driving ----------
local function planPath(u, goal)
	task.spawn(function()
		local path = PFS:CreatePath({ AgentRadius = 3, AgentHeight = 4.5, AgentCanJump = false, WaypointSpacing = 5, Costs = { TankNoGo = 40, TankRiver = math.huge } })
		local ok = pcall(function() path:ComputeAsync(u.Pos, goal) end)
		if ok and path.Status == Enum.PathStatus.Success then
			local pts = {}
			for k, w in path:GetWaypoints() do if k > 1 then table.insert(pts, w.Position) end end
			if #pts == 0 then pts = { goal } end
			u.Path = pts
		else
			u.Path = { goal }
		end
		u.Arrived = false
	end)
end
function E.MoveTo(u, goal, finalYaw)
	u.FinalYaw = finalYaw
	u.Goal = goal
	planPath(u, goal)
end
local function drive(u, dt)
	if u.Destroyed then return end
	local now = os.clock()
	local immobile = (u.ImmobileUntil and now < u.ImmobileUntil) or Battle.Modules.Immobile(u)
	if u.ImmobileUntil and not immobile then u.ImmobileUntil = nil; u.Model:SetAttribute("Immobile", false) end
	local vt = 0
	local top = (u.Spec and u.Spec.Speed or 10) * 0.75 * Battle.Modules.SpeedMul(u)
	if u.Spec and u.Spec.Static then u.Path = nil end
	if u.Path and #u.Path > 0 and not immobile then
		while #u.Path > 1 and flat(u.Path[1] - u.Pos).Magnitude < 3 do table.remove(u.Path, 1) end
		local to = flat(u.Path[1] - u.Pos)
		local remain = to.Magnitude
		for k = 1, #u.Path - 1 do remain += flat(u.Path[k + 1] - u.Path[k]).Magnitude end
		if remain < 1.2 then
			u.Path = nil; u.Arrived = true
		else
			local err = wrap(yawOf(to) - u.Yaw)
			Steer.Track(u, dt, err)
			local steer = Steer.Approach(u, err, to.Magnitude, #u.Path == 1, remain)
			u.Yaw += Steer.Turn(err, u.Speed, TURN, dt)
			local factor = math.clamp(1 - math.abs(err) / math.rad(60), 0, 1)
			vt = math.min(top * factor, math.sqrt(2 * 8 * math.max(remain - 0.4, 0)))
			if steer == "rev" then vt = -Steer.CREEP * 1.2
			elseif steer == "arrive" then vt = 0; u.Path = nil; u.Arrived = true
			elseif math.abs(err) > math.rad(8) then vt = math.max(vt, math.min(Steer.CREEP, top)) end
			-- trucks loop their route
			if u.Route and u.Path and #u.Path == 1 and remain < 3 then
				u.RouteI = (u.RouteI or 1) % #u.Route + 1
				u.Path = { u.Route[u.RouteI] }
			end
		end
	elseif u.Arrived and not immobile then
		-- parked: settle onto the ordered heading, or the hull turn the gunner asks for (casemates), or angle at a threat
		if u.Spec and u.Spec.Static then
			-- a towed gun never drives: the crew heave the trail round for a bigger traverse
			if u.WantHullYaw then u.Yaw += math.clamp(wrap(u.WantHullYaw - u.Yaw), -math.rad(14) * dt, math.rad(14) * dt) end
		else
			local want = u.WantHullYaw or u.FinalYaw
			local sv = want and Steer.Shuffle(u, want, now)
			if sv then vt = sv; u.Yaw += Steer.Turn(wrap(want - u.Yaw), u.Speed, TURN * 0.6, dt) else u.Shuffling = nil end
		end
	end
	local forced = Steer.Forced(u)
	if forced and u.Path and not immobile then vt = forced * Steer.CREEP * 1.2 end
	u.SteerLastVt = vt
	local acc = vt > u.Speed and 4 or 9
	u.Speed += math.clamp(vt - u.Speed, -acc * dt, acc * dt)
	local look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local np = u.Pos + look * u.Speed * dt
	local g = groundAt(np.X, np.Z, u.Pos.Y)
	if g and math.abs(g.Y - u.Pos.Y) < 2.4 then
		u.Pos = Vector3.new(np.X, u.Pos.Y + (g.Y - u.Pos.Y) * math.min(1, dt * 12), np.Z)
	else
		u.Speed = 0
		if u.Path and now > (u.NextReplan or 0) and u.Goal then u.NextReplan = now + 2; planPath(u, u.Goal) end
	end

	local f = groundAt(u.Pos.X + look.X * 3.2, u.Pos.Z + look.Z * 3.2, u.Pos.Y)
	local b = groundAt(u.Pos.X - look.X * 3.2, u.Pos.Z - look.Z * 3.2, u.Pos.Y)
	local pitch = (f and b) and math.clamp(math.atan2(f.Y - b.Y, 6.4), -0.35, 0.35) or 0
	u.Pitch += (pitch - u.Pitch) * math.min(1, dt * 8)
	local kp, kr = 0, 0
	if u.KickT0 then
		local t = now - u.KickT0
		if t < 1.2 then local env = (t < 0.05 and t / 0.05 or math.exp(-5.5 * (t - 0.05)) * math.cos(8.5 * (t - 0.05))); kp, kr = u.KickP * env, u.KickR * env else u.KickT0 = nil end
	end
	u.AP.Position = u.Pos
	u.AO.CFrame = CFrame.Angles(0, u.Yaw, 0) * CFrame.Angles(u.Pitch + kp, 0, kr)
	local s10 = math.floor(u.Speed * 2 + 0.5) / 2
	if s10 ~= u.LastSpd then u.LastSpd = s10; u.Model:SetAttribute("Speed", s10) end
end

-- ---------- tactics ----------
local function tactics(u, now)
	if u.Spec and u.Spec.Static then return end     -- towed guns hold their emplacement
	if u.Spec.Soft or u.Destroyed then return end
	-- a known enemy tank: angle the hull at it (the turret does the aiming)
	local threat
	for c, t in u.Known do
		if c.Pos and not c.Root and not c.Destroyed and now - t < 4 then
			if not threat or (c.Pos - u.Pos).Magnitude < (threat.Pos - u.Pos).Magnitude then threat = c end
		end
	end
	if threat and u.Arrived and not u.Spec.Casemate then
		local b = yawOf(flat(threat.Pos - u.Pos))
		-- keep the nearer front corner toward him: hull ~30° off his bearing
		local sgn = wrap(u.Yaw - b) >= 0 and 1 or -1
		u.FinalYaw = b + sgn * math.rad(30)
	end
	-- hit from the flank or rear: relocate once to cover that direction, then hold
	if u.LastHit and now - u.LastHit < 1 and not u.Relocated and u.LastHitDir then
		local from = flat(-u.LastHitDir)
		local rel = math.abs(wrap(yawOf(from) - u.Yaw))
		if rel > math.rad(70) and from.Magnitude > 0.1 then
			u.Relocated = true
			local avoid = {}
			for _, o in E.Units do if o ~= u and not o.Destroyed then table.insert(avoid, o.Pos) end end
			local p, yaw = E.FindPosition(u.Pos, from.Unit, nil, avoid, 16)
			if p and flat(p - u.Pos).Magnitude > 3 then
				E.MoveTo(u, p, yaw + (u.Spec.Casemate and 0 or math.rad(28)))
				u.Model:SetAttribute("State", "Repositioning")
				Battle.Text(u.Pos + Vector3.new(0, 5, 0), u.Spec.Short .. " is repositioning", Color3.fromRGB(255, 190, 120))
			else
				u.FinalYaw = yawOf(from.Unit) + (u.Spec.Casemate and 0 or math.rad(28))
			end
		end
	end
	if u.Arrived and u.Model:GetAttribute("State") == "Repositioning" then u.Model:SetAttribute("State", "Holding") end
end

-- ---------- loop ----------
RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local now = os.clock()
	local alive, tanks = {}, {}
	for _, u in E.Units do if not u.Destroyed then table.insert(alive, u); if not u.Spec.Soft then table.insert(tanks, u) end end end
	for _, u in alive do
		local ok, err = pcall(drive, u, dt)
		if not ok then warn("[EnemyArmor drive] " .. tostring(err)) end
		if not u.Spec.Soft then
			if now > (u.NextSense or 0) then
				u.NextSense = now + 0.2
				local ok2, err2 = pcall(TC.Sense, u, now, tanks)
				if not ok2 then warn("[EnemyArmor sense] " .. tostring(err2)) end
				pcall(tactics, u, now)
			end
			local ok3, err3 = pcall(TC.Step, u, dt, now)
			if not ok3 then warn("[EnemyArmor combat] " .. tostring(err3)) end
		end
	end
end)
return E
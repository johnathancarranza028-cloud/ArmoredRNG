--[[
	EnemyServer — German infantry (mini R15 soldiers) defending the city.
	  Poses (attribute "Pose", animated on clients): Walk · Run · Cover · Peek · Aim · Prep · Idle · Knocked · Dead
	  Riflemen hold windows/barricades, ducking into cover and peeking out to fire (rifles only spark on armour).
	  AT troops (Panzerfaust) pop up, aim, fire a rocket that damages tanks by armour facing, then often relocate,
	  hunting for spots that see a tank's side or rear.
	  Movement: outdoor PathfindingService to the door, then the building's nav graph (corridors, partition doors, stairs).
	  Fixed strength: the garrison and the patrol are placed once at the start - nobody respawns.
	  Fireteams: each zone's men split into one or two teams; two teams set up a crossfire on the way in,
	  one team holds a corner / strongpoint. Hedgehogs are never used as cover.
	  Ambush: an unspotted Panzerfaust man in cover waits for a tank to show its side/rear or get busy with
	  someone else, then pops up and fires fast. Once spotted he has lost the surprise.
	  Falls: windows are railed so nobody walks out of them; a man who does fall is knocked down or killed.
	  A patrol walks Avenue Barricade west <-> east; when it hears fighting or sees a tank it takes cover in that zone.
]]
local PFS = game:GetService("PathfindingService")
local Debris = game:GetService("Debris")
local Battle = require(game.ServerStorage.Combat.Battle)
local ZoneMap = require(game.ReplicatedStorage.Squads.ZoneMap)
local TEMPL = game.ServerStorage.EnemyTemplates
-- all enemy infantry lives in one folder; the active area is re-scanned whenever the campaign moves on
local folder = workspace:FindFirstChild("Enemies") or Instance.new("Folder"); folder.Name = "Enemies"; folder.Parent = workspace
local L = workspace.Areas:WaitForChild(ZoneMap.Area)
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)

local ZONE_CAP, AT_RATIO = 5, 0.3
local TROOPS_KEY, TROOPS_SECTOR = 3, 2      -- men per named zone / per unnamed sector (fixed, no respawns)
local AMBUSH_RANGE = 42
local ROCKETS_PER_MAN = 2   -- Panzerfausts are single-shot tubes: each AT man carries two
local FALL_KNOCK, FALL_KILL = 3.5, 10
local AT_RANGE, RIFLE_RANGE, ROCKET_SPEED = 70, 90, 55
local WALK_SPEED, RUN_SPEED, PATROL_SPEED = 7.5, 13, 5
local PATROL_ZONE = "AvenueBarricade"

local ammoOf, useAmmo, reloadOf
-- ---------------- positions (rebuilt per area) ----------------
local positions, graphs = {}, {}
local rayDown = RaycastParams.new(); rayDown.FilterType = Enum.RaycastFilterType.Exclude
local overlap = OverlapParams.new(); overlap.FilterType = Enum.RaycastFilterType.Exclude
local function openSpot(p: Vector3)
	for _, q in workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.new(0, 1.7, 0)), Vector3.new(1.4, 2.6, 1.4), overlap) do
		if q.CanCollide and q.CollisionGroup ~= "Debris" then return false end
	end
	return true
end
local function scanArea()
	L = workspace.Areas:WaitForChild(ZoneMap.Area)
	table.clear(positions); table.clear(graphs)
	local ex = { folder, L.Zones, workspace:FindFirstChild("Squads") }
	rayDown.FilterDescendantsInstances = ex
	local ex2 = table.clone(ex); if L:FindFirstChild("Ground") then table.insert(ex2, L.Ground) end
	overlap.FilterDescendantsInstances = ex2
	local campPos = L.Zones:FindFirstChild("CampAssembly") and L.Zones.CampAssembly.Position or Vector3.new(L:GetPivot().X, 0, L:GetPivot().Z + 200)
	local buildings = L:FindFirstChild("Buildings") or Instance.new("Folder")
	local barricadeFolder = L:FindFirstChild("Barricades") or Instance.new("Folder")
	for _, b in buildings:GetChildren() do
		local nav = b:FindFirstChild("Nav")
		if nav then
			local g = { nodes = {}, building = b }
			for _, p in nav:GetChildren() do
				if p.Name == "Nav" then
					local links = {}
					for id in string.gmatch(p:GetAttribute("Links") or "", "[^,]+") do table.insert(links, id) end
					g.nodes[p:GetAttribute("Id")] = { pos = p.Position - Vector3.new(0, 0.2, 0), links = links, part = p }
				end
			end
			for _, p in nav:GetChildren() do
				if p.Name == "FiringPos" then
					table.insert(positions, { part = p, cf = p.CFrame, pos = p.Position, building = b, graph = g, access = p:GetAttribute("Access"),
						link = p:GetAttribute("Link"), kind = p:GetAttribute("Kind"), zone = ZoneMap.ZoneAt(p.Position), indoor = true })
				end
			end
			graphs[b] = g
		end
	end

	-- window rails: invisible, collide with infantry only, so nobody walks out of an upper window
	do
		local PhysicsService = game:GetService("PhysicsService")
		pcall(function() PhysicsService:RegisterCollisionGroup("InfantryRail") end)
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			if g.name ~= "InfantryRail" then PhysicsService:CollisionGroupSetCollidable("InfantryRail", g.name, g.name == "Infantry") end
		end
		PhysicsService:CollisionGroupSetCollidable("InfantryRail", "InfantryRail", false)
		for _, b in buildings:GetChildren() do
			if b:FindFirstChild("Nav") then
				local rails = b:FindFirstChild("Rails") or Instance.new("Folder"); rails.Name = "Rails"; rails.Parent = b
				rails:ClearAllChildren()
				for _, w in b:GetDescendants() do
					if w:IsA("BasePart") and w.Name == "Window" then
						local r = Instance.new("Part"); r.Name = "Rail"; r.Anchored = true; r.CanQuery = false; r.CanTouch = false
						r.Transparency = 1; r.CollisionGroup = "InfantryRail"
						local sz = w.Size
						r.Size = Vector3.new(math.max(sz.X, 0.6) + 0.3, sz.Y + 0.6, math.max(sz.Z, 0.6) + 0.3)
						r.CFrame = w.CFrame; r.Parent = rails
					end
				end
			end
		end
	end

	-- street cover behind barricades (on the side away from the attackers' camp)
	for _, bar in barricadeFolder:GetChildren() do
		local ok, cf, size = pcall(function() if bar:IsA("Model") then return bar:GetBoundingBox() end return bar.CFrame, bar.Size end)
		if ok and cf and size.Y > 0.8 and bar.Name ~= "Hedgehog" then
			local axes = { { cf.RightVector, size.X, cf.LookVector, size.Z }, { cf.LookVector, size.Z, cf.RightVector, size.X } }
			local a = axes[size.X < size.Z and 1 or 2]
			local toCamp = campPos - cf.Position
			local n = a[1]:Dot(toCamp) < 0 and a[1] or -a[1]
			n = Vector3.new(n.X, 0, n.Z).Unit
			local along = Vector3.new(a[3].X, 0, a[3].Z).Unit
			for _, t in { -0.3, 0.3 } do
				local p = cf.Position + n * (a[2] / 2 + 0.9) + along * (a[4] * t)
				local hit = workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), rayDown)
				if hit and openSpot(hit.Position) then
					table.insert(positions, { cf = CFrame.lookAt(hit.Position, hit.Position - n), pos = hit.Position, access = "Path", kind = "Barricade",
						zone = ZoneMap.ZoneAt(hit.Position), indoor = false })
				end
			end
		end
	end

	-- building corners: kneel against one face just short of the corner, look out past it
	for _, b in buildings:GetChildren() do
		if b:IsA("Model") then
			local cf, size = b:GetBoundingBox()
			local base = CFrame.new(cf.Position.X, 0, cf.Position.Z) * cf.Rotation
			local hx, hz = size.X / 2, size.Z / 2
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					for _, face in { "X", "Z" } do
						local nA = face == "X" and base.RightVector * sx or base.LookVector * -sz
						local nB = face == "X" and base.LookVector * -sz or base.RightVector * sx
						local corner = base.Position + base.RightVector * hx * sx - base.LookVector * hz * sz
						local p = corner + nA * 0.9 - nB * 0.8
						local hit = workspace:Raycast(Vector3.new(p.X, cf.Position.Y + size.Y / 2 + 5, p.Z), Vector3.new(0, -size.Y - 20, 0), rayDown)
						if hit and hit.Position.Y < 6 and openSpot(hit.Position) then
							local g = hit.Position
							table.insert(positions, { cf = CFrame.lookAt(g, g + Vector3.new(nB.X, 0, nB.Z)), pos = g, access = "Path", kind = "Corner",
								zone = ZoneMap.ZoneAt(g), indoor = false, building = nil })
						end
					end
				end
			end
		end
	end
	-- foxholes / trench spots / bunker slits marked by area builders (FirePoint parts, facing the attackers)
	local marks = L:FindFirstChild("FirePoints")
	if marks then
		for _, p in marks:GetChildren() do
			if p:IsA("BasePart") then
				local g = p.Position - Vector3.new(0, p.Size.Y / 2, 0)
				table.insert(positions, { cf = CFrame.new(g) * p.CFrame.Rotation, pos = g, access = "Path", kind = p:GetAttribute("Kind") or "Barricade",
					zone = ZoneMap.ZoneAt(g), indoor = false })
			end
		end
	end
end
scanArea()
local function broken(fp) return fp.part and (not fp.part.Parent or fp.part:GetAttribute("Broken")) end
local function axisZone(z) local zd = z > 0 and ZoneMap.Data.Zones[z]; return zd and ZoneMap.Owner(z) ~= "Allied" and not zd.home or false end

-- ---------------- soldiers ----------------
local function setPose(s, p) if s.Pose ~= p then s.Pose = p; s.Model:SetAttribute("Pose", p) end end
local function face(s, point: Vector3)
	local p = s.Root.Position
	local d = Vector3.new(point.X - p.X, 0, point.Z - p.Z)
	if d.Magnitude > 0.05 then s.Root.CFrame = CFrame.lookAt(p, p + d) end
end
local function release(s) if s.Cover then s.Cover.occupant = nil; s.Cover = nil end end
local function spawnSoldier(role: string, cf: CFrame, fp)
	local fac = TEMPL:FindFirstChild(ZoneMap.Def.Enemy) or TEMPL.Germany
	local m = (fac:FindFirstChild(role) or TEMPL.Germany[role]):Clone()
	m:PivotTo(cf + Vector3.new(0, 1.75, 0))
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CollisionGroup = "Infantry" end end
	m.Parent = folder
	m.HumanoidRootPart:SetNetworkOwner(nil)
	local hum = m.Humanoid
	hum.WalkSpeed = WALK_SPEED
	local s = { Model = m, Hum = hum, Root = m.HumanoidRootPart, Role = role, Reload = 0, NextShot = os.clock() + math.random() * 2,
		NextThink = 0, NextFlank = os.clock() + 4, Moving = false, Gen = 0, ToggleAt = os.clock() + math.random() * 3 }
	hum.Died:Connect(function()
		if not s.Dead then require(game.ServerStorage.Profiles).AwardAll(8, "Enemy down") end
		s.Dead = true
		release(s)
		Battle.Soldiers[s] = nil; Battle.SoldierByModel[m] = nil
		m:SetAttribute("Pose", "Dead")
		local hrp = m:FindFirstChild("HumanoidRootPart")
		if hrp then
			local p = hrp.Position
			hrp.Anchored = true
			hrp.CFrame = CFrame.new(p) * (hrp.CFrame - hrp.CFrame.Position)
		end
		Debris:AddItem(m, 12)
	end)
	Battle.Soldiers[s] = true; Battle.SoldierByModel[m] = s
	m:SetAttribute("Role", role)
	if fp then
		fp.occupant = s; s.Cover = fp; s.InBuilding = fp.building
		s.Node = (fp.link and fp.link ~= "") and fp.link or nil
		s.AtCover = true; hum.AutoRotate = false
		setPose(s, "Cover")
	else
		setPose(s, "Idle")
	end
	return s
end

-- ---------------- movement ----------------
local function walkTo(s, pos: Vector3, gen): boolean
	local hum, root = s.Hum, s.Root
	hum:MoveTo(pos)
	local t0, lastT, last, issued = os.clock(), os.clock(), root.Position, os.clock()
	local limit = (root.Position - pos).Magnitude / math.max(hum.WalkSpeed, 1) + 3
	while not s.Dead and s.Gen == gen do
		local flatD = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z).Magnitude
		if flatD < 1.25 and math.abs((root.Position.Y - 1.75) - pos.Y) < 2.5 then return true end
		local now = os.clock()
		if now - t0 > limit then return false end
		if (root.Position - last).Magnitude > 0.35 then last = root.Position; lastT = now
		elseif now - lastT > 1.4 then return false end
		if now - issued > 5 then hum:MoveTo(pos); issued = now end
		task.wait(0.1)
	end
	return false
end
local function pathTo(s, pos: Vector3, gen): boolean
	for attempt = 1, 3 do
		if s.Dead or s.Gen ~= gen then return false end
		local path = PFS:CreatePath({ AgentRadius = 0.8, AgentHeight = 3.2, AgentCanJump = false, WaypointSpacing = 3 })
		local ok = pcall(function() path:ComputeAsync(s.Root.Position, pos) end)
		if ok and path.Status == Enum.PathStatus.Success then
			local fine = true
			for i, w in path:GetWaypoints() do
				if i > 1 and not walkTo(s, w.Position, gen) then fine = false break end
			end
			if fine then return true end
		elseif attempt == 3 then
			return walkTo(s, pos, gen)
		end
		task.wait(0.3)
	end
	return false
end
local function bfs(g, from: string, to: string)
	local prev, q, seen = {}, { from }, { [from] = true }
	while #q > 0 do
		local id = table.remove(q, 1)
		if id == to then
			local route = {}
			while id do table.insert(route, 1, id); id = prev[id] end
			return route
		end
		for _, n in (g.nodes[id] and g.nodes[id].links or {}) do
			local node = g.nodes[n]
			if node and not seen[n] and not node.part:GetAttribute("Broken") then seen[n] = true; prev[n] = id; table.insert(q, n) end
		end
	end
	return nil
end
local function followGraph(s, g, route, gen)
	for i = 2, #route do
		if not walkTo(s, g.nodes[route[i]].pos, gen) then return false end
		s.Node = route[i]
	end
	return true
end
-- walk (or run) to a firing position; returns true when standing in it
local function goTo(s, fp, run): boolean
	s.Gen += 1
	local gen = s.Gen
	s.Moving = true; s.AtCover = false; s.Hum.AutoRotate = true
	s.Hum.WalkSpeed = run and RUN_SPEED or WALK_SPEED
	setPose(s, run and "Run" or "Walk")
	release(s); fp.occupant = s; s.Cover = fp
	local ok = true
	if s.InBuilding and s.InBuilding ~= fp.building and graphs[s.InBuilding] and s.Node and graphs[s.InBuilding].nodes[s.Node] then
		local g = graphs[s.InBuilding]
		local r = bfs(g, s.Node, "Out")
		if r then ok = followGraph(s, g, r, gen) end
		s.InBuilding, s.Node = nil, nil
	end
	if ok then
		if fp.access == "Graph" then
			local g = fp.graph
			if s.InBuilding ~= fp.building then
				ok = g.nodes.Out and pathTo(s, g.nodes.Out.pos, gen) or false
				if ok then s.InBuilding = fp.building; s.Node = "Out" end
			end
			if ok then
				local r = bfs(g, s.Node or "Out", fp.link)
				ok = r and followGraph(s, g, r, gen) or false
			end
			if ok then ok = walkTo(s, fp.pos, gen) end
		else
			ok = pathTo(s, fp.pos, gen)
			if ok and fp.building then s.InBuilding = fp.building end
		end
	end
	if s.Gen ~= gen or s.Dead then return false end
	s.Moving = false
	s.Hum.WalkSpeed = WALK_SPEED
	if not ok then release(s); setPose(s, "Idle"); return false end
	s.AtCover = true; s.Hum.AutoRotate = false
	s.Root.CFrame = CFrame.new(s.Root.Position) * fp.cf.Rotation
	setPose(s, fp.kind == "Skirmish" and "Aim" or "Cover")
	s.ToggleAt = os.clock() + 1 + math.random() * 1.5
	s.WindowOpen = false
	return true
end
-- smash the pane in front before shooting through it
local function knockWindow(s)
	if s.WindowOpen or not s.Cover or not s.Cover.building then s.WindowOpen = true return end
	s.WindowOpen = true
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { s.Cover.building }
	local head = s.Root.Position + Vector3.new(0, 0.5, 0)
	for _, off in { Vector3.zero, Vector3.new(0, 0.6, 0), Vector3.new(0, -0.5, 0) } do
		local hit = workspace:Raycast(head + off, s.Cover.cf.LookVector * 3, rp)
		if hit and hit.Instance.Name == "Window" then
			Battle.Fx("Glass", hit.Instance.Position, s.Cover.cf.LookVector)
			hit.Instance:Destroy(); Battle.RefreshGlass()
			break
		end
	end
end
local function freePositions(filter)
	local out = {}
	for _, fp in positions do
		if not fp.occupant and not broken(fp) and fp.access ~= "Spawn" and axisZone(fp.zone) and (not filter or filter(fp)) then table.insert(out, fp) end
	end
	return out
end
local function seekCover(s, maxDist, run, zone)
	local best, bd
	for _, fp in freePositions(zone and function(fp) return fp.zone == zone end or nil) do
		local d = (fp.pos - s.Root.Position).Magnitude + (fp.indoor and 0 or 12)
		if d < (maxDist or 90) and (not bd or d < bd) then best, bd = fp, d end
	end
	if not best and zone then return seekCover(s, maxDist, run, nil) end
	if best then task.spawn(goTo, s, best, run) end
	return best ~= nil
end

-- ---------------- sight & weapons ----------------
local function sightParams()
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local list = { folder, L.Zones }
	for _, g in Battle.Glass do table.insert(list, g) end
	if L:FindFirstChild("Buildings") then
		for _, b in L.Buildings:GetChildren() do local n = b:FindFirstChild("Nav"); if n then table.insert(list, n) end end
	end
	rp.FilterDescendantsInstances = list
	return rp
end
local function eyeOf(s)
	local e = s.Root.Position + Vector3.new(0, 0.65, 0)
	if s.AtCover and s.Cover and s.Cover.indoor then e += s.Cover.cf.LookVector * 0.75 end
	return e
end
local function canSee(s, u, rp)
	local eye = eyeOf(s)
	local last
	for _, h in { 2.4, 1.3 } do
		local aim = u.Pos + Vector3.new(0, h, 0)
		local hit = workspace:Raycast(eye, aim - eye, rp)
		if hit and Battle.UnitFromPart(hit.Instance) == u then return true, hit end
		last = hit
	end
	return false, last
end
local function nearestTank(pos, range)
	local best, bd
	for u in Battle.Tanks do
		if not u.Destroyed and u.Side ~= "Axis" and not u.InSafe then
			local d = (u.Pos - pos).Magnitude
			if d < range and (not bd or d < bd) then best, bd = u, d end
		end
	end
	return best, bd
end
local function muzzle(s)
	if s.AtCover and s.Cover and s.Cover.indoor then return eyeOf(s) + s.Cover.cf.LookVector * 0.15 end
	local a = s.Model:FindFirstChild("Muzzle", true)
	return a and a.WorldPosition or (s.Root.Position + Vector3.new(0, 0.8, 0))
end
-- anti-tank weapons: single-shot rockets (Panzerfaust) or an AT rifle (unlimited rounds, weaker, faster)
local function isRifleAT(s) return s.Model:GetAttribute("ATWeapon") == "ATRifle" end
function ammoOf(s) return isRifleAT(s) and math.huge or (s.Rockets or ROCKETS_PER_MAN) end
function useAmmo(s) if not isRifleAT(s) then s.Rockets = ammoOf(s) - 1 end end
function reloadOf(s) return isRifleAT(s) and 6 or 14 end
local function fireATRifle(s, u)
	local from = muzzle(s)
	local aim = u.Pos + Vector3.new(0, 1.4, 0)
	local dir = (aim - from).Unit
	dir = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles((math.random() - 0.5) * 0.02, (math.random() - 0.5) * 0.02, 0)).LookVector
	local rp = Battle.ShotParams({ folder })
	local hit = workspace:Raycast(from, dir * 120, rp)
	local to = hit and hit.Position or from + dir * 120
	Battle.Fx("Tracer", from, to, "ATRifle")
	Battle.Fx("Rifle", from, to)
	s.Model:SetAttribute("ShotT", workspace:GetServerTimeNow())
	Battle.Noise(from, 50)
	local tank = hit and Battle.UnitFromPart(hit.Instance)
	if tank then
		local atGun = ({ Japan = "Type97AT", USSR = "PTRD" })[ZoneMap.Def.Enemy] or "PzB39"
		Battle.ShellHit(tank, hit.Instance, hit.Position, dir, atGun, (hit.Position - from).Magnitude, s)
	end
end
local function fireRocket(s, u)
	if isRifleAT(s) then return fireATRifle(s, u) end
	local from = muzzle(s)
	local aim = u.Pos + Vector3.new(0, 1.4, 0) + Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw)) * (u.Speed or 0) * 0.5
	local dir = (aim - from).Unit
	dir = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles((math.random() - 0.5) * 0.03, (math.random() - 0.5) * 0.03, 0)).LookVector
	local rp = Battle.ShotParams({ folder })
	local hit = workspace:Raycast(from, dir * 100, rp)
	local to = hit and hit.Position or from + dir * 100
	local t = (to - from).Magnitude / ROCKET_SPEED
	Battle.Fx("Rocket", from, to, t)
	s.Model:SetAttribute("ShotT", workspace:GetServerTimeNow())
	Battle.Noise(from, 60)
	task.delay(t, function()
		local h2 = workspace:Raycast(from, dir * ((to - from).Magnitude + 3), rp)
		if h2 then
			local tank = Battle.UnitFromPart(h2.Instance)
			if tank then
				Battle.Fx("Explosion", h2.Position, h2.Normal, 1.1)
				Battle.ShellHit(tank, h2.Instance, h2.Position, dir, "Panzerfaust", (h2.Position - from).Magnitude, s)
			else
				Battle.Explode(h2.Position, h2.Normal, 2.0, h2.Instance, dir, 0.8)
			end
		else
			Battle.Fx("Explosion", to, Vector3.yAxis, 1.0)
		end
	end)
end
-- AT: a firing spot that sees the tank's side or rear (windows/barricades first, then open ground)
local function flankSpot(s, u)
	local best, bs
	local fwd = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local rp = sightParams()
	for _, fp in freePositions(function(fp) local d = (fp.pos - u.Pos).Magnitude; return d > 14 and d < AT_RANGE - 5 end) do
		local eye = fp.pos + Vector3.new(0, 2.4, 0) + (fp.indoor and fp.cf.LookVector * 0.75 or Vector3.zero)
		local hit = workspace:Raycast(eye, (u.Pos + Vector3.new(0, 2, 0)) - eye, rp)
		if hit and Battle.UnitFromPart(hit.Instance) == u then
			local to = Vector3.new(fp.pos.X - u.Pos.X, 0, fp.pos.Z - u.Pos.Z).Unit
			local ang = math.deg(math.acos(math.clamp(to:Dot(fwd), -1, 1)))
			local score = ang / 60 + (fp.pos.Y - u.Pos.Y > 4 and 1.5 or 0) - (fp.pos - s.Root.Position).Magnitude / 40
			if not bs or score > bs then best, bs = fp, score end
		end
	end
	for _, R in { 34, 46 } do
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			local p = u.Pos + Vector3.new(math.cos(a), 0, math.sin(a)) * R
			local g = workspace:Raycast(p + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), rayDown)
			if g and math.abs(g.Position.Y - u.Pos.Y) < 3 and axisZone(ZoneMap.ZoneAt(g.Position)) and openSpot(g.Position) then
				local eye = g.Position + Vector3.new(0, 2.4, 0)
				local hit = workspace:Raycast(eye, (u.Pos + Vector3.new(0, 2, 0)) - eye, rp)
				if hit and Battle.UnitFromPart(hit.Instance) == u then
					local to = Vector3.new(g.Position.X - u.Pos.X, 0, g.Position.Z - u.Pos.Z).Unit
					local ang = math.deg(math.acos(math.clamp(to:Dot(fwd), -1, 1)))
					local score = ang / 60 - (g.Position - s.Root.Position).Magnitude / 40 - 0.6
					if not bs or score > bs then
						bs = score
						best = { cf = CFrame.lookAt(g.Position, Vector3.new(u.Pos.X, g.Position.Y, u.Pos.Z)), pos = g.Position, access = "Path", kind = "Skirmish", zone = ZoneMap.ZoneAt(g.Position), indoor = false, temp = true }
					end
				end
			end
		end
	end
	return best
end

local function spotted(s)
	local t = s.Model:GetAttribute("SpottedAt")
	return t ~= nil and workspace:GetServerTimeNow() - t < 10
end
-- would a hidden Panzerfaust man spring his ambush on this tank right now?
local function ambushChance(s, u, d, now)
	if d > AMBUSH_RANGE then return false end
	local fwd = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local to = Vector3.new(s.Root.Position.X - u.Pos.X, 0, s.Root.Position.Z - u.Pos.Z)
	if to.Magnitude < 0.1 then return true end
	local ang = math.deg(math.acos(math.clamp(to.Unit:Dot(fwd), -1, 1)))
	local busy = (u.EngagedUntil or 0) > now and u.Target ~= s
	return ang > 70 or busy or d < 16
end
local function think(s, now)
	if s.Dead or s.Moving or s.Patrol or (s.KnockedUntil and now < s.KnockedUntil) then return end
	local rp = sightParams()
	local inCover = s.AtCover and s.Cover and s.Cover.kind ~= "Skirmish"
	if s.Ambush and spotted(s) then
		s.Ambush = false
		Battle.Text(s.Root.Position + Vector3.new(0, 2.5, 0), "spotted", Color3.fromRGB(255, 200, 120))
	end
	-- a hidden AT man stays down and waits for his moment
	if s.Role == "AT" and s.Ambush and inCover then
		local u, d = nearestTank(s.Root.Position, AT_RANGE)
		if not s.AimStart then setPose(s, "Cover") end
		if u and now > s.Reload and ammoOf(s) > 0 and canSee(s, u, rp) and (s.AimStart or ambushChance(s, u, d, now)) then
			knockWindow(s)
			face(s, u.Pos)
			setPose(s, "Prep")
			if not s.AimStart then s.AimStart = now
			elseif now - s.AimStart > 0.8 then
				fireRocket(s, u)
				useAmmo(s)
				Battle.Text(s.Root.Position + Vector3.new(0, 2.5, 0), "Panzerfaust ambush!", Color3.fromRGB(255, 120, 80))
				s.AimStart = nil; s.Ambush = false
				s.Reload = now + reloadOf(s)
				setPose(s, "Cover"); s.ToggleAt = now + 2
				task.delay(1.2, function()
					if s.Dead then return end
					local u2 = nearestTank(s.Root.Position, 120)
					local spot = u2 and flankSpot(s, u2)
					if spot then task.spawn(goTo, s, spot, true) end
				end)
			end
		else
			s.AimStart = nil
		end
		return
	end
	-- duck / peek rhythm while in cover
	if inCover then
		if s.Pose ~= "Cover" and s.Pose ~= "Peek" then setPose(s, "Cover") end
		if s.Pose == "Cover" and now > s.ToggleAt then setPose(s, "Peek"); s.ToggleAt = now + 2.5 + math.random() * 2
		elseif s.Pose == "Peek" and now > s.ToggleAt and not s.AimStart then setPose(s, "Cover"); s.ToggleAt = now + 1.8 + math.random() * 2 end
	end
	local exposed = (not inCover) or s.Pose == "Peek"
	if s.Role == "AT" then
		local u = nearestTank(s.Root.Position, AT_RANGE)
		local visible = u and canSee(s, u, rp)
		if ammoOf(s) <= 0 then
			-- out of Panzerfausts: keep his head down and stay put
			if inCover and s.Pose ~= "Cover" then setPose(s, "Cover") end
			return
		end
		if visible and now > s.Reload then
			setPose(s, "Prep")                                              -- kneel, tube under the arm, sight up
			if inCover then s.ToggleAt = now + 3 end
			knockWindow(s)
			face(s, u.Pos)
			if not s.AimStart then s.AimStart = now
			elseif now - s.AimStart > 1.3 then
				fireRocket(s, u)
				useAmmo(s)
				s.AimStart = nil
				s.Reload = now + reloadOf(s)
				if inCover then setPose(s, "Cover"); s.ToggleAt = now + 2 else setPose(s, "Idle") end
				if math.random() < 0.5 then
					task.delay(1.5, function()
						if s.Dead then return end
						local u2 = nearestTank(s.Root.Position, 120)
						local spot = u2 and flankSpot(s, u2)
						if spot then task.spawn(goTo, s, spot, true) end
					end)
				end
			end
			return
		end
		s.AimStart = nil
		if s.Pose == "Prep" then setPose(s, inCover and "Cover" or "Aim") end
		if not visible and now > s.NextFlank then
			s.NextFlank = now + 6
			local u2 = nearestTank(s.Root.Position, 130)
			if u2 then
				local spot = flankSpot(s, u2)
				if spot then task.spawn(goTo, s, spot, true) end
			end
		end
	else
		local u, d = nearestTank(s.Root.Position, RIFLE_RANGE)
		local visible, hit = false, nil
		if u and exposed then visible, hit = canSee(s, u, rp) end
		if visible then
			knockWindow(s)
			face(s, u.Pos)
			if not inCover then setPose(s, "Aim") end
			if now > s.NextShot then
				s.NextShot = now + 1.4 + math.random() * 1.4
				Battle.Fx("Rifle", muzzle(s), hit.Position)   -- rifle rounds only spark off armour: no tank damage
				s.Model:SetAttribute("ShotT", workspace:GetServerTimeNow())
			end
		else
			if not inCover then setPose(s, "Idle") end
			if s.Cover then s.Root.CFrame = CFrame.new(s.Root.Position) * s.Cover.cf.Rotation end
		end
		if u and d < 12 and not (inCover and s.Cover.indoor) then seekCover(s, 60, true) end
	end
	if (s.Cover and broken(s.Cover)) or (not s.Cover and not s.Moving) then release(s); seekCover(s, 120, true) end
end

-- ---------------- patrol: Avenue Barricade, west <-> east ----------------
local patrol
local function patrolZone()
	for i, z in ZoneMap.Data.Zones do if z.id == PATROL_ZONE then return i end end
end
local function patrolPoints(zi)
	local flag = ZoneMap.FlagPos(zi)
	local function find(x0, x1)
		local step = x1 > x0 and 1.5 or -1.5
		for x = x0, x1, step do
			for _, dz in { 0, 3, -3, 6, -6 } do
				local p = flag + Vector3.new(x, 0, dz)
				local g = workspace:Raycast(p + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), rayDown)
				if g and math.abs(g.Position.Y - flag.Y) < 1.5 and ZoneMap.ZoneAt(g.Position) == zi and openSpot(g.Position) then return g.Position end
			end
		end
	end
	return find(-24, -8), find(24, 8)
end
local function alertPatrol(p, pos)
	if p.Alerted then return end
	p.Alerted = true
	for _, s in p.Members do
		if not s.Dead then
			s.Patrol = nil
			s.Gen += 1; s.Moving = false
			Battle.Text(s.Root.Position + Vector3.new(0, 2.5, 0), "!", Color3.fromRGB(255, 80, 60))
			seekCover(s, 70, true, ZoneMap.ZoneAt(s.Root.Position))
		end
	end
end
local function spawnPatrol()
	local zi = patrolZone()
	if not zi or not axisZone(zi) then return end
	local W, E = patrolPoints(zi)
	if not (W and E) then return end
	local p = { Members = {}, Legs = { W, E }, Zone = zi, Alerted = false }
	local dir = Vector3.new(E.X - W.X, 0, E.Z - W.Z).Unit
	for k, r in { "Rifleman", "Rifleman", "AT", "Rifleman" } do
		local at = W - dir * (k - 1) * 2.4
		local s = spawnSoldier(r, CFrame.lookAt(at, at + dir))
		s.Patrol = p; s.Hum.WalkSpeed = PATROL_SPEED
		s.Model:SetAttribute("Patrol", true)
		table.insert(p.Members, s)
	end
	patrol = p
	task.spawn(function()
		local leg = 2
		while not p.Alerted do
			local target = p.Legs[leg]
			local back = Vector3.new(target.X - p.Legs[3 - leg].X, 0, target.Z - p.Legs[3 - leg].Z).Unit
			local pending = 0
			for k, s in p.Members do
				if not s.Dead and s.Patrol == p then
					pending += 1
					task.spawn(function()
						s.Gen += 1
						local gen = s.Gen
						s.Moving = true; s.Hum.AutoRotate = true; s.Hum.WalkSpeed = PATROL_SPEED
						setPose(s, "Walk")
						task.wait((k - 1) * 0.6)  -- file, not a blob
						pathTo(s, target - back * (k - 1) * 2.4, gen)
						if s.Gen == gen and s.Patrol == p then s.Moving = false; setPose(s, "Idle") end
						pending -= 1
					end)
				end
			end
			local t0 = os.clock()
			while pending > 0 and not p.Alerted and os.clock() - t0 < 45 do task.wait(0.3) end
			if p.Alerted then break end
			task.wait(3 + math.random() * 2)
			leg = 3 - leg
			local alive = false
			for _, s in p.Members do if not s.Dead then alive = true end end
			if not alive then break end
		end
	end)
end

-- ---------------- hearing ----------------
Battle.NoiseEvent.Event:Connect(function(pos: Vector3, radius: number)
	local now = os.clock()
	for s in Battle.Soldiers do
		if not s.Dead and s.Root and (s.Root.Position - pos).Magnitude < radius then
			if s.Patrol then
				alertPatrol(s.Patrol, pos)
			elseif not s.Cover and not s.Moving and not s.KnockedUntil and now - (s.LastHeard or 0) > 3 then
				s.LastHeard = now
				seekCover(s, 80, true, ZoneMap.ZoneAt(s.Root.Position))
			end
		end
	end
end)

-- ---------------- a lost zone: survivors fall back ----------------
local lostConns = {}
local function hookLost()
for _, c in lostConns do c:Disconnect() end
table.clear(lostConns)
for zi = 1, ZoneMap.Count do
	local zm = ZoneMap.ZoneModel(zi)
	if zm then
		table.insert(lostConns, zm:GetAttributeChangedSignal("Owner"):Connect(function()
			if zm:GetAttribute("Owner") ~= "Allied" then return end
			for s in Battle.Soldiers do
				if not s.Dead and s.Root and ZoneMap.ZoneAt(s.Root.Position) == zi then
					s.Patrol = nil
					release(s)
					Battle.Text(s.Root.Position + Vector3.new(0, 2.5, 0), s.Model:GetAttribute("Retreat") or "Fall back!", Color3.fromRGB(255, 150, 90))
					task.delay(math.random() * 1.5, function() if not s.Dead then seekCover(s, 160, true) end end)
				end
			end
		end))
	end
end
end
hookLost()

-- ---------------- director ----------------
local function aliveCount() local n = 0; for _ in Battle.Soldiers do n += 1 end; return n end
local function role() return math.random() < AT_RATIO and "AT" or "Rifleman" end
local function zoneDepth()
	local depth, q = {}, {}
	for z = 1, ZoneMap.Count do if ZoneMap.Owner(z) == "Allied" then depth[z] = 0; table.insert(q, z) end end
	while #q > 0 do
		local z = table.remove(q, 1)
		for _, n in ZoneMap.Neighbors[z] do if not depth[n] then depth[n] = depth[z] + 1; table.insert(q, n) end end
	end
	return depth
end
-- ---------------- garrison: a fixed number of men, organised in fireteams ----------------
-- where do the tanks come in from? (the neighbouring zone one step closer to base camp)
local function approachOf(z, depth)
	local best, bd
	for _, n in ZoneMap.Neighbors[z] do
		if (depth[n] or 99) < (depth[z] or 99) then
			local d = (ZoneMap.FlagPos(n) - ZoneMap.FlagPos(z)).Magnitude
			if not bd or d < bd then best, bd = n, d end
		end
	end
	return best
end
local function hasLOS(fp, K, rp)
	local eye = fp.pos + Vector3.new(0, 2.4, 0) + (fp.indoor and fp.cf.LookVector * 0.75 or Vector3.zero)
	local hit = workspace:Raycast(eye, K - eye, rp)
	return hit == nil or (hit.Position - K).Magnitude < 2
end
-- the zone nearest the base camp: never garrisoned (the platoon walks out of camp into it unopposed)
local function frontZone()
	local camp
	local A = workspace:FindFirstChild("Areas")
	local area = A and A:FindFirstChild(ZoneMap.Area)
	local Zs = area and area:FindFirstChild("Zones")
	local f = Zs and Zs:FindFirstChild("CampAssembly")
	camp = f and f.Position
	if not camp then return nil end
	local best, bd
	for z = 1, ZoneMap.Count do
		if not ZoneMap.Data.Zones[z].home then
			local p = ZoneMap.FlagPos(z)
			local d = Vector3.new(p.X - camp.X, 0, p.Z - camp.Z).Magnitude
			if not bd or d < bd then best, bd = z, d end
		end
	end
	return best
end
local function garrison()
	local depth = zoneDepth()
	local rp = sightParams()
	local total = 0
	local skip = frontZone()
	for z = 1, ZoneMap.Count do
		if axisZone(z) and z ~= skip then
			local n = ZoneMap.Data.Zones[z].troops or (ZoneMap.Data.Zones[z].name ~= "" and TROOPS_KEY or TROOPS_SECTOR)
			local list = freePositions(function(fp) return fp.zone == z and fp.access ~= "Spawn" end)
			if #list > 0 then
				-- the killing ground: where the tanks will enter the zone
				local flag = ZoneMap.FlagPos(z)
				local from = approachOf(z, depth)
				local dir = from and (ZoneMap.FlagPos(from) - flag) or Vector3.new(0, 0, 1)
				dir = Vector3.new(dir.X, 0, dir.Z); dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, 1)
				local K = flag + dir * 10 + Vector3.new(0, 2, 0)
				local right = dir:Cross(Vector3.yAxis)
				local sides = { {}, {} }
				for _, fp in list do
					if hasLOS(fp, K, rp) then
						local d = (fp.pos - K).Magnitude
						fp._score = -math.abs(d - 24) + (fp.indoor and 6 or 0) + (fp.kind == "Corner" and 3 or 0)
						table.insert(sides[(fp.pos - K):Dot(right) >= 0 and 1 or 2], fp)
					end
				end
				for _, sd in sides do table.sort(sd, function(x, y) return x._score > y._score end) end
				-- two teams = crossfire from both sides of the approach; otherwise one team holds a strongpoint
				local teams = {}
				if n >= 3 and #sides[1] > 0 and #sides[2] > 0 then
					teams = { { anchor = sides[1][1], size = math.ceil(n / 2), kind = "Crossfire" }, { anchor = sides[2][1], size = math.floor(n / 2), kind = "Crossfire" } }
				else
					local best = sides[1][1] or sides[2][1] or list[math.random(1, #list)]
					teams = { { anchor = best, size = n, kind = (best.kind == "Corner") and "Corner" or "Strongpoint" } }
				end
				-- named zones always have a Panzerfaust man; small sectors only every other one
				local atLeft = n >= 3 and math.max(1, math.floor(n * AT_RATIO + 0.5)) or ((z % 2 == 0) and 1 or 0)
				for ti, t in teams do
					t.zone, t.kill = z, K
					local spots = { t.anchor }
					local pool = freePositions(function(fp) return fp.zone == z and fp ~= t.anchor end)
					table.sort(pool, function(x, y)
						return (x.pos - t.anchor.pos).Magnitude - (hasLOS(x, K, rp) and 8 or 0) < (y.pos - t.anchor.pos).Magnitude - (hasLOS(y, K, rp) and 8 or 0)
					end)
					for _, fp in pool do if #spots >= t.size then break end; if not fp.occupant then table.insert(spots, fp) end end
					for k, fp in spots do
						if not fp.occupant then
							local role = (atLeft > 0 and (k == 2 or #spots == 1 or ti == 2)) and "AT" or "Rifleman"
							if role == "AT" then atLeft -= 1 end
							local sold = spawnSoldier(role, fp.cf, fp)
							sold.Team = t
							sold.Model:SetAttribute("Team", t.kind .. "-" .. z .. "-" .. ti)
							if role == "AT" then sold.Ambush = true end
							total += 1
						end
					end
				end
			end
		end
	end
	return total
end
-- ---------------- (re)garrison whenever a new area becomes active ----------------
local function activate()
	-- whatever is left of the last area's garrison is gone
	for sol in table.clone(Battle.Soldiers) do
		sol.Dead = true; sol.Gen = (sol.Gen or 0) + 1
		Battle.Soldiers[sol] = nil; Battle.SoldierByModel[sol.Model] = nil
	end
	folder:ClearAllChildren()
	patrol = nil
	scanArea()
	hookLost()
	local placed = garrison()
	spawnPatrol()
	print(string.format("[Enemy] %s: garrison placed: %d men%s (fixed, no reinforcements)", ZoneMap.Area, placed, patrol and " + patrol of 4" or ""))
end
activate()
ZoneMap.Changed:Connect(function() task.wait(0.3); activate() end)

-- ---------------- falls: knocked down or killed, never just hurt ----------------
task.spawn(function()
	while true do
		task.wait(0.1)
		local now = os.clock()
		for s in Battle.Soldiers do
			if not s.Dead and s.Root then
				local st = s.Hum:GetState()
				local y = s.Root.Position.Y
				if st == Enum.HumanoidStateType.Freefall then
					s.FallTop = math.max(s.FallTop or y, y)
				elseif s.FallTop then
					local h = s.FallTop - y
					s.FallTop = nil
					if h > FALL_KILL then
						s.Hum.Health = 0
					elseif h > FALL_KNOCK then
						s.Gen += 1; s.Moving = false; release(s)
						s.KnockedUntil = now + 2.5 + h * 0.35
						s.Hum.WalkSpeed = 0
						setPose(s, "Knocked")
						Battle.Text(s.Root.Position + Vector3.new(0, 2, 0), "knocked down", Color3.fromRGB(230, 230, 200))
						task.delay(s.KnockedUntil - now, function()
							if s.Dead then return end
							s.KnockedUntil = nil
							s.Hum.WalkSpeed = WALK_SPEED
							setPose(s, "Idle")
							s.InBuilding, s.Node = nil, nil
							seekCover(s, 90, true)
						end)
					end
				end
			end
		end
	end
end)

-- tanks driving over men in the open
local function crush()
	for u in Battle.Tanks do
		if not u.Destroyed and u.Side ~= "Axis" and (u.Speed or 0) > 2 then
			for s in Battle.Soldiers do
				if not s.Dead and not s.InBuilding then
					local d = Vector3.new(s.Root.Position.X - u.Pos.X, 0, s.Root.Position.Z - u.Pos.Z).Magnitude
					if d < 2.6 and math.abs(s.Root.Position.Y - u.Pos.Y) < 3 then Battle.DamageSoldier(s, 500) end
				end
			end
		end
	end
end

while true do
	local now = os.clock()
	for s in Battle.Soldiers do
		if now > s.NextThink then
			s.NextThink = now + 0.3 + math.random() * 0.15
			local ok, err = pcall(think, s, now)
			if not ok then warn("[Enemy] " .. tostring(err)) end
		end
	end
	-- a patrol that sees a tank breaks off too
	if patrol and not patrol.Alerted then
		local rp = sightParams()
		for _, s in patrol.Members do
			if not s.Dead then
				local u = nearestTank(s.Root.Position, 60)
				if u and canSee(s, u, rp) then alertPatrol(patrol, u.Pos) break end
			end
		end
	end
	crush()
	task.wait(0.1)
end
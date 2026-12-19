local Kit = require(script.Parent.Kit)
local TextCase = require(game.ReplicatedStorage.Squads:WaitForChild("TextCase"))   -- UTF-8-aware upper (accented place names)
local Tracers = require(game.ReplicatedStorage.Squads:WaitForChild("Tracers"))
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
local STUDIO = game:GetService("RunService"):IsStudio()
local Debris = game:GetService("Debris")
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local TCok, TCmod = pcall(require, script.Parent.TankCombat)   -- night: darkness + flare light
-- shell holes (G4, 11 Dec 2026): a crater R >= 1.5 gives cover slots on its forward wall (CraterUse); every ray
-- that decides who sees or hits whom goes down into crater bowls and stops at their lips (Ground.Cast)
local GroundSys = require(script.Parent.Ground)
local CraterUse = require(script.Parent.CraterUse)
-- (SMG men - a share of the riflemen by nation and year - and the leaderless rule: SessionKit.InfantryRoles, 15 Dec 2026)
local IR = require(script.Parent.InfantryRoles)
local TEMPL = game.ServerStorage.EnemyTemplates
-- all enemy infantry lives in one folder; the active area is re-scanned whenever the campaign moves on
local folder = workspace:FindFirstChild("Enemies_" .. Kit.UserId) or Instance.new("Folder"); folder.Name = "Enemies_" .. Kit.UserId; folder.Parent = workspace
local L = workspace.Areas:WaitForChild(ZoneMap.Area)
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)

local ZONE_CAP, AT_RATIO = 5, 0.3
local TROOPS_KEY, TROOPS_SECTOR = 3, 2      -- men per named zone / per unnamed sector (fixed, no respawns)
local AMBUSH_RANGE = 42
local ROCKETS_PER_MAN = 2   -- Panzerfausts are single-shot tubes: each AT man carries two
local FALL_KNOCK, FALL_KILL = 3.5, 10
local AT_RANGE, RIFLE_RANGE, ROCKET_SPEED = 85, 90, 55
-- a rifleman's anti-tank grenade (a bundled stick-grenade charge), thrown at a tank that comes right up to him
local GRENADE = { Name = "AT grenade", Cal = 60, Pen = 38, Drop = 0, Dmg = 16, HE = 1.2, HEAT = true }
local GRENADE_RANGE = 11
local WALK_SPEED, RUN_SPEED, PATROL_SPEED = 7.5, 13, 5
local PATROL_ZONE = "AvenueBarricade"
-- (PerfLoad, 17 Dec 2026) a front's garrison - about 90 men of about 330 instances each - was cleared and placed
-- in one server frame: 0.4-0.7 s with the server frozen for everyone. The arrival now spreads the clearing and
-- the placing over frames (about 5 ms of work a frame), and no man thinks until the whole garrison stands, so
-- the garrison comes out as it did in one frame. A newer arrival stops an older deploy where it is.
-- Studio switch: workspace PerfLoadOff = true gives the old one-frame deploy.
local deploy = { Thread = nil, T = 0, Own = setmetatable({}, { __mode = "k" }) }
local SPREAD_S = 0.005
local function spreadStep()
	local me = coroutine.running()
	if not deploy.Own[me] then return end
	if deploy.Thread ~= me then coroutine.yield() end      -- (a newer arrival took over: this deploy stops here for good)
	if os.clock() - deploy.T < SPREAD_S then return end
	task.wait()
	if deploy.Thread ~= me then coroutine.yield() end
	deploy.T = os.clock()
end

local ammoOf, useAmmo, reloadOf
-- ---------------- positions (rebuilt per area) ----------------
local positions, graphs = {}, {}
local rayDown = Kit.RP(); rayDown.FilterType = Enum.RaycastFilterType.Exclude
local overlap = Kit.OP(); overlap.FilterType = Enum.RaycastFilterType.Exclude
local function openSpot(p: Vector3)
	for _, q in workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.new(0, 1.7, 0)), Vector3.new(1.4, 2.6, 1.4), overlap) do
		if q.CanCollide and q.CollisionGroup ~= "Debris" then return false end
	end
	return true
end
-- cover built for the attacker (First Fight, 5 Dec 2026: the Kursk embankment, the Vienna farm and canal bank...)
-- carries NoEnemyCover = true on the model, part or volume: no enemy cover spot is made from it
local function noCover(x)
	while x and x ~= workspace and x ~= game do
		if x:GetAttribute("NoEnemyCover") then return true end
		if x == L then return false end
		x = x.Parent
	end
	return false
end
local function scanArea(quiet)
	L = workspace.Areas:WaitForChild(ZoneMap.Area)
	table.clear(positions); table.clear(graphs)
	local ex = { folder, L.Zones, workspace:FindFirstChild("Squads") }
	rayDown.FilterDescendantsInstances = ex
	local ex2 = table.clone(ex); if L:FindFirstChild("Ground") then table.insert(ex2, L.Ground) end
	overlap.FilterDescendantsInstances = ex2
	local campPos = L.Zones:FindFirstChild("CampAssembly") and L.Zones.CampAssembly.Position or Vector3.new(L:GetPivot().X, 0, L:GetPivot().Z + 200)
	local buildings = Kit.Map("Buildings") or Instance.new("Folder")
	local barricadeFolder = Kit.Map("Barricades") or Instance.new("Folder")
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
			if g.name ~= "InfantryRail" then PhysicsService:CollisionGroupSetCollidable("InfantryRail", g.name, (g.name == "Infantry" or g.name:match("^I%d+$") ~= nil)) end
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

	-- street cover behind barricades (on the side away from the attackers' camp). How many men an object
	-- hides depends on its size: one behind a crate or short sandbag stack, up to four along a long wall;
	-- anything lower than a crouching man (1.3 studs) hides nobody. They kneel right against it.
	for _, bar in barricadeFolder:GetChildren() do
		local ok, cf, size = pcall(function() if bar:IsA("Model") then return bar:GetBoundingBox() end return bar.CFrame, bar.Size end)
		if ok and cf and size.Y > 1.3 and bar.Name ~= "Hedgehog" and not noCover(bar) then
			local axes = { { cf.RightVector, size.X, cf.LookVector, size.Z }, { cf.LookVector, size.Z, cf.RightVector, size.X } }
			local a = axes[size.X < size.Z and 1 or 2]
			local toCamp = campPos - cf.Position
			local n = a[1]:Dot(toCamp) < 0 and a[1] or -a[1]
			n = Vector3.new(n.X, 0, n.Z).Unit
			local along = Vector3.new(a[3].X, 0, a[3].Z).Unit
			local len = a[4]
			local men = math.clamp(math.floor(len / 3.2), 1, 4)
			local slots = {}
			if men == 1 then slots = { 0 } else for k = 1, men do table.insert(slots, ((k - 0.5) / men - 0.5) * (1 - 1.2 / len)) end end
			for _, t in slots do
				local p = cf.Position + n * (a[2] / 2 + 0.55) + along * (len * t)
				local hit = workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), rayDown)
				if hit and openSpot(hit.Position) then
					table.insert(positions, { cf = CFrame.lookAt(hit.Position, hit.Position - n), pos = hit.Position, access = "Path", kind = "Barricade",
						zone = ZoneMap.ZoneAt(hit.Position), indoor = false, coverH = size.Y })
				end
			end
		end
	end

	-- building corners: kneel against one face just short of the corner, look out past it.
	-- Only the corners the building itself shields from the attack (the direction of the Allied camp): a man
	-- kneeling against the front of a house, facing the oncoming tanks, isn't in cover at all.
	local campPos
	for i, z in ZoneMap.Data.Zones do if z.home then campPos = ZoneMap.FlagPos(i) break end end
	local exRP = Kit.RP(); exRP.FilterType = Enum.RaycastFilterType.Exclude
	exRP.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Squads"), L:FindFirstChild("Zones"), L:FindFirstChild("FirePoints"), L:FindFirstChild("Ground") }
	local function facesAttack(g)
		if not campPos then return false end
		local v = Vector3.new(campPos.X - g.X, 0, campPos.Z - g.Z)
		if v.Magnitude < 1 then return true end
		local from = g + Vector3.new(0, 1.2, 0)
		return workspace:Raycast(from, v.Unit * math.min(45, v.Magnitude), exRP) == nil
	end
	local droppedCorners = 0
	for _, b in buildings:GetChildren() do
		if b:IsA("Model") and not noCover(b) then
			local cf, size = b:GetBoundingBox()
			-- the footprint flat on the ground, in the box's heading (a model whose box is tipped on its side would
			-- otherwise put its "corners" metres up in the air or out across the map)
			local best, axis = -1, Vector3.xAxis
			for _, v in { cf.RightVector, cf.UpVector, cf.LookVector } do
				local h = Vector3.new(v.X, 0, v.Z)
				if h.Magnitude > best then best, axis = h.Magnitude, h end
			end
			local base = CFrame.fromMatrix(Vector3.new(cf.X, 0, cf.Z), axis.Magnitude > 1e-3 and axis.Unit or Vector3.xAxis, Vector3.yAxis)
			local hx, hz = 0, 0
			for _, c in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
				local w = cf:PointToWorldSpace(size / 2 * c)
				local l = base:PointToObjectSpace(Vector3.new(w.X, 0, w.Z))
				hx = math.max(hx, math.abs(l.X)); hz = math.max(hz, math.abs(l.Z))
			end
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					for _, face in { "X", "Z" } do
						local nA = face == "X" and base.RightVector * sx or base.LookVector * -sz
						local nB = face == "X" and base.LookVector * -sz or base.RightVector * sx
						local corner = base.Position + base.RightVector * hx * sx - base.LookVector * hz * sz
						local p = corner + nA * 0.9 - nB * 0.8
						local hit = workspace:Raycast(Vector3.new(p.X, cf.Position.Y + size.Y / 2 + 5, p.Z), Vector3.new(0, -size.Y - 20, 0), rayDown)
						if hit and hit.Position.Y < 6 and openSpot(hit.Position) and facesAttack(hit.Position) then droppedCorners += 1
						elseif hit and hit.Position.Y < 6 and openSpot(hit.Position) then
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
			if p:IsA("BasePart") and not noCover(p) then
				local g = p.Position - Vector3.new(0, p.Size.Y / 2, 0)
				table.insert(positions, { cf = CFrame.new(g) * p.CFrame.Rotation, pos = g, access = "Path", kind = p:GetAttribute("Kind") or "Barricade",
					zone = ZoneMap.ZoneAt(g), indoor = false })
			end
		end
	end

	-- cover capacity: every outdoor spot is matched to the object actually shielding it (a short ray the way
	-- the man faces). One object only hides as many men as it is wide (a crate or a short sandbag stack: one;
	-- a long wall: up to four, spread out), and only if it is tall enough to hide a crouching man. The men
	-- kept are pulled in tight against it, so they are really behind it, not standing beside it.
	local crp = Kit.RP(); crp.FilterType = Enum.RaycastFilterType.Exclude
	crp.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Squads"), L:FindFirstChild("Zones"), L:FindFirstChild("FirePoints"), L:FindFirstChild("Ground") }
	local groups, keep = {}, {}
	for _, fp in positions do
		if fp.indoor or fp.building or fp.kind == "Corner" or fp.kind == "Bunker" or fp.kind == "Trench" or fp.kind == "Foxhole" then
			table.insert(keep, fp)
		else
			local f = fp.cf.LookVector * Vector3.new(1, 0, 1)
			local hit
			if f.Magnitude > 0.1 then
				f = f.Unit
				for _, h in { 0.9, 0.45, 1.4 } do
					hit = workspace:Raycast(fp.pos + Vector3.new(0, h, 0) - f * 0.3, f * 3.4, crp)
					-- (NoEnemyCover: the spot isn't matched to that object - it stays an open firing spot)
					if hit and noCover(hit.Instance) then hit = nil end
					if hit then break end
				end
			end
			if not hit then
				table.insert(keep, fp)        -- an open firing spot (foxhole edge, skirmish line): kept, spacing below
			else
				local obj = hit.Instance
				local m = obj:FindFirstAncestorWhichIsA("Model")
				if m and m ~= L and m.Parent ~= L then
					local _, ms = m:GetBoundingBox()
					if math.max(ms.X, ms.Z) < 40 then obj = m end      -- a crate stack / sandbag model, not a whole block
				end
				local ocf, osz
				if obj:IsA("Model") then ocf, osz = obj:GetBoundingBox() else ocf, osz = obj.CFrame, obj.Size end
				local side = f:Cross(Vector3.yAxis).Unit
				local width = math.abs(ocf.RightVector:Dot(side)) * osz.X + math.abs(ocf.UpVector:Dot(side)) * osz.Y + math.abs(ocf.LookVector:Dot(side)) * osz.Z
				local top = ocf.Position.Y + (math.abs(ocf.RightVector.Y) * osz.X + math.abs(ocf.UpVector.Y) * osz.Y + math.abs(ocf.LookVector.Y) * osz.Z) / 2
				fp.coverH = top - fp.pos.Y
				-- hug it
				local d = (Vector3.new(hit.Position.X, fp.pos.Y, hit.Position.Z) - fp.pos):Dot(f)
				if d > 0.75 then
					local np = fp.pos + f * (d - 0.6)
					local g = workspace:Raycast(np + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), rayDown)
					if g and math.abs(g.Position.Y - fp.pos.Y) < 1 then fp.pos = g.Position; fp.cf = CFrame.new(g.Position) * fp.cf.Rotation end
				end
				if fp.coverH >= 1.3 then
					fp.part = fp.part or obj   -- (blown apart or run over by a tank: no longer cover - see broken())
					groups[obj] = groups[obj] or { cap = math.clamp(math.floor(width / 3), 1, 4), list = {} }
					table.insert(groups[obj].list, fp)
				end
			end
		end
	end
	local before = #positions
	for _, gr in groups do
		local chosen = {}
		for _, fp in gr.list do
			if #chosen >= gr.cap then break end
			local ok = true
			for _, c in chosen do if (c.pos - fp.pos).Magnitude < 2.6 then ok = false break end end
			if ok then table.insert(chosen, fp) end
		end
		for _, fp in chosen do table.insert(keep, fp) end
	end
	-- nobody in a river: the channel, its ice and its water volumes are no place to hold a line
	local water = {}
	for _, d in L:GetDescendants() do
		if d:IsA("BasePart") then
			local n = d.Name
			if n == "Water" or n == "RiverIce" or n == "IceCrack" or n:match("^River") or n:match("^Canal") or n:match("^Stream") then table.insert(water, d) end
		end
	end
	local function inWater(p)
		for _, w in water do
			local l = w.CFrame:PointToObjectSpace(p)
			if math.abs(l.X) < w.Size.X / 2 + 1 and math.abs(l.Z) < w.Size.Z / 2 + 1 and p.Y < w.Position.Y + w.Size.Y / 2 + 2 then return true end
		end
		return false
	end
	local wet = 0
	-- and nobody shoulder to shoulder anywhere outdoors
	table.clear(positions)
	for _, fp in keep do
		local ok = true
		if not (fp.indoor or fp.building) and #water > 0 and inWater(fp.pos) then ok = false; wet += 1 end
		if ok and not (fp.indoor or fp.building) then
			for _, o in positions do
				if not (o.indoor or o.building) and (o.pos - fp.pos).Magnitude < 2.2 then ok = false break end
			end
		end
		if ok then table.insert(positions, fp) end
	end
	if not quiet then print(string.format("[Enemy] %s: cover spots %d -> %d (object capacity + spacing; %d building corners facing the attack dropped; %d in the river dropped)", ZoneMap.Area, before, #positions, droppedCorners, wet)) end
end
scanArea(true)     -- (a first look at the map at load, silent: activate() scans again, and reports, once the area is entered)
local function broken(fp) return fp.Cratered or (fp.part and (not fp.part.Parent or fp.part:GetAttribute("Broken"))) end
local function axisZone(z) local zd = z > 0 and ZoneMap.Data.Zones[z]; return zd and ZoneMap.Owner(z) ~= "Allied" and not zd.home or false end
-- G4: shell holes join the cover spots as they are made, facing our camp (and leave with their crater). The old
-- outdoor spots a hole dug away (a man there would kneel in the air over it on every client) are out meanwhile.
local craterFps, craterOrder = {}, {}
GroundSys.OnCrater(function(rec, gone)
	local had = craterFps[rec]
	if gone then
		if had then
			craterFps[rec] = nil
			for _, fp in had.Fps do local i = table.find(positions, fp); if i then table.remove(positions, i) end end
			for _, fp in had.Dug do fp.Cratered = nil end
		end
		local i = table.find(craterOrder, rec); if i then table.remove(craterOrder, i) end
		return
	end
	if rec.R < CraterUse.COVER_R or not ZoneMap.Data then return end
	local camp
	for i, z in ZoneMap.Data.Zones do if z.home then camp = ZoneMap.FlagPos(i) end end
	local face = camp and Vector3.new(camp.X - rec.X, 0, camp.Z - rec.Z) or Vector3.new(0, 0, 1)
	local entry = { Fps = {}, Dug = {} }
	for _, fp in positions do
		if not (fp.indoor or fp.building or fp.slot) then
			local dx, dz = fp.pos.X - rec.X, fp.pos.Z - rec.Z
			if dx * dx + dz * dz < (rec.R * 1.05) ^ 2 and math.abs(fp.pos.Y - rec.Y) < 2 then fp.Cratered = true; table.insert(entry.Dug, fp) end
		end
	end
	for _, slot in CraterUse.Slots(rec, face) do
		local fp = { cf = slot.CF, pos = slot.Pos, access = "Path", kind = "Crater", zone = ZoneMap.ZoneAt(slot.Pos), indoor = false,
			coverH = slot.CoverH, part = rec.M, slot = slot }
		table.insert(positions, fp); table.insert(entry.Fps, fp)
	end
	craterFps[rec] = entry; table.insert(craterOrder, rec)
	if #craterOrder > CraterUse.COVER_MAX then
		local old = table.remove(craterOrder, 1)
		local e = craterFps[old]
		if e then for _, fp in e.Fps do fp.Cratered = true end end
	end
end)

-- ---------------- soldiers ----------------
local function setPose(s, p) if s.Pose ~= p then s.Pose = p; s.Model:SetAttribute("Pose", p) end end
local function face(s, point: Vector3)
	local p = s.Root.Position
	local d = Vector3.new(point.X - p.X, 0, point.Z - p.Z)
	if d.Magnitude > 0.05 then s.Root.CFrame = CFrame.lookAt(p, p + d) end
end
local function release(s) if s.Cover then s.Cover.occupant = nil; s.Cover = nil end end
-- a man at a window / firing position indoors is held in place there (his root anchored where he stands),
-- so the crush of furniture, sandbags and the wall beside the window can't shove him out through it; he's
-- let go as soon as he moves off
local function pin(s)
	local fp = s.Cover
	-- (a shell hole: set down into the bowl on its slot and held there - CraterUse.Sink)
	if fp and fp.slot and s.AtCover and not s.Dead then CraterUse.Sink(s, fp.slot) return end
	if s.Dead or not fp or not fp.indoor or not s.AtCover or not s.Root or not s.Root.Parent then return end
	local r = s.Root
	local y = math.clamp(r.Position.Y, fp.pos.Y + 1.3, fp.pos.Y + 2.3)
	r.AssemblyLinearVelocity = Vector3.zero
	r.CFrame = CFrame.new(fp.pos.X, y, fp.pos.Z) * fp.cf.Rotation
	r.Anchored = true
end
local function unpin(s)
	-- (out of a shell hole: back up onto the old ground first - the server's slab is never cut)
	if s.Sunk then CraterUse.Lift(s) return end
	if s.Root and s.Root.Parent and not s.Dead then s.Root.Anchored = false end
end
local function spawnSoldier(role: string, cf: CFrame, fp)
	spreadStep()
	role = IR.EnemyRole(role)
	local fac = TEMPL:FindFirstChild(ZoneMap.Def.Enemy) or TEMPL.Germany
	-- the Panzerfaust only reached the front in late 1943: before 1944 German tank-hunters carry the PzB 39
	-- anti-tank rifle instead (the faction's "AT_Early" template)
	local pick = role
	if role == "AT" and (tonumber(ZoneMap.Def.Year) or 1944) < 1944 and fac:FindFirstChild("AT_Early") then pick = "AT_Early" end
	-- 1945: the Red Army's rifle companies carried captured Panzerfausts by the hundred (Hungary, Vienna,
	-- Berlin), and on Okinawa the Japanese had the Type 4 70 mm rocket launcher - their "AT_Late" men, about
	-- half the tank-hunters (the rest keep the AT rifle)
	if role == "AT" and (tonumber(ZoneMap.Def.Year) or 1944) >= 1945 and fac:FindFirstChild("AT_Late") and math.random() < 0.55 then pick = "AT_Late" end
	if role == "SMG" then pick = IR.EnemyTemplate(fac, role) end
	local m = (fac:FindFirstChild(pick) or fac:FindFirstChild(role) or TEMPL.Germany[role]):Clone()
	m.Name = role
	m:PivotTo(cf + Vector3.new(0, 1.75, 0))
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CollisionGroup = Kit.I end end
	m.Parent = folder
	m.HumanoidRootPart:SetNetworkOwner(nil)
	local hum = m.Humanoid
	hum.WalkSpeed = WALK_SPEED
	local s = { Model = m, Hum = hum, Root = m.HumanoidRootPart, Role = role, Reload = 0, NextShot = os.clock() + math.random() * 2,
		NextThink = 0, NextFlank = os.clock() + 4, Moving = false, Gen = 0, ToggleAt = os.clock() + math.random() * 3 }
	IR.Arm(s)   -- (his magazine: a random start - reloads, InfantryRoles)
	if role == "AT" and m:GetAttribute("ATWeapon") ~= "ATRifle" then m:SetAttribute("Rockets", ROCKETS_PER_MAN) end
	hum.Died:Connect(function()
		if not s.Dead then Kit.Pay(5, "Enemy down") end
		s.Dead = true
		pcall(IR.EnemyDied, s)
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
		-- (let him land on the floor first, then hold him there)
		if fp.indoor then task.delay(0.7, function() if s.Cover == fp and s.AtCover then pin(s) end end) end
	else
		setPose(s, "Idle")
	end
	return s
end

-- ---------------- movement ----------------
local fleeCheck     -- (set below) a man running round to a tank's flank breaks off if a tank catches him in the open
local function walkTo(s, pos: Vector3, gen): boolean
	local hum, root = s.Hum, s.Root
	unpin(s)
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
		if s.Flanking and fleeCheck and fleeCheck(s, now) then return false end
		task.wait(0.1)
	end
	return false
end
local function pathTo(s, pos: Vector3, gen): boolean
	for attempt = 1, 3 do
		if s.Dead or s.Gen ~= gen then return false end
		-- (the men are ~2.7 studs tall and 1.2 wide: doorways and narrow lanes have to count as passable)
		local path = PFS:CreatePath({ AgentRadius = 0.6, AgentHeight = 2.8, AgentCanJump = false, WaypointSpacing = 3 })
		local ok = pcall(function() path:ComputeAsync(s.Root.Position, pos) end)
		-- (the waypoints are copied out and the Path destroyed before the walk: it used to stay in memory, 13 Dec 2026)
		local wps = ok and path.Status == Enum.PathStatus.Success and path:GetWaypoints() or nil
		path:Destroy()
		if wps then
			local fine = true
			for i, w in wps do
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
	unpin(s)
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
			-- (a shell hole: to the old ground over its slot, then down into it)
			ok = pathTo(s, fp.slot and fp.slot.Walk or fp.pos, gen)
			if ok and fp.building then s.InBuilding = fp.building end
		end
	end
	if s.Gen ~= gen or s.Dead then return false end
	s.Moving = false
	s.Hum.WalkSpeed = WALK_SPEED
	if not ok then release(s); setPose(s, "Idle"); return false end
	s.AtCover = true; s.Hum.AutoRotate = false
	s.Root.CFrame = CFrame.new(s.Root.Position) * fp.cf.Rotation
	if fp.indoor or fp.slot then pin(s) end
	setPose(s, fp.kind == "Skirmish" and "Aim" or "Cover")
	s.ToggleAt = os.clock() + 1 + math.random() * 1.5
	s.WindowOpen = false
	return true
end
-- smash the pane in front before shooting through it
local function knockWindow(s)
	if s.WindowOpen or not s.Cover or not s.Cover.building then s.WindowOpen = true return end
	s.WindowOpen = true
	local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { s.Cover.building }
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
local threatPenalty   -- (set below) extra cost of an outdoor spot a nearby tank can see into
local function seekCover(s, maxDist, run, zone)
	local best, bd
	local cand = {}
	for _, fp in freePositions(zone and function(fp) return fp.zone == zone end or nil) do
		local d = (fp.pos - s.Root.Position).Magnitude + (fp.indoor and 0 or 12)
		if d < (maxDist or 90) then table.insert(cand, { fp, d }) end
	end
	-- nearest first; only the closest few get the (raycast) check against the nearest tank
	table.sort(cand, function(a, b) return a[2] < b[2] end)
	for k, c in cand do
		local d = c[2] + ((k <= 12 and threatPenalty) and threatPenalty(s, c[1]) or 0)
		if not bd or d < bd then best, bd = c[1], d end
	end
	if not best and zone then return seekCover(s, maxDist, run, nil) end
	if best then task.spawn(goTo, s, best, run) end
	return best ~= nil
end

-- ---------------- sight & weapons ----------------
local function sightParams()
	local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local list = { folder, L.Zones }
	for _, pl in game:GetService("Players"):GetPlayers() do if pl.Character then table.insert(list, pl.Character) end end
	for _, g in Battle.Glass do table.insert(list, g) end
	local bf = Kit.Map("Buildings")
	if bf then
		for _, b in bf:GetChildren() do local n = b:FindFirstChild("Nav"); if n then table.insert(list, n) end end
	end
	for _, x in Battle.Colliders() do table.insert(list, x) end   -- (wrecks: their real shape, not the driving boxes)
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
	-- (a tank behind smoke can't be seen - or aimed at - from here)
	if Battle.SmokeBlocks(eye, u.Pos + Vector3.new(0, 1.8, 0)) then return false, nil end
	local last
	for _, h in { 2.4, 1.3 } do
		local aim = u.Pos + Vector3.new(0, h, 0)
		local hit = GroundSys.Cast(eye, aim - eye, rp)
		if hit and Battle.UnitFromPart(hit.Instance) == u then return true, hit end
		last = hit
	end
	return false, last
end
-- at night a man sees a tank only if it's close, driving with its lights on, under a flare or just fired
local function nightSees(u, d)
	-- (weather, owner 10 Dec 2026: no man sees a tank farther off than a tank crew could in this weather - fog 63
	--  studs - unless it fires: the muzzle flash floor, 0.6 of the clear range)
	if TCok and TCmod.WeatherSight and d > TCmod.WeatherSight() then
		local shot = u.Model and u.Model:GetAttribute("ShotT")
		if not (shot and workspace:GetServerTimeNow() - shot < 5 and d < 140 * 0.6) then return false end
	end
	if not TCok or TCmod.Darkness() <= 0.5 then return true end
	if d < 22 or u.Lights then return true end
	local shot = u.Model and u.Model:GetAttribute("ShotT")
	if shot and workspace:GetServerTimeNow() - shot < 5 then return true end
	return TCmod.FlareLit(u.Pos)
end
local function nearestTank(pos, range)
	local best, bd
	for u in Battle.Tanks do
		if not u.Destroyed and u.Side ~= "Axis" and not u.InSafe then
			local d = (u.Pos - pos).Magnitude
			if d < range and (not bd or d < bd) and nightSees(u, d) then best, bd = u, d end
		end
	end
	return best, bd
end
-- does anything solid stand between this tank's gun and a man crouched at `pos`? (cover only counts if it's
-- actually in the way of THAT tank: a sandbag wall facing north is no use against a tank coming from the east)
local function protectedFrom(pos: Vector3, u, rp)
	local from = u.Pos + Vector3.new(0, 2.2, 0)
	local body = pos + Vector3.new(0, 0.15, 0)
	local d = body - from
	local hit = GroundSys.Cast(from, d, rp)
	if not hit then return false end
	if Battle.SoldierFromPart(hit.Instance) then return false end
	-- the blocker must be near the man (his cover), not something right by the tank he could be seen around
	local along = (hit.Position - from).Magnitude
	return along > d.Magnitude * 0.35
end
-- move to the nearest free position that IS shielded from this tank (indoors counts best); failing that,
-- fall back away from it
local function seekCoverFrom(s, u, maxDist, rp)
	local best, bd
	local here = s.Root.Position
	for _, fp in freePositions() do
		local dist = (fp.pos - here).Magnitude
		if dist < maxDist and dist > 1.5 then
			local score = dist + (fp.indoor and -6 or 0)
			if (not bd or score < bd) and (fp.indoor or protectedFrom(fp.pos, u, rp)) then best, bd = fp, score end
		end
	end
	if not best then
		-- nothing shields him from it: get further away
		for _, fp in freePositions() do
			local dist = (fp.pos - here).Magnitude
			local away = (fp.pos - u.Pos).Magnitude - (here - u.Pos).Magnitude
			if dist < maxDist * 1.5 and away > 12 and (not bd or dist < bd) then best, bd = fp, dist end
		end
	end
	if best then task.spawn(goTo, s, best, true) end
	return best ~= nil
end
threatPenalty = function(s, fp)
	if fp.indoor then return 0 end
	local u = nearestTank(s.Root.Position, 100)
	if not u then return 0 end
	return protectedFrom(fp.pos, u, sightParams()) and 0 or 45
end
-- flanking runs: if a tank close by has him in sight, he drops the plan and runs for cover away from it
fleeCheck = function(s, now)
	if now - (s.FleeChk or 0) < 0.5 then return false end
	s.FleeChk = now
	local u, d = nearestTank(s.Root.Position, 30)
	if not u then return false end
	local rp = sightParams()
	if not canSee(s, u, rp) then return false end
	s.Flanking = false
	if workspace:GetAttribute("InfLog") then print(string.format("[InfLog] flank broken off: %s seen by %s at %.0f studs", s.Model.Name, u.Short or "tank", d)) end
	task.defer(function() if not s.Dead then seekCoverFrom(s, u, 70, rp) end end)
	return true
end
local function goFlank(s, spot)
	if workspace:GetAttribute("InfLog") then print("[InfLog] flanking run: " .. s.Model.Name) end
	s.Flanking = true
	goTo(s, spot, true)
	s.Flanking = false
end
local function muzzle(s)
	if s.AtCover and s.Cover and s.Cover.indoor then return eyeOf(s) + s.Cover.cf.LookVector * 0.15 end
	local a = s.Model:FindFirstChild("Muzzle", true)
	return a and a.WorldPosition or (s.Root.Position + Vector3.new(0, 0.8, 0))
end
-- anti-tank weapons: single-shot rockets (Panzerfaust) or an AT rifle (unlimited rounds, weaker, faster)
local function isRifleAT(s) return s.Model:GetAttribute("ATWeapon") == "ATRifle" end
function ammoOf(s) return isRifleAT(s) and math.huge or (s.Rockets or ROCKETS_PER_MAN) end
function useAmmo(s)
	if isRifleAT(s) then return end
	s.Rockets = ammoOf(s) - 1
	s.Model:SetAttribute("Rockets", s.Rockets)
	-- (the spare readied: ReloadT once the rocket is away - the Animator's clip; s.Reload already holds him longer)
	IR.LauncherFired(s, s.Rockets, os.clock())
end
function reloadOf(s) return isRifleAT(s) and 6 or 14 end
local function fireATRifle(s, u)
	local from = muzzle(s)
	local aim = u.Pos + Vector3.new(0, 1.4, 0)
	local dir = (aim - from).Unit
	dir = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles((math.random() - 0.5) * 0.02, (math.random() - 0.5) * 0.02, 0)).LookVector
	local rp = Battle.ShotParams({ folder })
	local hit = GroundSys.Cast(from, dir * 120, rp)
	local to = hit and hit.Position or from + dir * 120
	Battle.Fx("Tracer", from, to, "ATRifle", Tracers.Color(ZoneMap.Def.Enemy, ZoneMap.Def.Enemy == "USSR" and 14.5 or 7.92))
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
	local hit = GroundSys.Cast(from, dir * 100, rp)
	local to = hit and hit.Position or from + dir * 100
	local t = (to - from).Magnitude / ROCKET_SPEED
	-- the Panzerfaust's bomb leaves the tube: the warhead on his launcher goes (the clients fly a copy of it),
	-- and the spent tube gets a fresh one a few seconds later if he still has a Panzerfaust left
	local wh = s.Model:FindFirstChild("Warhead", true)
	if wh and wh:IsA("BasePart") and wh.Transparency < 1 then
		local sa = wh:FindFirstChildOfClass("SurfaceAppearance")
		wh:SetAttribute("Gone", true)
		Battle.Fx("Rocket", from, to, t, wh)
		task.delay(0.05, function() if wh.Parent then wh.Transparency = 1 end end)
		task.delay(3.5, function()
			if wh.Parent and not s.Dead and ammoOf(s) > 0 then wh.Transparency = 0; wh:SetAttribute("Gone", nil) end
		end)
	else
		Battle.Fx("Rocket", from, to, t)
	end
	s.Model:SetAttribute("ShotT", workspace:GetServerTimeNow())
	Battle.Noise(from, 60)
	task.delay(t, function()
		local h2 = GroundSys.Cast(from, dir * ((to - from).Magnitude + 3), rp)
		if h2 then
			local tank = Battle.UnitFromPart(h2.Instance)
			if tank then
				Battle.Fx("Explosion", h2.Position, h2.Normal, 1.1)
				Battle.ShellHit(tank, h2.Instance, h2.Position, dir, s.Model:GetAttribute("RocketGun") or "Panzerfaust", (h2.Position - from).Magnitude, s)
			else
				Battle.Explode(h2.Position, h2.Normal, 2.0, h2.Instance, dir, 0.8, { Cal = 60, Mortar = true })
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
		local hit = GroundSys.Cast(eye, (u.Pos + Vector3.new(0, 2, 0)) - eye, rp)
		if hit and Battle.UnitFromPart(hit.Instance) == u and not Battle.SmokeBlocks(eye, u.Pos + Vector3.new(0, 2, 0)) then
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
				local hit = GroundSys.Cast(eye, (u.Pos + Vector3.new(0, 2, 0)) - eye, rp)
				if hit and Battle.UnitFromPart(hit.Instance) == u and not Battle.SmokeBlocks(eye, u.Pos + Vector3.new(0, 2, 0)) then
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
		-- an ambush only works from hiding: if a tank has come round to where his cover doesn't shield him (and
		-- it isn't about to get the shot), he slips away to a spot that does
		if u and not s.AimStart and now > (s.NextCoverCheck or 0) then
			s.NextCoverCheck = now + 1.2 + math.random() * 0.6
			if d < 70 and not ambushChance(s, u, d, now) and not protectedFrom(s.Root.Position, u, rp) and canSee(s, u, rp) then
				if workspace:GetAttribute("InfLog") then print(string.format("[InfLog] exposed ambusher relocates: %s, %s at %.0f studs", s.Model.Name, u.Short or "tank", d)) end
				if seekCoverFrom(s, u, 45, rp) then return end
			end
		end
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
					if spot then task.spawn(goFlank, s, spot) end
				end)
			end
		else
			s.AimStart = nil
		end
		return
	end
	-- flanked: the tank can see him behind this cover (or he's out in the open with a tank close by) -> move
	if now > (s.NextCoverCheck or 0) and not (s.Cover and s.Cover.indoor and s.AtCover) then
		s.NextCoverCheck = now + 1.2 + math.random() * 0.6
		local u, d = nearestTank(s.Root.Position, inCover and 85 or 45)
		if u and (not s.Ambush or d < 20) and not protectedFrom(s.Root.Position, u, rp) then
			local _, seenBy = canSee(s, u, rp)
			if seekCoverFrom(s, u, 45, rp) then
				-- (no "flanked" callout text: the man just moves)
				return
			end
		end
	end
	-- duck / peek rhythm while in cover
	if inCover then
		if s.Pose ~= "Cover" and s.Pose ~= "Peek" then setPose(s, "Cover") end
		if s.Pose == "Cover" and now > s.ToggleAt then setPose(s, "Peek"); s.ToggleAt = now + 2.5 + math.random() * 2
		elseif s.Pose == "Peek" and now > s.ToggleAt and not s.AimStart then setPose(s, "Cover"); s.ToggleAt = now + 1.8 + math.random() * 2 + IR.EnemyPop(s) end
	end
	local exposed = (not inCover) or s.Pose == "Peek"
	IR.Tick(s, now, false)   -- (reloads: InfantryRoles)
	if s.Role == "AT" then
		local u = nearestTank(s.Root.Position, AT_RANGE)
		local visible = u and canSee(s, u, rp)
		if ammoOf(s) <= 0 then
			-- out of Panzerfausts: keep his head down until another tube is brought up to him (then back in it)
			if inCover and s.Pose ~= "Cover" then setPose(s, "Cover") end
			if not s.ResupplyAt then s.ResupplyAt = now + 30 + math.random() * 10
			elseif now > s.ResupplyAt then s.ResupplyAt = nil; s.Rockets = 1; s.Model:SetAttribute("Rockets", 1) end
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
						if spot then task.spawn(goFlank, s, spot) end
					end)
				end
			end
			return
		end
		s.AimStart = nil
		if s.Pose == "Prep" then setPose(s, inCover and "Cover" or "Aim") end
		if not visible and now > s.NextFlank then
			s.NextFlank = now + 4 + math.random() * 2
			local u2 = nearestTank(s.Root.Position, 220)
			if u2 then
				local spot = flankSpot(s, u2)
				if spot then task.spawn(goFlank, s, spot) end
			end
		end
	else
		local u, d = nearestTank(s.Root.Position, RIFLE_RANGE)
		local visible, hit = false, nil
		if u and exposed then visible, hit = canSee(s, u, rp) end
		if visible and d < GRENADE_RANGE and now > (s.NextGrenade or 0) then
			-- right up close: an anti-tank grenade onto the engine deck
			s.NextGrenade = now + 14 + math.random() * 6
			face(s, u.Pos)
			-- the throw (SoldierAnim plays it from ThrowT): wind up, and the charge leaves his hand ~0.45 s in
			s.Model:SetAttribute("ThrowT", workspace:GetServerTimeNow())
			local RELEASE = 0.45
			local t = 0.7
			task.delay(RELEASE, function()
				if s.Dead or u.Destroyed or not u.Pos then return end
				local from = muzzle(s) + Vector3.new(0, 0.9, 0)
				local at = u.Pos + Vector3.new(0, (u.HullSize and u.HullSize.Y or 2.5) * 0.9, 0)
				Battle.Fx("Rocket", from, at, t)
			end)
			Battle.Text(s.Root.Position + Vector3.new(0, 2.5, 0), "grenade!", Color3.fromRGB(255, 170, 100))
			task.delay(RELEASE + t, function()
				if u.Destroyed or not u.Pos then return end
				local top = u.Pos + Vector3.new(0, (u.HullSize and u.HullSize.Y or 2.5) * 0.9, 0)
				Battle.Fx("Explosion", top, Vector3.yAxis, 1.3)
				pcall(Battle.ShellHit, u, nil, top, Vector3.new(0, -1, 0), GRENADE, 3, s)
			end)
		elseif visible then
			knockWindow(s)
			face(s, u.Pos)
			if not inCover then setPose(s, "Aim") end
			if now > s.NextShot and IR.Ready(s) then
				s.NextShot = now + IR.EnemyGap(s, 1.4 + math.random() * 1.4)
				if s.Role == "SMG" then IR.EnemyBurst(s, muzzle(s), hit.Position)   -- (an SMG man: a burst)
				else
					Battle.Fx("Rifle", muzzle(s), hit.Position)   -- rifle rounds only spark off armour...
					IR.Shot(s)   -- (ShotT, and a round from his magazine)
				end
				-- ...but they do hurt trucks, recovery vehicles and the crews of open-topped ones
				if u.Spec and (u.Spec.Soft or u.Spec.OpenTop) and not u.InSafe and math.random() < 0.5 then
					u.Health = math.max(0, u.Health - ((u.Spec.Soft and not u.Spec.BulletProof) and 2 or ((u.Spec.OpenTop or not u.Spec.BulletProof) and 1 or 0)))
					u.Model:SetAttribute("Health", math.floor(u.Health + 0.5))
					if u.Health <= 0 and u.OnDestroyed then u.OnDestroyed(u, nil) end
				end
			end
		else
			-- a tank in range he can't see: now and then a man in the street works his way round to get a shot
			if u and not (s.Cover and s.Cover.indoor) and now > (s.NextFlank or 0) then
				s.NextFlank = now + 8 + math.random() * 6
				if math.random() < 0.35 then
					local spot = flankSpot(s, u)
					if spot then task.spawn(goFlank, s, spot) end
				end
			end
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
local function alarm(s, now)
	s.AlertUntil = now + 45
	if s.Roaming then
		s.Roaming = nil
		s.Gen += 1; s.Moving = false
		Battle.Text(s.Root.Position + Vector3.new(0, 2.5, 0), "!", Color3.fromRGB(255, 80, 60))
		local u = nearestTank(s.Root.Position, 160)
		if not (u and seekCoverFrom(s, u, 60, sightParams())) then seekCover(s, 80, true, ZoneMap.ZoneAt(s.Root.Position)) end
		return true
	end
	return false
end
Battle.NoiseEvent.Event:Connect(function(pos: Vector3, radius: number)
	local now = os.clock()
	for s in Battle.Soldiers do
		if not s.Dead and s.Root and (s.Root.Position - pos).Magnitude < radius then
			if s.Patrol then
				alertPatrol(s.Patrol, pos)
			elseif alarm(s, now) then
				-- (a wandering man ran for cover)
			elseif not s.Cover and not s.Moving and not s.KnockedUntil and now - (s.LastHeard or 0) > 3 then
				s.LastHeard = now
				seekCover(s, 80, true, ZoneMap.ZoneAt(s.Root.Position))
			end
			s.AlertUntil = now + 45
		end
	end
end)

-- ---------------- roaming: idle riflemen stretch their legs ----------------
-- Out of contact, men leave their spot now and then and wander about their own zone (a few steps to a
-- doorway, a look round a corner, a smoke by a wall), then settle into a free position again. The moment
-- they see a tank, hear one coming (engines and tracks carry, more so at night) or anyone fires nearby,
-- they break off and run for cover that shields them from it. AT ambushers and men inside buildings stay put.
local function roamSpot(s)
	local here = s.Root.Position
	local z = ZoneMap.ZoneAt(here)
	for _ = 1, 8 do
		local a = math.random() * math.pi * 2
		local r = 8 + math.random() * 18
		local p = here + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local g = workspace:Raycast(p + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), rayDown)
		if g and math.abs(g.Position.Y - here.Y + 1.75) < 3 and ZoneMap.ZoneAt(g.Position) == z and openSpot(g.Position) then return g.Position end
	end
end
task.spawn(function()
	while Kit.Alive() do
		task.wait(3)
		local now = os.clock()
		if ZoneMap.Def and ZoneMap.Def.Tutorial then continue end
		for s in Battle.Soldiers do
			if not s.Dead and s.Root and not s.Patrol and not s.Roaming and not s.Moving and s.AtCover and s.Cover
				and not s.Cover.indoor and s.Role ~= "AT" and not s.AimStart and now > (s.AlertUntil or 0) and not s.KnockedUntil
				and not nearestTank(s.Root.Position, 140) and math.random() < 0.12 then
				local spot = roamSpot(s)
				if spot then
					s.Roaming = true
					release(s)
					task.spawn(function()
						s.Gen += 1
						local gen = s.Gen
						s.Moving = true; s.AtCover = false; s.Hum.AutoRotate = true; s.Hum.WalkSpeed = PATROL_SPEED
						setPose(s, "Walk")
						pathTo(s, spot, gen)
						if s.Gen ~= gen or s.Dead then return end
						s.Moving = false; setPose(s, "Idle")
						task.wait(3 + math.random() * 5)          -- stands about, looks round
						if s.Gen ~= gen or s.Dead then return end
						s.Roaming = nil
						seekCover(s, 60, false, ZoneMap.ZoneAt(s.Root.Position))
					end)
				end
			end
		end
	end
end)
-- wanderers keep their eyes and ears open: a tank seen, or an engine / tracks heard close by, ends the stroll
task.spawn(function()
	while Kit.Alive() do
		task.wait(0.5)
		local now = os.clock()
		local night = TCok and TCmod.Darkness() > 0.5
		for s in Battle.Soldiers do
			if not s.Dead and s.Root then
				local p = s.Root.Position
				for u in Battle.Tanks do
					if not u.Destroyed and u.Side ~= "Axis" and not u.InSafe then
						local d = (u.Pos - p).Magnitude
						local spd = math.abs(u.Speed or 0)
						local hear = (spd > 6 and 80 or (spd > 0.6 and 60 or 22)) * (night and 1.25 or 1)
						local seen = s.Roaming and d < RIFLE_RANGE and nightSees(u, d) and canSee(s, u, sightParams())
						if d < hear or seen then
							if not alarm(s, now) then s.AlertUntil = now + 45 end
							break
						end
					end
				end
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
		table.insert(lostConns, zm:GetAttributeChangedSignal(Kit.A("Owner")):Connect(function()
			if zm:GetAttribute(Kit.A("Owner")) ~= "Allied" then return end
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
	if Battle.SmokeBlocks(eye, K) then return false end
	local hit = GroundSys.Cast(eye, K - eye, rp)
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
-- difficulty by depth: the points nearest your camp are EASY, then MEDIUM and HARD, and the ones deepest in
-- (the middle / far end of the area) are HARDEST: more men, more anti-tank weapons
local TIER_MEN = { 0.75, 1.0, 1.3, 1.65 }
local TIER_NAME = { "EASY", "MEDIUM", "HARD", "HARDEST" }
local function tiers(depth)
	local maxD = 1
	for z, d in depth do if not ZoneMap.Data.Zones[z].home then maxD = math.max(maxD, d) end end
	local out = {}
	for z = 1, ZoneMap.Count do
		local d = depth[z] or maxD
		out[z] = ZoneMap.Def.Tutorial and 1 or math.clamp(math.ceil(d / maxD * 4), 1, 4)
		local m = ZoneMap.ZoneModel(z)
		if m and not ZoneMap.Data.Zones[z].home then m:SetAttribute("Tier", out[z]); m:SetAttribute("TierName", TIER_NAME[out[z]]) end
	end
	return out
end
local zoneTier = {}
local function garrison()
	local depth = zoneDepth()
	zoneTier = tiers(depth)
	local rp = sightParams()
	local total = 0
	local skip = frontZone()
	for z = 1, ZoneMap.Count do
		if axisZone(z) and z ~= skip then
			local n = ZoneMap.Data.Zones[z].troops or (ZoneMap.Data.Zones[z].name ~= "" and TROOPS_KEY or TROOPS_SECTOR)
			if not ZoneMap.Def.Tutorial then n = math.max(1, math.floor(n * TIER_MEN[zoneTier[z] or 2] + 0.5)) end
			-- the area's hardpoint (the Eiffel Tower in Paris): the biggest garrison on the map
			if ZoneMap.Data.Zones[z].hardpoint then n = math.ceil(n * 1.3) end
			local list = freePositions(function(fp) return fp.zone == z and (fp.access ~= "Spawn" or fp.indoor) end)   -- (indoor spots count: the garrison starts in place)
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
						fp._score = -math.abs(d - 24) + (fp.indoor and 14 or 0) + (fp.kind == "Corner" and 3 or 0)   -- (a house at the point gets garrisoned before open ground)
						table.insert(sides[(fp.pos - K):Dot(right) >= 0 and 1 or 2], fp)
					end
				end
				for _, sd in sides do table.sort(sd, function(x, y) return x._score > y._score end) end
				-- two teams = crossfire from both sides of the approach; otherwise one team holds a strongpoint
				local teams = {}
				-- a garrisonable building that sees the approach: the whole squad holds it as a strongpoint
				local topIn
				for _, sd in sides do if sd[1] and sd[1].indoor and (not topIn or sd[1]._score > topIn._score) then topIn = sd[1] end end
				if topIn then
					teams = { { anchor = topIn, size = n, kind = "Strongpoint" } }
				elseif n >= 3 and #sides[1] > 0 and #sides[2] > 0 then
					teams = { { anchor = sides[1][1], size = math.ceil(n / 2), kind = "Crossfire" }, { anchor = sides[2][1], size = math.floor(n / 2), kind = "Crossfire" } }
				else
					local best = sides[1][1] or sides[2][1] or list[math.random(1, #list)]
					teams = { { anchor = best, size = n, kind = (best.kind == "Corner") and "Corner" or "Strongpoint" } }
				end
				-- named zones always have a Panzerfaust man; small sectors only every other one
				local atLeft = n >= 3 and math.max(1, math.floor(n * AT_RATIO + 0.5)) or ((z % 2 == 0) and 1 or 0)
				if (zoneTier[z] or 2) >= 3 and not ZoneMap.Def.Tutorial then atLeft += 1 end     -- hard points: an extra AT man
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
-- ---------------- squads: small teams on the move behind the lines ----------------
-- A few teams of 4-5 (one with the AT weapon) walk a beat through the deep end of the map: their home point and
-- one or two enemy points next to it, there and back, in file. They don't fire while on the move; the moment
-- one of them sees or hears a tank (or fire lands near them) the whole team goes to ground together where
-- they stand, and from then on fights like any other garrison.
local squads = {}
local squadGen = 0
local function zonePoint(zi)
	local flag = ZoneMap.FlagPos(zi)
	for ring = 0, 5 do
		local r = ring * 4
		local n = ring == 0 and 1 or ring * 6
		local off = math.random() * math.pi * 2
		for k = 0, n - 1 do
			local a = off + k / n * math.pi * 2
			local p = flag + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local g = workspace:Raycast(p + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), rayDown)
			if g and math.abs(g.Position.Y - flag.Y) < 2 and ZoneMap.ZoneAt(g.Position) == zi and openSpot(g.Position) then return g.Position end
		end
	end
end
local function squadAlive(p) for _, s in p.Members do if not s.Dead then return true end end return false end
local function runSquad(p, myGen)
	local i, dirn = 1, 1
	while not p.Alerted and squadGen == myGen and Kit.Alive() and squadAlive(p) do
		-- next stop along the beat (ping-pong); skip points you've taken since
		if #p.Legs > 1 then
			i += dirn
			if i > #p.Legs then i = #p.Legs - 1; dirn = -1 elseif i < 1 then i = 2; dirn = 1 end
		end
		local leg = p.Legs[i]
		if not axisZone(leg.Zone) then
			table.remove(p.Legs, i)
			if #p.Legs == 0 then alertPatrol(p, p.Members[1].Root and p.Members[1].Root.Position or leg.Pos) break end
			i = math.clamp(i, 1, #p.Legs)
			continue
		end
		local lead
		for _, s in p.Members do if not s.Dead then lead = s break end end
		local from = lead and lead.Root and lead.Root.Position or leg.Pos
		local back = Vector3.new(leg.Pos.X - from.X, 0, leg.Pos.Z - from.Z)
		back = back.Magnitude > 0.5 and back.Unit or Vector3.new(0, 0, 1)
		local pending, k = 0, 0
		for _, s in p.Members do
			if not s.Dead and s.Patrol == p then
				k += 1
				pending += 1
				local slot = k
				task.spawn(function()
					s.Gen += 1
					local gen = s.Gen
					s.Moving = true; s.Hum.AutoRotate = true; s.Hum.WalkSpeed = PATROL_SPEED
					setPose(s, "Walk")
					task.wait((slot - 1) * 0.6)  -- file, not a blob
					pathTo(s, leg.Pos - back * (slot - 1) * 2.4, gen)
					if s.Gen == gen and s.Patrol == p then s.Moving = false; setPose(s, "Idle") end
					pending -= 1
				end)
			end
		end
		local t0 = os.clock()
		while pending > 0 and not p.Alerted and os.clock() - t0 < 70 do task.wait(0.3) end
		if p.Alerted then break end
		task.wait(4 + math.random() * 5)     -- a breather at each stop
	end
end
local function spawnSquads()
	table.clear(squads)
	squadGen += 1
	local myGen = squadGen
	if ZoneMap.Def.Tutorial then return 0, 0 end
	-- the deep end: HARD and HARDEST points still held by the enemy
	local deep, isDeep = {}, {}
	for z = 1, ZoneMap.Count do
		if axisZone(z) and (zoneTier[z] or 0) >= 3 and ZoneMap.Data.Zones[z].id ~= PATROL_ZONE then table.insert(deep, z); isDeep[z] = true end
	end
	if #deep == 0 then return 0, 0 end
	-- about one team per three deep points, 2 to 4 teams, each with its own home point
	local want = math.clamp(math.floor(#deep / 3 + 0.5), 2, 4)
	local homes = table.clone(deep)
	for k = #homes, 2, -1 do local j = math.random(k); homes[k], homes[j] = homes[j], homes[k] end
	local men, made = 0, 0
	for _, home in homes do
		if made >= want then break end
		-- the beat: home + up to two deep neighbours
		local route = { home }
		local nbrs = {}
		for _, n in ZoneMap.Neighbors[home] do if isDeep[n] then table.insert(nbrs, n) end end
		for k = #nbrs, 2, -1 do local j = math.random(k); nbrs[k], nbrs[j] = nbrs[j], nbrs[k] end
		for k = 1, math.min(2, #nbrs) do table.insert(route, k == 1 and 1 or #route + 1, nbrs[k]) end
		local legs = {}
		for _, z in route do local pt = zonePoint(z); if pt then table.insert(legs, { Zone = z, Pos = pt }) end end
		if #legs >= 1 then
			local start = legs[math.clamp(math.ceil(#legs / 2), 1, #legs)]
			local size = (zoneTier[home] or 3) >= 4 and 5 or 4
			local p = { Members = {}, Legs = legs, Zone = home, Alerted = false, Squad = true }
			local yaw = math.random() * math.pi * 2
			local dir = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
			for k = 1, size do
				local at = start.Pos - dir * (k - 1) * 2.4
				local s = spawnSoldier(k == 3 and "AT" or "Rifleman", CFrame.lookAt(at, at + dir))
				s.Patrol = p; s.Hum.WalkSpeed = PATROL_SPEED
				s.Model:SetAttribute("Patrol", true); s.Model:SetAttribute("Squad", made + 1)
				table.insert(p.Members, s)
				men += 1
			end
			made += 1
			table.insert(squads, p)
			task.spawn(runSquad, p, myGen)
		end
	end
	return made, men
end
-- for the session's events (Events module): an assault team of n men walks out of enemy point fromZ and runs
-- to take up positions in point toZ (fromZ == toZ: they just dig in there). Returns the soldiers.
function Kit.SpawnAttackers(fromZ, toZ, n)
	local start = zonePoint(fromZ)
	if not start then return {} end
	local flag = ZoneMap.FlagPos(toZ)
	local spots = {}
	for _, fp in positions do if fp.zone == toZ and not fp.occupant and not broken(fp) and fp.access ~= "Spawn" then table.insert(spots, fp) end end
	table.sort(spots, function(a, b) return (a.pos - flag).Magnitude < (b.pos - flag).Magnitude end)
	local out = {}
	for k = 1, n do
		local at = start + Vector3.new(math.random(-3, 3), 0, math.random(-3, 3))
		local s = spawnSoldier((k % 3 == 2) and "AT" or "Rifleman", CFrame.new(at))
		table.insert(out, s)
		local fp = table.remove(spots, 1)
		task.spawn(function()
			task.wait(k * 0.4)
			if s.Dead then return end
			if fp then goTo(s, fp, true)
			else
				s.Gen += 1
				local g = s.Gen
				s.Moving = true; s.Hum.WalkSpeed = RUN_SPEED; setPose(s, "Run")
				pathTo(s, flag + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6)), g)
				if s.Gen == g then s.Moving = false; setPose(s, "Idle"); seekCover(s, 40, true, toZ) end
			end
		end)
	end
	return out
end
-- Studio testing: session folder attribute TestNoise = Vector3 -> a loud bang there (as a shell landing would)
if game:GetService("RunService"):IsStudio() then
	Kit.Folder:GetAttributeChangedSignal("TestNoise"):Connect(function()
		local p = Kit.Folder:GetAttribute("TestNoise")
		if typeof(p) == "Vector3" then Battle.NoiseEvent:Fire(p, 30) end
	end)
end

-- ---------------- (re)garrison whenever a new area becomes active ----------------
local function activate()
	local me = coroutine.running()
	if not workspace:GetAttribute("PerfLoadOff") then deploy.Own[me] = true; deploy.Thread = me; deploy.T = os.clock(); Kit.GarrisonDeploying = true end
	-- whatever is left of the last area's garrison is gone
	for sol in table.clone(Battle.Soldiers) do
		sol.Dead = true; sol.Gen = (sol.Gen or 0) + 1
		Battle.Soldiers[sol] = nil; Battle.SoldierByModel[sol.Model] = nil
	end
	if deploy.Thread == me then for _, c in folder:GetChildren() do c:Destroy(); spreadStep() end end
	folder:ClearAllChildren()
	patrol = nil
	scanArea()
	hookLost()
	local placed = garrison()
	spawnPatrol()
	local ns, nm = spawnSquads()
	if deploy.Thread == me then deploy.Thread = nil; Kit.GarrisonDeploying = nil end
	print(string.format("[Enemy] %s: garrison placed: %d men%s + %d squads on the move (%d men) (fixed, no reinforcements)", ZoneMap.Area, placed, patrol and " + patrol of 4" or "", ns, nm))
end
-- (once per arrival: it used to run at load and again on AreaServer's start-up Changed - two garrisons)
ZoneMap.OnArrive(function() task.wait(0.3); activate() end)

-- ---------------- counterattacks: the enemy takes back points you leave unguarded ----------------
-- Every few seconds: a point you hold that borders the enemy, with none of your tanks on it, may draw a
-- counterattack — men from the neighbouring enemy points (never stripping a point bare) and, from the hard
-- end of the map, a tank. If they get onto the point and stay there, it falls back to the enemy (ZoneServer).
local lastCounter = 0
local function guards(z)
	local n = 0
	for _, t in Kit.AllTanks() do
		local st = t:GetAttribute("State")
		if t.PrimaryPart and st ~= "Destroyed" and ZoneMap.ZoneAt(t.PrimaryPart.Position) == z then n += 1 end
	end
	return n
end
-- how far the nearest of your live tanks is from a point (the enemy only moves in when it looks safe)
local function nearestTankDist(pos)
	local best = math.huge
	for _, t in Kit.AllTanks() do
		if t.PrimaryPart and t:GetAttribute("State") ~= "Destroyed" then
			best = math.min(best, (t.PrimaryPart.Position - pos).Magnitude)
		end
	end
	return best
end
local function counterattack(z)
	local flag = ZoneMap.FlagPos(z)
	local near = {}
	for _, nz in ZoneMap.Neighbors[z] do if axisZone(nz) then near[nz] = true end end
	if not next(near) then return false end
	-- volunteers: idle men holding the neighbouring enemy points, nearest first, at least one left behind each
	local byZone, cands = {}, {}
	for s in Battle.Soldiers do
		if not s.Dead and s.Root and not s.Moving and not s.Patrol and not (s.KnockedUntil and os.clock() < s.KnockedUntil) and s.Cover and near[s.Cover.zone] then
			byZone[s.Cover.zone] = (byZone[s.Cover.zone] or 0) + 1
			table.insert(cands, s)
		end
	end
	table.sort(cands, function(a, b) return (a.Root.Position - flag).Magnitude < (b.Root.Position - flag).Magnitude end)
	local want = math.clamp(1 + (zoneTier[z] or 2), 2, 4)
	local sent = 0
	local spots = {}
	for _, fp in positions do if fp.zone == z and not fp.occupant and not broken(fp) and fp.access ~= "Spawn" then table.insert(spots, fp) end end
	table.sort(spots, function(a, b) return (a.pos - flag).Magnitude < (b.pos - flag).Magnitude end)
	for _, s in cands do
		if sent >= want or #spots == 0 then break end
		if byZone[s.Cover.zone] > 1 then
			byZone[s.Cover.zone] -= 1
			s.Ambush = false
			local fp = table.remove(spots, 1)
			task.spawn(goTo, s, fp, true)
			sent += 1
		end
	end
	-- and a tank, if one is defending next door
	if not script.Parent then return false end
	local ok, EA = pcall(require, script.Parent.EnemyArmor)
	local tank
	if ok and EA.Units then
		local bd
		for _, u in EA.Units do
			if type(u) == "table" and not u.Destroyed and u.Pos and u.Spec and not u.Spec.Soft and not u.Spec.Static and u.Spec.Type ~= "AT" and u.Zone and near[u.Zone] then
				local d = (u.Pos - flag).Magnitude
				if not bd or d < bd then tank, bd = u, d end
			end
		end
		if tank and math.random() < 0.7 then
			local to = flag + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
			tank.Zone = z
			pcall(EA.MoveTo, tank, to, math.atan2(-(to.X - tank.Pos.X), -(to.Z - tank.Pos.Z)))
		else tank = nil end
	end
	if sent == 0 and not tank then return false end
	local name = ZoneMap.Data.Zones[z].name ~= "" and ZoneMap.Data.Zones[z].name or "one of your points"
	Kit.FireAll(game.ReplicatedStorage.Squads.SupplyFeed, 0, "ENEMY COUNTERATTACK on " .. TextCase.upper(name) .. "! Send a tank to hold it")
	return true
end
task.spawn(function()
	while Kit.Alive() do
		task.wait(10)
		if ZoneMap.Def.Tutorial or os.clock() - lastCounter < 20 or deploy.Thread then continue end
		-- the enemy pushes onto a point when it judges it safe: no tank of yours on it, and the nearer your
		-- closest tank is, the less likely they are to try (right next to it: they won't). A clearly safe point
		-- (no tank within ~140 studs) is retaken almost straight away; a risky one only after a long lull.
		local best, bestSafety = nil, 0
		for z = 1, ZoneMap.Count do
			local zd = ZoneMap.Data.Zones[z]
			if not zd.home and ZoneMap.Owner(z) == "Allied" and guards(z) == 0 then
				local borders = false
				for _, nz in ZoneMap.Neighbors[z] do if axisZone(nz) then borders = true break end end
				if borders then
					local d = nearestTankDist(ZoneMap.FlagPos(z))
					local safety = math.clamp((d - 55) / 85, 0, 1)   -- 0 at <=55 studs, 1 at >=140
					if safety > bestSafety + math.random() * 0.15 then best, bestSafety = z, safety end
				end
			end
		end
		local since = os.clock() - lastCounter
		if best and bestSafety > 0 then
			-- clearly safe: go now; half-safe: wait for a longer lull first
			local go = (bestSafety >= 0.95 and math.random() < 0.85)
				or (bestSafety >= 0.5 and since > 35 and math.random() < 0.5)
				or (since > 60 and math.random() < 0.3 * bestSafety)
			if go and counterattack(best) then lastCounter = os.clock() end
		end
	end
end)

-- ---------------- falls: knocked down or killed, never just hurt ----------------
task.spawn(function()
	while Kit.Alive() do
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

-- a shell bursting near a man out in the open: he throws himself flat, stays down a few seconds, then gets up
-- and makes for cover (men already in cover just duck as they always do; a man aiming a Panzerfaust holds)
Battle.OnNearMiss = function(s, pos)
	if not Battle.Soldiers[s] or s.Dead or not s.Root or s.InBuilding then return end
	if s.AtCover and s.Cover and s.Cover.kind ~= "Skirmish" then return end
	if s.AimStart or s.Pose == "Prone" or s.Pose == "Knocked" then return end
	local now = os.clock()
	if s.KnockedUntil and now < s.KnockedUntil then return end
	if math.random() < 0.25 then return end
	s.Gen += 1; s.Moving = false; release(s)
	s.Hum:MoveTo(s.Root.Position)
	s.Hum.WalkSpeed = 0
	local dur = 2.2 + math.random() * 1.8
	s.KnockedUntil = now + dur
	setPose(s, "Prone")
	local gen = s.Gen
	task.delay(dur, function()
		if s.Dead or s.Gen ~= gen then return end
		s.KnockedUntil = nil
		s.Hum.WalkSpeed = WALK_SPEED
		setPose(s, "Idle")
		seekCover(s, 60, true)
	end)
end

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

local loopWarned = false
while Kit.Alive() do
	local now = os.clock()
	-- (nobody thinks while the garrison is being placed: PerfLoad)
	for s in (deploy.Thread and {} or Battle.Soldiers) do
		-- (Studio test hook, never live: workspace EnemyPause = true, or TestPaused = true on a soldier's model, and he
		--  stops thinking - no moving on, no firing. 13 Dec 2026)
		if STUDIO and (workspace:GetAttribute("EnemyPause") == true or (s.Root and s.Root.Parent and s.Root.Parent:GetAttribute("TestPaused") == true)) then
			s.NextThink = now + 0.5
		end
		if now > s.NextThink then
			s.NextThink = now + 0.3 + math.random() * 0.15
			local ok, err = pcall(think, s, now)
			if not ok then warn("[Enemy] " .. tostring(err)) end
		end
	end
	-- a patrol that sees a tank breaks off too
	-- (everything in this loop is guarded: this loop runs inside the module's require, so one uncaught error
	-- here kills EnemyServer outright, and with it every soldier's death handler)
	local ok, err = pcall(function()
		local groups = table.clone(squads)
		if patrol then table.insert(groups, patrol) end
		local rp
		for _, g in groups do
			if not g.Alerted then
				for _, s in g.Members do
					if not s.Dead and s.Root then
						local pos = s.Root.Position
						local u = nearestTank(pos, 80)
						if u then
							rp = rp or sightParams()
							-- seen (60 studs), or heard: a moving tank's engine and tracks carry
							local d = (u.Pos - pos).Magnitude
							local heard = (g.Squad and math.abs(u.Speed or 0) > 1 and d < 70) or d < 22
							if heard or (d < 60 and canSee(s, u, rp)) then alertPatrol(g, u.Pos) break end
						end
					end
				end
			end
		end
		crush()
	end)
	if not ok and not loopWarned then loopWarned = true; warn("[Enemy] main loop: " .. tostring(err)) end
	task.wait(0.1)
end
return true

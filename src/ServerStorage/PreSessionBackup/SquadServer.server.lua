--[[
	SquadServer — each player commands a platoon of six small tanks; the tank type follows the nation the
	player fights for in the active area (AreaDefs: T-34s, M4 Shermans, Panzer IIIs...).

	In camp      : the platoon follows its player in formation (never leaves camp on its own).
	Leaving camp : un-ordered tanks drive to the rally point outside the gate and wait for orders.
	Orders       : the client sends ("Order", zoneIndex, {unitIds}) or ("Return", {unitIds}).
	               Tanks ordered to the same zone form a group; the group's formation depends on how many are in it
	               (1 single, 2 side-by-side, 3 triangle, 4 diamond, 5 "^", 6 diamond + trailing wings) and faces the front.
	Movement     : kinematic, server-owned — throttle/brake/turn-rate model (accelerates, brakes, turns before driving).
	Unit model attribute State: Following / ToRally / AtRally / Moving / Holding / Returning / InCamp
]]
local Players = game:GetService("Players")
local PFS = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")
local ZoneMap = require(game.ReplicatedStorage.Squads.ZoneMap)
local Battle = require(game.ServerStorage.Combat.Battle)
local TC = require(script.TankCombat)
local Profiles = require(game.ServerStorage.Profiles)
local TankRig = require(game.ServerStorage.Combat.TankRig)
local Upg = require(game.ReplicatedStorage.Squads.Upgrades)

local UNIT_COUNT = 6
local DEBUG = false
local MAX_SPEED = 13        -- studs/s top speed
local ACCEL = 4.5           -- studs/s² — takes ~3 s to reach top speed
local BRAKE = 9             -- studs/s²
local TURN_RATE = math.rad(70)
local Steer = require(game.ServerStorage.Combat.Steer)   -- no neutral steering: hulls turn only while rolling
local SPACING = 8.5         -- formation spacing in studs (room to manoeuvre and to shoot past each other)
local TANK_R, TANK_HALF = 2.25, 2.3   -- hull footprint: two circles along the hull
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local TEMPLATE, FACTION
local SLOW_SPEED = 5        -- "slow advance" order: crawl forward, guns firing on the move
local MAX_DROP = 2.3        -- tanks never drive off a ledge deeper than this (river embankment, holes); = climb limit, so nothing they climb traps them
local LOW_GROUND = 2.6      -- anything below this height is river ice / void: no-go
local CLAIM_R = 26          -- a tank this close to its objective claims the nearest free formation slot

-- the active area (re-bound whenever the campaign moves on)
local L, ZONES, CAMP, RALLY, ASSEMBLY
local Command = game.ReplicatedStorage.Squads.SquadCommand

for _, g in { "Units", "Characters", "TroopPassable" } do pcall(function() PhysicsService:RegisterCollisionGroup(g) end) end
PhysicsService:CollisionGroupSetCollidable("Units", "Units", false)
PhysicsService:CollisionGroupSetCollidable("Units", "Characters", false)
PhysicsService:CollisionGroupSetCollidable("Units", "TroopPassable", false)

local squadsFolder = workspace:FindFirstChild("Squads") or Instance.new("Folder")
squadsFolder.Name = "Squads"; squadsFolder.Parent = workspace

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.CollisionGroup = "Units"
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.CollisionGroup = "Units"

-- building footprints (grown by half a hull) - tanks never drive into a building, even a ruin
local FOOTPRINTS = {}
local function bindArea()
	L = workspace.Areas:WaitForChild(ZoneMap.Area)
	ZONES = L:WaitForChild("Zones")
	CAMP, RALLY, ASSEMBLY = ZONES:WaitForChild("BaseCampArea"), ZONES:WaitForChild("RallyPoint"), ZONES:WaitForChild("CampAssembly")
	FACTION = Defs.Factions[ZoneMap.Def.Player] or Defs.Factions.USSR
	TEMPLATE = game.ServerStorage.TankTemplates:FindFirstChild(FACTION.Tank) or game.ServerStorage.TankTemplates.T34_Small
	rayParams.FilterDescendantsInstances = { squadsFolder, ZONES }
	local ex = { squadsFolder, ZONES, workspace.Terrain }
	if L:FindFirstChild("Ground") then table.insert(ex, L.Ground) end
	if L:FindFirstChild("BaseCamp") and L.BaseCamp:FindFirstChild("Ground") then table.insert(ex, L.BaseCamp.Ground) end
	overlap.FilterDescendantsInstances = ex
	table.clear(FOOTPRINTS)
	if L:FindFirstChild("Buildings") then
		for _, b in L.Buildings:GetChildren() do
			if b:IsA("Model") and not b:GetAttribute("Passable") then
				local cf, size = b:GetBoundingBox()
				table.insert(FOOTPRINTS, { CF = CFrame.new(cf.Position.X, 0, cf.Position.Z) * cf.Rotation, HX = size.X / 2 + 1.0, HZ = size.Z / 2 + 1.0 })
			end
		end
	end
end
bindArea()
local function inBuilding(p: Vector3, extra: number?): boolean
	local e = extra or 0
	for _, f in FOOTPRINTS do
		local l = f.CF:PointToObjectSpace(Vector3.new(p.X, 0, p.Z))
		if math.abs(l.X) < f.HX + e and math.abs(l.Z) < f.HZ + e then return true end
	end
	return false
end
-- path-finder no-go volumes (river ice, building footprints) are seen by PathfindingService only
pcall(function() PhysicsService:RegisterCollisionGroup("NoGoVolume") end)
for _, g in PhysicsService:GetRegisteredCollisionGroups() do PhysicsService:CollisionGroupSetCollidable("NoGoVolume", g.name, false) end
local function inCamp(pos: Vector3): boolean
	local p = CAMP.CFrame:PointToObjectSpace(pos)
	return math.abs(p.X) <= CAMP.Size.X / 2 and math.abs(p.Z) <= CAMP.Size.Z / 2
end
local function flat(v: Vector3) return Vector3.new(v.X, 0, v.Z) end

local function groundAt(x: number, z: number, nearY: number): Vector3?
	local hit = workspace:Raycast(Vector3.new(x, nearY + 3, z), Vector3.new(0, -12, 0), rayParams)
	return hit and hit.Position or nil
end
-- probe used while driving: starts just above max step height so overhangs (tent canvas, gantries) are ignored
local function groundBelow(x: number, z: number, y: number): Vector3?
	local hit = workspace:Raycast(Vector3.new(x, y + 2.3, z), Vector3.new(0, -8, 0), rayParams)
	return hit and hit.Position or nil
end
-- a spot a tank can sit on: ground near the expected height and nothing solid in a tank-sized box
local function noGo(p: Vector3): boolean
	if p.Y < LOW_GROUND or inBuilding(p) then return true end
	return false
end
local function isOpen(p: Vector3, yaw: number?): boolean
	if noGo(p) then return false end
	-- a whole tank footprint (plus a little margin) at the heading it will park at
	local cf = CFrame.new(p + Vector3.new(0, 2.3, 0)) * CFrame.Angles(0, yaw or 0, 0)
	local parts = workspace:GetPartBoundsInBox(cf, Vector3.new(5.2, 3.2, 10), overlap)
	for _, q in parts do if q.CanCollide then return false end end
	return true
end
-- straight drive from a to b stays out of buildings and off the ice
local function segmentClear(a: Vector3, b: Vector3): boolean
	local d = flat(b - a)
	local n = math.max(1, math.ceil(d.Magnitude / 1.5))
	for k = 1, n do
		local p = a + d * (k / n)
		local g = groundAt(p.X, p.Z, math.max(a.Y, b.Y))
		if not g or g.Y < LOW_GROUND or inBuilding(g, 0.8) then return false end
	end
	return true
end
local function footprintsOverlap(p1: Vector3, y1: number, p2: Vector3, y2: number, margin: number?): boolean
	local f1 = Vector3.new(-math.sin(y1), 0, -math.cos(y1)) * TANK_HALF
	local f2 = Vector3.new(-math.sin(y2), 0, -math.cos(y2)) * TANK_HALF
	local lim = 2 * TANK_R + (margin or 0)
	for _, a in { p1 + f1, p1 - f1 } do
		for _, b in { p2 + f2, p2 - f2 } do
			if Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude < lim then return true end
		end
	end
	return false
end
local function findOpen(pt: Vector3, used: { Vector3 }, yaw: number?, zone: number?): Vector3
	for ring = 0, 11 do
		local count = ring == 0 and 1 or ring * 6
		for k = 0, count - 1 do
			local a = k / count * math.pi * 2
			local r = ring * 2.2
			local g = groundAt(pt.X + math.cos(a) * r, pt.Z + math.sin(a) * r, pt.Y)
			if g and math.abs(g.Y - pt.Y) < 2.5 and isOpen(g, yaw) and (not zone or ZoneMap.ZoneAt(g) == zone) then
				local ok = true
				for _, u in used do if footprintsOverlap(u, yaw or 0, g, yaw or 0, 0.8) then ok = false break end end
				if ok then return g end
			end
		end
	end
	return pt
end

-- formation offsets in spacing units: {right, forward}
local FORMATIONS = {
	{ { 0, 0 } },
	{ { -0.6, 0 }, { 0.6, 0 } },                                            -- side by side
	{ { 0, 0.6 }, { -0.75, -0.55 }, { 0.75, -0.55 } },                     -- triangle
	{ { 0, 1 }, { -1, 0 }, { 1, 0 }, { 0, -1 } },                           -- diamond
	{ { 0, 1 }, { -1, 0 }, { 1, 0 }, { -2, -1 }, { 2, -1 } },               -- ^ arrowhead
	{ { 0, 1 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { -2, -1 }, { 2, -1 } },    -- diamond + a wing trailing on each side
}
-- returns slot positions and a heading per slot. Flank tanks fan out (up to 45°) so every hull keeps
-- its frontal armour toward the threat arc instead of presenting a side.
local function formationSlots(center: Vector3, facing: Vector3, n: number, zone: number?): ({ Vector3 }, { number })
	local f = flat(facing)
	f = f.Magnitude > 0.01 and f.Unit or Vector3.new(0, 0, -1)
	local right = f:Cross(Vector3.yAxis)
	local base = math.atan2(-f.X, -f.Z)
	local slots, yaws = {}, {}
	for _, o in FORMATIONS[math.clamp(n, 1, 6)] do
		-- tighten the slot toward the centre until it lies inside the zone being held
		local scale = 1
		local p = center + (right * o[1] + f * o[2]) * SPACING * scale
		while zone and ZoneMap.ZoneAt(p) ~= zone and scale > 0.3 do
			scale -= 0.15
			p = center + (right * o[1] + f * o[2]) * SPACING * scale
		end
		local g = groundAt(p.X, p.Z, center.Y) or Vector3.new(p.X, center.Y, p.Z)
		local yaw = base - math.clamp(o[1] * math.rad(22), -math.rad(45), math.rad(45))
		local spot = findOpen(g, slots, yaw, zone)
		if spot == g and (not isOpen(g, yaw) or (zone and ZoneMap.ZoneAt(g) ~= zone)) then
			spot = findOpen(g, slots, yaw)
			-- nowhere open near this slot (inside a building, on the ice...): fall back toward the objective itself
			if spot == g and not isOpen(g, yaw) then spot = findOpen(center, slots, yaw) end
		end
		table.insert(slots, spot)
		table.insert(yaws, yaw)
	end
	return slots, yaws
end
local function yawOf(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z)
end

-- ---------------- unit model ----------------
local newUnit, applyUpgrades, onBarrel, onRepaired
local function makeUnit(player: Player, i: number, at: CFrame)
	-- each platoon slot carries the tank the player assigned to it in the Garage (default: the nation's standard tank)
	local tpl = Profiles.TemplateFor(player, ZoneMap.Def.Player, i) or TEMPLATE
	local m = tpl:Clone()
	m.Name = "Tank_" .. i
	m:SetAttribute("Short", tpl:GetAttribute("Short") or FACTION.Short)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m:PivotTo(at)
	local root, ap, ao, secs = TankRig.Rig(m)
	m:SetAttribute("Owner", player.UserId); m:SetAttribute("Index", i); m:SetAttribute("State", "Following")
	return m, root, ap, ao, secs
end

-- ---------------- squads ----------------
local squads = {}

local function setState(u, s: string)
	if u.State ~= s then u.State = s; u.Model:SetAttribute("State", s) end
end

local plan
function plan(u)
	if u.Planning then return end
	u.Planning = true
	local goal = u.Final
	task.spawn(function()
		local from = u.Pos
		local wps
		local force = u.ForcePFS; u.ForcePFS = false
		if not force and flat(goal - from).Magnitude < 40 then
			local d = (goal - from) + Vector3.new(0, 0, 0)
			local hit = workspace:Spherecast(from + Vector3.new(0, 2.4, 0), 2.1, Vector3.new(d.X, goal.Y - from.Y, d.Z), rayParams)
			if not hit and segmentClear(from, goal) then wps = { goal } end
		end
		if not wps then
			local all
			for _, radius in { 3.2, 2.4 } do
				local path = PFS:CreatePath({ AgentRadius = radius, AgentHeight = 4.5, AgentCanJump = false, WaypointSpacing = 5, Costs = { TankNoGo = 40, TankRiver = math.huge } })
				local ok = pcall(function() path:ComputeAsync(from, goal) end)
				if ok and path.Status == Enum.PathStatus.Success then all = path:GetWaypoints() break end
			end
			if all then
				local pts = {}
				for k = 2, #all do table.insert(pts, all[k].Position) end
				if #pts == 0 then pts = { goal } else pts[#pts] = goal end
				-- string-pulling: from each kept point, jump to the farthest point a tank-wide sweep can reach
				wps = {}
				local anchor, k = from, 1
				while k <= #pts do
					local best = k
					for j = #pts, k + 1, -1 do
						local d = pts[j] - anchor
						if flat(d).Magnitude < 60 and not workspace:Spherecast(anchor + Vector3.new(0, 2.4, 0), 2.2, Vector3.new(d.X, pts[j].Y - anchor.Y, d.Z), rayParams) and segmentClear(anchor, pts[j]) then
							best = j break
						end
					end
					table.insert(wps, pts[best])
					anchor = pts[best]; k = best + 1
				end
			else
				wps = { goal }
				-- no route from where we are (wedged inside a prop): push straight through for a moment
				if force then u.GhostUntil = os.clock() + 2.5 end
			end
		end
		u.Planning = false
		if u.Final == goal then u.Path = wps; u.PathGoal = goal
		elseif u.Final then plan(u) end
	end)
end

local function setFinal(u, p: Vector3, yaw: number)
	u.FinalYaw = yaw
	if not u.Final or flat(u.Final - p).Magnitude > 1.5 then
		u.Final = p; u.Arrived = false
		plan(u)
	end
end

-- group = { Kind = "Follow"|"Rally"|"Zone"|"Camp", Zone = index?, Units = {} }
local function groupFacing(sq, g, center: Vector3): Vector3
	if g.Kind == "Zone" then
		-- face the threat: every enemy-held neighbouring zone pulls the heading toward it (closer = stronger),
		-- blended with the direction of advance so a group pushing up a road keeps its front toward the push
		local c = Vector3.zero
		for _, u in g.Units do c += u.Pos end
		c /= math.max(1, #g.Units)
		local advance = flat(center - c)
		advance = advance.Magnitude > 2 and advance.Unit or (g.LastAdvance or Vector3.zero)
		g.LastAdvance = advance
		local threat = Vector3.zero
		for _, n in ZoneMap.Neighbors[g.Zone] do
			if ZoneMap.Owner(n) ~= "Allied" then
				local d = flat(ZoneMap.FlagPos(n) - center)
				if d.Magnitude > 1 then threat += d.Unit * (40 / math.max(d.Magnitude, 20)) end
			end
		end
		local dir = threat + advance * 0.8
		if dir.Magnitude < 0.05 then dir = advance.Magnitude > 0 and advance or Vector3.new(0, 0, -1) end
		return dir
	elseif g.Kind == "Rally" then
		return Vector3.new(0, 0, -1)
	elseif g.Kind == "Camp" then
		return Vector3.new(0, 0, -1)
	end
	return Vector3.new(0, 0, -1)
end
local function groupCenter(sq, g): Vector3?
	if g.Kind == "Zone" then return ZoneMap.FlagPos(g.Zone)
	elseif g.Kind == "Rally" then return RALLY.Position - Vector3.new(0, RALLY.Size.Y / 2, 0)
	elseif g.Kind == "Camp" then return ASSEMBLY.Position - Vector3.new(0, ASSEMBLY.Size.Y / 2, 0)
	end
	return nil
end

-- assign units to slots (closest pairs first) and send them
local function sendGroup(g, slots: { Vector3 }, facing: Vector3, yaws: { number }?)
	local yaw = yawOf(facing)
	local pairs_ = {}
	for ui, u in g.Units do for si, s in slots do table.insert(pairs_, { ui, si, flat(u.Pos - s).Magnitude }) end end
	table.sort(pairs_, function(a, b) return a[3] < b[3] end)
	local uDone, sDone = {}, {}
	for _, p in pairs_ do
		if not uDone[p[1]] and not sDone[p[2]] then
			uDone[p[1]] = true; sDone[p[2]] = true
			local unit = g.Units[p[1]]
			setFinal(unit, slots[p[2]], yaws and yaws[p[2]] or yaw)
			unit.MoveTurret = 0
			if g.Kind == "Follow" then
				unit.WatchBearing = nil
			else
				local o = FORMATIONS[math.clamp(#slots, 1, 6)][p[2]] or { 0, 0 }
				unit.WatchBearing, unit.WatchHalf = TC.Sector(#slots, o, yaw)
			end
		end
	end
end
-- ---- first come, first served: a zone group's slots are claimed by whichever tank gets there first ----
local function wrapA(a: number) return (a + math.pi) % (2 * math.pi) - math.pi end
local function slotYaws(n: number, yaw: number)
	local t = {}
	for k, o in FORMATIONS[math.clamp(n, 1, 6)] do t[k] = yaw - math.clamp(o[1] * math.rad(22), -math.rad(45), math.rad(45)) end
	return t
end
local function claimSlot(g, u, si)
	g.Claim[u] = si
	local o = FORMATIONS[math.clamp(#g.Slots, 1, 6)][si] or { 0, 0 }
	u.WatchBearing, u.WatchHalf = TC.Sector(#g.Slots, o, g.Yaw)
	-- on the way in, the gun is laid toward the slot's sector (relative to the hull) and left there
	u.MoveTurret = math.clamp(wrapA(u.WatchBearing - g.Yaws[si]), -math.rad(50), math.rad(50))
	setFinal(u, g.Slots[si], g.Yaws[si])
end
local function claimSlots(g)
	if g.Kind ~= "Zone" or not g.Slots then return end
	local taken = {}
	for u, si in g.Claim do
		if u.Group ~= g or u.Destroyed then g.Claim[u] = nil else taken[si] = true end
	end
	local waiting = {}
	for _, u in g.Units do if not g.Claim[u] then table.insert(waiting, u) end end
	table.sort(waiting, function(a, b) return flat(a.Pos - g.Center).Magnitude < flat(b.Pos - g.Center).Magnitude end)
	for _, u in waiting do
		if flat(u.Pos - g.Center).Magnitude < CLAIM_R then
			-- the first tank in takes the front-most free slot (the side nearer to it on a tie), so later
			-- arrivals stop short behind it instead of threading through tanks already parked
			local shape = FORMATIONS[math.clamp(#g.Slots, 1, 6)]
			local best, bd
			for si, p in g.Slots do
				if not taken[si] then
					local d = -(shape[si] and shape[si][2] or 0) * 100 + flat(u.Pos - p).Magnitude
					if not bd or d < bd then best, bd = si, d end
				end
			end
			if best then taken[best] = true; claimSlot(g, u, best) end
		end
	end
end
local function reform(sq, g, refaceOnly: boolean?)
	if #g.Units == 0 then return end
	local center = groupCenter(sq, g)
	if not center then return end
	local center3 = groundAt(center.X, center.Z, center.Y + 1) or center
	local facing = groupFacing(sq, g, center3)
	if g.Kind == "Zone" then
		local yaw = yawOf(facing)
		if refaceOnly and g.Slots and #g.Slots == #g.Units then
			-- the front moved: everyone keeps their spot; hulls only turn if the threat swung a lot
			if g.Yaw and math.abs(wrapA(yaw - g.Yaw)) < math.rad(35) then return end
			g.Yaw = yaw; g.Yaws = slotYaws(#g.Slots, yaw)
			for u, si in g.Claim do
				local o = FORMATIONS[math.clamp(#g.Slots, 1, 6)][si] or { 0, 0 }
				u.WatchBearing, u.WatchHalf = TC.Sector(#g.Slots, o, yaw)
				u.FinalYaw = g.Yaws[si]
			end
			return
		end
		g.Center, g.Yaw, g.Claim = center3, yaw, {}
		g.Slots, g.Yaws = formationSlots(center3, facing, #g.Units, g.Zone)
		for _, u in g.Units do
			setState(u, "Moving")
			u.WatchBearing = nil; u.MoveTurret = 0
			if flat(u.Pos - center3).Magnitude >= CLAIM_R then setFinal(u, center3, yaw) end
		end
		claimSlots(g)
		return
	end
	local slots, yaws = formationSlots(center3, facing, #g.Units, nil)
	sendGroup(g, slots, facing, yaws)
	for _, u in g.Units do
		if g.Kind == "Zone" then setState(u, "Moving")
		elseif g.Kind == "Rally" then setState(u, "ToRally")
		elseif g.Kind == "Camp" then setState(u, "Returning") end
	end
end
local function removeFromGroup(sq, u)
	local g = u.Group
	if not g then return end
	local i = table.find(g.Units, u)
	if i then table.remove(g.Units, i) end
	u.Group = nil
	if #g.Units == 0 then
		local gi = table.find(sq.Groups, g); if gi then table.remove(sq.Groups, gi) end
	elseif g.Kind ~= "Follow" then
		reform(sq, g)
	else
		sq.FollowDirty = true
	end
end
local function getGroup(sq, kind: string, zone: number?)
	for _, g in sq.Groups do if g.Kind == kind and g.Zone == zone then return g end end
	local g = { Kind = kind, Zone = zone, Units = {} }
	table.insert(sq.Groups, g)
	return g
end
local function moveUnits(sq, units, kind: string, zone: number?)
	local g = getGroup(sq, kind, zone)
	for _, u in units do
		if u.Group ~= g then removeFromGroup(sq, u); table.insert(g.Units, u); u.Group = g end
	end
	if kind == "Follow" then
		for _, u in g.Units do setState(u, "Following") end
		sq.FollowDirty = true
	else
		reform(sq, g)
	end
end

local onDestroyed
-- Camouflage upgrade: cut foliage strapped to the hull and turret, 2 clumps per level, coloured for the front
local CAMO_THEME = {
	Tunisia = { Color3.fromRGB(122, 118, 70), Color3.fromRGB(150, 138, 88), Color3.fromRGB(96, 98, 58) },
	Moscow = { Color3.fromRGB(52, 70, 46), Color3.fromRGB(220, 224, 228), Color3.fromRGB(64, 80, 54) },
	Bulge = { Color3.fromRGB(46, 64, 42), Color3.fromRGB(214, 220, 226), Color3.fromRGB(58, 74, 50) },
	Bastogne = { Color3.fromRGB(46, 64, 42), Color3.fromRGB(214, 220, 226), Color3.fromRGB(58, 74, 50) },
	Leningrad = { Color3.fromRGB(58, 78, 48), Color3.fromRGB(190, 196, 200), Color3.fromRGB(70, 88, 56) },
	Pacific = { Color3.fromRGB(56, 112, 44), Color3.fromRGB(74, 132, 52), Color3.fromRGB(40, 90, 36) },
}
local DEFAULT_CAMO = { Color3.fromRGB(62, 92, 46), Color3.fromRGB(84, 108, 54), Color3.fromRGB(48, 74, 38) }
-- (side, along, up) as fractions of the hull half-size; turret spots go on the turret and turn with it
local CAMO_SPOTS = {
	{ -0.85, -0.75, 1 }, { 0.85, -0.75, 1 },      -- front corners (level 1)
	{ -0.9, 0.55, 1 }, { 0.9, 0.55, 1 },          -- rear deck sides (level 2)
	{ 0, 0.85, 1, "T" }, { -0.6, -0.2, 1, "T" },  -- turret roof and side (level 3)
}
local function camoBushes(u, level)
	local m = u.Model
	local old = m:FindFirstChild("CamoBushes"); if old then old:Destroy() end
	if not level or level <= 0 then return end
	local root = m:FindFirstChild("Root"); if not root then return end
	local turret = m:FindFirstChild("Turret")
	local tb = turret and turret:FindFirstChild("TurretBase")
	-- hull footprint from the hull parts only (no turret, antenna or crew)
	local hullParts, turretParts = {}, {}
	local hx, hz = 0, 0
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") and q ~= root and q.Transparency < 1 then
			if turret and q:IsDescendantOf(turret) then table.insert(turretParts, q)
			elseif not q:FindFirstAncestorWhichIsA("Model").Name:find("^Crew") then
				local l = root.CFrame:PointToObjectSpace(q.Position)
				if q.Size.Magnitude > 0.8 then hx = math.max(hx, math.abs(l.X)); hz = math.max(hz, math.abs(l.Z)) end
				table.insert(hullParts, q)
			end
		end
	end
	hx = math.max(1, hx * 0.8); hz = math.max(1.5, hz * 0.8)
	local pal = CAMO_THEME[ZoneMap.Area] or DEFAULT_CAMO
	local folder = Instance.new("Model"); folder.Name = "CamoBushes"
	local rng = Random.new(u.Index or 1)
	local s = math.clamp(hx / 1.5, 0.55, 1.15)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	for k = 1, math.min(#CAMO_SPOTS, level * 2) do
		local sp = CAMO_SPOTS[k]
		local onTurret = sp[4] == "T" and tb and #turretParts > 0
		local anchorPart = onTurret and tb or root
		rp.FilterDescendantsInstances = onTurret and turretParts or hullParts
		local from
		if onTurret then
			local tr = root.CFrame:PointToObjectSpace(tb.Position)
			from = root.CFrame * CFrame.new(tr.X + sp[1] * 0.9, 12, tr.Z + sp[2] * 0.9)
		else
			from = root.CFrame * CFrame.new(sp[1] * hx, 12, sp[2] * hz)
		end
		local hit = workspace:Raycast(from.Position, -root.CFrame.UpVector * 20, rp)
		if hit then
			local base = CFrame.new(hit.Position) * root.CFrame.Rotation
			for b = 1, 4 do
				local p = Instance.new("Part")
				p.Name = "Leaves"; p.Shape = Enum.PartType.Ball
				local d = s * (0.8 + rng:NextNumber() * 0.5)
				p.Size = Vector3.new(d, d * 0.7, d)
				p.Material = Enum.Material.LeafyGrass
				p.Color = pal[rng:NextInteger(1, #pal)]:Lerp(Color3.new(0, 0, 0), 0.15)
				p.CFrame = base * CFrame.new((rng:NextNumber() - 0.5) * s, d * 0.2, (rng:NextNumber() - 0.5) * s * 1.3)
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
				local w = Instance.new("WeldConstraint"); w.Part0 = anchorPart; w.Part1 = p; w.Parent = p
				p.Parent = folder
			end
			for b = 1, 3 do
				local p = Instance.new("Part")
				p.Name = "Branch"; p.Size = Vector3.new(0.06, 0.06, s * 1.4)
				p.Material = Enum.Material.Wood; p.Color = Color3.fromRGB(70, 56, 40)
				p.CFrame = base * CFrame.Angles(rng:NextNumber(0.4, 1.0), rng:NextNumber(-3, 3), 0) * CFrame.new(0, 0, -s * 0.5)
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
				local w = Instance.new("WeldConstraint"); w.Part0 = anchorPart; w.Part1 = p; w.Parent = p
				p.Parent = folder
			end
		end
	end
	folder.Parent = m
end
-- upgrades bought in the factory turn into unit fields (Upgrades.Apply); re-run whenever levels change
function applyUpgrades(u)
	local frac = (u.Health or u.MaxHealth or 1) / math.max(1, u.MaxHealth or 1)
	u.MaxHealth, u.MaxSpeed, u.Power = u.BaseMaxHealth, u.BaseMaxSpeed, u.BasePower
	u.CamoMul, u.PenBonus, u.SideBonus, u.Recon, u.MechanicLv = nil, nil, nil, nil, nil
	local lv = Profiles.Levels(u.Squad.Player)
	Upg.Apply(u, lv, u.Spec and u.Spec.Type)
	if (u.Spec and u.Spec.Type) == "Light" then camoBushes(u, (lv or {}).Camo or 0) end
	u.Health = math.max(1, u.MaxHealth * frac)
	u.Model:SetAttribute("MaxHealth", u.MaxHealth); u.Model:SetAttribute("Health", math.floor(u.Health + 0.5))
end
-- gun knocked out: back out of the line, turn round and drive to base camp; repaired there, the tank
-- heads back to the objective it was holding
function onBarrel(u)
	local g = u.Group
	u.ReturnTo = (g and g.Kind == "Zone") and g.Zone or u.ReturnTo
	Battle.Text(u.Pos + Vector3.new(0, 5.5, 0), (u.Short or "Tank") .. " #" .. u.Index .. ": gun out of action — returning to base", Color3.fromRGB(255, 200, 120))
	u.ReverseUntil = os.clock() + 1.6
	task.delay(1.6, function()
		if u.Destroyed or not (u.Mods and u.Mods.Barrel) then return end
		u.SlowAdvance = false; u.Model:SetAttribute("Slow", false)
		moveUnits(u.Squad, { u }, "Camp")
	end)
end
function onRepaired(u, k)
	Battle.Text(u.Pos + Vector3.new(0, 5, 0), (u.Short or "Tank") .. " #" .. u.Index .. ": " .. k:lower() .. " repaired", Color3.fromRGB(150, 235, 130))
	if k == "Barrel" and u.ReturnTo then
		local z = u.ReturnTo; u.ReturnTo = nil
		if ZoneMap.Data.Zones[z] and ZoneMap.CanOrder(z, "Allied") then moveUnits(u.Squad, { u }, "Zone", z) end
	end
end
function newUnit(sq, i: number, p: Vector3, yaw: number)
	local m, root, ap, ao, secs = makeUnit(sq.Player, i, CFrame.new(p) * CFrame.Angles(0, yaw, 0))
	m.Parent = sq.Folder
	root:SetNetworkOwner(nil)
	local u = { Short = m:GetAttribute("Short") or FACTION.Short, MaxSpeed = m:GetAttribute("SpeedStat") or MAX_SPEED, Index = i, Model = m, Root = root, AP = ap, AO = ao, Pos = p, Yaw = yaw, Speed = 0, Pitch = 0,
		Final = nil, FinalYaw = yaw, Path = nil, Arrived = true, State = "Following", Squad = sq, Side = "Allied", Secondaries = secs }
	TC.Init(u)
	u.OnDestroyed = onDestroyed
	u.OnBarrel = onBarrel
	u.OnRepaired = onRepaired
	u.BaseMaxHealth, u.BaseMaxSpeed, u.BasePower = u.MaxHealth, u.MaxSpeed, u.Power
	applyUpgrades(u)
	return u
end
-- a knocked-out tank burns as a wreck, then a replacement arrives at camp
function onDestroyed(u)
	if u.Destroyed then return end
	u.Destroyed = true
	local sq = u.Squad
	removeFromGroup(sq, u)
	setState(u, "Destroyed")
	u.Path, u.Final, u.Speed = nil, nil, 0
	TC.Remove(u)
	Battle.Fx("Explosion", u.Pos + Vector3.new(0, 2, 0), Vector3.yAxis, 3.5)
	Battle.Text(u.Pos + Vector3.new(0, 4, 0), (u.Short or "Tank") .. " #" .. u.Index .. " knocked out!", Color3.fromRGB(255, 80, 60))
	for _, p in u.Model:GetDescendants() do
		if p:IsA("BasePart") then p.Color = p.Color:Lerp(Color3.fromRGB(20, 18, 16), 0.75) end
		if p:IsA("SurfaceAppearance") then p:Destroy() end
	end
	local fire = Instance.new("Fire"); fire.Size = 4; fire.Heat = 8; fire.Parent = u.Model.Turret.TurretBase
	local smoke = Instance.new("Smoke"); smoke.Color = Color3.fromRGB(30, 30, 30); smoke.Size = 3; smoke.RiseVelocity = 6; smoke.Opacity = 0.4; smoke.Parent = u.Root
	u.Model:SetAttribute("TY", math.random(-120, 120)); u.Model:SetAttribute("GP", -4)
	u.Model:SetAttribute("Destroyed", true)
	task.delay(40, function()
		if not sq.Player.Parent or squads[sq.Player] ~= sq then return end
		if sq.Units[u.Index] ~= u then return end
		if not Profiles.TemplateFor(sq.Player, ZoneMap.Def.Player, u.Index) then sq.Units[u.Index] = nil; u.Model:Destroy() return end
		local wreck = u.Model
		local spot = ASSEMBLY.Position - Vector3.new(0, ASSEMBLY.Size.Y / 2, 0) + Vector3.new((u.Index - 3.5) * 5, 0, 8)
		local g = groundAt(spot.X, spot.Z, spot.Y + 1) or spot
		local nu = newUnit(sq, u.Index, g, 0)
		nu.State = "InCamp"; nu.Model:SetAttribute("State", "InCamp")
		sq.Units[u.Index] = nu
		wreck:Destroy()
	end)
end

local createSquad
function createSquad(player: Player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local base = hrp and hrp.Position or ASSEMBLY.Position
	local folder = Instance.new("Folder"); folder.Name = player.Name; folder.Parent = squadsFolder
	local sq = { Player = player, Folder = folder, Units = {}, Groups = {}, FollowDirty = true }
	local look = hrp and flat(hrp.CFrame.LookVector) or Vector3.new(0, 0, -1)
	if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
	local behind = base - look * 15
	-- one tank per filled slot (an empty slot fields nothing)
	local filled = {}
	for i = 1, UNIT_COUNT do if Profiles.TemplateFor(player, ZoneMap.Def.Player, i) then table.insert(filled, i) end end
	local start = formationSlots(groundAt(behind.X, behind.Z, base.Y - 2) or ASSEMBLY.Position, look, math.max(1, #filled))
	for k, i in filled do
		sq.Units[i] = newUnit(sq, i, start[k], yawOf(look))
	end
	moveUnits(sq, sq.Units, "Follow")
	squads[player] = sq
	return sq
end

-- ---------------- driving ----------------
local function wrap(a: number) return (a + math.pi) % (2 * math.pi) - math.pi end
local allUnits = {}
local function drive(u, dt: number)
	if u.Destroyed then return end
	local look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local immobile = (u.ImmobileUntil and os.clock() < u.ImmobileUntil) or Battle.Modules.Immobile(u)
	if u.ImmobileUntil and os.clock() >= u.ImmobileUntil then u.ImmobileUntil = nil; u.Model:SetAttribute("Immobile", false) end
	local path = u.Path
	local target = path and path[1]
	local vt = 0
	local now = os.clock()
	if u.ReverseUntil and now < u.ReverseUntil then
		vt = -3.5
	elseif target and not u.Arrived then
		-- drop reached waypoints
		while path and #path > 1 and flat(path[1] - u.Pos).Magnitude < 3 do table.remove(path, 1) end
		target = path[1]
		local to = flat(target - u.Pos)
		local remain = to.Magnitude
		for k = 1, #path - 1 do remain += flat(path[k + 1] - path[k]).Magnitude end
		if remain < 1.0 and u.Speed < 1.5 then
			u.Arrived = true; u.Path = nil
		else
			local desired = yawOf(to)
			-- feel for walls beside the front half of the hull and steer away from them
			if remain > 5 then
				local right = look:Cross(Vector3.yAxis)
				local push = 0
				for _, side in { -1, 1 } do
					local r = workspace:Raycast(u.Pos + Vector3.new(0, 1.4, 0) + look * 2.5, right * side * 3.4, rayParams)
					if r and math.abs(r.Normal.Y) < 0.5 then push += side * (1 - r.Distance / 3.4) end
				end
				desired += push * math.rad(40)
			end
			local err = wrap(desired - u.Yaw)
			Steer.Track(u, dt, err)
			local steer = Steer.Approach(u, wrap(yawOf(to) - u.Yaw), to.Magnitude, #path == 1, remain)
			u.Yaw += Steer.Turn(err, u.Speed, TURN_RATE, dt)
			-- stuck: wants to drive, roughly facing the way, but not getting anywhere
			if u.StuckAt and flat(u.Pos - u.StuckAt).Magnitude > 10 then u.StuckCount = 0; u.StuckAt = nil end
			if math.abs(err) < math.rad(35) and u.Speed < 0.6 and not u.SteerRev and not u.Yielding and not u.LaneBlocker and not (u.GhostUntil and now < u.GhostUntil) then
				u.StuckT = (u.StuckT or 0) + dt
				if u.StuckT > 1.0 and remain < 4 then
					-- pinned a stud or two short of the slot by a prop: that's close enough
					u.StuckT = 0; u.Arrived = true; u.Path = nil
				elseif u.StuckT > 1.0 then
					u.StuckT = 0; u.ReverseUntil = now + 0.9; u.ForcePFS = true; u.Path = nil
					u.StuckCount = (u.StuckCount or 0) + 1
					u.StuckAt = u.StuckAt or u.Pos
					-- still wedged after two tries: drive through whatever is pinning it (tanks have no collision anyway)
					if u.StuckCount >= 2 then u.GhostUntil = now + 2.5; u.StuckCount = 0; u.ReverseUntil = nil end
					plan(u)
				end
			else
				u.StuckT = 0
			end
			local factor = math.clamp(1 - math.abs(err) / math.rad(75), 0.1, 1)
			local top = ((u.SlowAdvance and u.State ~= "Returning") and math.min(SLOW_SPEED, u.MaxSpeed or MAX_SPEED) or (u.MaxSpeed or MAX_SPEED)) * Battle.Modules.SpeedMul(u)
			vt = math.min(top * factor, math.sqrt(2 * BRAKE * math.max(remain - 0.4, 0)))
			-- no pivoting: keep rolling through a sharp turn, or back round if the point is inside the turning circle
			if steer == "rev" then vt = -Steer.CREEP * 1.2
			elseif steer == "arrive" then vt = 0; u.Arrived = true; u.Path = nil
			elseif math.abs(err) > math.rad(8) then vt = math.max(vt, math.min(Steer.CREEP, top)) end
			-- road courtesy: brake for any tank in the lane ahead, match a leader's speed, and give way
			-- (while swinging through a sharp turn, the lane that matters is the one we're turning into)
			local lk = math.abs(err) > math.rad(35) and Vector3.new(-math.sin(desired), 0, -math.cos(desired)) or look
			local right = lk:Cross(Vector3.yAxis)
			if not u.Yielding then u.YieldSince = nil end
			u.Yielding = nil; u.LaneBlocker = nil
			local squeezing = u.SqueezeUntil and now < u.SqueezeUntil
			for _, o in allUnits do
				if o ~= u and o.Pos and not squeezing then
					local d = flat(o.Pos - u.Pos)
					local fwd, lat = d:Dot(lk), math.abs(d:Dot(right))
					local olook = Vector3.new(-math.sin(o.Yaw), 0, -math.cos(o.Yaw))
					local lane = 4.6 + math.abs(olook:Dot(right)) * 1.4   -- a crossing hull is wider across our lane
					-- a parked tank well beyond where we stop doesn't matter
					local beyond = o.Speed < 0.3 and remain < fwd - 6.5
					if fwd > 0 and fwd < 18 and lat < lane and not beyond then
						local gap = fwd - 7.4                              -- nose-to-tail distance
						local same = o.Speed > 0.3 and olook:Dot(lk) > 0.5
						local allow = math.sqrt(2 * BRAKE * 0.6 * math.max(gap - 1.2, 0)) + (same and o.Speed * 0.9 or 0)
						vt = math.min(vt, allow)
						-- a parked (or waiting) tank sits in our lane short of where we're going: plan to go round it
						if o.Speed < 0.3 and allow < 1 and remain > fwd + 3 then u.LaneBlocker = o end
					end
					-- give way: two moving tanks about to meet - the higher number waits for the lower
					if o.Speed > 0.8 and not o.Destroyed and o.Index < u.Index and fwd > -3 and d.Magnitude < 16 and now > (u.NoYieldUntil or 0) then
						local best = math.huge
						for t = 0, 2, 0.25 do
							local p1 = u.Pos + look * math.max(u.Speed, 2) * t
							local p2 = o.Pos + olook * o.Speed * t
							best = math.min(best, flat(p1 - p2).Magnitude)
						end
						if best < 6.2 then
							vt = math.min(vt, 0); u.Yielding = o
							-- don't wait forever on a tank that's dithering: after 4 s, carry on
							u.YieldSince = u.YieldSince or now
							if now - u.YieldSince > 4 then u.NoYieldUntil = now + 3; u.YieldSince = nil end
						end
					end
				end
			end
		end
	else
		-- parked: no turning on the spot. A casemate gun that needs the hull swung round shunts back and forth to turn it.
		local want = u.WantHullYaw or (u.AngleHull and u.ThreatYaw)
		local sv = want and not immobile and not u.ReverseUntil and Steer.Shuffle(u, want, now)
		if sv then vt = sv; u.Yaw += Steer.Turn(wrap(want - u.Yaw), u.Speed, TURN_RATE * 0.7, dt) else u.Shuffling = nil end
	end
	local forced = Steer.Forced(u)
	if forced and u.Path and not u.Arrived then vt = forced * Steer.CREEP * 1.2 end
	u.SteerLastVt = vt
	if immobile then vt = 0 end
	if u.Speed < vt then u.Speed = math.min(vt, u.Speed + ACCEL * dt) else u.Speed = math.max(vt, u.Speed - BRAKE * dt) end
	look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local ghost = u.GhostUntil and os.clock() < u.GhostUntil
	-- walls / solid props in the direction of travel stop the tank
	if math.abs(u.Speed) > 0.05 and not ghost then
		local dir = u.Speed >= 0 and look or -look
		local yawCF = CFrame.new(u.Pos + Vector3.new(0, 1.7, 0)) * CFrame.Angles(0, u.Yaw, 0)
		local r = workspace:Blockcast(yawCF, Vector3.new(3.6, 2, 0.4), dir * (4.6 + math.abs(u.Speed) * dt), rayParams)
		if r and math.abs(r.Normal.Y) < 0.5 then u.Speed = 0 end
	end
	local np = u.Pos + look * u.Speed * dt
	-- other tanks and wrecks are solid: refuse moves that push into them, ease apart if already overlapping
	local squeeze = u.SqueezeUntil and os.clock() < u.SqueezeUntil
	local blocked = nil
	for _, o in allUnits do
		if o ~= u and o.Pos then
			if footprintsOverlap(np, u.Yaw, o.Pos, o.Yaw) then
				-- moving deeper into it? stop
				local before = flat(u.Pos - o.Pos).Magnitude
				local after = flat(np - o.Pos).Magnitude
				if after <= before + 0.001 and not squeeze then np = u.Pos; u.Speed = 0; blocked = o end
			end
		end
	end
	for _, o in allUnits do
		if not squeeze and o ~= u and o.Pos and footprintsOverlap(np, u.Yaw, o.Pos, o.Yaw, -0.2) then
			local away = flat(np - o.Pos)
			if away.Magnitude < 0.01 then away = Vector3.new(1, 0, 0) end
			np += away.Unit * 2.5 * dt
		end
	end
	-- stuck behind another tank: steer round it
	if u.LaneBlocker then u.LaneSince = u.LaneSince or os.clock() else u.LaneSince = nil end
	if u.LaneSince and os.clock() - u.LaneSince > 9 and not u.Arrived then
		u.SqueezeUntil = os.clock() + 2.5; u.LaneSince = nil
	end
	blocked = blocked or u.LaneBlocker
	if blocked and u.Path and not u.Arrived then
		u.StuckT = 0
		u.BlockAcc = (u.BlockAcc or 0) + dt
		if u.Path[1] ~= u.Detour and u.Detour then u.Detour = nil end
		if u.BlockAcc > 0.7 and not u.Detour then
			u.BlockAcc = 0
			local right = look:Cross(Vector3.yAxis)
			local side = (blocked.Pos - u.Pos):Dot(right) > 0 and -1 or 1
			local done = false
			for _, off in { { 6.5, 3 }, { 5, 1.5 }, { 8.5, 5 }, { 5.5, -2 }, { 7, -4 }, { 9, 0 }, { 4.5, -5 } } do
				for _, sgn in { side, -side } do
					local d = u.Pos + right * sgn * off[1] + look * off[2]
					local g2 = groundAt(d.X, d.Z, u.Pos.Y)
					local clear = g2 and isOpen(g2, u.Yaw) and segmentClear(u.Pos, g2)
					if clear then
						for _, o in allUnits do if o ~= u and o.Pos and footprintsOverlap(g2, u.Yaw, o.Pos, o.Yaw, 0.3) then clear = false break end end
					end
					if clear then table.insert(u.Path, 1, g2); u.Detour = g2; done = true; break end
				end
				if done then break end
			end
			-- two tanks nose to nose waiting on each other: the higher number backs off
			if not done and u.LaneBlocker and u.LaneBlocker.LaneBlocker == u and u.Index > u.LaneBlocker.Index and os.clock() > (u.NextBackOff or 0) then
				u.ReverseUntil = os.clock() + 1.6; u.NextBackOff = os.clock() + 5
			end
		end
	elseif not blocked then
		u.BlockAcc = 0
	end
	-- follow the ground; refuse to climb walls, drive off ledges, enter buildings or go onto the ice.
	-- (a tank already somewhere it shouldn't be may always move - that's how it gets out)
	local g = groundBelow(np.X, np.Z, u.Pos.Y)
	local wasBad = noGo(u.Pos)
	local legal = g ~= nil and (wasBad or (g.Y - u.Pos.Y > -MAX_DROP and not noGo(g)))
	if legal and ghost and g.Y - u.Pos.Y >= 2.2 then
		u.Pos = Vector3.new(np.X, u.Pos.Y, np.Z)
	elseif legal and g.Y - u.Pos.Y < 2.2 then
		u.Pos = Vector3.new(np.X, u.Pos.Y + (g.Y - u.Pos.Y) * math.min(1, dt * 12), np.Z)
	else
		u.Speed = 0
		if not legal and u.Path and not u.Arrived and os.clock() > (u.NextEdgeReplan or 0) then
			-- the route led over an edge: replan with the path-finder, which knows the no-go areas
			u.NextEdgeReplan = os.clock() + 2; u.ForcePFS = true; u.Path = nil; plan(u)
		end
	end
	-- casemate gun (M3 GMC): parked, the whole vehicle swings round to bring the gun onto the target
	-- hull pitch from front/back ground samples
	local f = groundBelow(u.Pos.X + look.X * 3.6, u.Pos.Z + look.Z * 3.6, u.Pos.Y)
	local b = groundBelow(u.Pos.X - look.X * 3.6, u.Pos.Z - look.Z * 3.6, u.Pos.Y)
	local pitch = (f and b) and math.clamp(math.atan2(f.Y - b.Y, 7.2), -0.35, 0.35) or 0
	u.Pitch += (pitch - u.Pitch) * math.min(1, dt * 8)
	-- gun recoil: the hull rocks away from the line of fire and settles (damped)
	local kp, kr, shove = 0, 0, Vector3.zero
	if u.KickT0 then
		local t = os.clock() - u.KickT0
		if t < 1.2 then
			local env = math.exp(-5 * t) * math.cos(14 * t)
			kp, kr = u.KickP * env, u.KickR * env
			shove = u.KickShove * math.exp(-6 * t)
		else u.KickT0 = nil end
	end
	-- suspension: the hull squats when pulling away, dives when braking, and bobs over the cobbles
	local acc = math.clamp((u.Speed - (u.PrevSpeed or 0)) / math.max(dt, 1e-3), -20, 20); u.PrevSpeed = u.Speed
	u.SusV = (u.SusV or 0) + (-60 * (u.SusX or 0) - 8 * (u.SusV or 0) + acc * 0.35) * dt
	u.SusX = math.clamp((u.SusX or 0) + u.SusV * dt, -0.07, 0.07)
	local sp = math.min(1, math.abs(u.Speed) / 6)
	local tt = os.clock() + u.Index * 1.7
	local bobP = sp * (math.sin(tt * 9.3) * 0.006 + math.sin(tt * 4.1) * 0.004)
	local bobR = sp * math.sin(tt * 6.7) * 0.005
	local bobY = sp * math.abs(math.sin(tt * 7.9)) * 0.06
	shove += Vector3.new(0, bobY, 0)
	local rot = CFrame.Angles(0, u.Yaw, 0) * CFrame.Angles(u.Pitch + kp + u.SusX + bobP, 0, kr + bobR)
	-- watch sector for the client's FOV display
	local secC = (u.Arrived and u.WatchBearing) and math.floor(math.deg(u.WatchBearing) + 0.5) or math.floor(math.deg(u.Yaw) + 0.5)
	local secW = (u.Arrived and u.WatchBearing) and math.floor(math.deg(u.WatchHalf or 1) + 0.5) or 30
	if secC ~= u.LastSecC or secW ~= u.LastSecW then u.LastSecC, u.LastSecW = secC, secW; u.Model:SetAttribute("SecC", secC); u.Model:SetAttribute("SecW", secW) end
	if DEBUG or workspace:GetAttribute("SquadDebug") then u.Model:SetAttribute("Dbg", string.format("vt=%.1f spd=%.1f path=%s plan=%s arr=%s stuck=%.1f ghost=%s final=%s yield=%s lane=%s claim=%s wp=%s", vt, u.Speed, u.Path and #u.Path or -1, tostring(u.Planning), tostring(u.Arrived), u.StuckT or 0, tostring(u.GhostUntil and os.clock() < u.GhostUntil), u.Final and string.format("%.0f,%.0f", u.Final.X, u.Final.Z) or "nil", u.Yielding and u.Yielding.Index or "-", u.LaneBlocker and u.LaneBlocker.Index or "-", (u.Group and u.Group.Claim and u.Group.Claim[u]) or "-", (u.Path and u.Path[1]) and string.format("%.0f,%.0f", u.Path[1].X, u.Path[1].Z) or "-")) end
	local sq10 = math.floor(u.Speed * 2 + 0.5) / 2
	if sq10 ~= u.LastSpdAttr then u.LastSpdAttr = sq10; u.Model:SetAttribute("Speed", sq10) end
	u.AP.Position = u.Pos + shove
	u.AO.CFrame = rot
end

-- ---------------- per-squad logic ----------------
local function updateSquad(sq)
	local char = sq.Player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local pIn = hrp and inCamp(hrp.Position)
	local follow = getGroup(sq, "Follow")
	if hrp and pIn then
		-- tanks waiting at the rally point or parked in camp rejoin you
		local rejoin = {}
		for _, u in sq.Units do
			if u.State == "AtRally" or u.State == "ToRally" or u.State == "InCamp" then table.insert(rejoin, u) end
		end
		if #rejoin > 0 then moveUnits(sq, rejoin, "Follow") end
		-- formation behind the player
		if #follow.Units > 0 then
			local pl = flat(hrp.CFrame.LookVector)
			if pl.Magnitude < 0.1 then pl = Vector3.new(0, 0, -1) end
			local key = hrp.Position
			if sq.FollowDirty or not sq.LastFollow or flat(key - sq.LastFollow).Magnitude > 3 or pl:Dot(sq.LastLook) < 0.9 then
				sq.LastFollow = key; sq.LastLook = pl.Unit; sq.FollowDirty = false
				local center = hrp.Position - pl.Unit * 13
				local g = groundAt(center.X, center.Z, hrp.Position.Y - 2)
				if g and inCamp(g) then
					local slots, yaws = formationSlots(g, pl, #follow.Units)
					for k = #slots, 1, -1 do if not inCamp(slots[k]) then slots[k] = g end end
					sendGroup(follow, slots, pl, yaws)
				end
			end
		end
	elseif hrp and not pIn and #follow.Units > 0 then
		-- you left camp: the tanks stop at the boundary rally point and wait
		local units = table.clone(follow.Units)
		moveUnits(sq, units, "Rally")
	end
	-- a friendly is in the line of fire: sidestep to open a lane past it
	for _, u in sq.Units do
		if not u.Destroyed and u.Arrived and u.FriendBlockSince and os.clock() - u.FriendBlockSince > 1.5 and os.clock() > (u.NextSidestep or 0) and u.FireDir then
			u.NextSidestep = os.clock() + 10
			u.FriendBlockSince = nil
			local right = flat(u.FireDir).Unit:Cross(Vector3.yAxis)
			for _, sgn in { 1, -1 } do
				local want = u.Pos + right * sgn * 6
				local g = groundAt(want.X, want.Z, u.Pos.Y)
				local clear = g and isOpen(g, u.Yaw) and not (u.Group and u.Group.Kind == "Zone" and ZoneMap.ZoneAt(g) ~= u.Group.Zone)
				if clear then
					for _, o in allUnits do if o ~= u and o.Pos and footprintsOverlap(g, u.FinalYaw or u.Yaw, o.Pos, o.Yaw, 0.6) then clear = false break end end
				end
				if clear then
					local keep = u.FinalYaw
					u.Final = nil
					setFinal(u, g, keep)
					Battle.Text(u.Pos + Vector3.new(0, 4, 0), (u.Short or "Tank") .. " #" .. u.Index .. ": shifting for a clear shot", Color3.fromRGB(200, 230, 255))
					break
				end
			end
		end
	end
	-- a holding tank that can't elevate onto men overhead backs off for an angle
	for _, u in sq.Units do
		if not u.Destroyed and u.Arrived and u.State == "Holding" and u.TooHigh and os.clock() - (u.TooHighT or 0) < 1 and os.clock() > (u.NextStandoff or 0) then
			u.NextStandoff = os.clock() + 12
			local away = Vector3.new(u.Pos.X - u.TooHigh.X, 0, u.Pos.Z - u.TooHigh.Z)
			if away.Magnitude > 0.1 then
				local want = u.Pos + away.Unit * 11
				local g = groundAt(want.X, want.Z, u.Pos.Y)
				if g and isOpen(g, u.Yaw) and not (u.Group and u.Group.Kind == "Zone" and ZoneMap.ZoneAt(g) ~= u.Group.Zone) then
					local keepYaw = u.FinalYaw
					u.Final = nil
					setFinal(u, g, keepYaw)
					Battle.Text(u.Pos + Vector3.new(0, 4, 0), "Can't elevate — backing off", Color3.fromRGB(255, 230, 150))
				end
			end
			u.TooHigh = nil
		end
	end
	for _, g in sq.Groups do claimSlots(g) end
	-- a parked mate is sitting in the way of a tank heading further in: swap their slots, so the parked
	-- one rolls forward into the far slot and the waiting one takes the near slot (no head-on standoff)
	for _, u in sq.Units do
		local o = u.LaneBlocker
		local g = u.Group
		if o and u.LaneSince and os.clock() - u.LaneSince > 4 and g and g.Kind == "Zone" and g.Claim and o.Group == g
			and g.Claim[u] and g.Claim[o] and o.Arrived and os.clock() > (u.NextSwap or 0) then
			u.NextSwap = os.clock() + 15; o.NextSwap = os.clock() + 15
			local su, so = g.Claim[u], g.Claim[o]
			claimSlot(g, u, so); claimSlot(g, o, su)
			u.LaneSince = nil
			setState(o, "Moving")
		end
	end
	-- arrival bookkeeping
	for _, u in sq.Units do
		if u.Arrived and not u.Planning then
			if u.State == "ToRally" then setState(u, "AtRally")
			elseif u.State == "Moving" and not (u.Group and u.Group.Kind == "Zone" and u.Group.Claim and not u.Group.Claim[u]) then setState(u, "Holding")
			elseif u.State == "Returning" then setState(u, "InCamp") end
		end
	end
	-- summary for the HUD
	local counts = {}
	for _, u in sq.Units do counts[u.State] = (counts[u.State] or 0) + 1 end
	local summary = {}
	for _, s in { "Following", "ToRally", "AtRally", "Moving", "Holding", "Returning", "InCamp", "Destroyed" } do
		if counts[s] then table.insert(summary, s .. "=" .. counts[s]) end
	end
	sq.Player:SetAttribute("SquadSummary", table.concat(summary, ","))
end

-- when the front line moves (any zone changes hands), holding groups re-face the new threat
local ownerConns = {}
local function hookOwners()
	for _, c in ownerConns do c:Disconnect() end
	table.clear(ownerConns)
	for i = 1, ZoneMap.Count do
		local m = ZoneMap.ZoneModel(i)
		if m then
			table.insert(ownerConns, m:GetAttributeChangedSignal("Owner"):Connect(function()
				task.wait(0.2)
				for _, sq in squads do
					for _, g in table.clone(sq.Groups) do
						if g.Kind == "Zone" and #g.Units > 0 then reform(sq, g, true) end
					end
				end
			end))
		end
	end
end
hookOwners()

-- ---------------- orders ----------------
local function pickUnits(sq, ids)
	local out, seen = {}, {}
	if typeof(ids) ~= "table" then return sq.Units end
	for _, id in ids do
		if typeof(id) == "number" and sq.Units[id] and not sq.Units[id].Destroyed and not seen[id] then seen[id] = true; table.insert(out, sq.Units[id]) end
		if #out >= UNIT_COUNT then break end
	end
	if #out == 0 then
		for _, u in sq.Units do if not u.Destroyed then table.insert(out, u) end end
	end
	return out
end
local function setSlow(units, on: boolean)
	for _, u in units do u.SlowAdvance = on; u.Model:SetAttribute("Slow", on) end
end
Command.OnServerEvent:Connect(function(player: Player, action, a, b, c)
	local sq = squads[player]
	if not sq or typeof(action) ~= "string" then return end
	if action == "Order" then
		local zone = a
		if typeof(zone) ~= "number" then return end
		local units = pickUnits(sq, b)
		if ZoneMap.Data.Zones[zone] and ZoneMap.Data.Zones[zone].home then
			setSlow(units, false)
			moveUnits(sq, units, "Camp")
			return
		end
		if not ZoneMap.CanOrder(zone, "Allied") then return end
		setSlow(units, c == "Slow")
		moveUnits(sq, units, "Zone", zone)
	elseif action == "Slow" then
		-- the ADVANCE / SLOW ADVANCE toggle takes effect at once on tanks already under way
		setSlow(pickUnits(sq, a), b == true)
	elseif action == "Return" then
		local units = pickUnits(sq, a)
		setSlow(units, false)
		moveUnits(sq, units, "Camp")
	end
end)

-- ---------------- the campaign moves to a new area ----------------
ZoneMap.Changed:Connect(function()
	bindArea()
	hookOwners()
	task.wait(0.6)   -- AreaServer has already moved the players to the new camp
	for player, sq in table.clone(squads) do
		for _, u in sq.Units do TC.Remove(u); u.Destroyed = true end
		sq.Folder:Destroy()
		squads[player] = nil
		if player.Parent and player.Character then createSquad(player) end
	end
end)

-- ---------------- garage: slot changes swap the tanks sitting in camp ----------------
Profiles.SlotsChanged:Connect(function(player, faction)
	if faction and faction ~= ZoneMap.Def.Player then return end
	local sq = squads[player]; if not sq then return end
	-- platoon size changed: a new tank rolls out at the assembly point, or surplus tanks leave
	local added = {}
	for i = 1, UNIT_COUNT do
		local want = Profiles.TemplateFor(player, ZoneMap.Def.Player, i)
		local u = sq.Units[i]
		if want and not u then
			-- a newly filled slot: its tank rolls out at the assembly point
			local spot = ASSEMBLY.Position - Vector3.new(0, ASSEMBLY.Size.Y / 2, 0) + Vector3.new((i - 3.5) * 5, 0, 8)
			local g = groundAt(spot.X, spot.Z, spot.Y + 1) or spot
			sq.Units[i] = newUnit(sq, i, g, 0)
			table.insert(added, sq.Units[i])
		elseif not want and u then
			-- slot emptied (tank moved to another slot): this one leaves
			removeFromGroup(sq, u); TC.Remove(u); u.Destroyed = true
			u.Model:Destroy(); sq.Units[i] = nil
		end
	end
	if #added > 0 then moveUnits(sq, added, "Follow") end
	local swapped = {}
	for i, u in sq.Units do
		local want = Profiles.TemplateFor(player, ZoneMap.Def.Player, i)
		if want and not u.Destroyed and want:GetAttribute("TankId") ~= u.Model:GetAttribute("TankId") and inCamp(u.Pos) then
			-- swap in place; tanks out in the field change at their next respawn
			local wasState = u.State
			TC.Remove(u); u.Destroyed = true
			local old = u.Model
			local nu = newUnit(sq, i, u.Pos, u.Yaw)
			nu.State = wasState; nu.Model:SetAttribute("State", wasState)
			sq.Units[i] = nu
			old:Destroy()
			if wasState == "Following" then table.insert(swapped, nu) end
		end
	end
	if #swapped > 0 then moveUnits(sq, swapped, "Follow") end
end)

Profiles.UpgradesChanged:Connect(function(player)
	local sq = squads[player]; if not sq then return end
	for _, u in sq.Units do if not u.Destroyed then applyUpgrades(u) end end
end)

-- ---------------- players ----------------
local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(char)
		for _, p in char:GetDescendants() do if p:IsA("BasePart") then p.CollisionGroup = "Characters" end end
		char.DescendantAdded:Connect(function(p) if p:IsA("BasePart") then p.CollisionGroup = "Characters" end end)
		if not squads[player] then
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.5)
			if not squads[player] and player.Parent then createSquad(player) end
		end
	end)
	if player.Character and not squads[player] then createSquad(player) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
Players.PlayerRemoving:Connect(function(player)
	local sq = squads[player]
	if sq then sq.Folder:Destroy(); squads[player] = nil end
end)

RunService.Heartbeat:Connect(function(dt)
	table.clear(allUnits)
	for _, sq in squads do for _, u in sq.Units do table.insert(allUnits, u) end end
	local now = os.clock()
	for _, u in allUnits do
		local ok, err = pcall(drive, u, math.min(dt, 0.1))
		if not ok then warn("[Squad drive] " .. tostring(err)) end
		if not u.Destroyed then
			-- base camp = safe zone: can't be targeted, can't fire
			local safe = inCamp(u.Pos)
			if safe ~= u.InSafe then u.InSafe = safe; u.Model:SetAttribute("Safe", safe) end
			if u.Mods then
				if safe and u.Mods.Barrel and u.Mods.Barrel.NeedsBase then Battle.Modules.StartBaseRepair(u) end
				-- a light tank with Field Mechanic close by speeds up repairs
				local boost = 1
				for _, o in allUnits do
					if o ~= u and not o.Destroyed and (o.MechanicLv or 0) > 0 and (o.Pos - u.Pos).Magnitude < 15 then boost = math.max(boost, Upg.MechanicBoost(o.MechanicLv)) end
				end
				u.RepairBoost = boost
			end
			-- experience III: hit from the flank while holding -> back off a few metres into cover
			if u.BackOff and u.LastHit and u.LastHit ~= u.SeenHit then
				u.SeenHit = u.LastHit
				local rel = math.abs(wrap(yawOf(-u.LastHitDir) - u.Yaw))
				if rel > math.rad(60) and u.Arrived and not (u.ReverseUntil and now < u.ReverseUntil) then u.ReverseUntil = now + 1.4 end
			end
			-- bearing to the main armoured threat, hull angled 30° off it (the side nearer our heading)
			local t = u.Target
			if u.AngleHull and t and t.Hum == nil and t.Pos and not t.Destroyed then
				local b = yawOf(t.Pos - u.Pos)
				local a1, a2 = b + math.rad(30), b - math.rad(30)
				u.ThreatYaw = math.abs(wrap(a1 - u.Yaw)) < math.abs(wrap(a2 - u.Yaw)) and a1 or a2
			else
				u.ThreatYaw = nil
			end
			if now > (u.NextSense or 0) then
				u.NextSense = now + 0.2
				local ok2, err2 = pcall(TC.Sense, u, now, u.Squad.Units)
				if not ok2 then warn("[Tank sense] " .. tostring(err2)) end
			end
			local ok3, err3 = pcall(TC.Step, u, math.min(dt, 0.1), now)
			if not ok3 then warn("[Tank combat] " .. tostring(err3)) end
			-- field repairs in camp
			if u.Health < u.MaxHealth and inCamp(u.Pos) then
				u.Health = math.min(u.MaxHealth, u.Health + u.MaxHealth * 0.08 * dt)
				local h = math.floor(u.Health)
				if h ~= u.Model:GetAttribute("Health") then u.Model:SetAttribute("Health", h) end
			end
		end
	end
end)
while true do
	for _, sq in squads do
		local ok, err = pcall(updateSquad, sq)
		if not ok then warn("[Squad] " .. tostring(err)) end
	end
	task.wait(0.25)
end
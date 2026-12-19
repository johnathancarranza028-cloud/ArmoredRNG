local Kit = require(script.Parent.Kit)
local TextCase = require(game.ReplicatedStorage.Squads:WaitForChild("TextCase"))   -- UTF-8-aware upper (accented place names)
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
local ZoneMap = require(script.Parent.ZoneMap)
local Battle = require(script.Parent.Battle)
local TC = require(script.Parent.TankCombat)
-- AUTO Tactics (slice 1): short halts to fire (SessionKit.Tactics)
local TacOK, Tactics = pcall(require, script.Parent.Tactics)
local Profiles = require(game.ServerStorage.Profiles)
local TankRig = require(script.Parent.TankRig)
local Upg = require(game.ReplicatedStorage.Squads.Upgrades)
-- our gun positions (AA, MG nests, AT guns): routes, parking spots and AI driving keep out of them (support-drive
-- fix, 6 Dec 2026; owner: the platoon gives them room too). The tank the player drives is never held back.
local KeepOut = require(script.Parent.KeepOut)
-- the free off-map mortar smoke call for AUTO's road crossing (First Fight round 5, owner 6 Dec 2026)
local MortarSmoke = require(script.Parent.MortarSmoke)
-- where AUTO's tanks park during a hold, and where defenders of a point with hold spots fight from (round 5b)
local AutoHold = require(script.Parent.AutoHold)
-- the route check before AUTO leaves a hold (round 5e, owner 6 Dec 2026)
local AutoRoute = require(script.Parent.AutoRoute)
-- the late tanks' own route checks after a hold's go (round 5h)
local AutoLate = require(script.Parent.AutoLate)

local UNIT_COUNT = 6
-- a party shares the platoon out (Kit.TankCap: solo 6, two players 3 each, three 2 each): each member fields
-- the tanks in his first filled slots, up to his share
local function slotTemplate(player, faction, i)
	local cap = Kit.TankCap()
	if cap >= UNIT_COUNT then return Profiles.TemplateFor(player, faction, i) end
	local n = 0
	for k = 1, i do if Profiles.TemplateFor(player, faction, k) then n += 1 end end
	if n > cap then return nil end
	return Profiles.TemplateFor(player, faction, i)
end
local DEBUG = false
local MAX_SPEED = 13        -- studs/s top speed
local ACCEL = 4.5           -- studs/s² — takes ~3 s to reach top speed
local BRAKE = 9             -- studs/s²
local TURN_RATE = math.rad(70)
local Steer = require(game.ServerStorage.Combat.Steer)   -- no neutral steering: hulls turn only while rolling
local TankNav = require(game.ServerStorage.Combat.TankNav)
local PathFollow = require(game.ServerStorage.Combat.PathFollow)   -- (pathfinding Phase 1: smooth driving, lanes)
local RouteLine = require(script.Parent.RouteLine)   -- (each tank's route for the player's route line)
local HullRide = require(game.ServerStorage.Combat.HullRide)   -- the hull on its suspension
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

local rayParams = Kit.RP()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.CollisionGroup = Kit.U
local overlap = Kit.OP()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.CollisionGroup = Kit.U

-- building footprints (grown by half a hull) - tanks never drive into a building, even a ruin
local FOOTPRINTS = {}
-- low cover the tanks don't physically hit but must keep off (sandbag walls, the camp gate's sign and MG):
-- the map's TankNoGo "C_" boxes. No tank is parked inside one (it would ram it for ever trying to get there)
local COVERBOX = {}
-- light field cover the tracks run straight over (sandbags, crates, drums, bales, bushes, fences...): the
-- route and the wall-check look through it, and whatever a hull rolls onto is flattened (Destruction.Crush)
local Destruction = require(script.Parent.Destruction)
local WallCheck = require(script.Parent.WallCheck)
local GroundSys = require(script.Parent.Ground)   -- craters in the ground, road / soft-ground speed (step 3, 11 Dec)
local CraterUse = require(script.Parent.CraterUse)   -- hull-down in bomb craters, bombed roads (G3, G8)
local CRUSH, CRSET, BANKS = {}, {}, {}
local crushOP = OverlapParams.new(); crushOP.FilterType = Enum.RaycastFilterType.Include
local COVER_FOLDER = { Barricades = true, Props = true, Dressing = true, Nature = true }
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
	table.clear(COVERBOX); table.clear(BANKS)
	local ng = L:FindFirstChild("TankNoGo")
	if ng then
		for _, q in ng:GetChildren() do
			-- (banks, ditches, water: no slot within half a hull of one - nearBank)
			if q:IsA("BasePart") and not q.Name:match("^[BC]_") then table.insert(BANKS, { CF = q.CFrame, HX = q.Size.X / 2, HZ = q.Size.Z / 2 }) end
			if q:IsA("BasePart") and q.Name:sub(1, 2) == "C_" then table.insert(COVERBOX, { CF = q.CFrame, HX = q.Size.X / 2, HZ = q.Size.Z / 2, HY = q.Size.Y / 2, Part = q }) end
			-- (a box marked Footprint - the camp's command-post tent, whose canvas the tanks climbed: no tank's middle
			--  ever enters it, like a building's. Tester fix 11 Dec 2026)
			if q:IsA("BasePart") and q:GetAttribute("Footprint") then table.insert(FOOTPRINTS, { CF = CFrame.new(q.Position.X, 0, q.Position.Z) * q.CFrame.Rotation, HX = q.Size.X / 2, HZ = q.Size.Z / 2 }) end
		end
	end
	-- (a solid pole counts as a bank 5 studs round: no slot in the gap it leaves by a bank - a hull parked there shuts
	--  the lane, Psel Ford 13 Dec)
	for _, q in (Kit.Map("Dressing") or L):GetChildren() do if q:IsA("BasePart") and q.CanCollide and q.Name:find("Pole") then table.insert(BANKS, { CF = CFrame.new(q.Position), HX = 5.3, HZ = 5.3, Pole = true }) end end
	if Kit.Map("Buildings") then
		for _, b in Kit.Map("Buildings"):GetChildren() do
			if b:IsA("Model") and not b:GetAttribute("Passable") then
				-- the footprint: the box's corners projected flat, in its own heading (a box tipped on its side - Ruin_59 - made a thin wall across the map)
				local cf, size = b:GetBoundingBox()
				local best, axis = -1, Vector3.xAxis
				for _, v in { cf.RightVector, cf.UpVector, cf.LookVector } do
					local h = Vector3.new(v.X, 0, v.Z)
					if h.Magnitude > best then best, axis = h.Magnitude, h end
				end
				axis = axis.Magnitude > 1e-3 and axis.Unit or Vector3.xAxis
				local F = CFrame.fromMatrix(Vector3.new(cf.X, 0, cf.Z), axis, Vector3.yAxis)
				local hx, hz = 0, 0
				for _, c in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
					local w = cf:PointToWorldSpace(size / 2 * c)
					local l = F:PointToObjectSpace(Vector3.new(w.X, 0, w.Z))
					hx = math.max(hx, math.abs(l.X)); hz = math.max(hz, math.abs(l.Z))
				end
				-- (a building with a stray part flung far off would otherwise cover the whole map and stop every tank)
				if hx < 150 and hz < 150 then table.insert(FOOTPRINTS, { CF = F, HX = hx + 1.0, HZ = hz + 1.0 }) end
			end
		end
	end
	table.clear(CRUSH); table.clear(CRSET)
	for _, f in L:GetChildren() do
		if COVER_FOLDER[(f.Name:match("^(%a+)_%d+$") or f.Name)] then
			for _, m in f:GetChildren() do
				if Destruction.Crushable(m) then table.insert(CRUSH, m); CRSET[m] = true end
			end
		end
	end
	crushOP.FilterDescendantsInstances = CRUSH
	local rx = { squadsFolder, ZONES }
	for _, m in CRUSH do table.insert(rx, m) end
	rayParams.FilterDescendantsInstances = rx
end
bindArea()
-- a hull rolling onto light cover flattens it (every tank on the field, ours and theirs)
local function crushStep()
	if #CRUSH == 0 then return end
	for u in Battle.Tanks do
		if not u.Destroyed and u.Pos and u.Yaw and math.abs(u.Speed or 0) > 0.4 then
			local look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
			-- (the hull's footprint, a little ahead of it the way it's rolling)
			local ahead = (u.Speed or 0) >= 0 and look or -look
			local cf = CFrame.new(u.Pos + Vector3.new(0, 1.4, 0) + ahead * 0.6) * CFrame.Angles(0, u.Yaw, 0)
			local hits = workspace:GetPartBoundsInBox(cf, Vector3.new(4.6, 2.6, 9.8), crushOP)
			local done = {}
			for _, p in hits do
				local m = p
				while m.Parent and m.Parent.Parent ~= L and m.Parent ~= L do m = m.Parent end
				if not done[m] and not m:GetAttribute("Crushed") then
					done[m] = true
					pcall(Destruction.Crush, m, ahead)
					-- (the no-go box the map kept round it goes with it)
					local mcf, msz
					if m:IsA("Model") then mcf, msz = m:GetBoundingBox() else mcf, msz = m.CFrame, m.Size end
					for k = #COVERBOX, 1, -1 do
						local b = COVERBOX[k]
						local l = b.CF:PointToObjectSpace(mcf.Position)
						if math.abs(l.X) < b.HX and math.abs(l.Z) < b.HZ then
							-- (only when nothing solid is left standing in it)
							local still = false
							for _, q in workspace:GetPartBoundsInBox(b.CF, Vector3.new(b.HX * 2, (b.HY or 2) * 2, b.HZ * 2), overlap) do
								if q.CanCollide and q.Transparency < 1 then still = true break end
							end
							if not still then
								table.remove(COVERBOX, k)
								if b.Part then b.Part:Destroy() end
							end
						end
					end
				end
			end
		end
	end
end
task.spawn(function()
	while Kit.Alive() do
		local ok, err = pcall(crushStep)
		if not ok then warn("[Squad] crush: " .. tostring(err)) end
		task.wait(0.1)
	end
end)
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
-- where the platoon waits for a player who walked out of camp: Zones.RallyPoint pulled RALLY_IN studs inside the
-- safe camp (it sits 6 studs outside it on every map, 13 on Leningrad, and the enemy shot the waiting tanks; 11 Dec).
-- 20, not 14: with 5 tanks the arrowhead's front slot is one SPACING ahead of the point, and at 14 its nose
-- stuck out to within half a stud of the camp line (now ~11.5 studs inside on every map, Leningrad included)
local RALLY_IN = 20
local function rallyPoint(): Vector3
	local l = CAMP.CFrame:PointToObjectSpace(RALLY.Position)
	local hx, hz = math.max(0, CAMP.Size.X / 2 - RALLY_IN), math.max(0, CAMP.Size.Z / 2 - RALLY_IN)
	local w = CAMP.CFrame:PointToWorldSpace(Vector3.new(math.clamp(l.X, -hx, hx), l.Y, math.clamp(l.Z, -hz, hz)))
	return Vector3.new(w.X, RALLY.Position.Y - RALLY.Size.Y / 2, w.Z)
end
local function flat(v: Vector3) return Vector3.new(v.X, 0, v.Z) end

local function groundAt(x: number, z: number, nearY: number): Vector3?
	return (GroundSys.Probe(x, z, nearY + 3, 12, rayParams))
end
-- probe used while driving: starts just above max step height so overhangs (tent canvas, gantries) are ignored
-- (crater bowls included: Ground.Probe; the hull's centre height is the bowl averaged over its footprint)
local function groundBelow(x: number, z: number, y: number, point: boolean?): Vector3?
	return GroundSys.Probe(x, z, y + 2.3, 8, rayParams, not point)
end
-- what the tracks can climb: a log, a kerb, a low heap of rubble (about a metre) - not a tram car or a truck.
-- Terrain rises as it rises; a solid object taller than this is a wall.
local STEP_PART = 1.4
-- the ground the suspension feels: an object taller than a step under one end of the hull (a tram's side the
-- nose is pushed up against) is not ground to rest on - it propped the nose up into the sky
local function rideGround(x: number, z: number, y: number): Vector3?
	local g, h = groundBelow(x, z, y, true)
	if g and h and not h.Instance:IsA("Terrain") and g.Y - y > STEP_PART then return Vector3.new(x, y, z) end
	return g
end
-- below LOW_GROUND is the void / river ice - except ground dug down on purpose: a Sunken_* volume in the map's
-- RouteCost folder (the Kursk balka, floor y -2). Grown 5 studs sideways so its ~33-degree walls count too:
-- the path-finder walks them, and a strict box had tanks refusing the walls it routed them down.
local SUNKEN_SIDE = 5
local function tooLow(p: Vector3): boolean
	return p.Y < LOW_GROUND and not TankNav.InSunken(p, SUNKEN_SIDE) and not GroundSys.InCrater(p.X, p.Z)
end
-- where a tank can never be at all: the void, inside a building, out on the river ice
local function noGoDrive(p: Vector3): boolean
	return tooLow(p) or inBuilding(p) or TankNav.InRiver(p)
end
-- a spot a tank can sit on: ground near the expected height and nothing solid in a tank-sized box
local function noGo(p: Vector3): boolean
	if noGoDrive(p) then return true end
	-- (never parked in a ditch the map marks TankNoGo - the Kursk balka; Tester fix 11 Dec 2026)
	if TankNav.InLabel(p, "TankNoGo", 1) then return true end
	for _, b in COVERBOX do
		local l = b.CF:PointToObjectSpace(p)
		if math.abs(l.X) < b.HX + 1.5 and math.abs(l.Z) < b.HZ + 1.5 then return true end
	end
	return false
end
-- (low cover the tracks flatten - sandbags, crates - takes no spot: the drive runs over it too)
local function lowCrush(q: BasePart, y: number): boolean
	local m = q
	while m and m ~= L and not CRSET[m] do m = m.Parent end
	return m ~= nil and m ~= L and q.Position.Y + q.Size.Y / 2 < y + 1.6
end
local function isOpen(p: Vector3, yaw: number?): boolean
	if noGo(p) then return false end
	-- (not parked in one of our gun pits: a hull's half-length clear of it)
	if KeepOut.Inside(p, 4.6) then return false end
	-- a whole tank footprint (plus a little margin) at the heading it will park at
	local cf = CFrame.new(p + Vector3.new(0, 2.3, 0)) * CFrame.Angles(0, yaw or 0, 0)
	local parts = workspace:GetPartBoundsInBox(cf, Vector3.new(5.2, 3.2, 10), overlap)
	-- (down in a crater bowl the box reaches below the old ground: the uncut slab it was dug from isn't in the way, G3)
	-- (and in a player's dug pit: the slab and terrain it was cut from are only cut on the clients - DigIn, 14 Dec 2026)
	local bowl = GroundSys.InHollow(p.X, p.Z)
	for _, q in parts do if q.CanCollide and not GroundSys.UnderBowl(q, bowl) and not lowCrush(q, p.Y) then return false end end
	return true
end
-- straight drive from a to b stays out of buildings and off the ice
local function segmentClear(a: Vector3, b: Vector3): boolean
	-- (never straight through one of our gun pits)
	if KeepOut.SegmentHits(a, b, 2.6) then return false end
	local d = flat(b - a)
	local n = math.max(1, math.ceil(d.Magnitude / 1.5))
	for k = 1, n do
		local p = a + d * (k / n)
		local g = groundAt(p.X, p.Z, math.max(a.Y, b.Y))
		-- (footprints are already grown by 1 stud; +1.6 more keeps a whole hull half-width clear of corners)
		if not g or tooLow(g) or inBuilding(g, 1.6) then return false end
	end
	return true
end
-- (a tank's own hull footprint: its position is the whole model's middle, gun included - Bug Audit C3.
--  u.FpOff: hull middle behind the position; u.FpHalf: circles' half-spacing. Enemies and wrecks: standard)
local function fpOf(u) return (u and u.FpOff) or 0, (u and u.FpHalf) or TANK_HALF end
local function hullFootprint(m: Model, root: BasePart)
	local rc = root.CFrame
	local turret = m:FindFirstChild("Turret")
	local lo, hi = math.huge, -math.huge
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "Track" and p ~= root and not (turret and p:IsDescendantOf(turret)) then
			local R = rc:ToObjectSpace(p.CFrame).Rotation
			local s = p.Size
			local ez = math.abs(R.RightVector.Z) * s.X + math.abs(R.UpVector.Z) * s.Y + math.abs(R.LookVector.Z) * s.Z
			local z = rc:PointToObjectSpace(p.Position).Z
			lo = math.min(lo, z - ez / 2); hi = math.max(hi, z + ez / 2)
		end
	end
	if hi <= lo then return 0, TANK_HALF end
	-- (never smaller than the standard one: short tanks space as they always have)
	return (lo + hi) / 2, math.max(TANK_HALF, (hi - lo) / 2 - TANK_R)
end
local function footprintsOverlap(p1: Vector3, y1: number, p2: Vector3, y2: number, margin: number?, u1: any?, u2: any?): boolean
	local o1, h1 = fpOf(u1)
	local o2, h2 = fpOf(u2)
	local l1 = Vector3.new(-math.sin(y1), 0, -math.cos(y1))
	local l2 = Vector3.new(-math.sin(y2), 0, -math.cos(y2))
	local c1, c2 = p1 - l1 * o1, p2 - l2 * o2
	local f1, f2 = l1 * h1, l2 * h2
	-- (a dead hull, wreck of ours or theirs, by its real width: 0.3 less - past the knocked-out Pz III at Psel Ford, 13 Dec)
	local lim = 2 * TANK_R + (margin or 0) - (u2 and u2.Destroyed and 0.3 or 0)
	for _, a in { c1 + f1, c1 - f1 } do
		for _, b in { c2 + f2, c2 - f2 } do
			if Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude < lim then return true end
		end
	end
	return false
end
-- (14 Dec 2026, owner: the tank the player drives turns on the spot when stopped. 15 Dec, owner: per tank, from the
--  Tank Expert's table - Squads.SteerKinds: "neutral" (both tracks counter-rotate, the hull turns about its middle),
--  "pivot" (A/D locks the inner track, the hull swings round it), "none" (every US-built tank, wheels, half-tracks:
--  no turn on the spot - A/D alone crawls forward round its tightest circle, S with A/D backs round it). Rates and
--  ground multipliers there. The AI's driving is not changed.)
local SteerKinds = require(game.ReplicatedStorage.Squads:WaitForChild("SteerKinds"))
local pivotOP = OverlapParams.new(); pivotOP.FilterType = Enum.RaycastFilterType.Exclude; pivotOP.RespectCanCollide = true
-- the solid parts (no ground, men or tanks - footprints handle tanks) a hull at p / yaw stands in, 0.9 to 3 up
local function hullIn(u, p, yaw)
	local hs = u.Model and u.Model:GetAttribute("HullSize")
	local w = typeof(hs) == "Vector3" and hs.X or 4.2
	local off, half = fpOf(u)
	local look = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	pivotOP.FilterDescendantsInstances = rayParams.FilterDescendantsInstances
	local set = {}
	for _, q in workspace:GetPartBoundsInBox(CFrame.new(p - look * off + Vector3.new(0, 1.95, 0)) * CFrame.Angles(0, yaw, 0), Vector3.new(w - 0.4, 2.1, (half + TANK_R) * 2 - 0.4), pivotOP) do
		if not q:IsA("Terrain") then
			local m = q:FindFirstAncestorOfClass("Model")
			if not (m and (m:FindFirstChildOfClass("Humanoid") or m:GetAttribute("TankId"))) then set[q] = true end
		end
	end
	return set, w
end
-- eight points round the hull at track-guard height: corners and the middle of each side
local function hullPts(u, p, yaw, w)
	local off, half = fpOf(u)
	local l = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local r = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	local c = p - l * off + Vector3.new(0, 1.5, 0)
	local hl, hw = half + TANK_R - 0.3, w / 2 - 0.25
	local out = {}
	for _, a in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		table.insert(out, c + l * hl * a[1] + r * hw * a[2])
	end
	return out
end
local function inPart(q, pt)
	local o = q.CFrame:PointToObjectSpace(pt)
	local s = q.Size / 2
	return math.abs(o.X) < s.X and math.abs(o.Y) < s.Y and math.abs(o.Z) < s.Z
end
local function inBank(p, e) e = e or 0; for _, b in BANKS do local o = not b.Pole and b.CF:PointToObjectSpace(p); if o and math.abs(o.X) < b.HX + e and math.abs(o.Z) < b.HZ + e then return true end end return false end
-- a hull here is within half a hull length of a bank, ditch or water box (s4 parked broadside in the Kursk road gap)
local function nearBank(p: Vector3, yaw: number): boolean
	local l, e = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) * TANK_HALF, TANK_R + 4.6
	for _, c in { p + l, p - l } do
		if TankNav.InLabel(c, "TankNoGo", e) then return true end
		for _, b in BANKS do
			local o = b.CF:PointToObjectSpace(c)
			if math.abs(o.X) < b.HX + e and math.abs(o.Z) < b.HZ + e then return true end
		end
	end
	return false
end
local blockers = {}      -- allUnits + every other hull on the field (enemy tanks, all wrecks)
-- (nor on a hull isOpen can't see: enemies and our knocked-out tanks are in the Squads folder it skips; a map wreck
--  gets 2 studs, room to turn in beside it - Psel Ford's T-34, 13 Dec)
-- (a straight leg through a dead hull: the path-finder can't see a wreck's parts once they stop colliding - Psel Pz III)
local function hullCross(a, b)
	local d = flat(b - a); local m = d.Magnitude
	if m < 1 then return false end
	local y = math.atan2(-d.X, -d.Z)
	for _, o in blockers do
		if (o.Destroyed or o.StaticHull) and o.Pos and flat(a + d * math.clamp(flat(o.Pos - a):Dot(d) / (m * m), 0, 1) - o.Pos).Magnitude < 8 then
			for k = 1, math.ceil(m / 1.5) do if footprintsOverlap(a + d * math.min(1, k * 1.5 / m), y, o.Pos, o.Yaw or 0, 0, nil, o) then return o end end
		end
	end
	return false
end
-- (a leg's hull clips a TankNoGo box: Bank_East's north end corner)
local function bankCross(a, b)
	local d = flat(b - a); local n = math.ceil(d.Magnitude / 1.5)
	for k = 1, n - 1 do local p = a + d * (k / n); for _, q in BANKS do local o = not q.Pole and q.CF:PointToObjectSpace(p); if o and math.abs(o.X) < q.HX + 1.8 and math.abs(o.Z) < q.HZ + 1.8 then return q end end end
end
local function hullOn(p, yaw) for _, o in blockers do if (o.Destroyed or o.Index == math.huge and (o.Speed or 0) < 0.3) and o.Pos and flat(o.Pos - p).Magnitude < 10 and footprintsOverlap(p, yaw or 0, o.Pos, o.Yaw or 0, o.StaticHull and 2 or 0.8) then return true end end return false end
-- (uy: the used hulls' own headings; bank: keep off banks - zone slots)
local function findOpen(pt: Vector3, used: { Vector3 }, yaw: number?, zone: number?, uy: { number }?, bank: any?): Vector3
	for ring = 0, 11 do
		local count = ring == 0 and 1 or ring * 6
		for k = 0, count - 1 do
			local a = k / count * math.pi * 2
			local r = ring * 2.2
			local g = groundAt(pt.X + math.cos(a) * r, pt.Z + math.sin(a) * r, pt.Y)
			-- (never on a crater's wall: a slot moved there sat nose-down - Tester fix 11 Dec 2026)
			if g and math.abs(g.Y - pt.Y) < 2.5 and isOpen(g, yaw) and not hullOn(g, yaw) and (not zone or ZoneMap.ZoneAt(g) == zone) and not CraterUse.OnBowlWall(g) and not (bank and nearBank(g, yaw or 0)) then
				local ok = true
				for i, u in used do if footprintsOverlap(u, uy and uy[i] or yaw or 0, g, yaw or 0, 0.8) then ok = false break end end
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
local function formationSlots(center: Vector3, facing: Vector3, n: number, zone: number?, mine: any?): ({ Vector3 }, { number })
	local f = flat(facing)
	f = f.Magnitude > 0.01 and f.Unit or Vector3.new(0, 0, -1)
	local right = f:Cross(Vector3.yAxis)
	local base = math.atan2(-f.X, -f.Z)
	local slots, yaws = {}, {}
	for k, o in FORMATIONS[math.clamp(n, 1, 6)] do
		-- (bank margin: zone slots and mates only - a clicked point is kept for its leader unless blocked)
		local bk = zone or k > 1
		-- tighten the slot toward the centre until it lies inside the zone being held
		local scale = 1
		local p = center + (right * o[1] + f * o[2]) * SPACING * scale
		while zone and ZoneMap.ZoneAt(p) ~= zone and scale > 0.3 do
			scale -= 0.15
			p = center + (right * o[1] + f * o[2]) * SPACING * scale
		end
		local g = groundAt(p.X, p.Z, center.Y) or Vector3.new(p.X, center.Y, p.Z)
		local yaw = base - math.clamp(o[1] * math.rad(22), -math.rad(45), math.rad(45))
		local spot = findOpen(g, slots, yaw, zone, yaws, bk)
		local bad = not isOpen(g, yaw) or hullOn(g, yaw) or bk and nearBank(g, yaw)
		if spot == g and (bad or (zone and ZoneMap.ZoneAt(g) ~= zone)) then
			spot = findOpen(g, slots, yaw, nil, yaws, bk)
			-- nowhere open near this slot (inside a building, on the ice...): fall back toward the objective itself
			if spot == g and bad then spot = findOpen(center, slots, yaw, nil, yaws, bk) end
		end
		-- (G3: a free bomb crater by a zone slot is a hull-down position - the slot drops into the bowl)
		-- (only a bowl every tank of the group sits hull-down in, gun clear of the lip - CraterUse.SeatOK; none if one
		--  of them is a casemate, which swings its hull to aim. Tester fix 11 Dec 2026)
		local hulls = {}
		for m in mine or {} do local h = CraterUse.HullOf(m); if not h then hulls = nil break end table.insert(hulls, h) end
		if zone and hulls then
			for _, hd in CraterUse.HullDown(g, 9, { Zone = zone, Mine = mine, Used = slots, Hulls = hulls }) do
				local clash = false
				for k, s in slots do if footprintsOverlap(s, yaws[k], hd.Pos, yaw, 0.8) then clash = true break end end
				if not isOpen(hd.Pos, yaw) then clash = true end   -- (a house beside the bowl: no room for the hull)
				if not clash then spot = hd.Pos break end
			end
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

-- places a tank got wedged (a prop the path-finder thought it could pass, a drop it couldn't take): a
-- costly patch on the path-finder's map for a while, so the replan goes another way instead of straight
-- back into the same spot (the reverse / drive in / reverse loop)
-- (TankNav.MarkStall since 12 Dec 2026, with this session's own label: TankBlocked_<uid>)
local function markBlocked(u, p: Vector3)
	TankNav.MarkStall(p, "TankBlocked_" .. Kit.UserId, Kit.Junk(), u.Final)
end
-- the route-finder's options for our tanks (a tank's plan() below; AutoRoute's route check drives the same route)
local function routeOpts()
	return {
		-- (Exposed: open ground in the enemy's sights, Areas.<map>.RouteCost - First Fight, 5 Dec 2026)
		Costs = GroundSys.RouteCosts({ TankNoGo = 40, TankRiver = math.huge, TankBlocked = 400, ["TankBlocked_" .. Kit.UserId] = 400, ["Hull_" .. Kit.UserId] = 60, Exposed = 6, [KeepOut.Label] = 500 }),
		Avoid = { "Exposed" }, Ses = Kit.UserId,
		Blocked = CraterUse.SegmentBlocked,
		Open = function(p) return isOpen(p) end,
		Ground = function(p) return groundAt(p.X, p.Z, p.Y) end,
		Clear = function(a, b)
			local d = b - a
			-- (a hull's half-width and a little more: legs that shaved past corners had the tanks scraping along walls)
			-- (2.8: a 0.2 road edge passes, a 0.3 kerb doesn't)
			return not workspace:Spherecast(a + Vector3.new(0, 2.8, 0), 2.6, Vector3.new(d.X, b.Y - a.Y, d.Z), rayParams) and segmentClear(a, b) and not hullCross(a, b)
		end,
	}
end
-- ---------- dug tank pits: map hold spots with `face` (Psel Ford's TankPit1, 14 Dec 2026) ----------
-- In: to the ramp head A (`ramp` studs behind the spot along its facing, 13.5 if the map gives none), then straight
-- down the ramp's middle, so the hull arrives facing out of the pit. Out: reversing to A, nose kept on the pit's
-- facing (Steer.SetBack, RevSrc "Pit"), then on as usual. A pit is 6 studs wide: a hull can't turn round in it.
local pitData, pitKey = {}, nil
local pitMix, pitMixKey, pitMixVer = {}, nil, -1
local function pits()
	local zs = ZoneMap.Data and ZoneMap.Data.Zones
	if zs ~= pitKey then
		pitKey, pitData = zs, {}
		for _, zd in zs or {} do
			for _, s in (typeof(zd.hold) == "table" and zd.hold or {}) do
				if typeof(s) == "table" and typeof(s.face) == "table" and typeof(s[1]) == "number" and typeof(s[2]) == "number" then
					local P = groundAt(s[1], s[2], zd.y or 4) or Vector3.new(s[1], zd.y or 4, s[2])
					local F = Vector3.new(s.face[1], 0, s.face[2]).Unit
					local r = typeof(s.ramp) == "number" and s.ramp or 13.5
					local A = groundAt(P.X - F.X * r, P.Z - F.Z * r, P.Y + 2) or (P - F * r)
					table.insert(pitData, { P = P, F = F, A = A, R = r, Yaw = math.atan2(-F.X, -F.Z) })
				end
			end
		end
	end
	-- (and the pits the player's sappers have finished - SessionKit.DigIn, Kit.DigInPits, 14 Dec 2026)
	local dyn = Kit.DigInPits
	if not dyn or #dyn.List == 0 then return pitData end
	if pitMixKey ~= pitData or pitMixVer ~= dyn.Ver then
		pitMixKey, pitMixVer, pitMix = pitData, dyn.Ver, table.clone(pitData)
		for _, k in dyn.List do table.insert(pitMix, k) end
	end
	return pitMix
end
local function pitAt(p) for _, k in pits() do if flat(p - k.P).Magnitude < 1.5 then return k end end return nil end
-- the pit whose box p is in: w = 3 the lane between its walls (ramp and floor), 3.6 the walls too; a = along its axis
local function pitIn(p, w)
	for _, k in pits() do
		local d = flat(p - k.P); local a = d:Dot(k.F)
		if a > -k.R + 2.5 and a < 5.6 and math.abs(d:Dot(Vector3.new(-k.F.Z, 0, k.F.X))) < (w or 3.6) then return k, a end
	end
	return nil
end
local function pitLane(p) return (pitIn(p, 3)) end
local plan
local planBody
function plan(u)
	-- (no goal, nothing to plan: planning toward nil once left Planning set for good - Bug Audit C4, Dec 2026)
	if u.Planning or not u.Final then return end
	u.Planning = true
	local goal = u.Final
	task.spawn(function()
		-- (whatever happens inside, Planning is always cleared, so one bad plan can't lock the tank for good)
		local ok, wps, isPartial = pcall(planBody, u, goal)
		u.Planning = false
		if not ok then
			warn("[Squad] plan failed for " .. tostring(u.Model and u.Model.Name) .. ": " .. tostring(wps))
			u.Path = nil
			return
		end
		-- (a route for where it's going now: it isn't "arrived" any more, even if it finished the old route
		-- while this one was being worked out - that left tanks parked for good with a route they never drove)
		if u.Final == goal and u.HDSeat and wps then
			wps = CraterUse.LeadIn(u.Pos, wps, goal, u.FinalYaw, function(p) return groundAt(p.X, p.Z, p.Y) end, isOpen)
		end
		-- (Phase 1: a lead-in so it arrives facing its slot, corner pads and curved corners; RouteLine: the line)
		if u.Final == goal and wps then
			local o = routeOpts(); o.Ray, o.Half, o.Open = rayParams, PathFollow.HalfOf(u), isOpen
			-- (a pit leg: no lead-in loop, and the last two points - mid-ramp and the spot - are left as they are, straight
			--  down the pit's axis; the way to the ramp head still gets its rounded, slowed corners)
			if not u.HDSeat and not u.PitLeg then wps = PathFollow.LeadIn(u.Pos, wps, goal, u.FinalYaw, o) end
			if not u.PitLeg then wps = PathFollow.Prepare(u.Pos, wps, o)
			elseif #wps > 2 then local g1 = table.remove(wps); local m1 = table.remove(wps); wps = PathFollow.Prepare(u.Pos, wps, o); table.insert(wps, m1); table.insert(wps, g1) end
			RouteLine.Publish(u, wps)
		end
		if u.Final == goal then u.Path = wps; u.PathGoal = goal; u.PathPartial = isPartial == true; if flat(goal - u.Pos).Magnitude > 1.5 then u.Arrived = false end
		elseif u.Final then plan(u) end
	end)
end
function planBody(u, goal, want)
		want = want or goal   -- (the goal the tank is planning for: a pit's ramp head is planned for its spot)
		local from = u.Pos
		local wps
		local isPartial = false
		-- (dug pits - see pits(): out in reverse to the ramp head first; in from the ramp head, straight)
		u.PitLeg = nil
		local pk, out = pitAt(goal), pitLane(from)
		if out and out ~= pk and flat(from - out.A).Magnitude > 4 then
			u.PitLeg = true; Steer.SetBack(u, out.Yaw); u.RevSrc = "Pit"
			return { out.A }, true
		end
		if u.RevSrc == "Pit" then Steer.SetBack(u, nil) end
		if pk then
			if out == pk then u.PitLeg = true; return { goal }, false end
			-- (by a lead-in point 6 studs further back, so it reaches the head already lined up: one that came at the
			--  head side-on swung wide onto the wall and went the long way round, Play 14 Dec)
			local d = flat(from - pk.A)
			-- (already at the head and lined up - just reversed out, say: straight in. It used to go round by the lead-in, 20 s)
			if d.Magnitude < 4 and Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw)):Dot(pk.F) > 0.8 then u.PitLeg = true; return { pk.P - pk.F * 6, goal }, false end
			local L = (d:Dot(pk.F) > -1 or math.abs(d:Dot(Vector3.new(-pk.F.Z, 0, pk.F.X))) > 2.5) and groundAt(pk.A.X - pk.F.X * 6, pk.A.Z - pk.F.Z * 6, pk.A.Y + 2)
			if L and not (math.abs(L.Y - pk.A.Y) < 1.5 and isOpen(L, pk.Yaw)) then L = nil end
			local w, part = planBody(u, L or pk.A, goal)
			u.PitLeg = true
			if part or not w then return w, true end
			if L then table.insert(w, pk.A) end
			table.insert(w, pk.P - pk.F * 6); table.insert(w, goal); return w, false
		end
		local force, unf = u.ForcePFS, u.UnFast; u.ForcePFS = false
		if not force and flat(goal - from).Magnitude < 40 then
			local d = (goal - from) + Vector3.new(0, 0, 0)
			local hit = workspace:Spherecast(from + Vector3.new(0, 2.8, 0), 2.5, Vector3.new(d.X, goal.Y - from.Y, d.Z), rayParams)
			-- (not straight across open ground the route pays to keep out of - see TankNav.CrossesLabel)
			if not hit and segmentClear(from, goal) and not TankNav.CrossesLabel(from, goal, "Exposed") and not TankNav.CrossesLabel(from, goal, "TankNoGo") and not TankNav.CrossesLabel(from, goal, "TankBlocked") and not CraterUse.SegmentBlocked(from, goal) and not hullCross(from, goal) then wps = { goal } end
		end
		if not wps then
			-- (Combat.TankNav: three hull widths, an open spot near a blocked goal / start, a partial route as a
			--  last resort, string-pulled into long straight legs)
			local o = routeOpts(); o.Radii = TankNav.HullRadii(u.Model)   -- (no agent narrower than the hull)
			-- (the planner queue: player orders first, then re-plans after a block, then AUTO; a zone group shares one route)
			o.Key, o.Urgent, o.Stale = u, force, function() return u.Final ~= want end
			o.Prio = force and 2 or (((u.AutoHoldUntil or 0) > os.clock() or not u.Squad.Player:GetAttribute("AutoMode")) and 1 or 3)
			local pts, partial = PathFollow.Group(u, from, goal, o, TankNav.Route)
			if u.Final ~= want then return nil, false end
			-- (a partial route: drive it, then plan again from where it ends)
			isPartial = pts ~= nil and partial == true
			if pts then
				wps = pts
			else
				-- (never this straight line across a TankNoGo ditch: an order onto a wreck drove into the balka)
				if TankNav.CrossesLabel(from, goal, "TankNoGo") then
					-- (and no route: hold here and say so. It used to "arrive" on the spot with the goal still set -
					--  state Moving for good, no watchdog, no message. 13 Dec 2026)
					wps = { from }; u.Final = from; setState(u, "Holding")
					local pl = u.Squad and u.Squad.Player
					if pl then pl:SetAttribute("TargetFeedback", "Tank " .. tostring(u.Index) .. " can't get there - holding where it is.|" .. tostring(os.clock())) end
				else wps = { goal } end
				-- no route from where we are (wedged inside a prop): push straight through for a moment
				-- (no ghost through walls any more - Director, 13 Dec 2026: Unstick frees a wedged tank)
			end
		end
		-- (a leg through a dead hull, or across a TankNoGo box's corner, gets a waypoint round it: the Psel Pz III's wreck
		--  and Bank_East's north end, 14 Dec)
		local a, ro = from, routeOpts()
		for i = 1, math.min(#wps, 8) do
			local o = hullCross(a, wps[i]); local q = not o and bankCross(a, wps[i])
			if o or q then
				local vs = {}
				if o then
					local f = Vector3.new(-math.sin(o.Yaw or 0), 0, -math.cos(o.Yaw or 0)); local r = Vector3.new(-f.Z, 0, f.X)
					for _, v in { f * 7.5, -f * 7.5, r * 6.5, -r * 6.5, f * 6 + r * 5.5, f * 6 - r * 5.5, -f * 6 + r * 5.5, -f * 6 - r * 5.5 } do table.insert(vs, o.Pos + v) end
				else for _, x in { 1, -1 } do for _, z in { 1, -1 } do table.insert(vs, q.CF:PointToWorldSpace(Vector3.new(x * (q.HX + 3.5), 0, z * (q.HZ + 3.5)))) end end end
				local best, bd, lim = nil, nil, not o and flat(wps[i] - a).Magnitude + 12
				for _, v in vs do
					local g = groundAt(v.X, v.Z, a.Y)
					local d = g and flat(g - a).Magnitude + flat(wps[i] - g).Magnitude
					if d and (not bd or d < bd) and (not lim or d < lim) and isOpen(g) and not hullOn(g) and not inBank(g) and ro.Clear(a, g) and ro.Clear(g, wps[i]) then best, bd = g, d end
				end
				if best then table.insert(wps, i, best) end
				break
			end
			a = wps[i]
		end
		return wps, isPartial
end

local function setFinal(u, p: Vector3, yaw: number)
	u.FinalYaw = yaw
	-- (a bomb crater's seat: driven into facing out, stopped within SEAT_ARRIVE of the middle - CraterUse G3 seats)
	u.HDSeat = CraterUse.SeatAt(p); u.ArriveR = u.HDSeat and 0.6 or nil
	if not u.Final or flat(u.Final - p).Magnitude > 1.5 then
		-- drop the old route at once (driving out its last stretch while the new one is planned "arrives")
		u.Final = p; u.Arrived = false; u.Path = nil; Steer.SetBack(u, nil)
		plan(u)
	end
end
-- (G8: a road just closed by a bomb crater or a rubble heap - every tank of ours whose route runs into it re-plans)
CraterUse.OnBlock(function(b)
	for _, sq in squads do
		for _, u in sq.Units do
			if not u.Destroyed and u.Path and u.Final and not u.Possessed and CraterUse.PathCrosses(b, u.Pos, u.Path) then
				u.ForcePFS = true; u.Path = nil; plan(u)
			end
		end
	end
end)

-- group = { Kind = "Follow"|"Rally"|"Zone"|"Camp", Zone = index?, Units = {} }
local function groupFacing(sq, g, center: Vector3): Vector3
	-- (a fixed heading set with the order: AUTO's hold spots in cover)
	if g.Facing then return g.Facing end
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
	if g.Kind == "Zone" then return g.Point or ZoneMap.FlagPos(g.Zone)
	elseif g.Kind == "Rally" then return rallyPoint()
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
	for _, u in g.Units do if not g.Claim[u] and not (g.Arty and g.Arty[u]) then table.insert(waiting, u) end end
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
		local nArty = 0
		for _ in g.Arty or {} do nArty += 1 end
		if refaceOnly and g.Slots and #g.Slots == #g.Units - nArty then
			-- the front moved: everyone keeps their spot; hulls only turn if the threat swung a lot
			if g.Yaw and math.abs(wrapA(yaw - g.Yaw)) < math.rad(35) then return end
			g.Yaw = yaw; g.Yaws = slotYaws(#g.Slots, yaw)
			for i, s in g.Slots do local pk = pitAt(s); if pk then g.Yaws[i] = pk.Yaw end end   -- (a pit keeps its facing)
			for u, si in g.Claim do
				local o = FORMATIONS[math.clamp(#g.Slots, 1, 6)][si] or { 0, 0 }
				u.WatchBearing, u.WatchHalf = TC.Sector(#g.Slots, o, yaw)
				u.FinalYaw = g.Yaws[si]
			end
			return
		end
		g.Center, g.Yaw, g.Claim = center3, yaw, {}
		-- self-propelled artillery stays back from the line: a firing position ~38 studs behind the point
		-- (unless it was sent there on its own - then it takes the point like any tank)
		local line, arty = {}, {}
		for _, u in g.Units do
			if u.Spec and u.Spec.Type == "Artillery" then table.insert(arty, u) else table.insert(line, u) end
		end
		if #line == 0 then line = g.Units; arty = {} end
		g.Arty = {}
		-- a right-click order goes to that exact spot (slots aren't pulled back toward the zone's flag)
		local mine = {}
		for _, u in line do mine[u] = true end
		g.Slots, g.Yaws = formationSlots(center3, facing, #line, (not g.Point) and g.Zone or nil, mine)
		-- (an order onto a tank pit - a map pit or one the sappers dug, SessionKit.DigIn: the nearest slot becomes the
		--  pit's spot, facing out of it; planBody drives it in from behind. 14 Dec 2026)
		if g.Point then
			local pk = pitIn(g.Point, 3.6)
			if pk then
				local bi, bd
				for i, s in g.Slots do local d = flat(s - pk.P).Magnitude; if not bd or d < bd then bi, bd = i, d end end
				if bi then g.Slots[bi] = pk.P; g.Yaws[bi] = pk.Yaw end
			end
		end
		local f = flat(facing); f = f.Magnitude > 0.01 and f.Unit or Vector3.new(0, 0, -1)
		local right = f:Cross(Vector3.yAxis)
		for k, u in arty do
			g.Arty[u] = true
			-- up to 38 studs back, never inside the base camp (guns are silent there)
			local side = right * ((k - (#arty + 1) / 2) * 9)
			local p
			for _, back in { 38, 32, 26, 20, 14, 8 } do
				p = center3 - f * back + side
				if not inCamp(p) and not inCamp(p - f * 4) then break end
			end
			p = groundAt(p.X, p.Z, center3.Y + 4) or p
			-- a real parking spot: on open ground, not on top of a snowbank / wall / wreck at the camp's edge
			do
				local used = {}
				for _, s in g.Slots or {} do table.insert(used, s) end
				for o in g.Arty do if o ~= u and o.Final then table.insert(used, o.Final) end end
				local low = groundAt(p.X, p.Z, center3.Y + 1) or p
				if math.abs(low.Y - center3.Y) < 2.5 then p = low end
				if not isOpen(p, yaw) or math.abs(p.Y - center3.Y) > 2.5 then
					local q = findOpen(Vector3.new(p.X, center3.Y, p.Z), used, yaw)
					if isOpen(q, yaw) and not inCamp(q) then p = q end
				end
			end
			setState(u, "Moving")
			u.WatchBearing, u.WatchHalf = yaw, math.rad(60); u.MoveTurret = 0
			setFinal(u, p, yaw)
		end
		PathFollow.NewCorridor(g, center3, line, CLAIM_R)   -- (1b: one route for the group, a lane each)
		for _, u in line do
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
	for _, g in sq.Groups do if g.Kind == kind and g.Zone == zone and not g.Point then return g end end
	local g = { Kind = kind, Zone = zone, Units = {} }
	table.insert(sq.Groups, g)
	return g
end
-- right-click on the ground: the selected tanks go to exactly that point (their own group, inside the
-- zone it lies in, so they still capture/hold it)
-- (a tank the player is driving himself takes no orders until he climbs out)
local function notDriven(units)
	local out = {}
	for _, u in units do if not u.Possessed then table.insert(out, u) end end
	return out
end
local function moveToPoint(sq, units, zone: number, p: Vector3, facing: Vector3?)
	units = notDriven(units)
	local g = { Kind = "Zone", Zone = zone, Units = {}, Point = p, Facing = facing }
	table.insert(sq.Groups, g)
	for _, u in units do removeFromGroup(sq, u); table.insert(g.Units, u); u.Group = g end
	if #g.Units == 0 then local gi = table.find(sq.Groups, g); if gi then table.remove(sq.Groups, gi) end return end
	reform(sq, g)
end
local function moveUnits(sq, units, kind: string, zone: number?)
	units = notDriven(units)
	if #units == 0 then return end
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
-- Camouflage upgrade: ghillie foliage strapped to the hull and turret, 3 clumps per level, coloured for the front
-- leaf colours per front (several shades each, picked per leaf), plus the dark ghillie mat under them
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local CAMO_THEME = {
	Pacific    = { Leaves = { rgb(58, 120, 40), rgb(86, 146, 52), rgb(40, 96, 34), rgb(110, 160, 60), rgb(70, 110, 38) }, Mat = rgb(44, 70, 32) },
	Okinawa    = { Leaves = { rgb(58, 120, 40), rgb(86, 146, 52), rgb(40, 96, 34), rgb(110, 160, 60), rgb(70, 110, 38) }, Mat = rgb(44, 70, 32) },
	JSaipan    = { Leaves = { rgb(66, 118, 44), rgb(96, 142, 54), rgb(46, 96, 36), rgb(132, 154, 66), rgb(118, 96, 60) }, Mat = rgb(48, 70, 34) },
	NewGuinea  = { Leaves = { rgb(46, 104, 36), rgb(70, 128, 44), rgb(34, 84, 30), rgb(96, 140, 52), rgb(120, 130, 64) }, Mat = rgb(40, 62, 30) },
	-- winter fronts: dark pine sprigs, most of them frosted, a few snow-laden
	Leningrad  = { Leaves = { rgb(46, 66, 42), rgb(60, 82, 50), rgb(128, 146, 128), rgb(160, 174, 164), rgb(204, 210, 214), rgb(70, 86, 60) }, Mat = rgb(60, 70, 58) },
	Moscow     = { Leaves = { rgb(42, 62, 40), rgb(56, 76, 48), rgb(132, 150, 134), rgb(166, 180, 170), rgb(214, 220, 226), rgb(66, 82, 56) }, Mat = rgb(66, 74, 62) },
	Bulge      = { Leaves = { rgb(38, 56, 38), rgb(52, 72, 46), rgb(124, 140, 124), rgb(158, 172, 162), rgb(210, 216, 222), rgb(62, 78, 52) }, Mat = rgb(56, 64, 52) },
	Bastogne   = { Leaves = { rgb(38, 56, 38), rgb(52, 72, 46), rgb(124, 140, 124), rgb(158, 172, 162), rgb(210, 216, 222), rgb(62, 78, 52) }, Mat = rgb(56, 64, 52) },
	Stalingrad = { Leaves = { rgb(150, 112, 50), rgb(176, 136, 60), rgb(120, 92, 48), rgb(98, 96, 56), rgb(196, 160, 72) }, Mat = rgb(86, 72, 48) },
	Berlin = { Leaves = { rgb(150, 112, 50), rgb(176, 136, 60), rgb(120, 92, 48), rgb(98, 96, 56), rgb(196, 160, 72) }, Mat = rgb(86, 72, 48) },
	Tunisia    = { Leaves = { rgb(150, 140, 90), rgb(128, 126, 78), rgb(176, 160, 104), rgb(110, 112, 70), rgb(160, 150, 96) }, Mat = rgb(120, 108, 74) },
	Kursk      = { Leaves = { rgb(96, 132, 52), rgb(128, 150, 60), rgb(178, 170, 80), rgb(74, 110, 44), rgb(150, 160, 70) }, Mat = rgb(70, 88, 44) },
	Vienna      = { Leaves = { rgb(96, 132, 52), rgb(128, 150, 60), rgb(178, 170, 80), rgb(74, 110, 44), rgb(150, 160, 70) }, Mat = rgb(70, 88, 44) },
	Paris      = { Leaves = { rgb(70, 116, 46), rgb(96, 138, 56), rgb(54, 96, 40), rgb(130, 150, 64), rgb(84, 104, 48) }, Mat = rgb(54, 76, 40) },
}
CAMO_THEME.JLuzon = CAMO_THEME.JLeyte or CAMO_THEME.JSaipan
CAMO_THEME.JKyushu = { Leaves = { rgb(70, 96, 46), rgb(96, 110, 56), rgb(150, 132, 84), rgb(58, 80, 40), rgb(110, 92, 62) }, Mat = rgb(60, 70, 42) }
CAMO_THEME.JNagasaki = CAMO_THEME.JKyushu; CAMO_THEME.JHiroshima = CAMO_THEME.JKyushu
CAMO_THEME.JTokyo = { Leaves = { rgb(84, 80, 70), rgb(70, 66, 60), rgb(100, 92, 78), rgb(60, 62, 54), rgb(110, 100, 84) }, Mat = rgb(62, 60, 54) }
CAMO_THEME.JIwoJima = { Leaves = { rgb(84, 82, 60), rgb(98, 92, 70), rgb(66, 64, 56), rgb(110, 102, 80), rgb(56, 54, 50) }, Mat = rgb(60, 58, 54) }
CAMO_THEME.JLeyte = CAMO_THEME.NewGuinea or CAMO_THEME.JSaipan
CAMO_THEME.JPeleliu = { Leaves = { rgb(98, 112, 60), rgb(122, 126, 72), rgb(78, 92, 48), rgb(150, 144, 110), rgb(120, 104, 74) }, Mat = rgb(84, 86, 60) }
local DEFAULT_CAMO = { Leaves = { rgb(62, 108, 44), rgb(88, 132, 54), rgb(48, 86, 38), rgb(122, 146, 60), rgb(196, 170, 64) }, Mat = rgb(50, 72, 38) }
-- (side, along, up) as fractions of the hull half-size; turret spots go on the turret and turn with it
local CAMO_SPOTS = {
	{ -0.85, -0.75, 1 }, { 0.85, -0.75, 1 }, { 0, -0.95, 1 },          -- front corners + glacis (level 1)
	{ -0.9, 0.55, 1 }, { 0.9, 0.55, 1 }, { -0.95, -0.05, 1 },         -- rear deck sides + left flank (level 2)
	{ 0, 0.85, 1, "T" }, { -0.6, -0.2, 1, "T" }, { 0.95, -0.05, 1 }, -- turret roof and side + right flank (level 3)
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
	local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Include
	for k = 1, math.min(#CAMO_SPOTS, level * 3) do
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
			-- a ghillie clump: a low shaggy mat of scrim strips, with cut branches whose narrow leaves fan out
			-- and droop over it, every leaf a slightly different shade of the front's foliage
			local base = CFrame.new(hit.Position) * root.CFrame.Rotation * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			local function add(name, size, cf, color, mat, class)
				local p = Instance.new(class or "Part")
				p.Name = name; p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
				p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
				local w = Instance.new("WeldConstraint"); w.Part0 = anchorPart; w.Part1 = p; w.Parent = p
				p.Parent = folder
				return p
			end
			local leaves = pal.Leaves
			-- matte, a touch darker and greyer than the palette (bright plastic green reads as a toy, not a bush)
			local function leafCol()
				local c = leaves[rng:NextInteger(1, #leaves)]
				local grey = (c.R + c.G + c.B) / 3
				return c:Lerp(Color3.new(grey, grey, grey), 0.15):Lerp(Color3.new(0, 0, 0), rng:NextNumber(0.12, 0.34))
			end
			-- the foliage: a leafy bush mesh (ServerStorage.CamoFoliage), tinted for the front, layered two or three
			-- deep at different turns and shades so every clump looks different and there is no hull showing through
			local R = s * 1.0                                    -- clump radius (wide and low: it drapes over the hull)
			local tpl = game.ServerStorage:FindFirstChild("CamoFoliage")
			if tpl then
				local layers = { { 2.4, 0.95, 0.10 }, { 1.7, 0.85, 0.32 }, { 1.15, 0.7, 0.5 } }
				for li, L in layers do
					if li < 3 or rng:NextNumber() < 0.7 then
						local p = tpl:Clone()
						p.Name = "Foliage"
						local w = R * L[1] * rng:NextNumber(0.9, 1.1)
						p.Size = Vector3.new(w, R * L[2] * rng:NextNumber(0.85, 1.15), w * rng:NextNumber(0.95, 1.15))
						p.CFrame = base * CFrame.new(rng:NextNumber(-0.15, 0.15) * R, R * L[3], rng:NextNumber(-0.2, 0.2) * R)
							* CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, 6.28), rng:NextNumber(-0.12, 0.12))
						-- the top layer catches the light: on winter fronts it's the frosted / snowy one
						local c = leafCol()
						if li == 3 then c = leaves[#leaves - 1]:Lerp(leaves[#leaves - 2] or c, rng:NextNumber()) end
						p.Color = c
						p.Material = Enum.Material.Grass
						p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
						local wc = Instance.new("WeldConstraint"); wc.Part0 = anchorPart; wc.Part1 = p; wc.Parent = p
						p.Parent = folder
					end
				end
			else
				-- fallback if the mesh is ever missing: a plain leafy mound
				add("GhillieMat", Vector3.new(R * 1.9, R * 0.8, R * 2.1), base * CFrame.new(0, R * 0.16, 0), pal.Mat, Enum.Material.LeafyGrass).Shape = Enum.PartType.Ball
			end
		end
	end
	folder.Parent = m
end
-- Camouflage Nets: a garnished net over the vehicle, gun poking out. Level 1 the rear half, 2 back from the glacis,
-- 3 the whole vehicle. Garnish per front, as in wartime photos (Cord = the net itself).
local NET_THEME = {
	Tunisia    = { Cord = rgb(96, 80, 58), Scrim = { rgb(204, 178, 128), rgb(184, 150, 98), rgb(214, 196, 150), rgb(160, 128, 84), rgb(196, 168, 112) } },
	Pacific    = { Cord = rgb(44, 52, 34), Scrim = { rgb(58, 100, 42), rgb(76, 122, 52), rgb(44, 78, 36), rgb(98, 128, 62), rgb(86, 76, 50) } },
	Okinawa    = { Cord = rgb(44, 52, 34), Scrim = { rgb(58, 100, 42), rgb(76, 122, 52), rgb(44, 78, 36), rgb(98, 128, 62), rgb(86, 76, 50) } },
	JSaipan    = { Cord = rgb(48, 54, 36), Scrim = { rgb(66, 108, 44), rgb(130, 150, 64), rgb(46, 84, 36), rgb(108, 132, 62), rgb(120, 92, 60) } },
	NewGuinea  = { Cord = rgb(40, 48, 32), Scrim = { rgb(50, 96, 40), rgb(70, 118, 48), rgb(40, 74, 34), rgb(120, 128, 66), rgb(84, 72, 48) } },
	Leningrad  = { Cord = rgb(70, 74, 72), Scrim = { rgb(232, 234, 238), rgb(214, 218, 222), rgb(190, 196, 200), rgb(236, 238, 240), rgb(96, 104, 94) } },
	Moscow     = { Cord = rgb(70, 74, 72), Scrim = { rgb(232, 234, 238), rgb(214, 218, 222), rgb(190, 196, 200), rgb(236, 238, 240), rgb(92, 100, 90) } },
	Bulge      = { Cord = rgb(64, 68, 64), Scrim = { rgb(230, 232, 236), rgb(206, 210, 214), rgb(176, 182, 184), rgb(84, 96, 78), rgb(236, 238, 240) } },
	Bastogne   = { Cord = rgb(64, 68, 64), Scrim = { rgb(230, 232, 236), rgb(206, 210, 214), rgb(176, 182, 184), rgb(84, 96, 78), rgb(236, 238, 240) } },
	Stalingrad = { Cord = rgb(70, 64, 56), Scrim = { rgb(132, 122, 106), rgb(150, 138, 118), rgb(104, 98, 88), rgb(166, 156, 136), rgb(118, 104, 82) } },
	Berlin = { Cord = rgb(70, 64, 56), Scrim = { rgb(132, 122, 106), rgb(150, 138, 118), rgb(104, 98, 88), rgb(166, 156, 136), rgb(118, 104, 82) } },
	Kursk      = { Cord = rgb(60, 64, 40), Scrim = { rgb(122, 134, 70), rgb(150, 148, 86), rgb(98, 114, 58), rgb(172, 162, 98), rgb(84, 100, 50) } },
	Vienna      = { Cord = rgb(60, 64, 40), Scrim = { rgb(122, 134, 70), rgb(150, 148, 86), rgb(98, 114, 58), rgb(172, 162, 98), rgb(84, 100, 50) } },
	Normandy   = { Cord = rgb(50, 56, 38), Scrim = { rgb(74, 98, 52), rgb(98, 116, 64), rgb(112, 94, 64), rgb(60, 78, 46), rgb(88, 104, 56) } },
	DDay       = { Cord = rgb(50, 56, 38), Scrim = { rgb(80, 100, 56), rgb(104, 118, 68), rgb(124, 110, 78), rgb(64, 82, 48), rgb(140, 130, 96) } },
	Paris      = { Cord = rgb(52, 58, 40), Scrim = { rgb(78, 104, 56), rgb(100, 118, 66), rgb(118, 100, 70), rgb(64, 84, 48), rgb(92, 108, 60) } },
}
NET_THEME.JLuzon = NET_THEME.JLeyte or NET_THEME.JSaipan
NET_THEME.JKyushu = { Cord = rgb(50, 54, 38), Scrim = { rgb(70, 96, 46), rgb(150, 132, 84), rgb(58, 80, 40), rgb(110, 92, 62), rgb(96, 110, 56) } }
NET_THEME.JNagasaki = NET_THEME.JKyushu; NET_THEME.JHiroshima = NET_THEME.JKyushu
NET_THEME.JTokyo = { Cord = rgb(50, 48, 44), Scrim = { rgb(84, 80, 70), rgb(70, 66, 60), rgb(100, 92, 78), rgb(60, 62, 54), rgb(110, 100, 84) } }
NET_THEME.JIwoJima = { Cord = rgb(50, 48, 44), Scrim = { rgb(70, 66, 60), rgb(96, 90, 76), rgb(56, 54, 50), rgb(110, 104, 86), rgb(84, 82, 62) } }
NET_THEME.JLeyte = NET_THEME.NewGuinea or NET_THEME.JSaipan
NET_THEME.JPeleliu = { Cord = rgb(70, 68, 52), Scrim = { rgb(98, 110, 60), rgb(150, 146, 112), rgb(80, 92, 50), rgb(126, 126, 80), rgb(176, 170, 146) } }
-- the colour of the ground the vehicle is parked on (a part's colour, or the terrain material's)
local function groundColour(root)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { workspace:FindFirstChild("Squads") }
	local hit = workspace:Raycast(root.Position + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), rp)
	if not hit then return nil end
	if hit.Instance == workspace.Terrain then
		local ok, c = pcall(function() return workspace.Terrain:GetMaterialColor(hit.Material) end)
		return ok and c or nil
	end
	return hit.Instance.Color
end
local function camoNet(u, level)
	local m = u.Model
	for _, n in { "CamoNet", "CamoBushes" } do local old = m:FindFirstChild(n); if old then old:Destroy() end end
	level = math.min(3, math.floor((level or 0) + 0.5))
	if level <= 0 then return end
	local root = m:FindFirstChild("Root"); if not root then return end
	local turret = m:FindFirstChild("Turret")
	local gun = turret and turret:FindFirstChild("Gun")
	-- what the net lies on: the vehicle's solid shapes, not the barrel, crew, aerials or thin rails
	local solid = {}
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") and q ~= root and q.Transparency < 0.9 and not (gun and q:IsDescendantOf(gun)) then
			local anc = q:FindFirstAncestorWhichIsA("Model")
			local s = q.Size
			local thin = math.min(s.X, s.Y, s.Z) < 0.1 and math.max(s.X, s.Y, s.Z) > 0.6
			if not thin and not (anc and (anc.Name:find("^Crew") or anc.Name:find("^Gunner"))) and q.Name ~= "TrackBand" then
				table.insert(solid, q)
				local l = root.CFrame:PointToObjectSpace(q.Position)
				local e = q.Size.Magnitude * 0.35
				if q.Size.Magnitude < 9 then lo = lo:Min(l - Vector3.one * e); hi = hi:Max(l + Vector3.one * e) end
			end
		end
	end
	if #solid == 0 then return end
	local hs = m:GetAttribute("HullSize") or (hi - lo)
	local HX, HZ = hs.X / 2, hs.Z / 2
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = solid
	local pal = CAMO_THEME[ZoneMap.Area] or DEFAULT_CAMO
	local NT = NET_THEME[ZoneMap.Area]
	local scrimCols = table.clone(NT and NT.Scrim or pal.Leaves)
	-- blend the garnish toward the ground it's sitting on, so the vehicle melts into whatever is around it
	local gc = groundColour(root)
	if gc then for i, c in scrimCols do scrimCols[i] = c:Lerp(gc, 0.25) end end
	-- the net itself: shrink-wrapped to the hull, turret and barrel, with scrim and hanging strands (CamoWrap)
	local netCol = NT and NT.Cord or pal.Mat:Lerp(Color3.new(0, 0, 0), 0.25)
	local ok, err = pcall(require(game.ServerStorage.CamoWrap).Build, m, { Level = level, Scrim = scrimCols, Cord = netCol, Seed = (u.Index or 1) * 7 + level })
	if not ok then warn("[CamoNet] " .. tostring(err)) end
end
-- upgrades bought in the factory turn into unit fields (Upgrades.Apply); re-run whenever levels change
function applyUpgrades(u)
	local frac = (u.Health or u.MaxHealth or 1) / math.max(1, u.MaxHealth or 1)
	u.MaxHealth, u.MaxSpeed, u.Power = u.BaseMaxHealth, u.BaseMaxSpeed, u.BasePower
	u.CamoMul, u.PenBonus, u.SideBonus, u.Recon, u.MechanicLv = nil, nil, nil, nil, nil
	u.AmbushBonus, u.DugInMul, u.CasemateBonus, u.LayMul = nil, nil, nil, nil
	local lv = Profiles.Levels(u.Squad.Player)
	Upg.Apply(u, lv, u.Spec and u.Spec.Type)
	-- this tank's own mastery tree
	local tid = u.Model and u.Model:GetAttribute("TankId")
	u.PenMul = nil
	if tid then require(game.ReplicatedStorage.Squads.Mastery).Apply(u, Profiles.MasteryOf(u.Squad.Player, tid)) end
	local ty = u.Spec and u.Spec.Type
	if ty == "Light" then camoBushes(u, (lv or {}).Camo or 0)
	elseif ty == "SPG" or ty == "TD" then camoNet(u, (lv or {}).SPGNets or 0)
	elseif ty == "Artillery" then camoNet(u, (lv or {}).GunPits or 0) end
	-- heavy / medium upgrades show on the tank itself (UpgradeKit: spare links, appliqué, ready rounds, periscopes)
	if ty == "Heavy" or ty == "Medium" then
		local okK, errK = pcall(function() require(game.ReplicatedStorage.Squads.UpgradeKit).Build(u.Model, ty, lv, { Weld = true }) end)
		if not okK then warn("[UpgradeKit] " .. tostring(errK)) end
	end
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
	Battle.Text(u.Pos + Vector3.new(0, 5, 0), (u.Short or "Tank") .. " #" .. u.Index .. ": " .. ((Battle.Modules.NAMES and Battle.Modules.NAMES[k]) or k):lower() .. " repaired", Color3.fromRGB(150, 235, 130))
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
	u.FpOff, u.FpHalf = hullFootprint(m, root)
	TC.Init(u)
	u.OnDestroyed = onDestroyed
	u.OnBarrel = onBarrel
	u.OnRepaired = onRepaired
	u.BaseMaxHealth, u.BaseMaxSpeed, u.BasePower = u.MaxHealth, u.MaxSpeed, u.Power
	applyUpgrades(u)
	-- (the upgrade kit welds new parts onto the hull, which quietly hands the tank's physics back to the nearest
	-- player's computer - the server drives it, so it has to own it, or it stutters and crawls)
	pcall(function() root:SetNetworkOwner(nil) end)
	return u
end
-- watchdog: anything else that rebuilds a tank's welds later (upgrades, damage, crew) gets the same fix within a second
task.spawn(function()
	while Kit.Player and Kit.Player.Parent do
		task.wait(1)
		for _, sq in squads do
			for _, u in sq.Units or {} do
				local r = u.Root
				if not u.Destroyed and r and r.Parent and not r.Anchored and r:IsDescendantOf(workspace) then
					pcall(function() if r:GetNetworkOwnershipAuto() or r:GetNetworkOwner() ~= nil then r:SetNetworkOwner(nil) end end)
				end
			end
		end
	end
end)
-- a knocked-out tank burns as a wreck, then a replacement arrives at camp
function onDestroyed(u)
	if u.Destroyed then return end
	u.Destroyed = true
	local sq = u.Squad
	-- the player was driving it himself: tell him how it died (ammo rack, crew knocked out, burned out...)
	if u.Possessed and sq and sq.Player then
		sq.Player:SetAttribute("DriveDeath", (u.DeathReason or "DESTROYED") .. "|" .. (u.Short or "Tank") .. "|" .. string.format("%.3f", os.clock()))
	end
	-- remember where it was sent, so the repaired tank heads straight back out there
	local lastOrder = (u.Group and u.Group.Kind == "Zone" and u.Group.Zone) and { Zone = u.Group.Zone, Slow = u.SlowAdvance == true } or nil
	removeFromGroup(sq, u)
	setState(u, "Destroyed")
	u.Path, u.Final, u.Speed = nil, nil, 0
	TC.Remove(u)
	Battle.Text(u.Pos + Vector3.new(0, 4, 0), (u.Short or "Tank") .. " #" .. u.Index .. " knocked out!", Color3.fromRGB(255, 80, 60))
	-- burnt-out wreck; an ammo-rack hit blows the turret off
	-- (the gun stays exactly where it was laid when she died - owner 11 Dec 2026: no random swing, a StuG's can't)
	if not u.AmmoRacked then u.Model:SetAttribute("TY", math.deg(u.TurretYaw or 0)); u.Model:SetAttribute("GP", math.deg(u.GunPitch or 0)) end
	-- (no smoking engine left on the wreck - but a thrown track stays thrown, as on an enemy wreck: it was
	--  cleared with the rest, and DamageFX rolled it back up round the wheels of a burnt-out tank, 16 Dec 2026.
	--  The repaired tank is a new model, ReviveNow, so nothing carries over)
	local thrown = u.Mods and u.Mods.Track
	if thrown then u.Mods.Track = nil end
	pcall(Battle.Modules.Clear, u)
	require(game.ServerStorage.Combat.TankDeath).Wreck(u, Battle, { AmmoRack = u.AmmoRacked, Dir = u.LastHitDir })
	u.Model:SetAttribute("Destroyed", true)
	-- every 5th loss on this front brings the lighter enemy tanks back in for more Supplies
	do
		local ok, EA = pcall(require, script.Parent.EnemyArmor)
		if ok and EA and EA.PlayerTankLost and not (ZoneMap.Def and ZoneMap.Def.Tutorial) then EA.PlayerTankLost() end
	end
	-- repairs at the beachhead take longer the heavier the tank (the tutorial teaches the 20 s of a light tank)
	local REPAIR = { Light = 20, Medium = 30, Heavy = 45, SPG = 30, TD = 30, Artillery = 35 }
	local delay = REPAIR[u.Spec and u.Spec.Type or ""] or 30
	-- where it was lost (the point it was sent to, or the one it died in) - Auto mode steers away from a meat grinder
	do
		local t = os.clock()
		local z = (lastOrder and lastOrder.Zone) or (u.Pos and ZoneMap.ZoneAt(u.Pos)) or 0
		sq.ZoneLoss = sq.ZoneLoss or {}
		if z and z > 0 then sq.ZoneLoss[z] = sq.ZoneLoss[z] or {}; table.insert(sq.ZoneLoss[z], t) end
		-- a run of losses: each tank lost lately adds to the repair. Slice 2a (owner, 5 Dec 2026): +4 s per tank
		-- lost anywhere in the last 90 s, up to +16 s (it was +8 s per loss in 120 s, up to +40 s: a bad front
		-- snowballed into minute-long repairs). Workspace CampSliceOff (all of slice 2a) or CampPenaltyOff (this
		-- part only) = true brings the old penalty back (A/B).
		local campOld = workspace:GetAttribute("CampSliceOff") == true or workspace:GetAttribute("CampPenaltyOff") == true
		sq.RecentLoss = sq.RecentLoss or {}
		local keep = {}
		for _, lt in sq.RecentLoss do if t - lt < 120 then table.insert(keep, lt) end end
		sq.RecentLoss = keep
		if campOld then
			delay += math.min(40, 8 * #keep)
		else
			local n = 0
			for _, lt in keep do if t - lt < 90 then n += 1 end end
			delay += math.min(16, 4 * n)
		end
		table.insert(sq.RecentLoss, t)
	end
	-- the Mechanic Crews upgrade (Main): -15% per level
	delay *= (u.KORepairMul or 1)
	-- the Pacific tutorial: a short wait whatever the tank (no penalty for a run of losses) - it's there to show
	-- that a knocked-out tank comes back, not to make a new commander sit and wait
	if ZoneMap.Def and ZoneMap.Def.Tutorial then delay = 8 end
	u.Model:SetAttribute("RepairUntil", workspace:GetServerTimeNow() + delay)
	-- (kept on the unit, so the admin's "repair & heal all" can bring it back at once - see Kit.ReviveAll)
	local revived = false
	u.ReviveNow = function()
		if revived then return end
		revived = true
		if not sq.Player.Parent or squads[sq.Player] ~= sq then return end
		if sq.Units[u.Index] ~= u then return end
		if not slotTemplate(sq.Player, ZoneMap.Def.Player, u.Index) then sq.Units[u.Index] = nil; u.Model:Destroy() return end
		local wreck = u.Model
		local spot = ASSEMBLY.Position - Vector3.new(0, ASSEMBLY.Size.Y / 2, 0) + Vector3.new((u.Index - 3.5) * 5, 0, 8)
		local g = groundAt(spot.X, spot.Z, spot.Y + 1) or spot
		local nu = newUnit(sq, u.Index, g, 0)
		nu.State = "InCamp"; nu.Model:SetAttribute("State", "InCamp")
		sq.Units[u.Index] = nu
		wreck:Destroy()
		-- back to its last order (if that point can still be ordered); otherwise it waits at camp
		-- (in Auto mode the platoon logic gathers it up with the others instead)
		if lastOrder and not sq.Player:GetAttribute("AutoMode") and ZoneMap.Data.Zones[lastOrder.Zone] and ZoneMap.CanOrder(lastOrder.Zone, "Allied") then
			-- (but not alone into a point the enemy still holds: if the rest of the platoon has gone elsewhere, it
			-- regroups at camp and waits for orders - one fresh tank rolling back into the guns that killed it is the
			-- same loss again. With no other tank alive, or on the tutorial, it goes back as before)
			local others, company = 0, false
			for _, o in sq.Units do
				if o ~= nu and not o.Destroyed then
					others += 1
					if o.Group and o.Group.Kind == "Zone" and o.Group.Zone == lastOrder.Zone then company = true end
				end
			end
			local held = ZoneMap.Owner(lastOrder.Zone) == "Allied"
			if held or company or others == 0 or (ZoneMap.Def and ZoneMap.Def.Tutorial) then
				nu.SlowAdvance = lastOrder.Slow; nu.Model:SetAttribute("Slow", lastOrder.Slow)
				moveUnits(sq, { nu }, "Zone", lastOrder.Zone)
			else
				local zd = ZoneMap.Data.Zones[lastOrder.Zone]
				sq.Player:SetAttribute("TargetFeedback", (nu.Short or "Tank") .. " #" .. u.Index .. " repaired - waiting at camp: " .. TextCase.upper((zd and zd.name) or "that point") .. " is still enemy-held and the platoon has moved on.|" .. tostring(os.clock()))
			end
		end
		Kit.Respawned:Fire(u.Index)
	end
	task.delay(delay, function() u.ReviveNow() end)
end
-- every knocked-out tank of the platoon repaired and back at camp now (admin)
Kit.ReviveAll = function()
	local n = 0
	for _, sq in squads do
		for _, u in sq.Units do
			if u.Destroyed and u.ReviveNow then
				local ok = pcall(u.ReviveNow)
				if ok then n += 1 end
			end
		end
	end
	return n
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
	-- (far enough back that the formation's lead tank isn't parked against the player's heels)
	local behind = base - look * 24
	-- one tank per filled slot (an empty slot fields nothing)
	local filled = {}
	for i = 1, UNIT_COUNT do if slotTemplate(player, ZoneMap.Def.Player, i) then table.insert(filled, i) end end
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
local proxyOf = setmetatable({}, { __mode = "k" })
local EAmod
local PFC = { Brake = BRAKE, Turn = TURN_RATE, FDeg = math.rad(75), Floor = 0.1, Feel = true, Ray = rayParams, SkipRev = true, Key = "P" }
-- (the stuck watchdog's escalation - Combat.Unstick, 13 Dec 2026)
local Unstick = require(game.ServerStorage.Combat.Unstick)
Unstick.Init({ Blockers = blockers, Overlap = footprintsOverlap, IsOpen = isOpen, Ground = groundAt, NoGo = noGo, SegClear = segmentClear, Ray = rayParams, Bank = function(p) return inBank(p) or pitIn(p) ~= nil end })
local function drive(u, dt: number)
	if u.Destroyed then return end
	local look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	-- (no driver in his seat: nobody to drive it until someone climbs across)
	local immobile = (u.ImmobileUntil and os.clock() < u.ImmobileUntil) or Battle.Modules.Immobile(u) or not Battle.Crew.Has(u, "D")
	if u.ImmobileUntil and os.clock() >= u.ImmobileUntil then u.ImmobileUntil = nil; u.Model:SetAttribute("Immobile", false) end
	local now = os.clock()
	-- the player is at the controls: no route, no AI shunting - his throttle and steering (below)
	if u.Possessed then
		u.Path = nil; u.Final = nil; u.RescueTo = nil; u.ReverseUntil = nil; u.Arrived = true
		u.WantHullYaw = nil; u.ThreatYaw = nil; u.GhostUntil = nil; u.SqueezeUntil = nil; u.LaneBlocker = nil
	end
	-- last-resort watchdog: 12 s without getting any closer to where it's going (every other trick has failed):
	-- glide a few studs on toward the next point, onto open ground, and plan again from there.
	if u.Final and not u.Arrived and not immobile and not u.RescueTo then
		local dg = flat(u.Final - u.Pos).Magnitude
		if u.NavFinal ~= u.Final or not u.NavBest or dg < u.NavBest - 2 then
			u.NavFinal = u.Final; u.NavBest = dg; u.NavBestT = now
		elseif now - u.NavBestT > 12 then
			u.NavBest = dg; u.NavBestT = now   -- (Stuck12s: counted in Unstick.Fire)
			-- (near its slot: park; not a lone tank's clicked point / crater seat)
			local g = u.Group
			if dg < 8 and g and g.Kind == "Zone" and g.Claim and g.Claim[u] and g.Slots and (#g.Slots > 1 or not g.Point) and not u.HDSeat and not u.MakingWay then
				u.Arrived = true; u.Path = nil; TankNav.Count("NearPark")
			else
				-- (Combat.Unstick: glide to open ground, never into a hull, wall or pit)
				u.RescueTo = Unstick.Fire(u, (u.Path and u.Path[1]) or u.Final, now)
				if not u.RescueTo and not u.Arrived then u.ForcePFS = true; u.Path = nil; plan(u) end
			end
		end
	elseif u.Arrived then
		u.NavBest = nil
	end
	if u.RescueTo and immobile then u.RescueTo = nil end   -- (knocked immobile mid-glide: it stops - EH L3)
	if u.RescueTo then
		local d = flat(u.RescueTo - u.Pos)
		if d.Magnitude < 0.4 then
			u.RescueTo = nil; u.Speed = 0; u.ForcePFS = true; u.Path = nil; plan(u)
		else
			u.Speed = 0
			u.Pos += d.Unit * math.min(d.Magnitude, 4 * dt) + Vector3.new(0, (u.RescueTo.Y - u.Pos.Y) * math.min(1, dt * 6), 0)
			u.AP.Position = u.Pos
			return
		end
	end
	-- ---- making way: a friendly tank wants through the spot this one is parked on ----
	-- (the parked tank pulls aside off the other's line - not the other driving round it, or the two shoving at
	--  each other - waits there until it has gone past, then goes back to where it was)
	if u.MakingWay then
		local mw = u.MakingWay
		local a = mw.For
		local past = a and a.Pos and (flat(a.Pos - mw.From):Dot(mw.Dir) > flat(mw.Home - mw.From):Dot(mw.Dir) + 9)
		local gone = (not a) or a.Destroyed or not a.Pos or a.Arrived or past or now > mw.Until
		if gone and (u.Arrived or not u.Path) then
			-- (back to where it was parked: a tank with no goal of its own - the player has just climbed out of it -
			--  takes its old spot as its goal, so it has somewhere to plan to; one the group has sent on keeps that)
			if not u.Final then u.Final = mw.Home; u.FinalYaw = mw.HomeYaw end
			u.MakingWay = nil; u.Arrived = false; u.Path = nil; plan(u)
		end
	elseif not u.Possessed and not immobile and u.Arrived and math.abs(u.Speed or 0) < 0.3 and now > (u.NextMakeWay or 0) then
		for _, a in allUnits do
			if a ~= u and a.LaneBlocker == u and not a.Destroyed and a.Pos and a.Side == u.Side then
				local alook = Vector3.new(-math.sin(a.Yaw), 0, -math.cos(a.Yaw))
				local aright = alook:Cross(Vector3.yAxis)
				local side = flat(u.Pos - a.Pos):Dot(aright) >= 0 and 1 or -1
				for _, try in { { side, 7 }, { side, 9.5 }, { -side, 7 }, { -side, 9.5 }, { side, 12 } } do
					local p = u.Pos + aright * try[1] * try[2] + alook * 1.5
					local g = groundAt(p.X, p.Z, u.Pos.Y)
					if g and math.abs(g.Y - u.Pos.Y) < 2.5 and isOpen(g, u.Yaw) and segmentClear(u.Pos, g) then
						local free = true
						for _, o in blockers do if o ~= u and o.Pos and footprintsOverlap(g, u.Yaw, o.Pos, o.Yaw, 0.5, u, o) then free = false break end end
						-- (clear of the lane the other one is coming down)
						if free and math.abs(flat(g - a.Pos):Dot(aright)) > 5.5 then
							u.MakingWay = { For = a, Until = now + 12, From = a.Pos, Dir = alook, Home = u.Pos, HomeYaw = u.Yaw }
							u.Path = { g }; u.Arrived = false
							u.NextMakeWay = now + 4
							break
						end
					end
				end
				if u.MakingWay then break end
			end
		end
		if not u.MakingWay then u.NextMakeWay = now + 0.5 end
	end
	local path = u.Path
	local target = path and path[1]
	local vt = 0
	if u.ReverseUntil and now < u.ReverseUntil then
		vt = -3.5
	elseif target and not u.Arrived then
		-- (Combat.PathFollow, pathfinding Phase 1: points passed are dropped; NavSmoothOff = the old 3-stud drop)
		local remain = PathFollow.Advance(u, path)
		-- the spot it's heading for is taken (a wreck in it, a tank parked there): pick the nearest free one
		if u.Final and remain < 14 and now > (u.SlotCheckT or 0) then
			u.SlotCheckT = now + 0.8
			local taken = false
			for _, o in blockers do
				-- (a mate only once it has arrived - one waiting its turn on the way isn't parked there)
				if o ~= u and o.Pos and (o.Destroyed or (o.Speed or 0) < 0.3 and (o.Arrived or o.Index == math.huge)) and footprintsOverlap(u.Final, u.FinalYaw or u.Yaw, o.Pos, o.Yaw or 0, 0.4, u, o) then taken = true break end
			end
			if taken then
				local used, uy = {}, {}
				for _, o in blockers do if o ~= u and o.Pos and flat(o.Pos - u.Final).Magnitude < 30 then table.insert(used, o.Pos); table.insert(uy, o.Yaw or 0) end end
				for k, s in u.Group and u.Group.Slots or {} do if flat(s - u.Final).Magnitude > 0.5 then table.insert(used, s); table.insert(uy, (u.Group.Yaws or {})[k] or 0) end end   -- (and mates' slots)
				local z = u.Group and u.Group.Kind == "Zone" and u.Group.Zone or nil
				local spot = findOpen(u.Final, used, u.FinalYaw, z, uy, z)
				if spot == u.Final then spot = findOpen(u.Final, used, u.FinalYaw, z, uy) end   -- (no room off the banks)
				if flat(spot - u.Final).Magnitude > 1.5 then
					local g = u.Group
					local si = g and g.Claim and g.Claim[u]
					if si and g.Slots then g.Slots[si] = spot end
					setFinal(u, spot, u.FinalYaw or u.Yaw)
					return
				end
			end
		end
		if u.PathPartial and remain < 3 and u.Final and flat(u.Final - u.Pos).Magnitude > 6 and not u.Planning and now > (u.NextPartialPlan or 0) then
			-- the end of a partial route, short of the goal: plan the rest from here (at most every 3 s)
			u.PathPartial = false; u.ForcePFS = true; u.NextPartialPlan = now + 3; plan(u)
		elseif remain < (u.HDSeat and CraterUse.SEAT_ARRIVE or 1.0) and u.Speed < 1.5 then
			u.Arrived = true; u.Path = nil
		else
			-- (PathFollow.Step: look-ahead steering, wall feelers, reverse legs, the speed with every corner ahead)
			local top = ((u.SlowAdvance and u.State ~= "Returning") and math.min(SLOW_SPEED, u.MaxSpeed or MAX_SPEED) or (u.MaxSpeed or MAX_SPEED)) * Battle.Modules.SpeedMul(u) * GroundSys.Mul(u)
		-- (into a dug pit at a crawl from 30 studs out: at full speed it overran the lead-in, swung wide onto the wall)
		if u.PitLeg and u.Final and flat(u.Final - u.Pos).Magnitude < 30 then top = math.min(top, 6) end
			local desired, err, steer
			local gh0 = u.GhostUntil
			desired, err, steer, vt = PathFollow.Step(u, dt, path, remain, top, PFC)
			-- (3rd wedge: no wall ghosting now: re-plan)
			if u.GhostUntil ~= gh0 and not u.Planning then u.ForcePFS = true; u.Path = nil; TankNav.Count("WedgeReplan"); plan(u) end
			-- stuck: wants to drive, roughly facing the way, but not getting anywhere
			if u.StuckAt and flat(u.Pos - u.StuckAt).Magnitude > 10 then u.StuckCount = 0; u.StuckAt = nil end
			if math.abs(err) < math.rad(35) and u.Speed < 0.6 and not u.SteerRev and steer ~= "back" and (not (u.Yielding or u.LaneBlocker) or now < (u.UnForceUntil or 0)) and not (u.HaltUntil and now < u.HaltUntil) then
				u.StuckT = (u.StuckT or 0) + dt
				if u.StuckT > 1.0 and remain < 4 then
					-- pinned a stud or two short of the slot by a prop: that's close enough
					u.StuckT = 0; u.Arrived = true; u.Path = nil
				elseif u.StuckT > 1.0 then
					markBlocked(u, u.Pos + look * 4.5)
					u.StuckT = 0; u.ReverseUntil = now + 0.9; u.ForcePFS = true; u.Path = nil
					u.StuckCount = (u.StuckCount or 0) + 1
					u.StuckAt = u.StuckAt or u.Pos
					-- (wedged twice: Unstick's watchdog frees it, never through a wall - 13 Dec)
					if u.StuckCount >= 2 then u.StuckCount = 0; u.ReverseUntil = nil; TankNav.Count("PlatoonStuck2") end
					plan(u)
				end
			else
				u.StuckT = 0
			end
			-- road courtesy: brake for any tank in the lane ahead, match a leader's speed, and give way
			-- (while swinging through a sharp turn, the lane that matters is the one we're turning into)
			local lk = math.abs(err) > math.rad(35) and Vector3.new(-math.sin(desired), 0, -math.cos(desired)) or look
			local right = lk:Cross(Vector3.yAxis)
			if not u.Yielding then u.YieldSince = nil end
			u.Yielding = nil; u.LaneBlocker = nil
			local squeezing = u.SqueezeUntil and now < u.SqueezeUntil
			for _, o in blockers do
				if o ~= u and o.Pos and not squeezing then
					local d = flat(o.Pos - u.Pos)
					local fwd, lat = d:Dot(lk), math.abs(d:Dot(right))
					local olook = Vector3.new(-math.sin(o.Yaw), 0, -math.cos(o.Yaw))
					local lane = 4.6 + math.abs(olook:Dot(right)) * 1.4   -- a crossing hull is wider across our lane
					-- a parked tank well beyond where we stop doesn't matter
					local beyond = o.Speed < 0.3 and remain < fwd - 6.5
					if fwd > 0 and fwd < 18 and lat < lane and not beyond then
						-- nose-to-tail distance (a long hull reaches further forward / back than the standard one)
						local uo, uh = fpOf(u)
						local oo, oh = fpOf(o)
						local same = o.Speed > 0.3 and olook:Dot(lk) > 0.5
						-- (1b: a mate ahead in the same lane is followed at PathFollow.FILE_GAP, 12 studs nose to nose; also one
						--  stopped on its way - a wedged leader needs room to back out, P1 13 Dec)
						local gap = fwd - ((o.Side == u.Side and PathFollow.On() and (same or o.Path and not o.Arrived)) and PathFollow.FILE_GAP - 1.2 or 7.4) - math.max(0, (uh - uo) - TANK_HALF) - math.max(0, (oh + oo) - TANK_HALF)
						local allow = math.sqrt(2 * BRAKE * 0.6 * math.max(gap - 1.2, 0)) + (same and o.Speed * 0.9 or 0)
						vt = math.min(vt, allow)
						-- a parked (or waiting) tank sits in our lane short of where we're going: plan to go round it
						-- (a mate stopped for a short halt to fire is about to move on: wait, don't plan round it)
						if o.Speed < 0.3 and allow < 1 and remain > fwd + 3 and not (o.HaltUntil and now < o.HaltUntil) then u.LaneBlocker = o end
					end
					-- give way: two moving tanks about to meet - the higher number waits for the lower (and for a mate
					-- setting off close by: one at a time turns round, P2 13 Dec)
					if (o.Speed > 0.8 or o.Side == u.Side and o.Path and not o.Arrived and d.Magnitude < 12) and not o.Destroyed and o.Index < u.Index and fwd > -3 and d.Magnitude < 16 and now > (u.NoYieldUntil or 0) then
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
		-- (not out of a crater seat: shunting rocked the hull up the wall, nose down - Tester fix 11 Dec 2026)
		local want = u.WantHullYaw or (u.AngleHull and not (u.HDSeat and u.Final and flat(u.Pos - u.Final).Magnitude < 1) and u.ThreatYaw)
		local sv = want and not immobile and not u.ReverseUntil and Steer.Shuffle(u, want, now)
		if sv then vt = sv; u.Yaw += Steer.Turn(wrap(want - u.Yaw), u.Speed, TURN_RATE * 0.7, dt) else u.Shuffling = nil end
	end
	-- short halt to fire (AUTO Tactics): a tank on the move with a target its gun can hurt stops for a couple of
	-- seconds, fires from the halt, then drives on. (The no-progress watchdog doesn't count the halt.)
	if TacOK and Tactics.Halting(u, now, dt) then
		vt = 0
		-- (a casemate gun - SU-76M, StuG - brings the gun round by swinging the hull, as it does when parked)
		local want = u.Casemate and u.WantHullYaw
		local sv = want and not immobile and Steer.Shuffle(u, want, now)
		if sv then vt = sv; u.Yaw += Steer.Turn(wrap(want - u.Yaw), u.Speed, TURN_RATE * 0.7, dt) else u.Shuffling = nil end
		if u.NavBestT then u.NavBestT += dt end
	end
	u.PivotD, u.PivotYaw0 = nil, nil
	if u.Possessed then
		-- W/S throttle, A/D steering. Rolling, the turn is an arc that widens with speed. Stopped, A/D is a pivot
		-- turn on the locked inner track (a neutral turn where the real tank had one). Reverse gear is slow, as it was.
		-- (It used to creep forward to turn, so a hull with its nose on a fence or wall could not turn at all.)
		local thr, st = u.PThrottle or 0, u.PSteer or 0
		if now - (u.PInputT or 0) > 0.6 then thr, st = 0, 0 end      -- lost the input stream: stop
		local top = (u.MaxSpeed or MAX_SPEED) * Battle.Modules.SpeedMul(u) * GroundSys.Mul(u)
		if thr > 0 then vt = thr * top elseif thr < 0 then vt = thr * top * 0.32 else vt = 0 end
		local tid = u.Model:GetAttribute("TankId") or ""
		local sk = SteerKinds.Of(tid)
		local gmul, kind = 1, sk.Kind
		if st ~= 0 then gmul, kind = SteerKinds.Ground(tid, sk.Kind, GroundSys.SteerGround(u)) end
		local base = math.min(1, GroundSys.Mul(u) + 0.25)
		local pivot = st ~= 0 and math.abs(thr) < 0.05
		if pivot then vt = 0 end
		-- (no turn on the spot: A/D alone creeps forward round the tightest circle)
		if pivot and kind == "none" then vt = SteerKinds.CRAWL * Battle.Modules.SpeedMul(u) * base * gmul; pivot = false end
		if pivot and not immobile and math.abs(u.Speed) < 0.8 then
			local neutral = kind == "neutral"
			local rate = math.rad(sk.Deg) * Battle.Modules.SpeedMul(u) * base * gmul
			local yaw0 = u.Yaw
			local yaw1 = wrap(yaw0 - st * rate * dt)
			local p1 = u.Pos
			local old, w = hullIn(u, u.Pos, yaw0)
			if not neutral then
				-- the inner track locked: the hull swings round that track's middle (D turns right - the right track)
				local off = fpOf(u)
				local l0 = Vector3.new(-math.sin(yaw0), 0, -math.cos(yaw0))
				local r0 = Vector3.new(math.cos(yaw0), 0, -math.sin(yaw0))
				local l1 = Vector3.new(-math.sin(yaw1), 0, -math.cos(yaw1))
				local r1 = Vector3.new(math.cos(yaw1), 0, -math.sin(yaw1))
				local hw = (w / 2 - 0.35) * (st > 0 and 1 or -1)
				local c = u.Pos - l0 * off + r0 * hw
				p1 = c - r1 * hw + l1 * off
				p1 = Vector3.new(p1.X, u.Pos.Y, p1.Z)
			end
			-- (never swing into something solid it isn't already touching: a hull nosed into a fence can still turn
			--  away from the post it is on)
			-- (nor grind deeper into one it is touching: no point of the hull that was clear of a part may swing into
			--  it - Play 15 Dec, a hull pivoting off the camp crates swung its tail into them)
			local ok = true
			local pts0, pts1 = hullPts(u, u.Pos, yaw0, w), hullPts(u, p1, yaw1, w)
			for q in hullIn(u, p1, yaw1) do
				if not old[q] then ok = false break end
				for i, pt in pts1 do if inPart(q, pt) and not inPart(q, pts0[i]) then ok = false break end end
				if not ok then break end
			end
			if not ok then Unstick.Why(u, "pivot") end
			if ok then u.PivotYaw0 = yaw0; u.Yaw = yaw1; u.PivotD = p1 - u.Pos end
		elseif not immobile and st ~= 0 then
			-- (rolling, the arc: a controlled differential's never tighter than its fixed radius - forward or back)
			local spd = math.abs(u.Speed)
			local rmin = kind == "none" and (sk.R or SteerKinds.DEFAULT_R) or Steer.R_MIN
			local rate = math.min(TURN_RATE * 0.6, spd / math.max(rmin, spd * 0.55))
			u.Yaw = wrap(u.Yaw - st * rate * dt)
		end
	end
	local forced = Steer.Forced(u)
	if forced and u.Path and not u.Arrived then vt = forced * Steer.CREEP * 1.2 end
	-- (an immobile hull - track off, no driver - asks for nothing: Steer.Track used to read its wish as a wedge and shunt it)
	if immobile then vt = 0 end
	u.SteerLastVt = vt
	if u.Speed < vt then u.Speed = math.min(vt, u.Speed + ACCEL * dt) else u.Speed = math.max(vt, u.Speed - BRAKE * dt) end
	look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local ghost = false   -- (no wall-ghost, whoever sets GhostUntil - Steer's WedgeGhost too: walls always stop a tank)
	-- walls / solid props in the direction of travel stop the tank
	if math.abs(u.Speed) > 0.05 and not ghost then
		local dir = u.Speed >= 0 and look or -look
		local yawCF = CFrame.new(u.Pos + Vector3.new(0, 2.1, 0)) * CFrame.Angles(0, u.Yaw, 0)
		-- (tall enough to meet a wreck's gun barrel or a beam at turret height, not just the hull's lower half)
		-- (WallCheck looks through plants, tree crowns and high overhangs that don't collide; TankNoGo still stops it)
		local r = WallCheck.Cast(yawCF, Vector3.new(3.6, 3, 0.4), dir * (4.6 + math.abs(u.Speed) * dt), rayParams, u.Pos.Y + 2.8)
		-- (the ground itself is never a wall: a box swept over dunes and dips touches the terrain with odd
		--  sideways normals, which stopped tanks at the lip of every dip; too-steep ground is caught by the
		--  step / drop check below)
		-- (something low enough to climb - a kerb, a log, a heap of sandbags - is not a wall: the tracks go over it)
		-- (low against the field, not the hull: a tank backing up a dug pit's ramp is 1.5 under it, and a 0.6 heap
		--  at the ramp's head stopped it - Play 14 Dec)
		-- (and down in a crater's bowl the same: the field, not the hull, or every lump of rubble at the lip was a
		--  wall to a hull a stud below it - Tester v2503, a T26E4 in a shell hole by the Hedgerow Lane rubble)
		local pk = r and (GroundSys.InPit(u.Pos.X, u.Pos.Z) or GroundSys.InCrater(u.Pos.X, u.Pos.Z))
		local refY = pk and math.max(u.Pos.Y, pk.Y) or u.Pos.Y
		local low = r and r.Instance:IsA("BasePart") and (r.Instance.Position.Y + r.Instance.Size.Y / 2 - refY) < STEP_PART and r.Instance.Size.Y < 2.5
		if r and not low and math.abs(r.Normal.Y) < 0.5 and not r.Instance:IsA("Terrain") then u.Speed = 0; Unstick.Why(u, "wall") end
	end
	local np = u.Pos + look * u.Speed * dt + (u.PivotD or Vector3.zero)
	-- other tanks and wrecks are solid: refuse moves that push into them, ease apart if already overlapping
	local squeeze = u.SqueezeUntil and os.clock() < u.SqueezeUntil
	local blocked = nil
	for _, o in blockers do
		if o ~= u and o.Pos then
			if footprintsOverlap(np, u.Yaw, o.Pos, o.Yaw, o.Grow, u, o) then
				-- moving deeper into it? stop
				local before = flat(u.Pos - o.Pos).Magnitude
				local after = flat(np - o.Pos).Magnitude
				-- (squeezing past lets a tank brush our own tanks, never a map wreck, a support vehicle or an enemy
				--  (Index math.huge, live or knocked out) - Exploit Hunter M2, 13 Dec 2026)
				if after <= before + 0.001 and (not squeeze or o.StaticHull or o.Hard or o.Index == math.huge) then np = u.Pos; u.Speed = 0; blocked = o; Unstick.Why(u, Unstick.Kind(o)) end
			end
		end
	end
	-- (a pivot turn into another hull: no swing either)
	if blocked and u.PivotYaw0 then u.Yaw = u.PivotYaw0; u.PivotYaw0 = nil end
	-- our gun positions: an AI-driven tank doesn't push into the pit (it detours round it like a parked hull).
	-- Never the tank the player drives. (Even while the stuck watchdog has it ghosting free of a wall: only a
	-- move deeper in is refused, so a tank can always drive out of a pit, never get trapped by one.)
	if not blocked and not u.Possessed then
		local e = KeepOut.Blocks(np, u.Pos, u.Yaw, TANK_HALF, TANK_R)
		if e then np = u.Pos; u.Speed = 0; blocked = e.Hull; Unstick.Why(u, "pit") end
	end
	for _, o in blockers do
		if (not squeeze or o.StaticHull or o.Hard or o.Index == math.huge) and o ~= u and o.Pos and footprintsOverlap(np, u.Yaw, o.Pos, o.Yaw, (o.Grow or 0) - 0.2, u, o) then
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
		-- (a friendly tank parked in the way gets a couple of seconds to pull aside first - see MakingWay; while it's
		--  moving off, wait for it rather than squeezing round)
		local friendParked = blocked.Side == u.Side and not blocked.Possessed and (blocked.Arrived or blocked.MakingWay) and blocked.Index ~= nil
		if blocked.MakingWay then u.BlockAcc = math.min(u.BlockAcc, 0.3) end
		if u.BlockAcc > (friendParked and 2.6 or 0.7) and not u.Detour then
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
						for _, o in blockers do if o ~= u and o.Pos and footprintsOverlap(g2, u.Yaw, o.Pos, o.Yaw, 0.3, u, o) then clear = false break end end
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
	local g, gh = groundBelow(np.X, np.Z, u.Pos.Y)
	-- (driving: only real no-go - buildings, the river, the void. Low cover like a sandbag wall is crossed: a tank
	--  rolls straight over it. The sandbag boxes still keep tanks from being PARKED in them.)
	local wasBad = noGoDrive(u.Pos)
	local legal = g ~= nil and (wasBad or (g.Y - u.Pos.Y > -MAX_DROP and not noGoDrive(g)))
	-- (a crack narrower than a hull is no ledge: where a ground slab's edge meets the terrain there can be a seam a
	--  fraction of a stud wide and studs deep - Tunisia's camp edge at z 104, the terrain 3.6 under the slab's edge for
	--  0.4 studs - and the one probe under the hull's middle fell into it, so the tank stopped dead there, forward and
	--  turning ("ground"), and only reverse worked. A hull spans it: with good ground 0.8-1.6 studs on both sides of
	--  the probe, along the hull or across it, the hull rides over at their mean height. A real ledge, a river bank or
	--  a hole has no good ground beyond it. Tester v2520)
	if not legal then
		local by = GroundSys.Bridge(np, u.Yaw, function(p)
			local q = groundBelow(p.X, p.Z, u.Pos.Y)
			if q and q.Y - u.Pos.Y > -MAX_DROP and q.Y - u.Pos.Y < 2.2 and not noGoDrive(q) then return q end
		end)
		if by then g = Vector3.new(np.X, by, np.Z); gh = nil; legal = true; Unstick.Why(u, "gap") end
	end
	-- (nor into a TankNoGo box from outside: a cast misses a box the hull's middle is in - RoadBank_K3, 14 Dec)
	if legal and not u.Possessed and inBank(np) and not inBank(u.Pos) then legal = false end
	-- (nor down into a dug pit over its walls: only in at the ramp's head - the walls are under MAX_DROP, 14 Dec)
	if legal and not u.Possessed and not pitIn(u.Pos) then local k, a = pitIn(np); if k and a > -k.R + 3.5 then legal = false end end
	local stepMax = (gh and not gh.Instance:IsA("Terrain")) and STEP_PART or 2.2
	-- (a step it is already under is no step: rubble that rose round the hull or lies over the crater it sank into
	--  met the probe over its own middle, so every move - forward, back, a turn on the spot - was 'a step too high'
	--  and it sat there for good. Measured where it stands the same thing is as high: drive on at the height it's at
	--  until it is out from under it. Tester v2503, T26E4 by the Hedgerow Lane rubble)
	local under = false
	if legal and not ghost and g.Y - u.Pos.Y >= stepMax and gh and not gh.Instance:IsA("Terrain") then
		local g0 = groundBelow(u.Pos.X, u.Pos.Z, u.Pos.Y)
		under = g0 ~= nil and g0.Y - u.Pos.Y >= stepMax
	end
	if legal and (ghost or under) and g.Y - u.Pos.Y >= stepMax then
		u.Pos = Vector3.new(np.X, u.Pos.Y, np.Z)
	elseif legal and g.Y - u.Pos.Y < stepMax then
		u.Pos = Vector3.new(np.X, u.Pos.Y + (g.Y - u.Pos.Y) * math.min(1, dt * 12), np.Z)
	else
		u.Speed = 0; Unstick.Why(u, legal and "step" or "ground")
		if u.PivotYaw0 then u.Yaw = u.PivotYaw0; u.PivotYaw0 = nil end
		if not legal and u.Path and not u.Arrived and os.clock() > (u.NextEdgeReplan or 0) then
			-- the route led over an edge: replan with the path-finder, which knows the no-go areas (and now
			-- this edge too)
			markBlocked(u, np + look * (vt >= 0 and 2.5 or -2.5))   -- (vt: u.Speed is already 0 here)
			u.NextEdgeReplan = os.clock() + 2; u.ForcePFS = true; u.Path = nil; plan(u)
		end
	end
	-- casemate gun (M3 GMC): parked, the whole vehicle swings round to bring the gun onto the target
	-- hull pitch from front/back ground samples
	-- the hull rides its suspension (HullRide): rests on its two tracks, pitches and rolls with the ground under
	-- them, sits back pulling away and dives braking - sprung as its real suspension was
	local lift, rideP, rideR = HullRide.Step(u, dt, rideGround, look, u.Speed)
	u.Pitch = rideP
	-- gun recoil: the hull rocks away from the line of fire and settles (damped)
	local kp, kr, shove = 0, 0, Vector3.zero
	if u.KickT0 then
		local t = os.clock() - u.KickT0
		if t < 1.2 then
			local env = (t < 0.05 and t / 0.05 or math.exp(-5.5 * (t - 0.05)) * math.cos(8.5 * (t - 0.05)))
			kp, kr = u.KickP * env, u.KickR * env
			shove = u.KickShove * math.exp(-6 * t)
		else u.KickT0 = nil end
	end
	-- (and a faint engine shudder while it drives - the real ground does the rest)
	local sp = math.min(1, math.abs(u.Speed) / 6)
	local tt = os.clock() + u.Index * 1.7
	local bobP = sp * math.sin(tt * 11.3) * 0.0015
	local bobR = sp * math.sin(tt * 8.7) * 0.0012
	shove += Vector3.new(0, lift, 0)
	local rot = CFrame.Angles(0, u.Yaw, 0) * CFrame.Angles(u.Pitch + kp + bobP, 0, kr + rideR + bobR)
	-- watch sector for the client's FOV display
	local secC = (u.Arrived and u.WatchBearing) and math.floor(math.deg(u.WatchBearing) + 0.5) or math.floor(math.deg(u.Yaw) + 0.5)
	local secW = (u.Arrived and u.WatchBearing) and math.floor(math.deg(u.WatchHalf or 1) + 0.5) or 30
	if secC ~= u.LastSecC or secW ~= u.LastSecW then u.LastSecC, u.LastSecW = secC, secW; u.Model:SetAttribute("SecC", secC); u.Model:SetAttribute("SecW", secW) end
	if DEBUG or workspace:GetAttribute("SquadDebug") then u.Model:SetAttribute("Dbg", string.format("vt=%.1f spd=%.1f path=%s plan=%s arr=%s stuck=%.1f ghost=%s final=%s yield=%s lane=%s claim=%s wp=%s", vt, u.Speed, u.Path and #u.Path or -1, tostring(u.Planning), tostring(u.Arrived), u.StuckT or 0, tostring(u.GhostUntil and os.clock() < u.GhostUntil), u.Final and string.format("%.0f,%.0f", u.Final.X, u.Final.Z) or "nil", u.Yielding and u.Yielding.Index or "-", u.LaneBlocker and u.LaneBlocker.Index or "-", (u.Group and u.Group.Claim and u.Group.Claim[u]) or "-", (u.Path and u.Path[1]) and string.format("%.0f,%.0f", u.Path[1].X, u.Path[1].Z) or "-")) end
	local sq10 = math.floor(u.Speed * 2 + 0.5) / 2
	if sq10 ~= u.LastSpdAttr then u.LastSpdAttr = sq10; u.Model:SetAttribute("Speed", sq10) end
	u.AP.Position = u.Pos + shove
	u.AO.CFrame = rot
	-- the commander rides inside (out of sight, out of the way of every ray)
	if u.Possessed and u.PHrp and u.PHrp.Parent then
		u.PHrp.CFrame = CFrame.new(u.Pos + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, u.Yaw, 0)
	end
end

-- ---------------- per-squad logic ----------------
local releaseTank, possessTank
local function updateSquad(sq)
	-- the tank he's driving is knocked out (or he's gone): he's back on foot
	if sq.Driven then
		local d = sq.Driven
		local hum = d.PChar and d.PChar:FindFirstChildOfClass("Humanoid")
		-- (the tank itself gone - swapped out in the garage, the platoon rebuilt: leave him where he is)
		if not (d.Model and d.Model.Parent) then releaseTank(sq, true)
		elseif d.Destroyed or not d.PChar or d.PChar ~= sq.Player.Character or not hum or hum.Health <= 0 then releaseTank(sq) end
	end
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
				-- (he is driving a tank: the others park off to one side of it, not 13 studs straight behind - they sat
				--  in its reverse lane and a hull nosed into the camp fence could neither back out nor turn, 14 Dec)
				local d = sq.Driven
				local dr = pl.Unit:Cross(Vector3.yAxis)
				if d then
					for _, sgn in { 1, -1 } do
						local c = d.Pos - pl.Unit * 6 + dr * 15 * sgn
						local gc = groundAt(c.X, c.Z, d.Pos.Y)
						if gc and inCamp(gc) then center = c break end
					end
				end
				local g = groundAt(center.X, center.Z, hrp.Position.Y - 2)
				if g and inCamp(g) then
					local slots, yaws = formationSlots(g, pl, #follow.Units)
					for k = #slots, 1, -1 do if not inCamp(slots[k]) then slots[k] = g end end
					-- (and no slot in the lane behind it: 24 studs back, 7.5 either side of its middle - pushed out sideways)
					if d then
						for k, s in slots do
							local rel = flat(s - d.Pos)
							local back, lat = -rel:Dot(pl.Unit), rel:Dot(dr)
							if back > -4 and back < 24 and math.abs(lat) < 7.5 then
								local sgn = lat >= 0 and 1 or -1
								for _, sg in { sgn, -sgn } do
									local q = d.Pos - pl.Unit * back + dr * (8.5 + math.abs(lat) * 0.3) * sg
									local gq = groundAt(q.X, q.Z, d.Pos.Y)
									if gq and inCamp(gq) and isOpen(gq, yaws[k] or 0) then slots[k] = gq break end
								end
							end
						end
					end
					sendGroup(follow, slots, pl, yaws)
				end
			end
		end
	elseif hrp and not pIn then
		-- you left camp: the tanks stop at the boundary rally point and wait (those sent to a point inside the camp too)
		local units = table.clone(follow.Units)
		for _, g in sq.Groups do if g.HomePoint then for _, u in g.Units do table.insert(units, u) end end end
		if #units > 0 then moveUnits(sq, units, "Rally") end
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
					for _, o in blockers do if o ~= u and o.Pos and footprintsOverlap(g, u.FinalYaw or u.Yaw, o.Pos, o.Yaw, 0.6, u, o) then clear = false break end end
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
			elseif u.State == "Moving" and not (u.Group and u.Group.Kind == "Zone" and u.Group.Claim and not u.Group.Claim[u] and not (u.Group.Arty and u.Group.Arty[u])) then setState(u, "Holding")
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
			table.insert(ownerConns, m:GetAttributeChangedSignal(Kit.A("Owner")):Connect(function()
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

-- ---------------- the player takes a tank himself (TankDriver on the client) ----------------
local function hideChar(char, on: boolean)
	for _, p in char:GetDescendants() do
		if p:IsA("BasePart") then
			if on then
				if p:GetAttribute("TkT0") == nil then p:SetAttribute("TkT0", p.Transparency); p:SetAttribute("TkC0", p.CanCollide); p:SetAttribute("TkQ0", p.CanQuery); p:SetAttribute("TkH0", p.CanTouch) end
				p.Transparency = 1; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
			elseif p:GetAttribute("TkT0") ~= nil then
				p.Transparency = p:GetAttribute("TkT0"); p.CanCollide = p:GetAttribute("TkC0"); p.CanQuery = p:GetAttribute("TkQ0"); p.CanTouch = p:GetAttribute("TkH0")
				for _, k in { "TkT0", "TkC0", "TkQ0", "TkH0" } do p:SetAttribute(k, nil) end
			end
		elseif p:IsA("Decal") then
			if on then
				if p:GetAttribute("TkT0") == nil then p:SetAttribute("TkT0", p.Transparency) end
				p.Transparency = 1
			elseif p:GetAttribute("TkT0") ~= nil then p.Transparency = p:GetAttribute("TkT0"); p:SetAttribute("TkT0", nil) end
		elseif p:IsA("BillboardGui") then
			if on then
				if p:GetAttribute("TkE0") == nil then p:SetAttribute("TkE0", p.Enabled) end
				p.Enabled = false
			elseif p:GetAttribute("TkE0") ~= nil then p.Enabled = p:GetAttribute("TkE0"); p:SetAttribute("TkE0", nil) end
		end
	end
end
releaseTank = function(sq, stay)
	local u = sq.Driven
	if not u then return end
	sq.Driven = nil
	u.Possessed = nil; u.PThrottle = 0; u.PSteer = 0; u.PAim = nil; u.PFire = nil; u.PCoax = nil
	if u.Model and u.Model.Parent then
		u.Model:SetAttribute("Driven", nil); u.Model:SetAttribute("PenHint", nil)
	end
	sq.Player:SetAttribute("Driving", nil)
	-- the commander climbs out and drops down beside the hull
	local char = u.PChar
	local hrp = u.PHrp
	u.PChar, u.PHrp = nil, nil
	if char and char.Parent then
		hideChar(char, false)
		if hrp and hrp.Parent then
			local right = Vector3.new(math.cos(u.Yaw), 0, -math.sin(u.Yaw))
			local hs = u.Model and u.Model:GetAttribute("HullSize")
			local off = ((typeof(hs) == "Vector3" and hs.X / 2) or 2.5) + 2.5
			local spot
			for _, sgn in { 1, -1 } do
				local want = u.Pos + right * off * sgn
				local g = groundAt(want.X, want.Z, u.Pos.Y)
				if g and not inBuilding(g) then spot = g break end
			end
			spot = spot or (u.Pos + Vector3.new(0, 4, 0))
			-- (closing the battle: leave him wherever the game is sending him, not back beside the old tank)
			if not stay then hrp.CFrame = CFrame.new(spot + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, u.Yaw, 0) end
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.Anchored = false
		end
	end
	if not u.Destroyed then
		-- the crew holds where he left it, watching the way it faces
		u.Path = nil; u.Final = nil; u.Arrived = true; u.Speed = 0
		u.WatchBearing = u.Yaw + (u.TurretYaw or 0); u.WatchHalf = math.rad(60)
		if inCamp(u.Pos) then moveUnits(sq, { u }, "Follow") else setState(u, "Holding") end
	end
end
possessTank = function(sq, u)
	if sq.Driven == u then return end
	releaseTank(sq)
	if not u or u.Destroyed or not u.Model or not u.Model.Parent then return end
	local char = sq.Player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then return end
	removeFromGroup(sq, u)
	sq.Driven = u
	u.Possessed = true; u.PThrottle = 0; u.PSteer = 0; u.PInputT = os.clock()
	u.Target = nil; u.ForcedTarget = nil; u.AimFor = nil
	u.PChar, u.PHrp = char, hrp
	hideChar(char, true)
	hrp.Anchored = true
	setState(u, "Holding")
	local m = u.Model
	m:SetAttribute("Driven", true)
	m:SetAttribute("Shells", table.concat(u.Shells or {}, ","))
	-- the real rounds' names for the ammo bar (PzGr 39, BR-350A, M62...)
	do
		local okC, Cat = pcall(require, game.ReplicatedStorage.Squads.TankCatalog)
		local names = {}
		for _, sh in u.Shells or {} do
			local g = okC and u.BaseGun and Cat.ShellGun(u.BaseGun, sh)
			if g and g.RoundName then table.insert(names, sh .. "=" .. g.RoundName .. "|" .. (g.RoundDesc or sh) .. "|" .. tostring(g.HEShell and 0 or g.Pen)) end
		end
		m:SetAttribute("ShellNames", table.concat(names, ";"))
		-- a second gun in the turret: its own rounds on the ammo bar ("75 mm: 1 APHE 2 HE  |  37 mm: 3 APHE 4 HE")
		local G2 = u.G2
		if G2 then
			local n2 = {}
			for _, sh in G2.Shells do
				local g = okC and Cat.ShellGun(G2.Base, sh)
				if g and g.RoundName then table.insert(n2, sh .. "=" .. g.RoundName .. "|" .. (g.RoundDesc or sh) .. "|" .. tostring(g.HEShell and 0 or g.Pen)) end
			end
			m:SetAttribute("Shells2", table.concat(G2.Shells, ","))
			m:SetAttribute("ShellNames2", table.concat(n2, ";"))
			m:SetAttribute("Gun1Cal", u.BaseGun and u.BaseGun.Cal or nil)
			m:SetAttribute("Gun2Cal", G2.Base.Cal)
			m:SetAttribute("Shell2", G2.Shell)
			m:SetAttribute("APCR2", G2.APCRLeft or 0)
			m:SetAttribute("ReloadBase2", G2.Reload)
		else
			m:SetAttribute("Shells2", nil); m:SetAttribute("ShellNames2", nil); m:SetAttribute("Gun2Cal", nil)
		end
	end
	m:SetAttribute("APCR", u.APCRLeft or 0)
	m:SetAttribute("TraverseDeg", math.deg(u.Traverse or math.rad(26)))
	m:SetAttribute("GunMinDeg", math.deg(u.GunMin or 0)); m:SetAttribute("GunMaxDeg", math.deg(u.GunMax or 0))
	m:SetAttribute("GunPen", u.BaseGun and u.BaseGun.Pen or 0)
	m:SetAttribute("ReloadBase", u.Reload or 8)
	m:SetAttribute("MaxSpeedStat", u.MaxSpeed or MAX_SPEED)
	if u.Casemate then
		m:SetAttribute("CasemateDeg", math.deg(u.Casemate + (u.CasemateBonus or 0)))
		-- (each way, for an arc that isn't symmetric: the HUD reads "arc 5° L / 11° R" - GunLimits, 16 Dec 2026)
		local l, r = TC.ArcLR(u)
		m:SetAttribute("CasemateLDeg", math.deg(l)); m:SetAttribute("CasemateRDeg", math.deg(r))
	end
	-- a gun that can fire indirect (howitzers, rocket launchers, the dual-role SPGs): the player's artillery
	-- mode (TankDriver, Q) - its range band and fall-of-shot scatter
	local I = u.BaseGun and u.BaseGun.Indirect
	if I then
		m:SetAttribute("IndirectMin", I.Min or 30)
		m:SetAttribute("IndirectMax", (I.Max or 300) * (u.ArtyRangeMul or 1))
		m:SetAttribute("IndirectSpread", (I.Spread or 0.035) * (u.AimMul or 1) * (u.ArtySpreadMul or 1))
		m:SetAttribute("IndirectOnly", (I.NoDirect == true and not u.G2) or nil)
	else
		m:SetAttribute("IndirectOnly", nil)
		m:SetAttribute("IndirectMin", nil); m:SetAttribute("IndirectMax", nil); m:SetAttribute("IndirectSpread", nil)
	end
	u.PArty = nil
	sq.Player:SetAttribute("Driving", u.Index)
end
local TankInput = game.ReplicatedStorage.Squads:WaitForChild("TankInput")
Kit.Bind(TankInput.OnServerEvent, function(player: Player, thr, st, aim, coax, arty)
	if not Kit.IsMember(player) then return end
	local sq = squads[player]
	local u = sq and sq.Driven
	if not u or u.Destroyed then return end
	if typeof(thr) == "number" and thr == thr then u.PThrottle = math.clamp(thr, -1, 1) end
	if typeof(st) == "number" and st == st then u.PSteer = math.clamp(st, -1, 1) end
	if typeof(aim) == "Vector3" and aim.X == aim.X and (aim - u.Pos).Magnitude < 3000 then u.PAim = aim end
	u.PCoax = coax == true or nil
	-- artillery mode: `aim` is then the spot to drop the round on (ground, from the overhead view)
	u.PArty = (arty == true and u.BaseGun and u.BaseGun.Indirect) and true or nil
	u.PInputT = os.clock()
end)
-- AUTO mode and its holds (the first point, the ford, the bound, the route check, capture from cover, autoStep,
-- the Studio hooks HoldTest / FlankTest): SessionKit.SquadAuto (moved out unchanged on 14 Dec 2026, script size)
local SquadAuto = require(script.Parent.SquadAuto)
local endBound, clearHold = SquadAuto.endBound, SquadAuto.clearHold

Kit.Bind(Command.OnServerEvent, function(player: Player, action, a, b, c, d)
	if not Kit.IsMember(player) then return end
	local sq = squads[player]
	if not sq or typeof(action) ~= "string" then return end
	-- (orders re-plan and repaint routes: at most 5 a second per player, burst 8, the rest dropped - Exploit Hunter 12 Dec;
	--  Scrap and Drive too: one Scrap can run up to 18 path-finder sums - EH M1 / L3, 13 Dec)
	if action == "Order" or action == "MoveTo" or action == "Return" or action == "Scrap" or action == "Drive" then
		local now = os.clock()
		sq.OrdB = math.min(8, (sq.OrdB or 8) + (now - (sq.OrdT or now)) * 5); sq.OrdT = now
		if sq.OrdB < 1 then return end
		sq.OrdB -= 1
	end
	-- AUTO mode: on / off (only if unlocked); a manual order pauses it for a little while
	if action == "Auto" then
		if a == true and not player:GetAttribute("AutoAllowed") then return end
		-- (not before the tutorial's ambush is over: in the playtests AUTO pressed early captured the island by
		--  itself and carried the player off to Leningrad with the tutorial on step 2)
		if a == true and ZoneMap.Def and ZoneMap.Def.Tutorial and not player:GetAttribute("Tut_Ambush") and not player:GetAttribute("Tut_Done") then
			player:SetAttribute("TargetFeedback", "AUTO unlocks after the ambush - give your first orders yourself.|" .. tostring(os.clock()))
			return
		end
		-- (AUTO off ends its first-point hold; a capture made while it's off doesn't start one later)
		if a ~= true then clearHold(sq, nil, nil, "AUTO off"); endBound(sq, "AUTO off"); sq.HoldWatch = nil; sq.TargetLeft = nil; AutoLate.Stop(sq, "AUTO off") end
		player:SetAttribute("AutoMode", a == true)
		if a ~= true then player:SetAttribute("AutoStatus", nil) end
		sq.AutoPauseUntil = 0
		return
	end
	-- taking a tank yourself (a = its index; nil / 0 = climb out)
	if action == "Drive" then
		local u = typeof(a) == "number" and sq.Units[a] or nil
		if u and not u.Destroyed then possessTank(sq, u) else releaseTank(sq) end
		return
	elseif action == "TFire" then
		if sq.Driven then sq.Driven.PFire = true end
		return
	elseif action == "TShell2" then
		-- the turret's second gun: its own loader swaps its round
		local u = sq.Driven
		local G2 = u and u.G2
		if G2 and typeof(a) == "string" and table.find(G2.Shells, a) and G2.Shell ~= a then
			if a == "APCR" and (G2.APCRLeft or 0) <= 0 then u.Model:SetAttribute("GunMsg", "No APCR left - restock at the base camp|" .. os.clock()) return end
			TC.UseShell2(u, a)
			local now = os.clock()
			local reload = G2.Reload * (u.ReloadMul or 1) * Battle.Crew.ReloadMul(u)
			G2.Ready = now + reload
			u.Model:SetAttribute("ReloadEnd2", workspace:GetServerTimeNow() + reload)
		end
		return
	elseif action == "TShell" then
		local u = sq.Driven
		if u and typeof(a) == "string" and u.Shells and table.find(u.Shells, a) then
			if a == "APCR" and (u.APCRLeft or 0) <= 0 then u.Model:SetAttribute("GunMsg", "No APCR left - restock at the base camp|" .. os.clock()) return end
			if u.Shell ~= a then
				TC.UseShell(u, a)
				-- the loader swaps the round in the breech: a fresh reload
				local now = os.clock()
				local reload = u.Reload * (u.ReloadMul or 1) * Battle.Crew.ReloadMul(u)
				u.CannonReady = now + reload
				u.Model:SetAttribute("ReloadEnd", workspace:GetServerTimeNow() + reload)
			end
		end
		return
	end
	-- a manual order holds just the tanks it went to out of AUTO for a little while, so the order sticks; the rest of
	-- the platoon carries on under AUTO, and AUTO itself stays on (it only changes from its own button: one button,
	-- one action, 5 Dec 2026). (It used to pause AUTO for the whole platoon for 25 s with the button still reading ON.)
	-- an order to a zone that can't be ordered yet (not held, and no held zone next to it) is refused out loud, and
	-- before it touches AUTO's hold (11 Dec: it was dropped silently, after already pausing AUTO for those tanks).
	-- SquadClient refuses it first with the same words; this covers a zone lost between the click and the server.
	if (action == "Order" or action == "MoveTo") and typeof(a) == "number" and ZoneMap.Data.Zones[a]
		and not ZoneMap.Data.Zones[a].home and not ZoneMap.CanOrder(a, "Allied") then
		local zn = ZoneMap.Data.Zones[a].name
		player:SetAttribute("TargetFeedback", "Can't reach " .. TextCase.upper((zn and zn ~= "") and zn or "that zone") .. ": take a neighbouring zone first.|" .. tostring(os.clock()))
		return
	end
	if action == "Order" or action == "MoveTo" or action == "Return" then
		local ids = action == "Return" and a or b
		local held = os.clock() + 25
		for _, u in pickUnits(sq, ids) do u.AutoHoldUntil = held end
		-- (a manual order always wins: it ends AUTO's first-point hold at once)
		clearHold(sq, true, nil, "manual order")
		-- (after the hold: the ordered tanks leave the bound, the rest still go)
		local b = sq.Bound
		if b then
			for _, u in pickUnits(sq, ids) do local k = table.find(b.Units, u); if k then table.remove(b.Units, k) end end
			if #b.Units == 0 then endBound(sq, "all ordered") end
		end
	end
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
	elseif action == "MoveTo" then
		local zone, p = a, d
		if typeof(zone) ~= "number" or typeof(p) ~= "Vector3" then return end
		if ZoneMap.ZoneAt(p) ~= zone then return end
		local units = pickUnits(sq, b)
		if ZoneMap.Data.Zones[zone] and ZoneMap.Data.Zones[zone].home then
			-- (owner, 14 Dec: a point clicked inside the camp is where they go - it used to turn into RETURN, which sent
			--  them to their parking spots and looked like the order was ignored. RETURN still parks them.)
			setSlow(units, false)
			moveToPoint(sq, units, zone, p)
			local g = sq.Groups[#sq.Groups]
			if g and g.Point == p then g.HomePoint = true end
			return
		end
		if not ZoneMap.CanOrder(zone, "Allied") then return end
		setSlow(units, c == "Slow")
		moveToPoint(sq, units, zone, p)
	elseif action == "Slow" then
		-- the ADVANCE / SLOW ADVANCE toggle takes effect at once on tanks already under way
		setSlow(pickUnits(sq, a), b == true)
	elseif action == "Return" then
		local units = pickUnits(sq, a)
		setSlow(units, false)
		moveUnits(sq, units, "Camp")
	elseif action == "Smoke" then
		-- each selected tank that carries smoke launchers lays a screen toward the threat
		local laid, none, empty = 0, 0, 0
		for _, u in pickUnits(sq, a) do
			if not u.SmokeKind then none += 1
			elseif u.InSafe then none += 0
			else
				local ok, why = TC.Smoke(u)
				if ok then laid += 1 elseif why == "out of smoke" then empty += 1 end
			end
		end
		local msg = laid > 0 and (laid == 1 and "Smoke out!" or (laid .. " tanks laying smoke!"))
			or (empty > 0 and "Out of smoke — refill at the base camp.")
			or (none > 0 and "No smoke launchers on the selected tanks.")
			or "Can't lay smoke here."
		player:SetAttribute("TargetFeedback", msg .. "|" .. tostring(os.clock()))
	elseif action == "Target" then
		-- the commander points at an enemy: each selected tank that has it in line of sight takes it on
		if typeof(a) ~= "table" or #a == 0 or typeof(b) ~= "Instance" then return end
		local took, picked = 0, 0
		for _, u in pickUnits(sq, a) do
			picked += 1
			local found
			for c in (u.Known or {}) do
				if c.Model and (b == c.Model or b:IsDescendantOf(c.Model)) and not c.Destroyed then found = c break end
			end
			if found and u.Visible and u.Visible[found] then
				u.ForcedTarget = found; u.Target = found; u.AimFor = nil; u.Engage = nil
				if u.Ignore then u.Ignore[found] = nil end
				u.Model:SetAttribute("ForcedT", workspace:GetServerTimeNow())
				took += 1
			end
		end
		local msg = took == 0 and "No line of sight — none of the selected tanks can see that target."
			or took < picked and string.format("%d of %d tanks engaging — the rest have no line of sight.", took, picked)
			or (took == 1 and "Engaging target." or string.format("%d tanks engaging target.", took))
		player:SetAttribute("TargetFeedback", msg .. "|" .. tostring(os.clock()))
	elseif action == "Scrap" then
		-- a knocked-out enemy or one of the map's own wrecks: Recovery checks it's this battle's and sends the ARV
		if typeof(b) == "Instance" and Kit.RecoverOrder then Kit.RecoverOrder(player, b) end
	end
end)

-- ================= AUTO mode: the platoon commands itself (SessionKit.SquadAuto) =================
-- (an objective's zone model in the current area, by its Index: for AUTO and AutoHold)
local function zoneModel(i)
	local Z = L and L:FindFirstChild("Zones")
	if not Z then return nil end
	for _, m in Z:GetChildren() do if m:IsA("Model") and m:GetAttribute("Index") == i then return m end end
	return nil
end
SquadAuto.Init({ squads = squads, setSlow = setSlow, moveUnits = moveUnits, moveToPoint = moveToPoint, flat = flat,
	groundAt = groundAt, inCamp = inCamp, isOpen = isOpen, routeOpts = routeOpts, zoneModel = zoneModel })

-- Studio debugging: ServerStorage.Sessions.S_<id>.Probe:Invoke() -> what this session's tanks know
if game:GetService("RunService"):IsStudio() then
	local probe = Instance.new("BindableFunction"); probe.Name = "Probe"; probe.Parent = Kit.Folder
	probe.OnInvoke = function(x, z, y)
		-- (Probe(x, z, y): why a spot is or isn't open)
		if x then local p = Vector3.new(x, y, z) return string.format("noGo %s drive %s keep %s open %s %s", tostring(noGo(p)), tostring(noGoDrive(p)), tostring(KeepOut.Inside(p, 4.6)), tostring(isOpen(p, 0)), tostring(isOpen(p, math.pi / 2))) end
		local out = {}
		local nt, ns = 0, 0
		for o in Battle.Tanks do nt += 1 end
		for o in Battle.Soldiers do ns += 1 end
		table.insert(out, "Battle.Tanks " .. nt .. " Soldiers " .. ns)
		for o in Battle.Tanks do table.insert(out, "  tank " .. tostring(o.Model and o.Model.Name) .. " side " .. tostring(o.Side) .. " safe " .. tostring(o.InSafe) .. " destroyed " .. tostring(o.Destroyed)) end
		local sq = squads[Kit.Player]
		for i, u in sq and sq.Units or {} do
			local k, v = 0, 0
			for _ in u.Known or {} do k += 1 end
			for _ in u.Visible or {} do v += 1 end
			local t = u.Target
			table.insert(out, string.format("  unit %d %s known %d visible %d target %s safe %s", i, tostring(u.State), k, v, t and tostring(t.Model and t.Model.Name) or "-", tostring(u.InSafe)))
			-- driving state
			local pth = {}
			for _, w in u.Path or {} do table.insert(pth, string.format("(%.0f,%.0f)", w.X, w.Z)) end
			table.insert(out, string.format("    pos (%.0f,%.0f) spd %.1f arrived %s final %s planning %s path %s lane %s yield %s ghost %s rev %s stuckT %.1f grp %s claim %s",
				u.Pos.X, u.Pos.Z, u.Speed or 0, tostring(u.Arrived), u.Final and string.format("(%.0f,%.0f)", u.Final.X, u.Final.Z) or "-", tostring(u.Planning),
				table.concat(pth, " "), tostring(u.LaneBlocker and u.LaneBlocker.Index), tostring(u.Yielding and u.Yielding.Index),
				tostring(u.GhostUntil and os.clock() < u.GhostUntil), tostring(u.ReverseUntil and os.clock() < u.ReverseUntil), u.StuckT or 0,
				u.Group and (u.Group.Kind .. ":" .. tostring(u.Group.Zone)) or "-", tostring(u.Group and u.Group.Claim and u.Group.Claim[u])))
			for o in Battle.Tanks do
				if o.Side ~= u.Side and not o.Destroyed and u.Model.PrimaryPart then
					local rp = TC.SightParams(); local ex = rp.FilterDescendantsInstances; table.insert(ex, u.Model); rp.FilterDescendantsInstances = ex
					local eye = (TC.HullCF(u) * CFrame.new(0, u.EyeH or 2, 0)).Position
					local p = o.Pos + Vector3.new(0, 1.6, 0)
					local h = workspace:Raycast(eye, p - eye, rp)
					local seen = {}
					local n = 0
					for x in Battle.Tanks do n += 1 end
					local ok, e = pcall(TC.Sense, u, os.clock(), { u })
					table.insert(out, string.format("    vs %s d=%.1f hit=%s unit=%s acc=%s afterSense=%s err=%s gone=%s pos=%s hs=%s", o.Model.Name, (p - eye).Magnitude, h and h.Instance:GetFullName() or "nil", tostring(h and Battle.UnitFromPart(h.Instance) == o), tostring(u.SpotAcc and u.SpotAcc[o]), tostring(u.SpotAcc[o]), tostring(e), tostring(o.Dead or o.Destroyed), tostring(o.Pos), tostring(o.HullSize)))
				end
			end
		end
		return table.concat(out, "\n")
	end
end

-- other session systems that move the player (AreaServer: teleport to camp, the next area) get him out of a tank
-- he's driving first - otherwise the tank would pull him straight back to it
Kit.ReleaseTank = function(who)
	for p, sq in squads do if sq.Driven and (who == nil or p == who) then pcall(releaseTank, sq, true) end end
end

-- orders from other session systems (the tutorial sends the repaired tank back out)
Kit.Bind(Kit.Order.Event, function(zone)
	local sq = squads[Kit.Player]
	if not sq or not ZoneMap.Data.Zones[zone] then return end
	local units = {}
	for _, u in sq.Units do if not u.Destroyed then table.insert(units, u) end end
	if #units > 0 then setSlow(units, false); moveUnits(sq, units, "Zone", zone) end
end)

-- ---------------- the campaign moves to a new area ----------------
ZoneMap.Changed:Connect(function()
	-- (a new battle: AUTO's first-point hold is armed again)
	SquadAuto.Rearm()
	for _, sq in squads do clearHold(sq, nil, nil, "new battle"); endBound(sq, "new battle") end
	SquadAuto.Rearm(true)
	-- (anyone still driving is already at the new camp: out of the old tank first, right where he is)
	for _, sq in squads do if sq.Driven then pcall(releaseTank, sq, true) end end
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
local function resyncSlots(player)
	local sq = squads[player]; if not sq then return end
	-- platoon size changed: a new tank rolls out at the assembly point, or surplus tanks leave
	local added = {}
	for i = 1, UNIT_COUNT do
		local want = slotTemplate(player, ZoneMap.Def.Player, i)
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
		local want = slotTemplate(player, ZoneMap.Def.Player, i)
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
end
Kit.Bind(Profiles.SlotsChanged, function(player, faction)
	if not Kit.IsMember(player) then return end
	if faction and faction ~= ZoneMap.Def.Player then return end
	resyncSlots(player)
end)

Kit.Bind(Profiles.UpgradesChanged, function(player)
	if not Kit.IsMember(player) then return end
	local sq = squads[player]; if not sq then return end
	for _, u in sq.Units do if not u.Destroyed then applyUpgrades(u) end end
end)

-- ---------------- players ----------------
-- the player's avatar goes in the "Characters" group, which tanks neither collide with nor see in their ground
-- probes - otherwise a tank driving into you takes you for a bump in the road, climbs onto you and sticks.
-- (The session usually starts after the first character has spawned, so tag the current one too, not only
-- the ones CharacterAdded brings.)
local function tagCharacter(char)
	for _, p in char:GetDescendants() do if p:IsA("BasePart") then p.CollisionGroup = "Characters" end end
	char.DescendantAdded:Connect(function(p) if p:IsA("BasePart") then p.CollisionGroup = "Characters" end end)
end
local function onPlayer(player: Player)
	if player.Character then tagCharacter(player.Character) end
	Kit.Bind(player.CharacterAdded, function(char)
		tagCharacter(char)
		-- (a party member who has since left this battle fields his platoon in his own)
		if not Kit.IsMember(player) then return end
		if not squads[player] then
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.5)
			if not squads[player] and player.Parent then createSquad(player) end
		end
	end)
	if player.Character and not squads[player] then createSquad(player) end
end
task.spawn(onPlayer, Kit.Player)
local function dropSquad(player)
	local sq = squads[player]
	if not sq then return end
	clearHold(sq, nil, nil, "squad gone")
	endBound(sq, "squad gone")
	if sq.Driven then pcall(releaseTank, sq, true) end
	for _, u in sq.Units do if not u.Destroyed then pcall(removeFromGroup, sq, u); TC.Remove(u); u.Destroyed = true end end
	sq.Folder:Destroy(); squads[player] = nil
end
Players.PlayerRemoving:Connect(dropSquad)
-- the party changes: a new member brings his platoon in (once he's at the camp), one who leaves takes his
-- away, and everyone's share of the platoon is recounted (Kit.TankCap)
Kit.Bind(Kit.MembersChanged.Event, function(p, joined)
	if joined == true then
		task.delay(4.5, function() if Kit.IsMember(p) and p.Parent then onPlayer(p) end end)
	elseif joined == false then
		dropSquad(p)
	end
	-- (joined == nil: the party's size changed some other way - a Studio test - recount everyone)
	for q in table.clone(squads) do
		if q ~= p or joined == nil then
			local ok, err = pcall(resyncSlots, q)
			if not ok then warn("[Party] platoon share: " .. tostring(err)) end
		end
	end
end)

-- Every player fights their own battle in the same world, but the path-finder's navigation mesh is shared:
-- another player's tanks, recovery vehicle, wrecks and emplacements (which you can't even see) used to block
-- YOUR routes. Every solid part of this session's vehicles and wrecks is marked pass-through for the path-finder,
-- labelled with this player's id: your own routes cost them (Costs["Hull_<id>"]), everyone else's ignore them.
-- (Your own hulls are still kept apart by the driving code itself.)
local HULL_LABEL = "Hull_" .. Kit.UserId
local passed, gaps = setmetatable({}, { __mode = "k" }), {}
-- (PerfLoad, 17 Dec 2026: this sweep walks every part of the battle's vehicles and men - about 35,000
--  instances on a full front - and on an arrival adds thousands of modifiers at once. It now waits a frame after
--  every ~3 ms of work, and remembers the parts it has seen instead of looking for the modifier again each
--  time. Same modifiers on the same parts. Studio switch: workspace PerfLoadOff = true, the old one-pass sweep)
local hullSeen = setmetatable({}, { __mode = "k" })
task.spawn(function()
	while Kit.Alive() do
		local spread = not workspace:GetAttribute("PerfLoadOff")
		local st = os.clock()
		local function step() if spread and os.clock() - st > 0.003 then task.wait(); st = os.clock() end end
		local roots = {}
		local sq = workspace:FindFirstChild("Squads")
		if sq then
			for _, n in { "_Axis_" .. Kit.UserId, "_Recovery_" .. Kit.UserId, "_SupportAA_" .. Kit.UserId, "_Support_" .. Kit.UserId } do
				local f = sq:FindFirstChild(n); if f then table.insert(roots, f) end
			end
			for _, f in Kit.SquadFolders() do table.insert(roots, f) end
		end
		for _, n in { "Enemies_" .. Kit.UserId, "Support_" .. Kit.UserId } do local f = workspace:FindFirstChild(n); if f then table.insert(roots, f) end end
		for _, r in roots do
			-- (a knocked-out enemy too: its parts never collide, so the path-finder drove routes through the wreck - Psel, 14 Dec)
			for _, m in r:GetChildren() do if m:IsA("Model") and m:GetAttribute("Destroyed") and not passed[m] and m.Parent then passed[m] = true
				for _, p in m:GetDescendants() do if p:IsA("BasePart") and not p.CanCollide and p.CanQuery and p.Parent then local pm = Instance.new("PathfindingModifier"); pm.Name = "HullPass"; pm.Label = HULL_LABEL; pm.PassThrough = true; pm.Parent = p; hullSeen[p] = true end end
				step()
			end end
			if r.Parent then
				for i, p in r:GetDescendants() do
					if not hullSeen[p] and p:IsA("BasePart") and p.CanCollide then
						if p:FindFirstChild("HullPass") then hullSeen[p] = true
						elseif p.Parent then
							local pm = Instance.new("PathfindingModifier"); pm.Name = "HullPass"; pm.Label = HULL_LABEL; pm.PassThrough = true; pm.Parent = p
							hullSeen[p] = true
						end
					end
					if i % 200 == 0 then step() end
				end
			end
		end
		-- (a wreck's side gap too narrow for a hull + 2 studs is closed to routes (TankBlocked): the Pz III / Bank_East gap at Psel, 14 Dec)
		for m, g in gaps do if not m.Parent or flat(m:GetPivot().Position - g.P).Magnitude > 2 then for _, q in g.Q do q:Destroy() end; gaps[m] = nil end end
		for m in passed do if not gaps[m] and m.Parent then
			local mp = m:GetPivot().Position
			for _, o in blockers do if o.Destroyed and o.Pos and not gaps[m] and flat(o.Pos - mp).Magnitude < 1.5 then
				local g = { P = mp, Q = {} }; gaps[m] = g
				local y = o.Yaw or 0; local f = Vector3.new(-math.sin(y), 0, -math.cos(y)); local rv = Vector3.new(-f.Z, 0, f.X)
				for _, sd in { rv, -rv } do
					local c = o.Pos + sd * 5
					if not isOpen(c, y) or inBank(c, 3.7) or inBank(c + f * 2.3, 3.7) or inBank(c - f * 2.3, 3.7) then
						local q = Instance.new("Part"); q.Name = "Blocked"; q.Anchored = true; q.CanCollide = false; q.CanQuery = true; q.CanTouch = false; q.Transparency = 1
						q.Size = Vector3.new(4, 6, 9); q.CFrame = CFrame.new(c + Vector3.new(0, 2, 0)) * CFrame.Angles(0, y, 0); q.CollisionGroup = "NoGoVolume"
						local pm = Instance.new("PathfindingModifier"); pm.Label = "TankBlocked_" .. Kit.UserId; pm.Parent = q
						q.Parent = Kit.Junk(); table.insert(g.Q, q)
					end
				end
			end end
		end end
		task.wait(2)
	end
end)
Kit.Bind(RunService.Heartbeat, function(dt)
	table.clear(allUnits)
	for _, sq in squads do for _, u in sq.Units do table.insert(allUnits, u) end end
	Battle.PlayerHulls = allUnits
	table.clear(blockers)
	for _, u in allUnits do if not u.Scrapped then table.insert(blockers, u) end end
	-- (the map's burnt-out wrecks are hulls too)
	for _, p in Battle.StaticHulls() do table.insert(blockers, p) end
	if EAmod == nil then local ok, m = pcall(require, script.Parent.EnemyArmor); EAmod = ok and m or false end
	if EAmod then
		for _, o in EAmod.Units do
			if o.Pos and o.Model and o.Model.Parent and not o.Scrapped and not (o.Spec and o.Spec.Static) then
				local p = proxyOf[o]
				if not p then p = { Index = math.huge, Proxy = o }; proxyOf[o] = p end
				p.Pos = o.Pos; p.Yaw = o.Yaw or 0; p.Destroyed = o.Destroyed
				p.Speed = o.Destroyed and 0 or math.abs(o.Speed or 0)
				-- (our support vehicles - EnemyArmor u.Convoy - are hulls of their own size: they pull aside (Convoy.MakeWay)
				--  for a platoon tank waiting on them, which never squeezes past them)
				if o.Convoy and not o.Destroyed then
					p.Side = o.Side; p.Arrived = o.Arrived and not o.Path; p.MakingWay = ((o.MakeWayUntil or 0) > os.clock()) or nil
					p.Hard = true
					p.Grow = o.ConvoyR and (math.max(0, o.ConvoyR - TANK_R) + math.max(0, (o.ConvoyHalf or 0) - TANK_HALF)) or nil
				else p.Side = nil; p.Arrived = nil; p.MakingWay = nil; p.Hard = nil; p.Grow = nil end
				table.insert(blockers, p)
			end
		end
	end
	local now = os.clock()
	-- (Studio test hook: workspace attribute DriveTP = Vector3 puts the tank you're driving there)
	if game:GetService("RunService"):IsStudio() then
		local tp = workspace:GetAttribute("DriveTP")
		if typeof(tp) == "Vector3" then
			for _, sq in squads do if sq.Driven then sq.Driven.Pos = tp; workspace:SetAttribute("DriveTP", nil) end end
		end
	end
	for _, u in allUnits do
		local ok, err = pcall(drive, u, math.min(dt, 0.1))
		if not ok then warn("[Squad drive] " .. tostring(err)) end
		if not u.Destroyed then
			-- base camp = safe zone: can't be targeted, can't fire
			local safe = inCamp(u.Pos)
			if safe ~= u.InSafe then u.InSafe = safe; u.Model:SetAttribute("Safe", safe) end
			-- smoke launchers reloaded at the base camp
			if safe and u.SmokeMax and (u.SmokeLeft or 0) < u.SmokeMax then TC.SmokeRefill(u) end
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
			-- (LastHitDir: a blast or splinter hit gave none before 16 Dec - 'unm on nil' here)
			if u.BackOff and u.LastHit and u.LastHitDir and u.LastHit ~= u.SeenHit then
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
while Kit.Alive() do
	for _, sq in squads do
		local ok, err = pcall(updateSquad, sq)
		if not ok then warn("[Squad] " .. tostring(err)) end
	end
	task.wait(0.25)
end
-- the battle is over (area won, left through the gate, session closed) with the player still at the controls:
-- he's put back on his feet - visible, unanchored, his camera his own - before anything else moves him
for _, sq in squads do
	if sq.Driven then
		local ok, err = pcall(releaseTank, sq, true)
		if not ok then warn("[Squad] release on close: " .. tostring(err)) end
	end
	if sq.Player and sq.Player.Parent then sq.Player:SetAttribute("Driving", nil) end
end
return true

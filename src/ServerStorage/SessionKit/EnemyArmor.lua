local Kit = require(script.Parent.Kit)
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
local Battle = require(script.Parent.Battle)
local TankRig = require(script.Parent.TankRig)
local HullRide = require(game.ServerStorage.Combat.HullRide)   -- the hull on its suspension
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local ZoneMap = require(script.Parent.ZoneMap)
local TC = require(script.Parent.TankCombat)

local E = {}
E.Units = {}
local folder
local function getFolder()
	local sq = workspace:FindFirstChild("Squads") or Instance.new("Folder")
	sq.Name = "Squads"; sq.Parent = workspace
	folder = sq:FindFirstChild("_Axis_" .. Kit.UserId) or Instance.new("Folder")
	folder.Name = "_Axis_" .. Kit.UserId; folder.Parent = sq
	return folder
end
local TURN = math.rad(45)
local Steer = require(game.ServerStorage.Combat.Steer)   -- no neutral steering
local TankNav = require(game.ServerStorage.Combat.TankNav)
local PathFollow = require(game.ServerStorage.Combat.PathFollow)   -- (pathfinding Phase 1: smooth driving)
-- (support-drive fix, 6 Dec 2026: our support vehicles - u.Convoy - keep road manners and stay out of our gun
--  positions; enemy vehicles, the ARV and the Advance tanks drive as before)
local KeepOut = require(script.Parent.KeepOut)
local WallCheck = require(script.Parent.WallCheck)
local GroundSys = require(script.Parent.Ground)   -- craters in the ground, road / soft-ground speed (step 3, 11 Dec)
local CraterUse = require(script.Parent.CraterUse)   -- hull-down in bomb craters, bombed roads (G3, G8)
local Convoy = require(script.Parent.Convoy)
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function yawOf(v) return math.atan2(-v.X, -v.Z) end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.CollisionGroup = Kit.U
local function refreshParams()
	local A = Battle.Area()
	local ex = { getFolder().Parent }
	if A:FindFirstChild("Zones") then table.insert(ex, A.Zones) end
	rp.FilterDescendantsInstances = ex
end
local function groundAt(x, z, nearY)
	-- probe from just above wheel height (not from high up, where tree canopies and roofs would be found)
	-- (crater bowls and lips included: Ground.Probe, the same profile our platoon and the client mesh use)
	return GroundSys.Probe(x, z, nearY + 2.6, 9, rp)
end
-- the hull's centre height: the bowl averaged over its footprint (the suspension feels the point heights)
local function groundMid(x, z, nearY) return GroundSys.Probe(x, z, nearY + 2.6, 9, rp, true) end
-- a vehicle set down (or driven) into a hillside: the short wheel-height probe starts INSIDE the terrain and
-- finds nothing (or the ground below), so the tank stayed buried in the hill - your tanks couldn't see its
-- centre to target it, while its own gun, poking out above the slope, could shoot at them. A terrain-only ray
-- from high above finds the real surface; if that's above the vehicle, it's buried and comes up onto it.
local terrRp = Kit.RP(); terrRp.FilterType = Enum.RaycastFilterType.Include; terrRp.FilterDescendantsInstances = { workspace.Terrain }
local function buriedLift(p)
	local h = workspace:Raycast(Vector3.new(p.X, p.Y + 40, p.Z), Vector3.new(0, -48, 0), terrRp)
	-- (the server's terrain is never dug: a hull down in a crater bowl is not buried)
	if h and h.Position.Y + GroundSys.Dip(p.X, p.Z, h.Position.Y) > p.Y + 0.25 then return h.Position.Y end
	return nil
end
E.BuriedLift = buriedLift
-- what the tracks can climb: a tank gets over a log, a kerb or a low heap of rubble (about a metre), not onto a
-- tram car or a truck. Ground (terrain) rises as it rises; a solid object taller than this is a wall.
local STEP_PART = 1.4
-- the ground the suspension feels: something taller than a step under one end of the hull (the side of a tram
-- the hull is nosed up against) is not ground to rest on - it used to prop the nose up into the sky
local function rideGround(x, z, nearY)
	local g, h = groundAt(x, z, nearY)
	if g and h and not h.Instance:IsA("Terrain") and g.Y - nearY > STEP_PART then return Vector3.new(x, nearY, z) end
	return g
end
local op = Kit.OP(); op.FilterType = Enum.RaycastFilterType.Exclude; op.CollisionGroup = Kit.U
local function open(p, yaw)
	-- (never parked in a ditch the map marks TankNoGo - the Kursk balka; Tester fix 11 Dec 2026)
	if TankNav.InLabel(p, "TankNoGo", 1) then return false end
	op.FilterDescendantsInstances = rp.FilterDescendantsInstances
	local cf = CFrame.new(p + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, yaw, 0)
	-- (down in a crater bowl or a player's dug pit: the uncut ground it was dug from isn't in the way, G3)
	local bowl = GroundSys.InHollow(p.X, p.Z)
	for _, q in workspace:GetPartBoundsInBox(cf, Vector3.new(5, 3, 9.5), op) do if q.CanCollide and not GroundSys.UnderBowl(q, bowl) then return false end end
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
	if u.Side == "Allied" then
		-- one of our own emplaced guns (Defensive support): a wreck, no bounty
		Battle.Text(u.Pos + Vector3.new(0, 5, 0), "Our " .. (u.Spec.Short or "gun") .. " has been knocked out!", Color3.fromRGB(255, 150, 110))
		-- (no smoking engine left on the wreck; a thrown track stays thrown, like the enemy's and our platoon's)
		if u.Mods and u.Mods.Track then u.Mods.Track = nil end
		pcall(Battle.Modules.Clear, u)
		require(game.ServerStorage.Combat.TankDeath).Wreck(u, Battle, { Dir = u.LastHitDir })
		u.Model:SetAttribute("Destroyed", true)
		return
	end
	Battle.Text(u.Pos + Vector3.new(0, 5, 0), (u.Spec.Name or "Enemy tank") .. " destroyed!", Color3.fromRGB(150, 240, 130))
	-- burnt-out wreck; an ammo-rack hit blows the turret off
	require(game.ServerStorage.Combat.TankDeath).Wreck(u, Battle, { AmmoRack = u.AmmoRacked and not u.Spec.Soft, Dir = u.LastHitDir })
	u.Model:SetAttribute("Destroyed", true)
	-- the wreck can be stripped for Supplies by a tank pulled up alongside it: about 30% of the kill bounty.
	-- Comeback tanks (sent back in after the player's losses) leave nothing worth stripping - but their wrecks
	-- can still be towed off the road for nothing (ScrapValue 0: "CLEAR WRECK"), or they'd sit in the way for good
	if not u.Comeback then
		local base = ((C.Bounty and C.Bounty[u.Spec.Type]) or 60) * 0.25
		u.Model:SetAttribute("ScrapValue", math.max(10, math.floor(base / 5 + 0.5) * 5))
	else
		u.Model:SetAttribute("ScrapValue", 0)
	end
	u.Model:SetAttribute("ScrapName", u.Spec.Short or u.Spec.Name or "wreck")
	local ok, Profiles = pcall(require, game.ServerStorage.Profiles)
	-- the more of the area you hold, the more each kill pays (+3% per point held, at most +50%)
	local held = 0
	for z = 1, ZoneMap.Count do if not ZoneMap.Data.Zones[z].home and ZoneMap.Owner(z) == "Allied" then held += 1 end end
	-- (in a party every member gets 75% of the bounty; the mastery XP goes to the tank that did it)
	local killer = (shooter and shooter.Side == "Allied") and Kit.OwnerOf(shooter) or Kit.Player
	if ok then
		local mul = math.min(1.5, 1 + 0.03 * held) * (u.Comeback and 0.5 or 1) * Kit.PayShare()
		for _, q in Kit.Each() do
			pcall(Profiles.VehicleKilled, u.Spec, q, mul)
			-- (and Manpower: a tenth of the bounty)
			pcall(Kit.AddManpower, q, math.max(1, math.floor(((C.Bounty and C.Bounty[u.Spec.Type]) or 60) * mul / 10 + 0.5)))
		end
	end
	-- mastery XP for the tank that knocked it out
	if ok and shooter and shooter.Model and shooter.Side == "Allied" and killer then
		local tid = shooter.Model:GetAttribute("TankId")
		local MX = require(game.ReplicatedStorage.Squads.Mastery)
		if tid then pcall(Profiles.TankXP, killer, tid, (MX.KillXP[u.Spec.Type] or 40) * (u.Comeback and 0.5 or 1)) end
	end
	killed:Fire(u.TankId)
end

local function rigSoft(m)
	local root = m.Root
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			q.Anchored = false; q.CanCollide = false; q.CanTouch = false; q.Massless = q ~= root; q.CollisionGroup = Kit.U
			-- (an AA mount's parts ride its own joints - Support.AAMount - not a weld to the hull)
			if q ~= root and not q:GetAttribute("AAMount") then local w = Instance.new("WeldConstraint"); w.Part0 = root; w.Part1 = q; w.Parent = q end
		end
	end
	require(game.ServerStorage.Combat.WheelRig).Rig(m, root)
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
	-- vehicles with more than one model (spec.Variants) cycle through them, so a column of Char B1s isn't
	-- six copies of the same tank
	local tname = spec.Template
	if spec.Variants then
		E.VariantN = (E.VariantN or 0) + 1
		tname = spec.Variants[(E.VariantN - 1) % #spec.Variants + 1]
	end
	local tpl = game.ServerStorage.TankTemplates:FindFirstChild(tname) or game.ServerStorage.TankTemplates:FindFirstChild(spec.Template) or game.ServerStorage.VehicleTemplates:FindFirstChild(spec.Template)
	if not tpl then warn("[EnemyArmor] no template " .. spec.Template) return end
	refreshParams()
	local m = tpl:Clone()
	m.Name = id .. "_" .. (#E.Units + 1)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m:PivotTo(cf)
	local root, ap, ao, secs
	if spec.Soft then root, ap, ao = rigSoft(m) else root, ap, ao, secs = TankRig.Rig(m) end
	m:SetAttribute("Owner", 0); m:SetAttribute("State", "Holding"); m:SetAttribute("Short", spec.Short)
	m.Parent = opts.Folder or getFolder()
	root:SetNetworkOwner(nil)
	-- (never set down inside a hill)
	local p0 = cf.Position
	local up0 = buriedLift(p0)
	if up0 then p0 = Vector3.new(p0.X, up0, p0.Z); m:PivotTo(CFrame.new(p0) * cf.Rotation) end
	local u = { Model = m, Root = root, AP = ap, AO = ao, Pos = p0, Yaw = select(2, cf:ToOrientation()), Pitch = 0, Speed = 0,
		Side = opts.Side or "Axis", Index = #E.Units + 1, Short = spec.Short, Arrived = true, Secondaries = secs, Zone = opts.Zone, Route = opts.Route,
		Home = cf.Position, Threat = opts.Threat, Template = tpl }   -- (Template: TankCombat's gun-clearance cache, PerfLoad)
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
	if u.Side == "Allied" then m:SetAttribute("Side", "Allied"); m:SetAttribute("Support", true) end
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
-- (flag-pole fix, 10 Dec 2026: the capture flag's Pole, Foot and Flag are CanQuery = false, so open() never
--  saw them, and ring 0 - the flag itself - or ring 1, 5.5 studs out, parked tanks through the pole. Every
--  spot now keeps FLAG_CLEAR studs (flat) off every capture flag; if that leaves nothing, the search goes a
--  ring or two further out instead of failing.)
local FLAG_CLEAR = 7
local function nearFlag(x, z)
	local D = ZoneMap.Data
	if not D then return false end
	for _, fz in D.Zones do
		if not fz.home and (x - fz.x) ^ 2 + (z - fz.z) ^ 2 < FLAG_CLEAR * FLAG_CLEAR then return true end
	end
	return false
end
E.NearFlag = nearFlag
-- best spot near `centre` to cover `threatDir` (unit, flat) from: sight down the approach, cover, spacing
-- (u: the tank that will go there, if known - a crater seat must suit its hull; else the reference hull)
function E.FindPosition(centre: Vector3, threatDir: Vector3, zone, avoid, radius, u)
	refreshParams()
	local best, bs, byaw
	local sightRp = Kit.RP(); sightRp.FilterType = Enum.RaycastFilterType.Exclude
	do local l = rp.FilterDescendantsInstances; for _, x in Battle.Colliders() do table.insert(l, x) end; sightRp.FilterDescendantsInstances = l end
	local skipped, last, ring = 0, 4, 0
	while ring <= last do
		local r = ring * (radius or 22) / 4
		local n = ring == 0 and 1 or ring * 7
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2 + ring * 0.37
			local x, z = centre.X + math.cos(a) * r, centre.Z + math.sin(a) * r
			local g
			if nearFlag(x, z) then skipped += 1 else g = groundAt(x, z, centre.Y) end
			-- (level ground only: a hull parked across a bank or on a hump's crest sat there tilted and stuck)
			-- (and never out on the river ice)
			if g and TankNav.InRiver(g, 3) then g = nil end
			if g then
				local f, r = threatDir * 3.6, threatDir:Cross(Vector3.yAxis) * 2.2
				local lo, hi = g.Y, g.Y
				for _, o in { f + r, f - r, -f + r, -f - r } do
					local q = groundAt(x + o.X, z + o.Z, g.Y)
					if not q then lo = -math.huge break end
					lo = math.min(lo, q.Y); hi = math.max(hi, q.Y)
				end
				if hi - lo > 1.3 then g = nil end
			end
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
		-- (nothing found and the flag clearance threw spots away: one more ring out, up to two)
		if ring == last and not best and skipped > 0 and last < 6 then last += 1 end
		ring += 1
	end
	-- (G3: a free bomb crater in reach is a hull-down position - scored like the rest, with the hull hidden by the
	--  lip counting as the best cover there is; sight is checked over the lip with Ground.Cast)
	local yaw = yawOf(threatDir)
	-- (only a bowl the hull sits level in with its gun over the lip - CraterUse.SeatOK; never for a casemate.
	--  Tester fix 11 Dec 2026)
	local hull = u and CraterUse.HullOf(u)
	for _, hd in (u and not hull) and {} or CraterUse.HullDown(centre, (radius or 22) + 4, { Zone = zone, Hulls = hull and { hull } or nil }) do
		local g = hd.Pos
		local spaced = not nearFlag(g.X, g.Z) and open(g, yaw)
		for _, o in avoid or {} do if flat(o - g).Magnitude < 10 then spaced = false break end end
		if spaced then
			local eye = g + Vector3.new(0, 3.4, 0)
			local los = 0
			for _, dd in { 25, 45, 70 } do
				for _, side in { -0.35, 0, 0.35 } do
					local dir = (CFrame.Angles(0, side, 0) * CFrame.lookAt(Vector3.zero, threatDir)).LookVector
					if not GroundSys.Cast(eye, dir * dd, sightRp) then los += 1 end
				end
			end
			local score = los * 3 + 4 + 2 - hd.D * 0.08
			if los >= 3 and (not bs or score > bs) then best, bs, byaw = g, score, yaw end
		end
	end
	return best, byaw
end

function E.DeployArea(list)
	-- (PerfLoad, 17 Dec 2026) the deploy used to clone and rig every vehicle of the front in one server frame
	-- (0.3-0.5 s frozen). Now each vehicle waits for the next frame once about 5 ms of work has been done, and
	-- the ones already placed hold still (no driving, sensing or tactics) until the whole deploy stands, so it
	-- comes out as the one-frame deploy did. A newer deploy stops an older one where it is.
	-- Studio switch: workspace PerfLoadOff = true gives the old one-frame deploy.
	local me = coroutine.running()
	local spread = not workspace:GetAttribute("PerfLoadOff")
	if spread then E.DeployThread = me end
	local t0 = os.clock()
	local function dspawn(...)
		if spread then
			if E.DeployThread ~= me then return nil end
			if os.clock() - t0 > 0.005 then
				task.wait()
				if E.DeployThread ~= me then return nil end
				t0 = os.clock()
			end
		end
		local u = E.Spawn(...)
		if u and spread then u.DeployHold = true end
		return u
	end
	E.Clear()
	E.Losses = 0; E.Comebacks = 0
	refreshParams()
	local camp = campPos()
	local zones = {}
	for zi, z in ZoneMap.Data.Zones do if not z.home then table.insert(zones, zi) end end
	-- deeper zones (farther from camp) first for the heavier vehicles
	table.sort(zones, function(a, b) return flat(ZoneMap.FlagPos(a) - camp).Magnitude > flat(ZoneMap.FlagPos(b) - camp).Magnitude end)
	-- the point nearest the base camp is no-man's land at the start: nobody holds it
	if #zones > 1 then table.remove(zones) end
	local used = {}
	local nArty = 0
	for i, id in list do
		local spec = C.Tanks[id]
		if spec then
			-- light tanks forward, heavies and assault guns at the back; self-propelled artillery right at
			-- the back (the two deepest zones), where it shells whatever its side spots
			local heavy = spec.Type == "Heavy" or spec.Type == "SPG"
			local zi
			if spec.Type == "Artillery" then
				zi = zones[math.min(#zones, 1 + nArty % 2)]; nArty += 1
			else
				zi = heavy and zones[math.min(i, #zones)] or zones[math.max(1, #zones - (i - 1) % #zones)]
			end
			zi = zi or zones[1]
			if zi then
				local flag = ZoneMap.FlagPos(zi)
				local threat = flat(camp - flag)
				threat = threat.Magnitude > 1 and threat.Unit or Vector3.new(0, 0, 1)
				local p, yaw = E.FindPosition(flag, threat, zi, used)
				if p then
					-- angle the hull ~30° off the threat (turreted tanks); square on for casemates
					-- (a hull-mounted gun - the Char B1's 75 mm - needs the hull square on too)
					local hullGun = false
					for _, sd in spec.Secondary or {} do if sd.Kind == "HullGun" then hullGun = true end end
					local angle = (spec.Casemate or hullGun) and 0 or math.rad(28) * (math.random() < 0.5 and -1 or 1)
					table.insert(used, p)
					dspawn(id, CFrame.new(p) * CFrame.Angles(0, yaw + angle, 0), { Zone = zi, Threat = threat })
				end
			end
		end
	end
	-- the outer zones (the flanks, away from the main road up the middle) each get 1-2 tanks of their own,
	-- picked from the area's lighter / medium armour, so no side of the map is left empty
	do
		local sum, n = Vector3.zero, 0
		for _, zi in zones do sum += ZoneMap.FlagPos(zi); n += 1 end
		local centre = n > 0 and sum / n or camp
		local fwd = flat(centre - camp); fwd = fwd.Magnitude > 1 and fwd.Unit or Vector3.new(0, 0, -1)
		local lat = fwd:Cross(Vector3.yAxis)
		local maxLat = 0
		for _, zi in zones do maxLat = math.max(maxLat, math.abs((ZoneMap.FlagPos(zi) - centre):Dot(lat))) end
		-- (only the common workhorses: rare tanks appear just as often as the list names them - C.FillerPool)
		local pool = C.FillerPool(list, function(_, sp) return not sp.Soft and not sp.Static and sp.Type ~= "AT" and sp.Type ~= "Heavy" and sp.Type ~= "Truck" and sp.Type ~= "Artillery" end)
		if #pool == 0 then pool = C.FillerPool(list, function(_, sp) return not sp.Soft and not sp.Static and sp.Type ~= "AT" and sp.Type ~= "Artillery" end) end
		local counts = C.CountUnits(E.Units)
		if #pool > 0 and maxLat > 1 then
			for _, zi in zones do
				local flag = ZoneMap.FlagPos(zi)
				if math.abs((flag - centre):Dot(lat)) >= maxLat * 0.55 then
					local have = 0
					for _, u in E.Units do if u.Zone == zi and not u.Destroyed and u.Spec and not u.Spec.Soft and not u.Spec.Static then have += 1 end end
					-- early fronts (1940-42) one tank per flank zone, the later ones two
					local yr = tonumber(ZoneMap.Def and ZoneMap.Def.Year) or 1943
					local want = yr <= 1942 and 1 or 2
					local threat = flat(camp - flag); threat = threat.Magnitude > 1 and threat.Unit or Vector3.new(0, 0, 1)
					for _ = have + 1, want do
						local id = C.BalancedPick(pool, counts)
						local p, yaw = E.FindPosition(flag, threat, zi, used)
						if p then
							table.insert(used, p)
							counts[id] = (counts[id] or 0) + 1
							local hullGun = false
							for _, sd in C.Tanks[id].Secondary or {} do if sd.Kind == "HullGun" then hullGun = true end end
							local angle = (C.Tanks[id].Casemate or hullGun) and 0 or math.rad(28) * (math.random() < 0.5 and -1 or 1)
							dspawn(id, CFrame.new(p) * CFrame.Angles(0, yaw + angle, 0), { Zone = zi, Threat = threat })
						end
					end
				end
			end
		end
	end
	-- the area's hardpoint (Paris: the Eiffel Tower) gets its own armour on top of the rest
	local hp = ZoneMap.Def and ZoneMap.Def.Hardpoint
	if hp and ZoneMap.Data.Zones[hp.Zone] then
		local zi = hp.Zone
		local flag = ZoneMap.FlagPos(zi)
		local threat = flat(camp - flag)
		threat = threat.Magnitude > 1 and threat.Unit or Vector3.new(0, 0, 1)
		for _, id in hp.Armour or {} do
			local spec = C.Tanks[id]
			if spec then
				local p, yaw = E.FindPosition(flag, threat, zi, used, 34)
				if p then
					table.insert(used, p)
					local angle = spec.Casemate and 0 or math.rad(28) * (math.random() < 0.5 and -1 or 1)
					dspawn(id, CFrame.new(p) * CFrame.Angles(0, yaw + angle, 0), { Zone = zi, Threat = threat })
				end
			end
		end
	end
	-- FrontArmour: dug in at the first point you reach (the enemy-held point nearest your camp)
	-- MainArmour: the main battlefield - spread over the three points furthest from your camp, holding them
	do
		local def = ZoneMap.Def
		if def and (def.FrontArmour or def.MainArmour) then
			local order = {}
			for zi, z in ZoneMap.Data.Zones do
				if not z.home then table.insert(order, { zi, flat(ZoneMap.FlagPos(zi) - camp).Magnitude }) end
			end
			table.sort(order, function(x, y) return x[2] < y[2] end)
			local function place(id, zi, far)
				local spec = C.Tanks[id]; if not spec then return end
				local flag = ZoneMap.FlagPos(zi)
				local threat = flat(camp - flag); threat = threat.Magnitude > 1 and threat.Unit or Vector3.new(0, 0, 1)
				local p, yaw = E.FindPosition(flag, threat, zi, used, far and 34 or 30)
				if p then
					table.insert(used, p)
					local angle = spec.Casemate and 0 or math.rad(20) * (math.random() < 0.5 and -1 or 1)
					dspawn(id, CFrame.new(p) * CFrame.Angles(0, yaw + angle, 0), { Zone = zi, Threat = threat })
				end
			end
			if def.FrontArmour and order[1] then
				for _, id in def.FrontArmour do place(id, order[1][1]) end
			end
			if def.MainArmour and #order > 0 then
				local n = math.min(3, #order)
				for k, id in def.MainArmour do
					local zi = order[#order - ((k - 1) % n)][1]
					-- (an entry can name its own point: { "T26E4", 21 })
					if typeof(id) == "table" then zi = id[2] or zi; id = id[1] end
					place(id, zi, true)
				end
			end
		end
	end
	-- roamers (Tunisia: Tigers at the exit gate): heavy tanks that patrol between a few anchor points at the
	-- back of the map - the zones listed in Roamers.Zones plus the ground in front of the area's gate - and
	-- stop to fight as soon as they spot anything
	local ro = ZoneMap.Def and ZoneMap.Def.Roamers
	if ro then
		local pts = {}
		local baseY
		for _, zi in ro.Zones or {} do
			if ZoneMap.Data.Zones[zi] then local fp = ZoneMap.FlagPos(zi); baseY = baseY or fp.Y; table.insert(pts, fp) end
		end
		local gate = ro.Gate and Battle.Area():FindFirstChild(ro.Gate, true)
		if gate then
			local gp = gate:IsA("Model") and gate:GetPivot().Position or gate.Position
			local d = flat(camp - gp); d = d.Magnitude > 1 and d.Unit or Vector3.new(0, 0, 1)
			gp = gp + d * (ro.GateOffset or 40)
			table.insert(pts, Vector3.new(gp.X, baseY or camp.Y, gp.Z))
		end
		if #pts > 0 then
			for k, id in ro.Armour or {} do
				local ai = (k - 1) % #pts + 1
				local anchor = pts[ai]
				local threat = flat(camp - anchor); threat = threat.Magnitude > 1 and threat.Unit or Vector3.new(0, 0, 1)
				local p, yaw = E.FindPosition(anchor, threat, nil, used, 30)
				if p then
					table.insert(used, p)
					local u = dspawn(id, CFrame.new(p) * CFrame.Angles(0, yaw + math.rad(28), 0), { Threat = threat })
					if u then
						u.Roam = { Points = pts, I = ai, Radius = ro.Radius or 20, Next = os.clock() + math.random(8, 16) }
						u.Model:SetAttribute("State", "Patrolling")
					end
				end
			end
		end
	end
	-- (PerfLoad: the whole deploy stands; they may move now)
	if E.DeployThread == me then
		E.DeployThread = nil
		for _, u in E.Units do u.DeployHold = nil end
	end
	return #E.Units
end

-- ---------- second wave for a platoon that's stuck ----------
-- Every 5 tanks the player loses on a front, the lighter enemy tanks they already knocked out (no heavies,
-- assault guns, roamers or towed guns) are sent back in at the enemy-held point nearest the player's
-- lines, so a platoon that can't crack the harder zones yet can still earn Supplies for crates and upgrades.
E.Losses = 0
local LOSS_STEP, RESPAWN_MAX = 5, 4
function E.RespawnEasy()
	local camp = campPos()
	-- the front: the enemy-held point closest to the base camp
	local front, fd
	for zi, z in ZoneMap.Data.Zones do
		if not z.home and ZoneMap.Owner(zi) ~= "Allied" then
			local d = flat(ZoneMap.FlagPos(zi) - camp).Magnitude
			if not fd or d < fd then front, fd = zi, d end
		end
	end
	if not front then return 0 end
	local pool = {}
	for _, u in E.Units do
		local s = u.Spec
		if u.Destroyed and not u.Respawned and u.Side ~= "Allied" and s and not s.Soft and not s.Static and not u.Roam
			and s.Type ~= "Heavy" and s.Type ~= "SPG" and s.Type ~= "Artillery" then table.insert(pool, u) end
	end
	if #pool == 0 then return 0 end
	table.sort(pool, function(a, b) return (a.Spec.Health or 0) < (b.Spec.Health or 0) end)
	refreshParams()
	local flag = ZoneMap.FlagPos(front)
	local threat = flat(camp - flag); threat = threat.Magnitude > 1 and threat.Unit or Vector3.new(0, 0, 1)
	local used = {}
	for _, o in E.Units do if not o.Destroyed and o.Pos then table.insert(used, o.Pos) end end
	local n = 0
	for _, old in pool do
		if n >= RESPAWN_MAX then break end
		local p, yaw = E.FindPosition(flag, threat, front, used, 30)
		if p then
			table.insert(used, p)
			old.Respawned = true
			local angle = old.Spec.Casemate and 0 or math.rad(28) * (math.random() < 0.5 and -1 or 1)
			local nu = E.Spawn(old.TankId, CFrame.new(p) * CFrame.Angles(0, yaw + angle, 0), { Zone = front, Threat = threat })
			if nu then nu.Comeback = true; n += 1 end
		end
	end
	if n > 0 and Kit.Player then
		local nm = ZoneMap.Data.Zones[front].name
		if not nm or nm == "" then nm = "the front line" end
		Kit.SetAll("Banner", string.format("Enemy reinforcements: %d light tank%s moved up to %s (half bounty, no scrap)|%f", n, n == 1 and "" or "s", tostring(nm), os.clock()))
	end
	return n
end
-- (called by SquadServer each time one of the player's tanks is knocked out)
-- at most COMEBACK_MAX waves per front, so feeding tanks to the enemy can't become a Supplies farm
local COMEBACK_MAX = 2
E.Comebacks = 0
function E.PlayerTankLost()
	E.Losses += 1
	if E.Losses >= LOSS_STEP and E.Comebacks < COMEBACK_MAX then
		E.Comebacks += 1
		E.Losses = 0
		task.spawn(E.RespawnEasy)
	end
end

-- ---------- driving ----------
local function planPath(u, goal)
	task.spawn(function()
		-- (Combat.TankNav: three hull widths, an open spot near a blocked goal / start, a partial route as a last
		--  resort, string-pulled into long straight legs instead of a zig-zag of 5-stud waypoints)
		-- (TankBlocked_<uid>: this session's stall marks, TankNav.MarkStall; TankBlocked: bombed-road blocks, CraterUse)
		local costs = GroundSys.RouteCosts({ TankNoGo = 40, TankRiver = math.huge, TankBlocked = 400, ["TankBlocked_" .. Kit.UserId] = 400, ["Hull_" .. Kit.UserId] = 60 })
		-- (our support vehicles go round our own gun positions; nobody else's routes know they're there)
		if u.Convoy then costs[KeepOut.Label] = 500 end
		if u.Convoy and workspace:GetAttribute("SupportDriveDebug") then u.Model:SetAttribute("Replans", (u.Model:GetAttribute("Replans") or 0) + 1) end
		local o = {
			-- (the planner queue, pathfinding Phase 1: the enemy and support tanks wait behind players' orders)
			Key = u, Prio = 3, Ses = Kit.UserId, Stale = function() return u.Goal ~= goal end, Ray = rp, Half = PathFollow.HalfOf(u),
			Costs = costs,
			-- (never an agent narrower than this hull: the ARV wedged in the Kursk balka strip, pathfinding Phase 0)
			Radii = TankNav.HullRadii(u.Model),
			Blocked = CraterUse.SegmentBlocked,
			Open = function(p) return open(p, u.Yaw) and not (u.Convoy and KeepOut.Inside(p, 5.5)) end,
			Ground = function(p) return groundAt(p.X, p.Z, p.Y) end,
			Clear = function(a, b)
				-- (just after nosing into a wall: no short cuts at all for a while - follow the path-finder's own
				--  waypoints, which keep a hull's width off every corner)
				if u.NoPullUntil and os.clock() < u.NoPullUntil then return false end
				-- (never a short cut through one of our gun pits)
				if u.Convoy and KeepOut.SegmentHits(a, b, 3) then return false end
				local d = b - a
				local fd = flat(d)
				if fd.Magnitude < 0.5 then return true end
				-- the whole hull's width (and a little more) swept along the short cut, not a ball narrower than the
				-- hull: a leg that clipped a building's corner by a stud used to pin the vehicle against it
				local hs = u.Model and u.Model:GetAttribute("HullSize")
				local wdt = ((typeof(hs) == "Vector3" and hs.X) or 4.4) + 1.4
				local o = a + Vector3.new(0, 2.6, 0)
				if workspace:Blockcast(CFrame.lookAt(o, o + fd), Vector3.new(wdt, 2.6, 0.5), Vector3.new(d.X, b.Y - a.Y, d.Z), rp) then return false end
				-- (and no drop or climb on the way that the hull can't take)
				local n = math.max(1, math.ceil(flat(d).Magnitude / 2))
				local y = a.Y
				for k = 1, n do
					local p = a + d * (k / n)
					local g = groundAt(p.X, p.Z, y)
					if not g or math.abs(g.Y - y) > 2.2 then return false end
					y = g.Y
				end
				return true
			end,
		}
		local pts, partial = TankNav.Route(u.Pos, goal, o)
		if u.Goal ~= goal then return end            -- (a newer order came in while this was being worked out)
		if pts and u.HDSeat and not partial then
			pts = CraterUse.LeadIn(u.Pos, pts, goal, u.FinalYaw, function(p) return groundAt(p.X, p.Z, p.Y) end, open)
		elseif pts and not partial and not u.RevFace then
			pts = PathFollow.LeadIn(u.Pos, pts, goal, u.FinalYaw, o)   -- (arrive facing its position's way)
		end
		-- (our support vehicles pass our gun pits a hull's half-width and a little more off the edge)
		if pts and u.Convoy then local _, hr = Convoy.Half(u); pts = KeepOut.Smooth(pts, hr + 0.8, true) end
		-- (curved corners, corner pads: PathFollow.Prepare)
		if pts then pts = PathFollow.Prepare(u.Pos, pts, o) end
		if pts and partial then u.RetryGoal = goal; u.NextReplan = os.clock() + 3; u.Path = pts; u.Arrived = false return end
		if not pts then
			-- no route: only drive straight if nothing solid is in the way, otherwise hold here and try again later
			local d = goal - u.Pos
			local hit = flat(d).Magnitude > 0.5 and workspace:Spherecast(u.Pos + Vector3.new(0, 2.4, 0), 2.2, Vector3.new(d.X, 0, d.Z), rp)
			-- (nor straight across a TankNoGo ditch - the Kursk balka, Tester fix 11 Dec 2026)
			if (hit and math.abs(hit.Normal.Y) < 0.5) or TankNav.CrossesLabel(u.Pos, goal, "TankNoGo") then
				u.Path = nil; u.Arrived = true; u.NextReplan = os.clock() + 4
				u.RetryGoal = goal
				return
			end
			pts = { goal }
		end
		u.Path = pts; u.RetryGoal = nil
		u.Arrived = false
	end)
end
-- the nearest open ground for a hull a few studs from p (for Recovery's nudge)
function E.OpenNear(u, p, r)
	return TankNav.NearestOpen(p, { Open = function(q) return open(q, u.Yaw) end, Ground = function(q) return groundAt(q.X, q.Z, q.Y) end }, r or 8)
end
function E.Nudge(u, spot)
	u.RescueTo = spot; u.RescueUntil = os.clock() + 4; u.RescueStart = os.clock()
end
-- a spot one of our support vehicles can park on near p (support-drive fix, 6 Dec 2026): ground, nothing solid
-- in a hull-sized box, no roof over it, off the ice, clear of every hull (with room to spare), of the spots in
-- `taken` ({ Pos, Yaw }) and of our gun positions (KeepOut). u may be nil (a vehicle about to be set down).
function E.SpotOK(u, p, yaw, taken)
	if TankNav.InRiver(p, 2) then return false end
	if not open(p, yaw) then return false end
	local half, r = Convoy.Half(u)
	if KeepOut.Inside(p, half + r + 1) then return false end
	local up = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, 30, 0), rp)
	if up and up.Instance:IsA("BasePart") and up.Instance.CanCollide then return false end
	for _, o in Convoy.Others do
		if o ~= u and o.Pos and Convoy.Overlap(p, yaw, u, o.Pos, o.Yaw or 0, o, 1.5) then return false end
	end
	for _, o in E.Units do
		if o ~= u and o.Pos and (o.Destroyed or o.Side ~= "Allied") and not (o.Spec and o.Spec.Static) and Convoy.Overlap(p, yaw, u, o.Pos, o.Yaw or 0, o, 1) then return false end
	end
	for _, o in Battle.StaticHulls() do if Convoy.Overlap(p, yaw, u, o.Pos, o.Yaw or 0, o, 1) then return false end end
	for _, t in taken or {} do if Convoy.Overlap(p, yaw, u, t.Pos, t.Yaw or 0, u, 2) then return false end end
	return true
end
function E.FindSpot(u, p, yaw, taken, maxR)
	if not rp.FilterDescendantsInstances or #rp.FilterDescendantsInstances == 0 then refreshParams() end
	maxR = maxR or 10
	for ring = 0, math.floor(maxR / 2.5) do
		local r = ring * 2.5
		local n = ring == 0 and 1 or 6 + ring * 3
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2 + ring * 0.7
			local g = groundAt(p.X + math.cos(a) * r, p.Z + math.sin(a) * r, p.Y + 3)
			if g and math.abs(g.Y - p.Y) < 6 and E.SpotOK(u, g, yaw, taken) then return g end
		end
	end
	return nil
end
-- (revFace: backing off from a threat - the heading that keeps the nose on it, see Steer.SetBack; nil otherwise)
function E.MoveTo(u, goal, finalYaw, revFace)
	u.FinalYaw = finalYaw
	u.Goal = goal
	Steer.SetBack(u, revFace)
	-- (a bomb crater's seat: driven into facing out, stopped within SEAT_ARRIVE of the middle - CraterUse G3 seats)
	u.HDSeat = CraterUse.SeatAt(goal); u.ArriveR = u.HDSeat and 0.6 or nil
	planPath(u, goal)
end
-- (G8: a road just closed by a bomb crater or a rubble heap - every vehicle whose route runs into it re-plans)
CraterUse.OnBlock(function(b)
	for _, u in E.Units do
		if not u.Destroyed and u.Path and u.Goal and CraterUse.PathCrosses(b, u.Pos, u.Path) then planPath(u, u.Goal) end
	end
end)
-- (a tank backing off from a threat - Steer.SetBack - that is stopped twice on the way gives that move up and holds
--  where it is, still facing the threat: a back-off with a parked mate behind it rocked back and forth there for
--  minutes, wall, pull forward, back again)
local function backOffBlocked(u)
	if not u.RevFace then return false end
	if u.BlockGoal ~= u.Goal then u.BlockGoal = u.Goal; u.BlockN = 0 end
	u.BlockN += 1
	if u.BlockN < 2 then return false end
	u.Path = nil; u.Arrived = true; u.RetryGoal = nil; u.ReverseUntilE = nil; u.RevSign = nil; u.FinalYaw = u.RevFace
	TankNav.Count("BackOffHeld")
	return true
end
-- (Ray = rp: PathFollow's NavProbe wedge check casts with it. Without it the cast had no filter and hit the
--  vehicle's own hull - the ARV's wedge log named "wall ..._Recovery_<uid>.ARV_USSR_nn.Hull", 13 Dec 2026)
local EPF = { Brake = 8, Turn = TURN, FDeg = math.rad(60), Floor = 0, Key = "E", Ray = rp }
local EPF_S = { Brake = 8, Turn = TURN, FDeg = math.rad(60), Floor = 0, Key = "S", Ray = rp }
local function drive(u, dt)
	if u.Destroyed then return end
	local now = os.clock()
	-- a nudge out of a spot it can't drive out of (set by Recovery when the ARV has been pinned for a while):
	-- glide the few studs onto open ground, then plan on from there
	if u.RescueTo then
		local d = flat(u.RescueTo - u.Pos)
		if d.Magnitude < 0.4 or now > (u.RescueUntil or 0) then
			u.RescueTo = nil; u.Speed = 0
			if u.Goal then planPath(u, u.Goal) end
		else
			-- (a tracked hull can't slide sideways: swing the nose - or the tail, if it's behind - onto the spot
			--  first, then drive / back onto it)
			u.Speed = 0
			local want = yawOf(d)
			local rev = math.abs(wrap(want - u.Yaw)) > math.pi / 2
			if rev then want = wrap(want + math.pi) end
			local err = wrap(want - u.Yaw)
			u.Yaw += math.clamp(err, -math.rad(50) * dt, math.rad(50) * dt)
			if math.abs(err) < math.rad(20) then
				u.Pos += d.Unit * math.min(d.Magnitude, 3 * dt) + Vector3.new(0, (u.RescueTo.Y - u.Pos.Y) * math.min(1, dt * 6), 0)
			end
			u.RescueUntil = math.max(u.RescueUntil, now + 0.5)
			if now > (u.RescueStart or now) + 8 then u.RescueTo = nil end
			u.AP.Position = u.Pos
			u.AO.CFrame = CFrame.Angles(0, u.Yaw, 0) * CFrame.Angles(u.Pitch, 0, 0)
			return
		end
	end
	local yaw0 = u.Yaw
	local immobile = (u.ImmobileUntil and now < u.ImmobileUntil) or Battle.Modules.Immobile(u) or not Battle.Crew.Has(u, "D")
	if u.ImmobileUntil and not immobile then u.ImmobileUntil = nil; u.Model:SetAttribute("Immobile", false) end
	local vt = 0
	local top = (u.Spec and u.Spec.Speed or 10) * 0.75 * Battle.Modules.SpeedMul(u) * GroundSys.Mul(u)
	if u.Spec and u.Spec.Static then u.Path = nil end
	if u.Path and #u.Path > 0 and not immobile then
		-- (Combat.PathFollow, pathfinding Phase 1: points passed are dropped; NavSmoothOff = the old 3-stud drop)
		local remain = PathFollow.Advance(u, u.Path)
		if remain < (u.HDSeat and CraterUse.SEAT_ARRIVE or 1.2) then
			u.Path = nil; u.Arrived = true
			-- (at the end of a side-step round a parked hull: on to where it was going)
			if u.AfterDetour then local g = u.AfterDetour; u.AfterDetour = nil; if u.Goal == g then planPath(u, g) end end
		else
			-- (PathFollow.Step: look-ahead steering, reverse legs when backing off - nose on the threat - and the speed
			--  with every corner ahead)
			local desired, err, steer
			desired, err, steer, vt = PathFollow.Step(u, dt, u.Path, remain, top, u.Convoy and EPF_S or EPF)
			u.NavWhy = nil   -- (NavProbe: what stopped it this frame - set below, read by the next wedge log)
			-- our support vehicles: lanes, giving way to the platoon, walking pace past crews and infantry (Convoy)
			if u.Convoy and u.Path and steer ~= "rev" and steer ~= "back" then
				local lk = math.abs(err) > math.rad(35) and Vector3.new(-math.sin(desired), 0, -math.cos(desired)) or Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
				vt, u.LaneBlocker = Convoy.Lane(u, lk, vt, remain, now)
			end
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
			-- (not out of a crater seat: shunting rocked the hull up the wall, nose down - Tester fix 11 Dec 2026)
			local want = u.WantHullYaw or (not (u.HDSeat and u.Goal and flat(u.Pos - u.Goal).Magnitude < 1) and u.FinalYaw)
			local sv = want and Steer.Shuffle(u, want, now)
			if sv then vt = sv; u.Yaw += Steer.Turn(wrap(want - u.Yaw), u.Speed, TURN * 0.6, dt) else u.Shuffling = nil end
		end
	end
	if u.Convoy and not u.Path then u.Yielding = nil; u.LaneBlocker = nil end
	local forced = Steer.Forced(u)
	if forced and u.Path and not immobile then vt = forced * Steer.CREEP * 1.2 end
	u.SteerLastVt = vt
	local acc = vt > u.Speed and 4 or 9
	u.Speed += math.clamp(vt - u.Speed, -acc * dt, acc * dt)
	local look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	-- a route that failed earlier: try again now and then
	if u.RetryGoal and not u.Path and now > (u.NextReplan or 0) then u.NextReplan = now + 4; planPath(u, u.RetryGoal) end
	-- walls and solid props ahead stop the hull (they used to drive straight through buildings)
	if math.abs(u.Speed) > 0.05 and not (u.Spec and u.Spec.Static) then
		local dir = u.Speed >= 0 and look or -look
		local yawCF = CFrame.new(u.Pos + Vector3.new(0, 2.1, 0)) * CFrame.Angles(0, u.Yaw, 0)
		-- (tall enough to meet a wreck's gun barrel or a beam at turret height, not just the hull's lower half)
		-- (WallCheck looks through plants, tree crowns and high overhangs that don't collide; TankNoGo still stops it)
		local r = WallCheck.Cast(yawCF, Vector3.new(3.6, 3, 0.4), dir * (4.6 + math.abs(u.Speed) * dt), rp, u.Pos.Y + 2.8)
		-- (the ground itself is never a wall: a box swept over dunes and dips touches the terrain with odd
		--  sideways normals; slopes too steep to climb are caught by the step check below)
		if r and math.abs(r.Normal.Y) < 0.5 and not r.Instance:IsA("Terrain") then
			local backing = u.Speed < 0
			u.Speed = 0
			if workspace:GetAttribute("NavProbe") then u.NavWhy = "wall " .. r.Instance:GetFullName() end
			u.WallT = (u.WallT or 0) + dt
			-- nose against a wall for a moment: back off, swing away from it, and re-route
			if u.WallT > 1.2 and u.Goal and not u.ReverseUntilE and backOffBlocked(u) then
				u.WallT = 0
			elseif u.WallT > 1.2 and u.Goal and not u.ReverseUntilE then
				TankNav.Count("EnemyWall")
				-- (stall memory: the spot it ran into costs the path-finder extra for a while, so the re-route goes
				--  another way - EnemyArmor had none, and every retry planned the same gap. Pathfinding Phase 0, P7)
				TankNav.MarkStall(u.Pos + dir * 4.5, "TankBlocked_" .. Kit.UserId, Kit.Junk(), u.Goal)
				-- (backing into a wall - a reverse leg - it pulls forward off it instead)
				u.WallT = 0; u.ReverseUntilE = now + 1.4; u.RevTurn = math.random() < 0.5 and 1 or -1; u.RevSign = backing and 1 or -1
				-- (the re-route after backing off follows the path-finder's waypoints round the obstacle, not the
				--  same straight short cut into it again)
				u.NoPullUntil = now + 20
			end
		else
			u.WallT = 0
		end
	end
	local np = u.Pos + look * u.Speed * dt
	-- other hulls (live tanks and wrecks, either side) are solid: don't push into them
	if math.abs(u.Speed) > 0.01 and not (u.Spec and u.Spec.Static) then
		local backing = u.Speed < 0
		local function blockedBy(o)
			if o == u or not o.Pos or o.Scrapped or (o.Spec and o.Spec.Static) then return false end
			local a, b = flat(u.Pos - o.Pos).Magnitude, flat(np - o.Pos).Magnitude
			return b < 5.8 and b < a
		end
		local hit = false
		-- (the recovery vehicle, boxed in on a narrow street by a hull it can't get round after two detours, may
		--  edge past it for a few seconds rather than give up the job - Recovery sets PassAllHullsUntil)
		local passAll = u.PassAllHullsUntil and now < u.PassAllHullsUntil
		if u.Convoy then
			-- (our support vehicles: real hull footprints - every hull, ours, the platoon's, the enemy's, wrecks -
			--  and our gun positions)
			u.HullBy = Convoy.HullStop(u, np, Battle.StaticHulls(), E.Units)
			hit = u.HullBy ~= nil
		elseif not passAll then
			for _, o in E.Units do if o.Model and o.Model.Parent and blockedBy(o) then hit = o break end end
			-- (the map's burnt-out wrecks are hulls too)
			if not hit then for _, o in Battle.StaticHulls() do if blockedBy(o) then hit = o break end end end
		end
		-- (a friendly support vehicle boxed in by your parked platoon may squeeze past it for a moment)
		if not hit and not u.Convoy and not (u.PassHullsUntil and now < u.PassHullsUntil) then for _, o in (Battle.PlayerHulls or {}) do if blockedBy(o) then hit = o break end end end
		if hit then
			if workspace:GetAttribute("NavProbe") then u.NavWhy = "hull " .. (typeof(hit) == "table" and hit.Model and hit.Model.Name or "?") end
			np = u.Pos; u.Speed = 0
			u.HullBlockT = (u.HullBlockT or 0) + dt
			-- parked behind a wreck for a while: find a way round it
			if u.HullBlockT > 2.5 and u.Path and u.Goal and now > (u.NextReplan or 0) and backOffBlocked(u) then
				u.HullBlockT = 0
			elseif u.HullBlockT > 2.5 and u.Path and u.Goal and now > (u.NextReplan or 0) then
				TankNav.Count("EnemyHullBlock")
				-- (the path-finder hardly sees a hull: mark the spot so the re-route goes round it - stall memory)
				TankNav.MarkStall(u.Pos + (backing and -look or look) * 4.5, "TankBlocked_" .. Kit.UserId, Kit.Junk(), u.Goal)
				u.NextReplan = now + 3; u.HullBlockT = 0; u.ReverseUntilE = now + 1.2; u.RevTurn = math.random() < 0.5 and 1 or -1; u.RevSign = backing and 1 or -1
			end
		else u.HullBlockT = 0 end
	end
	-- (our support vehicle braked to a stand behind a parked hull in its lane: after 3 s, plan round it)
	if u.Convoy and u.LaneBlocker and math.abs(u.Speed) < 0.3 and u.Path and u.Goal then
		u.LaneT = (u.LaneT or 0) + dt
		if u.LaneT > 3 and now > (u.NextReplan or 0) then
			u.LaneT = 0; u.NextReplan = now + 3; u.NoPullUntil = now + 10
			-- (the path-finder hardly sees a parked hull - a broken-down mate, a wreck - and routed straight
			--  back through it: first a detour spot off to the side of it, then a fresh route from there)
			local b = u.LaneBlocker
			local right = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw)):Cross(Vector3.yAxis)
			local fwdv = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
			local side = (b.Pos and flat(b.Pos - u.Pos):Dot(right) > 0) and -1 or 1
			local spot
			for _, off in { { 6.5, 4 }, { 8.5, 7 }, { 6, 1 }, { 10, 4 } } do
				for _, sg in { side, -side } do
					if not spot then
						local p = u.Pos + right * sg * off[1] + fwdv * off[2]
						local s = E.FindSpot(u, p, u.Yaw, nil, 2.5)
						if s and not KeepOut.SegmentHits(u.Pos, s, 2.5) then spot = s end
					end
				end
			end
			if spot then u.Path = { spot }; u.Arrived = false; u.AfterDetour = u.Goal else planPath(u, u.Goal) end
		end
	else u.LaneT = 0 end
	if u.ReverseUntilE and now < u.ReverseUntilE then
		-- backing off while swinging the nose away (a track-steered hull turns as it reverses; it used to snap
		-- 35 degrees round on the spot at the end, which looked like the vehicle spinning)
		np = u.Pos + look * (u.RevSign or -1) * 2.5 * dt
		u.Yaw += (u.RevTurn or 1) * math.rad(24) * dt
		-- (our support vehicles look behind them: backing off stops short of a hull or a gun pit - it used to
		--  reverse blind, the way two of them ended up locked together)
		if u.Convoy and Convoy.HullStop(u, np, Battle.StaticHulls(), E.Units) then
			np = u.Pos; u.ReverseUntilE = now
		end
		if now + dt >= u.ReverseUntilE and u.Goal then u.ReverseUntilE = nil; u.RevSign = nil; planPath(u, u.Goal) end
	end
	-- (our support vehicles: a turn on the spot doesn't swing the nose or tail into another hull or a gun pit)
	local turnBlock
	if u.Convoy and u.Yaw ~= yaw0 then
		turnBlock = Convoy.TurnStop(u, yaw0, Battle.StaticHulls(), E.Units)
		if turnBlock then u.Yaw = yaw0 end
	end
	if u.Convoy and workspace:GetAttribute("SupportDriveDebug") and now > (u.DbgT or 0) then
		u.DbgT = now + 0.25
		u.Model:SetAttribute("Dbg", string.format("path=%s arr=%s yield=%s lane=%s hullT=%.1f wall=%.1f turnBlk=%s retry=%s goal=%.1f vt=%.1f by=%s",
			u.Path and #u.Path or "-", tostring(u.Arrived), tostring(u.Yielding and (u.Yielding.Model and u.Yielding.Model.Name or "?")),
			tostring(u.LaneBlocker and (u.LaneBlocker.Model and u.LaneBlocker.Model.Name or "?")), u.HullBlockT or 0, u.WallT or 0,
			tostring(turnBlock ~= nil), tostring(u.RetryGoal ~= nil), u.Goal and flat(u.Goal - u.Pos).Magnitude or -1, u.SteerLastVt or 0,
			tostring(u.HullBy and (u.HullBy.KeepOut and "keepout" or (u.HullBy.Model and u.HullBy.Model.Name) or "?"))))
	end
	local g, gh = groundMid(np.X, np.Z, u.Pos.Y)
	-- (never out onto the river ice - unless it's already there, so it can drive off)
	local ice = TankNav.InRiver(np) and not TankNav.InRiver(u.Pos)
	local step = (gh and not gh.Instance:IsA("Terrain")) and STEP_PART or 2.4
	-- (a step it is already under is no step - rubble over its own middle: drive on at its height until it is out
	--  from under it, as our tanks do. Tester v2503: a hull under rubble in a shell hole could never move again)
	local under = false
	if g and not ice and g.Y - u.Pos.Y >= step and gh and not gh.Instance:IsA("Terrain") then
		local g0 = groundMid(u.Pos.X, u.Pos.Z, u.Pos.Y)
		under = g0 ~= nil and g0.Y - u.Pos.Y >= step
	end
	-- (a crack narrower than the hull - a slab-edge seam - is ridden over at the height of the ground either side,
	--  as our tanks do: Ground.Bridge. Enemy and support vehicles stopped at Tunisia's camp edge and the far edge of
	--  the Expansion2 slabs; v2520 follow-up)
	local probeOn = workspace:GetAttribute("NavProbe")
	if not under and not ice and not (g and g.Y - u.Pos.Y < step and u.Pos.Y - g.Y < 2.4) then
		local by = GroundSys.Bridge(np, u.Yaw, function(p)
			local q = groundMid(p.X, p.Z, u.Pos.Y)
			if q and q.Y - u.Pos.Y < 2.2 and u.Pos.Y - q.Y < 2.4 and not TankNav.InRiver(q) then return q end
		end)
		if by then
			g = Vector3.new(np.X, by, np.Z); gh = nil; step = 2.4
			if probeOn then u.NavWhy = "gap"; u.Model:SetAttribute("NavWhy", string.format("gap@%.1f", os.clock())) end
		elseif probeOn then
			u.NavWhy = "ground"; u.Model:SetAttribute("NavWhy", string.format("ground@%.1f", os.clock()))
		end
	end
	if under then
		u.Pos = Vector3.new(np.X, u.Pos.Y, np.Z)
	elseif g and not ice and g.Y - u.Pos.Y < step and u.Pos.Y - g.Y < 2.4 then
		u.Pos = Vector3.new(np.X, u.Pos.Y + (g.Y - u.Pos.Y) * math.min(1, dt * 12), np.Z)
	else
		u.Speed = 0
		if u.Path and now > (u.NextReplan or 0) and u.Goal then u.NextReplan = now + 2; planPath(u, u.Goal) end
		-- (stuck with no ground under it: if that's because it's inside a hillside, bring it up onto the surface)
		if not g and now > (u.BuryCheck or 0) then
			u.BuryCheck = now + 1
			local y = buriedLift(u.Pos)
			if y then u.Pos = Vector3.new(u.Pos.X, y, u.Pos.Z) end
		end
	end
	-- (a slow check while it sits still too: a parked vehicle never runs the probe above)
	if now > (u.BuryCheck2 or 0) then
		u.BuryCheck2 = now + 3
		local y = buriedLift(u.Pos)
		if y then u.Pos = Vector3.new(u.Pos.X, y, u.Pos.Z) end
	end

	-- the hull on its suspension (HullRide); towed guns just sit on their trails
	local lift, rideR = 0, 0
	if u.Spec and u.Spec.Static then
		local f = groundAt(u.Pos.X + look.X * 3.2, u.Pos.Z + look.Z * 3.2, u.Pos.Y)
		local b = groundAt(u.Pos.X - look.X * 3.2, u.Pos.Z - look.Z * 3.2, u.Pos.Y)
		local pitch = (f and b) and math.clamp(math.atan2(f.Y - b.Y, 6.4), -0.35, 0.35) or 0
		u.Pitch += (pitch - u.Pitch) * math.min(1, dt * 8)
	else
		local rideP
		lift, rideP, rideR = HullRide.Step(u, dt, rideGround, look, u.Speed)
		u.Pitch = rideP
	end
	local kp, kr = 0, 0
	if u.KickT0 then
		local t = now - u.KickT0
		if t < 1.2 then local env = (t < 0.05 and t / 0.05 or math.exp(-5.5 * (t - 0.05)) * math.cos(8.5 * (t - 0.05))); kp, kr = u.KickP * env, u.KickR * env else u.KickT0 = nil end
	end
	u.AP.Position = u.Pos + Vector3.new(0, lift, 0)
	u.AO.CFrame = CFrame.Angles(0, u.Yaw, 0) * CFrame.Angles(u.Pitch + kp, 0, kr + rideR)
	local s10 = math.floor(u.Speed * 2 + 0.5) / 2
	if s10 ~= u.LastSpd then u.LastSpd = s10; u.Model:SetAttribute("Speed", s10) end
end

-- ---------- tactics ----------
-- a hurt tank behind its own smoke backs 16 studs out of the line of fire, nose still on the threat (`from` points
-- from the tank toward the shooter)
local function backOff(u, from)
	if from.Magnitude <= 0.1 then return end
	local face = yawOf(from.Unit)
	-- (a spot 16 studs back with room for the hull and no hull on the straight way there: straight back first, then
	--  fanning out to 75 degrees. Straight back was often a parked mate or a wreck; the hull backed into it and stuck)
	local function clearOfHulls(a, b)
		local ab = flat(b - a)
		local function near(o)
			if o == u or not o.Pos or o.Scrapped then return false end
			local ap = flat(o.Pos - a)
			local t = ab.Magnitude > 0 and math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1) or 0
			return (ap - ab * t).Magnitude < 6.2
		end
		for _, o in E.Units do if o.Model and o.Model.Parent and not (o.Spec and o.Spec.Soft) and near(o) then return false end end
		for _, o in Battle.StaticHulls() do if near(o) then return false end end
		for _, o in (Battle.PlayerHulls or {}) do if near(o) then return false end end
		return true
	end
	local back
	for _, a in { 0, 25, -25, 50, -50, 75, -75 } do
		local dir = CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(-from.Unit)
		local q = u.Pos + dir * 16
		local g = groundAt(q.X, q.Z, u.Pos.Y + 3)
		if g and math.abs(g.Y - u.Pos.Y) < 4 and not TankNav.InRiver(g, 2) and not TankNav.InLabel(g, "TankNoGo", 2) and open(g, face) and clearOfHulls(u.Pos, g) then back = g break end
	end
	if not back then u.FinalYaw = face; u.Relocated = true; TankNav.Count("BackOffNoRoom") return end
	pcall(E.MoveTo, u, back, face, face)
	-- (under way at once: Arrived stayed true until the route came back, and the line below turned the state
	--  straight back to "Holding" - the back-off never showed as "Repositioning")
	if u.Goal == back then u.Arrived = false end
	u.Relocated = true
	u.Model:SetAttribute("State", "Repositioning")
end
local function tactics(u, now)
	if u.Spec and u.Spec.Static then return end     -- towed guns hold their emplacement
	if u.Spec.Soft or u.Destroyed then return end
	-- (Studio test hook, NavProbe on: the attribute NavTestBackOff = the shooter's position on an enemy tank stages
	--  the smoke retreat at once, for the Tester's capture. Never in a live server.)
	local tb = RunService:IsStudio() and workspace:GetAttribute("NavProbe") and u.Model:GetAttribute("NavTestBackOff")
	if typeof(tb) == "Vector3" then
		u.Model:SetAttribute("NavTestBackOff", nil)
		if u.SmokeKind and (u.SmokeLeft or 0) > 0 then pcall(TC.Smoke, u) end
		backOff(u, flat(tb - u.Pos))
	end
	-- roamers: patrol between their anchor points; anything spotted -> stop and fight it
	local R = u.Roam
	if R then
		local engaged = false
		for c, t in u.Known do if c.Pos and not c.Destroyed and not c.Dead and now - t < 8 then engaged = true break end end
		if engaged then
			if R.Moving then
				R.Moving = nil; u.Path = nil; u.Arrived = true; u.FinalYaw = u.Yaw
				u.Model:SetAttribute("State", "Engaging")
			end
			R.Next = now + math.random(10, 18)
		elseif R.Moving then
			if u.Arrived or now - R.Moving > 45 then
				R.Moving = nil; u.Path = nil; u.Arrived = true
				R.Next = now + math.random(12, 22)
				u.Model:SetAttribute("State", "Patrolling")
			end
		elseif u.Arrived and now > R.Next and #R.Points > 0 then
			local i = R.I
			if #R.Points > 1 then repeat i = math.random(#R.Points) until i ~= R.I end
			R.I = i
			local a = R.Points[i]
			local ang = math.random() * math.pi * 2
			local goal = a + Vector3.new(math.cos(ang), 0, math.sin(ang)) * math.random() * R.Radius
			local g = groundAt(goal.X, goal.Z, a.Y) or goal
			local face = u.Threat and yawOf(u.Threat) or u.Yaw
			R.Moving = now; u.Relocated = nil
			E.MoveTo(u, g, face + math.rad(28) * (math.random() < 0.5 and -1 or 1))
			u.Model:SetAttribute("State", "Patrolling")
		end
	end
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
	-- smoke: a tank fitted with launchers (TankCombat.SmokeOf) that takes a hit while it's already badly hurt
	-- screens itself and backs off out of the line of fire; now and then a crew pops smoke on the first hit
	-- just to break contact. (Same launchers and counts as the player's: no smoke on tanks that had none.)
	if u.Side == "Axis" and u.SmokeKind and (u.SmokeLeft or 0) > 0 and u.LastHit and now - u.LastHit < 1
		and u.LastHit ~= u.SmokeHit and not u.InSafe then
		u.SmokeHit = u.LastHit
		local hurt = u.Health < (u.MaxHealth or 100) * 0.55
		if hurt or math.random() < 0.2 then
			local ok = TC.Smoke(u)
			if ok then
				Battle.Text(u.Pos + Vector3.new(0, 5, 0), u.Spec.Short .. " is laying smoke", Color3.fromRGB(220, 220, 215))
				-- behind the screen it reverses out, still facing the threat
				if hurt and u.LastHitDir and not u.Spec.Static then backOff(u, flat(-u.LastHitDir)) end
			end
		end
	end
	-- hit from the flank or rear: relocate once to cover that direction, then hold
	if u.LastHit and now - u.LastHit < 1 and not u.Relocated and u.LastHitDir then
		local from = flat(-u.LastHitDir)
		local rel = math.abs(wrap(yawOf(from) - u.Yaw))
		if rel > math.rad(70) and from.Magnitude > 0.1 then
			u.Relocated = true; u.RelocT = now
			local avoid = {}
			for _, o in E.Units do if o ~= u and not o.Destroyed then table.insert(avoid, o.Pos) end end
			-- (our support vehicles keep clear of the platoon too)
			if u.Convoy then for _, o in Battle.PlayerHulls or {} do if o.Pos then table.insert(avoid, o.Pos) end end end
			local p, yaw = E.FindPosition(u.Pos, from.Unit, nil, avoid, 16, u)
			if p and flat(p - u.Pos).Magnitude > 3 then
				-- (a spot further from the shooter is backed into, nose swinging onto him: Steer's reverse legs)
				E.MoveTo(u, p, yaw + (u.Spec.Casemate and 0 or math.rad(28)), yawOf(from.Unit))
				u.Arrived = false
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
-- (Studio test hook, never in a live server: workspace EnemyPause = true pauses every enemy vehicle - no driving,
--  sensing, tactics or firing - and TestPaused = true on one enemy vehicle's model pauses just that one. It can
--  still be hit and knocked out. Our own support vehicles and the ARV (Side "Allied") are never paused. 13 Dec 2026)
local STUDIO = RunService:IsStudio()
local function testPaused(u)
	return STUDIO and u.Side ~= "Allied" and (workspace:GetAttribute("EnemyPause") == true or (u.Model and u.Model:GetAttribute("TestPaused") == true))
end
Kit.Bind(RunService.Heartbeat, function(dt)
	dt = math.min(dt, 0.1)
	local now = os.clock()
	local dbg = workspace:GetAttribute("SupportDriveDebug") and os.clock()
	Convoy.Frame(E.Units)
	local alive, tanks = {}, {}
	local mates = { Axis = {}, Allied = {} }   -- radio contacts are shared only with your own side
	for _, u in E.Units do
		if not u.Destroyed then
			table.insert(alive, u)
			if not u.Spec.Soft then table.insert(tanks, u); table.insert(mates[u.Side] or mates.Axis, u) end
		end
	end
	for _, u in alive do
		if STUDIO and testPaused(u) then u.Speed = 0; continue end
		if u.DeployHold then continue end      -- (still being deployed with the rest of the front: PerfLoad)
		local ok, err = pcall(drive, u, dt)
		if not ok then warn("[EnemyArmor drive] " .. tostring(err)) end
		-- our support vehicles (tanks and the soft-skinned mobile AA alike), five times a second:
		if u.Convoy and now > (u.NextConvoy or 0) then
			u.NextConvoy = now + 0.2
			-- (in the base camp they are in the safe zone like the platoon and the recovery vehicle: nothing
			--  targets them there and their guns stay silent. They never were - enemy tanks knocked support
			--  tanks and the Wirbelwind out while they formed up in camp. E.InCamp is set by Events.)
			if E.InCamp then
				local safe = E.InCamp(u.Pos) == true
				if safe ~= (u.InSafe == true) then u.InSafe = safe; u.Model:SetAttribute("Safe", safe) end
			end
			-- (a platoon tank, or a senior support vehicle, waiting on this one: it pulls aside)
			local ok4, err4 = pcall(Convoy.MakeWay, u, now, E.FindSpot, E.MoveTo)
			if not ok4 then warn("[EnemyArmor makeway] " .. tostring(err4)) end
		end
		if not u.Spec.Soft then
			if now > (u.NextSense or 0) then
				u.NextSense = now + 0.2
				local ok2, err2 = pcall(TC.Sense, u, now, mates[u.Side] or tanks)
				if not ok2 then warn("[EnemyArmor sense] " .. tostring(err2)) end
				pcall(tactics, u, now)
			end
			local ok3, err3 = pcall(TC.Step, u, dt, now)
			if not ok3 then warn("[EnemyArmor combat] " .. tostring(err3)) end
		end
	end
	-- (Studio measurement: workspace SupportDriveDebug = true -> _EADriveMs, a running average of this step)
	if dbg then workspace:SetAttribute("_EADriveMs", math.floor(((workspace:GetAttribute("_EADriveMs") or 0) * 0.98 + (os.clock() - dbg) * 1000 * 0.02) * 1000) / 1000) end
end)
return E
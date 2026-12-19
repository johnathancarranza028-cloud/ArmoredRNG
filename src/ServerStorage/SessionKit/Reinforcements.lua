--[[
	Reinforcements (session) — the enemy brings up armour when it starts losing.
	  · Strength = men alive + 4 per original tank alive (towed AT guns and trucks don't count), measured once
	    the front's garrison and armour are in place.
	  · At 75% and again at 50% of that, a column of tanks drawn at random from the front's own enemy list
	    (AreaDefs.Armour: era-accurate) assembles at the enemy's rear, waits a few seconds (era().Assemble), then drives up
	    and digs in on the SECOND-LINE point (one behind the front line) nearest your tanks, hull toward you.
	    It doesn't drop into the fight you're already in; you meet it on your next push (or the front-line
	    point if no second line is left).
	  · Size: 2 tanks, or 3 when you have 4+ tanks alive; never more than one heavy per column. Each pays the
	    normal kill bounty. Nothing happens in the tutorial or once the front is cleared.
	  · The war grows as it goes on (by the front's Year): 1943-44 fronts send one more tank per column and a
	    third wave at 30%; 1945 fronts one more again (up to 5), four waves (80/60/40/25%) and a quicker
	    assembly. The 1940-42 fronts are unchanged.
	  · Warnings: when the column is spotted assembling, and when it moves off (with the point's name).
]]
local Kit = require(script.Parent.Kit)
local TextCase = require(game.ReplicatedStorage.Squads:WaitForChild("TextCase"))   -- UTF-8-aware upper (accented place names)
local ZoneMap = require(script.Parent.ZoneMap)
local Battle = require(script.Parent.Battle)
local EA = require(script.Parent.EnemyArmor)
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local Feed = game.ReplicatedStorage.Squads.SupplyFeed

local TANK_WEIGHT = 4
-- escalation by the front's year (AreaDefs Year)
local function era()
	local y = tonumber(ZoneMap.Def and ZoneMap.Def.Year) or 1942
	if y >= 1945 then return { Thresholds = { 0.8, 0.6, 0.4, 0.25 }, Extra = 2, Assemble = 11 }
	elseif y >= 1943 then return { Thresholds = { 0.75, 0.5, 0.3 }, Extra = 1, Assemble = 13 }
	else return { Thresholds = { 0.75, 0.5 }, Extra = 0, Assemble = 15 } end
end

local R = {}
local base, wave, gen = nil, 0, 0
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

local function strength()
	local men = 0
	for s in Battle.Soldiers do if not s.Dead then men += 1 end end
	local tanks = 0
	for _, u in EA.Units do
		if not u.Destroyed and not u.Reinforcement and u.Side ~= "Allied" and u.Spec and not u.Spec.Soft and not u.Spec.Static then tanks += 1 end
	end
	return men + TANK_WEIGHT * tanks, men, tanks
end
-- your live tanks
local function myTanks()
	local out = {}
	for _, t in Kit.AllTanks() do
		if t.PrimaryPart and t:GetAttribute("State") ~= "Destroyed" then table.insert(out, t.PrimaryPart.Position) end
	end
	return out
end
local function camp()
	local a = Kit.AreaFolder()
	local z = a and a:FindFirstChild("Zones")
	local c = z and z:FindFirstChild("CampAssembly")
	return c and c.Position or Vector3.zero
end
local function axis(z) local zd = ZoneMap.Data.Zones[z]; return zd and not zd.home and ZoneMap.Owner(z) ~= "Allied" end
-- steps from the nearest point you hold
local function depth()
	local d, q = {}, {}
	for z = 1, ZoneMap.Count do if ZoneMap.Owner(z) == "Allied" then d[z] = 0; table.insert(q, z) end end
	while #q > 0 do
		local z = table.remove(q, 1)
		for _, n in ZoneMap.Neighbors[z] do if not d[n] then d[n] = d[z] + 1; table.insert(q, n) end end
	end
	return d
end

-- a place to drive off from: open ground (nothing solid in a box well bigger than a tank) with a path to `goal`
local PFS = game:GetService("PathfindingService")
local function spawnSpot(start, goal, used)
	local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { workspace:FindFirstChild("Squads") }
	local A = Kit.AreaFolder(); if A and A:FindFirstChild("Zones") then table.insert(ex, A.Zones) end
	rp.FilterDescendantsInstances = ex
	local op = Kit.OP(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = ex
	local tries = 0
	for ring = 0, 6 do
		local r = ring * 7
		local n = ring == 0 and 1 or ring * 6
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2 + ring * 0.5
			local x, z = start.X + math.cos(a) * r, start.Z + math.sin(a) * r
			local h = workspace:Raycast(Vector3.new(x, start.Y + 30, z), Vector3.new(0, -60, 0), rp)
			if h and h.Instance and h.Instance.CanCollide and math.abs(h.Normal.Y) > 0.9 then
				local g = h.Position
				local spaced = true
				for _, o in used do if flat(o - g).Magnitude < 9 then spaced = false break end end
				if spaced then
					local clear = true
					for _, q in workspace:GetPartBoundsInBox(CFrame.new(g + Vector3.new(0, 2.8, 0)), Vector3.new(9, 3.4, 9), op) do
						if q.CanCollide then clear = false break end
					end
					if clear then
						tries += 1
						local path = PFS:CreatePath({ AgentRadius = 3, AgentHeight = 4.5, AgentCanJump = false, WaypointSpacing = 5, Costs = { TankNoGo = 40, TankRiver = math.huge } })
						local ok = pcall(function() path:ComputeAsync(g, goal) end)
						local good = ok and path.Status == Enum.PathStatus.Success
						path:Destroy()   -- (only the answer is needed: the Path used to stay in memory, 13 Dec 2026)
						if good then return g end
						if tries >= 10 then return nil end
					end
				end
			end
		end
	end
end

-- which tanks: random from the front's list, at most one heavy
local function pick(n)
	-- (common workhorses only - a rare tank on the list doesn't keep coming back: C.FillerPool)
	local pool = C.FillerPool((ZoneMap.Def and ZoneMap.Def.Armour) or {}, function(_, t) return not t.Soft and not t.Static and t.Type ~= "AT" and t.Type ~= "Artillery" end)
	if #pool == 0 then return {} end
	local counts = {}   -- (balanced within this column, so it's a mix of the list's tanks)
	local out, heavy = {}, false
	for _ = 1, n do
		local id
		for _ = 1, 12 do
			id = C.BalancedPick(pool, counts)
			if C.Tanks[id].Type ~= "Heavy" or not heavy then break end
		end
		if C.Tanks[id].Type == "Heavy" then heavy = true end
		counts[id] = (counts[id] or 0) + 1
		table.insert(out, id)
	end
	return out
end

local function send()
	local mine = myTanks()
	local centre = camp()
	if #mine > 0 then
		local s = Vector3.zero
		for _, p in mine do s += p end
		centre = s / #mine
	end
	local d = depth()
	-- where to: the second-line enemy point nearest your tanks (else the front-line one)
	local target, td
	for _, want in { 2, 1 } do
		for z = 1, ZoneMap.Count do
			if axis(z) and d[z] == want then
				local dist = flat(ZoneMap.FlagPos(z) - centre).Magnitude
				if not td or dist < td then target, td = z, dist end
			end
		end
		if target then break end
	end
	if not target then return false end
	-- from where: the enemy point deepest behind the line (furthest from your tanks among the deepest)
	local from, fd, fdist = nil, -1, -1
	for z = 1, ZoneMap.Count do
		if axis(z) and z ~= target then
			local dz = d[z] or 0
			local dist = flat(ZoneMap.FlagPos(z) - centre).Magnitude
			if dz > fd or (dz == fd and dist > fdist) then from, fd, fdist = z, dz, dist end
		end
	end
	local tflag = ZoneMap.FlagPos(target)
	local start
	if from then
		start = ZoneMap.FlagPos(from)
	else
		-- only one enemy point left: come in from behind it
		local away = flat(tflag - centre)
		away = away.Magnitude > 1 and away.Unit or Vector3.new(0, 0, -1)
		start = tflag + away * 45
	end
	local threat = flat(centre - tflag)
	threat = threat.Magnitude > 1 and threat.Unit or Vector3.new(0, 0, 1)
	local E = era()
	local ids = pick((#mine >= 4 and 3 or 2) + E.Extra)
	if #ids == 0 then return false end
	local names = {}
	for _, id in ids do table.insert(names, C.Tanks[id].Short) end
	local zname = ZoneMap.Data.Zones[target].name ~= "" and ZoneMap.Data.Zones[target].name or "the front line"
	local fname = from and ZoneMap.Data.Zones[from].name ~= "" and ZoneMap.Data.Zones[from].name or "behind their lines"
	Kit.FireAll(Feed, 0, string.format("RECON: enemy armour (%s) assembling at %s!", table.concat(names, ", "), TextCase.upper(fname)))
	local my = gen
	task.wait(E.Assemble)
	if my ~= gen or not Kit.Alive() or ZoneMap.Cleared() then return false end
	if not axis(target) then
		-- you took it while they were assembling: they go for the next point back instead
		local d2, best, bd = depth(), nil, nil
		for z = 1, ZoneMap.Count do
			if axis(z) and (d2[z] == 1 or d2[z] == 2) then
				local dist = flat(ZoneMap.FlagPos(z) - tflag).Magnitude
				if not bd or dist < bd then best, bd = z, dist end
			end
		end
		if not best then return false end
		target = best; tflag = ZoneMap.FlagPos(target)
		zname = ZoneMap.Data.Zones[target].name ~= "" and ZoneMap.Data.Zones[target].name or "the front line"
	end
	local used, holds, sent = {}, {}, 0
	for _, u in EA.Units do if not u.Destroyed then table.insert(holds, u.Pos) end end
	for _, id in ids do
		local sp = spawnSpot(start, tflag, used)
		if sp then
			table.insert(used, sp)
			local toward = flat(tflag - sp)
			local yaw = toward.Magnitude > 1 and math.atan2(-toward.X, -toward.Z) or 0
			local u = EA.Spawn(id, CFrame.new(sp) * CFrame.Angles(0, yaw, 0), { Zone = target, Threat = threat })
			if u then
				u.Reinforcement = true
				local hp, hyaw = EA.FindPosition(tflag, threat, target, holds, 26)
				hp = hp or (tflag + Vector3.new(math.random(-8, 8), 0, math.random(-8, 8)))
				table.insert(holds, hp)
				local angle = u.Spec.Casemate and 0 or math.rad(28) * (math.random() < 0.5 and -1 or 1)
				EA.MoveTo(u, hp, (hyaw or math.atan2(-threat.X, -threat.Z)) + angle)
				u.Arrived = false     -- (the route is planned asynchronously: don't let it count as parked meanwhile)
				u.Model:SetAttribute("State", "Repositioning")
				u.Model:SetAttribute("Reinforcement", true)
				sent += 1
				-- stuck guard: no progress for 10 s -> plan the route again (up to 3 times)
				task.spawn(function()
					local last, tries = u.Pos, 0
					task.wait(2)     -- (the route is planned asynchronously; Arrived goes false once it is)
					while Kit.Alive() and not u.Destroyed and not u.Arrived and tries < 3 do
						task.wait(10)
						if u.Destroyed or u.Arrived then break end
						if flat(u.Pos - last).Magnitude < 4 then tries += 1; EA.MoveTo(u, hp, u.FinalYaw) end
						last = u.Pos
					end
				end)
			end
		end
	end
	if sent == 0 then return false end
	Kit.FireAll(Feed, 0, string.format("ENEMY REINFORCEMENTS: %d tanks (%s) moving up to dig in at %s", sent, table.concat(names, ", "), TextCase.upper(zname)))
	Battle.Text(tflag + Vector3.new(0, 8, 0), "Enemy armour moving up!", Color3.fromRGB(255, 120, 90))
	print(string.format("[Reinforce] %s / %s: wave %d -> %s (%s)", Kit.Player.Name, ZoneMap.Area, wave, zname, table.concat(ids, ",")))
	return true
end

-- (re)arm for the current front: measure the garrison once it's all in place
local function arm()
	gen += 1
	local my = gen
	base, wave = nil, 0
	task.wait(6)
	-- (PerfLoad, 17 Dec 2026: the garrison and the armour are placed over a few frames now; the strength is
	--  measured once both stand, as it was when they were placed in one frame)
	local t = os.clock()
	while (Kit.GarrisonDeploying or EA.DeployThread) and my == gen and Kit.Alive() and os.clock() - t < 30 do task.wait(0.25) end
	if my ~= gen or not Kit.Alive() then return end
	if ZoneMap.Def and ZoneMap.Def.Tutorial then return end
	local s, men, tanks = strength()
	if s > 0 then base = s end
	print(string.format("[Reinforce] %s / %s: enemy strength %d (%d men, %d tanks)", Kit.Player.Name, ZoneMap.Area, s, men, tanks))
end
ZoneMap.Changed:Connect(function() task.spawn(arm) end)
task.spawn(arm)

task.spawn(function()
	while Kit.Alive() do
		task.wait(3)
		-- (an Invasion event is its own counter-push: waves wait until it's over)
		local TH = era().Thresholds
		if base and wave < #TH and Kit.EventActive ~= "Invasion" and not (ZoneMap.Def and ZoneMap.Def.Tutorial) and not ZoneMap.Cleared() then
			local s = strength()
			Kit.Folder:SetAttribute("EnemyStrength", s / base)
			if s / base <= TH[wave + 1] then
				wave += 1
				local ok, err = pcall(send)
				if not ok then warn("[Reinforce] " .. tostring(err)) end
			end
		end
	end
end)

-- admin panel: send the next wave now
function R.Force()
	if wave < #era().Thresholds then wave += 1 end
	local ok, err = pcall(send)
	if not ok then warn("[Reinforce] " .. tostring(err)) end
	return ok
end
-- Studio testing: Kit.Folder:SetAttribute("ForceReinforce", true) sends the next wave now
if game:GetService("RunService"):IsStudio() then
	Kit.Folder:GetAttributeChangedSignal("ForceReinforce"):Connect(function()
		if Kit.Folder:GetAttribute("ForceReinforce") then
			Kit.Folder:SetAttribute("ForceReinforce", nil)
			if wave < #era().Thresholds then wave += 1 end
			local ok, err = pcall(send)
			if not ok then warn("[Reinforce] " .. tostring(err)) end
		end
	end)
end
return R

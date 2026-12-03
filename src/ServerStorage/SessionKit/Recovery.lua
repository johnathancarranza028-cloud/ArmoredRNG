--[[
	Recovery (session) — knocked-out enemy vehicles are stripped for Supplies by an armoured recovery vehicle
	(your nation's: M32 TRV, Bergepanther, T-34-T, Se-Ri), not by your tanks.
	  • click a wreck (or its SCRAP tag; controller A / phone tap work too): it's added to the recovery queue
	  • the ARV rolls out of camp, drives to each queued wreck in turn, swings its crane over it and strips it
	    (~6 s) - the Supplies are paid when the job is done - then heads home and parks in camp
	  • it's unarmed and enemy tanks WILL shoot it: if it's knocked out, the wrecks it hadn't reached stay
	    where they are, and a replacement is ready after REPLACE_T seconds
	Kit.Recover(wreckUnit) is called by SquadServer's "Scrap" order.
]]
local Kit = require(script.Parent.Kit)
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local EA = require(script.Parent.EnemyArmor)
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local Profiles = require(game.ServerStorage.Profiles)
local player = Kit.Player

local REPLACE_T = 45
local WORK_T = 6
local WRECK_T = 20        -- a knocked-out ARV's wreck fades away after this (or as soon as the next one rolls out)
local deadWreck = nil     -- the last ARV's wreck, still on the field
local queue = {}          -- wreck units waiting
local arv = nil           -- the unit in the field
local busy = false
local readyAt = 0
local gen = 0

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
-- (a party shares one recovery vehicle; what it strips pays everyone - Kit.Pay)
local function say(t) (Kit.RecoverBy or player):SetAttribute("TargetFeedback", t .. "|" .. tostring(os.clock())) end
local function camp()
	local Z = Battle.Area():FindFirstChild("Zones")
	local a = Z and (Z:FindFirstChild("CampAssembly") or Z:FindFirstChild("RallyPoint"))
	return a and (a.Position - Vector3.new(0, a.Size.Y / 2, 0)) or Vector3.zero
end
local function inCamp(p)
	local Z = Battle.Area() and Battle.Area():FindFirstChild("Zones")
	local c = Z and Z:FindFirstChild("BaseCampArea")
	if not c then return flat(p - camp()).Magnitude < 30 end
	local l = c.CFrame:PointToObjectSpace(p)
	return math.abs(l.X) <= c.Size.X / 2 and math.abs(l.Z) <= c.Size.Z / 2
end
local function groundAt(p)
	local rp = Battle.ShotParams({ workspace:FindFirstChild("Squads"), workspace:FindFirstChild("Support_" .. Kit.UserId), workspace:FindFirstChild("Enemies_" .. Kit.UserId) })
	local h = workspace:Raycast(p + Vector3.new(0, 25, 0), Vector3.new(0, -60, 0), rp)
	return h and h.Position or p
end
-- (it lives under workspace.Squads like every other vehicle, so the clients give it an engine, track and
-- wheel animation, exhaust and lights)
local function folder()
	local sq = workspace:FindFirstChild("Squads")
	if not sq then sq = Instance.new("Folder"); sq.Name = "Squads"; sq.Parent = workspace end
	local f = sq:FindFirstChild("_Recovery_" .. Kit.UserId)
	if not f then f = Instance.new("Folder"); f.Name = "_Recovery_" .. Kit.UserId; f.Parent = sq end
	return f
end

-- a solid body for shells and infantry; players walk straight through it (it mustn't shove you about in
-- camp); vehicles already treat it as a hull to keep clear of
local PS = game:GetService("PhysicsService")
pcall(function() PS:RegisterCollisionGroup("ARVBody") end)
for _, g in PS:GetRegisteredCollisionGroups() do
	pcall(function() PS:CollisionGroupSetCollidable("ARVBody", g.name, g.name == "Infantry") end)
end
local function addHitbox(u)
	local m, root = u.Model, u.Root
	local hs = m:GetAttribute("HullSize") or Vector3.new(4.4, 4, 8)
	local hb = Instance.new("Part"); hb.Name = "Hitbox"; hb.Transparency = 1; hb.CanCollide = true; hb.CanQuery = false; hb.CanTouch = false
	hb.Massless = true; hb.Anchored = false; hb.CollisionGroup = "ARVBody"
	-- (kept clear of the ground so it never drags on it)
	hb.Size = Vector3.new(hs.X, math.max(1, hs.Y - 0.9), hs.Z)
	hb.CFrame = root.CFrame * CFrame.new(0, 0.9 + hb.Size.Y / 2, 0)
	local w = Instance.new("WeldConstraint"); w.Part0 = root; w.Part1 = hb; w.Parent = hb
	hb.Parent = m
end

-- the crane boom on a hinge (a Motor6D at its foot), so it swings by turning the joint instead of moving
-- parts that are welded into the vehicle (that dragged the whole vehicle round with it)
local function rigBoom(u)
	local gear = u.Model:FindFirstChild("Recovery")
	local boom = gear and gear:FindFirstChild("Boom")
	local foot = boom and boom:GetAttribute("PivotLocal")
	if not foot then return end
	local root = u.Root
	local hinge = Instance.new("Part"); hinge.Name = "BoomHinge"; hinge.Size = Vector3.one * 0.2; hinge.Transparency = 1
	hinge.CanCollide = false; hinge.CanQuery = false; hinge.CanTouch = false; hinge.Massless = true; hinge.Anchored = false
	hinge.CFrame = root.CFrame * CFrame.new(foot)
	hinge.Parent = boom
	for _, p in boom:GetDescendants() do
		if p:IsA("BasePart") and p ~= hinge then
			for _, j in p:GetChildren() do if j:IsA("WeldConstraint") or j:IsA("Weld") then j:Destroy() end end
			local w = Instance.new("WeldConstraint"); w.Part0 = hinge; w.Part1 = p; w.Parent = p
		end
	end
	local mo = Instance.new("Motor6D"); mo.Name = "BoomMotor"; mo.Part0 = root; mo.Part1 = hinge
	mo.C0 = CFrame.new(foot); mo.C1 = CFrame.identity; mo.Parent = root
	u.BoomMotor = mo; u.BoomFoot = foot
end

-- a working noise: the winch and spanners on the wreck
local function clank(u)
	local s = Instance.new("Sound"); s.SoundId = "rbxassetid://9116684830"; s.Volume = 0.8; s.PlaybackSpeed = 0.75 + math.random() * 0.35
	s.RollOffMinDistance = 10; s.RollOffMaxDistance = 160; s.Parent = u.Root; s:Play()
	game:GetService("Debris"):AddItem(s, 3)
end
local function publish()
	local n = #queue
	Kit.SetAll("RecoveryQueue", n)
	Kit.SetAll("RecoveryState", arv and (busy and "Working" or "Driving") or (os.clock() < readyAt and "Replacing" or "Ready"))
	Kit.SetAll("RecoveryReadyAt", workspace:GetServerTimeNow() + math.max(0, readyAt - os.clock()))
end

-- the crane boom swung down over the wreck and back up (eased in and out, with the winch working)
local function swingBoom(u, down: boolean)
	local mo = u.BoomMotor
	if not (mo and mo.Parent) then return end
	local from, to = down and 0 or math.rad(-28), down and math.rad(-28) or 0
	clank(u)
	for k = 1, 24 do
		if not u.Root.Parent then return end
		local s = k / 24
		s = s * s * (3 - 2 * s)
		mo.C0 = CFrame.new(u.BoomFoot) * CFrame.Angles(from + (to - from) * s, 0, 0)
		task.wait(0.05)
	end
end

local function strip(w)
	if w.Scrapped or not (w.Model and w.Model.Parent) then return false end
	w.Scrapped = true
	local val = w.Model:GetAttribute("ScrapValue") or 15
	local name = w.Model:GetAttribute("ScrapName") or "wreck"
	if val > 0 then
		Kit.Pay(val, "Recovered " .. name)
		Battle.Text(w.Pos + Vector3.new(0, 5, 0), "Recovered " .. name .. "  +" .. val, Color3.fromRGB(240, 200, 90))
	else
		Battle.Text(w.Pos + Vector3.new(0, 5, 0), name .. " wreck towed off the road", Color3.fromRGB(200, 200, 190))
	end
	local m = w.Model
	m:SetAttribute("ScrapValue", nil); m:SetAttribute("Scrapped", true); m:SetAttribute("Recovering", nil)
	task.spawn(function()
		local parts = {}
		for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.CanCollide = false; q.CanQuery = false; table.insert(parts, q) end end
		for k = 1, 15 do
			task.wait(0.08)
			for _, q in parts do if q.Parent then q.Transparency = math.max(q.Transparency, k / 15) end end
		end
		m:Destroy()
	end)
	return true
end

-- a dead ARV's wreck: fade it out and remove it (only once)
local function clearWreck(m)
	if not (m and m.Parent) or m:GetAttribute("Clearing") then return end
	m:SetAttribute("Clearing", true)
	if deadWreck == m then deadWreck = nil end
	task.spawn(function()
		local parts = {}
		for _, q in m:GetDescendants() do
			if q:IsA("BasePart") then q.CanCollide = false; q.CanQuery = false; table.insert(parts, q)
			elseif q:IsA("ParticleEmitter") or q:IsA("Fire") or q:IsA("Smoke") then q.Enabled = false end
		end
		for k = 1, 15 do
			for _, q in parts do if q.Parent then q.Transparency = math.max(q.Transparency, k / 15) end end
			task.wait(0.08)
		end
		m:Destroy()
	end)
end

local function despawn(u)
	if not u then return end
	u.Destroyed = true
	Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil
	local k = table.find(EA.Units, u); if k then table.remove(EA.Units, k) end
	local m = u.Model
	if m then
		task.spawn(function()
			for k2 = 1, 10 do
				for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.Transparency = math.max(q.Transparency, k2 / 10) end end
				task.wait(0.08)
			end
			m:Destroy()
		end)
	end
end

-- drive to a point and wait until there (or it's gone / stuck for too long). Not getting anywhere for a few
-- seconds: plan the route again (round whatever it's nosing into)
-- a hull parked in the way (your own tanks holding a point, a wreck): the path-finder doesn't know about
-- vehicles, so pick a way round it - a point beside it, on the side that's clear and nearer the goal
local function hullAhead(u)
	local look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local best, bd
	local function test(o)
		if o == u or not o.Pos or o.Scrapped then return end
		local v = flat(o.Pos - u.Pos)
		local fwd = v:Dot(look)
		if fwd > 0 and fwd < 11 and math.abs(v:Dot(look:Cross(Vector3.yAxis))) < 6 and (not bd or fwd < bd) then best, bd = o, fwd end
	end
	for _, o in EA.Units do if o.Model and o.Model.Parent then test(o) end end
	for _, o in Battle.PlayerHulls or {} do test(o) end
	return best
end
local function detourPoint(u, o, goal)
	local look = flat(o.Pos - u.Pos); look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
	local right = look:Cross(Vector3.yAxis)
	local best, bd
	for _, side in { 1, -1 } do
		for _, off in { 7.5, 10, 13, 16, 20 } do
			local p = groundAt(o.Pos + right * side * off + look * 2)
			local free = math.abs(p.Y - u.Pos.Y) < 2.5
			if free then
				for _, q in EA.Units do if q ~= u and q.Pos and q.Model and q.Model.Parent and not q.Scrapped and flat(q.Pos - p).Magnitude < 6 then free = false break end end
				for _, q in Battle.PlayerHulls or {} do if q.Pos and flat(q.Pos - p).Magnitude < 6 then free = false break end end
			end
			if free then
				local d = flat(p - goal).Magnitude + off
				if not bd or d < bd then best, bd = p, d end
				break
			end
		end
	end
	return best
end
local function goTo(u, p: Vector3, near: number, timeout: number, g, yaw: number?)
	local d = flat(p - u.Pos)
	local fy = yaw or (d.Magnitude > 1 and math.atan2(-d.X, -d.Z) or u.Yaw)
	EA.MoveTo(u, p, fy)
	local t0 = os.clock()
	local lastP, lastT, tries = u.Pos, os.clock(), 0
	u.BestDG = nil
	while os.clock() - t0 < timeout do
		if g ~= gen or u.Destroyed or not Kit.Alive() then return false end
		if flat(u.Pos - p).Magnitude < near then return true end
		if u.Arrived and not u.Path and flat(u.Pos - p).Magnitude < near * 2.2 then return true end
		if u.Arrived and not u.Path and os.clock() - t0 > 3 and not u.RetryGoal then EA.MoveTo(u, p, fy) end
		-- (progress = getting closer to the goal; shunting back and forth in front of an obstacle isn't)
		local dg = flat(u.Pos - p).Magnitude
		if dg < (u.BestDG or math.huge) - 1.5 then u.BestDG = dg; lastP, lastT = u.Pos, os.clock()
		elseif os.clock() - lastT > 4 then
			lastT = os.clock(); tries += 1
			if tries >= 9 then break end
			-- pinned against something it can't drive out of (every 3rd stall): ease a few studs on toward the
			-- goal onto open ground, then carry on from there
			if tries % 3 == 0 and EA.OpenNear then
				local dir = flat(p - u.Pos)
				local spot = dir.Magnitude > 1 and EA.OpenNear(u, u.Pos + dir.Unit * math.min(8, dir.Magnitude), 8)
				if spot then
					u.PassHullsUntil = os.clock() + 6
					EA.Nudge(u, spot)
					local tn = os.clock()
					while u.RescueTo and os.clock() - tn < 5 and g == gen and not u.Destroyed do task.wait(0.2) end
					EA.MoveTo(u, p, fy)
					lastP, lastT = u.Pos, os.clock()
					task.wait(0.4)
					continue
				end
			end
			local o = hullAhead(u)
			-- a tank on the move in front: stop and let it go by first
			if o and math.abs(o.Speed or 0) > 0.6 then
				EA.MoveTo(u, u.Pos, u.Yaw)
				local tw = os.clock()
				while os.clock() - tw < 3 and g == gen and not u.Destroyed and hullAhead(u) == o and math.abs(o.Speed or 0) > 0.6 do task.wait(0.3) end
				o = hullAhead(u)
			end
			local dp = o and detourPoint(u, o, p)
			-- still boxed in after two detours: only then edge past (slowly, the tanks don't move)
			if tries >= 3 then
				u.PassHullsUntil = os.clock() + 5
				-- (a hull square in a narrow street that no detour gets round - a tank parked on the road: edge past
				--  it slowly rather than turn back and leave the wreck)
				u.PassAllHullsUntil = os.clock() + 7
			end
			if dp and tries < 3 then
				-- round it, then on to the goal
				EA.MoveTo(u, dp, u.Yaw)
				local t2 = os.clock()
				while os.clock() - t2 < 10 and flat(u.Pos - dp).Magnitude > 3 and g == gen and not u.Destroyed do task.wait(0.3) end
				lastP, lastT = u.Pos, os.clock(); u.BestDG = flat(u.Pos - p).Magnitude
			end
			EA.MoveTo(u, p, fy)
		end
		task.wait(0.4)
	end
	return flat(u.Pos - p).Magnitude < near * 2.5
end

-- where to pull up for a wreck: a clear spot about one hull length off it, on the side nearest the ARV,
-- clear of buildings, props and other vehicles, so it isn't trying to park inside a wall or another wreck
local function workSpot(u, w)
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude
	local A = Battle.Area()
	local ex = { workspace:FindFirstChild("Squads"), workspace:FindFirstChild("Enemies_" .. Kit.UserId), workspace:FindFirstChild("Support_" .. Kit.UserId) }
	if A then for _, n in { "Zones", "Ground" } do if A:FindFirstChild(n) then table.insert(ex, A[n]) end end end
	op.FilterDescendantsInstances = ex
	local best, bd
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		for _, r in { 7.5, 9.5 } do
			local p = groundAt(w.Pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			if math.abs(p.Y - w.Pos.Y) < 2.5 then
				local face = flat(w.Pos - p)
				local cf = CFrame.lookAt(p + Vector3.new(0, 2.2, 0), p + Vector3.new(0, 2.2, 0) + face)
				local clear = true
				for _, q in workspace:GetPartBoundsInBox(cf, Vector3.new(4.8, 3, 8), op) do if q.CanCollide and q.Transparency < 1 then clear = false break end end
				if clear then
					for _, o in EA.Units do
						if o ~= u and o ~= w and o.Pos and o.Model and o.Model.Parent and not o.Scrapped and flat(o.Pos - p).Magnitude < 6.5 then clear = false break end
					end
					for _, o in Battle.PlayerHulls or {} do if o.Pos and flat(o.Pos - p).Magnitude < 6.5 then clear = false break end end
				end
				if clear then
					local d = flat(p - u.Pos).Magnitude + r * 0.5
					if not bd or d < bd then best, bd = p, d end
				end
			end
		end
	end
	if not best then
		local off = flat(u.Pos - w.Pos); off = off.Magnitude > 1 and off.Unit or Vector3.new(1, 0, 0)
		best = groundAt(w.Pos + off * 7.5)
	end
	local f = flat(w.Pos - best)
	return best, f.Magnitude > 0.5 and math.atan2(-f.X, -f.Z) or u.Yaw
end

local run
function run()
	if arv or #queue == 0 then publish() return end
	if os.clock() < readyAt then
		publish()
		local g0 = gen
		task.delay(readyAt - os.clock() + 0.2, function() if Kit.Alive() and g0 == gen and not arv then run() end end)
		return
	end
	local fac = ZoneMap.Def and ZoneMap.Def.Player or "US"
	local id = C.ARVFor[fac] or "ARV_US"
	-- the last one's wreck goes as the new one rolls out
	if deadWreck then clearWreck(deadWreck) end
	local home = groundAt(camp())
	local first = queue[1]
	local d = first and flat(first.Pos - home) or Vector3.new(0, 0, -1)
	local u = EA.Spawn(id, CFrame.new(home) * CFrame.Angles(0, d.Magnitude > 1 and math.atan2(-d.X, -d.Z) or 0, 0), { Side = "Allied", Folder = folder() })
	if not u then warn("[Recovery] couldn't spawn " .. id) return end
	arv = u
	u.Model:SetAttribute("Friendly", true); u.Model:SetAttribute("Recovery", true); u.Model:SetAttribute("State", "Recovery")
	u.Model:SetAttribute("Type", "Recovery")
	pcall(rigBoom, u)
	pcall(addHitbox, u)
	-- headlights after dark, like the tanks
	u.Model:SetAttribute("Lights", workspace:GetAttribute("Night") == true)
	local hl = Instance.new("Highlight"); hl.Name = "RecoveryHL"; hl.FillTransparency = 1; hl.OutlineColor = Color3.fromRGB(120, 200, 255)
	hl.DepthMode = Enum.HighlightDepthMode.Occluded; hl.Adornee = u.Model; hl.Parent = u.Model
	local killed = false
	local prevOnDestroyed = u.OnDestroyed
	u.OnDestroyed = function(self, shooter)
		if killed then return end
		killed = true
		if prevOnDestroyed then prevOnDestroyed(self, shooter) end
		Battle.Text(self.Pos + Vector3.new(0, 5, 0), "Our recovery vehicle has been knocked out!", Color3.fromRGB(255, 150, 110))
		-- its wreck: not something to scrap, and gone after WRECK_T seconds (sooner if the replacement rolls out)
		local wm = self.Model
		if wm then
			wm:SetAttribute("ScrapValue", nil); wm:SetAttribute("ScrapName", nil)
			local hl2 = wm:FindFirstChild("RecoveryHL"); if hl2 then hl2:Destroy() end
			deadWreck = wm
			task.delay(WRECK_T, function() clearWreck(wm) end)
		end
		Battle.Tanks[self] = nil; Battle.TankByModel[wm] = nil
		local ki = table.find(EA.Units, self); if ki then table.remove(EA.Units, ki) end
		say("Recovery vehicle lost - a replacement rolls out in " .. REPLACE_T .. " s for the wrecks still on the list.")
		readyAt = os.clock() + REPLACE_T
		-- (the jobs it hadn't done stay on the list: the replacement rolls out for them by itself)
		arv = nil; busy = false
		publish()
		local g0 = gen
		task.delay(REPLACE_T + 0.5, function() if Kit.Alive() and g0 == gen then publish(); run() end end)
	end
	say((C.Tanks[id].Short or "Recovery vehicle") .. " rolling out to recover " .. #queue .. " wreck" .. (#queue == 1 and "" or "s") .. ".")
	publish()
	local g = gen
	-- safe while it's inside the base camp (nothing can target it there), fair game once it's out
	task.spawn(function()
		while arv == u and g == gen and not u.Destroyed and Kit.Alive() do
			local safe = inCamp(u.Pos)
			if safe ~= u.InSafe then u.InSafe = safe; u.Model:SetAttribute("Safe", safe) end
			-- (in the base camp your own platoon is parked and milling about the way out: it squeezes past them
			--  instead of waiting a minute for a gap - a test run lost 40 s there and then ran out of time)
			if safe then u.PassHullsUntil = os.clock() + 0.6 end
			task.wait(0.25)
		end
	end)
	task.spawn(function()
		while arv == u and g == gen and Kit.Alive() do
		while #queue > 0 and arv == u and g == gen and Kit.Alive() do
			local w = queue[1]
			if w.Scrapped or not (w.Model and w.Model.Parent) then table.remove(queue, 1); publish() continue end
			-- pull up at a clear spot beside it, nose toward it (the crane is at the front)
			local stop, face = workSpot(u, w)
			-- (time allowed grows with the distance: a wreck at the far end of a big map is a long drive through streets)
			local allow = math.max(150, flat(stop - u.Pos).Magnitude * 1.1 + 100)
			if not goTo(u, stop, 3.5, allow, g, face) then
				if arv ~= u then return end
				-- couldn't get there: skip it (it stays on the map, can be queued again)
				w.Model:SetAttribute("Recovering", nil)
				table.remove(queue, 1); publish()
				say("The recovery vehicle couldn't reach that wreck.")
				continue
			end
			-- work: crane down, sparks and banging, strip it, crane up
			busy = true; publish()
			u.Model:SetAttribute("State", "Recovering")
			-- square up to the wreck at a crawl first, then hold still: no more shunting back and forth (spinning)
			-- while it works
			local t1 = os.clock()
			while os.clock() - t1 < 4 and math.abs(((face - u.Yaw + math.pi) % (2 * math.pi)) - math.pi) > math.rad(12) and arv == u do task.wait(0.2) end
			u.FinalYaw = nil; u.WantHullYaw = nil; u.Shuffling = nil; u.Path = nil; u.Arrived = true
			swingBoom(u, true)
			local t0 = os.clock()
			while os.clock() - t0 < WORK_T and arv == u and g == gen do
				Battle.Fx("Spark", w.Pos + Vector3.new(math.random() - 0.5, 1.5, math.random() - 0.5) * 1.5, Vector3.yAxis, 1)
				if math.random() < 0.6 then clank(u) end
				task.wait(0.6)
			end
			if arv ~= u or g ~= gen then return end
			strip(w)
			swingBoom(u, false)
			busy = false
			table.remove(queue, 1); publish()
			u.Model:SetAttribute("State", "Recovery")
		end
		if arv ~= u or g ~= gen then return end
		-- home, and park (but a new job on the way: straight back out to it)
		local home = groundAt(camp())
		EA.MoveTo(u, home, u.Yaw)
		local th = os.clock()
		while arv == u and g == gen and Kit.Alive() and #queue == 0 and flat(u.Pos - home).Magnitude > 6 and os.clock() - th < 90 do
			if u.Arrived and not u.Path and os.clock() - th > 3 then EA.MoveTo(u, home, u.Yaw) end
			task.wait(0.5)
		end
		if arv ~= u or g ~= gen then return end
		if #queue > 0 then continue end
		despawn(u); arv = nil
		publish()
		break
		end
	end)
end

function Kit.Recover(w)
	if not w or w.Scrapped or not w.Model or not w.Model:GetAttribute("ScrapValue") then return end
	if table.find(queue, w) then say("That wreck is already on the recovery list.") return end
	if os.clock() < readyAt and not arv then
		say(string.format("Queued - the replacement recovery vehicle rolls out in %d s.", math.ceil(readyAt - os.clock())))
	end
	table.insert(queue, w)
	w.OrderedBy = Kit.RecoverBy
	w.Model:SetAttribute("Recovering", true)
	if arv then say("Added to the recovery list (" .. #queue .. " waiting).") end
	publish()
	run()
end

-- a new area: everything is left behind
ZoneMap.Changed:Connect(function()
	gen += 1
	if arv then despawn(arv); arv = nil end
	if deadWreck then clearWreck(deadWreck) end
	table.clear(queue); busy = false; readyAt = 0
	publish()
end)
publish()
while Kit.Alive() do task.wait(1) end
if arv then despawn(arv) end
return true

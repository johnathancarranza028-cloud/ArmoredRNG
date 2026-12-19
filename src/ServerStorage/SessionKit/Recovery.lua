--[[
	Recovery (session) — knocked-out enemy vehicles are stripped for Supplies by an armoured recovery vehicle
	(your nation's: M32 TRV, Bergepanther, T-34-T, Se-Ri), not by your tanks.
	  • click a wreck (or its SCRAP tag; controller A / phone tap work too): it's added to the recovery queue
	  • the ARV rolls out of camp, drives to each queued wreck in turn, swings its crane over it and strips it
	    (~6 s) - the Supplies are paid when the job is done - then heads home and parks in camp
	  • it's unarmed and enemy tanks WILL shoot it: if it's knocked out, the wrecks it hadn't reached stay
	    where they are, and a replacement is ready after REPLACE_T seconds
	Kit.Recover(wreckUnit) is called by SquadServer's "Scrap" order (Kit.RecoverOrder: a knocked-out enemy, or one
	of the map's own wrecks - SALVAGE, SessionKit.MapWrecks; battle wrecks go ahead of map wrecks on the list).
]]
local Kit = require(script.Parent.Kit)
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local EA = require(script.Parent.EnemyArmor)
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local Profiles = require(game.ServerStorage.Profiles)
local MapWrecks = require(script.Parent.MapWrecks)
local TankNav = require(game.ServerStorage.Combat.TankNav)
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
	-- (not an obstacle to the path-finder: every route from inside it came back NoPath - "route none" and ~20 s of
	--  stalls leaving camp. Set before it's parented: added later it didn't take - Kursk Play, 13 Dec 2026)
	local pm = Instance.new("PathfindingModifier"); pm.PassThrough = true; pm.Parent = hb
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
	-- (a boom can carry a hook block that must keep hanging (Model "Hang", pivot HangLocal) and a hoist line back
	--  to the vehicle (part "HoistLine", root-local From/To) that stretches as the boom swings: the M32's A-frame
	--  turns through 125 degrees, so a rigid block would end up pointing at the sky)
	local hang = boom:FindFirstChild("Hang")
	local hangAt = hang and hang:GetAttribute("HangLocal")
	local line = boom:FindFirstChild("HoistLine")
	local function unweld(p) for _, j in p:GetChildren() do if j:IsA("WeldConstraint") or j:IsA("Weld") then j:Destroy() end end end
	for _, p in boom:GetDescendants() do
		if p:IsA("BasePart") and p ~= hinge and p ~= line and not (hangAt and p:IsDescendantOf(hang)) then
			unweld(p)
			local w = Instance.new("WeldConstraint"); w.Part0 = hinge; w.Part1 = p; w.Parent = p
		end
	end
	local mo = Instance.new("Motor6D"); mo.Name = "BoomMotor"; mo.Part0 = root; mo.Part1 = hinge
	mo.C0 = CFrame.new(foot); mo.C1 = CFrame.identity; mo.Parent = root
	u.BoomMotor = mo; u.BoomFoot = foot
	u.BoomSwing = math.rad(boom:GetAttribute("SwingDeg") or -28)
	if hangAt then
		local hh = Instance.new("Part"); hh.Name = "HangHinge"; hh.Size = Vector3.one * 0.2; hh.Transparency = 1
		hh.CanCollide = false; hh.CanQuery = false; hh.CanTouch = false; hh.Massless = true; hh.Anchored = false
		hh.CFrame = root.CFrame * CFrame.new(hangAt); hh.Parent = hang
		for _, p in hang:GetDescendants() do
			if p:IsA("BasePart") and p ~= hh then
				unweld(p)
				local w = Instance.new("WeldConstraint"); w.Part0 = hh; w.Part1 = p; w.Parent = p
			end
		end
		local hm = Instance.new("Motor6D"); hm.Name = "HangMotor"; hm.Part0 = hinge; hm.Part1 = hh
		hm.C0 = CFrame.new(hangAt - foot); hm.C1 = CFrame.identity; hm.Parent = hinge
		u.HangMotor = hm; u.HangOff = hangAt - foot
	end
	if line and line:GetAttribute("From") and line:GetAttribute("To") then
		unweld(line)
		line.Anchored = false; line.Massless = true
		local lm = Instance.new("Motor6D"); lm.Name = "LineMotor"; lm.Part0 = root; lm.Part1 = line
		lm.C0 = root.CFrame:ToObjectSpace(line.CFrame); lm.C1 = CFrame.identity; lm.Parent = root
		u.BoomLine = { Part = line, Motor = lm, From = line:GetAttribute("From"), To = line:GetAttribute("To"), FromFront = line:GetAttribute("FromFront") }
	end
end

-- one step of the boom: the boom about its feet, the hook block counter-turned so it hangs, the hoist line re-run
local function setBoom(u, ang)
	u.BoomMotor.C0 = CFrame.new(u.BoomFoot) * CFrame.Angles(ang, 0, 0)
	if u.HangMotor then u.HangMotor.C0 = CFrame.new(u.HangOff) * CFrame.Angles(-ang, 0, 0) end
	local L = u.BoomLine
	if L and L.Part.Parent then
		-- (up past 30 degrees the line runs from the bow fairlead, if the boom has one)
		local a = (L.FromFront and ang < math.rad(-30)) and L.FromFront or L.From
		local b = u.BoomFoot + CFrame.Angles(ang, 0, 0) * (L.To - u.BoomFoot)
		L.Part.Size = Vector3.new((b - a).Magnitude, L.Part.Size.Y, L.Part.Size.Z)
		L.Motor.C0 = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	end
end

-- a working noise: the winch and spanners on the wreck
local function clank(u)
	local s = Instance.new("Sound"); s.SoundId = "rbxassetid://9116684830"; s.Volume = 0.8; s.PlaybackSpeed = 0.75 + math.random() * 0.35
	s.RollOffMinDistance = 10; s.RollOffMaxDistance = 160; s.Parent = u.Root; s:Play()
	game:GetService("Debris"):AddItem(s, 3)
end
local waiting = false   -- holding in camp: every wreck on the list is still covered by enemy armour
local function publish()
	local n = #queue
	Kit.SetAll("RecoveryQueue", n)
	Kit.SetAll("RecoveryState", arv and (busy and "Working" or (waiting and "Waiting" or "Driving")) or (os.clock() < readyAt and "Replacing" or "Ready"))
	Kit.SetAll("RecoveryReadyAt", workspace:GetServerTimeNow() + math.max(0, readyAt - os.clock()))
end

-- the crane boom swung down over the wreck and back up (eased in and out, with the winch working)
local function swingBoom(u, down: boolean)
	local mo = u.BoomMotor
	if not (mo and mo.Parent) then return end
	local A = u.BoomSwing or math.rad(-28)
	local from, to = down and 0 or A, down and A or 0
	-- (a long swing - the M32's A-frame up and over the front - takes longer)
	local n = math.clamp(math.floor(math.abs(A) / math.rad(28) * 24), 24, 72)
	clank(u)
	for k = 1, n do
		if not u.Root.Parent then return end
		local s = k / n
		s = s * s * (3 - 2 * s)
		setBoom(u, from + (to - from) * s)
		task.wait(0.05)
	end
end

-- ---------- each nation's ARV does the one thing its real counterpart was known for ----------
--   M32 (US)            early M32s carried an 81 mm M1 mortar that fired only smoke: one round over each wreck, toward
--                       the nearest enemy, screens the crew while they work
--   Bergepanther (Ger.) the 40-tonne winch and the earth spade that dug in at the back to anchor it: the spade goes
--                       down and the wreck is stripped 40% faster
--   T-34-T (USSR)       field conversions of worn-out T-34s, plentiful: a replacement rolls out in 20 s, not 45
--   Se-Ri (Japan)       the only one with a turret, a 7.7 mm machine gun: it fires at enemy infantry near it
local Tracers = require(game.ReplicatedStorage.Squads:WaitForChild("Tracers"))
-- a wreck still covered by live enemy armour (a tank, tank destroyer or anti-tank gun within COVER_R of it):
-- the recovery vehicle would be shot to pieces at the crane (a playtest lost two Bergepanthers in a row to a
-- T-34-85 parked beside the wreck), so it holds back until that one's dealt with. Covered = an enemy within
-- COVER_NEAR of it, or one within COVER_VIEW with a clear line of sight to it (the second run was shot up on
-- the way to a wreck deep in an enemy-held point by guns 70-100 studs off; the full 140-stud view range kept
-- it in camp for the whole of a stalemate on open ground)
local COVER_NEAR, COVER_VIEW = 60, 110
local function coverOf(w)
	local best, bd
	if not w.Pos then return nil end
	local rp
	for t in Battle.Tanks do
		if t.Side == "Axis" and not t.Destroyed and (t.Health or 1) > 0 and t.Pos and t.Model and t.Model.Parent then
			local ty = t.Model:GetAttribute("Type")
			if ty ~= "Artillery" and ty ~= "Recovery" then
				local d = flat(t.Pos - w.Pos).Magnitude
				local sees = d < COVER_NEAR
				if not sees and d < COVER_VIEW then
					-- (a map wreck isn't under workspace.Squads: its own hull mustn't hide it)
					rp = rp or Battle.ShotParams({ workspace:FindFirstChild("Squads"), workspace:FindFirstChild("Support_" .. Kit.UserId), workspace:FindFirstChild("Enemies_" .. Kit.UserId), w.Model })
					local a, b = t.Pos + Vector3.new(0, 2.5, 0), w.Pos + Vector3.new(0, 2, 0)
					sees = workspace:Raycast(a, b - a, rp) == nil
				end
				if sees and (not bd or d < bd) then best, bd = t, d end
			end
		end
	end
	return best
end
local PERK = {
	ARV_US = { Kind = "Smoke", Name = "81 mm smoke mortar" },
	ARV_Germany = { Kind = "Spade", WorkMul = 0.6, Name = "earth spade and 40 t winch" },
	ARV_USSR = { Kind = "Field", Replace = 20, Name = "field conversion: quick to replace" },
	ARV_Japan = { Kind = "MG", Name = "7.7 mm turret MG" },
}
-- a part of the gear on its own hinge (a Model with PivotLocal, root-local): welded to a hinge part on a Motor6D
local function rigPivot(u, model)
	local at = model and model:GetAttribute("PivotLocal")
	if not at then return nil end
	local hinge = Instance.new("Part"); hinge.Name = model.Name .. "Hinge"; hinge.Size = Vector3.one * 0.2; hinge.Transparency = 1
	hinge.CanCollide = false; hinge.CanQuery = false; hinge.CanTouch = false; hinge.Massless = true; hinge.Anchored = false
	hinge.CFrame = u.Root.CFrame * CFrame.new(at); hinge.Parent = model
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= hinge then
			for _, j in p:GetChildren() do if j:IsA("WeldConstraint") or j:IsA("Weld") then j:Destroy() end end
			local w = Instance.new("WeldConstraint"); w.Part0 = hinge; w.Part1 = p; w.Parent = p
		end
	end
	local mo = Instance.new("Motor6D"); mo.Name = model.Name .. "Motor"; mo.Part0 = u.Root; mo.Part1 = hinge
	mo.C0 = CFrame.new(at); mo.C1 = CFrame.identity; mo.Parent = u.Root
	return mo, at
end
-- the nearest enemy (a tank or a soldier) to p within range
local function nearestThreat(p, range)
	local best, bd
	for t in Battle.Tanks do
		if t.Side == "Axis" and not t.Destroyed and t.Pos then
			local d = (t.Pos - p).Magnitude
			if d < range and (not bd or d < bd) then best, bd = t.Pos, d end
		end
	end
	for s in Battle.Soldiers do
		if not s.Dead and s.Root and s.Root.Parent then
			local d = (s.Root.Position - p).Magnitude
			if d < range and (not bd or d < bd) then best, bd = s.Root.Position, d end
		end
	end
	return best
end
-- M32: one 81 mm smoke round, lobbed from the mortar on the turret roof to burst between the wreck and the threat
local function smokeRound(u, w)
	local th = nearestThreat(w.Pos, 180)
	local dir = th and flat(th - w.Pos) or flat(w.Pos - u.Pos)
	if dir.Magnitude < 0.1 then dir = u.Root.CFrame.LookVector end
	dir = flat(dir).Unit
	local g = groundAt(w.Pos + dir * 12)
	local p = g + Vector3.new(0, 7 * 0.45, 0)
	local sc = Battle.AddSmoke(p, 7, 35, 1.4, 2.5)
	local mz = u.Model:FindFirstChild("MortarMuzzle", true)
	local from = mz and mz.Position or (u.Pos + Vector3.new(0, 4, 0))
	-- (the life the weather gave it: Battle.AddSmoke)
	Battle.Fx("TankSmoke", u.Model, "Mortar", from, { { p, 7, sc and sc.Life or 35, 1.4, 2.5, g.Y, from } })
	say("M32: smoke round out - screening the wreck" .. (th and " from the enemy." or "."))
end
-- Bergepanther: the spade swung down into the ground behind it (and back up)
local function swingSpade(u, down)
	local mo = u.SpadeMotor
	if not (mo and mo.Parent) then return end
	local A = u.SpadeSwing or 0
	local from, to = down and 0 or A, down and A or 0
	for k = 1, 16 do
		if not u.Root.Parent then return end
		local s = k / 16; s = s * s * (3 - 2 * s)
		mo.C0 = CFrame.new(u.SpadeAt) * CFrame.Angles(from + (to - from) * s, 0, 0)
		task.wait(0.05)
	end
end
-- Se-Ri: the turret MG traverses onto the nearest enemy soldier it can see and fires short bursts
local MG_RANGE, MG_HIT, MG_DMG = 70, 0.3, 22
local function mgLoop(u, g)
	local rp = Battle.ShotParams({ u.Model, workspace:FindFirstChild("Squads") })
	local yaw = 0
	while arv == u and g == gen and not u.Destroyed and Kit.Alive() do
		local mz = u.Model:FindFirstChild("MGMuzzle", true)
		local fired = false
		if mz and not u.InSafe then
			local from = mz.Position
			local best, bd
			for s in Battle.Soldiers do
				if not s.Dead and s.Root and s.Root.Parent then
					local to = s.Root.Position
					local d = (to - from).Magnitude
					if d < MG_RANGE and (not bd or d < bd) then
						local h = workspace:Raycast(from, to - from, rp)
						if not h or (s.Model and h.Instance:IsDescendantOf(s.Model)) then best, bd = s, d end
					end
				end
			end
			if best then
				-- traverse (eased, a few steps), then a burst of six with every third a tracer
				local rel = u.Root.CFrame:VectorToObjectSpace(best.Root.Position - u.Root.CFrame * u.MGAt)
				local want = math.atan2(-rel.X, -rel.Z)
				for k = 1, 4 do
					yaw += ((want - yaw + math.pi) % (2 * math.pi) - math.pi) * 0.5
					if u.MGMotor and u.MGMotor.Parent then u.MGMotor.C0 = CFrame.new(u.MGAt) * CFrame.Angles(0, yaw, 0) end
					task.wait(0.05)
				end
				for k = 1, 6 do
					if best.Dead or not best.Root.Parent or u.Destroyed then break end
					local hit = math.random() < MG_HIT
					local to = best.Root.Position + (hit and Vector3.zero or Vector3.new(math.random() * 3 - 1.5, math.random() * 1.5 - 0.5, math.random() * 3 - 1.5))
					Battle.Fx("MG", mz.Position, to, hit and "Body" or "Spark", k % 3 == 1, "Sec", Tracers.Color("Japan", 7.7))
					if hit then Battle.DamageSoldier(best, MG_DMG) end
					task.wait(0.09)
				end
				fired = true
			end
		end
		task.wait(fired and 1.3 or 0.6)
	end
end

local function strip(w)
	if w.Scrapped or not (w.Model and w.Model.Parent) then return false end
	w.Scrapped = true
	local val = w.Model:GetAttribute("ScrapValue") or 15
	local name = w.Model:GetAttribute("ScrapName") or "wreck"
	if w.MapWreck then
		-- SALVAGE: one of the map's own wrecks (a cover wreck stays as a stripped hulk)
		Kit.Pay(val, "Salvaged " .. name)
		Battle.Text(w.Pos + Vector3.new(0, 5, 0), "Salvaged " .. name .. "  +" .. val, Color3.fromRGB(200, 186, 150))
		MapWrecks.Strip(w)
		return true
	end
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
-- (NavProbe log: the route the ARV is on when it stalls)
local function pathText(path)
	if not path then return "none" end
	local t = {}
	for k, q in path do if k > 8 then table.insert(t, "...") break end table.insert(t, string.format("(%.0f,%.0f)", q.X, q.Z)) end
	return table.concat(t, " ")
end
local function goTo(u, p: Vector3, near: number, timeout: number, g, yaw: number?, abort: (() -> boolean)?)
	local d = flat(p - u.Pos)
	local fy = yaw or (d.Magnitude > 1 and math.atan2(-d.X, -d.Z) or u.Yaw)
	EA.MoveTo(u, p, fy)
	local t0 = os.clock()
	local lastP, lastT, tries = u.Pos, os.clock(), 0
	local lastAbortT = 0
	u.BestDG = nil
	while os.clock() - t0 < timeout do
		if g ~= gen or u.Destroyed or not Kit.Alive() then return false end
		-- (checked once a second: the job's no longer safe - turn back)
		if abort and os.clock() - lastAbortT > 1 then
			lastAbortT = os.clock()
			if abort() then return false, "abort" end
		end
		if flat(u.Pos - p).Magnitude < near then return true end
		if u.Arrived and not u.Path and flat(u.Pos - p).Magnitude < near * 2.2 then return true end
		if u.Arrived and not u.Path and os.clock() - t0 > 3 and not u.RetryGoal then EA.MoveTo(u, p, fy) end
		-- (progress = getting closer to the goal; shunting back and forth in front of an obstacle isn't)
		local dg = flat(u.Pos - p).Magnitude
		if dg < (u.BestDG or math.huge) - 1.5 then u.BestDG = dg; lastP, lastT = u.Pos, os.clock()
		elseif os.clock() - lastT > 4 then
			lastT = os.clock(); tries += 1
			TankNav.Count("ArvStall")
			if tries >= 9 then TankNav.Count("ArvGiveUp") break end
			-- stall memory (pathfinding Phase 0, P7): the spot it is stuck at costs the path-finder extra for a while.
			-- The second stall at the same place: re-plan another way at once, on the path-finder's own waypoints (no
			-- short cut back into the gap). It used to re-issue the same move on every stall - 9 tries down the same
			-- route through the Kursk balka strip, then give up.
			local ahead = (u.Path and u.Path[1] and flat(u.Path[1] - u.Pos)) or flat(p - u.Pos)
			if ahead.Magnitude < 0.5 then ahead = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw)) end
			local n = TankNav.MarkStall(u.Pos + ahead.Unit * 4.5, "TankBlocked_" .. Kit.UserId, Kit.Junk(), p)
			TankNav.Log(string.format("ARV stall %d at (%.0f, %.0f), mark x%d, route %s", tries, u.Pos.X, u.Pos.Z, n, pathText(u.Path)))
			if n >= 2 then
				TankNav.Count("ArvReplan")
				u.NoPullUntil = os.clock() + 20
				EA.MoveTo(u, p, fy)
				lastP, lastT = u.Pos, os.clock()
				task.wait(0.4)
				continue
			end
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

-- a part met by the work spot's box: really in the way there? (a big union - the earth bank beside the Kursk
-- balka - has a bounding box far bigger than itself: every spot east of the cover wrecks was "blocked" by the
-- bank's box. Rays against the part itself under the footprint: solid only if it stands over a step high there)
local function solidAt(q, cf, p)
	if not (q:IsA("UnionOperation") or q:IsA("MeshPart")) then return true end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { q }
	for _, o in { { 0, 0 }, { 2.2, 3.8 }, { -2.2, 3.8 }, { 2.2, -3.8 }, { -2.2, -3.8 } } do
		local c = (cf * CFrame.new(o[1], 0, o[2])).Position
		local h = workspace:Raycast(Vector3.new(c.X, p.Y + 12, c.Z), Vector3.new(0, -12.5, 0), rp)
		if h and h.Position.Y > p.Y + 1.4 then return true end
	end
	return false
end
-- the path-finder gets there with an agent this wide (3.2: a whole hull's width, TankNav's first try; the narrow
-- agent squeezed through a 4-stud gap between the balka's end and the bank that the ARV's hull never fits)
local PFS = game:GetService("PathfindingService")
local function reachable(from, to, rad)
	local path = PFS:CreatePath({ AgentRadius = rad, AgentHeight = 4.5, AgentCanJump = false, WaypointSpacing = 5,
		Costs = { TankNoGo = 40, TankRiver = math.huge, TankBlocked = 400, ["TankBlocked_" .. Kit.UserId] = 400 } })
	local ok = pcall(function() path:ComputeAsync(from, to) end)
	local good = ok and path.Status == Enum.PathStatus.Success
	path:Destroy()
	return good
end
-- where to pull up for a wreck: a clear spot about one hull length off it, the nearest one the ARV can drive to,
-- clear of buildings, props and other vehicles, so it isn't trying to park inside a wall or another wreck
-- (by route, not by straight line: the straight-line nearest side of a wreck across the Kursk balka was a pocket
--  the path-finder couldn't reach, and the ARV gave up in camp - 12 Dec 2026)
-- where the path-finder starts from: open ground just outside the hull. (u.Pos is inside the ARV's own solid
-- Hitbox, so every route from there came back NoPath: with the cands[1] fall-back gone, every wreck was "out of
-- reach" - Kursk Play, 13 Dec 2026)
local function startOf(u, ex)
	local hs = u.Model:GetAttribute("HullSize"); hs = typeof(hs) == "Vector3" and hs or Vector3.new(4.4, 4, 8)
	local look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local right = Vector3.new(-look.Z, 0, look.X)
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude
	local e = table.clone(ex); table.insert(e, u.Model); op.FilterDescendantsInstances = e
	for _, d in { look * (hs.Z / 2 + 3.6), -look * (hs.Z / 2 + 3.6), right * (hs.X / 2 + 3.6), -right * (hs.X / 2 + 3.6) } do
		local p = groundAt(u.Pos + d)
		if math.abs(p.Y - u.Pos.Y) < 2.5 then
			local solid = false
			for _, q in workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.new(0, 2.6, 0)), Vector3.new(6.6, 3, 6.6), op) do
				if q.CanCollide then solid = true break end
			end
			if not solid then return p end
		end
	end
	return u.Pos
end
local function workSpot(u, w)
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude
	local A = Battle.Area()
	local ex = { workspace:FindFirstChild("Squads"), workspace:FindFirstChild("Enemies_" .. Kit.UserId), workspace:FindFirstChild("Support_" .. Kit.UserId) }
	if A then for _, n in { "Zones", "Ground" } do if A:FindFirstChild(n) then table.insert(ex, A[n]) end end end
	op.FilterDescendantsInstances = ex
	local cands = {}
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		for _, r in { 7.5, 9.5 } do
			local p = groundAt(w.Pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			-- (never a spot in a TankNoGo ditch or on the river ice: the nearest side of a Kursk cover wreck east of the
			--  balka was on the ditch's edge - inside its solid route box, so the path-finder never got there and the
			--  ARV stalled on the west bank, 12 Dec 2026. The ditch boxes are in the NoGoVolume group: the overlap
			--  test below never sees them)
			if math.abs(p.Y - w.Pos.Y) < 2.5 and not TankNav.InLabel(p, "TankNoGo", 3) and not TankNav.InRiver(p, 2) then
				local face = flat(w.Pos - p)
				local cf = CFrame.lookAt(p + Vector3.new(0, 2.2, 0), p + Vector3.new(0, 2.2, 0) + face)
				local clear = true
				for _, q in workspace:GetPartBoundsInBox(cf, Vector3.new(4.8, 3, 8), op) do if q.CanCollide and q.Transparency < 1 and solidAt(q, cf, p) then clear = false break end end
				if clear then
					for _, o in EA.Units do
						if o ~= u and o ~= w and o.Pos and o.Model and o.Model.Parent and not o.Scrapped and flat(o.Pos - p).Magnitude < 6.5 then clear = false break end
					end
					for _, o in Battle.PlayerHulls or {} do if o.Pos and flat(o.Pos - p).Magnitude < 6.5 then clear = false break end end
				end
				if clear then table.insert(cands, { P = p, D = flat(p - u.Pos).Magnitude + r * 0.5 }) end
			end
		end
	end
	table.sort(cands, function(x, y) return x.D < y.D end)
	local best
	local from = startOf(u, ex)
	for _, rad in { 3.2, 2.4 } do
		for k, c in cands do
			if k > 8 then break end
			if reachable(from, c.P, rad) then best = c.P break end
		end
		if best then break end
	end
	-- (no spot the path-finder reaches: say so at once. It used to fall back on the nearest spot anyway - cands[1] -
	--  and drive off at it, stall for about 50 s and only then report the wreck out of reach, 13 Dec 2026)
	if not best and #cands == 0 then
		-- (nothing clear round it at all: the old fall-back - 7.5 studs off it on the ARV's side - if it can get there)
		local off = flat(u.Pos - w.Pos); off = off.Magnitude > 1 and off.Unit or Vector3.new(1, 0, 0)
		local p = groundAt(w.Pos + off * 7.5)
		if reachable(from, p, 3.2) or reachable(from, p, 2.4) then best = p end
	end
	if not best then
		TankNav.Count("ArvNoSpot")
		TankNav.Log(string.format("ARV: no reachable work spot at wreck (%.0f, %.0f), %d clear spots tried", w.Pos.X, w.Pos.Z, math.min(#cands, 8)))
		return nil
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
	-- the nation's perk (and the gear it moves)
	local perk = PERK[id]
	u.Perk = perk
	local gear = u.Model:FindFirstChild("Recovery")
	if perk and perk.Kind == "Spade" and gear then
		local ok, mo, at = pcall(rigPivot, u, gear:FindFirstChild("Spade"))
		if ok and mo then u.SpadeMotor, u.SpadeAt = mo, at; u.SpadeSwing = math.rad(gear.Spade:GetAttribute("SwingDeg") or 60) end
	elseif perk and perk.Kind == "MG" and gear then
		local ok, mo, at = pcall(rigPivot, u, gear:FindFirstChild("MGTurret"))
		if ok and mo then u.MGMotor, u.MGAt = mo, at end
	end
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
		local rt = (self.Perk and self.Perk.Replace) or REPLACE_T
		waiting = false
		say("Recovery vehicle lost - a replacement is ready in " .. rt .. " s" .. (#queue > 0 and (" for the " .. #queue .. " wreck" .. (#queue == 1 and "" or "s") .. " still on the list.") or "."))
		readyAt = os.clock() + rt
		-- (the jobs it hadn't done stay on the list: the replacement rolls out for them by itself)
		arv = nil; busy = false
		publish()
		local g0 = gen
		task.delay(rt + 0.5, function() if Kit.Alive() and g0 == gen then publish(); run() end end)
	end
	say((C.Tanks[id].Short or "Recovery vehicle") .. " rolling out to recover " .. #queue .. " wreck" .. (#queue == 1 and "" or "s") .. "."
		.. (perk and perk.Name and (" (" .. perk.Name .. ")") or ""))
	publish()
	local g = gen
	if perk and perk.Kind == "MG" and u.MGMotor then task.spawn(mgLoop, u, g) end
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
			-- covered by enemy armour: take the next wreck on the list that isn't; if every one is, wait in camp
			-- (checked again every 2 s) and say why
			local cov = coverOf(w)
			if cov then
				local pick
				for i = 2, #queue do
					local x = queue[i]
					if not x.Scrapped and x.Model and x.Model.Parent and not coverOf(x) then pick = i break end
				end
				if pick then table.insert(queue, 1, table.remove(queue, pick)); continue end
				if not waiting then
					waiting = true; publish()
					say("Recovery vehicle holding back: an enemy " .. tostring(cov.Model:GetAttribute("Short") or "tank")
						.. " still covers that wreck. It goes in once that's dealt with.")
					if not inCamp(u.Pos) then EA.MoveTo(u, groundAt(camp()), u.Yaw) end
				end
				task.wait(2)
				continue
			end
			if waiting then waiting = false; publish(); say("The wreck's clear - the recovery vehicle is going in.") end
			-- pull up at a clear spot beside it, nose toward it (the crane is at the front)
			local stop, face = workSpot(u, w)
			if not stop then
				if arv ~= u then return end
				-- (no spot beside it the ARV can drive to: skip it now, don't set off - it stays on the map, can be queued again)
				w.Model:SetAttribute("Recovering", nil)
				table.remove(queue, 1); publish()
				w.NoReachUntil = os.clock() + 30   -- (no retry for 30 s: each try runs up to 18 path-finder sums - Exploit Hunter M1)
				say("The recovery vehicle couldn't reach that wreck.")
				continue
			end
			-- (time allowed grows with the distance: a wreck at the far end of a big map is a long drive through streets)
			local allow = math.max(150, flat(stop - u.Pos).Magnitude * 1.1 + 100)
			local reached, why = goTo(u, stop, 3.5, allow, g, face, function() return coverOf(w) ~= nil end)
			if not reached and why == "abort" and arv == u and g == gen then
				-- an enemy turned up covering it on the way: back to camp and wait again (it stays on the list)
				EA.MoveTo(u, groundAt(camp()), u.Yaw)
				continue
			end
			if not reached then
				if arv ~= u then return end
				-- couldn't get there: skip it (it stays on the map, can be queued again)
				w.Model:SetAttribute("Recovering", nil)
				table.remove(queue, 1); publish()
				w.NoReachUntil = os.clock() + 30   -- (no retry for 30 s: each try runs up to 18 path-finder sums - Exploit Hunter M1)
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
			if perk and perk.Kind == "Smoke" then pcall(smokeRound, u, w) end
			if perk and perk.Kind == "Spade" then task.spawn(swingSpade, u, true) end
			swingBoom(u, true)
			local t0 = os.clock()
			local workT = WORK_T * ((perk and perk.WorkMul) or 1)
			while os.clock() - t0 < workT and arv == u and g == gen do
				Battle.Fx("Spark", w.Pos + Vector3.new(math.random() - 0.5, 1.5, math.random() - 0.5) * 1.5, Vector3.yAxis, 1)
				if math.random() < 0.6 then clank(u) end
				task.wait(0.6)
			end
			if arv ~= u or g ~= gen then return end
			strip(w)
			if perk and perk.Kind == "Spade" then task.spawn(swingSpade, u, false) end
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
	if (w.NoReachUntil or 0) > os.clock() then say("The recovery vehicle can't reach that wreck yet.") return end
	if os.clock() < readyAt and not arv then
		say(string.format("Queued - the replacement recovery vehicle rolls out in %d s.", math.ceil(readyAt - os.clock())))
	end
	-- (battle wrecks go ahead of map wrecks - but never ahead of the one the ARV is already working on)
	local at = #queue + 1
	if not w.MapWreck then
		for i = (arv and 2 or 1), #queue do if queue[i].MapWreck then at = i break end end
	end
	table.insert(queue, at, w)
	w.OrderedBy = Kit.RecoverBy
	w.Model:SetAttribute("Recovering", true)
	if arv then say("Added to the recovery list (" .. #queue .. " waiting).") end
	publish()
	run()
end

-- the "Scrap" order (SquadServer): b is whatever the client clicked - only a wreck of THIS battle is taken
function Kit.RecoverOrder(by, b)
	local w
	for _, o in EA.Units do
		if o.Destroyed and not o.Scrapped and o.Model and o.Model.Parent and (b == o.Model or b:IsDescendantOf(o.Model)) and o.Model:GetAttribute("ScrapValue") then w = o break end
	end
	w = w or MapWrecks.Find(b)
	if not w then return end
	Kit.RecoverBy = by
	Kit.Recover(w)
	Kit.RecoverBy = nil
end

-- a new area: everything is left behind
ZoneMap.Changed:Connect(function()
	gen += 1
	if arv then despawn(arv); arv = nil end
	if deadWreck then clearWreck(deadWreck) end
	table.clear(queue); busy = false; waiting = false; readyAt = 0
	publish()
end)
publish()
while Kit.Alive() do task.wait(1) end
if arv then despawn(arv) end
return true

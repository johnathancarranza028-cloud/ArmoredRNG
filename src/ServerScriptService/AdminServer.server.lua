--[[
	AdminServer — the admin panel's server side (Squads.Admin RemoteFunction). Only admins get the panel and only
	admins' calls are honoured: the place owner (or the owning group's top rank), anyone in ADMINS, and everyone
	while testing in Studio.
	Admin:InvokeServer(cmd, targetUserId?, a, b) -> { Ok = text } | { Error = text } | { Data = ... }
	(targetUserId nil = yourself; every player command works on anyone in the server)
	  Player   Give id · Remove id · GiveAll faction? · ClearTanks · Owned · Supplies n · SetSupplies n · Slots n
	           MaxUpgrades · ResetUpgrades · ResetProfile · Teleport areaId
	  Battle   ClearFront · KillInfantry · KillArmour · Reveal · Heal · God on? · SpawnEnemy id
           CrewHit zone n (knock out n men of your first tank: zone Turret / HullFront / Hull / Driver)
	  Events   Event name · StopEvent · Reinforce
	  World    Clock hours|nil (everyone) · Log name on (ArmorLog, InfLog, PBLog, NestLog, SquadDebug, ForceMineHL)
	  Info     -> area, points held, men / vehicles alive, enemy strength, event, god mode, supplies, slots
	  Players  -> everyone in the server
  Passes   Passes -> the target's game passes · SetPass key on (given by an admin, saved on their profile)
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Profiles = require(game.ServerStorage.Profiles)
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local function frontBuilt(id)
	local d = Defs.Get(id); if not d then return false end
	local m = (Defs.MapOf and Defs.MapOf(id)) or d.Map or id
	local AR = workspace:FindFirstChild("Areas")
	local st = game.ServerStorage:FindFirstChild("AreaStore")
	return (AR and AR:FindFirstChild(m) ~= nil) or (st and st:FindFirstChild(m) ~= nil) or false
end
local ADMINS = { [1968561779] = true }      -- extra admins by UserId

local remote = game.ReplicatedStorage.Squads:FindFirstChild("Admin") or Instance.new("RemoteFunction")
remote.Name = "Admin"; remote.Parent = game.ReplicatedStorage.Squads
local goTo = game.ServerStorage:FindFirstChild("PlayerGoTo") or Instance.new("BindableEvent")
goTo.Name = "PlayerGoTo"; goTo.Parent = game.ServerStorage

-- the head admins: the place owner (or the owning group's top rank) and anyone in ADMINS. Only they can make
-- (or unmake) other admins.
local function isRoot(p)
	if RunService:IsStudio() or ADMINS[p.UserId] then return true end
	if game.CreatorType == Enum.CreatorType.User then return p.UserId == game.CreatorId end
	local ok, rank = pcall(function() return p:GetRankInGroup(game.CreatorId) end)
	return ok and rank >= 255
end
-- admins made from the panel (PLAYER > ADMIN RIGHTS): saved in a DataStore so it holds in every server and
-- after rejoining; re-read every minute so a grant in another server reaches this one
local DSS = game:GetService("DataStoreService")
local grantStore = nil
pcall(function() grantStore = DSS:GetDataStore("AdminGrants_v1") end)
local granted = {}          -- [userId string] = { By = userId, Name = name, At = os.time() }
local function loadGrants()
	if not grantStore then return end
	local ok, v = pcall(function() return grantStore:GetAsync("Granted") end)
	if ok and type(v) == "table" then granted = v end
end
local rootCache = {}
local function isAdmin(p)
	if rootCache[p] == nil then rootCache[p] = isRoot(p) end
	return rootCache[p] or granted[tostring(p.UserId)] ~= nil
end
local function onPlayer(p) p:SetAttribute("Admin", isAdmin(p)) end
loadGrants()
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do onPlayer(p) end
Players.PlayerRemoving:Connect(function(p) rootCache[p] = nil end)
task.spawn(function()
	while true do
		task.wait(60)
		loadGrants()
		for _, p in Players:GetPlayers() do local v = isAdmin(p); if p:GetAttribute("Admin") ~= v then p:SetAttribute("Admin", v) end end
	end
end)
local function setGrant(by, t, on)
	local key = tostring(t.UserId)
	local function edit(v)
		v = type(v) == "table" and v or {}
		if on then v[key] = { By = by.UserId, Name = t.Name, At = os.time() } else v[key] = nil end
		return v
	end
	if grantStore then
		local ok, v = pcall(function() return grantStore:UpdateAsync("Granted", edit) end)
		if not ok then return false, "Couldn't save: " .. tostring(v):sub(1, 60) end
		granted = v
	else
		granted = edit(granted)
	end
	t:SetAttribute("Admin", isAdmin(t))
	return true
end

-- the target's battle (their session modules: the same module tables their battle runs on)
local function session(t)
	local f = game.ServerStorage:FindFirstChild("Sessions") and game.ServerStorage.Sessions:FindFirstChild("S_" .. t.UserId)
	if not (f and f:GetAttribute("Ready")) then return nil end
	local S = { Folder = f }
	for _, n in { "Kit", "ZoneMap", "Battle", "EnemyArmor", "Events", "Reinforcements" } do
		local m = f:FindFirstChild(n)
		if m then local ok, v = pcall(require, m); if ok then S[n] = v end end
	end
	return S
end
local function myTanks(S, t)
	local out = {}
	local sq = workspace:FindFirstChild("Squads") and workspace.Squads:FindFirstChild(t.Name)
	if not sq then return out end
	for u in S.Battle.Tanks do if u.Side == "Allied" and not u.Destroyed and u.Model and u.Model:IsDescendantOf(sq) then table.insert(out, u) end end
	return out
end
local EVENTS = { Artillery = true, CAS = true, Carpet = true, CarpetLight = true, CarpetHeavy = true, Convoy = true, Invasion = true, Advance = true, AirRaid = true }
local LOGS = { ArmorLog = true, InfLog = true, PBLog = true, NestLog = true, SquadDebug = true, ForceMineHL = true }
local function findTank(a)
	if typeof(a) ~= "string" then return nil end
	local want = a:lower():gsub("[%s%-%.]", "")
	for k, t in C.Tanks do
		if k:lower() == want or t.Name:lower():gsub("[%s%-%.]", "") == want or (t.Short or ""):lower():gsub("[%s%-%.]", "") == want then return k end
	end
end

local last = {}
local handle
remote.OnServerInvoke = function(p, cmd, target, a, b)
	if not isAdmin(p) then return { Error = "Not an admin" } end
	local readOnly = cmd == "Info" or cmd == "Owned" or cmd == "Players" or cmd == "Passes" or cmd == "AdminRights"
	if not readOnly then
		if last[p] and os.clock() - last[p] < 0.12 then return { Error = "Slow down" } end
		last[p] = os.clock()
	end
	local t = p
	if target ~= nil then
		t = typeof(target) == "number" and Players:GetPlayerByUserId(target) or nil
		if not t then return { Error = "That player has left" } end
	end
	local ok, res = pcall(handle, p, t, cmd, a, b)
	if not ok then warn("[Admin] " .. tostring(cmd) .. ": " .. tostring(res)); return { Error = "Failed: " .. tostring(res):sub(1, 80) } end
	return res
end
function handle(p, t, cmd, a, b)
	local who = (t == p) and "" or (" (" .. t.Name .. ")")
	local function ok(msg) return { Ok = msg .. who } end
	if cmd == "Players" then
		local list = {}
		for _, q in Players:GetPlayers() do table.insert(list, { Id = q.UserId, Name = q.Name, Area = q:GetAttribute("Area"), Admin = isAdmin(q) }) end
		return { Data = list }
	elseif cmd == "AdminRights" then
		-- the target's admin status, and whether you may change it
		return { Data = { Admin = isAdmin(t), Head = isRoot(t), Granted = granted[tostring(t.UserId)] ~= nil, CanGrant = isRoot(p) and t ~= p and not isRoot(t) } }
	elseif cmd == "SetAdmin" then
		if not isRoot(p) then return { Error = "Only the head admin can make or remove admins" } end
		if t == p then return { Error = "Pick another player as the target first" } end
		if isRoot(t) then return { Error = t.Name .. " is a head admin already" } end
		local on = a == true
		local good, msg = setGrant(p, t, on)
		if not good then return { Error = msg } end
		warn("[Admin] " .. p.Name .. (on and " made " or " removed ") .. t.Name .. (on and " an admin" or " as admin"))
		return { Ok = on and (t.Name .. " is now an admin (in every server)") or (t.Name .. " is no longer an admin") }
	elseif cmd == "Info" then
		local S = session(t)
		local info = { Name = t.Name, Supplies = t:GetAttribute("Supplies"), Slots = t:GetAttribute("Unlocked"), Area = t:GetAttribute("Area"),
			Clock = workspace:GetAttribute("ClockOverride"), Weather = workspace:GetAttribute("WeatherOverride") }
		info.Logs = {}
		for n in LOGS do info.Logs[n] = workspace:GetAttribute(n) == true end
		if S and S.ZoneMap and S.Battle then
			local held, total = 0, 0
			for i = 1, S.ZoneMap.Count do
				if not S.ZoneMap.Data.Zones[i].home then total += 1; if S.ZoneMap.Owner(i) == "Allied" then held += 1 end end
			end
			local men, veh = 0, 0
			for s in S.Battle.Soldiers do if not s.Dead then men += 1 end end
			for u in S.Battle.Tanks do if u.Side == "Axis" and not u.Destroyed then veh += 1 end end
			info.Held, info.Points, info.Men, info.Vehicles = held, total, men, veh
			info.Strength = S.Folder:GetAttribute("EnemyStrength")
			info.Event = S.Kit and S.Kit.EventActive or (S.Events and S.Events.Active and S.Events.Active())
			info.God = S.Kit and S.Kit.GodMode == true
			info.Platoon = #myTanks(S, t)
		end
		return { Data = info }
	elseif cmd == "AdminBox" or cmd == "Remove" or cmd == "GiveAll" or cmd == "ClearTanks" or cmd == "SetSupplies" or cmd == "Slots" or cmd == "MaxUpgrades" or cmd == "ResetUpgrades" or cmd == "ResetProfile" or cmd == "Owned" then
		local arg = a
		if cmd == "Remove" then arg = findTank(a) or a end
		local good, msg = Profiles.Admin(t, cmd, arg)
		if not good then return { Error = tostring(msg) } end
		if cmd == "Owned" then return { Data = msg } end
		return ok(msg)
	elseif cmd == "Passes" or cmd == "SetPass" then
		local hook = game.ServerStorage:FindFirstChild("PassAdmin")
		if not hook then return { Error = "Passes aren't running" } end
		if cmd == "Passes" then return { Data = hook:Invoke(t, "List") } end
		if typeof(a) ~= "string" then return { Error = "No pass" } end
		local good, msg = hook:Invoke(t, "Set", a, b == true)
		if not good then return { Error = tostring(msg) } end
		return ok(msg)
	elseif cmd == "ServerUpdate" then
		-- a = "Rejoin" | "Shutdown", b = "All" | "This"
		local hook = game.ServerStorage:FindFirstChild("ServerUpdateCmd")
		if not hook then return { Error = "Server update isn't running" } end
		local good, msg = hook:Invoke(a, b == "All" and "All" or "This", "")
		if not good then return { Error = tostring(msg) } end
		warn("[Admin] " .. p.Name .. " pushed an update: " .. tostring(a) .. " / " .. tostring(b))
		return { Ok = msg }
	elseif cmd == "Clock" then
		local h = tonumber(a)
		workspace:SetAttribute("ClockOverride", h and math.clamp(h, 0, 23.99) or nil)
		return { Ok = h and string.format("Time pinned at %02d:%02d for everyone", math.floor(h), math.floor((h % 1) * 60)) or "Day/night cycle running again" }
	elseif cmd == "Weather" then
		-- (weather events, owner 10 Dec 2026) a = a weather class (FOG, SANDSTORM, STORM, SNOWSTORM, RAIN, CLEAR) or nil =
		-- back to each front's own weather. b = true: arrives in 107 s with the full warning card and countdown, as a
		-- real change does; otherwise at once. Whole server, like the clock.
		local FL = require(game.ReplicatedStorage.Squads.FrontLight)
		if a == nil then
			workspace:SetAttribute("WeatherOverride", nil)
			return { Ok = "Weather back to each front's own" }
		end
		if typeof(a) ~= "string" or not FL.Classes[a] then return { Error = "No such weather" } end
		if b == true then
			workspace:SetAttribute("WeatherOverride", string.format("%s@%d", a, math.floor(workspace:GetServerTimeNow() + 107)))
			return { Ok = a .. " coming in under 2 minutes (warning card first)" }
		end
		workspace:SetAttribute("WeatherOverride", a)
		return { Ok = "Weather pinned: " .. a }
	elseif cmd == "Log" then
		if not LOGS[a] then return { Error = "No such log" } end
		workspace:SetAttribute(a, b and true or nil)
		return { Ok = a .. (b and " on" or " off") }
	elseif cmd == "SuspCourse" or cmd == "SuspStop" or cmd == "SuspSpeed" then
		-- the suspension test lane (ServerStorage.Tools.SuspensionCourse): one tank driven over bumps, logs and ramps
		local SC = require(game.ServerStorage.Tools.SuspensionCourse)
		local good, msg
		if cmd == "SuspStop" then good, msg = SC.Stop(t)
		elseif cmd == "SuspSpeed" then good, msg = SC.Speed(a)
		else
			local id = findTank(a)
			if not id then return { Error = "No tank called '" .. tostring(a) .. "'" } end
			good, msg = SC.Start(t, id, b)
		end
		if not good then return { Error = tostring(msg) } end
		return { Ok = msg }
	end
	-- everything below works on the target's battle
	local battleCmds = { ClearFront = 1, KillInfantry = 1, KillArmour = 1, Reveal = 1, Heal = 1, God = 1, SpawnEnemy = 1, Event = 1, StopEvent = 1, Reinforce = 1, CrewHit = 1 }
	if battleCmds[cmd] then
		local S = session(t)
		if not (S and S.Battle and S.ZoneMap) then return { Error = "Their battle is still starting" } end
		if cmd == "KillInfantry" or cmd == "ClearFront" then
			local n = 0
			for s in table.clone(S.Battle.Soldiers) do if not s.Dead then S.Battle.DamageSoldier(s, 9999); n += 1 end end
			if cmd == "KillInfantry" then return ok(n .. " enemy soldiers killed") end
		end
		if cmd == "KillArmour" or cmd == "ClearFront" then
			local n = 0
			for _, u in S.EnemyArmor.Units do
				if not u.Destroyed and u.Side ~= "Allied" then
					u.Health = 0; if u.Model then u.Model:SetAttribute("Health", 0) end
					if u.OnDestroyed then pcall(u.OnDestroyed, u) end
					n += 1
				end
			end
			if cmd == "KillArmour" then return ok(n .. " enemy vehicles destroyed") end
		end
		if cmd == "ClearFront" then
			-- owner AND a full flag: a held point with its flag at 0 is lost again on the next zone tick
			for i = 1, S.ZoneMap.Count do
				if not S.ZoneMap.Data.Zones[i].home then
					S.ZoneMap.SetOwner(i, "Allied")
					local zm = S.ZoneMap.ZoneModel(i)
					if zm and S.Kit then zm:SetAttribute(S.Kit.A("Capture"), 1) end
				end
			end
			return ok("Front cleared - the exit gate opens")
		elseif cmd == "Reveal" then
			local st = workspace:GetServerTimeNow()
			local mine = myTanks(S, t)
			local n = 0
			local function mark(m, c)
				m:SetAttribute("SpottedAt", st); m:SetAttribute("ReconUntil", st + 30)
				for _, u in mine do if u.Known then u.Known[c] = os.clock() end end
				n += 1
			end
			for s in S.Battle.Soldiers do if not s.Dead and s.Model then mark(s.Model, s) end end
			for u in S.Battle.Tanks do if u.Side == "Axis" and not u.Destroyed and u.Model then mark(u.Model, u) end end
			return ok(n .. " enemies marked for 30 s")
		elseif cmd == "Heal" then
			local n = 0
			local Mods = S.Battle.Modules
			for _, u in myTanks(S, t) do
				u.Health = u.MaxHealth or u.Health; u.Model:SetAttribute("Health", math.floor(u.Health + 0.5))
				if Mods and Mods.Clear then pcall(Mods.Clear, u) end
				u.ImmobileUntil, u.ShockUntil, u.BurnUntil, u.GunnerHurtUntil = nil, nil, nil, nil
				u.Model:SetAttribute("Immobile", false); u.Model:SetAttribute("Shocked", nil)
				if S.Battle.Crew and u.Crew then pcall(S.Battle.Crew.Refill, u) end
				n += 1
			end
			-- and the knocked-out ones: back at camp, repaired, at once
			local back = 0
			if S.Kit and S.Kit.ReviveAll then local okR, k = pcall(S.Kit.ReviveAll); if okR then back = k or 0 end end
			return ok(n .. " tanks repaired" .. (back > 0 and (", " .. back .. " knocked-out tanks back at camp") or ""))
		elseif cmd == "CrewHit" then
			-- testing the crew system: knock out `b` men (default 1) in zone `a` (Turret / HullFront / Hull / Driver)
			-- of the target's first live tank
			local Crew = S.Battle.Crew
			for _, u in myTanks(S, t) do
				if u.Crew and not u.Destroyed then
					local n, lost = Crew.Hit(u, a or "Hull", tonumber(b) or 1, u.Pos + Vector3.new(0, 4, 0), S.Battle)
					if lost then u.Health = 0; u.Model:SetAttribute("Health", 0); if u.OnDestroyed then u.OnDestroyed(u, nil) end end
					return ok(string.format("%d crewmen knocked out on %s (crew %d/%d)", n, u.Short or "?", Crew.Alive(u)))
				end
			end
			return { Error = "No tank with a crew" }
		elseif cmd == "God" then
			S.Kit.GodMode = a and true or nil
			return ok("God mode " .. (a and "ON - nothing hurts the platoon" or "off"))
		elseif cmd == "SpawnEnemy" then
			local id = findTank(a)
			if not id then return { Error = "No vehicle called '" .. tostring(a) .. "'" } end
			local hrp = t.Character and t.Character:FindFirstChild("HumanoidRootPart")
			if not hrp then return { Error = "No character to spawn it near" } end
			local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
			look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
			-- (17 Dec 2026: set down on the ground itself - terrain and the map's Ground slabs and roads only; a ray that
			--  hit anything put a Tiger E on a tree canopy 20 studs up - and on a clear spot: wrecks and live vehicles are
			--  in workspace.Squads, which the old ray skipped, so a ZiS-3 came down inside a wreck)
			local A = S.Battle.Area and S.Battle.Area()
			local gp = RaycastParams.new(); gp.FilterType = Enum.RaycastFilterType.Include
			gp.FilterDescendantsInstances = { workspace.Terrain, A and A:FindFirstChild("Ground") or nil }
			local ex = { workspace.Terrain, t.Character }
			for _, n in { "Ground", "Zones", "Boundary", "Border" } do local f = A and A:FindFirstChild(n); if f then table.insert(ex, f) end end
			local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = ex
			local tpl = game.ServerStorage:FindFirstChild("TankTemplates") and game.ServerStorage.TankTemplates:FindFirstChild(C.Tanks[id].Template or "")
			local hs = (tpl and tpl:GetAttribute("HullSize")) or Vector3.new(4, 3, 8)
			local squads = workspace:FindFirstChild("Squads")
			local function spot(at)
				local h = workspace:Raycast(Vector3.new(at.X, hrp.Position.Y + 120, at.Z), Vector3.new(0, -400, 0), gp)
				if not h then return nil end
				local g = h.Position
				local box = CFrame.lookAt(g, g - look) + Vector3.new(0, hs.Y / 2 + 0.5, 0)
				for _, q in workspace:GetPartBoundsInBox(box, hs + Vector3.new(2, 0, 2), op) do
					-- (a vehicle or wreck, or anything solid you can see: a house, a wall, a tree trunk)
					if (squads and q:IsDescendantOf(squads)) or (q.CanCollide and q.Transparency < 0.9) then return nil end
				end
				return g
			end
			local side = Vector3.new(-look.Z, 0, look.X)
			local g, dist
			for _, d in { 45, 38, 55, 30, 65 } do
				for _, s in { 0, 10, -10, 20, -20 } do
					g = spot(hrp.Position + look * d + side * s)
					if g then dist = d break end
				end
				if g then break end
			end
			if not g then return { Error = "No clear ground ahead to put it on" } end
			local u = S.EnemyArmor.Spawn(id, CFrame.lookAt(g, g - look), { Zone = S.ZoneMap.ZoneAt(g), Threat = -look })
			if not u then return { Error = "Couldn't spawn " .. id } end
			return ok(C.Tanks[id].Name .. " spawned " .. dist .. " studs ahead")
		elseif cmd == "Event" then
			if not EVENTS[a] then return { Error = "No such event" } end
			if not S.Events then return { Error = "Events aren't running" } end
			if S.ZoneMap.Def and S.ZoneMap.Def.Tutorial then return { Error = "No events on the tutorial front" } end
			local good, msg = S.Events.Start(a)
			if not good then return { Error = tostring(msg or "couldn't start") } end
			return ok(a .. " started")
		elseif cmd == "StopEvent" then
			local was = S.Events and S.Events.Stop()
			return ok(was and ("Stopped: " .. was) or "No event was running")
		elseif cmd == "Reinforce" then
			if not (S.Reinforcements and S.Reinforcements.Force) then return { Error = "Reinforcements aren't running" } end
			task.spawn(S.Reinforcements.Force)
			return ok("Enemy reinforcement column on its way")
		end
	end
	if cmd == "Give" then
		if typeof(a) ~= "string" then return { Error = "Type a tank id" } end
		-- accept ids and names, any case
		local want = a:lower():gsub("[%s%-%.]", "")
		local id
		for k, t in C.Tanks do
			if k:lower() == want or t.Name:lower():gsub("[%s%-%.]", "") == want or (t.Short or ""):lower():gsub("[%s%-%.]", "") == want then id = k break end
		end
		if not id then return { Error = "No tank called '" .. a .. "'" } end
		local good, where = Profiles.AdminGive(t, id)
		if not good then return { Error = C.Tanks[id].Name .. ": " .. tostring(where) } end
		return ok(C.Tanks[id].Name .. " added " .. where)
	elseif cmd == "Supplies" then
		local n = tonumber(a)
		if not n or n ~= n or math.abs(n) > 1e7 then return { Error = "Type an amount" } end
		Profiles.AdminSupplies(t, math.floor(n))
		return ok((n >= 0 and "+" or "") .. math.floor(n) .. " Supplies")
	elseif cmd == "Fronts" then
		-- which fronts have a map to fight on (in the world or waiting in ServerStorage.AreaStore)
		local built = {}
		for id in Defs.Areas do if frontBuilt(id) then built[id] = true end end
		return { Ok = "fronts", Data = built }
	elseif cmd == "Teleport" then
		if typeof(a) ~= "string" or not Defs.Get(a) then return { Error = "No such front" } end
		if not frontBuilt(a) then return { Error = (Defs.Get(a).Name or a) .. " isn't built yet" } end
		local s = game.ServerStorage:FindFirstChild("Sessions") and game.ServerStorage.Sessions:FindFirstChild("S_" .. t.UserId)
		if not (s and s:GetAttribute("Ready")) then return { Error = "Their battle is still starting — try again in a moment" } end
		goTo:Fire(t, a)
		return ok("Moving to " .. Defs.Get(a).Name)
	end
	return { Error = "Unknown command" }
end
Players.PlayerRemoving:Connect(function(p) last[p] = nil end)

--[[
	BalanceLog — records how a battle goes, for balancing. Runs in every session; costs one poll every 2 s.
	  • front, player faction, platoon (tank ids), start time
	  • every zone capture / loss (who, when), and when the front was cleared
	  • vehicles knocked out on each side (by type), infantry killed on each side
	  • supplies earned (all battle pay) and spent (support calls, emplacements, repairs)
	  • support called (which, when) - read off the player's cooldown attributes CD_<id>
	The live record is ServerStorage.BalanceLogs.<Area>_<UserId>_<n> (a JSON StringValue), updated every 10 s,
	and a summary is printed when the front is cleared or the session ends.

	Studio test runs: workspace attribute BalanceRun = time cap in minutes turns Auto mode on (and allows it) a
	few seconds into the battle, lets it fight unattended, and sets workspace BalanceDone = true when the front
	is cleared, the platoon is wiped out, or the time runs out.
]]
local Kit = require(script.Parent.Kit)
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local Profiles = require(game.ServerStorage.Profiles)
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local Http = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local player = Kit.Player
if not player then return {} end

local root = game.ServerStorage:FindFirstChild("BalanceLogs") or Instance.new("Folder")
root.Name = "BalanceLogs"; root.Parent = game.ServerStorage
local runN = #root:GetChildren() + 1
local val = Instance.new("StringValue"); val.Name = string.format("%s_%d_%02d", ZoneMap.Area or "?", player.UserId, runN); val:SetAttribute("T", os.time()); val.Parent = root
-- (a live server keeps only the last 20 records)
do
	local all = root:GetChildren()
	if #all > 20 then
		table.sort(all, function(x, y) return x:GetAttribute("T") < y:GetAttribute("T") end)
		for k = 1, #all - 20 do all[k]:Destroy() end
	end
end
val:SetAttribute("T", os.time())

local t0 = os.clock()
local function now() return math.floor((os.clock() - t0) * 10 + 0.5) / 10 end
local function data() return Profiles.Data[player] end
local d0 = data()
local earned0 = d0 and (d0.Earned or 0) or 0
local supplies0 = d0 and d0.Supplies or 0

local L = {
	Area = ZoneMap.Area, Faction = ZoneMap.Def and ZoneMap.Def.Player, Enemy = ZoneMap.Def and ZoneMap.Def.Enemy,
	Year = ZoneMap.Def and ZoneMap.Def.Year, Zones = ZoneMap.Count, Auto = false,
	Platoon = {}, Captures = {}, Lost = {}, Support = {},
	Kills = { Tanks = {}, Infantry = 0 }, Losses = { Tanks = {}, Infantry = 0 },
	EnemySeen = { Tanks = 0, Infantry = 0 }, Cleared = nil, End = nil, Reason = nil,
	-- every shell that hits a vehicle: by the side that fired it - how many, how many did damage, damage done
	Shots = { Allied = { Hits = 0, Pens = 0, Dmg = 0 }, Axis = { Hits = 0, Pens = 0, Dmg = 0 } },
	-- the longest stretch with no capture and no kill (a stalled attack), and the current one
	LongestStall = 0, StallNow = 0,
	Earned = 0, Spent = 0, Duration = 0,
}
-- units we've seen, and whether we've counted their death yet
local seenU, deadU = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local tracked = {}
local seenS, deadS = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local owner = {}
for z = 1, ZoneMap.Count do owner[z] = ZoneMap.Owner(z) end
local cds = {}

local lastProgress = 0
local function idOf(u) return (u.Spec and u.Spec.Id) or (u.Model and u.Model:GetAttribute("TankId")) or "?" end
local function bump(t, k) t[k] = (t[k] or 0) + 1 end
-- a real knock-out, not a tank taken off the field: session teardown (dropSquad), a move to a new area and a
-- garage swap in camp all set u.Destroyed with the tank unhurt, and were counted as losses (11 Dec, batch 6:
-- Moscow logged "lost 4" with the platoon idle in camp). Every real death path sets Health 0 or the model's
-- Destroyed attribute (SquadServer/EnemyArmor onDestroyed).
local function realDeath(u)
	if (u.Health or 1) <= 0 or u.State == "Destroyed" then return true end
	local ok, d = pcall(function() return u.Model and u.Model:GetAttribute("Destroyed") end)
	return ok and d == true
end

-- count hits / penetrations: wrap this session's ShellHit (every caller looks it up on Battle at call time)
-- Only hits ShellHit actually applies are counted: its early returns (no unit, a unit already destroyed, a tank
-- in the safe camp, an Allied tank under admin god mode, an unknown gun) do nothing to the target, so they are
-- not hits (11 Dec, batch 7: they were counted, and a nil unit counted as one of OUR hits). Checked BEFORE the
-- call, as Battle.ShellHit checks them, since the call itself can set u.Destroyed.
local function hitApplies(u, gun)
	if not u or u.Destroyed or u.InSafe then return false end
	if Kit.GodMode and u.Side == "Allied" then return false end
	if type(gun) == "string" then gun = C.Guns and C.Guns[gun] end
	return gun ~= nil
end
do
	local orig = Battle.ShellHit
	Battle.ShellHit = function(u, part, pos, dir, gun, dist, shooter, ...)
		if not hitApplies(u, gun) then return orig(u, part, pos, dir, gun, dist, shooter, ...) end
		local before = u.Health
		local r = table.pack(orig(u, part, pos, dir, gun, dist, shooter, ...))
		local side = (u.Side == "Allied") and "Axis" or "Allied"     -- the side that FIRED
		local S = L.Shots[side]
		S.Hits += 1
		local dmg = (before and u.Health and before - u.Health) or 0
		if dmg > 0 or (u and u.Destroyed) then S.Pens += 1; S.Dmg += math.max(0, dmg) end
		if u and (u.Destroyed or (u.Health or 1) <= 0) and not deadU[u] then
			deadU[u] = true
			if u.Side == "Allied" then bump(L.Losses.Tanks, idOf(u)) else bump(L.Kills.Tanks, idOf(u)) end
		end
		return table.unpack(r, 1, r.n)
	end
end
local function poll()
	-- vehicles: a unit that dies is dropped from Battle.Tanks soon after, so a death is counted either when we
	-- see it flagged, or when a unit we were tracking has gone with no health left
	local alive = 0
	local present = {}
	for u in Battle.Tanks do
		present[u] = true
		if not seenU[u] then
			seenU[u] = { Side = u.Side, Id = idOf(u) }
			local mine = u.Side == "Allied" and u.Model and u.Model.Parent and u.Model:IsDescendantOf(workspace.Squads) and not u.Model.Parent.Name:find("^_Axis") and not u.Model.Parent.Name:find("^_Support_%d")
			seenU[u].Mine = mine
			if mine then
				if now() < 30 then table.insert(L.Platoon, seenU[u].Id) else L.Respawns = (L.Respawns or 0) + 1 end
			elseif u.Side ~= "Allied" then
				L.EnemySeen.Tanks += 1
			end
		end
		if u.Destroyed and not deadU[u] and realDeath(u) then
			deadU[u] = true
			if u.Side == "Allied" then bump(L.Losses.Tanks, idOf(u)) else bump(L.Kills.Tanks, idOf(u)) end
		end
		if seenU[u].Mine and not u.Destroyed then alive += 1 end
	end
	for u, info in tracked do
		if not present[u] then
			tracked[u] = nil
			if not deadU[u] and realDeath(u) then
				deadU[u] = true
				if info.Side == "Allied" then bump(L.Losses.Tanks, info.Id) else bump(L.Kills.Tanks, info.Id) end
			end
		end
	end
	for u in present do tracked[u] = seenU[u] end
	-- infantry: a death is caught the moment it happens (the dead are dropped from the lists quickly)
	local function watchS(s, isAlly)
		if seenS[s] then return end
		seenS[s] = true
		if not isAlly then L.EnemySeen.Infantry += 1 end
		local function died()
			if deadS[s] then return end
			deadS[s] = true
			if isAlly then L.Losses.Infantry += 1 else L.Kills.Infantry += 1 end
		end
		if s.Dead or (s.Hum and s.Hum.Health <= 0) then died() return end
		if s.Hum then s.Hum.Died:Connect(died) end
	end
	for s in Battle.Soldiers do watchS(s, false) end
	for s in Battle.Allies do watchS(s, true) end
	-- zones
	for z = 1, ZoneMap.Count do
		local o = ZoneMap.Owner(z)
		if o ~= owner[z] then
			local name = ZoneMap.Data.Zones[z] and ZoneMap.Data.Zones[z].name or tostring(z)
			if o == "Allied" then table.insert(L.Captures, { Zone = name, T = now() }) else table.insert(L.Lost, { Zone = name, T = now() }) end
			owner[z] = o
		end
	end
	if not L.Cleared and ZoneMap.Cleared() then L.Cleared = now() end
	-- stall: time since the last capture or kill
	local prog = #L.Captures + L.Kills.Infantry
	for _, n in L.Kills.Tanks do prog += n end
	if prog ~= L._prog then L._prog = prog; lastProgress = now() end
	L.StallNow = math.floor(now() - lastProgress)
	L.LongestStall = math.max(L.LongestStall, L.StallNow)
	-- support: a fresh cooldown attribute = a call
	for k, v in player:GetAttributes() do
		if k:sub(1, 3) == "CD_" and typeof(v) == "number" and v ~= cds[k] then
			if cds[k] ~= nil or v > workspace:GetServerTimeNow() then table.insert(L.Support, { Id = k:sub(4), T = now() }) end
			cds[k] = v
		end
	end
	-- money
	local d = data()
	if d then
		L.Earned = (d.Earned or 0) - earned0
		L.Spent = math.max(0, L.Earned - (d.Supplies - supplies0))
	end
	L.Duration = now()
	return alive
end
local function write() pcall(function() val.Value = Http:JSONEncode(L) end) end

local function summary()
	local kt, lt = 0, 0
	for _, n in L.Kills.Tanks do kt += n end
	for _, n in L.Losses.Tanks do lt += n end
	print(string.format("[Balance] %s (%s vs %s, %s): %s after %.0f s - %d/%d zones taken, %d lost back | tanks killed %d, lost %d | infantry killed %d | our hits %d (%d pen), theirs %d (%d pen) | longest stall %d s | earned %d, spent %d | support calls %d | platoon %s",
		tostring(L.Area), tostring(L.Faction), tostring(L.Enemy), tostring(L.Year), L.Reason or "running", L.Duration, #L.Captures, L.Zones - 1, #L.Lost,
		kt, lt, L.Kills.Infantry, L.Shots.Allied.Hits, L.Shots.Allied.Pens, L.Shots.Axis.Hits, L.Shots.Axis.Pens, L.LongestStall, L.Earned, L.Spent, #L.Support, table.concat(L.Platoon, ",")))
end

local cap = RunService:IsStudio() and tonumber(workspace:GetAttribute("BalanceRun"))
if cap then
	workspace:SetAttribute("BalanceDone", false)
	task.delay(6, function()
		if not Kit.Alive() then return end
		player:SetAttribute("AutoAllowed", true)
		player:SetAttribute("AutoMode", true)
		L.Auto = true
	end)
end

local lastWrite = 0
local wiped = 0
while Kit.Alive() do
	local alive = poll()
	if os.clock() - lastWrite > 10 then lastWrite = os.clock(); write() end
	if cap then
		-- keep auto on (a stray manual order pauses it, nothing turns it back on otherwise)
		if L.Auto and not player:GetAttribute("AutoMode") then player:SetAttribute("AutoMode", true) end
		if #L.Platoon > 0 and alive == 0 then wiped += 2 else wiped = 0 end
		local reason = (L.Cleared and "CLEARED") or (wiped >= 90 and "WIPED") or (L.StallNow >= 240 and "STALLED") or (now() > cap * 60 and "TIMEOUT") or nil
		if reason then
			L.Reason = reason; L.End = now()
			write(); summary()
			workspace:SetAttribute("BalanceDone", true)
			break
		end
	elseif L.Cleared and not L.Reason then
		L.Reason = "CLEARED"; write(); summary()
	end
	task.wait(2)
end
if not L.Reason then L.Reason = "ENDED"; poll(); write(); summary() end
return L

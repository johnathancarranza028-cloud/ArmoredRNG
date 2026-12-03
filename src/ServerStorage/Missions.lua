--[[
	Missions - the daily login streak and the daily / weekly missions (definitions: ReplicatedStorage.Squads.MissionDefs).
	Kept in the profile:
	  d.Login    = { Last = day last claimed, Streak = days in a row (1..7) }
	  d.Missions = { Day = n, Week = n, D = { {Id, P, C}... }, W = { {Id, P, C}... } }   (P progress, C claimed)
	  d.FreeCrates = free crates waiting (the next crates opened cost nothing)
	Profiles calls M.Progress(player, stat, n) as you play, and the Garage remote's "Missions" / "ClaimLogin" /
	"ClaimMission" actions land here. Player attribute MissionsReady = rewards waiting to be claimed (the menu's badge);
	Squads.MissionsChanged (RemoteEvent) tells the menu to refresh.
]]
local Players = game:GetService("Players")
local Defs = require(game.ReplicatedStorage.Squads.MissionDefs)
local M = {}

local Changed = game.ReplicatedStorage.Squads:FindFirstChild("MissionsChanged")
if not Changed then Changed = Instance.new("RemoteEvent"); Changed.Name = "MissionsChanged"; Changed.Parent = game.ReplicatedStorage.Squads end

local function Profiles() return require(game.ServerStorage.Profiles) end

-- deal `n` missions from a pool, the same ones all day/week for this player (seeded by player + day/week)
local function deal(pool, seed, n)
	local r = Random.new(seed)
	local idx = {}
	for i = 1, #pool do idx[i] = i end
	for i = #idx, 2, -1 do local j = r:NextInteger(1, i); idx[i], idx[j] = idx[j], idx[i] end
	local out = {}
	for i = 1, math.min(n, #idx) do table.insert(out, { Id = pool[idx[i]].Id, P = 0, C = false }) end
	return out
end

-- roll the lists over to today / this week
local function ensure(player, d)
	d.Missions = d.Missions or {}
	local ms = d.Missions
	local day, week = Defs.Day(), Defs.Week()
	if ms.Day ~= day or type(ms.D) ~= "table" then ms.Day = day; ms.D = deal(Defs.DAILY, player.UserId * 31 + day, Defs.PER) end
	if ms.Week ~= week or type(ms.W) ~= "table" then ms.Week = week; ms.W = deal(Defs.WEEKLY, player.UserId * 17 + week * 7919, Defs.PER) end
	-- the Veteran missions, once the commander has rebirthed enough (Staff Sergeant)
	if (d.Rebirths or 0) >= Defs.VETERAN_REBIRTHS then
		if ms.VWeek ~= week or type(ms.V) ~= "table" then ms.VWeek = week; ms.V = deal(Defs.VETERAN, player.UserId * 23 + week * 104729, Defs.PER) end
	else
		ms.V = nil
	end
	d.Login = d.Login or { Last = -1, Streak = 0 }
end

-- the streak day you'd claim today (1..7), or nil if already claimed today
local function loginDay(d)
	local today = Defs.Day()
	local L = d.Login
	if L.Last == today then return nil end
	if L.Last == today - 1 then return (L.Streak % #Defs.LOGIN) + 1 end
	return 1
end

local function ready(d)
	local n = loginDay(d) and 1 or 0
	for _, list in { d.Missions.D, d.Missions.W, d.Missions.V or {} } do
		for _, m in list do local def = Defs.ById[m.Id]; if def and not m.C and m.P >= def.Goal then n += 1 end end
	end
	return n
end

local function publish(player, d)
	player:SetAttribute("MissionsReady", ready(d))
	player:SetAttribute("FreeCrates", d.FreeCrates or 0)
end

local lastPing = {}
local function ping(player)
	-- (at most a few times a second: a big fight shouldn't flood the remote)
	local t = os.clock()
	if lastPing[player] and t - lastPing[player] < 0.5 then return end
	lastPing[player] = t
	Changed:FireClient(player)
end
Players.PlayerRemoving:Connect(function(p) lastPing[p] = nil end)

local function give(player, d, reward, reason)
	if reward.Crates then d.FreeCrates = (d.FreeCrates or 0) + reward.Crates end
	if reward.Supplies then Profiles().Award(player, reward.Supplies, reason) end
	if reward.Bonds then Profiles().GiveBonds(player, reward.Bonds, reason) end
end

function M.OnLoad(player)
	local d = Profiles().Data[player]; if not d then return end
	ensure(player, d); publish(player, d)
end

-- something countable happened
function M.Progress(player, stat, n)
	local d = Profiles().Data[player]; if not d or not n or n <= 0 then return end
	ensure(player, d)
	local hit = false
	for _, list in { d.Missions.D, d.Missions.W, d.Missions.V or {} } do
		for _, m in list do
			local def = Defs.ById[m.Id]
			if def and def.Stat == stat and not m.C and m.P < def.Goal then
				m.P = math.min(def.Goal, m.P + n); hit = true
				if m.P >= def.Goal then
					game.ReplicatedStorage.Squads.SupplyFeed:FireClient(player, 0, "MISSION DONE: " .. def.Text .. "  [L]")
				end
			end
		end
	end
	if hit then publish(player, d); ping(player) end
end

-- everything the MISSIONS tab shows
function M.State(player)
	local d = Profiles().Data[player]; if not d then return { Error = "Profile still loading" } end
	ensure(player, d); publish(player, d)
	local function view(list)
		local out = {}
		for _, m in list do
			local def = Defs.ById[m.Id]
			if def then table.insert(out, { Id = m.Id, Text = def.Text, Goal = def.Goal, P = m.P, C = m.C, Reward = def.Reward }) end
		end
		return out
	end
	local ld = loginDay(d)
	local streak = d.Login.Streak or 0
	if d.Login.Last ~= Defs.Day() and d.Login.Last ~= Defs.Day() - 1 then streak = 0 end
	return {
		Login = { CanClaim = ld ~= nil, Day = ld or (((streak - 1) % #Defs.LOGIN) + 1), Streak = streak },
		Daily = view(d.Missions.D), Weekly = view(d.Missions.W),
		Veteran = d.Missions.V and view(d.Missions.V) or nil, VeteranAt = Defs.VETERAN_REBIRTHS, Rebirths = d.Rebirths or 0,
		DayEnds = Defs.DayEnds(), WeekEnds = Defs.WeekEnds(), FreeCrates = d.FreeCrates or 0,
	}
end

function M.ClaimLogin(player)
	local d = Profiles().Data[player]; if not d then return { Error = "Profile still loading" } end
	ensure(player, d)
	local k = loginDay(d)
	if not k then return { Error = "Already claimed today - come back tomorrow" } end
	d.Login.Last = Defs.Day(); d.Login.Streak = k
	local reward = Defs.LOGIN[k]
	give(player, d, reward, "Daily reward - day " .. k)
	publish(player, d)
	Profiles().Save(player)
	return { Ok = true, Day = k, Reward = reward, State = M.State(player) }
end

function M.ClaimMission(player, kind, index)
	local d = Profiles().Data[player]; if not d then return { Error = "Profile still loading" } end
	ensure(player, d)
	local list = kind == "Weekly" and d.Missions.W or kind == "Veteran" and d.Missions.V or d.Missions.D
	if not list then return { Error = "No such mission" } end
	local m = typeof(index) == "number" and list[math.floor(index)]
	local def = m and Defs.ById[m.Id]
	if not def then return { Error = "No such mission" } end
	if m.C then return { Error = "Already claimed" } end
	if m.P < def.Goal then return { Error = "Not finished yet" } end
	m.C = true
	give(player, d, def.Reward, "Mission: " .. def.Text)
	publish(player, d)
	Profiles().Save(player)
	return { Ok = true, Reward = def.Reward, State = M.State(player) }
end

-- a free crate is used instead of Supplies when there is one
function M.TakeFreeCrate(player)
	local d = Profiles().Data[player]
	if d and (d.FreeCrates or 0) > 0 then d.FreeCrates -= 1; publish(player, d); return true end
	return false
end

return M

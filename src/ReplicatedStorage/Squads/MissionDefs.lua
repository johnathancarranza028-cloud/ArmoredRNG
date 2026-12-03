--[[
	MissionDefs - shared by the server (ServerStorage.Missions) and the menu (MISSIONS tab).
	  LOGIN    the 7-day login streak: day k pays LOGIN[k]; miss a day and it starts again at day 1; after
	           day 7 it loops back to day 1
	  DAILY    pool of daily missions; 3 are dealt each day (UTC midnight), the same 3 for the whole day
	  WEEKLY   pool of weekly missions; 3 are dealt each week (Monday 00:00 UTC)
	Stats a mission can count (sent by the server as you play):
	  Kill (any enemy vehicle)  Tank (enemy tanks, SPGs and tank destroyers)  Truck  Capture (a zone taken for
	  the first time in a battle)  Crate (crates opened)  Earn (Supplies earned in battle)
	A reward is { Supplies = n } and/or { Crates = n } (free crates: the next crates you open cost nothing).
]]
local M = {}
-- War Bonds (the premium currency) are earned free too: day 7 of the streak and every weekly mission
local BONDS = (require(script.Parent:WaitForChild("PassConfig")).Bonds) or {}
M.LOGIN = {
	{ Supplies = 300 },
	{ Supplies = 400 },
	{ Supplies = 500 },
	{ Supplies = 650 },
	{ Supplies = 800 },
	{ Supplies = 1000 },
	{ Supplies = 500, Crates = 1, Bonds = BONDS.LoginDay7 },
}
M.DAILY = {
	{ Id = "Kill8",    Stat = "Kill",    Goal = 8,    Text = "Destroy 8 enemy vehicles",     Reward = { Supplies = 350 } },
	{ Id = "Tank4",    Stat = "Tank",    Goal = 4,    Text = "Knock out 4 enemy tanks",      Reward = { Supplies = 450 } },
	{ Id = "Truck3",   Stat = "Truck",   Goal = 3,    Text = "Destroy 3 enemy trucks",       Reward = { Supplies = 250 } },
	{ Id = "Cap3",     Stat = "Capture", Goal = 3,    Text = "Capture 3 zones",              Reward = { Supplies = 400 } },
	{ Id = "Crate2",   Stat = "Crate",   Goal = 2,    Text = "Open 2 crates",                Reward = { Supplies = 300 } },
	{ Id = "Earn2k",   Stat = "Earn",    Goal = 2000, Text = "Earn 2,000 Supplies in battle", Reward = { Supplies = 400 } },
}
M.WEEKLY = {
	{ Id = "WKill60",  Stat = "Kill",    Goal = 60,    Text = "Destroy 60 enemy vehicles",      Reward = { Supplies = 2000 } },
	{ Id = "WTank25",  Stat = "Tank",    Goal = 25,    Text = "Knock out 25 enemy tanks",       Reward = { Supplies = 2500 } },
	{ Id = "WCap25",   Stat = "Capture", Goal = 25,    Text = "Capture 25 zones",               Reward = { Supplies = 2000 } },
	{ Id = "WCrate10", Stat = "Crate",   Goal = 10,    Text = "Open 10 crates",                 Reward = { Supplies = 1000, Crates = 1 } },
	{ Id = "WEarn20k", Stat = "Earn",    Goal = 20000, Text = "Earn 20,000 Supplies in battle", Reward = { Supplies = 2500 } },
}
for _, m in M.WEEKLY do m.Reward.Bonds = BONDS.Weekly end
-- VETERAN missions: open from Staff Sergeant (rebirth 4); 3 dealt each week, harder, paid in War Bonds
M.VETERAN = {
	{ Id = "VKill100", Stat = "Kill",    Goal = 100,   Text = "Destroy 100 enemy vehicles",     Reward = { Bonds = 20 } },
	{ Id = "VTank40",  Stat = "Tank",    Goal = 40,    Text = "Knock out 40 enemy tanks",       Reward = { Bonds = 25 } },
	{ Id = "VCap40",   Stat = "Capture", Goal = 40,    Text = "Capture 40 zones",               Reward = { Bonds = 20 } },
	{ Id = "VTruck20", Stat = "Truck",   Goal = 20,    Text = "Destroy 20 enemy trucks",        Reward = { Bonds = 15 } },
	{ Id = "VEarn40k", Stat = "Earn",    Goal = 40000, Text = "Earn 40,000 Supplies in battle", Reward = { Bonds = 25 } },
}
M.VETERAN_REBIRTHS = 4
M.ById = {}
for _, list in { M.DAILY, M.WEEKLY, M.VETERAN } do for _, m in list do M.ById[m.Id] = m end end
M.PER = 3
-- day / week numbers (UTC): a new day at midnight, a new week on Monday
function M.Day(t) return math.floor((t or os.time()) / 86400) end
function M.Week(t) return math.floor((M.Day(t) + 3) / 7) end      -- (day 0, 1 Jan 1970, was a Thursday)
function M.DayEnds(t) t = t or os.time(); return (M.Day(t) + 1) * 86400 - t end
function M.WeekEnds(t) t = t or os.time(); return ((M.Week(t) + 1) * 7 - 3) * 86400 - t end
function M.RewardText(r)
	local parts = {}
	if r.Supplies then table.insert(parts, "+" .. r.Supplies .. " Supplies") end
	if r.Crates then table.insert(parts, "+" .. r.Crates .. " free crate" .. (r.Crates > 1 and "s" or "")) end
	if r.Bonds then table.insert(parts, "+" .. r.Bonds .. " " .. (BONDS.Name or "War Bonds")) end
	return table.concat(parts, "  ·  ")
end
return M

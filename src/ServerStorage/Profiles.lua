--[[
	Profiles — each player's tank collection, kept in a DataStore ("TankProfiles_v1").
	  Supplies   currency earned in battle, spent on Supply Crates and on unlocking platoon slots
	  Owned      [tankId] = copies held (every crate roll adds one; each copy can fill one platoon slot)
	  Slots      [faction] = { tankId x6 } — your choice per slot on that nation's fronts
	  Unlocked   how many platoon slots take your own tanks (1 at the start; the rest use the front's issue tank)
	  Flags      one-off events (tutorial steps, free tanks)
	If DataStores are unavailable (Studio without API access) the profile lives for this session only.
	Client remote Squads.Garage (RemoteFunction):
	  "Get" | "OpenCrate", faction | "SetSlot", faction, index, tankId | "UnlockSlot"
	Tutorial / HUD read player attributes: Supplies, Unlocked, Saving, ProfileLoaded, Tut_<step>.
]]
local Players = game:GetService("Players")
local DSS = game:GetService("DataStoreService")
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local Garage = game.ReplicatedStorage.Squads.Garage
local Feed = game.ReplicatedStorage.Squads.SupplyFeed
local Upg = require(game.ReplicatedStorage.Squads.Upgrades)
local Mastery = require(game.ReplicatedStorage.Squads.Mastery)
-- rebirth: once the last WW2 front (CAMPAIGN_END) is cleared. Slot 5 opens at rebirth 1, slot 6 at rebirth 3,
-- the Korean War at rebirth 5. Tanks of KEEP_RANK rarity and up (and their mastery) stay; the rest goes.
local AreaDefs = require(game.ReplicatedStorage.Squads:WaitForChild("AreaDefs"))
-- (where the war ends depends on the rebirths: Okinawa, then Korea's last front from rebirth 5, Vietnam's from 10)
local function campaignEnd(d) return AreaDefs.CampaignEnd(d and d.Rebirths or 0) end
local CAMPAIGN_END = "Okinawa"
local KEEP_RARITY = "Epic"          -- (was Legendary: a rebirth took too much)
local REBIRTH_SUPPLIES = 2500       -- (was 1000)
local REBIRTH_SLOTS = 3             -- platoon slots you keep (was back to 2)
local Ranks = require(game.ReplicatedStorage.Squads:WaitForChild("Ranks"))
local REBIRTH_BONUS = 0.05        -- +5% Supplies earned, per rebirth (was 10%: too much by the end game)
local HttpService = game:GetService("HttpService")

local P = {}
P.Data = {}
local changed = Instance.new("BindableEvent")
P.SlotsChanged = changed.Event      -- (player, faction)
local upChanged = Instance.new("BindableEvent")
P.UpgradesChanged = upChanged.Event -- (player)
local UNITS = 6

local store
do
	local ok, s = pcall(function() return DSS:GetDataStore("TankProfiles_v1") end)
	if ok then store = s end
end
local function blank()
	return { V = 2, Supplies = C.StartSupplies, Owned = {}, Slots = {}, Unlocked = 1, Flags = {}, Crates = 0, Earned = 0, Upgrades = {}, Seen = {}, Rebirths = 0, Mastery = {}, Bonds = 0, Receipts = {} }
end
local function key(player) return "u_" .. player.UserId end
local function publish(player)
	local d = P.Data[player]; if not d then return end
	-- the sub-campaigns' rewards (AreaDefs.Sub[..].Reward), for good once that campaign is won:
	--   Luck (the Rising Sun): Rare and rarer weigh double in every crate, like the Luck Boost pass
	--   Manpower / Regen (the British Army): more starting and maximum Manpower, and it comes back faster
	local luck, mp, regen = false, 0, 1
	for key, s in Defs.Sub do
		if d.Flags and d.Flags["SubDone_" .. key] and s.Reward then
			if s.Reward.Luck then luck = true end
			mp += s.Reward.Manpower or 0
			regen *= s.Reward.Regen or 1
		end
	end
	player:SetAttribute("SubLuck", luck)
	player:SetAttribute("MPBonus", mp)
	player:SetAttribute("MPRegenMul", regen)
	player:SetAttribute("Supplies", d.Supplies)
	player:SetAttribute("Bonds", d.Bonds or 0)
	player:SetAttribute("Unlocked", d.Unlocked)
	player:SetAttribute("Upgrades", HttpService:JSONEncode(P.Levels(player)))
	player:SetAttribute("Rebirths", d.Rebirths or 0)
	local rk = Ranks.Of(d.Rebirths or 0)
	player:SetAttribute("Rank", rk.Name); player:SetAttribute("RankShort", rk.Short)
	-- (the rank in the player list too)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then ls = Instance.new("Folder"); ls.Name = "leaderstats"; ls.Parent = player end
	local rv = ls:FindFirstChild("Rank") or Instance.new("StringValue")
	rv.Name = "Rank"; rv.Value = rk.Short; rv.Parent = ls
	player:SetAttribute("RebirthCost", Ranks.SupplyCost(d.Rebirths or 0))
	player:SetAttribute("CanRebirth", d.Flags.CanRebirth == true)
	player:SetAttribute("MaxSlots", P.MaxSlots(player))
	for k, v in d.Flags do if k:sub(1, 4) == "Tut_" or k:sub(1, 4) == "Tip_" or k:sub(1, 4) == "Unl_" or k:sub(1, 7) == "Strike_" then player:SetAttribute(k, v) end end
end
local function load(player)
	local d, saving = nil, false
	if store then
		for attempt = 1, 3 do
			local ok, v = pcall(function() return store:GetAsync(key(player)) end)
			if ok then d = v; saving = true break end
			task.wait(1.5 * attempt)
		end
	end
	if type(d) ~= "table" then d = blank() end
	-- STUDIO SANDBOX (workspace attribute TestSandbox = true, never in a live server): a throwaway test profile
	-- instead of the real one - plenty of Supplies, every crate tank owned, a Japanese platoon, starting on the
	-- Test Range. Studio never writes profiles, and this one isn't even read from the store.
	-- (TestFresh = true as well: a brand-new player's profile instead - for balance runs - still never saved)
	if game:GetService("RunService"):IsStudio() and workspace:GetAttribute("TestSandbox") == true and workspace:GetAttribute("TestFresh") == true then
		d = blank()
		saving = false
		d.Flags.Sandbox = true
		player:SetAttribute("Sandbox", true)
	elseif game:GetService("RunService"):IsStudio() and workspace:GetAttribute("TestSandbox") == true then
		d = blank()
		saving = false
		d.Supplies = 1000000; d.Bonds = 5000; d.Rebirths = 1; d.Unlocked = 6
		for id, t in C.Tanks do if C.Rarity(t.Rarity) then d.Owned[id] = 1 end end
		d.Slots.Japan = { "HoRi", "TigerJP", "OI", "ChiRi", "ChiTo", "ChiNu" }
		-- (TestSlots = "NbFz,Maus,...": that platoon instead, for trying particular tanks)
		local ts = workspace:GetAttribute("TestSlots")
		if typeof(ts) == "string" and ts ~= "" then
			local list = ts:split(",")
			for _, f in { "Japan", "Germany", "USSR", "US", "UK" } do d.Slots[f] = list end
		end
		for _, f in { "Tut_Done", "Visit_Pacific", "Visit_JGuadalcanal", "Visit_JShuri" } do d.Flags[f] = true end
		d.Flags.LastArea = "TestRange"
		d.Flags.Sandbox = true
		player:SetAttribute("Sandbox", true)
	end
	d.Owned = d.Owned or {}; d.Slots = d.Slots or {}; d.Supplies = d.Supplies or 0
	d.Unlocked = math.clamp(d.Unlocked or 1, 1, UNITS); d.Flags = d.Flags or {}; d.Upgrades = d.Upgrades or {}; d.Seen = d.Seen or {}
	d.Rebirths = d.Rebirths or 0; d.Mastery = d.Mastery or {}
	-- (one-off, Nov 2026) crate films became unskippable the first time. Anything a player already had - owned
	-- or ever unboxed - before that counts as watched, so nobody is made to sit through a film they've seen.
	if not d.Flags.FilmsMigrated then
		for id, n in d.Owned do if (n or 0) > 0 and C.Tanks[id] then d.Flags["Film_" .. id] = true end end
		for id, v in d.Seen do if v and C.Tanks[id] then d.Flags["Film_" .. id] = true end end
		d.Flags.FilmsMigrated = true
	end
	d.Bonds = d.Bonds or 0; d.Receipts = d.Receipts or {}
	-- (one-off, Nov 2026) Paris became 1940: its free tank is now the Panzer II C and the German starter pack the
	-- Panzer IV C. Players who already got the 1941 Panzer II F / IV F1 that way are given the 1940 tank as well
	-- (their F / F1 stays and fights from Stalingrad on), and it takes the old one's slot
	if not d.Flags.Mig_1940 then
		d.Flags.Mig_1940 = true
		local function swap(old, new)
			d.Owned[new] = (d.Owned[new] or 0) + 1
			local sl = d.Slots.Germany
			if sl then for i = 1, UNITS do if sl[i] == old then sl[i] = new break end end end
		end
		if d.Flags.Free_Paris then swap("PzII", "PzIIC") end
		if d.Flags.Starter_Germany or d.Flags.Starter_Bundle then swap("PzIV", "PzIVC") end
	end
	-- (one-off, Dec 2026) the heaviest strikes became challenge-locked (Support.Locks). Whoever could already call
	-- one in keeps it: a commander with a rebirth has been everywhere; otherwise every front he has fought on
	-- where that strike was in service. Brand-new players earn them.
	if not d.Flags.Mig_StrikeLocks then
		d.Flags.Mig_StrikeLocks = true
		local okS, SL = pcall(require, game.ReplicatedStorage.Squads.Support)
		if okS and SL and SL.Locks then
			local veteran = (d.Rebirths or 0) > 0
			local fronts = {}
			for k, v in d.Flags do if v == true and typeof(k) == "string" and k:sub(1, 6) == "Visit_" then table.insert(fronts, k:sub(7)) end end
			if veteran or #fronts > 0 then
				for id in SL.Locks do
					if SL.LockNew and SL.LockNew[id] then continue end
					local def = SL.ById[id]
					local had = veteran
					for _, a in fronts do
						local ad = Defs.Get(a)
						if ad and def and SL.Available(def, ad.Player, ad.Year) then had = true break end
					end
					if had then d.Flags["Strike_" .. id] = true end
				end
			end
		end
	end
	-- slots 5 and 6 need rebirths 1 and 3
	d.Unlocked = math.min(d.Unlocked, 4 + (d.Rebirths >= 1 and 1 or 0) + (d.Rebirths >= 3 and 1 or 0))
	-- (the T-34 used to be wiped here when it was enemy-only; it's a crate tank now - Moscow, Kursk, Berlin -
	-- so a pulled T-34 must survive a rejoin)
	for _, s in d.Slots do for i, id in s do if not C.Tanks[id] or C.Tanks[id].Rarity == "Enemy" then s[i] = nil end end end
	if not player.Parent then return end
	P.Data[player] = d
	player:SetAttribute("Saving", saving)
	player:SetAttribute("ProfileLoaded", true)
	publish(player)
	do local ok, M = pcall(require, game.ServerStorage:FindFirstChild("Missions")); if ok and M then pcall(M.OnLoad, player) end end
	changed:Fire(player, nil)
end
local function save(player)
	local d = P.Data[player]
	if not d or not store or not player:GetAttribute("Saving") then return end
	-- (an update's hand-over server never writes: the player passes through it for a few seconds while their
	--  real save - made just before the move - is what the new server loads)
	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then return end
	-- Studio playtests read the real save but never write it (Studio has API access for reading the console
	-- diagnostics); set workspace attribute StudioSaveProfiles = true to allow it on purpose
	if game:GetService("RunService"):IsStudio() and workspace:GetAttribute("StudioSaveProfiles") ~= true then return end
	pcall(function() store:UpdateAsync(key(player), function() return d end) end)
end
function P.Save(player) task.spawn(save, player) end
-- ---------- War Bonds (the premium currency: PassConfig.Bonds) ----------
local PC = require(game.ReplicatedStorage.Squads.PassConfig)
local BONDS = PC.Bonds or { Name = "War Bonds", ElitePrice = 100 }
-- saved right now, waiting for the answer (a Robux purchase is only confirmed once it's safely stored)
function P.SaveNow(player)
	local d = P.Data[player]
	if not d then return false end
	if not store or not player:GetAttribute("Saving") then return true end
	if game:GetService("RunService"):IsStudio() and workspace:GetAttribute("StudioSaveProfiles") ~= true then return true end
	local ok = pcall(function() store:UpdateAsync(key(player), function() return d end) end)
	return ok
end
-- receipt: a Robux purchase's id - each one pays out exactly once, however often Roblox re-sends it
function P.GiveBonds(player, n, reason, receipt)
	local d = P.Data[player]; if not d or (n or 0) <= 0 then return false end
	d.Receipts = d.Receipts or {}
	if receipt then
		if table.find(d.Receipts, receipt) then return true end
		table.insert(d.Receipts, receipt)
		while #d.Receipts > 60 do table.remove(d.Receipts, 1) end
	end
	d.Bonds = (d.Bonds or 0) + math.floor(n)
	publish(player)
	Feed:FireClient(player, 0, "+" .. math.floor(n) .. " " .. BONDS.Name .. (reason and (" - " .. reason) or ""))
	if not receipt then task.spawn(save, player) end
	return true
end
-- Roblox's rules for paid random items: some players (by region) may not open them at all. Elite crates are
-- paid random items (War Bonds can be bought with Robux), so for them Elite crates and Bond packs are off.
-- (Until Roblox has answered, they count as restricted.)
local function checkPolicy(player)
	player:SetAttribute("PaidRandomRestricted", true)
	for attempt = 1, 3 do
		local ok, info = pcall(function() return game:GetService("PolicyService"):GetPolicyInfoForPlayerAsync(player) end)
		if ok and info then
			player:SetAttribute("PaidRandomRestricted", info.ArePaidRandomItemsRestricted == true)
			return
		end
		task.wait(2 * attempt)
	end
end
Players.PlayerAdded:Connect(checkPolicy)
for _, p in Players:GetPlayers() do task.spawn(checkPolicy, p) end
-- daily / weekly missions (ServerStorage.Missions; required lazily - it requires this module back)
local function mission(player, stat, n)
	local ok, M = pcall(require, game.ServerStorage:FindFirstChild("Missions"))
	if ok and M then pcall(M.Progress, player, stat, n) end
end
P.MissionProgress = mission

-- the area this player is fighting in (every player runs their own campaign)
function P.AreaOf(player) return (player and (player:GetAttribute("Campaign") or player:GetAttribute("Area"))) or Defs.Active() end
local function activeDef(player) return Defs.Get(P.AreaOf(player)) end
-- upgrade levels (PlatoonSize = slots beyond the first)
function P.Levels(player)
	local d = P.Data[player]
	local out = {}
	if not d then return out end
	for id, v in d.Upgrades or {} do out[id] = v end
	out.PlatoonSize = (d.Unlocked or 1) - 1
	return out
end
-- an enemy tank type met in battle shows up in the Index
function P.Discover(player, id)
	local d = P.Data[player]
	if d and C.Tanks[id] and not d.Seen[id] then d.Seen[id] = true end
end
-- is the player standing in the active area's base camp (the safe zone)?
function P.AtBase(player)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	-- (the campaign id isn't always the map's name: the Japanese Henderson Field campaign is fought on the
	--  Pacific map, Buna on New Guinea... so look the map up, not the campaign)
	local id = P.AreaOf(player)
	local map = (player and player:GetAttribute("Area")) or (Defs.MapOf and Defs.MapOf(id)) or id
	local area = workspace.Areas:FindFirstChild(map) or workspace.Areas:FindFirstChild(Defs.MapOf and Defs.MapOf(id) or id) or workspace.Areas:FindFirstChild(id)
	local camp = area and area:FindFirstChild("Zones") and area.Zones:FindFirstChild("BaseCampArea")
	if not hrp or not camp then return false end
	local l = camp.CFrame:PointToObjectSpace(hrp.Position)
	return math.abs(l.X) <= camp.Size.X / 2 and math.abs(l.Z) <= camp.Size.Z / 2
end
-- tanks the player fields (bought with Supplies, 1 to 6)
-- how many platoon slots this player may own: 4, +1 at rebirth 1, +1 at rebirth 3
function P.MaxSlots(player)
	local d = P.Data[player]
	local r = d and d.Rebirths or 0
	return 4 + (r >= 1 and 1 or 0) + (r >= 3 and 1 or 0)
end
function P.Rebirths(player) local d = P.Data[player]; return d and d.Rebirths or 0 end
-- ---------- mastery: per-tank XP and upgrade tree ----------
function P.MasteryOf(player, id)
	local d = P.Data[player]
	return d and d.Mastery and d.Mastery[id] or nil
end
function P.TankXP(player, id, xp)
	local d = P.Data[player]
	if not d or not id or not C.Tanks[id] or xp <= 0 or not P.Owns(player, id) then return end
	d.Mastery[id] = d.Mastery[id] or { XP = 0, U = {} }
	local e = d.Mastery[id]
	local before = Mastery.Level(e.XP)
	e.XP += math.floor(xp * Ranks.MasteryMul(d.Rebirths or 0))
	local after = Mastery.Level(e.XP)
	if after > before then
		Feed:FireClient(player, 0, string.format("%s reached MASTERY %d - new upgrades in INVENTORY", C.Tanks[id].Name, after))
	end
end
-- the campaign's last front cleared: rebirth becomes available
function P.CampaignCleared(player, areaId)
	local d = P.Data[player]; if not d then return end
	-- the last front of a sub-campaign: its Reward, once
	local a = Defs.Get(areaId)
	if a and a.SubCampaign and not a.Test and not Defs.NextFor(areaId) then
		local key = a.SubCampaign
		local s = Defs.Sub[key]
		if s and not d.Flags["SubDone_" .. key] then
			d.Flags["SubDone_" .. key] = true
			if s.Reward and s.Reward.Bonds then d.Bonds = (d.Bonds or 0) + s.Reward.Bonds end
			publish(player)
			Feed:FireClient(player, 0, s.Name .. " WON - reward: " .. (s.RewardText or ""))
			task.spawn(save, player)
		end
	end
	if areaId == campaignEnd(d) and not d.Flags.CanRebirth then
		d.Flags.CanRebirth = true
		publish(player)
		Feed:FireClient(player, 0, "THE WAR IS WON - you can REBIRTH: start the campaign again, stronger (menu > REBIRTH)")
		task.spawn(save, player)
	end
end
function P.PlatoonSize(player)
	local d = P.Data[player]
	return d and math.clamp(d.Unlocked or 1, 1, UNITS) or 1
end
function P.Owns(player, id)
	local t = C.Tanks[id]; if not t then return false end
	local d = P.Data[player]
	return d ~= nil and (d.Owned[id] or 0) > 0
end
-- issued tank for slot i on this nation's fronts (the active area's platoon if it's that nation's front)
-- issued tanks: only the tutorial's single M2A4 (slot 1), and nations with no Supply Crate of their own
-- (the German fronts) are issued their standard tank. Everywhere else a slot fields a tank you own, or nothing.
local function issued(faction, i, player)
	-- the only tank ever handed out without a crate or a front's free tank: the tutorial's single M2A4
	local def = activeDef(player)
	if def and def.Tutorial and def.Player == faction and def.Platoon and i == 1 then
		return def.Platoon[1]
	end
	return nil
end
-- slot -> tankId (false = empty). Each copy you own fills one slot: 2x M3 Stuart = up to 2 slots.
local function count(d, id) return (d and d.Owned[id]) or 0 end
function P.Count(player, id) return count(P.Data[player], id) end
-- a nation's platoon that has never been set up (every slot empty) while the player owns tanks of that
-- nation: crew the slots with the best of them, so arriving at a new front never fields nothing
-- (the player can rearrange it in the Garage)
local function autoFill(d, faction, def)
	if not (d and d.Owned) then return end
	local sl = d.Slots[faction]
	if sl then for i = 1, UNITS do if sl[i] then return end end end
	local pool = {}
	for id, n in d.Owned do
		local t = C.Tanks[id]
		if t and t.Faction == faction and (n or 0) > 0 and not t.Static and not (def and def.Player == faction and not C.InServiceAt(def, id)) then
			for _ = 1, n do table.insert(pool, id) end
		end
	end
	if #pool == 0 then return end
	-- (gun tanks and tank destroyers first, the strongest first; artillery and assault mortars only fill
	--  what's left over - a platoon of four Priests can't take a village)
	local function score(id)
		local t = C.Tanks[id]
		local s = (t.Pen or 50) + (t.Health or 100) * 0.5
		if t.Type == "Artillery" or t.Type == "SPG" then s -= 1000 end
		return s
	end
	table.sort(pool, function(a, b)
		local pa, pb = score(a), score(b)
		if pa ~= pb then return pa > pb end
		return a < b
	end)
	d.Slots[faction] = {}
	for i = 1, math.min(d.Unlocked or 1, #pool) do d.Slots[faction][i] = pool[i] end
end
-- the tutorial front: once slot #2 is bought and a tank of the front's nation is spare (the first crate,
-- opened before or after the slot), it goes into slot #2 beside the lent M2A4 - no trip to camp, no picking
function P.TutorialSlot2(player)
	local d = P.Data[player]
	local def = activeDef(player)
	if not (d and def and def.Tutorial) or d.Flags.Tut_Slot2 or (d.Unlocked or 1) < 2 then return end
	local f = def.Player
	d.Slots[f] = d.Slots[f] or {}
	if d.Slots[f][2] then return end
	local pick
	-- (one in service on this front first; failing that any of the nation's - the step must never stall)
	for pass = 1, 2 do
		for id, n in d.Owned do
			local t = C.Tanks[id]
			if t and t.Faction == f and (n or 0) > 0 and not t.Static and (pass == 2 or C.InServiceAt(def, id)) then
				local used = 0
				for k = 1, UNITS do if d.Slots[f][k] == id then used += 1 end end
				if used < n then pick = id break end
			end
		end
		if pick then break end
	end
	if not pick then return end
	d.Slots[f][2] = pick
	P.Flag(player, "Tut_Slot2", true)
	changed:Fire(player, f)
	publish(player)
end
function P.SlotIds(player, faction)
	local d = P.Data[player]
	-- the year lock (C.InServiceAt) applies on the front you're fighting on
	local def = activeDef(player)
	-- (admins bring anything, from any year)
	local lockEra = def ~= nil and def.Player == faction and not (player and player:GetAttribute("Admin") == true)
	-- (not on the tutorial front: there slot #1 is the lent M2A4 - autoFill would swap the first crate tank into
	--  it and leave the new slot #2 empty with nothing spare to put in it, a dead end in the tutorial)
	local tut = def ~= nil and def.Tutorial and def.Player == faction
	if d and d.Slots and not tut then autoFill(d, faction, lockEra and def or nil) end
	local out, used, benched = {}, {}, {}
	for i = 1, UNITS do
		local id = d and i <= d.Unlocked and d.Slots[faction] and d.Slots[faction][i]
		if id and (not P.Owns(player, id) or not C.Tanks[id] or C.Tanks[id].Faction ~= faction or (used[id] or 0) >= count(d, id)) then id = nil end
		if id and lockEra and not C.InServiceAt(def, id) then benched[i] = true; id = nil end
		if id then used[id] = (used[id] or 0) + 1 end
		if not id and d and i <= d.Unlocked then id = issued(faction, i, player) end
		out[i] = id or false
	end
	-- a slot holding a tank from after this front's year: it fields the best in-service tank you have spare
	-- instead (your pick stays saved and comes back on a front where it fought)
	if d and next(benched) then
		local spare = {}
		for id, n in d.Owned do
			local t = C.Tanks[id]
			if t and t.Faction == faction and not t.Static and C.InServiceAt(def, id) then
				for _ = 1, (n or 0) - (used[id] or 0) do table.insert(spare, id) end
			end
		end
		local function score(id)
			local t = C.Tanks[id]
			local s = (t.Pen or 50) + (t.Health or 100) * 0.5
			if t.Type == "Artillery" or t.Type == "SPG" then s -= 1000 end
			return s
		end
		table.sort(spare, function(a, b) local x, y = score(a), score(b); if x ~= y then return x > y end return a < b end)
		for i = 1, UNITS do
			if benched[i] and not out[i] and #spare > 0 then
				local id = table.remove(spare, 1)
				out[i] = id; used[id] = (used[id] or 0) + 1
			end
		end
	end
	return out
end
function P.TemplateFor(player, faction, i)
	local id = P.SlotIds(player, faction)[i]
	local t = id and C.Tanks[id]
	return t and game.ServerStorage.TankTemplates:FindFirstChild(t.Template) or nil
end
-- what each player plays on: last device + how many sessions on each (PC / Mobile / PlayStation / Xbox)
function P.Device(player, dev)
	local d = P.Data[player]; if not d then return end
	d.Devices = d.Devices or {}
	if d.LastDevice ~= dev or not player:GetAttribute("DeviceLogged") then d.Devices[dev] = (d.Devices[dev] or 0) + 1 end
	d.LastDevice = dev
end
-- a challenge counter (Support.Locks) goes up; returns the strikes it has just opened, if any
function P.UnlockProgress(player, stat, n)
	local d = P.Data[player]; if not d then return {} end
	local SL = require(game.ReplicatedStorage.Squads.Support)
	local function get(k) return d.Flags[k] end
	local was = {}
	for id in SL.Locks do was[id] = SL.LockOpen(id, get) end
	local k = "Unl_" .. stat
	d.Flags[k] = (tonumber(d.Flags[k]) or 0) + (n or 1)
	player:SetAttribute(k, d.Flags[k])
	local opened = {}
	for id in SL.Locks do
		if not was[id] and SL.LockOpen(id, get) then
			d.Flags["Strike_" .. id] = true
			player:SetAttribute("Strike_" .. id, true)
			table.insert(opened, id)
		end
	end
	return opened
end
function P.Flag(player, name, value)
	local d = P.Data[player]; if not d then return false end
	if value == nil then return d.Flags[name] end
	d.Flags[name] = value
	if name:sub(1, 4) == "Tut_" or name:sub(1, 4) == "Tip_" then player:SetAttribute(name, value) end
	return value
end

-- a front before the one this rebirth started the commander on: he can go back to it, but the war has moved on -
-- battle Supplies there are halved
local EARLIER_FRONT_MUL = 0.5
local noticed = setmetatable({}, { __mode = "k" })
local function earlierFront(player, d)
	if (d.Rebirths or 0) < 1 then return false end
	local area = (player:GetAttribute("Campaign") or player:GetAttribute("Area"))
	if not area then return false end
	local list = AreaDefs.Campaign(d.Rebirths)
	local startId = AreaDefs.StartArea(d.Rebirths)
	local ia, is = table.find(list, area), table.find(list, startId)
	return ia ~= nil and is ~= nil and ia < is
end
P.EarlierFront = function(player) local d = P.Data[player]; return d ~= nil and earlierFront(player, d) end
function P.Award(player, amount, reason)
	local d = P.Data[player]; if not d or amount <= 0 then return end
	-- (battle earnings on an earlier front: half; rewards, sales and grants are paid in full)
	do
		local r = tostring(reason or "")
		local battle = r ~= "Debug" and not r:find("^Daily reward") and not r:find("^Mission:") and not r:find("Starter Pack", 1, true)
			and not r:find("^Scrapped") and not r:find("^Recovered") and not r:find("^Bundle")
		if battle and earlierFront(player, d) then
			amount = math.max(1, math.floor(amount * EARLIER_FRONT_MUL + 0.5))
			local area = (player:GetAttribute("Campaign") or player:GetAttribute("Area"))
			if noticed[player] ~= area then
				noticed[player] = area
				pcall(function() Feed:FireClient(player, 0, "EARLIER FRONT - the war has moved on: Supplies earned here are HALVED") end)
			end
		end
	end
	-- Quartermaster: +10% per level on battle earnings
	local qm = (d.Upgrades and d.Upgrades.Quartermaster) or 0
	-- (fixed grants - debug, starter packs - are paid exactly as stated, no bonuses)
	if tostring(reason or ""):find("Starter Pack", 1, true) then
		d.Supplies += amount; d.Earned = (d.Earned or 0) + amount
		publish(player); Feed:FireClient(player, amount, reason)
		return
	end
	if qm > 0 and reason ~= "Debug" then amount = math.floor(amount * (1 + 0.1 * qm) + 0.5) end
	-- every rebirth: +10% on everything earned
	if (d.Rebirths or 0) > 0 and reason ~= "Debug" then amount = math.floor(amount * (1 + REBIRTH_BONUS * d.Rebirths) + 0.5) end
	d.Supplies += amount; d.Earned = (d.Earned or 0) + amount
	publish(player)
	Feed:FireClient(player, amount, reason)
	-- (battle earnings count for the "Earn Supplies" missions; rewards and debug grants don't)
	local r = tostring(reason or "")
	if r ~= "Debug" and not r:find("^Daily reward") and not r:find("^Mission:") then mission(player, "Earn", amount) end
end
-- pay for something in battle (support calls, emplacements); false if they can't afford it
function P.Spend(player, amount)
	local d = P.Data[player]; if not d or amount < 0 then return false end
	if d.Supplies < amount then return false end
	d.Supplies -= amount
	publish(player)
	task.spawn(save, player)
	return true
end
function P.Refund(player, amount)
	local d = P.Data[player]; if not d or amount <= 0 then return end
	d.Supplies += amount
	publish(player)
end
function P.AwardAll(amount, reason)
	for _, p in Players:GetPlayers() do P.Award(p, amount, reason) end
end
-- a vehicle was knocked out: bounty by type (+ tutorial milestones)
-- mult: the session's capture bonus (every point you hold in the area adds +15% to kill pay)
function P.VehicleKilled(t, only, mult)
	local bounty = math.floor((C.Bounty[t.Type] or 60) * (mult or 1) + 0.5)
	for _, p in (only and { only } or Players:GetPlayers()) do
		local d = P.Data[p]
		if d then
			if t.Type == "Truck" and not d.Flags.Tut_Truck then
				P.Flag(p, "Tut_Truck", true)
				bounty += 660    -- first kill: enough to buy platoon slot #2 (400) AND open a crate (300) for it
				                 -- (was +400: 445 in all, and the tutorial's "open a crate" step couldn't be done)
			elseif t.Type ~= "Truck" and not d.Flags.Tut_Tank then
				P.Flag(p, "Tut_Tank", true)
				bounty += 640    -- first tank ever: enough to unlock slot 2 and open another crate
			end
		end
		mission(p, "Kill", 1)
		if t.Type == "Truck" then mission(p, "Truck", 1)
		elseif t.Type == "Light" or t.Type == "Medium" or t.Type == "Heavy" or t.Type == "SPG" or t.Type == "TD" then mission(p, "Tank", 1) end
		P.Award(p, bounty, t.Name .. " destroyed" .. ((mult and mult > 1.001) and string.format(" (x%.2f held ground)", mult) or ""))
	end
end
-- a fresh start on a new front: every tank you collected stays behind except the Uncommon and Unique ones
-- (rarity as listed in the catalog, not a crate's local rating), Supplies are
-- reset to FRONT_SUPPLIES. Upgrades (platoon size included) carry over. The step from the tutorial
-- (Guadalcanal) to Leningrad is exempt: that's where the real campaign begins.
local FRONT_SUPPLIES = 1000
local NO_RESET = { Pacific = true, Leningrad = true }
local KEEP = { Uncommon = true, Mythic = true, Unique = true }
-- (changed: nothing is taken away any more - every tank you own comes with you, and you arrive with at least
-- FRONT_SUPPLIES to spend on the new front's crate)
function P.NewFront(player, areaId)
	local d = P.Data[player]; if not d then return end
	local topped = d.Supplies < FRONT_SUPPLIES
	d.Supplies = math.max(d.Supplies, FRONT_SUPPLIES)
	publish(player)
	local def = Defs.Get(areaId)
	Feed:FireClient(player, 0, "NEW FRONT: " .. ((def and def.Name) or areaId) .. " - your tanks and upgrades come with you" .. (topped and (". Supplies topped up to " .. FRONT_SUPPLIES) or ""))
	changed:Fire(player, nil)
	task.spawn(save, player)
end
-- arriving on a front that hands out a free tank (Leningrad: a T-26)
function P.Arrived(areaId, only)
	local def = Defs.Get(areaId)
	if not def then return end
	for _, p in (only and { only } or Players:GetPlayers()) do
		local dv = P.Data[p]
		if dv and not dv.Flags["Visit_" .. areaId] then
			dv.Flags["Visit_" .. areaId] = true
			if not NO_RESET[areaId] and not def.Tutorial then P.NewFront(p, areaId) end
		end
	end
	if not def.FreeTank then return end
	for _, p in (only and { only } or Players:GetPlayers()) do
		local d = P.Data[p]
		local flag = "Free_" .. areaId
		if d and not d.Flags[flag] then
			d.Flags[flag] = true
			local id = def.FreeTank
			d.Owned[id] = (d.Owned[id] or 0) + 1
			local f = C.Tanks[id].Faction
			d.Slots[f] = d.Slots[f] or {}
			if not d.Slots[f][1] then d.Slots[f][1] = id end
			-- the second slot opens empty: earn Supplies with the free tank, roll a crate, put the result in it
			d.Unlocked = math.max(d.Unlocked or 1, 2)
			publish(p)
			Feed:FireClient(p, 0, "FREE TANK: " .. C.Tanks[id].Name .. " — slot 2 is open: earn Supplies and roll a crate to fill it")
			changed:Fire(p, f)
			task.spawn(save, p)
		end
	end
end

-- a crate holds the tanks of its front; the rarity roll picks the band, a band the crate lacks falls to the
-- nearest band it has
local function rankOf(id) for k, r in C.Rarities do if r.Id == id then return k end end return 1 end
-- minRank (pity): bands below it are skipped, so the roll is that rarity or better
-- lucky: the Luck Boost pass (Rare and up weigh double - C.Chance)
local function roll(crateId, minRank, lucky)
	-- (1 in N: every tank its own chance - C.TankOdds; this is the same table the menu shows)
	if C.RollCrate then
		local id, rid = C.RollCrate(crateId, minRank, lucky == true)
		if id then return id, C.Rarity(rid) or C.Rarities[1] end
	end
	local full = C.CratePool(crateId)
	minRank = minRank or 1
	lucky = lucky == true
	local total = 0
	for k, r in C.Rarities do if k >= minRank then total += C.Chance(r, lucky) end end
	local x = math.random() * total
	local ri = #C.Rarities
	for k, r in C.Rarities do if k >= minRank then x -= C.Chance(r, lucky); if x <= 0 then ri = k break end end end
	-- pity: look upward first, so a forced Rare never falls back to a Common the crate happens to lack
	if minRank > 1 then
		for k = ri, #C.Rarities do
			local pool = {}
			for _, id in full do if C.RarityIn(crateId, id) == C.Rarities[k].Id then table.insert(pool, id) end end
			if #pool > 0 then return pool[math.random(#pool)], C.Rarities[k] end
		end
	end
	for off = 0, #C.Rarities do
		for _, k in { ri - off, ri + off } do
			local r = C.Rarities[k]
			if r then
				local pool = {}
				for _, id in full do if C.RarityIn(crateId, id) == r.Id then table.insert(pool, id) end end
				if #pool > 0 then return pool[math.random(#pool)], r end
			end
		end
	end
	local id = full[math.random(#full)]
	return id, C.Rarity(C.RarityIn(crateId, id)) or C.Rarities[1]
end
-- crates this player can buy: every front they have reached
local function cratesFor(player)
	local d = P.Data[player]
	local here = P.AreaOf(player)
	local out = {}
	-- admin boxes waiting to be opened come first
	if d and (d.AdminBoxes or 0) > 0 then table.insert(out, "AdminBox"); table.insert(out, "AdminBoxJapan"); table.insert(out, "AdminBoxUK") end
	for _, id in C.CrateOrder do
		if id == here or (d and d.Flags["Visit_" .. id]) then table.insert(out, id) end
	end
	return out
end
local function snapshot(player)
	local d = P.Data[player]
	local slots = {}
	for f in C.Crates do slots[f] = P.SlotIds(player, f) end
	for f in C.Defaults do slots[f] = P.SlotIds(player, f) end
	local def = activeDef(player)
	-- slots filled by the lent (issued) tank, not one of your own copies - the garage mustn't count them as yours
	local issuedSlots = {}
	for f, list in slots do
		for i, id in list do
			if id and id == issued(f, i, player) and not (d and d.Slots[f] and d.Slots[f][i] == id) then
				issuedSlots[f] = issuedSlots[f] or {}; issuedSlots[f][i] = true
			end
		end
	end
	return { Issued = issuedSlots, Crates = cratesFor(player), Loaded = d ~= nil, Supplies = d and d.Supplies or 0, Bonds = d and d.Bonds or 0, Owned = d and table.clone(d.Owned) or {}, Slots = slots,
		Unlocked = d and d.Unlocked or 1, SlotCosts = C.SlotCosts, Saving = player:GetAttribute("Saving") == true, Price = C.CratePrice,
		Pity = d and d.Pity and table.clone(d.Pity) or {}, Films = (function() local f = {}; if d then for k, v in d.Flags do if v and k:sub(1, 5) == "Film_" then f[k:sub(6)] = true end end end; return f end)(), AdminBoxes = d and d.AdminBoxes or 0, FreeCrates = d and d.FreeCrates or 0,
		Rebirths = d and d.Rebirths or 0, MaxSlots = P.MaxSlots(player), CanRebirth = d and d.Flags.CanRebirth == true,
		Mastery = d and d.Mastery or {}, KeepRarity = KEEP_RARITY, RebirthBonus = REBIRTH_BONUS,
		RebirthCost = Ranks.SupplyCost(d and d.Rebirths or 0), RebirthSupplies = REBIRTH_SUPPLIES, RebirthSlots = REBIRTH_SLOTS,
		Front = def and def.Player or "USSR", Area = def and def.Id, Levels = P.Levels(player), Seen = d and table.clone(d.Seen) or {}, Settings = d and d.Settings or nil }
end

-- admin panel: hand a tank over (into the first empty slot of its nation, if there is one) / add Supplies
function P.AdminGive(player, id)
	local d = P.Data[player]; local t = C.Tanks[id]
	if not d or not t or not C.Rarity(t.Rarity) then return false, "not a player tank" end
	d.Owned[id] = (d.Owned[id] or 0) + 1
	local f = t.Faction
	d.Slots[f] = d.Slots[f] or {}
	local placed
	local cur = P.SlotIds(player, f)
	for k = 1, d.Unlocked do if not cur[k] then d.Slots[f][k] = id; placed = k break end end
	P.Discover(player, id)
	publish(player); changed:Fire(player, f); task.spawn(save, player)
	return true, (placed and ("in slot #" .. placed) or "in your inventory") .. " (now " .. d.Owned[id] .. "x)"
end
-- admin panel: profile edits. Returns ok, message
function P.Admin(player, action, arg)
	local d = P.Data[player]; if not d then return false, "profile not loaded" end
	local msg
	if action == "SetSupplies" then
		local n = tonumber(arg); if not n then return false, "type an amount" end
		d.Supplies = math.clamp(math.floor(n), 0, 1e8); msg = "Supplies set to " .. d.Supplies
	elseif action == "Slots" then
		local n = tonumber(arg); if not n then return false, "1 to 6" end
		d.Unlocked = math.clamp(math.floor(n), 1, UNITS); msg = "Platoon size " .. d.Unlocked
	elseif action == "MaxUpgrades" then
		for _, u in Upg.List do if not u.Platoon then d.Upgrades[u.Id] = u.Max end end
		msg = "Every upgrade maxed"
	elseif action == "ResetUpgrades" then
		d.Upgrades = {}; msg = "Upgrades reset"
	elseif action == "GiveAll" then
		local n = 0
		for id, t in C.Tanks do
			if C.Rarity(t.Rarity) and (not arg or arg == "" or t.Faction == arg) then d.Owned[id] = math.max(d.Owned[id] or 0, 1); P.Discover(player, id); n += 1 end
		end
		msg = n .. " tanks owned"
	elseif action == "Remove" then
		if typeof(arg) ~= "string" or not d.Owned[arg] then return false, "not owned" end
		d.Owned[arg] -= 1
		if d.Owned[arg] <= 0 then d.Owned[arg] = nil end
		msg = (C.Tanks[arg] and C.Tanks[arg].Name or arg) .. " removed"
	elseif action == "AdminBox" then
		local n = math.clamp(math.floor(tonumber(arg) or 1), 1, 100)
		d.AdminBoxes = (d.AdminBoxes or 0) + n
		msg = n .. " Admin Box" .. (n > 1 and "es" or "") .. " added (" .. d.AdminBoxes .. " waiting in Crates)"
	elseif action == "ClearTanks" then
		d.Owned = {}; d.Slots = {}; msg = "All tanks removed"
	elseif action == "ResetProfile" then
		local keepSettings = d.Settings
		d = blank(); d.Settings = keepSettings; P.Data[player] = d
		for k in player:GetAttributes() do if k:sub(1, 4) == "Tut_" then player:SetAttribute(k, nil) end end
		msg = "Profile reset"
	elseif action == "Owned" then
		return true, table.clone(d.Owned)
	else
		return false, "unknown action"
	end
	publish(player); changed:Fire(player, nil); upChanged:Fire(player); task.spawn(save, player)
	return true, msg
end
function P.AdminSupplies(player, n)
	local d = P.Data[player]; if not d then return false end
	d.Supplies = math.max(0, d.Supplies + n)
	publish(player); task.spawn(save, player)
	return true
end

local busy = {}
local handle
function handle(player, action, a, b, c)
	local d = P.Data[player]
	if action == "Get" then return snapshot(player) end
	if action == "Missions" or action == "ClaimLogin" or action == "ClaimMission" then
		local ok, M = pcall(require, game.ServerStorage:FindFirstChild("Missions"))
		if not ok or not M then return { Error = "Missions unavailable" } end
		if action == "Missions" then return M.State(player) end
		if action == "ClaimLogin" then return M.ClaimLogin(player) end
		return M.ClaimMission(player, a, b)
	end
	if not d then return { Error = "Profile still loading" } end
	if action == "OpenCrate" then
		local crateId = a
		if typeof(crateId) ~= "string" or not C.AreaCrates[crateId] or not table.find(cratesFor(player), crateId) then return { Error = "That crate isn't available yet" } end
		if busy[player] then return { Error = "Busy" } end
		local isAdminBox = C.AreaCrates[crateId].Admin == true
		if isAdminBox then
			-- an admin box: costs nothing, uses up one box, and only rolls Legendary or better
			if (d.AdminBoxes or 0) <= 0 then return { Error = "No Admin Boxes left" } end
			busy[player] = true
			d.AdminBoxes -= 1
			local id, rar = roll(crateId, rankOf(C.AreaCrates[crateId].MinRarity or "Legendary"))
			local isNew = (d.Owned[id] or 0) == 0
			d.Owned[id] = (d.Owned[id] or 0) + 1
			if not isNew then P.TankXP(player, id, Mastery.DUPE_XP) end
			P.Discover(player, id)
			publish(player)
			busy[player] = nil
			task.spawn(save, player)
			return { Tank = id, Rarity = rar.Id, New = isNew, Refund = 0, Count = d.Owned[id], Pity = false, State = snapshot(player) }
		end
		if b == "Elite" then
			-- an Elite crate: War Bonds, Epic or rarer only (the odds shown in the menu: C.EliteOdds)
			if player:GetAttribute("PaidRandomRestricted") ~= false then return { Error = "Elite crates aren't available in your region" } end
			local odds = C.EliteOdds(crateId)
			if #odds == 0 then return { Error = "This crate has no Elite version" } end
			local cost = BONDS.ElitePrice or 100
			if (d.Bonds or 0) < cost then return { Error = "Not enough " .. BONDS.Name } end
			busy[player] = true
			d.Bonds -= cost
			local x, id, rid = math.random() * 100, odds[#odds].Id, odds[#odds].Rarity
			for _, o in odds do x -= o.Pct; if x <= 0 then id, rid = o.Id, o.Rarity break end end
			mission(player, "Crate", 1)
			d.Crates = (d.Crates or 0) + 1
			local isNew = (d.Owned[id] or 0) == 0
			d.Owned[id] = (d.Owned[id] or 0) + 1
			if not isNew then P.TankXP(player, id, Mastery.DUPE_XP) end
			P.Discover(player, id)
			publish(player)
			busy[player] = nil
			task.spawn(save, player)
			return { Tank = id, Rarity = rid, New = isNew, Refund = 0, Count = d.Owned[id], Pity = false, Elite = true, State = snapshot(player) }
		end
		local price = C.PartyPrice(C.PriceOf(crateId), player:GetAttribute("PartySize"))
		-- a free crate (daily reward / weekly mission) is used first
		local free = (d.FreeCrates or 0) > 0
		if not free and d.Supplies < price then return { Error = "Not enough Supplies" } end
		busy[player] = true
		if free then
			local okM, M = pcall(require, game.ServerStorage:FindFirstChild("Missions"))
			if not (okM and M and M.TakeFreeCrate(player)) then free = false end
		end
		if not free then
			if d.Supplies < price then busy[player] = nil; return { Error = "Not enough Supplies" } end
			d.Supplies -= price
		end
		mission(player, "Crate", 1)
		d.Crates = (d.Crates or 0) + 1
		-- pity counter per crate: crates opened since its last Rare-or-better
		d.Pity = d.Pity or {}
		local dry = d.Pity[crateId] or 0
		local pityRank = rankOf(C.PityRarity)
		local forced = dry + 1 >= C.PityRolls
		local id, rar = roll(crateId, forced and pityRank or nil, player:GetAttribute("HasLuckBoost") == true or player:GetAttribute("SubLuck") == true)
		if rankOf(rar.Id) >= pityRank then d.Pity[crateId] = 0 else d.Pity[crateId] = dry + 1 end
		local isNew = (d.Owned[id] or 0) == 0
		d.Owned[id] = (d.Owned[id] or 0) + 1   -- every roll is one more tank of that type
		if not isNew then P.TankXP(player, id, Mastery.DUPE_XP) end
		local refund = 0
		if not d.Flags.Tut_Crate then P.Flag(player, "Tut_Crate", true) elseif d.Flags.Tut_Unlock and not d.Flags.Tut_Crate2 then P.Flag(player, "Tut_Crate2", true) end
		-- the tutorial: the crate's tank goes straight into the new slot #2 (out in the field too - the tutorial
		-- never sends the player back to camp to do it)
		P.TutorialSlot2(player)
		publish(player)
		busy[player] = nil
		task.spawn(save, player)
		return { Tank = id, Rarity = rar.Id, New = isNew, Refund = refund, Count = d.Owned[id], Pity = forced, State = snapshot(player) }
	elseif action == "SetSlot" then
		local faction, index, id = a, b, c
		if typeof(faction) ~= "string" or not C.Defaults[faction] or typeof(index) ~= "number" then return { Error = "Bad slot" } end
		index = math.floor(index)
		-- (NaN passes both comparisons below and would then crash on d.Slots[faction][NaN])
		if index ~= index or index < 1 or index > UNITS then return { Error = "Bad slot" } end
		if index > d.Unlocked then return { Error = "Unlock this slot first" } end
		if not P.AtBase(player) then return { Error = "Return to the base camp to change your platoon" } end
		if id ~= nil and (typeof(id) ~= "string" or not C.Tanks[id] or C.Tanks[id].Faction ~= faction or not P.Owns(player, id)) then
			return { Error = "You don't own that tank" }
		end
		local def = activeDef(player)
		if id ~= nil and def and def.Player == faction and not C.InServiceAt(def, id) and player:GetAttribute("Admin") ~= true then
			return { Error = string.format("%s isn't in service yet: it entered service in %s, this front is %s. Use it on a later front.", C.Tanks[id].Name, tostring(C.Tanks[id].Year), tostring(def.Year)) }
		end
		d.Slots[faction] = d.Slots[faction] or {}
		if id and d.Slots[faction][index] ~= id then
			-- all copies already out in other slots: move the last one over to this slot
			local cur = P.SlotIds(player, faction)
			local inUse = 0
			for k = 1, UNITS do if k ~= index and cur[k] == id then inUse += 1 end end
			if inUse >= count(d, id) then
				-- (a slot only standing in with this tank for a later one keeps its own pick)
				for k = UNITS, 1, -1 do if k ~= index and cur[k] == id and d.Slots[faction][k] == id then d.Slots[faction][k] = nil break end end
			end
		end
		d.Slots[faction][index] = id
		if id then
			if index == 1 and not d.Flags.Tut_Slot1 then P.Flag(player, "Tut_Slot1", true) end
			if index == 2 and not d.Flags.Tut_Slot2 then P.Flag(player, "Tut_Slot2", true) end
		end
		changed:Fire(player, faction)
		task.spawn(save, player)
		return { State = snapshot(player) }
	elseif action == "UnlockSlot" then
		local nextSlot = d.Unlocked + 1
		if nextSlot > UNITS then return { Error = "All slots unlocked" } end
		if nextSlot > P.MaxSlots(player) then return { Error = nextSlot == 5 and "Rebirth 1 unlocks slot 5" or "Rebirth 3 unlocks slot 6" } end
		local cost = C.SlotCosts[nextSlot]
		if d.Supplies < cost then return { Error = "Not enough Supplies (" .. cost .. ")" } end
		d.Supplies -= cost
		d.Unlocked = nextSlot
		if nextSlot == 2 then P.Flag(player, "Tut_Unlock", true); P.TutorialSlot2(player) end
		publish(player)
		changed:Fire(player, nil)     -- a bigger platoon: the new tank rolls out of camp
		task.spawn(save, player)
		return { State = snapshot(player), Unlocked = nextSlot }
	elseif action == "FilmSeen" then
		-- a tank's crate cutscene has been watched to the end once: from now on it can be skipped
		-- (only for a real tank the player owns; marking one early only ever lets them skip sooner)
		if typeof(a) == "string" and #a <= 24 and a:match("^%w+$") and C.Tanks[a] and (d.Owned[a] or 0) > 0 then P.Flag(player, "Film_" .. a, true) end
		return { Ok = true }
	elseif action == "SeenTip" then
		-- a one-time gameplay tip has been shown: remember it so it never pops up again
		if typeof(a) == "string" and #a <= 16 and a:match("^%w+$") then P.Flag(player, "Tip_" .. a, true) end
		return { Ok = true }
	elseif action == "SetSettings" then
		-- client display settings (FPS counter, shadows, detail, volume, hints): small flat table only
		if typeof(a) ~= "table" then return { Error = "Bad settings" } end
		local clean, n = {}, 0
		for k, v in a do
			n += 1
			if n > 24 then break end
			if typeof(k) == "string" and #k <= 16 and (typeof(v) == "boolean" or typeof(v) == "number" or (typeof(v) == "string" and #v <= 12)) then clean[k] = v end
		end
		d.Settings = clean
		return { Ok = true }
	elseif action == "BuyMastery" then
		local id, uid = a, b
		local t = typeof(id) == "string" and C.Tanks[id]
		if not t or not P.Owns(player, id) then return { Error = "You don't own that tank" } end
		if typeof(uid) ~= "string" or not Mastery.ById[uid] then return { Error = "Unknown upgrade" } end
		d.Mastery[id] = d.Mastery[id] or { XP = 0, U = {} }
		local e = d.Mastery[id]
		local tier = (e.U[uid] or 0) + 1
		local ok, why = Mastery.CanBuy(e, uid, tier)
		if not ok then return { Error = why } end
		local cost = Mastery.Cost(uid, tier, t.Rarity)
		if d.Supplies < cost then return { Error = "Not enough Supplies (" .. cost .. ")" } end
		d.Supplies -= cost
		e.U[uid] = tier
		publish(player)
		upChanged:Fire(player)
		task.spawn(save, player)
		return { State = snapshot(player), Tier = tier }
	elseif action == "Rebirth" then
		-- two ways: win the war (free), or buy it with Supplies any time
		local bought = false
		if not d.Flags.CanRebirth then
			if a ~= "Supplies" then return { Error = "Win the war (clear " .. campaignEnd(d) .. ") or buy it with Supplies" } end
			local cost = Ranks.SupplyCost(d.Rebirths or 0)
			if (d.Supplies or 0) < cost then return { Error = "Not enough Supplies (" .. cost .. ")" } end
			bought = true
		end
		if busy[player] then return { Error = "Busy" } end
		busy[player] = true
		local keepRank = rankOf(KEEP_RARITY)
		local kept = {}
		for id, n in d.Owned do
			local t = C.Tanks[id]
			if t and C.Rarity(t.Rarity) and rankOf(t.Rarity) >= keepRank then kept[id] = n end
		end
		local mastery = {}
		for id, e in d.Mastery do if kept[id] then mastery[id] = e end end
		d.Owned = kept
		d.Mastery = mastery
		for _, sl in d.Slots do for i, id in sl do if not kept[id] then sl[i] = nil end end end
		d.Upgrades = {}
		d.Supplies = REBIRTH_SUPPLIES
		-- (the Rising Sun's reward: more Supplies to start every rebirth with)
		for key, s in Defs.Sub do
			if d.Flags["SubDone_" .. key] and s.Reward and s.Reward.StartSupplies then d.Supplies += s.Reward.StartSupplies end
		end
		d.Unlocked = math.clamp(d.Unlocked or 2, 2, REBIRTH_SLOTS)
		d.Pity = {}
		d.Rebirths = (d.Rebirths or 0) + 1
		d.Bonds = (d.Bonds or 0) + (BONDS.Rebirth or 0)
		-- (the rank's own reward: Corporal's 50 War Bonds)
		local extraStart = Ranks.START_SUPPLIES[d.Rebirths] or 0
		if extraStart > 0 then d.Supplies += extraStart end
		local extraBonds = Ranks.BONUS_BONDS[d.Rebirths] or 0
		if extraBonds > 0 then
			d.Bonds += extraBonds
			task.delay(1, function() pcall(function() Feed:FireClient(player, 0, "PROMOTION BONUS: +" .. extraBonds .. " WAR BONDS") end) end)
		end
		-- the campaign starts over at Leningrad (the tutorial is done for good); fronts are new again
		for k in table.clone(d.Flags) do
			if k:sub(1, 6) == "Visit_" or k:sub(1, 5) == "Free_" or k:sub(1, 5) == "Prog_" or k == "CanRebirth" then d.Flags[k] = nil end
		end
		-- (past rebirth 5 - and again past 10 - each rebirth starts one front further on; the fronts before it are
		--  open to go back to)
		local startId, startIdx = AreaDefs.StartArea(d.Rebirths)
		d.Flags.LastArea = startId
		for _, id in AreaDefs.Campaign(d.Rebirths) do
			d.Flags["Visit_" .. id] = true
			if id == startId then break end
		end
		publish(player)
		changed:Fire(player, nil); upChanged:Fire(player)
		task.spawn(save, player)
		busy[player] = nil
		local go = game.ServerStorage:FindFirstChild("PlayerGoTo")
		if go then task.delay(1.5, function() go:Fire(player, startId) end) end
		if startId ~= "Leningrad" then
			local sd = AreaDefs.Get(startId)
			task.delay(2, function() pcall(function() Feed:FireClient(player, 0, "YOUR CAMPAIGN STARTS AT " .. ((sd and sd.Name) or startId):upper()) end) end)
		end
		local n = d.Rebirths
		Feed:FireClient(player, 0, "PROMOTED to " .. Ranks.Of(n).Name:upper() .. (bought and " (rebirth bought with Supplies)" or ""))
		Feed:FireClient(player, 0, string.format("REBIRTH %d! +%d%% Supplies for good%s", n, math.floor(REBIRTH_BONUS * n * 100 + 0.5),
			n == 1 and " · platoon slot 5 can now be bought" or (n == 3 and " · platoon slot 6 can now be bought" or (n == 5 and " · the KOREAN WAR opens after Okinawa" or ""))))
		return { State = snapshot(player), Rebirths = n }
	elseif action == "BuyUpgrade" then
		local id = a
		local def = typeof(id) == "string" and Upg.ById[id]
		if not def then return { Error = "Unknown upgrade" } end
		if def.Platoon then return handle(player, "UnlockSlot") end
		local lv = d.Upgrades[id] or 0
		local cost = Upg.Cost(id, lv)
		if not cost then return { Error = "Fully upgraded" } end
		if d.Supplies < cost then return { Error = "Not enough Supplies (" .. cost .. ")" } end
		d.Supplies -= cost
		d.Upgrades[id] = lv + 1
		publish(player)
		upChanged:Fire(player)
		task.spawn(save, player)
		return { State = snapshot(player), Level = lv + 1 }
	end
	return { Error = "Unknown action" }
end
Garage.OnServerInvoke = handle

-- Studio testing: game.ServerStorage.ProfileDebug:Fire("Give", amount) grants Supplies to everyone
if game:GetService("RunService"):IsStudio() then
	local dbg = game.ServerStorage:FindFirstChild("ProfileDebug") or Instance.new("BindableEvent")
	dbg.Name = "ProfileDebug"; dbg.Parent = game.ServerStorage
	dbg.Event:Connect(function(cmd, n, ...)
		if cmd == "Give" then P.AwardAll(n or 1000, "Debug") end
		-- ProfileDebug:Fire("Mission", { Stat = "Kill", N = 5 }) / ("FreeCrate", n): test the missions
		if cmd == "Mission" and type(n) == "table" then for _, p in Players:GetPlayers() do mission(p, n.Stat, n.N or 1) end end
		if cmd == "FreeCrate" then for _, p in Players:GetPlayers() do local d = P.Data[p]; if d then d.FreeCrates = (d.FreeCrates or 0) + (n or 1); p:SetAttribute("FreeCrates", d.FreeCrates) end end end
		-- ProfileDebug:Fire("Grant", "T28", 1) -> own that tank and put it in slot 1 (unlocking slots as needed)
		if cmd == "Grant" then
			local id, slot = n, select(1, ...)
			for _, p in Players:GetPlayers() do
				local d = P.Data[p]
				if d and C.Tanks[id] then
					d.Owned[id] = (d.Owned[id] or 0) + 1
					local f = C.Tanks[id].Faction
					d.Slots[f] = d.Slots[f] or {}
					slot = slot or 1
					d.Unlocked = math.max(d.Unlocked, slot)
					d.Slots[f][slot] = id
					publish(p); changed:Fire(p, f)
				end
			end
		end
		-- ProfileDebug:Fire("Set", { Supplies = .., Owned = {..}, Slots = {..}, Unlocked = .., Flags = {..}, Upgrades = {..} })
		if cmd == "Set" and type(n) == "table" then
			for _, p in Players:GetPlayers() do
				local d = P.Data[p]
				if d then
					for k, v in n do
						if type(v) == "table" and type(d[k]) == "table" and k ~= "Owned" and k ~= "Slots" then for k2, v2 in v do d[k][k2] = v2 end else d[k] = v end
					end
					publish(p); changed:Fire(p, nil)
				end
			end
		end
		-- ProfileDebug:Fire("Dump") -> ServerStorage attribute ProfileDump (JSON)
		if cmd == "Dump" then
			local p = Players:GetPlayers()[1]
			local d = p and P.Data[p]
			game.ServerStorage:SetAttribute("ProfileDump", d and HttpService:JSONEncode({ Supplies = d.Supplies, Owned = d.Owned, Slots = d.Slots, Unlocked = d.Unlocked, Upgrades = d.Upgrades, Visits = (function() local o = {} for k in d.Flags do if k:sub(1, 6) == "Visit_" or k:sub(1, 5) == "Free_" then table.insert(o, k) end end return o end)() }) or "none")
		end
		if cmd == "Reset" then for _, p in Players:GetPlayers() do P.Data[p] = blank(); publish(p); for k in p:GetAttributes() do if k:sub(1, 4) == "Tut_" then p:SetAttribute(k, nil) end end; changed:Fire(p, nil) end end
	end)
end
Players.PlayerAdded:Connect(load)
for _, p in Players:GetPlayers() do task.spawn(load, p) end
Players.PlayerRemoving:Connect(function(p)
	save(p)
	P.Data[p] = nil; busy[p] = nil
end)
game:BindToClose(function()
	for _, p in Players:GetPlayers() do task.spawn(save, p) end
	task.wait(2)
end)
task.spawn(function()
	while true do
		task.wait(90)
		for _, p in Players:GetPlayers() do task.spawn(save, p) end
	end
end)
-- ---------- how far a commander has got ----------
-- (a party: a commander who is further on than his friend fights in HIS battle until the friend catches up)
-- a front's campaign ("Main" = the war; or a sub-campaign id) and its place in it
function P.FrontPos(id)
	local a = id and Defs.Get(id)
	if not a or a.Test then return nil end
	if a.SubCampaign then
		local s = Defs.Sub[a.SubCampaign]
		return a.SubCampaign, s and table.find(s.Order, id)
	end
	local i = table.find(Defs.Order, id); if i then return "Main", i end
	local n = #Defs.Order
	local k = table.find(Defs.Korea.Order, id); if k then return "Main", n + k end
	local v = table.find(Defs.Vietnam.Order, id); if v then return "Main", n + #Defs.Korea.Order + v end
	return nil
end
-- the furthest front of that campaign he has been on (0 = none)
function P.Furthest(player, track)
	local d = P.Data[player]; if not d then return 0 end
	local best = 0
	local function see(id) local t, i = P.FrontPos(id); if t == track and i and i > best then best = i end end
	for k, v in d.Flags do if v == true and typeof(k) == "string" and k:sub(1, 6) == "Visit_" then see(k:sub(7)) end end
	see(d.Flags.LastArea)
	return best
end
-- he has already been further along than this front
function P.PastFront(player, id)
	local t, i = P.FrontPos(id); if not t or not i then return false end
	return P.Furthest(player, t) > i
end
-- he hasn't got as far as this front yet
function P.NotReached(player, id)
	local t, i = P.FrontPos(id); if not t or not i then return false end
	return P.Furthest(player, t) < i
end
return P

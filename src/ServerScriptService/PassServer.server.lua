--[[
	PassServer — checks game-pass ownership and publishes it as player attributes the client can read.
	  HasLuckBoost  owns PassConfig.LuckBoostPassId: Rare+ crate odds doubled (checked on join, set the moment it's bought)
  CanSkipCrate  owns AutoSkipPassId (the only pass that lets you skip a crate opening by hand)
  CanAutoSkip   owns PassConfig.AutoSkipPassId: crate openings go straight to the result
  The game's creator (and the owning group's top rank, and everyone in Studio) is NOT treated as owning the
  passes: Roblox says a creator owns every pass of their own game, so they'd start with all of them.
  Admins hand passes out instead (admin panel > PLAYER > GAME PASSES): saved on the profile as
  Flags.AdminPass_<Key>, so they last between sessions. ServerStorage.PassAdmin (BindableFunction):
    Invoke(player, "List")          -> { { Key, Name, On, Bought, Given } ... }
    Invoke(player, "Set", key, on)  -> true | false, message
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local PC = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("PassConfig"))

-- the creator / group owner / Studio: Roblox's own ownership is ignored (admin-given passes still count)
local function isCreator(player)
	if RunService:IsStudio() then return true end
	if game.CreatorType == Enum.CreatorType.User then return player.UserId == game.CreatorId end
	local ok, rank = pcall(function() return player:GetRankInGroup(game.CreatorId) end)
	return ok and rank >= 255
end
local function owns(player, id)
	if (id or 0) <= 0 then return false end
	if isCreator(player) then return false end
	local ok, has
	for _ = 1, 3 do
		ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
		if ok then break end
		task.wait(2)
	end
	return ok and has == true
end
-- ---------- starter packs: 1,500 Supplies + a free tank, handed over ONCE per account ----------
-- (a profile flag remembers it, so rejoining never pays out twice; a pass bought while the profile is
-- still loading is paid as soon as it loads)
local Profiles = require(game:GetService("ServerStorage"):WaitForChild("Profiles"))
-- tells the buyer's client what a pack just handed over, for the reward card
local Reward = Instance.new("RemoteEvent"); Reward.Name = "PackReward"; Reward.Parent = game.ReplicatedStorage:WaitForChild("Squads")
local function loaded(player)
	local t0 = os.clock()
	while player.Parent and not Profiles.Data[player] and os.clock() - t0 < 120 do task.wait(1) end
	return player.Parent ~= nil and Profiles.Data[player] ~= nil
end
local function grantStarter(player, s)
	if not loaded(player) then return end
	local flag = "Starter_" .. s.Key
	if Profiles.Flag(player, flag) then return end
	Profiles.Flag(player, flag, true)
	Profiles.Award(player, PC.StarterSupplies or 1500, s.Name)
	Profiles.AdminGive(player, s.Tank)     -- (adds the tank, fills an empty slot, saves the profile)
	Reward:FireClient(player, { Title = s.Name, Supplies = PC.StarterSupplies or 1500, Tanks = { s.Tank } })
end
local function starterOwned(player, s)
	player:SetAttribute(s.Attr, true)
	task.spawn(grantStarter, player, s)
end
-- the bundle: its own Supplies (PC.BundleSupplies) once, plus every starter tank not already handed over
local function grantBundle(player)
	if not loaded(player) then return end
	if Profiles.Flag(player, "Starter_Bundle") then return end
	Profiles.Flag(player, "Starter_Bundle", true)
	Profiles.Award(player, PC.BundleSupplies or 6500, "Starter Pack Bundle")
	local got = {}
	for _, s in PC.Starters or {} do
		local flag = "Starter_" .. s.Key
		if not Profiles.Flag(player, flag) then Profiles.Flag(player, flag, true); Profiles.AdminGive(player, s.Tank); table.insert(got, s.Tank) end
	end
	Reward:FireClient(player, { Title = "Starter Bundle", Supplies = PC.BundleSupplies or 6500, Tanks = got })
end
local function bundleOwned(player)
	player:SetAttribute("OwnsStarterBundle", true)
	for _, s in PC.Starters or {} do player:SetAttribute(s.Attr, true) end
	task.spawn(grantBundle, player)
end

-- every pass, by key
local PASSES = {
	{ Key = "LuckBoost", Name = PC.LuckBoostName or "Luck Boost", Id = PC.LuckBoostPassId },
	{ Key = "AutoSkip", Name = PC.AutoSkipName or "Auto Skip Crates", Id = PC.AutoSkipPassId },
	{ Key = "Bundle", Name = "Starter Bundle", Id = PC.StarterBundlePassId },
}
for _, s in PC.Starters or {} do table.insert(PASSES, { Key = "Starter_" .. s.Key, Name = s.Name, Id = s.PassId, Starter = s }) end
local BYKEY = {}
for _, e in PASSES do BYKEY[e.Key] = e end

local bought = {}     -- [player] = { [key] = true }: really owned on Roblox (never for the creator)
local function given(player, key)
	if Profiles.Data[player] == nil then return false end
	-- (an admin grant of the old Skip pass carries over to the Luck Boost it became)
	if key == "LuckBoost" and Profiles.Flag(player, "AdminPass_LuckBoost") == nil and Profiles.Flag(player, "AdminPass_CrateSkip") == true then return true end
	return Profiles.Flag(player, "AdminPass_" .. key) == true
end
local function has(player, key) return (bought[player] and bought[player][key]) or given(player, key) end

-- sets every pass attribute from what's bought + what admins gave (and pays out a starter pack the first time)
local function apply(player)
	local auto = has(player, "AutoSkip")
	player:SetAttribute("CanAutoSkip", auto == true)
	player:SetAttribute("CanSkipCrate", auto == true)
	player:SetAttribute("HasLuckBoost", has(player, "LuckBoost") == true)
	local bundle = has(player, "Bundle")
	player:SetAttribute("OwnsStarterBundle", bundle == true)
	if bundle then task.spawn(grantBundle, player) end
	for _, s in PC.Starters or {} do
		local on = bundle or has(player, "Starter_" .. s.Key)
		player:SetAttribute(s.Attr, on == true)
		if has(player, "Starter_" .. s.Key) then task.spawn(grantStarter, player, s) end
	end
end

local function check(player)
	bought[player] = {}
	for _, e in PASSES do if owns(player, e.Id) then bought[player][e.Key] = true end end
	apply(player)
	-- admin-given passes live on the profile: apply again once it has loaded
	if loaded(player) then apply(player) end
end
Players.PlayerAdded:Connect(check)
for _, p in Players:GetPlayers() do task.spawn(check, p) end
Players.PlayerRemoving:Connect(function(p) bought[p] = nil end)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, didBuy)
	if not didBuy or (passId or 0) <= 0 then return end
	bought[player] = bought[player] or {}
	for _, e in PASSES do if e.Id == passId then bought[player][e.Key] = true end end
	apply(player)
end)

-- the admin panel's hook (AdminServer checks the caller is an admin)
local hook = game.ServerStorage:FindFirstChild("PassAdmin") or Instance.new("BindableFunction")
hook.Name = "PassAdmin"; hook.Parent = game.ServerStorage
hook.OnInvoke = function(player, cmd, key, on)
	if cmd == "List" then
		local out = {}
		for _, e in PASSES do
			local b = bought[player] and bought[player][e.Key] == true
			local g = given(player, e.Key)
			table.insert(out, { Key = e.Key, Name = e.Name, On = b or g, Bought = b, Given = g })
		end
		return out
	elseif cmd == "Set" then
		local e = BYKEY[key]
		if not e then return false, "No such pass" end
		if not Profiles.Data[player] then return false, "Their profile is still loading" end
		Profiles.Flag(player, "AdminPass_" .. key, on and true or false)
		apply(player)
		if not on and bought[player] and bought[player][key] then return true, e.Name .. " is bought on Roblox - it stays on" end
		return true, e.Name .. (on and " given" or " taken away")
	end
	return false, "Unknown"
end

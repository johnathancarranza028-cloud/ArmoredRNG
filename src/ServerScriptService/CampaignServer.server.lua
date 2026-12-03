-- CampaignServer: the CAMPAIGNS tab - which campaigns a commander can fight (the war, and the sub-campaigns from
-- their rebirth on), how far he has got in each, and taking him there. ReplicatedStorage.Squads.Campaigns
-- (RemoteFunction): ("Info") -> { Main = {...}, Japan = {...}, UK = {...} }; ("Go", key) -> ok, message
local Players = game:GetService("Players")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local Defs = require(SQ:WaitForChild("AreaDefs"))
local Profiles = require(game.ServerStorage:WaitForChild("Profiles"))
local goTo = game.ServerStorage:WaitForChild("PlayerGoTo")
local RF = SQ:FindFirstChild("Campaigns") or Instance.new("RemoteFunction")
RF.Name = "Campaigns"; RF.Parent = SQ

local lastGo = {}
local function builtList(order)
	local out = {}
	for _, id in order do if Defs.Built(id) then table.insert(out, id) end end
	return out
end
-- where a campaign picks up: the front after the furthest one he has fought on (or that front again if it's
-- the last), the first one if he has never been
local function resumeAt(player, key)
	if key == "Main" then
		local i = Profiles.Furthest(player, "Main")
		local list = Defs.Campaign(player:GetAttribute("Rebirths") or 0)
		local all = table.clone(Defs.Order)
		for _, id in Defs.Korea.Order do table.insert(all, id) end
		for _, id in Defs.Vietnam.Order do table.insert(all, id) end
		return all[math.max(i, 1)] or list[1]
	end
	local s = Defs.Sub[key]; if not s then return nil end
	local order = builtList(s.Order)
	local i = Profiles.Furthest(player, key)
	-- (Furthest counts in the full order; find the built front at or after it)
	local furthestId = i > 0 and s.Order[i] or nil
	if not furthestId then return order[1] end
	return furthestId
end
RF.OnServerInvoke = function(player, action, key)
	local reb = player:GetAttribute("Rebirths") or 0
	if action == "Info" then
		local out = { Main = { Name = "THE SECOND WORLD WAR", Open = true, Furthest = Profiles.Furthest(player, "Main"), Total = #Defs.Campaign(reb) + 1,
			Here = player:GetAttribute("Area") } }
		for k, s in Defs.Sub do
			local built = builtList(s.Order)
			out[k] = { Name = s.Name, Blurb = s.Blurb, RewardText = s.RewardText, Rebirths = s.Rebirths or 0, Open = reb >= (s.Rebirths or 0) or player:GetAttribute("Admin") == true,
				Furthest = Profiles.Furthest(player, k), Total = #s.Order, Built = #built, Done = (Profiles.Data[player] and Profiles.Data[player].Flags and Profiles.Data[player].Flags["SubDone_" .. k]) == true,
				Player = s.Player, Resume = resumeAt(player, k) }
		end
		return out
	elseif action == "Go" and typeof(key) == "string" then
		if os.clock() - (lastGo[player] or 0) < 5 then return false, "Wait a moment" end
		if key ~= "Main" then
			local s = Defs.Sub[key]
			if not s then return false, "No such campaign" end
			if reb < (s.Rebirths or 0) and player:GetAttribute("Admin") ~= true then return false, "Opens at rebirth " .. (s.Rebirths or 0) end
		end
		if player:GetAttribute("Driving") then return false, "Get out of the tank first" end
		local id = resumeAt(player, key)
		if not id or not Defs.Built(id) then return false, "Nothing to fight there yet" end
		local cur = Profiles.Data[player] and Profiles.Data[player].Flags and Profiles.Data[player].Flags.LastArea
		if id == cur then return false, "You're already there" end
		lastGo[player] = os.clock()
		goTo:Fire(player, id)
		return true, "Moving to " .. ((Defs.Get(id) or {}).Name or id)
	end
	return nil
end
Players.PlayerRemoving:Connect(function(p) lastGo[p] = nil end)

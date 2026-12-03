--[[
	DeviceLog — records what each player is playing on: PC, Mobile, PlayStation or Xbox.
	  • the client (InputMode) reports it through Squads.ClientDevice; we only accept the four known names
	  • player attribute Device (the admin panel / other scripts can read it)
	  • the profile keeps LastDevice and a count per device
	  • Roblox Analytics custom event "Device_<name>" (Creator Hub > Analytics > Custom events)
	  • workspace attributes Players_PC / Players_Mobile / Players_PlayStation / Players_Xbox: who's on now
]]
local Players = game:GetService("Players")
local Analytics = game:GetService("AnalyticsService")
local Remote = game.ReplicatedStorage.Squads:WaitForChild("ClientDevice")
local Profiles = require(game.ServerStorage.Profiles)

local VALID = { PC = true, Mobile = true, PlayStation = true, Xbox = true }

local function tally()
	local n = { PC = 0, Mobile = 0, PlayStation = 0, Xbox = 0 }
	for _, p in Players:GetPlayers() do
		local d = p:GetAttribute("Device")
		if n[d] then n[d] += 1 end
	end
	for k, v in n do workspace:SetAttribute("Players_" .. k, v) end
end

Remote.OnServerEvent:Connect(function(player, dev)
	if type(dev) ~= "string" or not VALID[dev] then return end
	if player:GetAttribute("Device") == dev and player:GetAttribute("DeviceLogged") then return end
	player:SetAttribute("Device", dev)
	print(string.format("[Device] %s (%d) is playing on %s", player.Name, player.UserId, dev))
	-- the profile may still be loading: wait a little for it
	task.spawn(function()
		for _ = 1, 20 do
			if player:GetAttribute("ProfileLoaded") or not player.Parent then break end
			task.wait(0.5)
		end
		if player.Parent then pcall(Profiles.Device, player, dev) end
		if not player:GetAttribute("DeviceLogged") then
			pcall(function() Analytics:LogCustomEvent(player, "Device_" .. dev) end)
		end
		player:SetAttribute("DeviceLogged", true)
	end)
	tally()
end)
Players.PlayerRemoving:Connect(function() task.defer(tally) end)

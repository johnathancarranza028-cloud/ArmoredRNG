--[[
	ServerUpdate - pushing a new version to players without waiting for old servers to empty (admin panel).
	  ServerStorage.ServerUpdateCmd:Invoke(mode, scope, message)
	    mode   "Rejoin"   every player is saved, moved to a hand-over server, and sent straight back into a fresh
	                       server running the newest version (a "soft shutdown": nobody has to rejoin by hand)
	           "Shutdown" every player is saved and kicked with the message (they rejoin themselves)
	    scope  "All" (every server, via MessagingService) or "This" (only this server)
	  Players get a countdown on screen first (Squads.ServerNotice). While a server is closing, anyone who joins
	  it is sent on the same way.
	The hand-over server is a reserved server of this place: it starts no battle and saves nothing - it only
	passes each player on after a few seconds.
]]
local Players = game:GetService("Players")
local TS = game:GetService("TeleportService")
local MS = game:GetService("MessagingService")
local RunService = game:GetService("RunService")
local Profiles = require(game.ServerStorage.Profiles)
local TOPIC = "WW2ServerUpdate"
local COUNTDOWN = 10

local notice = game.ReplicatedStorage.Squads:FindFirstChild("ServerNotice") or Instance.new("RemoteEvent")
notice.Name = "ServerNotice"; notice.Parent = game.ReplicatedStorage.Squads

-- ---------- the hand-over server: straight back out to a fresh public server ----------
local isBounce = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
if isBounce then
	local function sendOn(p)
		notice:FireClient(p, "Bounce", "Updating - taking you to the new server...", 4)
		task.wait(4)
		for attempt = 1, 4 do
			if not p.Parent then return end
			local ok = pcall(function() TS:TeleportAsync(game.PlaceId, { p }) end)
			if ok then return end
			task.wait(3)
		end
		if p.Parent then p:Kick("The game has been updated - please rejoin.") end
	end
	Players.PlayerAdded:Connect(function(p) task.spawn(sendOn, p) end)
	for _, p in Players:GetPlayers() do task.spawn(sendOn, p) end
	return
end

-- ---------- closing this server ----------
local closing = nil
local function moveOut(list, mode, message)
	-- everyone's progress saved first, and waited for
	for _, p in list do pcall(Profiles.SaveNow, p) end
	if mode == "Rejoin" and not RunService:IsStudio() then
		local ok, code = pcall(function() return TS:ReserveServer(game.PlaceId) end)
		if ok and code then
			local opts = Instance.new("TeleportOptions")
			opts.ReservedServerAccessCode = code
			opts:SetTeleportData({ SoftShutdown = true })
			local sent = pcall(function() TS:TeleportAsync(game.PlaceId, list, opts) end)
			if sent then return end
		end
	end
	for _, p in list do
		if p.Parent then p:Kick(message ~= "" and message or "The game is updating - please rejoin in a moment.") end
	end
end
local function close(mode, message)
	if closing then return end
	closing = { Mode = mode, Message = message or "" }
	workspace:SetAttribute("ServerClosing", mode)
	local text = mode == "Rejoin" and ("SERVER UPDATE - you'll be moved to the new version in " .. COUNTDOWN .. " s. Your progress is saved.")
		or ("SERVER SHUTTING DOWN FOR AN UPDATE in " .. COUNTDOWN .. " s. Your progress is saved - rejoin in a moment.")
	if closing.Message ~= "" then text = text .. "\n" .. closing.Message end
	notice:FireAllClients(mode, text, COUNTDOWN)
	task.wait(COUNTDOWN)
	moveOut(Players:GetPlayers(), mode, closing.Message)
end
-- (anyone who joins a closing server goes the same way)
Players.PlayerAdded:Connect(function(p)
	if not closing then return end
	task.wait(5)
	if p.Parent then moveOut({ p }, closing.Mode, closing.Message) end
end)
-- ...and the last saves on the way down
game:BindToClose(function()
	if not closing then return end
	for _, p in Players:GetPlayers() do pcall(Profiles.SaveNow, p) end
end)

-- ---------- every server listens ----------
if not RunService:IsStudio() then
	task.spawn(function()
		pcall(function()
			MS:SubscribeAsync(TOPIC, function(msg)
				local d = msg.Data
				if typeof(d) == "table" and (d.Mode == "Rejoin" or d.Mode == "Shutdown") then task.spawn(close, d.Mode, d.Message) end
			end)
		end)
	end)
end

local cmd = game.ServerStorage:FindFirstChild("ServerUpdateCmd") or Instance.new("BindableFunction")
cmd.Name = "ServerUpdateCmd"; cmd.Parent = game.ServerStorage
cmd.OnInvoke = function(mode, scope, message)
	if mode ~= "Rejoin" and mode ~= "Shutdown" then return false, "Unknown mode" end
	if typeof(message) ~= "string" then message = "" end
	message = message:sub(1, 120)
	if scope == "All" and not RunService:IsStudio() then
		local ok, err = pcall(function() MS:PublishAsync(TOPIC, { Mode = mode, Message = message }) end)
		if not ok then
			-- (messaging down: at least this server)
			task.spawn(close, mode, message)
			return true, "Couldn't reach the other servers (" .. tostring(err):sub(1, 60) .. ") - closing this one"
		end
		return true, (mode == "Rejoin" and "Every server will move its players to the new version in " or "Every server shuts down in ") .. COUNTDOWN .. " s"
	end
	task.spawn(close, mode, message)
	if RunService:IsStudio() then return true, "Studio: this test server closes in " .. COUNTDOWN .. " s (in Studio players are only kicked)" end
	return true, (mode == "Rejoin" and "This server moves its players to the new version in " or "This server shuts down in ") .. COUNTDOWN .. " s"
end

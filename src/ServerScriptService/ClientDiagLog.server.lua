--[[
	ClientDiagLog — the server end of StarterPlayerScripts.ClientDiag.
	Every player's client reports what's on their screen (twice: at 20 s and 75 s). Each report is printed as
	"[ClientDiag] name (device): {...}" in the server log (in a live server: Developer Console / F9 > Server),
	and console players' reports are also kept in the DataStore "ClientDiag_v1" (key "console_<userId>_<tag>",
	and "latest_console" for the most recent one).
]]
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local DSS = game:GetService("DataStoreService")
local Remote = game.ReplicatedStorage.Squads:WaitForChild("ClientDiag")
local store
pcall(function() store = DSS:GetDataStore("ClientDiag_v1") end)

local count = {}
local function clean(v, depth)
	depth = depth or 0
	local t = type(v)
	if t == "string" then return v:sub(1, 400) end
	if t == "number" or t == "boolean" then return v end
	if t == "table" and depth < 2 then
		local o, n = {}, 0
		for k, x in v do
			n += 1; if n > 40 then break end
			if type(k) == "string" or type(k) == "number" then o[k] = clean(x, depth + 1) end
		end
		return o
	end
	return nil
end

Remote.OnServerEvent:Connect(function(player, data)
	count[player] = (count[player] or 0) + 1
	if count[player] > 4 or type(data) ~= "table" then return end
	local ok, json = pcall(function() return HttpService:JSONEncode(clean(data)) end)
	if not ok then return end
	json = json:sub(1, 3800)
	local dev = tostring(player:GetAttribute("Device") or data.device)
	print(string.format("[ClientDiag] %s (%d, %s): %s", player.Name, player.UserId, dev, json))
	local console = data.tenFoot == true or dev == "PlayStation" or dev == "Xbox"
	if console and store then
		task.spawn(function()
			local rec = { user = player.Name, userId = player.UserId, device = dev, at = os.time(), report = json }
			-- (the tag comes from the client: letters and digits only, short - it's part of a DataStore key)
			local tag = (tostring(data.tag):gsub("%W", "")):sub(1, 12)
			pcall(function() store:SetAsync("console_" .. player.UserId .. "_" .. tag, rec) end)
			pcall(function() store:SetAsync("latest_console", rec) end)
		end)
	end
end)
Players.PlayerRemoving:Connect(function(p) count[p] = nil end)

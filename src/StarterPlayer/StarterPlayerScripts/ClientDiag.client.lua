--[[
	ClientDiag — tells the server what this player's screen actually has on it, so a problem on a device we
	can't test in Studio (a PlayStation / Xbox) can be seen from the live server's log.
	  • collects every script error on this client (and infinite-yield warnings)
	  • at 20 s and 75 s: device, screen size, input flags, every ScreenGui (on/off, how many things visible),
	    whether the loading screen is still up, profile / area / character, and the errors -> Squads.ClientDiag
	  • on a console, also shows a small line of text at the top of the screen for 40 s (so a tester can see at a
	    glance whether ANY of the game's UI can draw on their device)
	Server side: ServerScriptService.ClientDiagLog prints "[ClientDiag] ..." (Developer Console > Server).
]]
local Players = game:GetService("Players")
local LogService = game:GetService("LogService")
local GuiService = game:GetService("GuiService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer

local errors = {}
local function keep(msg, t)
	if #errors >= 30 then return end
	if t == Enum.MessageType.MessageError or (t == Enum.MessageType.MessageWarning and (msg:find("Infinite yield", 1, true) or msg:find("not a valid member", 1, true))) then
		table.insert(errors, msg:sub(1, 260))
	end
end
-- (anything that went wrong before this script started)
pcall(function() for _, e in LogService:GetLogHistory() do keep(e.message, e.messageType) end end)
LogService.MessageOut:Connect(keep)

local tenFoot = false
pcall(function() tenFoot = GuiService:IsTenFootInterface() end)

local function snapshot(tag)
	local pg = player:FindFirstChild("PlayerGui")
	local guis = {}
	if pg then
		for _, g in pg:GetChildren() do
			if g:IsA("ScreenGui") then
				local vis = 0
				for _, d in g:GetDescendants() do if d:IsA("GuiObject") and d.Visible then vis += 1 end end
				table.insert(guis, g.Name .. (g.Enabled and "" or "(off)") .. "=" .. vis)
			end
		end
	end
	local ps = {}
	local scr = player:FindFirstChild("PlayerScripts")
	if scr then for _, s in scr:GetChildren() do if s:IsA("LocalScript") then table.insert(ps, s.Name) end end end
	local cam = workspace.CurrentCamera
	return {
		tag = tag, tenFoot = tenFoot, touch = UIS.TouchEnabled, keyboard = UIS.KeyboardEnabled, mouse = UIS.MouseEnabled,
		gamepad = UIS.GamepadEnabled, viewport = cam and tostring(cam.ViewportSize) or "no camera",
		device = tostring(player:GetAttribute("Device")), inputMode = tostring(player:GetAttribute("InputMode")),
		platform = tostring(player:GetAttribute("Platform")), loaded = game:IsLoaded(),
		profile = player:GetAttribute("ProfileLoaded") == true, area = tostring(player:GetAttribute("Area")),
		character = player.Character ~= nil, loadingScreen = pg and pg:FindFirstChild("LoadingScreen") ~= nil or false,
		guis = table.concat(guis, ", "), playerScripts = table.concat(ps, ","), errors = errors,
	}
end

local remote = game:GetService("ReplicatedStorage"):WaitForChild("Squads"):WaitForChild("ClientDiag", 60)
local function send(tag)
	if not remote then return end
	pcall(function() remote:FireServer(snapshot(tag)) end)
end
task.delay(20, send, "20s")
task.delay(75, send, "75s")

-- consoles: a small strip of text at the top of the screen for 40 s
if tenFoot then
	task.spawn(function()
		local pg = player:WaitForChild("PlayerGui")
		local g = Instance.new("ScreenGui"); g.Name = "ConsoleDiag"; g.ResetOnSpawn = false; g.DisplayOrder = 2000; g.IgnoreGuiInset = true
		local l = Instance.new("TextLabel"); l.AnchorPoint = Vector2.new(0.5, 0); l.Position = UDim2.new(0.5, 0, 0.06, 0); l.Size = UDim2.new(0.8, 0, 0, 30)
		l.BackgroundColor3 = Color3.new(0, 0, 0); l.BackgroundTransparency = 0.35; l.TextColor3 = Color3.fromRGB(255, 230, 120)
		l.Font = Enum.Font.GothamBold; l.TextSize = 18; l.TextScaled = false; l.Text = "console check: starting"; l.Parent = g
		g.Parent = pg
		local t0 = os.clock()
		while os.clock() - t0 < 40 do
			local s = snapshot("live")
			local n = 0; for _ in s.guis:gmatch("[^,]+") do n += 1 end
			l.Text = string.format("console check  ·  %d screens  ·  %d errors  ·  %s", n, #errors, s.loadingScreen and "still loading" or "loaded")
			task.wait(1)
		end
		g:Destroy()
	end)
end

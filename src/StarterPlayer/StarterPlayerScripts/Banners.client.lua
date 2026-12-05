--[[
	Banners — messages across the top of the screen.
	  ClearedBanner (player attribute, set by AreaServer): stays up while every zone of the area is held,
	    reminding the player to spend Supplies on upgrades / crates before going through the gate.
	  Banner (player attribute "text|stamp"): a passing notice, shown for 6 s (e.g. enemy reinforcements).
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local Input = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("InputMode"))

local gui = Instance.new("ScreenGui"); gui.Name = "Banners"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local function bar(y, col, stroke)
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0); f.Position = UDim2.new(0.5, 0, 0, y)
	f.Size = UDim2.fromOffset(0, 34); f.AutomaticSize = Enum.AutomaticSize.X; f.BackgroundColor3 = col; f.BackgroundTransparency = 0.12
	f.Visible = false; f.Parent = gui
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = f
	local s = Instance.new("UIStroke"); s.Color = stroke; s.Thickness = 2; s.Parent = f
	local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 18); p.PaddingRight = UDim.new(0, 18); p.Parent = f
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.fromScale(0, 1); l.AutomaticSize = Enum.AutomaticSize.X
	l.Font = Enum.Font.GothamBold; l.TextSize = 16; l.TextColor3 = Color3.fromRGB(255, 226, 140); l.Parent = f
	return f, l, s
end

-- persistent: area cleared
local cf, cl, cs = bar(58, Color3.fromRGB(34, 30, 20), Color3.fromRGB(230, 180, 70))
local pulse
local function refreshCleared()
	local msg = player:GetAttribute("ClearedBanner")
	if typeof(msg) == "string" and msg ~= "" then
		-- (the shortcut follows the device: keys on PC, the HQ button on a pad, the HQ buttons by name on a phone)
		local m = Input.Mode()
		local how = m == "Touch" and "   Spend them: UPGRADES · CRATES (HQ buttons, left)"
			or (m == "Gamepad" and ("   " .. Input.Hint(nil, "RB") .. " HQ: Upgrades · Crates"))
			or "   [U] Upgrades · [G] Crates"
		cl.Text = msg .. how
		cf.Visible = true
		if not pulse then
			pulse = TweenService:Create(cs, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.8 })
			pulse:Play()
		end
	else
		cf.Visible = false
		if pulse then pulse:Cancel(); pulse = nil; cs.Transparency = 0 end
	end
end
player:GetAttributeChangedSignal("ClearedBanner"):Connect(refreshCleared)
Input.Changed:Connect(refreshCleared)
refreshCleared()

-- passing notices
local nf, nl = bar(98, Color3.fromRGB(40, 22, 20), Color3.fromRGB(230, 100, 80))
nl.TextColor3 = Color3.fromRGB(255, 200, 180)
local shownAt = 0
player:GetAttributeChangedSignal("Banner"):Connect(function()
	local v = player:GetAttribute("Banner")
	if typeof(v) ~= "string" then return end
	nl.Text = v:match("^(.-)|") or v
	nf.Visible = true
	local me = os.clock(); shownAt = me
	task.delay(6, function() if shownAt == me then nf.Visible = false end end)
end)

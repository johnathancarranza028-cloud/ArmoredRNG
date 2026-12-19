-- AreaTitle — the area's title card once you arrive on a new front (no longer every time you leave camp), and the fade-to-black
-- "next theatre" card when the campaign moves you through an exit gate to the next area.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local Squads = game.ReplicatedStorage:WaitForChild("Squads")
local ZoneMap = require(Squads:WaitForChild("ZoneMap"))
local Transition = Squads:WaitForChild("AreaTransition")

local gui = Instance.new("ScreenGui"); gui.Name = "AreaTitle"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.DisplayOrder = 5; gui.Parent = player:WaitForChild("PlayerGui")
local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1; holder.AnchorPoint = Vector2.new(0.5, 0)
holder.Position = UDim2.new(0.5, 0, 0, 70); holder.Size = UDim2.fromOffset(900, 120); holder.Parent = gui
local function label(parent, text, y, size, font, color)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.new(1, 0, 0, size + 8)
	l.Position = UDim2.fromOffset(0, y); l.Font = font; l.TextSize = size; l.Text = text
	l.TextColor3 = color; l.TextStrokeColor3 = Color3.new(0, 0, 0); l.TextStrokeTransparency = 1; l.TextTransparency = 1
	l.Parent = parent
	return l
end
local title = label(holder, "", 0, 54, Enum.Font.Fondamento, Color3.fromRGB(240, 232, 210))
local rule = Instance.new("Frame"); rule.AnchorPoint = Vector2.new(0.5, 0); rule.Position = UDim2.new(0.5, 0, 0, 68)
rule.Size = UDim2.fromOffset(0, 2); rule.BorderSizePixel = 0; rule.BackgroundColor3 = Color3.fromRGB(176, 42, 36)
rule.BackgroundTransparency = 1; rule.Parent = holder
local subtitle = label(holder, "", 76, 22, Enum.Font.GothamMedium, Color3.fromRGB(205, 198, 178))

-- (UTF-8-aware: string.upper left accented letters small, and spacing byte by byte split a two-byte letter)
local TextCase = require(Squads:WaitForChild("TextCase"))
local function spaced(s: string) return TextCase.spaced(s) end
local showing = false
local function show()
	if showing then return end
	showing = true
	local def = ZoneMap.Def or {}
	title.Text = spaced(def.Name or ZoneMap.Area)
	subtitle.Text = (def.Sub or "") .. (def.Year and ("  ·  " .. def.Year) or "")
	local fadeIn = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local fadeOut = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	holder.Position = UDim2.new(0.5, 0, 0, 58)
	TweenService:Create(holder, TweenInfo.new(1.2, Enum.EasingStyle.Quint), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
	for _, l in { title, subtitle } do TweenService:Create(l, fadeIn, { TextTransparency = 0, TextStrokeTransparency = 0.6 }):Play() end
	rule.Size = UDim2.fromOffset(0, 2)
	TweenService:Create(rule, TweenInfo.new(1.1, Enum.EasingStyle.Quint), { Size = UDim2.fromOffset(360, 2), BackgroundTransparency = 0.1 }):Play()
	task.wait(3.6)
	for _, l in { title, subtitle } do TweenService:Create(l, fadeOut, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end
	TweenService:Create(rule, fadeOut, { BackgroundTransparency = 1 }):Play()
	task.wait(1.5)
	showing = false
end

-- full-screen card for moving between areas
local black = Instance.new("Frame"); black.Size = UDim2.fromScale(1, 1); black.BackgroundColor3 = Color3.new(0, 0, 0)
black.BackgroundTransparency = 1; black.ZIndex = 20; black.Parent = gui
local cardTop = label(black, "", 0, 20, Enum.Font.GothamMedium, Color3.fromRGB(190, 180, 160))
cardTop.Position = UDim2.new(0, 0, 0.5, -70); cardTop.ZIndex = 21
local cardTitle = label(black, "", 0, 58, Enum.Font.Fondamento, Color3.fromRGB(240, 232, 210))
cardTitle.Position = UDim2.new(0, 0, 0.5, -40); cardTitle.ZIndex = 21
local cardSub = label(black, "", 0, 22, Enum.Font.GothamMedium, Color3.fromRGB(205, 198, 178))
cardSub.Position = UDim2.new(0, 0, 0.5, 34); cardSub.ZIndex = 21
Transition.OnClientEvent:Connect(function(phase, info)
	if phase == "Out" then
		cardTop.Text = info.Top or ""; cardTitle.Text = spaced(info.Name or ""); cardSub.Text = info.Sub or ""
		TweenService:Create(black, TweenInfo.new(0.8), { BackgroundTransparency = 0 }):Play()
		task.wait(0.6)
		for _, l in { cardTop, cardTitle, cardSub } do TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 0 }):Play() end
	elseif phase == "In" then
		for _, l in { cardTop, cardTitle, cardSub } do TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 1 }):Play() end
		task.wait(0.4)
		TweenService:Create(black, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
		task.delay(1.6, show)
	end
end)

-- (it used to pop up every time you walked out of the safe zone; now it only shows on arrival, above)

-- hidden while a crate opening or a cutscene is playing
local pg = player:WaitForChild("PlayerGui")
local function sync() gui.Enabled = pg:FindFirstChild("CrateCinematic") == nil end
pg.ChildAdded:Connect(sync); pg.ChildRemoved:Connect(sync)
sync()

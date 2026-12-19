-- AdminClient — bottom-left admin panel (only for players the server marks Admin): give a tank by typing its
-- name or id, add Supplies, and jump to any front.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local Squads = game.ReplicatedStorage:WaitForChild("Squads")
local Admin = Squads:WaitForChild("Admin", 30)
local C = require(Squads:WaitForChild("TankCatalog"))
local Defs = require(Squads:WaitForChild("AreaDefs"))
local SupplyIcon = require(Squads:WaitForChild("SupplyIcon"))
if not Admin then return end
while player:GetAttribute("Admin") == nil do player:GetAttributeChangedSignal("Admin"):Wait() end
if not player:GetAttribute("Admin") then return end

local COL = { Panel = Color3.fromRGB(28, 30, 26), Panel2 = Color3.fromRGB(44, 46, 40), Text = Color3.fromRGB(236, 232, 214), Dim = Color3.fromRGB(160, 156, 140),
	Red = Color3.fromRGB(230, 90, 70), Green = Color3.fromRGB(140, 230, 120), Gold = Color3.fromRGB(236, 196, 90) }
local function corner(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o end
local function lbl(parent, text, size, pos, ts, col, font)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = size; l.Position = pos or UDim2.new()
	l.Font = font or Enum.Font.GothamBold; l.TextSize = ts or 13; l.TextColor3 = col or COL.Text; l.Text = text; l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent; return l
end
local function btn(parent, text, size, pos, col)
	local b = Instance.new("TextButton"); b.Size = size; b.Position = pos or UDim2.new(); b.BackgroundColor3 = col or COL.Panel2; b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold; b.TextSize = 12; b.TextColor3 = COL.Text; b.Text = text; b.AutoButtonColor = true; b.Parent = parent; corner(b, 5)
	return b
end
local function box(parent, hint, size, pos)
	local t = Instance.new("TextBox"); t.Size = size; t.Position = pos; t.BackgroundColor3 = Color3.fromRGB(16, 17, 15); t.BorderSizePixel = 0
	t.Font = Enum.Font.Gotham; t.TextSize = 13; t.TextColor3 = COL.Text; t.PlaceholderText = hint; t.PlaceholderColor3 = COL.Dim; t.Text = ""
	t.ClearTextOnFocus = false; t.TextXAlignment = Enum.TextXAlignment.Left; t.Parent = parent; corner(t, 5)
	local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 8); p.Parent = t
	return t
end

local gui = Instance.new("ScreenGui"); gui.Name = "AdminPanel"; gui.ResetOnSpawn = false; gui.DisplayOrder = 9; gui.Parent = player:WaitForChild("PlayerGui")
local toggle = btn(gui, "⚙  ADMIN", UDim2.fromOffset(96, 30), UDim2.new(0, 12, 1, -42), Color3.fromRGB(110, 40, 36))
local W, H = 320, 412
local panel = Instance.new("Frame"); panel.Size = UDim2.fromOffset(W, H); panel.Position = UDim2.new(0, 152, 1, -12 - H)   -- beside the menu dock, never on top of it
panel.BackgroundColor3 = COL.Panel; panel.BackgroundTransparency = 0.04; panel.BorderSizePixel = 0; panel.Visible = false; panel.Parent = gui; corner(panel, 8)
local ps = Instance.new("UIStroke"); ps.Color = Color3.fromRGB(150, 60, 50); ps.Thickness = 1.5; ps.Parent = panel
lbl(panel, "ADMIN PANEL", UDim2.new(1, -20, 0, 24), UDim2.fromOffset(12, 6), 16, COL.Gold, Enum.Font.GothamBlack)
local status = lbl(panel, "", UDim2.new(1, -24, 0, 16), UDim2.new(0, 12, 1, -22), 12, COL.Dim, Enum.Font.Gotham)
local function say(res)
	if res and res.Ok then status.Text = res.Ok; status.TextColor3 = COL.Green
	else status.Text = (res and res.Error) or "No answer from the server"; status.TextColor3 = COL.Red end
end
local function call(cmd, a)
	local ok, res = pcall(function() return Admin:InvokeServer(cmd, a) end)
	say(ok and res or nil)
	return ok and res
end

-- give a tank
lbl(panel, "GIVE TANK", UDim2.new(1, -20, 0, 16), UDim2.fromOffset(12, 34), 12, COL.Dim)
local tankBox = box(panel, "type a tank: T34, Tiger, M4 Sherman…", UDim2.new(1, -96, 0, 30), UDim2.fromOffset(12, 52))
local give = btn(panel, "GIVE", UDim2.fromOffset(66, 30), UDim2.new(1, -78, 0, 52), Color3.fromRGB(60, 96, 56))
local sugg = Instance.new("ScrollingFrame"); sugg.Size = UDim2.new(1, -24, 0, 64); sugg.Position = UDim2.fromOffset(12, 86)
sugg.BackgroundColor3 = COL.Panel2; sugg.BackgroundTransparency = 0.3; sugg.BorderSizePixel = 0; sugg.ScrollBarThickness = 4
sugg.AutomaticCanvasSize = Enum.AutomaticSize.X; sugg.ScrollingDirection = Enum.ScrollingDirection.X; sugg.CanvasSize = UDim2.new(); sugg.Parent = panel; corner(sugg, 5)
local sl = Instance.new("UIGridLayout"); sl.CellSize = UDim2.fromOffset(92, 26); sl.CellPadding = UDim2.fromOffset(4, 4); sl.FillDirection = Enum.FillDirection.Vertical
sl.SortOrder = Enum.SortOrder.Name; sl.Parent = sugg
local spad = Instance.new("UIPadding"); spad.PaddingTop = UDim.new(0, 4); spad.PaddingLeft = UDim.new(0, 4); spad.Parent = sugg
local playable = {}
for id, t in C.Tanks do if C.Rarity(t.Rarity) then table.insert(playable, id) end end
table.sort(playable)
local function refreshSugg()
	for _, c in sugg:GetChildren() do if c:IsA("TextButton") then c:Destroy() end end
	local q = tankBox.Text:lower():gsub("[%s%-%.]", "")
	for _, id in playable do
		local t = C.Tanks[id]
		if q == "" or id:lower():find(q, 1, true) or t.Name:lower():gsub("[%s%-%.]", ""):find(q, 1, true) then
			local r = C.Rarity(t.Rarity)
			local b = btn(sugg, t.Short or id, UDim2.fromOffset(92, 26), nil, COL.Panel2); b.Name = id; b.TextSize = 11
			local s = Instance.new("UIStroke"); s.Color = r and r.Color or COL.Dim; s.Thickness = 1; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = b
			b.Activated:Connect(function() tankBox.Text = id; call("Give", id) end)
		end
	end
end
tankBox:GetPropertyChangedSignal("Text"):Connect(refreshSugg)
refreshSugg()
give.Activated:Connect(function() call("Give", tankBox.Text) end)
tankBox.FocusLost:Connect(function(enter) if enter then call("Give", tankBox.Text) end end)

-- supplies
lbl(panel, "SUPPLIES", UDim2.new(1, -20, 0, 16), UDim2.fromOffset(40, 160), 12, COL.Dim)
SupplyIcon.Make(panel, 22, UDim2.fromOffset(12, 156))
local supBox = box(panel, "amount (use - to take)", UDim2.new(1, -96, 0, 30), UDim2.fromOffset(12, 182))
local add = btn(panel, "ADD", UDim2.fromOffset(66, 30), UDim2.new(1, -78, 0, 182), Color3.fromRGB(150, 110, 40))
for k, n in { 500, 1000, 5000, 25000 } do
	local b = btn(panel, "+" .. n, UDim2.fromOffset(68, 24), UDim2.fromOffset(12 + (k - 1) * 74, 216))
	b.Activated:Connect(function() call("Supplies", n) end)
end
add.Activated:Connect(function() call("Supplies", supBox.Text) end)
supBox.FocusLost:Connect(function(enter) if enter then call("Supplies", supBox.Text) end end)

-- teleport
lbl(panel, "TELEPORT TO FRONT", UDim2.new(1, -20, 0, 16), UDim2.fromOffset(12, 250), 12, COL.Dim)
local grid = Instance.new("Frame"); grid.BackgroundTransparency = 1; grid.Size = UDim2.new(1, -24, 0, 124); grid.Position = UDim2.fromOffset(12, 268); grid.Parent = panel
local gl = Instance.new("UIGridLayout"); gl.CellSize = UDim2.fromOffset(94, 26); gl.CellPadding = UDim2.fromOffset(4, 4); gl.SortOrder = Enum.SortOrder.LayoutOrder; gl.Parent = grid
for k, id in Defs.Order do
	local d = Defs.Get(id)
	local nm = d.Name:gsub("^THE ", ""):gsub("BATTLE OF THE ", "")
	local b = btn(grid, k .. ". " .. nm, UDim2.fromOffset(94, 26)); b.LayoutOrder = k; b.TextSize = 10
	b.Activated:Connect(function() call("Teleport", id) end)
end
local function hilite()
	local here = player:GetAttribute("Area")
	for _, b in grid:GetChildren() do
		if b:IsA("TextButton") then b.BackgroundColor3 = (Defs.Order[b.LayoutOrder] == here) and Color3.fromRGB(70, 90, 60) or COL.Panel2 end
	end
end
player:GetAttributeChangedSignal("Area"):Connect(hilite); hilite()

toggle.Activated:Connect(function()
	panel.Visible = not panel.Visible
	toggle.Text = panel.Visible and "⚙  ADMIN  ▼" or "⚙  ADMIN"
end)

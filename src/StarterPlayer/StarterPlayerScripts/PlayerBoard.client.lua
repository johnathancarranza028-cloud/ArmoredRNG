-- PlayerBoard — TAB (controller: hold View/Create, from GamepadControls through the gui's "Hold" attribute): a clipboard slides up from the bottom right with the roll call of everyone on the server
-- (replaces the default player list): name, the front they're fighting on, platoon size.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local player = Players.LocalPlayer
local Defs = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("AreaDefs"))
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end)

local gui = Instance.new("ScreenGui"); gui.Name = "PlayerBoard"; gui.ResetOnSpawn = false; gui.DisplayOrder = 8; gui.Parent = player:WaitForChild("PlayerGui")
local W, H = 300, 380
local SHOWN = UDim2.new(1, -W - 16, 1, -H - 16)
local HIDDEN = UDim2.new(1, -W - 16, 1, 30)
local board = Instance.new("Frame"); board.Size = UDim2.fromOffset(W, H); board.Position = HIDDEN; board.Rotation = -2
board.BackgroundColor3 = Color3.fromRGB(122, 84, 46); board.BorderSizePixel = 0; board.Visible = false; board.Parent = gui
Instance.new("UICorner", board).CornerRadius = UDim.new(0, 12)
local bs = Instance.new("UIStroke", board); bs.Color = Color3.fromRGB(70, 46, 24); bs.Thickness = 3
local grain = Instance.new("UIGradient", board)
grain.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 106, 60)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(122, 84, 46)), ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 98, 54)) })
grain.Rotation = 80
-- paper
local paper = Instance.new("Frame"); paper.Size = UDim2.new(1, -28, 1, -44); paper.Position = UDim2.fromOffset(14, 32)
paper.BackgroundColor3 = Color3.fromRGB(240, 234, 214); paper.BorderSizePixel = 0; paper.Parent = board
Instance.new("UICorner", paper).CornerRadius = UDim.new(0, 4)
for k = 0, 13 do
	local line = Instance.new("Frame"); line.Size = UDim2.new(1, -16, 0, 1); line.Position = UDim2.fromOffset(8, 56 + k * 22)
	line.BackgroundColor3 = Color3.fromRGB(176, 196, 214); line.BorderSizePixel = 0; line.Parent = paper
end
local margin = Instance.new("Frame"); margin.Size = UDim2.new(0, 1, 1, -8); margin.Position = UDim2.fromOffset(30, 4)
margin.BackgroundColor3 = Color3.fromRGB(214, 120, 120); margin.BorderSizePixel = 0; margin.Parent = paper
-- metal clip
local clip = Instance.new("Frame"); clip.Size = UDim2.fromOffset(120, 34); clip.Position = UDim2.new(0.5, -60, 0, 4)
clip.BackgroundColor3 = Color3.fromRGB(176, 180, 186); clip.BorderSizePixel = 0; clip.ZIndex = 3; clip.Parent = board
Instance.new("UICorner", clip).CornerRadius = UDim.new(0, 6)
local cs = Instance.new("UIStroke", clip); cs.Color = Color3.fromRGB(96, 100, 106); cs.Thickness = 2
local cg = Instance.new("UIGradient", clip); cg.Rotation = 90
cg.Color = ColorSequence.new(Color3.fromRGB(230, 232, 236), Color3.fromRGB(130, 134, 140))
local hole = Instance.new("Frame"); hole.Size = UDim2.fromOffset(26, 8); hole.Position = UDim2.new(0.5, -13, 0, 6)
hole.BackgroundColor3 = Color3.fromRGB(70, 46, 24); hole.BorderSizePixel = 0; hole.ZIndex = 4; hole.Parent = clip
Instance.new("UICorner", hole).CornerRadius = UDim.new(1, 0)
local title = Instance.new("TextLabel"); title.BackgroundTransparency = 1; title.Size = UDim2.new(1, -40, 0, 26); title.Position = UDim2.fromOffset(36, 18)
title.Font = Enum.Font.SpecialElite; title.TextSize = 22; title.TextColor3 = Color3.fromRGB(40, 36, 30); title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "ROLL CALL"; title.Parent = paper
local count = Instance.new("TextLabel"); count.BackgroundTransparency = 1; count.Size = UDim2.new(1, -40, 0, 16); count.Position = UDim2.fromOffset(36, 40)
count.Font = Enum.Font.SpecialElite; count.TextSize = 13; count.TextColor3 = Color3.fromRGB(110, 100, 86); count.TextXAlignment = Enum.TextXAlignment.Left; count.Parent = paper
local stamp = Instance.new("TextLabel"); stamp.BackgroundTransparency = 1; stamp.Size = UDim2.fromOffset(90, 30); stamp.Position = UDim2.new(1, -96, 0, 14)
stamp.Rotation = 12; stamp.Font = Enum.Font.GothamBlack; stamp.TextSize = 15; stamp.TextColor3 = Color3.fromRGB(176, 40, 36); stamp.TextTransparency = 0.25
stamp.Text = "ON DUTY"; stamp.Parent = paper
local ss = Instance.new("UIStroke", stamp); ss.Color = Color3.fromRGB(176, 40, 36); ss.Transparency = 0.3; ss.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; ss.Thickness = 2
local rows = Instance.new("Frame"); rows.BackgroundTransparency = 1; rows.Size = UDim2.new(1, -40, 1, -64); rows.Position = UDim2.fromOffset(36, 60); rows.Parent = paper
local ll = Instance.new("UIListLayout"); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = rows

local function areaName(p)
	local id = p:GetAttribute("Area")
	local d = id and Defs.Get(id)
	if not d then return "—" end
	local n = d.Name:gsub("^THE ", "")
	return n:sub(1, 1) .. n:sub(2):lower()
end
-- co-op parties: each party gets its own colour - a strip down the margin beside its members (listed together,
-- leader first, with a star) - so it's plain who is fighting alongside whom
local PARTY_COLS = { Color3.fromRGB(196, 74, 52), Color3.fromRGB(52, 120, 196), Color3.fromRGB(64, 150, 70),
	Color3.fromRGB(176, 128, 30), Color3.fromRGB(134, 76, 170), Color3.fromRGB(40, 150, 150) }
local function refresh()
	for _, c in rows:GetChildren() do if c:IsA("Frame") then c:Destroy() end end
	local list = Players:GetPlayers()
	-- parties: keyed by their leader's UserId (only parties with 2+ members on the server count)
	local members = {}
	for _, p in list do
		local l = p:GetAttribute("PartyLeader")
		if l then members[l] = (members[l] or 0) + 1 end
	end
	local parties = {}
	for l, n in members do if n >= 2 then table.insert(parties, l) end end
	table.sort(parties)
	local colOf, nParty = {}, 0
	for _, l in parties do nParty += 1; colOf[l] = PARTY_COLS[(nParty - 1) % #PARTY_COLS + 1] end
	local function key(p)
		local l = p:GetAttribute("PartyLeader")
		if l and colOf[l] then
			local leader = Players:GetPlayerByUserId(l)
			return (leader and leader.Name:lower() or tostring(l)) .. "\0" .. (p.UserId == l and "0" or "1") .. p.Name:lower()
		end
		return p.Name:lower() .. "\0"
	end
	table.sort(list, function(a, b) return key(a) < key(b) end)
	count.Text = #list .. (#list == 1 and " commander on the server" or " commanders on the server")
		.. (nParty > 0 and (" · " .. nParty .. (nParty == 1 and " party" or " parties")) or "")
	for k, p in list do
		local r = Instance.new("Frame"); r.BackgroundTransparency = 1; r.Size = UDim2.new(1, 0, 0, 22); r.LayoutOrder = k; r.Parent = rows
		local l = p:GetAttribute("PartyLeader")
		local pc = l and colOf[l]
		local n = Instance.new("TextLabel"); n.BackgroundTransparency = 1; n.Size = UDim2.new(0.56, 0, 1, 0)
		n.Font = Enum.Font.SpecialElite; n.TextSize = 15; n.TextXAlignment = Enum.TextXAlignment.Left; n.TextTruncate = Enum.TextTruncate.AtEnd
		n.TextColor3 = p == player and Color3.fromRGB(30, 60, 140) or Color3.fromRGB(36, 32, 28)
		n.Text = k .. ". " .. p.DisplayName .. (pc and p.UserId == l and " ★" or ""); n.Parent = r
		if pc then
			-- the party's strip in the margin (rows of one party sit together, so the strips join up)
			local strip = Instance.new("Frame"); strip.BorderSizePixel = 0; strip.BackgroundColor3 = pc
			strip.Size = UDim2.new(0, 5, 1, 0); strip.Position = UDim2.fromOffset(-17, 0); strip.Parent = r
			local dot = Instance.new("Frame"); dot.BorderSizePixel = 0; dot.BackgroundColor3 = pc
			dot.Size = UDim2.fromOffset(9, 9); dot.Position = UDim2.new(0, -19, 0.5, -4.5); dot.Parent = r
			Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
		end
		local a = Instance.new("TextLabel"); a.BackgroundTransparency = 1; a.Size = UDim2.new(0.44, 0, 1, 0); a.Position = UDim2.fromScale(0.56, 0)
		a.Font = Enum.Font.SpecialElite; a.TextSize = 12; a.TextXAlignment = Enum.TextXAlignment.Right; a.TextTruncate = Enum.TextTruncate.AtEnd
		a.TextColor3 = pc and pc:Lerp(Color3.fromRGB(60, 50, 40), 0.35) or Color3.fromRGB(100, 90, 76)
		a.Text = (pc and "Party · " or "") .. areaName(p) .. " · " .. (p:GetAttribute("Unlocked") or 1) .. " tk"; a.Parent = r
	end
end

local open = false
local function set(v)
	open = v
	if v then refresh(); board.Visible = true end
	local tw = TweenService:Create(board, TweenInfo.new(0.35, v and Enum.EasingStyle.Back or Enum.EasingStyle.Quad, v and Enum.EasingDirection.Out or Enum.EasingDirection.In),
		{ Position = v and SHOWN or HIDDEN, Rotation = v and -2 or 4 })
	tw:Play()
	if not v then tw.Completed:Once(function() if not open then board.Visible = false end end) end
end
UIS.InputBegan:Connect(function(i, gp)
	-- (not R3 any more: in a tank R3 is the artillery sight, and one button does one thing - 5 Dec 2026)
	if i.KeyCode == Enum.KeyCode.Tab and not UIS:GetFocusedTextBox() then set(not open) end
end)
-- controller: shown while View is held (GamepadControls sets this)
gui:GetAttributeChangedSignal("Hold"):Connect(function()
	local h = gui:GetAttribute("Hold") == true
	if h ~= open then set(h) end
end)
Players.PlayerAdded:Connect(function() if open then refresh() end end)
Players.PlayerRemoving:Connect(function() task.defer(function() if open then refresh() end end) end)
task.spawn(function() while true do task.wait(2); if open then refresh() end end end)

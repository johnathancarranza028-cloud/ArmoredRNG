--[[
	PartyClient — co-op parties (SessionManager): up to 3 commanders fight the same battle, the party leader's.
	  • PARTY on the HQ dock (or Y) pops the party window up in the middle of the screen: the three seats of
	    your party (with each commander's picture), how the platoon is shared out, everyone else on the server
	    with an INVITE button, and LEAVE / BREAK UP (the leader also gets REMOVE on each member)
	  • an invite drops in at the top of the screen: ACCEPT / DECLINE (it runs out after 30 s)
	  • the platoon is shared out in a party: 2 commanders field 3 tanks each, 3 field 2 each
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local RE = game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("Party")
local Defs = require(game.ReplicatedStorage.Squads:WaitForChild("AreaDefs"))
local MAX = 3
local SHARE = { 6, 3, 2 }

-- the HQ window's palette (MenuClient)
local COL = {
	Panel = Color3.fromRGB(28, 30, 26), Panel2 = Color3.fromRGB(40, 43, 37), Card = Color3.fromRGB(48, 52, 44),
	Text = Color3.fromRGB(235, 232, 220), Dim = Color3.fromRGB(150, 150, 140), Gold = Color3.fromRGB(240, 200, 90),
	Accent = Color3.fromRGB(104, 128, 60), Red = Color3.fromRGB(150, 58, 46), Edge = Color3.fromRGB(90, 90, 70),
	Teal = Color3.fromRGB(52, 92, 104),
}
-- each seat's colour (yours is gold): on the seat's edge and its share of the platoon
local SEAT = { Color3.fromRGB(240, 200, 90), Color3.fromRGB(110, 170, 200), Color3.fromRGB(170, 200, 110) }

local gui = Instance.new("ScreenGui"); gui.Name = "PartyUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 12; gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o; return c end
local function stroke(o, col, t, tr) local s = Instance.new("UIStroke"); s.Color = col; s.Thickness = t or 1.5; s.Transparency = tr or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s end
local function frame(parent, size, pos, col, tr)
	local f = Instance.new("Frame"); f.Size = size; f.Position = pos or UDim2.new(); f.BackgroundColor3 = col or COL.Panel
	f.BackgroundTransparency = tr or 0; f.BorderSizePixel = 0; f.Parent = parent; return f
end
local function label(parent, text, size, col, font, xa)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Font = font or Enum.Font.GothamBold; l.TextSize = size or 13
	l.TextColor3 = col or COL.Text; l.Text = text; l.TextXAlignment = xa or Enum.TextXAlignment.Left; l.Parent = parent
	return l
end
local function button(parent, text, col, size, pos)
	local b = Instance.new("TextButton"); b.AutoButtonColor = true; b.BackgroundColor3 = col or COL.Accent; b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBlack; b.TextSize = 11; b.TextColor3 = COL.Text; b.Text = text; b.Size = size; b.Position = pos or UDim2.new()
	b.Parent = parent; corner(b, 5)
	local g = Instance.new("UIGradient"); g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)); g.Parent = b
	return b
end
-- commanders' pictures (Roblox headshots), fetched once
local shots = {}
local function headshot(img, id)
	if shots[id] then img.Image = shots[id] return end
	task.spawn(function()
		local ok, url = pcall(function() return Players:GetUserThumbnailAsync(id, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size60x60) end)
		if ok and url then shots[id] = url; if img.Parent then img.Image = url end end
	end)
end
local function avatar(parent, id, px, pos, ring)
	local w = frame(parent, UDim2.fromOffset(px, px), pos, COL.Panel2); corner(w, px)
	if ring then stroke(w, ring, 2) end
	local img = Instance.new("ImageLabel"); img.BackgroundTransparency = 1; img.Size = UDim2.fromScale(1, 1); img.Parent = w; corner(img, px)
	if id then headshot(img, id) end
	return w
end
-- the people glyph (same as the dock's)
local function glyph(parent, pos, k, col)
	local g = frame(parent, UDim2.fromOffset(20 * k, 20 * k), pos, Color3.new(), 1)
	for _, s in { { -5, 0.4 }, { 5, 0.4 }, { 0, 0 } } do
		local x, t = s[1], s[2]
		local head = frame(g, UDim2.fromOffset(6 * k, 6 * k), UDim2.fromOffset((7 + x) * k, (x == 0 and 3 or 4) * k), col, t); corner(head, 6 * k)
		local body = frame(g, UDim2.fromOffset(10 * k, 6 * k), UDim2.fromOffset((5 + x) * k, (x == 0 and 10 or 11) * k), col, t); corner(body, 3 * k)
		if x == 0 then head.ZIndex += 1; body.ZIndex += 1 end
	end
	return g
end

-- ---------- the dock button's count badge (the PARTY button itself is MenuClient's) ----------
local badge = Instance.new("TextLabel"); badge.BackgroundColor3 = COL.Gold; badge.BorderSizePixel = 0
badge.Font = Enum.Font.GothamBlack; badge.TextSize = 9; badge.TextColor3 = COL.Panel; badge.Text = ""
badge.Size = UDim2.fromOffset(22, 12); badge.Visible = false; badge.ZIndex = 5; corner(badge, 6)
task.spawn(function()
	local garage = player.PlayerGui:WaitForChild("Garage", 60)
	local b
	for _ = 1, 60 do
		for _, d in garage and garage:GetDescendants() or {} do if d.Name == "Party" and d:IsA("TextButton") then b = d break end end
		if b then break end
		task.wait(1)
	end
	if b then badge.Position = UDim2.new(1, -24, 0, 1); badge.Parent = b end
end)

-- ---------- the window ----------
local W, H = 300, 336
local win = frame(gui, UDim2.fromOffset(W, H), UDim2.fromScale(0.5, 0.5), COL.Panel, 0.04)
win.AnchorPoint = Vector2.new(0.5, 0.5); win.Visible = false; corner(win, 10); stroke(win, COL.Edge, 2)
local scale = Instance.new("UIScale"); scale.Parent = win
local function fitScale()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1000, 700)
	return math.clamp(math.min((vp.Y - 30) / H, (vp.X - 30) / W), 0.6, 1)
end
-- header
local head = frame(win, UDim2.new(1, 0, 0, 40), nil, COL.Panel2); corner(head, 10)
frame(head, UDim2.new(1, 0, 0, 10), UDim2.new(0, 0, 1, -10), COL.Panel2)      -- (square bottom corners)
frame(head, UDim2.new(1, -20, 0, 2), UDim2.new(0, 10, 1, -1), COL.Gold, 0.55)
local hw = frame(head, UDim2.fromOffset(26, 26), UDim2.fromOffset(9, 7), Color3.new(), 0.7); corner(hw, 6)
glyph(hw, UDim2.fromOffset(3, 3), 1, COL.Text)
local title = label(head, "PARTY", 18, COL.Gold, Enum.Font.GothamBlack); title.Size = UDim2.new(0, 90, 1, 0); title.Position = UDim2.fromOffset(42, 0)
local pill = frame(head, UDim2.fromOffset(40, 18), UDim2.new(0, 112, 0.5, -9), Color3.new(), 0.55); corner(pill, 9)
local pillT = label(pill, "1/3", 11, COL.Text, Enum.Font.GothamBlack, Enum.TextXAlignment.Center); pillT.Size = UDim2.fromScale(1, 1)
local closeB = button(head, "X", Color3.fromRGB(70, 72, 64), UDim2.fromOffset(26, 26), UDim2.new(1, -33, 0, 7)); closeB.TextSize = 13
-- the platoon share: six tank pips, coloured by whose they are
local shareRow = frame(win, UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, 48), COL.Panel2, 0.2); corner(shareRow, 6)
local shareT = label(shareRow, "", 11, COL.Dim); shareT.Size = UDim2.new(1, -120, 1, 0); shareT.Position = UDim2.fromOffset(10, 0)
local pips = {}
for k = 1, 6 do
	local p = frame(shareRow, UDim2.fromOffset(14, 9), UDim2.new(1, -112 + (k - 1) * 17 + math.floor((k - 1) / 2) * 0, 0.5, -4), COL.Dim); corner(p, 2)
	frame(p, UDim2.fromOffset(6, 4), UDim2.fromOffset(4, -3), p.BackgroundColor3).Name = "Turret"
	pips[k] = p
end
-- the three seats
local seatsT = label(win, "YOUR PARTY", 10, COL.Dim, Enum.Font.GothamBlack); seatsT.Size = UDim2.new(1, -24, 0, 14); seatsT.Position = UDim2.fromOffset(14, 84)
local seatsF = frame(win, UDim2.new(1, -24, 0, 3 * 38 + 8), UDim2.fromOffset(12, 100), Color3.new(), 1)
local sl = Instance.new("UIListLayout"); sl.Padding = UDim.new(0, 4); sl.SortOrder = Enum.SortOrder.LayoutOrder; sl.Parent = seatsF
-- everyone else
local invT = label(win, "INVITE", 10, COL.Dim, Enum.Font.GothamBlack); invT.Size = UDim2.new(1, -24, 0, 14); invT.Position = UDim2.fromOffset(14, 226)
local list = Instance.new("ScrollingFrame"); list.BackgroundColor3 = Color3.new(); list.BackgroundTransparency = 0.75; list.BorderSizePixel = 0
list.Size = UDim2.new(1, -24, 1, -290); list.Position = UDim2.fromOffset(12, 242); list.ScrollBarThickness = 3; list.ScrollBarImageColor3 = COL.Dim
list.AutomaticCanvasSize = Enum.AutomaticSize.Y; list.CanvasSize = UDim2.new(); list.Parent = win; corner(list, 6)
local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0, 2); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = list
local lp = Instance.new("UIPadding"); lp.PaddingTop = UDim.new(0, 3); lp.PaddingLeft = UDim.new(0, 4); lp.PaddingRight = UDim.new(0, 6); lp.Parent = list
-- footer
local leaveB = button(win, "LEAVE PARTY", COL.Red, UDim2.new(1, -24, 0, 28), UDim2.new(0, 12, 1, -38))

-- ---------- toasts ----------
local toast = frame(gui, UDim2.fromOffset(300, 30), UDim2.new(0.5, 0, 0, 120), COL.Panel, 0.1); toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Visible = false; corner(toast, 8); stroke(toast, COL.Gold, 1.5, 0.4)
local toastT = label(toast, "", 13, COL.Text, Enum.Font.GothamBold, Enum.TextXAlignment.Center); toastT.Size = UDim2.fromScale(1, 1)
local toastGen = 0
local function say(t)
	toastGen += 1
	local g = toastGen
	toastT.Text = t; toast.Size = UDim2.fromOffset(math.min(560, 40 + #t * 7), 30); toast.Visible = true
	task.delay(4, function() if g == toastGen then toast.Visible = false end end)
end

-- ---------- state ----------
local state = nil       -- { Leader = id, Members = { ids } }
local sent = {}         -- [userId] = os.clock() of my invite
local function inParty(p) return state and table.find(state.Members, p.UserId) ~= nil end
local function amLeader() return state == nil or state.Leader == player.UserId end
local function count() return state and #state.Members or 1 end
local function areaName(p)
	local d = Defs.Get(p:GetAttribute("Campaign") or p:GetAttribute("Area") or "")
	if not d then return "" end
	local n = d.Name:gsub("^THE ", "")
	return n:sub(1, 1) .. n:sub(2):lower()
end
local function seat(order, id, colr)
	local c = frame(seatsF, UDim2.new(1, 0, 0, 36), nil, COL.Card); c.LayoutOrder = order; corner(c, 6)
	if not id then
		-- an open seat
		c.BackgroundTransparency = 0.6; stroke(c, COL.Edge, 1, 0.3)
		local a = frame(c, UDim2.fromOffset(26, 26), UDim2.fromOffset(6, 5), COL.Panel2); corner(a, 13); stroke(a, COL.Edge, 1, 0.3)
		local plus = label(a, "+", 16, COL.Dim, Enum.Font.GothamBlack, Enum.TextXAlignment.Center); plus.Size = UDim2.fromScale(1, 1)
		local t = label(c, amLeader() and "Open seat — invite someone below" or "Open seat", 12, COL.Dim); t.Size = UDim2.new(1, -44, 1, 0); t.Position = UDim2.fromOffset(40, 0)
		return
	end
	local bar = frame(c, UDim2.new(0, 3, 1, -10), UDim2.fromOffset(0, 5), colr); corner(bar, 2)
	avatar(c, id, 26, UDim2.fromOffset(8, 5), colr)
	local p = Players:GetPlayerByUserId(id)
	local nm = label(c, (p and p.DisplayName or "?") .. (id == player.UserId and "  (you)" or ""), 13, id == player.UserId and COL.Gold or COL.Text)
	nm.Size = UDim2.new(1, -120, 0, 18); nm.Position = UDim2.fromOffset(42, 2); nm.TextTruncate = Enum.TextTruncate.AtEnd
	local lead = (state and state.Leader == id) or (not state and id == player.UserId)
	local role = label(c, (lead and "★ LEADER" or "MEMBER") .. "  ·  " .. (SHARE[count()] or 2) .. " tanks", 10, lead and COL.Gold or COL.Dim, Enum.Font.GothamBlack)
	role.Size = UDim2.new(1, -120, 0, 14); role.Position = UDim2.fromOffset(42, 19)
	if state and amLeader() and id ~= player.UserId and p then
		local b = button(c, "REMOVE", COL.Red, UDim2.fromOffset(64, 22), UDim2.new(1, -70, 0.5, -11)); b.TextSize = 10
		b.Activated:Connect(function() RE:FireServer("Kick", p) end)
	end
end
local function refresh()
	local n = count()
	pillT.Text = n .. "/" .. MAX
	badge.Text = state and (n .. "/" .. MAX) or ""; badge.Visible = state ~= nil
	-- the platoon, shared out
	local ids = state and state.Members or { player.UserId }
	local each = SHARE[n] or 2
	shareT.Text = n == 1 and "PLATOON  ·  6 tanks, all yours" or ("PLATOON SHARED  ·  " .. each .. " each")
	for k, p in pips do
		local who = math.ceil(k / each)
		local col = (who <= #ids) and SEAT[who] or COL.Dim
		p.BackgroundColor3 = col; p.Turret.BackgroundColor3 = col
		p.BackgroundTransparency = who <= #ids and 0 or 0.6; p.Turret.BackgroundTransparency = p.BackgroundTransparency
	end
	-- seats: you (or the leader) first
	for _, c in seatsF:GetChildren() do if c:IsA("Frame") then c:Destroy() end end
	for k = 1, MAX do seat(k, ids[k], SEAT[k]) end
	-- everyone else on the server
	for _, c in list:GetChildren() do if c:IsA("Frame") or c:IsA("TextLabel") then c:Destroy() end end
	local others = {}
	for _, p in Players:GetPlayers() do if p ~= player and not inParty(p) then table.insert(others, p) end end
	table.sort(others, function(a, b) return a.DisplayName:lower() < b.DisplayName:lower() end)
	if #others == 0 then
		local l = label(list, "No other commanders on this server yet.", 12, COL.Dim, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
		l.Size = UDim2.new(1, 0, 0, 30)
	end
	for k, p in others do
		local r = frame(list, UDim2.new(1, 0, 0, 32), nil, COL.Card, 0.35); r.LayoutOrder = k; corner(r, 5)
		avatar(r, p.UserId, 24, UDim2.fromOffset(5, 4))
		local nm = label(r, p.DisplayName, 12); nm.Size = UDim2.new(1, -110, 0, 16); nm.Position = UDim2.fromOffset(35, 1); nm.TextTruncate = Enum.TextTruncate.AtEnd
		local ar = label(r, areaName(p), 10, COL.Dim); ar.Size = UDim2.new(1, -110, 0, 13); ar.Position = UDim2.fromOffset(35, 16); ar.TextTruncate = Enum.TextTruncate.AtEnd
		local busy = p:GetAttribute("PartyLeader") ~= nil
		local can = amLeader() and n < MAX and not busy
		local waiting = sent[p.UserId] and os.clock() - sent[p.UserId] < 30
		local txt = busy and "IN A PARTY" or (waiting and "SENT" or (n >= MAX and "FULL" or "INVITE"))
		local b = button(r, txt, (can and not waiting) and COL.Accent or Color3.fromRGB(70, 72, 64), UDim2.fromOffset(66, 22), UDim2.new(1, -70, 0.5, -11))
		b.TextSize = 10; b.AutoButtonColor = can and not waiting
		if not (can and not waiting) then b.TextColor3 = COL.Dim end
		b.Activated:Connect(function()
			if not can or waiting then return end
			sent[p.UserId] = os.clock()
			RE:FireServer("Invite", p)
			refresh()
		end)
	end
	leaveB.Visible = state ~= nil
	leaveB.Text = (state and state.Leader == player.UserId) and "BREAK UP PARTY" or "LEAVE PARTY"
	win.Size = UDim2.fromOffset(W, state and H or H - 36)
	list.Size = UDim2.new(1, -24, 1, state and -290 or -254)
end

local open = false
local function setOpen(v)
	if v == open then return end
	open = v
	if v then
		refresh()
		win.Visible = true
		scale.Scale = fitScale() * 0.86
		TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fitScale() }):Play()
	else
		local tw = TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = fitScale() * 0.9 })
		tw:Play(); tw.Completed:Once(function() if not open then win.Visible = false end end)
	end
end
gui:GetAttributeChangedSignal("Toggle"):Connect(function() setOpen(not open) end)
closeB.Activated:Connect(function() setOpen(false) end)
leaveB.Activated:Connect(function() RE:FireServer("Leave") end)
UIS.InputBegan:Connect(function(i) if open and (i.KeyCode == Enum.KeyCode.Escape or i.KeyCode == Enum.KeyCode.ButtonB) then setOpen(false) end end)
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function() if open then scale.Scale = fitScale() end end) end
Players.PlayerAdded:Connect(function() if open then refresh() end end)
Players.PlayerRemoving:Connect(function() task.defer(function() if open then refresh() end end) end)
task.spawn(function() while true do task.wait(2); if open then refresh() end end end)

-- ---------- invites ----------
local inv = frame(gui, UDim2.fromOffset(330, 92), UDim2.new(0.5, 0, 0, -120), COL.Panel, 0.04); inv.AnchorPoint = Vector2.new(0.5, 0)
inv.Visible = false; corner(inv, 10); stroke(inv, COL.Gold, 1.5, 0.3)
local invA = avatar(inv, nil, 40, UDim2.fromOffset(12, 10), COL.Gold)
local invT = label(inv, "", 14, COL.Gold, Enum.Font.GothamBlack); invT.Size = UDim2.new(1, -74, 0, 18); invT.Position = UDim2.fromOffset(62, 10); invT.TextTruncate = Enum.TextTruncate.AtEnd
local invS = label(inv, "", 11, COL.Dim); invS.Size = UDim2.new(1, -74, 0, 26); invS.Position = UDim2.fromOffset(62, 27); invS.TextWrapped = true
invS.TextYAlignment = Enum.TextYAlignment.Top
local yes = button(inv, "ACCEPT", COL.Accent, UDim2.new(0.5, -16, 0, 24), UDim2.new(0, 12, 1, -32))
local no = button(inv, "DECLINE", COL.Red, UDim2.new(0.5, -16, 0, 24), UDim2.new(0.5, 4, 1, -32))
local timer = frame(inv, UDim2.new(1, -20, 0, 2), UDim2.new(0, 10, 1, -4), COL.Gold, 0.3)
local queue = {}
local showing = nil
local function showNext()
	showing = table.remove(queue, 1)
	if not showing then
		TweenService:Create(inv, TweenInfo.new(0.2), { Position = UDim2.new(0.5, 0, 0, -120) }):Play()
		task.delay(0.2, function() if not showing then inv.Visible = false end end)
		return
	end
	local from, t0 = showing[1], showing[2]
	local img = invA:FindFirstChildOfClass("ImageLabel"); if img then img.Image = ""; headshot(img, from.UserId) end
	invT.Text = from.DisplayName .. " wants you in their party"
	local size = from:GetAttribute("PartyLeader") and 3 or 2
	invS.Text = string.format("Co-op: you'd fight in their battle with %d of your tanks.", SHARE[size] or 2)
	inv.Visible = true
	TweenService:Create(inv, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 64) }):Play()
	task.spawn(function()
		while showing and showing[1] == from and showing[2] == t0 do
			local left = 30 - (os.clock() - t0)
			if left <= 0 or not from.Parent then showNext() return end
			timer.Size = UDim2.new((1 - (os.clock() - t0) / 30), -20 * (1 - (os.clock() - t0) / 30), 0, 2)
			task.wait(0.1)
		end
	end)
end
yes.Activated:Connect(function() if showing then RE:FireServer("Accept", showing[1]); showNext() end end)
no.Activated:Connect(function() if showing then RE:FireServer("Decline", showing[1]); showNext() end end)

RE.OnClientEvent:Connect(function(kind, a)
	if kind == "Invite" and typeof(a) == "Instance" then
		table.insert(queue, { a, os.clock() })
		if not showing then showNext() end
	elseif kind == "State" then
		state = a
		if state then for _, id in state.Members do sent[id] = nil end end
		badge.Text = state and (#state.Members .. "/" .. MAX) or ""; badge.Visible = state ~= nil
		if open then refresh() end
	elseif kind == "Notice" and typeof(a) == "string" then
		say(a)
	end
end)

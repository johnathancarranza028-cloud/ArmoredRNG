--[[
	SquadClient — command UI for your tank platoon (whatever nation you fight for in the active area).
	  • Unit bar (bottom): click cards or press 1–6 to toggle tanks; ` selects all / none.
	  • In the world: click one of your tanks to select it (Shift-click to add/remove).
	  • Orders: click a zone on the map (M), or right-click the ground — selected tanks go there
	    (nothing selected = whole platoon). Only zones you hold or that border them can be ordered.
	  • Also animates every tank's turret (idle scanning / forward while driving).
]]
local Players = game:GetService("Players")
local TextCase = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("TextCase"))   -- UTF-8-aware upper (accented place names)
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local Squads = game.ReplicatedStorage:WaitForChild("Squads")
local Command = Squads:WaitForChild("SquadCommand")
-- one button, one action (5 Dec 2026): a controller press goes to the highest context that's active
local Ctx = require(Squads:WaitForChild("InputContext"))
local ZoneMap = require(Squads:WaitForChild("ZoneMap"))
local D = ZoneMap.Data
local squadsFolder = workspace:WaitForChild("Squads")
for i = 1, ZoneMap.Count do ZoneMap.ZoneModel(i) end

-- ---------- your tanks glow green when other commanders are in the server ----------
do
	local marks = {}
	local function mark(m, on)
		local h = marks[m]
		if on and not h then
			h = Instance.new("Highlight"); h.Name = "MineHL"
			h.FillTransparency = 1   -- outline only, no tint over the tank
			h.OutlineColor = Color3.fromRGB(110, 255, 110); h.OutlineTransparency = 0.15
			h.DepthMode = Enum.HighlightDepthMode.Occluded; h.Adornee = m; h.Parent = m
			marks[m] = h
			m.Destroying:Once(function() marks[m] = nil end)
		elseif not on and h then h:Destroy(); marks[m] = nil end
	end
	task.spawn(function()
		while true do
			-- (workspace attribute ForceMineHL shows it in a one-player Studio test)
			local others = #Players:GetPlayers() > 1 or (RunService:IsStudio() and workspace:GetAttribute("ForceMineHL") == true)
			local mine = squadsFolder:FindFirstChild(player.Name)
			local seen = {}
			for _, m in (mine and mine:GetChildren() or {}) do
				if m:IsA("Model") then
					seen[m] = true
					mark(m, others and not m:GetAttribute("Destroyed") and (m:GetAttribute("Health") or 1) > 0)
					-- (a selected tank shows the yellow see-through outline instead)
					if marks[m] then marks[m].Enabled = m:FindFirstChild("SelHL") == nil end
				end
			end
			for m in marks do if not seen[m] then mark(m, false) end end
			task.wait(0.5)
		end
	end)
end

local COL = {
	Axis = Color3.fromRGB(158, 42, 38), AxisFront = Color3.fromRGB(205, 70, 58),
	Allied = Color3.fromRGB(62, 132, 58), Home = Color3.fromRGB(48, 104, 70),
	Text = Color3.fromRGB(238, 232, 210), Panel = Color3.fromRGB(28, 30, 24), Sel = Color3.fromRGB(255, 214, 70),
}
local STATE_TEXT = { Destroyed = "KNOCKED OUT", Following = "Following", ToRally = "To rally", AtRally = "Awaiting", Moving = "Moving", Holding = "Holding", Returning = "Returning", InCamp = "In camp" }

-- ---------- gui scaffolding ----------
local gui = Instance.new("ScreenGui"); gui.Name = "SquadMap"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")
local function corner(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o end
local function txt(parent, text, size, pos, ts, cls)
	local l = Instance.new(cls or "TextLabel"); l.BackgroundTransparency = 1; l.Text = text; l.Size = size; l.Position = pos
	l.Font = Enum.Font.GothamBold; l.TextSize = ts or 14; l.TextColor3 = COL.Text; l.Parent = parent
	return l
end

-- unit bar
local bar = Instance.new("Frame"); bar.AnchorPoint = Vector2.new(0.5, 1); bar.Position = UDim2.new(0.5, 0, 1, -12)
bar.Size = UDim2.fromOffset(6 * 70 + 7 * 74 + 24, 64); bar.BackgroundColor3 = COL.Panel; bar.BackgroundTransparency = 0.2; bar.Parent = gui; corner(bar, 8)
local hint = txt(gui, "", UDim2.fromOffset(700, 20), UDim2.new(0.5, -350, 1, -98), 13)
hint.TextStrokeTransparency = 0.4; hint.Name = "OrderHint"
local layout = Instance.new("UIListLayout"); layout.FillDirection = Enum.FillDirection.Horizontal; layout.Padding = UDim.new(0, 4)
layout.VerticalAlignment = Enum.VerticalAlignment.Center; layout.HorizontalAlignment = Enum.HorizontalAlignment.Center; layout.Parent = bar
local selected = {}
local selectedIds    -- (defined below)
local cards = {}
-- compact bar (console / controller / phone): short words, the key underneath, no status lines
local compactBar = false
local SHORT = { RETURN = "CAMP", TELEPORT = "TP", ADVANCE = "ADV", ["SLOW ADV."] = "SLOW", SLOW = "SLOW" }
local function mkBtn(text, w, color)
	local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(w, 52); b.BackgroundColor3 = color or Color3.fromRGB(58, 64, 44)
	b.Text = text; b.TextColor3 = COL.Text; b.Font = Enum.Font.GothamBold; b.TextSize = 13; b.AutoButtonColor = true; b.Parent = bar; corner(b, 5)
	-- the HQ dock's look: a soft top-lit bevel, a dark text edge, and every key hint ([M], [Z], RT...) in gold
	local g = Instance.new("UIGradient"); g.Rotation = 90
	g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(232, 232, 232)), ColorSequenceKeypoint.new(1, Color3.fromRGB(188, 188, 188)) })
	g.Parent = b
	b.TextStrokeColor3 = Color3.new(0, 0, 0); b.TextStrokeTransparency = 0.8; b.RichText = true
	local function gold()
		local t = b.Text
		if t:find("<font", 1, true) or (b:GetAttribute("Compacted") ~= nil and t == b:GetAttribute("Compacted")) then return end
		b:SetAttribute("RawText", t)
		if compactBar and t ~= "" then
			-- one short word, and under it the key (or a countdown) small and gold
			local key = t:match("%[[^%]]*%]") or t:match("%(%d+%)")
			local word = t:gsub("%[[^%]]*%]", ""):gsub("\n.*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
			word = SHORT[word] or word
			local n = word .. (key and ('\n<font size="9" color="#F0C85A">' .. key .. "</font>") or "")
			b:SetAttribute("Compacted", n)
			if n ~= t then b.Text = n end
			return
		end
		local n = t:gsub("(%[[^%]]*%])", '<font color="#F0C85A">%1</font>')
		-- (the second line - "to camp", "ON", "OFF" - a little smaller, like a subtitle)
		n = n:gsub("\n(.+)$", function(rest) return '\n<font size="11">' .. rest .. "</font>" end)
		if n ~= t then b.Text = n end
	end
	b:GetPropertyChangedSignal("Text"):Connect(gold); task.defer(gold)
	return b
end
for i = 1, 6 do
	local b = mkBtn("", 66)
	-- selected: a bright yellow outline round the whole card (Border mode - the default on a TextButton
	-- outlines the text instead, which is why it used to look like a faint yellow tint)
	local stroke = Instance.new("UIStroke"); stroke.Thickness = 3; stroke.Color = Color3.fromRGB(255, 232, 0)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; stroke.LineJoinMode = Enum.LineJoinMode.Round; stroke.Enabled = false; stroke.Parent = b
	local n = txt(b, "#" .. i, UDim2.new(1, -6, 0, 20), UDim2.fromOffset(3, 5), 13)
	-- long names ("T-34 (1943) #4") shrink to fit the card
	n.TextScaled = true; n.ClipsDescendants = true
	local nc = Instance.new("UITextSizeConstraint"); nc.MaxTextSize = 13; nc.MinTextSize = 7; nc.Parent = n
	local s = txt(b, "", UDim2.new(1, -6, 0, 18), UDim2.fromOffset(3, 28), 11); s.TextColor3 = Color3.fromRGB(190, 200, 170)
	-- long states ("Following · safe") shrink to fit the card instead of spilling into the next one
	s.TextScaled = true; s.ClipsDescendants = true
	local sc = Instance.new("UITextSizeConstraint"); sc.MaxTextSize = 11; sc.MinTextSize = 7; sc.Parent = s
	local hb = Instance.new("Frame"); hb.Size = UDim2.new(1, -10, 0, 4); hb.Position = UDim2.new(0, 5, 1, -7); hb.BackgroundColor3 = Color3.fromRGB(30, 30, 26); hb.BorderSizePixel = 0; hb.Parent = b
	local hf = Instance.new("Frame"); hf.Size = UDim2.fromScale(1, 1); hf.BackgroundColor3 = Color3.fromRGB(110, 210, 90); hf.BorderSizePixel = 0; hf.Parent = hb
	b.Name = "Card" .. i; b.LayoutOrder = i
	cards[i] = { Button = b, Stroke = stroke, State = s, Health = hf, Name = n }
end
local allBtn = mkBtn("ALL\n[`]", 70)
local mapBtn = mkBtn("MAP\n[M]", 70, Color3.fromRGB(46, 70, 90)); mapBtn.Name = "MapButton"; allBtn.Name = "AllButton"; allBtn.LayoutOrder = 7; mapBtn.LayoutOrder = 8
local retBtn = mkBtn("RETURN\nto camp", 70, Color3.fromRGB(90, 66, 40))
-- order mode: normal advance, or slow advance (crawl and keep firing - small accuracy cost)
local slowMode = false
local slowBtn = mkBtn("ADVANCE\n[Z]", 70, Color3.fromRGB(58, 64, 44)); slowBtn.Name = "AdvanceButton"; slowBtn.LayoutOrder = 10; retBtn.LayoutOrder = 9
layout.SortOrder = Enum.SortOrder.LayoutOrder
-- you (not the tanks) back to the base camp
local tpBtn = mkBtn("TELEPORT\nto camp", 70, Color3.fromRGB(46, 84, 60)); tpBtn.Name = "TeleportButton"; tpBtn.LayoutOrder = 12
local tpNext = 0
-- (Activated, not MouseButton1Click: it also fires for a controller's A on a selected button / the virtual cursor)
tpBtn.Activated:Connect(function()
	if os.clock() < tpNext then return end
	tpNext = os.clock() + 5
	Squads:WaitForChild("ToCamp"):FireServer()
	task.spawn(function()
		for k = 5, 1, -1 do tpBtn.Text = "TELEPORT\n(" .. k .. ")"; task.wait(1) end
		tpBtn.Text = "TELEPORT\nto camp"
	end)
end)
-- AUTO: the platoon commands itself (unlocked by group membership or a game pass: Squads.AutoConfig)
local autoBtn = mkBtn("AUTO\nOFF", 70, Color3.fromRGB(58, 58, 70)); autoBtn.Name = "AutoButton"; autoBtn.LayoutOrder = 13
autoBtn.TextSize = 12
local AutoInput = require(Squads:WaitForChild("InputMode"))
local function refreshAuto()
	local on = player:GetAttribute("AutoMode") == true
	local allowed = player:GetAttribute("AutoAllowed") == true
	-- key hint follows the device: [K] on PC, [RT] on Xbox, [R2] on PlayStation, none on a phone
	local h = AutoInput.Hint("K", "RT")
	local head = h ~= "" and ("AUTO " .. h) or "AUTO"
	autoBtn.Text = allowed and (on and (head .. "\nON") or (head .. "\nOFF")) or (head .. "\n(locked)")
	autoBtn.BackgroundColor3 = on and Color3.fromRGB(60, 110, 150) or (allowed and Color3.fromRGB(58, 58, 70) or Color3.fromRGB(44, 44, 46))
end
local function toggleAuto()
	if not player:GetAttribute("AutoAllowed") then
		local AC = require(Squads:WaitForChild("AutoConfig"))
		if (AC.GamePassId or 0) > 0 then
			pcall(function() game:GetService("MarketplaceService"):PromptGamePassPurchase(player, AC.GamePassId) end)
		end
		if (AC.GroupId or 0) > 0 then
			hint.Text = "AUTO is unlocked for members of " .. (AC.GroupName or "the group") .. " - join it, then rejoin the game."
		end
		return
	end
	Command:FireServer("Auto", not (player:GetAttribute("AutoMode") == true))
end
autoBtn.Activated:Connect(function() toggleAuto() end)
local refreshSelRef   -- (refreshSelection, defined further down)
player:GetAttributeChangedSignal("AutoMode"):Connect(function()
	refreshAuto()
	-- AUTO switched off: its "AUTO: taking ..." line goes back to the normal selection hint
	if player:GetAttribute("AutoMode") ~= true and hint.Text:sub(1, 5) == "AUTO:" then
		if refreshSelRef then refreshSelRef() else hint.Text = "" end
	end
end)
player:GetAttributeChangedSignal("AutoAllowed"):Connect(refreshAuto)
player:GetAttributeChangedSignal("AutoStatus"):Connect(function()
	if player:GetAttribute("AutoMode") then hint.Text = "AUTO: " .. tostring(player:GetAttribute("AutoStatus") or "") end
end)
refreshAuto()
local function refreshSlow()
	local I = require(Squads:WaitForChild("InputMode"))
	local h = I.Hint("Z", "L3")
	slowBtn.Text = slowMode and ("SLOW\nADV. " .. h) or ("ADVANCE\n" .. h)
	slowBtn.BackgroundColor3 = slowMode and Color3.fromRGB(120, 96, 40) or Color3.fromRGB(58, 64, 44)
	gui:SetAttribute("Slow", slowMode)
end
local function toggleSlow() slowMode = not slowMode; refreshSlow(); Command:FireServer("Slow", selectedIds(), slowMode) end
slowBtn.Activated:Connect(function() toggleSlow() end)
-- SMOKE: the selected tanks (all of them if none is selected) fire their smoke launchers toward the threat.
-- Only vehicles that really carried smoke launchers have any; the count is what the selection has left.
local smokeBtn = mkBtn("SMOKE\n[X]", 70, Color3.fromRGB(84, 84, 88)); smokeBtn.Name = "SmokeButton"; smokeBtn.LayoutOrder = 11
local function smokeNow() Command:FireServer("Smoke", selectedIds()) end
smokeBtn.Activated:Connect(smokeNow)

-- map panel
local panel = Instance.new("Frame"); panel.AnchorPoint = Vector2.new(0.5, 0.5); panel.Position = UDim2.fromScale(0.5, 0.47)
panel.Size = UDim2.fromScale(0.62, 0.8); panel.Name = "MapPanel"; panel.BackgroundColor3 = COL.Panel; panel.BackgroundTransparency = 0.04; panel.Visible = false; panel.Parent = gui; corner(panel, 10)
local header = txt(panel, "THEATRE MAP — LENINGRAD", UDim2.new(1, -60, 0, 28), UDim2.fromOffset(14, 6), 17)
header.TextXAlignment = Enum.TextXAlignment.Left
local sub = txt(panel, "", UDim2.new(1, -28, 0, 18), UDim2.fromOffset(14, 32), 12); sub.TextXAlignment = Enum.TextXAlignment.Left
local closeBtn = txt(panel, "X", UDim2.fromOffset(28, 28), UDim2.new(1, -38, 0, 8), 14, "TextButton")
closeBtn.BackgroundTransparency = 0; closeBtn.BackgroundColor3 = Color3.fromRGB(110, 40, 34); corner(closeBtn)
local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1; holder.Position = UDim2.fromOffset(12, 56)
holder.Size = UDim2.new(1, -24, 1, -68); holder.Parent = panel
local map = Instance.new("Frame"); map.AnchorPoint = Vector2.new(0.5, 0.5); map.Position = UDim2.fromScale(0.5, 0.5)
-- (solid: a see-through map let the world's flag labels and wreck tags show through and pile up on top of it)
map.Size = UDim2.fromScale(1, 1); map.BackgroundColor3 = Color3.fromRGB(30, 34, 30); map.BackgroundTransparency = 0; map.ClipsDescendants = true; map.Parent = holder
local W, H = 1, 1
local arc = Instance.new("UIAspectRatioConstraint"); arc.Parent = map
local function toMap(x, z) return UDim2.fromScale((x - D.X0) / W, (z - D.Z0) / H) end
local zoneFrames, routes, markers, unitDots, youDot = {}, {}, {}, {}, nil
local otherDots = {}   -- other commanders' tanks on the map: small diamonds in their colour (AllyMarks tags them in the world)
local mapConns = {}
local function layoutRoutes()
	local sz = map.AbsoluteSize
	for _, r in routes do
		local a, b = r[2], r[3]
		local ax, ay = (a.X - D.X0) / W * sz.X, (a.Z - D.Z0) / H * sz.Y
		local bx, by = (b.X - D.X0) / W * sz.X, (b.Z - D.Z0) / H * sz.Y
		r[1].Position = UDim2.fromOffset((ax + bx) / 2, (ay + by) / 2)
		r[1].Size = UDim2.fromOffset(math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2), 2)
		r[1].Rotation = math.deg(math.atan2(by - ay, bx - ax))
	end
end
map:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutRoutes)
selectedIds = function()
	local ids = {}
	-- (only tanks you actually have out: an empty slot is never 'selected')
	local sq = workspace:FindFirstChild("Squads")
	local f = sq and sq:FindFirstChild(player.Name)
	for i = 1, 6 do if selected[i] and f and f:FindFirstChild("Tank_" .. i) then table.insert(ids, i) end end
	return ids
end
-- a point: right-clicked ground (the tanks go exactly there); nil: a zone picked on the map
local moveMarker
local function order(zone, point)
	if not ZoneMap.CanOrder(zone, "Allied") then
		-- (said out loud, in the order toast - a map click on such a zone used to do nothing at all, 11 Dec. Set
		--  locally: the TargetFeedback handler below shows it in red like the server's refusals)
		local z = D and D.Zones[zone]
		local zn = z and z.name ~= "" and z.name or "that zone"
		player:SetAttribute("TargetFeedback", "Can't reach " .. TextCase.upper(zn) .. ": take a neighbouring zone first.|" .. tostring(os.clock()))
		return false
	end
	if point then
		Command:FireServer("MoveTo", zone, selectedIds(), slowMode and "Slow" or "Normal", point)
		-- a brief ring where they were sent
		if moveMarker then moveMarker:Destroy() end
		local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Shape = Enum.PartType.Cylinder; p.Size = Vector3.new(0.12, 3.2, 3.2); p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(120, 230, 110); p.Transparency = 0.35
		p.CFrame = CFrame.new(point + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)); p.Parent = workspace
		moveMarker = p
		task.spawn(function()
			for k = 1, 20 do task.wait(0.05); if p.Parent then p.Transparency = 0.35 + k * 0.0325; p.Size = Vector3.new(0.12, 3.2 + k * 0.08, 3.2 + k * 0.08) end end
			p:Destroy()
		end)
	else
		Command:FireServer("Order", zone, selectedIds(), slowMode and "Slow" or "Normal")
	end
	-- (read by the tutorial)
	gui:SetAttribute("Orders", (gui:GetAttribute("Orders") or 0) + 1)
	if #selectedIds() > 0 and #selectedIds() < 6 then gui:SetAttribute("SelOrders", (gui:GetAttribute("SelOrders") or 0) + 1) end
	return true
end
local mapRepaint = false
local function paintZones()
	if not D or not zoneFrames or not markers then return end
	for i = 1, ZoneMap.Count do
		if not zoneFrames[i] or not markers[i] then continue end
		local m = ZoneMap.ZoneModel(i)
		local owner = m and m:GetAttribute("Owner") or "Axis"
		local c = m and m:GetAttribute("Capture") or 0
		local front = owner ~= "Allied" and ZoneMap.CanOrder(i, "Allied")
		local col = D.Zones[i].home and COL.Home or owner == "Allied" and COL.Allied or (front and COL.AxisFront or COL.Axis)
		if owner ~= "Allied" and c > 0 then col = col:Lerp(COL.Allied, c * 0.6) end
		for _, f in zoneFrames[i] do f.BackgroundColor3 = col end
		local mk = markers[i]
		mk.Button.BackgroundColor3 = Color3.fromRGB(24, 24, 22)
		mk.Stroke.Color = owner == "Allied" and Color3.fromRGB(120, 230, 110) or (front and Color3.new(1, 1, 1) or Color3.fromRGB(235, 90, 80))
		mk.Stroke.Thickness = front and 3 or 2
		mk.Cap.Text = (owner ~= "Allied" and c > 0.005) and string.format("%d%%", c * 100) or ""
	end
end
-- (re)draw the theatre map for the active area
local function buildMap()
	for _, c in mapConns do c:Disconnect() end
	table.clear(mapConns)
	map:ClearAllChildren()
	arc = Instance.new("UIAspectRatioConstraint"); arc.Parent = map
	D = ZoneMap.Data
	header.Text = "THEATRE MAP — " .. (ZoneMap.Def and ZoneMap.Def.Name or ZoneMap.Area)
	W, H = D.COLS * D.CELL, D.ROWS * D.CELL
	arc.AspectRatio = W / H
	
-- territory raster (run-length rows)
	zoneFrames = {}
	for i = 1, ZoneMap.Count do zoneFrames[i] = {} end
	for r = 1, D.ROWS do
		local row = ZoneMap.Grid[r]
		local c = 1
		while c <= D.COLS do
			local v = row[c]
			local c0 = c
			while c + 1 <= D.COLS and row[c + 1] == v do c += 1 end
			if v > 0 then
				local f = Instance.new("Frame"); f.BorderSizePixel = 0
				f.Position = UDim2.fromScale((c0 - 1) / D.COLS, (r - 1) / D.ROWS)
				f.Size = UDim2.new((c - c0 + 1) / D.COLS, 1, 1 / D.ROWS, 1)
				f.ZIndex = 1; f.BackgroundTransparency = 0.5; f.Parent = map
				table.insert(zoneFrames[v], f)
			end
			c += 1
		end
	end
	-- borders
	local function line(x0, y0, w, h)
		local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.fromRGB(14, 14, 14); f.BackgroundTransparency = 0.15
		f.Position = UDim2.new(x0, 0, y0, 0); f.Size = UDim2.new(w, w == 0 and 2 or 0, h, h == 0 and 2 or 0); f.ZIndex = 3; f.Parent = map
	end
	for c = 1, D.COLS - 1 do
		local r = 1
		while r <= D.ROWS do
			local diff = function(rr) local a, b = ZoneMap.Grid[rr][c], ZoneMap.Grid[rr][c + 1]; return a ~= b and (a > 0 or b > 0) end
			if diff(r) then
				local r0 = r
				while r + 1 <= D.ROWS and diff(r + 1) do r += 1 end
				line(c / D.COLS, (r0 - 1) / D.ROWS, 0, (r - r0 + 1) / D.ROWS)
			end
			r += 1
		end
	end
	for r = 1, D.ROWS - 1 do
		local c = 1
		while c <= D.COLS do
			local diff = function(cc) local a, b = ZoneMap.Grid[r][cc], ZoneMap.Grid[r + 1][cc]; return a ~= b and (a > 0 or b > 0) end
			if diff(c) then
				local c0 = c
				while c + 1 <= D.COLS and diff(c + 1) do c += 1 end
				line((c0 - 1) / D.COLS, r / D.ROWS, (c - c0 + 1) / D.COLS, 0)
			end
			c += 1
		end
	end
	-- buildings
	for _, b in D.Buildings do
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0
		f.Position = toMap(b[1], b[2]); f.Size = UDim2.fromScale(b[3] / W, b[4] / H); f.Rotation = -math.deg(b[5])
		f.BackgroundColor3 = Color3.new(0, 0, 0); f.BackgroundTransparency = 0.8; f.ZIndex = 2; f.Parent = map
	end
	-- routes between neighbouring zones
	routes = {}
	for _, e in D.Adjacent do
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.fromRGB(235, 235, 225); f.BackgroundTransparency = 0.55; f.ZIndex = 4; f.Parent = map
		table.insert(routes, { f, ZoneMap.FlagPos(e[1]), ZoneMap.FlagPos(e[2]) })
	end
	task.defer(layoutRoutes)
	
-- zone markers (clickable)
	markers = {}
	for i, z in D.Zones do
		local b = Instance.new("TextButton"); b.AnchorPoint = Vector2.new(0.5, 0.5); b.Position = toMap(z.x, z.z)
		b.Size = UDim2.fromOffset(z.home and 26 or 18, z.home and 26 or 18); b.Text = ""; b.ZIndex = 6; b.Name = "Marker_" .. z.id; b.Parent = map; corner(b, 99)
		local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.new(1, 1, 1); st.Parent = b
		local name = z.home and TextCase.upper(z.name ~= "" and z.name or "BASE CAMP") or z.name
		local lbl = txt(b, name, UDim2.fromOffset(150, 16), UDim2.new(0.5, -75, 1, 2), 12)
		lbl.ZIndex = 7; lbl.TextStrokeTransparency = 0.25
		local cap = txt(b, "", UDim2.fromOffset(60, 14), UDim2.new(0.5, -30, 0, -16), 11)
		cap.ZIndex = 7; cap.TextStrokeTransparency = 0.25
		b.Activated:Connect(function() order(i) end)
		markers[i] = { Button = b, Stroke = st, Cap = cap, Label = lbl }
	end
	-- zone names must never run into each other or off the edge of the map: once laid out, each label is
	-- kept inside the map and, where it would overlap one already placed, moved above its marker (or nudged sideways)
	-- (laid out again whenever the map is opened or resized: done once while it was hidden, every label
	--  measured 0 wide and none were moved)
	local function layoutLabels()
		if not map.Parent or map.AbsoluteSize.X < 50 then return end
		for _, mk in markers do if mk.Label and mk.Label.Text ~= "" and mk.Label.TextBounds.X < 1 then return end end
		for _, mk in markers do
			if mk.Label then mk.Label.Position = UDim2.new(0.5, -75, 1, 2) end
			if mk.Cap then mk.Cap.Position = UDim2.new(0.5, -30, 0, -16) end
		end
		local mL, mR = map.AbsolutePosition.X, map.AbsolutePosition.X + map.AbsoluteSize.X
		local placed = {}
		local function box(l)
			local w = l.TextBounds.X + 4
			local c = l.AbsolutePosition + l.AbsoluteSize / 2
			return c.X - w / 2, c.Y - 8, c.X + w / 2, c.Y + 8
		end
		local function hits(a1, b1, a2, b2)
			for _, p in placed do if a1 < p[3] and a2 > p[1] and b1 < p[4] and b2 > p[2] then return true end end
			return false
		end
		for _, mk in markers do
			local l = mk.Label
			if not l then continue end
			-- (measured from the marker, not the label: its position was only just reset)
			local bp, bs = mk.Button.AbsolutePosition, mk.Button.AbsoluteSize
			local w = l.TextBounds.X + 4
			local cx, cy = bp.X + bs.X / 2, bp.Y + bs.Y + 2 + l.AbsoluteSize.Y / 2
			local up = -(l.AbsoluteSize.Y + bs.Y + 4)
			local function clampX(x) return math.clamp(x, mL + 2 + w / 2, math.max(mL + 2 + w / 2, mR - 2 - w / 2)) end
			-- every place it could go: under the marker, above it, then nudged either way; the first clear one wins
			-- (at the map's edge, between close markers, a little lower or higher is often the only clear spot;
			--  with none clear it takes the place it overlaps least)
			local function overlap(a1, b1, a2, b2)
				local o = 0
				for _, p in placed do o += math.max(0, math.min(a2, p[3]) - math.max(a1, p[1])) * math.max(0, math.min(b2, p[4]) - math.max(b1, p[2])) end
				return o
			end
			local best, bestO
			for _, dy in { 0, up, 10, 17, up - 10, up - 17 } do
				for _, sx in { 0, 1, -1, 2, -2 } do
					local x = clampX(cx + sx * (w / 2 + 6))
					local y = cy + dy
					local o = overlap(x - w / 2, y - 8, x + w / 2, y + 8)
					if not bestO or o < bestO then best, bestO = { x, dy }, o end
					if o == 0 then break end
				end
				if bestO == 0 then break end
			end
			l.Position = UDim2.new(0.5, -75 + (best[1] - cx), 1, 2 + best[2])
			if best[2] < 0 then mk.Cap.Position = UDim2.new(0.5, -30, 0, -16 - best[2]) end
			local x1, y1, x2, y2 = best[1] - w / 2, cy + best[2] - 8, best[1] + w / 2, cy + best[2] + 8
			table.insert(placed, { x1, y1, x2, y2 })
		end
	end
	local pending = false
	local function relayout()
		if pending then return end
		pending = true
		task.defer(function() task.wait(); pending = false; layoutLabels() end)
	end
	table.insert(mapConns, map:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout))
	table.insert(mapConns, map:GetPropertyChangedSignal("AbsolutePosition"):Connect(relayout))
	-- (and whenever a name's measured width changes - it reads 0 while the map is hidden - or the map opens)
	for _, mk in markers do if mk.Label then table.insert(mapConns, mk.Label:GetPropertyChangedSignal("TextBounds"):Connect(relayout)) end end
	do
		local p = map
		while p and not (p:IsA("GuiObject") and p.Name == "MapPanel") do p = p.Parent end
		if p then table.insert(mapConns, p:GetPropertyChangedSignal("Visible"):Connect(relayout)) end
	end
	relayout()
	youDot = Instance.new("Frame"); youDot.AnchorPoint = Vector2.new(0.5, 0.5); youDot.Size = UDim2.fromOffset(10, 10)
	youDot.BackgroundColor3 = Color3.fromRGB(80, 170, 255); youDot.ZIndex = 9; youDot.Parent = map; corner(youDot, 99)
	unitDots = {}
	for i = 1, 6 do
		local d = Instance.new("TextLabel"); d.AnchorPoint = Vector2.new(0.5, 0.5); d.Size = UDim2.fromOffset(13, 13); d.ZIndex = 9
		d.BackgroundColor3 = Color3.fromRGB(120, 220, 100); d.Text = tostring(i); d.TextSize = 10; d.Font = Enum.Font.GothamBold
		d.TextColor3 = Color3.new(0, 0, 0); d.Parent = map; corner(d, 3)
		unitDots[i] = d
	end
	
for i = 1, ZoneMap.Count do
		local m = ZoneMap.ZoneModel(i)
		if m then
			table.insert(mapConns, m:GetAttributeChangedSignal("Owner"):Connect(paintZones))
			table.insert(mapConns, m:GetAttributeChangedSignal("Capture"):Connect(paintZones))
		end
	end
	
	task.defer(layoutRoutes)
	paintZones()
	-- (the zone models can arrive - or be swapped for this player's copies - after the map is drawn: a map whose
	--  change hooks were made too early never repainted, and showed every point you'd taken as still the enemy's.
	--  It repaints itself every second as well.)
	if not mapRepaint then
		mapRepaint = true
		task.spawn(function()
			while true do
				task.wait(1)
				pcall(paintZones)
			end
		end)
	end
end
buildMap()

-- ---------- my units ----------
local function myFolder() return squadsFolder:FindFirstChild(player.Name) end
local function myUnit(i)
	local f = myFolder()
	return f and f:FindFirstChild("Tank_" .. i)
end
local highlights = {}
local refreshSelection
function refreshSelection()
	for i = 1, 6 do
		local on = selected[i] == true
		cards[i].Stroke.Enabled = on
		cards[i].Button.BackgroundColor3 = on and Color3.fromRGB(104, 98, 36) or Color3.fromRGB(58, 64, 44)
		unitDots[i].BackgroundColor3 = on and COL.Sel or Color3.fromRGB(120, 220, 100)
		local u = myUnit(i)
		local h = highlights[i]
		if on and u then
			if not h or h.Parent ~= u then
				if h then h:Destroy() end
				-- selected: yellow outline only, drawn on top so you can see it through walls and buildings
				h = Instance.new("Highlight"); h.Name = "SelHL"; h.FillTransparency = 1; h.OutlineTransparency = 0
				h.OutlineColor = COL.Sel; h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; h.Adornee = u
				h.Parent = u; highlights[i] = h
				local mh = u:FindFirstChild("MineHL"); if mh then mh.Enabled = false end
			end
		elseif h then
			local mh = h.Parent and h.Parent:FindFirstChild("MineHL"); if mh then mh.Enabled = true end
			h:Destroy(); highlights[i] = nil
		end
	end
	local n = #selectedIds()
	gui:SetAttribute("Selected", n)
	local I = require(Squads:WaitForChild("InputMode"))
	if I.Gamepad() then
		local A, B, X, Y = I.Pad("A"), I.Pad("B"), I.Pad("X"), I.Pad("Y")
		hint.Text = n == 0 and string.format("No tanks selected — D-pad left/right picks a tank, up = all.  (%s) at a tank selects it, (%s) map.", A, Y)
			or string.format("%d tank%s selected — (%s) sends them to the crosshair, (%s) on an enemy targets it, (%s) deselects.", n, n == 1 and "" or "s", X, A, B)
		return
	elseif I.Mode() == "Touch" then
		hint.Text = n == 0 and "No tanks selected — tap a tank (or its card) to select it, or tap MAP to send the platoon."
			or string.format("%d tank%s selected — tap the ground to send them, tap an enemy to target it.", n, n == 1 and "" or "s")
		return
	end
	hint.Text = n == 0 and "No tanks selected — orders go to the whole platoon.  Click a zone on the map [M] or right-click the ground."
		or string.format("%d tank%s selected — right-click the ground to send them, left-click an enemy to target it.", n, n == 1 and "" or "s")
end
refreshSelRef = refreshSelection
local function toggle(i, exclusive)
	if exclusive then local was = selected[i]; table.clear(selected); selected[i] = not was or nil
	else selected[i] = not selected[i] or nil end
	refreshSelection()
end
for i = 1, 6 do cards[i].Button.Activated:Connect(function() toggle(i) end) end
local function selectAll()
	-- every tank you have out (not every slot: with none out it used to say "6 tanks selected")
	local have = {}
	for i = 1, 6 do if myUnit(i) then table.insert(have, i) end end
	local all = #selectedIds() < #have
	table.clear(selected)
	if all then for _, i in have do selected[i] = true end end
	refreshSelection()
end
allBtn.Activated:Connect(function() selectAll() end)
retBtn.Activated:Connect(function() Command:FireServer("Return", selectedIds()) end)
local function togglePanel() panel.Visible = not panel.Visible end
panel:GetPropertyChangedSignal("Visible"):Connect(function() gui:SetAttribute("MapOpen", panel.Visible); if panel.Visible then gui:SetAttribute("MapOpened", true) end end)
mapBtn.Activated:Connect(function() togglePanel() end)
closeBtn.Activated:Connect(function() panel.Visible = false end)
-- an HQ window (inventory, crates, upgrades...) opened while the map is up: the map closes - it sat dimmed
-- underneath and its shade swallowed clicks meant for the window's own close button (playtest, 4 Dec)
task.spawn(function()
	local g = player:WaitForChild("PlayerGui"):WaitForChild("Garage", 60)
	if not g then return end
	g:GetAttributeChangedSignal("Open"):Connect(function()
		if g:GetAttribute("Open") and panel.Visible then panel.Visible = false end
	end)
end)

-- wrecks that can be scrapped carry a small "SCRAP +N" tag when the camera is near; the map's own wrecks in our
-- battle's copy (CollectionService "MapWreck", SessionKit.MapWrecks) a quieter "SALVAGE +N" one, from closer
do
	local tags = {}
	local CS = game:GetService("CollectionService")
	local function candidates()
		local t = {}
		for _, fo in squadsFolder:GetChildren() do for _, x in fo:GetChildren() do table.insert(t, x) end end
		-- (only our battle's copy is in workspace.Areas: SessionView puts everyone else's away)
		local areas = workspace:FindFirstChild("Areas")
		for _, x in CS:GetTagged("MapWreck") do
			if areas and x:IsDescendantOf(areas) then table.insert(t, x) end
		end
		return t
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			local cam = workspace.CurrentCamera
			local seen = {}
			for _, f in candidates() do
				if f:IsA("Model") and f:GetAttribute("ScrapValue") then
					seen[f] = true
					if not tags[f] then
						-- the tag is a button: click / tap it (or point the crosshair and press A) to send the recovery vehicle
						local adorn = f.PrimaryPart or f:FindFirstChildWhichIsA("BasePart", true)
						local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(124, 24); bb.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
						bb.AlwaysOnTop = true; bb.MaxDistance = f:GetAttribute("Salvage") and 110 or 160; bb.Adornee = adorn; bb.Active = true
						local l = Instance.new("TextButton"); l.Size = UDim2.fromScale(1, 1); l.BackgroundColor3 = Color3.fromRGB(30, 26, 18); l.BackgroundTransparency = 0.25
						l.TextColor3 = Color3.fromRGB(240, 200, 90); l.Font = Enum.Font.GothamBold; l.TextSize = 12; l.AutoButtonColor = true
						l.Text = ""; l.Parent = bb; corner(l, 4)
						l.Activated:Connect(function() local a = bb.Adornee; if a and a.Parent then Command:FireServer("Scrap", selectedIds(), a) end end)
						bb.Parent = gui; tags[f] = bb
					elseif not tags[f].Adornee then
						-- (a map wreck's parts may still have been on their way to this client when its tag was made)
						tags[f].Adornee = f.PrimaryPart or f:FindFirstChildWhichIsA("BasePart", true)
					end
					local l = tags[f]:FindFirstChildWhichIsA("TextButton")
					if l then
						local q = f:GetAttribute("Recovering")
						local sv = f:GetAttribute("ScrapValue") or 0
						local sal = f:GetAttribute("Salvage")
						local want = q and "RECOVERY QUEUED" or (sv > 0 and ((sal and "SALVAGE  +" or "RECOVER  +") .. sv) or "CLEAR WRECK")
						if l.Text ~= want then
							l.Text = want; l.TextColor3 = q and Color3.fromRGB(140, 210, 255) or (sal and Color3.fromRGB(190, 182, 160) or Color3.fromRGB(240, 200, 90))
							if sal then l.BackgroundTransparency = 0.45; l.TextSize = 11 end
						end
					end
				end
			end
			for f, bb in tags do if not seen[f] or not f.Parent then bb:Destroy(); tags[f] = nil end end
		end
	end)
end
-- the server answers a target order (engaging / no line of sight)
player:GetAttributeChangedSignal("TargetFeedback"):Connect(function()
	local v = player:GetAttribute("TargetFeedback")
	if typeof(v) ~= "string" then return end
	local msg = v:match("^(.-)|") or v
	hint.Text = msg
	local bad = msg:find("No line") or msg:find("No smoke") or msg:find("Out of smoke") or msg:find("Can't lay") or msg:find("Can't reach")
	hint.TextColor3 = bad and Color3.fromRGB(255, 120, 100) or Color3.fromRGB(150, 240, 130)
	task.delay(2.5, function() if hint.Text == msg then hint.TextColor3 = COL.Text; refreshSelection() end end)
end)
local KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6 }
local Input = require(Squads:WaitForChild("InputMode"))
-- button labels follow the device in use
local function relabel()
	local pad = Input.Gamepad()
	allBtn.Text = "ALL\n" .. (pad and "[D-Up]" or Input.Hint("`"))
	mapBtn.Text = "MAP\n" .. Input.Hint("M", "Y")
	retBtn.Text = pad and "RETURN\n[D-Down]" or "RETURN\nto camp"
	smokeBtn:SetAttribute("Hint", Input.Hint("X", "LT"))
	refreshAuto()
	refreshSlow()
	refreshSelection()
end
Input.Changed:Connect(relabel)
task.defer(relabel)
-- the SMOKE button: how many smoke shots the selection (or the whole platoon) has left
task.spawn(function()
	while true do
		local ids = selectedIds()
		if #ids == 0 then for i = 1, 6 do table.insert(ids, i) end end
		local left, fitted = 0, false
		for _, i in ids do
			local m = myUnit(i)
			if m and m:GetAttribute("SmokeKind") and not m:GetAttribute("Destroyed") then fitted = true; left += m:GetAttribute("SmokeLeft") or 0 end
		end
		local h = smokeBtn:GetAttribute("Hint") or "[X]"
		smokeBtn.Text = fitted and ("SMOKE " .. left .. "\n" .. h) or ("SMOKE\n" .. (h ~= "" and h or "-"))
		smokeBtn.BackgroundColor3 = (fitted and left > 0) and Color3.fromRGB(96, 98, 104) or Color3.fromRGB(46, 46, 48)
		smokeBtn.TextColor3 = (fitted and left > 0) and COL.Text or Color3.fromRGB(140, 140, 136)
		task.wait(0.4)
	end
end)
-- phones / tablets: there's no right-click, so a tap does it all - a tap on one of your tanks selects it,
-- on an enemy targets it, and on open ground sends the selected tanks there
-- left-click (or controller A at the crosshair): pick one of your tanks, or target / scrap with the selected ones
local function worldClick(ray, additive)
	-- click a tank in the world
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { myFolder() or squadsFolder }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, rp)
	local ownHit = false
	if hit then
		local m = hit.Instance:FindFirstAncestorWhichIsA("Model")
		while m and not m:GetAttribute("Index") do m = m.Parent and m.Parent:FindFirstAncestorWhichIsA("Model") end
		-- (one of yours knocked out: nothing to select - the click goes on through it, so an enemy wreck lying
		-- under or behind it can still be clicked for recovery)
		if m and m:GetAttribute("Owner") == player.UserId and m:GetAttribute("State") ~= "Destroyed" then
			ownHit = true
			toggle(m:GetAttribute("Index"), not additive)
		end
	end
	-- tanks selected + click an enemy: they target it (the server checks each tank's line of sight)
	-- tanks selected + click a wreck: the one alongside it strips it for Supplies
	if not ownHit then
		local ep = RaycastParams.new(); ep.FilterType = Enum.RaycastFilterType.Exclude
		local skip = { myFolder() or squadsFolder, player.Character }
		ep.FilterDescendantsInstances = skip
		local eh
		for _ = 1, 6 do
			eh = workspace:Raycast(ray.Origin, ray.Direction * 800, ep)
			if not eh or eh.Instance.Transparency < 0.95 or eh.Instance == workspace.Terrain then break end
			table.insert(skip, eh.Instance); ep.FilterDescendantsInstances = skip
		end
		if eh then
			local tm, m = nil, eh.Instance:FindFirstAncestorWhichIsA("Model")
			while m do
				if m:FindFirstChildOfClass("Humanoid") or m:GetAttribute("Health") ~= nil or m:GetAttribute("TankId") or m:GetAttribute("ScrapValue") then tm = m end
				m = m.Parent and m.Parent:FindFirstAncestorWhichIsA("Model")
			end
			local nsel = #selectedIds()
			if tm and tm:GetAttribute("ScrapValue") then
				-- a wreck: the recovery vehicle goes out for it (no tank needs to be selected or nearby)
				Command:FireServer("Scrap", selectedIds(), eh.Instance)
			elseif nsel > 0 and tm and not tm:GetAttribute("Destroyed") and not Players:GetPlayerFromCharacter(tm) then
				Command:FireServer("Target", selectedIds(), eh.Instance)
				local h = Instance.new("Highlight"); h.FillTransparency = 0.7; h.FillColor = Color3.fromRGB(230, 60, 50)
				h.OutlineColor = Color3.fromRGB(255, 90, 70); h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; h.Adornee = tm; h.Parent = gui
				task.delay(1.2, function() h:Destroy() end)
			end
			return tm ~= nil
		end
	end
	return ownHit
end
-- right-click (or controller X at the crosshair): send the selection to that spot
local function groundOrder(ray)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { squadsFolder, player.Character }
	rp.FilterDescendantsInstances = skip
	-- the point on the ground under the cursor: look through invisible volumes (zone areas, triggers)
	local hit
	for _ = 1, 8 do
		hit = workspace:Raycast(ray.Origin, ray.Direction * 800, rp)
		if not hit or (hit.Instance.Transparency < 0.95 and hit.Instance.CanCollide) or hit.Instance == workspace.Terrain then break end
		table.insert(skip, hit.Instance); rp.FilterDescendantsInstances = skip
	end
	if hit then
		local z = ZoneMap.ZoneAt(hit.Position)
		if z > 0 then
			order(z, hit.Position)   -- (a zone that can't be ordered yet: order() says so in the toast)
		end
	end
end
-- controller: step through your fielded tanks one at a time
local function cycle(dir)
	local alive = {}
	for i = 1, 6 do if myUnit(i) then table.insert(alive, i) end end
	if #alive == 0 then return end
	local cur = selectedIds()[1]
	local k = table.find(alive, cur or -1)
	k = k and ((k - 1 + dir) % #alive + 1) or (dir > 0 and 1 or #alive)
	table.clear(selected); selected[alive[k] ] = true
	refreshSelection()
end
-- DRIVE: climb into the selected tank (first one selected), or the nearest of yours, and drive it yourself (TankDriver)
local function driveNow()
	local pick = selectedIds()[1]
	if not (pick and myUnit(pick) and myUnit(pick):GetAttribute("State") ~= "Destroyed") then
		pick = nil
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local from = hrp and hrp.Position or workspace.CurrentCamera.CFrame.Position
		local bd
		for i = 1, 6 do
			local u = myUnit(i)
			if u and u.PrimaryPart and u:GetAttribute("State") ~= "Destroyed" and (u:GetAttribute("Health") or 1) > 0 then
				local d = (u.PrimaryPart.Position - from).Magnitude
				if not bd or d < bd then pick, bd = i, d end
			end
		end
	end
	if pick then Ctx.DriveRequested(); Command:FireServer("Drive", pick) else hint.Text = "No tank fit to drive." end
end
local driveBtn = mkBtn("DRIVE\n[F]", 70, Color3.fromRGB(96, 74, 40)); driveBtn.Name = "DriveButton"; driveBtn.LayoutOrder = 14
-- the bar's two sizes: full (mouse and keyboard on a big screen) and compact (a controller - console or a pad on
-- PC - or a phone / small window): narrower cards with just the name and health, command buttons with one short
-- word and the key under it; the hint line above it stays (round 4). The bar fits itself round whatever's in it.
local CompactInput = require(Squads:WaitForChild("InputMode"))
local function fitBar()
	-- (from the buttons' own widths: the on-screen size is distorted by any phone scaling)
	local w, n = 0, 0
	for _, c in bar:GetChildren() do if c:IsA("GuiObject") and c.Visible then w += c.Size.X.Offset; n += 1 end end
	bar.Size = UDim2.fromOffset(math.max(200, w + math.max(0, n - 1) * layout.Padding.Offset + 16), compactBar and 46 or 64)
end
-- (cards come and go as tanks are fielded: the bar follows)
for _, c in cards do c.Button:GetPropertyChangedSignal("Visible"):Connect(function() task.defer(fitBar) end) end
local function applyCompact()
	local want = CompactInput.Mode() ~= "KeyboardMouse" or player:GetAttribute("SmallScreen") == true
	local changedMode = want ~= compactBar
	compactBar = want
	for _, b in bar:GetChildren() do
		if b:IsA("TextButton") then
			if b.Name:match("^Card%d") then
				b.Size = compactBar and UDim2.fromOffset(52, 40) or UDim2.fromOffset(66, 52)
				for _, c in cards do if c.Button == b then c.State.Visible = not compactBar; c.Name.Position = compactBar and UDim2.fromOffset(3, 8) or UDim2.fromOffset(3, 5) end end
			else
				b.Size = compactBar and UDim2.fromOffset(54, 40) or UDim2.fromOffset(70, 52)
				b.TextSize = compactBar and 11 or (b == autoBtn and 12 or 13)
				if changedMode then
					local raw = b:GetAttribute("RawText")
					b:SetAttribute("Compacted", nil)
					if raw then b.Text = raw .. " "; b.Text = raw end      -- (re-run the label for the new mode)
				end
			end
		end
	end
	-- (the hint line stays on the compact bar too - it carries AUTO's status, and phone players never saw it;
	--  MobileLayout sizes it above the bar on small screens. First Fight round 4, owner 6 Dec 2026. Still hidden
	--  while driving, as onDriving below)
	hint.Visible = player:GetAttribute("Driving") == nil
	fitBar()
end
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitBar)
CompactInput.Changed:Connect(function() task.defer(applyCompact) end)
player:GetAttributeChangedSignal("SmallScreen"):Connect(function() task.defer(applyCompact) end)
task.defer(applyCompact)
driveBtn.Activated:Connect(driveNow)
-- (key hint for the device in hand: [F] on a keyboard, hold Y / Triangle on a controller, none on a phone)
local function refreshDriveBtn()
	local h = AutoInput.Hint("F", "Y")
	driveBtn.Text = "DRIVE" .. (h ~= "" and ("\n" .. (AutoInput.Gamepad() and "hold " or "") .. h) or "")
end
refreshDriveBtn()
AutoInput.Changed:Connect(refreshDriveBtn)
-- while you're in a tank the order bar steps aside (TankDriver has the controls)
local function onDriving()
	local d = player:GetAttribute("Driving") ~= nil
	bar.Visible = not d; hint.Visible = not d
	if d then panel.Visible = false end
end
player:GetAttributeChangedSignal("Driving"):Connect(onDriving)
onDriving()
local rmbDown
local yDown
UIS.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.ButtonY and yDown then
		local short = os.clock() - yDown < 0.45
		yDown = nil
		if short and not player:GetAttribute("Driving") then togglePanel() end
	end
end)
UIS.InputBegan:Connect(function(input, gp)
	if player:GetAttribute("Driving") then return end
	-- controller
	if Input.IsPad(input) then
		local kc = input.KeyCode
		-- (still the tank's for a moment after leaving it: RT pressed to fire as the tank was lost used to toggle AUTO)
		if Ctx.Driving() then return end
		if kc == Enum.KeyCode.ButtonB and panel.Visible then panel.Visible = false return end
		if gp then return end
		-- the platoon's buttons only while commanding: support aiming and open menus own the pad (Y still closes the map)
		local ctx = Ctx.Get()
		if ctx ~= "Commanding" and not (kc == Enum.KeyCode.ButtonY and panel.Visible and ctx == "Menu") then return end
		local busy = player:GetAttribute("Targeting") or game:GetService("GamepadService").GamepadCursorEnabled
		-- Y: tap for the map, hold to climb into a tank and drive it (TankDriver)
		if kc == Enum.KeyCode.ButtonY then
			local t0 = os.clock()
			yDown = t0
			task.delay(0.45, function()
				if yDown == t0 and UIS:IsGamepadButtonDown(input.UserInputType, Enum.KeyCode.ButtonY) then yDown = nil; driveNow() end
			end)
		elseif kc == Enum.KeyCode.DPadRight then cycle(1)
		elseif kc == Enum.KeyCode.DPadLeft then cycle(-1)
		elseif kc == Enum.KeyCode.DPadUp then selectAll()
		elseif kc == Enum.KeyCode.DPadDown then Command:FireServer("Return", selectedIds())
		elseif kc == Enum.KeyCode.ButtonL3 then toggleSlow()
		elseif kc == Enum.KeyCode.ButtonR2 then toggleAuto()
		elseif kc == Enum.KeyCode.ButtonL2 then smokeNow()
		elseif kc == Enum.KeyCode.ButtonB then if #selectedIds() > 0 then table.clear(selected); refreshSelection() end
		elseif kc == Enum.KeyCode.ButtonA and not busy then worldClick(Input.Ray(), false)
		elseif kc == Enum.KeyCode.ButtonX and not busy then
			if os.clock() - (player:GetAttribute("TargetingEnded") or 0) > 0.4 then groundOrder(Input.Ray()) end
		end
		return
	end
	-- (Escape closes the theatre map; it arrives game-processed, so before that test)
	if input.KeyCode == Enum.KeyCode.Escape and panel.Visible then panel.Visible = false return end
	if gp then return end
	if input.KeyCode == Enum.KeyCode.F then driveNow()
	elseif input.KeyCode == Enum.KeyCode.M then togglePanel()
	elseif input.KeyCode == Enum.KeyCode.Backquote then selectAll()
	elseif input.KeyCode == Enum.KeyCode.Z then toggleSlow()
	elseif input.KeyCode == Enum.KeyCode.K then toggleAuto()
	elseif input.KeyCode == Enum.KeyCode.X then smokeNow()
	elseif KEYS[input.KeyCode] then toggle(KEYS[input.KeyCode])
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not player:GetAttribute("Targeting") then
		-- (input positions don't include the top-bar inset: ScreenPointToRay accounts for it, ViewportPointToRay doesn't)
		local cam = workspace.CurrentCamera
		worldClick(cam:ScreenPointToRay(input.Position.X, input.Position.Y), UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift))
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		rmbDown = { t = os.clock(), p = input.Position }
	end
end)
UIS.InputEnded:Connect(function(input, gp)
	if input.UserInputType ~= Enum.UserInputType.MouseButton2 or not rmbDown then return end
	if player:GetAttribute("Driving") then rmbDown = nil return end
	-- (right-click cancels support targeting; it isn't a move order then)
	if player:GetAttribute("Targeting") or os.clock() - (player:GetAttribute("TargetingEnded") or 0) < 0.4 then rmbDown = nil return end
	local quick = os.clock() - rmbDown.t < 0.3 and (input.Position - rmbDown.p).Magnitude < 6
	rmbDown = nil
	if not quick or gp then return end
	groundOrder(workspace.CurrentCamera:ScreenPointToRay(input.Position.X, input.Position.Y))
end)

local tapWorld
UIS.TouchTapInWorld:Connect(function(pos, processed)
	if processed or player:GetAttribute("Targeting") or player:GetAttribute("Driving") then return end
	local ray = workspace.CurrentCamera:ScreenPointToRay(pos.X, pos.Y)
	if worldClick(ray, true) then return end
	if #selectedIds() > 0 then groundOrder(ray) end
end)

-- ---------- status / per-frame ----------
local wasAwaiting = false
local function status()
	local awaiting, parts = 0, {}
	local fielded = 0
	for i = 1, 6 do if myUnit(i) then fielded = i end end
	for i = 1, 6 do
		local u = myUnit(i)
		cards[i].Button.Visible = u ~= nil
		if not u and selected[i] then selected[i] = nil end
		cards[i].Name.Text = ((u and u:GetAttribute("Short")) or "Tank") .. " #" .. i
		local s = u and u:GetAttribute("State") or ""
		local zName = ""
		if u and u.PrimaryPart and (s == "Moving" or s == "Holding") then
			local z = ZoneMap.ZoneAt(u.PrimaryPart.Position)
			zName = z > 0 and (D.Zones[z].name ~= "" and D.Zones[z].name or "") or ""
		end
		local hp = u and (u:GetAttribute("Health") or 100) or 0
		cards[i].Health.Size = UDim2.fromScale(math.clamp(hp / (u and u:GetAttribute("MaxHealth") or 100), 0, 1), 1)
		cards[i].Health.BackgroundColor3 = hp / (u and u:GetAttribute("MaxHealth") or 100) > 0.6 and Color3.fromRGB(110, 210, 90) or hp / (u and u:GetAttribute("MaxHealth") or 100) > 0.3 and Color3.fromRGB(230, 190, 60) or Color3.fromRGB(230, 70, 50)
		local extra = (u and u:GetAttribute("Immobile")) and " · tracks!" or ((u and u:GetAttribute("Safe")) and " · safe" or "")
		local stTxt = (s == "Moving" and u and u:GetAttribute("Slow")) and "Slow adv." or (STATE_TEXT[s] or s)
		local ko = "KNOCKED OUT"
		local ru = u and u:GetAttribute("RepairUntil")
		if s == "Destroyed" and ru then ko = "REPAIR " .. math.max(0, math.ceil(ru - workspace:GetServerTimeNow())) .. "s" end
		-- loaded shell (HE / APHE / APCR...) while it's engaging
		local sh = u and u:GetAttribute("Shell")
		if sh and s ~= "Destroyed" and s ~= "InCamp" and s ~= "Following" then extra = " · " .. sh .. extra end
		-- the crew, once it's lost men: how many are left and the most important job nobody is doing
		local cr, cm = u and u:GetAttribute("Crew"), u and u:GetAttribute("CrewMax")
		if cr and cm and cr < cm and s ~= "Destroyed" then
			local miss = u:GetAttribute("CrewMiss")
			local first = miss and miss:split(",")[1]
			-- (short: the card is narrow - "crew 3/4 no gunner" shrank to nothing)
			extra ..= " · " .. cr .. "/" .. cm .. (first and (" no " .. first:sub(1, 1):upper() .. first:sub(2):lower()) or " crew")
		end
		cards[i].State.Text = (s == "Destroyed" and ko or stTxt) .. extra

		cards[i].Button.BackgroundColor3 = s == "Destroyed" and Color3.fromRGB(70, 30, 28) or (selected[i] and Color3.fromRGB(104, 98, 36) or Color3.fromRGB(58, 64, 44))
		if s == "AtRally" then awaiting += 1 end
	end
	sub.Text = "Red = enemy held · bright red = front line you can attack · green = ours. Lines are routes between zones."
	-- (the map no longer pops open by itself when tanks reach the rally point — press M when you want it)
	wasAwaiting = awaiting > 0
end
player:GetAttributeChangedSignal("SquadSummary"):Connect(status)

-- turret idle animation for every tank in the game
local anim = {}
local last = os.clock()
local frameN = 0
RunService.RenderStepped:Connect(function()
	local now = os.clock(); local dt = math.min(now - last, 0.1); last = now
	frameN += 1
	local cam = workspace.CurrentCamera
	local cp = cam and cam.CFrame.Position or Vector3.zero
	for _, sq in squadsFolder:GetChildren() do
		for _, u in sq:GetChildren() do
			-- (each tank's joints are found once and kept; a model without a turret is looked at again now and then)
			local a = anim[u]
			if a and a.None then
				if now < a.Retry then continue end
				anim[u] = nil; a = nil
			end
			if not a then
				local root = u:FindFirstChild("Root")
				local tm = root and root:FindFirstChild("TurretMotor")
				local tb = u:FindFirstChild("Turret") and u.Turret:FindFirstChild("TurretBase")
				local gm = tb and tb:FindFirstChild("GunMotor")
				if not (tm and gm) then anim[u] = { None = true, Retry = now + 2 }; continue end
				a = { Root = root, TM = tm, GM = gm, C0 = tm.C0, G0 = gm.C0, Yaw = 0, Pitch = 0, Phase = math.random(0, 3), WY = nil, WP = nil, WR = nil }
				-- a launcher rack on its own pitch joint (TankRig RackMotor: the Calliope's rack tilts with its 75 mm) and the
				-- link arms between gun and rack (RackLink: swung so both ends stay on)
				local rm = tb:FindFirstChild("RackMotor")
				if rm then
					a.RM = rm; a.R0 = rm.C0; a.RF = rm:GetAttribute("Follow") or 1
					a.Links = {}
					for _, l in tb:GetChildren() do
						if l.Name == "RackLink" and l:IsA("Motor6D") and l:GetAttribute("RackEnd") then
							table.insert(a.Links, { J = l, L0 = l.C0, AR = l:GetAttribute("RackEnd"), AG = l:GetAttribute("GunEnd"), GP = l:GetAttribute("GunPivot") })
						end
					end
				end
				anim[u] = a
				u.Destroying:Connect(function() anim[u] = nil end)
			end
			local tm, gm = a.TM, a.GM
			if not (tm.Parent and gm.Parent) then anim[u] = nil; continue end
			-- far from the camera, a turret's slow swing only needs a quarter of the frames
			local far = (a.Root.Position - cp).Magnitude > 220
			if far and (frameN + a.Phase) % 4 ~= 0 then continue end
			local step = far and math.min(dt * 4, 0.25) or dt
			local ty, gp = math.rad(u:GetAttribute("TY") or 0), math.rad(u:GetAttribute("GP") or 0)
			local dy = (ty - a.Yaw + math.pi) % (2 * math.pi) - math.pi
			-- (the tank you're driving yourself follows the server's lay closely: your sight is on that gun)
			local fk = u:GetAttribute("Driven") and 30 or 9
			a.Yaw += dy * math.min(1, step * fk)
			a.Pitch += (gp - a.Pitch) * math.min(1, step * fk)
			local rec = 0
			local rt = u:GetAttribute("RecoilT")
			if rt then
				local t = now - rt
				if t < 0.8 then rec = 0.6 * math.min(1, t / 0.03) * math.exp(-t * 6) end
			end
			-- (only write the joints when something actually moved: a joint write re-solves the whole model)
			if a.WY == nil or math.abs(a.Yaw - a.WY) > 1e-4 then tm.C0 = a.C0 * CFrame.Angles(0, a.Yaw, 0); a.WY = a.Yaw end
			if a.WP == nil or math.abs(a.Pitch - a.WP) > 1e-4 or rec ~= a.WR then
				gm.C0 = a.G0 * CFrame.Angles(a.Pitch, 0, 0) * CFrame.new(0, 0, rec); a.WP = a.Pitch; a.WR = rec
				if a.RM and a.RM.Parent then
					local rp = a.Pitch * a.RF
					local rot = CFrame.Angles(rp, 0, 0)
					a.RM.C0 = a.R0 * rot
					-- (in the rack joint's rest frame: the rack end turns about the rack's pins, the gun end about the trunnion)
					for _, k in a.Links do
						local ar = rot * k.AR
						local ag = k.GP + CFrame.Angles(a.Pitch, 0, 0) * (k.AG - k.GP)
						local d0, d1 = k.AG - k.AR, ag - ar
						local phi = math.atan2(d1.Y, -d1.Z) - math.atan2(d0.Y, -d0.Z)
						k.J.C0 = k.L0 * CFrame.new(ar) * CFrame.Angles(phi, 0, 0) * CFrame.new(-k.AR)
					end
				end
			end
		end
	end
	if panel.Visible then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then youDot.Position = toMap(hrp.Position.X, hrp.Position.Z) end
		for i = 1, 6 do
			local u = myUnit(i)
			unitDots[i].Visible = u ~= nil and u.PrimaryPart ~= nil
			if u and u.PrimaryPart then unitDots[i].Position = toMap(u.PrimaryPart.Position.X, u.PrimaryPart.Position.Z) end
		end
		local seenO = {}
		for _, f in squadsFolder:GetChildren() do
			local owner = Players:FindFirstChild(f.Name)
			if owner and (owner ~= player or (RunService:IsStudio() and workspace:GetAttribute("AllyMarksTest"))) then
				local col = owner:GetAttribute("SquadColor") or Color3.fromRGB(255, 150, 40)
				for _, u in f:GetChildren() do
					if u:IsA("Model") and u.PrimaryPart and not u:GetAttribute("Destroyed") and (u:GetAttribute("Health") or 1) > 0 then
						seenO[u] = true
						local d = otherDots[u]
						if not (d and d.Parent) then
							d = Instance.new("Frame"); d.Name = "AllyDot"; d.AnchorPoint = Vector2.new(0.5, 0.5); d.Size = UDim2.fromOffset(9, 9)
							d.Rotation = 45; d.BorderSizePixel = 0; d.ZIndex = 8; d.Parent = map
							local st = Instance.new("UIStroke"); st.Thickness = 1; st.Color = Color3.new(0, 0, 0); st.Parent = d
							otherDots[u] = d
						end
						d.BackgroundColor3 = col
						d.Position = toMap(u.PrimaryPart.Position.X, u.PrimaryPart.Position.Z)
					end
				end
			end
		end
		for u, d in otherDots do if not seenO[u] then d:Destroy(); otherDots[u] = nil end end
	end
end)
task.spawn(function()
	while true do status(); task.wait(0.5) end
end)
ZoneMap.Changed:Connect(function()
	panel.Visible = false
	table.clear(selected)
	buildMap()
	refreshSelection()
end)
refreshSelection()

-- ---------- FOV / watch sector of selected tanks ----------
local fovFolder = Instance.new("Folder"); fovFolder.Name = "FOV"; fovFolder.Parent = workspace
local fovParts = {}
local function seg(key)
	local p = fovParts[key]
	if not p then
		p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = Enum.Material.Neon; p.Color = Color3.fromRGB(255, 214, 70); p.Transparency = 0.55; p.Parent = fovFolder
		fovParts[key] = p
	end
	p.Parent = fovFolder
	return p
end
local function line(key, a: Vector3, b: Vector3, w)
	local p = seg(key)
	local len = (b - a).Magnitude
	p.Size = Vector3.new(w or 0.12, 0.05, len); p.CFrame = CFrame.lookAt((a + b) / 2, b)
end
local RANGE = 40
RunService.RenderStepped:Connect(function()
	local used = {}
	for i = 1, 6 do
		local u = selected[i] and myUnit(i)
		if u and u.PrimaryPart and not u:GetAttribute("Destroyed") then
			local c, w = math.rad(u:GetAttribute("SecC") or 0), math.rad(u:GetAttribute("SecW") or 30)
			local o = u.PrimaryPart.Position + Vector3.new(0, 0.35, 0)
			local function pt(ang) return o + Vector3.new(-math.sin(ang), 0, -math.cos(ang)) * RANGE end
			line(i .. "L", o, pt(c - w)); used[i .. "L"] = true
			line(i .. "R", o, pt(c + w)); used[i .. "R"] = true
			local N = 8
			for k = 0, N - 1 do
				local a0, a1 = c - w + 2 * w * k / N, c - w + 2 * w * (k + 1) / N
				line(i .. "A" .. k, pt(a0), pt(a1), 0.1); used[i .. "A" .. k] = true
			end
			-- where the gun is pointing right now
			local ty = math.rad(u:GetAttribute("TY") or 0)
			local _, hy = u.PrimaryPart.CFrame:ToOrientation()
			local g = hy + ty
			local gl = seg(i .. "G"); used[i .. "G"] = true
			gl.Color = Color3.fromRGB(255, 120, 80)
			line(i .. "G", o, o + Vector3.new(-math.sin(g), 0, -math.cos(g)) * RANGE * 0.6, 0.08)
			-- the commander's all-round view (Tank Commander upgrade): a dashed ring, to scale with the sector
			local cr = u:GetAttribute("CmdR") or 0
			if cr > 0 then
				local R, M = RANGE * cr, 24
				for k = 0, M - 1, 1 do
					local a0, a1 = 2 * math.pi * k / M, 2 * math.pi * (k + 0.6) / M
					local key = i .. "C" .. k
					local sp = seg(key); sp.Color = Color3.fromRGB(120, 210, 255); used[key] = true
					line(key, o + Vector3.new(-math.sin(a0), 0, -math.cos(a0)) * R, o + Vector3.new(-math.sin(a1), 0, -math.cos(a1)) * R, 0.14)
				end
			end
		end
	end
	for k, p in fovParts do if not used[k] then p.Parent = nil end end
end)

-- ---------- spotted enemies get a marker ----------
local enemies = workspace:WaitForChild("Enemies", 30)
local marks = {}
task.spawn(function()
	while enemies do
		local now = workspace:GetServerTimeNow()
		for _, m in enemies:GetChildren() do
			local t = m:GetAttribute("SpottedAt")
			local hum = m:FindFirstChildOfClass("Humanoid")
			local show = t and now - t < 3 and hum and hum.Health > 0
			local mk = marks[m]
			if show and not mk then
				local head = m:FindFirstChild("Head")
				if head then
					mk = Instance.new("BillboardGui"); mk.Size = UDim2.fromOffset(18, 18); mk.StudsOffset = Vector3.new(0, 1.6, 0)
					mk.AlwaysOnTop = true; mk.MaxDistance = 200; mk.Adornee = head
					local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.fromScale(1, 1); l.Text = m:GetAttribute("Role") == "AT" and "◆" or "▼"
					l.TextColor3 = m:GetAttribute("Role") == "AT" and Color3.fromRGB(255, 140, 40) or Color3.fromRGB(235, 60, 50); l.TextScaled = true; l.Font = Enum.Font.GothamBlack
					l.TextStrokeTransparency = 0.3; l.Parent = mk
					mk.Parent = player:WaitForChild("PlayerGui")
					marks[m] = mk
				end
			elseif not show and mk then
				mk:Destroy(); marks[m] = nil
			end
		end
		for m, mk in marks do if not m.Parent then mk:Destroy(); marks[m] = nil end end
		task.wait(0.25)
	end
end)

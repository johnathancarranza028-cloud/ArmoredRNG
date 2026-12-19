--[[
	Tutorial — step-by-step coach for the first area (AreaDefs: Tutorial = true). Each step waits for the
	player to actually do the thing, and SHOWS where to do it:
	  • the button to press glows gold with a bouncing arrow over it (and the key to press is shown big)
	  • places to go get a beacon: a light pillar, a pulsing ring and a label with the distance, plus a trail
	    of chevrons on the ground from you to it; when it's off-screen an arrow at the screen edge points to it
	  • the enemy to kill is outlined in red
	  • a progress bar, and a tick + chime when a step is done
	The panel can be hidden with H (the pointers stay).
]]
local Players = game:GetService("Players")
local TextCase = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("TextCase"))   -- UTF-8-aware upper (accented place names)
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local player = Players.LocalPlayer
local Squads = game.ReplicatedStorage:WaitForChild("Squads")
local ZoneMap = require(Squads:WaitForChild("ZoneMap"))
local pg = player:WaitForChild("PlayerGui")
local ui = pg:WaitForChild("SquadMap", 30)
local Input = require(Squads:WaitForChild("InputMode"))

local GOLD = Color3.fromRGB(255, 206, 70)
local RED = Color3.fromRGB(255, 70, 60)
local function corner(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = o end

-- ---------------- panel ----------------
local gui = Instance.new("ScreenGui"); gui.Name = "Tutorial"; gui.ResetOnSpawn = false; gui.DisplayOrder = 61; gui.IgnoreGuiInset = true; gui.Parent = pg
-- (top-left, just under Roblox's own buttons and ABOVE the HQ menu dock, so it never covers the buttons it points at)
local box = Instance.new("Frame"); box.Position = UDim2.new(0, 12, 0, 62); box.Size = UDim2.fromOffset(430, 172)
box.BackgroundColor3 = Color3.fromRGB(26, 30, 24); box.BackgroundTransparency = 0.08; box.Visible = false; box.Parent = gui; corner(box, 8)
local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(214, 190, 110); st.Thickness = 1.5; st.Parent = box
local function lbl(parent, size, pos, font, ts, col)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = size; t.Position = pos; t.Font = font; t.TextSize = ts
	t.TextColor3 = col; t.TextXAlignment = Enum.TextXAlignment.Left; t.TextYAlignment = Enum.TextYAlignment.Top; t.TextWrapped = true; t.Parent = parent
	return t
end
local stepNo = lbl(box, UDim2.fromOffset(120, 16), UDim2.fromOffset(14, 10), Enum.Font.GothamBold, 11, Color3.fromRGB(170, 166, 150))
local head = lbl(box, UDim2.new(1, -28, 0, 22), UDim2.fromOffset(14, 26), Enum.Font.GothamBlack, 17, Color3.fromRGB(240, 214, 130))
local body = lbl(box, UDim2.new(1, -28, 0, 32), UDim2.fromOffset(14, 50), Enum.Font.Gotham, 13, Color3.fromRGB(232, 228, 210))
-- the thing to do, set apart: an arrow, the action in bold, and key caps
local doRow = Instance.new("Frame"); doRow.Size = UDim2.new(1, -20, 0, 44); doRow.Position = UDim2.fromOffset(10, 84)
doRow.BackgroundColor3 = Color3.fromRGB(64, 56, 26); doRow.BackgroundTransparency = 0.2; doRow.Parent = box; corner(doRow, 6)
local doStroke = Instance.new("UIStroke"); doStroke.Color = GOLD; doStroke.Thickness = 1.5; doStroke.Parent = doRow
local doArrow = lbl(doRow, UDim2.fromOffset(22, 44), UDim2.fromOffset(8, 0), Enum.Font.GothamBlack, 18, GOLD); doArrow.Text = "▶"; doArrow.TextYAlignment = Enum.TextYAlignment.Center
local doText = lbl(doRow, UDim2.new(1, -40, 1, 0), UDim2.fromOffset(32, 0), Enum.Font.GothamBold, 16, Color3.fromRGB(255, 240, 200)); doText.TextYAlignment = Enum.TextYAlignment.Center
-- (simpler: just the step's name, the one thing to do, and its key - the explanation line is gone)
body.Visible = false
doRow.Position = UDim2.fromOffset(10, 52)
box.Size = UDim2.fromOffset(400, 140)
local keys = Instance.new("Frame"); keys.BackgroundTransparency = 1; keys.Size = UDim2.new(1, -28, 0, 30); keys.Position = UDim2.new(0, 14, 1, -36); keys.Parent = box
local kl = Instance.new("UIListLayout"); kl.FillDirection = Enum.FillDirection.Horizontal; kl.Padding = UDim.new(0, 6); kl.VerticalAlignment = Enum.VerticalAlignment.Center; kl.Parent = keys
-- progress bar along the bottom edge
local barBg = Instance.new("Frame"); barBg.Size = UDim2.new(1, -16, 0, 4); barBg.Position = UDim2.new(0, 8, 1, -6); barBg.BackgroundColor3 = Color3.fromRGB(60, 60, 50); barBg.BorderSizePixel = 0; barBg.Parent = box; corner(barBg, 2)
local barFill = Instance.new("Frame"); barFill.Size = UDim2.fromScale(0, 1); barFill.BackgroundColor3 = GOLD; barFill.BorderSizePixel = 0; barFill.Parent = barBg; corner(barFill, 2)
local hideHint = lbl(box, UDim2.fromOffset(100, 14), UDim2.new(1, -180, 0, 10), Enum.Font.Gotham, 11, Color3.fromRGB(150, 146, 130)); hideHint.Text = "H to hide"; hideHint.TextXAlignment = Enum.TextXAlignment.Right
-- SKIP: turns tutorial hints off (Settings > Tutorial hints brings them back). The island plays the same.
local skipBtn = Instance.new("TextButton"); skipBtn.Name = "SkipTutorial"; skipBtn.Size = UDim2.fromOffset(64, 20); skipBtn.Position = UDim2.new(1, -74, 0, 7)
skipBtn.BackgroundColor3 = Color3.fromRGB(70, 66, 52); skipBtn.Text = "SKIP"; skipBtn.Font = Enum.Font.GothamBold; skipBtn.TextSize = 11
skipBtn.TextColor3 = Color3.fromRGB(230, 224, 200); skipBtn.AutoButtonColor = true; skipBtn.Parent = box; corner(skipBtn, 5)
local skipArmed = false
skipBtn.Activated:Connect(function()
	if not skipArmed then
		skipArmed = true; skipBtn.Text = "SURE?"; skipBtn.BackgroundColor3 = Color3.fromRGB(150, 60, 44)
		task.delay(5, function() skipArmed = false; skipBtn.Text = "SKIP"; skipBtn.BackgroundColor3 = Color3.fromRGB(70, 66, 52) end)
		return
	end
	-- MenuClient owns the settings: it turns Hints off, saves, and disables this ScreenGui. Everything the
	-- tutorial draws (beacons, arrows, chevrons, outlines) follows gui.Enabled, so it all goes at once.
	gui:SetAttribute("SkipRequested", true)
	gui.Enabled = false
	-- a short confirmation, on its own screen (this one has just been switched off)
	local tg = Instance.new("ScreenGui"); tg.Name = "TutorialSkipped"; tg.ResetOnSpawn = false; tg.DisplayOrder = 20; tg.IgnoreGuiInset = true; tg.Parent = pg
	local t = Instance.new("TextLabel"); t.AnchorPoint = Vector2.new(0.5, 0); t.Position = UDim2.new(0.5, 0, 0, 70); t.Size = UDim2.fromOffset(520, 44)
	t.BackgroundColor3 = Color3.fromRGB(26, 30, 24); t.BackgroundTransparency = 0.08; t.Font = Enum.Font.GothamBold; t.TextSize = 15
	t.TextColor3 = Color3.fromRGB(240, 214, 130); t.Text = "Tutorial skipped - turn it back on in Settings > Tutorial hints"; t.Parent = tg; corner(t, 8)
	local s2 = Instance.new("UIStroke"); s2.Color = GOLD; s2.Thickness = 1.5; s2.Parent = t
	task.delay(4, function()
		TweenService:Create(t, TweenInfo.new(0.6), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		TweenService:Create(s2, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		task.delay(0.7, function() tg:Destroy() end)
	end)
end)
Input.Changed:Connect(function() hideHint.Text = Input.Mode() == "KeyboardMouse" and "H to hide" or "" end)
task.defer(function() hideHint.Text = Input.Mode() == "KeyboardMouse" and "H to hide" or "" end)
local hidden = false
UIS.InputBegan:Connect(function(i, gp) if not gp and i.KeyCode == Enum.KeyCode.H then hidden = not hidden end end)
-- hidden: a small tab where the panel was, so it's clear how to get it back (a playtester pressed H by
-- accident and lost the tutorial)
local peek = Instance.new("TextButton"); peek.Name = "TutorialPeek"; peek.Size = UDim2.fromOffset(150, 26); peek.Position = UDim2.new(0, 12, 0, 62)
peek.BackgroundColor3 = Color3.fromRGB(26, 30, 24); peek.BackgroundTransparency = 0.1; peek.Font = Enum.Font.GothamBold; peek.TextSize = 12
peek.TextColor3 = Color3.fromRGB(240, 214, 130); peek.Text = "TUTORIAL  [H]"; peek.Visible = false; peek.Parent = gui; corner(peek, 6)
peek.Activated:Connect(function() hidden = false end)
-- key caps follow the device: keyboard keys on PC, the controller's own button names on a pad, and plain
-- words on a phone (false = drop the cap)
local PADKEY = { W = "Left stick", A = false, S = false, D = false, M = "@Y", Click = "@A", ["Right-click"] = "@X", T = "@RB", G = "@RB", U = "@RB", P = "@RB",
	E = "@X", ["1"] = "D-pad", ["2"] = false, ["`"] = false, Z = "L3", H = false, F = "Hold @Y" }
local TOUCHKEY = { W = "Joystick", A = false, S = false, D = false, M = "MAP", Click = "Tap", ["Right-click"] = "Tap the ground", T = "INVENTORY", G = "CRATES", U = "UPGRADES",
	P = "SETTINGS", E = "Tap the prompt", ["1"] = "Tap a card", ["2"] = false, ["`"] = "ALL", Z = "ADVANCE", H = false, F = "DRIVE" }
local function deviceKeys(list)
	local mode = Input.Mode()
	if mode == "KeyboardMouse" or not list then return list end
	local map = mode == "Gamepad" and PADKEY or TOUCHKEY
	local out = {}
	for _, k in list do
		local v = map[k]
		if v == nil then v = k end
		if v then
			-- ("@Y" -> the controller's own name for it, also inside words: "Hold @Y" -> "Hold Triangle")
			if type(v) == "string" and v:find("@") then v = v:gsub("@(%w+)", function(b) return Input.Pad(b) end) end
			-- (no "or" with nothing before it, no two in a row)
			if not ((v == "or" or v == "then") and (#out == 0 or out[#out] == "or" or out[#out] == "then")) then table.insert(out, v) end
		end
	end
	if out[#out] == "or" or out[#out] == "then" then table.remove(out) end
	return out
end
local function setKeys(list)
	list = deviceKeys(list)
	for _, c in keys:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	for k, key in list or {} do
		if key == "or" or key == "then" then
			local t = lbl(keys, UDim2.fromOffset(28, 30), UDim2.new(), Enum.Font.Gotham, 12, Color3.fromRGB(170, 166, 150)); t.Text = key; t.TextYAlignment = Enum.TextYAlignment.Center; t.LayoutOrder = k
		else
			local cap = Instance.new("TextLabel"); cap.LayoutOrder = k; cap.AutomaticSize = Enum.AutomaticSize.X; cap.Size = UDim2.fromOffset(28, 28)
			cap.BackgroundColor3 = Color3.fromRGB(232, 226, 204); cap.Text = "  " .. key .. "  "; cap.Font = Enum.Font.GothamBlack; cap.TextSize = 13
			cap.TextColor3 = Color3.fromRGB(30, 30, 26); cap.Parent = keys; corner(cap, 5)
			local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(120, 116, 100); s.Thickness = 1; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = cap
		end
	end
end
-- "done" flash
local done = Instance.new("TextLabel"); done.AnchorPoint = Vector2.new(0.5, 0.5); done.Position = UDim2.fromScale(0.5, 0.32); done.Size = UDim2.fromOffset(400, 60)
done.BackgroundTransparency = 1; done.Font = Enum.Font.GothamBlack; done.TextSize = 34; done.TextColor3 = Color3.fromRGB(140, 240, 120)
done.TextStrokeTransparency = 0.3; done.TextTransparency = 1; done.TextStrokeTransparency = 1; done.Parent = gui
local chime = Instance.new("Sound"); chime.SoundId = "rbxasset://sounds/electronicpingshort.wav"; chime.Volume = 0.6; chime.Parent = gui
local function flashDone()
	done.Text = "✓  DONE"; done.TextTransparency = 0; done.TextStrokeTransparency = 0.3; done.Size = UDim2.fromOffset(300, 46)
	TweenService:Create(done, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(400, 60) }):Play()
	task.delay(0.9, function() TweenService:Create(done, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end)
	pcall(function() chime:Play() end)
end

-- ---------------- pointers ----------------
local over = Instance.new("ScreenGui"); over.Name = "TutorialPointers"; over.ResetOnSpawn = false; over.IgnoreGuiInset = true; over.DisplayOrder = 60; over.Parent = pg
local function ring()
	local f = Instance.new("Frame"); f.BackgroundTransparency = 1; f.Visible = false; f.Parent = over
	local s = Instance.new("UIStroke"); s.Color = GOLD; s.Thickness = 5; s.Parent = f; corner(f, 8)
	-- (a big bouncing arrow, with the word for it under the point: you can't miss it)
	local a = Instance.new("TextLabel"); a.Name = "Arrow"; a.BackgroundTransparency = 1; a.Size = UDim2.fromOffset(90, 90); a.AnchorPoint = Vector2.new(0.5, 1)
	a.Font = Enum.Font.GothamBlack; a.TextSize = 96; a.TextColor3 = GOLD; a.TextStrokeTransparency = 0; a.TextStrokeColor3 = Color3.fromRGB(40, 30, 0); a.Text = "▼"; a.Parent = f
	local w = Instance.new("TextLabel"); w.Name = "Word"; w.BackgroundColor3 = GOLD; w.Size = UDim2.fromOffset(64, 22); w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.new(0.5, 0, 0, -2); w.AnchorPoint = Vector2.new(0.5, 1); w.Font = Enum.Font.GothamBlack; w.TextSize = 14; w.TextColor3 = Color3.fromRGB(30, 24, 6); w.Parent = a; corner(w, 6)
	w.Text = (UIS.TouchEnabled and not UIS.KeyboardEnabled) and "TAP" or "CLICK"
	return f, s, a
end
local uiRings = {}
for i = 1, 3 do local f, s, a = ring(); uiRings[i] = { F = f, S = s, A = a } end
-- the spotlight: when a step wants a button pressed, the rest of the screen dims round it (clicks still go through)
local dim = {}
for i = 1, 4 do
	local d = Instance.new("Frame"); d.BackgroundColor3 = Color3.new(0, 0, 0); d.BackgroundTransparency = 0.5; d.BorderSizePixel = 0
	d.Active = false; d.Visible = false; d.ZIndex = 0; d.Parent = over; dim[i] = d
end
local function spotlight(x, y, w, h)
	local vs = workspace.CurrentCamera.ViewportSize
	if not x then for _, d in dim do d.Visible = false end return end
	-- (whole pixels: the half-pixel button positions left a thin bright seam between the four panels)
	local x1, y1 = math.ceil(x + w), math.ceil(y + h)
	x, y = math.floor(x), math.floor(y)
	h = y1 - y
	dim[1].Position = UDim2.fromOffset(0, 0); dim[1].Size = UDim2.fromOffset(vs.X, math.max(0, y))                  -- above
	dim[2].Position = UDim2.fromOffset(0, y1); dim[2].Size = UDim2.fromOffset(vs.X, math.max(0, vs.Y - y1))          -- below
	dim[3].Position = UDim2.fromOffset(0, y); dim[3].Size = UDim2.fromOffset(math.max(0, x), h)                       -- left
	dim[4].Position = UDim2.fromOffset(x1, y); dim[4].Size = UDim2.fromOffset(math.max(0, vs.X - x1), h)              -- right
	for _, d in dim do d.Visible = true end
end
local edgeArrow = Instance.new("TextLabel"); edgeArrow.BackgroundTransparency = 1; edgeArrow.Size = UDim2.fromOffset(54, 54); edgeArrow.AnchorPoint = Vector2.new(0.5, 0.5)
edgeArrow.Font = Enum.Font.GothamBlack; edgeArrow.TextSize = 46; edgeArrow.TextColor3 = GOLD; edgeArrow.TextStrokeTransparency = 0.1; edgeArrow.Text = "▲"; edgeArrow.Visible = false; edgeArrow.Parent = over
local edgeLabel = Instance.new("TextLabel"); edgeLabel.BackgroundTransparency = 1; edgeLabel.Size = UDim2.fromOffset(240, 18); edgeLabel.AnchorPoint = Vector2.new(0.5, 0)
edgeLabel.Font = Enum.Font.GothamBold; edgeLabel.TextSize = 13; edgeLabel.TextColor3 = GOLD; edgeLabel.TextStrokeTransparency = 0.2; edgeLabel.Visible = false; edgeLabel.Parent = over

-- world beacons (client-only)
local wf = Instance.new("Folder"); wf.Name = "TutorialBeacons"; wf.Parent = workspace
local function newBeacon()
	local b = {}
	b.Pillar = Instance.new("Part"); b.Pillar.Anchored = true; b.Pillar.CanCollide = false; b.Pillar.CanQuery = false; b.Pillar.CanTouch = false; b.Pillar.CastShadow = false
	b.Pillar.Shape = Enum.PartType.Cylinder; b.Pillar.Material = Enum.Material.Neon; b.Pillar.Color = GOLD; b.Pillar.Size = Vector3.new(70, 1.4, 1.4); b.Pillar.Transparency = 0.7
	b.Ring = b.Pillar:Clone(); b.Ring.Size = Vector3.new(0.15, 9, 9); b.Ring.Transparency = 0.45
	b.Anchor = Instance.new("Part"); b.Anchor.Anchored = true; b.Anchor.CanCollide = false; b.Anchor.CanQuery = false; b.Anchor.CanTouch = false; b.Anchor.Transparency = 1; b.Anchor.Size = Vector3.one * 0.2
	-- the label is a plain screen frame placed every frame from the beacon's projected position
	local bb = Instance.new("Frame"); bb.Size = UDim2.fromOffset(200, 74); bb.AnchorPoint = Vector2.new(0.5, 1); bb.BackgroundTransparency = 1
	bb.Visible = false; bb.Parent = over; b.BB = bb
	local back = Instance.new("Frame"); back.AnchorPoint = Vector2.new(0.5, 0); back.Position = UDim2.fromScale(0.5, 0); back.Size = UDim2.fromOffset(150, 38)
	back.BackgroundColor3 = Color3.fromRGB(20, 22, 18); back.BackgroundTransparency = 0.35; back.ZIndex = 0; back.Parent = bb; corner(back, 6); b.Back = back
	b.Name = Instance.new("TextLabel"); b.Name.BackgroundTransparency = 1; b.Name.Size = UDim2.new(1, 0, 0, 22); b.Name.Font = Enum.Font.GothamBlack; b.Name.TextSize = 18
	b.Name.TextColor3 = GOLD; b.Name.TextStrokeTransparency = 0.2; b.Name.Parent = bb
	b.Dist = b.Name:Clone(); b.Dist.Position = UDim2.fromOffset(0, 20); b.Dist.TextSize = 13; b.Dist.Font = Enum.Font.GothamBold; b.Dist.TextColor3 = Color3.new(1, 1, 1); b.Dist.Parent = bb
	b.Arrow = b.Name:Clone(); b.Arrow.Position = UDim2.fromOffset(0, 38); b.Arrow.Size = UDim2.new(1, 0, 0, 34); b.Arrow.TextSize = 30; b.Arrow.Text = "▼"; b.Arrow.Parent = bb
	for _, p in { b.Pillar, b.Ring, b.Anchor } do p.Parent = wf end
	return b
end
local beacons = { newBeacon(), newBeacon() }
local function hideBeacon(b) b.Pillar.Parent = nil; b.Ring.Parent = nil; b.Anchor.Parent = nil; b.BB.Visible = false end
local function showBeacon(b) b.Pillar.Parent = wf; b.Ring.Parent = wf; b.Anchor.Parent = wf end
-- chevron trail on the ground
local chevrons = {}
for i = 1, 14 do
	local m = Instance.new("Model"); m.Name = "Chevron"
	for _, sgn in { -1, 1 } do
		local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = Enum.Material.Neon; p.Color = GOLD; p.Size = Vector3.new(0.35, 0.08, 1.6); p:SetAttribute("Side", sgn); p.Parent = m
	end
	chevrons[i] = m
end
local hlFolder = Instance.new("Folder"); hlFolder.Name = "TutorialHL"; hlFolder.Parent = gui
local function setHighlights(list)
	local want = {}
	for _, m in list or {} do want[m] = true end
	for _, h in hlFolder:GetChildren() do if not want[h.Adornee] then h:Destroy() else want[h.Adornee] = nil end end
	for m in want do
		local h = Instance.new("Highlight"); h.Adornee = m; h.FillColor = RED; h.FillTransparency = 0.6; h.OutlineColor = Color3.fromRGB(255, 230, 120)
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; h.Parent = hlFolder
	end
end

-- ---------------- helpers ----------------
local function myUnits()
	local f = workspace:FindFirstChild("Squads") and workspace.Squads:FindFirstChild(player.Name)
	return f and f:GetChildren() or {}
end
local function anyState(s) for _, u in myUnits() do if u:GetAttribute("State") == s then return true end end return false end
local function ownedCount() local n = 0; for i, z in ZoneMap.Data.Zones do if not z.home and ZoneMap.Owner(i) == "Allied" then n += 1 end end; return n end
local function attr(k) return ui and ui:GetAttribute(k) end
local base = {}
local function flag(k) return player:GetAttribute(k) == true end
local function garage() return pg:FindFirstChild("Garage") end
local function garageOpen() local g = garage(); return g and g:GetAttribute("Open") == true end
local function garageTab(t) local g = garage(); return g and g:GetAttribute("Open") == true and g:GetAttribute("Tab") == t end
local function shown(g)
	local o = g
	while o and not o:IsA("ScreenGui") do
		if o:IsA("GuiObject") and not o.Visible then return false end
		o = o.Parent
	end
	return o ~= nil and o.Enabled
end
local function findGui(rootName, name)
	local r = pg:FindFirstChild(rootName)
	if not r then return nil end
	for _, d in r:GetDescendants() do if d.Name == name and d:IsA("GuiObject") and shown(d) then return d end end
end
local function mapOpen() local p = ui and ui:FindFirstChild("MapPanel", true); return p ~= nil and p.Visible end
-- an option in the HQ panel: its row while the panel is out, its tab while the HQ window is open (the HQ button
-- steps aside then on small screens), otherwise the HQ button that opens it (5 Dec 2026)
local function menuTarget(name) return findGui("Garage", name) or findGui("Garage", "Tab_" .. name) or findGui("Garage", "HQButton") end
-- with the theatre map open, the step box drops below the map's title so it never covers the header
game:GetService("RunService").RenderStepped:Connect(function()
	local want = mapOpen() and 108 or 62
	if box.Position.X.Offset >= 12 and box.Position.Y.Offset ~= want then box.Position = UDim2.new(0, 12, 0, want) end
end)
local function zonePos(id) for i, z in ZoneMap.Data.Zones do if z.id == id then return ZoneMap.FlagPos(i), z.name end end end
local function zoneIndex(id) for i, z in ZoneMap.Data.Zones do if z.id == id then return i end end end
local function enemy(tankId)
	local sq = workspace:FindFirstChild("Squads")
	for _, f in (sq and sq:GetChildren() or {}) do
		if f.Name:sub(1, 5) == "_Axis" then
			for _, m in f:GetChildren() do if m:GetAttribute("TankId") == tankId and not m:GetAttribute("Destroyed") and (m:GetAttribute("Health") or 1) > 0 then return m end end
		end
	end
end
local function zoneTarget(id) local p, n = zonePos(id); return p and { Pos = p, Name = TextCase.upper(n or id) } end
-- send-tanks-to-a-zone guidance: the map button, then the zone's marker on the map
-- (driving a tank yourself, the map and menus are shut off: the pointer shows how to climb out first)
local function driving() return player:GetAttribute("Driving") ~= nil and player:GetAttribute("Driving") ~= false end
local function orderTo(id)
	if driving() then return { findGui("SquadMap", "DriveButton") } end
	return mapOpen() and { findGui("SquadMap", "Marker_" .. id) } or { findGui("SquadMap", "MapButton") }
end
local function orderKeys(name) if driving() then return { "F" } end return mapOpen() and { "Click", name } or { "M" } end

-- ---------------- steps ----------------
-- each: title, explanation, the action (short), done(), guide() -> { UI = {gui...}, World = {{Pos, Name}...}, Hit = {model...}, Keys = {...} }
local STEPS = {
	{ "WELCOME TO GUADALCANAL", "You command a platoon of tanks. Your M2A4 follows you.",
		"Walk to the glowing marker", function() return anyState("ToRally") or anyState("AtRally") or anyState("Moving") or anyState("Holding") or flag("Tut_Truck") end,
		function() local a = workspace.Areas:FindFirstChild("Pacific"); local r = a and a.Zones:FindFirstChild("RallyPoint"); return { World = { r and { Pos = r.Position, Name = "RALLY POINT" } }, Keys = { "W", "A", "S", "D" } } end },
	-- (4 Dec, after four fake-player playtests: 11 steps -> 8. The map and the first order are one step; the
	--  ambush comes straight after the truck (TutorialServer), so the first tank fight is about a minute in;
	--  the shop is one step after it (buy slot #2, open a crate - the crate's tank goes into slot #2 by itself,
	--  Profiles.TutorialSlot2: the old "pick slot #2, then your tank" was a dead end with nothing to pick))
	{ "FIRST TARGET", "An enemy truck is parked at Seawall. Your gunner fires by himself.",
		"Open the map and send your tank to SEAWALL", function() return flag("Tut_Truck") end,
		function() local t = enemy("Truck"); return { UI = orderTo("Seawall"), World = { zoneTarget("Seawall") }, Hit = { t }, Keys = mapOpen() and { "Click", "SEAWALL" } or { "M" } } end },
	{ "AMBUSH!", "A Japanese Chi-Ha has rolled onto Seawall!",
		"Hold SEAWALL", function() return flag("Tut_AmbushHit") or flag("Tut_Ambush") end,
		function() return { UI = orderTo("Seawall"), World = { zoneTarget("Seawall") }, Hit = { enemy("ChiHa") }, Keys = mapOpen() and { "Click", "SEAWALL" } or { "M" } } end },
	{ "KNOCKED OUT", "Lost tanks are towed back and repaired - the timer is on the card.",
		"Wait for the repair", function() return flag("Tut_Respawned") or flag("Tut_Ambush") end,
		function()
			for _, u in myUnits() do if u:GetAttribute("State") == "Destroyed" then return { UI = { findGui("SquadMap", "Card" .. (u:GetAttribute("Index") or 1)) } } end end
			return {}
		end },
	{ "PAYBACK", "Repaired - and the Chi-Ha's gun has jammed.",
		"Destroy the Chi-Ha", function() return flag("Tut_Ambush") end,
		function() local c = enemy("ChiHa"); return { Hit = { c }, World = { c and { Pos = c:GetPivot().Position, Name = "CHI-HA" } } } end },
	{ "A BIGGER PLATOON", "Kills pay Supplies. A second slot and a crate give you a second tank.",
		"Buy slot #2, then open a crate", function() return flag("Tut_Slot2") end,
		function()
			-- (one button lit at a time: the slot first, then the crate; the new tank joins slot #2 by itself)
			if not flag("Tut_Unlock") then
				if garageTab("Platoon") then return { UI = { findGui("Garage", "Unlock") } } end
				return { UI = { menuTarget("Platoon") }, Keys = { "T" } }
			end
			return { UI = { garageTab("Crates") and findGui("Garage", "OpenCrate") or menuTarget("Crates") }, Keys = { "G" } }
		end },
	{ "TAKE THE ISLAND", "Capture every point. Tips pop up as you go.",
		"Capture every point", function() return ZoneMap.Cleared() end,
		function()
			local out = {}
			for i, z in ZoneMap.Data.Zones do if not z.home and ZoneMap.Owner(i) ~= "Allied" and ZoneMap.CanOrder(i, "Allied") and #out < 2 then table.insert(out, { Pos = ZoneMap.FlagPos(i), Name = TextCase.upper(z.name) }) end end
			return { World = out }
		end },
	{ "ISLAND SECURED", "Next front: LENINGRAD, 1941 - a free T-26 is waiting.",
		"Walk through the north gate", function() return false end,
		function() local a = workspace.Areas:FindFirstChild("Pacific"); local g = a and a:FindFirstChild("ExitGate"); local l = g and g:FindFirstChild("Lintel"); return { World = { l and { Pos = l.Position - Vector3.new(0, 16, 0), Name = "EXIT GATE" } } } end },
}

local step = 0
local guide = {}
local celebrate   -- (assigned below)
local function show(k)
	if step > 0 and k > step then flashDone() end
	-- (celebrate is defined further down: called through a closure, or the guide crashed on the last step)
	if k == #STEPS and step > 0 and step < k then task.delay(1, function() if celebrate then celebrate() end end) end
	step = k
	local s = STEPS[k]
	if s[6] == "SelBase" then base.SelOrders = attr("SelOrders") or 0 end
	if s[6] == "SaveT" then base.SaveT = os.clock() end
	stepNo.Text = string.format("STEP %d OF %d", k, #STEPS)
	head.Text = s[1]; body.Text = s[2]; doText.Text = s[3]
	TweenService:Create(barFill, TweenInfo.new(0.4), { Size = UDim2.fromScale((k - 1) / (#STEPS - 1), 1) }):Play()
	box.Position = UDim2.new(0, -30, 0, 62)
	TweenService:Create(box, TweenInfo.new(0.45, Enum.EasingStyle.Quint), { Position = UDim2.new(0, 12, 0, 62) }):Play()
	guide = {}
end

-- ---------------- per frame: place the pointers ----------------
local rayDown = RaycastParams.new(); rayDown.FilterType = Enum.RaycastFilterType.Exclude
local function ground(p)
	rayDown.FilterDescendantsInstances = { wf, workspace:FindFirstChild("Squads"), player.Character }
	local h = workspace:Raycast(p + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), rayDown)
	return h and h.Position or p
end
local active = false
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	local inset = GuiService:GetGuiInset()
	-- UI rings
	for i, r in uiRings do
		local g = active and guide.UI and guide.UI[i]
		if g and g.Parent and shown(g) then
			-- AbsolutePosition is measured from below the top bar for every ScreenGui; this overlay is drawn from the
			-- very top of the screen, so add the inset back
			local off = inset
			local pad = 6 + math.sin(t * 6) * 3
			r.F.Visible = true
			r.F.Position = UDim2.fromOffset(g.AbsolutePosition.X + off.X - pad, g.AbsolutePosition.Y + off.Y - pad)
			r.F.Size = UDim2.fromOffset(g.AbsoluteSize.X + pad * 2, g.AbsoluteSize.Y + pad * 2)
			r.S.Transparency = 0.15 + 0.25 * (0.5 + 0.5 * math.sin(t * 6))
			-- arrow: from the side for buttons on a screen edge (side bars are stacked, an arrow above would cover the
			-- neighbour), otherwise above (or below, if the button is at the top of the screen)
			local bob = math.abs(math.sin(t * 5)) * 16
			if i == 1 then spotlight(g.AbsolutePosition.X + off.X - pad - 4, g.AbsolutePosition.Y + off.Y - pad - 4, g.AbsoluteSize.X + pad * 2 + 8, g.AbsoluteSize.Y + pad * 2 + 8) end
			local vsx = workspace.CurrentCamera.ViewportSize.X
			if g.AbsolutePosition.X < 200 then
				r.A.Text = "◀"; r.A.AnchorPoint = Vector2.new(0, 0.5); r.A.Position = UDim2.new(1, 2 + bob, 0.5, 0)
			elseif g.AbsolutePosition.X + g.AbsoluteSize.X > vsx - 200 then
				r.A.Text = "▶"; r.A.AnchorPoint = Vector2.new(1, 0.5); r.A.Position = UDim2.new(0, -2 - bob, 0.5, 0)
			else
				local above = g.AbsolutePosition.Y > 80
				r.A.Text = above and "▼" or "▲"
				r.A.AnchorPoint = Vector2.new(0.5, above and 1 or 0)
				r.A.Position = above and UDim2.new(0.5, 0, 0, -2 - bob) or UDim2.new(0.5, 0, 1, 2 + bob)
			end
			-- (the word sits on the arrow's tail, away from the button)
			local wd = r.A:FindFirstChild("Word")
			if wd then
				if r.A.Text == "▲" then wd.AnchorPoint = Vector2.new(0.5, 0); wd.Position = UDim2.new(0.5, 0, 1, 2)
				elseif r.A.Text == "◀" then wd.AnchorPoint = Vector2.new(0, 0.5); wd.Position = UDim2.new(1, 4, 0.5, 0)
				elseif r.A.Text == "▶" then wd.AnchorPoint = Vector2.new(1, 0.5); wd.Position = UDim2.new(0, -4, 0.5, 0)
				-- (beside the arrow, not on top of it: above, it sat on the next row up - the menu's tab bar - and read
				--  as a label for the wrong button)
				else wd.AnchorPoint = Vector2.new(0, 0.5); wd.Position = UDim2.new(1, -16, 0.5, -6) end
			end
		else
			r.F.Visible = false
			if i == 1 then spotlight(nil) end
		end
	end
	-- world beacons, trail and the edge arrow
	local cam = workspace.CurrentCamera
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local vs = cam.ViewportSize
	local edgeShown = false
	for i, b in beacons do
		local w = active and guide.World and guide.World[i]
		if w then
			showBeacon(b)
			local gp = ground(w.Pos)
			local s = 1 + 0.25 * math.sin(t * 3)
			b.Pillar.CFrame = CFrame.new(gp + Vector3.new(0, 35, 0)) * CFrame.Angles(0, 0, math.rad(90))
			b.Ring.CFrame = CFrame.new(gp + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
			b.Ring.Size = Vector3.new(0.15, 9 * s, 9 * s); b.Ring.Transparency = 0.35 + 0.3 * (s - 0.75) / 0.5
			b.Anchor.CFrame = CFrame.new(gp)
			b.Name.Text = w.Name or ""
			local d = hrp and (hrp.Position - gp).Magnitude or 0
			b.Dist.Text = string.format("%d m", math.floor(d / 1.36 + 0.5))
			b.Arrow.Position = UDim2.fromOffset(0, 38 + math.abs(math.sin(t * 4)) * 8)
			-- off-screen: an arrow on the edge of the screen
			local vp, onScreen = cam:WorldToViewportPoint(gp + Vector3.new(0, 4, 0))
			local lp, lOn = cam:WorldToViewportPoint(gp + Vector3.new(0, 9, 0))
			b.BB.Visible = lOn and lp.Z > 0 and not mapOpen() and not garageOpen()
			-- keep the label clear of the top HUD and the screen edges
			b.BB.Position = UDim2.fromOffset(math.clamp(lp.X, 110, math.max(vs.X - 110, 110)), math.max(lp.Y, 160))
			b.Back.Size = UDim2.fromOffset(math.max(b.Name.TextBounds.X, 50) + 22, 38)
			if i == 1 and not mapOpen() and (not onScreen or vp.X < 0 or vp.X > vs.X or vp.Y < 0 or vp.Y > vs.Y) then
				local c = vs / 2
				local dir = Vector2.new(vp.X, vp.Y) - c
				if vp.Z < 0 then dir = -dir end
				if dir.Magnitude < 1 then dir = Vector2.new(0, -1) end
				dir = dir.Unit
				local sx = (c.X - 50) / math.max(math.abs(dir.X), 1e-3)
				local sy = (c.Y - 70) / math.max(math.abs(dir.Y), 1e-3)
				local p = c + dir * math.min(sx, sy)
				edgeArrow.Position = UDim2.fromOffset(p.X, p.Y); edgeArrow.Rotation = math.deg(math.atan2(dir.Y, dir.X)) + 90
				edgeLabel.Position = UDim2.fromOffset(math.clamp(p.X, 130, math.max(vs.X - 130, 130)), p.Y + 26 > vs.Y - 30 and p.Y - 48 or p.Y + 26); edgeLabel.Text = (w.Name or "") .. "  " .. b.Dist.Text
				edgeShown = true
			end
		else
			hideBeacon(b)
		end
	end
	edgeArrow.Visible = edgeShown; edgeLabel.Visible = edgeShown
	-- chevrons from you to the first world target
	local w1 = active and guide.World and guide.World[1]
	local n = 0
	if w1 and hrp then
		local from, to = hrp.Position, w1.Pos
		local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		local dist = flat.Magnitude
		if dist > 8 then
			local dirv = flat.Unit
			local yaw = CFrame.lookAt(Vector3.zero, dirv)
			for k = 1, #chevrons do
				local along = 3 + (k - 1) * 4.5
				if along > math.min(dist - 5, 62) then break end
				n = k
				local p = ground(from + dirv * along) + Vector3.new(0, 0.12, 0)
				local m = chevrons[k]; m.Parent = wf
				local wave = (math.sin(t * 6 - k * 0.8) + 1) / 2
				for _, part in m:GetChildren() do
					local sgn = part:GetAttribute("Side")
					part.CFrame = CFrame.new(p) * yaw * CFrame.new(sgn * 0.5, 0, 0.4) * CFrame.Angles(0, sgn * math.rad(40), 0)
					part.Transparency = 0.15 + 0.6 * wave
				end
			end
		end
	end
	for k = n + 1, #chevrons do chevrons[k].Parent = nil end
end)

-- ---------------- the island-secured card ----------------
function celebrate()
	local card = Instance.new("Frame"); card.AnchorPoint = Vector2.new(0.5, 0.5); card.Position = UDim2.fromScale(0.5, 0.36); card.Size = UDim2.fromOffset(460, 130)
	card.BackgroundColor3 = Color3.fromRGB(26, 30, 24); card.BackgroundTransparency = 0.05; card.Parent = gui; corner(card, 10)
	local cs = Instance.new("UIStroke"); cs.Color = GOLD; cs.Thickness = 2; cs.Parent = card
	local sc = Instance.new("UIScale"); sc.Scale = 0.6; sc.Parent = card
	local t1 = lbl(card, UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 16), Enum.Font.GothamBlack, 30, GOLD); t1.Text = "ISLAND SECURED"; t1.TextXAlignment = Enum.TextXAlignment.Center
	local t2 = lbl(card, UDim2.new(1, -40, 0, 20), UDim2.fromOffset(20, 60), Enum.Font.GothamBold, 15, Color3.fromRGB(235, 230, 210)); t2.Text = "Guadalcanal is yours. Tutorial complete!"; t2.TextXAlignment = Enum.TextXAlignment.Center
	local t3 = lbl(card, UDim2.new(1, -40, 0, 20), UDim2.fromOffset(20, 88), Enum.Font.Gotham, 13, Color3.fromRGB(190, 230, 170)); t3.Text = "Next front: LENINGRAD, 1941  ·  a free T-26 is waiting"; t3.TextXAlignment = Enum.TextXAlignment.Center
	TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	pcall(function() chime:Play() end)
	task.delay(6, function()
		for _, o in card:GetDescendants() do if o:IsA("TextLabel") then TweenService:Create(o, TweenInfo.new(0.5), { TextTransparency = 1 }):Play() end end
		TweenService:Create(card, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play(); TweenService:Create(cs, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		task.wait(0.6); card:Destroy()
	end)
end

-- ---------------- tips: the advanced lessons, each shown ONCE (remembered in the profile), when it matters ----------------
local GarageRF = Squads:WaitForChild("Garage")
-- (just above the unit bar and its hint line: clear of the tutorial panel, the clock and the menus)
local tipBox = Instance.new("Frame"); tipBox.AnchorPoint = Vector2.new(0.5, 1); tipBox.Position = UDim2.new(0.5, 0, 1, -112); tipBox.Size = UDim2.fromOffset(500, 66)
tipBox.BackgroundColor3 = Color3.fromRGB(26, 30, 24); tipBox.BackgroundTransparency = 0.08; tipBox.Visible = false; tipBox.Parent = gui; corner(tipBox, 8)
local tipStroke = Instance.new("UIStroke"); tipStroke.Color = GOLD; tipStroke.Thickness = 1.5; tipStroke.Parent = tipBox
local tipBadge = lbl(tipBox, UDim2.fromOffset(40, 20), UDim2.fromOffset(12, 10), Enum.Font.GothamBlack, 11, Color3.fromRGB(40, 30, 8)); tipBadge.Text = "TIP"
tipBadge.BackgroundTransparency = 0; tipBadge.BackgroundColor3 = GOLD; tipBadge.TextXAlignment = Enum.TextXAlignment.Center; tipBadge.TextYAlignment = Enum.TextYAlignment.Center; corner(tipBadge, 4)
local tipHead = lbl(tipBox, UDim2.new(1, -70, 0, 20), UDim2.fromOffset(60, 9), Enum.Font.GothamBlack, 15, Color3.fromRGB(240, 214, 130))
local tipText = lbl(tipBox, UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 34), Enum.Font.Gotham, 13, Color3.fromRGB(232, 228, 210))
local tipKeys = Instance.new("Frame"); tipKeys.BackgroundTransparency = 1; tipKeys.AnchorPoint = Vector2.new(1, 0); tipKeys.Size = UDim2.fromOffset(240, 24); tipKeys.Position = UDim2.new(1, -10, 0, 7); tipKeys.Parent = tipBox
local tkl = Instance.new("UIListLayout"); tkl.FillDirection = Enum.FillDirection.Horizontal; tkl.HorizontalAlignment = Enum.HorizontalAlignment.Right; tkl.Padding = UDim.new(0, 5); tkl.Parent = tipKeys
local function aliveCount() local n = 0; for _, u in myUnits() do if u:GetAttribute("State") ~= "Destroyed" then n += 1 end end; return n end
-- (the moment for slow advance: tanks you've ordered are on the move towards a zone)
local function engaged() return (attr("Orders") or 0) > 0 and anyState("Moving") end
local function damaged() for _, u in myUnits() do local h, m = u:GetAttribute("Health"), u:GetAttribute("MaxHealth"); if h and m and h < m then return true end end; return false end
-- (a new tip's Id must also go in Profiles' TIP_IDS, or the server won't remember it and it shows every visit)
local TIPS = {
	{ Id = "Select", Head = "SELECT TANKS", Text = "Orders go only to the tanks you select - or to the whole platoon if none are.", Keys = { "1", "2", "or", "Click" },
		When = function() return aliveCount() >= 2 end, Done = function() return (attr("Selected") or 0) >= 1 end },
	{ Id = "Split", Head = "SPLIT THE PLATOON", Text = "Send just the selected tanks somewhere, and the rest stay put.", Keys = { "Right-click" }, After = "Select",
		When = function() return (attr("Selected") or 0) >= 1 and aliveCount() >= 2 end, Start = function() base.TipSel = attr("SelOrders") or 0 end,
		Done = function() return (attr("SelOrders") or 0) > (base.TipSel or 0) end },
	{ Id = "Slow", Head = "SLOW ADVANCE", Text = "Tanks crawl forward and keep firing, losing only a little accuracy.", Keys = { "Z" },
		When = engaged, Done = function() return attr("Slow") ~= nil end },
	{ Id = "Armour", Head = "ANGLES AND ARMOUR", Text = "Sloped armour is thicker and glancing hits ricochet. Keep your front to the enemy, never your side.",
		When = damaged },
	-- driving a tank yourself (TankDriver): once the basics are done and there's a tank to take
	{ Id = "Drive", Head = "DRIVE IT YOURSELF", After = "Select",
		Text = "Take one of your tanks and fight it yourself: aim, pick the shell, and the sight shows if your round will get through.",
		Keys = { "F" },
		When = function() return aliveCount() >= 1 and not player:GetAttribute("Driving") end,
		Done = function() return player:GetAttribute("Driving") ~= nil end },
	{ Id = "Upgrades", Head = "UPGRADES", Text = "Spend Supplies on better crews: faster reloads, tougher tanks and more.", Keys = { "U" },
		When = function() return (player:GetAttribute("Supplies") or 0) >= 1200 end,
		Done = function() local g = garage(); return g ~= nil and g:GetAttribute("InFactory") == true end },
}
local function setTipKeys(list)
	for _, c in tipKeys:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	for k, key in deviceKeys(list) or {} do
		local cap = Instance.new("TextLabel"); cap.LayoutOrder = k; cap.AutomaticSize = Enum.AutomaticSize.X; cap.Size = UDim2.fromOffset(22, 22)
		if key == "or" then cap.BackgroundTransparency = 1; cap.Text = "or"; cap.Font = Enum.Font.Gotham; cap.TextColor3 = Color3.fromRGB(170, 166, 150)
		else cap.BackgroundColor3 = Color3.fromRGB(232, 226, 204); cap.Text = " " .. key .. " "; cap.Font = Enum.Font.GothamBlack; cap.TextColor3 = Color3.fromRGB(30, 30, 26); corner(cap, 4) end
		cap.TextSize = 12; cap.Parent = tipKeys
	end
end
local curTip, tipT0 = nil, 0
local function tipSeen(id) return player:GetAttribute("Tip_" .. id) == true end
local function endTip()
	if not curTip then return end
	local id = curTip.Id
	player:SetAttribute("Tip_" .. id, true)        -- (at once, locally; the server saves it)
	task.spawn(function() pcall(function() GarageRF:InvokeServer("SeenTip", id) end) end)
	curTip = nil; tipBox.Visible = false
end
task.spawn(function()
	while true do
		task.wait(0.5)
		local tut = ZoneMap.Def and ZoneMap.Def.Tutorial
		-- (in the tutorial, not until the core lessons are done: one thing at a time)
		local allowed = player:GetAttribute("ProfileLoaded") == true and not garageOpen() and not mapOpen() and (not tut or step >= 10)
		if curTip then
			local finished = (curTip.Done and curTip.Done()) or os.clock() - tipT0 > (curTip.Done and 16 or 10)
			if finished then endTip() else tipBox.Visible = allowed and not hidden; setTipKeys(curTip.Keys) end
		elseif allowed then
			for _, tp in TIPS do
				if not tipSeen(tp.Id) and (not tp.After or tipSeen(tp.After)) and tp.When() then
					curTip, tipT0 = tp, os.clock()
					if tp.Start then tp.Start() end
					tipHead.Text = tp.Head; tipText.Text = tp.Text; setTipKeys(tp.Keys)
					tipBox.Visible = not hidden
					tipBox.Position = UDim2.new(0.5, 0, 1, -90); TweenService:Create(tipBox, TweenInfo.new(0.35, Enum.EasingStyle.Quint), { Position = UDim2.new(0.5, 0, 1, -112) }):Play()
					break
				end
			end
		end
	end
end)

-- ---------------- main loop ----------------
while true do
	task.wait(0.25)
	local tut = ZoneMap.Def and ZoneMap.Def.Tutorial
	-- (skipped / hints off in Settings: the whole guide stands down - pointers, beacons and outlines too)
	local on = gui.Enabled
	-- (on a phone the box would cover the open HQ panel: it tucks into its peek tab while the panel is out;
	-- the pointers stay)
	local g = garage()
	local tuck = g and g:GetAttribute("MenuOpen") == true and player:GetAttribute("SmallScreen") == true
	local hid = hidden or tuck
	box.Visible = tut and not hid and step > 0 and on
	peek.Visible = tut and hid and step > 0 and on
	peek.Text = Input.Mode() == "KeyboardMouse" and "TUTORIAL  [H]" or "TUTORIAL"
	active = tut and step > 0 and on
	if tut and not on then
		setHighlights({})
	elseif tut then
		if step == 0 then show(1) end
		local s = STEPS[step]
		local guard = 0
		while s and s[4]() and step < #STEPS and guard < #STEPS do
			show(step + 1); s = STEPS[step]; guard += 1
		end
		local ok, g = pcall(s[5])
		guide = ok and g or {}
		-- drop missing entries
		local function clean(list) local o = {}; for _, v in list or {} do if v then table.insert(o, v) end end; return o end
		guide.UI = clean(guide.UI); guide.World = clean(guide.World)
		setHighlights(clean(guide.Hit))
		setKeys(guide.Keys)
	else
		step = 0
		setHighlights({})
	end
end

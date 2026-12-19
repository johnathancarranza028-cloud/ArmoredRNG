--[[
	GamepadControls — console (PlayStation / Xbox) and controller-on-PC support.
	  • Crosshair at the screen centre: (A) / (X) act where it points (see SquadClient / SupportClient).
	  • A virtual cursor turns on by itself whenever a menu, the map or the factory is open, so every
	    button in them can be pressed with (A); [View/Select] toggles it by hand for the HUD buttons.
	  • A small button guide in the corner (hidden while menus are open).
	Layout:
	  Left stick move · Right stick camera · (A) select / target / place · (X) send tanks to crosshair
	  (Y) map · (B) back / deselect · D-pad ◀▶ pick tank, ▲ all, ▼ return · RB HQ menu · LB support · RT AUTO
	  L3 slow advance · View/Select: tap cursor, hold scoreboard, double-tap hide the guide
  (one button, one action, 5 Dec 2026: R3 is only the artillery sight in a tank; the scoreboard moved to holding View)
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GamepadService = game:GetService("GamepadService")
local GuiService = game:GetService("GuiService")
local CAS = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local Input = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("InputMode"))

local gui = Instance.new("ScreenGui"); gui.Name = "GamepadHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 9
gui.Parent = pg

-- crosshair
local cross = Instance.new("Frame"); cross.Name = "Crosshair"; cross.AnchorPoint = Vector2.new(0.5, 0.5); cross.Position = UDim2.fromScale(0.5, Input.CROSS_Y)
cross.Size = UDim2.fromOffset(22, 22); cross.BackgroundTransparency = 1; cross.Parent = gui
local ring = Instance.new("UIStroke"); ring.Thickness = 2; ring.Color = Color3.fromRGB(255, 232, 150); ring.Transparency = 0.15; ring.Parent = cross
local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(1, 0); rc.Parent = cross
local dot = Instance.new("Frame"); dot.AnchorPoint = Vector2.new(0.5, 0.5); dot.Position = UDim2.fromScale(0.5, 0.5); dot.Size = UDim2.fromOffset(4, 4)
dot.BackgroundColor3 = Color3.fromRGB(255, 232, 150); dot.BorderSizePixel = 0; dot.Parent = cross
local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(1, 0); dc.Parent = dot

-- button guide
local guide = Instance.new("Frame"); guide.Name = "ButtonGuide"; guide.AnchorPoint = Vector2.new(0, 1); guide.Position = UDim2.new(0, 16, 1, -90)
guide.Size = UDim2.fromOffset(250, 0); guide.AutomaticSize = Enum.AutomaticSize.Y; guide.BackgroundColor3 = Color3.fromRGB(28, 30, 24)
guide.BackgroundTransparency = 0.3; guide.Parent = gui
local gc = Instance.new("UICorner"); gc.CornerRadius = UDim.new(0, 8); gc.Parent = guide
local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 6); pad.PaddingLeft = UDim.new(0, 10); pad.PaddingRight = UDim.new(0, 10); pad.Parent = guide
local list = Instance.new("UIListLayout"); list.Padding = UDim.new(0, 1); list.SortOrder = Enum.SortOrder.LayoutOrder; list.Parent = guide
-- each row: the button(s) (shown as the controller's own button icons when Roblox has them: Xbox A/B/X/Y,
-- PlayStation cross/circle/square/triangle) and what it does
local ROWS = {
	{ { "A" }, "Select / target / place" }, { { "X" }, "Send tanks to crosshair" }, { { "Y" }, "Map" }, { { "B" }, "Back / deselect" },
	{ { "DPadLeft", "DPadRight" }, "Pick tank" }, { { "DPadUp" }, "All tanks" }, { { "DPadDown" }, "Tanks return" },
	{ { "RB" }, "HQ menu" }, { { "LB" }, "Support" }, { { "RT" }, "AUTO on / off" }, { { "LT" }, "Smoke" }, { { "L3" }, "Slow advance" }, { { "View" }, "Cursor on / off" }, { { "View" }, "Hold: scoreboard" },
}
local KC = { A = "ButtonA", B = "ButtonB", X = "ButtonX", Y = "ButtonY", LB = "ButtonL1", RB = "ButtonR1", RT = "ButtonR2", LT = "ButtonL2", L3 = "ButtonL3", R3 = "ButtonR3", View = "ButtonSelect",
	DPadLeft = "DPadLeft", DPadRight = "DPadRight", DPadUp = "DPadUp", DPadDown = "DPadDown" }
local TXT = { DPadLeft = "D←", DPadRight = "D→", DPadUp = "D-Up", DPadDown = "D-Down" }
local keyCells = {}
for i, r in ROWS do
	local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 20); row.BackgroundTransparency = 1; row.LayoutOrder = i; row.Parent = guide
	local cell = Instance.new("Frame"); cell.Size = UDim2.fromOffset(62, 20); cell.BackgroundTransparency = 1; cell.Parent = row
	local cl = Instance.new("UIListLayout"); cl.FillDirection = Enum.FillDirection.Horizontal; cl.Padding = UDim.new(0, 2); cl.VerticalAlignment = Enum.VerticalAlignment.Center; cl.Parent = cell
	table.insert(keyCells, { cell = cell, keys = r[1] })
	local v = Instance.new("TextLabel"); v.Position = UDim2.fromOffset(64, 0); v.Size = UDim2.new(1, -64, 0, 20); v.BackgroundTransparency = 1; v.Font = Enum.Font.GothamBold
	v.TextSize = 12; v.TextColor3 = Color3.fromRGB(238, 232, 210); v.TextXAlignment = Enum.TextXAlignment.Left; v.Text = r[2]; v.Parent = row
end
-- (re)draw the button column for the controller in hand
local function drawKeys()
	for _, c in keyCells do
		for _, ch in c.cell:GetChildren() do if not ch:IsA("UIListLayout") then ch:Destroy() end end
		for _, k in c.keys do
			local img = ""
			pcall(function() img = UIS:GetImageForKeyCode(Enum.KeyCode[KC[k]]) end)
			if img and img ~= "" then
				local il = Instance.new("ImageLabel"); il.Size = UDim2.fromOffset(18, 18); il.BackgroundTransparency = 1; il.Image = img; il.Parent = c.cell
			else
				local t = Instance.new("TextLabel"); t.AutomaticSize = Enum.AutomaticSize.X; t.Size = UDim2.fromOffset(0, 18); t.BackgroundTransparency = 1
				t.Font = Enum.Font.GothamBlack; t.TextSize = 12; t.TextColor3 = Color3.fromRGB(255, 214, 70)
				t.Text = TXT[k] or Input.Pad(k); t.Parent = c.cell
			end
		end
	end
end
drawKeys()
local collapsed = false
local tipRow = Instance.new("TextLabel"); tipRow.Size = UDim2.new(1, 0, 0, 15); tipRow.BackgroundTransparency = 1; tipRow.LayoutOrder = 99
tipRow.Font = Enum.Font.Gotham; tipRow.TextSize = 11; tipRow.TextColor3 = Color3.fromRGB(170, 170, 150); tipRow.TextXAlignment = Enum.TextXAlignment.Left
tipRow.Text = "double-tap " .. Input.Pad("View") .. " to hide this"; tipRow.Parent = guide

-- ---------- tell the server what we're playing on (it logs PC / Mobile / PlayStation / Xbox) ----------
local DeviceRemote = game.ReplicatedStorage.Squads:WaitForChild("ClientDevice")
local function report() DeviceRemote:FireServer(Input.Device()) end
task.delay(2, report)     -- (after a moment, so a controller plugged in at launch has been seen)

-- ---------- key hints on buttons follow the device: [G] on PC, [R1] / [RB] on a pad, none on a phone ----------
local CS = game:GetService("CollectionService")
local function relabel(o)
	if not (o:IsA("TextLabel") or o:IsA("TextButton")) then return end
	local base = o:GetAttribute("HintBase"); if not base then return end
	local h = Input.Hint(o:GetAttribute("HintKB"), o:GetAttribute("HintPad"))
	-- (HintGold: the key in the HQ dock's gold, the name in white)
	if h ~= "" and o:GetAttribute("HintGold") then o.RichText = true; h = '<font color="#F0C85A">' .. h .. "</font>" end
	o.Text = h ~= "" and (base .. (o:GetAttribute("HintSep") or "  ") .. h) or base
end
local function relabelAll() for _, o in CS:GetTagged("KeyHint") do relabel(o) end end
CS:GetInstanceAddedSignal("KeyHint"):Connect(relabel)
Input.Changed:Connect(function()
	relabelAll(); drawKeys()
	tipRow.Text = "double-tap " .. Input.Pad("View") .. " to hide this"
	report()
end)
task.defer(relabelAll)

-- ---------- virtual cursor for menus ----------
local manual = false     -- turned on by hand with View/Select
local function menuOpen()
	local g = pg:FindFirstChild("Garage"); local m = pg:FindFirstChild("SquadMap"); local f = pg:FindFirstChild("FactoryUI")
	return (g and (g:GetAttribute("Open") or g:GetAttribute("MenuOpen") or g:GetAttribute("InFactory"))) or (m and m:GetAttribute("MapOpen")) or (f and f.Enabled) or false
end
-- a pop-up card (the daily reward, a pack reward...) marks its ScreenGui PadCursor: the cursor comes on over it
local function popupOpen()
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g:GetAttribute("PadCursor") and #g:GetChildren() > 0 then return true end
	end
	return false
end
local cursorOn = false
local function setCursor(on)
	if on == cursorOn then return end
	cursorOn = on
	pcall(function()
		if on then GamepadService:EnableGamepadCursor(nil) else GamepadService:DisableGamepadCursor() end
	end)
end

-- View / Create: tap = cursor on / off, hold = the scoreboard (while held), double-tap = hide / show the guide.
-- (The scoreboard was on R3, which is also the artillery sight in a tank: one button, one action, 5 Dec 2026.)
local selectDown, boardHeld, lastTap = nil, false, 0
local HOLD = 0.35
local function board(on)
	boardHeld = on
	local b = pg:FindFirstChild("PlayerBoard")
	if b then b:SetAttribute("Hold", on or nil) end
end
-- (CAS only sinks View, so Roblox's own Select handling never sees it; the press itself is read from UIS, which
-- still reports a sunk press)
CAS:BindActionAtPriority("PadCursorToggle", function() return Enum.ContextActionResult.Sink end,
	false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonSelect)
UIS.InputBegan:Connect(function(input)
	if input.KeyCode ~= Enum.KeyCode.ButtonSelect then return end
	local t0 = os.clock()
	selectDown = t0
	task.delay(HOLD, function()
		if selectDown == t0 then board(true) end
	end)
end)
UIS.InputEnded:Connect(function(input)
	if input.KeyCode ~= Enum.KeyCode.ButtonSelect then return end
	local down = selectDown
	selectDown = nil
	if boardHeld then board(false) return end
	-- (in a tank you're driving there's no cursor to toggle, so it isn't left on when you climb out)
	if not down or player:GetAttribute("Driving") then return end
	local now = os.clock()
	if now - lastTap < 0.35 then
		-- second tap: the guide, and the first tap's cursor toggle is undone
		collapsed = not collapsed; manual = not manual; lastTap = 0
	else
		manual = not manual; lastTap = now
	end
end)

-- ---------- menus: jump straight between buttons with the stick / D-pad (no slow cursor to drag about) ----------
-- The Garage menu and the factory use Roblox's own button-to-button navigation: a gold frame shows the
-- button you're on, the stick or D-pad moves it to the next one in that direction, (A) presses it. The map
-- still uses the cursor (you point at places on it). [View] switches the cursor on by hand anywhere.
local hl = Instance.new("Frame"); hl.Name = "PadSelection"; hl.BackgroundTransparency = 1; hl.Size = UDim2.fromScale(1, 1)
local hs = Instance.new("UIStroke"); hs.Thickness = 3; hs.Color = Color3.fromRGB(255, 214, 70); hs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; hs.Parent = hl
local hcr = Instance.new("UICorner"); hcr.CornerRadius = UDim.new(0, 6); hcr.Parent = hl
pcall(function() pg.SelectionImageObject = hl end)
local function shown(o, root)
	while o and o ~= root do
		if o:IsA("GuiObject") and not o.Visible then return false end
		if o:IsA("ScreenGui") then return o.Enabled end
		o = o.Parent
	end
	return true
end
local function scrollerOf(b, root)
	local o = b.Parent
	while o and o ~= root do
		if o:IsA("ScrollingFrame") then return o end
		o = o.Parent
	end
	return nil
end
local function usable(b, root)
	if not (b:IsA("GuiButton") and b.Selectable and b.Active ~= false and b:IsDescendantOf(root)) then return false end
	if b.AbsoluteSize.X < 4 or b.AbsoluteSize.Y < 4 then return false end
	local vs = workspace.CurrentCamera.ViewportSize
	local p = b.AbsolutePosition
	-- (a card further down a scrolling list is off the window until it's scrolled to - it still counts)
	if (p.X > vs.X or p.Y > vs.Y or p.X + b.AbsoluteSize.X < 0 or p.Y + b.AbsoluteSize.Y < 0) and not scrollerOf(b, root) then return false end
	return shown(b, nil)
end
-- ---------- scrolling lists (the tank inventory, the index, missions...): the stick walks card to card ----------
-- A selectable ScrollingFrame swallows the selection itself (then the stick only nudges the list, and the menu
-- snapped the selection back to the top), and the cards below the window weren't reachable. So: lists aren't
-- selectable, each card is wired to the card above / below / beside it, and the list scrolls to the one you're on.
local wired = setmetatable({}, { __mode = "k" })
local function wireList(sf, root)
	sf.Selectable = false
	local cards = {}
	for _, b in sf:GetDescendants() do
		if usable(b, root) and scrollerOf(b, root) == sf then table.insert(cards, b) end
	end
	local function ctr(b) return b.AbsolutePosition + b.AbsoluteSize / 2 end
	for _, b in cards do
		local c = ctr(b)
		local best = {}
		for _, o in cards do
			if o ~= b then
				local v = ctr(o) - c
				for dir, d in { Down = Vector2.new(0, 1), Up = Vector2.new(0, -1), Right = Vector2.new(1, 0), Left = Vector2.new(-1, 0) } do
					local along = v.X * d.X + v.Y * d.Y
					if along > 4 then
						local across = math.abs(v.X * d.Y - v.Y * d.X)
						-- (straight down/up/beside first: a card in the same column beats a nearer one off to the side)
						if across < along * 1.5 + 8 then
							local s = along + across * 3
							if not best[dir] or s < best[dir][2] then best[dir] = { o, s } end
						end
					end
				end
			end
		end
		-- (at the list's edge nothing is set, so Roblox's own navigation leaves the list for the buttons around it)
		b.NextSelectionDown = best.Down and best.Down[1] or nil
		b.NextSelectionUp = best.Up and best.Up[1] or nil
		b.NextSelectionRight = best.Right and best.Right[1] or nil
		b.NextSelectionLeft = best.Left and best.Left[1] or nil
	end
	wired[sf] = #cards .. ":" .. tostring(sf.AbsoluteCanvasSize)
end
local nextWire = 0
local function wireLists(root, now)
	if now < nextWire then return end
	nextWire = now + 0.5
	for _, sf in root:GetDescendants() do
		if sf:IsA("ScrollingFrame") and shown(sf, nil) then
			local n = 0
			for _, b in sf:GetDescendants() do if b:IsA("GuiButton") and b.Visible then n += 1 end end
			local key = n .. ":" .. tostring(sf.AbsoluteCanvasSize)
			if wired[sf] ~= key then wireList(sf, root) end
		end
	end
end
-- keep the selected card inside its list's window
local function scrollTo(b, root)
	local sf = scrollerOf(b, root)
	if not sf then return end
	local top = b.AbsolutePosition.Y - sf.AbsolutePosition.Y
	local bottom = top + b.AbsoluteSize.Y
	local h = sf.AbsoluteWindowSize.Y
	local cp = sf.CanvasPosition
	if top < 6 then sf.CanvasPosition = Vector2.new(cp.X, math.max(0, cp.Y + top - 6))
	elseif bottom > h - 6 then sf.CanvasPosition = Vector2.new(cp.X, cp.Y + bottom - h + 6) end
	local left = b.AbsolutePosition.X - sf.AbsolutePosition.X
	local right = left + b.AbsoluteSize.X
	local w = sf.AbsoluteWindowSize.X
	cp = sf.CanvasPosition
	if left < 0 then sf.CanvasPosition = Vector2.new(math.max(0, cp.X + left), cp.Y)
	elseif right > w then sf.CanvasPosition = Vector2.new(cp.X + right - w, cp.Y) end
end
-- which part of the screen the open menu is: the Garage's window (its biggest visible panel) or the factory
local function menuRoot()
	local f = pg:FindFirstChild("FactoryUI")
	if f and f.Enabled then return f end
	local g = pg:FindFirstChild("Garage")
	-- (the HQ panel: its own rows, with the selection on the last option used)
	if g and g:GetAttribute("MenuOpen") then return g:FindFirstChild("HQPanelHolder") end
	if g and g:GetAttribute("Open") then
		local best, ba = nil, 0
		for _, c in g:GetChildren() do
			if c:IsA("GuiObject") and c.Visible then local a = c.AbsoluteSize.X * c.AbsoluteSize.Y; if a > ba then best, ba = c, a end end
		end
		return best
	end
	return nil
end
local function firstButton(root)
	local top = root.AbsolutePosition.Y + 80     -- (below the window's title and tab row: the content first)
	local best, bs, any, as = nil, math.huge, nil, math.huge
	for _, b in root:GetDescendants() do
		if usable(b, root) then
			local p = b.AbsolutePosition
			local s = p.Y * 4 + p.X
			if p.Y >= top and s < bs then best, bs = b, s end
			if s < as then any, as = b, s end
		end
	end
	return best or any
end

-- ---------- never stuck: a crate scene / the factory / a cutscene stop the character while they run; if one
-- ends without giving his legs back (two crate openings back to back saved "speed 0" as his speed), they
-- come back here ----------
local WALK = game:GetService("StarterPlayer").CharacterWalkSpeed
local frozenSince, nextGuard = nil, 0
local function freezerRunning()
	if pg:FindFirstChild("CrateCinematic") or pg:FindFirstChild("CutscenePreview") then return true end
	local f = pg:FindFirstChild("FactoryUI"); if f and f.Enabled then return true end
	local g = pg:FindFirstChild("Garage"); if g and g:GetAttribute("InFactory") then return true end
	return player:GetAttribute("InCutscene") == true   -- (set by CrateCinematic and LegendaryCutscenes for the whole scene)
end
local function guard(now)
	if now < nextGuard then return end
	nextGuard = now + 0.5
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then frozenSince = nil return end
	if hum.WalkSpeed > 0.5 or freezerRunning() then frozenSince = nil return end
	frozenSince = frozenSince or now
	if now - frozenSince < 1.5 then return end
	frozenSince = nil
	hum.WalkSpeed = WALK
	if hum.UseJumpPower then if hum.JumpPower < 1 then hum.JumpPower = 50 end elseif hum.JumpHeight < 0.1 then hum.JumpHeight = 7.2 end
	local mod = player:FindFirstChild("PlayerScripts") and player.PlayerScripts:FindFirstChild("PlayerModule")
	if mod then pcall(function() require(mod):GetControls():Enable() end) end
	local cam = workspace.CurrentCamera
	if cam.CameraType == Enum.CameraType.Scriptable and not menuOpen() then cam.CameraType = Enum.CameraType.Custom; cam.CameraSubject = hum end
	pcall(function() GuiService.SelectedObject = nil end)
	warn("[GamepadControls] character was left frozen - movement restored")
end

-- the menu's own button strip (bottom centre): what each button does in a menu
local menuGuide = Instance.new("TextLabel"); menuGuide.Name = "MenuGuide"; menuGuide.AnchorPoint = Vector2.new(0.5, 1)
menuGuide.Position = UDim2.new(0.5, 0, 1, -14); menuGuide.Size = UDim2.fromOffset(0, 30); menuGuide.AutomaticSize = Enum.AutomaticSize.X
menuGuide.BackgroundColor3 = Color3.fromRGB(20, 22, 18); menuGuide.BackgroundTransparency = 0.2; menuGuide.Font = Enum.Font.GothamBold; menuGuide.TextSize = 15
menuGuide.TextColor3 = Color3.fromRGB(238, 232, 210); menuGuide.Visible = false; menuGuide.Parent = gui
local mgp = Instance.new("UIPadding"); mgp.PaddingLeft = UDim.new(0, 14); mgp.PaddingRight = UDim.new(0, 14); mgp.Parent = menuGuide
local mgc = Instance.new("UICorner"); mgc.CornerRadius = UDim.new(0, 8); mgc.Parent = menuGuide
local function menuText()
	local P = Input.Pad
	local g = pg:FindFirstChild("Garage")
	if g and g:GetAttribute("MenuOpen") then
		menuGuide.Text = string.format("D-pad  move   ·   %s  open   ·   %s / %s  close", P("A"), P("B"), P("RB"))
		return
	end
	menuGuide.Text = string.format("Stick / D-pad  move   ·   %s  press   ·   %s  close   ·   %s / %s  tabs   ·   %s  cursor", P("A"), P("B"), P("LB"), P("RB"), P("View"))
end
menuText(); Input.Changed:Connect(menuText)
task.spawn(function()
	local g = pg:WaitForChild("Garage", 60)
	if g then g:GetAttributeChangedSignal("MenuOpen"):Connect(menuText) end
end)

local wasOpen = false
RunService.RenderStepped:Connect(function()
	guard(os.clock())
	local isPad = Input.Gamepad()
	-- driving a tank yourself (TankDriver has its own sight, crosshair and button list): stand aside
	if player:GetAttribute("Driving") then
		manual = false
		setCursor(false)
		cross.Visible = false; guide.Visible = false; menuGuide.Visible = false
		return
	end
	local open = menuOpen()
	-- (a cursor switched on by hand with View stays on until View again - in menus and out in the world alike)
	if open ~= wasOpen then wasOpen = open end
	local popup = popupOpen()
	local targeting = player:GetAttribute("Targeting") == true
	-- the crate cutscene is driven by the face buttons (its card buttons are pre-selected), so no cursor over it
	local cine = pg:FindFirstChild("CrateCinematic") ~= nil
	local root = (isPad and open and not cine and not manual) and menuRoot() or nil
	-- the cursor only for the map (or when switched on by hand); menus use button-to-button selection
	setCursor(isPad and not targeting and not cine and ((open and not root) or manual or popup))
	if root and not cursorOn and not popup then
		wireLists(root, os.clock())
		local sel = GuiService.SelectedObject
		if not (sel and usable(sel, root)) then
			local b = firstButton(root)
			if b then pcall(function() GuiService.SelectedObject = b end) end
		else
			scrollTo(sel, root)
		end
	end
	-- safety net: out in the world (no menu, no crate scene, no cursor) the controller must always drive the
	-- soldier. If any button has kept the UI selection, the left stick would just move that selection around
	-- and he couldn't walk - so drop it.
	if isPad and not root and not cine and not cursorOn and GuiService.SelectedObject ~= nil then
		pcall(function() GuiService.SelectedObject = nil end)
	end
	cross.Visible = isPad and not cursorOn and not open
	guide.Visible = isPad and not open and not collapsed
	-- (the HQ panel prints its own A / B line in its footer, so no second line over the squad bar)
	local gq = pg:FindFirstChild("Garage")
	menuGuide.Visible = isPad and root ~= nil and not cine and not (gq and gq:GetAttribute("MenuOpen"))
end)

-- consoles: TV-distance UI (Roblox draws its own safe-area; just keep our guide inside it)
if Input.Platform() == "Console" then
	guide.Position = UDim2.new(0.04, 0, 0.88, -60)
end

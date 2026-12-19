--[[
	MenuClient — the HQ menu (replaces the old Garage window; the ScreenGui keeps the name "Garage" and its
	Open / Tab / AtBase attributes so the tutorial and other UI keep working).
	  Left edge:  one HQ button [C] / RB (5 Dec 2026) opening the field-file panel (module HQPanel):
	              SUPPLY Crates [G], Missions [L] · PLATOON Inventory [T], Upgrades [U], Mastery [J] ·
	              THE WAR Campaigns [O], Index [N], Rebirth · COMMAND Party [Y], Settings [P]. Every letter still works.
	  STORE is the button under the Supplies counter (top right).
	  STORE      Supply Crates (any nation). Tanks you have never found show as a black silhouette with "?".
	  INVENTORY  Your platoon slots for a nation + your tanks. Slots you haven't bought are chained shut;
	             buy the next one right there (or in UPGRADES > MAIN > Platoon Size).
	  INDEX      Every vehicle in the war, by nation. Undiscovered ones are silhouettes until you own one
	             or meet it in battle.
	  UPGRADES   Opens the factory (FactoryClient listens to Garage.OpenUpgrades).
	  SETTINGS   FPS counter, shadows, battlefield detail, sound volume, tutorial hints (kept in your profile).
	  DEFENSIVE  [B] emplacements bought with Supplies (MG nest, AT gun) — placed by SupportClient
	  OFFENSIVE  [V] air / artillery support (recon plane, strafing run, bombing run, artillery barrage)
	Tab ids (attribute "Tab"): "Crates" (STORE), "Platoon" (INVENTORY), "Index", "Settings", "Defensive", "Offensive".
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local PPS = game:GetService("ProximityPromptService")
local Lighting = game:GetService("Lighting")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local C = require(SQ:WaitForChild("TankCatalog"))
local ZoneMap = require(SQ:WaitForChild("ZoneMap"))
local Garage = SQ:WaitForChild("Garage")
local Feed = SQ:WaitForChild("SupplyFeed")
local Previews = SQ:WaitForChild("TankPreviews")
local Input = require(SQ:WaitForChild("InputMode"))
local player = Players.LocalPlayer

local COL = {
	Panel = Color3.fromRGB(28, 30, 26), Panel2 = Color3.fromRGB(40, 43, 37), Text = Color3.fromRGB(235, 232, 220),
	Dim = Color3.fromRGB(150, 150, 140), Gold = Color3.fromRGB(240, 200, 90), Accent = Color3.fromRGB(120, 140, 70),
	Tab = Color3.fromRGB(80, 86, 64), Steel = Color3.fromRGB(150, 152, 150), Red = Color3.fromRGB(240, 120, 100),
}
local STD = Color3.fromRGB(120, 125, 115)
local TYPE_NAME = { Light = "Light tank", Medium = "Medium tank", Heavy = "Heavy tank", SPG = "Assault gun", TD = "Tank destroyer", Truck = "Truck", AT = "Anti-tank gun", Artillery = "Self-propelled artillery" }
local NATIONS = { { "USSR", "SOVIET UNION" }, { "US", "UNITED STATES" }, { "Germany", "GERMANY" }, { "Japan", "JAPAN" } }
local function rarCol(id) local r = C.Rarity(id); return r and r.Color or STD end
local function corner(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o; return c end
local function stroke(o, col, th) local s = Instance.new("UIStroke"); s.Color = col; s.Thickness = th or 1.5; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s end
local function frame(parent, size, pos, col, tr)
	local f = Instance.new("Frame"); f.Size = size; f.Position = pos or UDim2.new(); f.BackgroundColor3 = col or COL.Panel
	f.BackgroundTransparency = tr or 0; f.BorderSizePixel = 0; f.Parent = parent; return f
end
local function label(parent, text, size, pos, ts, col, font)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = size; l.Position = pos or UDim2.new()
	l.Text = text; l.TextSize = ts or 14; l.TextColor3 = col or COL.Text; l.Font = font or Enum.Font.GothamBold
	l.TextWrapped = true; l.Parent = parent; return l
end
local function button(parent, text, size, pos, col)
	local b = Instance.new("TextButton"); b.Size = size; b.Position = pos or UDim2.new(); b.BackgroundColor3 = col or COL.Accent
	b.Text = text; b.TextColor3 = COL.Text; b.Font = Enum.Font.GothamBold; b.TextSize = 14; b.AutoButtonColor = true
	b.BorderSizePixel = 0; b.Parent = parent; corner(b, 6)
	-- soft top-lit bevel on every button (multiplies whatever colour the button is given later)
	local g = Instance.new("UIGradient"); g.Rotation = 90
	g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(232, 232, 232)), ColorSequenceKeypoint.new(1, Color3.fromRGB(188, 188, 188)) })
	g.Parent = b
	b.TextStrokeColor3 = Color3.new(0, 0, 0); b.TextStrokeTransparency = 0.75
	return b
end

-- ---------------- 3D previews (colour, or a black silhouette for the unknown) ----------------
local spinning = {}
local previewLoaded = {}
local function viewport(parent, id, spin, silhouette)
	local vf = Instance.new("ViewportFrame"); vf.Size = UDim2.fromScale(1, 1); vf.BackgroundTransparency = 1
	vf.Ambient = Color3.fromRGB(150, 150, 150); vf.LightColor = Color3.fromRGB(255, 245, 230); vf.LightDirection = Vector3.new(-1, -1.4, -0.6)
	vf.Parent = parent
	if silhouette then vf.Ambient = Color3.new(0, 0, 0); vf.LightColor = Color3.new(0, 0, 0); vf.ImageColor3 = Color3.new(0, 0, 0) end
	local src = Previews:FindFirstChild(id)
	-- (the first time a tank is shown its meshes may still be downloading, and the viewport would stay blank or
	--  half-drawn: once they've loaded it is drawn again)
	if src and not previewLoaded[id] then
		task.spawn(function()
			pcall(function() game:GetService("ContentProvider"):PreloadAsync({ src }) end)
			previewLoaded[id] = true
			if vf.Parent then
				for _, c in vf:GetChildren() do if c:IsA("Model") then local n = c:Clone(); c:Destroy(); n.Parent = vf end end
			end
		end)
	end
	if src then
		local m = src:Clone(); m.Parent = vf
		if silhouette then for _, d in m:GetDescendants() do if d:IsA("SurfaceAppearance") then d:Destroy() elseif d:IsA("BasePart") then d.Color = Color3.new(0, 0, 0); d.Material = Enum.Material.SmoothPlastic end end end
		local cf, size = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() - cf.Position)
		local cam = Instance.new("Camera"); cam.FieldOfView = 32; vf.CurrentCamera = cam; cam.Parent = vf
		local r = size.Magnitude * 1.25
		local ang = math.rad(215)
		local function place() cam.CFrame = CFrame.lookAt(Vector3.new(math.sin(ang) * r, r * 0.42, math.cos(ang) * r), Vector3.new(0, -size.Y * 0.1, 0)) end
		place()
		if spin then spinning[vf] = function(dt) ang += dt * 0.5; place() end end
		vf.Destroying:Connect(function() spinning[vf] = nil end)
	end
	if silhouette then
		local q = label(parent, "?", UDim2.fromScale(1, 1), nil, 34, Color3.fromRGB(210, 210, 200), Enum.Font.GothamBlack)
		q.TextStrokeTransparency = 0.3; q.ZIndex = vf.ZIndex + 2
	end
	return vf
end
RunService.RenderStepped:Connect(function(dt) for vf, f in spinning do if vf.Parent then f(dt) end end end)

-- ---------------- chains over a locked slot ----------------
-- four chains run in from the box's corners to a padlock in the middle
local function chains(box, w, h)
	local shade = frame(box, UDim2.fromScale(1, 1), nil, Color3.new(0, 0, 0), 0.5); shade.ZIndex = 5; corner(shade, 6)
	local cx, cy = w / 2, h / 2
	for _, c in { { 0, 0 }, { w, 0 }, { 0, h }, { w, h } } do
		local dx, dy = cx - c[1], cy - c[2]
		local len = math.sqrt(dx * dx + dy * dy) - 12
		local ang = math.deg(math.atan2(dy, dx))
		local n = math.max(3, math.floor(len / 9))
		for k = 0, n - 1 do
			local t = (k + 0.5) / n * len / (len + 12)
			local px, py = c[1] + dx * t, c[2] + dy * t
			local link = frame(box, UDim2.fromOffset(k % 2 == 0 and 12 or 9, k % 2 == 0 and 7 or 3), UDim2.fromOffset(px, py), Color3.new(0, 0, 0), k % 2 == 0 and 1 or 0)
			link.AnchorPoint = Vector2.new(0.5, 0.5); link.Rotation = ang; link.ZIndex = 6
			if k % 2 == 0 then corner(link, 4); stroke(link, COL.Steel, 2) else link.BackgroundColor3 = COL.Steel; corner(link, 2) end
		end
	end
	local shackle = frame(box, UDim2.fromOffset(16, 14), UDim2.fromOffset(cx, cy - 9), Color3.new(0, 0, 0), 1)
	shackle.AnchorPoint = Vector2.new(0.5, 0.5); shackle.ZIndex = 7; corner(shackle, 8); stroke(shackle, Color3.fromRGB(190, 160, 70), 3)
	local body = frame(box, UDim2.fromOffset(24, 18), UDim2.fromOffset(cx, cy + 3), Color3.fromRGB(196, 160, 60)); body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.ZIndex = 8; corner(body, 3)
	local hole = frame(body, UDim2.fromOffset(4, 7), UDim2.fromOffset(10, 5), Color3.fromRGB(40, 30, 10)); hole.ZIndex = 9; corner(hole, 2)
end

-- ---------------- screen gui, HUD ----------------
local gui = Instance.new("ScreenGui"); gui.Name = "Garage"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")
local openUpgrades = Instance.new("BindableEvent"); openUpgrades.Name = "OpenUpgrades"; openUpgrades.Parent = gui

local hud = frame(gui, UDim2.fromOffset(250, 40), UDim2.new(1, -262, 0, 58), COL.Panel, 0.15); corner(hud, 8)
local SupplyIcon = require(game.ReplicatedStorage.Squads:WaitForChild("SupplyIcon"))
SupplyIcon.Make(hud, 28, UDim2.fromOffset(8, 6))
local supLbl = label(hud, "Supplies 0", UDim2.new(1, -46, 1, 0), UDim2.fromOffset(42, 0), 16, COL.Gold)
supLbl.TextXAlignment = Enum.TextXAlignment.Left
local platLbl = label(hud, "", UDim2.fromOffset(110, 40), UDim2.new(1, -118, 0, 0), 12, COL.Dim, Enum.Font.Gotham)
platLbl.TextXAlignment = Enum.TextXAlignment.Right
-- (the banners and the "progress not saving" line: HudNotices)
local Notices = require(script:WaitForChild("HudNotices")); Notices.Init(gui, hud, COL)
-- MANPOWER (the battle resource support is called in with): a bar under the Supplies counter
-- (to the left of the Supplies counter, the same height)
local mpBox = frame(gui, UDim2.fromOffset(150, 40), UDim2.new(1, -420, 0, 58), COL.Panel, 0.15); corner(mpBox, 8)
mpBox.Name = "ManpowerHUD"
local mpFill = frame(mpBox, UDim2.new(0, 0, 1, -8), UDim2.fromOffset(4, 4), Color3.fromRGB(96, 132, 70), 0.25); corner(mpFill, 6)
local mpLbl = label(mpBox, "Manpower 0", UDim2.new(1, -12, 1, 0), UDim2.fromOffset(8, 0), 13, Color3.fromRGB(215, 240, 190), Enum.Font.GothamBlack)
mpLbl.TextXAlignment = Enum.TextXAlignment.Left; mpLbl.ZIndex = 3
local function refreshMP()
	local v, mx = player:GetAttribute("Manpower"), player:GetAttribute("ManpowerMax") or 300
	mpBox.Visible = v ~= nil
	v = v or 0
	mpLbl.Text = "MANPOWER " .. math.floor(v) .. "/" .. mx
	mpFill.Size = UDim2.new(math.clamp(v / mx, 0, 1), -8, 1, -8)
end
player:GetAttributeChangedSignal("Manpower"):Connect(refreshMP)
player:GetAttributeChangedSignal("ManpowerMax"):Connect(refreshMP)
refreshMP()
local function refreshHud()
	supLbl.Text = "Supplies  " .. (player:GetAttribute("Supplies") or 0)
	platLbl.Text = "Platoon " .. (player:GetAttribute("Unlocked") or 1) .. " / 6"
end
for _, a in { "Supplies", "Unlocked" } do player:GetAttributeChangedSignal(a):Connect(refreshHud) end
refreshHud()
local function atBase()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local area = workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(workspace.Areas:GetAttribute("Active") or "")
	local camp = area and area:FindFirstChild("Zones") and area.Zones:FindFirstChild("BaseCampArea")
	if not hrp or not camp then return false end
	local l = camp.CFrame:PointToObjectSpace(hrp.Position)
	return math.abs(l.X) <= camp.Size.X / 2 and math.abs(l.Z) <= camp.Size.Z / 2
end
local safeBadge = label(gui, "SAFE ZONE · BASE CAMP", UDim2.fromOffset(250, 22), UDim2.new(1, -262, 0, 32), 13, Color3.fromRGB(150, 235, 140))
safeBadge.BackgroundColor3 = Color3.fromRGB(28, 44, 28); safeBadge.BackgroundTransparency = 0.2; corner(safeBadge, 6)
safeBadge.Visible = false
local SafeBadge = require(script:WaitForChild("SafeBadge"))   -- (follows the driven tank / the platoon, not the character)
task.spawn(function()
	while true do
		local b = atBase()
		safeBadge.Visible = SafeBadge.Show(b)
		gui:SetAttribute("AtBase", b)
		task.wait(0.4)
	end
end)
local feedY = 0
-- the air war's running commentary (planes shot down, collisions): small lines stacked at the top, not the
-- big banner - in a raid they come thick and fast
local airLines = {}
local function airLine(text)
	-- (small: a quiet line, not a shout)
	local l = label(gui, text, UDim2.fromOffset(300, 16), UDim2.new(0.5, -150, 0, 150), 10, COL.Text, Enum.Font.GothamMedium)
	l.BackgroundColor3 = COL.Panel; l.BackgroundTransparency = 0.5; l.TextStrokeTransparency = 0.85; corner(l, 4)
	if text:find("^YOUR") or text:find("^Your") then l.TextColor3 = Color3.fromRGB(255, 160, 130) elseif text:find("^ENEMY") or text:find("^Enemy") then l.TextColor3 = Color3.fromRGB(170, 235, 150) end
	table.insert(airLines, 1, l)
	while #airLines > 3 do table.remove(airLines):Destroy() end
	for k, x in airLines do x.Position = UDim2.new(0.5, -150, 0, 150 + (k - 1) * 18) end
	task.delay(4, function()
		if not l.Parent then return end
		TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 1, BackgroundTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.65)
		local i = table.find(airLines, l); if i then table.remove(airLines, i) end
		l:Destroy()
	end)
end
Feed.OnClientEvent:Connect(function(amount, reason)
	if amount == 0 and reason and (reason:find("SHOT DOWN") or reason:find("shot down") or reason:find("mid%-air")) then airLine(reason) return end
	if amount == 0 then Notices.Banner(reason or "") return end   -- (stacked, never on top of each other: HudNotices)
	local l = label(gui, "+" .. amount .. "  " .. (reason or ""), UDim2.fromOffset(420, 20), UDim2.new(1, -432, 0, (gui:GetAttribute("FeedY") or 140) + feedY), 14, COL.Gold)
	l.TextXAlignment = Enum.TextXAlignment.Right; l.TextStrokeTransparency = 0.5; l.TextWrapped = false
	l.TextScaled = true; do local c = Instance.new("UITextSizeConstraint"); c.MaxTextSize = 14; c.MinTextSize = 9; c.Parent = l end
	feedY = (feedY + 20) % 100
	TweenService:Create(l, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1, Position = l.Position - UDim2.fromOffset(0, 18) }):Play()
	task.delay(2.5, function() l:Destroy() end)
end)

-- ---------------- the HQ button and its field-file panel (left edge) ----------------
-- (owner, 5 Dec 2026: Option A, labelled HQ - one button that opens the options, instead of the ten-button dock.
--  The panel itself is the HQPanel module: this script is at Roblox's size limit. [[Menu Rework Proposal]])
-- id, name, key, colour, group, the line under the name (PC). Order = the panel's order (and the window's LB / RB).
local DOCK = {
	{ "Crates", "CRATES", "G", Color3.fromRGB(150, 110, 40), "SUPPLY", "Open supply crates" },
	{ "Missions", "MISSIONS", "L", Color3.fromRGB(150, 70, 44), "SUPPLY", "Daily and weekly orders" },
	{ "Platoon", "INVENTORY", "T", Color3.fromRGB(70, 90, 60), "PLATOON", "Your tanks and platoon slots" },
	{ "Upgrades", "UPGRADES", "U", Color3.fromRGB(120, 70, 46), "PLATOON", "The factory" },
	{ "Mastery", "MASTERY", "J", Color3.fromRGB(128, 104, 40), "PLATOON", "Master each tank" },
	{ "Campaigns", "CAMPAIGNS", "O", Color3.fromRGB(46, 70, 110), "THE WAR", "Choose your front" },
	{ "Index", "INDEX", "N", Color3.fromRGB(60, 78, 96), "THE WAR", "Every vehicle of the war" },
	{ "Rebirth", "REBIRTH", nil, Color3.fromRGB(104, 44, 98), "THE WAR", "Begin the war again" },
	-- (co-op: PartyClient's orders sheet, not a tab of this window)
	{ "Party", "PARTY", "Y", Color3.fromRGB(52, 92, 104), "COMMAND", "Co-op with friends" },
	{ "Settings", "SETTINGS", "P", Color3.fromRGB(64, 64, 60), "COMMAND", "Sound, graphics, hints" },
}
-- toggle the party sheet (PartyClient listens for PlayerGui.PartyUI's Toggle attribute)
local function toggleParty()
	local pu = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("PartyUI")
	if pu then pu:SetAttribute("Toggle", (pu:GetAttribute("Toggle") or 0) + 1) end
end
-- one 1024 square sheet, 4 per row: crate, tank, medal, book, wrench, rebirth, bag, gear, clipboard, calendar
local DOCK_ICONS = "rbxassetid://114881326296212"
local DOCK_CELL = { Crates = 0, Platoon = 1, Mastery = 2, Index = 3, Upgrades = 4, Rebirth = 5, Store = 6, Settings = 7, Missions = 8 }
local hqOnButton      -- (set once the window exists: the button closes an open window first)
local HQ = require(script:WaitForChild("HQPanel")).new(gui, {
	Items = DOCK, Icons = DOCK_ICONS, Cells = DOCK_CELL, Input = Input,
	OnButton = function() if hqOnButton then hqOnButton() end end,
	-- the button hides (and the panel shuts) while driving, in the factory, with the map open, and in a crate
	-- scene or a film
	Blocked = function()
		if player:GetAttribute("Driving") or gui:GetAttribute("InFactory") or player:GetAttribute("InCutscene") == true then return true end
		local pg = player:FindFirstChild("PlayerGui")
		if not pg then return false end
		if pg:FindFirstChild("CrateCinematic") or pg:FindFirstChild("CutscenePreview") then return true end
		local sm = pg:FindFirstChild("SquadMap"); local mp = sm and sm:FindFirstChild("MapPanel", true)
		return mp ~= nil and mp.Visible
	end,
	-- (the tutorial's step box, top-left: the panel's top stays below it)
	TutorialBottom = function()
		local tu = player.PlayerGui:FindFirstChild("Tutorial")
		if not tu then return 0 end
		local y = 0
		for _, c in tu:GetChildren() do
			if c:IsA("Frame") and c.Visible and c.AbsoluteSize.X >= 200 and c.AbsolutePosition.X < 120 then y = math.max(y, c.AbsolutePosition.Y + c.AbsoluteSize.Y) end
		end
		return y
	end,
})
-- (the rows keep the old dock's names and roles: the click handler, the badges, the tutorial and PartyClient)
local dockBtns = HQ.Rows
local dockMarks = HQ.Marks
local function dockMark()
	local open, t = gui:GetAttribute("Open") == true, gui:GetAttribute("Tab")
	for id, m in dockMarks do m.Visible = open and t == id end
end
gui:GetAttributeChangedSignal("Open"):Connect(dockMark); gui:GetAttributeChangedSignal("Tab"):Connect(dockMark)

-- ---------------- right side: DEFENSIVE (shield) / OFFENSIVE (bullets) ----------------
local side = frame(gui, UDim2.fromOffset(84, 2 * 92 + 28), UDim2.new(1, -12, 0.5, 20), COL.Panel, 0.2)
side.AnchorPoint = Vector2.new(1, 0.5); corner(side, 8)
do local sh = label(side, "SUPPORT", UDim2.new(1, -6, 0, 12), nil, 10, COL.Gold, Enum.Font.GothamBlack); sh.LayoutOrder = 0; sh.TextWrapped = false end
local sideList = Instance.new("UIListLayout"); sideList.Padding = UDim.new(0, 6); sideList.HorizontalAlignment = Enum.HorizontalAlignment.Center
sideList.VerticalAlignment = Enum.VerticalAlignment.Center; sideList.SortOrder = Enum.SortOrder.LayoutOrder; sideList.Parent = side
local function iconButton(id, caption, key, col, order)
	local b = button(side, "", UDim2.fromOffset(74, 86), nil, col); b.Name = id
	b.LayoutOrder = order; b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 5)
	-- (icon well: the same darker rounded square the HQ dock's glyphs sit in)
	local well = frame(b, UDim2.fromOffset(62, 52), UDim2.new(0.5, -31, 0, 5), Color3.new(0, 0, 0), 0.72); corner(well, 5)
	local icon = frame(b, UDim2.fromOffset(64, 56), UDim2.new(0.5, -32, 0, 3), COL.Panel, 1)
	local cap = label(b, caption .. "\n[" .. key .. "]", UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 1, -28), 10, COL.Text, Enum.Font.GothamBold)
	cap.RichText = true; cap.TextStrokeTransparency = 0.8; cap:SetAttribute("HintGold", true)
	cap:SetAttribute("HintBase", caption); cap:SetAttribute("HintKB", key); cap:SetAttribute("HintSep", "\n")
	if id == "Offensive" then cap:SetAttribute("HintPad", "LB") end
	game:GetService("CollectionService"):AddTag(cap, "KeyHint")
	return b, icon
end
-- the two button pictures (Art Director, owner picked C + C, 5 Dec 2026; art/hud/support_*_128x112.png):
-- DEFENSIVE a riveted steel shield, OFFENSIVE three artillery rounds
local function iconArt(holder, img)
	local im = Instance.new("ImageLabel"); im.Name = "Art"; im.BackgroundTransparency = 1
	im.Size = UDim2.fromScale(1, 1); im.ScaleType = Enum.ScaleType.Fit; im.Image = img; im.Parent = holder
	return im
end
local defBtn, shieldIcon = iconButton("Defensive", "DEFENSIVE", "B", Color3.fromRGB(56, 86, 112), 1)
iconArt(shieldIcon, "rbxassetid://139015602134851")
local offBtn, ammoIcon = iconButton("Offensive", "OFFENSIVE", "V", Color3.fromRGB(128, 52, 42), 2)
iconArt(ammoIcon, "rbxassetid://108921032490513")
gui:GetAttributeChangedSignal("InFactory"):Connect(function() side.Visible = not gui:GetAttribute("InFactory") end)

-- ---------------- window ----------------
local win = frame(gui, UDim2.fromOffset(820, 556), UDim2.fromScale(0.5, 0.5), COL.Panel, 0.04)
win.AnchorPoint = Vector2.new(0.5, 0.5); win.Visible = false; corner(win, 10); stroke(win, Color3.fromRGB(90, 90, 70), 2)
local sizer = Instance.new("UIScale"); sizer.Parent = win
-- (the safe area below Roblox's top bar, clear of a notch; a phone gets the whole short screen and a thumb-sized
--  close button: module WindowFit, play-test v1570)
local WinFit = require(script:WaitForChild("WindowFit"))
local function fit() WinFit.Fit(win, sizer, HQ.catcher) end
-- (phone: the pages' fixed-height columns - laid out for the 556-tall window - follow the window's height)
task.spawn(function()
	while true do
		task.wait(0.4)
		if win.Visible and win:GetAttribute("Phone") then
			for _, page in win:GetChildren() do
				if page:IsA("Frame") and page.Size.Y.Scale == 1 then
					for _, d in page:GetDescendants() do
						if d:IsA("GuiObject") and d.Size.Y.Scale == 0 and d.Size.Y.Offset >= 380 and d.Position.Y.Scale == 0 and not d:GetAttribute("PhoneFit") then
							d:SetAttribute("PhoneFit", true)
							d.Size = UDim2.new(d.Size.X.Scale, d.Size.X.Offset, 1, -d.Position.Y.Offset)
						end
					end
				end
			end
		end
	end
end)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit); fit()
local title = label(win, "CRATES", UDim2.fromOffset(170, 40), UDim2.fromOffset(18, 6), 22, COL.Text, Enum.Font.GothamBlack)
title.TextXAlignment = Enum.TextXAlignment.Left
-- the open tab's icon beside the title (same sheet as the dock)
local titleIcon = Instance.new("ImageLabel"); titleIcon.BackgroundTransparency = 1; titleIcon.Size = UDim2.fromOffset(28, 28)
titleIcon.Position = UDim2.fromOffset(18, 12); titleIcon.Image = DOCK_ICONS; titleIcon.ImageRectSize = Vector2.new(256, 256)
titleIcon.ImageColor3 = COL.Gold; titleIcon.Visible = false; titleIcon.Parent = win
-- a gentle top-lit shade on the window and a gold hairline under the header
local winGrad = Instance.new("UIGradient"); winGrad.Rotation = 90
winGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)), ColorSequenceKeypoint.new(0.18, Color3.fromRGB(225, 225, 225)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 200, 200)) })
winGrad.Parent = win
local hair = frame(win, UDim2.new(1, -36, 0, 1), UDim2.fromOffset(18, 46), COL.Gold, 0.55)
local hairG = Instance.new("UIGradient"); hairG.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) }); hairG.Parent = hair
-- War Bonds (the premium currency): a little green bond certificate with a gold star
local BONDS = (require(game.ReplicatedStorage.Squads:WaitForChild("PassConfig")).Bonds) or { Name = "War Bonds", ElitePrice = 100, Packs = {} }
local BOND_COL = Color3.fromRGB(120, 200, 120)
local ELITE_COL = Color3.fromRGB(150, 70, 190)
-- the War Bond: an engraved bond certificate with its gold seal (the image is drawn wider than the old badge, so
-- it's given a little more room and centred on where the badge sat)
local BOND_IMAGE = "rbxassetid://124301552986095"
local function bondIcon(parent, size, pos)
	local f = Instance.new("ImageLabel"); f.BackgroundTransparency = 1; f.Image = BOND_IMAGE; f.ScaleType = Enum.ScaleType.Fit
	f.Size = UDim2.fromOffset(size * 1.3, size * 0.9); f.Position = (pos or UDim2.new()) + UDim2.fromOffset(-size * 0.15, -size * 0.1)
	f.Parent = parent
	return f
end
local winBonds = label(win, "", UDim2.fromOffset(90, 40), UDim2.new(1, -366, 0, 6), 16, BOND_COL)
winBonds.TextXAlignment = Enum.TextXAlignment.Right
local bondImg = bondIcon(win, 24, UDim2.new(1, -272, 0, 17))
-- (the DEFENSIVE / OFFENSIVE tabs show the MANPOWER support is paid in here instead: the bare green Bonds
--  number read as Manpower there - "25" against the HUD's 164)
local headMP = false
local function setBondText()
	bondImg.Visible = not headMP
	if headMP then
		winBonds.Text = "MANPOWER " .. math.floor(player:GetAttribute("Manpower") or 0) .. "/" .. (player:GetAttribute("ManpowerMax") or 300)
		winBonds.Size = UDim2.fromOffset(210, 40); winBonds.Position = UDim2.new(1, -456, 0, 6); winBonds.TextColor3 = Color3.fromRGB(190, 230, 150)
	else
		winBonds.Text = tostring(player:GetAttribute("Bonds") or 0)
		winBonds.Size = UDim2.fromOffset(90, 40); winBonds.Position = UDim2.new(1, -366, 0, 6); winBonds.TextColor3 = BOND_COL
	end
end
setBondText()
for _, a in { "Bonds", "Manpower", "ManpowerMax" } do player:GetAttributeChangedSignal(a):Connect(function() if a == "Bonds" or headMP then setBondText() end end) end
local winSup = label(win, "", UDim2.fromOffset(150, 40), UDim2.new(1, -242, 0, 6), 16, COL.Gold)
winSup.TextXAlignment = Enum.TextXAlignment.Right
SupplyIcon.Make(win, 26, UDim2.new(1, -86, 0, 13))
local closeBtn = button(win, "X", UDim2.fromOffset(36, 32), UDim2.new(1, -46, 0, 10), Color3.fromRGB(120, 50, 40))
-- the tab bar: every part of the HQ is one click (or one LB / RB) from any other
-- (in the HQ panel's order)
local TABS = { { "Crates", "CRATES" }, { "Missions", "MISSIONS" }, { "Platoon", "INVENTORY" }, { "Upgrades", "UPGRADES" }, { "Mastery", "MASTERY" },
	{ "Index", "INDEX" }, { "Rebirth", "REBIRTH" }, { "Store", "STORE" } }
-- (Settings is a window of its own: no tab bar - more room - and nothing to switch to from it)
local tabBar = frame(win, UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 50), Color3.fromRGB(20, 21, 18), 0.1); corner(tabBar, 8)
local tbl = Instance.new("UIListLayout"); tbl.FillDirection = Enum.FillDirection.Horizontal; tbl.Padding = UDim.new(0, 4)
tbl.HorizontalAlignment = Enum.HorizontalAlignment.Center; tbl.VerticalAlignment = Enum.VerticalAlignment.Center; tbl.SortOrder = Enum.SortOrder.LayoutOrder; tbl.Parent = tabBar
WinFit.Parts(win, closeBtn, tabBar)
HQ.CoverWin = win      -- (the HQ button steps aside wherever it would sit on the open window)
local padL = label(tabBar, "", UDim2.fromOffset(34, 26), nil, 12, COL.Gold, Enum.Font.GothamBlack); padL.LayoutOrder = 0
local padR = label(tabBar, "", UDim2.fromOffset(34, 26), nil, 12, COL.Gold, Enum.Font.GothamBlack); padR.LayoutOrder = 99
local tabBtns, tabLines = {}, {}
local TABCOL = { Store = Color3.fromRGB(40, 110, 64) }
for _, d in DOCK do TABCOL[d[1]] = d[4] end
for k, t in TABS do
	local b = button(tabBar, "", UDim2.fromOffset(84, 28), nil, TABCOL[t[1]] or COL.Panel2)
	b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 5)
	b.LayoutOrder = k; b.Name = "Tab_" .. t[1]; b.ClipsDescendants = true
	local cell = DOCK_CELL[t[1]]
	if cell then
		local well = frame(b, UDim2.fromOffset(20, 20), UDim2.new(0, 4, 0.5, -10), Color3.new(0, 0, 0), 0.72); corner(well, 5)
		local ic = Instance.new("ImageLabel"); ic.BackgroundTransparency = 1; ic.Size = UDim2.fromOffset(16, 16); ic.Position = UDim2.fromOffset(2, 2)
		ic.Image = DOCK_ICONS; ic.ImageRectSize = Vector2.new(256, 256); ic.ImageRectOffset = Vector2.new((cell % 4) * 256, math.floor(cell / 4) * 256); ic.Parent = well
	end
	local nm = label(b, t[2], UDim2.new(1, -30, 1, 0), UDim2.fromOffset(27, 0), 10, COL.Text, Enum.Font.GothamBold)
	nm.TextXAlignment = Enum.TextXAlignment.Left; nm.TextWrapped = false; nm.TextScaled = true; nm.TextStrokeTransparency = 0.8
	local tc = Instance.new("UITextSizeConstraint"); tc.MaxTextSize = 10; tc.MinTextSize = 7; tc.Parent = nm
	-- the open tab: the HQ dock's gold bar on the left edge
	local ln = frame(b, UDim2.new(0, 3, 1, -10), UDim2.fromOffset(0, 5), COL.Gold); corner(ln, 2); ln.Visible = false
	tabBtns[t[1]] = b; tabLines[t[1]] = ln
end
-- (LB / RB step through the tabs on a controller)
local function padHints()
	local pad = Input.Gamepad()
	padL.Text = pad and ("◀ " .. Input.Pad("LB")) or ""; padR.Text = pad and (Input.Pad("RB") .. " ▶") or ""
	padL.Visible = pad; padR.Visible = pad
end
Input.Changed:Connect(padHints); padHints()
local body = frame(win, UDim2.new(1, -24, 1, -100), UDim2.fromOffset(12, 92), COL.Panel, 1)
-- jumping between tabs from inside one (set once open() exists, below)
local jumpTo
local masteryFocus = nil

local state = nil
local function pull()
	local ok, s = pcall(function() return Garage:InvokeServer("Get") end)
	if ok and s then state = s end
	return state
end
local function owns(id) return state and (state.Owned[id] or 0) > 0 end
local function discovered(id)
	if owns(id) or (state and state.Seen and state.Seen[id]) then return true end
	-- tanks issued to you on a front (they sit in your slots) are known too
	if state and state.Slots then for _, sl in state.Slots do for _, x in sl do if x == id then return true end end end end
	return false
end
local function setSupText() winSup.Text = "Supplies  " .. (player:GetAttribute("Supplies") or 0) end
player:GetAttributeChangedSignal("Supplies"):Connect(setSupText)

local function statBars(parent, t, y)
	local rows = {
		{ "Front armour", (t.FrontArmour or 0) / 150, (t.FrontArmour or 0) .. " mm" }, { "Penetration", (t.Pen or 0) / 150, (t.Pen or 0) .. " mm" },
		{ "Fire rate", (1 / (t.Reload or 8)) / (1 / 2.4), string.format("%.1f s", t.Reload or 8) }, { "HE blast", (t.Power or 0) / 2.6, (t.Caliber or 0) .. " mm" },
		{ "Health", (t.Health or 0) / 180, tostring(t.Health or 0) }, { "Speed", (t.Speed or 0) / 16, tostring(t.Speed or 0) },
	}
	for k, r in rows do
		local yy = y + (k - 1) * 20
		local v = label(parent, r[3], UDim2.fromOffset(60, 18), UDim2.new(1, -60, 0, yy), 11, COL.Text, Enum.Font.Gotham)
		v.TextXAlignment = Enum.TextXAlignment.Right
		local l = label(parent, r[1], UDim2.fromOffset(78, 18), UDim2.fromOffset(0, yy), 12, COL.Dim, Enum.Font.Gotham)
		l.TextXAlignment = Enum.TextXAlignment.Left
		local bg = frame(parent, UDim2.new(1, -146, 0, 8), UDim2.fromOffset(82, yy + 5), Color3.fromRGB(60, 62, 55)); corner(bg, 4)
		frame(bg, UDim2.fromScale(math.clamp(r[2], 0.05, 1), 1), nil, COL.Accent).Name = "Fill"
	end
end
local function weakSpots(t)
	local a = t.Armour and C.Armour and C.Armour[t.Armour]
	if not a then return nil end
	local out = {}
	local NAMES = { Driver = "driver's plate", Visor = "driver's visor", Lower = "lower glacis", Mantlet = "gun mantlet", Side = "sides", Rear = "rear", Top = "roof", Roof = "turret roof" }
	for _, part in { a.Hull or {}, a.Turret or {} } do
		for k, v in part do if type(v) == "table" and v.Weak then table.insert(out, NAMES[k] or k) end end
	end
	return #out > 0 and table.concat(out, ", ") or nil
end

-- ---------------- STORE ----------------
local opening = false
local doOpen = nil
local storeCrate = nil
-- moving to another front: the store and inventory open on that front's crate and nation next time
player:GetAttributeChangedSignal("Area"):Connect(function() storeCrate = nil; state = nil end)
local function frontFaction() return (state and state.Front) or (ZoneMap.Def and ZoneMap.Def.Player) or "USSR" end
local showCrates
-- ---------- crate artwork: a stencilled wooden supply crate, painted for its front, with the nation's mark ----------
local CRATE_PAINT = {
	Pacific = Color3.fromRGB(86, 98, 58), JSaipan = Color3.fromRGB(96, 118, 58), JGuadalcanal = Color3.fromRGB(86, 98, 58), JShuri = Color3.fromRGB(92, 130, 70), Leningrad = Color3.fromRGB(86, 98, 56), Paris = Color3.fromRGB(104, 108, 110),
	Moscow = Color3.fromRGB(206, 210, 208), Stalingrad = Color3.fromRGB(150, 116, 74), Tunisia = Color3.fromRGB(196, 170, 118),
	Kursk = Color3.fromRGB(96, 104, 60), DDay = Color3.fromRGB(92, 98, 64), Normandy = Color3.fromRGB(84, 96, 58),
	Bastogne = Color3.fromRGB(214, 216, 212), Bulge = Color3.fromRGB(214, 216, 212), Vienna = Color3.fromRGB(120, 108, 78), Berlin = Color3.fromRGB(132, 118, 102), Okinawa = Color3.fromRGB(92, 130, 70), NewGuinea = Color3.fromRGB(70, 104, 56),
	UKArras = Color3.fromRGB(104, 92, 64), UKAlamein = Color3.fromRGB(196, 170, 120), UKCassino = Color3.fromRGB(92, 92, 66), UKGold = Color3.fromRGB(84, 84, 62),
	UKCaen = Color3.fromRGB(84, 84, 62), UKArnhem = Color3.fromRGB(84, 84, 62), UKReichswald = Color3.fromRGB(84, 84, 62),
}
CRATE_PAINT.JLuzon = Color3.fromRGB(150, 140, 116); CRATE_PAINT.JKyushu = Color3.fromRGB(104, 112, 64)
CRATE_PAINT.JNagasaki = Color3.fromRGB(110, 106, 96); CRATE_PAINT.JHiroshima = Color3.fromRGB(110, 106, 96); CRATE_PAINT.JTokyo = Color3.fromRGB(84, 80, 74)
CRATE_PAINT.JIwoJima = Color3.fromRGB(70, 66, 60)
CRATE_PAINT.JLeyte = Color3.fromRGB(78, 104, 50)
CRATE_PAINT.JPeleliu = Color3.fromRGB(120, 124, 82)
CRATE_PAINT.JBuna = Color3.fromRGB(70, 104, 56)
local function nationMark(parent, faction, px, z)
	if faction == "US" then
		local star = label(parent, "★", UDim2.fromOffset(px, px), UDim2.fromScale(0.5, 0.5), px, Color3.fromRGB(240, 238, 228), Enum.Font.GothamBlack)
		star.AnchorPoint = Vector2.new(0.5, 0.5); star.ZIndex = z
		local ring = frame(parent, UDim2.fromOffset(px * 1.05, px * 1.05), UDim2.fromScale(0.5, 0.5), Color3.new(0, 0, 0), 1)
		ring.AnchorPoint = Vector2.new(0.5, 0.5); ring.ZIndex = z; corner(ring, px); stroke(ring, Color3.fromRGB(240, 238, 228), math.max(1.5, px / 14))
	elseif faction == "USSR" then
		local star = label(parent, "★", UDim2.fromOffset(px, px), UDim2.fromScale(0.5, 0.5), px * 1.1, Color3.fromRGB(200, 40, 34), Enum.Font.GothamBlack)
		star.AnchorPoint = Vector2.new(0.5, 0.5); star.ZIndex = z; star.TextStrokeTransparency = 0.4
	else
		-- Balkenkreuz: black cross with white edges
		for _, d in { { px * 0.86, px * 0.3 }, { px * 0.3, px * 0.86 } } do
			local w = frame(parent, UDim2.fromOffset(d[1] + 4, d[2] + 4), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(235, 235, 230)); w.AnchorPoint = Vector2.new(0.5, 0.5); w.ZIndex = z
		end
		for _, d in { { px * 0.86, px * 0.3 }, { px * 0.3, px * 0.86 } } do
			local k = frame(parent, UDim2.fromOffset(d[1], d[2]), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(20, 20, 20)); k.AnchorPoint = Vector2.new(0.5, 0.5); k.ZIndex = z + 1
		end
	end
end
-- the crate in 3D (ReplicatedStorage.Squads.CrateModels): a painted wooden crate on its front's ground, dressed
-- for the front; the big one in the store sways gently
local CrateModels = require(SQ:WaitForChild("CrateModels"))
local function crateArt(parent, cid, px, sway)
	local cr = C.AreaCrates[cid] or C.AreaCrates.Pacific
	local holder = frame(parent, UDim2.fromOffset(px * 1.25, px * 1.15), UDim2.fromScale(0.5, 0.5), COL.Panel, 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	local vf = Instance.new("ViewportFrame"); vf.Size = UDim2.fromScale(1, 1); vf.BackgroundTransparency = 1
	vf.Ambient = Color3.fromRGB(120, 118, 112); vf.LightColor = Color3.fromRGB(255, 240, 214); vf.LightDirection = Vector3.new(-0.8, -1.2, -0.9)
	vf.Parent = holder
	local ok, m = pcall(CrateModels.Build, cid, cr.Faction)
	if not ok then warn("[Crate art] " .. tostring(m)) return holder end
	m.Parent = vf
	local cam = Instance.new("Camera"); cam.FieldOfView = 30; cam.Parent = vf; vf.CurrentCamera = cam
	local ang = math.rad(28)
	local function place() cam.CFrame = CFrame.lookAt(Vector3.new(math.sin(ang) * 12.5, 6, math.cos(ang) * 12.5), Vector3.new(0, 1.2, 0)) end
	place()
	if sway then
		local t0 = os.clock()
		spinning[vf] = function() ang = math.rad(28) + math.sin((os.clock() - t0) * 0.7) * math.rad(24); place() end
		vf.Destroying:Connect(function() spinning[vf] = nil end)
	end
	return holder
end
local function crateArtFlat(parent, cid, px)
	local cr = C.AreaCrates[cid] or C.AreaCrates.Pacific
	local paint = CRATE_PAINT[cid] or Color3.fromRGB(110, 96, 64)
	local box = frame(parent, UDim2.fromOffset(px, px * 0.78), UDim2.fromScale(0.5, 0.5), paint)
	box.AnchorPoint = Vector2.new(0.5, 0.5); corner(box, math.max(2, px / 20)); stroke(box, paint:Lerp(Color3.new(0, 0, 0), 0.55), math.max(1.5, px / 30))
	local z = box.ZIndex
	-- planks and the iron-bound edges
	for i = 1, 3 do
		local seam = frame(box, UDim2.new(1, 0, 0, math.max(1, px / 60)), UDim2.fromScale(0, i / 4), paint:Lerp(Color3.new(0, 0, 0), 0.35)); seam.ZIndex = z + 1
	end
	for _, x in { 0, 1 } do
		local band = frame(box, UDim2.new(0, px * 0.08, 1, 0), UDim2.fromScale(x, 0), paint:Lerp(Color3.new(0, 0, 0), 0.45)); band.AnchorPoint = Vector2.new(x, 0); band.ZIndex = z + 2
	end
	local lid = frame(box, UDim2.new(1, px * 0.06, 0, px * 0.12), UDim2.new(0.5, 0, 0, -px * 0.04), paint:Lerp(Color3.new(1, 1, 1), 0.08))
	lid.AnchorPoint = Vector2.new(0.5, 0); lid.ZIndex = z + 3; corner(lid, math.max(2, px / 24)); stroke(lid, paint:Lerp(Color3.new(0, 0, 0), 0.55), math.max(1, px / 40))
	nationMark(box, cr.Faction, px * 0.36, z + 4)
	-- stencilled front name
	if px >= 70 then
		local st = label(box, (cr.Name:gsub(" Crate", "")):upper(), UDim2.new(1, -px * 0.2, 0, px * 0.12), UDim2.new(0.5, 0, 1, -px * 0.17), px * 0.085, paint:Lerp(Color3.new(0, 0, 0), 0.6), Enum.Font.GothamBlack)
		st.AnchorPoint = Vector2.new(0.5, 0); st.ZIndex = z + 4
	end
	return box
end
local crateTab = "Vehicles"
local crateMode = "Standard"      -- or "Elite": the War Bonds version (Epic and rarer only)
function showCrates()
	body:ClearAllChildren()
	local s = state or pull()
	-- one crate per front you've reached; the current front's crate first
	local list = (s and s.Crates) or { ZoneMap.Area }
	local here = (s and s.Area) or ZoneMap.Area
	if not storeCrate or not table.find(list, storeCrate) then storeCrate = table.find(list, here) and here or list[#list] end
	local crateId = storeCrate
	local crate = C.AreaCrates[crateId] or C.AreaCrates.Pacific
	local pool = C.CratePool(crateId)
	local function rar(id) return C.RarityIn(crateId, id) end
	-- the Elite version: only the crate's Epic-and-rarer vehicles, at the fixed odds C.EliteOdds gives
	local elite = crateMode == "Elite" and not crate.Admin and C.HasElite(crateId)
	local eliteOdds = elite and C.EliteOdds(crateId) or nil
	local ELITE_PRICE = BONDS.ElitePrice or 100
	local function restricted() return player:GetAttribute("PaidRandomRestricted") ~= false end
	if elite then pool = {}; for _, o in eliteOdds do table.insert(pool, o.Id) end end

	-- ---- left: every crate you can buy, scroll down through them ----
	local side = frame(body, UDim2.fromOffset(214, 456), nil, COL.Panel2); corner(side, 8)
	label(side, "CRATES", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(10, 4), 13, COL.Dim, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
	local scroll = Instance.new("ScrollingFrame"); scroll.Size = UDim2.new(1, -8, 1, -34); scroll.Position = UDim2.fromOffset(4, 30)
	scroll.BackgroundTransparency = 1; scroll.BorderSizePixel = 0; scroll.ScrollBarThickness = 4; scroll.ScrollBarImageColor3 = COL.Steel
	scroll.CanvasSize = UDim2.fromOffset(0, #list * 84 + 4); scroll.Parent = side
	for k, cid in list do
		local cr = C.AreaCrates[cid]
		local sel = cid == crateId
		local card = Instance.new("TextButton"); card.Text = ""; card.AutoButtonColor = true; card.Size = UDim2.new(1, -8, 0, 78)
		card.Position = UDim2.fromOffset(2, (k - 1) * 84 + 2); card.BackgroundColor3 = sel and Color3.fromRGB(66, 70, 52) or COL.Panel; card.BorderSizePixel = 0
		card.Parent = scroll; corner(card, 6); stroke(card, sel and COL.Gold or Color3.fromRGB(60, 62, 55), sel and 2 or 1)
		local ic = frame(card, UDim2.fromOffset(70, 70), UDim2.fromOffset(4, 4), COL.Panel, 1)
		crateArt(ic, cid, 58)
		local nm = label(card, cr.Name, UDim2.new(1, -84, 0, 34), UDim2.fromOffset(80, 8), 13, sel and COL.Gold or COL.Text, Enum.Font.GothamBlack)
		nm.TextXAlignment = Enum.TextXAlignment.Left; nm.TextYAlignment = Enum.TextYAlignment.Top
		local fac = label(card, cr.Admin and (((s and s.AdminBoxes) or 0) .. " to open") or ({ US = "United States", USSR = "Soviet Union", Germany = "Germany", Japan = "Imperial Japan", UK = "Great Britain" })[cr.Faction] or cr.Faction or "", UDim2.new(1, -84, 0, 14), UDim2.fromOffset(80, 44), 11, COL.Dim, Enum.Font.Gotham)
		fac.TextXAlignment = Enum.TextXAlignment.Left
		local cnt = label(card, #cr.Pool .. " vehicles" .. (cid == here and "  ·  this front" or ""), UDim2.new(1, -84, 0, 14), UDim2.fromOffset(80, 58), 10, cid == here and Color3.fromRGB(150, 235, 140) or COL.Dim, Enum.Font.Gotham)
		cnt.TextXAlignment = Enum.TextXAlignment.Left
		card.Activated:Connect(function() if not opening and storeCrate ~= cid then storeCrate = cid; showCrates() end end)
	end

	-- ---- right: the chosen crate pops up ----
	local main = frame(body, UDim2.new(1, -224, 1, 0), UDim2.fromOffset(224, 0), COL.Panel, 1)
	local hero = frame(main, UDim2.new(1, 0, 0, 132), nil, COL.Panel2); corner(hero, 8)
	local heroArt = frame(hero, UDim2.fromOffset(150, 132), nil, COL.Panel, 1)
	local art = crateArt(heroArt, crateId, 116, true)
	-- pop-in
	local pop = Instance.new("UIScale"); pop.Scale = 0.6; pop.Parent = art
	TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local hn = label(hero, (elite and "ELITE " or "") .. crate.Name:upper(), UDim2.new(1, -170, 0, 30), UDim2.fromOffset(156, 12), 22, elite and Color3.fromRGB(220, 160, 255) or COL.Text, Enum.Font.GothamBlack)
	hn.TextXAlignment = Enum.TextXAlignment.Left
	if elite then stroke(hero, ELITE_COL, 2) end
	local hs = label(hero, crate.Admin and "Admin only  ·  Legendary, Mythic, Unique and Exotic vehicles only" or (elite and "Epic or rarer every time  ·  same vehicles as the normal crate") or ((({ US = "United States", USSR = "Soviet Union", Germany = "Germany" })[crate.Faction] or "") .. "  ·  one vehicle per crate  ·  duplicates add to your count"),
		UDim2.new(1, -170, 0, 16), UDim2.fromOffset(156, 42), 12, COL.Dim, Enum.Font.Gotham)
	hs.TextXAlignment = Enum.TextXAlignment.Left
	local isAdminBox = crate.Admin == true
	local price = isAdminBox and 0 or (C.PriceOf and C.PriceOf(crateId) or C.CratePrice)
	-- (in a co-op party crates are 10% cheaper - Profiles charges the same)
	if not isAdminBox and C.PartyPrice then price = C.PartyPrice(price, player:GetAttribute("PartySize")) end
	local openBtn = button(hero, isAdminBox and ("OPEN ADMIN BOX   ·   " .. ((state and state.AdminBoxes) or 0) .. " left") or ("OPEN CRATE   ·   " .. price .. "      "), UDim2.fromOffset(230, 46), UDim2.fromOffset(156, 72), Color3.fromRGB(160, 116, 40))
	openBtn.Name = "OpenCrate"; openBtn.TextSize = 15
	if elite then openBtn.BackgroundColor3 = ELITE_COL; bondIcon(openBtn, 26, UDim2.new(1, -42, 0.5, -9))
	elseif not isAdminBox then SupplyIcon.Make(openBtn, 24, UDim2.new(1, -40, 0.5, -12)) end
	local err = label(hero, "", UDim2.new(1, -400, 0, 46), UDim2.fromOffset(394, 72), 12, COL.Red, Enum.Font.Gotham)
	err.TextXAlignment = Enum.TextXAlignment.Left
	-- pity counter: how many more crates of this kind until a Rare or better is guaranteed
	local pityLbl = label(hero, "", UDim2.new(1, -170, 0, 13), UDim2.fromOffset(156, 118), 11, COL.Dim, Enum.Font.GothamBold)
	pityLbl.TextXAlignment = Enum.TextXAlignment.Left
	local function refreshPity()
		if elite then
			pityLbl.Text = restricted() and "Elite crates aren't available in your region" or ("Opens with " .. BONDS.Name .. "  ·  odds in DROP RATE")
			pityLbl.TextColor3 = restricted() and COL.Red or Color3.fromRGB(200, 160, 240)
			return
		end
		local dry = (state and state.Pity and state.Pity[crateId]) or 0
		local left = math.max(1, (C.PityRolls or 10) - dry)
		pityLbl.Text = left <= 1 and ("NEXT CRATE: " .. (C.PityRarity or "Rare"):upper() .. " OR BETTER GUARANTEED")
			or ("Rare or better guaranteed within " .. left .. " crates")
		pityLbl.TextColor3 = left <= 1 and Color3.fromRGB(110, 170, 255) or COL.Dim
	end
	refreshPity()
	if isAdminBox then pityLbl.Text = "" end
	local function canAfford()
		if isAdminBox then return ((state and state.AdminBoxes) or 0) > 0 end
		if elite then return not restricted() and (player:GetAttribute("Bonds") or 0) >= ELITE_PRICE end
		return (player:GetAttribute("Supplies") or 0) >= price or (player:GetAttribute("FreeCrates") or 0) > 0
	end
	local priceIcon = openBtn:FindFirstChildWhichIsA("GuiObject")
	local function refreshBtn()
		-- a free crate (daily reward / weekly mission) is used first
		if elite then
			openBtn.Text = "OPEN ELITE   ·   " .. ELITE_PRICE .. "       "
		elseif not isAdminBox then
			local fc = player:GetAttribute("FreeCrates") or 0
			openBtn.Text = fc > 0 and ("OPEN CRATE   ·   FREE (" .. fc .. ")") or ("OPEN CRATE   ·   " .. price .. "      ")
			if priceIcon then priceIcon.Visible = fc <= 0 end
		end
		openBtn.AutoButtonColor = canAfford() and not opening
		openBtn.BackgroundColor3 = (canAfford() and not opening) and (elite and ELITE_COL or Color3.fromRGB(160, 116, 40)) or Color3.fromRGB(70, 66, 58)
	end
	refreshBtn()
	local conn = player:GetAttributeChangedSignal("Supplies"):Connect(refreshBtn)
	local conn2 = player:GetAttributeChangedSignal("FreeCrates"):Connect(refreshBtn)
	local conn3 = player:GetAttributeChangedSignal("Bonds"):Connect(refreshBtn)
	local conn4 = player:GetAttributeChangedSignal("PaidRandomRestricted"):Connect(function() refreshBtn(); refreshPity() end)
	body.ChildRemoved:Once(function() conn:Disconnect(); conn2:Disconnect(); conn3:Disconnect(); conn4:Disconnect() end)

	-- tabs: Vehicles / Drop rate
	local tabRow = frame(main, UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 140), COL.Panel, 1)
	local content = frame(main, UDim2.new(1, 0, 1, -176), UDim2.fromOffset(0, 176), COL.Panel2); corner(content, 8)
	-- (C.Chance: doubled for Rare and up while the player has the Luck Boost pass)
	local function totalChance() local t = 0; for _, r in C.Rarities do t += C.Chance(r) end; return t end
	-- chance of one particular vehicle: its band's share (bands the crate lacks fall to the nearest band it has)
	local function bandsOf()
		local have = {}
		for _, id in pool do local r = rar(id); have[r] = (have[r] or 0) + 1 end
		local eff = {}
		for k, r in C.Rarities do
			local target
			for off = 0, #C.Rarities do
				for _, kk in { k - off, k + off } do local rr = C.Rarities[kk]; if not target and rr and have[rr.Id] then target = rr.Id end end
				if target then break end
			end
			if target then eff[target] = (eff[target] or 0) + C.Chance(r) end
		end
		return have, eff
	end
	local function vehicleCard(parent, id, x, y, w, h)
		local t = C.Tanks[id]
		local tr = rar(id)
		local known = discovered(id)
		local c = frame(parent, UDim2.fromOffset(w, h), UDim2.fromOffset(x, y), COL.Panel); corner(c, 6)
		stroke(c, rarCol(tr), 1.5)
		frame(c, UDim2.new(1, 0, 0, 4), UDim2.new(0, 0, 1, -4), rarCol(tr))
		local vb = frame(c, UDim2.new(1, 0, 0, h - 44), nil, COL.Panel, 1)
		viewport(vb, id, false, not known)
		local nm = label(c, known and t.Name or "? ? ?", UDim2.new(1, -6, 0, 16), UDim2.fromOffset(3, h - 42), 12, known and COL.Text or COL.Dim)
		-- (its own chance in this crate: 1 in N - C.TankOdds, Luck Boost included)
		local od = (elite and (function() for _, o in eliteOdds do if o.Id == id then return o.N end end end)()) or (C.TankOdds(crateId)[id] or {}).N
		label(c, tr .. "  ·  " .. C.OddsText(od), UDim2.new(1, -6, 0, 13), UDim2.fromOffset(3, h - 25), 10, rarCol(tr), Enum.Font.GothamBold)
		local n = (s and s.Owned and s.Owned[id]) or 0
		if n > 0 then
			local pill = frame(c, UDim2.fromOffset(34, 18), UDim2.new(1, -38, 0, 4), Color3.fromRGB(24, 24, 20)); corner(pill, 9); stroke(pill, rarCol(tr), 1)
			label(pill, n .. "x", UDim2.fromScale(1, 1), nil, 11, COL.Gold, Enum.Font.GothamBlack)
		end
		return c
	end
	local renderTab
	function renderTab()
		content:ClearAllChildren(); corner(content, 8)
		tabRow:ClearAllChildren()
		for k, name in { "Vehicles", "Drop rate" } do
			local b = button(tabRow, name:upper(), UDim2.fromOffset(120, 28), UDim2.fromOffset((k - 1) * 124, 0), crateTab == name and COL.Tab or COL.Panel2)
			b.TextSize = 12
			b.Activated:Connect(function() if not opening then crateTab = name; renderTab() end end)
		end
		-- the normal crate or its Elite (War Bonds) version
		if not crate.Admin and C.HasElite(crateId) then
			for k, m in { "Standard", "Elite" } do
				local on = (m == "Elite") == (elite == true)
				local b = button(tabRow, m == "Elite" and "ELITE  ★" or "STANDARD", UDim2.fromOffset(104, 28), UDim2.new(1, -(3 - k) * 108, 0, 0), on and (m == "Elite" and ELITE_COL or COL.Tab) or COL.Panel2)
				b.Name = "Mode_" .. m; b.TextSize = 12
				b.Activated:Connect(function() if not opening and not on then crateMode = m; showCrates() end end)
			end
		end
		if crateTab == "Vehicles" then
			-- every vehicle in the crate, rarest last
			local order = {}
			for _, id in pool do table.insert(order, id) end
			local rank = {}; for k, r in C.Rarities do rank[r.Id] = k end
			table.sort(order, function(x, y) return (rank[rar(x)] or 0) < (rank[rar(y)] or 0) end)
			local sf = Instance.new("ScrollingFrame"); sf.Size = UDim2.new(1, -12, 1, -12); sf.Position = UDim2.fromOffset(6, 6)
			sf.BackgroundTransparency = 1; sf.BorderSizePixel = 0; sf.ScrollBarThickness = 4; sf.Parent = content
			local W, H, cols = 132, 128, 4
			for k, id in order do vehicleCard(sf, id, ((k - 1) % cols) * (W + 8), math.floor((k - 1) / cols) * (H + 8), W, H) end
			sf.CanvasSize = UDim2.fromOffset(0, math.ceil(#order / cols) * (H + 8))
		elseif elite then
			-- the Elite crate's exact odds: every vehicle by name, before you buy (Roblox's paid random item rules)
			local sf = Instance.new("ScrollingFrame"); sf.Size = UDim2.new(1, -12, 1, -12); sf.Position = UDim2.fromOffset(6, 6)
			sf.BackgroundTransparency = 1; sf.BorderSizePixel = 0; sf.ScrollBarThickness = 4; sf.Parent = content
			local y = 4
			local byBand, order = {}, {}
			for _, o in eliteOdds do
				if not byBand[o.Rarity] then byBand[o.Rarity] = {}; table.insert(order, o.Rarity) end
				table.insert(byBand[o.Rarity], o)
			end
			local sum = 0
			for _, rid in order do
				local r = C.Rarity(rid)
				local list = byBand[rid]
				local sw = frame(sf, UDim2.fromOffset(8, 38), UDim2.fromOffset(4, y), r.Color); corner(sw, 3)
				local head = label(sf, string.format("%s   %.2f%%", rid:upper(), list[1].Band), UDim2.fromOffset(240, 18), UDim2.fromOffset(20, y), 14, r.Color, Enum.Font.GothamBlack)
				head.TextXAlignment = Enum.TextXAlignment.Left
				local each = {}
				for _, o in list do table.insert(each, string.format("%s  %s (%.2f%%)", C.Tanks[o.Id].Name, C.OddsText(o.N), o.Pct)); sum += o.Pct end
				local ln = label(sf, table.concat(each, "    ·    "), UDim2.new(1, -30, 0, 18), UDim2.fromOffset(20, y + 19), 12, COL.Text, Enum.Font.Gotham)
				ln.TextXAlignment = Enum.TextXAlignment.Left; ln.TextWrapped = true
				local lines = math.max(1, math.ceil(#table.concat(each, "    ·    ") / 70))
				ln.Size = UDim2.new(1, -30, 0, 16 * lines)
				y += 24 + 16 * lines
			end
			local note = label(sf, string.format("Exact odds for one Elite crate (total %.0f%%, shown rounded to 0.01%%). Every vehicle here also drops from the normal crate. Luck Boost doesn't change these odds.", sum),
				UDim2.new(1, -24, 0, 30), UDim2.fromOffset(6, y + 2), 11, COL.Dim, Enum.Font.Gotham)
			note.TextXAlignment = Enum.TextXAlignment.Left; note.TextWrapped = true
			sf.CanvasSize = UDim2.fromOffset(0, y + 40)
		else
			-- 1 in N: every vehicle's own chance (C.TankOdds - the same table the server rolls with)
			local odds = C.TankOdds(crateId)
			local sf = Instance.new("ScrollingFrame"); sf.Size = UDim2.new(1, -8, 1, -8); sf.Position = UDim2.fromOffset(4, 4)
			sf.BackgroundTransparency = 1; sf.BorderSizePixel = 0; sf.ScrollBarThickness = 4; sf.Parent = content
			local y = 6
			for _, r in C.Rarities do
				local list, bandP = {}, 0
				for _, id in pool do if odds[id] and odds[id].Rarity == r.Id then table.insert(list, id); bandP += odds[id].P end end
				if #list > 0 then
					table.sort(list, function(a, b) return odds[a].P > odds[b].P end)
					local pct = bandP * 100
					local sw = frame(sf, UDim2.fromOffset(8, 38), UDim2.fromOffset(6, y), r.Color); corner(sw, 3)
					local head = label(sf, string.format("%s   %s%%   ·   %s", r.Id:upper(), pct >= 1 and string.format("%.1f", pct) or string.format("%.2f", pct), C.OddsText(1 / bandP)), UDim2.fromOffset(320, 18), UDim2.fromOffset(22, y), 14, r.Color, Enum.Font.GothamBlack)
					head.TextXAlignment = Enum.TextXAlignment.Left
					local each = {}
					for _, id in list do
						table.insert(each, string.format("%s  %s", discovered(id) and C.Tanks[id].Name or "? ? ?", C.OddsText(odds[id].N)))
					end
					local txt = table.concat(each, "    ·    ")
					local lines = math.max(1, math.ceil(#txt / 74))
					local ln = label(sf, txt, UDim2.new(1, -36, 0, 16 * lines), UDim2.fromOffset(22, y + 19), 12, COL.Text, Enum.Font.Gotham)
					ln.TextXAlignment = Enum.TextXAlignment.Left; ln.TextYAlignment = Enum.TextYAlignment.Top; ln.TextWrapped = true
					-- bar
					local bg = frame(sf, UDim2.new(1, -360, 0, 6), UDim2.fromOffset(344, y + 6), Color3.fromRGB(50, 52, 46)); corner(bg, 3)
					frame(bg, UDim2.fromScale(math.clamp(pct / 60, 0.02, 1), 1), nil, r.Color).Name = "Fill"
					y += 24 + 16 * lines
				end
			end
			local lucky = player:GetAttribute("HasLuckBoost") == true
			local note = label(sf, "Every vehicle has its own chance: 1 in N crates. Inside a rarity the stronger vehicle is the longer shot. ? = not found yet." .. (lucky and "  LUCK BOOST: Rare and rarer are twice as likely (included above)." or ""),
				UDim2.new(1, -24, 0, 30), UDim2.fromOffset(8, y + 2), 11, lucky and Color3.fromRGB(150, 235, 140) or COL.Dim, Enum.Font.Gotham)
			note.TextXAlignment = Enum.TextXAlignment.Left; note.TextWrapped = true
			sf.CanvasSize = UDim2.fromOffset(0, y + 40)
		end
	end
	renderTab()

	-- ---- opening: the reel spins inside the content panel, then the result shows ----
	local function card(parent, id, x, known)
		local t = C.Tanks[id]
		local tr = rar(id)
		local c = frame(parent, UDim2.fromOffset(116, 130), UDim2.fromOffset(x, 0), COL.Panel); corner(c, 6)
		stroke(c, rarCol(tr), 2)
		frame(c, UDim2.new(1, 0, 0, 6), UDim2.new(0, 0, 1, -6), rarCol(tr))
		local vb = frame(c, UDim2.new(1, 0, 0, 86), nil, COL.Panel, 1)
		vb.Name = "View"
		viewport(vb, id, false, not known)
		local nm = label(c, known and t.Name or "???", UDim2.new(1, -6, 0, 18), UDim2.fromOffset(3, 88), 13, known and COL.Text or COL.Dim)
		nm.Name = "TankName"
		label(c, tr, UDim2.new(1, -6, 0, 14), UDim2.fromOffset(3, 106), 11, rarCol(tr), Enum.Font.Gotham)
		return c
	end
	local function weighted()
		-- (the reel's filler cards follow the real odds)
		if C.RollCrate and not elite then local id = C.RollCrate(crateId, nil, player:GetAttribute("HasLuckBoost") == true); if id then return id end end
		local tot = totalChance()
		local x = math.random() * tot
		for _, r in C.Rarities do
			x -= C.Chance(r)
			if x <= 0 then
				local band = {}
				for _, id in pool do if rar(id) == r.Id then table.insert(band, id) end end
				if #band > 0 then return band[math.random(#band)] end
				break
			end
		end
		return pool[math.random(#pool)]
	end
	local function showResult(res, area)
		local t = C.Tanks[res.Tank]
		local tr = rar(res.Tank)
		local col = rarCol(tr)
		local result = frame(area, UDim2.new(1, -12, 0, 118), UDim2.fromOffset(6, 150), COL.Panel); corner(result, 8); stroke(result, col, 2)
		local vb = frame(result, UDim2.fromOffset(180, 114), UDim2.fromOffset(4, 2), COL.Panel, 1)
		viewport(vb, res.Tank, true)
		label(result, tr:upper() .. "  ·  " .. t.Type:upper(), UDim2.fromOffset(300, 18), UDim2.fromOffset(192, 10), 13, col, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
		label(result, t.Name, UDim2.fromOffset(300, 28), UDim2.fromOffset(192, 28), 24, COL.Text, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
		do
			local od = res.Elite and (function() for _, o in (eliteOdds or {}) do if o.Id == res.Tank then return o.N end end end)() or (C.TankOdds(crateId)[res.Tank] or {}).N
			if od then label(result, C.OddsText(od), UDim2.fromOffset(150, 18), UDim2.new(1, -160, 0, 10), 14, col, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Right end
		end
		local n = res.Count or 1
		local tag = res.New and "NEW VEHICLE — put it in a slot in INVENTORY" or ("+1 — you now have " .. n .. "x, enough for " .. n .. " slots")
		label(result, tag, UDim2.fromOffset(330, 16), UDim2.fromOffset(192, 60), 12, res.New and Color3.fromRGB(150, 240, 130) or COL.Gold).TextXAlignment = Enum.TextXAlignment.Left
		local again = button(result, "BACK TO CRATE", UDim2.fromOffset(150, 28), UDim2.new(1, -160, 1, -36), COL.Panel2)
		again.TextSize = 12
		again.Activated:Connect(function() if not opening then renderTab() end end)
	end
	doOpen = function()
		if opening then return end
		if not canAfford() then
			if elite then
				err.Text = restricted() and "Elite crates aren't available in your region." or ("Not enough " .. BONDS.Name .. " — get them in the STORE, or free: day 7 of the login streak and weekly missions.")
			else err.Text = "Not enough Supplies — destroy vehicles, capture zones and clear areas to earn more." end
			return
		end
		err.Text = ""; opening = true; refreshBtn()
		local before = state and table.clone(state.Owned) or {}
		local seenBefore = state and state.Seen and table.clone(state.Seen) or {}
		local function knownBefore(id) return (before[id] or 0) > 0 or seenBefore[id] end
		local ok, res = pcall(function() return Garage:InvokeServer("OpenCrate", crateId, elite and "Elite" or nil) end)
		if not ok or not res or res.Error then
			err.Text = (res and res.Error) or "Couldn't open the crate"; opening = false; refreshBtn() return
		end
		-- the 3D opening, a cutscene on its own set (ReplicatedStorage.Squads.CrateCinematic)
		local t = C.Tanks[res.Tank]
		local tr = rar(res.Tank)
		local rank, chance = 1, 0
		for k, r in C.Rarities do if r.Id == tr then rank, chance = k, C.Chance(r) end end
		local band = 0
		for _, id in pool do if rar(id) == tr then band += 1 end end
		local odds = chance > 0 and (totalChance() / chance) * math.max(1, band) or nil
		-- (1 in N: the tank's own chance in this crate)
		if C.TankOdds and C.TankOdds(crateId)[res.Tank] then odds = C.TankOdds(crateId)[res.Tank].N end
		if elite then
			odds = nil
			for _, o in eliteOdds do if o.Id == res.Tank and o.Pct > 0 then odds = 100 / o.Pct end end
		end
		local g = t.Gun and C.Guns[t.Gun]
		local crateDef = C.AreaCrates[crateId]
		local Cine = require(SQ:WaitForChild("CrateCinematic"))
		-- (Auto Skip Crates pass: no opening at all - straight to the result below)
		local autoSkip = game:GetService("Players").LocalPlayer:GetAttribute("CanAutoSkip") == true
		local okC, how = true, "done"
		if not autoSkip then okC, how = pcall(Cine.Play, {
			TankId = res.Tank, Name = t.Name, Rarity = tr, RarityColor = rarCol(tr), RarityRank = rank, Odds = odds,
			New = res.New, Count = res.Count, TypeName = (TYPE_NAME[t.Type] or t.Type or "") .. (t.Year and ("  ·  " .. t.Year) or ""),
			-- (the tank's own Pen, the figure its stat bar shows - the gun table's best round read 84 mm over a
			--  66 mm bar on the M3 Stuart)
			GunText = g and string.format("%s  ·  %d mm penetration", g.Name, t.Pen or g.Pen or 0) or "",
			CrateName = (elite and "Elite " or "") .. ((crateDef and (crateDef.Name or crateDef.Title)) or crateId),
			DrawStats = function(f) statBars(f, t, 0) end,
			CanAgain = function() if isAdminBox then return ((res.State and res.State.AdminBoxes) or 0) > 0 end return canAfford() end,
			Volume = (gui:GetAttribute("Volume") or 1),
			-- Settings > Legendary+ cutscenes
			-- (and only for a Legendary-or-rarer pull: a film tank that this crate rates lower - the KV-1 ZiS-5 at
			--  Kursk, the Chi-Ri in the last home-island crates - gets the normal reveal, no film)
			SkipFilm = gui:GetAttribute("Cutscenes") == "Off" or (gui:GetAttribute("Cutscenes") == "New" and not res.New) or (function()
				local ri, li = nil, nil
				for k, r in C.Rarities do if r.Id == tr then ri = k end; if r.Id == "Legendary" then li = k end end
				return ri ~= nil and li ~= nil and ri < li
			end)(),
			-- the first time a tank's film plays it can't be skipped; after that it can
			FirstFilm = not ((res.State and res.State.Films and res.State.Films[res.Tank]) or (state and state.Films and state.Films[res.Tank])),
		}) end
		if not okC then
			-- (CrateCinematic has already undone exactly what it changed before the error reached here)
			warn("[Crate] cinematic: " .. tostring(how))
		end
		state = res.State or state
		s = state
		refreshPity()
		content:ClearAllChildren(); corner(content, 8)
		showResult(res, content)
		opening = false; refreshBtn()
		if okC and how == "again" then task.defer(doOpen) end
	end
	openBtn.Activated:Connect(doOpen)
end

-- ---------------- INVENTORY ----------------
local selSlot = 1
local invFaction = nil
player:GetAttributeChangedSignal("Area"):Connect(function() invFaction = nil end)
local showPlatoon
function showPlatoon()
	body:ClearAllChildren()
	local s = state or pull()
	if not s then label(body, "Loading…", UDim2.fromScale(1, 1)) return end
	local front = frontFaction()
	invFaction = invFaction or front
	local faction = invFaction
	local slots = s.Slots[faction] or {}
	local unlocked = s.Unlocked or 1
	if selSlot > unlocked then selSlot = 1 end
	local base = atBase()
	local nx = 0
	for _, n in { "US", "USSR", "Germany", "Japan" } do
		local b = button(body, (n == "USSR" and "SOVIET" or n:upper()) .. (n == front and "  ·  this front" or ""), UDim2.fromOffset(n == front and 186 or 100, 24), UDim2.fromOffset(nx, 0), n == faction and COL.Tab or COL.Panel2)
		b.TextSize = 11; b.TextScaled = true
		do local c = Instance.new("UITextSizeConstraint"); c.MaxTextSize = 11; c.MinTextSize = 8; c.Parent = b end
		do local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 6); p.PaddingRight = UDim.new(0, 6); p.Parent = b end
		b.Activated:Connect(function() invFaction = n; showPlatoon() end)
		nx += (n == front and 190 or 104)
	end
	local hdr = label(body, base and ("Platoon size " .. unlocked .. " / 6. Pick a slot, then one of your tanks.")
		or "You're out in the field — return to the BASE CAMP (safe zone) to change your platoon.", UDim2.new(1, -nx - 10, 0, 24), UDim2.fromOffset(nx + 10, 0), 12, base and COL.Dim or COL.Red, Enum.Font.Gotham)
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	local SW, SH = 124, 100
	for i = 1, 6 do
		local id = slots[i] or nil
		local locked = i > unlocked
		local t = C.Tanks[id or ""] or { Short = "", Type = "", Rarity = "Common" }
		local empty = not locked and not id
		local b = Instance.new("TextButton"); b.Name = "Slot" .. i; b.Text = ""; b.Size = UDim2.fromOffset(SW, SH); b.Position = UDim2.fromOffset((i - 1) * (SW + 6), 30)
		b.BackgroundColor3 = (i == selSlot and not locked) and Color3.fromRGB(70, 76, 56) or COL.Panel2; b.BorderSizePixel = 0; b.Parent = body; corner(b, 6)
		stroke(b, (i == selSlot and not locked) and COL.Gold or ((locked or empty) and Color3.fromRGB(70, 70, 66) or rarCol(t.Rarity)), (i == selSlot and not locked) and 2.5 or 1.5)
		local vb = frame(b, UDim2.new(1, 0, 0, 62), nil, COL.Panel, 1)
		if not locked and id then viewport(vb, id) end
		if empty then label(vb, "EMPTY", UDim2.fromScale(1, 1), nil, 14, COL.Dim, Enum.Font.GothamBlack) end
		label(b, "#" .. i .. ((locked or empty) and "" or ("  " .. t.Short)), UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 64), 13)
		local mine = id and (s.Owned[id] or 0) > 0
		if not locked then
			local lentHere = s.Issued and s.Issued[faction] and s.Issued[faction][i]
			label(b, empty and "pick one of your tanks" or ((mine and not lentHere) and t.Type or "issued · " .. t.Type), UDim2.new(1, 0, 0, 12), UDim2.fromOffset(0, 81), 11, empty and COL.Dim or rarCol(t.Rarity), Enum.Font.Gotham)
			b.Activated:Connect(function() selSlot = i; showPlatoon() end)
		else
			chains(b, SW, SH)
			if i > (s.MaxSlots or 6) then
				local rl = label(b, i == 5 and "REBIRTH 1" or "REBIRTH 3", UDim2.new(1, -12, 0, 24), UDim2.new(0, 6, 1, -28), 12, COL.Gold, Enum.Font.GothamBlack)
				rl.ZIndex = 12
			elseif i == unlocked + 1 then
				local cost = (s.SlotCosts or C.SlotCosts)[i]
				local ub = button(b, "+1 TANK · " .. cost, UDim2.fromOffset(SW - 12, 24), UDim2.new(0, 6, 1, -28), Color3.fromRGB(150, 110, 40))
				ub.Name = "Unlock"; ub.TextSize = 12; ub.ZIndex = 12
				ub.Activated:Connect(function()
					local ok, res = pcall(function() return Garage:InvokeServer("UnlockSlot") end)
					if ok and res and res.State then
						state = res.State; selSlot = res.Unlocked or selSlot
						showPlatoon()
					elseif ok and res and res.Error then ub.Text = res.Error:sub(1, 24) end
				end)
			end
		end
	end
	-- the year lock: on this front's nation, a tank from after the front's year can't go in a slot here
	local AD = require(SQ:WaitForChild("AreaDefs"))
	local frontDef = AD.Get and AD.Get(s.Area or player:GetAttribute("Area"))
	local function inService(id) return player:GetAttribute("Admin") == true or faction ~= (frontDef and frontDef.Player) or C.InServiceAt(frontDef, id) end
	local list = {}
	for id, t in C.Tanks do if t.Faction == faction and (C.Rarity(t.Rarity) or t.Rarity == "Issue") then table.insert(list, id) end end
	local order = { Issue = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Unique = 7, Exotic = 8 }
	table.sort(list, function(a1, b1) return (order[C.Tanks[a1].Rarity] or 9) < (order[C.Tanks[b1].Rarity] or 9) end)
	local grid = Instance.new("ScrollingFrame"); grid.Size = UDim2.fromOffset(484, 300); grid.Position = UDim2.fromOffset(0, 138)
	grid.BackgroundTransparency = 1; grid.BorderSizePixel = 0; grid.ScrollBarThickness = 6; grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#list / 3) * 148 + 8); grid.Parent = body
	local showMastery
	local info = frame(body, UDim2.new(1, -496, 0, 300), UDim2.fromOffset(496, 138), COL.Panel2); corner(info, 8)
	local function showInfo(id)
		info:ClearAllChildren(); corner(info, 8)
		local t = C.Tanks[id]
		local known = discovered(id) or t.Rarity == "Issue"
		if not known then
			label(info, "???", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 6), 20, COL.Dim, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
			local where = C.CratesWith(id)
			label(info, t.Rarity .. " — not found yet. Comes out of: " .. (#where > 0 and table.concat(where, ", ") or "no crate") .. ".", UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 34), 12, COL.Dim, Enum.Font.Gotham).TextXAlignment = Enum.TextXAlignment.Left
			return
		end
		label(info, t.Name, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 6), 20, COL.Text, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
		label(info, (t.Rarity == "Issue" and "Issued" or t.Rarity) .. "  ·  " .. (TYPE_NAME[t.Type] or t.Type) .. "  ·  " .. (t.Year or ""), UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 30), 12, rarCol(t.Rarity)).TextXAlignment = Enum.TextXAlignment.Left
		local g = t.Gun and C.Guns[t.Gun]
		local gl = label(info, g and string.format("%s · %d mm pen · side armour %d mm", g.Name, g.Pen, t.SideArmour or 0) or "", UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 46), 11, COL.Text, Enum.Font.Gotham)
		gl.TextXAlignment = Enum.TextXAlignment.Left
		local bl = label(info, t.Blurb or C.TypeInfo[t.Type] or "", UDim2.new(1, -16, 0, 44), UDim2.fromOffset(8, 62), 11, COL.Dim, Enum.Font.Gotham)
		bl.TextXAlignment = Enum.TextXAlignment.Left; bl.TextYAlignment = Enum.TextYAlignment.Top
		local sb = frame(info, UDim2.new(1, -16, 0, 130), UDim2.fromOffset(8, 110), COL.Panel, 1); statBars(sb, t, 0)
		local copies = s.Owned[id] or 0
		local out = 0; for _, v in slots do if v == id then out += 1 end end
		label(info, copies > 0 and string.format("You have %dx — %d in your platoon, %d spare", copies, math.min(out, copies), math.max(0, copies - out)) or "Lent for the tutorial", UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 246), 12, COL.Text).TextXAlignment = Enum.TextXAlignment.Left
		-- this tank's own mastery tree
		if copies > 0 then
			local MX = require(SQ:WaitForChild("Mastery"))
			local e = (s.Mastery or {})[id] or { XP = 0, U = {} }
			local lv = MX.Level(e.XP)
			local nx = MX.NextXP(e.XP)
			local ml = label(info, string.format("MASTERY %d  ·  %s", lv, nx and (e.XP .. " / " .. nx .. " XP") or "MAX"), UDim2.new(1, -150, 0, 16), UDim2.fromOffset(8, 268), 12, COL.Gold, Enum.Font.GothamBold)
			ml.TextXAlignment = Enum.TextXAlignment.Left
			local ub = button(info, "MASTERY TREE  >", UDim2.fromOffset(134, 26), UDim2.new(1, -142, 0, 264), Color3.fromRGB(150, 110, 40))
			ub.TextSize = 12
			-- straight to this tank in the MASTERY tab
			ub.Activated:Connect(function() masteryFocus = id; if jumpTo then jumpTo("Mastery") else showMastery(id) end end)
		end
	end
	-- the per-tank tree: four upgrades x three tiers, each tier gated by this tank's mastery level
	function showMastery(id)
		info:ClearAllChildren(); corner(info, 8)
		local MX = require(SQ:WaitForChild("Mastery"))
		local t = C.Tanks[id]
		local e = ((state or s).Mastery or {})[id] or { XP = 0, U = {} }
		local lv = MX.Level(e.XP)
		local nx = MX.NextXP(e.XP)
		label(info, t.Name, UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 4), 18, COL.Text, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
		label(info, string.format("MASTERY %d", lv), UDim2.fromOffset(120, 16), UDim2.fromOffset(8, 28), 13, COL.Gold, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
		local bg = frame(info, UDim2.new(1, -140, 0, 8), UDim2.fromOffset(120, 33), Color3.fromRGB(60, 62, 55)); corner(bg, 4)
		local prev = MX.Levels[lv] or 0
		local fill = nx and math.clamp((e.XP - prev) / (nx - prev), 0, 1) or 1
		frame(bg, UDim2.fromScale(math.max(fill, 0.03), 1), nil, COL.Gold)
		label(info, nx and (e.XP .. " / " .. nx .. " XP  ·  earn XP fighting in this tank; duplicates from crates +" .. MX.DUPE_XP) or "Fully mastered",
			UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 44), 10, COL.Dim, Enum.Font.Gotham).TextXAlignment = Enum.TextXAlignment.Left
		for k, u in MX.List do
			local y = 62 + (k - 1) * 52
			local row = frame(info, UDim2.new(1, -16, 0, 46), UDim2.fromOffset(8, y), COL.Panel); corner(row, 6)
			label(row, u.Name, UDim2.fromOffset(170, 18), UDim2.fromOffset(8, 4), 13, COL.Text, Enum.Font.GothamBold).TextXAlignment = Enum.TextXAlignment.Left
			label(row, u.Per .. " per tier", UDim2.fromOffset(170, 14), UDim2.fromOffset(8, 24), 11, COL.Dim, Enum.Font.Gotham).TextXAlignment = Enum.TextXAlignment.Left
			local have = (e.U and e.U[u.Id]) or 0
			for p = 1, 3 do
				local pip = frame(row, UDim2.fromOffset(14, 14), UDim2.fromOffset(178 + (p - 1) * 18, 16), p <= have and COL.Gold or Color3.fromRGB(60, 62, 55)); corner(pip, 7)
			end
			local tier = have + 1
			local txt, col, can = "MAXED", COL.Panel2, false
			if tier <= 3 then
				local ok, why = MX.CanBuy(e, u.Id, tier)
				local cost = MX.Cost(u.Id, tier, t.Rarity)
				if ok then txt = "TIER " .. tier .. " · " .. cost; col = Color3.fromRGB(150, 110, 40); can = true
				else txt = "LOCKED · MASTERY " .. MX.TierLevel[tier]; col = Color3.fromRGB(64, 64, 60) end
			end
			local bb = button(row, txt, UDim2.fromOffset(150, 30), UDim2.new(1, -158, 0, 8), col)
			bb.TextSize = 11
			if can then
				bb.Activated:Connect(function()
					local ok, res = pcall(function() return Garage:InvokeServer("BuyMastery", id, u.Id) end)
					if ok and res and res.State then state = res.State; s = state; setSupText(); showMastery(id)
					elseif ok and res and res.Error then bb.Text = res.Error:sub(1, 26) end
				end)
			end
		end
		local back = button(info, "< BACK", UDim2.fromOffset(90, 24), UDim2.new(1, -98, 0, 4), COL.Panel2)
		back.TextSize = 11
		back.Activated:Connect(function() showInfo(id) end)
	end
	for k, id in list do
		local t = C.Tanks[id]
		local owned = (s.Owned[id] or 0) > 0
		local known = discovered(id) or t.Rarity == "Issue"
		local b = Instance.new("TextButton"); b.Name = "Tank_" .. id; b.Text = ""; b.Size = UDim2.fromOffset(150, 140)
		b.Position = UDim2.fromOffset(3 + ((k - 1) % 3) * 158, 3 + math.floor((k - 1) / 3) * 148)   -- (inset so the outlines aren't clipped)
		b.BackgroundColor3 = COL.Panel2; b.BorderSizePixel = 0; b.Parent = grid; corner(b, 6)
		stroke(b, owned and rarCol(t.Rarity) or Color3.fromRGB(70, 70, 66), 1.5)
		local vb = frame(b, UDim2.new(1, 0, 0, 92), nil, COL.Panel, 1)
		viewport(vb, id, false, not known)
		label(b, known and t.Name or "???", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 94), 14, owned and COL.Text or COL.Dim)
		label(b, (t.Rarity == "Issue" and "Issued" or t.Rarity) .. (known and (" · " .. t.Type) or ""), UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 114), 11, rarCol(t.Rarity), Enum.Font.Gotham)
		if owned and not inService(id) then
			-- not in service yet on this front: greyed, with the year it arrives
			local shade = frame(b, UDim2.fromScale(1, 1), nil, Color3.fromRGB(10, 10, 8), 0.45); shade.ZIndex = 4; corner(shade, 6)
			local yl = label(b, "FROM " .. tostring(t.Year), UDim2.fromOffset(84, 20), UDim2.fromOffset(4, 4), 11, COL.Gold, Enum.Font.GothamBlack)
			yl.BackgroundTransparency = 0.1; yl.BackgroundColor3 = Color3.fromRGB(24, 24, 20); yl.ZIndex = 7; corner(yl, 5)
		end
		if owned then
			-- how many of this tank you hold, and how many are already out in slots
			local n = s.Owned[id] or 0
			-- (a slot holding the lent tutorial tank isn't one of your copies: it said "0 spare" while yours sat unused)
			local lent = s.Issued and s.Issued[faction] or {}
			local out = 0; for k, v in slots do if v == id and not lent[k] then out += 1 end end
			local pill = frame(b, UDim2.fromOffset(44, 22), UDim2.fromOffset(102, 4), Color3.fromRGB(24, 24, 20)); corner(pill, 11)
			stroke(pill, rarCol(t.Rarity), 1.5)
			-- the badge counts what's still free to place: putting your only Sherman in a slot drops it to 0x
			local spare = math.max(0, n - out)
			local tl = label(pill, spare .. "x", UDim2.fromScale(1, 1), nil, 14, spare > 0 and COL.Gold or COL.Dim, Enum.Font.GothamBlack)
			tl.ZIndex = 6; pill.ZIndex = 5
			if out > 0 then
				local ul = label(b, math.min(out, n) .. "/" .. n .. " in platoon", UDim2.fromOffset(90, 14), UDim2.fromOffset(4, 6), 10, COL.Dim, Enum.Font.Gotham)
				ul.TextXAlignment = Enum.TextXAlignment.Left; ul.ZIndex = 5
			end
		end
		b.MouseEnter:Connect(function() showInfo(id) end)
		b.Activated:Connect(function()
			showInfo(id)
			if not owned or selSlot > unlocked then return end
			if not inService(id) then
				hdr.Text = string.format("%s entered service in %s - this front is %s. It'll fight on a later front.", t.Name, tostring(t.Year), tostring(frontDef and frontDef.Year or "?"))
				hdr.TextColor3 = COL.Gold
				return
			end
			if not atBase() then hdr.Text = "Return to the BASE CAMP (safe zone) to change your platoon."; hdr.TextColor3 = COL.Red return end
			local ok, res = pcall(function() return Garage:InvokeServer("SetSlot", faction, selSlot, id) end)
			if ok and res and res.State then
				state = res.State
				if selSlot < unlocked then selSlot += 1 end
				showPlatoon()
			elseif ok and res and res.Error then hdr.Text = res.Error; hdr.TextColor3 = COL.Red end
		end)
	end
	local firstId = slots[selSlot] or C.Defaults[faction]
	if firstId then showInfo(firstId) end
end

-- ---------------- INDEX ----------------
local idxNation = "USSR"
-- a vehicle's rarity in the Index is the one its crates give it (not its generic band): the crate you're looking
-- at / fighting on if it's in that one, otherwise the first front's crate it comes out of. Every crate's own
-- rating is listed on its card.
local function idxCrates(id)
	local out = {}
	for _, k in C.CrateOrder do
		local cr = C.AreaCrates[k]
		if cr and not cr.Admin and table.find(cr.Pool, id) then table.insert(out, k) end
		end
	return out
end
local function idxRarity(id)
	local t = C.Tanks[id]
	local list = idxCrates(id)
	if #list == 0 then return t and t.Rarity end
	local area = player:GetAttribute("Area"); if area == "Guadalcanal" then area = "Pacific" end
	for _, k in { storeCrate, area } do
		if k and table.find(list, k) then return C.RarityIn(k, id) end
	end
	return C.RarityIn(list[1], id)
end
local function showIndex()
	body:ClearAllChildren()
	local s = state or pull()
	if not s then label(body, "Loading…", UDim2.fromScale(1, 1)) return end
	local nx = 0
	for _, n in NATIONS do
		local b = button(body, n[2], UDim2.fromOffset(140, 26), UDim2.fromOffset(nx, 0), n[1] == idxNation and COL.Tab or COL.Panel2)
		b.TextSize = 11
		b.Activated:Connect(function() idxNation = n[1]; showIndex() end)
		nx += 144
	end
	local list, found = {}, 0
	for id, t in C.Tanks do if t.Faction == idxNation and not t.Hidden then table.insert(list, id); if discovered(id) then found += 1 end end end
	table.sort(list, function(a1, b1) return (C.Tanks[a1].Year or 0) < (C.Tanks[b1].Year or 0) or ((C.Tanks[a1].Year or 0) == (C.Tanks[b1].Year or 0) and a1 < b1) end)
	label(body, string.format("Discovered %d / %d", found, #list), UDim2.fromOffset(200, 26), UDim2.new(1, -200, 0, 0), 12, COL.Dim, Enum.Font.Gotham).TextXAlignment = Enum.TextXAlignment.Right
	local grid = Instance.new("ScrollingFrame"); grid.Size = UDim2.fromOffset(484, 410); grid.Position = UDim2.fromOffset(0, 32)
	grid.BackgroundTransparency = 1; grid.BorderSizePixel = 0; grid.ScrollBarThickness = 6; grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#list / 3) * 148); grid.Parent = body
	local info = frame(body, UDim2.new(1, -496, 0, 410), UDim2.fromOffset(496, 32), COL.Panel2); corner(info, 8)
	local function showInfo(id)
		info:ClearAllChildren(); corner(info, 8)
		local t = C.Tanks[id]
		local known = discovered(id)
		local vb = frame(info, UDim2.new(1, -16, 0, 140), UDim2.fromOffset(8, 6), COL.Panel, 1)
		viewport(vb, id, known, not known)
		local rr = idxRarity(id)
		local crs = idxCrates(id)
		if not known then
			label(info, "???", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 150), 20, COL.Dim, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
			local where = {}
			for _, k in crs do table.insert(where, C.AreaCrates[k].Name .. " (" .. C.RarityIn(k, id) .. ", " .. C.OddsText((C.TankOdds(k)[id] or {}).N) .. ")") end
			label(info, #where > 0 and ("Find it in: " .. table.concat(where, ", ") .. ".") or (C.Rarity(rr) and ("A " .. rr .. " vehicle.") or "Meet it in battle to learn about it."), UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 178), 12, COL.Dim, Enum.Font.Gotham).TextXAlignment = Enum.TextXAlignment.Left
			return
		end
		label(info, t.Name, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 150), 20, COL.Text, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
		local oneCrate = #crs == 1 and C.TankOdds(crs[1])[id]
		local rl = label(info, (C.Rarity(rr) and rr or (rr == "Issue" and "Issued" or "Enemy")) .. (oneCrate and (" (" .. C.OddsText(oneCrate.N) .. ")") or "") .. "  ·  " .. (TYPE_NAME[t.Type] or t.Type or "") .. "  ·  " .. (t.Year or ""), UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 174), 12, rarCol(rr))
		rl.TextXAlignment = Enum.TextXAlignment.Left
		-- (in more than one crate, rated differently: each one's rating, in its colour)
		if #crs > 1 then
			local parts = {}
			for _, k in crs do
				local r = C.Rarity(C.RarityIn(k, id))
				local hex = r and r.Color and r.Color:ToHex() or "CCCCCC"
				table.insert(parts, string.format('%s <font color="#%s">%s %s</font>', (C.AreaCrates[k].Name:gsub(" Crate$", "")), hex, C.RarityIn(k, id), "(" .. C.OddsText((C.TankOdds(k)[id] or {}).N) .. ")"))
			end
			rl.RichText = true
			rl.Text = rl.Text .. '   <font color="#8A8A80">(' .. table.concat(parts, " · ") .. ")</font>"
			rl.TextScaled = false; rl.TextWrapped = false; rl.TextTruncate = Enum.TextTruncate.AtEnd
		end
		local g = t.Gun and C.Guns[t.Gun]
		label(info, g and string.format("%s · %d mm pen · front %d / side %d mm", g.Name, g.Pen, t.FrontArmour or 0, t.SideArmour or 0) or "Unarmed", UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 190), 11, COL.Text, Enum.Font.Gotham).TextXAlignment = Enum.TextXAlignment.Left
		local ws = weakSpots(t)
		local wl = label(info, ws and ("Weak spots: " .. ws) or (t.Blurb or C.TypeInfo[t.Type] or ""), UDim2.new(1, -16, 0, 32), UDim2.fromOffset(8, 206), 11, ws and COL.Gold or COL.Dim, Enum.Font.Gotham)
		wl.TextXAlignment = Enum.TextXAlignment.Left; wl.TextYAlignment = Enum.TextYAlignment.Top
		local sb = frame(info, UDim2.new(1, -16, 0, 130), UDim2.fromOffset(8, 244), COL.Panel, 1); statBars(sb, t, 0)
	end
	for k, id in list do
		local t = C.Tanks[id]
		local known = discovered(id)
		local b = Instance.new("TextButton"); b.Name = "Idx_" .. id; b.Text = ""; b.Size = UDim2.fromOffset(150, 140)
		b.Position = UDim2.fromOffset(3 + ((k - 1) % 3) * 158, 3 + math.floor((k - 1) / 3) * 148)   -- (inset so the outlines aren't clipped)
		b.BackgroundColor3 = COL.Panel2; b.BorderSizePixel = 0; b.Parent = grid; corner(b, 6)
		local rr = idxRarity(id)
		stroke(b, known and rarCol(rr) or Color3.fromRGB(70, 70, 66), 1.5)
		local vb = frame(b, UDim2.new(1, 0, 0, 92), nil, COL.Panel, 1)
		viewport(vb, id, false, not known)
		label(b, known and t.Name or "???", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 94), 14, known and COL.Text or COL.Dim)
		label(b, known and ((C.Rarity(rr) and (rr .. " · ") or "") .. (TYPE_NAME[t.Type] or t.Type or "")) or "undiscovered", UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 114), 11, known and rarCol(rr) or COL.Dim, Enum.Font.Gotham)
		b.MouseEnter:Connect(function() showInfo(id) end)
		b.Activated:Connect(function() showInfo(id) end)
	end
	if list[1] then showInfo(list[1]) end
end

-- ---------------- SETTINGS ----------------
local SETTINGS = {
	{ "FPS", "FPS counter", { true, false }, { "On", "Off" } },
	{ "Shadows", "Shadows", { true, false }, { "On", "Off" } },
	{ "Detail", "Battlefield detail", { "High", "Low" }, { "High", "Low (faster)" } },
	-- everything off that can be, for the slowest devices (see applySettings)
	{ "Potato", "Potato mode", { false, true }, { "Off", "On (max FPS)" } },
	{ "Volume", "Sound effects (all)", "Slider" },
	-- (one slider per kind of sound: AudioMix)
	{ "Vol_Engines", "   Tank engines & tracks", "Slider" },
	{ "Vol_Aircraft", "   Aircraft engines & flybys", "Slider" },
	{ "Vol_Cannon", "   Cannon fire", "Slider" },
	{ "Vol_Bullets", "   Machine guns & bullets", "Slider" },
	{ "Vol_Explosions", "   Explosions & bombs", "Slider" },
	{ "Vol_Radio", "   Camp radio", "Slider" },
	{ "Vol_Voices", "   Crew voices", "Slider" },
	{ "Hints", "Tutorial hints", { true, false }, { "Shown", "Hidden" } },
	-- at night the picture goes to an image intensifier (green, brighter); off = the plain dark
	{ "NightVision", "Night vision (at night)", { true, false }, { "On", "Off" } },
	-- hides the sun disc, sun rays and glare (AreaLighting); the light, shadows and colour stay
	{ "HideSun", "Sun in the sky", { false, true }, { "Shown", "Hidden" } },
	-- the Legendary+ tank films inside a crate opening: always, only the first time you pull that tank, or never
	{ "Cutscenes", "Legendary+ cutscenes", { "All", "New", "Off" }, { "Always", "New tanks only", "Skip" } },
	-- other players' platoons (and their support vehicles / emplacements) on your screen
	{ "OtherTanks", "Other players' tanks", { true, false }, { "Shown", "Hidden" } },
	-- the names floating over the capture points you still have to take (FlagClient)
	{ "ZoneNames", "Zone names", { true, false }, { "Shown", "Hidden" } },
	-- the selected tanks' planned routes on the ground and the map (RouteLineClient). Off unless turned on (owner, 13 Dec):
	-- a new key, so a profile saved while it defaulted On (key RouteLine) still starts Off
	{ "RouteLineOn", "Route line", { true, false }, { "On", "Off" } },
}
local settings = { FPS = true, Shadows = true, Detail = "High", Potato = false, Volume = 1, Hints = true, Cutscenes = "All", NightVision = true, HideSun = false, OtherTanks = true, ZoneNames = true, RouteLineOn = false,
	Vol_Engines = 1, Vol_Aircraft = 1, Vol_Cannon = 1, Vol_Bullets = 1, Vol_Explosions = 1, Vol_Radio = 1, Vol_Voices = 1 }
-- what a sound in the world is turned to: the master slider x its kind's (untagged sounds: the master alone)
local function mixOf(s)
	local cat = s:GetAttribute("SndCat")
	return (settings.Volume or 1) * ((cat and settings["Vol_" .. cat]) or 1)
end
local hidden = {}
-- Low / Potato hide only dressing that can never stop a shot. These kinds have CanQuery off on every
-- part on every map (checked 6 Dec 2026), so the server's shell, sight and aim rays pass through them anyway.
-- Everything else (wrecks, sandbags, shrubs, craters...) stays drawn: hiding solid dressing left invisible
-- walls that ate shots (owner, 6 Dec 2026: the Lake Velence T-34 wreck). A new kind stays visible unless it
-- is added here on purpose - and only if none of its parts is CanQuery.
local DECOR = { RoadDetail = true, TrackMark = true, Debris = true, Scorch = true, Reeds = true, Wire = true,
	PricklyPear = true, BareTree_Locust = true, SleepingSoldier = true }
local function blocksShots(m)
	return not DECOR[m.Name]
end
-- with streaming on, dressing keeps arriving after the hide pass: each Dressing folder is watched once
local lowDetail, watchedDressing = false, {}
local function watchDressing(d)
	if watchedDressing[d] then return end
	watchedDressing[d] = true
	d.ChildAdded:Connect(function(m)
		if lowDetail and not hidden[m] and not blocksShots(m) then
			task.defer(function() if m.Parent == d then hidden[m] = d; m.Parent = nil end end)
		end
	end)
	d.Destroying:Connect(function() watchedDressing[d] = nil end)
end
-- (what Potato mode switched off, so turning it off puts back exactly that)
local potatoOff = {}
local function potatoEffect(e, on)
	if not e:IsA("PostEffect") or e:IsA("ColorCorrectionEffect") then return end    -- (the colour grade is the look: kept)
	if on and e.Enabled then e.Enabled = false; potatoOff[e] = true
	elseif not on and potatoOff[e] then e.Enabled = true; potatoOff[e] = nil end
end
Lighting.DescendantAdded:Connect(function(e) task.defer(function() if settings.Potato then potatoEffect(e, true) end end) end)
local function applySettings()
	local pg = player:FindFirstChild("PlayerGui")
	local fps = pg and pg:FindFirstChild("FPSCounter"); if fps then fps.Enabled = settings.FPS end
	local tut = pg and pg:FindFirstChild("Tutorial"); if tut and tut:IsA("ScreenGui") then tut.Enabled = settings.Hints end
	-- Potato mode: no shadows, no post effects (bloom, sun rays, blur, depth of field) or clouds, the map's
	-- scattered props gone (as Low detail), small things culled much nearer (DetailCuller), the outskirts
	-- plain and mostly painted (OutskirtsClient), no distant air war (DistantWar), tank tracks at their simplest (TankFX)
	local potato = settings.Potato == true
	Lighting.GlobalShadows = settings.Shadows and not potato
	for _, e in Lighting:GetDescendants() do potatoEffect(e, potato) end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		if potato and clouds.Enabled then clouds.Enabled = false; potatoOff[clouds] = true
		elseif not potato and potatoOff[clouds] then clouds.Enabled = true; potatoOff[clouds] = nil end
	end
	local areas = workspace:FindFirstChild("Areas")
	lowDetail = settings.Detail == "Low" or potato
	if lowDetail then
		-- only dressing that can't stop a shot is hidden: anything the server's shell and sight rays can hit
		-- (CanQuery), and every wreck (its collision box sits in Barricades), stays drawn - hiding it left
		-- invisible walls that ate shots on Low/Potato (owner, 6 Dec 2026: the Lake Velence T-34 wreck)
		if areas then for _, a in areas:GetChildren() do local d = a:FindFirstChild("Dressing"); if d then
			watchDressing(d)
			for _, m in d:GetChildren() do
				if not hidden[m] and not blocksShots(m) then hidden[m] = d; m.Parent = nil end
			end
		end end end
	else
		for m, d in hidden do if d.Parent then m.Parent = d end end
		table.clear(hidden)
	end
	gui:SetAttribute("Volume", settings.Volume)
	gui:SetAttribute("Detail", settings.Detail)
	gui:SetAttribute("Potato", settings.Potato == true)      -- (DetailCuller / OutskirtsClient scale their reach by it)
	for k, v in settings do if k:sub(1, 4) == "Vol_" then gui:SetAttribute(k, v) end end
	gui:SetAttribute("Cutscenes", settings.Cutscenes)
	gui:SetAttribute("NightVision", settings.NightVision)
	gui:SetAttribute("HideSun", settings.HideSun == true)
	gui:SetAttribute("OtherTanks", settings.OtherTanks ~= false)
	gui:SetAttribute("ZoneNames", settings.ZoneNames ~= false)
	gui:SetAttribute("RouteLine", settings.RouteLineOn == true)
	for _, d in workspace:GetDescendants() do
		if d:IsA("Sound") and d:GetAttribute("BaseVol") and not d:GetAttribute("SndSelf") then d.Volume = d:GetAttribute("BaseVol") * mixOf(d) end
	end
end
if workspace:FindFirstChild("Areas") then
	workspace.Areas.ChildAdded:Connect(function() task.wait(1); if settings.Detail == "Low" then applySettings() end end)
end
local function scaleSound(s)
	-- (sounds whose script sets their volume itself - engines, aircraft, the radio - are left to it)
	if s:IsA("Sound") and s.Parent and not s:GetAttribute("BaseVol") and not s:GetAttribute("SndSelf") then
		s:SetAttribute("BaseVol", s.Volume)
		s.Volume = s.Volume * mixOf(s)
	end
end
workspace.DescendantAdded:Connect(function(d) if d:IsA("Sound") then task.defer(scaleSound, d) end end)
local function saveSettings() task.spawn(function() pcall(function() Garage:InvokeServer("SetSettings", settings) end) end) end
-- the tutorial's SKIP button: tutorial hints off (and saved), exactly like Settings > Tutorial hints > Hidden
task.spawn(function()
	local tut = player:WaitForChild("PlayerGui"):WaitForChild("Tutorial", 60)
	if not tut then return end
	tut:GetAttributeChangedSignal("SkipRequested"):Connect(function()
		if tut:GetAttribute("SkipRequested") then
			tut:SetAttribute("SkipRequested", nil)
			settings.Hints = false; applySettings(); saveSettings()
		end
	end)
end)
local settingsScroll = 0      -- (kept across the re-draw when a setting is changed)
-- the Settings window has two pages: the settings themselves, and the credits for the models made by other people
local settingsPage = "Settings"
local showSettings
local function pageTabs()
	for k, name in { "Settings", "Credits" } do
		local on = settingsPage == name
		local b = button(body, name:upper(), UDim2.fromOffset(120, 26), UDim2.new(1, -(3 - k) * 126, 0, 0), on and COL.Accent or Color3.fromRGB(56, 58, 52))
		b.TextSize = 13
		b.Activated:Connect(function() if settingsPage ~= name then settingsPage = name; showSettings() end end)
	end
end
local function showCredits()
	body:ClearAllChildren()
	pageTabs()
	label(body, "Made by Supercoolboi060608, with models from these creators - thank you!", UDim2.new(1, -260, 0, 26), nil, 12, COL.Dim, Enum.Font.Gotham).TextXAlignment = Enum.TextXAlignment.Left
	local list = Instance.new("ScrollingFrame"); list.Name = "CreditsList"
	list.Size = UDim2.new(1, 0, 1, -34); list.Position = UDim2.fromOffset(0, 34)
	list.BackgroundTransparency = 1; list.BorderSizePixel = 0; list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Color3.fromRGB(150, 140, 110); list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.CanvasSize = UDim2.new(); list.AutomaticCanvasSize = Enum.AutomaticSize.Y; list.Parent = body
	local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0, 6); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = list
	local ok, credits = pcall(require, game.ReplicatedStorage:WaitForChild("Credits", 5))
	if not ok or type(credits) ~= "table" then return end
	for k, e in credits do
		if e.Header then
			local h = label(list, e.Header:upper(), UDim2.new(1, -16, 0, 26), nil, 14, COL.Gold, Enum.Font.GothamBlack)
			h.TextXAlignment = Enum.TextXAlignment.Left; h.LayoutOrder = k
			continue
		end
		local row = frame(list, UDim2.new(1, -16, 0, 0), nil, e.Creator and Color3.fromRGB(58, 50, 28) or COL.Panel2); corner(row, 8); row.LayoutOrder = k
		-- (the game's creator: gold-framed, with a crown)
		if e.Creator then local st = Instance.new("UIStroke"); st.Color = COL.Gold; st.Thickness = 2; st.Parent = row end
		row.AutomaticSize = Enum.AutomaticSize.Y
		local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 12); pad.PaddingRight = UDim.new(0, 12)
		pad.PaddingTop = UDim.new(0, 8); pad.PaddingBottom = UDim.new(0, 8); pad.Parent = row
		local rl = Instance.new("UIListLayout"); rl.Padding = UDim.new(0, 2); rl.SortOrder = Enum.SortOrder.LayoutOrder; rl.Parent = row
		local t = label(row, e.Creator and ("👑  " .. e.What .. "  -  CREATOR") or e.What, UDim2.new(1, 0, 0, e.Creator and 26 or 20), nil, e.Creator and 20 or 15, e.Creator and COL.Gold or COL.Text, e.Creator and Enum.Font.GothamBlack or Enum.Font.GothamBold)
		t.TextXAlignment = Enum.TextXAlignment.Left; t.LayoutOrder = 1
		local d = label(row, e.Text, UDim2.new(1, 0, 0, 0), nil, e.Creator and 14 or 12, e.Creator and COL.Text or COL.Dim, Enum.Font.Gotham)
		d.TextXAlignment = Enum.TextXAlignment.Left; d.TextWrapped = true; d.AutomaticSize = Enum.AutomaticSize.Y; d.LayoutOrder = 2
	end
end
showSettings = function()
	if settingsPage == "Credits" then return showCredits() end
	body:ClearAllChildren()
	pageTabs()
	label(body, "Settings are kept with your profile.", UDim2.new(1, 0, 0, 20), nil, 12, COL.Dim, Enum.Font.Gotham).TextXAlignment = Enum.TextXAlignment.Left
	-- the list scrolls: there are more settings than fit in the window
	local list = Instance.new("ScrollingFrame"); list.Name = "SettingsList"
	list.Size = UDim2.new(1, 0, 1, -34); list.Position = UDim2.fromOffset(0, 34)
	list.BackgroundTransparency = 1; list.BorderSizePixel = 0; list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Color3.fromRGB(150, 140, 110); list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.CanvasSize = UDim2.fromOffset(0, #SETTINGS * 60 + 68); list.Parent = body
	list.CanvasPosition = Vector2.new(0, settingsScroll)
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function() settingsScroll = list.CanvasPosition.Y end)
	for k, s in SETTINGS do
		local row = frame(list, UDim2.new(1, -40, 0, 52), UDim2.fromOffset(0, (k - 1) * 60), COL.Panel2); corner(row, 8)
		label(row, s[2], UDim2.fromOffset(300, 52), UDim2.fromOffset(16, 0), 16).TextXAlignment = Enum.TextXAlignment.Left
		if s[3] == "Slider" then
			-- drag (or click) along the bar: 0-100 %, applied live, saved when you let go
			local W = 300
			local bar = frame(row, UDim2.fromOffset(W, 8), UDim2.new(1, -W - 86, 0.5, -4), Color3.fromRGB(56, 58, 52)); corner(bar, 4)
			local fill = frame(bar, UDim2.fromScale(settings[s[1]] or 1, 1), nil, COL.Accent); corner(fill, 4)
			local knob = frame(bar, UDim2.fromOffset(18, 18), UDim2.new(settings[s[1]] or 1, -9, 0.5, -9), COL.Text); corner(knob, 9)
			local pct = label(row, "", UDim2.fromOffset(60, 52), UDim2.new(1, -72, 0, 0), 15, COL.Gold)
			local function show(v)
				fill.Size = UDim2.fromScale(v, 1); knob.Position = UDim2.new(v, -9, 0.5, -9)
				pct.Text = v <= 0 and "Off" or (math.floor(v * 100 + 0.5) .. "%")
			end
			show(settings[s[1]] or 1)
			local hit = Instance.new("TextButton"); hit.BackgroundTransparency = 1; hit.Text = ""; hit.Size = UDim2.new(1, 0, 0, 30)
			hit.Position = UDim2.new(0, 0, 0.5, -15); hit.Parent = bar
			local dragging = false
			local function setFrom(x)
				local v = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
				v = math.floor(v * 20 + 0.5) / 20                 -- 5 % steps
				settings[s[1]] = v; show(v); applySettings()
			end
			hit.InputBegan:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = true; setFrom(i.Position.X) end
			end)
			UIS.InputChanged:Connect(function(i)
				if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then setFrom(i.Position.X) end
			end)
			UIS.InputEnded:Connect(function(i)
				if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then dragging = false; saveSettings() end
			end)
			continue
		end
		for j, v in s[3] do
			local on = settings[s[1]] == v
			local b = button(row, s[4][j], UDim2.fromOffset(120, 34), UDim2.new(1, -(#s[3] - j + 1) * 126 - 8, 0, 9), on and COL.Accent or Color3.fromRGB(56, 58, 52))
			b.TextSize = 13
			b.Activated:Connect(function() settings[s[1]] = v; applySettings(); saveSettings(); showSettings() end)
		end
	end
	local note = label(list, "Potato mode turns everything down for the most FPS: no shadows, effects or clouds, fewer props and details, a simpler horizon. Low battlefield detail removes the props scattered over the map (craters, wrecks, tracks…) on your screen only. Skipping Legendary+ cutscenes still shows the crate opening and the tank reveal.", UDim2.new(1, -40, 0, 52), UDim2.fromOffset(0, #SETTINGS * 60 + 4), 12, COL.Dim, Enum.Font.Gotham)
	note.TextXAlignment = Enum.TextXAlignment.Left; note.TextWrapped = true; note.TextYAlignment = Enum.TextYAlignment.Top
end
task.spawn(function()
	local s = pull()
	for _ = 1, 20 do if s and s.Loaded then break end task.wait(1); s = pull() end
	if s and s.Settings then for k, v in s.Settings do if settings[k] ~= nil and typeof(v) == typeof(settings[k]) then settings[k] = v end end end
	applySettings()
end)

-- ---------------- DEFENSIVE / OFFENSIVE (support called in with MANPOWER) ----------------
local SupportCmd = SQ:WaitForChild("SupportCmd")
local Support = require(SQ:WaitForChild("Support"))
local closeWin   -- (set below)
local supportToken = 0
local function showSupport(which)
	body:ClearAllChildren()
	supportToken += 1
	local token = supportToken
	local intro = label(body, which == "Defensive"
		and "Emplacements fight on their own in ground you hold, where the enemy can knock them out. In the base camp they're safe but hold fire (AA still fires at planes)."
		or "Call in support with MANPOWER - it comes back over time and with every kill and capture. Units FOLLOW your tanks or DEFEND the point you pick.",
		UDim2.new(1, -8, 0, 34), UDim2.fromOffset(4, 0), 13, COL.Dim, Enum.Font.Gotham)
	intro.TextXAlignment = Enum.TextXAlignment.Left
	local grid = Instance.new("ScrollingFrame"); grid.Size = UDim2.new(1, 0, 1, -40); grid.Position = UDim2.fromOffset(0, 40)
	grid.BackgroundTransparency = 1; grid.BorderSizePixel = 0; grid.ScrollBarThickness = 5; grid.ScrollBarImageColor3 = COL.Gold
	grid.CanvasSize = UDim2.new(); grid.AutomaticCanvasSize = Enum.AutomaticSize.Y; grid.ScrollingDirection = Enum.ScrollingDirection.Y; grid.Parent = body
	local gl = Instance.new("UIGridLayout"); gl.CellSize = UDim2.fromOffset(255, 196); gl.CellPadding = UDim2.fromOffset(10, 10)
	gl.SortOrder = Enum.SortOrder.LayoutOrder; gl.Parent = grid
	local rows = {}
	for k, d in Support.List do
		-- (some support belongs to one nation only: Project Z is Japan's)
		if d.Tab == which and not (d.Nations and not d.Nations[(ZoneMap.Def and ZoneMap.Def.Player) or ""]) then
			local c = frame(grid, UDim2.fromOffset(255, 196), nil, COL.Panel2); c.LayoutOrder = k; corner(c, 8)
			local KCOL = which == "Defensive" and Color3.fromRGB(56, 86, 112) or Color3.fromRGB(128, 52, 42)
			stroke(c, KCOL:Lerp(Color3.new(0, 0, 0), 0.25), 1.5)
			-- (a title band in the order's colour, bevelled like the HQ buttons)
			local band = frame(c, UDim2.new(1, 0, 0, 30), nil, KCOL); corner(band, 8)
			frame(band, UDim2.new(1, 0, 0, 8), UDim2.new(0, 0, 1, -8), KCOL)
			local bg = Instance.new("UIGradient"); bg.Rotation = 90
			bg.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 196, 196)) }); bg.Parent = band
			-- (each nation's version of the order: what its aircraft really carried)
			local dName, dBlurb = Support.Describe(d, ZoneMap.Def and ZoneMap.Def.Player)
			-- (the turning hint in the player's own controls)
			if Input.Gamepad() then dBlurb = dBlurb:gsub("hold right%-click and drag to turn it", "turn it with " .. Input.Pad("LB") .. " / " .. Input.Pad("RB"))
			elseif Input.Mode() == "Touch" then dBlurb = dBlurb:gsub("hold right%-click and drag to turn it", "tap the spot, then turn it with the TURN buttons") end
			local n = label(c, dName:upper(), UDim2.new(1, -96, 0, 22), UDim2.fromOffset(10, 4), 14, COL.Text, Enum.Font.GothamBlack)
			n.TextXAlignment = Enum.TextXAlignment.Left; n.TextStrokeTransparency = 0.8; n.TextScaled = true
			local nsc = Instance.new("UITextSizeConstraint"); nsc.MaxTextSize = 14; nsc.MinTextSize = 9; nsc.Parent = n
			-- (the price in Manpower: a small helmet-green tag)
			local mpTag = label(c, "MP", UDim2.fromOffset(24, 16), UDim2.new(1, -86, 0, 7), 11, Color3.fromRGB(20, 26, 16), Enum.Font.GothamBlack)
			mpTag.BackgroundTransparency = 0; mpTag.BackgroundColor3 = Color3.fromRGB(150, 196, 110); corner(mpTag, 4)
			local cost = label(c, d.AllManpower and "ALL" or tostring(d.Cost), UDim2.fromOffset(62, 18), UDim2.new(1, -58, 0, 6), 14, Color3.fromRGB(190, 230, 150), Enum.Font.GothamBlack)
			cost.TextStrokeTransparency = 0.6
			cost.TextXAlignment = Enum.TextXAlignment.Left
			local bl = label(c, dBlurb, UDim2.new(1, -20, 0, 100), UDim2.fromOffset(10, 38), 12, COL.Text, Enum.Font.Gotham)
			bl.TextXAlignment = Enum.TextXAlignment.Left; bl.TextYAlignment = Enum.TextYAlignment.Top
			local st = label(c, "", UDim2.new(1, -20, 0, 16), UDim2.fromOffset(10, 140), 11, COL.Dim, Enum.Font.GothamBold)
			st.TextXAlignment = Enum.TextXAlignment.Left
			-- (a challenge lock's line can be long: it shrinks to fit)
			st.TextScaled = true; local stc = Instance.new("UITextSizeConstraint"); stc.MaxTextSize = 13; stc.MinTextSize = 7; stc.Parent = st
			local unit = d.Kind == "Unit"
			local b = button(c, unit and "DEFEND A POINT" or d.Kind == "Place" and "PLACE" or d.Kind == "Call" and "SEND OUT" or "CALL IN", unit and UDim2.new(0.5, -13, 0, 30) or UDim2.new(1, -20, 0, 30), unit and UDim2.new(0.5, 3, 0, 158) or UDim2.fromOffset(10, 158), KCOL)
			b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 5)
			b.TextSize = unit and 12 or 13
			-- (the experimental tank: a warning first - what it costs and what it does to Manpower - then the order)
			local function warnFirst(go)
				if not d.AllManpower then go() return end
				local sg = c:FindFirstAncestorOfClass("ScreenGui")
				if not sg then go() return end
				local old = sg:FindFirstChild("ExpTankWarn"); if old then old:Destroy() end
				local shade = Instance.new("TextButton"); shade.Name = "ExpTankWarn"; shade.Text = ""; shade.AutoButtonColor = false
				shade.Size = UDim2.fromScale(1, 1); shade.BackgroundColor3 = Color3.new(0, 0, 0); shade.BackgroundTransparency = 0.45; shade.ZIndex = 50; shade.Parent = sg
				local box = Instance.new("Frame"); box.Size = UDim2.fromOffset(430, 236); box.AnchorPoint = Vector2.new(0.5, 0.5); box.Position = UDim2.fromScale(0.5, 0.5)
				box.BackgroundColor3 = COL.Panel2; box.ZIndex = 51; box.Parent = shade; corner(box, 10)
				local sk = Instance.new("UIStroke"); sk.Color = Color3.fromRGB(220, 70, 50); sk.Thickness = 2; sk.Parent = box
				local full = Support.MANPOWER.Max + (player:GetAttribute("MPBonus") or 0)
				local t = label(box, "EXPERIMENTAL TANK - ARE YOU SURE?", UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, 10), 16, Color3.fromRGB(255, 110, 80), Enum.Font.GothamBlack)
				t.ZIndex = 52
				local m = label(box, "This takes ALL your Manpower (" .. full .. ", a full bar).\n\nAfterwards your Manpower comes back 50% SLOWER for the rest of this front - every other support order will take twice as long to afford.\n\nOne experimental tank per commander. If it's knocked out, you don't get the Manpower back.",
					UDim2.new(1, -24, 0, 140), UDim2.fromOffset(12, 40), 13, COL.Text, Enum.Font.Gotham)
				m.TextWrapped = true; m.TextXAlignment = Enum.TextXAlignment.Left; m.TextYAlignment = Enum.TextYAlignment.Top; m.ZIndex = 52
				local yes = button(box, "CALL IT IN", UDim2.new(0.5, -18, 0, 34), UDim2.new(0, 12, 1, -46), Color3.fromRGB(160, 52, 40)); yes.ZIndex = 52
				local no = button(box, "CANCEL", UDim2.new(0.5, -18, 0, 34), UDim2.new(0.5, 6, 1, -46), Color3.fromRGB(70, 70, 64)); no.ZIndex = 52
				no.Activated:Connect(function() shade:Destroy() end)
				shade.Activated:Connect(function() shade:Destroy() end)
				yes.Activated:Connect(function() shade:Destroy(); go() end)
			end
			-- (a unit: FOLLOW goes straight out behind your tanks; DEFEND picks a point first)
			local fb
			if unit then
				fb = button(c, "FOLLOW TANKS", UDim2.new(0.5, -13, 0, 30), UDim2.fromOffset(10, 158), KCOL)
				fb:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 5)
				fb.TextSize = 12
				fb.Activated:Connect(function()
					if require(script.UnitCard).Follow(d) then return end   -- (some out: an order to them, UnitCard)
					if b:GetAttribute("Blocked") then return end
					warnFirst(function() SupportCmd:FireServer("Use", d.Id) end)
				end)
			end
			b.Activated:Connect(function()
				if unit and require(script.UnitCard).Defend(d, closeWin) then return end
				if b:GetAttribute("Blocked") then
					-- say why instead of silently doing nothing: wiggle the button, light up the reason
					st.TextColor3 = Color3.fromRGB(255, 90, 70); st.TextSize = 13
					task.spawn(function()
						for k = 1, 6 do b.Rotation = (k % 2 == 0) and 3 or -3; task.wait(0.04) end
						b.Rotation = 0
						task.wait(1.2); if st.Parent then st.TextSize = 11 end
					end)
					return
				end
				warnFirst(function()
					if closeWin then closeWin() end
					local ev = player.PlayerGui:FindFirstChild("SupportTarget")
					if ev then ev:Fire(d.Id) end
				end)
			end)
			table.insert(rows, { Def = d, Status = st, Button = b, Button2 = fb })
		end
	end
	local function refresh()
		local sup = math.floor(player:GetAttribute("Manpower") or 0)
		local t = workspace:GetServerTimeNow()
		for _, r in rows do
			local d = r.Def
			local cd = (player:GetAttribute("CD_" .. d.Id) or 0) - t
			local txt, blocked = "Ready", false
			-- (fighter cover has no count, only its cooldown - like the offensive support)
			if (d.Kind == "Place" or d.Kind == "Call") and d.Max then
				local n = player:GetAttribute("N_" .. d.Id) or 0
				local mx = require(SQ:WaitForChild("Ranks")).MaxFor(d, player:GetAttribute("Rebirths") or 0, player:GetAttribute("PartySize"))
				txt = string.format("%d / %d out", n, mx)
				if n >= mx then blocked = true; txt ..= "  ·  limit reached" end
			end
			if player:GetAttribute("Air_" .. d.Id) then blocked = true; txt = "Under way..." end
			if cd > 0 then blocked = true; txt = (d.Kind == "Place" and (txt .. "  ·  ") or "") .. string.format("ready in %d s", math.ceil(cd)) end
			if sup < d.Cost then blocked = true; txt = "Not enough Manpower: need " .. (d.Cost - sup) .. " more" end
			if d.AllManpower then
				local full = Support.MANPOWER.Max + (player:GetAttribute("MPBonus") or 0)
				if sup < full then blocked = true; txt = "Needs a FULL Manpower bar: " .. (full - sup) .. " more" elseif not blocked then txt = "Ready - takes ALL your Manpower" end
			end
			if Support.Available and not Support.Available(d, ZoneMap.Def and ZoneMap.Def.Player) then blocked = true; txt = "Not in service with your nation" end
			local gw = require(SQ:WaitForChild("FrontLight")).GroundedCall(d.Id, player:GetAttribute("Area"), player:GetAttribute("Campaign")); if gw then blocked = true; txt = "GROUNDED · " .. gw end
			-- (a challenge-locked strike, Support.Locks: what's still to do, and how far along it is)
			if Support.Locks and Support.Locks[d.Id] and not Support.LockOpen(d.Id, function(k) return player:GetAttribute(k) end) then
				blocked = true; txt = Support.LockText(d.Id, function(k) return player:GetAttribute(k) end)
			end
			if d.Id == "DigIn" then txt, blocked = require(script:WaitForChild("DigInCard")).Row(r, txt, blocked) end   -- (dig-in: its own counts and teams)
			if d.Kind == "Unit" then txt, blocked = require(script:WaitForChild("UnitCard")).Row(r, txt, blocked) end   -- (units out: orders)
			r.Status.Text = txt
			r.Status.TextColor3 = blocked and COL.Red or Color3.fromRGB(150, 225, 130)
			r.Button:SetAttribute("Blocked", blocked)
			r.Button.BackgroundColor3 = blocked and Color3.fromRGB(70, 70, 64) or (d.Tab == "Defensive" and Color3.fromRGB(70, 104, 128) or Color3.fromRGB(150, 66, 50))
			r.Button.AutoButtonColor = not blocked
			if r.Button2 then
				r.Button2:SetAttribute("Blocked", blocked)
				r.Button2.BackgroundColor3 = r.Button.BackgroundColor3; r.Button2.AutoButtonColor = not blocked
			end
		end
	end
	refresh()
	task.spawn(function()
		while supportToken == token and grid.Parent and win.Visible do refresh(); task.wait(0.5) end
	end)
end

-- ---------------- MASTERY ----------------
-- every tank you own with its mastery level; pick one for its upgrade tree
local masteryFilter = nil      -- nil = every nation
local showMasteryTab
function showMasteryTab()
	body:ClearAllChildren()
	local s = state or pull()
	if not s then label(body, "Loading…", UDim2.fromScale(1, 1)) return end
	local MX = require(SQ:WaitForChild("Mastery"))
	local front = frontFaction()
	local function entry(id) return (s.Mastery or {})[id] or { XP = 0, U = {} } end
	local list = {}
	for id, n in s.Owned do
		local t = C.Tanks[id]
		if n > 0 and t and not t.Hidden and (not masteryFilter or t.Faction == masteryFilter) then table.insert(list, id) end
	end
	table.sort(list, function(a, b)
		local ta, tb = C.Tanks[a], C.Tanks[b]
		if (ta.Faction == front) ~= (tb.Faction == front) then return ta.Faction == front end
		local xa, xb = entry(a).XP or 0, entry(b).XP or 0
		if xa ~= xb then return xa > xb end
		return ta.Name < tb.Name
	end)
	if not masteryFocus or not table.find(list, masteryFocus) then masteryFocus = list[1] end
	-- nation filter
	local fx = 0
	for _, f in { { nil, "ALL" }, { "USSR", "SOVIET" }, { "US", "US" }, { "Germany", "GERMANY" } } do
		local w = f[1] and 78 or 52
		local b = button(body, f[2] .. ((f[1] and f[1] == front) and " ·" or ""), UDim2.fromOffset(w, 24), UDim2.fromOffset(fx, 0), masteryFilter == f[1] and COL.Tab or COL.Panel2)
		b.TextSize = 11
		b.Activated:Connect(function() masteryFilter = f[1]; showMasteryTab() end)
		fx += w + 4
	end
	local tip = label(body, "Tanks earn XP in battle. Levels 1 / 3 / 5 open each tier of their upgrades.", UDim2.new(1, -fx - 10, 0, 24), UDim2.fromOffset(fx + 8, 0), 11, COL.Dim, Enum.Font.Gotham)
	tip.TextXAlignment = Enum.TextXAlignment.Left
	-- left: your tanks
	local LW = 300
	local sc = Instance.new("ScrollingFrame"); sc.Size = UDim2.new(0, LW, 1, -32); sc.Position = UDim2.fromOffset(0, 32)
	sc.BackgroundTransparency = 1; sc.BorderSizePixel = 0; sc.ScrollBarThickness = 6; sc.CanvasSize = UDim2.fromOffset(0, #list * 62); sc.Parent = body
	if #list == 0 then
		label(sc, "No tanks here yet. Open a Supply Crate in CRATES.", UDim2.new(1, -10, 0, 50), nil, 13, COL.Dim, Enum.Font.Gotham)
	end
	for k, id in list do
		local t = C.Tanks[id]
		local e = entry(id)
		local lv, nx = MX.Level(e.XP), MX.NextXP(e.XP)
		local bought = 0; for _, v in (e.U or {}) do bought += v end
		local on = id == masteryFocus
		local r = Instance.new("TextButton"); r.Name = "M_" .. id; r.Text = ""; r.Size = UDim2.new(1, -10, 0, 56); r.Position = UDim2.fromOffset(0, (k - 1) * 62)
		r.BackgroundColor3 = on and Color3.fromRGB(66, 72, 52) or COL.Panel2; r.AutoButtonColor = true; r.BorderSizePixel = 0; r.Parent = sc; corner(r, 6)
		stroke(r, on and COL.Gold or rarCol(t.Rarity), on and 2 or 1)
		local vb = frame(r, UDim2.fromOffset(76, 50), UDim2.fromOffset(3, 3), COL.Panel, 1); viewport(vb, id)
		local nm = label(r, t.Name, UDim2.new(1, -132, 0, 18), UDim2.fromOffset(84, 4), 13, COL.Text)
		nm.TextXAlignment = Enum.TextXAlignment.Left; nm.TextWrapped = false; nm.TextTruncate = Enum.TextTruncate.AtEnd
		local sub = label(r, (t.Rarity == "Issue" and "Issued" or t.Rarity) .. "  ·  " .. bought .. " / 12 upgrades", UDim2.new(1, -132, 0, 14), UDim2.fromOffset(84, 22), 11, rarCol(t.Rarity), Enum.Font.Gotham)
		sub.TextXAlignment = Enum.TextXAlignment.Left
		local bg = frame(r, UDim2.new(1, -132, 0, 6), UDim2.fromOffset(84, 42), Color3.fromRGB(58, 60, 52)); corner(bg, 3)
		local prev = MX.Levels[lv] or 0
		local fl = frame(bg, UDim2.fromScale(nx and math.clamp((e.XP - prev) / (nx - prev), 0.03, 1) or 1, 1), nil, COL.Gold); corner(fl, 3)
		local badge = frame(r, UDim2.fromOffset(38, 38), UDim2.new(1, -44, 0.5, -19), lv >= 5 and COL.Gold or Color3.fromRGB(32, 34, 28)); corner(badge, 19)
		stroke(badge, COL.Gold, 2)
		label(badge, tostring(lv), UDim2.fromScale(1, 1), nil, 18, lv >= 5 and Color3.fromRGB(40, 32, 8) or COL.Gold, Enum.Font.GothamBlack)
		r.Activated:Connect(function() masteryFocus = id; showMasteryTab() end)
	end
	-- right: the chosen tank and its tree
	local pane = frame(body, UDim2.new(1, -LW - 10, 1, -32), UDim2.fromOffset(LW + 10, 32), COL.Panel2); corner(pane, 8)
	local id = masteryFocus
	if not id then label(pane, "Your tanks and their upgrades show here.", UDim2.fromScale(1, 1), nil, 14, COL.Dim, Enum.Font.Gotham) return end
	local t = C.Tanks[id]
	local e = entry(id)
	local lv, nx = MX.Level(e.XP), MX.NextXP(e.XP)
	local show = frame(pane, UDim2.fromOffset(196, 128), UDim2.fromOffset(8, 8), Color3.fromRGB(22, 23, 20)); corner(show, 6)
	stroke(show, rarCol(t.Rarity), 1.5)
	viewport(show, id, true)
	local function L(text, x, y, w, h, ts, col, font)
		local l = label(pane, text, UDim2.new(1, -x - 10, 0, h), UDim2.fromOffset(x, y), ts, col, font)
		l.TextXAlignment = Enum.TextXAlignment.Left; return l
	end
	local nm = L(t.Name, 214, 8, 0, 24, 19, COL.Text, Enum.Font.GothamBlack); nm.TextWrapped = false; nm.TextTruncate = Enum.TextTruncate.AtEnd
	L((t.Rarity == "Issue" and "Issued" or t.Rarity) .. "  ·  " .. (TYPE_NAME[t.Type] or t.Type) .. (t.Year and ("  ·  " .. t.Year) or ""), 214, 32, 0, 14, 12, rarCol(t.Rarity), Enum.Font.Gotham)
	L("MASTERY " .. lv .. (lv >= 5 and "  ·  MAX" or ""), 214, 54, 0, 20, 16, COL.Gold, Enum.Font.GothamBlack)
	local bg = frame(pane, UDim2.new(1, -224, 0, 10), UDim2.fromOffset(214, 78), Color3.fromRGB(58, 60, 52)); corner(bg, 5)
	local prev = MX.Levels[lv] or 0
	local fl = frame(bg, UDim2.fromScale(nx and math.clamp((e.XP - prev) / (nx - prev), 0.03, 1) or 1, 1), nil, COL.Gold); corner(fl, 5)
	L(nx and string.format("%d / %d XP to level %d", e.XP, nx, lv + 1) or string.format("%d XP · fully mastered", e.XP), 214, 92, 0, 14, 11, COL.Text, Enum.Font.Gotham)
	local nextTier
	for k2, need in MX.TierLevel do if lv < need then nextTier = { k2, need } break end end
	L(nextTier and string.format("Level %d opens tier %d upgrades.", nextTier[2], nextTier[1]) or "Every tier is open.", 214, 108, 0, 14, 11, COL.Dim, Enum.Font.Gotham)
	L("XP: kills 30-75 · captures " .. MX.CAPTURE_XP .. " · duplicate from a crate " .. MX.DUPE_XP, 214, 122, 0, 14, 10, COL.Dim, Enum.Font.Gotham)
	-- the four upgrades, three tiers each
	for k2, u in MX.List do
		local cx, cy = (k2 - 1) % 2, math.floor((k2 - 1) / 2)
		local card = frame(pane, UDim2.new(0.5, -12, 0, 112), UDim2.new(cx * 0.5, 8 - cx * 4, 0, 146 + cy * 118), Color3.fromRGB(32, 34, 29)); corner(card, 6)
		local have = (e.U and e.U[u.Id]) or 0
		stroke(card, have >= 3 and COL.Gold or Color3.fromRGB(64, 66, 58), 1.2)
		local ic = frame(card, UDim2.fromOffset(30, 30), UDim2.fromOffset(8, 8), Color3.fromRGB(58, 52, 30)); corner(ic, 15)
		label(ic, u.Icon or "•", UDim2.fromScale(1, 1), nil, 15, COL.Gold, Enum.Font.GothamBlack)
		local un = label(card, u.Name, UDim2.new(1, -50, 0, 16), UDim2.fromOffset(44, 7), 13, COL.Text); un.TextXAlignment = Enum.TextXAlignment.Left
		local tot = have * (u.Pct or 0)
		local ul = label(card, (u.Per or "") .. " per tier" .. (have > 0 and ("  ·  now " .. (u.Sign or "+") .. tot .. "% " .. (u.Stat or "")) or ""), UDim2.new(1, -50, 0, 14), UDim2.fromOffset(44, 24), 10, have > 0 and Color3.fromRGB(150, 230, 130) or COL.Dim, Enum.Font.Gotham)
		ul.TextXAlignment = Enum.TextXAlignment.Left
		-- tier pips with the mastery level each needs
		for p = 1, 3 do
			local pip = frame(card, UDim2.new(1 / 3, -8, 0, 16), UDim2.new((p - 1) / 3, 6 + (p - 1) * 1, 0, 46), p <= have and COL.Gold or (lv >= MX.TierLevel[p] and Color3.fromRGB(78, 80, 66) or Color3.fromRGB(46, 47, 42)))
			corner(pip, 4)
			label(pip, p <= have and ("TIER " .. p) or ("M" .. MX.TierLevel[p]), UDim2.fromScale(1, 1), nil, 10, p <= have and Color3.fromRGB(40, 32, 8) or COL.Dim, Enum.Font.GothamBlack)
		end
		local tier = have + 1
		local txt, col, can = "MAXED", Color3.fromRGB(70, 64, 34), false
		if tier <= 3 then
			local ok = MX.CanBuy(e, u.Id, tier)
			local cost = MX.Cost(u.Id, tier, t.Rarity)
			if ok then
				local afford = (player:GetAttribute("Supplies") or 0) >= cost
				txt = "BUY TIER " .. tier .. "  ·  " .. cost; col = afford and Color3.fromRGB(150, 110, 40) or Color3.fromRGB(96, 74, 40); can = true
			else txt = "NEEDS MASTERY " .. MX.TierLevel[tier]; col = Color3.fromRGB(56, 56, 52) end
		end
		local bb = button(card, txt, UDim2.new(1, -16, 0, 34), UDim2.new(0, 8, 1, -42), col)
		bb.TextSize = 12; bb.AutoButtonColor = can
		if can then
			bb.Activated:Connect(function()
				local ok, res = pcall(function() return Garage:InvokeServer("BuyMastery", id, u.Id) end)
				if ok and res and res.State then state = res.State; setSupText(); showMasteryTab()
				elseif ok and res and res.Error then bb.Text = res.Error:sub(1, 30) end
			end)
		end
	end
	local inv = button(pane, "SEE IN INVENTORY", UDim2.fromOffset(150, 24), UDim2.new(1, -158, 1, -30), COL.Tab)
	inv.TextSize = 11
	inv.Activated:Connect(function() invFaction = t.Faction; if jumpTo then jumpTo("Platoon") end end)
	local keep = (s.KeepRarity or "Legendary")
	local order = { Issue = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Unique = 7, Exotic = 8 }
	local kept = (order[t.Rarity] or 0) >= (order[keep] or 5)
	local kl = label(pane, kept and "Kept through rebirths, with its mastery." or ("Lost on rebirth (only " .. keep .. " and rarer are kept)."), UDim2.new(1, -176, 0, 24), UDim2.new(0, 10, 1, -30), 10, kept and Color3.fromRGB(150, 230, 130) or COL.Dim, Enum.Font.Gotham)
	kl.TextXAlignment = Enum.TextXAlignment.Left
end

-- ---------------- REBIRTH ----------------
local rebirthArmed = false
local showRebirthTab
function showRebirthTab()
	body:ClearAllChildren()
	rebirthArmed = false
	local s = state or pull() or {}
	local A = require(SQ:WaitForChild("AreaDefs"))
	local n = player:GetAttribute("Rebirths") or 0
	local can = player:GetAttribute("CanRebirth") == true
	local PINK = Color3.fromRGB(230, 140, 220)
	-- left: where you stand
	local lp = frame(body, UDim2.new(0, 300, 1, 0), nil, COL.Panel2); corner(lp, 8)
	local function LL(text, y, h, ts, col, font, parent)
		local l = label(parent or lp, text, UDim2.new(1, -24, 0, h), UDim2.fromOffset(12, y), ts, col, font)
		l.TextXAlignment = Enum.TextXAlignment.Left; return l
	end
	local Ranks = require(SQ:WaitForChild("Ranks"))
	local rk, nxt = Ranks.Of(n), Ranks.Of(n + 1)
	LL("REBIRTHS", 10, 16, 12, COL.Dim, Enum.Font.GothamBold)
	LL(tostring(n), 26, 54, 50, PINK, Enum.Font.GothamBlack)
	local rl = LL(rk.Short, 30, 20, 16, Ranks.TierColor[rk.Tier] or COL.Gold, Enum.Font.GothamBlack); rl.Position = UDim2.fromOffset(84, 30)
	local rn = LL(rk.Name:upper(), 50, 16, 12, COL.Text, Enum.Font.GothamBold); rn.Position = UDim2.fromOffset(84, 50)
	-- the insignia of your rank
	do
		local img, off, size = Ranks.Image(rk.Index)
		local ins = Instance.new("ImageLabel"); ins.BackgroundTransparency = 1; ins.Image = img; ins.ImageRectOffset = off; ins.ImageRectSize = size
		ins.Size = UDim2.fromOffset(64, 64); ins.Position = UDim2.new(1, -74, 0, 10); ins.ScaleType = Enum.ScaleType.Fit; ins.Parent = lp
	end
	LL(n > 0 and ("+" .. math.floor(n * Ranks.SUPPLY_BONUS * 100 + 0.5) .. "% Supplies from everything") or "No rebirths yet", 82, 16, 13, COL.Gold, Enum.Font.GothamBold)
	-- milestones
	LL("MILESTONES", 110, 16, 12, COL.Dim, Enum.Font.GothamBold)
	for k, m in { { 1, "Platoon slot 5" }, { 3, "Platoon slot 6" }, { 5, "The Korean War (after Okinawa)" }, { 10, "The Vietnam War (after Korea)" } } do
		local got = n >= m[1]
		local row = frame(lp, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 130 + (k - 1) * 27), got and Color3.fromRGB(64, 44, 66) or Color3.fromRGB(36, 37, 33)); corner(row, 6)
		stroke(row, got and PINK or Color3.fromRGB(70, 70, 64), 1)
		local tag = label(row, "R" .. m[1], UDim2.fromOffset(36, 24), nil, 13, got and PINK or COL.Dim, Enum.Font.GothamBlack)
		local tl = label(row, m[2], UDim2.new(1, -70, 1, 0), UDim2.fromOffset(38, 0), 12, got and COL.Text or COL.Dim, Enum.Font.Gotham); tl.TextXAlignment = Enum.TextXAlignment.Left
		label(row, got and "✓" or "", UDim2.fromOffset(26, 24), UDim2.new(1, -28, 0, 0), 15, Color3.fromRGB(150, 230, 130), Enum.Font.GothamBlack)
	end
	-- the campaign so far
	LL("THE WAR", 246, 16, 12, COL.Dim, Enum.Font.GothamBold)
	local cur = player:GetAttribute("Area")
	-- (the whole war for this commander: WW2, then Korea from rebirth 5 and Vietnam from 10, once they're built)
	local fronts = table.clone(A.Order)
	if n >= A.Korea.Rebirths then for _, id in A.Korea.Order do table.insert(fronts, id) end end
	if n >= A.Vietnam.Rebirths then for _, id in A.Vietnam.Order do table.insert(fronts, id) end end
	local endId = A.CampaignEnd and A.CampaignEnd(n) or fronts[#fronts]
	local idx = table.find(fronts, cur) or 1
	local total = #fronts
	local done = can and total or math.max(0, idx - 1)
	local bar = frame(lp, UDim2.new(1, -24, 0, 12), UDim2.fromOffset(12, 268), Color3.fromRGB(46, 47, 42)); corner(bar, 6)
	local bf = frame(bar, UDim2.fromScale(math.max(0.02, done / total), 1), nil, can and PINK or COL.Gold); corner(bf, 6)
	LL(string.format("%d of %d fronts won", done, total), 284, 16, 12, COL.Text, Enum.Font.GothamBold)
	local def = A.Get and A.Get(cur)
	LL(can and "The war is won - your rebirth is free." or ("Now fighting: " .. ((def and def.Name) or tostring(cur)) .. ".  Win at " .. string.upper(endId or "Okinawa") .. " for a free rebirth, or buy one with Supplies."), 302, 34, 11, COL.Dim, Enum.Font.Gotham)
	-- the command perks of rank
	LL("RANK REWARDS", 344, 16, 12, COL.Dim, Enum.Font.GothamBold)
	-- (a scrolling list: there are more of them than fit)
	local pl = Instance.new("ScrollingFrame"); pl.BackgroundTransparency = 1; pl.BorderSizePixel = 0
	pl.Size = UDim2.new(1, -6, 1, -364); pl.Position = UDim2.fromOffset(0, 362); pl.ScrollBarThickness = 5
	pl.ScrollBarImageColor3 = Color3.fromRGB(150, 140, 110); pl.CanvasSize = UDim2.fromOffset(0, #Ranks.PERKS * 21 + 4); pl.Parent = lp
	for k, pk in Ranks.PERKS do
		local got = rk.Index >= pk.Index
		local row = frame(pl, UDim2.new(1, -18, 0, 19), UDim2.fromOffset(12, (k - 1) * 21), got and Color3.fromRGB(64, 56, 34) or Color3.fromRGB(36, 37, 33)); corner(row, 5)
		stroke(row, got and COL.Gold or Color3.fromRGB(70, 70, 64), 1)
		local short = Ranks.List[pk.Index][2]
		local tag = label(row, short, UDim2.fromOffset(62, 19), UDim2.fromOffset(4, 0), 11, got and COL.Gold or COL.Dim, Enum.Font.GothamBlack)
		tag.TextXAlignment = Enum.TextXAlignment.Left
		local tl = label(row, pk.Text, UDim2.new(1, -96, 1, 0), UDim2.fromOffset(68, 0), 10, got and COL.Text or COL.Dim, Enum.Font.Gotham); tl.TextXAlignment = Enum.TextXAlignment.Left
		label(row, got and "✓" or "", UDim2.fromOffset(22, 19), UDim2.new(1, -24, 0, 0), 13, Color3.fromRGB(150, 230, 130), Enum.Font.GothamBlack)
	end
	-- right: the next rebirth
	local rp = frame(body, UDim2.new(1, -310, 1, 0), UDim2.fromOffset(310, 0), COL.Panel2); corner(rp, 8)
	stroke(rp, can and PINK or Color3.fromRGB(70, 70, 64), can and 2 or 1)
	LL("REBIRTH " .. (n + 1), 10, 30, 26, can and PINK or COL.Dim, Enum.Font.GothamBlack, rp)
	local sId = A.StartArea and A.StartArea(n + 1) or "Leningrad"
	local sDef = A.Get and A.Get(sId)
	LL("Start the war again from " .. ((sDef and sDef.Name) and sDef.Name:gsub("^THE ", ""):lower():gsub("^%l", string.upper) or sId) .. ", stronger.", 42, 16, 13, COL.Dim, Enum.Font.Gotham, rp)
	LL("YOU KEEP", 70, 16, 13, Color3.fromRGB(150, 240, 130), Enum.Font.GothamBlack, rp)
	LL("Every " .. (s.KeepRarity or "Legendary") .. " (and rarer) tank, with its mastery and upgrades.", 88, 32, 12, COL.Text, Enum.Font.Gotham, rp)
	LL("YOU LOSE", 124, 16, 13, Color3.fromRGB(255, 130, 110), Enum.Font.GothamBlack, rp)
	LL("All other tanks, your Supplies (back to " .. (s.RebirthSupplies or 2500) .. "), platoon upgrades, and slots past " .. (s.RebirthSlots or 3) .. ". The campaign restarts.", 142, 46, 12, COL.Text, Enum.Font.Gotham, rp)
	LL("YOU GAIN", 192, 16, 13, COL.Gold, Enum.Font.GothamBlack, rp)
	local gain = "Promotion to " .. nxt.Name .. ".  +" .. math.floor((n + 1) * Ranks.SUPPLY_BONUS * 100 + 0.5) .. "% Supplies from everything, for good."
	for _, pk in Ranks.PERKS do if pk.Index == nxt.Index then gain ..= "  " .. pk.Text .. "." end end
	if n + 1 == 1 then gain ..= "  Platoon slot 5 can be bought." elseif n + 1 == 3 then gain ..= "  Platoon slot 6 can be bought." elseif n + 1 == 5 then gain ..= "  The KOREAN WAR opens after Okinawa." end
	LL(gain, 210, 36, 12, COL.Text, Enum.Font.Gotham, rp)
	-- your keepers
	local order = { Issue = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Unique = 7, Exotic = 8 }
	local keepRank = order[s.KeepRarity or "Legendary"] or 5
	local keepers = {}
	for id, c in (s.Owned or {}) do local t = C.Tanks[id]; if c > 0 and t and (order[t.Rarity] or 0) >= keepRank then table.insert(keepers, t.Short or t.Name) end end
	table.sort(keepers)
	-- (the whole list didn't fit in three lines and stopped mid-name: more room, and past 40 a count)
	local shownK = keepers
	if #keepers > 40 then shownK = table.move(keepers, 1, 40, 1, {}); table.insert(shownK, "and " .. (#keepers - 40) .. " more") end
	LL(#keepers > 0 and ("Would keep (" .. #keepers .. "): " .. table.concat(shownK, ", ")) or "You have no " .. (s.KeepRarity or "Legendary") .. " tanks yet - you would keep none.", 252, 120, 11, #keepers > 0 and Color3.fromRGB(150, 230, 130) or COL.Dim, Enum.Font.Gotham, rp)
	-- free once the war is won; otherwise bought with Supplies (the price rises with each rebirth)
	local cost = s.RebirthCost or player:GetAttribute("RebirthCost") or Ranks.SupplyCost(n)
	local have = player:GetAttribute("Supplies") or s.Supplies or 0
	local afford = can or have >= cost
	local txt = can and "REBIRTH  ·  FREE" or (afford and ("REBIRTH  ·  " .. cost .. " SUPPLIES") or ("NEED " .. cost .. " SUPPLIES  ·  OR WIN AT " .. string.upper(endId or "OKINAWA")))
	local go = button(rp, txt, UDim2.new(1, -24, 0, 50), UDim2.new(0, 12, 1, -62), afford and Color3.fromRGB(150, 50, 140) or Color3.fromRGB(56, 52, 56))
	go.Name = "RebirthGo"; go.TextSize = afford and 17 or 13; go.AutoButtonColor = afford
	if afford then
		go.Activated:Connect(function()
			if not rebirthArmed then rebirthArmed = true; go.Text = "SURE?  PRESS AGAIN TO REBIRTH"; go.BackgroundColor3 = Color3.fromRGB(190, 60, 170); return end
			go.Text = "..."
			local ok, res = pcall(function() return Garage:InvokeServer("Rebirth", (not can) and "Supplies" or nil) end)
			if ok and res and res.State then state = res.State; if closeWin then closeWin() end
			else go.Text = (ok and res and res.Error or "Couldn't rebirth"):sub(1, 40) end
		end)
	end
end

-- ---------------- open / close ----------------
local tab = "Crates"
-- ---------------- the STORE tab: the game passes, each with its icon, what it does, its price and a buy button ----------------
local PassCfg = require(game.ReplicatedStorage.Squads:WaitForChild("PassConfig"))
local PASSES = {
	{ Id = PassCfg.AutoSkipPassId, Name = "AUTO SKIP CRATES", Price = 149, Icon = "rbxassetid://80203130443554", Attr = "CanAutoSkip", Col = Color3.fromRGB(60, 120, 210),
		Text = "Crates open instantly - no opening animation, no button to press. Straight to your new tank, every time. Includes manual skip." },
	-- (the icon is the pass's own, from the Creator Dashboard - change it there and the store follows)
	{ Id = PassCfg.LuckBoostPassId, Name = "LUCK BOOST", Price = 99, Icon = "", IconFromPass = true, Attr = "HasLuckBoost", Col = Color3.fromRGB(70, 170, 90),
		-- (the pass art is a round badge: a rounded-square plate in its own olive sits behind it so the
		-- frame matches the other passes' rounded squares)
		Back = { Color3.fromRGB(61, 72, 38), Color3.fromRGB(46, 56, 29) },
		Text = "Double the chance of Rare, Epic, Legendary, Mythic, Unique and Exotic vehicles in every crate you open." },
}
-- fetch pass icons from Roblox (once, in the background)
task.spawn(function()
	for _, p in PASSES do
		if p.IconFromPass and (p.Id or 0) > 0 then
			local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(p.Id, Enum.InfoType.GamePass) end)
			if ok and info and info.IconImageAssetId and info.IconImageAssetId > 0 then p.Icon = "rbxassetid://" .. info.IconImageAssetId end
		end
	end
end)
-- starter packs (one per nation): square store art, the tank each one hands over, and its front
local STARTER_ART = { USSR = "rbxassetid://137870331478469", Germany = "rbxassetid://132484735024633", US = "rbxassetid://108909263300305" }
local STARTER_COL = { USSR = Color3.fromRGB(190, 50, 40), Germany = Color3.fromRGB(140, 146, 136), US = Color3.fromRGB(60, 100, 190) }
local STARTER_PRICE = 29
local function buyButton(parent, owned, price, size, pos, passId, attr)
	local buy = button(parent, owned and "OWNED" or ("BUY  \u{E002}" .. price), size, pos, owned and Color3.fromRGB(60, 64, 56) or Color3.fromRGB(40, 130, 70))
	buy.Name = "Buy_" .. attr; buy.TextSize = 16; buy.Font = Enum.Font.GothamBlack; buy.AutoButtonColor = not owned
	buy.Activated:Connect(function()
		if player:GetAttribute(attr) == true then return end
		pcall(function() game:GetService("MarketplaceService"):PromptGamePassPurchase(player, passId) end)
	end)
	return buy
end
local function section(parent, text, y)
	local h = label(parent, text, UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, y), 12, COL.Gold, Enum.Font.GothamBlack)
	h.TextXAlignment = Enum.TextXAlignment.Left
	local ln = frame(parent, UDim2.new(1, -24, 0, 1), UDim2.fromOffset(12, y + 20), COL.Gold, 0.7)
end
-- the bundle's banner scene: the three tanks rolling past line-abreast, seen from low down at the
-- roadside like a parade photo, with a gently drifting camera
local function paradeViewport(parent, ids)
	local vf = Instance.new("ViewportFrame"); vf.Size = UDim2.fromScale(1, 1); vf.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	vf.BackgroundTransparency = 0; vf.Ambient = Color3.fromRGB(196, 188, 172); vf.LightColor = Color3.fromRGB(255, 244, 222)
	vf.LightDirection = Vector3.new(0.5, -1, 0.7); vf.Parent = parent; corner(vf, 10)
	local sky = Instance.new("UIGradient"); sky.Rotation = 90
	sky.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(118, 150, 190)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(226, 200, 150)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 96, 64)) })
	sky.Parent = vf
	local world = Instance.new("WorldModel"); world.Parent = vf
	local function part(size, cf, col, mat)
		local p = Instance.new("Part"); p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth; p.Parent = world; return p
	end
	local rng = Random.new(1945)
	-- The street is built once and stays still; the TANKS and the CAMERA drive down it (towards -Z), and every
	-- PERIOD studs they hop back by exactly PERIOD - the dressing repeats every PERIOD studs, so the hop can't
	-- be seen. (Moving the camera is far cheaper than sliding hundreds of street parts every frame.)
	local PERIOD = 30
	local Z0, Z1 = -40, 110
	-- the parade road: cobbles, kerbs, dashed centre markings
	part(Vector3.new(80, 0.4, 1200), CFrame.new(0, -0.2, 50), Color3.fromRGB(92, 88, 80), Enum.Material.Cobblestone)
	for _, x in { -15.5, 15.5 } do part(Vector3.new(1, 0.7, 1200), CFrame.new(x, 0.15, 50), Color3.fromRGB(170, 164, 150), Enum.Material.Concrete) end
	for z = -300, 300, 7.5 do part(Vector3.new(0.35, 0.05, 3.5), CFrame.new(0, 0.02, z), Color3.fromRGB(236, 232, 214)) end
	-- the far side (behind the tanks from where we stand): pavement, a cheering crowd, flagpoles with
	-- crimson / gold pennants (no national flags), bunting, and tall city fronts with lit windows
	part(Vector3.new(10, 0.8, 1200), CFrame.new(21, 0.2, 50), Color3.fromRGB(150, 144, 132), Enum.Material.Concrete)
	-- beyond the detailed stretch the same two buildings keep repeating all the way to the horizon (plain
	-- blocks - too far off for windows or people to show), so the street never runs out
	for base = Z0 - PERIOD * 16, 140, PERIOD do
		if base >= Z0 and base < Z1 then continue end
		for j, dz in { 7.5, 22.5 } do
			local h = j == 1 and 24 or 19
			part(Vector3.new(6, h, 14.6), CFrame.new(28, h / 2, base + dz), j == 1 and Color3.fromRGB(176, 146, 118) or Color3.fromRGB(150, 136, 120), Enum.Material.Brick)
			part(Vector3.new(6.6, 0.6, 15.2), CFrame.new(28, h, base + dz), Color3.fromRGB(110, 96, 84), Enum.Material.Concrete)
		end
		part(Vector3.new(0.25, 12, 0.25), CFrame.new(21, 6, base), Color3.fromRGB(200, 186, 140), Enum.Material.Metal)
	end
	local COATS = { Color3.fromRGB(70, 64, 56), Color3.fromRGB(96, 70, 52), Color3.fromRGB(52, 60, 74), Color3.fromRGB(120, 110, 92), Color3.fromRGB(84, 40, 36), Color3.fromRGB(60, 72, 50) }
	-- one PERIOD-long stretch of crowd, repeated
	local pattern = {}
	for z = 0, PERIOD - 2.5, 2.5 do
		table.insert(pattern, { Z = z + rng:NextNumber(-0.2, 0.2), X = 17.4 + rng:NextNumber(-0.3, 0.5), H = rng:NextNumber(1.5, 1.9),
			C = COATS[rng:NextInteger(1, #COATS)], Arm = rng:NextNumber() < 0.4, Ph = rng:NextNumber(0, 6.28) })
	end
	local arms = {}
	-- the near stretch (where you can make people out) gets real R15 Robloxians, below; further off the
	-- crowd is these little stand-ins, too small to tell apart
	local R15_FROM, R15_TO = -10, 80
	-- phones and "Battlefield detail: Low" keep the simple crowd everywhere (21 animated rigs is a lot for a phone)
	local lite = settings.Detail == "Low" or (UIS.TouchEnabled and not UIS.KeyboardEnabled)
	if lite then R15_FROM, R15_TO = 1e9, 1e9 end
	for base = Z0, Z1 - PERIOD, PERIOD do
		if base >= R15_FROM and base < R15_TO then continue end
		for _, q in pattern do
			local z = base + q.Z
			part(Vector3.new(0.6, q.H, 0.55), CFrame.new(q.X, 0.6 + q.H / 2, z), q.C, Enum.Material.Fabric)
			local head = part(Vector3.new(0.42, 0.42, 0.42), CFrame.new(q.X, 0.6 + q.H + 0.24, z), Color3.fromRGB(214, 172, 140)); head.Shape = Enum.PartType.Ball
			if q.Arm then
				-- a raised arm that waves
				local pivot = CFrame.new(q.X - 0.1, 0.6 + q.H - 0.05, z - 0.3)
				local a = part(Vector3.new(0.14, 0.85, 0.14), pivot, q.C, Enum.Material.Fabric)
				table.insert(arms, { P = a, Pivot = pivot, Ph = q.Ph })
			end
		end
	end
	-- R15 Robloxians along the kerb: 1940s pedestrians (coats, hats) and soldiers in their army's uniform,
	-- all facing the road - jumping, cheering with both arms up, or waving. The same 7 people repeat every
	-- PERIOD studs, so the camera's hop back is invisible.
	local people = {}
	local rigSrc = SQ:FindFirstChild("ParadeRig")
	if rigSrc then
		local okO, Outfit = pcall(require, SQ:FindFirstChild("Outfitter"))
		local SKIN = { Color3.fromRGB(234, 190, 160), Color3.fromRGB(204, 160, 124), Color3.fromRGB(160, 116, 84), Color3.fromRGB(226, 182, 146) }
		local COAT = { Color3.fromRGB(84, 70, 58), Color3.fromRGB(60, 64, 78), Color3.fromRGB(120, 100, 76), Color3.fromRGB(96, 40, 38), Color3.fromRGB(70, 82, 64), Color3.fromRGB(150, 130, 104) }
		local TROU = { Color3.fromRGB(50, 50, 54), Color3.fromRGB(78, 70, 60), Color3.fromRGB(40, 44, 58), Color3.fromRGB(110, 96, 80) }
		local function weld(m, to, size, off, col, shape)
			local p = Instance.new("Part"); p.Size = size; p.Color = col; p.Material = Enum.Material.Fabric; p.CanCollide = false; p.Massless = true
			if shape then p.Shape = shape end
			p.CFrame = to.CFrame * off
			local w = Instance.new("WeldConstraint"); w.Part0 = to; w.Part1 = p; w.Parent = p; p.Parent = m
		end
		local function civilian(m, r)
			local skin, coat, trou = SKIN[r:NextInteger(1, #SKIN)], COAT[r:NextInteger(1, #COAT)], TROU[r:NextInteger(1, #TROU)]
			for _, d in m:GetChildren() do
				if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
					local n = d.Name
					if n == "Head" or n:find("Hand") then d.Color = skin
					elseif n:find("Torso") or n:find("Arm") then d.Color = coat; d.Material = Enum.Material.Fabric
					elseif n:find("Foot") then d.Color = Color3.fromRGB(36, 28, 22)
					else d.Color = trou; d.Material = Enum.Material.Fabric end
				end
			end
			-- a coat tail over the hips, a collar, and a hat (fedora or flat cap) on most
			local lt, ut, hd = m:FindFirstChild("LowerTorso"), m:FindFirstChild("UpperTorso"), m:FindFirstChild("Head")
			if lt then weld(m, lt, Vector3.new(lt.Size.X * 1.12, lt.Size.Y * 1.6, lt.Size.Z * 1.15), CFrame.new(0, -lt.Size.Y * 0.4, 0), coat) end
			if ut then weld(m, ut, Vector3.new(ut.Size.X * 0.7, ut.Size.Y * 0.18, ut.Size.Z * 1.08), CFrame.new(0, ut.Size.Y * 0.42, 0), coat:Lerp(Color3.new(0, 0, 0), 0.25)) end
			if hd then
				local hs = hd.Size
				local kind = r:NextInteger(1, 3)
				local hc = ({ Color3.fromRGB(60, 52, 44), Color3.fromRGB(40, 40, 44), Color3.fromRGB(110, 92, 70) })[r:NextInteger(1, 3)]
				if kind == 1 then       -- fedora: brim and crown
					weld(m, hd, Vector3.new(0.08, hs.X * 1.5, hs.X * 1.5), CFrame.new(0, hs.Y * 0.38, 0) * CFrame.Angles(0, 0, math.rad(90)), hc, Enum.PartType.Cylinder)
					weld(m, hd, Vector3.new(hs.Y * 0.4, hs.X * 0.95, hs.X * 0.95), CFrame.new(0, hs.Y * 0.58, 0) * CFrame.Angles(0, 0, math.rad(90)), hc, Enum.PartType.Cylinder)
				elseif kind == 2 then   -- flat cap with its peak
					weld(m, hd, Vector3.new(hs.X * 1.06, hs.Y * 0.22, hs.Z * 1.08), CFrame.new(0, hs.Y * 0.44, 0), hc)
					weld(m, hd, Vector3.new(hs.X * 0.8, 0.06, hs.Z * 0.35), CFrame.new(0, hs.Y * 0.36, -hs.Z * 0.62), hc)
				end
			end
		end
		local ARMIES = { "US", "USSR", "Germany" }
		local crowdPlan = {}
		for k = 1, 7 do
			table.insert(crowdPlan, { Z = (k - 0.5) * (PERIOD / 7) + rng:NextNumber(-0.6, 0.6), X = 17.2 + rng:NextNumber(-0.4, 0.6),
				Soldier = (k % 3 == 0) and ARMIES[(k / 3) % 3 + 1] or nil, Act = ({ "jump", "cheer", "wave", "cheer", "wave", "jump", "wave" })[k],
				Ph = rng:NextNumber(0, 6.28), Seed = rng:NextInteger(1, 1e6) })
		end
		for base = R15_FROM, R15_TO - PERIOD, PERIOD do
			for _, q in crowdPlan do
				local m = rigSrc:Clone()
				local hum = m:FindFirstChildOfClass("Humanoid")
				if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
				local bc = m:FindFirstChildOfClass("BodyColors"); if bc then bc:Destroy() end
				if q.Soldier and okO and Outfit and Outfit.Dress then pcall(Outfit.Dress, m, q.Soldier) else civilian(m, Random.new(q.Seed)) end
				pcall(function() m:ScaleTo(0.78) end)
				local root = m:FindFirstChild("HumanoidRootPart")
				if root then
					for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = (d == root); d.CastShadow = false end end
					local _, sz = m:GetBoundingBox()
					local home = CFrame.new(q.X, 0.6 + sz.Y / 2, base + q.Z) * CFrame.Angles(0, math.rad(90 + rng:NextNumber(-15, 15)), 0)
					m:PivotTo(home)
					m.Parent = world
					local function motor(part, name) local p = m:FindFirstChild(part); return p and p:FindFirstChild(name) end
					table.insert(people, { M = m, Home = home, Act = q.Act, Ph = q.Ph,
						RS = motor("RightUpperArm", "RightShoulder"), LS = motor("LeftUpperArm", "LeftShoulder"), RE = motor("RightLowerArm", "RightElbow") })
				end
			end
		end
	end
	for base = Z0, Z1 - PERIOD, PERIOD do
		for _, dz in { 0, 10, 20 } do
			local z = base + dz
			part(Vector3.new(0.25, 12, 0.25), CFrame.new(21, 6, z), Color3.fromRGB(200, 186, 140), Enum.Material.Metal)
			local col = (dz / 10) % 2 == 0 and Color3.fromRGB(196, 40, 34) or Color3.fromRGB(226, 180, 60)
			part(Vector3.new(0.08, 4.2, 2.6), CFrame.new(21, 9.8, z + 1.4), col, Enum.Material.Fabric)
		end
		for k = 0, 7 do
			local dz = k * 3.75
			local col = ({ Color3.fromRGB(196, 40, 34), Color3.fromRGB(226, 180, 60), Color3.fromRGB(236, 232, 214) })[k % 3 + 1]
			local sag = math.sin(((dz % 10) / 10) * math.pi) * 1.2
			part(Vector3.new(0.05, 0.8, 0.8), CFrame.new(21, 11.4 - sag, base + dz) * CFrame.Angles(math.rad(45), 0, 0), col, Enum.Material.Fabric)
		end
		-- two buildings per stretch
		for j, dz in { 7.5, 22.5 } do
			local h = j == 1 and 24 or 19
			local wall = j == 1 and Color3.fromRGB(176, 146, 118) or Color3.fromRGB(150, 136, 120)
			part(Vector3.new(6, h, 14.6), CFrame.new(28, h / 2, base + dz), wall, Enum.Material.Brick)
			part(Vector3.new(6.6, 0.6, 15.2), CFrame.new(28, h, base + dz), Color3.fromRGB(110, 96, 84), Enum.Material.Concrete)
			for wy = 6, h - 4, 5 do
				for wz = -4.5, 4.5, 4.5 do
					local lit = (wy + wz * 3 + j) % 3 < 1.2
					part(Vector3.new(0.1, 2, 1.6), CFrame.new(24.95, wy, base + dz + wz), lit and Color3.fromRGB(255, 214, 140) or Color3.fromRGB(58, 64, 74), lit and Enum.Material.Neon or Enum.Material.Glass)
				end
			end
		end
	end
	-- the three tanks in echelon, all heading the same way (towards -Z); they rock gently on their suspension
	local tanks = {}
	for k, id in ids do
		local src = Previews:FindFirstChild(id)
		if src then
			local m = src:Clone()
			-- (the menu previews are built small; at true scale beside the R15 crowd a tank stands about
			-- one and a half times a man's height)
			pcall(function() m:ScaleTo(m:GetScale() * 1.6) end)
			local cf, size = m:GetBoundingBox()
			-- staggered across the road so that, from the camera off the column's front-left, the three stand
			-- side by side in the shot instead of hiding behind one another
			local x = (k - (#ids + 1) / 2) * 10
			local z = -(k - (#ids + 1) / 2) * 7
			local home = CFrame.new(x, size.Y / 2, z + PERIOD)
			local rel = cf:Inverse() * m:GetPivot()
			m:PivotTo(home * rel)
			m.Parent = world
			table.insert(tanks, { M = m, Home = home, Rel = rel, Ph = k * 1.7, Size = size })
		end
	end
	-- running tracks: each tank's track mesh is traced once (raycasts need it in the workspace for a moment,
	-- far out of sight), hidden, and replaced by a chain of links round the same outline. The links run round
	-- at the column's speed, so the bottom run stays planted on the road while the tank rolls over it. Models
	-- with separate road wheels turn them too.
	local function along(ch, s0)
		s0 = s0 % ch.P
		local cum, poly = ch.Cum, ch.Poly
		local lo, hi = 1, #poly
		while lo < hi do
			local mid = (lo + hi + 1) // 2
			if cum[mid] <= s0 then lo = mid else hi = mid - 1 end
		end
		local p, q = poly[lo], poly[lo % #poly + 1]
		local seg = cum[lo + 1] - cum[lo]
		return p:Lerp(q, seg > 0 and (s0 - cum[lo]) / seg or 0), (q - p).Unit
	end
	local function fitChains(tk)
		local m = tk.M
		tk.Chains, tk.Wheels = {}, {}
		local meshes = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local n = p.Name:lower()
				if p:GetAttribute("TrackMesh") or (p:IsA("MeshPart") and n:find("track") and not n:find("spare")) then table.insert(meshes, p)
				elseif n:find("wheel") and not n:find("spare") then table.insert(tk.Wheels, { P = p, R = math.max(0.2, math.max(p.Size.Y, p.Size.Z) / 2) }) end
			end
		end
		if #meshes == 0 then return end
		local OFF = Vector3.new(0, 4000, 0)
		local Fw = tk.Home + OFF
		m:PivotTo(Fw * tk.Rel); m.Parent = workspace
		local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, p in meshes do
			local c = Fw:ToObjectSpace(p.CFrame); local h = p.Size / 2
			for _, a in { -1, 1 } do for _, b in { -1, 1 } do for _, d in { -1, 1 } do
				local v = c:PointToWorldSpace(Vector3.new(a * h.X, b * h.Y, d * h.Z)); mn = mn:Min(v); mx = mx:Max(v)
			end end end
			p.CanQuery = true
		end
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = meshes
		local xOut = math.max(math.abs(mn.X), math.abs(mx.X))
		local stp = math.max(0.05, (mx.Z - mn.Z) / 110)
		for _, sx in { -1, 1 } do
			local pts, xs = {}, {}
			for z = mn.Z, mx.Z, stp do
				for y = mn.Y, mx.Y, stp do
					local h = workspace:Raycast(Fw * Vector3.new(sx * (xOut + 1), y, z), Fw:VectorToWorldSpace(Vector3.new(-sx, 0, 0)) * (xOut * 0.55 + 1), rp)
					if h then table.insert(pts, Vector2.new(z, y)); table.insert(xs, math.abs(Fw:PointToObjectSpace(h.Position).X)) end
				end
			end
			if #pts > 20 then
				table.sort(xs)
				local xo = xs[math.max(1, math.floor(#xs * 0.5))]
				local width = math.clamp(tk.Size.X * 0.16, 0.45, 1.3)
				local cx = sx * (xo - width / 2 + 0.02)
				-- the outline: the convex hull of the silhouette, pulled in by half a link
				table.sort(pts, function(p, q) return p.X < q.X or (p.X == q.X and p.Y < q.Y) end)
				local function cross(o, a2, b2) return (a2.X - o.X) * (b2.Y - o.Y) - (a2.Y - o.Y) * (b2.X - o.X) end
				local lo, up = {}, {}
				for _, p in pts do while #lo >= 2 and cross(lo[#lo - 1], lo[#lo], p) <= 0 do table.remove(lo) end; table.insert(lo, p) end
				for i = #pts, 1, -1 do local p = pts[i]; while #up >= 2 and cross(up[#up - 1], up[#up], p) <= 0 do table.remove(up) end; table.insert(up, p) end
				table.remove(lo); table.remove(up)
				for _, p in up do table.insert(lo, p) end
				local THK = math.clamp(width * 0.2, 0.12, 0.26)
				local cen = Vector2.zero
				for _, p in lo do cen += p end
				cen /= #lo
				local poly = {}
				for _, p in lo do local d = p - cen; table.insert(poly, p - d.Unit * THK * 0.5) end
				-- (the bottom run runs rearward, +Z, as the path parameter grows: the column drives towards -Z)
				local lowI, lowY = 1, math.huge
				for i, p in poly do if p.Y < lowY then lowY, lowI = p.Y, i end end
				if poly[lowI % #poly + 1].X < poly[lowI].X then local rev = {}; for i = #poly, 1, -1 do table.insert(rev, poly[i]) end; poly = rev end
				local cum, P = { 0 }, 0
				for i = 1, #poly do P += (poly[i % #poly + 1] - poly[i]).Magnitude; cum[i + 1] = P end
				if P > 2 then
					local pitch = math.clamp(width * 0.36, 0.2, 0.42)
					local n = math.floor(P / pitch); pitch = P / n
					local links = {}
					for i = 1, n do
						local l = Instance.new("Part"); l.Name = "Link"; l.Anchored = true; l.CanCollide = false; l.CanQuery = false; l.CanTouch = false
						l.CastShadow = false; l.Material = Enum.Material.Metal
						l.TopSurface = Enum.SurfaceType.Smooth; l.BottomSurface = Enum.SurfaceType.Smooth
						l.Size = Vector3.new(width, THK, pitch * 0.88)
						-- (every other link a shade lighter, so the eye can follow them running round)
						l.Color = (i % 2 == 0) and Color3.fromRGB(74, 68, 60) or Color3.fromRGB(52, 48, 44)
						l.Parent = world
						links[i] = l
					end
					table.insert(tk.Chains, { X = cx, Poly = poly, Cum = cum, P = P, N = n, Pitch = pitch, Links = links })
				end
			end
		end
		for _, p in meshes do p.CanQuery = false end
		m.Parent = world
		if #tk.Chains > 0 then for _, p in meshes do p.Transparency = 1 end end
	end
	for _, tk in tanks do pcall(fitChains, tk) end
	-- the far end of the avenue: a triumphal arch with tall fronts either side closes the view, so the street
	-- never visibly runs out. It keeps the same distance ahead of the column (like a far landmark), riding
	-- along with the camera.
	local far = {}
	local STONE, STONE2 = Color3.fromRGB(206, 196, 176), Color3.fromRGB(176, 166, 148)
	local function farPart(size, off, col, mat)
		local p = part(size, CFrame.new(off), col, mat); table.insert(far, { P = p, Off = off })
	end
	local AZ = 175
	for _, sx in { -1, 1 } do
		farPart(Vector3.new(9, 30, 7), Vector3.new(sx * 13, 15, AZ), STONE, Enum.Material.Limestone)
		farPart(Vector3.new(10, 1.2, 8), Vector3.new(sx * 13, 0.6, AZ), STONE2, Enum.Material.Limestone)
		for _, cx in { -3, 3 } do farPart(Vector3.new(1.4, 22, 1.4), Vector3.new(sx * 13 + cx, 12, AZ - 4), STONE2, Enum.Material.Limestone) end
		-- the buildings that close the square behind it
		farPart(Vector3.new(60, 34, 10), Vector3.new(sx * 48, 17, AZ + 12), Color3.fromRGB(168, 142, 116), Enum.Material.Brick)
	end
	farPart(Vector3.new(35, 9, 7.4), Vector3.new(0, 34.5, AZ), STONE, Enum.Material.Limestone)
	farPart(Vector3.new(37, 1.2, 8), Vector3.new(0, 30.4, AZ), STONE2, Enum.Material.Limestone)
	farPart(Vector3.new(24, 2.4, 0.2), Vector3.new(0, 35, AZ - 3.8), Color3.fromRGB(226, 180, 60), Enum.Material.Metal)
	farPart(Vector3.new(60, 34, 10), Vector3.new(0, 17, AZ + 30), Color3.fromRGB(150, 130, 110), Enum.Material.Brick)
	-- exhaust: grey puffs from the back deck that drift up, swell and shrink away. (Kept OPAQUE: changing a
	-- part's Transparency every frame inside a ViewportFrame more than halves the frame rate)
	local puffs = {}
	for _, tk in tanks do
		for i = 1, 3 do
			local p = part(Vector3.one * (0.7 + i * 0.25), CFrame.new(0, -50, 0), Color3.fromRGB(150, 146, 140):Lerp(Color3.fromRGB(200, 192, 176), i / 3)); p.Shape = Enum.PartType.Ball
			p.Material = Enum.Material.SmoothPlastic; p.CastShadow = false
			table.insert(puffs, { P = p, T = tk, Age = (i - 1) / 3 * 1.6 })
		end
	end
	local cam = Instance.new("Camera"); cam.FieldOfView = 29; vf.CurrentCamera = cam; cam.Parent = vf
	local t = 0
	local SPEED = 4
	local function step(dt)
		t += dt
		local drive = -((t * SPEED) % PERIOD)            -- how far down the street the column is this lap
		local roll = CFrame.new(0, 0, drive)
		for _, f in far do f.P.CFrame = CFrame.new(f.Off + Vector3.new(0, 0, drive)) end
		for _, tk in tanks do
			-- (just a slight sway on the suspension: the tracks carry the motion now)
			local bob = math.sin(t * 2.3 + tk.Ph) * 0.012
			local pitch = math.sin(t * 2.3 + tk.Ph) * math.rad(0.25)
			local F = roll * tk.Home * CFrame.new(0, bob, 0) * CFrame.Angles(pitch, 0, 0)
			tk.M:PivotTo(F * tk.Rel)
			local run = t * SPEED
			for _, ch in (tk.Chains or {}) do
				local base = run % ch.P
				for k, l in ch.Links do
					-- (a rigid link between two pins on the path: it lies along the chord, never folding at a bend)
					local s0 = (k - 1) * ch.Pitch + base
					local pa = along(ch, s0)
					local pb = along(ch, s0 + ch.Pitch)
					local pt, d = (pa + pb) / 2, (pb - pa)
					if d.Magnitude < 1e-4 then pt, d = along(ch, s0) else d = d.Unit end
					local p = Vector3.new(ch.X, pt.Y, pt.X)
					l.CFrame = F * CFrame.lookAt(p, p + Vector3.new(0, d.Y, d.X), Vector3.new(0, -d.X, d.Y))
				end
			end
			-- road wheels roll with the ground (top going forward)
			for _, w in (tk.Wheels or {}) do
				local p = w.P
				p.CFrame = CFrame.new(p.Position) * CFrame.fromAxisAngle(F.RightVector, -SPEED * dt / w.R) * p.CFrame.Rotation
			end
		end
		for _, p in puffs do
			p.Age = (p.Age + dt) % 1.6
			local a = p.Age / 1.6
			local sz = p.T.Size
			-- (puffs are left behind as the tank drives on: they drift back along the road)
			local pos = (roll * p.T.Home).Position + Vector3.new(0.6, sz.Y * 0.15 + a * 2.4, sz.Z / 2 + 0.3 + a * (2 + SPEED * 1.6))
			-- (only the CFrame changes: resizing or recolouring parts every frame is what makes a ViewportFrame slow)
			p.P.CFrame = CFrame.new(pos)
		end
		for _, a in arms do
			a.P.CFrame = a.Pivot * CFrame.Angles(math.sin(t * 7 + a.Ph) * 0.45, 0, 0) * CFrame.new(0, 0.4, 0)
		end
		-- the R15 crowd: jumpers hop with both arms flung up, cheerers pump both fists over their heads,
		-- wavers wave one raised hand side to side
		for _, p in people do
			local s = t + p.Ph
			local up = 0
			if p.Act == "jump" then
				up = math.max(0, math.sin(s * 5)) * 0.9
				local fling = math.rad(150 + math.sin(s * 5) * 20)
				if p.RS then p.RS.Transform = CFrame.Angles(fling, 0, math.rad(-15)) end
				if p.LS then p.LS.Transform = CFrame.Angles(fling, 0, math.rad(15)) end
			elseif p.Act == "cheer" then
				up = math.max(0, math.sin(s * 3.2)) * 0.25
				local pump = math.rad(160 + math.sin(s * 6.4) * 18)
				if p.RS then p.RS.Transform = CFrame.Angles(pump, 0, math.rad(-12)) end
				if p.LS then p.LS.Transform = CFrame.Angles(pump, 0, math.rad(12)) end
			else
				if p.RS then p.RS.Transform = CFrame.Angles(math.rad(165), 0, math.rad(-10 + math.sin(s * 7) * 28)) end
				if p.RE then p.RE.Transform = CFrame.Angles(math.rad(10), 0, math.rad(math.sin(s * 7) * 20)) end
				if p.LS then p.LS.Transform = CFrame.new() end
			end
			p.M:PivotTo(p.Home + Vector3.new(0, up, 0))
		end
		-- low at the roadside, tilted up at the column like a parade photo; slid sideways so the tanks sit
		-- on the right of the bar, clear of the text
		-- in front of the column and off to its left, a little above tank height, so all three read clearly
		local ang = math.rad(-42 + math.sin(t * 0.3) * 3)
		local r = 31
		local focus = Vector3.new(0, 2.4, PERIOD + drive)
		cam.CFrame = CFrame.lookAt(focus + Vector3.new(math.sin(ang) * r, 7 - 2.4, -math.cos(ang) * r), focus) * CFrame.new(-8.6, 0.4, 0)
	end
	step(0)
	spinning[vf] = step
	vf.Destroying:Connect(function() spinning[vf] = nil end)

	-- fireworks and confetti over the sky (drawn on top of the scene, under the text)
	local fx = Instance.new("Frame"); fx.BackgroundTransparency = 1; fx.Size = UDim2.fromScale(1, 1); fx.ClipsDescendants = true; fx.Parent = parent
	local FW = { Color3.fromRGB(255, 220, 110), Color3.fromRGB(255, 90, 70), Color3.fromRGB(255, 255, 240), Color3.fromRGB(140, 230, 120), Color3.fromRGB(120, 180, 255) }
	local function burst()
		local cx, cy = rng:NextNumber(0.42, 0.97), rng:NextNumber(0.1, 0.42)
		local col = FW[rng:NextInteger(1, #FW)]
		-- the rocket's trail up
		local tr = Instance.new("Frame"); tr.AnchorPoint = Vector2.new(0.5, 0); tr.Size = UDim2.fromOffset(2, 26); tr.BackgroundColor3 = col; tr.BorderSizePixel = 0
		tr.Position = UDim2.fromScale(cx, 1); tr.Parent = fx
		local up = TweenService:Create(tr, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(cx, cy), BackgroundTransparency = 0.6 })
		up:Play(); up.Completed:Wait(); tr:Destroy()
		if not fx.Parent then return end
		-- flash, then a ring of sparks that fall and fade
		local fl = Instance.new("Frame"); fl.AnchorPoint = Vector2.new(0.5, 0.5); fl.Size = UDim2.fromOffset(10, 10); fl.Position = UDim2.fromScale(cx, cy)
		fl.BackgroundColor3 = Color3.new(1, 1, 1); fl.BorderSizePixel = 0; fl.Parent = fx; corner(fl, 10)
		TweenService:Create(fl, TweenInfo.new(0.35), { Size = UDim2.fromOffset(46, 46), BackgroundTransparency = 1 }):Play()
		game:GetService("Debris"):AddItem(fl, 0.4)
		local n = rng:NextInteger(14, 20)
		local rad = rng:NextNumber(38, 62)
		for i = 1, n do
			local ang = i / n * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
			local s = Instance.new("Frame"); s.AnchorPoint = Vector2.new(0.5, 0.5); s.Size = UDim2.fromOffset(4, 4); s.BorderSizePixel = 0
			s.BackgroundColor3 = i % 3 == 0 and Color3.new(1, 1, 1) or col; s.Position = UDim2.fromScale(cx, cy); s.Parent = fx; corner(s, 2)
			local dx, dy = math.cos(ang) * rad, math.sin(ang) * rad
			TweenService:Create(s, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.new(cx, dx, cy, dy) }):Play()
			task.delay(0.55, function()
				if s.Parent then TweenService:Create(s, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(cx, dx * 1.1, cy, dy + 26), BackgroundTransparency = 1, Size = UDim2.fromOffset(2, 2) }):Play() end
			end)
			game:GetService("Debris"):AddItem(s, 1.6)
		end
	end
	task.spawn(function()
		while fx.Parent and fx:IsDescendantOf(game) do
			if fx.AbsoluteSize.X > 0 and win.Visible then task.spawn(burst) end
			task.wait(rng:NextNumber(0.35, 0.9))
		end
	end)
	-- confetti drifting down
	local conf = {}
	for i = 1, 26 do
		local c = Instance.new("Frame"); c.AnchorPoint = Vector2.new(0.5, 0.5); c.Size = UDim2.fromOffset(rng:NextInteger(4, 7), rng:NextInteger(2, 4)); c.BorderSizePixel = 0
		c.BackgroundColor3 = FW[rng:NextInteger(1, #FW)]; c.Parent = fx
		table.insert(conf, { F = c, X = rng:NextNumber(0.3, 1), Y = rng:NextNumber(0, 1), V = rng:NextNumber(0.12, 0.25), W = rng:NextNumber(0, 6.28), R = rng:NextNumber(-300, 300) })
	end
	spinning[fx] = function(dt)
		for _, c in conf do
			c.Y += c.V * dt; c.W += dt * 2
			if c.Y > 1.05 then c.Y = -0.05; c.X = rng:NextNumber(0.3, 1) end
			c.F.Position = UDim2.fromScale(c.X + math.sin(c.W) * 0.01, c.Y); c.F.Rotation += c.R * dt
		end
	end
	fx.Destroying:Connect(function() spinning[fx] = nil end)
	return vf
end
local function showStore()
	body:ClearAllChildren()
	local sc = Instance.new("ScrollingFrame"); sc.Size = UDim2.fromScale(1, 1); sc.BackgroundTransparency = 1; sc.BorderSizePixel = 0
	sc.ScrollBarThickness = 6; sc.ScrollBarImageColor3 = COL.Steel; sc.CanvasSize = UDim2.fromOffset(0, 800); sc.ScrollingDirection = Enum.ScrollingDirection.Y
	sc.Parent = body
	local note = label(sc, "Game passes are yours forever, in every server.", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 2), 13, COL.Dim, Enum.Font.Gotham)
	-- WAR BONDS: the premium currency's packs (Developer Products), first. Not offered where paid random items
	-- are restricted - Bonds only open Elite crates.
	local T = 0
	if player:GetAttribute("PaidRandomRestricted") == false then
		section(sc, string.upper(BONDS.Name) .. "  ·  OPEN ELITE CRATES: EPIC OR RARER EVERY TIME", 26)
		local BuyBonds = SQ:FindFirstChild("BuyBonds")
		local cw = 252
		for k, p in BONDS.Packs or {} do
			local card = frame(sc, UDim2.fromOffset(cw, 150), UDim2.fromOffset(12 + (k - 1) * (cw + 8), 54), COL.Panel2); corner(card, 10); stroke(card, BOND_COL, 2)
			bondIcon(card, 54, UDim2.fromOffset(14, 16))
			local amt = label(card, "+" .. p.Bonds, UDim2.new(1, -90, 0, 30), UDim2.fromOffset(80, 10), 26, BOND_COL, Enum.Font.GothamBlack); amt.TextXAlignment = Enum.TextXAlignment.Left
			local nm = label(card, string.upper(BONDS.Name), UDim2.new(1, -90, 0, 16), UDim2.fromOffset(80, 40), 12, COL.Text, Enum.Font.GothamBold); nm.TextXAlignment = Enum.TextXAlignment.Left
			local n = math.floor(p.Bonds / (BONDS.ElitePrice or 100))
			local sub = label(card, n .. " Elite crate" .. (n == 1 and "" or "s") .. (p.Tag and ("  ·  " .. p.Tag) or ""), UDim2.new(1, -90, 0, 16), UDim2.fromOffset(80, 58), 11, p.Tag and COL.Gold or COL.Dim, Enum.Font.GothamBold); sub.TextXAlignment = Enum.TextXAlignment.Left
			local live = (p.Id or 0) > 0
			local b = button(card, live and ("BUY  \u{E002}" .. p.Price) or "SOON", UDim2.new(1, -20, 0, 38), UDim2.new(0, 10, 1, -48), live and Color3.fromRGB(40, 130, 70) or Color3.fromRGB(60, 64, 56))
			b.Name = "BuyBonds_" .. k; b.TextSize = 16; b.Font = Enum.Font.GothamBlack; b.AutoButtonColor = live
			b.Activated:Connect(function() if live and BuyBonds then BuyBonds:FireServer(k) end end)
		 end
		local free = label(sc, string.format("Free %s: +%d on login day 7  ·  +%d per weekly mission  ·  +%d per rebirth.  Odds: CRATES > ELITE > DROP RATE",
			BONDS.Name, BONDS.LoginDay7 or 0, BONDS.Weekly or 0, BONDS.Rebirth or 0), UDim2.new(1, -24, 0, 16), UDim2.fromOffset(12, 210), 11, COL.Dim, Enum.Font.Gotham)
		free.TextXAlignment = Enum.TextXAlignment.Left
		T = 206
	end
	sc.CanvasSize = UDim2.fromOffset(0, 800 + T)
	-- STARTER BUNDLE: one long bar - the parade scene, what's in it, and the buy button
	local Y = T
	if (PassCfg.StarterBundlePassId or 0) > 0 then
		section(sc, "STARTER BUNDLE  ·  ALL THREE NATIONS  ·  ONE TIME PER ACCOUNT", 26 + T)
		local bar = frame(sc, UDim2.new(1, -24, 0, 186), UDim2.fromOffset(12, 54 + T), Color3.new(0, 0, 0)); corner(bar, 10)
		local ids = {}
		for _, s in PassCfg.Starters or {} do table.insert(ids, s.Tank) end
		paradeViewport(bar, ids)
		-- dark wash on the left so the text reads over the scene
		-- (only as wide as the text, and fading fast, so the cheering crowd behind it still shows)
		local wash = frame(bar, UDim2.fromScale(0.5, 1), nil, Color3.fromRGB(12, 12, 10), 0); corner(wash, 10)
		local wg = Instance.new("UIGradient"); wg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 1) }); wg.Parent = wash
		local gold = Color3.fromRGB(240, 200, 90)
		stroke(bar, gold, 2)
		local ribbon = label(bar, "VICTORY PARADE", UDim2.fromOffset(150, 20), UDim2.fromOffset(16, 12), 11, Color3.fromRGB(40, 28, 8), Enum.Font.GothamBlack)
		ribbon.BackgroundTransparency = 0; ribbon.BackgroundColor3 = gold; corner(ribbon, 4)
		local tt = label(bar, "STARTER BUNDLE", UDim2.fromOffset(330, 34), UDim2.fromOffset(16, 34), 28, COL.Text, Enum.Font.GothamBlack)
		tt.TextXAlignment = Enum.TextXAlignment.Left; tt.TextStrokeTransparency = 0.5
		local sup = label(bar, "+" .. (PassCfg.BundleSupplies or 6500) .. " SUPPLIES", UDim2.fromOffset(260, 26), UDim2.fromOffset(16, 70), 20, gold, Enum.Font.GothamBlack)
		sup.TextXAlignment = Enum.TextXAlignment.Left; sup.TextStrokeTransparency = 0.5
		local extra = (PassCfg.BundleSupplies or 6500) - #ids * (PassCfg.StarterSupplies or 1500)
		if extra > 0 then
			local bonus = label(bar, "+" .. extra .. " more than the three packs", UDim2.fromOffset(260, 16), UDim2.fromOffset(16, 95), 11, Color3.fromRGB(170, 230, 150), Enum.Font.GothamBold)
			bonus.TextXAlignment = Enum.TextXAlignment.Left; bonus.TextStrokeTransparency = 0.6
		end
		-- the three tanks as chips, each in its rarity colour
		for k, s in PassCfg.Starters or {} do
			local t = C.Tanks[s.Tank]
			local rr = C.Rarity(C.RarityIn(s.Front == "Guadalcanal" and "Pacific" or s.Front, s.Tank))
			local chip = label(bar, t and t.Name or s.Tank, -- (listed in the order the column appears in the parade, left to right)
			UDim2.fromOffset(124, 24), UDim2.fromOffset(16 + (#PassCfg.Starters - k) * 130, 120), 11, COL.Text, Enum.Font.GothamBold)
			chip.BackgroundTransparency = 0.15; chip.BackgroundColor3 = Color3.fromRGB(20, 22, 18); corner(chip, 6); stroke(chip, rr and rr.Color or COL.Steel, 1.5)
		end
		local note2 = label(bar, "Free tanks go straight into your platoon.", UDim2.fromOffset(330, 14), UDim2.fromOffset(16, 152), 10, COL.Dim, Enum.Font.Gotham)
		note2.TextXAlignment = Enum.TextXAlignment.Left
		local bb = buyButton(bar, player:GetAttribute("OwnsStarterBundle") == true, PassCfg.BundlePrice or 149, UDim2.fromOffset(150, 40), UDim2.new(1, -162, 0, 12), PassCfg.StarterBundlePassId, "OwnsStarterBundle")
		bb.TextSize = 18
		Y = T + 222
	end
	-- STARTER PACKS: three tall cards
	section(sc, "STARTER PACKS  ·  " .. (PassCfg.StarterSupplies or 1500) .. " SUPPLIES + A FREE TANK  ·  ONE TIME PER ACCOUNT", 26 + Y)
	local cw = 252
	for k, s in PassCfg.Starters or {} do
		local col = STARTER_COL[s.Key] or COL.Accent
		local card = frame(sc, UDim2.fromOffset(cw, 268), UDim2.fromOffset(12 + (k - 1) * (cw + 8), 54 + Y), COL.Panel2); corner(card, 10); stroke(card, col, 2)
		local img = Instance.new("ImageLabel"); img.BackgroundTransparency = 1; img.Size = UDim2.fromOffset(112, 112); img.Position = UDim2.new(0.5, -56, 0, 10)
		img.Image = STARTER_ART[s.Key] or ""; img.ScaleType = Enum.ScaleType.Crop; img.Parent = card; corner(img, 16)
		label(card, s.Name:upper(), UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 128), 15, COL.Text, Enum.Font.GothamBlack)
		local t = C.Tanks[s.Tank]
		-- what's inside: Supplies + the tank (its 3D preview, its name and its rarity colour in that crate)
		local row = frame(card, UDim2.new(1, -20, 0, 70), UDim2.fromOffset(10, 152), Color3.fromRGB(22, 24, 20), 0.2); corner(row, 8)
		local vp = frame(row, UDim2.fromOffset(86, 62), UDim2.fromOffset(4, 4), Color3.new(0, 0, 0), 1); viewport(vp, s.Tank, true)
		local rid = C.RarityIn(s.Front == "Guadalcanal" and "Pacific" or s.Front, s.Tank)
		local rr = C.Rarity(rid)
		local nm = label(row, (t and t.Name or s.Tank), UDim2.new(1, -96, 0, 18), UDim2.fromOffset(92, 8), 13, COL.Text, Enum.Font.GothamBold); nm.TextXAlignment = Enum.TextXAlignment.Left
		local rl = label(row, (rid or "") .. "  ·  " .. s.Front, UDim2.new(1, -96, 0, 16), UDim2.fromOffset(92, 26), 11, rr and rr.Color or COL.Dim, Enum.Font.GothamBold); rl.TextXAlignment = Enum.TextXAlignment.Left
		local sl = label(row, "+" .. (PassCfg.StarterSupplies or 1500) .. " Supplies", UDim2.new(1, -96, 0, 16), UDim2.fromOffset(92, 44), 12, COL.Gold, Enum.Font.GothamBold); sl.TextXAlignment = Enum.TextXAlignment.Left
		buyButton(card, player:GetAttribute(s.Attr) == true, STARTER_PRICE, UDim2.new(1, -20, 0, 34), UDim2.new(0, 10, 1, -42), s.PassId, s.Attr)
	end
	-- PASSES: two wide cards
	section(sc, "PASSES", 334 + Y)
	for k, p in PASSES do
		if (p.Id or 0) > 0 then
			local card = frame(sc, UDim2.fromOffset(380, 210), UDim2.fromOffset(12 + (k - 1) * 392, 362 + Y), COL.Panel2); corner(card, 10); stroke(card, p.Col, 2)
			if p.Back then
				local plate = frame(card, UDim2.fromOffset(120, 120), UDim2.fromOffset(12, 12), Color3.new(1, 1, 1), 0); corner(plate, 16)
				local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new(p.Back[1], p.Back[2]); g.Parent = plate
			end
			local img = Instance.new("ImageLabel"); img.BackgroundTransparency = 1; img.Size = UDim2.fromOffset(120, 120); img.Position = UDim2.fromOffset(12, 12)
			img.Image = p.Icon; img.ScaleType = Enum.ScaleType.Crop; img.Parent = card; corner(img, 16)
			local n = label(card, p.Name, UDim2.new(1, -152, 0, 40), UDim2.fromOffset(144, 14), 17, COL.Text, Enum.Font.GothamBlack); n.TextXAlignment = Enum.TextXAlignment.Left
			local d = label(card, p.Text, UDim2.new(1, -156, 0, 78), UDim2.fromOffset(144, 56), 12, COL.Dim, Enum.Font.Gotham)
			d.TextYAlignment = Enum.TextYAlignment.Top; d.TextXAlignment = Enum.TextXAlignment.Left
			buyButton(card, player:GetAttribute(p.Attr) == true, p.Price, UDim2.new(1, -24, 0, 42), UDim2.new(0, 12, 1, -54), p.Id, p.Attr)
		end
	end
end
-- (the cards flip to OWNED the moment a pass is bought)
for _, a in { "CanAutoSkip", "HasLuckBoost", "OwnsStarter_USSR", "OwnsStarter_Germany", "OwnsStarter_US", "OwnsStarterBundle" } do
	player:GetAttributeChangedSignal(a):Connect(function() if win.Visible and gui:GetAttribute("Tab") == "Store" then showStore() end end)
end
-- ---------------- the MISSIONS tab: the 7-day login streak, 3 daily and 3 weekly missions ----------------
local MD = require(SQ:WaitForChild("MissionDefs"))
local function clock(s)
	s = math.max(0, math.floor(s))
	local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
	if d > 0 then return d .. "d " .. h .. "h" end
	return h .. "h " .. m .. "m"
end
local showMissions
local function claimFx(btn, text)
	local f = label(btn.Parent, text, UDim2.fromOffset(220, 22), UDim2.new(0, btn.Position.X.Offset - 40, 0, btn.Position.Y.Offset - 6), 15, COL.Gold, Enum.Font.GothamBlack)
	f.TextStrokeTransparency = 0.4; f.ZIndex = 20
	TweenService:Create(f, TweenInfo.new(1.2), { Position = f.Position - UDim2.fromOffset(0, 30), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.3, function() f:Destroy() end)
end
showMissions = function()
	body:ClearAllChildren()
	local ok, st = pcall(function() return Garage:InvokeServer("Missions") end)
	if not (win.Visible and tab == "Missions") then return end
	body:ClearAllChildren()
	if not ok or not st or st.Error then label(body, (st and st.Error) or "Couldn't load missions", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 20), 14, COL.Dim) return end
	-- (it all scrolls: with the Veteran missions there's more than fits)
	local sv = Instance.new("ScrollingFrame"); sv.Name = "MissionsList"; sv.Size = UDim2.fromScale(1, 1); sv.BackgroundTransparency = 1
	sv.BorderSizePixel = 0; sv.ScrollBarThickness = 6; sv.ScrollBarImageColor3 = Color3.fromRGB(150, 140, 110)
	sv.CanvasSize = UDim2.fromOffset(0, 138 + 318 + 8); sv.Parent = body
	-- ---- daily login: 7 tiles ----
	local L = st.Login
	local strip = frame(sv, UDim2.new(1, -10, 0, 128), UDim2.fromOffset(0, 0), COL.Panel2); corner(strip, 8)
	local cal = Instance.new("ImageLabel"); cal.BackgroundTransparency = 1; cal.Size = UDim2.fromOffset(20, 20); cal.Position = UDim2.fromOffset(12, 8)
	cal.Image = DOCK_ICONS; cal.ImageRectSize = Vector2.new(256, 256); cal.ImageRectOffset = Vector2.new(256, 512); cal.ImageColor3 = COL.Gold; cal.Parent = strip
	local lh = label(strip, "DAILY REWARD  ·  " .. (L.Streak > 0 and (L.Streak .. "-day streak") or "log in every day to build a streak"), UDim2.fromOffset(500, 20), UDim2.fromOffset(38, 8), 13, COL.Gold, Enum.Font.GothamBlack)
	lh.TextXAlignment = Enum.TextXAlignment.Left
	for k, r in MD.LOGIN do
		local claimed = (L.CanClaim and k < L.Day) or (not L.CanClaim and k <= L.Day)
		local today = L.CanClaim and k == L.Day
		local tile = frame(strip, UDim2.fromOffset(78, 84), UDim2.fromOffset(12 + (k - 1) * 84, 34), today and Color3.fromRGB(86, 74, 34) or COL.Panel); corner(tile, 6)
		if today then stroke(tile, COL.Gold, 2) end
		label(tile, "DAY " .. k, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 5), 11, today and COL.Gold or COL.Dim, Enum.Font.GothamBlack)
		local rt = r.Crates and ("+" .. r.Supplies .. "\n+1 CRATE") or ("+" .. r.Supplies)
		label(tile, rt, UDim2.new(1, -4, 0, 34), UDim2.fromOffset(2, 24), r.Crates and 12 or 15, r.Crates and Color3.fromRGB(150, 220, 255) or COL.Text, Enum.Font.GothamBlack)
		label(tile, claimed and "✓ CLAIMED" or (today and "TODAY" or ""), UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 1, -18), 10, claimed and Color3.fromRGB(140, 220, 120) or COL.Gold, Enum.Font.GothamBold)
		if claimed then tile.BackgroundTransparency = 0.4 end
	end
	local lc = button(strip, L.CanClaim and "CLAIM" or ("NEXT IN " .. clock(st.DayEnds)), UDim2.fromOffset(170, 48), UDim2.new(1, -184, 0, 52), L.CanClaim and Color3.fromRGB(40, 130, 70) or Color3.fromRGB(60, 64, 56))
	lc.Name = "ClaimLogin"; lc.TextSize = L.CanClaim and 18 or 12; lc.Font = Enum.Font.GothamBlack; lc.AutoButtonColor = L.CanClaim
	lc.Activated:Connect(function()
		if not L.CanClaim then return end
		local okC, res = pcall(function() return Garage:InvokeServer("ClaimLogin") end)
		if okC and res and res.Ok then claimFx(lc, MD.RewardText(res.Reward)); task.wait(0.4); if win.Visible and tab == "Missions" then showMissions() end end
	end)
	if (st.FreeCrates or 0) > 0 then
		local fc = label(strip, "FREE CRATES: " .. st.FreeCrates .. "  (used on your next crate)", UDim2.fromOffset(170, 26), UDim2.new(1, -184, 0, 102), 10, Color3.fromRGB(150, 220, 255), Enum.Font.GothamBold)
	end
	-- ---- two columns of missions ----
	local function column(x, title, list, kind, ends, y, full)
		local col = frame(sv, full and UDim2.new(1, -10, 0, 318) or UDim2.new(0.5, -11, 0, 318), UDim2.new(x, x > 0 and 1 or 0, 0, y or 138), COL.Panel2); corner(col, 8)
		local h = label(col, title, UDim2.new(1, -150, 0, 22), UDim2.fromOffset(12, 8), 14, COL.Text, Enum.Font.GothamBlack); h.TextXAlignment = Enum.TextXAlignment.Left
		local rs = label(col, "new in " .. clock(ends), UDim2.fromOffset(130, 22), UDim2.new(1, -142, 0, 8), 11, COL.Dim, Enum.Font.GothamBold); rs.TextXAlignment = Enum.TextXAlignment.Right
		for k, m in list do
			local done = m.P >= m.Goal
			local row = frame(col, UDim2.new(1, -20, 0, 84), UDim2.fromOffset(10, 36 + (k - 1) * 92), COL.Panel); corner(row, 6)
			if done and not m.C then stroke(row, COL.Gold, 1.5) end
			local tx = label(row, m.Text, UDim2.new(1, -120, 0, 20), UDim2.fromOffset(10, 8), 13, m.C and COL.Dim or COL.Text, Enum.Font.GothamBold); tx.TextXAlignment = Enum.TextXAlignment.Left
			local rw = label(row, MD.RewardText(m.Reward), UDim2.new(1, -120, 0, 16), UDim2.fromOffset(10, 30), 11, m.Reward.Crates and Color3.fromRGB(150, 220, 255) or COL.Gold, Enum.Font.GothamBold); rw.TextXAlignment = Enum.TextXAlignment.Left
			local bar = frame(row, UDim2.new(1, -120, 0, 10), UDim2.fromOffset(10, 56), Color3.fromRGB(20, 22, 18)); corner(bar, 4)
			local fill = frame(bar, UDim2.fromScale(math.clamp(m.P / m.Goal, 0, 1), 1), nil, done and Color3.fromRGB(110, 210, 90) or COL.Gold); corner(fill, 4)
			label(row, (m.Goal >= 1000 and (string.format("%.1fk", m.P / 1000) .. " / " .. string.format("%gk", m.Goal / 1000)) or (m.P .. " / " .. m.Goal)), UDim2.fromOffset(100, 14), UDim2.new(1, -220, 0, 68), 10, COL.Dim, Enum.Font.Gotham)
			local b = button(row, m.C and "✓ DONE" or (done and "CLAIM" or "IN PROGRESS"), UDim2.fromOffset(96, 34), UDim2.new(1, -104, 0.5, -17),
				(done and not m.C) and Color3.fromRGB(40, 130, 70) or Color3.fromRGB(60, 64, 56))
			b.TextSize = (done and not m.C) and 15 or 10; b.Font = Enum.Font.GothamBlack; b.AutoButtonColor = done and not m.C
			b.Activated:Connect(function()
				if m.C or not done then return end
				local okC, res = pcall(function() return Garage:InvokeServer("ClaimMission", kind, k) end)
				if okC and res and res.Ok then claimFx(b, MD.RewardText(res.Reward)); task.wait(0.4); if win.Visible and tab == "Missions" then showMissions() end end
			end)
		end
	end
	column(0, "DAILY MISSIONS", st.Daily, "Daily", st.DayEnds)
	column(0.5, "WEEKLY MISSIONS", st.Weekly, "Weekly", st.WeekEnds)
	-- ---- the Veteran missions (from Staff Sergeant): War Bonds ----
	if st.Veteran then
		column(0, "VETERAN MISSIONS  ·  WAR BONDS", st.Veteran, "Veteran", st.WeekEnds, 138 + 318 + 10, true)
		sv.CanvasSize = UDim2.fromOffset(0, 138 + 318 + 10 + 318 + 8)
	else
		local lock = frame(sv, UDim2.new(1, -10, 0, 44), UDim2.fromOffset(0, 138 + 318 + 10), Color3.fromRGB(36, 37, 33)); corner(lock, 8)
		stroke(lock, Color3.fromRGB(70, 70, 64), 1)
		local lt = label(lock, "VETERAN MISSIONS  ·  War Bond missions open at rebirth " .. (st.VeteranAt or 4) .. " (Staff Sergeant)", UDim2.new(1, -24, 1, 0), UDim2.fromOffset(12, 0), 12, COL.Dim, Enum.Font.GothamBold)
		lt.TextXAlignment = Enum.TextXAlignment.Left
		sv.CanvasSize = UDim2.fromOffset(0, 138 + 318 + 10 + 44 + 8)
	end
end

-- ---------- CAMPAIGNS: the war, and the sub-campaigns (THE RISING SUN, THE BRITISH ARMY) ----------
local campaignsRF = SQ:WaitForChild("Campaigns", 10)
function showCampaigns()
	body:ClearAllChildren()
	local ok, info = pcall(function() return campaignsRF and campaignsRF:InvokeServer("Info") end)
	if not (ok and info) then label(body, "Couldn't load the campaigns - try again in a moment.", UDim2.new(1, 0, 0, 30), nil, 14, COL.Dim) return end
	local sv = Instance.new("ScrollingFrame"); sv.BackgroundTransparency = 1; sv.BorderSizePixel = 0; sv.Size = UDim2.fromScale(1, 1)
	sv.ScrollBarThickness = 6; sv.Parent = body
	local list = { { "Main", Color3.fromRGB(120, 100, 50) }, { "Japan", Color3.fromRGB(170, 50, 46) }, { "UK", Color3.fromRGB(46, 70, 130) } }
	local y = 0
	for _, e in list do
		local key, col = e[1], e[2]
		local c = info[key]
		if c then
			local h = key == "Main" and 86 or 132
			local card = frame(sv, UDim2.new(1, -12, 0, h), UDim2.fromOffset(0, y), COL.Panel2); corner(card, 8)
			stroke(card, c.Open and col or Color3.fromRGB(70, 70, 64), 1.5)
			local band = frame(card, UDim2.new(0, 6, 1, -12), UDim2.fromOffset(6, 6), col); corner(band, 3)
			local t = label(card, c.Name or key, UDim2.new(1, -220, 0, 24), UDim2.fromOffset(20, 8), 18, c.Open and COL.Text or COL.Dim, Enum.Font.GothamBlack)
			t.TextXAlignment = Enum.TextXAlignment.Left
			local prog
			if key == "Main" then
				prog = "Your war: front " .. math.max(c.Furthest or 1, 1) .. " of " .. (c.Total or "?")
			else
				prog = (c.Done and "WON  ·  " or "") .. "Furthest front: " .. (c.Furthest or 0) .. " of " .. (c.Total or "?") .. ((c.Built or 0) < (c.Total or 0) and ("  (" .. c.Built .. " built so far)") or "")
			end
			local pl = label(card, prog, UDim2.new(1, -220, 0, 16), UDim2.fromOffset(20, 34), 12, c.Done and Color3.fromRGB(150, 230, 130) or COL.Gold, Enum.Font.GothamBold)
			pl.TextXAlignment = Enum.TextXAlignment.Left
			if c.Blurb then
				local bl = label(card, c.Blurb, UDim2.new(1, -220, 0, 46), UDim2.fromOffset(20, 52), 11, COL.Dim, Enum.Font.Gotham)
				bl.TextXAlignment = Enum.TextXAlignment.Left; bl.TextYAlignment = Enum.TextYAlignment.Top; bl.TextWrapped = true
			end
			if c.RewardText then
				local rw = label(card, "REWARD: " .. c.RewardText, UDim2.new(1, -220, 0, 26), UDim2.fromOffset(20, 100), 11, Color3.fromRGB(150, 220, 255), Enum.Font.GothamBold)
				rw.TextXAlignment = Enum.TextXAlignment.Left; rw.TextWrapped = true
			end
			local A = require(SQ:WaitForChild("AreaDefs"))
			-- (the Area attribute is the map; the front itself is ZoneMap.Def.Id - a sub-campaign front shares its map)
			local here = (ZoneMap.Def and ZoneMap.Def.Id) or player:GetAttribute("Area")
			local inIt = (key == "Main" and not (A.Areas[here or ""] and A.Areas[here].SubCampaign)) or (A.Areas[here or ""] and A.Areas[here].SubCampaign == key)
			local txt = not c.Open and ("OPENS AT REBIRTH " .. (c.Rebirths or 1)) or (inIt and "YOU ARE HERE" or (key == "Main" and "BACK TO THE WAR" or ((c.Furthest or 0) > 0 and "CONTINUE" or "DEPLOY")))
			local go = button(card, txt, UDim2.fromOffset(180, 40), UDim2.new(1, -194, 0.5, -20), (c.Open and not inIt) and col or Color3.fromRGB(60, 60, 56))
			if c.Open and not inIt then
				go.Activated:Connect(function()
					local ok2, res, msg = pcall(function() return campaignsRF:InvokeServer("Go", key) end)
					if ok2 and res then go.Text = "ON THE WAY..."; task.wait(0.6); closeWin()
					else go.Text = (ok2 and msg) or "Couldn't go"; task.wait(2); if go.Parent then go.Text = txt end end
				end)
			end
			y += h + 10
		end
	end
	sv.CanvasSize = UDim2.fromOffset(0, y)
end
local NAMES = { Campaigns = "CAMPAIGNS", Missions = "MISSIONS", Store = "STORE", Crates = "CRATES", Platoon = "INVENTORY", Mastery = "MASTERY", Index = "INDEX", Rebirth = "REBIRTH", Settings = "SETTINGS", Defensive = "DEFENSIVE", Offensive = "OFFENSIVE" }
local function paintTabs()
	for id, b in tabBtns do
		local on = id == tab
		local c = TABCOL[id] or COL.Panel2
		-- (the open tab in its full colour; the rest dimmed toward the panel, like the dock does at rest)
		b.BackgroundColor3 = on and c or c:Lerp(COL.Panel2, 0.5)
		tabLines[id].Visible = on
	end
end
local function render()
	-- Settings stands alone: the tab bar goes and its list takes the room
	local solo = tab == "Settings"
	tabBar.Visible = not solo
	body.Position = solo and UDim2.fromOffset(12, 50) or UDim2.fromOffset(12, 92)
	body.Size = solo and UDim2.new(1, -24, 1, -58) or UDim2.new(1, -24, 1, -100)
	WinFit.Body(win, body, solo)
	title.Text = NAMES[tab] or tab
	headMP = tab == "Defensive" or tab == "Offensive"; setBondText()
	local cell = DOCK_CELL[tab]
	titleIcon.Visible = cell ~= nil
	if cell then titleIcon.ImageRectOffset = Vector2.new((cell % 4) * 256, math.floor(cell / 4) * 256) end
	title.Position = UDim2.fromOffset(cell and 54 or 18, 6)
	paintTabs()
	supportToken += 1
	if tab == "Crates" then showCrates() elseif tab == "Platoon" then showPlatoon() elseif tab == "Index" then showIndex()
	elseif tab == "Mastery" then showMasteryTab() elseif tab == "Rebirth" then showRebirthTab()
	elseif tab == "Defensive" or tab == "Offensive" then showSupport(tab) elseif tab == "Store" then showStore()
	elseif tab == "Missions" then showMissions() elseif tab == "Campaigns" then showCampaigns() else showSettings() end
end
local function open(which)
	if win.Visible and tab == "Settings" and which and which ~= "Settings" then return end
	HQ:Open(false)
	if which == "Upgrades" then
		win.Visible = false; gui:SetAttribute("Open", false)
		openUpgrades:Fire()
		return
	end
	-- (from inside Settings nothing else opens - not a tab, a hotkey, a dock button or the shoulder buttons:
	-- close it first)
	if win.Visible and tab == "Settings" and which and which ~= "Settings" then return end
	tab = which or tab
	win.Visible = true; setSupText(); gui:SetAttribute("Open", true); gui:SetAttribute("Tab", tab)
	render()
	task.spawn(function() pull(); if win.Visible and not opening and tab ~= "Settings" then render() end end)
end
local function close() if not opening then win.Visible = false; body:ClearAllChildren(); gui:SetAttribute("Open", false) end end
closeWin = close
jumpTo = function(which) if not opening then open(which) end end
for id, b in tabBtns do b.Activated:Connect(function() if not opening then open(id) end end) end
-- an option picked in the HQ panel (click, tap, A on the focused row, Enter): the panel shuts while the window opens
-- (one pick per press: a pad's A can arrive both as Roblox's own button press and as our input)
local lastPick = 0
local function pick(id)
	if os.clock() - lastPick < 0.3 then return end
	lastPick = os.clock()
	HQ:Open(false)
	-- (driving: no menus - the button is hidden then anyway; this closes the old click-while-driving gap)
	if player:GetAttribute("Driving") then return end
	if id == "Party" then if win.Visible and tab == "Settings" then return end; if win.Visible then close() end; toggleParty() return end
	if win.Visible and tab == id then close() else open(id) end
end
for id, b in dockBtns do b.Activated:Connect(function() pick(id) end) end
-- the HQ button: with a window open (Settings too) it shuts the window and brings the panel out
local function toggleHQ()
	if player:GetAttribute("Driving") then return end
	if not HQ:IsOpen() and win.Visible then
		if opening then return end
		win.Visible = false; body:ClearAllChildren(); gui:SetAttribute("Open", false)
	end
	HQ:Toggle()
end
hqOnButton = toggleHQ
closeBtn.Activated:Connect(close)
for _, b in { defBtn, offBtn } do
	b.Activated:Connect(function() if win.Visible and tab == b.Name then close() else open(b.Name) end end)
end
local KEYS = { [Enum.KeyCode.O] = "Campaigns", [Enum.KeyCode.L] = "Missions", [Enum.KeyCode.G] = "Crates", [Enum.KeyCode.T] = "Platoon", [Enum.KeyCode.J] = "Mastery", [Enum.KeyCode.N] = "Index", [Enum.KeyCode.U] = "Upgrades", [Enum.KeyCode.P] = "Settings",
	[Enum.KeyCode.B] = "Defensive", [Enum.KeyCode.V] = "Offensive" }
-- controller: RB opens the menu and steps forward through its tabs, LB steps back (with the menu shut, LB
-- opens support: Offensive ↔ Defensive), B closes
-- (the window's LB / RB order follows the HQ panel; Upgrades is the factory, not a tab)
local PAD_TABS = { "Crates", "Missions", "Platoon", "Mastery", "Campaigns", "Index", "Rebirth", "Store" }
UIS.InputBegan:Connect(function(input, gp)
	local kc = input.KeyCode
	-- the HQ panel: while it's out it owns the controller and the arrow keys (one button, one action, 5 Dec 2026);
	-- its ContextActionService bind sinks them, so these arrive game-processed - read before the gp test
	if HQ:IsOpen() then
		if kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.ButtonR1 or kc == Enum.KeyCode.Escape or (kc == Enum.KeyCode.C and not gp) then HQ:Open(false) return end
		if kc == Enum.KeyCode.DPadUp or kc == Enum.KeyCode.Up then HQ:Move(0, -1) return end
		if kc == Enum.KeyCode.DPadDown or kc == Enum.KeyCode.Down then HQ:Move(0, 1) return end
		if kc == Enum.KeyCode.DPadLeft then HQ:Move(-1, 0) return end
		if kc == Enum.KeyCode.DPadRight then HQ:Move(1, 0) return end
		if kc == Enum.KeyCode.ButtonA or kc == Enum.KeyCode.Return or kc == Enum.KeyCode.KeypadEnter then
			local id = HQ:Focused()
			if id then task.defer(pick, id) end
			return
		end
		if Input.IsPad(input) then return end
	end
	if kc == Enum.KeyCode.ButtonB and win.Visible then close() return end
	-- (driving a tank yourself: these keys and buttons are the tank's - no menus pop up mid-fight)
	if player:GetAttribute("Driving") then
		if kc == Enum.KeyCode.Escape and win.Visible then close() end
		return
	end
	-- (while placing an emplacement the shoulder buttons turn it instead)
	if player:GetAttribute("Targeting") and (kc == Enum.KeyCode.ButtonR1 or kc == Enum.KeyCode.ButtonL1) then return end
	if (kc == Enum.KeyCode.ButtonR1 or kc == Enum.KeyCode.ButtonL1) and win.Visible and tab == "Settings" then return end
	if kc == Enum.KeyCode.ButtonR1 then
		-- (RB: the HQ panel with no window open; inside the window, the next tab as before)
		if not win.Visible then toggleHQ()
		elseif not opening then
			local k = table.find(PAD_TABS, tab)
			if k then open(PAD_TABS[k % #PAD_TABS + 1]) else open("Crates") end
		end
		return
	elseif kc == Enum.KeyCode.ButtonL1 then
		local k = win.Visible and table.find(PAD_TABS, tab)
		if k then if not opening then open(PAD_TABS[(k - 2) % #PAD_TABS + 1]) end return end
		if not win.Visible or (tab ~= "Offensive" and tab ~= "Defensive") then open("Offensive")
		elseif tab == "Offensive" then open("Defensive") else close() end
		return
	end
	-- (Escape arrives game-processed - Roblox's own menu listens for it too - so it's checked before that test)
	if input.KeyCode == Enum.KeyCode.Escape and win.Visible then close() return end
	if gp then return end
	-- C: the HQ panel (not while placing an emplacement)
	if kc == Enum.KeyCode.C then if not player:GetAttribute("Targeting") then toggleHQ() end return end
	if input.KeyCode == Enum.KeyCode.Y then if win.Visible and tab == "Settings" then return end; if win.Visible then close() end; toggleParty() return end
	local which = KEYS[input.KeyCode]
	if which then if win.Visible and tab == which then close() else open(which) end end
	if input.KeyCode == Enum.KeyCode.Escape and win.Visible then close() end
end)
PPS.PromptTriggered:Connect(function(prompt) if prompt.Name == "SupplyDepot" then open("Crates") end end)
ZoneMap.Changed:Connect(function() invFaction = nil; storeFaction = nil; if win.Visible and tab ~= "Settings" then render() end end)
player:GetAttributeChangedSignal("Unlocked"):Connect(function() if win.Visible and tab == "Platoon" then pull(); showPlatoon() end end)
local openEv = Instance.new("BindableEvent"); openEv.Name = "Open"; openEv.Parent = gui
openEv.Event:Connect(function(which, spin)
	open(which)
	if spin and which == "Crates" and doOpen then task.spawn(doOpen) end
end)

-- ---------------- STORE button under the Supplies counter, so the packs are easy to find ----------------
do
	local sb = button(gui, "STORE", UDim2.fromOffset(112, 30), UDim2.new(1, -262, 0, 104), Color3.fromRGB(40, 110, 64))
	sb.Name = "HudStore"; sb.TextSize = 13; sb.Font = Enum.Font.GothamBlack; sb.TextXAlignment = Enum.TextXAlignment.Left
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 34); pad.Parent = sb
	local ic = Instance.new("ImageLabel"); ic.BackgroundTransparency = 1; ic.Size = UDim2.fromOffset(20, 20); ic.Position = UDim2.new(0, -26, 0.5, -10)
	ic.Image = DOCK_ICONS; ic.ImageRectSize = Vector2.new(256, 256); ic.ImageRectOffset = Vector2.new(2 * 256, 256); ic.Parent = sb
	local glow = stroke(sb, COL.Gold, 1.5)
	sb.Activated:Connect(function() if jumpTo then jumpTo("Store") end end)
	-- a slow gold pulse until the player has looked at the store once this session
	local seen = false
	gui:GetAttributeChangedSignal("Tab"):Connect(function() if gui:GetAttribute("Tab") == "Store" and gui:GetAttribute("Open") then seen = true end end)
	task.spawn(function()
		while sb.Parent do
			glow.Transparency = seen and 0.7 or (0.2 + 0.6 * (0.5 + 0.5 * math.sin(os.clock() * 3)))
			task.wait(0.05)
		end
	end)
	-- (hidden while the HQ window or the factory is open - it would sit over the window's close button)
	local function mapUp() local sm = player.PlayerGui:FindFirstChild("SquadMap"); local p = sm and sm:FindFirstChild("MapPanel", true); return p ~= nil and p.Visible end
	local function vis() sb.Visible = not gui:GetAttribute("InFactory") and not gui:GetAttribute("Open") and not mapUp() end   -- (and while the theatre map is up: it overlapped the map's corner)
	task.spawn(function() while sb.Parent do vis(); task.wait(0.2) end end)
	gui:GetAttributeChangedSignal("InFactory"):Connect(vis); gui:GetAttributeChangedSignal("Open"):Connect(vis); vis()
end

-- ---------------- missions: a red badge on the dock / tab with rewards waiting, live refresh, and the daily-reward pop-up ----------------
do
	-- (the badges sit on top of everything, over the button's top-right corner: inside the button they were
	--  clipped by it and looked stuck inside it)
	local badges = {}
	-- (a full-screen layer to hold them: positions are worked out against its own corner, whatever the inset)
	local layer = Instance.new("Frame"); layer.Name = "BadgeLayer"; layer.Size = UDim2.fromScale(1, 1); layer.BackgroundTransparency = 1
	layer.ZIndex = 60; layer.Parent = gui
	local function badge(btn, sz)
		sz = sz or 18
		local b = label(layer, "", UDim2.fromOffset(sz, sz), nil, sz <= 14 and 9 or 11, Color3.new(1, 1, 1), Enum.Font.GothamBlack)
		b.BackgroundTransparency = 0; b.BackgroundColor3 = Color3.fromRGB(210, 50, 40); b.ZIndex = 60; corner(b, sz / 2); b.Visible = false
		local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(30, 20, 18); st.Thickness = 1.5; st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = b
		table.insert(badges, { B = b, Btn = btn, Sz = sz })
		return b
	end
	-- (one badge on the HQ button: the row inside the panel shows its own count)
	local b1 = badge(HQ.Button, 20)
	local b2 = tabBtns.Missions and badge(tabBtns.Missions, 18)
	local function shown(o)
		while o and o ~= gui do
			if o:IsA("GuiObject") and not o.Visible then return false end
			o = o.Parent
		end
		return o == gui
	end
	local count = 0
	RunService.RenderStepped:Connect(function()
		for _, e in badges do
			local on = count > 0 and shown(e.Btn)
			e.B.Visible = on
			if on then
				local p, s = e.Btn.AbsolutePosition - layer.AbsolutePosition, e.Btn.AbsoluteSize
				e.B.Position = UDim2.fromOffset(p.X + s.X - e.Sz * 0.65, p.Y - e.Sz * 0.4)
			end
		end
	end)
	local function refreshBadge()
		count = player:GetAttribute("MissionsReady") or 0
		for _, e in badges do e.B.Text = tostring(count) end
	end
	player:GetAttributeChangedSignal("MissionsReady"):Connect(refreshBadge); refreshBadge()
	local ev = SQ:WaitForChild("MissionsChanged", 30)
	if ev then ev.OnClientEvent:Connect(function() if win.Visible and tab == "Missions" and not opening then showMissions() end end) end
	-- the daily reward pop-up: once per session, when there's a reward to claim and you're not mid-tutorial
	task.spawn(function()
		while not player:GetAttribute("ProfileLoaded") do task.wait(1) end
		task.wait(4)
		local function busy()
			local def = ZoneMap.Def
			-- (not anywhere on the tutorial front: it came up over the shop steps and the map in the playtests)
			return (def and def.Tutorial and not player:GetAttribute("Tut_Done")) or win.Visible or player.PlayerGui:FindFirstChild("CrateCinematic") ~= nil
		end
		local t0 = os.clock()
		while busy() and os.clock() - t0 < 2400 do task.wait(2) end
		if busy() then return end
		local ok, st = pcall(function() return Garage:InvokeServer("Missions") end)
		if not ok or not st or not st.Login or not st.Login.CanClaim then return end
		local k = st.Login.Day
		local r = MD.LOGIN[k]
		local pg = player.PlayerGui
		local rg = Instance.new("ScreenGui"); rg.Name = "DailyReward"; rg.ResetOnSpawn = false; rg.IgnoreGuiInset = true; rg.DisplayOrder = 19
		rg:SetAttribute("PadCursor", true)     -- (GamepadControls: the controller's cursor is on while this is up)
		rg.Parent = pg
		local shade = frame(rg, UDim2.fromScale(1, 1), nil, Color3.new(0, 0, 0), 0.5)
		local card = frame(rg, UDim2.fromOffset(640, 270), UDim2.fromScale(0.5, 0.5), COL.Panel, 0.02); card.AnchorPoint = Vector2.new(0.5, 0.5); corner(card, 12); stroke(card, COL.Gold, 2)
		local sc = Instance.new("UIScale"); sc.Scale = 0.6; sc.Parent = card
		local vp = workspace.CurrentCamera.ViewportSize
		local fitS = math.min(1, (vp.X - 24) / 640, (vp.Y - 24) / 270)
		label(card, "DAILY REWARD", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 14), 24, COL.Gold, Enum.Font.GothamBlack)
		label(card, k > 1 and ("Day " .. k .. " of your streak - keep it going!") or "Log in every day: the rewards grow, and day 7 includes a free crate.", UDim2.new(1, -40, 0, 18), UDim2.fromOffset(20, 46), 13, COL.Dim, Enum.Font.Gotham)
		for d = 1, #MD.LOGIN do
			local rr = MD.LOGIN[d]
			local tile = frame(card, UDim2.fromOffset(80, 92), UDim2.fromOffset(20 + (d - 1) * 86, 76), d == k and Color3.fromRGB(86, 74, 34) or COL.Panel2); corner(tile, 6)
			if d == k then stroke(tile, COL.Gold, 2) end
			if d < k then tile.BackgroundTransparency = 0.45 end
			label(tile, "DAY " .. d, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 6), 11, d == k and COL.Gold or COL.Dim, Enum.Font.GothamBlack)
			label(tile, rr.Crates and ("+" .. rr.Supplies .. "\n+1 CRATE") or ("+" .. rr.Supplies), UDim2.new(1, -4, 0, 36), UDim2.fromOffset(2, 28), rr.Crates and 12 or 16, rr.Crates and Color3.fromRGB(150, 220, 255) or COL.Text, Enum.Font.GothamBlack)
			label(tile, d < k and "✓" or (d == k and "TODAY" or ""), UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 1, -18), 11, d < k and Color3.fromRGB(140, 220, 120) or COL.Gold, Enum.Font.GothamBold)
		end
		local claim = button(card, "CLAIM  " .. MD.RewardText(r), UDim2.fromOffset(300, 46), UDim2.new(0.5, -150, 1, -62), Color3.fromRGB(40, 130, 70))
		claim.TextSize = 15; claim.Font = Enum.Font.GothamBlack
		-- (owner, 6 Dec 2026: it has an exit. LATER / X / Esc / a tap on the shade close it WITHOUT claiming - the
		--  reward waits in HQ > Missions and the red HQ badge (MissionsReady) counts it. It used to claim on any
		--  Esc / Return / Space / pad A or B and sink A/B/X/Y, so it popped up mid-battle and ate the squad keys.
		--  A controller works it with the GamepadControls cursor (PadCursor).)
		local later = button(card, "LATER", UDim2.fromOffset(110, 46), UDim2.new(1, -130, 1, -62), COL.Panel2)
		later.TextSize = 14; later.Font = Enum.Font.GothamBlack; later.TextColor3 = COL.Dim
		local xs = math.max(44, math.ceil(44 / math.max(fitS, 0.3)))      -- (a 44 px touch target at any scale)
		local x = button(card, "X", UDim2.fromOffset(xs, xs), UDim2.new(1, -xs - 6, 0, 6), COL.Panel2)
		x.Name = "Close"; x.TextSize = 18; x.Font = Enum.Font.GothamBlack; x.TextColor3 = COL.Dim
		label(card, "Not now? Claim it any time from HQ > MISSIONS.", UDim2.new(1, -40, 0, 16), UDim2.fromOffset(20, 178), 12, COL.Dim, Enum.Font.Gotham)
		TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = fitS }):Play()
		local done = false
		local conn
		local function shut(claimIt)
			if done then return end
			done = true; if conn then conn:Disconnect(); conn = nil end
			if claimIt then
				claim.Text = "..."
				pcall(function() Garage:InvokeServer("ClaimLogin") end)
			end
			TweenService:Create(sc, TweenInfo.new(0.25), { Scale = 0.01 }):Play()
			task.wait(0.3); rg:Destroy()
		end
		claim.Activated:Connect(function() shut(true) end)
		later.Activated:Connect(function() shut(false) end)
		x.Activated:Connect(function() shut(false) end)
		-- (Esc closes it while it's up - and only closes; no other key or pad button touches it. Not while a film
		--  has it hidden (HudNotices): Esc there skips the film and closed the unseen card. Bug batch 2)
		conn = UIS.InputBegan:Connect(function(i) if i.KeyCode == Enum.KeyCode.Escape and rg.Parent and rg.Enabled and player:GetAttribute("InCutscene") ~= true then task.spawn(shut, false) end end)
		rg.Destroying:Connect(function() if conn then conn:Disconnect(); conn = nil end end)
		-- (a click or tap on the dark shade outside the card closes it too - without claiming)
		shade.Active = true
		shade.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then task.spawn(shut, false) end end)
	end)
end

-- ---------------- the reward card: what a starter pack / the bundle just handed over ----------------
task.spawn(function()
	local ev = SQ:WaitForChild("PackReward", 60)
	if not ev then return end
	local rg = Instance.new("ScreenGui"); rg.Name = "PackReward"; rg.ResetOnSpawn = false; rg.IgnoreGuiInset = true; rg.DisplayOrder = 20
	rg:SetAttribute("PadCursor", true); rg.Parent = player:WaitForChild("PlayerGui")
	ev.OnClientEvent:Connect(function(info)
		rg:ClearAllChildren()
		local tanks = (type(info) == "table" and info.Tanks) or {}
		local shade = frame(rg, UDim2.fromScale(1, 1), nil, Color3.new(0, 0, 0), 0.45)
		local w = math.max(380, 40 + #tanks * 170)
		local card = frame(rg, UDim2.fromOffset(w, 330), UDim2.fromScale(0.5, 0.5), COL.Panel, 0.02); card.AnchorPoint = Vector2.new(0.5, 0.5); corner(card, 12)
		stroke(card, COL.Gold, 2)
		local sc = Instance.new("UIScale"); sc.Scale = 0.6; sc.Parent = card
		local rib = label(card, "PACK UNLOCKED", UDim2.fromOffset(170, 22), UDim2.new(0.5, -85, 0, 14), 12, Color3.fromRGB(40, 28, 8), Enum.Font.GothamBlack)
		rib.BackgroundTransparency = 0; rib.BackgroundColor3 = COL.Gold; corner(rib, 5)
		label(card, tostring(info.Title or ""):upper(), UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, 42), 22, COL.Text, Enum.Font.GothamBlack)
		label(card, "+" .. tostring(info.Supplies or 0) .. " SUPPLIES", UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, 74), 20, COL.Gold, Enum.Font.GothamBlack)
		for k, id in tanks do
			local t = C.Tanks[id]
			-- (its rarity in the crate of the front it comes from, as the store shows it)
			local rid = t and t.Rarity
			for _, s in PassCfg.Starters or {} do if s.Tank == id then rid = C.RarityIn(s.Front == "Guadalcanal" and "Pacific" or s.Front, id) end end
			local rr = rid and C.Rarity(rid)
			local slot = frame(card, UDim2.fromOffset(160, 150), UDim2.new(0.5, (k - (#tanks + 1) / 2) * 170 - 80, 0, 110), COL.Panel2); corner(slot, 8)
			local rc = rr and rr.Color or STD; stroke(slot, rc, 2)
			local vpf = frame(slot, UDim2.new(1, -8, 0, 104), UDim2.fromOffset(4, 4), Color3.new(0, 0, 0), 1); viewport(vpf, id, true)
			label(slot, t and t.Name or id, UDim2.new(1, -8, 0, 18), UDim2.fromOffset(4, 108), 13, COL.Text, Enum.Font.GothamBold)
			label(slot, rid or "", UDim2.new(1, -8, 0, 14), UDim2.fromOffset(4, 128), 11, rc, Enum.Font.GothamBold)
		end
		label(card, #tanks > 0 and "Free tanks go straight into your platoon or inventory." or "", UDim2.new(1, -24, 0, 16), UDim2.new(0, 12, 1, -72), 11, COL.Dim, Enum.Font.Gotham)
		local ok = button(card, "AWESOME", UDim2.fromOffset(170, 40), UDim2.new(0.5, -85, 1, -52), Color3.fromRGB(40, 130, 70)); ok.TextSize = 16; ok.Font = Enum.Font.GothamBlack
		TweenService:Create(sc, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local closed = false
		local conn
		local function close()
			if closed then return end
			closed = true; if conn then conn:Disconnect() end
			if card.Parent then card:Destroy() end; if shade.Parent then shade:Destroy() end
		end
		ok.Activated:Connect(close)
		-- (a controller dismisses it with A or B; nothing here keeps the UI selection)
		conn = UIS.InputBegan:Connect(function(i) if i.KeyCode == Enum.KeyCode.ButtonA or i.KeyCode == Enum.KeyCode.ButtonB or i.KeyCode == Enum.KeyCode.Return then close() end end)
		task.delay(12, close)
	end)
end)

-- ---------------- REBIRTH dock button: always there (the REBIRTH tab shows the progress); it glows once the war is won ----------------
do
	-- (the REBIRTH row's purple glow and READY pill are the HQ panel's own)
	player:GetAttributeChangedSignal("Rebirths"):Connect(function() if win.Visible and tab == "Rebirth" then render() end end)
end

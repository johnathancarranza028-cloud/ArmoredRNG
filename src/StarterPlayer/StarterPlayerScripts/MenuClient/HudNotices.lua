--[=[
	HudNotices - the HUD's notices (mobile check of v1609, 5 Dec 2026). MenuClient is at Roblox's size limit, so this lives here.
	  HudNotices.Init(gui, hud, COL)  gui = the Garage ScreenGui, hud = the Supplies panel (named SuppliesHUD here)
	  HudNotices.Banner(text)         a big gold notice (SupplyFeed with amount 0)
	* Banners stack: the newest takes the top slot and the older ones slide down a slot. At most 3 at once (2 on a
	  phone); any more wait their turn, so a notice like "Progress not saved" is never hidden under the next one.
	  (They all used to go to the same spot, newest on top.) On a phone they are at most W - 160 wide, clear of the
	  HQ button and the support buttons (560 px covered both on an iPhone 7).
	* The "progress not saving" warning has its own red line under the Supplies column, 13 px (12 on a phone),
	  on every device. It was an 11 px line hung off the Supplies panel's left side: on PC it sat inside the
	  Manpower box, and on a phone the panel's scale made it 6 px, half in the top bar.
	  Sets the Garage attribute FeedY: where the "+Supplies" lines start, below the warning while it shows.
	* Films (bug batch 1, 10 Dec 2026): "ENEMY COUNTERATTACK" and the other banners, and the Daily Reward pop-up,
	  used to come up on top of Legendary films. While the player attribute InCutscene is set (CrateCinematic,
	  LegendaryCutscenes) new banners wait in the queue, banners already up go back to the front of it, and the
	  DailyReward ScreenGui is switched off; all of it comes back when the film ends. (MenuClient is at the size
	  limit, so the pop-up is held from here.)
	* Battle (11 Dec 2026): the Daily Reward card also came up over the battle view and stayed up while driving.
	  It now shows only in the safe base camp - the same rule as the SAFE ZONE badge (SafeBadge: the driven tank's
	  Safe attribute, or on foot in camp with the whole platoon in camp) - and is switched off out in the field,
	  coming back as soon as the player is in camp again. Switched off, it takes no clicks, keys or the pad cursor.
* Misclick (13 Dec 2026): the card (DisplayOrder 19) sat on top of any HQ window opened after it (the Garage gui,
  DisplayOrder 5), so a click aimed at a Settings button under its big CLAIM button claimed the reward, and its shade
  took the Settings list's scrolling. It is now also switched off while an HQ window or the HQ menu is open
  (Garage attributes Open / MenuOpen) and comes back when they close; and each time it comes up, CLAIM takes no
  clicks for its first 0.6 s, so a click meant for whatever was under the cursor can't land on it. While it is up it
  still takes every click (a click on the dark shade closes it without claiming, as LATER, X and Esc do).
]=]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer

local M = {}
local gui, hud, COL
local warnL

local function phone() return player:GetAttribute("SmallScreen") == true end
local function inFilm() return player:GetAttribute("InCutscene") == true end
local SafeBadge = require(script.Parent:WaitForChild("SafeBadge"))
-- (in the safe base camp: what the SAFE ZONE badge shows. AtBase on the Garage gui is MenuClient's atBase())
local function inCamp() return gui ~= nil and SafeBadge.Show(gui:GetAttribute("AtBase") == true) end
local function mapUp()
	local sm = player.PlayerGui:FindFirstChild("SquadMap"); local mp = sm and sm:FindFirstChild("MapPanel", true)
	return mp ~= nil and mp.Visible
end
local function rect(o) local p, s = o.AbsolutePosition, o.AbsoluteSize; return p.X, p.Y, p.X + s.X, p.Y + s.Y end
local function over(a, b)
	local ax0, ay0, ax1, ay1 = rect(a); local bx0, by0, bx1, by1 = rect(b)
	return ax0 < bx1 and bx0 < ax1 and ay0 < by1 and by0 < ay1
end

-- ---------------- the banners ----------------
local H, GAP = 48, 4
local live, queue = {}, {}
local function width()
	local vx = workspace.CurrentCamera.ViewportSize.X
	return phone() and math.max(260, math.min(560, vx - 160)) or 560
end
-- (while placing or calling something in: below SupportClient's banner and phone strip - the notices came up
--  over the strip's buttons, v2339 review, 14 Dec 2026)
local function topY()
	if not player:GetAttribute("Targeting") then return 150 end
	local st = player.PlayerGui:FindFirstChild("SupportTargeting")
	if not (st and gui) then return 150 end
	local by = -1e9
	for _, o in st:GetChildren() do
		if o:IsA("GuiObject") and o.Visible then by = math.max(by, o.AbsolutePosition.Y + o.AbsoluteSize.Y) end
	end
	-- (both guis' AbsolutePositions are in the same space, whichever of them ignores the top bar)
	return math.max(150, by + 8 - gui.AbsolutePosition.Y)
end
local function slot(low, k, w)
	-- (with a window or the theatre map open they stack up from above the bottom bar, as before)
	if low then return UDim2.new(0.5, -w / 2, 1, -150 - k * (H + GAP)) end
	return UDim2.new(0.5, -w / 2, 0, topY() + k * (H + GAP))
end
local function place()
	local w = width()
	local n = { [true] = 0, [false] = 0 }
	for i = #live, 1, -1 do
		local b = live[i]
		local pos = slot(b.low, n[b.low], w); n[b.low] += 1
		b.lbl.Size = UDim2.fromOffset(w, H)
		if b.lbl.Position ~= pos then TweenService:Create(b.lbl, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Position = pos }):Play() end
	end
end
local show
show = function(text)
	local low = (gui:GetAttribute("Open") or gui:GetAttribute("InFactory") or mapUp()) and true or false
	local w = width()
	local l = Instance.new("TextLabel"); l.Name = "Banner"; l.Size = UDim2.fromOffset(w, H); l.Position = slot(low, 0, w)
	l.Text = text; l.TextColor3 = COL.Gold; l.Font = Enum.Font.GothamBlack; l.TextWrapped = true; l.TextScaled = true
	l.BackgroundColor3 = COL.Panel; l.BackgroundTransparency = 0.2; l.BorderSizePixel = 0
	-- (above the HQ menu panel, ZIndex 42: under it they ran their 5 s unseen; below the badges, 60)
	l.ZIndex = 50
	do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = l end
	do local c = Instance.new("UITextSizeConstraint"); c.MaxTextSize = 22; c.MinTextSize = 12; c.Parent = l end
	do local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 10); p.PaddingRight = UDim.new(0, 10); p.PaddingTop = UDim.new(0, 3); p.PaddingBottom = UDim.new(0, 3); p.Parent = l end
	l.Parent = gui
	local b = { lbl = l, low = low, text = text }
	table.insert(live, b)
	place()
	task.delay(5, function()
		TweenService:Create(l, TweenInfo.new(1), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		task.wait(1.1)
		l:Destroy()
		local i = table.find(live, b); if i then table.remove(live, i) else return end   -- (put back in the queue by a film)
		-- (the next one waiting gets the free slot)
		if queue[1] and not inFilm() then show(table.remove(queue, 1)) else place() end
	end)
end
function M.Banner(text)
	-- (the same notice twice in a row is shown once)
	for _, b in live do if b.text == text then return end end
	if table.find(queue, text) then return end
	if inFilm() or #live >= (phone() and 2 or 3) then
		table.insert(queue, text)
		while #queue > 6 do table.remove(queue, 1) end
		return
	end
	show(text)
end

-- ---------------- the "progress not saving" line ----------------
local function placeWarn()
	local on = player:GetAttribute("ProfileLoaded") and not player:GetAttribute("Saving") and not mapUp()
	local y = 0
	if on then
		warnL.TextSize = phone() and 12 or 13
		-- (below the Supplies column: the panel, STORE, and MANPOWER when it sits in the column on a phone)
		local _, _, rx, by = rect(hud)
		local _, top0 = rect(hud)
		for _, n in { "HudStore", "ManpowerHUD" } do
			local o = gui:FindFirstChild(n)
			if o and o.Visible and o.AbsolutePosition.Y < top0 + 60 then local _, _, _, b = rect(o); by = math.max(by, b) end
		end
		local base = gui.AbsolutePosition
		y = by + 4 - base.Y
		local right = rx - base.X
		warnL.Position = UDim2.fromOffset(right, y)
		-- (on a phone the support buttons start just below: keep to their left)
		for _, c in gui:GetChildren() do
			if c:IsA("Frame") and c.Visible and c.AnchorPoint.X == 1 and c.Size.Y.Offset >= 150 and c.Size.X.Offset <= 90 and over(warnL, c) then
				right = c.AbsolutePosition.X - base.X - 6
				warnL.Position = UDim2.fromOffset(right, y)
			end
		end
		-- (below the FPS readout where the two meet: it sits just under the Supplies column on PC)
		local fps = player.PlayerGui:FindFirstChild("FPSCounter")
		if fps then
			for _, c in fps:GetChildren() do
				if c:IsA("GuiObject") and c.Visible and over(warnL, c) then
					local _, _, _, b = rect(c); y = math.max(y, b + 2 - base.Y); warnL.Position = UDim2.fromOffset(right, y)
				end
			end
		end
		-- (and out of the way of the HQ window and the HQ menu: they cover the line anyway, and half of it stuck out)
		for _, c in gui:GetChildren() do
			if c:IsA("Frame") and c.Visible and over(warnL, c)
				and (c:GetAttribute("Phone") ~= nil or (c.Name == "HQPanelHolder" and gui:GetAttribute("MenuOpen"))) then on = false end
		end
	end
	warnL.Visible = on and true or false
	gui:SetAttribute("FeedY", warnL.Visible and math.max(140, y + warnL.AbsoluteSize.Y + 4) or 140)
end

-- ---------------- films: hold the banners and the daily reward ----------------
local function armClaim(rg)
	-- (CLAIM ignores clicks for 0.6 s each time the card comes up)
	for _, b in rg:GetDescendants() do
		if b:IsA("TextButton") and b.Text:sub(1, 5) == "CLAIM" then
			b.Interactable = false
			task.delay(0.6, function() if b.Parent then b.Interactable = true end end)
		end
	end
end
local function holdDaily(rg)
	if rg.Name == "DailyReward" and rg:IsA("ScreenGui") then
		local on = not inFilm() and inCamp() and not (gui and (gui:GetAttribute("Open") or gui:GetAttribute("MenuOpen")))
		if rg.Enabled ~= on then rg.Enabled = on; if on then armClaim(rg) end end
	end
end
local function filmChanged()
	if inFilm() then
		-- (banners already up go back to the front of the queue, in the order they came)
		for i = #live, 1, -1 do
			local b = live[i]
			if not table.find(queue, b.text) then table.insert(queue, 1, b.text) end
			b.lbl:Destroy()
		end
		table.clear(live)
		while #queue > 6 do table.remove(queue) end
	else
		while queue[1] and #live < (phone() and 2 or 3) do show(table.remove(queue, 1)) end
	end
	for _, c in player.PlayerGui:GetChildren() do holdDaily(c) end
end

function M.Init(g, h, col)
	gui, hud, COL = g, h, col
	player:GetAttributeChangedSignal("Targeting"):Connect(function() task.defer(function() pcall(place) end) end)
	player:GetAttributeChangedSignal("InCutscene"):Connect(function() pcall(filmChanged) end)
	player.PlayerGui.ChildAdded:Connect(function(c)
		holdDaily(c)
		-- (a card that comes up already on: CLAIM is armed once its buttons are built, in the same frame)
		if c.Name == "DailyReward" and c:IsA("ScreenGui") then task.defer(function() if c.Enabled then armClaim(c) end end) end
	end)
	for _, a in { "Open", "MenuOpen" } do
		gui:GetAttributeChangedSignal(a):Connect(function() local dr = player.PlayerGui:FindFirstChild("DailyReward"); if dr then pcall(holdDaily, dr) end end)
	end
	hud.Name = "SuppliesHUD"
	local l = Instance.new("TextLabel"); l.Name = "SaveWarn"; l.AnchorPoint = Vector2.new(1, 0)
	l.AutomaticSize = Enum.AutomaticSize.X; l.Size = UDim2.fromOffset(0, 18)
	l.BackgroundColor3 = Color3.fromRGB(44, 14, 12); l.BackgroundTransparency = 0.2; l.BorderSizePixel = 0; l.ZIndex = 2
	l.Font = Enum.Font.GothamBold; l.TextSize = 13; l.TextColor3 = Color3.fromRGB(255, 92, 80)
	l.TextStrokeTransparency = 0.6; l.Text = "progress not saving (DataStore offline)"; l.Visible = false
	do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 4); c.Parent = l end
	do local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 6); p.PaddingRight = UDim.new(0, 6); p.Parent = l end
	l.Parent = gui
	warnL = l
	for _, a in { "Saving", "ProfileLoaded", "SmallScreen" } do player:GetAttributeChangedSignal(a):Connect(function() pcall(placeWarn) end) end
	task.spawn(function()
		local wasAiming = false
		while gui.Parent do
			pcall(placeWarn)
			-- (while placing, the banner grows and the phone strip appears and widens after Targeting is set: keep the
			--  notices below them - and back up once it's over)
			local aiming = player:GetAttribute("Targeting") == true
			if (aiming or wasAiming) and #live > 0 then pcall(place) end
			wasAiming = aiming
			-- (the daily reward card: only in camp - out in the field it waits, switched off)
			local dr = player.PlayerGui:FindFirstChild("DailyReward"); if dr then pcall(holdDaily, dr) end
			task.wait(0.3)
		end
	end)
end

return M

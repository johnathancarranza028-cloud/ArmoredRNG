--[[
	MobileLayout - fits the battle HUD to a phone screen (and any short window).
	The HUD is laid out in pixels for a monitor; on a phone in landscape (~800 x 355 usable) the unit bar ran
	under the thumbstick and the jump button, the support buttons filled the right side, the map was a small
	box and the big windows slid under Roblox's top bar. On a small screen this:
	  - shrinks the unit bar to fit BETWEEN the thumbstick (bottom-left) and the jump button (bottom-right),
	    and keeps the hint line just above it
	  - scales the HQ dock (left) and the support buttons (right) down to fit the height, clear of both
	  - moves the ADMIN button up out from under the thumbstick
	  - opens the map nearly full screen, so the zones are big enough to tap
	  - fits the events banner, area title and scoreboard to the screen
	  - anything else bigger than the screen is scaled down to fit
	Everything is put back as it was on a big screen (a tablet turned, a window resized).
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local cam = workspace.CurrentCamera

local SIDE = 150          -- room kept clear at each bottom corner for the thumbstick / jump button

local function usable()
	local inset = GuiService:GetGuiInset()
	local vp = cam.ViewportSize
	return vp.X, vp.Y - inset.Y
end
local function isSmall()
	if workspace:GetAttribute("ForceMobile") then return true end
	local _, h = usable()
	return h < 500 or (UIS.TouchEnabled and h < 640)
end
local function scaleOf(obj)
	local s = obj:FindFirstChild("MobileScale")
	if not s then s = Instance.new("UIScale"); s.Name = "MobileScale"; s.Parent = obj end
	return s
end
-- remember a property's desktop value the first time we change it, so it can be put back
local saved = setmetatable({}, { __mode = "k" })
local function set(obj, prop, v)
	saved[obj] = saved[obj] or {}
	if saved[obj][prop] == nil then saved[obj][prop] = obj[prop] end
	if obj[prop] ~= v then obj[prop] = v end
end
local function restore(obj)
	local t = saved[obj]
	if t then for k, v in t do obj[k] = v end; saved[obj] = nil end
	local s = obj:FindFirstChild("MobileScale")
	if s then s.Scale = 1 end
end

local managed = {}
local function manage(obj) managed[obj] = true end

local function layout()
	local small = isSmall()
	local W, H = usable()
	-- ---- the unit bar and its hint line (SquadMap) ----
	local sq = pg:FindFirstChild("SquadMap")
	local bar, hint
	if sq then
		for _, c in sq:GetChildren() do
			if c:IsA("Frame") and c:FindFirstChildOfClass("UIListLayout") and c.AnchorPoint == Vector2.new(0.5, 1) then bar = c end
			-- (by name: once shrunk for a phone its height is no longer 20, and it was never found again to be
			-- put back - a single tiny-viewport frame at startup left it squashed on top of the bar on PC)
			if c:IsA("TextLabel") and c.Name == "OrderHint" then hint = c end
		end
	end
	local barS = 1
	if bar then
		manage(bar)
		if small then
			barS = math.clamp((W - 2 * SIDE) / math.max(1, bar.Size.X.Offset), 0.55, 1)
			scaleOf(bar).Scale = barS
			set(bar, "Position", UDim2.new(0.5, 0, 1, -6))
		else restore(bar) end
	end
	if hint and bar then
		manage(hint)
		if small then
			set(hint, "AnchorPoint", Vector2.new(0.5, 1))
			set(hint, "Size", UDim2.new(0, math.clamp(W - 2 * SIDE + 60, 200, 700), 0, 16))
			set(hint, "Position", UDim2.new(0.5, 0, 1, -(6 + bar.Size.Y.Offset * barS + 3)))
			set(hint, "TextScaled", true)
		else restore(hint) end
	end
	-- the map: nearly the whole screen
	local map = sq and sq:FindFirstChild("MapPanel")
	if map then
		manage(map)
		if small then
			-- (the whole room below Roblox's top bar; and while it's open it sits on top of the rest of the HUD)
			local top = sq.IgnoreGuiInset and GuiService:GetGuiInset().Y or 0
			set(map, "AnchorPoint", Vector2.new(0.5, 0.5))
			set(map, "Size", UDim2.new(0.97, 0, 0, H - 10))
			set(map, "Position", UDim2.new(0.5, 0, 0, top + 5 + (H - 10) / 2))
			set(sq, "DisplayOrder", map.Visible and 30 or (saved[sq] and saved[sq].DisplayOrder or sq.DisplayOrder))
		else restore(map); restore(sq) end
	end
	-- ---- the HQ dock (left) and the support buttons (right) (Garage) ----
	local g = pg:FindFirstChild("Garage")
	if g then
		for _, c in g:GetChildren() do
			-- (the HQ button and panel lay themselves out for a phone: HQPanel, 5 Dec 2026)
			if c:IsA("Frame") and c.Size.Y.Offset >= 150 and c.Size.X.Offset <= 90 and c.Name ~= "HQPanelHolder" and c.Name ~= "HQButton" then
				manage(c)
				if small then
					local room = H - 2 * 54                      -- clear of the top-right panel and the bar
					local s = math.clamp(room / c.Size.Y.Offset, 0.5, 1)
					if c.AnchorPoint.X == 1 then s = math.min(s, 0.72) end   -- the support pair is chunky
					scaleOf(c).Scale = s
					set(c, "Position", UDim2.new(c.Position.X.Scale, c.Position.X.Offset, 0.5, -10))
				else restore(c) end
			end
		end
	end
	-- ---- the tutorial: its panel and prompt a good deal smaller on a phone (they covered half the screen) ----
	local tu = pg:FindFirstChild("Tutorial")
	if tu then
		for _, c in tu:GetChildren() do
			if c:IsA("Frame") and c.Size.X.Scale == 0 and c.Size.X.Offset >= 300 then
				manage(c)
				if small then
					scaleOf(c).Scale = math.clamp(H / 560, 0.55, 0.7)
					if c.AnchorPoint.Y == 0 then set(c, "Position", UDim2.new(0, 8, 0, GuiService:GetGuiInset().Y + 4)) end
				else restore(c) end
			end
		end
	end
	-- ---- the Supplies panel, its status line and the STORE button (top right): smaller, still lined up ----
	if g then
		local s = math.clamp(H / 560, 0.6, 0.72)
		for _, c in g:GetChildren() do
			local isTop = c:IsA("GuiObject") and c.Position.X.Scale == 1 and c.Position.X.Offset == -262 or (saved[c] and saved[c].Position and saved[c].Position.X.Offset == -262)
			if isTop and c:IsA("GuiObject") then
				manage(c)
				if small then
					local y0 = (saved[c] and saved[c].Position or c.Position).Y.Offset
					scaleOf(c).Scale = s
					set(c, "Position", UDim2.new(1, -(8 + 250 * s), 0, math.floor(32 * s + (y0 - 32) * s)))
				else restore(c) end
			end
		end
		-- MANPOWER: left of the Supplies panel at full size, it landed in the top middle of a phone, right on the
		-- hit-arc labels for guns ahead (mobile check, 5 Dec 2026). Now in the column's second row, left of STORE,
		-- a little larger than the column (at least 0.7) so the number stays readable.
		local mp = g:FindFirstChild("ManpowerHUD")
		if mp then
			manage(mp)
			if small then
				scaleOf(mp).Scale = math.max(s, 0.7)
				set(mp, "AnchorPoint", Vector2.new(1, 0))
				set(mp, "Position", UDim2.new(1, -(8 + 250 * s) - 6, 0, math.floor(104 * s)))
			else restore(mp) end
		end
	end
	-- ---- ADMIN: up from under the thumbstick to the top-left corner, small, clear of the open windows ----
	local ap = pg:FindFirstChild("AdminPanel")
	if ap then
		for _, c in ap:GetChildren() do
			if c:IsA("TextButton") then
				manage(c)
				if small then
					set(c, "Position", UDim2.new(0, 8, 0, 6))
					scaleOf(c).Scale = 0.75
				else restore(c) end
			elseif c:IsA("Frame") then
				manage(c)
				if small then
					scaleOf(c).Scale = math.clamp((H - 20) / math.max(1, c.Size.Y.Offset), 0.4, 1)
					set(c, "AnchorPoint", Vector2.new(0.5, 0.5)); set(c, "Position", UDim2.fromScale(0.5, 0.5))
				else restore(c) end
			end
		end
	end
	-- ---- everything else that's bigger than the screen: scale it to fit ----
	for _, gui in pg:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Name ~= "SquadMap" and gui.Name ~= "Garage" and gui.Name ~= "AdminPanel" and gui.Name ~= "Tutorial" and gui.Name ~= "TutorialPointers" then
			for _, c in gui:GetChildren() do
				if c:IsA("GuiObject") and c.Size.X.Scale == 0 and c.Size.Y.Scale == 0 then
					-- (a window with its own fitting, or something already scaled by its script, is left alone)
					local own = false
					for _, k in c:GetChildren() do if k:IsA("UIScale") and k.Name ~= "MobileScale" then own = true end end
					if not own then
						local w, h = c.Size.X.Offset, c.Size.Y.Offset
						if small and (w > W * 0.9 or h > H * 0.8) then
							manage(c)
							scaleOf(c).Scale = math.max(0.4, math.min(W * 0.9 / math.max(w, 1), H * 0.8 / math.max(h, 1)))
						elseif managed[c] then
							-- (it fits now - or its size changed back): full size again
							restore(c)
						end
					end
				end
			end
		end
	end
	-- ---- while the main window fills a phone screen, the bits of HUD that would sit on top of it step aside ----
	local winOpen = false
	if g then for _, c in g:GetChildren() do if c:IsA("Frame") and c:GetAttribute("Phone") and c.Visible then winOpen = true end end end
	-- (MANPOWER's number is ZIndex 3 and showed through the window's header: it goes under while the window is up)
	local mpH = g and g:FindFirstChild("ManpowerHUD")
	if mpH then for _, c in mpH:GetChildren() do if c:IsA("TextLabel") then c.ZIndex = (small and winOpen) and 1 or 3 end end end
	for _, gn in { "AdminPanel", "ClockHUD", "FPSCounter" } do
		local sg = pg:FindFirstChild(gn)
		if sg then
			for _, c in sg:GetChildren() do
				if c:IsA("GuiObject") and (c:IsA("TextButton") or gn ~= "AdminPanel") then
					local hideIt = small and winOpen
					if hideIt then
						if c:GetAttribute("MobileHid") == nil then c:SetAttribute("MobileHid", c.Visible) end
						c.Visible = false
					elseif c:GetAttribute("MobileHid") ~= nil then
						c.Visible = c:GetAttribute("MobileHid"); c:SetAttribute("MobileHid", nil)
					end
				end
			end
		end
	end
	player:SetAttribute("SmallScreen", small)
end

cam:GetPropertyChangedSignal("ViewportSize"):Connect(function() pcall(layout) end)
-- the map opening / closing changes what sits on top: re-lay at once
task.spawn(function()
	local sq = pg:WaitForChild("SquadMap", 30)
	local map = sq and sq:WaitForChild("MapPanel", 30)
	if map then map:GetPropertyChangedSignal("Visible"):Connect(function() pcall(layout) end) end
end)
task.spawn(function()
	while true do
		local ok, err = pcall(layout)
		if not ok then warn("[MobileLayout] " .. tostring(err)) end
		task.wait(0.3)
	end
end)

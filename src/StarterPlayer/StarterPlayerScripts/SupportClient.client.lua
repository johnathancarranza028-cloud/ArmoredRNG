--[[
	SupportClient — calling in what the DEFENSIVE / OFFENSIVE tabs sell.
	  PlayerGui.SupportTarget:Fire(id) (from the menu) starts targeting: a marker follows the mouse on the ground
	  (green = allowed, red = not), left-click confirms, right-click / Esc cancels. The order goes to the session
	  server (Squads.SupportCmd), which charges the Supplies and runs it.
	  Also draws the aircraft / barrage effects the server announces (Combat.Fx "SupportPlane").
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local S = require(SQ:WaitForChild("Support"))
local Tracers = require(SQ:WaitForChild("Tracers"))
local ZoneMap = require(SQ:WaitForChild("ZoneMap"))
-- (weather, owner 10 Dec 2026: air calls are grounded in fog, sandstorms, storms and snowstorms - FrontLight)
local FL = require(SQ:WaitForChild("FrontLight"))
local Cmd = SQ:WaitForChild("SupportCmd")
-- (dig-in defences, 14 Dec 2026: E changes the type while placing - only that since 16 Dec; site boards - the module beside this script)
local DigIn = require(script:WaitForChild("DigInPlace"))
local Fx = game.ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Fx")
local pg = player:WaitForChild("PlayerGui")

local startEv = Instance.new("BindableEvent"); startEv.Name = "SupportTarget"; startEv.Parent = pg
local fxFolder = Instance.new("Folder"); fxFolder.Name = "SupportFX"; fxFolder.Parent = workspace

-- (the Settings mixer: master x the kind of sound - AudioMix. Every sound made here runs its own volume, so it's
-- marked SndSelf and MenuClient leaves it alone)
local AudioMix = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("AudioMix"))
local function vol(cat) return AudioMix.Get(cat or "Explosions") end
local function own(s, cat) s:SetAttribute("SndCat", cat); s:SetAttribute("SndSelf", true); return s end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

-- ---------------- targeting ----------------
local gui = Instance.new("ScreenGui"); gui.Name = "SupportTargeting"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 8; gui.Parent = pg
local banner = Instance.new("TextLabel"); banner.AnchorPoint = Vector2.new(0.5, 0); banner.Position = UDim2.new(0.5, 0, 0, 64)
banner.Size = UDim2.fromOffset(620, 46); banner.BackgroundColor3 = Color3.fromRGB(28, 30, 26); banner.BackgroundTransparency = 0.15
banner.TextColor3 = Color3.fromRGB(240, 200, 90); banner.Font = Enum.Font.GothamBold; banner.TextSize = 16; banner.TextWrapped = true
banner.Visible = false; banner.Parent = gui
local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 8); bc.Parent = banner
-- (grows to fit its lines: three lines overflowed the 46 px on a phone - v2339 review; the strip below follows it)
banner.AutomaticSize = Enum.AutomaticSize.Y
do local bp = Instance.new("UIPadding"); bp.PaddingLeft = UDim.new(0, 10); bp.PaddingRight = UDim.new(0, 10); bp.PaddingTop = UDim.new(0, 4); bp.PaddingBottom = UDim.new(0, 4); bp.Parent = banner end

local active, marker, markerParts = nil, nil, {}
-- "Order": DEFEND for the support units already out (MenuClient.UnitCard) - free, sent as SupportCmd "Order"
local activeMode = nil
local markerChev      -- the chevrons crawling along the strike in the aiming marker
local chevronStrip    -- (defined with the aircraft code below)
local rotYaw = nil     -- the facing the player has turned the emplacement to (nil = face the enemy)
local ghost, ghostHL = nil, nil
local OK_COL, BAD_COL = Color3.fromRGB(110, 230, 100), Color3.fromRGB(240, 80, 60)
local CHEV_PREVIEW = Color3.fromRGB(255, 205, 70)
local SM = SQ:WaitForChild("SupportModels")
local function faction() return (ZoneMap.Def and ZoneMap.Def.Player) or "US" end
-- the banner's first words: what it is and its price (an order to the units out has none)
local function title(def)
	if activeMode == "Order" then
		return string.format("DEFEND: YOUR %s (%d out - free)", (S.Describe(def, faction())):upper(), player:GetAttribute("U_" .. def.Id) or 0)
	end
	return string.format("%s (%d)", (S.Describe(def, faction())):upper(), def.Cost)
end
local function clearMarker()
	if marker then marker:Destroy() end
	if ghost then ghost:Destroy() end
	markerChev = nil
	marker, ghost, ghostHL = nil, nil, nil; table.clear(markerParts)
end
local function ring(parent, r, w)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Shape = Enum.PartType.Cylinder; p.Size = Vector3.new(0.08, r * 2, r * 2); p.Material = Enum.Material.Neon; p.Transparency = 0.7
	p.Parent = parent
	return p
end
local function bar(parent, len, w)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Size = Vector3.new(w, 0.1, len); p.Material = Enum.Material.Neon; p.Transparency = 0.6; p.Parent = parent
	return p
end
-- the emplacement itself, see-through, outlined green (can go here) or red (can't)
local function makeGhost(def)
	local aaName = (def.Id == "AAGun" or def.Id == "AAHeavyGun") and S.AAEmplacementFor(def.Id == "AAHeavyGun" and "Heavy" or "Light", faction()) or nil
	local src = (def.Id == "MGNest" and SM:FindFirstChild("MGNest")) or (aaName and (SM:FindFirstChild(aaName) or SM:FindFirstChild("AAGun"))) or SM:FindFirstChild("AT_" .. (S.ATGunFor[faction()] or "Pak38"))
	if def.Id == "DigIn" then src = DigIn.GhostSource() end
	if not src then return end
	if ghost then ghost:Destroy() end
	ghost = src:Clone(); ghost.Name = "PlacementGhost"; ghost:SetAttribute("Src", src.Name)
	for _, d in ghost:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CastShadow = false
			-- Highlights skip see-through parts, so the ghost stays solid and the highlight's fill does the tinting
			d.Transparency = d.Transparency >= 0.95 and 1 or 0
		elseif d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	ghostHL = Instance.new("Highlight"); ghostHL.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	ghostHL.FillTransparency = 0.45; ghostHL.OutlineTransparency = 0; ghostHL.Adornee = ghost; ghostHL.Parent = ghost
	ghost.Parent = fxFolder
end
local function makeMarker(def)
	clearMarker()
	marker = Instance.new("Model"); marker.Name = "SupportMarker"; marker.Parent = fxFolder
	if S.IsLine(def) then
		-- (a carpet is as wide as the bomber formation: each plane bombs its own lane)
		local w = def.Radius * 2
		if def.Carpet then w = S.CarpetWidth(S.BomberFor(faction(), ZoneMap.Def and ZoneMap.Def.Year, def.Carpet), def.Carpet) end
		markerParts.Main = bar(marker, def.Length, w)
		markerParts.Edge = bar(marker, def.Length, 0.25)
		if not def.Carpet then markerChev = chevronStrip(marker, math.clamp(math.floor(def.Length / 7), 4, 16), false) end
	elseif def.Kind == "Zone" then
		markerParts.Main = ring(marker, 10)
	elseif def.Kind == "Place" then
		makeGhost(def)
	else
		markerParts.Main = ring(marker, def.Radius or 4)
		markerParts.Dot = ring(marker, 0.6)
		-- the dive bomber comes in from your side: chevrons show its run onto the spot
		if def.Id == "Bomb" then markerChev = chevronStrip(marker, 5, false) end
	end
end
local function rayParams()
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	-- (only solid things: grass tufts, leaves and other walk-through dressing don't catch the cursor)
	rp.RespectCanCollide = true
	local ex = { fxFolder }
	for _, n in { "Squads", "ClientFX", "FOV", "DamageFX" } do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(ex, p.Character) end end
	for _, f in workspace:GetChildren() do if f.Name:sub(1, 8) == "Support_" or f.Name:sub(1, 8) == "Enemies_" then table.insert(ex, f) end end
	local a = workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(ZoneMap.Area or "")
	if a and a:FindFirstChild("Zones") then table.insert(ex, a.Zones) end
	rp.FilterDescendantsInstances = ex
	return rp
end
local Input = require(game.ReplicatedStorage.Squads:WaitForChild("InputMode"))
local lastTap   -- (phones: the last touch on the screen)
local pin, pinHit, pinLive     -- right-click held: the spot is pinned while the player turns it
local dragging, rmbT0, rmbMoved = false, 0, 0
local function liveAim()
	-- mouse cursor, the screen-centre crosshair on a controller, or the finger on a phone
	local ray = Input.Ray()
	if Input.Mode() == "Touch" and lastTap then ray = workspace.CurrentCamera:ScreenPointToRay(lastTap.X, lastTap.Y) end
	local rp = rayParams()
	local h = workspace:Raycast(ray.Origin, ray.Direction * 1500, rp)
	-- the cursor on a wall, a rooftop edge or a vehicle's side: drop to the ground at its foot
	if h and h.Normal.Y < 0.6 then
		local back = h.Position - ray.Direction.Unit * 0.6
		local d = workspace:Raycast(back + Vector3.new(0, 0.5, 0), Vector3.new(0, -40, 0), rp)
		if d then h = d end
	end
	return h and h.Position, h
end
local function aimPoint()
	if pin then return pin, pinHit end
	-- (phones: nothing until a spot is tapped - dragging a finger to look around mustn't drag the marker)
	if Input.Mode() == "Touch" then return nil end
	return liveAim()
end
local function charPos()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return hrp and hrp.Position or workspace.CurrentCamera.CFrame.Position
end
-- the emplacement faces the nearest point the enemy still holds (the server does the same)
local function threatYaw(p)
	local best, bd
	for i = 1, ZoneMap.Count do
		if not ZoneMap.Data.Zones[i].home and ZoneMap.Owner(i) ~= "Allied" then
			local d = flat(ZoneMap.FlagPos(i) - p).Magnitude
			if d > 4 and (not bd or d < bd) then best, bd = i, d end
		end
	end
	if not best then return 0 end
	local v = flat(ZoneMap.FlagPos(best) - p)
	return math.atan2(-v.X, -v.Z)
end
-- the emplacement's facing: the player's choice once they've turned it, else toward the enemy
-- (a dug pit turns in quarters, square to its ground; a net on a finished pit takes the pit's facing - DigInPlace)
local function placeYaw(p)
	local y = rotYaw or threatYaw(p)
	if active and active.Id == "DigIn" then y = DigIn.SnapYaw(p, y) end
	return y
end
local function roomFor(def, p, yaw)
	local size = def.Id == "MGNest" and Vector3.new(5, 1.6, 5) or def.Id == "AAGun" and Vector3.new(5.5, 1.8, 7) or def.Id == "AAHeavyGun" and Vector3.new(7, 1.8, 9) or Vector3.new(3.4, 1.8, 5.6)
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = rayParams().FilterDescendantsInstances
	local cf = CFrame.new(p + Vector3.new(0, size.Y / 2 + 0.35, 0)) * CFrame.Angles(0, yaw, 0)
	for _, q in workspace:GetPartBoundsInBox(cf, size, op) do if q.CanCollide and q.Transparency < 1 then return false end end
	return true
end
local function zoneOK(def, p, hit)
	if def.Id == "DigIn" then return DigIn.Check(p, hit, placeYaw(p)) end
	local z = ZoneMap.ZoneAt(p)
	if z <= 0 then return false, "off the map" end
	if def.Kind == "Place" then
		local zd = ZoneMap.Data.Zones[z]
		if not (zd.home or ZoneMap.Owner(z) == "Allied") then return false, "only in ground you hold" end
		if hit and hit.Normal.Y < 0.75 then return false, "too steep" end
		local mx = require(SQ:WaitForChild("Ranks")).MaxFor(def, player:GetAttribute("Rebirths") or 0, player:GetAttribute("PartySize")) or 99
		if (player:GetAttribute("N_" .. def.Id) or 0) >= mx then return false, "you have " .. mx .. " out already" end
		if not roomFor(def, p, placeYaw(p)) then return false, "no room here" end
	end
	if activeMode ~= "Order" and (player:GetAttribute("Manpower") or 0) < def.Cost then return false, "not enough Manpower" end
	return true, (ZoneMap.Data.Zones[z].name or "")
end
-- turning an emplacement while placing it: mouse wheel or R (PC), shoulder buttons (controller), arrows (phone)
local CAS = game:GetService("ContextActionService")
-- phones: a control strip at the bottom of the screen while you're placing / calling something in:
--   tap the ground to drop the marker there (nothing is sent yet; tap again elsewhere to move it), turn it
--   with the two turn buttons, then CONFIRM - or CANCEL
local rotBar = Instance.new("Frame"); rotBar.AnchorPoint = Vector2.new(0.5, 0); rotBar.Position = UDim2.new(0.5, 0, 0, 116)
rotBar.Size = UDim2.fromOffset(452, 48); rotBar.BackgroundTransparency = 1; rotBar.Visible = false; rotBar.Parent = gui
rotBar.ZIndex = 5
local function barBtn(txt, x, w, col)
	local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(w, 48); b.Position = UDim2.fromOffset(x, 0)
	b.BackgroundColor3 = col; b.TextColor3 = Color3.fromRGB(240, 232, 210); b.Font = Enum.Font.GothamBold; b.TextSize = 15
	b.Text = txt; b.ZIndex = 5; b.Parent = rotBar
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = b
	return b
end
-- (plain < > : the turn arrows were drawn as empty boxes in GothamBold, v2339 review)
local turnL = barBtn("< TURN", 0, 96, Color3.fromRGB(46, 62, 76))
local confirmBtn = barBtn("CONFIRM", 104, 140, Color3.fromRGB(52, 120, 64))
local turnR = barBtn("TURN >", 252, 96, Color3.fromRGB(46, 62, 76))
local cancelBtn = barBtn("CANCEL", 356, 96, Color3.fromRGB(120, 52, 44))
-- (on a narrow phone the strip shrinks to fit)
local rotScale = Instance.new("UIScale"); rotScale.Parent = rotBar
local function fitRot()
	local vp = workspace.CurrentCamera.ViewportSize
	rotScale.Scale = math.min(1, (vp.X - 40) / math.max(1, rotBar.Size.X.Offset))
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitRot); fitRot()
rotBar:GetPropertyChangedSignal("Size"):Connect(fitRot)
-- (the strip sits just under the banner, however many lines it has)
banner:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	rotBar.Position = UDim2.new(0.5, 0, 0, math.max(116, 64 + banner.AbsoluteSize.Y + 6))
end)
local rotStep
turnL.Activated:Connect(function() if active and rotStep then rotStep(math.rad(15)) end end)
turnR.Activated:Connect(function() if active and rotStep then rotStep(-math.rad(15)) end end)
local function turnable(def) return def and (def.Kind == "Place" or S.IsLine(def)) end
local function strafeYaw(p)
	local d = flat(p - charPos()); d = d.Magnitude > 0.5 and d.Unit or Vector3.new(0, 0, -1)
	return math.atan2(-d.X, -d.Z)
end
local function turn(step)
	if not turnable(active) then return end
	if active.Kind ~= "Place" then rotYaw = (rotYaw or strafeYaw(aimPoint() or charPos())) + step return end
	local p = aimPoint() or charPos()
	rotYaw = (rotYaw or threatYaw(p)) + step
end
rotStep = turn
local function onRotate(_, state, input)
	if state ~= Enum.UserInputState.Begin and input.UserInputType ~= Enum.UserInputType.MouseWheel then return Enum.ContextActionResult.Pass end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		turn((input.Position.Z > 0 and 1 or -1) * math.rad(15))
	elseif input.KeyCode == Enum.KeyCode.ButtonL1 then turn(math.rad(15))
	elseif input.KeyCode == Enum.KeyCode.ButtonR1 or input.KeyCode == Enum.KeyCode.R then turn(-math.rad(15)) end
	return Enum.ContextActionResult.Sink     -- (the wheel turns the gun instead of zooming the camera)
end
local sendUse      -- (defined with the order code below)
local function stop()
	CAS:UnbindAction("RotateEmplacement"); CAS:UnbindAction("SupportRMB"); CAS:UnbindAction("SupportLMB"); rotBar.Visible = false
	pin, pinHit, pinLive, dragging = nil, nil, nil, false
	active = nil; clearMarker(); banner.Visible = false
	player:SetAttribute("Targeting", false)
	player:SetAttribute("TargetingEnded", os.clock())
end
local function start(id, mode)
	local def = S.ById[id]
	if not def then return end
	activeMode = (def.Kind == "Unit" and mode == "Order") and "Order" or nil
	-- grounded by the weather (the menu greys these out; this catches a call that was open when the weather closed in)
	local gw = FL.GroundedCall(id, player:GetAttribute("Area"), player:GetAttribute("Campaign"))
	if gw then
		if active then stop() end
		banner.Text = def.Name:upper() .. " - GROUNDED · " .. gw .. ": no aircraft can fly in this weather"
		banner.Visible = true
		task.delay(2.5, function() if not active then banner.Visible = false end end)
		return
	end
	-- an order with nothing to aim (the mobile AA rolls out from camp by itself): straight to the server
	if def.Kind == "Call" then Cmd:FireServer("Use", def.Id) return end
	active = def
	rotYaw = nil
	pin, pinHit, pinLive, dragging = nil, nil, nil, false
	if turnable(def) then
		CAS:BindActionAtPriority("RotateEmplacement", onRotate, false, Enum.ContextActionPriority.High.Value + 10,
			Enum.UserInputType.MouseWheel, Enum.KeyCode.R, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)
	end
	-- phones: the strip (the turn buttons only for what can be turned; CONFIRM lights up once a spot is tapped)
	if Input.Mode() == "Touch" then
		rotBar.Visible = true
		turnL.Visible = turnable(def); turnR.Visible = turnable(def)
	end
	-- right mouse button: held = pin the spot and turn it by dragging; a quick click = cancel. (Sunk, so the
	-- camera doesn't swing round at the same time.)
	CAS:BindActionAtPriority("SupportRMB", function(_, state, input)
		if not active then return Enum.ContextActionResult.Pass end
		if state == Enum.UserInputState.Begin then
			dragging, rmbT0, rmbMoved = true, os.clock(), 0
			if turnable(active) then
				local p, h = liveAim()
				if p then pin, pinHit = p, h end
				if active.Kind ~= "Place" then rotYaw = rotYaw or strafeYaw(pin or charPos()) else rotYaw = rotYaw or threatYaw(pin or charPos()) end
			end
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			dragging = false
			if os.clock() - rmbT0 < 0.3 and rmbMoved < 8 then stop()
			else pinLive = liveAim() end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 20, Enum.UserInputType.MouseButton2)
	-- left mouse / (A): call it in. Bound above everything else, so nothing else that has the button - the tank's
	-- gun while you drive it, the camera, another menu's binding - swallows the click and leaves the order
	-- un-sent. (Clicks on the screen's buttons never reach it.)
	CAS:BindActionAtPriority("SupportLMB", function(_, state, input)
		if not active then return Enum.ContextActionResult.Pass end
		if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
		if Input.Mode() == "Touch" and not Input.Gamepad() then return Enum.ContextActionResult.Pass end
		local d = active
		local p, h = aimPoint()
		if p and zoneOK(d, p, h) then sendUse(d, p); stop() end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 30, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonA)
	makeMarker(def)
	banner.Visible = true
	player:SetAttribute("Targeting", true)
end
startEv.Event:Connect(start)
DigIn.Init({ Active = function() return active end, Start = start, RayParams = rayParams, RotBar = rotBar,
	Remake = function() if active and active.Id == "DigIn" then makeMarker(active) end end })
-- dragging with the right button held: left / right turns it (about 1 degree for every 2.5 pixels)
UIS.InputChanged:Connect(function(input)
	if not (active and dragging) or input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
	local dx = input.Delta.X
	if dx == 0 then return end
	rmbMoved += math.abs(dx)
	if turnable(active) and rotYaw then rotYaw -= dx * math.rad(0.4) end
end)

RunService.RenderStepped:Connect(function()
	if not active or not marker then return end
	local def = active
	-- pinned after a turn: it stays put until the mouse is moved on to somewhere else
	if pin and not dragging and pinLive then
		local live = liveAim()
		if live and flat(live - pinLive).Magnitude > 6 then pin, pinHit, pinLive = nil, nil, nil end
	end
	local p, hitNow = aimPoint()
	local verb = activeMode == "Order" and "send them" or def.Kind == "Place" and "place" or "call in"
	local callTxt = activeMode == "Order" and "SEND THEM" or def.Kind == "Place" and "PLACE" or "CALL IN"
	if not p then
		for _, q in markerParts do q.Transparency = 1 end
		if markerChev then markerChev:Step(os.clock(), 0) end
		if ghost then ghost:PivotTo(CFrame.new(0, -500, 0)) end
		if Input.Mode() == "Touch" and not Input.Gamepad() then
			banner.Text = title(def) .. "\ntap the ground where you want it"
			confirmBtn.BackgroundColor3 = Color3.fromRGB(60, 64, 60); confirmBtn.TextColor3 = Color3.fromRGB(150, 150, 144)
			confirmBtn.Text = callTxt
			if def.Id == "DigIn" then banner.Text ..= DigIn.Hint() end
			return
		end
		banner.Text = string.format("%s  ·  point at the ground  ·  %s to cancel", title(def), Input.Gamepad() and ("(" .. Input.Pad("B") .. ")") or "right-click / Esc")
		if def.Id == "DigIn" then banner.Text ..= DigIn.Hint() end
		return
	end
	local ok, why = zoneOK(def, p, hitNow)
	local col = ok and OK_COL or BAD_COL
	local up = Vector3.new(0, 0.12, 0)
	if ghost then
		local gcf = def.Id == "DigIn" and DigIn.Pivot(p, placeYaw(p)) or CFrame.new(p) * CFrame.Angles(0, placeYaw(p), 0)
		-- (a dig-in's look can change with the spot: a net over a finished dug pit is the low net)
		if def.Id == "DigIn" then
			local want = DigIn.GhostSource()
			if want and ghost:GetAttribute("Src") ~= want.Name then makeGhost(def) end
		end
		ghost:PivotTo(gcf)
		ghostHL.OutlineColor = col; ghostHL.FillColor = col
	elseif S.IsLine(def) then
		local y = rotYaw or strafeYaw(p)
		local d = Vector3.new(-math.sin(y), 0, -math.cos(y))
		local cf = CFrame.lookAt(p + up, p + up + d)
		markerParts.Main.CFrame = cf; markerParts.Main.Color = col; markerParts.Main.Transparency = 0.7
		markerParts.Edge.CFrame = cf * CFrame.new(0, 0.02, 0); markerParts.Edge.Color = col; markerParts.Edge.Transparency = 0.2
		if markerChev then markerChev:Set(p + up, d, def.Length, def.Radius * 2, ok and CHEV_PREVIEW or col); markerChev:Step(os.clock(), 1) end
	else
		markerParts.Main.CFrame = CFrame.new(p + up) * CFrame.Angles(0, 0, math.rad(90)); markerParts.Main.Color = col
		markerParts.Main.Transparency = 0.65
		if markerParts.Dot then markerParts.Dot.CFrame = markerParts.Main.CFrame; markerParts.Dot.Color = col; markerParts.Dot.Transparency = 0.2 end
		if markerChev then
			local d = flat(p - charPos()); d = d.Magnitude > 0.5 and d.Unit or Vector3.new(0, 0, -1)
			markerChev:Set(p + up - d * 10, d, 30, 10, ok and CHEV_PREVIEW or col); markerChev:Step(os.clock(), 1)
		end
	end
	local where = ok and (why ~= "" and ("  ·  " .. why) or "") or ("  ·  " .. why)
	banner.TextColor3 = ok and Color3.fromRGB(240, 200, 90) or Color3.fromRGB(255, 130, 110)
	if Input.Gamepad() then
		banner.Text = string.format("%s%s\n(%s) to %s at the crosshair  ·  (%s) to cancel", title(def), where, Input.Pad("A"), verb, Input.Pad("B"))
	elseif Input.Mode() == "Touch" then
		banner.Text = string.format("%s%s\n%s", title(def), where,
			pin and ("turn it if you like, then CONFIRM") or ("tap the ground where you want it"))
		confirmBtn.AutoButtonColor = pin ~= nil and ok
		confirmBtn.BackgroundColor3 = (pin and ok) and Color3.fromRGB(52, 120, 64) or Color3.fromRGB(60, 64, 60)
		confirmBtn.TextColor3 = (pin and ok) and Color3.fromRGB(240, 232, 210) or Color3.fromRGB(150, 150, 144)
		confirmBtn.Text = callTxt
	else
		local how = "left-click to " .. verb .. "  ·  Esc to cancel"
		banner.Text = string.format("%s%s\n%s", title(def), where, how)
	end
	if turnable(def) then
		if Input.Mode() ~= "Touch" then
			local th = Input.Gamepad() and (Input.Pad("LB") .. " / " .. Input.Pad("RB") .. " to turn") or "hold right-click + drag to turn"
			banner.Text ..= "  ·  " .. th
		end
	end
	if def.Id == "DigIn" then banner.Text ..= DigIn.Hint() end
end)
-- the order: strikes come in from your side (dir = you -> the spot); emplacements carry the facing you chose
sendUse = function(def, p)
	local d
	if def.Kind == "Place" then
		local y = placeYaw(p); d = Vector3.new(-math.sin(y), 0, -math.cos(y))
	elseif S.IsLine(def) then
		local y = rotYaw or strafeYaw(p); d = Vector3.new(-math.sin(y), 0, -math.cos(y))
	else
		d = flat(p - charPos()); d = d.Magnitude > 0.5 and d.Unit or Vector3.new(0, 0, -1)
	end
	if activeMode == "Order" then Cmd:FireServer("Order", def.Id, p) return end
	Cmd:FireServer("Use", def.Id, p, d, def.Id == "DigIn" and DigIn.Type().Id or nil)
end
-- phones: drag a finger to aim (the marker follows), tap the ground to place / call it in, tap the banner to cancel
UIS.TouchMoved:Connect(function(t) lastTap = Vector2.new(t.Position.X, t.Position.Y) end)
UIS.TouchTapInWorld:Connect(function(pos, processed)
	lastTap = pos
	if not active or processed then return end
	-- a tap on the ground drops (or moves) the marker there; it's only sent with CONFIRM
	pin, pinHit, pinLive = nil, nil, nil
	local p, h = liveAim()
	if not p then return end
	pin, pinHit = p, h
end)
confirmBtn.Activated:Connect(function()
	if not active or not pin then return end
	local def = active
	if not zoneOK(def, pin, pinHit) then return end
	sendUse(def, pin)
	stop()
end)
cancelBtn.Activated:Connect(function() if active then stop() end end)
banner.Active = true
banner.InputBegan:Connect(function(i) if active and i.UserInputType == Enum.UserInputType.Touch then stop() end end)
UIS.InputBegan:Connect(function(input, gp)
	if not active then return end
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then stop() return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then return end   -- (SupportRMB handles it)
	if gp then return end
	if false then      -- (left mouse / A: the SupportLMB binding above)
		local def = active
		local p, h = aimPoint()
		if not p then return end
		local ok = zoneOK(def, p, h)
		if not ok then return end
		sendUse(def, p)
		stop()
	end
end)

-- ---------------- aircraft ----------------
local function piece(m, size, cf, col, mat, shape)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
	if shape then p.Shape = shape end
	p.Parent = m
	return p
end
-- the nation's aircraft for this role ("Recon" / "Attack"), cloned from Squads.Aircraft (nose toward -Z)
-- Each one sounds like its own engine: two layers, a low body (the nation's engine recording) and the prop /
-- exhaust note on top, heard from a long way off (tapered roll-off), with a doppler shift as it passes.
-- The returned engine Sound is the top layer: code that changes its PlaybackSpeed (diving, pulling out) drags
-- the low layer along with it.
--   P-47: P&W R-2800 radial · Il-2: Mikulin AM-38 V-12 · Ju 87: Jumo 211 V-12 · PBY: twin R-1830 radials
--   Fi 156: little Argus As 10 · Su-2 / R-10 stand-in: Shvetsov radial
local AF = SQ:WaitForChild("Aircraft")
local PLANE_ENGINE = {
	P47   = { Low = { "rbxassetid://7048400833", 0.95, 1.9 }, Top = 1.0 },
	IL2   = { Low = { "rbxassetid://9061990302", 0.72, 1.9 }, Top = 0.92 },
	Ju87  = { Low = { "rbxassetid://8907185231", 0.82, 1.9 }, Top = 0.95 },
	PBY   = { Low = { "rbxassetid://7048400833", 0.88, 2.0 }, Top = 0.85, Twin = 0.03 },
	Fi156 = { Low = { "rbxassetid://8907185231", 1.08, 1.4 }, Top = 1.25 },
	R10   = { Low = { "rbxassetid://9061990302", 0.88, 1.6 }, Top = 1.1 },
	-- the fighters (Anti-CAS cover and the enemy's): in-line V12s and radials, run hard
	Bf109 = { Low = { "rbxassetid://8907185231", 1.0, 1.7 }, Top = 1.12 },
	Fw190 = { Low = { "rbxassetid://7048400833", 1.05, 1.8 }, Top = 1.1 },
	Yak9  = { Low = { "rbxassetid://9061990302", 0.95, 1.7 }, Top = 1.12 },
	P40   = { Low = { "rbxassetid://8907185231", 0.95, 1.7 }, Top = 1.08 },
	P51   = { Low = { "rbxassetid://8907185231", 1.05, 1.8 }, Top = 1.15 },
	A6M2  = { Low = { "rbxassetid://7048400833", 1.1, 1.5 }, Top = 1.12 },
	-- radials: Wildcat / Hellcat / Corsair (R-1830, R-2800), the Zeros' Sakae, Ki-43 Ha-25, Ki-84 Homare,
	-- J2M Kasei, I-16 M-62, La-5 ASh-82; in-lines: P-38 twin Allisons, Ki-61 Ha-40, Yak-3 VK-105, Fw 190 D Jumo 213
	F4F   = { Low = { "rbxassetid://7048400833", 1.02, 1.6 }, Top = 1.06 },
	F6F   = { Low = { "rbxassetid://7048400833", 0.95, 1.9 }, Top = 1.02 },
	F4U   = { Low = { "rbxassetid://7048400833", 0.97, 1.9 }, Top = 1.05 },
	P38   = { Low = { "rbxassetid://8907185231", 0.98, 1.9 }, Top = 1.08, Twin = 0.03 },
	A6M2_21 = { Low = { "rbxassetid://7048400833", 1.1, 1.5 }, Top = 1.12 },
	A6M3  = { Low = { "rbxassetid://7048400833", 1.1, 1.5 }, Top = 1.12 },
	A6M5  = { Low = { "rbxassetid://7048400833", 1.08, 1.6 }, Top = 1.12 },
	Ki43  = { Low = { "rbxassetid://7048400833", 1.14, 1.4 }, Top = 1.15 },
	Ki61  = { Low = { "rbxassetid://8907185231", 1.02, 1.6 }, Top = 1.1 },
	Ki84  = { Low = { "rbxassetid://7048400833", 1.04, 1.7 }, Top = 1.1 },
	J2M   = { Low = { "rbxassetid://7048400833", 0.98, 1.8 }, Top = 1.05 },
	J7W1  = { Low = { "rbxassetid://7048400833", 0.95, 1.8 }, Top = 1.08 },     -- (Ha-43 radial, buried, driving the pusher)
	I16   = { Low = { "rbxassetid://9061990302", 1.12, 1.5 }, Top = 1.15 },
	La5   = { Low = { "rbxassetid://7048400833", 1.02, 1.7 }, Top = 1.1 },
	Yak3  = { Low = { "rbxassetid://9061990302", 1.0, 1.6 }, Top = 1.14 },
	Fw190D = { Low = { "rbxassetid://8907185231", 1.02, 1.8 }, Top = 1.1 },
	D520  = { Low = { "rbxassetid://8907185231", 1.06, 1.6 }, Top = 1.12 },   -- Hispano-Suiza 12Y
	-- RAF: the Spitfire's Merlin; the Typhoon's and Tempest's 24-cylinder Napier Sabre (deeper, harsher)
	SpitfireVb = { Low = { "rbxassetid://8907185231", 1.04, 1.7 }, Top = 1.14 },
	Typhoon = { Low = { "rbxassetid://8907185231", 0.9, 1.9 }, Top = 1.0 },
	TempestV = { Low = { "rbxassetid://8907185231", 0.92, 1.9 }, Top = 1.04 },
	HurricaneII = { Low = { "rbxassetid://8907185231", 1.0, 1.7 }, Top = 1.1 },    -- Merlin XX
	Mosquito = { Low = { "rbxassetid://8907185231", 0.98, 1.9 }, Top = 1.1, Twin = 0.03 }, -- two Merlins
	-- the heavy fighters: twin DB 601 / 603s; the Ki-45's and Ki-102's twin Ha-102 / Ha-112 radials
	Bf110 = { Low = { "rbxassetid://8907185231", 0.92, 1.9 }, Top = 1.04, Twin = 0.03 },
	Me410 = { Low = { "rbxassetid://8907185231", 0.9, 1.9 }, Top = 1.02, Twin = 0.03 },
	Ki45  = { Low = { "rbxassetid://7048400833", 1.0, 1.8 }, Top = 1.06, Twin = 0.03 },
	Ki102 = { Low = { "rbxassetid://7048400833", 0.97, 1.9 }, Top = 1.04, Twin = 0.03 },
	-- (Dec 2026) the MiG-3's AM-35A and the Pe-3's M-105s (V-12s); the Beaufighter's Hercules, the Potez's
	-- Gnome-Rhone 14M and the Ki-44's Ha-109 (radials)
	MiG3  = { Low = { "rbxassetid://9061990302", 0.95, 1.8 }, Top = 1.08 },
	Pe3   = { Low = { "rbxassetid://9061990302", 0.92, 1.9 }, Top = 1.04, Twin = 0.03 },
	Beaufighter = { Low = { "rbxassetid://7048400833", 0.9, 2.0 }, Top = 0.98, Twin = 0.03 },
	Potez63 = { Low = { "rbxassetid://7048400833", 1.04, 1.7 }, Top = 1.1, Twin = 0.03 },
	Ki44  = { Low = { "rbxassetid://7048400833", 1.0, 1.8 }, Top = 1.06 },
	-- the H8K "Emily": four Kasei radials
	H8K   = { Low = { "rbxassetid://7048400833", 0.84, 2.0 }, Top = 0.82, Twin = 0.03 },
}
local function engineSound(core, src, speed, v)
	local s = Instance.new("Sound"); s.SoundId = src; s.Looped = true
	s.RollOffMode = Enum.RollOffMode.InverseTapered; s.RollOffMinDistance = 110; s.RollOffMaxDistance = 2600
	own(s, "Aircraft"); s.PlaybackSpeed = speed; s.Volume = v * vol("Aircraft"); s.TimePosition = math.random() * 3
	s.Parent = core; s:Play()
	return s
end
-- the engine's own note on top of the low body, by engine family (all real aero-engine recordings):
--   BigRadial  P&W R-2800 Double Wasp (P-47, Hellcat, Corsair): the deep, lumpy 18-cylinder thunder
--   Radial     14-cylinder radials (R-1830, BMW 801, ASh-82, Kasei, Homare) and the little Sakae / Ha-25 / M-62
--              run higher: a rough, uneven bark
--   Inline     liquid-cooled V-12s (Merlin, Allison, DB 601/605, Jumo 211/213, HS 12Y, Ha-40, VK-105, AM-38):
--              the smooth, even howl
local ENGINE_TOP = {
	BigRadial = { "rbxassetid://109088838105579", 1.5 },
	Radial    = { "rbxassetid://102500712853442", 1.7 },
	Inline    = { "rbxassetid://4690306390", 2.8 },
}
local ENGINE_FAMILY = {
	P47 = "BigRadial", F6F = "BigRadial", F4U = "BigRadial",
	PBY = "Radial", H8K = "Radial", Fw190 = "Radial", La5 = "Radial", J2M = "Radial", J7W1 = "Radial", Ki84 = "Radial", F4F = "Radial",
	A6M2 = "Radial", A6M2_21 = "Radial", A6M3 = "Radial", A6M5 = "Radial", Ki43 = "Radial", I16 = "Radial", R10 = "Radial",
	Bf109 = "Inline", P40 = "Inline", P51 = "Inline", P38 = "Inline", Ki61 = "Inline", Yak3 = "Inline", Yak9 = "Inline",
	Fw190D = "Inline", D520 = "Inline", IL2 = "Inline", Ju87 = "Inline", Fi156 = "Inline",
	SpitfireVb = "Inline", Typhoon = "Inline", TempestV = "Inline", HurricaneII = "Inline", Mosquito = "Inline",
	Bf110 = "Inline", Me410 = "Inline", Ki45 = "Radial", Ki102 = "Radial",
	MiG3 = "Inline", Pe3 = "Inline", Beaufighter = "Radial", Potez63 = "Radial", Ki44 = "Radial",
}
-- flybys: a real recording of a plane going past, started so its loudest moment lands on the closest pass
-- { id, seconds into the clip of the peak, volume }
local PROP_BY = {
	{ "rbxassetid://80358949316079", 3.4, 1.0 },
	{ "rbxassetid://86789153907970", 3.0, 1.6 },
	{ "rbxassetid://107919200212305", 2.0, 2.4 },
	{ "rbxassetid://90999003604342", 2.0, 2.3 },
}
local JET_BY = {
	{ "rbxassetid://99181880134494", 1.1, 1.0 },
	{ "rbxassetid://70747442020509", 0.5, 1.3 },
}
-- every aircraft in the air: doppler on its engine layers and the flyby when it passes close
local flyers = {}
local function trackFlyer(m, core, layers, jet, pitch)
	local set = jet and JET_BY or PROP_BY
	flyers[m] = { Core = core, Layers = layers, By = set[math.random(#set)], Pitch = pitch or 1 }
end
RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam or dt <= 0 then return end
	local cp = cam.CFrame.Position
	local now = os.clock()
	for m, f in flyers do
		if not m.Parent or not f.Core.Parent then flyers[m] = nil; continue end
		local p = f.Core.Position
		if f.Last then
			local vel = (p - f.Last) / dt
			if vel.Magnitude > 2000 then vel = Vector3.zero end   -- (teleported into place)
			f.Vel = f.Vel and f.Vel:Lerp(vel, math.clamp(dt * 8, 0, 1)) or vel
			local rel = p - cp
			local d = rel.Magnitude
			-- doppler: pitch up while it's coming, down as it goes away (sound ~700 studs/s at this scale)
			local vr = d > 1 and -f.Vel:Dot(rel / d) or 0
			local dop = math.clamp(700 / (700 - vr), 0.82, 1.18)
			for _, L in f.Layers do
				if L.S.Parent then L.S.PlaybackSpeed = L.P * (L.K and L.K() or 1) * dop end
			end
			-- flyby: when the closest pass is as far ahead as the clip's peak, and close enough to hear the rush
			local vv = f.Vel:Dot(f.Vel)
			if vv > 3600 and (not f.ByT or now - f.ByT > 8) and not m:GetAttribute("Downed") then
				local tc = -rel:Dot(f.Vel) / vv
				if tc > 0 and tc <= f.By[2] then
					local dmin = (rel + f.Vel * tc).Magnitude
					if dmin < 170 then
						f.ByT = now
						local s = Instance.new("Sound"); s.SoundId = f.By[1]
						s.RollOffMode = Enum.RollOffMode.InverseTapered; s.RollOffMinDistance = 60; s.RollOffMaxDistance = 1200
						own(s, "Aircraft"); s.Volume = f.By[3] * math.clamp(1.15 - dmin / 170, 0.3, 1) * vol("Aircraft")
						s.PlaybackSpeed = f.Pitch * (0.96 + math.random() * 0.08)
						-- (started late enough that the peak still lands on the pass)
						s.TimePosition = math.max(0, f.By[2] - tc)
						s.Parent = f.Core; s:Play()
						Debris:AddItem(s, 12)
					end
				end
			end
		end
		f.Last = p
	end
end)
-- a propeller aircraft's voice: the low body, a twin's second engine and the family's top note. `ctrl` (if
-- given) is the old single engine Sound other code revs by changing its PlaybackSpeed and fades by its Volume;
-- it is kept silent and the real layers follow it.
local function propVoice(m, core, kind, vk, ctrl, ctrlBase)
	local prof = PLANE_ENGINE[kind] or PLANE_ENGINE.P47
	local fam = ENGINE_TOP[ENGINE_FAMILY[kind] or "Radial"]
	local topP = prof.Top * 0.95
	local low = engineSound(core, prof.Low[1], prof.Low[2], prof.Low[3] * vk)
	local eq = Instance.new("EqualizerSoundEffect"); eq.LowGain = 3; eq.MidGain = 0; eq.HighGain = -2; eq.Parent = low
	local top = engineSound(core, fam[1], topP, fam[2] * 0.35 * vk)
	local twin = prof.Twin and engineSound(core, prof.Low[1], prof.Low[2] * (1 + prof.Twin), prof.Low[3] * 0.7 * vk)
	local K = ctrl and function() return ctrl.PlaybackSpeed / ctrlBase end or nil
	local layers = { { S = low, P = prof.Low[2], K = K }, { S = top, P = topP, K = K } }
	if twin then table.insert(layers, { S = twin, P = prof.Low[2] * (1 + prof.Twin), K = K }) end
	if ctrl then
		-- silence the control sound itself; follow its volume (fade-ins / fade-outs)
		local mute = Instance.new("EqualizerSoundEffect"); mute.LowGain = -80; mute.MidGain = -80; mute.HighGain = -80; mute.Parent = ctrl
		local v0 = math.max(ctrl.Volume, 1e-3)
		local tv, lv = top.Volume, low.Volume
		ctrl:GetPropertyChangedSignal("Volume"):Connect(function()
			local r = ctrl.Volume / v0
			top.Volume = tv * r; low.Volume = lv * r
			if twin then twin.Volume = lv * 0.7 * r end
		end)
		ctrl.Destroying:Connect(function() low:Destroy(); top:Destroy(); if twin then twin:Destroy() end end)
	end
	-- the fighters (no control sound: they're not on an attack run) fight up high: there their engines are a
	-- faint drone, and they only get loud as one comes down close (roll-off from 45 studs, not 110)
	if not ctrl then
		for _, s in { low, top, twin } do if s then s.RollOffMinDistance = 45; s.RollOffMaxDistance = 1800 end end
	end
	-- highs fade with range
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if not low.Parent then conn:Disconnect() return end
		local cam = workspace.CurrentCamera
		if cam then eq.HighGain = -2 - math.clamp(((cam.CFrame.Position - core.Position).Magnitude - 160) / 25, 0, 30) end
	end)
	trackFlyer(m, core, layers, false, (ENGINE_FAMILY[kind] == "BigRadial" or prof.Twin) and 0.94 or 1.04)
	return low, top
end
local function plane(role, fac)
	local set = S.Aircraft and (S.Aircraft[fac or faction()] or S.Aircraft.US)
	local src = set and AF:FindFirstChild(set[role])
	local m = src:Clone(); m.Name = "Aircraft"; m:SetAttribute("Type", src.Name)
	local spin = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			if d:GetAttribute("Spin") or d.Name == "PropBlur" then table.insert(spin, d) end
		end
	end
	local core = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local prof = PLANE_ENGINE[src.Name] or PLANE_ENGINE.P47
	local base = role == "Recon" and 1.15 or 1.6
	-- (the spotter circles overhead for a whole minute: its drone sits well under the attack aircraft's)
	local vk = role == "Recon" and 0.5 or 1
	-- (snd is the control the attack runs rev and fade; the plane's real layers follow it - see propVoice)
	local snd = engineSound(core, "rbxassetid://8213083943", base * prof.Top, 1.2 * vk)
	base = snd.PlaybackSpeed
	propVoice(m, core, src.Name, vk, snd, base)
	m.Parent = fxFolder
	return m, core, spin, snd
end
-- ---- stores hung on the aircraft (Support.Stores): bombs, M10 rocket tubes, RS-132 rails, BK 3.7 pods ----
local BOMBS_SRC = SQ:FindFirstChild("Bombs")
local rocketParts      -- (below)
local function cyl(parent, d, len, cf, col, mat)
	-- (a cylinder along the local Z axis)
	local p = piece(parent, Vector3.new(len, d, d), cf * CFrame.Angles(0, math.rad(90), 0), col, mat or Enum.Material.Metal, Enum.PartType.Cylinder)
	p.CastShadow = false
	return p
end
local function bombModel(nat, len)
	local src = BOMBS_SRC and (BOMBS_SRC:FindFirstChild(nat) or BOMBS_SRC:FindFirstChild("US"))
	if not src then return nil end
	local b = src:Clone()
	local ext = b:GetExtentsSize()
	if ext.Z > 0.1 then b:ScaleTo(b:GetScale() * len / ext.Z) end
	for _, q in b:GetDescendants() do if q:IsA("BasePart") then q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false; q.CastShadow = false end end
	return b
end
local OLIVE, STEEL, RLM = Color3.fromRGB(78, 82, 60), Color3.fromRGB(70, 72, 70), Color3.fromRGB(96, 104, 92)
-- an RS-132 / M8 style rocket built round frame cf (nose toward -Z), scale k: returns its parts
local ROCKET_BODY, ROCKET_HEAD = Color3.fromRGB(70, 78, 60), Color3.fromRGB(86, 90, 70)
rocketParts = function(parent, cf, k)
	local out = {}
	table.insert(out, cyl(parent, 0.2 * k, 1.2 * k, cf * CFrame.new(0, 0, 0.25 * k), ROCKET_BODY))                -- motor tube
	table.insert(out, cyl(parent, 0.26 * k, 0.5 * k, cf * CFrame.new(0, 0, -0.55 * k), ROCKET_HEAD))             -- warhead
	table.insert(out, cyl(parent, 0.2 * k, 0.12 * k, cf * CFrame.new(0, 0, -0.86 * k), ROCKET_HEAD))             -- ogive
	table.insert(out, cyl(parent, 0.12 * k, 0.1 * k, cf * CFrame.new(0, 0, -0.97 * k), ROCKET_HEAD))
	table.insert(out, cyl(parent, 0.06 * k, 0.1 * k, cf * CFrame.new(0, 0, -1.05 * k), Color3.fromRGB(150, 130, 70)))  -- fuze
	table.insert(out, cyl(parent, 0.27 * k, 0.05 * k, cf * CFrame.new(0, 0, -0.4 * k), Color3.fromRGB(150, 40, 34)))   -- band
	for f = 0, 3 do
		local fin = piece(parent, Vector3.new(0.03 * k, 0.34 * k, 0.3 * k), cf * CFrame.new(0, 0, 0.72 * k) * CFrame.Angles(0, 0, f * math.pi / 2 + math.pi / 4) * CFrame.new(0, 0.14 * k, 0), ROCKET_BODY, Enum.Material.Metal)
		fin.CastShadow = false
		table.insert(out, fin)
	end
	return out
end
-- returns { [store] = { Model = ..., Parts = {...}, Rockets = {...} } }
local function hangStores(m, planeType, mission)
	local out = {}
	local cf0 = m:GetPivot()
	for _, st in S.StoresFor(planeType, mission) do
		local cf = cf0 * CFrame.new(st.At)
		local rec = { Parts = {}, Rockets = {} }
		out[st] = rec
		if st.Kind == "Bomb" then
			if st.Own then
				-- already on the model: find those parts (near the store's centre, long along Z)
				for _, q in m:GetDescendants() do
					if q:IsA("BasePart") and q.Transparency < 1 then
						local l = cf0:PointToObjectSpace(q.Position) - st.At
						if math.abs(l.X) < 0.5 and math.abs(l.Y) < 0.5 and math.abs(l.Z) < 1.2 and math.max(q.Size.X, q.Size.Y, q.Size.Z) > 2 then
							table.insert(rec.Parts, q)
						end
					end
				end
			else
				local bm = bombModel(st.Nat, st.Len)
				if bm then
					bm:PivotTo(cf); bm.Parent = m; rec.Model = bm
					local ext = bm:GetExtentsSize()
					-- the pylon / rack it hangs from
					local gap = 0.14
					local py = piece(m, Vector3.new(0.14, gap + 0.08, st.Len * 0.42), cf * CFrame.new(0, ext.Y / 2 + gap / 2, 0), STEEL, Enum.Material.Metal)
					py.CastShadow = false
					table.insert(rec.Parts, py)
				end
			end
		elseif st.Kind == "Tube" then
			-- M10: three 10 ft tubes bundled tight in a triangle (a "bazooka" cluster), steel-grey olive, open at
			-- both ends with the M8's nose showing in each mouth; two clamp bands with the sway-brace lugs on top,
			-- hung under the wing from a short pylon
			local TUBE = Color3.fromRGB(96, 100, 84)
			local d = 0.21
			local offs = { Vector3.new(-d / 2, -d * 0.29, 0), Vector3.new(d / 2, -d * 0.29, 0), Vector3.new(0, d * 0.58, 0) }
			for _, o in offs do
				local t = cyl(m, d, st.Len, cf * CFrame.new(o), TUBE, Enum.Material.Metal)
				table.insert(rec.Parts, t)
				-- the open mouths: dark bore at each end, a thin lip
				for _, e in { -1, 1 } do
					table.insert(rec.Parts, cyl(m, d * 0.78, 0.02, cf * CFrame.new(o + Vector3.new(0, 0, e * (st.Len / 2 + 0.005))), Color3.fromRGB(18, 18, 16), Enum.Material.SmoothPlastic))
					table.insert(rec.Parts, cyl(m, d * 1.06, 0.06, cf * CFrame.new(o + Vector3.new(0, 0, e * (st.Len / 2 - 0.03))), Color3.fromRGB(80, 84, 70), Enum.Material.Metal))
				end
				-- the M8 inside, its nose just back from the front mouth
				local rk = cyl(m, d * 0.7, 0.16, cf * CFrame.new(o + Vector3.new(0, 0, -st.Len / 2 + 0.1)), Color3.fromRGB(60, 62, 56), Enum.Material.Metal)
				table.insert(rec.Rockets, rk)
			end
			-- clamp bands round the bundle, each with its lug up to the sway brace
			for _, z in { -st.Len * 0.28, st.Len * 0.22 } do
				table.insert(rec.Parts, cyl(m, d * 2.25, 0.09, cf * CFrame.new(0, 0, z), Color3.fromRGB(62, 64, 58), Enum.Material.Metal))
				table.insert(rec.Parts, piece(m, Vector3.new(0.05, 0.16, 0.12), cf * CFrame.new(0, d * 1.15, z), Color3.fromRGB(62, 64, 58), Enum.Material.Metal))
			end
			-- the pylon strap to the wing and the rear sway brace
			table.insert(rec.Parts, piece(m, Vector3.new(0.06, 0.2, st.Len * 0.55), cf * CFrame.new(0, d * 1.25 + 0.06, -st.Len * 0.03), Color3.fromRGB(70, 72, 66), Enum.Material.Metal))
		elseif st.Kind == "Rail" then
			-- RS-132 on its RO-132 rail: a slim steel rail with the rocket slung under it
			-- the rail beam and its two hangers to the wing
			table.insert(rec.Parts, piece(m, Vector3.new(0.09, 0.07, st.Len), cf * CFrame.new(0, 0.1, 0), STEEL, Enum.Material.Metal))
			for _, z in { -st.Len * 0.3, st.Len * 0.3 } do
				table.insert(rec.Parts, piece(m, Vector3.new(0.05, 0.14, 0.12), cf * CFrame.new(0, 0.2, z), STEEL, Enum.Material.Metal))
			end
			-- the RS-132 slung under it: motor tube, fatter warhead with its fuze, four tail fins
			local rcf = cf * CFrame.new(0, -0.1, 0.05)
			rec.Group = rocketParts(m, rcf, 1)
			for _, q in rec.Group do table.insert(rec.Rockets, q) end
		elseif st.Kind == "Pod" then
			-- BK 3.7 gun pod: a long fairing with the 3.7 cm barrel and its flash hider out the front, the
			-- six-round clip box on the outboard side
			local pod = cyl(m, 0.62, st.Len, cf, RLM, Enum.Material.SmoothPlastic)
			local tail = piece(m, Vector3.new(0.62, 0.62, 0.5), cf * CFrame.new(0, 0, st.Len / 2 + 0.2), RLM, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			local barrel = cyl(m, 0.13, 2.5, cf * CFrame.new(0, 0, -st.Len / 2 - 1.2), STEEL)
			local brake = cyl(m, 0.2, 0.32, cf * CFrame.new(0, 0, -st.Len / 2 - 2.35), STEEL)
			local clip = piece(m, Vector3.new(0.3, 0.42, 0.8), cf * CFrame.new(math.sign(st.At.X) * 0.4, 0.05, -0.2), RLM, Enum.Material.SmoothPlastic)
			local py = piece(m, Vector3.new(0.16, 0.3, st.Len * 0.5), cf * CFrame.new(0, 0.4, 0), STEEL, Enum.Material.Metal)
			for _, q in { pod, tail, barrel, brake, clip, py } do table.insert(rec.Parts, q) end
			rec.Barrel, rec.Brake = barrel, brake
		end
	end
	return out
end
-- where a store's things are in the world right now
local function storeCF(m, st) return m:GetPivot() * CFrame.new(st.At) end
-- ---- the strike chevrons on the ground: a strip of arrowheads pointing down the run, crawling along it, so
-- everyone on the field can see where the plane is about to hit (and which way it's coming) ----
local CHEV_OWN, CHEV_ENEMY = Color3.fromRGB(255, 196, 60), Color3.fromRGB(255, 70, 50)
local function groundY(x, z, fallback)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	local ex = { fxFolder }
	for _, n in { "Squads", "ClientFX", "DamageFX" } do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(ex, p.Character) end end
	rp.FilterDescendantsInstances = ex
	local h = workspace:Raycast(Vector3.new(x, fallback + 60, z), Vector3.new(0, -140, 0), rp)
	return h and h.Position.Y or fallback
end
-- a chevron strip object: :Set(centre, dir, len, width, colour), :Step(t), :Destroy()
chevronStrip = function(parent, n, ground)
	local self = { Arms = {}, N = n }
	local fold = Instance.new("Model"); fold.Name = "Chevrons"; fold.Parent = parent
	for i = 1, n do
		local a1 = piece(fold, Vector3.new(0.55, 0.06, 1), CFrame.new(), CHEV_OWN, Enum.Material.Neon)
		local a2 = piece(fold, Vector3.new(0.55, 0.06, 1), CFrame.new(), CHEV_OWN, Enum.Material.Neon)
		a1.CastShadow = false; a2.CastShadow = false
		self.Arms[i] = { a1, a2 }
	end
	local heights = {}
	function self:Set(c, dir, len, w, col)
		self.C, self.D, self.L, self.W, self.Col = c, dir, len, w, col
		if ground then
			table.clear(heights)
			-- ground height every 3 studs along the strip (the chevrons sit on the terrain, not floating)
			for k = 0, math.ceil(len / 3) do
				local q = c - dir * len / 2 + dir * (k * 3)
				heights[k] = groundY(q.X, q.Z, c.Y)
			end
		end
	end
	function self:Step(t, alpha)
		if not self.C then return end
		local c, dir, len, w = self.C, self.D, self.L, self.W
		local right = dir:Cross(Vector3.yAxis)
		local sp = len / n
		local arm = math.min(w * 0.62, 6)
		local ang = math.rad(38)
		for i, pr in self.Arms do
			-- crawl along the run at ~14 studs/s; each one brightens as it passes the middle of its slot
			local s = ((i - 1) * sp + t * 14) % len
			local q = c - dir * len / 2 + dir * s
			local y = c.Y + 0.14
			if ground then
				local k = s / 3
				local k0 = math.floor(k)
				local h0, h1 = heights[k0] or c.Y, heights[k0 + 1] or heights[k0] or c.Y
				y = h0 + (h1 - h0) * (k - k0) + 0.16
			end
			q = Vector3.new(q.X, y, q.Z)
			local edge = math.min(s, len - s) / (len * 0.12)
			local tr = 1 - (alpha or 1) * math.clamp(edge, 0, 1) * (0.55 + 0.25 * math.sin(t * 7 + i))
			local base = CFrame.lookAt(q, q + dir)
			for side, part in pr do
				local sx = side == 1 and -1 or 1
				-- each arm runs back from the tip at 38 degrees, so together they make an arrowhead pointing down the run
				part.Size = Vector3.new(0.55, 0.06, arm)
				part.CFrame = base * CFrame.Angles(0, sx * ang, 0) * CFrame.new(0, 0, arm / 2)
				part.Color = self.Col; part.Transparency = math.clamp(tr, 0, 1)
			end
		end
	end
	function self:Destroy() fold:Destroy() end
	return self
end
-- shows chevrons along a run for `dur` seconds (fades in, fades out)
local function runChevrons(c, dir, len, w, col, dur)
	local ch = chevronStrip(fxFolder, math.clamp(math.floor(len / 7), 4, 16), true)
	ch:Set(c, dir, len, w, col)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > dur then conn:Disconnect(); ch:Destroy() return end
		ch:Step(t, math.clamp(t / 0.4, 0, 1) * math.clamp((dur - t) / 0.6, 0, 1))
	end)
end
-- fly a plane along a path f(t) -> position for `dur` seconds, oriented like a real aeroplane: nose along the
-- flight path, wings rolled so the lift points where the path is being pulled (plus gravity). So it banks into
-- turns, rolls inverted before pushing into a steep dive (pilots don't bunt: they roll over and pull), and stays
-- canopy-in through a pull-out. Roll rate is limited like real ailerons.
--   opts.G: how much gravity counts (lower = steeper banks for slow fliers) · opts.Roll: roll rate, rad/s
--   opts.Step(t, cf, vel): called every frame (muzzle flashes, engine note...)
local flightVel = setmetatable({}, { __mode = "k" })     -- each aircraft's velocity this frame (for the crash)
local flightSpin = setmetatable({}, { __mode = "k" })
local function fly(m, f, dur, spin, opts)
	opts = opts or {}
	local G, rollRate, h = opts.G or 45, opts.Roll or 4.5, 0.03
	local t0 = os.clock()
	local upv
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		-- shot down: the crash takes it from here (H.PlaneDown)
		if m:GetAttribute("Downed") then conn:Disconnect() return end
		if t > dur or not m.Parent then conn:Disconnect(); if m.Parent then m:Destroy() end return end
		local p, pa, pb = f(t), f(t + h), f(t - h)
		local v = (pa - pb) / (2 * h)
		flightVel[m] = v; flightSpin[m] = spin
		if v.Magnitude < 0.01 then return end
		local fwd = v.Unit
		local lift = (pa - 2 * p + pb) / (h * h) + Vector3.new(0, G, 0)
		local want = lift - fwd * lift:Dot(fwd)
		if not upv then upv = want.Magnitude > 0.5 and want.Unit or Vector3.yAxis end
		local cur = upv - fwd * upv:Dot(fwd)
		cur = cur.Magnitude > 1e-3 and cur.Unit or Vector3.yAxis
		-- opts.Want(t): a roll the pilot makes on purpose (the Stuka's half-roll before it pulls through)
		local forced = opts.Want and opts.Want(t)
		if forced then want = (forced - fwd * forced:Dot(fwd)) * (G * 10) end
		-- with hardly any load on (a straight dive) the pilot just holds his attitude
		if want.Magnitude > G * 0.35 then
			local w = want.Unit
			local ang = math.atan2(cur:Cross(w):Dot(fwd), math.clamp(cur:Dot(w), -1, 1))
			local mx = rollRate * dt
			cur = CFrame.fromAxisAngle(fwd, math.clamp(ang, -mx, mx)):VectorToWorldSpace(cur)
		end
		upv = cur
		local cf = CFrame.lookAt(p, p + fwd, upv)
		m:PivotTo(cf)
		if spin then
			for _, q in spin do
				-- about the prop's hub (SpinHub, in the part's own frame): a 3-bladed prop's box centre isn't its hub
				local c = q.CFrame:PointToWorldSpace(q:GetAttribute("SpinHub") or Vector3.zero)
				q.CFrame = CFrame.new(c) * CFrame.fromAxisAngle(fwd, dt * 40) * CFrame.new(-c) * q.CFrame
			end
		end
		if opts.Step then opts.Step(t, cf, v) end
	end)
end
local function herm(p0, v0, p1, v1, T, t)
	local s = t / T
	local s2, s3 = s * s, s * s * s
	return p0 * (2 * s3 - 3 * s2 + 1) + v0 * (T * (s3 - 2 * s2 + s)) + p1 * (-2 * s3 + 3 * s2) + v1 * (T * (s3 - s2))
end
-- a route of segments { T=, p0, v0, p1, v1 } (positions AND velocities match at every join, so it flies
-- smoothly) or { T=, fn = f(localT) }; returns f(t), total time
local function route(segs)
	local total = 0
	for _, sg in segs do total += sg.T end
	local function at(sg, t) return sg.fn and sg.fn(t) or herm(sg[1], sg[2], sg[3], sg[4], sg.T, t) end
	return function(t)
		if t < 0 then return at(segs[1], t) end
		for _, sg in segs do
			if t <= sg.T then return at(sg, t) end
			t -= sg.T
		end
		local sg = segs[#segs]
		if sg.fn then return sg.fn(sg.T + t) end
		return sg[3] + sg[4] * t
	end, total
end
local function lerp(a, b, t) return a + (b - a) * t end
local function bez(a, b, c, t) return lerp(lerp(a, b, t), lerp(b, c, t), t) end
local function sound(id, pos, v, pitch)
	local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.Transparency = 1; a.Size = Vector3.one * 0.2
	a.CFrame = CFrame.new(pos); a.Parent = fxFolder
	local s = Instance.new("Sound"); own(s, "Explosions"); s.SoundId = id; s.Volume = (v or 1) * vol("Explosions"); s.PlaybackSpeed = pitch or 1
	s.RollOffMinDistance = 20; s.RollOffMaxDistance = 700; s.Parent = a; s:Play()
	Debris:AddItem(a, 8)
end

local H = {}
function H.Recon(flag, dur, id)
	local m, _, spin = plane("Recon")
	if id then m:SetAttribute("AirId", id) end
	-- a wide, slow orbit well above the rooftops (the path is shared with the server: Support.ReconPath)
	fly(m, S.ReconPath(flag, dur), dur, spin, { G = 8 })
end
local function streak(from, to, col, w, len, dur)
	local d = to - from
	local q = piece(fxFolder, Vector3.new(w, w, len), CFrame.lookAt(from, to), col, Enum.Material.Neon)
	q.CastShadow = false
	TweenService:Create(q, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + d.Unit) }):Play()
	Debris:AddItem(q, dur)
	return q
end
local function isEnemy(fac) return fac ~= nil and fac ~= faction() end
-- an aircraft rocket off its tube / rail: motor flame and a smoke trail, straight onto its point
local function airRocket(from, to)
	-- the rocket itself (body, warhead, fins), its motor burning out of the tail, flying straight onto its point
	local m = Instance.new("Model"); m.Name = "Rocket"
	local base = CFrame.lookAt(from, to)
	local parts = rocketParts(m, CFrame.new(), 1.15)
	local flame = piece(m, Vector3.new(0.9, 0.2, 0.2), CFrame.new(0, 0, 1.1) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 170, 70), Enum.Material.Neon, Enum.PartType.Ball)
	flame.Transparency = 0.15; flame.CastShadow = false
	local glow = piece(m, Vector3.one * 0.3, CFrame.new(0, 0, 0.95), Color3.fromRGB(255, 230, 160), Enum.Material.Neon, Enum.PartType.Ball)
	table.insert(parts, flame); table.insert(parts, glow)
	local rel = {}
	for _, q in parts do rel[q] = q.CFrame end
	local light = Instance.new("PointLight"); light.Color = Color3.fromRGB(255, 170, 80); light.Range = 10; light.Brightness = 3; light.Parent = glow
	local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.15, 0); a0.Parent = glow
	local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.15, 0); a1.Parent = glow
	local tr = Instance.new("Trail"); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.9; tr.FaceCamera = true
	tr.Color = ColorSequence.new(Color3.fromRGB(230, 226, 218)); tr.Transparency = NumberSequence.new(0.1, 1)
	tr.WidthScale = NumberSequence.new(1, 5); tr.Parent = glow
	m.Parent = fxFolder
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - t0) / S.ROCKET_T
		if t >= 1 then
			conn:Disconnect()
			tr.Parent = nil
			local hang = piece(fxFolder, Vector3.one * 0.1, CFrame.new(to), Color3.new(), nil); hang.Transparency = 1
			Debris:AddItem(hang, 1)
			m:Destroy()
			return
		end
		local cf = base.Rotation + from:Lerp(to, t)
		cf = cf * CFrame.Angles(0, 0, t * 8)
		for q, r in rel do q.CFrame = cf * r end
		flame.Size = Vector3.new(0.8 + math.random() * 0.5, 0.2, 0.2)
	end)
	sound("rbxassetid://139280587562313", from, 0.9, 1.15 + math.random() * 0.1)
end
-- the bombs let go: each store's bomb falls from where it hangs on the plane, carrying its speed, onto its
-- target (Support.*Drops: the server's blast lands there at the same moment)
local function release(m, stores, drops)
	local gv = Vector3.new(0, -S.BOMB_G, 0)
	sound("rbxassetid://9119720940", m:GetPivot().Position, 0.6, 1.4)
	for _, d in drops do
		local st = d.Store
		local rec = stores[st]
		local cf = storeCF(m, st)
		local R0 = cf.Position
		local T = d.Fall
		local v0 = (d.Target - R0 - gv * (0.5 * T * T)) / T
		local bomb
		if rec and rec.Model then
			bomb = rec.Model; bomb.Parent = fxFolder; rec.Model = nil
		else
			bomb = bombModel(st.Nat or "US", st.Len or 2.4)
			if bomb then bomb:PivotTo(cf); bomb.Parent = fxFolder end
			if rec then for _, q in rec.Parts do if st.Own then q.Transparency = 1 end end end
		end
		if not bomb then
			bomb = piece(fxFolder, Vector3.new(0.6, 0.6, st.Len or 2.4), cf, Color3.fromRGB(50, 52, 46), Enum.Material.Metal)
		end
		local roll = (math.random() - 0.5) * 1.5
		local tb = os.clock()
		-- (it leaves nose-level with the plane and noses over as it picks up the fall)
		local c
		c = RunService.RenderStepped:Connect(function()
			local t = os.clock() - tb
			if t >= T or not bomb.Parent then c:Disconnect(); bomb:Destroy() return end
			local pos = R0 + v0 * t + gv * (0.5 * t * t)
			local fwd = (v0 + gv * t).Unit
			local nose = cf.LookVector:Lerp(fwd, math.clamp(t / 0.5, 0, 1))
			local bcf = CFrame.lookAt(pos, pos + nose) * CFrame.Angles(0, 0, t * roll)
			if bomb:IsA("Model") then bomb:PivotTo(bcf) else bomb.CFrame = bcf end
		end)
	end
end
-- the gun run (Strafe), and the ground pound flown the same way (mission "Pound": rockets with the guns, bombs
-- at the bottom). Numbers in Support.Attack; the server fires the same rounds from the same places.
local function gunRun(p, dir, len, fac, mission, id)
	local ptype = S.AttackType(fac or faction())
	local st = S.AttackPlan(fac or faction())[mission]
	local m, core, spin, eng = plane("Attack", fac)
	if id then m:SetAttribute("AirId", id) end
	local stores = hangStores(m, ptype, mission)
	local a, b = p - dir * len / 2, p + dir * len / 2
	-- the path is shared with the server (Support.StrafePath): an enemy plane's id seeds it, so the AA guns
	-- shoot at the plane you see
	local f, total, t1, t2 = S.StrafePath(st, p, dir, len, id and Random.new(tonumber(id) or 1) or nil)
	-- the strip lights up with chevrons from the call until the last round / bomb is down
	-- (the chevrons mark the strip while you aim it; once it's called in the plane says the rest)
	-- the wing guns: one continuous ripping burst for the length of the run (not cannon reports); the bullets'
	-- cracks and impacts come from the server's rounds (CombatFX AirRound). They stop dead when the run ends.
	local guns
	if core and (st.Rounds or 0) > 0 then
		guns = Instance.new("Sound"); own(guns, "Bullets"); guns.SoundId = "rbxassetid://9116358356"; guns.Looped = true
		own(guns, "Bullets"); guns.Volume = 1.6 * vol("Bullets"); guns.PlaybackSpeed = 1.45; guns.RollOffMinDistance = 50; guns.RollOffMaxDistance = 700; guns.Parent = core
	end
	local gunsOn = false
	local nextFlash = 0
	fly(m, f, total, spin, { Roll = 5, Step = function(t, cf)
		local firing = t >= t1 and t <= t2
		if guns and firing ~= gunsOn then
			gunsOn = firing
			if firing then guns.Volume = 1.6 * vol("Bullets"); guns:Play() else guns:Stop() end
		end
		-- wing guns hammering: flashes at both wings while the burst lasts
		if guns and firing and t >= nextFlash then
			nextFlash = t + 0.05
			for _, sx in { -1, 1 } do
				local fl = piece(fxFolder, Vector3.new(0.8, 0.8, 1.6), cf * CFrame.new(sx * st.Span * 0.6, -0.2, -1.8), Color3.fromRGB(255, 214, 120), Enum.Material.Neon, Enum.PartType.Ball)
				fl.CastShadow = false; fl.Transparency = 0.15
				Debris:AddItem(fl, 0.04)
			end
		end
		-- the engine note: climbs as it dives in, sags while the guns fire and it hauls up
		if eng then
			local k = t < t1 and t / t1 or (t < t2 and 1 - 0.3 * (t - t1) / st.Fire or 0.7 - math.min((t - t2) / 2, 1) * 0.5)
			eng.PlaybackSpeed = 1.5 + 0.35 * k
		end
	end })
	-- rockets off the tubes / rails in pairs as the run opens, together with the guns
	for r = 1, st.Rockets or 0 do
		task.delay(t1 + S.RocketDelay(r), function()
			if not m.Parent or m:GetAttribute("Downed") then return end
			local mount = S.RocketMount(ptype, mission, r)
			local from = mount and (m:GetPivot() * CFrame.new(mount)).Position
				or (m:GetPivot() * CFrame.new(((r % 2 == 0) and 1 or -1) * st.Span * 0.4, -0.5, -1)).Position
			-- the rocket that was in that tube / on that rail is gone
			if mount then
				local best, bd
				for _, rec in stores do
					for _, q in rec.Rockets do
						if q.Transparency < 1 then
							local d = (q.Position - from).Magnitude
							if not bd or d < bd then best, bd = q, d end
						end
					end
				end
				if best and bd < 2.5 then
					-- (an RS-132 is several parts: the whole rocket goes)
					for _, rec in stores do
						if rec.Group and table.find(rec.Group, best) then for _, q in rec.Group do q.Transparency = 1 end end
					end
					best.Transparency = 1
				end
			end
			airRocket(from, S.RocketPoint(st, a, b, dir, r))
		end)
	end
	-- ground pound: the bombs go as the guns stop
	if mission == "Pound" then
		local drops = S.PoundDrops(ptype, st, a, b, dir)
		if #drops > 0 then
			task.delay(t2, function() if m.Parent and not m:GetAttribute("Downed") then release(m, stores, drops) end end)
		end
	end
	return m
end
function H.Strafe(p, dir, len, fac, id) gunRun(p, dir, len, fac, "Strafe", id) end
-- Ju 87 G "Kanonenvogel": the strafing approach, but the two BK 3.7 pods firing single heavy rounds in turn
local function cannonRun(p, dir, len, fac, id)
	local ptype = S.AttackType(fac or faction())
	local st = S.AttackPlan(fac or faction()).Pound
	local m, core, spin, eng = plane("Attack", fac)
	if id then m:SetAttribute("AirId", id) end
	local stores = hangStores(m, ptype, "Pound")
	-- in from straight behind the line, already in a shallow dive (the G hunted from height, nose down);
	-- the path is shared with the server (Support.CannonPath)
	local f, total, T0 = S.CannonPath(st, p, dir, len, id and Random.new(tonumber(id) or 1) or nil)
	-- (the chevrons mark the strip while you aim it; once it's called in the plane says the rest)
	local n = st.Cannon or 12
	for i = 1, n do
		task.delay(T0 + (i - 1) / (n - 1) * st.Fire, function()
			if not m.Parent or m:GetAttribute("Downed") then return end
			-- left and right pods in turn: a flash out of the flash hider, the barrel kicks back
			local sx = (i % 2 == 0) and 1 or -1
			for stv, rec in stores do
				if rec.Barrel and math.sign(stv.At.X) == sx then
					local cf = m:GetPivot() * CFrame.new(stv.At) * CFrame.new(0, 0, -stv.Len / 2 - 2.6)
					local fl = piece(fxFolder, Vector3.new(1.1, 1.1, 2.2), cf * CFrame.new(0, 0, -0.9), Color3.fromRGB(255, 210, 120), Enum.Material.Neon, Enum.PartType.Ball)
					fl.CastShadow = false; fl.Transparency = 0.1
					Debris:AddItem(fl, 0.06)
					sound("rbxassetid://18304900323", cf.Position, 1.6, 1.05 + math.random() * 0.06)
				end
			end
		end)
	end
	fly(m, f, total, spin, { Roll = 2.4, G = 50, Step = function(t)
		if eng then eng.PlaybackSpeed = 1.55 + 0.25 * math.clamp(t / T0, 0, 1) * (t < T0 + st.Fire and 1 or 0.6) end
	end })
end
function H.Pound(p, dir, len, fac, _target, id)
	local st = S.AttackPlan(fac or faction()).Pound
	if st and st.Cannon then cannonRun(p, dir, len, fac, id) else gunRun(p, dir, len, fac, "Pound", id) end
end
-- dive bomb (numbers in Support.Attack / Support.BombGeom; the server's impacts land when these bombs do)
function H.Bomb(p, dir, fac, id)
	local ptype = S.AttackType(fac or faction())
	local bp = S.AttackPlan(fac or faction()).Bomb
	local m, core, spin, eng = plane("Attack", fac)
	if id then m:SetAttribute("AirId", id) end
	-- the whole load hangs under it on the way in
	local stores = hangStores(m, ptype, "Bomb")
	local up = Vector3.yAxis
	-- Stuka: level in at height on the target's bearing, half-roll and pull through into a near-vertical dive,
	-- brakes out, release low, the automatic pull-out; a fighter-bomber: a wingover into the dive. The path is
	-- shared with the server (Support.BombPath) so the AA guns shoot at the plane you see.
	local f, total, g = S.BombPath(bp, p, dir, id and Random.new(tonumber(id) or 1) or nil)
	local tDive = g.Release - g.DiveT
	local rollAt = bp.Approach - 1.3
	-- the target: chevrons converging on the spot along the dive's heading until the bombs are down
	-- (the chevrons mark the strip while you aim it; once it's called in the plane says the rest)
	-- (a heavy dive bomber rolls slowly: ~2 rad/s, not a fighter's flick)
	fly(m, f, total, spin, { Roll = 2.2, G = 55, Want = bp.Style == "Vertical" and function(t)
		if t > rollAt and t < bp.Approach + 0.25 then return -up end
		return nil
	end or nil, Step = function(t)
		-- a fighter-bomber's engine winds up in the dive; the Stuka's brakes hold its speed (the siren does the screaming)
		if eng and not bp.Siren then eng.PlaybackSpeed = 1.6 + 0.4 * math.clamp((t - tDive) / g.DiveT, 0, 1) * (t < g.Release + 1 and 1 or 0.4) end
	end })
	-- the Stuka's Jericho trumpet: winds up as it tips into the dive, howls on the way down, dies away after the pull-out
	if bp.Siren and core then
		local siren = Instance.new("Sound"); own(siren, "Aircraft"); siren.SoundId = "rbxassetid://3977131226"; siren.Looped = true
		siren.Volume = 0; siren.PlaybackSpeed = 0.85; siren.RollOffMinDistance = 60; siren.RollOffMaxDistance = 900
		siren.Parent = core
		task.delay(tDive - 0.5, function()
			if not siren.Parent then return end
			siren:Play()
			own(siren, "Aircraft"); TweenService:Create(siren, TweenInfo.new(0.7), { Volume = 2 * vol("Aircraft") }):Play()
			TweenService:Create(siren, TweenInfo.new(g.DiveT + 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { PlaybackSpeed = 1.15 }):Play()
		end)
		task.delay(g.Release + 0.3, function()
			if not siren.Parent then return end
			TweenService:Create(siren, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Volume = 0, PlaybackSpeed = 0.8 }):Play()
		end)
	end
	-- release: every bomb it carries falls away from its own rack onto the server's impact points
	task.delay(g.Release, function()
		if not m.Parent or m:GetAttribute("Downed") then return end
		release(m, stores, S.BombDrops(ptype, bp, p, dir))
	end)
	-- the rear gunner hoses the target as they pull away
	if bp.Gunner then
		task.delay(g.Release + 0.8, function()
			for _ = 1, 9 do
				if not m.Parent or m:GetAttribute("Downed") then return end
				local from = (m:GetPivot() * CFrame.new(0, 0.8, 2.4)).Position
				streak(from, p + Vector3.new(math.random(-9, 9), 0, math.random(-9, 9)), Tracers.Color(fac or faction(), 7.92), 0.12, 3, 0.35)
				task.wait(0.11)
			end
		end)
	end
end
-- carpet bombing: the formation droning over at height, bomb bays open, sticks of bombs tumbling out onto
-- the strip (the server's blasts land when and where these do: Support.CarpetPlan)
local BOMBS = SQ:FindFirstChild("Bombs")
-- each nation's bombers sound like themselves, and you hear them long before they're overhead:
--   US radials: a deep, smooth, steady four-engine drone (the B-29 deeper still)
--   German twins: the famous unsynchronised "vrooom-vrooom" throb (their engines were run out of step;
--     two layers a few % apart beat against each other, plus a slow swell)
--   Ar 234: the thin rising whine and roar of the Jumo 004 jets
--   Soviet: rougher, lower, uneven radials
local ENGINE = {
	US      = { Layers = { { "rbxassetid://7048400833", 1.0, 2.6 }, { "rbxassetid://109088838105579", 0.72, 1.2 } }, Throb = 0, Rate = 0 },
	Germany = { Layers = { { "rbxassetid://8907185231", 0.62, 1.9 }, { "rbxassetid://8907185231", 0.655, 1.9 } }, Throb = 0.5, Rate = 1.7 },
	Jet     = { Layers = { { "rbxassetid://82496091617037", 0.85, 2.4 }, { "rbxassetid://140491345824898", 1.15, 1.1 } }, Throb = 0, Rate = 0 },
	USSR    = { Layers = { { "rbxassetid://9061990302", 0.55, 2.0 }, { "rbxassetid://6476278928", 0.8, 1.4 } }, Throb = 0.18, Rate = 3.1 },
	-- Japanese radials (Kasei, Homare): a lighter, busier drone than the American four-engine bombers
	Japan   = { Layers = { { "rbxassetid://7048400833", 1.06, 2.4 }, { "rbxassetid://102500712853442", 0.86, 1.6 } }, Throb = 0.08, Rate = 2.2 },
	-- the Lancaster's four Merlins: the smooth V-12 howl over a deep drone
	UK      = { Layers = { { "rbxassetid://8907185231", 0.7, 2.2 }, { "rbxassetid://4690306390", 0.78, 1.5 } }, Throb = 0.05, Rate = 1.4 },
}
local PITCH = { B25 = 1.08, B17 = 0.96, B29 = 0.84, Ju88 = 1.0, He111 = 0.94, Ar234 = 1.0, Pe2 = 1.05, Pe8 = 0.95, G4M = 1.06, G5N = 0.92, G8N = 0.9, G10N = 0.74, Lancaster = 0.97 }
-- sets up the engine sound on a bomber; returns step(t, cf, v) to call every frame (distance filtering, the
-- doppler shift as it passes overhead, the throb, and fading in / out at the ends of the run)
local function bomberEngines(core, planeName, k, dur)
	local nation = S.BomberNation[planeName] or "US"
	local prof = planeName == "Ar234" and ENGINE.Jet or ENGINE[nation] or ENGINE.US
	local layers = {}
	local detune = 1 + (k - 2) * 0.012
	for _, L in prof.Layers do
		local snd = Instance.new("Sound"); own(snd, "Aircraft"); snd.SoundId = L[1]; snd.Looped = true
		snd.RollOffMode = Enum.RollOffMode.InverseTapered
		snd.RollOffMinDistance = 140; snd.RollOffMaxDistance = 4500
		local eq = Instance.new("EqualizerSoundEffect"); eq.LowGain = 2; eq.MidGain = 0; eq.HighGain = 0; eq.Parent = snd
		snd.Volume = 0; snd.TimePosition = math.random() * 3
		snd.Parent = core; snd:Play()
		table.insert(layers, { S = snd, EQ = eq, Base = L[2] * (PITCH[planeName] or 1) * detune, Vol = L[3] })
	end
	local phase = math.random() * 6
	return function(t, cf, v)
		local cam = workspace.CurrentCamera
		if not cam then return end
		local toCam = cam.CFrame.Position - cf.Position
		local d = toCam.Magnitude
		-- far away you hear only the low rumble; the highs come in as it closes
		local hi = -math.clamp((d - 160) / 22, 0, 38)
		local mid = -math.clamp((d - 350) / 70, 0, 14)
		-- doppler: pitch up while it's coming, down as it goes away
		local vr = d > 1 and v:Dot(toCam / d) or 0
		local dop = math.clamp(700 / (700 - vr), 0.85, 1.15)
		local fade = math.clamp(t / 2.5, 0, 1) * math.clamp((dur - t) / 2.5, 0, 1)
		local throb = 1 - prof.Throb * (0.5 + 0.5 * math.sin(t * prof.Rate * math.pi * 2 + phase))
		local vm = vol("Aircraft")
		for _, L in layers do
			L.S.PlaybackSpeed = L.Base * dop
			L.S.Volume = L.Vol * vm * fade * throb
			L.EQ.HighGain = hi; L.EQ.MidGain = mid
		end
	end
end
function H.Carpet(p, dir, len, seed, planeName, kind, id)
	local src = AF:FindFirstChild(planeName or "") or AF:FindFirstChild("B17")
	if not src then return end
	planeName = src.Name
	local plan = S.CarpetPlan(p, dir, len, seed, planeName, kind)
	local C = S.CARPET
	-- the nation's bombs (the Blitz carried the big SC 500)
	local nation = S.BomberNation[planeName] or "US"
	local bombSrc = BOMBS and (BOMBS:FindFirstChild(nation) or BOMBS:FindFirstChild("US"))
	-- light raid: small bombs; heavy raid: great fat ones
	local bombScale = plan.Scale or 1.15
	local planes = {}
	for k = 1, plan.Planes or C.Planes do
		local m = src:Clone(); m.Name = "Bomber"; m:SetAttribute("Kind", planeName)
		if id then m:SetAttribute("AirId", id .. "_" .. k) end
		local spin = {}
		-- powered turrets (the Lancaster's FN nose, mid-upper and rear turrets): the gunners traverse slowly,
		-- searching the sky either side of the formation
		local tur = {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
				if d:GetAttribute("Spin") then table.insert(spin, d) end
				local tk = d:GetAttribute("Turret")
				if tk then tur[tk] = tur[tk] or {}; table.insert(tur[tk], d) end
			end
		end
		local core = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
		m.Parent = fxFolder
		planes[k] = m
		local step = bomberEngines(core, planeName, k, plan.Total)
		if next(tur) and core then
			local eng, cur, phase = step, {}, math.random() * 6
			step = function(t, cf, v)
				if eng then eng(t, cf, v) end
				local ccf = core.CFrame
				for tk, list in tur do
					local hub = m:GetAttribute("TurretHub" .. tk)
					if hub then
						local sw = math.rad(m:GetAttribute("TurretSweep" .. tk) or 40)
						local want = sw * math.sin(t * (0.35 + tk * 0.07) + phase + tk * 1.9)
						local d = want - (cur[tk] or 0); cur[tk] = want
						local h = ccf:PointToWorldSpace(hub)
						local rot = CFrame.new(h) * CFrame.fromAxisAngle(ccf.UpVector, d) * CFrame.new(-h)
						for _, q in list do q.CFrame = rot * q.CFrame end
					end
				end
			end
		end
		fly(m, function(t) return S.CarpetPlane(plan, dir, k, t) end, plan.Total, spin, { G = 4, Roll = 1, Step = step })
	end
	local gv = Vector3.new(0, -S.BOMB_G, 0)
	for _, d in plan.Drops do
		task.delay(math.max(0, d.Release), function()
			local m = planes[d.Plane]
			if not (m and m.Parent) or m:GetAttribute("Downed") then return end
			local R0 = (m:GetPivot() * CFrame.new((math.random() - 0.5) * 1.2, -2.2, 0)).Position
			local T = d.Fall or plan.Fall
			local v0 = (d.Target - R0 - gv * (0.5 * T * T)) / T
			local bomb
			if bombSrc then
				bomb = bombSrc:Clone()
				if bombScale ~= 1 then bomb:ScaleTo(bombScale) end
				bomb:PivotTo(CFrame.lookAt(R0, R0 + v0))
				bomb.Parent = fxFolder
			else
				bomb = piece(fxFolder, Vector3.new(0.7, 0.7, 2), CFrame.lookAt(R0, R0 + v0), Color3.fromRGB(48, 50, 44), Enum.Material.Metal)
				bomb.CastShadow = false
			end
			-- a little tumble-free wobble as the fins bite, and a slow roll
			local wob, roll = math.random() * 6, (math.random() - 0.5) * 2
			local tb = os.clock()
			local c
			c = RunService.RenderStepped:Connect(function()
				local t = os.clock() - tb
				if t >= T or not bomb.Parent then c:Disconnect(); bomb:Destroy() return end
				local pos = R0 + v0 * t + gv * (0.5 * t * t)
				local cf = CFrame.lookAt(pos, pos + v0 + gv * t) * CFrame.Angles(math.sin(t * 9 + wob) * 0.04 * (1 - t / T), 0, t * roll)
				if bomb:IsA("Model") then bomb:PivotTo(cf) else bomb.CFrame = cf end
			end)
		end)
	end
	-- the whistle of the sticks coming down (Project Z's giants: a deeper, longer howl)
	task.delay(C.Lead - 1.2, function() sound("rbxassetid://9119720940", p + Vector3.new(0, 30, 0), 1.4, (plan.Kind == "Z" or plan.Kind == "Tallboy") and 0.36 or 0.55) end)
end
-- Kamikaze: the Zero comes in high along the run, rolls into a steep dive and flies straight into the spot,
-- the bomb still on its belly (the server's blast goes off as it hits: Support.KamikazePath)
function H.Kamikaze(p, dir, fac, id)
	local ptype = S.AttackType(fac or faction())
	local st = S.AttackPlan(fac or faction()).Pound
	local m, core, spin, eng = plane("Attack", fac)
	if id then m:SetAttribute("AirId", id) end
	hangStores(m, ptype, "Pound")
	local f, total = S.KamikazePath(st, p, dir, id and Random.new(tonumber(id) or 1) or nil)
	local diveFrom = st.Approach
	fly(m, f, total, spin, { Roll = 4.5, G = 40, Step = function(t)
		-- the engine screams harder and harder down the dive
		if eng then eng.PlaybackSpeed = 1.5 + 0.55 * math.clamp((t - diveFrom) / math.max(0.1, total - diveFrom), 0, 1) end
	end })
	-- it never pulls out: gone in the blast
	task.delay(total, function() if m.Parent then m:Destroy() end end)
end
function H.Barrage(p, R)
	-- the battery, far behind our lines: a ripple of reports
	local cam = workspace.CurrentCamera.CFrame.Position
	for k = 0, 3 do task.delay(k * 0.25, function() sound("rbxassetid://18304900722", cam + Vector3.new(0, 20, 120), 0.9, 0.7 + math.random() * 0.1) end) end
end
-- a howitzer round from a self-propelled gun: leaves the muzzle, climbs on a high arc, drops onto the target
-- (from, to: muzzle and impact point; T: time of flight, matching the server's impact)
function H.ArtyShell(from, to, T, cal)
	local d = flat(to - from).Magnitude
	local H0 = math.max(18, d * 0.38)            -- apex height above the higher end
	local top = math.max(from.Y, to.Y) + H0
	-- ballistic: y(t) a parabola through from.Y (t=0), top (t=tA) and to.Y (t=1); x/z straight
	local a1, a2 = math.sqrt(top - from.Y), math.sqrt(top - to.Y)
	local tA = a1 / (a1 + a2)
	local function at(s)
		local xz = Vector3.new(from.X, 0, from.Z):Lerp(Vector3.new(to.X, 0, to.Z), s)
		local y = top - (top - (s < tA and from.Y or to.Y)) * ((s - tA) / (s < tA and tA or (1 - tA))) ^ 2
		return Vector3.new(xz.X, y, xz.Z)
	end
	local size = math.clamp((cal or 105) / 105, 0.6, 1.6)
	local shell = piece(fxFolder, Vector3.new(0.45, 0.45, 1.3) * size, CFrame.new(from), Color3.fromRGB(255, 200, 120), Enum.Material.Neon)
	shell.CastShadow = false
	local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.12, 0.5); a0.Parent = shell
	local a1t = Instance.new("Attachment"); a1t.Position = Vector3.new(0, -0.12, 0.5); a1t.Parent = shell
	local tr = Instance.new("Trail"); tr.Attachment0 = a0; tr.Attachment1 = a1t; tr.Lifetime = 0.9; tr.FaceCamera = true; tr.LightEmission = 0.6
	tr.Color = ColorSequence.new(Color3.fromRGB(255, 220, 160), Color3.fromRGB(200, 196, 188))
	tr.Transparency = NumberSequence.new(0.1, 1); tr.WidthScale = NumberSequence.new(1, 3); tr.Parent = shell
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local s = (os.clock() - t0) / T
		if s >= 1 or not shell.Parent then conn:Disconnect(); shell:Destroy() return end
		local p, q = at(s), at(math.min(1, s + 0.01))
		if (q - p).Magnitude > 1e-3 then shell.CFrame = CFrame.lookAt(p, q) else shell.CFrame = CFrame.new(p) end
	end)
end
-- a rocket off the launcher rails (BM-13 Katyusha, Nebelwerfer, Calliope): a fin-stabilised rocket on a flatter
-- arc, its motor burning hot out of the tail for the first part of the flight and leaving a thick smoke trail,
-- then coasting the rest of the way. Same flight time and impact point as the server's.
function H.Rocket(from, to, T, cal, src, launch)
	local d = flat(to - from).Magnitude
	local top = math.max(from.Y, to.Y) + math.max(8, d * 0.2)
	local a1, a2 = math.sqrt(math.max(top - from.Y, 0.01)), math.sqrt(math.max(top - to.Y, 0.01))
	local tA = a1 / (a1 + a2)
	local function at(s)
		local xz = Vector3.new(from.X, 0, from.Z):Lerp(Vector3.new(to.X, 0, to.Z), s)
		local y = top - (top - (s < tA and from.Y or to.Y)) * ((s - tA) / (s < tA and tA or (1 - tA))) ^ 2
		return Vector3.new(xz.X, y, xz.Z)
	end
	-- (a rack that is laid like a gun - the Calliope's - sends the rocket off along its tubes: the path leaves `from`
	--  along `launch` and comes down on the same point at the same time; 17 Dec 2026)
	if typeof(launch) == "Vector3" and launch.Magnitude > 0.1 and d > 1 then
		local u = launch.Unit
		local hz = Vector3.new(u.X, 0, u.Z).Magnitude
		local cp = from + u * (d * 0.5 / math.max(hz, 0.25))
		at = function(s)
			local r = 1 - s
			return from * (r * r) + cp * (2 * r * s) + to * (s * s)
		end
	end
	local k = math.clamp((cal or 132) / 132, 0.6, 1.5)
	-- (the launcher's own rocket - the one that just left the rail / tube: its length sets the flying one's size)
	local srcLen
	if src and src:IsA("BasePart") then
		local sz = src.Size
		srcLen = math.max(sz.X, sz.Y, sz.Z)
		k = math.clamp(srcLen / 2.6, 0.3, 1.5)
	end
	local m = Instance.new("Model"); m.Name = "Rocket"
	-- body (the rocket's long axis is -Z: nose forward)
	local body = piece(m, Vector3.new(0.34, 0.34, 2.4) * k, CFrame.new(), Color3.fromRGB(70, 74, 62), Enum.Material.Metal)
	local msh = Instance.new("SpecialMesh"); msh.MeshType = Enum.MeshType.Cylinder; msh.Parent = body
	body.CFrame = CFrame.Angles(0, math.rad(90), 0)        -- (cylinder axis is X)
	local nose = piece(m, Vector3.new(0.34, 0.34, 0.5) * k, CFrame.new(0, 0, -1.4 * k), Color3.fromRGB(110, 104, 84), Enum.Material.Metal)
	local nm = Instance.new("SpecialMesh"); nm.MeshType = Enum.MeshType.Sphere; nm.Scale = Vector3.new(1, 1, 1.4); nm.Parent = nose
	local band = piece(m, Vector3.new(0.38, 0.38, 0.14) * k, CFrame.new(0, 0, -0.6 * k), Color3.fromRGB(150, 40, 34), Enum.Material.SmoothPlastic)
	local bm2 = Instance.new("SpecialMesh"); bm2.MeshType = Enum.MeshType.Cylinder; bm2.Parent = band; band.CFrame = CFrame.new(0, 0, -0.6 * k) * CFrame.Angles(0, math.rad(90), 0)
	for f = 0, 3 do
		piece(m, Vector3.new(0.05, 0.7, 0.55) * k, CFrame.Angles(0, 0, f * math.pi / 2) * CFrame.new(0, 0.28 * k, 1.0 * k), Color3.fromRGB(60, 62, 54), Enum.Material.Metal)
	end
	-- the real rocket off the launcher in place of the stock one (its mesh and paint), long axis down -Z
	if srcLen then
		local c = src:Clone()
		for _, q in c:GetChildren() do if not (q:IsA("SpecialMesh") or q:IsA("SurfaceAppearance") or q:IsA("Decal") or q:IsA("Texture")) then q:Destroy() end end
		c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.Massless = true
		c.Transparency = 0; c.LocalTransparencyModifier = 0; c.CastShadow = false
		-- (which of its axes is the long one, and which end is the nose: the end further from the launcher's back)
		local sz = c.Size
		local axis = (sz.X >= sz.Y and sz.X >= sz.Z) and Vector3.xAxis or ((sz.Y >= sz.Z) and Vector3.yAxis or Vector3.zAxis)
		local worldAxis = src.CFrame:VectorToWorldSpace(axis)
		local flightDir = (to - from)
		flightDir = Vector3.new(flightDir.X, 0, flightDir.Z).Magnitude > 0.01 and Vector3.new(flightDir.X, 0, flightDir.Z).Unit or worldAxis
		local sign = (Vector3.new(worldAxis.X, 0, worldAxis.Z):Dot(flightDir) >= 0) and 1 or -1
		-- rotation taking the rocket's nose axis (sign*axis, part space) onto -Z
		local noseLocal = axis * sign
		local rel = CFrame.lookAt(Vector3.zero, noseLocal):Inverse()
		c.CFrame = rel
		c.Parent = m
		for _, q in m:GetChildren() do
			if q:IsA("BasePart") and q ~= c then q:Destroy() end
		end
		body = c
	end
	-- the motor: nozzle glow, a flame cone, light, fire and smoke from the tail
	local nozzle = piece(m, Vector3.new(0.26, 0.26, 0.12) * k, CFrame.new(0, 0, 1.25 * k), Color3.fromRGB(255, 190, 90), Enum.Material.Neon)
	local flame = piece(m, Vector3.new(0.3, 0.3, 1.4) * k, CFrame.new(0, 0, 1.95 * k), Color3.fromRGB(255, 150, 50), Enum.Material.Neon)
	flame.Transparency = 0.25; flame.CastShadow = false
	local fm = Instance.new("SpecialMesh"); fm.MeshType = Enum.MeshType.Sphere; fm.Parent = flame
	local tail = Instance.new("Attachment"); tail.Position = Vector3.new(0, 0, 1.3 * k); tail.Parent = body.Parent and nozzle or nozzle
	local light = Instance.new("PointLight"); light.Color = Color3.fromRGB(255, 170, 80); light.Brightness = 4; light.Range = 14; light.Parent = nozzle
	local fire = Instance.new("ParticleEmitter"); fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), Color3.fromRGB(255, 110, 40)); fire.LightEmission = 1
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * k), NumberSequenceKeypoint.new(1, 0.1) })
	fire.Transparency = NumberSequence.new(0.1, 1); fire.Lifetime = NumberRange.new(0.08, 0.16); fire.Rate = 90; fire.Speed = NumberRange.new(4, 8)
	fire.EmissionDirection = Enum.NormalId.Back; fire.SpreadAngle = Vector2.new(6, 6); fire.Parent = nozzle
	local smoke = Instance.new("ParticleEmitter"); smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(215, 210, 200), Color3.fromRGB(150, 146, 140))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7 * k), NumberSequenceKeypoint.new(1, 3.2 * k) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(1.6, 2.6); smoke.Rate = 70; smoke.Speed = NumberRange.new(0.5, 1.5)
	smoke.RotSpeed = NumberRange.new(-40, 40); smoke.Rotation = NumberRange.new(0, 360); smoke.Drag = 1.5
	smoke.EmissionDirection = Enum.NormalId.Back; smoke.SpreadAngle = Vector2.new(12, 12); smoke.Parent = nozzle
	m.PrimaryPart = body
	-- (pieces were laid out around the origin facing -Z; keep their offsets from a reference frame)
	local ref = {}
	for _, q in m:GetChildren() do if q:IsA("BasePart") then ref[q] = q.CFrame end end
	m.Parent = fxFolder
	-- launch sound + a whoosh that follows the rocket
	sound("rbxassetid://139048208305901", from, 1.1, 0.9 + math.random() * 0.15)
	local whoosh = Instance.new("Sound"); whoosh.SoundId = "rbxassetid://9119720940"; whoosh.Looped = true; own(whoosh, "Aircraft"); whoosh.Volume = 0.7 * vol("Aircraft")
	whoosh.RollOffMinDistance = 15; whoosh.RollOffMaxDistance = 300; whoosh.Parent = nozzle; whoosh:Play()
	local burn = T * 0.55
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local s = t / T
		if s >= 1 or not m.Parent then
			conn:Disconnect()
			-- leave the smoke hanging where it was laid: detach the trail emitter and let it die out
			if m.Parent then
				local hang = piece(fxFolder, Vector3.one * 0.1, nozzle.CFrame, Color3.new(), nil); hang.Transparency = 1
				smoke.Enabled = false; smoke.Parent = hang; Debris:AddItem(hang, 3)
				m:Destroy()
			end
			return
		end
		local p, q = at(s), at(math.min(1, s + 0.01))
		local cf = (q - p).Magnitude > 1e-3 and CFrame.lookAt(p, q) or CFrame.new(p)
		cf = cf * CFrame.Angles(0, 0, t * 9)        -- fin spin
		for part, rel in ref do part.CFrame = cf * rel end
		-- motor burn-out: the flame and light die, the smoke thins to nothing, it coasts in
		if t > burn and flame.Transparency < 1 then
			flame.Transparency = 1; nozzle.Color = Color3.fromRGB(90, 60, 40); light.Enabled = false; fire.Enabled = false
			smoke.Rate = 12; whoosh.Volume = 0.35 * vol("Aircraft")
		elseif t <= burn then
			flame.Size = Vector3.new(0.3, 0.3, (1.2 + math.random() * 0.5)) * k
		end
	end)
end
-- the Karl-Geraet: one deep, far-off report from behind the lines
function H.KarlFire(p)
	local cam = workspace.CurrentCamera.CFrame.Position
	sound("rbxassetid://18304900722", cam + Vector3.new(0, 30, 160), 1.6, 0.42)
end
-- its 60 cm shell: a long, dark bolt coming almost straight down onto the spot (1.4 m long, 0.6 m across)
function H.KarlShell(pos, T)
	T = T or 0.9
	local from = pos + Vector3.new(math.random(-8, 8), 110, math.random(-8, 8))
	local p = piece(fxFolder, Vector3.new(0.85, 0.85, 1.95), CFrame.lookAt(from, pos), Color3.fromRGB(70, 66, 58), Enum.Material.Metal)
	p.CastShadow = false
	local tr = piece(fxFolder, Vector3.new(0.3, 0.3, 14), CFrame.lookAt(from, pos) * CFrame.new(0, 0, 7.5), Color3.fromRGB(255, 225, 170), Enum.Material.Neon)
	tr.Transparency = 0.6; tr.CastShadow = false
	TweenService:Create(p, TweenInfo.new(T, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(pos, pos + (pos - from).Unit) }):Play()
	TweenService:Create(tr, TweenInfo.new(T, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(pos, pos + (pos - from).Unit) * CFrame.new(0, 0, 7.5) }):Play()
	Debris:AddItem(p, T + 0.02); Debris:AddItem(tr, T + 0.02)
end
function H.Whistle(pos)
	-- a shell streaking down the last stretch
	local from = pos + Vector3.new(math.random(-12, 12), 70, math.random(-12, 12))
	local p = piece(fxFolder, Vector3.new(0.25, 0.25, 6), CFrame.lookAt(from, pos), Color3.fromRGB(255, 220, 160), Enum.Material.Neon)
	p.Transparency = 0.4; p.CastShadow = false
	TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(pos, pos + (pos - from).Unit) }):Play()
	Debris:AddItem(p, 0.46)
end
-- ---------------- aircraft shot down ----------------
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
local function planeById(id)
	for _, m in fxFolder:GetChildren() do if m:GetAttribute("AirId") == id then return m end end
end
local function emitter(parent, tex, col, size, life, rate, speed, light)
	local e = Instance.new("ParticleEmitter"); e.Texture = tex; e.Color = ColorSequence.new(col)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size[1]), NumberSequenceKeypoint.new(1, size[2]) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.7, life); e.Rate = rate; e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(25, 25); e.RotSpeed = NumberRange.new(-60, 60); e.Rotation = NumberRange.new(0, 360)
	e.LightEmission = light or 0; e.Parent = parent
	return e
end
-- hit but still flying: a thin trail of smoke from the engine that thickens the worse it is
function H.PlaneHit(id, frac)
	local m = planeById(id)
	if not m then return end
	local core = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local a = core:FindFirstChild("DamageSmoke")
	if not a then
		a = Instance.new("Attachment"); a.Name = "DamageSmoke"; a.Position = Vector3.new(0, 0.3, -2); a.Parent = core
		emitter(a, TEX_SMOKE, Color3.fromRGB(70, 66, 60), { 1.2, 6 }, 2.6, 0, 3)
	end
	local e = a:FindFirstChildOfClass("ParticleEmitter")
	if e then e.Rate = 20 + (1 - math.clamp(frac, 0, 1)) * 60 end
end
-- shot down: the crash. One of three ways, like the real thing - it burns and spirals in; a wing comes off
-- and it snap-rolls into the ground; or a hit in the fuel / bomb load blows it apart in the air. Either way it
-- trails fire and black smoke all the way down and ends in a fireball and a burning wreck on the ground.
local BOOM = "rbxassetid://138278545827368"
local function crashRay()
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { fxFolder }
	for _, n in { "Squads", "ClientFX" } do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(ex, p.Character) end end
	-- (the map's invisible border walls and lid: aircraft fly in from outside, through them)
	local areas = workspace:FindFirstChild("Areas")
	if areas then for _, a in areas:GetChildren() do local b = a:FindFirstChild("Border"); if b then table.insert(ex, b) end end end
	rp.FilterDescendantsInstances = ex
	return rp
end
-- what a falling aircraft really hits: skips anything invisible or that nothing collides with (weather, glass
-- panes of light, trigger volumes) - only the ground, buildings, trees and the like stop it
local function crashCast(from, vec, rp)
	local skip = {}
	for _ = 1, 8 do
		local h = workspace:Raycast(from, vec, rp)
		if not h then return nil end
		local p = h.Instance
		if p:IsA("Terrain") or (p:IsA("BasePart") and p.Transparency < 0.9 and p.CanCollide) then return h end
		table.insert(skip, p)
		local f = rp.FilterDescendantsInstances; table.insert(f, p); rp.FilterDescendantsInstances = f
	end
	return nil
end
local function fireball(pos, r)
	for k = 1, 3 do
		local b = piece(fxFolder, Vector3.one * r * 0.4, CFrame.new(pos + Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * r * 0.5),
			k == 1 and Color3.fromRGB(255, 236, 170) or Color3.fromRGB(255, 140, 40), Enum.Material.Neon, Enum.PartType.Ball)
		b.CastShadow = false; b.Transparency = 0.05
		TweenService:Create(b, TweenInfo.new(0.55 + k * 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * r * (1.6 + k * 0.5), Transparency = 1 }):Play()
		Debris:AddItem(b, 1.2)
	end
	local a = piece(fxFolder, Vector3.one * 0.2, CFrame.new(pos), Color3.new(), nil); a.Transparency = 1
	local L = Instance.new("PointLight"); L.Color = Color3.fromRGB(255, 150, 60); L.Range = r * 6; L.Brightness = 6; L.Parent = a
	TweenService:Create(L, TweenInfo.new(1.2), { Brightness = 0 }):Play()
	local sm = emitter(a, TEX_SMOKE, Color3.fromRGB(40, 36, 32), { r * 0.8, r * 3 }, 4, 0, r * 1.5)
	sm:Emit(26)
	local fi = emitter(a, TEX_FIRE, Color3.fromRGB(255, 150, 60), { r * 0.6, r * 0.1 }, 0.8, 0, r * 2, 1)
	fi:Emit(30)
	Debris:AddItem(a, 6)
end
local function debrisPiece(q, v)
	-- a piece of the aircraft tumbling down on its own
	local c = q:Clone(); c:ClearAllChildren(); c.Anchored = true; c.CanCollide = false; c.Parent = fxFolder
	q.Transparency = 1
	local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 12
	local pos, vel, t0 = c.Position, v, os.clock()
	local rot = c.CFrame.Rotation
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if os.clock() - t0 > 6 or not c.Parent then conn:Disconnect(); c:Destroy() return end
		vel += Vector3.new(0, -60, 0) * dt; vel *= (1 - 0.6 * dt)
		pos += vel * dt
		rot = CFrame.fromAxisAngle(spin.Unit, spin.Magnitude * dt) * rot
		c.CFrame = rot + pos
	end)
end
-- ---------------- component damage (AirWar's damage model) ----------------
-- where each component sits on an airframe (in the model's own frame: -Z forward, X right)
local function compSpot(m, c)
	local _, size = m:GetBoundingBox()
	local span, len = size.X, size.Z
	if c == "Engine" then return Vector3.new(0, 0.2, -len * 0.38)
	elseif c == "LWing" then return Vector3.new(-span * 0.3, -0.3, -len * 0.08)
	elseif c == "RWing" then return Vector3.new(span * 0.3, -0.3, -len * 0.08)
	elseif c == "Tail" then return Vector3.new(0, 0.4, len * 0.42)
	elseif c == "Fuel" then return Vector3.new((m:GetAttribute("FuelSide") or 1) * span * 0.12, -0.2, -len * 0.1)
	end
	return Vector3.new(0, 0.5, 0)
end
local function compAttach(m, c, name)
	local core = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local a = core:FindFirstChild(name)
	if not a then
		a = Instance.new("Attachment"); a.Name = name; a.Parent = core
		a.WorldPosition = m:GetPivot():PointToWorldSpace(compSpot(m, c))
	end
	return a, core
end
local function chunks(pos, v, n, col, scale)
	-- torn-off skin panels and bits of structure, tumbling away
	for k = 1, n do
		local c = piece(fxFolder, Vector3.new(0.6 + math.random() * 1.2, 0.08, 0.4 + math.random() * 0.9) * (scale or 1),
			CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6), col or Color3.fromRGB(70, 72, 66), Enum.Material.Metal)
		c.CastShadow = false
		local vel = v * 0.85 + Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * 40
		local sp = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 20
		local t0, conn = os.clock(), nil
		conn = RunService.Heartbeat:Connect(function(dt)
			if os.clock() - t0 > 4 or not c.Parent then conn:Disconnect(); c:Destroy() return end
			vel += Vector3.new(0, -50, 0) * dt; vel *= (1 - 1.4 * dt)
			c.CFrame = CFrame.fromAxisAngle(sp.Unit, sp.Magnitude * dt) * c.CFrame.Rotation + (c.Position + vel * dt)
		end)
	end
end
function H.PlaneDamage(id, c, what)
	local m = planeById(id)
	if not m or m:GetAttribute("Downed") then return end
	local v = flightVel[m] or m:GetPivot().LookVector * 90
	if c == "Engine" and what == "Coolant" then
		-- the radiator holed: glycol streams back as a thin white vapour (not smoke - that comes when it overheats)
		local a = compAttach(m, c, "EngineSmoke")
		if not a:FindFirstChild("Coolant") then
			local e = emitter(a, TEX_SMOKE, Color3.fromRGB(245, 246, 248), { 0.35, 2.6 }, 1.4, 70, 1); e.Name = "Coolant"
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		end
	elseif c == "Engine" then
		local a = compAttach(m, c, "EngineSmoke")
		local e = a:FindFirstChild("Smoke") or emitter(a, TEX_SMOKE, Color3.fromRGB(90, 88, 84), { 0.8, 5 }, 2.4, 25, 2)
		e.Name = "Smoke"
		if what == "Dead" or what == "Fire" then e.Color = ColorSequence.new(Color3.fromRGB(28, 26, 24)); e.Rate = 70 end
		if what == "Dead" then
			-- seized: the propeller stops driving and just windmills
			m:SetAttribute("PropSlow", 0.25)
			sound("rbxassetid://18304900323", a.WorldPosition, 0.8, 0.5)
		end
		if what == "Fire" and not a:FindFirstChild("Fire") then
			local f = emitter(a, TEX_FIRE, Color3.fromRGB(255, 140, 50), { 1.2, 0.3 }, 0.4, 80, 4, 1); f.Name = "Fire"
			local L = Instance.new("PointLight"); L.Color = Color3.fromRGB(255, 140, 60); L.Range = 14; L.Brightness = 3; L.Parent = a
		end
	elseif c == "Fuel" then
		if not m:GetAttribute("FuelSide") then m:SetAttribute("FuelSide", math.random() < 0.5 and 1 or -1) end
		local a = compAttach(m, c, "FuelTrail")
		if what == "Leak" and not a:FindFirstChild("Leak") then
			-- a thin white plume of fuel vapour streaming back
			local e = emitter(a, TEX_SMOKE, Color3.fromRGB(235, 235, 232), { 0.4, 3 }, 1.6, 60, 1); e.Name = "Leak"
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		elseif what == "Fire" and not a:FindFirstChild("Fire") then
			local f = emitter(a, TEX_FIRE, Color3.fromRGB(255, 150, 50), { 1.6, 0.4 }, 0.5, 110, 5, 1); f.Name = "Fire"
			local s = emitter(a, TEX_SMOKE, Color3.fromRGB(24, 22, 20), { 1.2, 7 }, 3, 60, 2); s.Name = "FireSmoke"
			local L = Instance.new("PointLight"); L.Name = "FireLight"; L.Color = Color3.fromRGB(255, 140, 60); L.Range = 18; L.Brightness = 4; L.Parent = a
			local l = a:FindFirstChild("Leak"); if l then l.Enabled = false end
			sound("rbxassetid://18304900323", a.WorldPosition, 1, 0.7)
		elseif what == "FireOut" then
			for _, n in { "Fire", "FireLight" } do local x = a:FindFirstChild(n); if x then x:Destroy() end end
			local s = a:FindFirstChild("FireSmoke"); if s then s.Rate = 15; s.Color = ColorSequence.new(Color3.fromRGB(110, 108, 104)) end
		end
	elseif c == "LWing" or c == "RWing" or c == "Tail" then
		-- shredded: a burst of skin panels torn off, a puff, the spar still holding... for now
		local a = compAttach(m, c, c .. "Hurt")
		chunks(a.WorldPosition, v, 3, nil, 0.7)
		local p = emitter(a, TEX_SMOKE, Color3.fromRGB(110, 106, 98), { 0.6, 3 }, 1.2, 0, 2); p:Emit(10)
		local s = emitter(a, TEX_SMOKE, Color3.fromRGB(150, 146, 140), { 0.3, 1.6 }, 1, 8, 1); s.Name = "Wisp"
	end
end
-- the pieces of an airframe in one region: named pieces (models cut up for this: LWing_ / RWing_ / Tail_) or,
-- for the others, every part whose centre lies out there
local function regionParts(m, region)
	local cf = m:GetPivot()
	local _, size = m:GetBoundingBox()
	local span, len = size.X, size.Z
	local named, byPos = {}, {}
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") and q.Transparency < 1 and q.Name ~= "Core" and q.Name ~= "BulletHole" and not q:GetAttribute("Spin") then
			if q.Name:sub(1, #region + 1) == region .. "_" then table.insert(named, q)
			else
				local l = cf:PointToObjectSpace(q.Position)
				local isTail = l.Z > len * 0.3
				if region == "Tail" and isTail then table.insert(byPos, q)
				elseif region == "LWing" and not isTail and l.X < -span * 0.18 then table.insert(byPos, q)
				elseif region == "RWing" and not isTail and l.X > span * 0.18 then table.insert(byPos, q) end
			end
		end
	end
	return #named > 0 and named or byPos
end
-- a section of the airframe breaking away whole and tumbling down on its own
local function breakAway(m, parts, v, spinAxis)
	if #parts == 0 then return nil end
	local g = Instance.new("Model"); g.Name = "Wreckage"
	local ref = parts[1].CFrame
	local rel = {}
	for _, q in parts do
		local holes = {}
		for _, h in q:GetChildren() do if h.Name == "BulletHole" then table.insert(holes, h) end end
		local c = q:Clone(); c:ClearAllChildren(); c.Anchored = true; c.CanCollide = false; c.Parent = g
		rel[c] = ref:ToObjectSpace(q.CFrame)
		q.Transparency = 1
		-- (its bullet holes go with it)
		for _, h in holes do h.Parent = g; rel[h] = ref:ToObjectSpace(h.CFrame) end
	end
	g.Parent = fxFolder
	local pos, rot = ref.Position, ref.Rotation
	local vel = v
	local sp = spinAxis or Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 8
	local t0, conn = os.clock(), nil
	conn = RunService.Heartbeat:Connect(function(dt)
		if os.clock() - t0 > 9 or not g.Parent then conn:Disconnect(); g:Destroy() return end
		vel += Vector3.new(0, -45, 0) * dt; vel *= (1 - 0.9 * dt)
		pos += vel * dt
		rot = CFrame.fromAxisAngle(sp.Unit, sp.Magnitude * dt) * rot
		local base = rot + pos
		for c, r in rel do c.CFrame = base * r end
	end)
	return g
end
function H.PlaneDown(id, how)
	local m = planeById(id)
	if not m or m:GetAttribute("Downed") then return end
	m:SetAttribute("Downed", true)
	local core = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local cf = m:GetPivot()
	local v = flightVel[m] or cf.LookVector * 90
	local spin = flightSpin[m]
	local _, size = m:GetBoundingBox()
	local span = math.max(size.X, size.Z)
	local big = span > 28
	how = how or ({ "Spiral", "Spiral", "Wing", "Burst" })[math.random(1, 4)]
	if how == "Wing" then how = math.random() < 0.5 and "LWing" or "RWing" end
	-- (only a fire, a burst or a structural failure trails flame; a dead pilot or a dead engine doesn't)
	local burning = not (how == "Pilot" or how == "Engine")
	-- the guns stop, the engine starts to scream as the nose goes down
	local engs = {}
	for _, s in m:GetDescendants() do
		if s:IsA("Sound") then
			if s.SoundId == "rbxassetid://9116358356" then s:Stop() elseif s.Looped then table.insert(engs, { s, s.PlaybackSpeed }) end
		end
	end
	-- fire and black smoke from the hit
	local at = Instance.new("Attachment"); at.Name = "CrashFire"; at.Parent = core
	local side = (how == "LWing" and -1) or (how == "RWing" and 1) or (m:GetAttribute("FuelSide") or 1)
	at.WorldPosition = cf:PointToWorldSpace((how == "Tail" and Vector3.new(0, 0, size.Z * 0.25)) or (how == "Engine" and compSpot(m, "Engine")) or Vector3.new(side * size.X * 0.14, 0, -size.Z * 0.08))
	local fire = emitter(at, TEX_FIRE, Color3.fromRGB(255, 140, 50), { span * 0.08, span * 0.02 }, 0.5, burning and 70 or 0, 4, 1)
	local smk = emitter(at, TEX_SMOKE, Color3.fromRGB(30, 28, 26), { span * 0.07, span * 0.35 }, 3.2, how == "Pilot" and 0 or 55, 3)
	local flare = Instance.new("PointLight"); flare.Color = Color3.fromRGB(255, 140, 60); flare.Range = span; flare.Brightness = burning and 3 or 0; flare.Parent = at
	if how ~= "Pilot" then sound("rbxassetid://18304900323", core.Position, 1.2, 0.6) end
	local tumble = 0   -- (the tail gone: it pitches over and tumbles)
	if how == "Engine" then m:SetAttribute("PropSlow", 0.2) end
	if how == "Burst" then
		-- blown apart in the air: a fireball, the airframe breaks into pieces that fall on their own
		fireball(core.Position, span * 0.35)
		sound(BOOM, core.Position, 2.2, 0.75)
		local parts = {}
		for _, q in m:GetDescendants() do if q:IsA("BasePart") and q.Transparency < 1 and q.Name ~= "BulletHole" then table.insert(parts, q) end end
		for k, q in parts do
			if k % math.max(1, math.floor(#parts / 14)) == 0 then
				debrisPiece(q, v * 0.6 + (q.Position - core.Position).Unit * (20 + math.random() * 25) + Vector3.new(0, 10, 0))
			end
		end
		-- the rest of it (the fuselage) falls burning
		v = v * 0.55
	elseif how == "LWing" or how == "RWing" or how == "Tail" then
		-- the spar goes: the section folds off whole and tumbles away; a flash, fuel and debris from the break
		local sx = how == "RWing" and 1 or -1
		local parts = regionParts(m, how)
		local brk = cf:PointToWorldSpace(how == "Tail" and Vector3.new(0, 0, size.Z * 0.3) or Vector3.new(sx * size.X * 0.16, -0.2, -size.Z * 0.08))
		local away = how == "Tail" and (v * 0.7 + Vector3.new(0, 6, 0)) or (v * 0.8 + cf.RightVector * sx * 14 + Vector3.new(0, 10, 0))
		local axis = how == "Tail" and cf.RightVector * 7 or (cf.LookVector * sx * 9 + cf.UpVector * 3)
		if not breakAway(m, parts, away, axis) then
			-- (a model whose wing is one piece with the other: the explosion and the debris cloud tell it)
			chunks(brk, v, 8, nil, 1.3)
		end
		chunks(brk, v, 4, nil, 0.8)
		fireball(brk, size.X * 0.12)
		sound("rbxassetid://133529119213142", brk, 1.6, 0.7)
		if how == "Tail" then tumble = 2.6 * (big and 0.4 or 1) end
	end
	-- the fall: gravity, the nose following the airspeed, rolling faster and faster, spiralling round
	local dirSign = (how == "LWing" and -1) or (how == "RWing" and 1) or (math.random() < 0.5 and 1 or -1)
	local rollRate = ((how == "LWing" or how == "RWing") and 6.5 or (how == "Pilot" and 0.35) or (how == "Engine" and 0.2) or 1.6) * (big and 0.4 or 1) * dirSign
	local spiral = (how == "Spiral" and 0.7 or (how == "Pilot" or how == "Engine") and 0.08 or 0.25) * (big and 0.4 or 1) * dirSign
	-- (a dead engine glides; a dead pilot's plane flies on before it noses over)
	local grav = (how == "Engine" and 0.35) or (how == "Pilot" and 0.5) or 1
	local pitchOver = 0
	local pos = cf.Position
	local roll = 0
	local rp = crashRay()
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.05)
		local t = os.clock() - t0
		if not m.Parent then conn:Disconnect() return end
		v += Vector3.new(0, -(big and 26 or 38) * grav * math.min(1, 0.4 + t * 0.15), 0) * dt
		-- (it turns as it goes down: the spiral)
		v = CFrame.fromAxisAngle(Vector3.yAxis, spiral * dt):VectorToWorldSpace(v)
		if v.Magnitude > 150 then v = v.Unit * 150 end
		local np = pos + v * dt
		local hit = crashCast(pos, np - pos, rp)
		roll += rollRate * dt * math.min(1, 0.3 + t * 0.5)
		local fwd = v.Unit
		pitchOver += tumble * dt
		local look = CFrame.lookAt(np, np + fwd) * CFrame.Angles(0, 0, roll) * CFrame.Angles(-pitchOver, 0, 0)
		m:PivotTo(look)
		if spin then
			for _, q in spin do
				local c = q.CFrame:PointToWorldSpace(q:GetAttribute("SpinHub") or Vector3.zero)
				q.CFrame = CFrame.new(c) * CFrame.fromAxisAngle(fwd, dt * 18 * (m:GetAttribute("PropSlow") or 1)) * CFrame.new(-c) * q.CFrame
			end
		end
		for _, e in engs do e[1].PlaybackSpeed = e[2] * (1 + math.min(0.45, t * 0.12)) end
		pos = np
		-- (still falling after 14 s - off the edge of the world: it just goes, it never hangs in the sky)
		if not hit and t > 14 then conn:Disconnect(); m:Destroy() return end
		if hit then
			conn:Disconnect()
			local gp = hit and hit.Position or pos
			-- impact: the fireball and the bang, then a burning, smoking wreck dug into the ground
			fireball(gp, span * (big and 0.5 or 0.38))
			sound(BOOM, gp, 2.6, 0.7 + math.random() * 0.1)
			sound("rbxassetid://18304900722", gp, 1.4, 0.6)
			for _, e in engs do e[1]:Stop() end
			for _, q in m:GetDescendants() do
				if q:IsA("BasePart") then q.Color = q.Color:Lerp(Color3.fromRGB(28, 26, 24), 0.75); q.Material = Enum.Material.CorrodedMetal
				elseif q:IsA("Sound") then q:Stop() end
			end
			-- (nose down in the dirt, half buried)
			local n = hit and hit.Normal or Vector3.yAxis
			local f2 = Vector3.new(fwd.X, 0, fwd.Z); f2 = f2.Magnitude > 0.1 and f2.Unit or Vector3.zAxis
			m:PivotTo(CFrame.lookAt(gp, gp + f2 - n * 0.6) * CFrame.Angles(0, 0, roll % (2 * math.pi)) + n * (size.Y * 0.1))
			fire.Rate = 40; fire.Size = NumberSequence.new(span * 0.1, span * 0.03); smk.Rate = 30
			smk.Size = NumberSequence.new(span * 0.1, span * 0.5); smk.Lifetime = NumberRange.new(4, 6); smk.Acceleration = Vector3.new(0.6, 3, 0)
			task.delay(14, function() fire.Enabled = false; flare.Enabled = false end)
			task.delay(20, function() smk.Enabled = false end)
			task.delay(26, function() if m.Parent then m:Destroy() end end)
		end
	end)
end

-- ---------------- AA guns ----------------
-- The mounts turn and elevate onto the server's aim (AimDir attribute, a world direction): the joints are
-- driven here, smoothly, at the gun's own traverse rate. Each round fired: a flash, the report, the tracer,
-- and for the 37 / 40 mm the shell's black burst where it detonates (self-destruct or proximity).
local CS = game:GetService("CollectionService")
local mounts = {}
local function mountOf(m)
	local st = mounts[m]
	if st then return st end
	local root = m:FindFirstChild("Root")
	local yj = root and root:FindFirstChild("AAYawJoint")
	local pj = yj and yj.Part1 and yj.Part1:FindFirstChild("AAPitchJoint")
	if not pj then return nil end
	st = { yj = yj, pj = pj, dy = 0, dp = 0, kick = 0 }
	mounts[m] = st
	return st
end
RunService.RenderStepped:Connect(function(dt)
	for _, m in CS:GetTagged("AAMount") do
		if m:IsDescendantOf(workspace) and not m:GetAttribute("Destroyed") then
			local st = mountOf(m)
			if st then
				local dir = m:GetAttribute("AimDir")
				local wy, wp = 0, 0
				if typeof(dir) == "Vector3" and dir.Magnitude > 0.1 then wy, wp = S.AAMount(m, dir.Unit) end
				-- (the shortest way round, at the gun's traverse / elevation rates)
				local d = (wy - st.dy + math.pi) % (2 * math.pi) - math.pi
				local ry = (m:GetAttribute("Traverse") or 1.6) * dt
				st.dy += math.clamp(d, -ry, ry)
				st.dp += math.clamp(wp - st.dp, -ry * 0.8, ry * 0.8)
				st.kick = math.max(0, st.kick - dt * 6)
				st.yj.Transform = CFrame.Angles(0, st.dy, 0)
				st.pj.Transform = CFrame.Angles(st.dp, 0, 0) * CFrame.new(0, 0, st.kick * 0.25)
			end
		end
	end
end)
-- one burst from an AA gun: rounds = { { from, to, burst } ... } (burst = the shell went off there)
function H.AAFire(m, cal, rounds)
	if m and mounts[m] then mounts[m].kick = 1 end
	local flak = (cal or 40) >= 20
	local heavy = (cal or 40) >= 70
	local bs = heavy and 2.2 or ((cal or 40) < 30 and 0.7 or 1)
	local col = Color3.fromRGB(255, 120, 60)
	for k, r in rounds do
		local from, to, burst = r[1], r[2], r[3]
		task.delay((k - 1) * (flak and 0.1 or 0.03), function()
			local d = to - from
			local fl = piece(fxFolder, Vector3.new(0.9, 0.9, 1.8) * (flak and 1.4 or 0.7), CFrame.lookAt(from, to) * CFrame.new(0, 0, -0.6), Color3.fromRGB(255, 214, 120), Enum.Material.Neon, Enum.PartType.Ball)
			fl.CastShadow = false; fl.Transparency = 0.15; Debris:AddItem(fl, 0.05)
			if heavy then
				sound("rbxassetid://18221697746", from, 2.2, 0.95 + math.random() * 0.05)
			elseif flak or k == 1 then
				sound(flak and "rbxassetid://18304900323" or "rbxassetid://9116358356", from, flak and 1.5 or 0.9, flak and (((cal or 40) < 30 and 1.15 or 0.82) + math.random() * 0.06) or 1.5)
			end
			local dist = d.Magnitude
			streak(from, to, col, flak and 0.32 or 0.16, math.min(dist * 0.25, flak and 9 or 5), math.clamp(dist / (flak and 900 or 850), 0.08, 0.6))
			if burst then
				task.delay(math.clamp(dist / 900, 0.08, 0.6), function()
					-- the HE shell bursts: a flash and a ball of black smoke hanging in the sky
					local f = piece(fxFolder, Vector3.one * 2.2 * bs, CFrame.new(to), Color3.fromRGB(255, 200, 120), Enum.Material.Neon, Enum.PartType.Ball)
					f.CastShadow = false; Debris:AddItem(f, 0.07)
					local a = piece(fxFolder, Vector3.one * 0.2, CFrame.new(to), Color3.new(), nil); a.Transparency = 1
					local e = emitter(a, TEX_SMOKE, Color3.fromRGB(26, 24, 22), { 3 * bs, 7 * bs }, heavy and 6 or 4, 0, 1)
					e.Drag = 3; e:Emit(heavy and 10 or 6)
					Debris:AddItem(a, 5)
					if (workspace.CurrentCamera.CFrame.Position - to).Magnitude < 400 then sound("rbxassetid://18304900722", to, 0.6, 1.3) end
				end)
			end
		end)
	end
end

-- ---------------- fighters (Anti-CAS) and the dogfights ----------------
-- The server flies them (SessionKit.Fighters) and sends where each one is ten times a second, stamped with the
-- server's clock; they're drawn a little behind that, eased between the reports (position AND velocity, so the
-- curves are smooth), banked into their turns the way the lift has to point. Shot down: PlaneDown takes over.
local fighters = {}
local FIGHTER_LAG = 0.2
local function fighterModel(id, kind)
	local src = AF:FindFirstChild(kind or "") or AF:FindFirstChild("P47")
	local m = src:Clone(); m.Name = "Fighter"; m:SetAttribute("AirId", id); m:SetAttribute("Type", src.Name)
	local spin = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			if d:GetAttribute("Spin") or d.Name == "PropBlur" then table.insert(spin, d) end
		end
	end
	local core = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	if src.Name == "Me262" or src.Name == "Meteor" then
		-- two Jumo 004 / Rolls-Royce Welland turbojets: the whine and the roar (and the jet's own tearing flyby)
		local p = src.Name == "Meteor" and 0.9 or 0.95
		local a = engineSound(core, "rbxassetid://82496091617037", p, 1.8)
		local b = engineSound(core, "rbxassetid://140491345824898", p + 0.25, 0.9)
		for _, s in { a, b } do s.RollOffMinDistance = 45; s.RollOffMaxDistance = 1800 end
		trackFlyer(m, core, { { S = a, P = p }, { S = b, P = p + 0.25 } }, true, 1)
	elseif src.Name == "Me163" then
		-- the Walter HWK 109-509 rocket motor: no whine, just a harsh, tearing roar
		local a = engineSound(core, "rbxassetid://140491345824898", 0.7, 2.0)
		local b = engineSound(core, "rbxassetid://82496091617037", 0.6, 0.6)
		for _, s in { a, b } do s.RollOffMinDistance = 50; s.RollOffMaxDistance = 2000 end
		trackFlyer(m, core, { { S = a, P = 0.7 }, { S = b, P = 0.6 } }, true, 1)
	else
		propVoice(m, core, src.Name, 0.85)
	end
	m:PivotTo(CFrame.new(0, -5000, 0))
	m.Parent = fxFolder
	return m, core, spin
end
function H.FighterState(list, ts)
	for _, e in list do
		local id = e[1]
		local st = fighters[id]
		if not st then
			local m, core, spin = fighterModel(id, e[2])
			st = { M = m, Core = core, Spin = spin, Snaps = {}, Up = Vector3.yAxis }
			fighters[id] = st
		end
		local sn = st.Snaps
		if not sn[#sn] or ts > sn[#sn].T then table.insert(sn, { T = ts, P = e[3], V = e[4] }) end
		if #sn > 8 then table.remove(sn, 1) end
		st.Seen = os.clock()
	end
end
function H.FighterGone(id)
	local st = fighters[id]
	if not st then return end
	fighters[id] = nil
	if st.M and st.M.Parent and not st.M:GetAttribute("Downed") then st.M:Destroy() end
end
local function fighterAt(st, t)
	local sn = st.Snaps
	if #sn == 0 then return nil end
	if t <= sn[1].T then return sn[1].P + sn[1].V * (t - sn[1].T), sn[1].V end
	for i = 1, #sn - 1 do
		local a, b = sn[i], sn[i + 1]
		if t <= b.T then
			local T = b.T - a.T
			local p = herm(a.P, a.V, b.P, b.V, T, t - a.T)
			local p2 = herm(a.P, a.V, b.P, b.V, T, math.min(T, t - a.T + 0.02))
			local v = (p2 - p).Magnitude > 1e-4 and (p2 - p) / math.max(1e-3, math.min(0.02, T - (t - a.T))) or a.V
			return p, v
		end
	end
	local l = sn[#sn]
	return l.P + l.V * (t - l.T), l.V
end
RunService.RenderStepped:Connect(function(dt)
	local t = workspace:GetServerTimeNow() - FIGHTER_LAG
	for id, st in fighters do
		local m = st.M
		if not m.Parent or m:GetAttribute("Downed") then fighters[id] = nil; continue end
		if os.clock() - (st.Seen or 0) > 3 then fighters[id] = nil; m:Destroy(); continue end
		local p, v = fighterAt(st, t)
		if not p or v.Magnitude < 1 then continue end
		local fwd = v.Unit
		-- the lift points where the turn needs it: bank into the turn
		local h = 0.08
		local pa, pb = fighterAt(st, t + h), fighterAt(st, t - h)
		local acc = (pa and pb) and (pa - 2 * p + pb) / (h * h) or Vector3.zero
		local lift = acc + Vector3.new(0, 30, 0)
		local want = lift - fwd * lift:Dot(fwd)
		want = want.Magnitude > 1 and want.Unit or Vector3.yAxis
		local cur = st.Up - fwd * st.Up:Dot(fwd)
		cur = cur.Magnitude > 1e-3 and cur.Unit or Vector3.yAxis
		st.Up = cur:Lerp(want, math.clamp(dt * 5, 0, 1)).Unit
		local cf = CFrame.lookAt(p, p + fwd, st.Up)
		m:PivotTo(cf)
		flightVel[m] = v; flightSpin[m] = st.Spin
		for _, q in st.Spin do
			local c0 = q.CFrame:PointToWorldSpace(q:GetAttribute("SpinHub") or Vector3.zero)
			q.CFrame = CFrame.new(c0) * CFrame.fromAxisAngle(fwd, dt * 40 * (m:GetAttribute("PropSlow") or 1)) * CFrame.new(-c0) * q.CFrame
		end
	end
end)
-- a burst: the wing guns' tracers from the fighter you see to the plane it's after
-- a burst from the guns this fighter really carried (S.FighterArms): rifle-calibre and 12.7 mm streams from
-- where they sat (wing / nose / through the propeller hub), the cannon's fat tracers and the bursting HE on
-- the target. `classes` (from the server) = which kinds of gun still had rounds: { mg = n, hmg = n, cannon = n, heavy = n }
-- ---------------- bullet holes ----------------
-- Where a round strikes an aircraft its skin keeps the mark, on the very part it hit (so it rides with the
-- plane, and goes with the wing or tail if that comes off). Each mark is a real bullet-hole picture (free
-- Creator Store decals) on a paper-thin invisible plate laid on the skin, turned at random, picked at random
-- from a few different ones per calibre so no two look alike: rifle-calibre a small clean puncture; 12.7 mm a
-- bigger one with the metal torn outward; a cannon shell's HE a ragged hole blown open with scorched paint
-- round it; 30 mm a gaping one.
local HOLE_MAX = 90
local IMG = "rbxassetid://"
local HOLE_SETS = {
	small  = { IMG .. "1844445084", IMG .. "2859765692", IMG .. "4804824547", IMG .. "4784881970" },
	torn   = { IMG .. "15887139559", IMG .. "60417980", IMG .. "13948810194", IMG .. "4804824547" },
	ragged = { IMG .. "139627117039482", IMG .. "3696144972", IMG .. "130624105", IMG .. "11543553259" },
}
local SOOT = IMG .. "11543553259"
local HOLE = {
	-- sizes in studs (the picture includes its torn ring): a touch over true scale so they still read
	mg     = { Set = "small",  D = { 0.09, 0.13 } },
	hmg    = { Set = "torn",   D = { 0.15, 0.2 } },
	cannon = { Set = "ragged", D = { 0.28, 0.38 }, Soot = 0.7 },
	heavy  = { Set = "ragged", D = { 0.46, 0.6 },  Soot = 1.1 },
	flak   = { Set = "small",  D = { 0.08, 0.15 } },
}
local holesOf = setmetatable({}, { __mode = "k" })
local function holeAt(host, pos, normal, cls)
	local H = HOLE[cls] or HOLE.mg
	local m = host:FindFirstAncestorWhichIsA("Model")
	while m and m.Parent and m.Parent:IsA("Model") do m = m.Parent end
	if not m then return end
	local roll = math.random() * math.pi * 2
	local made = {}
	local function plate(img, d, lift, tr, tint)
		local p = Instance.new("Part"); p.Name = "BulletHole"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.CastShadow = false; p.Transparency = 1; p.Massless = true; p.Size = Vector3.new(d, d, 0.01)
		-- the plate's Front face looks out along the surface normal
		p.CFrame = CFrame.lookAt(pos + normal * lift, pos + normal * (lift + 1)) * CFrame.Angles(0, 0, roll)
		local dc = Instance.new("Decal"); dc.Face = Enum.NormalId.Front; dc.Texture = img; dc.Transparency = tr or 0
		if tint then dc.Color3 = tint end
		dc.Parent = p
		p.Parent = host
		table.insert(made, p)
	end
	local set = HOLE_SETS[H.Set]
	local d = H.D[1] + math.random() * (H.D[2] - H.D[1])
	-- scorched paint round a shell burst (under the hole)
	if H.Soot then plate(SOOT, d * (1.6 + math.random() * 0.5), 0.02, 0.55, Color3.fromRGB(40, 34, 30)) end
	local g = 0.8 + math.random() * 0.2
	plate(set[math.random(#set)], d, 0.03, 0, Color3.new(g, g, g))
	local list = holesOf[m]
	if not list then list = {}; holesOf[m] = list end
	table.insert(list, made)
	while #list > HOLE_MAX do for _, p in table.remove(list, 1) do p:Destroy() end end
end
-- find where a round from `from` toward `to` strikes the airframe (the model's parts made hittable just for the
-- moment of the check)
local function strike(model, from, to)
	if not model or not model.Parent then return nil end
	local parts = {}
	for _, q in model:GetDescendants() do
		if q:IsA("BasePart") and q.Transparency < 0.9 and q.Name ~= "BulletHole" and q.Name ~= "Core" and not q:GetAttribute("Spin") and not q:FindFirstAncestor("BulletHole") then
			table.insert(parts, q); q.CanQuery = true
		end
	end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
	local dir = to - from
	local hit = workspace:Raycast(from, dir.Unit * (dir.Magnitude + 30), rp)
	if not hit then
		-- (aimed at the middle: try at the centre of the airframe from the same side)
		local c = model:GetPivot().Position
		local off = Vector3.new(math.random() - 0.5, (math.random() - 0.5) * 0.3, math.random() - 0.5) * 6
		hit = workspace:Raycast(from, ((c + off) - from).Unit * ((c - from).Magnitude + 30), rp)
	end
	for _, q in parts do q.CanQuery = false end
	return hit
end
function H.PlaneHoles(id, from, n, cls)
	-- flak / AA hits: a scatter of shrapnel holes (no shooter: they come from below)
	local m = planeById(id)
	if not m then return end
	local c = m:GetPivot().Position
	for _ = 1, n or 4 do
		local src = from or (c + Vector3.new(math.random() - 0.5, -0.6, math.random() - 0.5).Unit * 40)
		local h = strike(m, src, c + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 8)
		if h then holeAt(h.Instance, h.Position, h.Normal, cls or "flak") end
	end
end

local GUN_LOOK = {
	mg     = { Col = Color3.fromRGB(255, 214, 140), W = 0.14, L = 6,  Snd = "rbxassetid://9116358356", Pitch = 1.75, Vol = 0.9 },
	hmg    = { Col = Color3.fromRGB(255, 200, 110), W = 0.2,  L = 8,  Snd = "rbxassetid://9116358356", Pitch = 1.3,  Vol = 1.2 },
	cannon = { Col = Color3.fromRGB(255, 160, 70),  W = 0.32, L = 9,  Snd = "rbxassetid://9116358356", Pitch = 0.75, Vol = 1.4 },
	heavy  = { Col = Color3.fromRGB(255, 140, 60),  W = 0.45, L = 7,  Snd = "rbxassetid://9116358356", Pitch = 0.5,  Vol = 1.6 },
}
local GUN_ORDER = { "heavy", "cannon", "hmg", "mg" }
function H.FighterGuns(id, tgtId, hit, classes)
	local st = fighters[id]
	if not st or not st.M.Parent then return end
	local m = st.M
	local kind = m:GetAttribute("Type")
	local arms = S.ArmsFor and S.ArmsFor(kind, ZoneMap and ZoneMap.Def and ZoneMap.Def.Year) or nil
	classes = classes or { hmg = 6 }
	local tm = planeById(tgtId)
	local cf = m:GetPivot()
	local _, size = m:GetBoundingBox()
	local span = math.max(size.X, 8)
	local tp = tm and tm:GetPivot().Position or (cf.Position + cf.LookVector * 140)
	-- one gun sound per class that fired (the cannons' slow thump under the machine guns' rattle)
	for cls, n in classes do
		local L = GUN_LOOK[cls]
		if L then
			local s = Instance.new("Sound"); s.SoundId = L.Snd; s.Looped = true
			own(s, "Bullets"); s.Volume = L.Vol * vol("Bullets") * math.clamp(0.6 + n * 0.12, 0.6, 1.4); s.PlaybackSpeed = L.Pitch
			s.RollOffMinDistance = 40; s.RollOffMaxDistance = 900; s.Parent = st.Core; s:Play()
			task.delay(0.55, function() s:Destroy() end)
		end
	end
	-- where each class's guns sit on this airframe
	local where = {}
	if arms then
		for _, g in arms.Guns do
			local G = S.Guns[g[1]]
			if G then where[G.Class] = where[G.Class] or g[4] end
		end
	end
	-- (the guns were precise, harmonised to meet ahead of the nose: a burst is tight streams. A miss isn't a
	-- spray: the whole burst goes just past him - behind, or a little high - from a lead a hair off)
	local missOff = Vector3.zero
	if not hit then
		local r = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		missOff = (r.Magnitude > 0.01 and r.Unit or Vector3.yAxis) * (4 + math.random() * 4)
	end
	local streams = {}
	for _, cls in GUN_ORDER do
		local n = classes[cls]
		if n and n > 0 then
			for j = 1, math.min(n, 4) do table.insert(streams, { cls, where[cls] or "Wing", j }) end
		end
	end
	for si, sdef in streams do
		local cls, at, j = sdef[1], sdef[2], sdef[3]
		local L = GUN_LOOK[cls]
		local rounds = (cls == "heavy" or cls == "cannon") and 3 or 4
		for k = 0, rounds - 1 do
			task.delay(k * (cls == "heavy" and 0.14 or cls == "cannon" and 0.1 or 0.06) + si * 0.013, function()
				if not m.Parent then return end
				local c2 = m:GetPivot()
				local side = (j % 2 == 0) and 1 or -1
				local off0
				if at == "Hub" then off0 = CFrame.new(0, 0, -size.Z * 0.5)
				elseif at == "Nose" then off0 = CFrame.new(side * 0.35, 0.5, -size.Z * 0.35)
				else off0 = CFrame.new(side * span * (0.18 + 0.05 * math.floor((j - 1) / 2)), -0.4, -2) end
				local from = (c2 * off0).Position
				local tgt = (tm and tm.Parent) and tm:GetPivot().Position or tp
				-- (fixed guns: the rounds go where the NOSE points - out along the line of flight, converging on the
				-- harmonisation point ahead - never bent toward the target. If the pilot pulled enough lead, the
				-- target flies into them)
				local nose = c2.LookVector
				local dist = math.max(20, (tgt - c2.Position).Magnitude)
				local aimP = c2.Position + nose * dist
				local spread = hit and 0.9 or 0.7
				local to = aimP + (hit and Vector3.zero or missOff * 0.4) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * spread
				local dir = (to - from)
				local far = hit and to or (from + dir.Unit * (dir.Magnitude + 120))
				local speed = cls == "heavy" and 450 or 700
				streak(from, far, L.Col, L.W, L.L, math.clamp((far - from).Magnitude / speed, 0.12, 0.7))
				if hit then
					-- every round that strikes leaves its hole in the skin
					task.delay(math.clamp(dir.Magnitude / speed, 0.1, 0.6), function()
						local tmm = tm and tm.Parent and tm
						if not tmm then return end
						local ok, h = pcall(strike, tmm, from, to)
						if ok and h then holeAt(h.Instance, h.Position, h.Normal, cls) end
					end)
				end
				if hit and (cls ~= "mg" or k % 2 == 0) then
					task.delay(math.clamp(dir.Magnitude / speed, 0.1, 0.6), function()
						local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.Transparency = 1
						a.Size = Vector3.one * 0.2; a.CFrame = CFrame.new(to); a.Parent = fxFolder
						local big = (cls == "cannon" and 1.6) or (cls == "heavy" and 3) or (cls == "hmg" and 1) or 0.7
						local e = emitter(a, TEX_SMOKE, Color3.fromRGB(80, 76, 70), { 0.8 * big, 3 * big }, 0.8, 0, 4)
						e:Emit(cls == "mg" and 3 or 6)
						local fl = Instance.new("PointLight"); fl.Color = Color3.fromRGB(255, 190, 90); fl.Range = 6 + 6 * big; fl.Brightness = 3 + big * 2; fl.Parent = a
						if cls == "cannon" or cls == "heavy" then
							-- the HE shell bursting on the airframe
							local f = Instance.new("Part"); f.Shape = Enum.PartType.Ball; f.Anchored = true; f.CanCollide = false; f.CanQuery = false
							f.Material = Enum.Material.Neon; f.Color = Color3.fromRGB(255, 200, 120); f.Size = Vector3.one * (0.8 * big); f.CFrame = CFrame.new(to); f.CastShadow = false; f.Parent = fxFolder
							Debris:AddItem(f, 0.06)
						end
						task.delay(0.08, function() fl:Destroy() end)
						Debris:AddItem(a, 2)
					end)
				end
			end)
		end
	end
end

-- ---------------- the bombers' gunners firing back ----------------
-- list: { bomberId, station, fighterId, hit } (S.Defence: where each gunner sits and what he fires). Flexible
-- guns, aimed by eye: the tracer streams hose out toward the fighter and wander round it; a hit sparks on it.
local defSize = {}
function H.BomberGuns(list)
	for _, e in list do
		local bid, si, tid, hit = e[1], e[2], e[3], e[4]
		local bm = planeById(bid)
		local def = bm and S.Defence and S.Defence[bm:GetAttribute("Kind") or ""]
		if not def then
			-- (the formation's clones are named "Bomber": find the type from the id's raid instead)
			def = bm and S.Defence and S.Defence[bm:GetAttribute("Type") or ""]
		end
		local g = def and def[si]
		local G = g and S.Guns[g.Gun]
		if bm and g and G and not bm:GetAttribute("Downed") then
			local fst = fighters[tid]
			local fm = (fst and fst.M and fst.M.Parent and fst.M) or planeById(tid)
			if fm then
				local size = defSize[bm]
				if not size then size = select(2, bm:GetBoundingBox()); defSize[bm] = size end
				local hs = size / 2
				local cls = G.Class
				local L = GUN_LOOK[cls] or GUN_LOOK.mg
				-- the gun's chatter (quieter than a fighter's battery: one mount)
				local core = bm.PrimaryPart or bm:FindFirstChildWhichIsA("BasePart", true)
				if core then
					local s = Instance.new("Sound"); s.SoundId = L.Snd; s.Looped = true
					own(s, "Bullets"); s.Volume = L.Vol * 0.7 * vol("Bullets"); s.PlaybackSpeed = L.Pitch * (g.Gun == "MG81" and 1.2 or 1)
					s.RollOffMinDistance = 30; s.RollOffMaxDistance = 700; s.Parent = core; s:Play()
					task.delay(0.5, function() s:Destroy() end)
				end
				local wander = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (hit and 2 or 14)
				local rounds = (cls == "cannon") and 3 or 5
				for k = 0, rounds - 1 do
					for b = 1, math.min(g.N, 2) do
						task.delay(k * (cls == "cannon" and 0.12 or 0.07) + b * 0.02, function()
							if not (bm.Parent and fm.Parent) then return end
							local cf = bm:GetPivot()
							local from = (cf * CFrame.new(g.Pos.X * hs.X + (b - 1.5) * 0.5 * (g.N > 1 and 1 or 0), g.Pos.Y * hs.Y, -g.Pos.Z * hs.Z)).Position
							local tp = fm:GetPivot().Position
							-- (each round walks a little as the gunner tracks)
							local to = tp + wander * (1 - k / rounds * 0.5) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (hit and 1.2 or 4)
							local dir = to - from
							local far = hit and to or (from + dir.Unit * (dir.Magnitude + 100))
							local speed = 650
							-- (a tracer every round here: the gunners loaded them heavily to see where their fire went)
							streak(from, far, L.Col, L.W * 0.9, L.L, math.clamp((far - from).Magnitude / speed, 0.1, 0.6))
							if hit then
								task.delay(math.clamp(dir.Magnitude / speed, 0.08, 0.5), function()
									if not fm.Parent then return end
									local ok, h = pcall(strike, fm, from, to)
									if ok and h then holeAt(h.Instance, h.Position, h.Normal, cls) end
									if k % 2 == 0 then
										local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.Transparency = 1
										a.Size = Vector3.one * 0.2; a.CFrame = CFrame.new(to); a.Parent = fxFolder
										local em = emitter(a, TEX_SMOKE, Color3.fromRGB(80, 76, 70), { 0.6, 2.4 }, 0.7, 0, 4)
										em:Emit(3)
										local fl = Instance.new("PointLight"); fl.Color = Color3.fromRGB(255, 190, 90); fl.Range = 8; fl.Brightness = 3; fl.Parent = a
										task.delay(0.07, function() fl:Destroy() end)
										Debris:AddItem(a, 1.5)
									end
								end)
							end
						end)
					end
				end
			end
		end
	end
end

-- ---------------- mid-air collision ----------------
function H.Collision(p)
	if typeof(p) ~= "Vector3" then return end
	local f = piece(fxFolder, Vector3.one * 6, CFrame.new(p), Color3.fromRGB(255, 190, 110), Enum.Material.Neon, Enum.PartType.Ball)
	f.CastShadow = false
	TweenService:Create(f, TweenInfo.new(0.35), { Size = Vector3.one * 14, Transparency = 1 }):Play()
	Debris:AddItem(f, 0.4)
	local a = piece(fxFolder, Vector3.one * 0.2, CFrame.new(p), Color3.new(), nil); a.Transparency = 1
	local e = emitter(a, TEX_SMOKE, Color3.fromRGB(30, 28, 26), { 4, 12 }, 3, 0, 2)
	e:Emit(16)
	Debris:AddItem(a, 4)
	sound("rbxassetid://18304900722", p, 1.4, 0.8)
end

-- ---------------- the camp radio ----------------
-- A field radio set up on a crate at the base camp: it picks up your own pilots - their calls over the
-- static as the fight goes on above (contact, breaks, the weave, a kill, a man going down). All of it real
-- recorded radio voices and screams (Pro Sound Effects), put through a narrow, crackling 1940s radio sound,
-- so it's the urgency you hear rather than the words. Heard only from close by.
local RADIO = {
	Static = "rbxassetid://8028069841",
	Chatter = { "rbxassetid://9113733793", "rbxassetid://9113733528", "rbxassetid://9113734085", "rbxassetid://9113733131",
		"rbxassetid://9125792640", "rbxassetid://9125792652", "rbxassetid://9125792327", "rbxassetid://9125792333" },
	-- (men's cries - Pro Sound Effects "Male Screams in Pain" / "Male Scream, Death Cry" - each with its own
	-- level, matched to the radio voices so neither is louder than a man shouting on the set)
	Scream = { { "rbxassetid://9116455270", 0.3 }, { "rbxassetid://9125652949", 0.16 } },
	Shout = "rbxassetid://9118910037",
	Guns = "rbxassetid://9116358356",
}
local radioSet = { Model = nil, Speaker = nil, Lamp = nil, Area = nil, Busy = false, Bed = nil }
local function radioFilter(s, hard, soft)
	local eq = Instance.new("EqualizerSoundEffect"); eq.LowGain = soft and -14 or -28; eq.MidGain = soft and 0 or 5; eq.HighGain = soft and -30 or (hard and -22 or -16); eq.Parent = s
	local di = Instance.new("DistortionSoundEffect"); di.Level = soft and 0.25 or (hard and 0.7 or 0.5); di.Parent = s
end
local function buildRadio()
	local area = player:GetAttribute("Area")
	if radioSet.Area == area and radioSet.Model and radioSet.Model.Parent then return end
	if radioSet.Model then radioSet.Model:Destroy(); radioSet.Model = nil end
	radioSet.Area = area
	local A = area and workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(area)
	local Z = A and A:FindFirstChild("Zones")
	local asm = Z and (Z:FindFirstChild("CampAssembly") or Z:FindFirstChild("RallyPoint"))
	if not asm then return end
	-- a clear, flat spot near the assembly point (nothing else standing there)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { workspace:FindFirstChild("Squads") or workspace, fxFolder }
	local spot
	for _, off in { Vector3.new(14, 0, 10), Vector3.new(-14, 0, 10), Vector3.new(14, 0, -10), Vector3.new(-14, 0, -10), Vector3.new(20, 0, 0), Vector3.new(-20, 0, 0), Vector3.new(0, 0, 18) } do
		local p = asm.Position + off
		local h = workspace:Raycast(p + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), rp)
		if h and h.Normal.Y > 0.9 then
			local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = { h.Instance }
			local hits = workspace:GetPartBoundsInBox(CFrame.new(h.Position + Vector3.new(0, 1.6, 0)), Vector3.new(3, 3, 3), op)
			local blocked = false
			for _, q in hits do if q.CanCollide and q.Transparency < 0.9 then blocked = true break end end
			if not blocked then spot = h.Position break end
		end
	end
	if not spot then return end
	local m = Instance.new("Model"); m.Name = "CampRadio"
	local face = CFrame.lookAt(spot, Vector3.new(asm.Position.X, spot.Y, asm.Position.Z))
	local function part(size, cf, col, mat, shape)
		local q = Instance.new("Part"); q.Anchored = true; q.CanCollide = true; q.CanQuery = false; q.CanTouch = false
		q.Size = size; q.CFrame = cf; q.Color = col; q.Material = mat or Enum.Material.SmoothPlastic
		if shape then q.Shape = shape end
		q.TopSurface = Enum.SurfaceType.Smooth; q.BottomSurface = Enum.SurfaceType.Smooth; q.Parent = m
		return q
	end
	-- the crate it stands on
	local crate = part(Vector3.new(2.4, 1.5, 1.7), face * CFrame.new(0, 0.75, 0), Color3.fromRGB(112, 86, 56), Enum.Material.WoodPlanks)
	part(Vector3.new(2.46, 0.12, 1.76), face * CFrame.new(0, 1.45, 0), Color3.fromRGB(90, 68, 44), Enum.Material.Wood)
	-- the set: an olive-drab steel case, its front panel facing the camp
	local OD = Color3.fromRGB(82, 88, 60)
	local body = part(Vector3.new(1.7, 1.05, 1.0), face * CFrame.new(0, 2.04, 0.1), OD, Enum.Material.Metal)
	local panel = part(Vector3.new(1.55, 0.92, 0.04), face * CFrame.new(0, 2.04, -0.42), Color3.fromRGB(46, 48, 40), Enum.Material.Metal)
	local speaker = part(Vector3.new(0.05, 0.5, 0.5), face * CFrame.new(-0.42, 2.06, -0.45) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(26, 26, 24), Enum.Material.Fabric, Enum.PartType.Cylinder)
	for k = 0, 2 do
		part(Vector3.new(0.08, 0.18, 0.18), face * CFrame.new(0.18 + k * 0.22, 1.86, -0.46) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(30, 30, 28), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end
	local dial = part(Vector3.new(0.5, 0.2, 0.03), face * CFrame.new(0.4, 2.3, -0.45), Color3.fromRGB(220, 200, 150), Enum.Material.SmoothPlastic)
	dial.Transparency = 0.1
	local lamp = part(Vector3.new(0.1, 0.1, 0.1), face * CFrame.new(0.68, 2.3, -0.45), Color3.fromRGB(90, 60, 20), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	-- the handset hooked on the side, and the whip antenna
	part(Vector3.new(0.18, 0.55, 0.16), face * CFrame.new(0.95, 2.0, 0.1), Color3.fromRGB(28, 28, 26), Enum.Material.SmoothPlastic)
	part(Vector3.new(4.2, 0.05, 0.05), face * CFrame.new(0.7, 4.65, 0.45) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(60, 62, 58), Enum.Material.Metal, Enum.PartType.Cylinder)
	part(Vector3.new(0.18, 0.12, 0.18), face * CFrame.new(0.7, 2.6, 0.45), Color3.fromRGB(40, 40, 38), Enum.Material.Metal)
	m.PrimaryPart = crate
	m.Parent = workspace
	radioSet.Model, radioSet.Speaker, radioSet.Lamp = m, speaker, lamp
	-- the quiet hiss it always has
	local bed = Instance.new("Sound"); bed.SoundId = RADIO.Static; bed.Looped = true; own(bed, "Radio"); bed.Volume = 0.06 * vol("Radio"); bed.PlaybackSpeed = 0.9
	bed.RollOffMode = Enum.RollOffMode.Linear; bed.RollOffMinDistance = 4; bed.RollOffMaxDistance = 18; bed.Parent = speaker; radioFilter(bed); bed:Play()
	radioSet.Bed = bed
end
player:GetAttributeChangedSignal("Area"):Connect(function() task.delay(2, buildRadio) end)
task.delay(6, buildRadio)
-- one clip, through the radio
local function radioClip(id, vol0, dur, pitch, from, hard, soft)
	local sp = radioSet.Speaker
	if not sp or not sp.Parent then return 0 end
	local s = Instance.new("Sound"); own(s, "Radio"); s.SoundId = id; s.Volume = vol0 * vol("Radio"); s.PlaybackSpeed = pitch or 1
	-- (only heard close by: full volume within a few studs, fading to nothing by 24)
	s.RollOffMode = Enum.RollOffMode.Linear; s.RollOffMinDistance = 4; s.RollOffMaxDistance = 24; s.Parent = sp; radioFilter(s, hard, soft)
	if from then s.TimePosition = from end
	s:Play()
	if dur then task.delay(dur, function() s:Stop(); s:Destroy() end) else Debris:AddItem(s, 15) end
	return dur or 3
end
local function squelch() radioClip(RADIO.Static, 0.9, 0.18, 1.6, math.random() * 15, true) end
-- a transmission: the squelch, then what's said (or screamed), then the squelch again
local radioQueue = {}
local PRIORITY = { Down = 3, Collision = 3, Splash = 2, AceSeen = 2, AceUp = 1, Deck = 2, Weave = 1, Tail = 1, Break = 1, Tally = 0, Pass = 0 }
local function transmit(ev, info)
	if not radioSet.Speaker or not radioSet.Speaker.Parent then return end
	radioSet.Busy = true
	if radioSet.Lamp then radioSet.Lamp.Material = Enum.Material.Neon; radioSet.Lamp.Color = Color3.fromRGB(255, 170, 60) end
	if radioSet.Bed then radioSet.Bed.Volume = 0.16 * vol("Radio") end
	squelch(); task.wait(0.2)
	local urgent = ev == "Tail" or ev == "Break" or ev == "Weave" or ev == "Deck"
	local clip = RADIO.Chatter[math.random(#RADIO.Chatter)]
	if ev == "Down" or ev == "Collision" then
		-- the last call: a scrap of voice, the scream, the guns or the crash - and the carrier cut off
		radioClip(clip, 0.8, 0.7, 1.15, math.random() * 4)
		task.wait(0.55)
		-- (a man's cry, low and muffled through the set - not a shriek: pitched a touch down, the highs cut, quiet)
		local sc = RADIO.Scream[math.random(#RADIO.Scream)]
		radioClip(sc[1], sc[2], 2.2, 0.9 + math.random() * 0.05, nil, false, true)
		if ev == "Down" then radioClip(RADIO.Guns, 0.35, 0.8, 1.6) end
		task.wait(1.6)
		radioClip(RADIO.Static, 1.0, 0.6, 1.2, math.random() * 15, true)
		task.wait(0.7)
	else
		local len = (ev == "Tally" or ev == "Pass") and (1.2 + math.random() * 0.8) or (1.8 + math.random() * 1.4)
		radioClip(clip, urgent and 0.9 or 0.7, len, urgent and 1.12 or 1.0, math.random() * 4)
		if urgent then radioClip(RADIO.Guns, 0.25, 0.5, 1.7) end
		if ev == "Splash" then task.wait(len * 0.6); radioClip(RADIO.Shout, 0.6, 1.0, 1.05) end
		task.wait(len)
	end
	squelch(); task.wait(0.25)
	if radioSet.Lamp then radioSet.Lamp.Material = Enum.Material.SmoothPlastic; radioSet.Lamp.Color = Color3.fromRGB(90, 60, 20) end
	if radioSet.Bed then radioSet.Bed.Volume = 0.06 * vol("Radio") end
	radioSet.Busy = false
end
task.spawn(function()
	while true do
		if #radioQueue > 0 and not radioSet.Busy then
			table.sort(radioQueue, function(a, b) return a[3] > b[3] end)
			local r = table.remove(radioQueue, 1)
			if os.clock() - r[4] < 6 then pcall(transmit, r[1], r[2]) end
		else
			task.wait(0.2)
		end
	end
end)
function H.Radio(ev, info)
	info = info or {}
	-- only our own pilots are on our frequency (and a kill is called by the man who made it)
	if ev ~= "Splash" and ev ~= "Down" and info.Side and info.Side ~= "Allied" then return end
	if ev == "Down" and info.Fighter == false and math.random() < 0.5 then return end
	if not radioSet.Speaker then buildRadio() end
	local pr = PRIORITY[ev] or 0
	-- (the chatter is throttled; the important calls always get through)
	if pr == 0 and (#radioQueue > 0 or radioSet.Busy or math.random() < 0.5) then return end
	if #radioQueue > 4 then table.remove(radioQueue) end
	table.insert(radioQueue, { ev, info, pr, os.clock() })
end

Fx.OnClientEvent:Connect(function(kind, sub, ...)
	if kind ~= "SupportPlane" then return end
	local h = H[sub]
	if h then local ok, err = pcall(h, ...); if not ok then warn("[SupportFX] " .. tostring(sub) .. ": " .. tostring(err)) end end
end)

-- ---------------- recon / spotting markers ----------------
local marks = {}
task.spawn(function()
	while true do
		local t = workspace:GetServerTimeNow()
		local seen = {}
		local function scan(f)
			if not f then return end
			for _, m in f:GetChildren() do
				local ru = m:GetAttribute("ReconUntil")
				local hum = m:FindFirstChildOfClass("Humanoid")
				if ru and ru > t and not (hum and hum.Health <= 0) and not m:GetAttribute("Destroyed") then
					seen[m] = true
					if not marks[m] then
						local head = m:FindFirstChild("Head") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
						if head then
							local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(20, 20); bb.AlwaysOnTop = true; bb.Adornee = head
							bb.StudsOffset = Vector3.new(0, hum and 2.2 or 4.5, 0)
							local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.fromScale(1, 1); l.Text = hum and "▼" or "◆"
							l.TextColor3 = Color3.fromRGB(255, 190, 60); l.TextScaled = true; l.Font = Enum.Font.GothamBlack; l.TextStrokeTransparency = 0.2; l.Parent = bb
							bb.Parent = pg
							marks[m] = bb
						end
					end
				end
			end
		end
		-- (SessionView renames this battle's enemy folders to plain names - a party member's battle too)
		scan(workspace:FindFirstChild("Enemies_" .. player.UserId) or workspace:FindFirstChild("Enemies"))
		local sq = workspace:FindFirstChild("Squads")
		scan(sq and (sq:FindFirstChild("_Axis_" .. player.UserId) or sq:FindFirstChild("_Axis")))
		for m, bb in marks do if not seen[m] then bb:Destroy(); marks[m] = nil end end
		task.wait(0.3)
	end
end)

--[[
	SupportClient.DigInPlace - the player's side of dig-in defences (slice 1, Coder 14 Dec 2026; the Dig-in Defences note).
	SupportClient places a dig-in like an emplacement (ghost, turning, PLACE / CONFIRM); this adds what's its own:
	  E                while placing: the next type. Only that: calling a dig-in in is the DIG IN card on the support
	                   menu's DEFENSIVE tab, like every other support item (owner, 16 Dec 2026: E used to start placing too)
	  pad Y            while placing: the next type (bound above everything, so the tank's look-behind and the
	                   platoon's map / drive stay quiet - SquadClient is already off while aiming)
	  phone TYPE       the 5th button of the placing strip (it sat over the banner and hid its red reason, v2339 review)
	  M.Check          green / red and why (Squads.DigInRules plus counts, teams, cooldown, Manpower)
	  site boards      over each of your own works: progress, men left, SEND SAPPERS when its team was wiped out,
	                   CALL OFF while it's stuck or frozen (thumb-sized buttons: 44 px)
	  dirt             clods thrown up while a team is digging (this client only)
	  HIDDEN           over your tanks while they're settled under a net (attribute UnderNet)
  M.SnapYaw / M.Pivot   a dug pit turns in quarters, square to its ground; a net on a finished pit sits over it
  holes            DigInHoles: this client cuts the ground under every dug pit of its battle
  Slice 2 (14 Dec 2026): five types (tank pit built-up / dug, infantry cover, wall, net); the ghost wears the
  front's season skin, as the server's model will (DigInRules.Season / Skin; on Tunisia's rock ground the sangar)
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local player = Players.LocalPlayer
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local S = require(SQ:WaitForChild("Support"))
local Rules = require(SQ:WaitForChild("DigInRules"))
local Ranks = require(SQ:WaitForChild("Ranks"))
local ZoneMap = require(SQ:WaitForChild("ZoneMap"))
local Input = require(SQ:WaitForChild("InputMode"))
local Cmd = SQ:WaitForChild("SupportCmd")

local M = {}
local DEF = S.ById.DigIn
local BASE_NAME, BASE_COST = DEF.Name, DEF.Cost
local cur = 1
local ctx
local function offered()
	local o = {}
	for _, t in Rules.Types do if not t.Off then table.insert(o, t) end end
	return o
end
function M.Type()
	local o = offered()
	if cur > #o then cur = 1 end
	return o[cur]
end
-- while placing, the order reads as the type picked (the banner shows its name and price)
local function apply()
	local t = M.Type()
	DEF.Name = t.Name .. " (" .. (t.Short or t.Form) .. ")"
	DEF.Cost = t.Cost
end
local function restore() DEF.Name, DEF.Cost = BASE_NAME, BASE_COST end
-- what the ghost is drawn from: the type's look-alike; a net over a finished dug pit is the low net, as the
-- server makes it (DigIn Use: over.Dug -> CamoNet_Summer_Low). lastOver is the pit the last Pivot snapped onto
local lastOver = nil
local lastMat = nil       -- the ground's material under the last pivot (only looked at where a skin cares: the desert)
local skinned = {}        -- "<template>@<season>" -> a skinned copy (never parented)
function M.GhostSource()
	local f = SQ:FindFirstChild("DigInModels")
	local t = M.Type()
	local low = t.Kind == "Net" and lastOver and lastOver.Dug and f and f:FindFirstChild("CamoNet_Summer_Low")
	local src = low or (f and f:FindFirstChild(t.Template))
	if not src then return nil end
	-- (the front's skin: SupportClient clones what this returns and rebuilds the ghost when its name changes)
	local season = Rules.Season(ZoneMap.Area, lastMat)
	if season == "Summer" then return src end
	local key = src.Name .. "@" .. season
	local c = skinned[key]
	if not c or c.Parent ~= nil then
		c = src:Clone(); c.Name = key
		Rules.Skin(c, season)
		skinned[key] = c
	end
	return c
end
local function now() return workspace:GetServerTimeNow() end

-- the ray / overlap filters: SupportClient's, plus every battle's dig-in works
local function params()
	local rp = ctx.RayParams()
	local ex = rp.FilterDescendantsInstances
	for _, f in workspace:GetChildren() do if f.Name:sub(1, 6) == "DigIn_" then table.insert(ex, f) end end
	local gc = workspace:FindFirstChild("GroundCut"); if gc then table.insert(ex, gc) end
	rp.FilterDescendantsInstances = ex
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = ex
	return rp, op
end
-- the works already out in this battle (spacing, and the pits a net can go over)
local function sites()
	local out = {}
	for _, f in workspace:GetChildren() do
		if f.Name:sub(1, 6) == "DigIn_" then
			for _, m in f:GetChildren() do
				local t = Rules.ById[m:GetAttribute("Type") or ""]
				if t then
					local _, _, r = Rules.Footprint(t)
					local cf = m:GetPivot()
					local lv = cf.LookVector
					table.insert(out, { Pos = cf.Position, R = r, Pit = t.Kind == "Pit", Done = m:GetAttribute("State") == "Done",
						Yaw = math.atan2(-lv.X, -lv.Z), Dug = Rules.NeedsHole(t) })
				end
			end
		end
	end
	return out
end
-- the shell holes near p in this battle (a pit may not touch one; the server checks its own crater list)
local function craters(A, p)
	local out = {}
	if not A then return out end
	local mine = "Junk_" .. tostring(player:GetAttribute("BattleId") or player.UserId)
	for _, f in A:GetChildren() do
		if f.Name == "Junk" or f.Name == mine then
			for _, c in f:GetChildren() do
				local r = c.Name == "Crater" and c:IsA("Model") and c:GetAttribute("R")
				local pp = r and c.PrimaryPart
				if pp and math.abs(pp.Position.X - p.X) < 40 and math.abs(pp.Position.Z - p.Z) < 40 then
					table.insert(out, { X = pp.Position.X, Z = pp.Position.Z, R = r })
				end
			end
		end
	end
	return out
end
-- the ground's own hit under p (for a dug pit's square)
local function groundHit(p)
	local rp = params()
	return workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), rp)
end
function M.SnapYaw(p, yaw)
	local t = M.Type()
	if Rules.NeedsHole(t) or #Rules.Holes(t) > 0 then return Rules.SnapYaw(t, groundHit(p), yaw) end
	if t.Kind == "Net" then local _, y = Rules.Snap(t, p, yaw, sites()); return y end
	return yaw
end
function M.Pivot(p, yaw)
	local p2, y2, over = Rules.Snap(M.Type(), p, yaw, sites())
	lastOver = over
	if Rules.Season(ZoneMap.Area, nil) == "Desert" then
		local h = groundHit(p2)
		lastMat = h and h.Material or nil
	else
		lastMat = nil
	end
	return CFrame.new(p2) * CFrame.Angles(0, y2, 0)
end
function M.Check(p, hit, yaw)
	local t = M.Type()
	local own = player:GetAttribute("N_DigIn") or 0
	if own >= DEF.Max then return false, "you have " .. DEF.Max .. " standing already" end
	local cap = Ranks.MaxFor(DEF, player:GetAttribute("Rebirths") or 0, player:GetAttribute("PartySize")) or DEF.Max
	if (player:GetAttribute("N_DigInParty") or 0) >= cap then return false, "your party has " .. cap .. " standing" end
	if (player:GetAttribute("DigInTeams") or 0) >= 2 then return false, "both sapper teams are busy" end
	local cd = (player:GetAttribute("CD_DigIn_" .. t.Id) or 0) - now()
	if cd > 0 then return false, "ready in " .. math.ceil(cd) .. " s" end
	local rp, op = params()
	local ss = sites()
	local A = workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(ZoneMap.Area or "")
	local over
	p, yaw, over = Rules.Snap(t, p, yaw, ss)
	local ok, why = Rules.Check(t, p, hit, yaw, { ZoneMap = ZoneMap, Ray = rp, Overlap = op,
		Area = A, Sites = ss, Over = over, Craters = craters(A, p) })
	if not ok then return false, why end
	if (player:GetAttribute("Manpower") or 0) < t.Cost then return false, "not enough Manpower" end
	return true, why
end
-- the banner's line about changing type
function M.Hint()
	local o = offered()
	if #o < 2 then return "" end
	local nxt = o[cur % #o + 1]
	local key = Input.Gamepad() and ("(" .. Input.Pad("Y") .. ")") or (Input.Mode() == "Touch" and "TYPE" or "E")
	-- (two kinds of tank pit: say which)
	return "  ·  " .. key .. ": " .. nxt.Name:lower() .. (nxt.Kind == "Pit" and (" (" .. (nxt.Short or nxt.Form) .. ")") or "") .. " instead"
end
local typeBtn
local function cycle()
	local o = offered()
	if #o < 2 then return end
	cur = cur % #o + 1
	apply()
	if typeBtn then typeBtn.Text = "TYPE: " .. M.Type().Name:upper() .. "  >" end
	ctx.Remake()
end
local function placing() local a = ctx.Active(); return a ~= nil and a.Id == "DigIn" end

-- ---------- site boards, dirt, HIDDEN ----------
local pg = player:WaitForChild("PlayerGui")
-- (a Folder, not a ScreenGui: a BillboardGui inside another LayerCollector never draws - the boards and HIDDEN tags
--  were all there and Enabled but invisible, Play 14 Dec. Made again if a respawn ever clears it.)
local boardGui
local function boardFolder()
	if not boardGui or boardGui.Parent ~= pg then
		boardGui = Instance.new("Folder"); boardGui.Name = "DigInBoards"; boardGui.Parent = pg
	end
	return boardGui
end
boardFolder()
local boards = {}         -- model -> { Gui, Bar, Text, Btn, DoneT }
local hidden = {}         -- tank model -> BillboardGui
local fx = Instance.new("Folder"); fx.Name = "DigInFX"; fx.Parent = workspace
local SOIL = { Color3.fromRGB(62, 48, 34), Color3.fromRGB(84, 66, 46), Color3.fromRGB(46, 38, 28) }
local function dirtAt(pos)
	local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false
	a.Transparency = 1; a.Size = Vector3.new(0.2, 0.2, 0.2); a.Position = pos; a.Parent = fx
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(SOIL[math.random(#SOIL)]); e.LightEmission = 0; e.LightInfluence = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 0.22) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.6, 0.9); e.Speed = NumberRange.new(7, 11); e.SpreadAngle = Vector2.new(22, 22)
	e.Acceleration = Vector3.new(0, -34, 0); e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-200, 200)
	e.EmissionDirection = Enum.NormalId.Top; e.Rate = 0; e.Parent = a
	e:Emit(7)
	task.delay(1.5, function() a:Destroy() end)
end
local function makeBoard(m)
	local root = m:FindFirstChild("Root") or m.PrimaryPart
	if not root then return nil end
	-- (220 x 80: 16 px text and 44 px buttons a thumb can hit - the 22 px SEND SAPPERS was too small on a phone)
	local g = Instance.new("BillboardGui"); g.Name = "DigInBoard"; g.Adornee = root; g.Size = UDim2.fromOffset(220, 80)
	-- (not AlwaysOnTop, like the zone labels: AlwaysOnTop boards never showed in Play captures, 14 Dec. High
	--  enough to clear a net's top, 5.2)
	g.StudsOffset = Vector3.new(0, 8, 0); g.MaxDistance = 260; g.AlwaysOnTop = false; g.ResetOnSpawn = false
	g.Active = true -- (a BillboardGui in PlayerGui passes clicks to its buttons only when Active, 14 Dec)
	g.Parent = boardGui
	local t = Instance.new("TextLabel"); t.Size = UDim2.new(1, 0, 0, 20); t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBold
	t.TextSize = 16; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(236, 226, 196); t.TextStrokeTransparency = 0.45; t.Parent = g
	do local c = Instance.new("UITextSizeConstraint"); c.MaxTextSize = 16; c.MinTextSize = 11; c.Parent = t end
	local back = Instance.new("Frame"); back.Size = UDim2.new(0.8, 0, 0, 6); back.Position = UDim2.new(0.1, 0, 0, 23)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 26); back.BackgroundTransparency = 0.2; back.BorderSizePixel = 0; back.Parent = g
	local bar = Instance.new("Frame"); bar.Size = UDim2.fromScale(0, 1); bar.BackgroundColor3 = Color3.fromRGB(150, 196, 110); bar.BorderSizePixel = 0; bar.Parent = back
	local function btn(txt, col)
		local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(148, 44); b.Position = UDim2.fromOffset(0, 34)
		b.BackgroundColor3 = col; b.TextColor3 = Color3.fromRGB(240, 232, 210); b.Font = Enum.Font.GothamBold; b.TextSize = 14
		b.TextWrapped = true; b.Text = txt; b.Visible = false; b.Parent = g
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = b
		return b
	end
	local b = btn("SEND SAPPERS", Color3.fromRGB(120, 92, 40))
	local x = btn("CALL OFF", Color3.fromRGB(112, 50, 42)); x.Size = UDim2.fromOffset(68, 44)
	b.Activated:Connect(function()
		if (m:GetAttribute("ResendAt") or 0) > 0 and now() >= m:GetAttribute("ResendAt") then
			Cmd:FireServer("DigInSite", "Resend", m:GetAttribute("SiteId"))
		end
	end)
	x.Activated:Connect(function() Cmd:FireServer("DigInSite", "Cancel", m:GetAttribute("SiteId")) end)
	return { Gui = g, Bar = bar, Text = t, Btn = b, Off = x }
end
local function boardStep()
	if boardGui.Parent ~= pg then
		boardFolder()
		for m, b in boards do b.Gui:Destroy(); boards[m] = nil end
		for t, g in hidden do g:Destroy(); hidden[t] = nil end
	end
	local seen = {}
	for _, f in workspace:GetChildren() do
		if f.Name:sub(1, 6) == "DigIn_" then
			for _, m in f:GetChildren() do
				local mine = m:GetAttribute("Owner") == player.UserId
				local st = m:GetAttribute("State")
				-- (dirt flies at every battle's works; the board is only over your own)
				if st == "Building" and math.random() < 0.55 then
					local cf = m:GetPivot()
					local side = math.random() < 0.5 and -1 or 1
					dirtAt((cf * CFrame.new(side * (4 + math.random() * 3), 0.6, math.random() * 10 - 6)).Position)
				end
				if mine then
					seen[m] = true
					local b = boards[m]
					if not b then b = makeBoard(m); boards[m] = b end
					if b then
						local pr = m:GetAttribute("Progress") or 0
						local name = (m:GetAttribute("TypeName") or "Field work"):upper()
						b.Bar.Size = UDim2.fromScale(pr, 1)
						b.Btn.Visible = false
						-- (CALL OFF while it's frozen or stuck; beside SEND SAPPERS when that shows, else alone in the middle)
						b.Off.Visible = st == "NoTeam" or (st ~= "Done" and m:GetAttribute("Stalled") == true)
						if st == "Done" then
							b.DoneT = b.DoneT or os.clock()
							b.Text.Text = name .. " · READY"
							b.Gui.Enabled = os.clock() - b.DoneT < 5
						elseif st == "NoTeam" then
							local ra = m:GetAttribute("ResendAt") or 0
							b.Text.Text = name .. " · " .. math.floor(pr * 100) .. "% · " .. (m:GetAttribute("Stuck") and "SAPPERS STUCK" or "SAPPERS LOST")
							b.Text.TextColor3 = Color3.fromRGB(255, 130, 110)
							if ra > 0 then
								b.Btn.Visible = true
								b.Btn.Position = UDim2.fromOffset(0, 34)
								local w = math.ceil(ra - now())
								b.Btn.Text = w > 0 and ("SEND SAPPERS in " .. w .. " s") or "SEND SAPPERS (free)"
								b.Btn.AutoButtonColor = w <= 0
								b.Btn.BackgroundColor3 = w > 0 and Color3.fromRGB(70, 66, 58) or Color3.fromRGB(120, 92, 40)
							end
						else
							local men = m:GetAttribute("Men") or 0
							b.Text.TextColor3 = Color3.fromRGB(236, 226, 196)
							b.Text.Text = name .. " · " .. (m:GetAttribute("Stalled") and "STUCK" or st == "Walking" and "sappers on the way" or (math.floor(pr * 100) .. "% · " .. men .. " men"))
						end
						b.Off.Position = b.Btn.Visible and UDim2.fromOffset(152, 34) or UDim2.fromOffset(76, 34)
					end
				end
			end
		end
	end
	for m, b in boards do if not seen[m] then b.Gui:Destroy(); boards[m] = nil end end
	-- HIDDEN over your own tanks under a settled net
	local sq = workspace:FindFirstChild("Squads")
	local mineF = sq and sq:FindFirstChild(player.Name)
	local hs = {}
	if mineF then
		for _, t in mineF:GetChildren() do
			if t:GetAttribute("UnderNet") then
				hs[t] = true
				if not hidden[t] then
					-- (15 px on a dark plate: the bare 12 px tag was hard to read against grass, v2339 review)
					local g = Instance.new("BillboardGui"); g.Size = UDim2.fromOffset(176, 26); g.StudsOffset = Vector3.new(0, 7.5, 0)
					g.Adornee = t.PrimaryPart or t:FindFirstChildWhichIsA("BasePart"); g.MaxDistance = 220; g.AlwaysOnTop = false; g.Parent = boardGui
					local l = Instance.new("TextLabel"); l.Size = UDim2.fromScale(1, 1); l.BackgroundColor3 = Color3.fromRGB(22, 28, 18); l.BackgroundTransparency = 0.3
					l.Font = Enum.Font.GothamBlack; l.TextSize = 15; l.TextColor3 = Color3.fromRGB(170, 220, 140); l.TextStrokeTransparency = 0.6; l.Text = "HIDDEN UNDER NET"; l.Parent = g
					do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = l end
					hidden[t] = g
				end
			end
		end
	end
	for t, g in hidden do if not hs[t] then g:Destroy(); hidden[t] = nil end end
end

function M.Init(c)
	ctx = c
	task.spawn(function()
		local ok, err = pcall(function() require(script:WaitForChild("DigInHoles")).Start() end)
		if not ok then warn("[DigIn] holes: " .. tostring(err)) end
	end)
	-- E: the next type while placing, and nothing else (owner, 16 Dec 2026: "I only want the swapping of the dig in
	-- options to be E not a keybind to call it in" - E started placing from the battle before; the DIG IN card does that)
	UIS.InputBegan:Connect(function(input, gp)
		if gp or input.KeyCode ~= Enum.KeyCode.E or UIS:GetFocusedTextBox() then return end
		if placing() then cycle() end
	end)
	-- placing: the type follows the pick; pad Y changes it; the phone gets a TYPE button
	-- (the strip's 5th button: SupportClient's strip is 452 wide; it widens by STRIP_ADD while a dig-in is placed.
	--  Where that won't fit at full size - a phone under 652 wide - TYPE goes on a second row under CONFIRM / TURN, so
	--  no button drops below 48 px)
	local STRIP, STRIP_ADD = 452, 160
	local function layout()
		if not typeBtn then return end
		local h = c.RotBar.Size.Y.Offset > 60 and 48 or c.RotBar.Size.Y.Offset
		if workspace.CurrentCamera.ViewportSize.X - 40 >= STRIP + STRIP_ADD then
			c.RotBar.Size = UDim2.fromOffset(STRIP + STRIP_ADD, h)
			typeBtn.Position = UDim2.fromOffset(STRIP + 8, 0)
		else
			c.RotBar.Size = UDim2.fromOffset(STRIP, h * 2 + 8)
			typeBtn.Position = UDim2.fromOffset((STRIP - typeBtn.Size.X.Offset) / 2, h + 8)
		end
	end
	if c.RotBar then
		typeBtn = Instance.new("TextButton"); typeBtn.Name = "DigInType"; typeBtn.Size = UDim2.fromOffset(STRIP_ADD - 8, 48); typeBtn.Position = UDim2.fromOffset(STRIP + 8, 0)
		typeBtn.BackgroundColor3 = Color3.fromRGB(96, 84, 52); typeBtn.TextColor3 = Color3.fromRGB(240, 232, 210); typeBtn.Font = Enum.Font.GothamBold
		typeBtn.TextSize = 15; typeBtn.TextScaled = true; typeBtn.TextWrapped = true; typeBtn.ZIndex = 5; typeBtn.Visible = false; typeBtn.Parent = c.RotBar
		do local k = Instance.new("UITextSizeConstraint"); k.MaxTextSize = 15; k.MinTextSize = 10; k.Parent = typeBtn end
		do local k = Instance.new("UIPadding"); k.PaddingLeft = UDim.new(0, 6); k.PaddingRight = UDim.new(0, 6); k.Parent = typeBtn end
		local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0, 8); cr.Parent = typeBtn
		typeBtn.Activated:Connect(function() if placing() then cycle() end end)
	end
	local function onTargeting()
		if player:GetAttribute("Targeting") and placing() then
			apply()
			if typeBtn then
				typeBtn.Visible = true; typeBtn.Text = "TYPE: " .. M.Type().Name:upper() .. "  >"
				layout()
			end
			CAS:BindActionAtPriority("DigInCycle", function(_, state)
				if state == Enum.UserInputState.Begin and placing() then cycle() end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 40, Enum.KeyCode.ButtonY)
		else
			CAS:UnbindAction("DigInCycle")
			if typeBtn then typeBtn.Visible = false; c.RotBar.Size = UDim2.fromOffset(STRIP, c.RotBar.Size.Y.Offset > 60 and 48 or c.RotBar.Size.Y.Offset) end
			restore()
		end
	end
	player:GetAttributeChangedSignal("Targeting"):Connect(onTargeting)
	task.spawn(function()
		while true do
			local ok, err = pcall(boardStep)
			if not ok then warn("[DigIn] boards: " .. tostring(err)) task.wait(5) end
			task.wait(0.4)
		end
	end)
end
return M

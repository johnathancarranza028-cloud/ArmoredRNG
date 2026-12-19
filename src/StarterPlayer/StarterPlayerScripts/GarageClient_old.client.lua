--[[
	GarageClient — Supplies counter, the Garage (G) with Supply Crates and the platoon slot picker.
	  Crates: spend Supplies, a reel spins through the possible tanks and stops on your roll.
	  Platoon: pick a slot (1-6), then a tank you own for the nation you're fighting for on this front.
	  The supply-depot crates in camp (ProximityPrompt "SupplyDepot") open it too.
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local PPS = game:GetService("ProximityPromptService")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local C = require(SQ:WaitForChild("TankCatalog"))
local ZoneMap = require(SQ:WaitForChild("ZoneMap"))
local Garage = SQ:WaitForChild("Garage")
local Feed = SQ:WaitForChild("SupplyFeed")
local Previews = SQ:WaitForChild("TankPreviews")
local player = Players.LocalPlayer

local COL = {
	Panel = Color3.fromRGB(28, 30, 26), Panel2 = Color3.fromRGB(40, 43, 37), Text = Color3.fromRGB(235, 232, 220),
	Dim = Color3.fromRGB(150, 150, 140), Gold = Color3.fromRGB(240, 200, 90), Accent = Color3.fromRGB(120, 140, 70),
}
local STD = Color3.fromRGB(120, 125, 115)
local TYPE_NAME = { Light = "Light tank", Medium = "Medium tank", Heavy = "Heavy tank", SPG = "Assault gun", TD = "Tank destroyer" }
local function rarCol(id) local r = C.Rarity(id); return r and r.Color or STD end
local function corner(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o end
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
	b.BorderSizePixel = 0; b.Parent = parent; corner(b, 6); return b
end
-- a slowly turning 3D view of a tank
local spinning = {}
local function viewport(parent, id, spin)
	local vf = Instance.new("ViewportFrame"); vf.Size = UDim2.fromScale(1, 1); vf.BackgroundTransparency = 1
	vf.Ambient = Color3.fromRGB(150, 150, 150); vf.LightColor = Color3.fromRGB(255, 245, 230); vf.LightDirection = Vector3.new(-1, -1.4, -0.6)
	vf.Parent = parent
	local src = Previews:FindFirstChild(id)
	if not src then return vf end
	local m = src:Clone(); m.Parent = vf
	local cf, size = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() - cf.Position)
	local cam = Instance.new("Camera"); cam.FieldOfView = 32; vf.CurrentCamera = cam; cam.Parent = vf
	local r = size.Magnitude * 1.25
	local ang = math.rad(215)
	local function place()
		cam.CFrame = CFrame.lookAt(Vector3.new(math.sin(ang) * r, r * 0.42, math.cos(ang) * r), Vector3.new(0, -size.Y * 0.1, 0))
	end
	place()
	if spin then spinning[vf] = function(dt) ang += dt * 0.5; place() end end
	vf.Destroying:Connect(function() spinning[vf] = nil end)
	return vf
end
RunService.RenderStepped:Connect(function(dt) for vf, f in spinning do if vf.Parent then f(dt) end end end)

local gui = Instance.new("ScreenGui"); gui.Name = "Garage"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

-- ---------------- HUD: Supplies + GARAGE button ----------------
local hud = frame(gui, UDim2.fromOffset(250, 40), UDim2.new(1, -262, 0, 58), COL.Panel, 0.15); corner(hud, 8)
local supLbl = label(hud, "Supplies 0", UDim2.new(0, 140, 1, 0), UDim2.fromOffset(10, 0), 16, COL.Gold)
supLbl.TextXAlignment = Enum.TextXAlignment.Left
local garBtn = button(hud, "GARAGE [G]", UDim2.fromOffset(96, 30), UDim2.fromOffset(148, 5), Color3.fromRGB(150, 110, 40))
local saveDot = label(hud, "", UDim2.fromOffset(240, 14), UDim2.fromOffset(6, 40), 11, COL.Dim, Enum.Font.Gotham)
saveDot.TextXAlignment = Enum.TextXAlignment.Left
local function refreshHud()
	supLbl.Text = "Supplies  " .. (player:GetAttribute("Supplies") or 0)
	if player:GetAttribute("ProfileLoaded") and not player:GetAttribute("Saving") then saveDot.Text = "progress not saving (DataStore offline)" else saveDot.Text = "" end
end
player:GetAttributeChangedSignal("Supplies"):Connect(refreshHud)
player:GetAttributeChangedSignal("Saving"):Connect(refreshHud)
player:GetAttributeChangedSignal("ProfileLoaded"):Connect(refreshHud)
refreshHud()
-- safe zone badge (base camp: your tanks can't shoot or be shot; the platoon can only be changed here)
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
task.spawn(function()
	while true do
		local b = atBase()
		safeBadge.Visible = b
		gui:SetAttribute("AtBase", b)
		task.wait(0.4)
	end
end)
-- earnings feed
local feedY = 0
Feed.OnClientEvent:Connect(function(amount, reason)
	if amount == 0 then
		local banner = label(gui, reason or "", UDim2.fromOffset(520, 44), UDim2.new(0.5, -260, 0, 150), 22, COL.Gold, Enum.Font.GothamBlack)
		banner.BackgroundColor3 = COL.Panel; banner.BackgroundTransparency = 0.2; corner(banner, 8)
		task.delay(5, function() TweenService:Create(banner, TweenInfo.new(1), { TextTransparency = 1, BackgroundTransparency = 1 }):Play(); task.wait(1.1); banner:Destroy() end)
		state = nil
		return
	end
	local l = label(gui, "+" .. amount .. "  " .. (reason or ""), UDim2.fromOffset(250, 20), UDim2.new(1, -262, 0, 104 + feedY), 14, COL.Gold)
	l.TextXAlignment = Enum.TextXAlignment.Right; l.TextStrokeTransparency = 0.5
	feedY = (feedY + 20) % 100
	TweenService:Create(l, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1, Position = l.Position - UDim2.fromOffset(0, 18) }):Play()
	task.delay(2.5, function() l:Destroy() end)
end)

-- ---------------- the Garage window ----------------
local win = frame(gui, UDim2.fromOffset(780, 500), UDim2.fromScale(0.5, 0.5), COL.Panel, 0.04)
win.AnchorPoint = Vector2.new(0.5, 0.5); win.Visible = false; corner(win, 10); stroke(win, Color3.fromRGB(90, 90, 70), 2)
local sizer = Instance.new("UIScale"); sizer.Parent = win
local function fit()
	local vp = workspace.CurrentCamera.ViewportSize
	sizer.Scale = math.min(1, (vp.X - 24) / 780, (vp.Y - 24) / 500)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit); fit()
local title = label(win, "GARAGE", UDim2.fromOffset(200, 40), UDim2.fromOffset(18, 6), 22, COL.Text, Enum.Font.GothamBlack)
title.TextXAlignment = Enum.TextXAlignment.Left
local winSup = label(win, "", UDim2.fromOffset(200, 40), UDim2.new(1, -260, 0, 6), 17, COL.Gold)
winSup.TextXAlignment = Enum.TextXAlignment.Right
local closeBtn = button(win, "X", UDim2.fromOffset(36, 32), UDim2.new(1, -46, 0, 10), Color3.fromRGB(120, 50, 40))
local tabCrate = button(win, "SUPPLY CRATES", UDim2.fromOffset(160, 32), UDim2.fromOffset(200, 10), COL.Panel2)
local tabPlat = button(win, "PLATOON", UDim2.fromOffset(120, 32), UDim2.fromOffset(366, 10), COL.Panel2)
local body = frame(win, UDim2.new(1, -24, 1, -64), UDim2.fromOffset(12, 52), COL.Panel, 1)

local state = nil   -- last snapshot from the server
local function pull()
	local ok, s = pcall(function() return Garage:InvokeServer("Get") end)
	if ok and s then state = s end
	return state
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
		local fg = frame(bg, UDim2.fromScale(math.clamp(r[2], 0.05, 1), 1), nil, COL.Accent); corner(fg, 4)
	end
end

-- ---------------- tab: crates ----------------
local opening = false
local doOpen = nil
local function frontFaction() return (state and state.Front) or (ZoneMap.Def and ZoneMap.Def.Player) or "USSR" end
local function showCrates()
	body:ClearAllChildren()
	tabCrate.BackgroundColor3 = Color3.fromRGB(80, 86, 64); tabPlat.BackgroundColor3 = COL.Panel2
	local faction = frontFaction()
	local crate = C.Crates[faction]
	if not crate then
		doOpen = nil
		label(body, "No Supply Crates on this front — the " .. faction .. " platoon is issued its tanks.\nSoviet crates open on the Soviet fronts, US crates on the American ones.", UDim2.new(1, -40, 0, 80), UDim2.fromOffset(20, 120), 15, COL.Dim)
		return
	end
	-- odds column
	local odds = frame(body, UDim2.fromOffset(230, 300), UDim2.fromOffset(0, 0), COL.Panel2); corner(odds, 8)
	label(odds, crate.Name:upper(), UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 6), 15)
	local y = 40
	for _, r in C.Rarities do
		local names = {}
		for _, id in C.Pool(faction) do if C.Tanks[id].Rarity == r.Id then table.insert(names, C.Tanks[id].Name .. " (" .. C.Tanks[id].Type .. ")") end end
		local sw = frame(odds, UDim2.fromOffset(10, 34), UDim2.fromOffset(10, y), r.Color); corner(sw, 3)
		local a1 = label(odds, r.Id .. "  " .. r.Chance .. "%", UDim2.fromOffset(190, 16), UDim2.fromOffset(28, y), 13, r.Color)
		a1.TextXAlignment = Enum.TextXAlignment.Left
		local b1 = label(odds, table.concat(names, ", "), UDim2.fromOffset(190, 16), UDim2.fromOffset(28, y + 17), 12, COL.Text, Enum.Font.Gotham)
		b1.TextXAlignment = Enum.TextXAlignment.Left
		y += 46
	end
	label(odds, "Duplicates are scrapped for Supplies.", UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, y), 11, COL.Dim, Enum.Font.Gotham)
	-- reel area
	local reelBox = frame(body, UDim2.new(1, -246, 0, 170), UDim2.fromOffset(246, 0), Color3.fromRGB(18, 19, 17)); corner(reelBox, 8)
	reelBox.ClipsDescendants = true
	local strip = frame(reelBox, UDim2.fromOffset(10, 150), UDim2.fromOffset(0, 10), COL.Panel, 1)
	local marker = frame(reelBox, UDim2.new(0, 3, 1, 0), UDim2.new(0.5, -1, 0, 0), COL.Gold)
	marker.ZIndex = 5; marker.Visible = false
	local hint = label(reelBox, "Earn Supplies by destroying vehicles, capturing zones, knocking out enemies and clearing areas.", UDim2.new(1, -40, 1, 0), UDim2.fromOffset(20, 0), 15, COL.Dim)
	local result = frame(body, UDim2.new(1, -246, 0, 196), UDim2.fromOffset(246, 180), COL.Panel2); corner(result, 8)
	local openBtn = button(body, "OPEN CRATE   ·   " .. C.CratePrice .. " Supplies", UDim2.fromOffset(230, 48), UDim2.fromOffset(0, 314), Color3.fromRGB(160, 116, 40))
	openBtn.Name = "OpenCrate"; openBtn.TextSize = 15
	local err = label(body, "", UDim2.fromOffset(230, 40), UDim2.fromOffset(0, 366), 12, Color3.fromRGB(240, 120, 100), Enum.Font.Gotham)
	local function canAfford() return (player:GetAttribute("Supplies") or 0) >= C.CratePrice end
	local function refreshBtn()
		openBtn.AutoButtonColor = canAfford() and not opening
		openBtn.BackgroundColor3 = (canAfford() and not opening) and Color3.fromRGB(160, 116, 40) or Color3.fromRGB(70, 66, 58)
	end
	refreshBtn()
	local conn = player:GetAttributeChangedSignal("Supplies"):Connect(refreshBtn)
	body.ChildRemoved:Once(function() conn:Disconnect() end)
	local function card(parent, id, x)
		local t = C.Tanks[id]
		local c = frame(parent, UDim2.fromOffset(116, 150), UDim2.fromOffset(x, 0), COL.Panel2); corner(c, 6)
		stroke(c, rarCol(t.Rarity), 2)
		frame(c, UDim2.new(1, 0, 0, 6), UDim2.new(0, 0, 1, -6), rarCol(t.Rarity))
		local vb = frame(c, UDim2.new(1, 0, 0, 104), nil, COL.Panel, 1)
		viewport(vb, id)
		label(c, t.Name, UDim2.new(1, -6, 0, 18), UDim2.fromOffset(3, 106), 14)
		label(c, t.Rarity .. " · " .. t.Type, UDim2.new(1, -6, 0, 14), UDim2.fromOffset(3, 124), 11, rarCol(t.Rarity), Enum.Font.Gotham)
		return c
	end
	local function weighted()
		local tot = 0; for _, r in C.Rarities do tot += r.Chance end
		local x = math.random() * tot
		for _, r in C.Rarities do x -= r.Chance; if x <= 0 then
			for _, id in C.Pool(faction) do if C.Tanks[id].Rarity == r.Id then return id end end
		end end
		return C.Pool(faction)[1]
	end
	local function showResult(res)
		result:ClearAllChildren(); corner(result, 8)
		local t = C.Tanks[res.Tank]
		local col = rarCol(t.Rarity)
		local vb = frame(result, UDim2.fromOffset(250, 186), UDim2.fromOffset(6, 5), COL.Panel, 1)
		viewport(vb, res.Tank, true)
		label(result, t.Rarity:upper() .. "  ·  " .. t.Type:upper(), UDim2.fromOffset(250, 18), UDim2.fromOffset(262, 8), 13, col, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
		label(result, t.Name, UDim2.fromOffset(250, 28), UDim2.fromOffset(262, 24), 24, COL.Text, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
		local tag = res.New and "NEW TANK — assign it in PLATOON" or ("Duplicate — scrapped for +" .. res.Refund .. " Supplies")
		label(result, tag, UDim2.fromOffset(250, 16), UDim2.fromOffset(262, 52), 12, res.New and Color3.fromRGB(150, 240, 130) or COL.Gold).TextXAlignment = Enum.TextXAlignment.Left
		local sb = frame(result, UDim2.fromOffset(240, 120), UDim2.fromOffset(262, 72), COL.Panel, 1)
		statBars(sb, t, 0)
		stroke(result, col, 2)
	end
	doOpen = function()
		if opening then return end
		if not canAfford() then err.Text = "Not enough Supplies — destroy vehicles, capture zones and clear areas to earn more." return end
		err.Text = ""; opening = true; refreshBtn()
		local ok, res = pcall(function() return Garage:InvokeServer("OpenCrate", faction) end)
		if not ok or not res or res.Error then
			err.Text = (res and res.Error) or "Couldn't open the crate"; opening = false; refreshBtn() return
		end
		state = res.State or state
		hint.Visible = false; marker.Visible = true
		strip:ClearAllChildren()
		result:ClearAllChildren(); corner(result, 8)
		local N, WIN, W = 44, 38, 122
		for k = 1, N do card(strip, k == WIN and res.Tank or weighted(), (k - 1) * W) end
		strip.Size = UDim2.fromOffset(N * W, 150)
		local boxW = reelBox.AbsoluteSize.X / sizer.Scale
		strip.Position = UDim2.fromOffset(boxW / 2 - 58, 10)
		local stopX = boxW / 2 - ((WIN - 1) * W + 58) + math.random(-40, 40)
		local tw = TweenService:Create(strip, TweenInfo.new(5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(stopX, 10) })
		tw:Play(); tw.Completed:Wait()
		TweenService:Create(strip, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Position = UDim2.fromOffset(boxW / 2 - ((WIN - 1) * W + 58), 10) }):Play()
		task.wait(0.4)
		showResult(res)
		opening = false; refreshBtn()
	end
	openBtn.Activated:Connect(doOpen)
end

-- ---------------- tab: platoon ----------------
local selSlot = 1
local showPlatoon
function showPlatoon()
	body:ClearAllChildren()
	tabPlat.BackgroundColor3 = Color3.fromRGB(80, 86, 64); tabCrate.BackgroundColor3 = COL.Panel2
	local s = state or pull()
	if not s then label(body, "Loading…", UDim2.fromScale(1, 1)) return end
	local faction = frontFaction()
	local slots = s.Slots[faction] or {}
	local unlocked = s.Unlocked or 1
	if selSlot > unlocked then selSlot = 1 end
	local base = atBase()
	local hdr = label(body, base and ("Platoon on this front (" .. faction .. ") — pick an unlocked slot, then one of your tanks. Locked slots use the issued tank.")
		or "You're out in the field — return to the BASE CAMP (safe zone) to change your platoon.", UDim2.new(1, 0, 0, 20), nil, 12, base and COL.Dim or Color3.fromRGB(240, 140, 110), Enum.Font.Gotham)
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	for i = 1, 6 do
		local id = slots[i] or C.Defaults[faction]
		local t = C.Tanks[id]
		local locked = i > unlocked
		local b = Instance.new("TextButton"); b.Name = "Slot" .. i; b.Text = ""; b.Size = UDim2.fromOffset(120, 98); b.Position = UDim2.fromOffset((i - 1) * 126, 24)
		b.BackgroundColor3 = (i == selSlot and not locked) and Color3.fromRGB(70, 76, 56) or COL.Panel2; b.BorderSizePixel = 0; b.Parent = body; corner(b, 6)
		stroke(b, (i == selSlot and not locked) and COL.Gold or (locked and Color3.fromRGB(70, 70, 66) or rarCol(t.Rarity)), (i == selSlot and not locked) and 2.5 or 1.5)
		local vb = frame(b, UDim2.new(1, 0, 0, 62), nil, COL.Panel, 1)
		local vf = viewport(vb, id)
		if locked then vf.ImageTransparency = 0.55 end
		label(b, "#" .. i .. "  " .. t.Short, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 62), 13)
		local mine = (s.Owned[id] or 0) > 0
		label(b, locked and "issued · locked" or (mine and t.Type or "issued · " .. t.Type), UDim2.new(1, 0, 0, 12), UDim2.fromOffset(0, 79), 11, locked and COL.Dim or rarCol(t.Rarity), Enum.Font.Gotham)
		if locked then
			local lockL = label(b, "🔒", UDim2.fromOffset(26, 26), UDim2.fromOffset(4, 4), 18)
			if i == unlocked + 1 then
				local cost = (s.SlotCosts or C.SlotCosts)[i]
				local ub = button(b, "UNLOCK  " .. cost, UDim2.fromOffset(104, 24), UDim2.fromOffset(8, 30), Color3.fromRGB(150, 110, 40))
				ub.Name = "Unlock"; ub.TextSize = 12; ub.ZIndex = 3
				ub.Activated:Connect(function()
					local ok, res = pcall(function() return Garage:InvokeServer("UnlockSlot") end)
					if ok and res and res.State then state = res.State; selSlot = res.Unlocked or selSlot; showPlatoon()
					elseif ok and res and res.Error then ub.Text = res.Error:sub(1, 22) end
				end)
			end
		else
			b.Activated:Connect(function() selSlot = i; showPlatoon() end)
		end
	end
	-- the collection for this nation
	local list = {}
	for id, t in C.Tanks do if t.Faction == faction and C.Rarity(t.Rarity) then table.insert(list, id) end end
	local order = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5 }
	table.sort(list, function(a1, b1) return order[C.Tanks[a1].Rarity] < order[C.Tanks[b1].Rarity] end)
	local grid = frame(body, UDim2.new(0, 470, 0, 300), UDim2.fromOffset(0, 130), COL.Panel, 1)
	local info = frame(body, UDim2.new(1, -482, 0, 300), UDim2.fromOffset(482, 130), COL.Panel2); corner(info, 8)
	local function showInfo(id)
		info:ClearAllChildren(); corner(info, 8)
		local t = C.Tanks[id]
		label(info, t.Name, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 6), 20, COL.Text, Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Left
		label(info, (t.Rarity == "Issue" and "Issued" or t.Rarity) .. "  ·  " .. (TYPE_NAME[t.Type] or t.Type) .. "  ·  " .. (t.Year or ""), UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 30), 12, rarCol(t.Rarity)).TextXAlignment = Enum.TextXAlignment.Left
		local g = t.Gun and C.Guns[t.Gun]
		local gl = label(info, g and string.format("%s · %d mm pen · side armour %d mm", g.Name, g.Pen, t.SideArmour or 0) or "", UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 46), 11, COL.Text, Enum.Font.Gotham)
		gl.TextXAlignment = Enum.TextXAlignment.Left
		local bl = label(info, t.Blurb or C.TypeInfo[t.Type] or "", UDim2.new(1, -16, 0, 44), UDim2.fromOffset(8, 62), 11, COL.Dim, Enum.Font.Gotham)
		bl.TextXAlignment = Enum.TextXAlignment.Left; bl.TextYAlignment = Enum.TextYAlignment.Top
		local sb = frame(info, UDim2.new(1, -16, 0, 130), UDim2.fromOffset(8, 110), COL.Panel, 1); statBars(sb, t, 0)
		local copies = s.Owned[id] or 0
		label(info, copies > 0 and ("Owned  ×" .. copies) or "Locked — find it in a Supply Crate", UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 246), 12, copies > 0 and COL.Text or COL.Dim).TextXAlignment = Enum.TextXAlignment.Left
	end
	for k, id in list do
		local t = C.Tanks[id]
		local owned = (s.Owned[id] or 0) > 0
		local b = Instance.new("TextButton"); b.Name = "Tank_" .. id; b.Text = ""; b.Size = UDim2.fromOffset(150, 140)
		b.Position = UDim2.fromOffset(((k - 1) % 3) * 158, math.floor((k - 1) / 3) * 148)
		b.BackgroundColor3 = COL.Panel2; b.BorderSizePixel = 0; b.Parent = grid; corner(b, 6)
		stroke(b, owned and rarCol(t.Rarity) or Color3.fromRGB(70, 70, 66), 1.5)
		local vb = frame(b, UDim2.new(1, 0, 0, 92), nil, COL.Panel, 1)
		local vf = viewport(vb, id)
		if not owned then vf.ImageColor3 = Color3.fromRGB(25, 25, 25) end
		label(b, owned and t.Name or "???", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 94), 14, owned and COL.Text or COL.Dim)
		label(b, t.Rarity .. " · " .. t.Type, UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 114), 11, rarCol(t.Rarity), Enum.Font.Gotham)
		b.MouseEnter:Connect(function() showInfo(id) end)
		b.Activated:Connect(function()
			showInfo(id)
			if not owned or selSlot > unlocked then return end
			if not atBase() then hdr.Text = "Return to the BASE CAMP (safe zone) to change your platoon."; hdr.TextColor3 = Color3.fromRGB(240, 140, 110) return end
			local ok, res = pcall(function() return Garage:InvokeServer("SetSlot", faction, selSlot, id) end)
			if ok and res and res.State then
				state = res.State
				if selSlot < unlocked then selSlot += 1 end
				showPlatoon()
			end
		end)
	end
	if #list == 0 then
		label(grid, "No crate tanks for this nation — its platoon is issued.", UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 150), 13, COL.Dim, Enum.Font.Gotham)
	end
	showInfo(slots[selSlot] or C.Defaults[faction])
end

local tab = "Crates"
local function open(which)
	tab = which or tab
	win.Visible = true; setSupText(); gui:SetAttribute("Open", true); gui:SetAttribute("Tab", tab)
	task.spawn(function() pull(); if win.Visible and tab == "Platoon" and not opening then showPlatoon() end end)
	if tab == "Crates" then showCrates() else showPlatoon() end
end
local function close() if not opening then win.Visible = false; body:ClearAllChildren(); gui:SetAttribute("Open", false) end end
tabCrate.Activated:Connect(function() if not opening then tab = "Crates"; gui:SetAttribute("Tab", tab); showCrates() end end)
tabPlat.Activated:Connect(function() if not opening then tab = "Platoon"; gui:SetAttribute("Tab", tab); showPlatoon() end end)
closeBtn.Activated:Connect(close)
garBtn.Activated:Connect(function() if win.Visible then close() else open() end end)
UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.G then if win.Visible then close() else open() end end
end)
PPS.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "SupplyDepot" then open("Crates") end
end)
ZoneMap.Changed:Connect(function() if win.Visible and tab == "Platoon" then showPlatoon() end end)
-- other UI (tutorial, map) can open the garage: PlayerGui.Garage.Open:Fire("Crates" | "Platoon")
local openEv = Instance.new("BindableEvent"); openEv.Name = "Open"; openEv.Parent = gui
openEv.Event:Connect(function(which, spin)
	open(which)
	if spin and which == "Crates" and doOpen then task.spawn(doOpen) end
end)

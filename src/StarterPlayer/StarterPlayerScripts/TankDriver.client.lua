--[[
	TankDriver — take one of your platoon's tanks yourself (War Thunder / WoT style controls).
	  F (or the DRIVE button)   climb into the selected tank (or the nearest one) / climb out again
	  W / S                     throttle forward / reverse        A / D   steer
	  Mouse                     aim (the turret follows at its real traverse speed)
	  Right mouse / Shift       gunner's sight on / off           Wheel   zoom (camera / sight)
	  Left mouse                fire the main gun                 Space (hold)   coaxial machine gun
	  1-9                       load a different shell            C (hold)  look around without moving the gun
                            (two guns in the turret - Maus, Nb.Fz., M6A1: the big gun's rounds first, then the
                             second gun's, e.g. 75 mm APHE 1 HE 2 | 37 mm APHE 3 HE 4; fire alternates big -> small)
	  X                         smoke launchers (if fitted)
	Controller (console / pad on PC):  left stick drive · right stick aim · RT fire · LT sight · LB (hold) machine gun
	  RB smoke · D-pad ◀▶ shell, ▲▼ zoom · B climb out.   (On foot: hold Y to climb in - tap Y is still the map.)
	Phone: joystick bottom-left drives, drag anywhere else to aim, on-screen FIRE / SIGHT / MG / SMOKE / EXIT,
	  tap a shell to load it.
	The server does everything that matters (SquadServer drive + TankCombat.PlayerStep): traverse and
	elevation limits, dispersion, reload, armour. The sight shows where the gun really points (the circle) and,
	over an enemy, what your loaded round would do to the plate under the crosshair at that angle.
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local player = Players.LocalPlayer
local Squads = game.ReplicatedStorage:WaitForChild("Squads")
local Command = Squads:WaitForChild("SquadCommand")
local TankInput = Squads:WaitForChild("TankInput")
local squadsFolder = workspace:WaitForChild("Squads")
local cam = workspace.CurrentCamera
local Input = require(Squads:WaitForChild("InputMode"))

local SHELL_NAME = { AP = "AP", APHE = "APHE", APCR = "APCR", HE = "HE", HEAT = "HEAT", APBC = "APBC", APCBC = "APCBC" }
local ZOOMS = { 70 / 2.5, 70 / 5 }       -- the gunner's sight: 2.5x and 5x (TZF 9b / TMFD / M70 class)
local BASE_FOV = 70

-- ---------- gui ----------
local gui = Instance.new("ScreenGui"); gui.Name = "TankHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.DisplayOrder = 5; gui.Enabled = false; gui.Parent = player:WaitForChild("PlayerGui")
local function frame(parent, size, pos, col, tr)
	local f = Instance.new("Frame"); f.Size = size; f.Position = pos or UDim2.new(); f.BackgroundColor3 = col or Color3.new(0, 0, 0)
	f.BackgroundTransparency = tr or 0; f.BorderSizePixel = 0; f.Parent = parent
	return f
end
local function label(parent, text, size, pos, ts, col)
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = size; l.Position = pos; l.Text = text
	l.Font = Enum.Font.GothamBold; l.TextSize = ts or 14; l.TextColor3 = col or Color3.fromRGB(235, 232, 215)
	l.TextStrokeTransparency = 0.45; l.Parent = parent
	return l
end
-- the gunner's sight: everything outside a round eyepiece is black (one huge stroke round a circle)
local scope = frame(gui, UDim2.fromScale(1, 1), UDim2.new(), nil, 1); scope.Name = "Scope"; scope.Visible = false
local eye = frame(scope, UDim2.fromScale(0.86, 0.86), UDim2.fromScale(0.5, 0.5), nil, 1)
eye.AnchorPoint = Vector2.new(0.5, 0.5)
local ar = Instance.new("UIAspectRatioConstraint"); ar.Parent = eye
local ec = Instance.new("UICorner"); ec.CornerRadius = UDim.new(0.5, 0); ec.Parent = eye
local es = Instance.new("UIStroke"); es.Thickness = 3000; es.Color = Color3.new(0, 0, 0); es.Parent = eye
local rim = frame(eye, UDim2.fromScale(1, 1), UDim2.new(), nil, 1)
local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0.5, 0); rc.Parent = rim
local rs = Instance.new("UIStroke"); rs.Thickness = 10; rs.Color = Color3.fromRGB(20, 22, 18); rs.Transparency = 0.15; rs.Parent = rim
-- reticle: the German-style triangle with stadia marks either side (the range scale is the gunner's job)
local RET = Color3.fromRGB(20, 20, 20)
local ret = frame(eye, UDim2.fromScale(1, 1), UDim2.new(), nil, 1)
local function retBar(x, y, w, h, col)
	local b = frame(ret, UDim2.fromOffset(w, h), UDim2.new(0.5, x, 0.5, y), col or RET)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	return b
end
-- (each vehicle's own sight - its real telescope's reticle and magnification - is drawn by Squads.GunSights when
--  you take the tank; the aim point is exactly the eyepiece's centre)
local GunSights = require(Squads:WaitForChild("GunSights"))
local sightFor, sightUI = nil, nil
local curSight = GunSights.Sights["TZF 5f"]
local Catalog = require(Squads:WaitForChild("TankCatalog"))
local zoomLbl = label(scope, "2.5x", UDim2.fromOffset(80, 20), UDim2.new(0.5, 150, 0.5, 200), 14)
-- where the gun really points (it lags the crosshair by the turret's traverse speed)
local gunDot = frame(gui, UDim2.fromOffset(22, 22), UDim2.new(), nil, 1); gunDot.AnchorPoint = Vector2.new(0.5, 0.5)
local gdc = Instance.new("UICorner"); gdc.CornerRadius = UDim.new(0.5, 0); gdc.Parent = gunDot
local gds = Instance.new("UIStroke"); gds.Thickness = 2; gds.Color = Color3.fromRGB(255, 255, 255); gds.Parent = gunDot
-- the crosshair (third person) / the penetration indicator (both views)
local cross = frame(gui, UDim2.fromOffset(40, 40), UDim2.fromScale(0.5, 0.5), nil, 1); cross.AnchorPoint = Vector2.new(0.5, 0.5)
local crossBars = {}
for _, d in { { 0, -12, 2, 10 }, { 0, 12, 2, 10 }, { -12, 0, 10, 2 }, { 12, 0, 10, 2 } } do
	local b = frame(cross, UDim2.fromOffset(d[3], d[4]), UDim2.new(0.5, d[1], 0.5, d[2]), Color3.new(1, 1, 1))
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	local st = Instance.new("UIStroke"); st.Thickness = 1; st.Color = Color3.new(0, 0, 0); st.Transparency = 0.4; st.Parent = b
	table.insert(crossBars, b)
end
-- (all the gun's read-outs sit above and beside the crosshair: below it is your own turret in the chase view)
local penLbl = label(gui, "", UDim2.fromOffset(600, 18), UDim2.new(0.5, -300, 0.5, -76), 13)
local penSub = label(gui, "", UDim2.fromOffset(600, 16), UDim2.new(0.5, -300, 0.5, -58), 12, Color3.fromRGB(215, 215, 200))
-- reload under the crosshair
local relBack = frame(gui, UDim2.fromOffset(90, 4), UDim2.new(0.5, 40, 0.5, 20), Color3.fromRGB(20, 20, 20), 0.35)
local relFill = frame(relBack, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(240, 210, 90))
local relLbl = label(gui, "", UDim2.fromOffset(200, 16), UDim2.new(0.5, 40, 0.5, 26), 12)
relLbl.TextXAlignment = Enum.TextXAlignment.Left
-- (the turret's second gun: its own reload under the first)
local relBack2 = frame(gui, UDim2.fromOffset(90, 4), UDim2.new(0.5, 40, 0.5, 46), Color3.fromRGB(20, 20, 20), 0.35)
local relFill2 = frame(relBack2, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(240, 210, 90))
local relLbl2 = label(gui, "", UDim2.fromOffset(200, 16), UDim2.new(0.5, 40, 0.5, 52), 12)
relLbl2.TextXAlignment = Enum.TextXAlignment.Left
relBack2.Visible = false; relLbl2.Visible = false
-- what the last round did
local hitLbl = label(gui, "", UDim2.fromOffset(700, 34), UDim2.new(0.5, -350, 0.5, -150), 26)
hitLbl.Font = Enum.Font.GothamBlack; hitLbl.TextTransparency = 1; hitLbl.TextStrokeTransparency = 1
local hitSub = label(gui, "", UDim2.fromOffset(700, 18), UDim2.new(0.5, -350, 0.5, -118), 14)
hitSub.TextTransparency = 1; hitSub.TextStrokeTransparency = 1
local msgLbl = label(gui, "", UDim2.fromOffset(700, 20), UDim2.new(0.5, -350, 0.5, -36), 14, Color3.fromRGB(255, 200, 120))
-- bottom left: the tank
local panel = frame(gui, UDim2.fromOffset(300, 128), UDim2.new(0, 16, 1, -186), Color3.fromRGB(24, 26, 20), 0.25)
local pc = Instance.new("UICorner"); pc.CornerRadius = UDim.new(0, 8); pc.Parent = panel
local nameLbl = label(panel, "", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 6), 15); nameLbl.TextXAlignment = Enum.TextXAlignment.Left
local hpBack = frame(panel, UDim2.new(1, -16, 0, 7), UDim2.fromOffset(8, 30), Color3.fromRGB(40, 40, 36))
local hpFill = frame(hpBack, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(110, 210, 90))
local spdLbl = label(panel, "", UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 42), 13); spdLbl.TextXAlignment = Enum.TextXAlignment.Left
local crewLbl = label(panel, "", UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 60), 12, Color3.fromRGB(200, 210, 185)); crewLbl.TextXAlignment = Enum.TextXAlignment.Left
local gunLbl = label(panel, "", UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 78), 12, Color3.fromRGB(200, 210, 185)); gunLbl.TextXAlignment = Enum.TextXAlignment.Left
local keysLbl = label(panel, "", UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 102), 11, Color3.fromRGB(240, 200, 90)); keysLbl.TextXAlignment = Enum.TextXAlignment.Left
keysLbl.TextScaled = true
do local c = Instance.new("UITextSizeConstraint"); c.MaxTextSize = 11; c.MinTextSize = 7; c.Parent = keysLbl end
-- hull / turret direction (as seen from above, relative to where you look)
local dial = frame(panel, UDim2.fromOffset(54, 54), UDim2.new(1, -62, 0, 40), nil, 1)
local hullIco = frame(dial, UDim2.fromOffset(20, 32), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(160, 170, 140), 0.1); hullIco.AnchorPoint = Vector2.new(0.5, 0.5)
-- (a GUI object turns about its own centre: the barrel is the top half of a frame centred on the turret)
local turIco = frame(dial, UDim2.fromOffset(3, 52), UDim2.fromScale(0.5, 0.5), nil, 1); turIco.AnchorPoint = Vector2.new(0.5, 0.5)
frame(turIco, UDim2.new(1, 0, 0.5, 0), UDim2.new(), Color3.fromRGB(255, 230, 120))
local turHub = frame(dial, UDim2.fromOffset(12, 12), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(255, 230, 120)); turHub.AnchorPoint = Vector2.new(0.5, 0.5)
local thc = Instance.new("UICorner"); thc.CornerRadius = UDim.new(0.5, 0); thc.Parent = turHub
-- bottom centre: the ammunition
local ammoBar = frame(gui, UDim2.fromOffset(860, 50), UDim2.new(0.5, -430, 1, -62), nil, 1)
local al = Instance.new("UIListLayout"); al.FillDirection = Enum.FillDirection.Horizontal; al.HorizontalAlignment = Enum.HorizontalAlignment.Center
al.VerticalAlignment = Enum.VerticalAlignment.Bottom; al.SortOrder = Enum.SortOrder.LayoutOrder; al.Padding = UDim.new(0, 6); al.Parent = ammoBar
local ammoCards = {}
local ammoExtras = {}   -- the gun headings and the divider between two guns' rounds

-- ---------- state ----------
local model, root
local camYaw, camPitch, dist = 0, -0.22, 16
local scoped, zoom = false, 1
local function buildSight()
	local id = model and model:GetAttribute("TankId") or ""
	if sightFor == id and sightUI then return end
	if sightUI then sightUI.Destroy() end
	curSight = GunSights.For(id, Catalog.Tanks and Catalog.Tanks[id])
	sightUI = GunSights.Draw(ret, curSight)
	sightFor = id
	table.clear(ZOOMS)
	for _, z in curSight.Zooms do table.insert(ZOOMS, BASE_FOV / z) end
	zoom = math.clamp(zoom or 1, 1, #ZOOMS)
end
local freeLook = false
local lastAim
local sendT = 0
local reloadDur, lastReloadEnd = 8, 0
local reloadDur2 = 4
local lastAutoFire = 0
local hiddenParts = {}
-- (the default control module, if this place has one: WASD drives the tank now, not the man)
local controls
task.spawn(function()
	local pm = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
	if pm then pcall(function() controls = require(pm):GetControls() end) end
end)

local function shells(which)
	local s = model and model:GetAttribute(which == 2 and "Shells2" or "Shells")
	if not s or s == "" then return {} end
	return s:split(",")
end
-- the real rounds: "APHE" -> { name = "PzGr 39", desc = "APCBC-HE", pen = 162 }
local function roundInfo(which)
	local out = {}
	local s = model and model:GetAttribute(which == 2 and "ShellNames2" or "ShellNames") or ""
	for _, e in s:split(";") do
		local sh, rest = e:match("^(%w+)=(.+)$")
		if sh then
			local p = rest:split("|")
			out[sh] = { name = p[1], desc = p[2], pen = tonumber(p[3]) }
		end
	end
	return out
end
-- one card per round. The loaded one is unmistakable: filled gold with dark text, a bright border, a little
-- taller, and "LOADED" over it; the rest sit dimmed. With two guns in the turret the bar is split in two -
-- the big gun's rounds (keys 1, 2...) then the second gun's (the next keys), each under its calibre.
local function cardText(b, on)
	local kb = Input.Mode() == "KeyboardMouse" and not Input.Gamepad()
	local key = b:GetAttribute("Key")
	local sh = b:GetAttribute("Shell")
	local sub = on and "#3A3218" or "#BFC7AE"
	local t = (kb and key and ("[" .. key .. "] ") or "") .. (b:GetAttribute("Name") or sh) .. '\n<font size="10" color="' .. sub .. '">' .. (b:GetAttribute("Sub") or sh)
	if sh == "APCR" and model then t ..= " · " .. tostring(model:GetAttribute(b:GetAttribute("Which") == 2 and "APCR2" or "APCR") or 0) .. " left" end
	return t .. "</font>"
end
local function styleCard(b, on)
	if b:GetAttribute("On") == on and b.Text ~= "" and b:GetAttribute("Shell") ~= "APCR" then return end
	b:SetAttribute("On", on)
	b.Size = on and UDim2.fromOffset(112, 48) or UDim2.fromOffset(104, 40)
	b.BackgroundColor3 = on and Color3.fromRGB(222, 178, 52) or Color3.fromRGB(40, 42, 34)
	b.BackgroundTransparency = on and 0 or 0.35
	b.TextColor3 = on and Color3.fromRGB(28, 24, 10) or Color3.fromRGB(205, 203, 188)
	local st = b:FindFirstChildOfClass("UIStroke")
	if st then st.Enabled = true; st.Thickness = on and 3 or 1; st.Color = on and Color3.fromRGB(255, 244, 170) or Color3.fromRGB(90, 92, 78); st.Transparency = on and 0 or 0.3 end
	local tag = b:FindFirstChild("Loaded")
	if tag then tag.Visible = on end
	local want = cardText(b, on)
	if b.Text ~= want then b.Text = want end
end
local function buildAmmo()
	for _, c in ammoCards do c:Destroy() end
	table.clear(ammoCards)
	for _, c in ammoExtras do c:Destroy() end
	table.clear(ammoExtras)
	local twin = #shells(2) > 0
	local order, key = 0, 0
	local function heading(text)
		order += 1
		local l = Instance.new("TextLabel"); l.Size = UDim2.fromOffset(58, 40); l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBlack; l.TextSize = 13; l.TextColor3 = Color3.fromRGB(255, 225, 140); l.TextStrokeTransparency = 0.4
		l.Text = text; l.TextWrapped = true; l.LayoutOrder = order; l.Parent = ammoBar
		table.insert(ammoExtras, l)
	end
	for which = 1, twin and 2 or 1 do
		if twin then
			if which == 2 then
				order += 1
				local d = Instance.new("Frame"); d.Size = UDim2.fromOffset(3, 40); d.BackgroundColor3 = Color3.fromRGB(235, 232, 215); d.BackgroundTransparency = 0.3
				d.BorderSizePixel = 0; d.LayoutOrder = order; d.Parent = ammoBar
				table.insert(ammoExtras, d)
			end
			local cal = model and model:GetAttribute(which == 2 and "Gun2Cal" or "Gun1Cal")
			heading(cal and (tostring(math.floor(cal + 0.5)) .. " mm") or (which == 2 and "2nd gun" or "Main"))
		end
		local info = roundInfo(which)
		for _, sh in shells(which) do
			key += 1; order += 1
			local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(104, 40); b.BackgroundColor3 = Color3.fromRGB(40, 42, 34)
			b.BackgroundTransparency = 0.35; b.Font = Enum.Font.GothamBold; b.TextColor3 = Color3.fromRGB(205, 203, 188)
			b.RichText = true; b.TextSize = 12; b.AutoButtonColor = true; b.LayoutOrder = order; b.Text = ""
			local ri = info[sh]
			b:SetAttribute("Name", ri and ri.name or (SHELL_NAME[sh] or sh))
			b:SetAttribute("Sub", (ri and ri.desc or sh) .. ((ri and ri.pen and ri.pen > 0) and (" · " .. ri.pen .. " mm") or ""))
			b:SetAttribute("Shell", sh); b:SetAttribute("Which", which); b:SetAttribute("Key", key <= 9 and key or nil)
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 5); c.Parent = b
			local st = Instance.new("UIStroke"); st.Thickness = 1; st.Color = Color3.fromRGB(90, 92, 78); st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = b
			local tag = Instance.new("TextLabel"); tag.Name = "Loaded"; tag.Size = UDim2.new(1, 0, 0, 14); tag.Position = UDim2.fromOffset(0, -16)
			tag.BackgroundTransparency = 1; tag.Font = Enum.Font.GothamBlack; tag.TextSize = 11; tag.Text = "▼ LOADED"
			tag.TextColor3 = Color3.fromRGB(255, 226, 110); tag.TextStrokeTransparency = 0.3; tag.Visible = false; tag.Parent = b
			b.Parent = ammoBar
			b.Activated:Connect(function() Command:FireServer(which == 2 and "TShell2" or "TShell", sh) end)
			table.insert(ammoCards, b)
			styleCard(b, false)
		end
	end
end
-- a number key: whichever card carries it
local function loadKey(n)
	for _, b in ammoCards do
		if b:GetAttribute("Key") == n then
			Command:FireServer(b:GetAttribute("Which") == 2 and "TShell2" or "TShell", b:GetAttribute("Shell"))
			return
		end
	end
end
local function hideOwn(on)
	if on then
		if not model then return end
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and not hiddenParts[p] then hiddenParts[p] = true; p.LocalTransparencyModifier = 1 end
		end
		-- (and its camouflage net's swinging copies, which NetSway draws outside the model: they hung across the
		--  gunsight)
		local nf = workspace:FindFirstChild("NetFX")
		for _, h in (nf and nf:GetChildren() or {}) do
			local of = h:FindFirstChild("Of")
			if of and of.Value == model then
				for _, p in h:GetDescendants() do
					if p:IsA("BasePart") and not hiddenParts[p] then hiddenParts[p] = true; p.LocalTransparencyModifier = 1 end
				end
			end
		end
	else
		for p in hiddenParts do if p.Parent then p.LocalTransparencyModifier = 0 end end
		table.clear(hiddenParts)
	end
end
local pendingLook
local function setScope(on)
	-- (the view moves from behind the tank to the gunner's eyepiece: keep looking at the same spot)
	if (on and model ~= nil) ~= scoped then pendingLook = lastAim end
	scoped = on and model ~= nil
	if scoped then buildSight() end
	scope.Visible = scoped
	cam.FieldOfView = scoped and ZOOMS[zoom] or BASE_FOV
	zoomLbl.Text = string.format("%gx", curSight.Zooms[zoom] or curSight.Zooms[1])
	hideOwn(scoped)
	for _, b in crossBars do b.Visible = not scoped end
end

-- the gun's real line (the client turns the turret from the server's TY / GP, so the joint frame is the gun)
local function gunLine()
	local tb = model and model:FindFirstChild("Turret") and model.Turret:FindFirstChild("TurretBase")
	local gm = tb and tb:FindFirstChild("GunMotor")
	if not gm or not gm.Part0 then return nil end
	local j = gm.Part0.CFrame * gm.C0
	local len = 3
	local barrel = model.Turret:FindFirstChild("Gun") and model.Turret.Gun:FindFirstChild("Barrel")
	if barrel then
		local f = j.LookVector
		local half = 0.5 * (math.abs(barrel.CFrame.RightVector:Dot(f)) * barrel.Size.X + math.abs(barrel.CFrame.UpVector:Dot(f)) * barrel.Size.Y + math.abs(barrel.CFrame.LookVector:Dot(f)) * barrel.Size.Z)
		len = math.max(1, (barrel.Position - j.Position):Dot(f) + half)
	end
	return j.Position, j.LookVector, len
end
-- the aim ray follows the SHELL's rules exactly (Battle.ShotParams on the server): this battle's collision group,
-- the zone volumes, every avatar and the buildings' nav markers left out. Aiming by different rules than the
-- shell flies by is how a shot could vanish into something the crosshair looked straight through.
-- (a wreck's invisible driving boxes, attribute Collider: the shell flies past them, so the aim does too -
--  found once per map copy)
local colList, colFrom, colT = {}, {}, 0
local function colliders(A)
	-- (SessionView renames this battle's own map copies to the plain names here, and takes the others away)
	local d, b, p = A:FindFirstChild("Dressing"), A:FindFirstChild("Barricades"), A:FindFirstChild("Props")
	-- (and again every 15 s: the copy may still be arriving on this client)
	if colFrom[1] == d and colFrom[2] == b and colFrom[3] == p and os.clock() < colT then return colList end
	colFrom, colList, colT = { d, b, p }, {}, os.clock() + 15
	for _, f in colFrom do for _, x in f:GetDescendants() do if x:IsA("BasePart") and x:GetAttribute("Collider") then table.insert(colList, x) end end end
	return colList
end
local function rayParams()
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local slot = player:GetAttribute("BattleSlot")
	if slot then pcall(function() rp.CollisionGroup = "R" .. slot end) end
	local ex = { model }
	for _, p in Players:GetPlayers() do if p.Character then table.insert(ex, p.Character) end end
	local A = workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(player:GetAttribute("Area") or "")
	if A then
		local z = A:FindFirstChild("Zones"); if z then table.insert(ex, z) end
		local bf = A:FindFirstChild("Buildings_" .. player.UserId) or A:FindFirstChild("Buildings")
		if bf then for _, b in bf:GetChildren() do local n = b:FindFirstChild("Nav"); if n then table.insert(ex, n) end end end
		for _, x in colliders(A) do table.insert(ex, x) end
	end
	local fx = workspace:FindFirstChild("NetFX"); if fx then table.insert(ex, fx) end
	rp.FilterDescendantsInstances = ex
	return rp
end
local rpCache, rpT = nil, 0
local function castAim(origin, dir, maxD)
	if not rpCache or os.clock() > rpT then rpCache = rayParams(); rpT = os.clock() + 1 end
	return workspace:Raycast(origin, dir * maxD, rpCache)
end

-- ---------- phone controls ----------
local touchUI = frame(gui, UDim2.fromScale(1, 1), UDim2.new(), nil, 1); touchUI.Name = "Touch"; touchUI.Visible = false
local joyBase = frame(touchUI, UDim2.fromOffset(150, 150), UDim2.new(0, 40, 1, -200), Color3.fromRGB(20, 22, 18), 0.55)
local jbc = Instance.new("UICorner"); jbc.CornerRadius = UDim.new(0.5, 0); jbc.Parent = joyBase
local jbs = Instance.new("UIStroke"); jbs.Thickness = 2; jbs.Color = Color3.fromRGB(235, 232, 215); jbs.Transparency = 0.5; jbs.Parent = joyBase
local joyThumb = frame(joyBase, UDim2.fromOffset(62, 62), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(235, 232, 215), 0.35)
joyThumb.AnchorPoint = Vector2.new(0.5, 0.5)
local jtc = Instance.new("UICorner"); jtc.CornerRadius = UDim.new(0.5, 0); jtc.Parent = joyThumb
local function tbtn(text, size, pos, col)
	local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(size, size); b.Position = pos; b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.BackgroundColor3 = col; b.BackgroundTransparency = 0.25; b.Text = text; b.Font = Enum.Font.GothamBlack; b.TextSize = size > 90 and 18 or 13
	b.TextColor3 = Color3.fromRGB(245, 240, 225); b.AutoButtonColor = true; b.Parent = touchUI
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = b
	local s = Instance.new("UIStroke"); s.Thickness = 2; s.Color = Color3.fromRGB(0, 0, 0); s.Transparency = 0.4; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = b
	return b
end
local tFire = tbtn("FIRE", 112, UDim2.new(1, -110, 1, -150), Color3.fromRGB(150, 46, 36))
local tSight = tbtn("SIGHT", 74, UDim2.new(1, -230, 1, -110), Color3.fromRGB(46, 70, 90))
local tMG = tbtn("MG", 64, UDim2.new(1, -205, 1, -215), Color3.fromRGB(70, 70, 60))
local tSmoke = tbtn("SMOKE", 60, UDim2.new(1, -310, 1, -270), Color3.fromRGB(84, 84, 88))
local tZoom = tbtn("ZOOM", 56, UDim2.new(1, -300, 1, -180), Color3.fromRGB(46, 70, 90))
local tExit = tbtn("EXIT", 60, UDim2.new(1, -60, 0, 190), Color3.fromRGB(96, 74, 40))
local tLook = tbtn("LOOK", 56, UDim2.new(1, -300, 1, -90), Color3.fromRGB(70, 70, 60))

local function isTouch() return Input.Mode() == "Touch" end
local function isPad() return Input.Gamepad() end
local function hintText()
	local arty = model and model:GetAttribute("IndirectMax") ~= nil
	if isPad() then
		local P = Input.Pad
		return string.format("%s climb out  %s sight  %s fire  %s MG  %s smoke  %s look  D-pad ammo / zoom%s", P("B"), P("LT"), P("RT"), P("LB"), P("RB"), P("Y"), arty and "  R3 artillery" or "")
	elseif isTouch() then return ""
	end
	return "[F] climb out  [RMB] sight  [C] look  [X] smoke" .. (arty and "  [Q] artillery" or "")
end

-- ---------- artillery mode (Q): indirect fire for a howitzer / rocket launcher / dual-role gun ----------
-- Your view stays the chase view and you can keep driving; the gun goes up and lays onto a spot: its bearing is
-- where you look, its range where you hold the view's tilt (look up = farther, down = closer) within the gun's
-- range band. The overhead camera bottom-right shows the ground round that spot - the ring is the fall of shot
-- (green once the gun is laid on it) - and fire (click / RT) sends a round there, at the halt.
local artyMode = false
local artyTarget, artyRange = nil, 0
local artyBox = frame(gui, UDim2.fromOffset(300, 330), UDim2.new(1, -316, 1, -400), Color3.fromRGB(18, 20, 16), 0.1)
artyBox.Visible = false
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = artyBox end
local artyHead = label(artyBox, "ARTILLERY", UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 4), 14, Color3.fromRGB(255, 205, 110))
artyHead.TextXAlignment = Enum.TextXAlignment.Left
local artyStat = label(artyBox, "", UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 22), 12)
artyStat.TextXAlignment = Enum.TextXAlignment.Left
local artyView = Instance.new("ViewportFrame"); artyView.Size = UDim2.new(1, -12, 1, -48); artyView.Position = UDim2.fromOffset(6, 42)
artyView.BackgroundColor3 = Color3.fromRGB(196, 200, 196); artyView.BorderSizePixel = 0
artyView.Ambient = Color3.fromRGB(170, 170, 165); artyView.LightColor = Color3.fromRGB(255, 250, 235); artyView.LightDirection = Vector3.new(-0.4, -1, -0.3)
artyView.Parent = artyBox
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = artyView end
local vcam = Instance.new("Camera"); vcam.FieldOfView = 40; vcam.Parent = artyView; artyView.CurrentCamera = vcam
local vStatic = Instance.new("Model"); vStatic.Name = "Static"; vStatic.Parent = artyView
local vDyn = Instance.new("Model"); vDyn.Name = "Dynamic"; vDyn.Parent = artyView
-- the fall-of-shot ring and the aiming cross
local ring = Instance.new("Part"); ring.Shape = Enum.PartType.Cylinder; ring.Anchored = true; ring.Material = Enum.Material.Neon
ring.Color = Color3.fromRGB(255, 210, 80); ring.Transparency = 0.45; ring.Size = Vector3.new(0.3, 10, 10); ring.Parent = vDyn
local crossA = Instance.new("Part"); crossA.Anchored = true; crossA.Material = Enum.Material.Neon; crossA.Color = Color3.fromRGB(255, 60, 40); crossA.Size = Vector3.new(7, 0.4, 0.6); crossA.Parent = vDyn
local crossB = crossA:Clone(); crossB.Size = Vector3.new(0.6, 0.4, 7); crossB.Parent = vDyn
local builtAt, builtT = nil, 0
local VIEW_R = 62
local function staticFilter(p, A)
	if p.Transparency >= 0.95 then return false end
	local z = A:FindFirstChild("Zones"); if z and p:IsDescendantOf(z) then return false end
	local n = A:FindFirstChild("TankNoGo"); if n and p:IsDescendantOf(n) then return false end
	-- (another player's copy of the buildings: not ours)
	local b = p:FindFirstAncestorWhichIsA("Folder")
	while b and b ~= A do
		if b.Name:sub(1, 10) == "Buildings_" and b.Name ~= "Buildings_" .. player.UserId then return false end
		b = b.Parent and b.Parent:IsA("Folder") and b.Parent or nil
	end
	return true
end
local function rebuildStatic(center)
	vStatic:ClearAllChildren()
	builtAt, builtT = center, os.clock()
	local A = workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(player:GetAttribute("Area") or "")
	if not A then return end
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = { A }
	op.MaxParts = 3000
	local parts = workspace:GetPartBoundsInBox(CFrame.new(center), Vector3.new(VIEW_R * 2.2, 140, VIEW_R * 2.2), op)
	local n = 0
	for _, p in parts do
		if n >= 2200 then break end
		if staticFilter(p, A) then
			local c = p:Clone()
			for _, ch in c:GetChildren() do
				if not (ch:IsA("DataModelMesh") or ch:IsA("Decal") or ch:IsA("SurfaceAppearance")) then ch:Destroy() end
			end
			c.Anchored = true
			c.Parent = vStatic
			n += 1
		end
	end
end
local proxies = {}
local function updateDynamic(center)
	local seen = {}
	for _, d in squadsFolder:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("TankId") and d.PrimaryPart and d:GetAttribute("State") ~= "Destroyed" then
			local p = d.PrimaryPart.Position
			if (Vector3.new(p.X, 0, p.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude < VIEW_R * 1.2 then
				seen[d] = true
				local pr = proxies[d]
				if not pr then
					local hs = d:GetAttribute("HullSize")
					if typeof(hs) ~= "Vector3" then local _, sz = d:GetBoundingBox(); hs = sz end
					pr = Instance.new("Part"); pr.Anchored = true; pr.Size = Vector3.new(hs.X, math.max(1.5, hs.Y), hs.Z)
					local mine = d:GetAttribute("Owner") == player.UserId or d:GetAttribute("Friendly") == true or d:GetAttribute("Side") == "Allied"
					pr.Color = mine and Color3.fromRGB(70, 110, 60) or Color3.fromRGB(60, 62, 64)
					pr.Parent = vDyn
					proxies[d] = pr
				end
				pr.CFrame = d.PrimaryPart.CFrame
			end
		end
	end
	for d, pr in proxies do if not seen[d] then pr:Destroy(); proxies[d] = nil end end
end
-- (the support-call panel on the right moves out of the overhead view's way while it's up)
local supportPanel, supportWas
local function supportFrame()
	if supportPanel and supportPanel.Parent then return supportPanel end
	local g = player.PlayerGui:FindFirstChild("Garage")
	if not g then return nil end
	for _, d in g:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == "SUPPORT" and d.Parent:IsA("Frame") then supportPanel = d.Parent; return supportPanel end
	end
end
local function setArty(on)
	on = on and model ~= nil and model:GetAttribute("IndirectMax") ~= nil
	if on == artyMode then return end
	artyMode = on
	artyBox.Visible = on
	local sp = supportFrame()
	if sp then
		if on then supportWas = sp.Visible; sp.Visible = false
		elseif supportWas ~= nil then sp.Visible = supportWas; supportWas = nil end
	end
	if on then
		setScope(false)
		builtAt = nil
		-- (start with the view tilted to the middle of the range band)
		camPitch = math.rad(-5)
	else
		vStatic:ClearAllChildren()
		for d, pr in proxies do pr:Destroy(); proxies[d] = nil end
	end
end
-- the spot the gun is laid onto: bearing from the view, range from the view's tilt
local function artyAim()
	local mn, mx = model:GetAttribute("IndirectMin") or 30, model:GetAttribute("IndirectMax") or 300
	local f = math.clamp((camPitch - math.rad(-35)) / math.rad(60), 0, 1)
	artyRange = mn + (mx - mn) * f
	local dir = Vector3.new(-math.sin(camYaw), 0, -math.cos(camYaw))
	local p = root.Position + dir * artyRange
	local h = castAim(Vector3.new(p.X, root.Position.Y + 220, p.Z), Vector3.new(0, -1, 0), 400)
	return h and h.Position or Vector3.new(p.X, root.Position.Y, p.Z)
end
local function artyFrame()
	if not (artyMode and model and root) then return end
	local t = artyTarget
	if not t then return end
	if not builtAt or (Vector3.new(t.X, 0, t.Z) - Vector3.new(builtAt.X, 0, builtAt.Z)).Magnitude > 28 or os.clock() - builtT > 6 then rebuildStatic(t) end
	updateDynamic(t)
	local dir = Vector3.new(-math.sin(camYaw), 0, -math.cos(camYaw))
	vcam.CFrame = CFrame.lookAt(t + Vector3.new(0, VIEW_R / math.tan(math.rad(20)), 0), t, dir)
	local spread = model:GetAttribute("IndirectSpread") or 0.035
	local r = 2 + artyRange * spread
	local laid = model:GetAttribute("ArtyLaid") == true
	ring.Size = Vector3.new(0.3, r * 2, r * 2)
	ring.CFrame = CFrame.new(t + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = laid and Color3.fromRGB(90, 235, 90) or Color3.fromRGB(255, 210, 80)
	crossA.CFrame = CFrame.lookAt(t + Vector3.new(0, 0.6, 0), t + Vector3.new(0, 0.6, 0) + dir); crossB.CFrame = crossA.CFrame
	local flight = 1.6 + artyRange / 140
	local reloadLeft = math.max(0, (model:GetAttribute("ReloadEnd") or 0) - workspace:GetServerTimeNow())
	local moving = math.abs(model:GetAttribute("Speed") or 0) > 1
	artyHead.Text = string.format("ARTILLERY  ·  %d m  ·  %.1f s flight", math.floor(artyRange), flight)
	artyStat.Text = moving and "Halt to fire" or (reloadLeft > 0.05 and string.format("Loading - %.1f s", reloadLeft)
		or (laid and "Laid - FIRE" or "Laying the gun...")) .. "   [Q] direct fire"
	artyStat.TextColor3 = (laid and not moving and reloadLeft <= 0.05) and Color3.fromRGB(130, 240, 120) or Color3.fromRGB(235, 220, 180)
end
local function layoutFor()
	local t = isTouch()
	touchUI.Visible = t and model ~= nil
	-- (on a phone the thumbs need the bottom corners: the tank panel moves up top)
	panel.Position = t and UDim2.new(0, 16, 0, 64) or UDim2.new(0, 16, 1, -186)
	keysLbl.Text = hintText()
	for _, b in ammoCards do b.Text = cardText(b, b:GetAttribute("On") == true) end
	local tg = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("TouchGui")
	if tg then tg.Enabled = not (t and model ~= nil) end
end
Input.Changed:Connect(function() if model then layoutFor() end end)

local function enter(m)
	model = m; root = m:WaitForChild("Root", 5)
	rpCache = nil
	if not root then model = nil return end
	camYaw = select(2, root.CFrame:ToEulerAnglesYXZ()); camPitch = -0.1
	local hs = m:GetAttribute("HullSize")
	-- every tank gets the Tiger's chase view: 14 studs back, the eye ~7 studs over the hull's base - close and
	-- low behind the turret (sizing it from each hull put taller / longer tanks' cameras high and far off)
	dist = 14
	gui.Enabled = true
	cam.CameraType = Enum.CameraType.Scriptable
	if controls then controls:Disable() end
	UIS.MouseIconEnabled = false
	buildAmmo()
	setArty(false)
	setScope(false)
	-- (a rocket launcher only ever fires indirect: you climb in straight into artillery mode)
	if m:GetAttribute("IndirectOnly") then setArty(true) end
	nameLbl.Text = (m:GetAttribute("Short") or "Tank") .. "  #" .. tostring(m:GetAttribute("Index") or "")
	lastReloadEnd = m:GetAttribute("ReloadEnd") or 0
	pcall(function() GuiService.SelectedObject = nil end)
	layoutFor()
end
local function leave()
	setArty(false)
	freeLook = false
	tLook.BackgroundColor3 = Color3.fromRGB(70, 70, 60)
	setScope(false)
	hideOwn(false)
	model, root = nil, nil
	gui.Enabled = false
	cam.FieldOfView = BASE_FOV
	cam.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end
	if controls then controls:Enable() end
	UIS.MouseBehavior = Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = true
	layoutFor()
end
local function refreshDriving()
	local i = player:GetAttribute("Driving")
	if not i then if model then leave() end return end
	local f = squadsFolder:WaitForChild(player.Name, 5)
	local m = f and f:WaitForChild("Tank_" .. i, 5)
	if m and m ~= model then if model then leave() end enter(m) end
end
player:GetAttributeChangedSignal("Driving"):Connect(refreshDriving)
task.defer(refreshDriving)

-- ---------- input ----------
local fireHeld = false
local coaxHeld = false            -- controller LB / phone MG button (Space on a keyboard is read directly)
local touchMove = Vector2.zero
local function cycleShell(dir, which)
	local list = shells(which)
	if #list == 0 then return end
	local k = table.find(list, model:GetAttribute(which == 2 and "Shell2" or "Shell") or "") or 1
	Command:FireServer(which == 2 and "TShell2" or "TShell", list[(k - 1 + dir) % #list + 1])
end
local function zoomStep(dir)
	if scoped then
		zoom = math.clamp(zoom + dir, 1, #ZOOMS)
		setScope(true)
	else
		dist = math.clamp(dist - dir * 3, 7, 40)
	end
end
local function climbOut() Command:FireServer("Drive", 0) end
-- free look (keyboard C held, controller Y held, the phone's LOOK button toggled): the gun stays laid where it was
-- while the view goes wherever you like; letting go swings the view back onto the gun
local function beginLook() freeLook = true end
local function endLook()
	if not freeLook then return end
	freeLook = false
	local _, d = gunLine()
	if d then camYaw = math.atan2(-d.X, -d.Z); camPitch = math.asin(math.clamp(d.Y, -1, 1)) - (scoped and 0 or 0.12) end
end
local function smoke() if model then Command:FireServer("Smoke", { model:GetAttribute("Index") }) end end
-- controller
UIS.InputBegan:Connect(function(input)
	if not model or not Input.IsPad(input) then return end
	local kc = input.KeyCode
	-- (placing support or a dig-in: B cancels it, LB / RB turn it, Y changes the dig-in's type - not climb out,
	--  coax, smoke or look behind as well. B used to put the player out of his tank, v2339 review)
	-- (TargetingEnded too: the B that cancels may reach SupportClient first, which clears Targeting)
	if (player:GetAttribute("Targeting") or os.clock() - (player:GetAttribute("TargetingEnded") or 0) < 0.3) and (kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.ButtonR1 or kc == Enum.KeyCode.ButtonY) then return end
	if kc == Enum.KeyCode.ButtonR2 then fireHeld = true; Command:FireServer("TFire")
	elseif kc == Enum.KeyCode.ButtonR3 then setArty(not artyMode)
	elseif kc == Enum.KeyCode.ButtonL2 then if artyMode then setArty(false) end; setScope(not scoped)
	elseif kc == Enum.KeyCode.ButtonL1 then coaxHeld = true
	elseif kc == Enum.KeyCode.ButtonR1 then smoke()
	elseif kc == Enum.KeyCode.ButtonB then climbOut()
	elseif kc == Enum.KeyCode.ButtonY then beginLook()
	elseif kc == Enum.KeyCode.DPadRight then cycleShell(1)
	elseif kc == Enum.KeyCode.DPadLeft then cycleShell(-1)
	elseif kc == Enum.KeyCode.ButtonX then cycleShell(1, 2)   -- (the turret's second gun, where there is one)
	elseif kc == Enum.KeyCode.DPadUp then zoomStep(1)
	elseif kc == Enum.KeyCode.DPadDown then zoomStep(-1)
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.ButtonR2 then fireHeld = false
	elseif input.KeyCode == Enum.KeyCode.ButtonL1 then coaxHeld = false
	elseif input.KeyCode == Enum.KeyCode.ButtonY then endLook() end
end)
local function padSticks()
	local ls, rs = Vector2.zero, Vector2.zero
	if not isPad() then return ls, rs end
	local ok, st = pcall(function() return UIS:GetGamepadState(Enum.UserInputType.Gamepad1) end)
	if ok and st then
		for _, o in st do
			if o.KeyCode == Enum.KeyCode.Thumbstick1 then ls = Vector2.new(o.Position.X, o.Position.Y)
			elseif o.KeyCode == Enum.KeyCode.Thumbstick2 then rs = Vector2.new(o.Position.X, o.Position.Y) end
		end
	end
	-- (a dead zone, then the rest of the throw rescaled so small pushes still do something)
	local function dz(v) local m = v.Magnitude; if m < 0.18 then return Vector2.zero end return v.Unit * math.min(1, (m - 0.18) / 0.82) end
	return dz(ls), dz(rs)
end
-- phone: hold-to-fire / hold-for-MG buttons, joystick, drag to aim
tFire.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then fireHeld = true; Command:FireServer("TFire") end end)
tFire.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then fireHeld = false end end)
tMG.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then coaxHeld = true end end)
tMG.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then coaxHeld = false end end)
tSight.Activated:Connect(function() setScope(not scoped) end)
tZoom.Activated:Connect(function() if scoped then zoom = zoom % #ZOOMS + 1; setScope(true) else dist = dist > 12 and 9 or 16 end end)
tSmoke.Activated:Connect(smoke)
tExit.Activated:Connect(climbOut)
tLook.Activated:Connect(function()
	if freeLook then endLook() else beginLook() end
	tLook.BackgroundColor3 = freeLook and Color3.fromRGB(150, 120, 40) or Color3.fromRGB(70, 70, 60)
end)
local moveTouch, lookTouch, lookLast
local function guiPos(t)
	local inset = GuiService:GetGuiInset()
	return Vector2.new(t.Position.X, t.Position.Y) + inset
end
UIS.TouchStarted:Connect(function(t, gp)
	if not model or gp then return end
	local p = guiPos(t)
	local c = joyBase.AbsolutePosition + joyBase.AbsoluteSize / 2
	if not moveTouch and (p - c).Magnitude < joyBase.AbsoluteSize.X * 0.9 then
		moveTouch = t
	elseif not lookTouch then
		lookTouch, lookLast = t, p
	end
end)
UIS.TouchMoved:Connect(function(t)
	if not model then return end
	local p = guiPos(t)
	if t == moveTouch then
		local c = joyBase.AbsolutePosition + joyBase.AbsoluteSize / 2
		local r = joyBase.AbsoluteSize.X / 2
		local v = (p - c) / r
		if v.Magnitude > 1 then v = v.Unit end
		joyThumb.Position = UDim2.new(0.5, v.X * r, 0.5, v.Y * r)
		touchMove = Vector2.new(v.X, -v.Y)
	elseif t == lookTouch and lookLast then
		local d = p - lookLast
		lookLast = p
		local k = (scoped and (cam.FieldOfView / BASE_FOV) or 1) * 0.0065
		camYaw -= d.X * k
		camPitch = math.clamp(camPitch - d.Y * k, math.rad(-60), math.rad(40))
	end
end)
UIS.TouchEnded:Connect(function(t)
	if t == moveTouch then moveTouch = nil; touchMove = Vector2.zero; joyThumb.Position = UDim2.fromScale(0.5, 0.5) end
	if t == lookTouch then lookTouch, lookLast = nil, nil end
end)
-- keyboard and mouse
UIS.InputBegan:Connect(function(input, gp)
	if not model or Input.IsPad(input) then return end
	if gp and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.Q or kc == Enum.KeyCode.ButtonR3 then setArty(not artyMode)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 or kc == Enum.KeyCode.LeftShift then
		-- (the sight is for direct fire: it takes you out of artillery mode)
		if artyMode then setArty(false) end
		setScope(not scoped)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not gp then fireHeld = true; Command:FireServer("TFire")
	elseif kc == Enum.KeyCode.F then Command:FireServer("Drive", 0)
	elseif kc == Enum.KeyCode.C then freeLook = true
	elseif kc == Enum.KeyCode.X then smoke()
	elseif kc.Value >= Enum.KeyCode.One.Value and kc.Value <= Enum.KeyCode.Nine.Value then
		loadKey(kc.Value - Enum.KeyCode.One.Value + 1)
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then fireHeld = false end
	if input.KeyCode == Enum.KeyCode.C then endLook() end
end)
UIS.InputChanged:Connect(function(input, gp)
	if not model then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local k = scoped and (cam.FieldOfView / BASE_FOV) * 0.0042 or 0.0042
		camYaw -= input.Delta.X * k
		camPitch = math.clamp(camPitch - input.Delta.Y * k, math.rad(-60), math.rad(40))
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not gp then
		if scoped then
			zoom = math.clamp(zoom + (input.Position.Z > 0 and 1 or -1), 1, #ZOOMS)
			setScope(true)
		else
			dist = math.clamp(dist - input.Position.Z * 2, 7, 40)
		end
	end
end)

-- ---------- hit marker ----------
local OUT = {
	Pen = { "PENETRATION", Color3.fromRGB(255, 140, 70) }, Kill = { "TARGET DESTROYED", Color3.fromRGB(255, 90, 60) },
	NoPen = { "NON-PENETRATION", Color3.fromRGB(215, 225, 235) }, Ricochet = { "RICOCHET", Color3.fromRGB(120, 220, 255) },
	Skim = { "RICOCHET", Color3.fromRGB(150, 230, 255) }, Miss = { "", Color3.new(1, 1, 1) }, Hit = { "HIT", Color3.new(1, 1, 1) },
}
local hitTween
local function showHit()
	local s = model and model:GetAttribute("HitFx")
	if not s then return end
	local p = s:split("|")
	local o = OUT[p[1]] or OUT.Hit
	if o[1] == "" then return end
	hitLbl.Text = o[1]; hitLbl.TextColor3 = o[2]
	local plate, eff, pen, ang = p[2] or "", tonumber(p[3]) or 0, tonumber(p[4]) or 0, tonumber(p[5]) or 0
	local extra = p[7] or ""
	if p[1] == "Kill" and extra ~= "" then hitSub.Text = extra
	elseif p[1] == "Ricochet" or p[1] == "Skim" then hitSub.Text = string.format("%s at %d°", plate, ang)
	elseif plate ~= "" and eff > 0 then hitSub.Text = string.format("%s  %d mm effective at %d°  ·  round had %d mm", plate, eff, ang, pen) .. (extra ~= "" and ("  ·  " .. extra) or "")
	else hitSub.Text = plate end
	if hitTween then hitTween:Cancel() end
	hitLbl.TextTransparency = 0; hitLbl.TextStrokeTransparency = 0.3; hitSub.TextTransparency = 0; hitSub.TextStrokeTransparency = 0.4
	hitTween = TweenService:Create(hitLbl, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
	hitTween:Play()
	TweenService:Create(hitSub, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end
local msgUntil = 0
local conns = {}
local function watchModel()
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	if not model then return end
	table.insert(conns, model:GetAttributeChangedSignal("HitFx"):Connect(showHit))
	table.insert(conns, model:GetAttributeChangedSignal("GunMsg"):Connect(function()
		local s = model and model:GetAttribute("GunMsg")
		if s then msgLbl.Text = s:split("|")[1]; msgUntil = os.clock() + 2.5 end
	end))
	table.insert(conns, model:GetAttributeChangedSignal("ReloadEnd"):Connect(function()
		local e = model and model:GetAttribute("ReloadEnd")
		if e then reloadDur = math.max(0.5, e - workspace:GetServerTimeNow()); lastReloadEnd = e end
	end))
	table.insert(conns, model:GetAttributeChangedSignal("ReloadEnd2"):Connect(function()
		local e = model and model:GetAttribute("ReloadEnd2")
		if e then reloadDur2 = math.max(0.5, e - workspace:GetServerTimeNow()) end
	end))
	table.insert(conns, model:GetAttributeChangedSignal("Shells"):Connect(buildAmmo))
	table.insert(conns, model:GetAttributeChangedSignal("Shells2"):Connect(buildAmmo))
end
player:GetAttributeChangedSignal("Driving"):Connect(function() task.wait(0.1); watchModel() end)
-- your own tank knocked out under you: how (War Thunder's kill reasons), on its own screen so it outlives the HUD
do
	local dg = Instance.new("ScreenGui"); dg.Name = "TankDeath"; dg.ResetOnSpawn = false; dg.IgnoreGuiInset = true; dg.DisplayOrder = 6
	dg.Parent = player:WaitForChild("PlayerGui")
	local big = label(dg, "", UDim2.fromOffset(800, 40), UDim2.new(0.5, -400, 0.32, 0), 30, Color3.fromRGB(255, 80, 60))
	big.Font = Enum.Font.GothamBlack; big.TextTransparency = 1; big.TextStrokeTransparency = 1
	local small = label(dg, "", UDim2.fromOffset(800, 22), UDim2.new(0.5, -400, 0.32, 42), 16)
	small.TextTransparency = 1; small.TextStrokeTransparency = 1
	player:GetAttributeChangedSignal("DriveDeath"):Connect(function()
		local s = player:GetAttribute("DriveDeath")
		if not s then return end
		local p = s:split("|")
		big.Text = "YOUR " .. string.upper(p[2] or "TANK") .. " WAS DESTROYED"
		small.Text = p[1] or ""
		for _, l in { big, small } do
			l.TextTransparency = 0; l.TextStrokeTransparency = 0.3
			TweenService:Create(l, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end
task.delay(0.5, watchModel)

-- ---------- per frame ----------
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
RunService:BindToRenderStep("TankDriverCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not model then return end
	if not model.Parent or not root or not root.Parent then leave() return end
	-- the cursor stays hidden and locked the whole time you're at the controls (re-asserted every frame:
	-- opening a menu, alt-tabbing or the Roblox menu can bring it back)
	UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
	if UIS.MouseIconEnabled then UIS.MouseIconEnabled = false end
	cam.CameraType = Enum.CameraType.Scriptable
	-- (Studio test hook: TankHUD attribute LookAt = Vector3 swings the view onto that point)
	local la = RunService:IsStudio() and gui:GetAttribute("LookAt")
	if typeof(la) == "Vector3" then
		gui:SetAttribute("LookAt", nil)
		local d = (la - cam.CFrame.Position).Unit
		camYaw = math.atan2(-d.X, -d.Z); camPitch = math.asin(math.clamp(d.Y, -1, 1))
	end
	local hs = model:GetAttribute("HullSize")
	local hy = 3     -- (the Tiger's framing for every tank)
	-- right stick aims (slower in the sight, like the mouse)
	local _, rs = padSticks()
	if rs.Magnitude > 0 then
		local k = scoped and (cam.FieldOfView / BASE_FOV) or 1
		camYaw -= rs.X * 2.6 * k * dt
		camPitch = math.clamp(camPitch + rs.Y * 1.7 * k * dt, math.rad(-60), math.rad(40))
	end
	local gp, gd, glen = gunLine()
	if pendingLook then
		local from = (scoped and gp) and (gp + Vector3.new(0, 0.18, 0)) or (root.Position + Vector3.new(0, hy * 1.7 + 2, 0))
		local d = pendingLook - from
		if d.Magnitude > 1 then
			d = d.Unit
			camYaw = math.atan2(-d.X, -d.Z); camPitch = math.clamp(math.asin(math.clamp(d.Y, -1, 1)), math.rad(-60), math.rad(40))
		end
		pendingLook = nil
	end
	local look = (CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)).LookVector
	if scoped and gp then
		-- the gunner's eyepiece sits beside the gun in the mantlet
		local tb = model.Turret:FindFirstChild("TurretBase")
		local right = tb and tb.CFrame.RightVector or Vector3.xAxis
		local at = gp + Vector3.new(0, 0.18, 0) - right * 0.25 + gd * 0.6
		cam.CFrame = CFrame.lookAt(at, at + look)
	else
		-- (over the turret roof, looking a little down past it: the War Thunder chase view)
		local focus = root.Position + Vector3.new(0, hy * 1.7 + 2, 0)
		local want = focus - look * dist + Vector3.new(0, 0, 0)
		-- don't put the camera inside a wall or under the ground
		local h = workspace:Raycast(focus, want - focus, rayParams())
		if h then want = h.Position + (focus - want).Unit * 0.6 end
		cam.CFrame = CFrame.lookAt(want, want + look)
	end
	-- the point under the crosshair (what the turret is told to lay onto)
	local origin = cam.CFrame.Position
	local h = castAim(origin, cam.CFrame.LookVector, 900)
	local aim = h and h.Position or (origin + cam.CFrame.LookVector * 600)
	if artyMode then
		artyTarget = artyAim()
		aim = artyTarget
	end
	if not freeLook or not lastAim then lastAim = aim end
	artyFrame()
	-- input to the server (20 Hz)
	sendT -= dt
	if sendT <= 0 then
		sendT = 0.05
		local thr = (UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0)
		local st = (UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
		-- (a stick or the phone joystick: proportional throttle and steering)
		local ls = padSticks()
		for _, v in { ls, touchMove } do
			if math.abs(v.Y) > math.abs(thr) then thr = v.Y end
			if math.abs(v.X) > math.abs(st) then st = v.X end
		end
		if UIS:GetFocusedTextBox() then thr, st = 0, 0 end
		TankInput:FireServer(thr, st, lastAim, UIS:IsKeyDown(Enum.KeyCode.Space) or coaxHeld, artyMode)
		-- hold the trigger: the next round goes as soon as it's loaded
		if fireHeld then
			local st = workspace:GetServerTimeNow()
			local r1 = st > (model:GetAttribute("ReloadEnd") or 0) + 0.05
			local r2 = model:GetAttribute("Shells2") ~= nil and st > (model:GetAttribute("ReloadEnd2") or 0) + 0.05
			if (r1 or r2) and os.clock() > (lastAutoFire or 0) + 0.25 then lastAutoFire = os.clock(); Command:FireServer("TFire") end
		end
	end
	-- gun marker: where the server's gun line meets the world (GunHit - exactly where the round goes); the
	-- client's own barrel picture only until the first report arrives
	if gp then
		local gpnt = model:GetAttribute("GunHit")
		if typeof(gpnt) ~= "Vector3" then
			local muzzle = gp + gd * glen
			local gh = castAim(muzzle, gd, 600)
			gpnt = gh and gh.Position or (muzzle + gd * 600)
		end
		local sp, on = cam:WorldToViewportPoint(gpnt)
		gunDot.Visible = on and not artyMode
		gunDot.Position = UDim2.fromOffset(sp.X, sp.Y)
		local close = (Vector2.new(sp.X, sp.Y) - cam.ViewportSize / 2).Magnitude < 4
		gds.Color = close and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(255, 255, 255)
	end
	-- penetration indicator
	local ph = model:GetAttribute("PenHint") or ""
	local col = Color3.new(1, 1, 1)
	if ph == "F" then
		col = Color3.fromRGB(110, 170, 255); penLbl.Text = "FRIENDLY"; penSub.Text = ""
	elseif ph ~= "" then
		local p = ph:split("|")
		local P = tonumber(p[1]) or 0
		col = P >= 0.75 and Color3.fromRGB(90, 230, 90) or (P >= 0.25 and Color3.fromRGB(240, 210, 60) or Color3.fromRGB(235, 70, 55))
		penLbl.Text = string.format("%s  ·  %s", p[7] ~= "" and p[7] or "Enemy", P >= 0.75 and "WILL PENETRATE" or (P >= 0.25 and "MAY PENETRATE" or "WON'T PENETRATE"))
		penSub.Text = string.format("%s %s mm at %s°  →  %s mm  ·  your round %s mm", p[2], p[3], p[6], p[4], p[5])
	else
		penLbl.Text = ""; penSub.Text = ""
	end
	penLbl.TextColor3 = col
	for _, b in crossBars do b.BackgroundColor3 = col end
	if sightUI then sightUI.SetAimColor(ph ~= "" and col or RET) end
	-- reload
	local left = (model:GetAttribute("ReloadEnd") or 0) - workspace:GetServerTimeNow()
	local shKey = model:GetAttribute("Shell") or ""
	local shKey2 = model:GetAttribute("Shell2") or ""
	local twin = model:GetAttribute("Shells2") ~= nil
	local sh = shKey
	do local ri = roundInfo()[sh]; if ri then sh = ri.name .. " (" .. ri.desc .. ")" end end
	if twin and model:GetAttribute("Gun1Cal") then sh = math.floor(model:GetAttribute("Gun1Cal") + 0.5) .. " mm " .. sh end
	relBack2.Visible = twin; relLbl2.Visible = twin
	if twin then
		local left2 = (model:GetAttribute("ReloadEnd2") or 0) - workspace:GetServerTimeNow()
		local s2 = shKey2
		do local ri = roundInfo(2)[s2]; if ri then s2 = ri.name .. " (" .. ri.desc .. ")" end end
		s2 = math.floor((model:GetAttribute("Gun2Cal") or 0) + 0.5) .. " mm " .. s2
		if left2 > 0 then
			relFill2.Size = UDim2.fromScale(math.clamp(1 - left2 / reloadDur2, 0, 1), 1); relFill2.BackgroundColor3 = Color3.fromRGB(240, 170, 70)
			relLbl2.Text = string.format("%s  loading  %.1f s", s2, left2)
		else
			relFill2.Size = UDim2.fromScale(1, 1); relFill2.BackgroundColor3 = Color3.fromRGB(120, 230, 100)
			relLbl2.Text = s2 .. "  ready"
		end
	end
	if left > 0 then
		relFill.Size = UDim2.fromScale(math.clamp(1 - left / reloadDur, 0, 1), 1)
		relFill.BackgroundColor3 = Color3.fromRGB(240, 170, 70)
		relLbl.Text = string.format("%s  loading  %.1f s", sh, left)
	else
		relFill.Size = UDim2.fromScale(1, 1); relFill.BackgroundColor3 = Color3.fromRGB(120, 230, 100)
		relLbl.Text = sh .. "  ready"
	end
	-- (compare the round's key - APHE, HE... - not its display name: the old check compared the name and so
	--  never lit any card)
	for _, b in ammoCards do
		styleCard(b, b:GetAttribute("Shell") == ((b:GetAttribute("Which") == 2) and shKey2 or shKey))
	end
	if os.clock() > msgUntil then msgLbl.Text = "" end
	-- tank panel
	local hp, mhp = model:GetAttribute("Health") or 0, model:GetAttribute("MaxHealth") or 100
	hpFill.Size = UDim2.fromScale(math.clamp(hp / mhp, 0, 1), 1)
	hpFill.BackgroundColor3 = hp / mhp > 0.6 and Color3.fromRGB(110, 210, 90) or (hp / mhp > 0.3 and Color3.fromRGB(230, 190, 60) or Color3.fromRGB(230, 70, 50))
	local spd = model:GetAttribute("Speed") or 0
	local top = model:GetAttribute("MaxSpeedStat") or 13
	local extra = model:GetAttribute("Immobile") and "  ·  TRACK BROKEN" or ""
	spdLbl.Text = string.format("Speed %d%%  %s%s", math.floor(math.abs(spd) / top * 100 + 0.5), spd < -0.1 and "(reverse)" or "", extra)
	local cr, cm = model:GetAttribute("Crew"), model:GetAttribute("CrewMax")
	local miss = model:GetAttribute("CrewMiss")
	crewLbl.Text = (cr and cm) and ("Crew " .. cr .. "/" .. cm .. ((miss and miss ~= "") and ("  ·  no " .. miss:lower()) or "")) or ""
	gunLbl.Text = string.format("Traverse %d°/s  ·  gun %+d° / +%d°%s", math.floor((model:GetAttribute("TraverseDeg") or 0) + 0.5), math.floor((model:GetAttribute("GunMinDeg") or 0) + 0.5), math.floor((model:GetAttribute("GunMaxDeg") or 0) + 0.5), model:GetAttribute("CasemateDeg") and (function()
		-- (an arc that isn't the same both ways - Hetzer, M7, Marder II - reads "arc 5° L / 11° R")
		local l, r = model:GetAttribute("CasemateLDeg"), model:GetAttribute("CasemateRDeg")
		if l and r and math.abs(l - r) >= 0.5 then return string.format("  ·  arc %d° L / %d° R", math.floor(l + 0.5), math.floor(r + 0.5)) end
		return string.format("  ·  arc ±%d°", math.floor(model:GetAttribute("CasemateDeg") + 0.5))
	end)() or "")
	-- direction dial: up = where you look
	local _, hullYaw = root.CFrame:ToEulerAnglesYXZ()
	hullIco.Rotation = -math.deg(wrap(hullYaw - camYaw))
	local tyaw = math.rad(model:GetAttribute("TY") or 0)
	turIco.Rotation = -math.deg(wrap(hullYaw + tyaw - camYaw))
end)

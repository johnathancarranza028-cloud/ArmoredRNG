--[[
	ThreatHUD - every hit on your platoon gets an answer you can see (owner, 5 Dec 2026; Seregelyes fix 2).
	  * a red arc round the middle of the screen points to where the shot came from, with the gun's name and
	    clock bearing; it follows the camera as you turn and fades after 3 s
	  * no marker over the gun that fired (owner, 5 Dec 2026): the arc is the only hit indicator
	  * no recon report (owner, 5 Dec 2026): spotting does that job - spotted enemies show through cover (ScoutIcons)
	Reads what Battle.ShellHit sets on your tanks: HitFromT, HitFromPos, HitFromName, HitIndirect.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local player = Players.LocalPlayer

local RED = Color3.fromRGB(232, 44, 36)
local PALE = Color3.fromRGB(255, 214, 204)
local ARC_LIFE = 3
local SEGS, SPAN = 9, math.rad(30)

local gui = Instance.new("ScreenGui"); gui.Name = "ThreatHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.DisplayOrder = 4; gui.Parent = player:WaitForChild("PlayerGui")

-- (MobileLayout's phone layout, ForceMobile included; or just a short window)
local function small()
	if player:GetAttribute("SmallScreen") then return true end
	local cam = workspace.CurrentCamera return cam and cam.ViewportSize.Y < 560
end

-- ---------- what the labels keep clear of (mobile check, 5 Dec 2026) ----------
-- On a phone the ring is small, so the labels for guns ahead reached up into the top HUD (Manpower, Supplies)
-- and went under it (Garage draws above this). Each label now tries its usual spot outside the ring, then
-- just inside it, then further out, and takes the first that is clear of the HUD below and of Roblox's top bar.
-- "blocks" is the HUD that stays put (a label must never go under it); "soft" is what comes and goes - the
-- banners, the Events card, the reinforcement notice - avoided when there is room, not at any price.
local blocks, soft = {}, {}
local function rectOf(o)
	local p = o.AbsolutePosition - gui.AbsolutePosition
	return { p.X, p.Y, p.X + o.AbsoluteSize.X, p.Y + o.AbsoluteSize.Y }
end
local HUDNAMES = { ManpowerHUD = true, SuppliesHUD = true, HudStore = true, SaveWarn = true }
task.spawn(function()
	while true do
		local b, s = {}, {}
		local pg = player.PlayerGui
		local g = pg:FindFirstChild("Garage")
		if g then
			for _, c in g:GetChildren() do
				if c:IsA("GuiObject") and c.Visible then
					if HUDNAMES[c.Name] then table.insert(b, rectOf(c))
					elseif c.Name == "Banner" then table.insert(s, rectOf(c)) end
				end
			end
		end
		local vp = workspace.CurrentCamera.ViewportSize
		for _, gn in { "Events", "Banners" } do
			local sg = pg:FindFirstChild(gn)
			if sg and sg:IsA("ScreenGui") and sg.Enabled then
				for _, c in sg:GetChildren() do
					if c:IsA("GuiObject") and c.Visible and c.AbsoluteSize.Y < vp.Y * 0.5 and c.AbsoluteSize.X > 0
						and (c.BackgroundTransparency < 0.95 or (c:IsA("TextLabel") and c.Text ~= "" and c.TextTransparency < 0.95)) then
						table.insert(s, rectOf(c))
					end
				end
			end
		end
		blocks, soft = b, s
		task.wait(0.25)
	end
end)
local function hits(x0, y0, x1, y1, list, top)
	if y0 < top then return true end
	for _, r in list do if x0 < r[3] and r[1] < x1 and y0 < r[4] and r[2] < y1 then return true end end
	return false
end

-- ---------- the hit arcs (one per shooter; a new hit from the same gun refreshes its arc) ----------
local arcs = {}
local function newArc()
	local a = { segs = {} }
	for i = 1, SEGS do
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0
		f.BackgroundColor3 = RED; f.Visible = false; f.Parent = gui
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
		a.segs[i] = f
	end
	local l = Instance.new("TextLabel"); l.AnchorPoint = Vector2.new(0.5, 0.5); l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold; l.TextColor3 = PALE; l.TextStrokeColor3 = Color3.new(0, 0, 0); l.TextStrokeTransparency = 0.3
	l.Size = UDim2.fromOffset(280, 20); l.Visible = false; l.Parent = gui
	a.label = l
	return a
end
local function freeArc(a)
	for _, f in a.segs do f:Destroy() end
	a.label:Destroy()
end
local function clockOf(theta)
	local h = math.floor(math.deg(theta) / 30 + 0.5) % 12
	return h == 0 and 12 or h
end

-- ---------- watching the tank you drive for hits ----------
-- (owner, 5 Dec 2026: the arc is for hits on the tank the player is driving, measured from that tank. Hits on
--  the rest of the platoon get no arc, and nothing shows while you command from the map or overhead.)
local lastT = setmetatable({}, { __mode = "k" })
local driven = nil
local function drivenTank()
	local i = player:GetAttribute("Driving")
	if not i then return nil end
	local sq = workspace:FindFirstChild("Squads")
	local mine = sq and sq:FindFirstChild(player.Name)
	return mine and mine:FindFirstChild("Tank_" .. tostring(i))
end
local function onHit(m)
	local t = m:GetAttribute("HitFromT")
	if not t or lastT[m] == t then return end
	local first = lastT[m] == nil
	lastT[m] = t
	if first and workspace:GetServerTimeNow() - t > 1.5 then return end   -- (an old hit, from before you joined)
	local pos = m:GetAttribute("HitFromPos")
	if typeof(pos) ~= "Vector3" then return end
	local name = m:GetAttribute("HitFromName") or "Enemy"
	local lob = m:GetAttribute("HitIndirect") == true
	local a
	for _, x in arcs do if (x.pos - pos).Magnitude < 10 then a = x break end end
	if not a then
		if #arcs >= 4 then freeArc(table.remove(arcs, 1)) end
		a = newArc(); table.insert(arcs, a)
	end
	a.pos = pos; a.name = name; a.lob = lob; a.t0 = os.clock()
end
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.1 then return end
	acc = 0
	local m = drivenTank()
	if m ~= driven then
		-- (out of the tank, or into another: the arcs on screen belonged to the old one)
		for _, a in arcs do freeArc(a) end
		table.clear(arcs)
		driven = m
		-- (a hit it took before you got in is not yours)
		if m then lastT[m] = m:GetAttribute("HitFromT") or false end
	end
	if m and m.Parent and m:GetAttribute("HitFromT") then onHit(m) end
end)

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local c = vp / 2
	local R = math.min(vp.X, vp.Y) * 0.22
	local placed = {}   -- label spots already used this frame (two guns on the same bearing: stack the labels)
	local now = os.clock()
	local sm = small()
	local top = GuiService:GetGuiInset().Y + 2
	local origin = driven and driven.Parent and driven:GetPivot().Position
	if not origin and #arcs > 0 then for _, a in arcs do freeArc(a) end; table.clear(arcs) end
	for i = #arcs, 1, -1 do
		local a = arcs[i]
		local age = now - a.t0
		if age > ARC_LIFE then
			freeArc(a); table.remove(arcs, i)
		else
			-- (the bearing from your tank, turned to the way the camera looks so the arc points the right way on screen)
			local rel = cam.CFrame:VectorToObjectSpace(a.pos - origin)
			local theta = math.atan2(rel.X, -rel.Z)
			local fade = age < ARC_LIFE - 1 and 0 or (age - (ARC_LIFE - 1))
			local step = SPAN / (SEGS - 1)
			for k, f in a.segs do
				local off = (k - (SEGS + 1) / 2)
				local ang = theta + off * step
				local th = (sm and 5 or 7) * (1 - 0.55 * math.abs(off) / ((SEGS - 1) / 2))
				f.Size = UDim2.fromOffset(R * step + 2, th)
				f.Position = UDim2.fromOffset(c.X + math.sin(ang) * R, c.Y - math.cos(ang) * R)
				f.Rotation = math.deg(ang)
				f.BackgroundTransparency = 0.1 + 0.9 * fade
				f.Visible = true
			end
			local l = a.label
			l.TextSize = sm and 13 or 15
			l.Text = string.format("%s%s · %d o'clock", a.lob and "INCOMING · " or "", a.name, clockOf(theta))
			local w2 = math.max(l.TextBounds.X, 60) / 2 + 3
			-- (its usual spot outside the ring, then just inside it, then further out; then a line up or down -
			--  away from the middle first - when another label or the HUD is already there)
			local sn, cs = math.sin(theta), math.cos(theta)
			local away = cs >= 0 and -1 or 1
			-- (best: clear of everything. Then under a banner or event card - they draw above the labels. Then on
			--  another label. Last: anywhere clear of the HUD that stays put.)
			local lx, ly, sx, sy, hx, hy
			for _, dy in { 0, 18, -18, 36, -36, 54, -54 } do
				for _, lr in { R + 22, R - 18, R + 44 } do
					local x, y = c.X + sn * lr, c.Y - cs * lr + dy * away
					local x0, y0, x1, y1 = x - w2, y - 10, x + w2, y + 10
					if not hits(x0, y0, x1, y1, blocks, top) then
						if not hx then hx, hy = x, y end
						local free = true
						for _, q in placed do if math.abs(q.X - x) < w2 + q.Z and math.abs(q.Y - y) < 18 then free = false break end end
						if free then
							if not sx then sx, sy = x, y end
							if not hits(x0, y0, x1, y1, soft, -1e9) then lx, ly = x, y break end
						end
					end
				end
				if lx then break end
			end
			if not lx then lx, ly = sx or hx or (c.X + sn * (R + 22)), sy or hy or (c.Y - cs * (R + 22)) end
			table.insert(placed, Vector3.new(lx, ly, w2))
			l.Position = UDim2.fromOffset(lx, ly)
			l.TextTransparency = fade; l.TextStrokeTransparency = 0.3 + 0.7 * fade
			l.Visible = true
		end
	end
end)

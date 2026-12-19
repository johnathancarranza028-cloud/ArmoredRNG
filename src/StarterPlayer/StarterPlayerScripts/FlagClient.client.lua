-- FlagClient — smooth flag rise/lower and a capture progress bar over every flag being taken.
-- The server only publishes Owner / Capture / FlagH / Units / Contested on each Zone_N model.
local RunService = game:GetService("RunService")
local TextCase = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("TextCase"))   -- UTF-8-aware upper (accented place names)
local GREEN, RED = Color3.fromRGB(70, 150, 62), Color3.fromRGB(176, 42, 36)
local YELLOW = Color3.fromRGB(230, 190, 60)
local state = {}   -- [zone model] = { h = current height, bar = BillboardGui, fill = Frame, shown = progress }

local function makeBar(m)
	local pole = m:FindFirstChild("Pole") or m:FindFirstChild("Anchor")
	local g = Instance.new("BillboardGui")
	g.Name = "CaptureBar"; g.Size = UDim2.fromOffset(120, 26); g.AlwaysOnTop = true
	g.StudsOffsetWorldSpace = Vector3.new(0, 11.5, 0); g.MaxDistance = 260; g.LightInfluence = 0
	g.Adornee = m:FindFirstChild("Anchor") or pole; g.Enabled = false
	local txt = Instance.new("TextLabel")
	txt.BackgroundTransparency = 1; txt.Size = UDim2.new(1, 0, 0, 12); txt.Font = Enum.Font.GothamBold
	txt.TextSize = 11; txt.TextColor3 = Color3.new(1, 1, 1); txt.TextStrokeTransparency = 0.4; txt.Parent = g
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 0, 10); back.Position = UDim2.fromOffset(0, 14)
	back.BackgroundColor3 = Color3.fromRGB(20, 20, 20); back.BackgroundTransparency = 0.25; back.BorderSizePixel = 0; back.Parent = g
	Instance.new("UICorner", back).CornerRadius = UDim.new(0, 4)
	local st = Instance.new("UIStroke", back); st.Color = Color3.new(0, 0, 0); st.Thickness = 1
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1); fill.BackgroundColor3 = GREEN; fill.BorderSizePixel = 0; fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 4)
	g.Parent = m
	return g, fill, txt
end

-- a captured point: its name label goes, and a yellow "!" shoots up out of the flag and fades away
local TweenService = game:GetService("TweenService")
local function label(m) local a = m:FindFirstChild("Anchor"); return a and a:FindFirstChild("Label") end
local function popBang(m)
	local a = m:FindFirstChild("Anchor"); if not a then return end
	local g = Instance.new("BillboardGui")
	g.Name = "CapturedBang"; g.Size = UDim2.fromOffset(70, 90); g.AlwaysOnTop = true; g.LightInfluence = 0
	g.StudsOffsetWorldSpace = Vector3.new(0, 7, 0); g.MaxDistance = 400; g.Adornee = a
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 1); t.AnchorPoint = Vector2.new(0.5, 0.5); t.Position = UDim2.fromScale(0.5, 0.5)
	t.Font = Enum.Font.GothamBlack; t.Text = "!"; t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 214, 40); t.TextStrokeColor3 = Color3.fromRGB(60, 40, 0); t.TextStrokeTransparency = 0
	local sc = Instance.new("UIScale"); sc.Scale = 0.3; sc.Parent = t
	t.Parent = g; g.Parent = a
	-- up fast with a little overshoot, then drift and fade
	TweenService:Create(g, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 15, 0) }):Play()
	TweenService:Create(sc, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.32, function()
		TweenService:Create(g, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { StudsOffsetWorldSpace = Vector3.new(0, 18, 0) }):Play()
		TweenService:Create(t, TweenInfo.new(0.45), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(0.5, function() g:Destroy() end)
	end)
end

local function zones()
	local A = workspace:FindFirstChild("Areas")
	local list = {}
	if not A then return list end
	local act = A:FindFirstChild(A:GetAttribute("Active") or "")
	for _, area in (act and { act } or A:GetChildren()) do
		local Z = area:FindFirstChild("Zones")
		if Z then
			for _, m in Z:GetChildren() do
				if m:FindFirstChild("Flag") and m:FindFirstChild("Anchor") and not m:GetAttribute("Home") then table.insert(list, m) end
			end
		end
	end
	return list
end

-- Settings > Zone names (MenuClient puts it on the Garage gui)
local player = game:GetService("Players").LocalPlayer
local function namesOn()
	local pg = player:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild("Garage")
	return not (g and g:GetAttribute("ZoneNames") == false)
end
local cache, nextScan, showNames = {}, 0, true
-- names that would print on top of each other: the labels are a fixed 180 x 40 px at any distance, so the
-- points across the far side of a front stack up along the horizon ("Velence" through "Sarviz Canal",
-- "Seregelyes" over "Hill 159.0"; Kursk from the Psel Ford: "Hill 252.2", "Command Post", "Anti-Tank Line").
-- Nearest first, each name takes the first free line: its own place, or lifted one or two lines above it; a name
-- with no free line fades out until the view changes. (Batch 5, 10 Dec 2026: the old test shrank both boxes to
-- 84 % wide and 80 % tall, but TextScaled fills the box, so names 33-40 px apart, or 151-180 px side by side,
-- printed over each other; and a far name was only ever hidden, never moved.) The box is the text's real one
-- (TextBounds) where the engine has measured it, else the whole 180 x 40.
local culled, nextCull = {}, 0
local level, liftT, liftNow, alpha, base = {}, {}, {}, {}, {}   -- per zone model: line, lift (studs) target / now, fade
local GAP_X, GAP_Y, MAX_LEVEL, BACK = 10, 3, 2, 8   -- px; BACK: extra room a lifted name needs before it drops back
local function baseOf(lb)
	local b = base[lb]
	if not b then
		local t = lb:FindFirstChild("Text")
		b = { off = lb.StudsOffset, stroke = (t and t:IsA("TextLabel")) and t.TextStrokeTransparency or 0.4 }
		base[lb] = b
	end
	return b
end
local function boxOf(lb)
	local w, h = lb.Size.X.Offset, lb.Size.Y.Offset
	local t = lb:FindFirstChild("Text")
	if t and t:IsA("TextLabel") and lb.Enabled then
		local tb = t.TextBounds
		if tb.X > 4 and tb.Y > 4 then w, h = math.min(w, tb.X), math.min(h, tb.Y) end
	end
	return w, h
end
local function cullLabels()
	local cam = workspace.CurrentCamera
	if not cam then return end
	-- studs per pixel at a depth of one stud (for turning a lift in pixels into a StudsOffset)
	local spp = 2 * math.tan(math.rad(cam.FieldOfView) / 2) / math.max(cam.ViewportSize.Y, 1)
	-- (MaxDistance is a straight-line distance from the camera, not the depth: a name past it isn't drawn and
	--  mustn't take a line)
	local eye = cam.CFrame.Position
	local cands = {}
	for _, m in cache do
		local a = m.Parent and m:FindFirstChild("Anchor")
		local lb = a and a:FindFirstChild("Label")
		if lb and m:GetAttribute("Owner") ~= "Allied" then
			local sp, on = cam:WorldToViewportPoint(a.Position + baseOf(lb).off)
			if on and (a.Position - eye).Magnitude < lb.MaxDistance then
				local w, h = boxOf(lb)
				table.insert(cands, { m = m, x = sp.X, y = sp.Y, d = sp.Z, w = w, h = h })
			end
		end
	end
	table.sort(cands, function(p, q) return p.d < q.d end)
	table.clear(culled)
	local kept = {}
	local function free(c, y, extra)
		for _, k in kept do
			if math.abs(c.x - k.x) < (c.w + k.w) / 2 + GAP_X + extra and math.abs(y - k.y) < (c.h + k.h) / 2 + GAP_Y + extra then return false end
		end
		return true
	end
	for _, c in cands do
		local was, got = level[c.m] or 0, nil
		for L = 0, MAX_LEVEL do
			local y = c.y - L * (c.h + GAP_Y + 2)
			-- (a name that had to move up needs a little more room before it comes back down: no hopping)
			if free(c, y, L < was and BACK or 0) then got = L; c.y = y; break end
		end
		if got then
			table.insert(kept, c)
			level[c.m] = got
			liftT[c.m] = got * (c.h + GAP_Y + 2) * spp * c.d
		else
			-- (no grace period: tried keeping a crowded-out name for two passes, and names overlapped in 11 of
			--  61 frames of a drive past the ford; a short fade reads better than text on text)
			culled[c.m] = true
		end
	end
end
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	if now > nextScan then cache = zones(); nextScan = now + 1 end
	if now > nextCull then cullLabels(); nextCull = now + 0.15 end
	showNames = namesOn()
	local k = 1 - math.exp(-dt * 3.2)
	for _, m in cache do
		if m.Parent and m:FindFirstChild("Flag") and m:FindFirstChild("Anchor") then
			local s = state[m]
			if not s then
				s = { h = m:GetAttribute("FlagH") or 1, shown = m:GetAttribute("Capture") or 0 }
				s.bar, s.fill, s.txt = makeBar(m)
				s.owner = m:GetAttribute("Owner")
				state[m] = s
			end
			local owner = m:GetAttribute("Owner")
			-- the name label shows only over points you still have to take
			if owner ~= s.owner then
				if owner == "Allied" and s.owner ~= nil then popBang(m) end
				s.owner = owner
			end
			local lb = label(m)
			-- (while the capture bar is up it names the point itself, in the same place: the label steps aside)
			local want = owner ~= "Allied" and showNames and not culled[m] and not s.bar.Enabled
			if lb then
				-- fade rather than pop, and ease a lifted name to its line
				local b = baseOf(lb)
				local al = alpha[m] or (want and 1 or 0)
				al += ((want and 1 or 0) - al) * math.min(1, dt * 10)
				if math.abs(al - (want and 1 or 0)) < 0.02 then al = want and 1 or 0 end
				if alpha[m] ~= al then
					alpha[m] = al
					local t = lb:FindFirstChild("Text")
					if t and t:IsA("TextLabel") then t.TextTransparency = 1 - al; t.TextStrokeTransparency = b.stroke + (1 - b.stroke) * (1 - al) end
				end
				local en = al > 0.01
				if lb.Enabled ~= en then lb.Enabled = en end
				local lt = liftT[m] or 0
				local ln = liftNow[m] or 0
				if ln ~= lt then
					ln += (lt - ln) * math.min(1, dt * 8)
					if math.abs(lt - ln) < 0.01 then ln = lt end
					liftNow[m] = ln
					lb.StudsOffset = b.off + Vector3.new(0, ln, 0)
				end
			end
			-- (point difficulty stays hidden from the player: no tier tag under the name)
			local c = m:GetAttribute("Capture") or 0
			local target = m:GetAttribute("FlagH") or 1
			-- ease toward the server's height, with a little extra smoothing near the ends
			s.h += (target - s.h) * k
			s.shown += (c - s.shown) * math.min(1, k * 2)
			local flag, anchor = m.Flag, m.Anchor
			local wave = math.sin(now * 2.2 + anchor.Position.X * 0.1) * 0.06
			flag.CFrame = CFrame.new(anchor.Position + Vector3.new(1.75, 2.8 + 6 * s.h, 0)) * CFrame.Angles(0, wave, 0)
			-- colours are yours alone: every player has their own capture state (SessionView mirrors it here)
			local green = owner == "Allied" or c >= 0.5
			local fc = green and GREEN or RED
			if flag.Color ~= fc then flag.Color = fc end
			local foot = m:FindFirstChild("Foot")
			local footC = owner == "Allied" and GREEN or RED
			if foot and foot.Color ~= footC then foot.Color = footC end
			-- the bar: only while a capture is in progress
			local capturing = owner ~= "Allied" and c > 0.002 and c < 1
			-- one of ours being retaken by the enemy
			local losing = owner == "Allied" and c < 0.995
			s.bar.Enabled = capturing or losing
			if losing then
				s.fill.Size = UDim2.fromScale(math.clamp(s.shown, 0, 1), 1)
				s.fill.BackgroundColor3 = RED
				local name = m:GetAttribute("DisplayName") or ""
				s.txt.Text = string.format("ENEMY RETAKING %s  %d%%", TextCase.upper(name), math.floor((1 - c) * 100))
			elseif capturing then
				local contested = m:GetAttribute("Contested")
				local units = m:GetAttribute("Units") or 0
				s.fill.Size = UDim2.fromScale(math.clamp(s.shown, 0, 1), 1)
				s.fill.BackgroundColor3 = (contested or units < 0) and YELLOW or (units > 0 and GREEN or RED)
				local name = m:GetAttribute("DisplayName") or ""
				local tag = (units < 0 and "CONTESTED") or (units > 0 and "CAPTURING") or "LOSING GRIP"
				s.txt.Text = string.format("%s  %s  %d%%", tag, TextCase.upper(name), math.floor(c * 100))
			end
		elseif not m.Parent then
			state[m] = nil; level[m] = nil; liftT[m] = nil; liftNow[m] = nil; alpha[m] = nil
		end
	end
end)

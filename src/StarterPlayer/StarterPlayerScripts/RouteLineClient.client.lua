--[[
	RouteLineClient: the route line (pathfinding Phase 1, 12 Dec 2026; look: Style Guide "Route line", v2 by the
	Art Director; owner: "Yes build it but also make it a setting for people to turn off").
	For each of YOUR SELECTED tanks (the yellow SelHL outline SquadClient puts on them; with none selected, orders go
	to the whole platoon, so all of them) it draws the route the tank has planned, on the ground and on the theatre map (M). The server sends each route once per plan as the tank model's
	attribute "Route" (SessionKit.RouteLine): the points only.
	It shows only where your tanks will drive, never danger (owner, 13 Dec 2026: "No red on the route at all"): the red
	stretches, the sight threads from spotted guns and the IN VIEW badges were removed, and the server no longer sends them.
	  - Ground: one curved Beam ribbon (ink casing + pale core), unlit (reads at night), eaten behind
	    the tank, fading in ahead of it. The lead selected tank (lowest number) gets the full dressing: chevrons,
	    gliding glints, the goal ring and its pulse, and the goal badge.
	    The others get core and casing only.
	  - Pace: ADVANCE solid, SLOW ADVANCE (the tank's Slow attribute) dashed. (The pace cycle ships in Phase 2.)
	  - Map: rotated Frames with round caps in SquadMap.MapPanel's map, pale on an ink casing, above the
	    zone lines and below the markers.
	  - Hidden: while Settings > Route line is Off (Garage attribute RouteLine; Off by default, owner 13 Dec), while driving a tank (player attribute
	    Driving), in cutscenes (player attribute InCutscene).
	Everything here is client-only, made and destroyed by this script: no Parts, no textures.
]]
local RS = game:GetService("RunService")
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local Squads = game.ReplicatedStorage:WaitForChild("Squads")
local ZoneMap = require(Squads:WaitForChild("ZoneMap"))
local T = workspace.Terrain
local PG = LP:WaitForChild("PlayerGui")

local C = {
	pale = Color3.fromRGB(238, 230, 204),
	ink = Color3.fromRGB(26, 23, 18), gold = Color3.fromRGB(240, 200, 90), cream = Color3.fromRGB(247, 239, 217),
	glint = Color3.fromRGB(255, 249, 232), panel = Color3.fromRGB(28, 30, 26),
}
local PACE = {
	ADVANCE = { on = math.huge, off = 0, speed = 15, glints = 3, label = "ADVANCE" },
	SLOW = { on = 1.8, off = 1.0, speed = 8, glints = 3, label = "SLOW ADVANCE" },
}
local SPAN_FULL, SPAN_LITE = 6, 8
local root = Instance.new("Folder"); root.Name = "RouteLineWorld"; root.Parent = workspace
local guiRoot = Instance.new("Folder"); guiRoot.Name = "RouteLineGui"; guiRoot.Parent = PG

local routes = {}       -- model -> R
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

-- ---------- ground ----------
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function refreshFilter()
	local ex = { root, workspace:FindFirstChild("Squads") }
	for _, p in Players:GetPlayers() do if p.Character then table.insert(ex, p.Character) end end
	for _, f in workspace:GetChildren() do if f.Name:match("^Enemies_") then table.insert(ex, f) end end
	rp.FilterDescendantsInstances = ex
end
-- the ground under (x, z): terrain or a low part; the line passes under tall props, through see-through ones
local function groundY(x, z, yHint)
	local o = Vector3.new(x, yHint + 25, z)
	for _ = 1, 6 do
		local h = workspace:Raycast(o, Vector3.new(0, -80, 0), rp)
		if not h then return yHint end
		local p = h.Instance
		if p == T then return h.Position.Y end
		if p.CanCollide and p.Transparency < 0.6 and p.Size.Y < 3 then return h.Position.Y end
		if p.CanCollide and p.Transparency < 0.6 and math.abs(h.Normal.Y) > 0.9 and h.Position.Y < yHint + 1.5 then return h.Position.Y end
		o = h.Position - Vector3.new(0, 0.05, 0)
	end
	return yHint
end

local function att(R, pos, xAxis, yAxis)
	local a = Instance.new("Attachment")
	a.WorldCFrame = CFrame.fromMatrix(pos, xAxis.Unit, yAxis.Unit)
	a.Parent = T
	table.insert(R.atts, a)
	return a
end
local function setAtt(a, pos, xAxis, yAxis) a.WorldCFrame = CFrame.fromMatrix(pos, xAxis.Unit, yAxis.Unit) end
local function beam(R, a0, a1, w, color, transp, z)
	local b = Instance.new("Beam")
	b.Attachment0 = a0; b.Attachment1 = a1
	b.FaceCamera = false
	b.Width0 = w; b.Width1 = w
	b.Color = typeof(color) == "ColorSequence" and color or ColorSequence.new(color)
	b.Transparency = typeof(transp) == "NumberSequence" and transp or NumberSequence.new(transp)
	b.LightInfluence = 0; b.LightEmission = 0; b.Brightness = 1
	b.Segments = 12
	b.ZOffset = z or 0
	b.Parent = R.folder
	return b
end

-- rounded corners (quadratic Bezier, tangent min(10 tan(th/2), 0.48 x shorter leg)), points every `step` studs
local function fillet(ctrl, step)
	local P = { ctrl[1] }
	for i = 2, #ctrl do if flat(ctrl[i] - P[#P]).Magnitude > 2.5 or i == #ctrl then table.insert(P, ctrl[i]) end end
	local pts = { P[1] }
	local function line(a, b)
		local n = math.max(1, math.ceil(flat(b - a).Magnitude / step))
		for k = 1, n do table.insert(pts, a:Lerp(b, k / n)) end
	end
	local cur = P[1]
	for i = 2, #P - 1 do
		local a, b, c = P[i - 1], P[i], P[i + 1]
		local da, db = flat(b - a), flat(c - b)
		local la, lb = da.Magnitude, db.Magnitude
		if la < 0.05 or lb < 0.05 then continue end
		da, db = da / la, db / lb
		local theta = math.acos(math.clamp(da:Dot(db), -1, 1))
		if theta < 0.05 then
			line(cur, b); cur = b
		else
			local t = math.min(10 * math.tan(math.min(theta, 2.8) / 2), 0.48 * math.min(la, lb))
			local t1, t2 = b - da * t, b + db * t
			t1 = Vector3.new(t1.X, a.Y + (b.Y - a.Y) * (1 - t / la), t1.Z)
			t2 = Vector3.new(t2.X, b.Y + (c.Y - b.Y) * (t / lb), t2.Z)
			line(cur, t1)
			local n = math.max(3, math.ceil(2 * t / step))
			for k = 1, n do
				local u = k / n
				table.insert(pts, (1 - u) ^ 2 * t1 + 2 * (1 - u) * u * b + u ^ 2 * t2)
			end
			cur = t2
		end
	end
	line(cur, P[#P])
	return pts
end
local function drape(pts)
	local S, s = {}, 0
	for i, p in pts do
		if i > 1 then s += flat(p - pts[i - 1]).Magnitude end
		S[i] = { x = p.X, z = p.Z, y = groundY(p.X, p.Z, p.Y), s = s }
	end
	for i = 2, #S - 1 do S[i].ys = (S[i - 1].y + 2 * S[i].y + S[i + 1].y) / 4 end
	S[1].ys = S[1].y; S[#S].ys = S[#S].y
	for _, q in S do q.p = Vector3.new(q.x, q.ys + 0.16, q.z) end
	for i, q in S do
		local a = S[math.max(1, i - 1)].p; local b = S[math.min(#S, i + 1)].p
		local f = flat(b - a)
		q.fwd = f.Magnitude > 1e-3 and f.Unit or Vector3.new(0, 0, -1)
		q.side = q.fwd:Cross(Vector3.yAxis).Unit
	end
	return S, s
end
-- the point at arc length s
local function at(S, s)
	if s <= 0 then return S[1].p, S[1].fwd, S[1].side end
	local lo, hi = 1, #S
	if s >= S[hi].s then return S[hi].p, S[hi].fwd, S[hi].side end
	while hi - lo > 1 do local m = (lo + hi) // 2; if S[m].s <= s then lo = m else hi = m end end
	local a, b = S[lo], S[hi]
	local u = (s - a.s) / math.max(1e-4, b.s - a.s)
	local f = a.fwd:Lerp(b.fwd, u)
	f = f.Magnitude > 1e-3 and f.Unit or a.fwd
	return a.p:Lerp(b.p, u), f, f:Cross(Vector3.yAxis).Unit
end

-- ---------- the server's message ----------
local function decode(str)
	if typeof(str) ~= "string" or #str < 5 then return nil end
	local ptsS = str:match("^([^|]*)")
	local pts = {}
	for x, y, z in ptsS:gmatch("([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)") do table.insert(pts, Vector3.new(tonumber(x), tonumber(y), tonumber(z))) end
	if #pts < 2 then return nil end
	return { pts = pts }
end
-- visibility along the line: eaten behind the tank, fading in ahead of it, stopping at the goal ring, dashes
local function visAt(R, s)
	local e = R.sEat
	if s < e then return 0 end
	local v = 1
	if s < e + R.fadeIn then v = (s - e) / R.fadeIn end
	if s > R.L - R.ringR then return 0 end
	local pace = R.pace
	if pace.off > 0 and ((s - R.fadeIn) % (pace.on + pace.off)) > pace.on then return 0 end
	return v
end
local EPS = 0.04
local function seqFor(R, s0, s1, base)
	local ev = { s0, s1 }
	local function add(x) if x > s0 and x < s1 then table.insert(ev, x) end end
	local e = R.sEat
	add(e - EPS); add(e + EPS); add(e + R.fadeIn)
	add(R.L - R.ringR - EPS); add(R.L - R.ringR + EPS)
	local pace = R.pace
	if pace.off > 0 then
		local per = pace.on + pace.off
		for k = math.floor((s0 - R.fadeIn) / per) - 1, math.ceil((s1 - R.fadeIn) / per) + 1 do
			local st = R.fadeIn + k * per
			add(st - EPS); add(st + EPS); add(st + pace.on - EPS); add(st + pace.on + EPS)
		end
	end
	table.sort(ev)
	local kps, lastT = {}, -1
	for _, x in ev do
		local t = math.clamp((x - s0) / (s1 - s0), 0, 1)
		if t > lastT + 0.002 then
			table.insert(kps, NumberSequenceKeypoint.new(t, 1 - (1 - base) * visAt(R, math.clamp(x, s0 + 1e-3, s1 - 1e-3))))
			lastT = t
		end
	end
	if kps[1].Time ~= 0 then table.insert(kps, 1, NumberSequenceKeypoint.new(0, kps[1].Value)) end
	if kps[#kps].Time ~= 1 then table.insert(kps, NumberSequenceKeypoint.new(1, kps[#kps].Value)) end
	while #kps > 20 do table.remove(kps, #kps - 1) end
	return NumberSequence.new(kps)
end

-- a badge: the Server events pill on a stem, always on top, gone beyond maxDist
local function badge(R, pos, text, sub, maxDist)
	local a = att(R, pos, Vector3.xAxis, Vector3.zAxis)
	local bb = Instance.new("BillboardGui")
	bb.Adornee = a; bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.MaxDistance = maxDist
	bb.Size = UDim2.fromOffset(320, 62); bb.SizeOffset = Vector2.new(0, 0.5); bb.ResetOnSpawn = false
	local edge = C.gold
	local stem = Instance.new("Frame")
	stem.AnchorPoint = Vector2.new(0.5, 1); stem.Position = UDim2.new(0.5, 0, 1, 0); stem.Size = UDim2.fromOffset(2, 26)
	stem.BackgroundColor3 = edge; stem.BorderSizePixel = 0; stem.BackgroundTransparency = 0.15; stem.Parent = bb
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5); dot.Position = UDim2.new(0.5, 0, 1, -1); dot.Size = UDim2.fromOffset(7, 7)
	dot.BackgroundColor3 = edge; dot.BorderSizePixel = 0; dot.Parent = bb
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(0.5, 1); pill.Position = UDim2.new(0.5, 0, 1, -25)
	pill.Size = UDim2.fromOffset(0, 24); pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = C.panel; pill.BackgroundTransparency = 0.06; pill.BorderSizePixel = 0; pill.Parent = bb
	Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 5)
	local st = Instance.new("UIStroke", pill); st.Color = edge; st.Thickness = 1.5; st.Transparency = 0.1
	local pad = Instance.new("UIPadding", pill); pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 9)
	local lay = Instance.new("UIListLayout", pill); lay.FillDirection = Enum.FillDirection.Horizontal
	lay.VerticalAlignment = Enum.VerticalAlignment.Center; lay.Padding = UDim.new(0, 6); lay.SortOrder = Enum.SortOrder.LayoutOrder
	local function lbl(t, color, size, order)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1; l.Font = Enum.Font.GothamBlack; l.TextSize = size; l.TextColor3 = color
		l.Text = t; l.Size = UDim2.fromOffset(0, 24); l.AutomaticSize = Enum.AutomaticSize.X; l.LayoutOrder = order; l.Parent = pill
	end
	if sub then lbl(sub, edge, 11, 1) end
	lbl(text, C.cream, 14, 2)
	bb.Parent = R.gui
	return bb
end
-- a ring of four Bezier quarter arcs
local function ring(R, center, r, width, color, transp, z)
	local A = {}
	for k = 0, 3 do
		local ang = k * math.pi / 2
		local tan = Vector3.new(-math.sin(ang), 0, math.cos(ang))
		A[k] = att(R, center + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r), tan, tan:Cross(Vector3.yAxis))
	end
	local B = {}
	for k = 0, 3 do
		local b = beam(R, A[k], A[(k + 1) % 4], width, color, transp, z)
		b.CurveSize0 = r * 0.5523; b.CurveSize1 = r * 0.5523
		B[k + 1] = b
	end
	return { A = A, B = B }
end
local function ringSet(rg, center, r, width, transp)
	for k = 0, 3 do
		local ang = k * math.pi / 2
		local tan = Vector3.new(-math.sin(ang), 0, math.cos(ang))
		setAtt(rg.A[k], center + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r), tan, tan:Cross(Vector3.yAxis))
	end
	for _, b in rg.B do
		b.CurveSize0 = r * 0.5523; b.CurveSize1 = r * 0.5523; b.Width0 = width; b.Width1 = width
		b.Transparency = NumberSequence.new(transp)
	end
end

-- ---------- one route ----------
local function destroyRoute(R)
	for _, a in R.atts do a:Destroy() end
	R.folder:Destroy(); R.gui:Destroy()
end
local function refresh(R)
	for _, sp in R.spans do
		local vis = sp.s1 > R.sEat and sp.s0 < R.L - R.ringR
		sp.core.Enabled = vis; sp.casing.Enabled = vis
		if vis then
			sp.core.Transparency = seqFor(R, sp.s0, sp.s1, 0)
			sp.casing.Transparency = seqFor(R, sp.s0, sp.s1, 0.5)
		end
	end
	for _, c in R.chev do for _, a in c.arms do a.Enabled = c.s > R.sEat + R.fadeIn * 0.6 end end
end
local function goalName(p)
	local ok, i = pcall(ZoneMap.ZoneAt, p)
	local z = ok and i and ZoneMap.Data and ZoneMap.Data.Zones[i]
	return z and z.name and z.name ~= "" and z.name:upper() or "OBJECTIVE"
end
local function build(model, data, full, paceName)
	local R = { model = model, data = data, full = full, paceName = paceName, pace = PACE[paceName], sEat = 0, fadeIn = 5,
		ringR = full and 2.3 or 0, spans = {}, chev = {}, glints = {}, atts = {} }
	R.folder = Instance.new("Folder"); R.folder.Name = model.Name; R.folder.Parent = root
	R.gui = Instance.new("Folder"); R.gui.Name = model.Name; R.gui.Parent = guiRoot
	refreshFilter()
	local S, L = drape(fillet(data.pts, 1))
	R.S, R.L = S, L
	local SPAN = full and SPAN_FULL or SPAN_LITE
	local n = math.max(1, math.ceil(L / SPAN))
	local A = {}
	for k = 0, n do
		local s = math.min(L, k * L / n)
		local p, fwd, side = at(S, s)
		A[k] = { a = att(R, p, fwd, side), s = s }
	end
	for k = 1, n do
		local s0, s1 = A[k - 1].s, A[k].s
		local cs = (s1 - s0) / 3
		local casing = beam(R, A[k - 1].a, A[k].a, 0.72, C.ink, 0.5, 0)
		local core = beam(R, A[k - 1].a, A[k].a, 0.5, C.pale, 0, 0.04)
		for _, b in { casing, core } do b.CurveSize0 = cs; b.CurveSize1 = cs end
		table.insert(R.spans, { s0 = s0, s1 = s1, core = core, casing = casing, mid = A[k - 1].a.WorldPosition:Lerp(A[k].a.WorldPosition, 0.5) })
	end
	if full then
		-- chevrons every 13 studs (on the dashes when dashed)
		local pace = R.pace
		local per = pace.off > 0 and (pace.on + pace.off) or 1
		local step = pace.off > 0 and per * math.max(1, math.round(13 / per)) or 13
		local s = R.fadeIn + 6
		while s < L - R.ringR - 5 do
			local sc = pace.off > 0 and (R.fadeIn + math.floor((s - R.fadeIn) / per) * per + pace.on / 2) or s
			local p, fwd, side = at(S, sc)
			local up = Vector3.new(0, 0.03, 0)
			local tipP = p + fwd * 0.24 + up
			local arms = {}
			for _, sg in { -1, 1 } do
				local tail = p - fwd * 0.22 + side * sg * 0.27 + up
				local dir = tipP - tail
				local ta = att(R, tail, dir, dir:Cross(Vector3.yAxis))
				local tb = att(R, tipP, dir, dir:Cross(Vector3.yAxis))
				table.insert(arms, beam(R, ta, tb, 0.12, C.ink, 0.3, 0.08))
			end
			table.insert(R.chev, { s = sc, arms = arms })
			s += step
		end
		-- goal ring, centre dot, pulse
		local gp = S[#S].p
		R.ringIn = ring(R, gp, R.ringR, 0.25, C.cream, 0.05, 0.06)
		R.ringOut = ring(R, gp, R.ringR, 0.48, C.ink, 0.5, 0)
		R.dot = ring(R, gp, 0.24, 0.42, C.cream, 0.05, 0.06)
		R.pulse = ring(R, gp, R.ringR, 0.18, C.cream, 0.4, 0.05)
		-- glints gliding toward the goal
		for g = 1, pace.glints do
			local a0 = att(R, S[1].p, S[1].fwd, S[1].side); local a1 = att(R, S[1].p, S[1].fwd, S[1].side)
			local b = beam(R, a0, a1, 0.32, C.glint, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.75, 0.12), NumberSequenceKeypoint.new(1, 0.55) }), 0.07)
			table.insert(R.glints, { a0 = a0, a1 = a1, b = b, s = -(g - 1) * (L / pace.glints) })
		end
		-- the goal badge
		badge(R, gp + Vector3.new(0, 0.4, 0), goalName(gp), pace.label, 300)
	end
	refresh(R)
	return R
end

-- ---------- the theatre map ----------
local mapBox, mapSize
local mapDirty = true
local function mapFrame()
	local sm = PG:FindFirstChild("SquadMap")
	local panel = sm and sm:FindFirstChild("MapPanel")
	if not (panel and panel.Visible) then return nil end
	for _, d in panel:GetDescendants() do
		if d:IsA("UIAspectRatioConstraint") and d.Parent:IsA("Frame") then return d.Parent end
	end
	return nil
end
local function mseg(parent, ax, ay, bx, by, th, color, transp, z)
	local dx, dy = bx - ax, by - ay
	local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset((ax + bx) / 2, (ay + by) / 2)
	f.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + th, th)
	f.Rotation = math.deg(math.atan2(dy, dx))
	f.BackgroundColor3 = color; f.BackgroundTransparency = transp; f.ZIndex = z
	Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
	f.Parent = parent
end
local function drawMap()
	mapDirty = false
	local map = mapFrame()
	if not map then if mapBox then mapBox:Destroy(); mapBox = nil end return end
	if not (mapBox and mapBox.Parent == map) then
		if mapBox then mapBox:Destroy() end
		mapBox = Instance.new("Frame"); mapBox.Name = "RouteLines"; mapBox.BackgroundTransparency = 1
		mapBox.Size = UDim2.fromScale(1, 1); mapBox.ZIndex = 5; mapBox.Parent = map
	end
	mapBox:ClearAllChildren()
	local D = ZoneMap.Data
	if not D then return end
	local W, H = D.COLS * D.CELL, D.ROWS * D.CELL
	local sz = map.AbsoluteSize
	mapSize = sz
	local function px(p) return (p.X - D.X0) / W * sz.X, (p.Z - D.Z0) / H * sz.Y end
	for _, R in routes do
		local s0, s1 = R.sEat, R.L - (R.full and 1 or 0)
		if s1 - s0 < 3 then continue end
		local step = math.max(2.5, (s1 - s0) / 60)
		local prevX, prevY = px((at(R.S, s0)))
		local k, s = 0, s0
		while s < s1 do
			local sn = math.min(s1, s + step)
			local x, y = px((at(R.S, sn)))
			mseg(mapBox, prevX, prevY, x, y, 8, C.ink, 0.2, 2)
			if R.pace.off == 0 or k % 2 == 0 then mseg(mapBox, prevX, prevY, x, y, 4, C.pale, 0, 3) end
			prevX, prevY, s, k = x, y, sn, k + 1
		end
		if R.full then
			local gx, gy = px(R.S[#R.S].p)
			local g = Instance.new("Frame"); g.AnchorPoint = Vector2.new(0.5, 0.5); g.Position = UDim2.fromOffset(gx, gy)
			g.Size = UDim2.fromOffset(14, 14); g.BackgroundColor3 = C.ink; g.BackgroundTransparency = 0.3; g.ZIndex = 4; g.Parent = mapBox
			Instance.new("UICorner", g).CornerRadius = UDim.new(1, 0)
			local st = Instance.new("UIStroke", g); st.Color = C.cream; st.Thickness = 2.5
		end
	end
end

-- ---------- what should be shown ----------
-- (Off unless the player turned it on: owner, 13 Dec 2026)
local function setting() local g = PG:FindFirstChild("Garage"); return g ~= nil and g:GetAttribute("RouteLine") == true end
local function hiddenNow() return not setting() or LP:GetAttribute("Driving") ~= nil or LP:GetAttribute("InCutscene") == true end
local function clearAll()
	for m, R in routes do destroyRoute(R); routes[m] = nil end
	mapDirty = true
end
local function wanted()
	local out = {}
	if hiddenNow() then return out end
	local sf = workspace:FindFirstChild("Squads")
	local mine = sf and sf:FindFirstChild(LP.Name)
	if not mine then return out end
	local lead, leadI
	-- (no tank selected: orders go to the whole platoon, so the whole platoon's routes show)
	local any = false
	for _, m in mine:GetChildren() do if m:FindFirstChild("SelHL") then any = true break end end
	for _, m in mine:GetChildren() do
		local i = tonumber(m.Name:match("^Tank_(%d+)$"))
		local r = i and m:GetAttribute("Route")
		if r and (m:FindFirstChild("SelHL") or not any) and not m:GetAttribute("Destroyed") then
			out[m] = { str = r, pace = m:GetAttribute("Slow") == true and "SLOW" or "ADVANCE" }
			if not leadI or i < leadI then lead, leadI = m, i end
		end
	end
	if lead then out[lead].full = true end
	return out
end
local function sync()
	local want = wanted()
	for m, R in routes do
		local w = want[m]
		if not w or w.str ~= R.str or w.pace ~= R.paceName or (w.full == true) ~= R.full or not m.Parent then
			destroyRoute(R); routes[m] = nil; mapDirty = true
		end
	end
	for m, w in want do
		if not routes[m] then
			local data = decode(w.str)
			if data then
				local ok, R = pcall(build, m, data, w.full == true, w.pace)
				if ok and R then R.str = w.str; routes[m] = R; mapDirty = true
				elseif not ok then warn("[RouteLine] " .. tostring(R)) end
			end
		end
	end
end

-- ---------- every frame ----------
local t0 = os.clock()
local acc, poll, mapT = 0, 0, 0
RS.RenderStepped:Connect(function(dt)
	poll += dt
	if poll > 0.25 then poll = 0; sync() end
	acc += dt
	local slow = acc > 0.1
	if slow then acc = 0 end
	local cam = workspace.CurrentCamera
	for m, R in routes do
		-- eat the line behind the tank
		if slow and m.Parent then
			local tp = flat(m:GetPivot().Position)
			local best, bs = math.huge, R.sEat
			for i = 1, #R.S, 2 do
				local q = R.S[i]
				local d = (Vector3.new(q.x, 0, q.z) - tp).Magnitude
				if d < best then best = d; bs = q.s end
			end
			if best < 12 and bs - 1 > R.sEat + 0.3 then
				R.sEat = bs - 1; refresh(R)
				if math.floor(R.sEat / 3) ~= R.mapEat then R.mapEat = math.floor(R.sEat / 3); mapDirty = true end
			end
		end
		if R.full then
			for _, g in R.glints do
				g.s += R.pace.speed * dt
				local endS = R.L - R.ringR
				if g.s > endS + 3 then g.s = R.sEat + R.fadeIn * 0.5 - 4 end
				local head = math.min(g.s, endS)
				local tail = math.max(head - 3, R.sEat + 1)
				local show = head - tail > 0.8
				g.b.Enabled = show
				if show then
					local p0, f0, s0 = at(R.S, tail); local p1, f1, s1 = at(R.S, head)
					setAtt(g.a0, p0 + Vector3.new(0, 0.02, 0), f0, s0); setAtt(g.a1, p1 + Vector3.new(0, 0.02, 0), f1, s1)
					g.b.CurveSize0 = (head - tail) / 3; g.b.CurveSize1 = (head - tail) / 3
				end
			end
			local u = ((os.clock() - t0) % 2.2) / 2.2
			ringSet(R.pulse, R.S[#R.S].p, R.ringR + u * 3, 0.18 * (1 - u) + 0.05, 0.35 + 0.65 * u)
		end
		-- the width holds from far away (thin from above, otherwise)
		if slow then
			for _, sp in R.spans do
				-- (owner, 13 Dec: "a little skinnier", then "Thinner still": about 0.6 studs at the normal 40-stud camera,
				--  never under 0.5 so it stays visible behind a tank and on phones)
				local w = math.clamp(0.35 + (cam.CFrame.Position - sp.mid).Magnitude * 0.006, 0.5, 2.6)
				sp.core.Width0 = w; sp.core.Width1 = w
				local cw = w + 0.16 + 0.08 * w
				sp.casing.Width0 = cw; sp.casing.Width1 = cw
			end
		end
	end
	mapT += dt
	if mapT > 0.5 then
		mapT = 0
		local map = mapFrame()
		if (map and (mapDirty or map.AbsoluteSize ~= mapSize or not (mapBox and mapBox.Parent == map))) or (not map and mapBox) then drawMap() end
	end
end)
LP:GetAttributeChangedSignal("Driving"):Connect(function() if hiddenNow() then clearAll() end end)
LP:GetAttributeChangedSignal("InCutscene"):Connect(function() if hiddenNow() then clearAll() end end)
task.spawn(function()
	local g = PG:WaitForChild("Garage", 60)
	if g then g:GetAttributeChangedSignal("RouteLine"):Connect(function() if hiddenNow() then clearAll() end; mapDirty = true end) end
end)

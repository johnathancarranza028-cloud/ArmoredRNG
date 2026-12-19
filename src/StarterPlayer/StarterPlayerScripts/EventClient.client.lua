--[[
  EventClient - what the battlefield events show you (server: SessionKit.Events, via Combat.Fx "Event").
    Banner(id, title, sub, colour, secs?)   a strip under the clock; with secs, a countdown
    BannerEnd(id)
    Circle(pos, radius, secs)               artillery about to land: a red ring on the ground + countdown
    Route(id, {points}, colour?)            a road to follow: glowing chevrons (convoy orange, advance green)
    RouteEnd(id)
    Result(text, colour)                    big centre-screen result ("CONVOY DESTROYED  +500")
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local Fx = game.ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Fx")

local gui = Instance.new("ScreenGui"); gui.Name = "Events"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 40; gui.Parent = pg
-- (bug batch 1, 10 Dec 2026: the event cards, INCOMING labels and result flash sat on top of Legendary films. While
--  a film or crate scene plays (player attribute InCutscene) the whole layer is off; the cards keep running - their
--  clocks and BannerEnd still apply - and whatever is still up shows again when the film ends.)
local function filmGate() gui.Enabled = player:GetAttribute("InCutscene") ~= true end
player:GetAttributeChangedSignal("InCutscene"):Connect(filmGate); filmGate()
local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1; holder.AnchorPoint = Vector2.new(0.5, 0)
holder.Position = UDim2.new(0.5, 0, 0, 92); holder.Size = UDim2.fromOffset(520, 200); holder.AutomaticSize = Enum.AutomaticSize.Y; holder.Parent = gui
local list = Instance.new("UIListLayout"); list.Padding = UDim.new(0, 6); list.HorizontalAlignment = Enum.HorizontalAlignment.Center; list.Parent = holder
-- (they sat on a menu window's title and tabs: while a window or the theatre map is open they wait, hidden)
task.spawn(function()
  while true do
    local g = pg:FindFirstChild("Garage"); local sm = pg:FindFirstChild("SquadMap"); local mp = sm and sm:FindFirstChild("MapPanel", true)
    holder.Visible = not ((g and (g:GetAttribute("Open") or g:GetAttribute("InFactory"))) or (mp and mp.Visible))
    -- (while a support call-in is being aimed its instructions banner sits at the top (y 64-110): the cards
    -- move down below it instead of covering it)
    local st = pg:FindFirstChild("SupportTargeting"); local bn = st and st:FindFirstChildWhichIsA("TextLabel")
    -- (both guis ignore the top-bar inset, so the banner's own offset is in the same space as the cards')
    local y = (bn and bn.Visible) and (bn.Position.Y.Offset + bn.AbsoluteSize.Y + 8) or 92
    if holder.Position.Y.Offset ~= y then holder.Position = UDim2.new(0.5, 0, 0, y) end
    task.wait(0.25)
  end
end)

local fxFolder = Instance.new("Folder"); fxFolder.Name = "EventFX"; fxFolder.Parent = workspace
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
local function ground(p)
  local ex = { fxFolder }
  local sq = workspace:FindFirstChild("Squads"); if sq then table.insert(ex, sq) end
  if player.Character then table.insert(ex, player.Character) end
  rp.FilterDescendantsInstances = ex
  local h = workspace:Raycast(p + Vector3.new(0, 40, 0), Vector3.new(0, -90, 0), rp)
  return h and h.Position or p
end
local function hex(c) return typeof(c) == "Color3" and c or Color3.fromRGB(255, 200, 90) end

-- ---------- banners ----------
local banners = {}
local function fmt(s) s = math.max(0, math.floor(s)); return string.format("%d:%02d", s // 60, s % 60) end
local function banner(id, title, sub, col, secs)
  local b = banners[id]
  if b then b.F:Destroy() end
  col = hex(col)
  -- (a button: click it to unfold the whole order when it doesn't fit on one line)
  local f = Instance.new("TextButton"); f.Text = ""; f.AutoButtonColor = false; f.Size = UDim2.fromOffset(500, 54); f.BackgroundColor3 = Color3.fromRGB(22, 24, 20); f.BackgroundTransparency = 0.15
  local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = f
  local st = Instance.new("UIStroke"); st.Color = col; st.Thickness = 2; st.Parent = f
  local bar = Instance.new("Frame"); bar.Size = UDim2.new(0, 5, 1, -12); bar.Position = UDim2.fromOffset(8, 6); bar.BackgroundColor3 = col; bar.BorderSizePixel = 0; bar.Parent = f
  local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Position = UDim2.fromOffset(22, 6); t.Size = UDim2.new(1, -110, 0, 22)
  t.Font = Enum.Font.GothamBlack; t.TextSize = 18; t.TextColor3 = col; t.TextXAlignment = Enum.TextXAlignment.Left; t.Text = title; t.Parent = f
  local s = Instance.new("TextLabel"); s.BackgroundTransparency = 1; s.Position = UDim2.fromOffset(22, 28); s.Size = UDim2.new(1, -110, 0, 18)
  s.Font = Enum.Font.GothamMedium; s.TextSize = 13; s.TextColor3 = Color3.fromRGB(225, 225, 215); s.TextXAlignment = Enum.TextXAlignment.Left; s.TextYAlignment = Enum.TextYAlignment.Top; s.TextTruncate = Enum.TextTruncate.AtEnd; s.Text = sub or ""; s.Parent = f
  -- too long for one line: a chevron says there's more, and a click opens / closes it
  local more = Instance.new("TextLabel"); more.BackgroundTransparency = 1; more.AnchorPoint = Vector2.new(1, 0); more.Position = UDim2.new(1, -92, 0, 28)
  more.Size = UDim2.fromOffset(16, 18); more.Font = Enum.Font.GothamBlack; more.TextSize = 13; more.TextColor3 = col; more.Text = "▼"; more.Visible = false; more.Parent = f
  local open = false
  local function fits() return s.TextFits end
  task.defer(function() if s.Parent then more.Visible = not fits() end end)
  f.Activated:Connect(function()
    if not open and fits() then return end
    open = not open
    if open then
      s.TextWrapped = true; s.TextTruncate = Enum.TextTruncate.None
      local h = game:GetService("TextService"):GetTextSize(s.Text, s.TextSize, s.Font, Vector2.new(s.AbsoluteSize.X, 1000)).Y
      s.Size = UDim2.new(1, -110, 0, h + 2)
      f.Size = UDim2.fromOffset(500, math.max(54, 34 + h))
      more.Text = "▲"
    else
      s.TextWrapped = false; s.TextTruncate = Enum.TextTruncate.AtEnd; s.Size = UDim2.new(1, -110, 0, 18)
      f.Size = UDim2.fromOffset(500, 54); more.Text = "▼"
    end
  end)
  local clock = Instance.new("TextLabel"); clock.BackgroundTransparency = 1; clock.AnchorPoint = Vector2.new(1, 0.5); clock.Position = UDim2.new(1, -12, 0.5, 0); clock.Size = UDim2.fromOffset(80, 30)
  clock.Font = Enum.Font.GothamBlack; clock.TextSize = 22; clock.TextColor3 = Color3.new(1, 1, 1); clock.TextXAlignment = Enum.TextXAlignment.Right; clock.Text = ""; clock.Parent = f
  f.Parent = holder
  local ends = secs and (os.clock() + secs) or nil
  banners[id] = { F = f, Clock = clock, Ends = ends }
  -- slide in
  f.BackgroundTransparency = 1; st.Transparency = 1
  TweenService:Create(f, TweenInfo.new(0.35), { BackgroundTransparency = 0.15 }):Play()
  TweenService:Create(st, TweenInfo.new(0.35), { Transparency = 0 }):Play()
end
local function bannerEnd(id)
  local b = banners[id]; if not b then return end
  banners[id] = nil
  TweenService:Create(b.F, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
  task.delay(0.4, function() b.F:Destroy() end)
end

-- ---------- result flash ----------
local res = Instance.new("TextLabel"); res.BackgroundTransparency = 1; res.AnchorPoint = Vector2.new(0.5, 0.5); res.Position = UDim2.fromScale(0.5, 0.3)
res.Size = UDim2.fromOffset(900, 60); res.Font = Enum.Font.GothamBlack; res.TextSize = 34; res.TextTransparency = 1; res.TextStrokeTransparency = 1; res.Parent = gui
local function result(text, col)
  res.Text = text; res.TextColor3 = hex(col); res.TextTransparency = 0; res.TextStrokeTransparency = 0.3
  res.TextSize = 26
  TweenService:Create(res, TweenInfo.new(0.3, Enum.EasingStyle.Back), { TextSize = 34 }):Play()
  task.delay(3.2, function() TweenService:Create(res, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end)
end

-- ---------- artillery circles ----------
local circles = {}
local MERGE_X, MERGE_Y = 150, 34   -- (screen px: INCOMING labels closer than this share one label)
local labelHost = Instance.new("Frame"); labelHost.BackgroundTransparency = 1; labelHost.Size = UDim2.fromScale(1, 1); labelHost.Parent = gui
local function circle(pos, r, secs)
  local g = ground(pos)
  local ring = Instance.new("Part"); ring.Anchored = true; ring.CanCollide = false; ring.CanQuery = false; ring.CanTouch = false; ring.CastShadow = false
  ring.Shape = Enum.PartType.Cylinder; ring.Material = Enum.Material.Neon; ring.Color = Color3.fromRGB(255, 60, 40); ring.Transparency = 0.55
  ring.Size = Vector3.new(0.12, r * 2, r * 2); ring.CFrame = CFrame.new(g + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)); ring.Parent = fxFolder
  local inner = ring:Clone(); inner.Size = Vector3.new(0.14, r * 2 - 1.2, r * 2 - 1.2); inner.Color = Color3.fromRGB(60, 10, 8); inner.Transparency = 0.75; inner.Material = Enum.Material.SmoothPlastic; inner.Parent = fxFolder
  local lbl = Instance.new("TextLabel"); lbl.BackgroundTransparency = 1; lbl.AnchorPoint = Vector2.new(0.5, 0.5); lbl.Size = UDim2.fromOffset(160, 40)
  lbl.Font = Enum.Font.GothamBlack; lbl.TextSize = 20; lbl.TextColor3 = Color3.fromRGB(255, 90, 70); lbl.TextStrokeTransparency = 0.2; lbl.Visible = false; lbl.Parent = labelHost
  table.insert(circles, { Ring = ring, Inner = inner, Label = lbl, Pos = g, Ends = os.clock() + secs, R = r })
end

-- ---------- convoy routes ----------
local routes = {}
local function route(id, pts, col)
  col = typeof(col) == "Color3" and col or Color3.fromRGB(255, 150, 50)
  if routes[id] then routes[id]:Destroy() end
  local f = Instance.new("Folder"); f.Name = "Route_" .. tostring(id); f.Parent = fxFolder
  routes[id] = f
  for k = 1, #pts - 1 do
    local a, b = pts[k], pts[k + 1]
    local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
    local len = d.Magnitude
    if len > 1 then
      local dir = d.Unit
      for s = 0, len, 7 do
        local p = ground(a + dir * s)
        for _, sgn in { -1, 1 } do
          local c = Instance.new("Part"); c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
          c.Material = Enum.Material.Neon; c.Color = col; c.Transparency = 0.35; c.Size = Vector3.new(0.35, 0.1, 1.8)
          c.CFrame = CFrame.new(p + Vector3.new(0, 0.15, 0)) * CFrame.lookAt(Vector3.zero, dir) * CFrame.new(sgn * 0.55, 0, 0.4) * CFrame.Angles(0, sgn * math.rad(40), 0)
          c:SetAttribute("Phase", s / 7)
          c.Parent = f
        end
      end
    end
  end
end

RunService.RenderStepped:Connect(function()
  local now = os.clock()
  for _, b in banners do if b.Ends then b.Clock.Text = fmt(b.Ends - now) end end
  local cam = workspace.CurrentCamera
  -- (round 5e: a barrage drops many circles close together and their INCOMING labels piled up into an
  -- unreadable heap. Labels whose screen spots fall within MERGE_X x MERGE_Y of a label already shown are
  -- folded into it: the soonest impact keeps its label and shows how many circles it stands for)
  local shown = {}
  for i = #circles, 1, -1 do
    local c = circles[i]
    local left = c.Ends - now
    if left <= 0 then
      c.Ring:Destroy(); c.Inner:Destroy(); c.Label:Destroy(); table.remove(circles, i)
    else
      c.Ring.Transparency = 0.35 + 0.35 * (0.5 + 0.5 * math.sin(now * (left < 2 and 18 or 8)))
      local v, on = cam:WorldToViewportPoint(c.Pos + Vector3.new(0, 3, 0))
      c.Label.Visible = false
      if on then table.insert(shown, { C = c, X = v.X, Y = v.Y, Left = left }) end
    end
  end
  table.sort(shown, function(a, b) return a.Left < b.Left end)
  local heads = {}
  for _, s in shown do
    local into
    for _, h in heads do
      if math.abs(h.X - s.X) < MERGE_X and math.abs(h.Y - s.Y) < MERGE_Y then into = h break end
    end
    if into then into.N += 1 else s.N = 1; table.insert(heads, s) end
  end
  for _, h in heads do
    local l = h.C.Label
    l.Visible = true
    l.Position = UDim2.fromOffset(h.X, h.Y)
    l.Text = h.N > 1 and string.format("INCOMING x%d  %.0f", h.N, math.ceil(h.Left)) or string.format("INCOMING  %.0f", math.ceil(h.Left))
  end
  for _, f in routes do
    for _, c in f:GetChildren() do
      local ph = c:GetAttribute("Phase") or 0
      c.Transparency = 0.15 + 0.6 * (0.5 + 0.5 * math.sin(now * 5 - ph * 0.8))
    end
  end
end)

Fx.OnClientEvent:Connect(function(kind, sub, ...)
  if kind ~= "Event" then return end
  local ok, err = pcall(function(...)
    if sub == "Banner" then banner(...)
    elseif sub == "BannerEnd" then bannerEnd(...)
    elseif sub == "Circle" then circle(...)
    elseif sub == "Route" then route(...)
    elseif sub == "RouteEnd" then local id = ...; if routes[id] then routes[id]:Destroy(); routes[id] = nil end
    elseif sub == "Result" then result(...)
    end
  end, ...)
  if not ok then warn("[EventClient] " .. tostring(sub) .. ": " .. tostring(err)) end
end)

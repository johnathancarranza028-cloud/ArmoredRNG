--[[
  AdminClient - the admin panel (only for players the server marks Admin). Toggle: the ADMIN button or F6.
  Header: who you're acting on (TARGET - cycles through the players in the server) and a live readout.
  Tabs:
    PLAYER  Supplies (quick add / take / set), platoon size, upgrades, reset profile
    TANKS   search + nation filter, every crate tank with what the target owns: + give, - remove; give all, clear
    BATTLE  teleport to any front, clear the front, kill infantry / armour, reveal enemies, repair, god mode,
            spawn an enemy vehicle in front of the target
    EVENTS  start any battlefield event, stop the running one, send a reinforcement column; time of day;
            push an update (rejoin / shut down this server or every server)
    DEBUG   server log switches, the target's battle numbers, the suspension test course
  Dangerous buttons (reset, clear) ask for a second click.
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local Squads = game.ReplicatedStorage:WaitForChild("Squads")
local Admin = Squads:WaitForChild("Admin", 30)
local C = require(Squads:WaitForChild("TankCatalog"))
local Defs = require(Squads:WaitForChild("AreaDefs"))
local SupplyIcon = require(Squads:WaitForChild("SupplyIcon"))
if not Admin then return end
-- (waits: a player made an admin from the panel mid-game gets it as soon as it's given)
while player:GetAttribute("Admin") ~= true do player:GetAttributeChangedSignal("Admin"):Wait() end

local COL = { Panel = Color3.fromRGB(24, 26, 22), Panel2 = Color3.fromRGB(40, 43, 37), Panel3 = Color3.fromRGB(54, 58, 50), Text = Color3.fromRGB(236, 232, 214),
  Dim = Color3.fromRGB(150, 148, 134), Red = Color3.fromRGB(220, 80, 66), Green = Color3.fromRGB(130, 220, 110), Gold = Color3.fromRGB(236, 196, 90),
  Accent = Color3.fromRGB(170, 60, 50), GreenB = Color3.fromRGB(56, 92, 52), GoldB = Color3.fromRGB(140, 104, 40), RedB = Color3.fromRGB(120, 42, 36), BlueB = Color3.fromRGB(44, 70, 104) }
local function corner(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 6); c.Parent = o end
local function stroke(o, col, th) local s = Instance.new("UIStroke"); s.Color = col; s.Thickness = th or 1; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s end
local function lbl(parent, text, size, pos, ts, col, font, align)
  local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = size; l.Position = pos or UDim2.new()
  l.Font = font or Enum.Font.GothamBold; l.TextSize = ts or 13; l.TextColor3 = col or COL.Text; l.Text = text
  l.TextXAlignment = align or Enum.TextXAlignment.Left; l.TextTruncate = Enum.TextTruncate.AtEnd; l.Parent = parent; return l
end
local function btn(parent, text, size, pos, col)
  local b = Instance.new("TextButton"); b.Size = size; b.Position = pos or UDim2.new(); b.BackgroundColor3 = col or COL.Panel2; b.BorderSizePixel = 0
  b.Font = Enum.Font.GothamBold; b.TextSize = 12; b.TextColor3 = COL.Text; b.Text = text; b.AutoButtonColor = true; b.Parent = parent; corner(b, 5)
  return b
end
local function box(parent, hint, size, pos)
  local t = Instance.new("TextBox"); t.Size = size; t.Position = pos; t.BackgroundColor3 = Color3.fromRGB(14, 15, 13); t.BorderSizePixel = 0
  t.Font = Enum.Font.Gotham; t.TextSize = 13; t.TextColor3 = COL.Text; t.PlaceholderText = hint; t.PlaceholderColor3 = COL.Dim; t.Text = ""
  t.ClearTextOnFocus = false; t.TextXAlignment = Enum.TextXAlignment.Left; t.Parent = parent; corner(t, 5)
  local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 8); p.Parent = t
  stroke(t, COL.Panel3)
  return t
end
local function section(parent, text, y)
  local l = lbl(parent, text, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, y), 11, COL.Gold, Enum.Font.GothamBlack)
  local line = Instance.new("Frame"); line.BackgroundColor3 = COL.Panel3; line.BorderSizePixel = 0; line.Size = UDim2.new(1, 0, 0, 1); line.Position = UDim2.fromOffset(0, y + 17); line.Parent = parent
  return l
end

-- ---------------- frame ----------------
local gui = Instance.new("ScreenGui"); gui.Name = "AdminPanel"; gui.ResetOnSpawn = false; gui.DisplayOrder = 9; gui.Parent = player:WaitForChild("PlayerGui")
local toggle = btn(gui, "ADMIN", UDim2.fromOffset(96, 30), UDim2.new(0, 12, 1, -42), Color3.fromRGB(110, 40, 36))
local W, H = 470, 560
local panel = Instance.new("Frame"); panel.Size = UDim2.fromOffset(W, H); panel.Position = UDim2.new(0, 152, 1, -12 - H)
panel.BackgroundColor3 = COL.Panel; panel.BackgroundTransparency = 0.03; panel.BorderSizePixel = 0; panel.Visible = false; panel.Active = true; panel.Parent = gui; corner(panel, 10)
stroke(panel, COL.Accent, 1.5)
local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 14); pad.PaddingRight = UDim.new(0, 14); pad.PaddingTop = UDim.new(0, 10); pad.Parent = panel
-- drag by the title bar
local titleBar = Instance.new("Frame"); titleBar.BackgroundTransparency = 1; titleBar.Size = UDim2.new(1, 0, 0, 26); titleBar.Parent = panel
lbl(titleBar, "ADMIN PANEL", UDim2.new(0, 200, 1, 0), nil, 17, COL.Gold, Enum.Font.GothamBlack)
lbl(titleBar, "F6", UDim2.new(0, 60, 1, 0), UDim2.new(1, -90, 0, 0), 11, COL.Dim, Enum.Font.Gotham, Enum.TextXAlignment.Right)
local close = btn(titleBar, "X", UDim2.fromOffset(24, 24), UDim2.new(1, -24, 0, 0), COL.RedB)
do
  local dragging, start, startPos
  titleBar.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = true; start = i.Position; startPos = panel.Position end
  end)
  UIS.InputChanged:Connect(function(i)
    if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
      local d = i.Position - start
      panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
  end)
  UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
end

-- target + live readout
local target = nil   -- nil = me
local targetName = player.Name
local tBtn = btn(panel, "TARGET: " .. player.Name .. "  >", UDim2.fromOffset(200, 26), UDim2.fromOffset(0, 32), COL.BlueB)
local meBtn = btn(panel, "ME", UDim2.fromOffset(40, 26), UDim2.fromOffset(206, 32), COL.Panel2)
local readout = lbl(panel, "", UDim2.new(1, -252, 0, 26), UDim2.fromOffset(252, 32), 11, COL.Dim, Enum.Font.Gotham, Enum.TextXAlignment.Right)
readout.TextWrapped = true; readout.TextTruncate = Enum.TextTruncate.None

-- tabs
local TABS = { "PLAYER", "TANKS", "BATTLE", "EVENTS", "SCENES", "DEBUG" }
local tabBar = Instance.new("Frame"); tabBar.BackgroundTransparency = 1; tabBar.Size = UDim2.new(1, 0, 0, 28); tabBar.Position = UDim2.fromOffset(0, 66); tabBar.Parent = panel
local tl = Instance.new("UIListLayout"); tl.FillDirection = Enum.FillDirection.Horizontal; tl.Padding = UDim.new(0, 4); tl.SortOrder = Enum.SortOrder.LayoutOrder; tl.Parent = tabBar
local pages, tabBtns = {}, {}
local body = Instance.new("Frame"); body.BackgroundTransparency = 1; body.Size = UDim2.new(1, 0, 1, -134); body.Position = UDim2.fromOffset(0, 102); body.Parent = panel
for k, n in TABS do
  local b = btn(tabBar, n, UDim2.fromOffset((W - 28 - 16) / #TABS, 28), nil, COL.Panel2); b.LayoutOrder = k; b.TextSize = 11
  tabBtns[n] = b
  local pg = Instance.new("ScrollingFrame"); pg.BackgroundTransparency = 1; pg.BorderSizePixel = 0; pg.Size = UDim2.fromScale(1, 1); pg.Visible = false
  pg.ScrollBarThickness = 4; pg.CanvasSize = UDim2.new(); pg.AutomaticCanvasSize = Enum.AutomaticSize.Y; pg.ScrollingDirection = Enum.ScrollingDirection.Y; pg.Parent = body
  pages[n] = pg
end
local current
local function showTab(n)
  current = n
  for k, pg in pages do pg.Visible = k == n end
  for k, b in tabBtns do b.BackgroundColor3 = k == n and COL.Accent or COL.Panel2 end
end
for n, b in tabBtns do b.Activated:Connect(function() showTab(n) end) end

-- status line
local status = lbl(panel, "Ready.", UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, -26), 12, COL.Dim, Enum.Font.GothamMedium)
local function say(res)
  if res and res.Ok then status.Text = "OK - " .. res.Ok; status.TextColor3 = COL.Green
  elseif res and res.Error then status.Text = "ERROR - " .. res.Error; status.TextColor3 = COL.Red
  elseif not res then status.Text = "ERROR - no answer from the server"; status.TextColor3 = COL.Red end
end
local refreshInfo, refreshTanks
local function call(cmd, a, b, quiet)
  local ok, res = pcall(function() return Admin:InvokeServer(cmd, target, a, b) end)
  if not quiet then say(ok and res or nil) end
  if not quiet and ok and res and res.Ok then task.delay(0.3, function() if refreshInfo then refreshInfo() end end) end
  return ok and res
end
-- a button that needs a second click within 3 s
local function confirmBtn(parent, text, size, pos, col, fn)
  local b = btn(parent, text, size, pos, col)
  local armed
  b.Activated:Connect(function()
    if armed then armed = nil; b.Text = text; fn() return end
    armed = true; b.Text = "SURE? CLICK AGAIN"
    task.delay(3, function() if armed then armed = nil; b.Text = text end end)
  end)
  return b
end
local function grid(parent, y, h, cw, ch)
  local f = Instance.new("Frame"); f.BackgroundTransparency = 1; f.Size = UDim2.new(1, -6, 0, h); f.Position = UDim2.fromOffset(0, y); f.Parent = parent
  local g = Instance.new("UIGridLayout"); g.CellSize = UDim2.fromOffset(cw, ch); g.CellPadding = UDim2.fromOffset(5, 5); g.SortOrder = Enum.SortOrder.LayoutOrder; g.Parent = f
  return f
end

-- ================= PLAYER =================
local P = pages.PLAYER
section(P, "SUPPLIES", 0)
SupplyIcon.Make(P, 20, UDim2.fromOffset(0, 24))
local supNow = lbl(P, "-", UDim2.fromOffset(200, 20), UDim2.fromOffset(26, 24), 16, COL.Gold, Enum.Font.GothamBlack)
local qg = grid(P, 50, 26, 66, 26)
for k, n in { 500, 1000, 5000, 25000, -1000, -5000 } do
  local b = btn(qg, (n > 0 and "+" or "") .. n, UDim2.new(), nil, n > 0 and COL.GoldB or COL.RedB); b.LayoutOrder = k
  b.Activated:Connect(function() call("Supplies", n) end)
end
local supBox = box(P, "amount", UDim2.new(1, -150, 0, 28), UDim2.fromOffset(0, 84))
local addB = btn(P, "ADD", UDim2.fromOffset(68, 28), UDim2.new(1, -144, 0, 84), COL.GoldB)
local setB = btn(P, "SET TO", UDim2.fromOffset(68, 28), UDim2.new(1, -72, 0, 84), COL.BlueB)
addB.Activated:Connect(function() call("Supplies", supBox.Text) end)
setB.Activated:Connect(function() call("SetSupplies", supBox.Text) end)
section(P, "PLATOON SIZE", 126)
local slotBtns = {}
local sg = grid(P, 150, 30, 66, 30)
for n = 1, 6 do
  local b = btn(sg, n .. (n == 1 and " tank" or " tanks"), UDim2.new(), nil, COL.Panel2); b.LayoutOrder = n
  b.Activated:Connect(function() call("Slots", n) end)
  slotBtns[n] = b
end
section(P, "UPGRADES", 192)
btn(P, "MAX EVERY UPGRADE", UDim2.new(0.5, -3, 0, 30), UDim2.fromOffset(0, 216), COL.GreenB).Activated:Connect(function() call("MaxUpgrades") end)
confirmBtn(P, "RESET UPGRADES", UDim2.new(0.5, -3, 0, 30), UDim2.new(0.5, 3, 0, 216), COL.Panel3, function() call("ResetUpgrades") end)
section(P, "ADMIN BOX", 354)
lbl(P, "A free crate that only holds Legendary, Mythic, Unique and Exotic vehicles. It appears at the top of Garage > Crates.", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 376), 11, COL.Dim, Enum.Font.Gotham).TextWrapped = true
local abg = grid(P, 410, 30, 106, 30)
-- (four across whatever the panel's width: fixed 106-wide cells wrapped the last one onto the section below)
abg:FindFirstChildOfClass("UIGridLayout").CellSize = UDim2.new(0.25, -4, 0, 30)
for k, n in { 1, 5, 10, 25 } do
  local b = btn(abg, "+" .. n .. (n == 1 and " BOX" or " BOXES"), UDim2.new(), nil, Color3.fromRGB(150, 104, 24)); b.LayoutOrder = k
  b.Activated:Connect(function() call("AdminBox", n) end)
end
section(P, "GAME PASSES (click to give / take away · saved on the target's profile)", 452)
local passGrid = grid(P, 476, 3 * 35, 213, 30)
local passBtns = {}
local function renderPasses(list)
  for _, e in list or {} do
    local b = passBtns[e.Key]
    if not b then
      b = btn(passGrid, "", UDim2.new(), nil, COL.Panel2); b.TextSize = 11; b.LayoutOrder = #passGrid:GetChildren()
      b.Activated:Connect(function()
        local cur = b:GetAttribute("On") == true
        call("SetPass", e.Key, not cur)
        task.delay(0.3, function() local r = call("Passes", nil, nil, true); renderPasses(r and r.Data) end)
      end)
      passBtns[e.Key] = b
    end
    b:SetAttribute("On", e.On == true)
    b.Text = e.Name .. ": " .. (e.On and (e.Bought and "BOUGHT" or "ON") or "OFF")
    b.BackgroundColor3 = e.On and COL.GreenB or COL.Panel2
  end
end
local function refreshPasses() local r = call("Passes", nil, nil, true); renderPasses(r and r.Data) end
lbl(P, "Starter packs pay their Supplies + tank once per account, the first time they're turned on.", UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 584), 11, COL.Dim, Enum.Font.Gotham)
-- admin rights: pick a player with TARGET, then make them an admin (saved: every server, every visit)
section(P, "ADMIN RIGHTS (pick the player with TARGET first)", 610)
local rightsNow = lbl(P, "-", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 632), 12, COL.Dim, Enum.Font.GothamMedium)
local makeAdminB = btn(P, "MAKE ADMIN", UDim2.new(0.5, -3, 0, 30), UDim2.fromOffset(0, 654), COL.GreenB)
local refreshRights
local unAdminB = confirmBtn(P, "REMOVE ADMIN", UDim2.new(0.5, -3, 0, 30), UDim2.new(0.5, 3, 0, 654), COL.RedB, function()
  call("SetAdmin", false); task.delay(0.4, function() refreshRights() end)
end)
local spacer = Instance.new("Frame"); spacer.BackgroundTransparency = 1; spacer.Size = UDim2.fromOffset(1, 12); spacer.Position = UDim2.fromOffset(0, 690); spacer.Parent = P
makeAdminB.Activated:Connect(function() call("SetAdmin", true); task.delay(0.4, function() refreshRights() end) end)
function refreshRights()
  local r = call("AdminRights", nil, nil, true)
  local d = r and r.Data
  if not d then rightsNow.Text = "-" return end
  rightsNow.Text = targetName .. ": " .. (d.Head and "head admin" or (d.Admin and "admin" or "not an admin"))
  rightsNow.TextColor3 = d.Admin and COL.Gold or COL.Dim
  makeAdminB.Visible = d.CanGrant and not d.Admin
  unAdminB.Visible = d.CanGrant and d.Granted
  if not d.CanGrant then rightsNow.Text = rightsNow.Text .. (target == nil and "   (TARGET someone else to give or take rights)" or (d.Head and "" or "   (only the head admin can change this)")) end
end
makeAdminB.Visible = false; unAdminB.Visible = false
section(P, "PROFILE", 258)
lbl(P, "Wipes tanks, Supplies, slots, upgrades and tutorial progress (settings are kept).", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 280), 11, COL.Dim, Enum.Font.Gotham).TextWrapped = true
confirmBtn(P, "RESET PROFILE", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 312), COL.RedB, function() call("ResetProfile") end)

-- ================= TANKS =================
local T = pages.TANKS
local search = box(T, "search: T-34, Tiger, KV…", UDim2.new(1, -6, 0, 28), UDim2.fromOffset(0, 0))
local facs = { "All", "USSR", "US", "Germany" }
local fac = "All"
local fg = grid(T, 34, 24, 70, 24)
local facBtns = {}
for k, f in facs do
  local b = btn(fg, f, UDim2.new(), nil, COL.Panel2); b.LayoutOrder = k; b.TextSize = 11
  facBtns[f] = b
end
local list = Instance.new("Frame"); list.BackgroundTransparency = 1; list.Size = UDim2.new(1, -6, 0, 0); list.AutomaticSize = Enum.AutomaticSize.Y
list.Position = UDim2.fromOffset(0, 100); list.Parent = T
local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0, 4); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = list
local bulk = Instance.new("Frame"); bulk.BackgroundTransparency = 1; bulk.Size = UDim2.new(1, -6, 0, 28); bulk.Position = UDim2.fromOffset(0, 64); bulk.Parent = T
local giveAllB = btn(bulk, "OWN EVERY TANK (filter)", UDim2.new(0.5, -3, 1, 0), nil, COL.GreenB)
confirmBtn(bulk, "REMOVE ALL TANKS", UDim2.new(0.5, -3, 1, 0), UDim2.new(0.5, 3, 0, 0), COL.RedB, function() call("ClearTanks"); task.delay(0.4, function() refreshTanks() end) end)
giveAllB.Activated:Connect(function() call("GiveAll", fac ~= "All" and fac or nil); task.delay(0.4, function() refreshTanks() end) end)
local owned = {}
local playable = {}
for id, t in C.Tanks do if C.Rarity(t.Rarity) then table.insert(playable, id) end end
local RANK = {}
for k, r in C.Rarities do RANK[r.Id] = k end
table.sort(playable, function(a, b)
  local ta, tb = C.Tanks[a], C.Tanks[b]
  if ta.Faction ~= tb.Faction then return ta.Faction < tb.Faction end
  if (RANK[ta.Rarity] or 0) ~= (RANK[tb.Rarity] or 0) then return (RANK[ta.Rarity] or 0) < (RANK[tb.Rarity] or 0) end
  return ta.Name < tb.Name
end)
local function renderTanks()
  for _, c in list:GetChildren() do if c:IsA("Frame") then c:Destroy() end end
  local q = search.Text:lower():gsub("[%s%-%.]", "")
  local n = 0
  for k, id in playable do
    local t = C.Tanks[id]
    local match = q == "" or id:lower():find(q, 1, true) or t.Name:lower():gsub("[%s%-%.]", ""):find(q, 1, true)
    if match and (fac == "All" or t.Faction == fac) then
      n += 1
      local r = C.Rarity(t.Rarity)
      local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 34); row.BackgroundColor3 = COL.Panel2; row.BorderSizePixel = 0; row.LayoutOrder = k; row.Parent = list; corner(row, 5)
      local bar = Instance.new("Frame"); bar.Size = UDim2.new(0, 4, 1, -8); bar.Position = UDim2.fromOffset(4, 4); bar.BorderSizePixel = 0; bar.BackgroundColor3 = r and r.Color or COL.Dim; bar.Parent = row; corner(bar, 2)
      lbl(row, t.Name, UDim2.new(1, -170, 0, 16), UDim2.fromOffset(14, 3), 13, COL.Text)
      lbl(row, string.format("%s · %s · %s", t.Faction, t.Rarity, t.Type), UDim2.new(1, -170, 0, 12), UDim2.fromOffset(14, 19), 10, r and r.Color or COL.Dim, Enum.Font.Gotham)
      local cnt = owned[id] or 0
      lbl(row, cnt > 0 and (cnt .. "x") or "-", UDim2.fromOffset(40, 34), UDim2.new(1, -150, 0, 0), 14, cnt > 0 and COL.Green or COL.Dim, Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
      local minus = btn(row, "-", UDim2.fromOffset(34, 26), UDim2.new(1, -104, 0, 4), COL.RedB); minus.TextSize = 16
      local plus = btn(row, "+ GIVE", UDim2.fromOffset(62, 26), UDim2.new(1, -66, 0, 4), COL.GreenB)
      minus.Activated:Connect(function() call("Remove", id); task.delay(0.3, function() refreshTanks() end) end)
      plus.Activated:Connect(function() call("Give", id); task.delay(0.3, function() refreshTanks() end) end)
    end
  end
  if n == 0 then
    local row = Instance.new("Frame"); row.BackgroundTransparency = 1; row.Size = UDim2.new(1, 0, 0, 30); row.Parent = list
    lbl(row, "No tank matches.", UDim2.fromScale(1, 1), nil, 12, COL.Dim, Enum.Font.Gotham)
  end
end
function refreshTanks()
  local res = call("Owned", nil, nil, true)
  owned = (res and res.Data) or {}
  renderTanks()
end
local function hiliteFac() for f, b in facBtns do b.BackgroundColor3 = f == fac and COL.Accent or COL.Panel2 end end
for f, b in facBtns do b.Activated:Connect(function() fac = f; hiliteFac(); renderTanks() end) end
hiliteFac()
search:GetPropertyChangedSignal("Text"):Connect(renderTanks)
search.FocusLost:Connect(function(enter)
  if not enter then return end
  local res = call("Give", search.Text)
  if res and res.Ok then task.delay(0.3, function() refreshTanks() end) end
end)

-- ================= BATTLE =================
local B = pages.BATTLE
section(B, "TELEPORT TO FRONT", 0)
local tg = grid(B, 24, 4 * 31, 105, 26)          -- (four rows: WW2's 15 fronts)
local tpBtns = {}
-- the wars, each its own list of fronts: WW2's campaign, the Japanese sub-campaign, Korea and Vietnam
local WARS = {
  { "WW2", function() return Defs.Order end },
  { "JAPAN", function() return (Defs.Sub and Defs.Sub.Japan and Defs.Sub.Japan.Order) or {} end },
  { "BRITAIN", function() return (Defs.Sub and Defs.Sub.UK and Defs.Sub.UK.Order) or {} end },
  { "KOREA", function() return (Defs.Korea and Defs.Korea.Order) or {} end, "The Korean War (1950-53) has no fronts built yet - it opens after Okinawa at rebirth 5." },
  { "VIETNAM", function() return (Defs.Vietnam and Defs.Vietnam.Order) or {} end, "The Vietnam War (1965-73) has no fronts built yet - it opens after Korea at rebirth 10." },
}
local warBtns = {}
local war = "WW2"
-- (the server says which fronts have a map yet; the rest show dimmed and can't be picked)
local builtFronts
local function isBuilt(id)
  if builtFronts == nil then
    local r = call("Fronts", nil, nil, true)
    builtFronts = (r and r.Ok and r.Data) or false
  end
  return builtFronts == false or builtFronts[id] == true
end
local emptyLbl
local function renderFronts()
  for _, c in tg:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
  if emptyLbl then emptyLbl:Destroy(); emptyLbl = nil end
  table.clear(tpBtns)
  local list, empty
  for _, w in WARS do if w[1] == war then list, empty = w[2](), w[3] end end
  if #list == 0 then
    -- (on the page itself, over the empty grid: the grid would squeeze it into one button's cell)
    local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.TextWrapped = true; l.TextSize = 12; l.Font = Enum.Font.GothamMedium
    l.TextXAlignment = Enum.TextXAlignment.Left; l.TextYAlignment = Enum.TextYAlignment.Top
    l.TextColor3 = Color3.fromRGB(170, 170, 160); l.Text = empty or "No fronts yet."
    l.Size = UDim2.new(1, -10, 0, 60); l.Position = UDim2.fromOffset(4, 30); l.Parent = B
    emptyLbl = l
    return
  end
  for k, id in list do
    local d = Defs.Get(id)
    local nm = (d and d.Name or id):gsub("^THE ", ""):gsub("BATTLE OF THE ", ""):gsub(" FRONT", "")
    local bt = btn(tg, k .. ". " .. nm, UDim2.new(), nil, COL.Panel2); bt.LayoutOrder = k; bt.TextSize = 10
    -- (long names - "THE SHURI COUNTEROFFENSIVE" - shrink to fit their button)
    bt.TextScaled = true; bt.TextWrapped = true
    local tc = Instance.new("UITextSizeConstraint"); tc.MaxTextSize = 10; tc.MinTextSize = 6; tc.Parent = bt
    local pd = Instance.new("UIPadding"); pd.PaddingLeft = UDim.new(0, 3); pd.PaddingRight = UDim.new(0, 3); pd.Parent = bt
    if isBuilt(id) then
      bt.Activated:Connect(function() call("Teleport", id) end)
      tpBtns[id] = bt
    else
      bt.AutoButtonColor = false; bt.TextTransparency = 0.6; bt.BackgroundTransparency = 0.5
      bt.Text = k .. ". " .. nm .. " (soon)"
    end
  end
end
local function hiliteWar() for n, x in warBtns do x.BackgroundColor3 = (n == war) and COL.Accent or COL.Panel2 end end
for i, w in WARS do
  local name = w[1]
  local wb = btn(B, name, UDim2.fromOffset(62, 15), UDim2.new(1, -(#WARS - i + 1) * 66 + 4, 0, 0), COL.Panel2)
  wb.TextSize = 10
  wb.Activated:Connect(function() war = name; hiliteWar(); renderFronts() end)
  warBtns[name] = wb
end
hiliteWar()
task.defer(renderFronts)
section(B, "THIS FRONT", 162)
local fgrid = grid(B, 186, 64, 215, 28)
local fb = {
  { "CLEAR FRONT (take every point)", COL.GreenB, "ClearFront", true },
  { "REVEAL ALL ENEMIES (30 s)", COL.BlueB, "Reveal" },
  { "KILL ALL INFANTRY", COL.RedB, "KillInfantry" },
  { "DESTROY ALL ENEMY ARMOUR", COL.RedB, "KillArmour" },
}
for k, e in fb do
  local b
  if e[4] then b = confirmBtn(fgrid, e[1], UDim2.new(), nil, e[2], function() call(e[3]) end)
  else b = btn(fgrid, e[1], UDim2.new(), nil, e[2]); b.Activated:Connect(function() call(e[3]) end) end
  b.LayoutOrder = k; b.TextSize = 11
end
section(B, "PLATOON", 262)
btn(B, "REPAIR & HEAL ALL TANKS", UDim2.new(0.5, -3, 0, 30), UDim2.fromOffset(0, 286), COL.GreenB).Activated:Connect(function() call("Heal") end)
local godB = btn(B, "GOD MODE: OFF", UDim2.new(0.5, -3, 0, 30), UDim2.new(0.5, 3, 0, 286), COL.Panel3)
local godOn = false
godB.Activated:Connect(function() local r = call("God", not godOn); if r and r.Ok then godOn = not godOn end end)
section(B, "SPAWN ENEMY VEHICLE (45 studs ahead of the target)", 328)
local spawnBox = box(B, "vehicle: PzIV, Tiger, T34, Pak38…", UDim2.new(1, -86, 0, 28), UDim2.fromOffset(0, 352))
btn(B, "SPAWN", UDim2.fromOffset(76, 28), UDim2.new(1, -76, 0, 352), COL.RedB).Activated:Connect(function() call("SpawnEnemy", spawnBox.Text) end)
spawnBox.FocusLost:Connect(function(enter) if enter then call("SpawnEnemy", spawnBox.Text) end end)

-- ================= EVENTS =================
local E = pages.EVENTS
section(E, "START BATTLEFIELD EVENTS (they stack: press as many as you like)", 0)
local eg = grid(E, 24, 147, 138, 44)
local EV = {
  { "Artillery", "ARTILLERY", "barrage on your tanks" }, { "CAS", "AIR ATTACK", "strafing + dive bombs" },
  { "Convoy", "CONVOY", "trucks to intercept" }, { "Invasion", "INVASION", "enemy counterattack" },
  { "Advance", "FRIENDLY ADVANCE", "push with your infantry" },
  { "CarpetLight", "CARPET (LIGHT)", "enemy bombers, small bombs" }, { "CarpetHeavy", "CARPET (HEAVY)", "enemy bombers, huge bombs" },
  { "AirRaid", "AIR RAID", "the enemy's full air assault" },
}
for k, e in EV do
  local b = btn(eg, "", UDim2.new(), nil, COL.Panel2); b.LayoutOrder = k
  lbl(b, e[2], UDim2.new(1, -12, 0, 18), UDim2.fromOffset(8, 5), 12, COL.Text)
  lbl(b, e[3], UDim2.new(1, -12, 0, 14), UDim2.fromOffset(8, 23), 10, COL.Dim, Enum.Font.Gotham)
  b.Activated:Connect(function() call("Event", e[1]) end)
end
local stopB = btn(eg, "STOP ALL EVENTS", UDim2.new(), nil, COL.RedB); stopB.LayoutOrder = 99
stopB.Activated:Connect(function() call("StopEvent") end)
local evNow = lbl(E, "No event running.", UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 177), 11, COL.Dim, Enum.Font.Gotham)
section(E, "ENEMY REINFORCEMENTS", 201)
btn(E, "SEND A REINFORCEMENT COLUMN NOW", UDim2.new(1, -6, 0, 30), UDim2.fromOffset(0, 225), COL.RedB).Activated:Connect(function() call("Reinforce") end)
section(E, "TIME OF DAY (whole server)", 267)
local cg = grid(E, 291, 30, 80, 30)
local clockBtns = {}
for k, c in { { "DAWN", 6.2 }, { "NOON", 12 }, { "DUSK", 17.6 }, { "NIGHT", 23 }, { "AUTO", nil } } do
  local b = btn(cg, c[1], UDim2.new(), nil, COL.Panel2); b.LayoutOrder = k
  b.Activated:Connect(function() call("Clock", c[2]) end)
  clockBtns[k] = { B = b, H = c[2] }
end
-- weather (owner, 10 Dec 2026): pins one weather class on every front (workspace WeatherOverride); AUTO = each
-- front's own. WITH WARNING: it arrives in under 2 minutes with the card and countdown, like a real change.
section(E, "WEATHER (whole server)", 333)
local wg = grid(E, 357, 65, 58, 30)
local wxBtns, wxWarn = {}, false
local wxWarnB = btn(E, "ARRIVES: AT ONCE", UDim2.fromOffset(180, 26), UDim2.fromOffset(0, 395), COL.Panel2); wxWarnB.TextSize = 11
wxWarnB.Activated:Connect(function()
  wxWarn = not wxWarn
  wxWarnB.Text = wxWarn and "ARRIVES: WITH WARNING" or "ARRIVES: AT ONCE"
  wxWarnB.BackgroundColor3 = wxWarn and COL.Accent or COL.Panel2
end)
for k, c in { { "FOG", "FOG" }, { "SAND", "SANDSTORM" }, { "STORM", "STORM" }, { "SNOW", "SNOWSTORM" }, { "RAIN", "RAIN" }, { "CLEAR", "CLEAR" }, { "AUTO", nil } } do
  local b = btn(wg, c[1], UDim2.new(), nil, COL.Panel2); b.LayoutOrder = k; b.TextSize = 11
  b.Activated:Connect(function() call("Weather", c[2], wxWarn) end)
  wxBtns[k] = { B = b, C = c[2] }
end
-- pushing an update: publish first, then move everyone onto the new version (each asks for a second click)
section(E, "PUSH AN UPDATE (publish first, then press one)", 433)
local ug = grid(E, 457, 2 * 35, 212, 30)
for k, u in {
  { "REJOIN ALL SERVERS", "Rejoin", "All", COL.GreenB }, { "REJOIN THIS SERVER", "Rejoin", "This", COL.BlueB },
  { "SHUT DOWN ALL SERVERS", "Shutdown", "All", COL.RedB }, { "SHUT DOWN THIS SERVER", "Shutdown", "This", COL.RedB },
} do
  local b = confirmBtn(ug, u[1], UDim2.new(), nil, u[4], function() call("ServerUpdate", u[2], u[3]) end)
  b.LayoutOrder = k; b.TextSize = 11
end
local un = lbl(E, "Rejoin: players are saved, shown a 10 s countdown, then moved into a fresh server on the new version. Shut down: saved and kicked.",
  UDim2.new(1, -6, 0, 30), UDim2.fromOffset(0, 532), 10, COL.Dim, Enum.Font.Gotham)
un.TextWrapped = true; un.TextTruncate = Enum.TextTruncate.None

-- ================= DEBUG =================
local D = pages.DEBUG
section(D, "SERVER LOGS (Output window)", 0)
local LOGS = { { "ArmorLog", "every shell vs armour" }, { "InfLog", "infantry decisions" }, { "PBLog", "point-blank shots" },
  { "NestLog", "MG nests / soldier hits" }, { "SquadDebug", "platoon driving state" }, { "ForceMineHL", "green outline on your tanks" } }
local logBtns = {}
local lg = grid(D, 24, 3 * 47, 210, 42)
local logState = {}
for k, e in LOGS do
  local b = btn(lg, "", UDim2.new(), nil, COL.Panel2); b.LayoutOrder = k
  local n = lbl(b, e[1] .. ": OFF", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(8, 5), 12, COL.Text)
  lbl(b, e[2], UDim2.new(1, -12, 0, 14), UDim2.fromOffset(8, 22), 10, COL.Dim, Enum.Font.Gotham)
  b.Activated:Connect(function() call("Log", e[1], not logState[e[1]]) end)
  logBtns[e[1]] = { B = b, L = n }
end
section(D, "TARGET'S BATTLE", 176)
local dbg = lbl(D, "", UDim2.new(1, 0, 0, 140), UDim2.fromOffset(0, 200), 12, COL.Text, Enum.Font.Code)
dbg.TextYAlignment = Enum.TextYAlignment.Top; dbg.TextWrapped = true; dbg.TextTruncate = Enum.TextTruncate.None

-- suspension course: a test lane far from the fronts; the tank drives over it end to end and back, and you watch
-- from the walkway (or a camera that rides along with it)
section(D, "SUSPENSION COURSE (bumps, logs, rocks, ramp, side slope, drop)", 352)
local suspBox = box(D, "tank: M10, PzIVH, T34, Tiger…", UDim2.new(1, -86, 0, 28), UDim2.fromOffset(0, 376))
local suspSpeed = 5
local function suspRun() call("SuspCourse", suspBox.Text, suspSpeed) end
btn(D, "DRIVE", UDim2.fromOffset(76, 28), UDim2.new(1, -76, 0, 376), COL.Accent).Activated:Connect(suspRun)
suspBox.FocusLost:Connect(function(enter) if enter then suspRun() end end)
local sg = grid(D, 410, 30, 82, 30)
for k, c in { { "CRAWL 2", 2 }, { "SLOW 5", 5 }, { "MEDIUM 9", 9 }, { "FAST 14", 14 } } do
  local b = btn(sg, c[1], UDim2.new(), nil, COL.Panel2); b.LayoutOrder = k
  b.Activated:Connect(function() suspSpeed = c[2]; call("SuspSpeed", c[2]) end)
end
local stopS = btn(sg, "STOP + RETURN", UDim2.new(), nil, COL.RedB); stopS.LayoutOrder = 9
local camMode
stopS.Activated:Connect(function() camMode = nil; call("SuspStop") end)
local cg2 = grid(D, 446, 30, 82, 30)
for k, c in { { "CAM: FREE", nil }, { "CAM: SIDE", "Side" }, { "CAM: WHEELS", "Wheels" }, { "CAM: FRONT", "Front" }, { "CAM: CHASE", "Chase" } } do
  local b = btn(cg2, c[1], UDim2.new(), nil, COL.Panel2); b.LayoutOrder = k
  b.Activated:Connect(function() camMode = c[2] end)
end
do
  local RunS = game:GetService("RunService")
  local cam = workspace.CurrentCamera
  local had = false
  local smooth
  RunS:BindToRenderStep("SuspCourseCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
    local name = player:GetAttribute("SuspCourse")
    local hold = workspace:FindFirstChild("Squads") and workspace.Squads:FindFirstChild("SuspTest")
    local m = name and camMode and hold and hold:FindFirstChild(name)
    local root = m and m:FindFirstChild("Root")
    if not root then
      if had then had = false; smooth = nil; cam.CameraType = Enum.CameraType.Custom end
      return
    end
    had = true
    cam.CameraType = Enum.CameraType.Scriptable
    -- (follow the hull along the lane, not its pitch and roll - so you see it rock)
    local p = root.Position
    smooth = smooth and smooth:Lerp(p, math.min(1, dt * 6)) or p
    local at = smooth + Vector3.new(0, 1, 0)
    local eye
    if camMode == "Side" then eye = at + Vector3.new(14, 1.5, 0)
    elseif camMode == "Wheels" then at = smooth + Vector3.new(0, 0.5, 0); eye = at + Vector3.new(7.5, 0.1, 0)
    elseif camMode == "Front" then eye = at + Vector3.new(0, 1.2, -13)
    else eye = at + Vector3.new(6, 4, 12) end
    cam.CFrame = CFrame.lookAt(eye, at)
  end)
end

-- ================= SCENES: watch a legendary's cutscene (just the film - no crate, no tank) =================
do
  local SC = pages.SCENES
  section(SC, "LEGENDARY CUTSCENES", 0)
  local CS = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("LegendaryCutscenes"))
  local list = CS.List()
  -- whether watching a cutscene also gives the target that vehicle
  local giveVeh = false
  local giveB = btn(SC, "", UDim2.new(1, -6, 0, 30), UDim2.fromOffset(0, 24), COL.Panel2)
  local function paintGive()
    giveB.Text = "GIVE THE VEHICLE AFTER THE CUTSCENE: " .. (giveVeh and "ON" or "OFF (preview only)")
    giveB.BackgroundColor3 = giveVeh and COL.GreenB or COL.Panel2
  end
  paintGive()
  giveB.Activated:Connect(function() giveVeh = not giveVeh; paintGive() end)
  local sg = grid(SC, 62, math.ceil(#list / 2) * 49, 210, 44)
  local playing = false
  local function play(id)
    if playing then return end
    playing = true
    local cam = workspace.CurrentCamera
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local oldType, oldCF, oldWalk = cam.CameraType, cam.CFrame, hum and (hum.WalkSpeed > 0.5 and hum.WalkSpeed or game:GetService("StarterPlayer").CharacterWalkSpeed)
    local wasOpen = panel.Visible
    panel.Visible = false; toggle.Visible = false
    -- the screen: other UI off, a black fader, letterbox bars, and a skip hint
    local hidden = {}
    for _, g in player.PlayerGui:GetChildren() do
      if g:IsA("ScreenGui") and g.Enabled and g ~= gui then g.Enabled = false; table.insert(hidden, g) end
    end
    local sgui = Instance.new("ScreenGui"); sgui.Name = "CutscenePreview"; sgui.IgnoreGuiInset = true; sgui.DisplayOrder = 50; sgui.Parent = player.PlayerGui
    local fade = Instance.new("Frame"); fade.Size = UDim2.fromScale(1, 1); fade.BackgroundColor3 = Color3.new(0, 0, 0); fade.BorderSizePixel = 0; fade.ZIndex = 50; fade.Parent = sgui
    for _, top in { true, false } do
      local bar = Instance.new("Frame"); bar.BackgroundColor3 = Color3.new(0, 0, 0); bar.BorderSizePixel = 0; bar.Size = UDim2.new(1, 0, 0.09, 0)
      bar.AnchorPoint = Vector2.new(0, top and 0 or 1); bar.Position = UDim2.fromScale(0, top and 0 or 1); bar.ZIndex = 40; bar.Parent = sgui
    end
    local hint = Instance.new("TextLabel"); hint.BackgroundTransparency = 1; hint.Size = UDim2.new(0, 360, 0, 22); hint.AnchorPoint = Vector2.new(1, 1)
    hint.Position = UDim2.new(1, -16, 1, -8); hint.Font = Enum.Font.GothamBold; hint.TextSize = 13; hint.TextColor3 = Color3.fromRGB(200, 200, 190)
    hint.TextXAlignment = Enum.TextXAlignment.Right; hint.Text = ""; hint.ZIndex = 45; hint.Parent = sgui
    -- your character steps out of shot; the camera is the film's
    local hiddenChar = {}
    if char then for _, d in char:GetDescendants() do if d:IsA("BasePart") or d:IsA("Decal") then table.insert(hiddenChar, d) end end end
    local hideConn = game:GetService("RunService").RenderStepped:Connect(function()
      for _, d in hiddenChar do if d.Parent then d.LocalTransparencyModifier = 1 end end
    end)
    if hum then hum.WalkSpeed = 0 end
    cam.CameraType = Enum.CameraType.Scriptable
    -- (hold Space / Cross / A for 3 s to skip - CS.Play draws its own prompt)
    local ok, err = pcall(CS.Play, id, { Cam = cam, Fade = fade, Volume = 1, Character = char })
    if not ok then status.Text = "ERROR - " .. tostring(err); status.TextColor3 = COL.Red end
    -- back to the game
    hideConn:Disconnect()
    for _, d in hiddenChar do if d.Parent then d.LocalTransparencyModifier = 0 end end
    cam.CameraType = oldType; cam.CFrame = oldCF
    -- (a reset during the film: the camera and walk speed go to the body the player has now, not the dead one)
    local nowHum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if nowHum then cam.CameraSubject = nowHum end
    if hum and oldWalk and hum:IsDescendantOf(workspace) then hum.WalkSpeed = oldWalk end
    for _, g in hidden do if g.Parent then g.Enabled = true end end
    game:GetService("TweenService"):Create(fade, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
    task.delay(0.55, function() sgui:Destroy() end)
    toggle.Visible = true; panel.Visible = wasOpen
    if ok then status.Text = "Played the " .. ((CS.Titles[id] and CS.Titles[id][1]) or id) .. " cutscene."; status.TextColor3 = COL.Green end
    if giveVeh then
      local r = call("Give", id)
      if r and r.Ok then task.delay(0.3, function() refreshTanks() end) end
    end
    playing = false
  end
  for k, id in list do
    local t = CS.Titles[id] or { id, "" }
    local b = btn(sg, "", UDim2.new(), nil, COL.Panel2); b.LayoutOrder = k
    lbl(b, t[1], UDim2.new(1, -12, 0, 18), UDim2.fromOffset(8, 5), 12, COL.Text)
    lbl(b, t[2], UDim2.new(1, -12, 0, 14), UDim2.fromOffset(8, 23), 10, COL.Dim, Enum.Font.Gotham)
    b.Activated:Connect(function() task.spawn(play, id) end)
  end
  lbl(SC, "With the toggle OFF it's the film only - nothing changes. Hold Space (or Cross / A) for 3 s to skip.", UDim2.new(1, 0, 0, 16),
    UDim2.fromOffset(0, 68 + math.ceil(#list / 2) * 49), 11, COL.Dim, Enum.Font.Gotham)
end

-- ---------------- live info ----------------
function refreshInfo()
  local res = call("Info", nil, nil, true)
  local d = res and res.Data
  if not d then return end
  supNow.Text = tostring(d.Supplies or "-")
  for n, b in slotBtns do b.BackgroundColor3 = (d.Slots == n) and COL.Accent or COL.Panel2 end
  for id, b in tpBtns do b.BackgroundColor3 = (d.Area == id) and COL.GreenB or COL.Panel2 end
  godOn = d.God == true
  godB.Text = "GOD MODE: " .. (godOn and "ON" or "OFF"); godB.BackgroundColor3 = godOn and COL.GoldB or COL.Panel3
  for n, e in logBtns do
    logState[n] = d.Logs and d.Logs[n] == true
    e.L.Text = n .. ": " .. (logState[n] and "ON" or "OFF"); e.B.BackgroundColor3 = logState[n] and COL.GreenB or COL.Panel2
  end
  for _, c in clockBtns do
    local on = (c.H == nil and d.Clock == nil) or (c.H ~= nil and d.Clock ~= nil and math.abs(d.Clock - c.H) < 0.01)
    c.B.BackgroundColor3 = on and COL.Accent or COL.Panel2
  end
  for _, w in wxBtns do
    local cur = typeof(d.Weather) == "string" and (d.Weather:match("^([%w_]+)") or d.Weather) or nil
    w.B.BackgroundColor3 = (w.C == cur) and COL.Accent or COL.Panel2
  end
  evNow.Text = d.Event and ("Running: " .. d.Event) or "No event running."
  evNow.TextColor3 = d.Event and COL.Gold or COL.Dim
  local front = d.Area and Defs.Get(d.Area)
  readout.Text = string.format("%s · %s/%s pts · %s inf · %s veh", front and (front.Name:gsub("^THE ", ""):gsub(" FRONT", "")) or "?", tostring(d.Held or "-"), tostring(d.Points or "-"), tostring(d.Men or "-"), tostring(d.Vehicles or "-"))
  dbg.Text = string.format("player     %s\nfront      %s\npoints     %s / %s held\nenemy      %s men · %s vehicles\nstrength   %s\nevent      %s\nplatoon    %s tanks out · %s slots\ngod mode   %s\nclock      %s",
    d.Name, tostring(d.Area), tostring(d.Held), tostring(d.Points), tostring(d.Men), tostring(d.Vehicles),
    d.Strength and string.format("%d%%", d.Strength * 100) or "-", tostring(d.Event or "none"), tostring(d.Platoon), tostring(d.Slots),
    d.God and "ON" or "off", d.Clock and string.format("pinned %.1f h", d.Clock) or "cycle")
end

-- ---------------- target picker ----------------
local function setTarget(id, name)
  target = id; targetName = name or player.Name
  tBtn.Text = "TARGET: " .. targetName .. "  >"
  tBtn.BackgroundColor3 = id and COL.GoldB or COL.BlueB
  status.Text = "Acting on " .. targetName .. "."; status.TextColor3 = COL.Dim
  refreshInfo(); refreshTanks(); refreshPasses(); refreshRights()
end
tBtn.Activated:Connect(function()
  local res = call("Players", nil, nil, true)
  local plist = res and res.Data or {}
  if #plist <= 1 then status.Text = "You're the only one in the server."; status.TextColor3 = COL.Dim return end
  table.sort(plist, function(a, b) return a.Name < b.Name end)
  local idx = 1
  for k, q in plist do if q.Id == (target or player.UserId) then idx = k end end
  local nx = plist[idx % #plist + 1]
  setTarget(nx.Id ~= player.UserId and nx.Id or nil, nx.Name)
end)
meBtn.Activated:Connect(function() setTarget(nil, player.Name) end)

-- ---------------- open / close ----------------
local function setOpen(v)
  panel.Visible = v
end
panel:GetPropertyChangedSignal("Visible"):Connect(function()
  -- (no key shown on a phone or a controller: they have no F6)
  local kb = game.Players.LocalPlayer:GetAttribute("InputMode") == "KeyboardMouse"
  toggle.Text = (panel.Visible and kb) and "ADMIN  [F6]" or "ADMIN"
  if panel.Visible then task.spawn(function() refreshInfo(); refreshTanks(); refreshPasses(); refreshRights() end) end
end)
panel:GetAttributeChangedSignal("Tab"):Connect(function() local n = panel:GetAttribute("Tab"); if pages[n] then showTab(n) end end)
toggle.Activated:Connect(function() setOpen(not panel.Visible) end)
close.Activated:Connect(function() setOpen(false) end)
UIS.InputBegan:Connect(function(i, gp)
  if gp then return end
  if i.KeyCode == Enum.KeyCode.F6 then setOpen(not panel.Visible) end
end)
showTab("PLAYER")
-- admin rights taken away: the panel goes
player:GetAttributeChangedSignal("Admin"):Connect(function()
  local on = player:GetAttribute("Admin") == true
  gui.Enabled = on
  if not on then panel.Visible = false end
end)
task.spawn(function()
  while true do
    task.wait(2)
    if panel.Visible then refreshInfo() end
  end
end)

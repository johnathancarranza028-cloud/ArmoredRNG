-- SessionView — what this client sees of the shared world while every player fights their own battle:
--   • your area: workspace.Areas "Active" follows your own "Area" attribute (set locally, so every client-side
--     system — maps, flags, HUD — binds to the front YOU are on)
--   • your zone captures: the server keeps Owner_/Capture_/FlagH_/Units_/Contested_/Enemies_<UserId> per player
--     on each zone; yours are mirrored onto the plain names the HUD and flags read
--   • your enemies only: other players' enemy folders (Enemies_<id>, Squads._Axis_<id>) are taken out of your
--     world; yours are renamed locally to Enemies / Squads._Axis. Other players' TANKS stay visible.
--   • your dig-in works only: other battles' DigIn_<id> folders (pits, banks, nets) are taken out; yours keep
--     their name
--   • your map only: every area holds one private copy per player of its breakable parts (Buildings_<id>,
--     Barricades_<id>, Props_<id>, Dressing_<id>, Nature_<id>, ExitGate_<id>, Junk_<id>). Yours are renamed
--     to the plain names; everyone else's are taken out of your world — so you never see (or bump into) what
--     another player has blown up, and they never see your destruction.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
-- whose battle this client is in: his own, or (in a co-op party) the leader's - the server sets BattleId
local function battleId() return tostring(player:GetAttribute("BattleId") or player.UserId) end
local uid = battleId()
local Areas = workspace:WaitForChild("Areas")
local hidden = Instance.new("Folder"); hidden.Name = "OtherBattles"; hidden.Parent = RS
-- everything sorted (so it can be sorted again when the player joins or leaves a party)
-- (a plain table, NOT weak-keyed: an Instance's Lua handle can be collected while the Instance lives on, which
--  emptied this list - so joining a party never swapped in the leader's map and the member saw no buildings)
local managed = {}
local function track(c, info)
	if not managed[c] then
		c.Destroying:Connect(function() managed[c] = nil end)
	end
	managed[c] = info
end
local function apply(c)
	local info = managed[c]
	if not info then return end
	if info.Id == uid then
		c.Name = info.Mine; c.Parent = info.Home
	else
		c.Name = info.Orig; c.Parent = hidden
	end
end

-- ---------- enemy folders ----------
local function sortOut(child, mineName)
	local id = child.Name:match("_(%d+)$")
	if not id then return end
	if managed[child] then return end
	track(child, { Id = id, Mine = mineName, Orig = child.Name, Home = child.Parent })
	apply(child)
end
local function watch(parent, prefix, mineName)
	local function check(c) if c:IsA("Folder") and c.Name:sub(1, #prefix) == prefix then sortOut(c, mineName) end end
	for _, c in parent:GetChildren() do check(c) end
	parent.ChildAdded:Connect(check)
end
watch(workspace, "Enemies_", "Enemies")
task.spawn(function() watch(workspace:WaitForChild("Squads"), "_Axis_", "_Axis") end)

-- ---------- dig-in works (DigIn_<battle>: pits, banks, nets) ----------
-- (14 Dec 2026) other battles' works come out of your world too: their banks stood round ground your client
-- never cut (the hole is cut only for your own battle), and their nets hung over nothing of yours. Yours keep
-- their real name - DigInPlace, DigInHoles and DigInCard find them as DigIn_<battle>
local function sortDigIn(c)
	local id = c:IsA("Folder") and c.Name:match("^DigIn_(%d+)$")
	if not id or managed[c] then return end
	track(c, { Id = id, Mine = c.Name, Orig = c.Name, Home = c.Parent })
	apply(c)
end
for _, c in workspace:GetChildren() do sortDigIn(c) end
workspace.ChildAdded:Connect(sortDigIn)

-- ---------- private map copies ----------
local PRIVATE = { Buildings = true, Barricades = true, Props = true, Dressing = true, Nature = true, ExitGate = true, Junk = true }
local function sortMap(c)
	local base, id = c.Name:match("^(%a+)_(%d+)$")
	if not base or not PRIVATE[base] then return end
	if managed[c] then return end
	track(c, { Id = id, Mine = base, Orig = c.Name, Home = c.Parent })
	apply(c)
end
local function watchArea(a)
	for _, c in a:GetChildren() do sortMap(c) end
	a.ChildAdded:Connect(sortMap)
end
for _, a in Areas:GetChildren() do watchArea(a) end
Areas.ChildAdded:Connect(watchArea)

-- ---------- zone capture state ----------
local KEYS = { "Owner", "Capture", "FlagH", "Units", "Contested", "Enemies" }
local conns = {}
local function mirror(m)
	for _, k in KEYS do
		local v = m:GetAttribute(k .. "_" .. uid)
		if k == "Owner" and v == nil then v = m:GetAttribute("Home") and "Allied" or "Axis" end
		if k == "FlagH" and v == nil then v = 1 end
		if k == "Capture" and v == nil then v = 0 end
		m:SetAttribute(k, v)
	end
end
local function bindZones(area)
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	local a = area and Areas:WaitForChild(area, 30)
	local Z = a and a:WaitForChild("Zones", 30)
	if not Z then return end
	local function hook(m)
		if not m:IsA("Model") or not m:GetAttribute("Id") then return end
		mirror(m)
		for _, k in KEYS do
			table.insert(conns, m:GetAttributeChangedSignal(k .. "_" .. uid):Connect(function() mirror(m) end))
		end
	end
	for _, m in Z:GetChildren() do hook(m) end
	table.insert(conns, Z.ChildAdded:Connect(hook))
end

-- ---------- other players' tanks (Settings > Other players' tanks) ----------
-- their platoons (Squads.<Name>), recovery vehicles, AA half-tracks, support tanks and AT guns (Squads._Recovery_<id> /
-- _SupportAA_<id> / _Support_<id>) and their emplacements (Support_<id>) come out of your world while the setting is Hidden
local otherTanks = Instance.new("Folder"); otherTanks.Name = "OtherPlayersTanks"; otherTanks.Parent = RS
local function othersFolder(c)
	if not c:IsA("Folder") then return false end
	local id = c.Name:match("^_Recovery_(%d+)$") or c.Name:match("^_SupportAA_(%d+)$") or c.Name:match("^_Support_(%d+)$") or c.Name:match("^Support_(%d+)$")
	if id then return id ~= uid end
	local p = Players:FindFirstChild(c.Name)
	-- (your party's platoons are part of your battle: always shown)
	local pl = player:GetAttribute("PartyLeader")
	if p and pl and p:GetAttribute("PartyLeader") == pl then return false end
	return p ~= nil and p ~= player
end
local function showOthers()
	local pg = player:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild("Garage")
	return not (g and g:GetAttribute("OtherTanks") == false)
end
local function sortOthers()
	local sq = workspace:FindFirstChild("Squads")
	local show = showOthers()
	if show then
		for _, c in otherTanks:GetChildren() do
			c.Parent = (c.Name:match("^Support_") and workspace) or sq or workspace
		end
	else
		if sq then for _, c in sq:GetChildren() do if othersFolder(c) then c.Parent = otherTanks end end end
		for _, c in workspace:GetChildren() do if othersFolder(c) then c.Parent = otherTanks end end
	end
end
task.spawn(function()
	local sq = workspace:WaitForChild("Squads")
	sq.ChildAdded:Connect(function() task.defer(sortOthers) end)
	workspace.ChildAdded:Connect(function(c) if c.Name:match("^Support_") then task.defer(sortOthers) end end)
	local g = player:WaitForChild("PlayerGui"):WaitForChild("Garage", 60)
	if g then g:GetAttributeChangedSignal("OtherTanks"):Connect(sortOthers) end
	sortOthers()
end)

-- ---------- no Roblox backpack: nothing in it is any use here ----------
task.spawn(function()
	local SG = game:GetService("StarterGui")
	for _ = 1, 20 do
		if pcall(function() SG:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end) then break end
		task.wait(0.5)
	end
end)

-- ---------- the other fronts: out of your world (no seeing Paris from the edge of Leningrad) ----------
local otherFronts = Instance.new("Folder"); otherFronts.Name = "OtherFronts"; otherFronts.Parent = RS
local function showOnly(area)
	for _, a in otherFronts:GetChildren() do if a.Name == area then a.Parent = Areas end end
	for _, a in Areas:GetChildren() do if a.Name ~= area and a:IsA("Folder") or (a:IsA("Model") and a.Name ~= area) then a.Parent = otherFronts end end
end
Areas.ChildAdded:Connect(function(a)
	local area = player:GetAttribute("Area")
	if area and a.Name ~= area then task.defer(function() if a.Parent == Areas then a.Parent = otherFronts end end) end
end)

-- ---------- my area ----------
local function onArea()
	local area = player:GetAttribute("Area")
	if not area then return end
	showOnly(area)
	task.spawn(bindZones, area)
	Areas:SetAttribute("Active", area)
end
player:GetAttributeChangedSignal("Area"):Connect(onArea)
onArea()
-- joined / left a party: show the other battle's enemies, map and zones instead
player:GetAttributeChangedSignal("BattleId"):Connect(function()
	uid = battleId()
	-- (first put every "mine" back to its real name, then sort again - two copies must never share a name)
	for c, info in managed do if c.Parent and c.Name == info.Mine then c.Name = info.Orig end end
	for c in managed do if c.Parent then apply(c) else managed[c] = nil end end
	local area = player:GetAttribute("Area")
	if area then task.spawn(bindZones, area) end
end)
-- the server must never be the one setting Active again; if it ever does, put ours back
Areas:GetAttributeChangedSignal("Active"):Connect(function()
	local area = player:GetAttribute("Area")
	if area and Areas:GetAttribute("Active") ~= area then Areas:SetAttribute("Active", area) end
end)

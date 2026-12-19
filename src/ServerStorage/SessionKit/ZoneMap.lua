-- ZoneMap (session copy): the same helpers as ReplicatedStorage.Squads.ZoneMap, over THIS player's area,
-- with zone ownership kept per player (attributes Owner_<UserId>, Capture_<UserId> on the shared zone models).
local Kit = require(script.Parent.Kit)
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local maps = game.ReplicatedStorage.Squads:WaitForChild("Maps")
local M = {}
local changed = Instance.new("BindableEvent")
M.Changed = changed.Event
local folder

local function load(id)
	-- (a sub-campaign front is fought on another area's map: M.Area is the map, M.Campaign the front)
	local mapId = Defs.MapOf and Defs.MapOf(id) or id
	local mod = maps:FindFirstChild(mapId)
	if not mod then return false end
	local D = require(mod)
	M.Area = mapId; Kit.Area = mapId
	M.Campaign = id
	M.Def = Defs.Get(id)
	M.Data = D
	M.Count = #D.Zones
	local idx = {}
	for i = 1, #D.CH do idx[D.CH:sub(i, i)] = i end
	M.Grid = {}
	for r, row in D.Grid do
		local t = table.create(#row, 0)
		for c = 1, #row do t[c] = idx[row:sub(c, c)] or 0 end
		M.Grid[r] = t
	end
	M.Neighbors = {}
	for i = 1, M.Count do M.Neighbors[i] = {} end
	for _, e in D.Adjacent do
		table.insert(M.Neighbors[e[1]], e[2]); table.insert(M.Neighbors[e[2]], e[1])
	end
	folder = nil
	return true
end
-- switch this session to another area (AreaServer calls this); everything listening to Changed re-binds
-- (M.Gen counts the arrivals: AreaServer's start-up goTo is the first, every move after it the next)
M.Gen = 0
function M.Load(id)
	if load(id) then M.Gen += 1; changed:Fire(M.Area) return true end
	return false
end
-- run fn once for every arrival (the session's start and each move after it), however the module that asks
-- raced AreaServer's first Load: one required before it waits for it, one required after it runs at once.
-- (Before this, modules ran once at load AND again on Changed, so the start-up deploy could happen twice.)
function M.OnArrive(fn)
	local done = 0
	local function run()
		local g = M.Gen
		if g == done then return end
		done = g
		fn()
	end
	changed.Event:Connect(function() task.spawn(run) end)
	if M.Gen > 0 then task.spawn(run)
	else
		-- (AreaServer never got to its first Load - an area that isn't built: set up on what's loaded anyway)
		task.delay(20, function() if M.Gen == 0 and done == 0 and Kit.Alive() then done = -1; fn() end end)
	end
end
function M.ZoneAt(pos)
	local D = M.Data
	local c = math.floor((pos.X - D.X0) / D.CELL) + 1
	local r = math.floor((pos.Z - D.Z0) / D.CELL) + 1
	local row = M.Grid[r]
	return row and row[c] or 0
end
function M.FlagPos(i)
	local z = M.Data.Zones[i]
	return Vector3.new(z.x, z.y, z.z)
end
function M.AreaFolder(id)
	return workspace:WaitForChild("Areas"):WaitForChild(id or M.Area)
end
function M.ZoneModel(i)
	folder = folder or M.AreaFolder():WaitForChild("Zones")
	return folder:FindFirstChild("Zone_" .. i)
end
function M.Owner(i)
	local m = M.ZoneModel(i)
	if not m then return "Axis" end
	if m:GetAttribute("Home") then return "Allied" end
	return m:GetAttribute(Kit.A("Owner")) or "Axis"
end
function M.SetOwner(i, owner)
	local m = M.ZoneModel(i)
	if m then m:SetAttribute(Kit.A("Owner"), owner) end
end
function M.CanOrder(i, team)
	team = team or "Allied"
	if typeof(i) ~= "number" or i < 1 or i > M.Count or i ~= math.floor(i) then return false end
	if M.Owner(i) == team then return true end
	for _, n in M.Neighbors[i] do if M.Owner(n) == team then return true end end
	return false
end
function M.Cleared()
	for i = 1, M.Count do
		if not M.Data.Zones[i].home and M.Owner(i) ~= "Allied" then return false end
	end
	return true
end
load(Kit.Area or "Pacific")
return M

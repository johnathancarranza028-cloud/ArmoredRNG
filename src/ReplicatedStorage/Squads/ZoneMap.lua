-- ZoneMap: shared helpers over the ACTIVE area's baked map data (server + client).
-- Fields (Data, Count, Grid, Neighbors, Area) are swapped in place when workspace.Areas "Active" changes;
-- listen to ZoneMap.Changed to rebuild anything that cached them.
local Defs = require(script.Parent.AreaDefs)
local maps = script.Parent:WaitForChild("Maps")
local M = {}
local changed = Instance.new("BindableEvent")
M.Changed = changed.Event
local folder

local RS = game:GetService("RunService")
local localPlayer = RS:IsClient() and game:GetService("Players").LocalPlayer or nil
local function load(id: string)
	local mod = maps:FindFirstChild(id)
	if not mod then return false end
	local D = require(mod)
	M.Area = id
	-- (on a client: the player's front can be a sub-campaign fought on this map - its def, not the map's)
	local camp = localPlayer and localPlayer:GetAttribute("Campaign")
	if camp and Defs.MapOf and Defs.MapOf(camp) == id then M.Campaign = camp; M.Def = Defs.Get(camp)
	else M.Campaign = id; M.Def = Defs.Get(id) end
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

function M.ZoneAt(pos: Vector3): number
	local D = M.Data
	local c = math.floor((pos.X - D.X0) / D.CELL) + 1
	local r = math.floor((pos.Z - D.Z0) / D.CELL) + 1
	local row = M.Grid[r]
	return row and row[c] or 0
end
function M.FlagPos(i: number): Vector3
	local z = M.Data.Zones[i]
	return Vector3.new(z.x, z.y, z.z)
end
-- (never waits without a limit: on a rejoin the client can start on the server's default area while its own
--  front is another one, and SessionView moves the default area out of view - a bare WaitForChild on it
--  hung every script that asked for a zone, the command bar included)
function M.AreaFolder(id: string?)
	local f = workspace:FindFirstChild("Areas") or workspace:WaitForChild("Areas", 10)
	return f and (f:FindFirstChild(id or M.Area) or f:WaitForChild(id or M.Area, 5))
end
function M.ZoneModel(i: number)
	if not (folder and folder.Parent and folder.Parent.Name == M.Area and folder:IsDescendantOf(workspace)) then
		local f = workspace:FindFirstChild("Areas")
		local a = f and f:FindFirstChild(M.Area)
		folder = a and a:FindFirstChild("Zones") or nil
	end
	return folder and folder:FindFirstChild("Zone_" .. i)
end
function M.Owner(i: number): string
	local m = M.ZoneModel(i)
	return m and m:GetAttribute("Owner") or "Axis"
end
-- a zone can be ordered into if the team owns it or owns a zone bordering it (the front line)
function M.CanOrder(i: number, team: string?): boolean
	team = team or "Allied"
	if typeof(i) ~= "number" or i < 1 or i > M.Count or i ~= math.floor(i) then return false end
	if M.Owner(i) == team then return true end
	for _, n in M.Neighbors[i] do if M.Owner(n) == team then return true end end
	return false
end
function M.Cleared(): boolean
	for i = 1, M.Count do
		if not M.Data.Zones[i].home and M.Owner(i) ~= "Allied" then return false end
	end
	return true
end

local areas = workspace:WaitForChild("Areas")
load(Defs.Active())
areas:GetAttributeChangedSignal("Active"):Connect(function()
	if load(Defs.Active()) then changed:Fire(M.Area) end
end)
if localPlayer then
	localPlayer:GetAttributeChangedSignal("Campaign"):Connect(function()
		if load(Defs.Active()) then changed:Fire(M.Area) end
	end)
end
return M

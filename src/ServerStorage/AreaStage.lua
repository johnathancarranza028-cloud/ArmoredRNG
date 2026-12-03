--[[
	AreaStage — which maps are in the world. Every player runs their own campaign, so several areas can be in use
	at once; an area nobody is in waits in ServerStorage.AreaStore (all areas share one row along +X, so leaving
	them in would render and stream every map in the distance).
	  Enter(player, id) / Leave(player)   track where each player is fighting (brings the area in)
	  MarkCleared / AnyoneCleared          who has cleared which area
	Private maps: everything that can be broken or opened (Buildings, Barricades, Props, Dressing, Nature, the
	ExitGate) is lifted out of each area into ServerStorage.MapTemplates when the server starts. A player entering
	an area gets their own clone of those, named "<Folder>_<UserId>", with every part in their session's query
	group R<slot>: their battle's shots and sight lines only ever meet their own copy, and SessionView hides
	every other player's copy on each client. So a wall one player knocks down stays standing for everyone else.
]]
local Areas = workspace:WaitForChild("Areas")
local Defs = require(game.ReplicatedStorage.Squads:WaitForChild("AreaDefs"))
local function mapOf(id) return Defs.MapOf and Defs.MapOf(id) or id end
local Store = game.ServerStorage:FindFirstChild("AreaStore") or Instance.new("Folder")
Store.Name = "AreaStore"; Store.Parent = game.ServerStorage
local Templates = game.ServerStorage:FindFirstChild("MapTemplates") or Instance.new("Folder")
Templates.Name = "MapTemplates"; Templates.Parent = game.ServerStorage
local S = {}
local where = {}
local cleared = {}
S.PRIVATE = { "Buildings", "Barricades", "Props", "Dressing", "Nature", "ExitGate" }
-- lift an area's breakable folders out into its template (once)
local function lift(a)
	if Templates:FindFirstChild(a.Name) then return end
	local t = Instance.new("Folder"); t.Name = a.Name
	for _, n in S.PRIVATE do
		local f = a:FindFirstChild(n)
		if f then f.Parent = t end
	end
	t.Parent = Templates
end
for _, a in Areas:GetChildren() do lift(a) end
for _, a in Store:GetChildren() do lift(a) end
Areas.ChildAdded:Connect(function(a) task.defer(lift, a) end)
local function suffix(player) return "_" .. player.UserId end
-- remove a player's copy wherever it is
function S.Drop(player)
	local sfx = suffix(player)
	for _, holder in { Areas, Store } do
		for _, a in holder:GetChildren() do
			for _, c in a:GetChildren() do
				if c.Name:sub(-#sfx) == sfx then c:Destroy() end
			end
		end
	end
end
-- this player's own copy of the area's breakable map, in their session's group
function S.Build(player, id)
	local a = Areas:FindFirstChild(id)
	local t = Templates:FindFirstChild(id)
	local slot = player:GetAttribute("BattleSlot")
	if not a or not t or not slot then return end
	local grp = "R" .. slot
	for _, src in t:GetChildren() do
		local c = src:Clone()
		c.Name = src.Name .. suffix(player)
		c:SetAttribute("Owner", player.UserId)
		for _, p in c:GetDescendants() do
			if p:IsA("BasePart") then
				if p.CollisionGroup == "Small" then p:SetAttribute("Small", true); p.CollisionGroup = grp
				elseif p.CollisionGroup == "Default" then p.CollisionGroup = grp end
			end
		end
		if c:IsA("BasePart") and c.CollisionGroup == "Default" then c.CollisionGroup = grp end
		c.Parent = a
		task.wait()      -- one folder per frame: no hitch while a big map is copied
	end
end
function S.Model(id) id = mapOf(id); return id and (Areas:FindFirstChild(id) or Store:FindFirstChild(id)) end
function S.Tidy()
	local used = {}
	for p, id in where do if p.Parent then used[id] = true else where[p] = nil end end
	for _, a in Areas:GetChildren() do
		if not used[a.Name] and next(used) ~= nil then a.Parent = Store end
	end
end
function S.Enter(player, id)
	id = mapOf(id)
	local a = Store:FindFirstChild(id)
	if a then a.Parent = Areas end
	-- already holding a copy of this area (e.g. the session start, then the campaign's first goTo): keep it
	local have = Areas:FindFirstChild(id) and Areas[id]:FindFirstChild("Buildings" .. suffix(player))
	if not (where[player] == id and have) then
		S.Drop(player)
		S.Build(player, id)
	end
	where[player] = id
	S.Tidy()
end
-- a party member fighting in someone else's battle: he's on that area, but uses the leader's map copy (no copy
-- of his own)
function S.Follow(player, id)
	id = mapOf(id)
	local a = Store:FindFirstChild(id)
	if a then a.Parent = Areas end
	S.Drop(player)
	where[player] = id
	S.Tidy()
end
function S.Leave(player)
	where[player] = nil
	for _, set in cleared do set[player] = nil end
	S.Drop(player)
	S.Tidy()
end
function S.MarkCleared(player, id)
	cleared[id] = cleared[id] or {}
	cleared[id][player] = true
end
function S.AnyoneCleared(id)
	for p in cleared[id] or {} do if p.Parent and where[p] == id then return true end end
	return false
end
function S.Players(id)
	local out = {}
	for p, a in where do if a == id and p.Parent then table.insert(out, p) end end
	return out
end
return S

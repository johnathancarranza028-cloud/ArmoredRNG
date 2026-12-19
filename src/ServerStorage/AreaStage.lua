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
-- (PerfLoad, 17 Dec 2026) a front's private copy is big: Normandy's is about 22,000 instances (Buildings alone
-- 18,000). Cloning and parenting a whole folder, destroying the last front's copy and storing the unused fronts
-- away each took one server frame (0.1-0.4 s each, everyone frozen). On an arrival they now go a piece at a time,
-- waiting a frame after about 8 ms of work (BUDGET). Same copy, same order, same names; the copy is complete before
-- Enter returns, as before. Studio switch: workspace PerfLoadOff = true, the old one-frame steps.
local BUDGET = 0.008
local function spreadOn() return not workspace:GetAttribute("PerfLoadOff") end
local function regroup(c, grp)
	for _, p in c:GetDescendants() do
		if p:IsA("BasePart") then
			if p.CollisionGroup == "Small" then p:SetAttribute("Small", true); p.CollisionGroup = grp
			elseif p.CollisionGroup == "Default" then p.CollisionGroup = grp end
		end
	end
	if c:IsA("BasePart") then
		if c.CollisionGroup == "Small" then c:SetAttribute("Small", true); c.CollisionGroup = grp
		elseif c.CollisionGroup == "Default" then c.CollisionGroup = grp end
	end
end
-- remove a player's copy wherever it is (spread: a piece at a time, for an arrival)
function S.Drop(player, spread)
	local sfx = suffix(player)
	local t0 = os.clock()
	for _, holder in { Areas, Store } do
		for _, a in holder:GetChildren() do
			for _, c in a:GetChildren() do
				if c.Name:sub(-#sfx) == sfx then
					if spread and holder == Areas and c:IsA("Folder") then
						for _, ch in c:GetChildren() do
							ch:Destroy()
							if os.clock() - t0 > BUDGET then
								task.wait(); t0 = os.clock()
							end
						end
					end
					c:Destroy()
				end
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
	local spread = spreadOn()
	for _, src in t:GetChildren() do
		local s0 = os.clock()
		if spread and src:IsA("Folder") then
			-- (the folder first, empty and named, then its contents a piece at a time)
			local c = Instance.new("Folder")
			c.Name = src.Name .. suffix(player)
			for k, v in src:GetAttributes() do c:SetAttribute(k, v) end
			for _, tag in src:GetTags() do c:AddTag(tag) end
			c:SetAttribute("Owner", player.UserId)
			c.Parent = a
			for _, ch in src:GetChildren() do
				local cc = ch:Clone()
				if cc then
					regroup(cc, grp)
					cc.Parent = c
				end
				if os.clock() - s0 > BUDGET then
					task.wait(); s0 = os.clock()
				end
			end
		else
			local c = src:Clone()
			c.Name = src.Name .. suffix(player)
			c:SetAttribute("Owner", player.UserId)
			regroup(c, grp)
			c.Parent = a
		end
		task.wait()      -- one folder per frame: no hitch while a big map is copied
	end
end
function S.Model(id) id = mapOf(id); return id and (Areas:FindFirstChild(id) or Store:FindFirstChild(id)) end
local function inUse()
	local used = {}
	for p, id in where do if p.Parent then used[id] = true else where[p] = nil end end
	return used
end
-- the areas nobody is fighting in go back into the store (spread: one area a frame, each looked at again first,
-- in case someone has come into it meanwhile)
function S.Tidy(spread)
	local used = inUse()
	local t0 = os.clock()
	for _, a in Areas:GetChildren() do
		if not used[a.Name] and next(used) ~= nil then
			if spread and os.clock() - t0 > BUDGET then
				task.wait(); t0 = os.clock()
				used = inUse()
				if used[a.Name] or next(used) == nil or a.Parent ~= Areas then continue end
			end
			a.Parent = Store
		end
	end
end
function S.Enter(player, id)
	id = mapOf(id)
	local a = Store:FindFirstChild(id)
	if a then a.Parent = Areas end
	-- already holding a copy of this area (e.g. the session start, then the campaign's first goTo): keep it
	local have = Areas:FindFirstChild(id) and Areas[id]:FindFirstChild("Buildings" .. suffix(player))
	local spread = spreadOn()
	if not (where[player] == id and have) then
		-- (spread: the area is claimed before the copy is built, so a Tidy of someone else's running meanwhile
		--  can't store it away under the copy)
		if spread then where[player] = id end
		S.Drop(player, spread)
		S.Build(player, id)
	end
	where[player] = id
	S.Tidy(spread)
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

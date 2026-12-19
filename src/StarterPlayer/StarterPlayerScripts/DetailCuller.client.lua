--[[
	DetailCuller - small things far from the camera aren't drawn (on your screen only).
	A brick, a sign, a sandbag, a window frame 300 studs away is a few pixels - but every one of them costs
	the same to draw as a wall. So the static scenery of the front you're on (your own copy of its buildings,
	props, dressing, barricades, and the outskirts round it) is sorted into 64-stud cells once, each part into
	a size class, and each cell's classes are shown or hidden by how far that cell is from the camera:
	    tiny (< 2.5 studs)    beyond ~180      small (< 6)    beyond ~360      medium (< 14)   beyond ~700
	    decals                beyond ~220
	(Settings > Battlefield detail: Low pulls these in by ~40%.) Nothing that moves, nothing in the zones, flags
	or fire points, and nothing another script hid is touched; only parts this script hid are shown again.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local Areas = workspace:WaitForChild("Areas")

local FOLDERS = { Buildings = true, Props = true, Dressing = true, Barricades = true, WarDressing = true, Junk = true,
	Nature = true, Landmarks = true, BaseCamp = true, Ground = true }
local CELL = 64
local BASE = { 180, 360, 700, 220 }      -- tiny, small, medium, decals
local HYST = 12

local cells = {}        -- key -> { C = centre, L = { [1]={parts}, [2]=..., [3]=..., [4]={decals} }, H = {false,false,false,false} }
local known = {}        -- instance -> true (already filed)
local mine = {}         -- instance -> true (hidden by us)
local gen = 0

local function classOf(p)
	local s = p.Size
	local m = math.max(s.X, s.Y, s.Z)
	if m < 2.5 then return 1 elseif m < 6 then return 2 elseif m < 14 then return 3 end
	return nil
end
-- cover with a collision box (wrecks, sandbags with a Blocker...) is never faded: an unseen wreck whose box
-- still stops shells is an invisible wall (owner, 6 Dec 2026)
local coverCache = {}
local function isCover(d)
	local m = d
	while m.Parent and not FOLDERS[m.Parent.Name] do m = m.Parent end
	if m == workspace or not m.Parent then return false end
	local c = coverCache[m]
	if c == nil then
		c = m.Name:sub(1, 5) == "Wreck" or m:FindFirstChild("Blocker", true) ~= nil or m:FindFirstChild("GunBlocker", true) ~= nil
		coverCache[m] = c
	end
	return c
end
local function file(d, allowMedium)
	if known[d] then return end
	if isCover(d) then return end
	-- a crater's mesh is never faded: the ground under it is cut, so a hidden crater shows a square hole, and
	-- CraterClient swaps it for a cheap far mesh itself. (It was filed while it was still growing from 0.3 of its
	-- size, and a far/near swap took it out of the world while this script showed its cell again, so it stayed
	-- hidden: Stalingrad, 12 Dec 2026, 40 of the 91 map craters.)
	if d.Name == "CraterMesh" then return end
	local cls, pos
	if d:IsA("BasePart") then
		if not d.Anchored or d.Transparency >= 1 then return end
		cls = classOf(d)
		if cls == 3 and not allowMedium then cls = nil end
		pos = d.Position
	elseif d:IsA("Decal") then
		local p = d.Parent
		if p and p:IsA("BasePart") and p.Anchored then cls = 4; pos = p.Position end
	end
	if not cls then return end
	known[d] = true
	local kx, kz = math.floor(pos.X / CELL), math.floor(pos.Z / CELL)
	local key = kx * 100000 + kz
	local c = cells[key]
	if not c then
		c = { C = Vector3.new((kx + 0.5) * CELL, pos.Y, (kz + 0.5) * CELL), L = { {}, {}, {}, {} }, H = { false, false, false, false } }
		cells[key] = c
	end
	table.insert(c.L[cls], d)
	-- (a cell already hidden: so is anything new in it)
	if c.H[cls] and d.LocalTransparencyModifier == 0 then d.LocalTransparencyModifier = 1; mine[d] = true end
end
local function showAll()
	for d in mine do if d.Parent then d.LocalTransparencyModifier = 0 end end
	table.clear(mine); table.clear(cells); table.clear(known); table.clear(coverCache)
end

-- one class of one cell, on or off (a long list is spread over a few frames)
local queue = {}
local function setCls(c, cls, hide)
	c.H[cls] = hide
	table.insert(queue, { c.L[cls], hide, 1 })
end
local BUDGET = 1500       -- parts flipped per frame at most

local function scan(area, g)
	-- your own copies have plain names (other players' keep their "_<UserId>" and SessionView hides them)
	local n = 0
	for _, f in area:GetChildren() do
		if FOLDERS[f.Name] then
			for _, d in f:GetDescendants() do
				file(d, false)
				n += 1
				if n % 3000 == 0 then task.wait(); if gen ~= g then return end end
			end
			f.DescendantAdded:Connect(function(d) if gen == g then task.defer(file, d, false) end end)
		end
	end
	area.ChildAdded:Connect(function(f)
		if gen == g and FOLDERS[f.Name] then
			task.wait(1)
			for _, d in f:GetDescendants() do file(d, false) end
			f.DescendantAdded:Connect(function(d) if gen == g then task.defer(file, d, false) end end)
		end
	end)
end
local function scanOutskirts(o, g)
	local n = 0
	for _, d in o:GetDescendants() do
		file(d, true)
		n += 1
		if n % 3000 == 0 then task.wait(); if gen ~= g then return end end
	end
	o.DescendantAdded:Connect(function(d) if gen == g then file(d, true) end end)
end

local function setup()
	gen += 1
	local g = gen
	showAll()
	table.clear(queue)
	local id = player:GetAttribute("Area")
	if not id then return end
	task.wait(6)
	if gen ~= g then return end
	local area = Areas:FindFirstChild(id)
	if area then scan(area, g) end
	local o = workspace:FindFirstChild("Outskirts")
	if o then scanOutskirts(o, g) end
	workspace.ChildAdded:Connect(function(c) if gen == g and c.Name == "Outskirts" then task.wait(2); scanOutskirts(c, g) end end)
end
player:GetAttributeChangedSignal("Area"):Connect(function() task.defer(setup) end)
task.defer(setup)

local function scale()
	local gui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage")
	if gui and gui:GetAttribute("Potato") then return 0.4 end
	return (gui and gui:GetAttribute("Detail") == "Low") and 0.6 or 1
end
local lastCheck, k = 0, nil
RunService.Heartbeat:Connect(function()
	-- flip what's queued
	local left = BUDGET
	while left > 0 and #queue > 0 do
		local q = queue[1]
		local list, hide, i = q[1], q[2], q[3]
		while i <= #list and left > 0 do
			local d = list[i]
			if d.Parent then
				if hide then
					if d.LocalTransparencyModifier == 0 then d.LocalTransparencyModifier = 1; mine[d] = true end
				elseif mine[d] then
					d.LocalTransparencyModifier = 0; mine[d] = nil
				end
			end
			i += 1; left -= 1
		end
		if i > #list then table.remove(queue, 1) else q[3] = i end
	end
	-- a few times a second: which cells' classes should be hidden from where the camera is now
	local now = os.clock()
	if now - lastCheck < 0.25 then return end
	lastCheck = now
	local cam = workspace.CurrentCamera
	if not cam then return end
	local cp = cam.CFrame.Position
	local sc = scale()
	for _, c in cells do
		local dist = (Vector3.new(c.C.X, cp.Y, c.C.Z) - cp).Magnitude - CELL * 0.7
		for cls = 1, 4 do
			if #c.L[cls] > 0 then
				local far = BASE[cls] * sc
				if c.H[cls] then
					if dist < far - HYST then setCls(c, cls, false) end
				elseif dist > far + HYST then
					setCls(c, cls, true)
				end
			end
		end
	end
end)

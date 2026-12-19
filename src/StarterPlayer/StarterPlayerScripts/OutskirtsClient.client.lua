--[[
	OutskirtsClient - while you're on a front, on YOUR screen only:
	  * the other fronts disappear (their maps, and the terrain inside their rectangles: every front shares one
	    world, side by side, ~85 studs apart), and come back exactly as they were when you leave
	  * the front's outskirts are built round it (Squads.Outskirts): its roads running on out through hedgehogs
	    into more streets and buildings, or lanes, villages, fields and woods
	The server and everyone else are untouched; the Border walls still stop you at the edge.
	Pacific (Guadalcanal) keeps its own ocean horizon (AreaBackdrop).
]]
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local Outskirts = require(SQ:WaitForChild("Outskirts"))
local Defs = require(SQ:WaitForChild("AreaDefs"))
local Areas = workspace:WaitForChild("Areas")
local Terrain = workspace.Terrain
local SKIP = { Pacific = true }

local hiddenHolder = Instance.new("Folder"); hiddenHolder.Name = "HiddenFronts"; hiddenHolder.Parent = game.ReplicatedStorage
local state = { Gen = 0 }

local function cellBox(r)
	-- (whole voxels, a voxel's margin each way; from below the ground to above the highest hill)
	local a = Vector3int16.new(math.floor(r[1] / 4) - 1, -10, math.floor(r[3] / 4) - 1)
	local b = Vector3int16.new(math.ceil(r[2] / 4) + 1, 40, math.ceil(r[4] / 4) + 1)
	return a, b
end
local function terrainIn(r)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { Terrain }
	for i = 1, 4 do
		for j = 1, 6 do
			local p = Vector3.new(r[1] + (r[2] - r[1]) * (i - 0.5) / 4, 300, r[3] + (r[4] - r[3]) * (j - 0.5) / 6)
			if workspace:Raycast(p, Vector3.new(0, -400, 0), rp) then return true end
		end
	end
	return false
end
-- lift one neighbour's terrain off this screen, keeping a copy to put back
local function clearTerrain(name, r)
	local a, b = cellBox(r)
	local ok, reg = pcall(function() return Terrain:CopyRegion(Region3int16.new(a, b)) end)
	if not ok or not reg then return end
	state.Copies = state.Copies or {}
	table.insert(state.Copies, { Reg = reg, Corner = a })
	local lo, hi = Vector3.new(a.X, a.Y, a.Z) * 4, Vector3.new(b.X, b.Y, b.Z) * 4
	pcall(function() Terrain:FillBlock(CFrame.new((lo + hi) / 2), hi - lo, Enum.Material.Air) end)
end
local function restoreTerrain()
	for _, c in state.Copies or {} do
		pcall(function() Terrain:PasteRegion(c.Reg, c.Corner, true) end)
	end
	state.Copies = nil
end
local function hideOthers(mine)
	for _, a in Areas:GetChildren() do
		if a.Name ~= mine and a:IsA("Folder") or (a.Name ~= mine and a:IsA("Model")) then a.Parent = hiddenHolder end
	end
end
local function showAll()
	for _, a in hiddenHolder:GetChildren() do a.Parent = Areas end
end
local function teardown()
	state.Gen += 1
	if state.Holder then state.Holder:Destroy(); state.Holder = nil end
	if state.AddedConn then state.AddedConn:Disconnect(); state.AddedConn = nil end
	showAll()
	restoreTerrain()
	local bp = workspace:FindFirstChild("Baseplate")
	if bp and state.BaseHidden then bp.LocalTransparencyModifier = 0; state.BaseHidden = false end
end

local function setup()
	teardown()
	local g = state.Gen
	local id = player:GetAttribute("Area")
	local map = id and (Defs.MapOf and Defs.MapOf(id) or id)
	if not map or SKIP[map] then return end
	local def = Defs.Get and Defs.Get(player:GetAttribute("Campaign") or id)
	if def and def.Tutorial then return end
	local area = Areas:WaitForChild(map, 30)
	if not area or state.Gen ~= g then return end
	-- (the other fronts go first, so nothing of theirs stands in the new streets)
	hideOthers(map)
	state.AddedConn = Areas.ChildAdded:Connect(function(a)
		if a.Name ~= map then task.defer(function() if state.Gen == g and a.Parent == Areas then a.Parent = hiddenHolder end end) end
	end)
	local mine = Outskirts.RECTS[map]
	if mine then
		task.spawn(function()
			-- their terrain: now, and again whenever more of it streams in
			while state.Gen == g do
				for name, r in Outskirts.RECTS do
					if name ~= map and math.abs((r[1] + r[2]) / 2 - (mine[1] + mine[2]) / 2) < 2600 and terrainIn(r) then
						clearTerrain(name, r)
						task.wait()
					end
				end
				task.wait(6)
			end
		end)
	end
	local bp = workspace:FindFirstChild("Baseplate")
	if bp then bp.LocalTransparencyModifier = 1; state.BaseHidden = true end
	-- your own copy of the front's buildings (AreaStage: "Buildings_<UserId>"): the outskirts are built of them
	local uid = tostring(player.UserId)
	local t0 = os.clock()
	while state.Gen == g and not area:FindFirstChild("Buildings_" .. uid) and not area:FindFirstChild("Buildings") and os.clock() - t0 < 25 do task.wait(0.5) end
	if state.Gen ~= g then return end
	-- (streaming: give the front's ground and roads time to arrive - its roads are what the streets carry on from)
	local gnd = area:WaitForChild("Ground", 20)
	t0 = os.clock()
	while state.Gen == g and gnd and not gnd:FindFirstChild("Battlefield") and os.clock() - t0 < 15 do task.wait(0.5) end
	local last, still = -1, 0
	while state.Gen == g and gnd and still < 3 and os.clock() - t0 < 25 do
		local n = #gnd:GetDescendants()
		if n == last then still += 1 else still = 0; last = n end
		task.wait(1)
	end
	if state.Gen ~= g then return end
	local holder = Instance.new("Folder"); holder.Name = "Outskirts"
	state.Holder = holder
	holder.Parent = workspace
	holder:SetAttribute("Status", "building")
	local ok, res = pcall(Outskirts.Build, area, holder, uid, { Quality = (function()
		-- (the player's graphics level: Automatic counts as fairly high - on a PC as full (owner, 10 Dec 2026: no
		--  automatic lowering on PC; a level the player set by hand is still followed). Test switch FidOff_Outskirts:
		--  Automatic counts as 0.85 again - it takes effect at the next build, on entering a front)
		local ok, lvl = pcall(function() return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value end)
		lvl = ok and lvl or 0
		local pc = true
		pcall(function() pc = not game:GetService("GuiService"):IsTenFootInterface() end)
		local UIS = game:GetService("UserInputService")
		if (UIS.TouchEnabled and not UIS.KeyboardEnabled) or workspace:GetAttribute("ForceMobile") or workspace:GetAttribute("ForceConsolePerf") then pc = false end
		local auto = (pc and not workspace:GetAttribute("FidOff_Outskirts")) and 1 or 0.85
		local q = (lvl == 0) and auto or (0.35 + lvl * 0.065)
		local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage")
		if g and (g:GetAttribute("Detail") == "Low" or g:GetAttribute("Potato")) then q = math.min(q, 0.45) end
		return q
	end)(), Potato = (function()
		local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage")
		return g ~= nil and g:GetAttribute("Potato") == true
	end)() })
	if not ok then warn("[Outskirts] " .. tostring(res)); holder:SetAttribute("Status", "error: " .. tostring(res))
	else holder:SetAttribute("Status", res and ("built " .. tostring(res.Buildings)) or "skipped") end
	if state.Gen ~= g then holder:Destroy() end
end
player:GetAttributeChangedSignal("Area"):Connect(function() task.defer(setup) end)
-- (Potato mode / detail changed in Settings: rebuild the outskirts to suit)
task.spawn(function()
	local g = player:WaitForChild("PlayerGui"):WaitForChild("Garage", 60)
	if not g then return end
	local last = tostring(g:GetAttribute("Potato")) .. tostring(g:GetAttribute("Detail"))
	local function changed()
		local now = tostring(g:GetAttribute("Potato")) .. tostring(g:GetAttribute("Detail"))
		if now ~= last then last = now; task.delay(0.5, setup) end
	end
	g:GetAttributeChangedSignal("Potato"):Connect(changed)
	g:GetAttributeChangedSignal("Detail"):Connect(changed)
end)
task.delay(2, setup)

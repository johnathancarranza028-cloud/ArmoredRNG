--[[
	FrontPipeline — builds one of the fronts that has a map of its own (AreaDefs front(): Origin, no Map field)
	from nothing, with the same tools and in the same order as Saipan. Every phase requires a FRESH copy of
	ServerStorage.Tools (ToolsRun), because Studio keeps required modules cached after their source is edited.
	  P.Phase(id, 1)  terrain cleared, Blockouts, AreaExpand, AreaExpand2
	  P.Phase(id, 2)  AreaApproach, Topography, Border box, BorderMountains, CampBuilder
	  P.Phase(id, 3)  Restyle, Facade, BuildingPolish, MakeEnterable, WindowDetail, Furnish, DoorFix
	  P.Phase(id, 4)  TreeDetail, AreaDressing, BushDetail, RoadWorks, RoadLinks, TreeMesh, per-front post pass
	Each returns a summary string. Run them in order (separate calls keep Studio responsive).
]]
local P = {}
local function tools(fresh)
	local old = game.ServerStorage:FindFirstChild("ToolsRun")
	if fresh or not old then
		if old then old:Destroy() end
		local t = game.ServerStorage.Tools:Clone(); t.Name = "ToolsRun"; t.Parent = game.ServerStorage
		return t
	end
	return old
end
local function s(v)
	if typeof(v) == "table" then
		local t = {}
		for k, x in v do table.insert(t, tostring(k) .. "=" .. tostring(typeof(x) == "Instance" and x.Name or x)) end
		return "{" .. table.concat(t, ", ") .. "}"
	end
	return tostring(v)
end
local function step(out, name, f)
	local ok, r = pcall(f)
	table.insert(out, name .. ": " .. (ok and s(r) or ("ERROR " .. tostring(r))))
	task.wait()
end

-- per-front finishing touches that have to come after the generic tools
P.POST = {}
-- RoadWorks' "Desert" dressing in a front's own colours (verges, drifts, ruts)
local function roadTint(A, verge, vmat, drift, rut, rmat)
	local rd = A:FindFirstChild("Dressing") and A.Dressing:FindFirstChild("RoadDetail")
	if not rd then return 0 end
	local n = 0
	for _, d in rd:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Verge" then d.Color = verge; d.Material = vmat; n += 1
			elseif d.Name == "SandDrift" then d.Color = drift; n += 1
			elseif d.Name == "Rut" then d.Color = rut; d.Material = rmat; n += 1 end
		end
	end
	return n
end
P.roadTint = roadTint
-- battle damage on a share of a city's buildings (RuinDress: shell holes, soot, glass out)
local function cityDamage(A, T, share, heavyShare, seed)
	local RD = require(T.RuinDress)
	local rng = Random.new(seed)
	local n = 0
	for _, b in A.Buildings:GetChildren() do
		if b:IsA("Model") and b:GetAttribute("Architect") and rng:NextNumber() < share then
			local ok = pcall(RD.Damage, b, A, rng:NextNumber() < heavyShare)
			if ok then n += 1 end
		end
	end
	return n
end
P.POST.JLuzon = function(A, O, T) return cityDamage(A, T, 0.7, 0.5, 11) .. " buildings battle-damaged" end
P.POST.JNagasaki = function(A, O, T) return cityDamage(A, T, 0.35, 0.2, 12) .. " buildings battle-damaged" end
P.POST.JHiroshima = function(A, O, T) return cityDamage(A, T, 0.35, 0.2, 13) .. " buildings battle-damaged" end
P.POST.JTokyo = function(A, O, T) return cityDamage(A, T, 0.85, 0.75, 14) .. " buildings burnt out" end
P.POST.JIwoJima = function(A, O, T)
	local n = roadTint(A, Color3.fromRGB(70, 66, 62), Enum.Material.Sand, Color3.fromRGB(84, 78, 72), Color3.fromRGB(56, 52, 50), Enum.Material.Ground)
	local dmg = 0
	local RD = require(T.RuinDress)
	for _, b in A.Buildings:GetChildren() do
		if b.Name:find("^Blockhouse_") then local ok, k = pcall(RD.Damage, b, A, true); if ok then dmg += (tonumber(k) or 0) end end
		-- nothing green grew on the plateau: the bunkers are covered with ash and dead brush, not fronds
		for _, q in b:GetDescendants() do if q:IsA("BasePart") and q.Name == "Fronds" then q.Color = Color3.fromRGB(78, 70, 56); q.Material = Enum.Material.Ground end end
	end
	-- no telegraph lines on Iwo Jima
	local rd = A:FindFirstChild("Dressing") and A.Dressing:FindFirstChild("RoadDetail")
	if rd then for _, d in rd:GetDescendants() do if d:IsA("BasePart") and (d.Name == "TelegraphPole" or d.Name == "CrossArm" or d.Name == "Wire") then d:Destroy() end end end
	return n .. " road-detail parts tinted, " .. dmg .. " damage pieces"
end
P.POST.JPeleliu = function(A, O, T)
	-- RoadWorks' ruts and drifts stop at the edge of the main runway (the runway caps the perimeter roads there)
	local n = 0
	local rd = A:FindFirstChild("Dressing") and A.Dressing:FindFirstChild("RoadDetail")
	if rd then
		for _, d in rd:GetDescendants() do
			if d:IsA("BasePart") then
				local l = d.Position - O
				if math.abs(l.X) < 104 and l.Z > -23.5 and l.Z < -0.5 then d:Destroy(); n += 1 end
			end
		end
		for _, m in rd:GetDescendants() do if m:IsA("Model") and #m:GetDescendants() == 0 then m:Destroy() end end
		-- the desert dressing in coral colours: no yellow sand verges (they read as painted lane lines)
		for _, d in rd:GetDescendants() do
			if d:IsA("BasePart") then
				if d.Name == "Verge" then d.Color = Color3.fromRGB(164, 160, 144); d.Material = Enum.Material.Pebble
				elseif d.Name == "SandDrift" then d.Color = Color3.fromRGB(206, 202, 188)
				elseif d.Name == "Rut" then d.Color = Color3.fromRGB(150, 146, 132); d.Material = Enum.Material.Ground end
			end
		end
	end
	-- the concrete buildings took the naval bombardment and the carrier strikes: shell holes, soot, glass gone
	local dmg = 0
	local RD = require(T.RuinDress)
	for _, b in A.Buildings:GetChildren() do
		if b.Name == "AdminBuilding" or b.Name == "RadioHut" or b.Name == "Blockhouse" or b.Name:find("^Pillbox_") then
			local ok, k = pcall(RD.Damage, b, A, b.Name ~= "RadioHut")
			if ok then dmg += (tonumber(k) or 0) end
		end
	end
	return "runway cleared of " .. n .. " road-detail parts, " .. dmg .. " damage pieces"
end

function P.Phase(id, n)
	local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
	local def = Defs.Get(id); assert(def and def.Origin, id .. ": not a front with its own map")
	local O = def.Origin
	local out = {}
	if n == 1 then
		local T = tools(true)
		-- the old terrain of this front: everything between the neighbours' borders (each front is 600 apart)
		local reg = Region3.new(O + Vector3.new(-344, -24, -480), O + Vector3.new(344, 160, 700)):ExpandToGrid(4)
		workspace.Terrain:FillRegion(reg, 4, Enum.Material.Air)
		step(out, "Blockouts", function() local B = require(T.AreaBuilder); require(T.Blockouts).Build(B, id); return "built" end)
		step(out, "AreaExpand", function() return require(T.AreaExpand).Expand(id) end)
		step(out, "AreaExpand2", function() return require(T.AreaExpand2).Expand(id) end)
	elseif n == 2 then
		local T = tools(false)
		step(out, "AreaApproach", function() return require(T.AreaApproach).Build(id, 360) end)
		step(out, "Topography", function() return require(T.Topography).Run(id) end)
		step(out, "Border", function()
			-- the invisible box round the whole grown map (as Saipan's), in place of the old silhouettes
			local A = workspace.Areas[id]
			for _, p in A.Boundary:GetChildren() do if p.Name == "Silhouette" then p:Destroy() end end
			local old = A:FindFirstChild("Border"); if old then old:Destroy() end
			local b = workspace.Areas.JSaipan.Border:Clone()
			for _, p in b:GetChildren() do p.Position += O - Vector3.new(9000, 0, 0) end
			b.Parent = A
			return "ok"
		end)
		step(out, "BorderMountains", function() return require(T.BorderMountains).Run(id) end)
		step(out, "CampBuilder", function() return require(T.CampBuilder).Build(id) end)
	elseif n == 3 then
		local T = tools(false)
		step(out, "Restyle", function() return require(T.Restyle).Run(id) end)
		step(out, "Facade", function() return require(T.Facade).Run(id) end)
		step(out, "BuildingPolish", function() return require(T.BuildingPolish).Run(id) end)
		-- (towns: most of the buildings near each flag can be entered; the country: the farm or hut at each flag)
		local city = def.Theme == "City"
		step(out, "MakeEnterable", function() return require(T.MakeEnterable).Run(id, { PerZone = city and 2 or 1, Max = city and 22 or 12 }) end)
		step(out, "WindowDetail", function() return require(T.WindowDetail).Run(id) end)
		step(out, "Furnish", function() return require(T.Furnish).Run(id) end)
		step(out, "DoorFix", function() return require(T.DoorFix).Run(id) end)
	elseif n == 4 then
		local T = tools(false)
		step(out, "TreeDetail", function() return require(T.TreeDetail).Run(id) end)
		step(out, "AreaDressing", function() return require(T.AreaDressing).Dress(id) end)
		step(out, "BushDetail", function() return require(T.BushDetail).Run(id) end)
		step(out, "RoadWorks", function() return require(T.RoadWorks).Run(id) end)
		step(out, "RoadLinks", function() return require(T.RoadLinks).Run(id) end)
		step(out, "TreeMesh", function() return require(T.TreeMesh).Run(id) end)
		step(out, "Craters", function() return require(T.GroundDetail).Craters(id) end)
		step(out, "Shrubs", function() return require(T.GroundDetail).Shrubs(id, { Dry = id == "JIwoJima" }) end)
		if P.POST[id] then step(out, "Post", function() return P.POST[id](workspace.Areas[id], O, T) end) end
		local tr = game.ServerStorage:FindFirstChild("ToolsRun"); if tr then tr:Destroy() end
	end
	return table.concat(out, "\n")
end
return P

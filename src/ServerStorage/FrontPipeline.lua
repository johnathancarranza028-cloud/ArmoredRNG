--[[
	FrontPipeline — builds one of the fronts that has a map of its own (AreaDefs front(): Origin, no Map field)
	from nothing, with the same tools and in the same order as Saipan. Every phase requires a FRESH copy of
	ServerStorage.Tools (ToolsRun), because Studio keeps required modules cached after their source is edited.
	  P.Phase(id, 1)  terrain cleared, Blockouts, AreaExpand, AreaExpand2, EdgeFill
	  P.Phase(id, 2)  AreaApproach, Topography, Border box, BorderMountains, CampBuilder, EdgeFill
	  (EdgeFill: Tools.EdgeFill re-lays the map-edge ground the terrain clear removes - 11 Dec 2026)
	  P.Phase(id, 3)  Restyle, Facade, BuildingPolish, MakeEnterable, WindowDetail, Furnish, DoorFix
	  P.Phase(id, 4)  TreeDetail, AreaDressing, BushDetail, RoadWorks, RoadLinks, TreeMesh, per-front post pass
	Each returns a summary string. Run them in order (separate calls keep Studio responsive).

	GUARD (bug batch 1, 10 Dec 2026). Phase 1 clears the terrain round the front's Origin and AreaBuilder.Begin
	destroys workspace.Areas.<id>; phases 2-4 restyle, dress and re-bake whatever area is there. So every phase
	REFUSES (errors before touching anything):
	  * a front that borrows another map (AreaDefs `Map` set: UKArnhem and the other UK / Japanese sub-fronts share
	    their host's Origin - Phase("UKArnhem", 1) would have wiped the Leningrad map). No force overrides this.
	  * an existing map that the pipeline did not build, unless forced: P.Phase(id, n, { force = true }). "Existing"
	    means workspace.Areas.<id> OR its baked data ReplicatedStorage.Squads.Maps.<id> (phase 1 re-bakes that and
	    drops every hand-placed hold spot - and a map whose parts went missing still has its data); "built by the
	    pipeline" means attribute BuiltBy = "FrontPipeline" on either. Leningrad, Paris, Vienna and every
	    hand-finished map carry no mark.
	  * phases 2-4 when the area is missing (run phase 1 first).
	P.Check(id, n, opts) returns the refusal reason (or nil) without doing anything: use it to test the guard.
	Phase 1 marks the new area BuiltBy = "FrontPipeline"; areas built before 10 Dec carry no mark, so re-running
	the pipeline on one of those (JSaipan, the Japan fronts) needs force.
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

-- why a phase would be refused (nil = it may run). Does nothing else.
function P.Check(id, n, opts)
	local force = type(opts) == "table" and opts.force == true
	if type(id) ~= "string" or id == "" then return "no front id" end
	if n ~= 1 and n ~= 2 and n ~= 3 and n ~= 4 then return "phase must be 1-4" end
	local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
	local def = Defs.Get(id)
	if not def or not def.Origin then return id .. ": not a front with its own map" end
	if def.Map then return id .. " borrows the " .. tostring(def.Map) .. " map (AreaDefs Map): the pipeline would build on top of " .. tostring(def.Map) end
	local A = workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(id)
	local M = game.ReplicatedStorage.Squads:FindFirstChild("Maps") and game.ReplicatedStorage.Squads.Maps:FindFirstChild(id)
	local mine = (A and A:GetAttribute("BuiltBy") == "FrontPipeline") or (M and M:GetAttribute("BuiltBy") == "FrontPipeline")
	if (A or M) and not mine and not force then
		return (A and ("Areas." .. id) or ("Maps." .. id .. " (the map's data; its parts are missing)")) .. " exists and wasn't built by FrontPipeline (hand-built map): pass { force = true } to replace it"
	end
	if n > 1 and not A then return "Areas." .. id .. " doesn't exist: run phase 1 first" end
	return nil
end

function P.Phase(id, n, opts)
	local why = P.Check(id, n, opts)
	if why then
		warn("[FrontPipeline] refused " .. tostring(id) .. " phase " .. tostring(n) .. ": " .. why)
		error("FrontPipeline refused: " .. why, 2)
	end
	local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
	local def = Defs.Get(id)
	local O = def.Origin
	local out = {}
	if n == 1 then
		local T = tools(true)
		-- the old terrain of this front: everything between the neighbours' borders (each front is 600 apart)
		local reg = Region3.new(O + Vector3.new(-344, -24, -480), O + Vector3.new(344, 160, 700)):ExpandToGrid(4)
		workspace.Terrain:FillRegion(reg, 4, Enum.Material.Air)
		step(out, "Blockouts", function()
			-- (this run's own copy of the tools; P.Check has passed, so AreaBuilder.Begin may replace the area)
			local B = require(T.AreaBuilder); B.Force = true
			require(T.Blockouts).Build(B, id)
			return "built"
		end)
		step(out, "AreaExpand", function() return require(T.AreaExpand).Expand(id) end)
		step(out, "AreaExpand2", function() return require(T.AreaExpand2).Expand(id) end)
		-- the ground behind the map-edge berms out to the Border (Tools.EdgeFill): the clear above removed it.
		-- Idempotent (only raises voxels to the fill's own level), so phase 2 runs it again after AreaApproach.
		step(out, "EdgeFill", function() return require(T.EdgeFill).Apply(id) end)
		-- (marked as the pipeline's own: phases 2-4 and a later rebuild may run on it without force)
		local A = workspace.Areas:FindFirstChild(id); if A then A:SetAttribute("BuiltBy", "FrontPipeline") end
		local M = game.ReplicatedStorage.Squads.Maps:FindFirstChild(id); if M then M:SetAttribute("BuiltBy", "FrontPipeline") end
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
			-- (MapBorder: holds tanks, avatars and infantry in, lets shells, bullets and sight lines through - batch 5)
			for _, p in b:GetChildren() do p.Position += O - Vector3.new(9000, 0, 0); if p:IsA("BasePart") then p.CollisionGroup = "MapBorder" end end
			b.Parent = A
			return "ok"
		end)
		step(out, "BorderMountains", function() return require(T.BorderMountains).Run(id) end)
		step(out, "CampBuilder", function() return require(T.CampBuilder).Build(id) end)
		-- (again: AreaApproach sculpts terrain and builds the berms; a second pass on filled ground changes nothing)
		step(out, "EdgeFill", function() return require(T.EdgeFill).Apply(id) end)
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
		-- the bocage field network (Normandy, DDay): after the trees, shrubs and craters, which it clears off its banks
		if T:FindFirstChild("BocagePlan") and require(T.BocagePlan).Has(id) then
			step(out, "BocageNetwork", function() return require(T.BocagePlan).Build(id) end)
		end
		if P.POST[id] then step(out, "Post", function() return P.POST[id](workspace.Areas[id], O, T) end) end
		local tr = game.ServerStorage:FindFirstChild("ToolsRun"); if tr then tr:Destroy() end
	end
	return table.concat(out, "\n")
end
return P

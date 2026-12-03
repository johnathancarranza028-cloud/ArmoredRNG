--[[
	PartMerge - a map optimisation pass (run in Edit, once per map; never at runtime). The buildings carry tens of
	thousands of tiny window parts (casings, frames, panes, shutters), books on shelves and pre-placed rubble chunks.
	Each building's pieces are merged, a window's worth at a time (a 3-stud grid cell, same kind, material,
	reflectance, transparency and collision/query/shadow settings), into one union that keeps every part's own
	colour. It looks the same and draws far cheaper. The union keeps the parts' name, so Destruction still treats a
	merged pane as glass, a merged frame as trim that's blown off, and so on - window-sized pieces, as before.
	Only plain blocks with no children (no decals / textures) and no attributes are touched.
	PM.Run(buildingsFolder, fromIndex, toIndex) -> parts before, unions made, failures
]]
local PM = {}
local NAMES = { Pane = true, Casing = true, Frame = true, Shutter = true, Book = true }
-- (a window is ~1.2 studs wide with two panes and its casing pieces, so a cell this size takes in a pair or three of
--  windows on one floor - a blast near one still clears just that bay of glass and trim)
local CELL = 6
local function eligible(p)
	if not (p:IsA("Part") and p.Shape == Enum.PartType.Block) then return false end
	if #p:GetChildren() > 0 then return false end
	-- (the build tools' own markers - WindowDetail's _Win*, BuildingPolish's Polished - mean nothing at runtime;
	--  anything else might, and is left alone. Re-running those tools on a merged map needs the pre-merge version.)
	for k in p:GetAttributes() do if k ~= "_Win" and k ~= "_WinW" and k ~= "_WinCF" and k ~= "Polished" then return false end end
	if NAMES[p.Name] then return true end
	return (p.Name == "Chunk" or p.Name == "Grime") and p.Parent and p.Parent.Name == "Damage"
end
function PM.Building(b)
	local groups = {}
	local n = 0
	for _, p in b:GetDescendants() do
		if eligible(p) then
			n += 1
			local q = p.Position
			local key = table.concat({ p.Parent:GetDebugId(), tostring(p:GetAttribute("Polished")), p.Name, p.Material.Name, p.Reflectance, p.Transparency, tostring(p.CanCollide), tostring(p.CanQuery),
				tostring(p.CastShadow), math.floor(q.X / CELL), math.floor(q.Y / CELL), math.floor(q.Z / CELL) }, "|")
			local g = groups[key]
			if not g then g = {}; groups[key] = g end
			table.insert(g, p)
		end
	end
	local made, fail = 0, 0
	for _, g in groups do
		if #g >= 3 then
			local first = g[1]
			local rest = table.move(g, 2, #g, 1, {})
			local ok, u = pcall(function() return first:UnionAsync(rest, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise) end)
			if ok and u then
				u.Name = first.Name; u.UsePartColor = false; u.Anchored = true
				u.Material = first.Material; u.Reflectance = first.Reflectance; u.Transparency = first.Transparency
				u.CanCollide = first.CanCollide; u.CanQuery = first.CanQuery; u.CanTouch = false; u.CastShadow = first.CastShadow
				u.CollisionGroup = first.CollisionGroup
				-- (solid enough to stop a shot only where the parts really are, not across the window's opening)
				if first.CanQuery or first.CanCollide then pcall(function() u.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition end) end
				u.Parent = first.Parent
				for _, p in g do p:Destroy() end
				made += 1
			else
				fail += 1
			end
		end
	end
	return n, made, fail
end
function PM.Run(folder, i0, i1)
	local list = folder:GetChildren()
	local N, M, F = 0, 0, 0
	for i = i0 or 1, math.min(i1 or #list, #list) do
		local n, m, f = PM.Building(list[i])
		N += n; M += m; F += f
		task.wait()
	end
	return N, M, F, #list
end
return PM

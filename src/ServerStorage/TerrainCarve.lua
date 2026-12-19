--[[
	TerrainCarve (server, one for the whole server: every session shares it) - Coder, Slice 2b 14 Dec 2026.
	Cuts terrain voxels to air for a dig-in's hole and puts back exactly what was there when the hole goes.
	Why on the server: with StreamingEnabled on, a client's own WriteVoxels is undone by the engine within a frame
	or two (Play 14 Dec, Tunisia: the same writes held with streaming off), so the clients can't cut terrain.
	The server's writes replicate to every client and hold.
	Terrain is shared by every battle on a front (one copy of each front per server), so a carved hole shows in
	the other battles on that front too: DigIn publishes CarveBare / CarveCF / CarveSize on the site model and
	those players' clients lay a lid over it (DigInHoles). Two holes may share voxels: each voxel keeps what was
	there before the first cut and a count, and goes back only when the last hole using it is gone.
	API
	  C.Carve(owner, cells)   cells = { Vector3 (voxel indices: the voxel spans i*4 .. i*4 + 4) }; a second
	                          call for the same owner first releases the old cut. Returns the voxels that were solid.
	  C.Release(owner)        puts the owner's voxels back (those no other owner still uses)
	  C.Count() -> owners, voxels   (tests)
]]
local T = workspace.Terrain
local AIR = Enum.Material.Air
local C = {}
local held = {}      -- "i,j,k" -> { M = material, O = occupancy, N = owners using it }
local owners = {}    -- owner -> { Vector3 cells }

local function key(v) return v.X .. "," .. v.Y .. "," .. v.Z end
local function boxOf(list)
	local mn, mx = list[1], list[1]
	for _, v in list do mn = mn:Min(v); mx = mx:Max(v) end
	return mn, mx
end
-- read the cells' block, let fn change them, write it back
local function edit(list, fn)
	if #list == 0 then return end
	local mn, mx = boxOf(list)
	local region = Region3.new(mn * 4, (mx + Vector3.one) * 4)
	local ok, mats, occ = pcall(function() return T:ReadVoxels(region, 4) end)
	if not ok then warn("[TerrainCarve] read: " .. tostring(mats)) return end
	for _, v in list do
		local i, j, k = v.X - mn.X + 1, v.Y - mn.Y + 1, v.Z - mn.Z + 1
		local m, o = fn(v, mats[i][j][k], occ[i][j][k])
		mats[i][j][k] = m; occ[i][j][k] = o
	end
	local okW, err = pcall(function() T:WriteVoxels(region, 4, mats, occ) end)
	if not okW then warn("[TerrainCarve] write: " .. tostring(err)) end
end

function C.Release(owner)
	local list = owners[owner]
	if not list then return end
	owners[owner] = nil
	local back = {}
	for _, v in list do
		local h = held[key(v)]
		if h then
			h.N -= 1
			if h.N <= 0 then held[key(v)] = nil; table.insert(back, { V = v, H = h }) end
		end
	end
	if #back == 0 then return end
	local cells, by = {}, {}
	for _, b in back do table.insert(cells, b.V); by[key(b.V)] = b.H end
	edit(cells, function(v) local h = by[key(v)]; return h.M, h.O end)
end

function C.Carve(owner, cells)
	C.Release(owner)
	local list, seen = {}, {}
	for _, v in cells do local k = key(v); if not seen[k] then seen[k] = true; table.insert(list, v) end end
	if #list == 0 then return {} end
	local solid = {}
	edit(list, function(v, m, o)
		local k = key(v)
		local h = held[k]
		if not h then h = { M = m, O = o, N = 0 }; held[k] = h end
		h.N += 1
		if h.M ~= AIR and h.O > 0.01 then table.insert(solid, v) end
		return AIR, 0
	end)
	owners[owner] = list
	return solid
end

function C.Count()
	local a, b = 0, 0
	for _ in owners do a += 1 end
	for _ in held do b += 1 end
	return a, b
end
return C

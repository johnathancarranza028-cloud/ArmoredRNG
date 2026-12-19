--[[
	ShadowProxy - a cheap shadow for a far tank (PerfLOD, PC only; Perf3, 10 Dec 2026).
	Past its shadow distance a tank keeps the shadow of its hull and turret shells (PerfLOD's far rule, so it stays
	on the ground at every fighting range). Those shells are its densest War Thunder meshes: on the Normandy view
	the rule cost about +1.1M shadow triangles (measured 10 Dec). Here the same shells are stood in for by plain
	boxes hidden INSIDE them - about a hundred a tank, 12 triangles each - which cast the shadow instead:
	  * the hull (all its visible pieces as one solid), the turret and the main gun's barrel (which had no far
	    shadow before) are felt with rays straight down and up through them along the hull's up direction, on a grid
	    0.15 studs apart; each grid cell where at least two corners meet the group becomes a column from the lowest
	    of their tops to the highest of their bottoms;
	  * holes are closed: a column (or a missing one) with higher tops on both sides along its row and its column
	    is raised to them (the shells' collision shapes are patchy and open over the fighting compartment); a
	    turret's shell is open underneath, so its columns go down to the foot of its walls;
	  * each column is held to its neighbours' height (rays meet the collision shape, which is a little fuller
	    than the mesh drawn), then neighbours of about the same height are merged into boxes (lowest top, highest
	    bottom - a box is never taller than any column it covers); boxes meet edge to edge inside, and stop a hair
	    (INSET) short of the outline and of the top and bottom - a fraction of a thin plate's own thickness;
	  * a kept shell that is itself a thin plate (a turret's skirt ring, a deck plate) keeps casting its own far
	    shadow (PerfLOD's KeepPlate): rays can't feel it well, and a flat plate is cheap to draw;
	  * the boxes are welded to what they stand for (they swing with the turret and lift with the gun), painted the
	    vehicle's colour in deep shade, and are invisible until the tank is far; then they cast, and the shells'
	    own shadows go.
	A group's boxes are worked out once per tank type (cached by tank, group and size), with under a millisecond of
	rays a frame, so a front full of tanks never makes a hitch. Until a tank's boxes are ready its shells keep
	casting as before.
	Merged (ProxyMerge, 10 Dec 2026): a group's boxes are then baked into ONE mesh (AssetService EditableMesh, the
	same boxes, 8 corners and 6 faces each), once per tank type and group, turned into DataModel content so the
	editable copy (and its share of the device's small EditableMesh memory budget, which CraterMesh needs) is freed
	at once, and made into a MeshPart template. Each far tank then gets a clone per group: about 3 parts a tank
	instead of about 130. If the mesh can't be made (the editable budget is full, or the API refuses) the group
	falls back to the separate boxes, with one warning a session; a full budget is tried again after a minute.
	Test switch: workspace attribute FidOff_ProxyMerge (read here) - separate boxes again; changing it rebuilds
	every far tank's proxy on the spot.
	The boxes are opaque and hidden inside the vehicle: in Roblox a part with LocalTransparencyModifier 1 or
	Transparency 1 isn't drawn into the shadow map at all (measured, 10 Dec), so a shadow-only part can't be invisible.
	API (PerfLOD): SP.Request(e, model, groups), SP.Show(e, on), SP.Check(e), SP.Forget(e), SP.OnReady(e).
	Test switch: workspace attribute FidOff_ShadowProxy (PerfLOD) - the shells cast their own far shadow again.
]]
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")
local SP = {}

local STEP = 0.15         -- grid spacing, studs
local INSET = 0.03        -- how far inside the shell's surface a box stops (the boxes show only past a tank's
                          --  shadow distance, 160 studs or more at any zoom, where a tenth of a stud is under a
                          --  pixel; a bigger inset only made the shadow smaller)
local TOL = 0.3           -- columns this close in height are merged (the box takes the lower top / higher bottom)
local MIN_H = 0.015       -- thinner columns are left out
local BUDGET = 0.0008     -- seconds of measuring a frame

local folder = Instance.new("Folder"); folder.Name = "ShadowProxies"; folder.Parent = workspace
local cache = {}          -- key -> { { Size, Off (in the shell's own space) } }
local queue = {}          -- { E, Model, Parts, I, Co }
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
local CORNERS = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }
local frameStart = 0
local meshes = {}         -- key -> { T = MeshPart template (unparented), Cen = its centre in the carrier's space } | false
local pending = {}        -- key -> true while its mesh is baked (in its own thread: the content calls yield)
local inFlight = 0
local MAX_BAKE = 2        -- meshes baked at once (each holds a little editable budget until it's content)
local downUntil = 0       -- (the editable budget was full: boxes until then)
local warned = false
local entries = setmetatable({}, { __mode = "k" })   -- e -> { Model, Groups } (to rebuild on the test switch)
-- (what it cost, on the folder's attributes for the profiler: meshes baked, ms spent baking, ms placing proxies)
local stats = { Meshes = 0, MeshMs = 0, MeshMaxMs = 0, BakeCpuMs = 0, BakeCpuMaxMs = 0, Fallbacks = 0, PlaceMs = 0, MeshTris = 0 }
local function stat(k, v) stats[k] = v; folder:SetAttribute(k, math.round(v * 100) / 100) end

-- one group's boxes (the hull's pieces, the turret's, the gun), in its carrier's own space - the carrier is the part
-- they're welded to. Run as a coroutine: it yields when the frame's budget is spent and carries on next frame from
-- where the tank is then (every ray is cast from the carrier's position at that moment).
-- (fill = true: a turret - its War Thunder shell is open underneath, so a ray from below meets the inside of its
--  roof; every column is taken down to its walls' foot instead, as a solid turret's would be)
local function measure(c, parts, upW, fill)
	local minH = MIN_H
	local pc = c.CFrame
	local upL = pc:VectorToObjectSpace(upW).Unit
	-- (the grid follows the carrier's own length, turned flat to the hull)
	local ax = Vector3.new(0, 0, -1)
	if math.abs(ax:Dot(upL)) > 0.9 then ax = Vector3.new(1, 0, 0) end
	local lookL = (ax - upL * ax:Dot(upL)).Unit
	local rightL = upL:Cross(lookL).Unit
	local Frel = CFrame.fromMatrix(Vector3.zero, rightL, upL)
	-- the group's bounds in that frame
	local W0 = pc * Frel
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in parts do
		local cf, h = W0:ToObjectSpace(p.CFrame), p.Size / 2
		for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
			local v = cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
			lo = lo:Min(v); hi = hi:Max(v)
		end end end
	end
	local ex, ey, ez = hi.X - lo.X, hi.Y - lo.Y, hi.Z - lo.Z
	-- (a slim group - a gun barrel - gets a finer grid, so it still has columns left after the erosion below)
	local step = math.clamp(math.min(ex, ez) / 8, 0.06, STEP)
	local nx = math.max(1, math.ceil(ex / step))
	local nz = math.max(1, math.ceil(ez / step))
	local stepX, stepZ = ex / nx, ez / nz
	-- (rays only meet parts open to queries: the group's are opened for the measuring and closed again)
	local shut = {}
	for _, p in parts do if not p.CanQuery then table.insert(shut, p) end end
	local function open(on) for _, p in shut do if p.Parent then p.CanQuery = on end end end
	open(true)
	rp.FilterDescendantsInstances = parts
	local top, bot = {}, {}
	for i = 0, nx do
		-- (the outermost lattice lines a hair inside the bounds, so an edge ray can't graze past a flat side)
		local x = math.clamp(lo.X + i * stepX, lo.X + 0.01, hi.X - 0.01)
		top[i], bot[i] = {}, {}
		for j = 0, nz do
			local z = math.clamp(lo.Z + j * stepZ, lo.Z + 0.01, hi.Z - 0.01)
			local W = c.CFrame * Frel
			local h1 = workspace:Raycast(W:PointToWorldSpace(Vector3.new(x, hi.Y + 0.2, z)), W:VectorToWorldSpace(Vector3.new(0, -(ey + 0.4), 0)), rp)
			local h2 = h1 and workspace:Raycast(W:PointToWorldSpace(Vector3.new(x, lo.Y - 0.2, z)), W:VectorToWorldSpace(Vector3.new(0, ey + 0.4, 0)), rp)
			if h1 and h2 then
				top[i][j] = W:PointToObjectSpace(h1.Position).Y
				bot[i][j] = W:PointToObjectSpace(h2.Position).Y
			end
			if os.clock() - frameStart > BUDGET then
				open(false)
				coroutine.yield()
				if not c.Parent then return nil end
				open(true)
				rp.FilterDescendantsInstances = parts
			end
		end
	end
	open(false)
	-- the cells: a column where at least two of its four corners met the shell (a War Thunder shell's collision
	-- shape is patchy - whole strips of a fender or a hull side give a ray nothing - so asking for all four left a
	-- far tank's shadow a third short of its shells')
	local rT, rB = {}, {}
	for i = 0, nx - 1 do
		rT[i], rB[i] = {}, {}
		for j = 0, nz - 1 do
			local n, t, u = 0, math.huge, -math.huge
			for _, k in CORNERS do
				local a = top[i + k[1]][j + k[2]]
				if a then n += 1; t = math.min(t, a); u = math.max(u, bot[i + k[1]][j + k[2]]) end
			end
			if n >= 2 and t > u then rT[i][j], rB[i][j] = t, u end
		end
	end
	-- holes closed: the shell's collision shape is also open in places its paint isn't (over the fighting
	-- compartment, round the hatches), so a ray from above can drop through to the floor, or meet nothing. A column
	-- with higher tops on both sides of it along its row AND along its column is a hole: it's raised to the lower
	-- of those sides (a missing column so enclosed is made). Bottoms the same, the other way up.
	local function enclose(arr, better, worse, far)
		local fx, fz = {}, {}
		for i = 0, nx - 1 do
			fx[i], fz[i] = {}, {}
			local run = far
			for j = 0, nz - 1 do local v = arr[i][j]; if v then run = better(run, v) end; fx[i][j] = run end
			run = far
			for j = nz - 1, 0, -1 do
				local v = arr[i][j]; if v then run = better(run, v) end
				fx[i][j] = (fx[i][j] == far or run == far) and far or worse(fx[i][j], run)
			end
		end
		for j = 0, nz - 1 do
			local run = far
			for i = 0, nx - 1 do local v = arr[i][j]; if v then run = better(run, v) end; fz[i][j] = run end
			run = far
			for i = nx - 1, 0, -1 do
				local v = arr[i][j]; if v then run = better(run, v) end
				fz[i][j] = (fz[i][j] == far or run == far) and far or worse(fz[i][j], run)
			end
		end
		local out = {}
		for i = 0, nx - 1 do
			out[i] = {}
			for j = 0, nz - 1 do
				local a, b = fx[i][j], fz[i][j]
				out[i][j] = (a ~= far and b ~= far) and worse(a, b) or nil
			end
		end
		return out
	end
	local eTop = enclose(rT, math.max, math.min, -math.huge)
	local eBot = enclose(rB, math.min, math.max, math.huge)
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local t, u = rT[i][j], rB[i][j]
			if t then
				if eTop[i][j] then rT[i][j] = math.max(t, eTop[i][j]) end
				if eBot[i][j] then rB[i][j] = math.min(u, eBot[i][j]) end
			elseif eTop[i][j] and eBot[i][j] and eTop[i][j] > eBot[i][j] then
				rT[i][j], rB[i][j] = eTop[i][j], eBot[i][j]
			end
		end
	end
	if fill then
		-- (the walls' foot: the low quarter of the bottoms round the outline, where the rays from below meet the
		--  walls' lower edges rather than the roof)
		local edge = {}
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				if rB[i][j] and not (rB[i - 1] and rB[i - 1][j] and rB[i + 1] and rB[i + 1][j] and rB[i][j - 1] and rB[i][j + 1]) then
					table.insert(edge, rB[i][j])
				end
			end
		end
		if #edge > 0 then
			table.sort(edge)
			local foot = edge[math.max(1, math.floor(#edge * 0.25))]
			for i = 0, nx - 1 do
				for j = 0, nz - 1 do
					if rB[i][j] and rB[i][j] > foot then rB[i][j] = foot end
				end
			end
		end
	end
	local cT, cB = {}, {}
	for i = 0, nx - 1 do
		cT[i], cB[i] = {}, {}
		for j = 0, nz - 1 do
			if rT[i][j] then
				-- (a thin plate - a fender, a deck - keeps a box a fraction of its own thickness, not none)
				local ins = math.min(INSET, (rT[i][j] - rB[i][j]) * 0.3)
				local t, u = rT[i][j] - ins, rB[i][j] + ins
				if t - u > minH then cT[i][j], cB[i][j] = t, u end
			end
		end
	end
	-- each column no taller than the lowest of its neighbours. (Rays meet a mesh's collision shape, which is a little
	-- fuller than the mesh drawn - it bridges a seam round the turret ring, the step down to an engine deck - so the
	-- top of a column beside a step could stand a hair outside the paint; held to its neighbours', it doesn't. The
	-- outline isn't eaten into any further than the inset: a box short of the shell by a whole cell made a far
	-- tank's shadow a third smaller than its shells' - measured 10 Dec.)
	local eT, eB = {}, {}
	for i = 0, nx - 1 do
		eT[i], eB[i] = {}, {}
		for j = 0, nz - 1 do
			if cT[i][j] then
				local t, u = cT[i][j], cB[i][j]
				for di = -1, 1 do
					for dj = -1, 1 do
						local r = cT[i + di]
						local tt = r and r[j + dj]
						if tt then t = math.min(t, tt); u = math.max(u, cB[i + di][j + dj]) end
					end
				end
				if t - u > minH then eT[i][j], eB[i][j] = t, u end
			end
		end
	end
	cT, cB = eT, eB
	-- merged greedily: a run along z, widened along x while the next column's run fits
	local used = {}
	local boxes = {}
	local function fits(i, j, t0, b0)
		return cT[i] and cT[i][j] and not (used[i] and used[i][j]) and math.abs(cT[i][j] - t0) <= TOL and math.abs(cB[i][j] - b0) <= TOL
	end
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			if cT[i][j] and not (used[i] and used[i][j]) then
				local t0, b0 = cT[i][j], cB[i][j]
				local j1 = j
				while j1 + 1 <= nz - 1 and fits(i, j1 + 1, t0, b0) do j1 += 1 end
				local i1 = i
				while i1 + 1 <= nx - 1 do
					local ok = true
					for jj = j, j1 do if not fits(i1 + 1, jj, t0, b0) then ok = false break end end
					if not ok then break end
					i1 += 1
				end
				local tMin, bMax = math.huge, -math.huge
				for ii = i, i1 do
					used[ii] = used[ii] or {}
					for jj = j, j1 do used[ii][jj] = true; tMin = math.min(tMin, cT[ii][jj]); bMax = math.max(bMax, cB[ii][jj]) end
				end
				if tMin - bMax > minH then
					local x0, x1 = lo.X + i * stepX, lo.X + (i1 + 1) * stepX
					local z0, z1 = lo.Z + j * stepZ, lo.Z + (j1 + 1) * stepZ
					-- (a side on the outline stops the inset short of the cell edge, so it never stands on the shell's
					--  own side; a side against the next box meets it, so the boxes tile without seams of light)
					local function open(ii0, ii1, jj0, jj1)
						for ii = ii0, ii1 do for jj = jj0, jj1 do if not (cT[ii] and cT[ii][jj]) then return true end end end
						return false
					end
					if open(i - 1, i - 1, j, j1) then x0 += INSET end
					if open(i1 + 1, i1 + 1, j, j1) then x1 -= INSET end
					if open(i, i1, j - 1, j - 1) then z0 += INSET end
					if open(i, i1, j1 + 1, j1 + 1) then z1 -= INSET end
					if x1 - x0 > 0.02 and z1 - z0 > 0.02 then
						local size = Vector3.new(x1 - x0, tMin - bMax, z1 - z0)
						table.insert(boxes, { Size = size, Off = Frel * CFrame.new((x0 + x1) / 2, (tMin + bMax) / 2, (z0 + z1) / 2) })
					end
				end
			end
		end
	end
	return boxes
end

-- one group's boxes as one mesh. Corners are numbered by bits (x = 1, y = 2, z = 4); each face is a quad in order
-- round its edge, wound outward. All of a group's boxes share one turn (Frel), so six normals serve them all.
local QUADS = { { 0, 2, 6, 4 }, { 1, 3, 7, 5 }, { 0, 1, 5, 4 }, { 2, 3, 7, 6 }, { 0, 1, 3, 2 }, { 4, 5, 7, 6 } }
local function bake(list)
	local em = AssetService:CreateEditableMesh()
	if not em then return nil, "budget" end
	local ok, a, b = pcall(function()
		local c0 = os.clock()
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		local all = {}
		for k, bx in list do
			local h = bx.Size / 2
			local c = {}
			for n = 0, 7 do
				local v = bx.Off * Vector3.new(n % 2 == 1 and h.X or -h.X, n // 2 % 2 == 1 and h.Y or -h.Y, n // 4 == 1 and h.Z or -h.Z)
				c[n] = v; lo = lo:Min(v); hi = hi:Max(v)
			end
			all[k] = c
		end
		local cen = (lo + hi) / 2
		local nid = {}
		local tris = 0
		for k, c in all do
			local bc = list[k].Off.Position
			local vid = {}
			for n = 0, 7 do vid[n] = em:AddVertex(c[n] - cen) end
			for q, Q in QUADS do
				local p0, p1, p2, p3 = c[Q[1]], c[Q[2]], c[Q[3]], c[Q[4]]
				local out = (p0 + p1 + p2 + p3) / 4 - bc
				local i0, i1, i2, i3 = vid[Q[1]], vid[Q[2]], vid[Q[3]], vid[Q[4]]
				if (p1 - p0):Cross(p2 - p0):Dot(out) < 0 then i1, i3 = i3, i1 end
				if not nid[q] then nid[q] = em:AddNormal(out.Magnitude > 0 and out.Unit or Vector3.yAxis) end
				local f1 = em:AddTriangle(i0, i1, i2)
				local f2 = em:AddTriangle(i0, i2, i3)
				em:SetFaceNormals(f1, { nid[q], nid[q], nid[q] })
				em:SetFaceNormals(f2, { nid[q], nid[q], nid[q] })
				tris += 2
			end
		end
		local cpu = (os.clock() - c0) * 1000
		stats.BakeCpuMs += cpu; stats.BakeCpuMaxMs = math.max(stats.BakeCpuMaxMs, cpu)
		-- (opaque content: the mesh is fixed from here, so the editable copy and its budget are given back at once.
		--  Kept editable instead, 30 tank types' meshes would fill a PC client's whole editable budget - measured 10 Dec:
		--  7 of 30 fitted, and then not one crater - so if the content can't be made, this group uses boxes)
		local okC, res, dmc = pcall(function() return AssetService:CreateDataModelContentAsync(Content.fromObject(em)) end)
		em:Destroy()
		if not okC then error("content: " .. tostring(res), 0) end
		if res == Enum.CreateContentResult.StorageLimitExceeded then error("budget", 0) end
		if res ~= Enum.CreateContentResult.Success then error("content: " .. tostring(res), 0) end
		local mp = AssetService:CreateMeshPartAsync(dmc, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
		mp.Name = "ShadowProxy"; mp.Size = hi - lo
		mp.Anchored = false; mp.Massless = true; mp.CanCollide = false; mp.CanQuery = false; mp.CanTouch = false
		mp.EnableFluidForces = false
		mp.Material = Enum.Material.SmoothPlastic
		mp.Transparency = 1; mp.CastShadow = false
		stats.MeshTris += tris
		return mp, cen
	end)
	if not ok then pcall(em.Destroy, em); return nil, tostring(a) end
	return a, b
end

local function fallback(why)
	stat("Fallbacks", stats.Fallbacks + 1)
	if not warned then
		warned = true
		warn("[ShadowProxy] merged shadow mesh not made (" .. why .. "): far tanks use separate boxes")
	end
end

local function makeMesh(e, p, t, col)
	local q = t.T:Clone()
	q.CFrame = p.CFrame * CFrame.new(t.Cen)
	q.Color = col
	local w = Instance.new("WeldConstraint"); w.Part0 = p; w.Part1 = q; w.Parent = q
	q.Parent = e.ProxyFolder
	table.insert(e.ProxyShells, { P = p, Boxes = { q } })
end

local function makeBoxes(e, p, list, col)
	local made = {}
	for _, b in list do
		local q = Instance.new("Part"); q.Name = "ShadowProxy"
		q.Size = b.Size; q.CFrame = p.CFrame * b.Off
		q.Anchored = false; q.Massless = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false
		-- (the paint in shade: where a box can be glimpsed at all - into an open fighting compartment, through a
		--  hatch - it reads as the dark inside of the vehicle)
		q.Material = Enum.Material.SmoothPlastic; q.Color = col
		q.TopSurface = Enum.SurfaceType.Smooth; q.BottomSurface = Enum.SurfaceType.Smooth
		q.Transparency = 1; q.CastShadow = false
		local w = Instance.new("WeldConstraint"); w.Part0 = p; w.Part1 = q; w.Parent = q
		q.Parent = e.ProxyFolder
		table.insert(made, q)
	end
	table.insert(e.ProxyShells, { P = p, Boxes = made })
end

-- groups: { { Name, Carrier, Parts, Color } } - the hull's pieces welded to the Root, the turret's to the turret, the
-- gun's barrel to itself
function SP.Request(e, model, groups)
	if e.ProxyState then return end
	e.ProxyState = "queued"
	e.ProxyShells = {}
	local f = Instance.new("Folder"); f.Name = model.Name; f.Parent = folder
	e.ProxyFolder = f
	entries[e] = { Model = model, Groups = groups }
	table.insert(queue, { E = e, Model = model, Groups = groups, I = 1 })
end

function SP.Show(e, on)
	if e.ProxyState ~= "ready" then return end
	if (e.ProxyShown or false) == on then return end
	e.ProxyShown = on
	for _, sh in e.ProxyShells do
		for _, q in sh.Boxes do q.Transparency = on and 0 or 1; q.CastShadow = on end
	end
end

-- (a shell gone - blown off, taken away - takes its boxes with it, so nothing is left hanging or falling)
function SP.Check(e)
	if e.ProxyState ~= "ready" then return end
	for k = #e.ProxyShells, 1, -1 do
		local sh = e.ProxyShells[k]
		if not sh.P.Parent then
			for _, q in sh.Boxes do q:Destroy() end
			table.remove(e.ProxyShells, k)
		end
	end
end

function SP.Forget(e)
	if e.ProxyFolder then e.ProxyFolder:Destroy() end
	e.ProxyFolder = nil; e.ProxyShells = nil; e.ProxyState = nil; e.ProxyShown = nil
	entries[e] = nil
end

-- (the test switch: every built proxy is made again the other way - from the caches, so in a frame or two)
workspace:GetAttributeChangedSignal("FidOff_ProxyMerge"):Connect(function()
	for e, r in entries do
		if e.ProxyState == "ready" and e.ProxyFolder and r.Model.Parent then
			e.ProxyFolder:ClearAllChildren()
			e.ProxyShells = {}; e.ProxyShown = nil; e.ProxyState = "queued"
			table.insert(queue, { E = e, Model = r.Model, Groups = r.Groups, I = 1 })
		end
	end
end)

SP.OnReady = nil      -- (PerfLOD: called with the entry once its boxes are all made)

RunService.Heartbeat:Connect(function()
	local t0 = os.clock()
	frameStart = t0
	local waits = 0
	local baked = false    -- (one bake started a frame: its build, up to ~5 ms for a big hull, runs before it yields)
	while queue[1] and os.clock() - t0 < BUDGET do
		local job = queue[1]
		local e, model = job.E, job.Model
		if e.ProxyState ~= "queued" or not model.Parent then table.remove(queue, 1); continue end
		local g = job.Groups[job.I]
		if not g then
			table.remove(queue, 1)
			e.ProxyState = "ready"
			if SP.OnReady then SP.OnReady(e) end
			continue
		end
		local root = model:FindFirstChild("Root")
		local p = g.Carrier
		if not p or not p.Parent or not root or #g.Parts == 0 then job.I += 1; job.Co = nil; continue end
		local cs = p.Size
		local key = string.format("%s|%s|%d|%.2f,%.2f,%.2f", model:GetAttribute("TankId") or model.Name, g.Name, #g.Parts, cs.X, cs.Y, cs.Z)
		local list = cache[key]
		if not list then
			job.Co = job.Co or coroutine.create(measure)
			local ok, res = coroutine.resume(job.Co, p, g.Parts, root.CFrame.UpVector, g.Name == "Turret")
			if ok and coroutine.status(job.Co) ~= "dead" then break end          -- (more next frame)
			job.Co = nil
			if not ok then warn("ShadowProxy: " .. tostring(res)); res = {} end
			if res then cache[key] = res end
			list = res or {}
		end
		local c = g.Color or p.Color
		local col = Color3.new(c.R * 0.35, c.G * 0.35, c.B * 0.35)
		-- the merged mesh: baked once per key (MAX_BAKE at a time, each in its own thread: the content calls yield);
		-- this tank waits for it a few frames at the back of the queue, as it waits for its rays
		local t = meshes[key]
		if t == nil and #list > 0 and not workspace:GetAttribute("FidOff_ProxyMerge") and os.clock() >= downUntil then
			if not pending[key] and inFlight < MAX_BAKE and not baked then
				baked = true
				pending[key] = true; inFlight += 1
				local bakeList = list
				task.spawn(function()
					local c0 = os.clock()
					local mp, cen = bake(bakeList)
					local ms = (os.clock() - c0) * 1000
					if mp then
						meshes[key] = { T = mp, Cen = cen }
						stat("Meshes", stats.Meshes + 1); stat("MeshMs", stats.MeshMs + ms); stat("MeshMaxMs", math.max(stats.MeshMaxMs, ms))
						stat("MeshTris", stats.MeshTris); stat("BakeCpuMs", stats.BakeCpuMs); stat("BakeCpuMaxMs", stats.BakeCpuMaxMs)
					elseif cen == "budget" then
						-- (the device's editable memory is full - craters come first: boxes for a minute, then try again)
						downUntil = os.clock() + 60
						fallback("EditableMesh budget full")
					else
						meshes[key] = false
						fallback(tostring(cen))
					end
					pending[key] = nil; inFlight -= 1
				end)
			end
			t = meshes[key]
			if t == nil and (pending[key] or inFlight >= MAX_BAKE or baked) then
				-- (its mesh is still baking: to the back of the queue, so the tanks behind it get on meanwhile)
				table.remove(queue, 1); table.insert(queue, job)
				waits += 1
				if waits >= #queue then break end
				continue
			end
		end
		local c1 = os.clock()
		if t and not workspace:GetAttribute("FidOff_ProxyMerge") then makeMesh(e, p, t, col) else makeBoxes(e, p, list, col) end
		stat("PlaceMs", stats.PlaceMs + (os.clock() - c1) * 1000)
		job.I += 1
	end
end)

return SP

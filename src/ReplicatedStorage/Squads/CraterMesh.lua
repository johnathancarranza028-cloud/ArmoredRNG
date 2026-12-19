--[[
	CraterMesh v2 (road and crater remodel step 2, Coder, 11 Dec 2026) - the crater meshes, client side.
	One shape for every crater (Squads.CraterShape.profile: bowl, heaped lip, spoil to 2 R), sized by calibre or
	bomb weight (CraterShape.size), coloured from the front's palette (CraterShape.Palettes).
	- 6 shapes x 2 detail levels per front: Near (26 rings x 60 segments, about 3,100 triangles) and Far (10 x 24,
	  about 500), each built once as an EditableMesh, baked to DataModel content and the editable destroyed at once
	  (none of the device's small editable budget is held). The front is fixed for a session: 12 meshes.
	- Unit size: radius 1 (R), and depth MESH_D in Y. A crater is a clone scaled by (R, D / MESH_D, R).
	- The spoil is a starburst, pushed out further along the shell's line (local +X), not a ring. The mesh ends
	  with it (1.4-2 R, ragged, a scorched edge): no round apron disc to 2 R, which could never match a Grass or
	  other textured ground (ground step 3, 11 Dec 2026).
	- An outer skirt drops below the ground at the spoil edge, so on uneven ground (terrain, a road shoulder) the
	  apron never shows a gap under its edge.
	- Tint: MeshPart.Color multiplies the vertex colours (tested 11 Dec), so a crater on a darker ground (a road)
	  is shaded towards it; the mesh is baked with the map's own ground at its edge.
	v3 colour and light (crater look pass, VFX Artist, 11 Dec 2026): see makeV3 below. Same rings and triangles;
	the shape is CS.profile itself (the server's ride) plus zero-mean lumps; deep (bomb) shapes show the subsoil.
	CM.Get(variant 1-6, lod "Near"|"Far", front, edgeColor, opts?) -> MeshPart, cy  (yields; nil if no mesh can be had)
		cy: where the part's centre sits above the ground point, in mesh units (multiply by D / MESH_D)
	CM.MESH_D, CM.HOLE (half-width of the square cut out of a ground slab, in R)
	v1 (step 0) notes follow; Build() is kept for anything that still calls it (it maps to Get).

	CraterMesh v1 — smooth, high-detail crater meshes (client side, AssetService EditableMesh)
	A real crater: a bowl dug below ground level (the ground is cut away over it - GroundCut), its walls
	curving up to a lip of thrown-up earth heaped just above the ground, which runs out in an apron of scattered
	soil and blast-scorch into the surrounding ground. Coloured by vertex: burnt black floor, dark soil walls,
	fresh earth on the lip, scorched ground, then the ground's own colour at the edge.

	CM.Build(variant, groundColor, soilColor, snow) -> MeshPart, centreY   (yields; nil if no mesh can be had)
	  unit size (radius 1): scale Size by R; its centre sits centreY * R above the ground point
	CM.HOLE = 0.8   half-width of the square to cut out of the ground (in R): everything inside it is below or
	                at the lip, everything outside it is at or above ground level

	The editable-mesh budget (11 Dec 2026, road and crater remodel step 0):
	- Each shape (variant + ground colour + soil colour + snow) is built once as an EditableMesh, baked into
	  DataModel content (CreateDataModelContentAsync, as PerfLOD.ShadowProxy does) and the editable copy is
	  destroyed at once, so a finished shape holds none of the device's small editable budget (shared with
	  EditableImage). Before, every shape kept its EditableMesh for the whole session, and after a few ground
	  colours the budget was full: "[Crater] editable-mesh budget full" and ball-heap craters.
	- At most MAX_SHAPES baked shapes are kept (least recently used dropped first; craters already built keep
	  their own copy).
	- If a new shape can't be made (budget full for a moment, or the content call fails), the nearest shape
	  already made (same snow, same variant if possible, closest colours) is used, tinted towards this ground:
	  MeshPart.Color multiplies the vertex colours (tested 11 Dec, editable and content meshes alike).
	  Only a device that has never made one gets nil (CraterClient then lays a flat scorch).
]]
local AssetService = game:GetService("AssetService")
local CS = require(script.Parent:WaitForChild("CraterShape"))
local CM = {}
local cache = {}          -- key -> { P = template MeshPart, CY, V, G, S, Snow, T = last used }
local count = 0
local building = {}       -- key -> true while it's being made (a second crater of the same shape waits for it)
local MAX_SHAPES = 32
CM.Stats = { Made = 0, Reused = 0, Stand = 0, Failed = 0, Dropped = 0, Kept = 0 }
local RINGS, SEG = 26, 60
local OUT = 1.4                 -- the lip runs out into the ground by 1.4 R (kept tight, so neighbours don't cover each other)
local DEPTH = 0.4               -- bowl depth below ground (in R)
local LIP = 0.15                -- the lip's height above ground
CM.OUT, CM.HOLE = OUT, 0.8

local function smooth(a, b, x) local t = math.clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) end
-- the radial profile (r in R -> height above ground in R)
local function profile(r, lip)
	local bowl = -DEPTH * (1 - smooth(0.08, 0.98, r))
	local rim = lip * math.exp(-((r - 1.0) / 0.2) ^ 2) * (1 - smooth(1.15, OUT, r))
	return bowl + rim
end

local function key(c) return string.format("%d_%d_%d", math.floor(c.R * 32), math.floor(c.G * 32), math.floor(c.B * 32)) end
local function cdist(a, b) return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) end

-- the nearest shape already made, tinted towards this ground (Color multiplies the vertex colours, so the tint
-- can only darken a channel: each channel is wanted / had, at most 1)
local function standIn(variant, ground, soil, snow)
	local best, bd = nil, math.huge
	for _, e in cache do
		if e.Snow == snow then
			local d = cdist(e.G, ground) * 2 + cdist(e.S, soil) + (e.V == variant and 0 or 0.05)
			if d < bd then best, bd = e, d end
		end
	end
	if not best then return nil end
	best.T = os.clock()
	CM.Stats.Stand += 1
	local mp = best.P:Clone()
	local g0 = best.G
	mp.Color = Color3.new(math.min(1, ground.R / math.max(g0.R, 0.02)), math.min(1, ground.G / math.max(g0.G, 0.02)), math.min(1, ground.B / math.max(g0.B, 0.02)))
	return mp, best.CY
end

-- one crater shape: built as an EditableMesh, baked to content, the editable destroyed
local function make(variant, ground, soil, snow)
	local em = AssetService:CreateEditableMesh()
	if not em then return nil, nil, "budget" end
	local ok, mp, cy = pcall(function()
		local rng = Random.new(variant * 7919 + 13)
		-- angular raggedness: a few low harmonics on the radius and the lip height
		local hr, hh = {}, {}
		for j = 1, 5 do
			hr[j] = { rng:NextNumber(0.012, 0.035) / j ^ 0.6, rng:NextNumber(0, 6.28) }
			hh[j] = { rng:NextNumber(0.10, 0.28) / j ^ 0.5, rng:NextNumber(0, 6.28) }
		end
		local function wob(tab, a, mul)
			local s = 0
			for j, w in tab do s += w[1] * math.sin(a * (j + 1) * (mul or 1) + w[2]) end
			return s
		end
		local burnt = Color3.fromRGB(20, 16, 13)
		local dark = soil:Lerp(burnt, 0.5)
		local fresh = snow and ground:Lerp(soil, 0.4) or soil:Lerp(Color3.fromRGB(255, 236, 210), 0.07)
		local scorch = ground:Lerp(Color3.fromRGB(30, 26, 22), snow and 0.45 or 0.55)
		local mid = soil:Lerp(scorch, 0.5)
		local function colourAt(r)
			if r < 0.4 then return burnt:Lerp(dark, smooth(0.0, 0.4, r)) end
			if r < 0.92 then return dark:Lerp(fresh, smooth(0.4, 0.92, r)) end
			if r < 1.12 then return fresh:Lerp(mid, smooth(0.92, 1.12, r)) end
			if r < 1.26 then return mid:Lerp(scorch, smooth(1.12, 1.26, r)) end
			return scorch:Lerp(ground, smooth(1.26, OUT, r))
		end
		local pos, vid, cid, uvid = {}, {}, {}, {}
		local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
		local function addV(i, p, col)
			pos[i] = p
			lo = lo:Min(p); hi = hi:Max(p)
			vid[i] = em:AddVertex(p)
			cid[i] = em:AddColor(col, 1)
			uvid[i] = em:AddUV(Vector2.new(p.X * 0.3 + 0.5, p.Z * 0.3 + 0.5))
		end
		addV(0, Vector3.new(0, -DEPTH, 0), burnt)
		local map, idx = {}, 0
		for i = 1, RINGS do
			-- denser rings through the bowl wall and the lip, where the shape turns fastest
			local u = i / RINGS
			local r = u <= 0.75 and 1.12 * (u / 0.75) ^ 0.85 or 1.12 + (u - 0.75) / 0.25 * (OUT - 1.12)
			local edge = i == RINGS
			map[i] = {}
			for j = 0, SEG - 1 do
				local a = j / SEG * math.pi * 2
				-- the bowl and lip wander in and out with angle; the outer edge stays round to melt into the ground
				local rr = edge and r or r * (1 + wob(hr, a) * (1 - smooth(1.3, OUT, r)))
				local lip = LIP * (1 + wob(hh, a, 1.3))
				local h = profile(r, lip)
				-- lumps and clods: in the bowl and along the lip
				if not edge then
					h += rng:NextNumber(-0.012, 0.012) * (1 - smooth(1.2, OUT, r))
					if r > 0.85 and r < 1.2 then h += rng:NextNumber(0, 0.045) end
				end
				-- (outside the cut square everything must stay above ground, or the slab would cover it)
				if r >= CM.HOLE then h = math.max(h, 0.006) end
				if edge then h = 0.004 end
				idx += 1
				addV(idx, Vector3.new(math.cos(a) * rr, h, math.sin(a) * rr), colourAt(r + rng:NextNumber(-0.06, 0.06)))
				map[i][j] = idx
			end
		end
		local tris = {}
		local function tri(a, b, c) table.insert(tris, { a, b, c }) end
		for j = 0, SEG - 1 do tri(0, map[1][(j + 1) % SEG], map[1][j]) end
		for i = 1, RINGS - 1 do
			for j = 0, SEG - 1 do
				local j2 = (j + 1) % SEG
				local a, b, c, d = map[i][j], map[i][j2], map[i + 1][j], map[i + 1][j2]
				tri(a, b, d); tri(a, d, c)
			end
		end
		-- smooth normals: area-weighted face normals summed at each vertex
		local acc = {}
		for _, t in tris do
			local p1, p2, p3 = pos[t[1]], pos[t[2]], pos[t[3]]
			local n = (p2 - p1):Cross(p3 - p1)
			if n.Y < 0 then n = -n end
			for _, v in t do acc[v] = (acc[v] or Vector3.zero) + n end
		end
		local nid = {}
		for i, n in acc do nid[i] = em:AddNormal(n.Magnitude > 0 and n.Unit or Vector3.yAxis) end
		for _, t in tris do
			local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
			em:SetFaceNormals(f, { nid[t[1]], nid[t[2]], nid[t[3]] })
			em:SetFaceColors(f, { cid[t[1]], cid[t[2]], cid[t[3]] })
			em:SetFaceUVs(f, { uvid[t[1]], uvid[t[2]], uvid[t[3]] })
		end
		-- (baked: the shape is fixed from here, so the editable copy and its share of the budget go at once. If
		--  baking fails for some other reason, at most 2 shapes may keep their editable, as before)
		local okC, res, dmc = pcall(function() return AssetService:CreateDataModelContentAsync(Content.fromObject(em)) end)
		local content, kept
		if okC and res == Enum.CreateContentResult.Success then
			content = dmc
		elseif okC and res == Enum.CreateContentResult.StorageLimitExceeded then
			error("budget", 0)
		elseif CM.Stats.Kept < 2 then
			CM.Stats.Kept += 1
			content, kept = Content.fromObject(em), true
		else
			error("content: " .. tostring(res), 0)
		end
		local part = AssetService:CreateMeshPartAsync(content)
		if kept then em = nil end    -- (kept: this one stays editable, so it isn't destroyed below)
		part.Anchored = true; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
		part.CastShadow = false
		part.Material = snow and Enum.Material.Snow or Enum.Material.Ground
		part.Color = Color3.new(1, 1, 1)
		part.Name = "CraterMesh"
		-- true size (radius 1), and where its centre sits relative to the ground point
		part.Size = hi - lo
		return part, (lo.Y + hi.Y) / 2
	end)
	if em then pcall(em.Destroy, em) end
	if not ok then return nil, nil, tostring(mp) end
	return mp, cy
end

function CM.Build(variant, ground, soil, snow)
	snow = snow == true
	local k = variant .. "|" .. key(ground) .. "|" .. key(soil) .. (snow and "s" or "")
	-- (the same shape already being made for another crater: wait for it rather than make it twice)
	local t0 = os.clock()
	while building[k] and not cache[k] and os.clock() - t0 < 4 do task.wait() end
	local hit = cache[k]
	if hit then
		hit.T = os.clock(); CM.Stats.Reused += 1
		return hit.P:Clone(), hit.CY
	end
	-- (no new shape could be made a moment ago: don't try again on every shell for a minute)
	if CM.DownUntil and os.clock() < CM.DownUntil then return standIn(variant, ground, soil, snow) end
	building[k] = true
	local mp, cy, err = make(variant, ground, soil, snow)
	building[k] = nil
	if not mp then
		CM.Stats.Failed += 1
		if err == "budget" then
			if not CM.BudgetWarned then CM.BudgetWarned = true; warn("[Crater] editable-mesh budget full for a moment: new craters reuse the nearest shape") end
		elseif not CM.Warned then CM.Warned = true; warn("[Crater] mesh: " .. tostring(err)) end
		CM.DownUntil = os.clock() + 60
		return standIn(variant, ground, soil, snow)
	end
	CM.Stats.Made += 1
	if count >= MAX_SHAPES then
		local oldK, oldT = nil, math.huge
		for kk, e in cache do if e.T < oldT then oldK, oldT = kk, e.T end end
		if oldK then cache[oldK].P:Destroy(); cache[oldK] = nil; count -= 1; CM.Stats.Dropped += 1 end
	end
	cache[k] = { P = mp, CY = cy, V = variant, G = ground, S = soil, Snow = snow, T = os.clock() }
	count += 1
	return mp:Clone(), cy
end
CM.Shapes = function() return count end

-- ===================== v2 =====================
local MESH_D = 0.65               -- mesh depth in R: about a real crater's D / R, so scaling Y stays near 1 (normals)
local SKIRT = 0.55                -- the skirt drops this far (in mesh units) below the ground at the spoil edge
local LODS = { Near = { 26, 60 }, Far = { 10, 24 } }
CM.MESH_D = MESH_D
local v2 = {}                     -- key -> { P, CY } | false (failed)
local v2building = {}
local STUCK = 60                  -- (CM.Get) a turn at the shape queue held this long is a hung call: the next may go
-- (counters, Coder, 13 Dec 2026) Budget: refused CreateEditableMesh calls and contents refused for storage (each
-- refusal is one engine "Failed to create empty EditableMesh" line); Skipped: callers that took another shape without
-- trying (the budget failed under 30 s ago, or the shape failed for good); WaitMs / WaitMaxMs: time queued for the
-- one-new-shape-at-a-time turn (CM.Making)
CM.Stats2 = { Made = 0, Reused = 0, Failed = 0, Tris = 0, Budget = 0, Skipped = 0, WaitMs = 0, WaitMaxMs = 0 }

-- (crater look pass, VFX Artist, 11 Dec 2026) Colour and light so a crater reads as a hole with thrown-up earth
-- from a player's or a tank's eye height, not a flat dark splat. Same rings, segments and triangles as v2.
-- - Shading baked into the vertex colours that holds from any side (the crater's yaw is random): the bowl darkens
--   with depth (cavity), the wall just under the crest is in the lip's shade (the dark band between the near and
--   the far crest that says "hole" at a low angle), the crest and the tops of clods are lighter (they catch the
--   sky), hollows a little darker (curvature against the four neighbours).
-- - The lip: moist, clumpy fresh earth, lumps a third of R across (coherent noise, not per-vertex spikes),
--   and drying to a paler crust on the crest and the clod tops. The spoil dries lighter and greyer as it thins
--   outwards (pal.Dry); between the rays of spoil the ground is scorched.
-- - The shape is CS.profile itself (the server's tank ride uses it too), with only zero-mean wobble and lumps
--   on it: what the player sees is what the hull rides. The rim's outer slope reaches the old ground at
--   CS.RIM_OUT (1.45 R), and the mesh's ragged edge never comes in further than that.
-- - The edge: short fingers of thrown soil all round, the ground showing through in specks, then fully the
--   ground's own colour on the last ring. tight = the ground is another material (grass): the fade is kept to the
--   finger tips, as a Ground-material sheet tinted green never matches real grass. Not tight (earth road, mud):
--   the fade is wide.
-- - Normals: from the visible surface only. The skirt's vertical walls used to be averaged into the edge ring, so
--   the edge's normals leaned sideways and it lit differently from the ground beside it. The outer spoil now turns
--   to straight up as it reaches the edge, like the ground it meets.
-- - deep (bombs, R >= CS.DEEP_R, only where the palette has a Sub): the wall cuts through the topsoil into the
--   subsoil (pal.Sub) as a band, and lumps of it lie on top of the lip (thrown out last, it lands on top).
-- CM.K: tuning knobs (nil = the defaults below), for look-development only.
CM.K = {}
-- (map conversion, 12 Dec 2026) pal.SnowCut: the snow layer shows as a white band at the top of the bowl wall
local function makeV3(variant, lod, pal, edge, deep, tight)
	local K = CM.K
	-- (a refusal may come back as nil or as an error: both are the budget, so CM.Get waits 30 s before the next try.
	--  An error used to reach CM.Get as the engine's message, not "budget": that shape was then given up for good)
	local okE, em = pcall(function() return AssetService:CreateEditableMesh() end)
	if not (okE and em) then CM.Stats2.Budget += 1; return nil, nil, "budget" end
	local ok, mp, cy = pcall(function()
		local RINGS, NSEG = LODS[lod][1], LODS[lod][2]
		local near = lod == "Near"
		local sub = deep and pal.Sub or nil
		local rng = Random.new(variant * 7919 + 13)
		local hr, hh = {}, {}
		for j = 1, 5 do
			hr[j] = { rng:NextNumber(0.012, 0.035) / j ^ 0.6, rng:NextNumber(0, 6.28) }
			hh[j] = { rng:NextNumber(0.10, 0.28) / j ^ 0.5, rng:NextNumber(0, 6.28) }
		end
		local function wob(tab, a, mul)
			local s = 0
			for j, w in tab do s += w[1] * math.sin(a * (j + 1) * (mul or 1) + w[2]) end
			return s
		end
		-- the starburst: 7-11 rays of thrown soil at random angles, and the fan pushed out along +X
		local rays = {}
		for _ = 1, rng:NextInteger(7, 11) do table.insert(rays, { rng:NextNumber(0, 6.283), rng:NextNumber(0.10, 0.24), rng:NextNumber(0.35, 0.8) }) end
		local function ray(a)
			local s = 0
			for _, r in rays do
				local d = math.abs((a - r[1] + math.pi) % (2 * math.pi) - math.pi)
				s = math.max(s, r[3] * math.exp(-(d / r[2]) ^ 2))
			end
			return s
		end
		local seed = variant * 13.37 + (deep and 7.1 or 0)
		local function nz(x, z, f) return math.noise(x * f + seed, z * f - seed, seed * 0.5) end
		local OUTR0 = CS.SPOIL
		local function outer(a)
			local fing = (K.Fing or 0.16) * math.max(0, nz(math.cos(a), math.sin(a), 3.4) + 0.12)
			-- (never inside CS.RIM_OUT, where the profile's rim reaches the old ground)
			return math.min(OUTR0, CS.RIM_OUT + 0.55 * ray(a) + 0.16 * math.max(0, math.cos(a)) + 0.05 * math.sin(a * 7 + variant) + 0.03 * math.sin(a * 13 + variant * 2) + fing)
		end
		-- pass 1: the shape. P[i][j] = { r, a, h, rr, outer, clod, x, z }
		local P = {}
		local rows = RINGS + 1          -- (+1: the skirt)
		for i = 1, rows do
			local u = math.min(i, RINGS) / RINGS
			local edgeRing, skirt = i == RINGS, i == rows
			P[i] = {}
			for j = 0, NSEG - 1 do
				local a = j / NSEG * math.pi * 2
				local oa = outer(a)
				local r = u <= 0.62 and 1.15 * (u / 0.62) ^ 0.85 or 1.15 + (u - 0.62) / 0.38 * (oa - 1.15)
				local rr = (edgeRing or skirt) and r or r * (1 + wob(hr, a) * (1 - CS.smooth(1.3, oa, r)))
				-- (the shape is CS.profile itself, which the server's tank ride uses too; every lump and wobble added
				--  here is zero-mean, so the drawn ground and the ridden ground agree - the hull dips where the bowl is)
				local lip = CS.LIP * (1 + wob(hh, a, 1.3) * (K.LipWob or 0.5))
				local h = CS.profile(r, lip)
				local x, z = math.cos(a) * rr, math.sin(a) * rr
				local n = 0
				if not edgeRing and not skirt then
					h += rng:NextNumber(-0.015, 0.015) * (1 - CS.smooth(1.2, oa, r))
					if near and r > 0.8 and r < 1.3 then
						local c = nz(x, z, 2.6) * (K.Clod1 or 0.10) + nz(x, z, 6.1) * (K.Clod2 or 0.045)
						n = c * CS.smooth(0.8, 0.95, r) * (1 - CS.smooth(1.12, 1.3, r))
						h += n
						n = math.max(n, 0)          -- (for the colour: the clod tops)
					end
				end
				-- outside the cut square everything stays above ground (or the slab would cover it)
				if r >= CM.HOLE then h = math.max(h, 0.018) end
				if edgeRing then h = 0.012 end
				if skirt then h = -SKIRT end
				P[i][j] = { r, a, h, rr, oa, n, x, z }
			end
		end
		local hMin = CS.profile(0)
		-- pass 2: colour, a pure function of the shape
		local burnt, wall, fresh, clod, spoil, scorch = pal.Burnt, pal.Wall, pal.Fresh, pal.Clod, pal.Spoil, pal.Scorch
		local dry = pal.Dry or spoil:Lerp(Color3.fromRGB(196, 186, 166), 0.15)
		local function mul(c, k) return Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k)) end
		local function hAt(i, j)
			if i <= 0 then return hMin end
			return P[i][j % NSEG][3]
		end
		local function colourAt(i, j)
			local q = P[i][j]
			local r, a, h, oa, n, x, z = q[1], q[2], q[3], q[5], q[6], q[7], q[8]
			local nb = (hAt(i - 1, j) + hAt(math.min(i + 1, RINGS), j) + hAt(i, j - 1) + hAt(i, j + 1)) / 4
			local curv = math.clamp((h - nb) * (near and (K.Curv or 9) or 4), -1, 1)
			local speck = nz(x, z, K.SpeckF or 4.5)
			local col
			if r < 0.95 then
				-- the bowl: fresh-cut walls (with the subsoil band in a deep one), burnt and slumped at the floor
				local depth = math.clamp(h / hMin, 0, 1)
				col = wall
				if sub and depth > 0.38 then
					local s = CS.smooth(0.38, 0.55, depth) * (1 - CS.smooth(0.82, 0.97, depth))
					col = col:Lerp(sub, s * (0.65 + 0.35 * math.clamp(nz(x * 0.6, z * 3, 2.2) + 0.5, 0, 1)))
				end
				col = col:Lerp(burnt, CS.smooth(0.72, 1.0, depth) * 0.85)
				col = mul(col, (1 - (K.Cav or 0.5) * depth ^ 1.1) * (1 - (K.Under or 0.22) * CS.smooth(0.55, 0.8, r) * (1 - CS.smooth(0.88, 0.95, r))))
				-- (snow fronts, map conversion 12 Dec 2026: the snow layer cut through at the top of the wall, a ragged
				--  white band in the lip's shade over the earth below; the floor stays earth - never a white disc)
				if pal.SnowCut then
					local band = CS.smooth(0.7, 0.8, r) * (1 - CS.smooth(0.88, 0.94, r)) * math.clamp(0.75 + nz(x * 1.7, z * 1.7, 3.1) * 0.8, 0, 1)
					col = col:Lerp(mul(edge, 0.8), band * 0.8)
				end
				col = col:Lerp(fresh, CS.smooth(0.88, 0.95, r) * 0.55)
			elseif r < 1.18 then
				-- the lip: fresh clumpy earth
				col = fresh:Lerp(clod, math.clamp(speck * 0.9 + 0.2, 0, 0.7))
				if sub then col = col:Lerp(sub, math.clamp((speck - 0.05) * 2.2, 0, 0.75) * CS.smooth(0.9, 1.02, r)) end
				col = col:Lerp(spoil, CS.smooth(1.02, 1.18, r) * 0.6)
				-- the crest and the clod tops dry first in the sun and wind: a paler crust on the dark fresh earth
				col = col:Lerp(dry, math.clamp(math.max(curv, 0) * (K.CrestDry or 0.5) + n * (K.ClodDry or 4), 0, K.DryMax or 0.6))
			else
				-- the spoil drying as it thins; scorch between the rays; the ground showing through, then the ground
				local f = math.clamp((r - 1.18) / math.max(oa - 1.18, 0.05), 0, 1)
				local ry = ray(a)
				col = spoil:Lerp(dry, CS.smooth(0.0, 0.75, f) * (0.85 - 0.35 * ry))
				local sc = (1 - ry * 1.3) * (1 - CS.smooth(0.3, 0.9, f))
				if sc > 0 then col = col:Lerp(scorch, math.clamp(sc, 0, 1) * 0.55) end
				local g = CS.smooth(tight and 0.7 or 0.35, 1.0, f + speck * (K.SpeckA or 0.45))
				col = col:Lerp(edge, math.clamp(g, 0, 1))
				if f > 0.97 then col = edge end
			end
			-- light: crests and clod tops lighter, hollows darker (not on the outer rings: they meet the ground)
			local fade = 1 - CS.smooth(1.3, oa * 0.92, r)
			return mul(col, 1 + (curv > 0 and (K.Hi or 0.75) or (K.Lo or 0.30)) * curv * fade + n * (K.ClodHi or 2.6) * fade)
		end
		local pos, vid, cid = {}, {}, {}
		local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
		local function addV(idx, p, col)
			pos[idx] = p
			lo = lo:Min(p); hi = hi:Max(p)
			vid[idx] = em:AddVertex(p)
			cid[idx] = em:AddColor(col, 1)
		end
		addV(0, Vector3.new(0, hMin * MESH_D, 0), mul(burnt:Lerp(wall, sub and 0.25 or 0), 0.58))
		local map, idx, ringOf = {}, 0, {}
		for i = 1, rows do
			map[i] = {}
			for j = 0, NSEG - 1 do
				local q = P[i][j]
				idx += 1
				addV(idx, Vector3.new(q[7], q[3] * MESH_D, q[8]), i == rows and edge or colourAt(i, j))
				map[i][j] = idx
				ringOf[idx] = i
			end
		end
		local tris, skirtTri = {}, {}
		local function tri(a, b, c, sk) table.insert(tris, { a, b, c }); if sk then skirtTri[#tris] = true end end
		for j = 0, NSEG - 1 do tri(0, map[1][(j + 1) % NSEG], map[1][j]) end
		for i = 1, rows - 1 do
			for j = 0, NSEG - 1 do
				local j2 = (j + 1) % NSEG
				local a, b, c, d = map[i][j], map[i][j2], map[i + 1][j], map[i + 1][j2]
				local sk = i + 1 == rows
				tri(a, b, d, sk); tri(a, d, c, sk)
			end
		end
		local acc = {}
		for k, t in tris do
			if not skirtTri[k] then
				local p1, p2, p3 = pos[t[1]], pos[t[2]], pos[t[3]]
				local nn = (p2 - p1):Cross(p3 - p1)
				if nn.Y < 0 and math.abs(nn.Y) > 0.05 * nn.Magnitude then nn = -nn end
				for _, v in t do acc[v] = (acc[v] or Vector3.zero) + nn end
			end
		end
		local nid = {}
		for v = 0, idx do
			local nn = acc[v]
			nn = (nn and nn.Magnitude > 0) and nn.Unit or Vector3.yAxis
			local i = ringOf[v]
			if i then
				local q = P[i][(v - 1) % NSEG]
				local toUp = (i >= RINGS) and 1 or CS.smooth(0.55, 0.95, (q[1] - 1.18) / math.max(q[5] - 1.18, 0.05))
				if q[1] < 1.18 then toUp = 0 end
				nn = nn:Lerp(Vector3.yAxis, toUp)
				nn = nn.Magnitude > 0 and nn.Unit or Vector3.yAxis
			end
			nid[v] = em:AddNormal(nn)
		end
		for _, t in tris do
			local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
			em:SetFaceNormals(f, { nid[t[1]], nid[t[2]], nid[t[3]] })
			em:SetFaceColors(f, { cid[t[1]], cid[t[2]], cid[t[3]] })
		end
		CM.Stats2.Tris += #tris
		local okC, res, dmc = pcall(function() return AssetService:CreateDataModelContentAsync(Content.fromObject(em)) end)
		if not (okC and res == Enum.CreateContentResult.Success) then
			if okC and res == Enum.CreateContentResult.StorageLimitExceeded then CM.Stats2.Budget += 1 end
			error((okC and res == Enum.CreateContentResult.StorageLimitExceeded) and "budget" or ("content: " .. tostring(res)), 0)
		end
		local part = AssetService:CreateMeshPartAsync(dmc, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
		part.Anchored = true; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
		part.CastShadow = false
		-- (a palette's Mat names the material: Tarawa's coral sand is Sand, 13 Dec 2026; the Ground texture greyed it)
		part.Material = pal.Mat and Enum.Material[pal.Mat] or (pal.Snow and Enum.Material.Snow or Enum.Material.Ground)
		part.Color = Color3.new(1, 1, 1)
		part.Name = "CraterMesh"
		part.Size = hi - lo
		return part, (lo.Y + hi.Y) / 2
	end)
	pcall(em.Destroy, em)
	if not ok then return nil, nil, tostring(mp) end
	return mp, cy
end
CM.MakeV3 = makeV3

-- one crater mesh of this shape, level and front (the 12 shapes of a front are made the first time each is asked for)
-- opts (crater look pass, 11 Dec 2026; optional): { Deep = true } a bomb-sized crater (R >= CS.DEEP_R): on a front
-- whose palette has a Sub(soil), one of 3 deep shapes (+6 meshes a front at most); { Tight = true } the ground is
-- another material than the crater's (grass): the fade into its colour is kept to the edge's finger tips
function CM.Get(variant, lod, front, edge, opts)
	local pal, palName = CS.PaletteFor(front)
	edge = edge or Color3.fromRGB(92, 110, 64)
	variant = ((variant or 1) - 1) % 6 + 1
	lod = LODS[lod] and lod or "Near"
	local deep = opts and opts.Deep and pal.Sub ~= nil or false
	local tight = opts and opts.Tight and true or false
	if deep then variant = (variant - 1) % 3 + 1 end
	local k = palName .. "|" .. key(edge) .. "|" .. variant .. "|" .. lod .. (deep and "|d" or "") .. (tight and "|t" or "")
	local t0 = os.clock()
	while v2building[k] and v2[k] == nil and os.clock() - t0 < 5 do task.wait() end
	local e = v2[k]
	if e then CM.Stats2.Reused += 1; return e.P:Clone(), e.CY end
	local function down() return CM.DownUntil and os.clock() < CM.DownUntil end
	if e == nil and not down() then
		v2building[k] = true
		-- (one new shape at a time: a front's map craters all arrive at once, and thirty shapes made together
		--  filled the editable-mesh budget while the road ribbons were baking - Play on Kursk, 11 Dec 2026)
		-- (queue fix, Coder, 13 Dec 2026, Performance fix 2: a caller no longer gives up waiting after 10 s, which let a
		--  long queue run side by side; and once it has its turn it looks again: the caller before it may have made
		--  this shape, or the budget may have failed meanwhile (DownUntil). Every caller waiting in the queue used to
		--  call CreateEditableMesh after a budget failure, each one more engine "Failed to create" line.
		--  CM.Making holds the time the turn was taken: a turn held over STUCK s is a hung async call, not a queue.)
		local tw = os.clock()
		while CM.Making and os.clock() - CM.Making < STUCK do task.wait() end
		local waited = (os.clock() - tw) * 1000
		CM.Stats2.WaitMs += waited; CM.Stats2.WaitMaxMs = math.max(CM.Stats2.WaitMaxMs, waited)
		e = v2[k]
		if e == nil and not down() then
			CM.Making = os.clock()
			local okM, mp, cy, err = pcall(makeV3, variant, lod, pal, edge, deep, tight)
			CM.Making = nil
			if not okM then mp, cy, err = nil, nil, tostring(mp) end
			v2building[k] = nil
			if mp then
				CM.Stats2.Made += 1
				v2[k] = { P = mp, CY = cy }
				return mp:Clone(), cy
			end
			CM.Stats2.Failed += 1
			if err == "budget" then
				if not CM.BudgetWarned then CM.BudgetWarned = true; warn("[Crater] editable-mesh budget full for a moment: new craters reuse another shape") end
				CM.DownUntil = os.clock() + 30
			else
				if not CM.Warned then CM.Warned = true; warn("[Crater] mesh: " .. tostring(err)) end
				v2[k] = false
			end
		else
			v2building[k] = nil
			if e then CM.Stats2.Reused += 1; return e.P:Clone(), e.CY end
			CM.Stats2.Skipped += 1
		end
	else
		CM.Stats2.Skipped += 1
	end
	-- no new shape now: any shape of this front and level already made, then any level
	for _, want in { lod, lod == "Near" and "Far" or "Near" } do
		for _, fl in { (deep and "|d" or "") .. (tight and "|t" or ""), (tight and "|t" or ""), "" } do
			for v = 1, 6 do
				local o = v2[palName .. "|" .. key(edge) .. "|" .. v .. "|" .. want .. fl]
				if o then CM.Stats2.Reused += 1; return o.P:Clone(), o.CY end
			end
		end
	end
	return nil
end
-- (v1 callers: same look as v2 on the default palette)
local buildV1 = CM.Build
CM.BuildV1 = buildV1
return CM

--[[
	CraterMesh — smooth, high-detail crater meshes (client side, AssetService EditableMesh)
	A real crater: a bowl dug below ground level (the ground is cut away over it - GroundCut), its walls
	curving up to a lip of thrown-up earth heaped just above the ground, which runs out in an apron of scattered
	soil and blast-scorch into the surrounding ground. Coloured by vertex: burnt black floor, dark soil walls,
	fresh earth on the lip, scorched ground, then the ground's own colour at the edge.

	CM.Build(variant, groundColor, soilColor, snow) -> MeshPart, centreY
	  unit size (radius 1): scale Size by R; its centre sits centreY * R above the ground point
	CM.HOLE = 0.8   half-width of the square to cut out of the ground (in R): everything inside it is below or
	                at the lip, everything outside it is at or above ground level
]]
local AssetService = game:GetService("AssetService")
local CM = {}
local cache = {}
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

local function key(c) return string.format("%d_%d_%d", c.R * 32, c.G * 32, c.B * 32) end

function CM.Build(variant, ground, soil, snow)
	local k = variant .. "|" .. key(ground) .. "|" .. key(soil) .. (snow and "s" or "")
	local hit = cache[k]
	if hit == false then return nil end
	-- (the device's mesh memory is full: no new crater shapes for a while - the craters fall back to their
	--  simple form - instead of failing, and warning, on every shell)
	if not hit and CM.DownUntil and os.clock() < CM.DownUntil then return nil end
	if hit then return hit.P:Clone(), hit.CY end
	local ok, mp, cy = pcall(function()
		local rng = Random.new(variant * 7919 + 13)
		local em = AssetService:CreateEditableMesh()
		if not em then error("budget", 0) end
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
		local part = AssetService:CreateMeshPartAsync(Content.fromObject(em))
		part.Anchored = true; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
		part.CastShadow = false
		part.Material = snow and Enum.Material.Snow or Enum.Material.Ground
		part.Color = Color3.new(1, 1, 1)
		part.Name = "CraterMesh"
		-- true size (radius 1), and where its centre sits relative to the ground point
		part.Size = hi - lo
		return part, (lo.Y + hi.Y) / 2
	end)
	if not ok then
		if not CM.Warned and tostring(mp) ~= "budget" then CM.Warned = true; warn("[Crater] mesh: " .. tostring(mp)) end
		CM.DownUntil = os.clock() + 60
		return nil
	end
	cache[k] = { P = mp, CY = cy }
	return mp:Clone(), cy
end
return CM

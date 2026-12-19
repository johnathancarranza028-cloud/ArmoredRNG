--[[
	GearScan (dev tool) - finds the running gear baked into a tank model's meshes, so it can be rebuilt as real,
	separate wheels that spin and ride on their suspension.
	Scan(template) -> { Sides = { [sx] = { Wheels = { {Z, Y, R, Kind}, ... }, Gear = {parts}, Inner, Outer } } }
	Works on a clone placed out of the way: rays from the side over the area inside the track, against the low
	side pieces that carry the wheels; a distance transform of what they hit gives each wheel's centre and size.
]]
local G = {}
local function ext(rc, p)
	local R = rc:ToObjectSpace(p.CFrame).Rotation; local s = p.Size
	return Vector3.new(
		math.abs(R.RightVector.X) * s.X + math.abs(R.UpVector.X) * s.Y + math.abs(R.LookVector.X) * s.Z,
		math.abs(R.RightVector.Y) * s.X + math.abs(R.UpVector.Y) * s.Y + math.abs(R.LookVector.Y) * s.Z,
		math.abs(R.RightVector.Z) * s.X + math.abs(R.UpVector.Z) * s.Y + math.abs(R.LookVector.Z) * s.Z)
end
G.Ext = ext
local function profileOf(t)
	local T, B = {}, {}
	for _, v in t:GetAttribute("ProfTop"):split(",") do table.insert(T, tonumber(v)) end
	for _, v in t:GetAttribute("ProfBot"):split(",") do table.insert(B, tonumber(v)) end
	return { Z0 = t:GetAttribute("ProfZ0"), Step = t:GetAttribute("ProfStep"), Top = T, Bot = B, X = t:GetAttribute("ProfX"), W = t:GetAttribute("ProfW") }
end
G.Profile = profileOf

-- m: a clone in workspace. opts.Parts: restrict the rays to these parts (default: every visible non-turret part)
function G.ScanSide(m, track, opts)
	opts = opts or {}
	local root = m.Root
	local rc = root.CFrame
	local pr = profileOf(track)
	local sx = pr.X < 0 and -1 or 1
	local n = #pr.Top
	local z0, z1 = pr.Z0, pr.Z0 + (n - 1) * pr.Step
	local ylo, yhi = math.huge, -math.huge
	for i = 1, n do ylo = math.min(ylo, pr.Bot[i]); yhi = math.max(yhi, pr.Top[i]) end
	local inner, outer = math.abs(pr.X) - pr.W / 2, math.abs(pr.X) + pr.W / 2
	local parts = opts.Parts
	if not parts then
		parts = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 0.9 and p.Name ~= "Track" and p ~= root and not p:FindFirstAncestor("Turret") then table.insert(parts, p) end
		end
	end
	for _, p in parts do p.CanQuery = true end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
	local h = opts.Step or 0.035
	local NZ = math.floor((z1 - z0) / h) + 1
	local NY = math.floor((yhi - ylo) / h) + 1
	local mask, depth, who = {}, {}, {}
	local x0 = sx * (outer + 1.5)
	local len = outer + 1.5 - (inner - (opts.Behind or 0.25))
	for iz = 0, NZ - 1 do
		local z = z0 + iz * h
		for iy = 0, NY - 1 do
			local y = ylo + iy * h
			local hit = workspace:Raycast(rc:PointToWorldSpace(Vector3.new(x0, y, z)), rc.RightVector * (-sx * len), rp)
			local k = iz * NY + iy
			if hit then
				local ax = math.abs(rc:PointToObjectSpace(hit.Position).X)
				mask[k] = true; depth[k] = ax; who[k] = hit.Instance
			end
		end
	end
	return { Mask = mask, Depth = depth, Who = who, NZ = NZ, NY = NY, H = h, Z0 = z0, Y0 = ylo, Prof = pr, Sx = sx, Inner = inner, Outer = outer }
end

-- chamfer distance transform of a mask (in cells)
function G.DT(sc, keep)
	local NZ, NY = sc.NZ, sc.NY
	local D = {}
	local INF = 1e9
	for iz = 0, NZ - 1 do for iy = 0, NY - 1 do local k = iz * NY + iy; D[k] = keep(k) and INF or 0 end end
	local a, b = 1, 1.4142
	local function g(iz, iy) if iz < 0 or iy < 0 or iz >= NZ or iy >= NY then return 0 end return D[iz * NY + iy] end
	for iz = 0, NZ - 1 do for iy = 0, NY - 1 do
		local k = iz * NY + iy
		if D[k] > 0 then D[k] = math.min(D[k], g(iz - 1, iy) + a, g(iz, iy - 1) + a, g(iz - 1, iy - 1) + b, g(iz - 1, iy + 1) + b) end
	end end
	for iz = NZ - 1, 0, -1 do for iy = NY - 1, 0, -1 do
		local k = iz * NY + iy
		if D[k] > 0 then D[k] = math.min(D[k], g(iz + 1, iy) + a, g(iz, iy + 1) + a, g(iz + 1, iy + 1) + b, g(iz + 1, iy - 1) + b) end
	end end
	return D
end

-- circles from the distance transform: biggest first, each suppressing the cells near its centre
function G.Circles(sc, D, minR)
	local list = {}
	for k, d in D do if d * sc.H >= minR then table.insert(list, { k, d }) end end
	table.sort(list, function(p, q) return p[2] > q[2] end)
	local out = {}
	for _, e in list do
		local k, d = e[1], e[2]
		local iz, iy = k // sc.NY, k % sc.NY
		local z, y, r = sc.Z0 + iz * sc.H, sc.Y0 + iy * sc.H, d * sc.H
		local ok = true
		for _, c in out do
			local dd = math.sqrt((c.Z - z) ^ 2 + (c.Y - y) ^ 2)
			if dd < math.max(c.R, r) * 0.9 then ok = false break end
		end
		if ok then table.insert(out, { Z = z, Y = y, R = r }) end
	end
	return out
end-- the profile's bottom / top edge at z (linear between samples)
local function edge(pr, arr, z)
	local f = (z - pr.Z0) / pr.Step + 1
	local i = math.clamp(math.floor(f), 1, #arr)
	local j = math.min(i + 1, #arr)
	local t = math.clamp(f - i, 0, 1)
	return arr[i] + (arr[j] - arr[i]) * t
end
G.Edge = edge
-- pick a non-overlapping row along z (most members, then biggest total size)
local function row(cands, gapK)
	table.sort(cands, function(a, b) return a.Z < b.Z end)
	local n = #cands
	local best = {}
	for i = 1, n do
		local c = cands[i]
		local bc, bs, bp = 1, c.R, nil
		for j = 1, i - 1 do
			local p = cands[j]
			if c.Z - p.Z >= gapK * math.max(c.R, p.R) then
				local cnt, sc = best[j].C + 1, best[j].S + c.R
				if cnt > bc or (cnt == bc and sc > bs) then bc, bs, bp = cnt, sc, j end
			end
		end
		best[i] = { C = bc, S = bs, P = bp }
	end
	local bi
	for i = 1, n do if not bi or best[i].C > best[bi].C or (best[i].C == best[bi].C and best[i].S > best[bi].S) then bi = i end end
	local out = {}
	while bi do table.insert(out, 1, cands[bi]); bi = best[bi].P end
	return out
end
G.Row = row
-- the whole side: wheels with their kinds (from the circles of what the rays hit)
function G.Analyse(sc, opts)
	opts = opts or {}
	local pr = sc.Prof
	local NY, H = sc.NY, sc.H
	local D = G.DT(sc, function(k) return sc.Mask[k] end)
	local C = G.Circles(sc, D, 0.06)
	local L = (#pr.Top - 1) * pr.Step
	-- road wheels: the big circles whose bottoms are all down on the same line (the track's bottom run)
	local minB = math.huge
	for _, c in C do if c.R > (opts.MinRoad or 0.2) then minB = math.min(minB, c.Y - c.R) end end
	local road = {}
	for _, c in C do
		if c.R > (opts.MinRoad or 0.2) * 0.7 and (c.Y - c.R) < minB + (opts.BotTol or 0.12) then table.insert(road, c) end
	end
	road = row(road, opts.Gap or 1.7)
	local rs = {}
	for _, c in road do table.insert(rs, c.R) end
	table.sort(rs)
	local med = rs[math.ceil(#rs / 2)] or 0.3
	local used = {}
	for _, c in road do
		used[c] = true; c.Kind = "Road"
		if math.abs(c.R - med) > med * 0.15 then c.Y = c.Y - c.R + med; c.R = med end
	end
	local roadTop, rz0, rz1 = -math.huge, math.huge, -math.huge
	for _, c in road do roadTop = math.max(roadTop, c.Y + c.R); rz0 = math.min(rz0, c.Z - c.R); rz1 = math.max(rz1, c.Z + c.R) end
	-- sprocket / idler: the biggest circle beyond the road wheels at each end, clear of the ground
	local ends = {}
	for _, side in { -1, 1 } do
		local best
		for _, c in C do
			local beyond = (side < 0 and c.Z < rz0 + c.R * 0.5) or (side > 0 and c.Z > rz1 - c.R * 0.5)
			if not used[c] and beyond and c.R > 0.12 and (c.Y - c.R) > minB + 0.04 then
				if not best or c.R > best.R then best = c end
			end
		end
		if best then used[best] = true; best.Kind = (side < 0) and "Front" or "Rear"; table.insert(ends, best) end
	end
	-- return rollers: small circles up under the top run (their tops just under it), between the ends
	local rolls = {}
	for _, c in C do
		if not used[c] and c.R >= 0.09 and c.R < med * 0.75 and c.Z > rz0 and c.Z < rz1 and (c.Y - c.R) > roadTop + 0.04 then
			local T = edge(pr, pr.Top, c.Z) - 0.12
			if math.abs((c.Y + c.R) - T) < 0.16 then table.insert(rolls, c) end
		end
	end
	rolls = row(rolls, 3.2)
	for _, c in rolls do c.Kind = "Roller"; c.Y = edge(pr, pr.Top, c.Z) - 0.12 - c.R end
	-- an end the scan couldn't separate from its track: from the shape of the track round it
	local have = {}
	for _, c in ends do have[c.Kind] = true end
	for _, side in { -1, 1 } do
		local kind = side < 0 and "Front" or "Rear"
		if not have[kind] then
			local zEnd = side < 0 and pr.Z0 or (pr.Z0 + L)
			local zs = zEnd - side * L * 0.07
			local h = edge(pr, pr.Top, zs) - edge(pr, pr.Bot, zs)
			local r = math.max(0.15, h / 2 - 0.12)
			local cz = zEnd - side * (r + 0.12)
			local cy = (edge(pr, pr.Top, cz) + edge(pr, pr.Bot, cz)) / 2
			table.insert(ends, { Z = cz, Y = cy, R = r, Kind = kind, Guess = true })
		end
	end
	return { Road = road, Ends = ends, Rollers = rolls, Med = med, MinB = minB }
end
local W = require(game.ServerStorage.Combat.WheelRig)
-- which parts carry this side's running gear: low narrow side pieces (hidden when ours are built), or failing
-- those the track meshes the profile tagged (the chain hides those anyway)
function G.GearParts(m, track)
	local root = m.Root
	local rc = root.CFrame
	local pr = profileOf(track)
	local sx = pr.X < 0 and -1 or 1
	local L = (#pr.Top - 1) * pr.Step
	local botY = math.huge
	for i = 1, #pr.Bot do botY = math.min(botY, pr.Bot[i]) end
	local side, tm, both = {}, {}, {}
	local midTop = pr.Top[math.floor(#pr.Top / 2)]
	local outer = math.abs(pr.X) + pr.W / 2
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.9 and p.Name ~= "Track" and p ~= root and not p:FindFirstAncestor("Turret") and not p:FindFirstAncestor("Gun") then
			local c = rc:PointToObjectSpace(p.Position)
			local e = ext(rc, p)
			if p:GetAttribute("TrackMesh") then
				if (c.X - e.X / 2) * sx < math.abs(pr.X) + pr.W / 2 and e.Z > L * 0.4 and (e.X > pr.W * 3 or math.sign(c.X) == sx) then table.insert(tm, p) end
			elseif c.X - e.X / 2 < -0.5 and c.X + e.X / 2 > 0.5 and e.X > outer * 1.6 and e.X < outer * 2.3 and (c.Y - e.Y / 2) < botY + 0.55
				and (c.Y + e.Y / 2) < midTop + 0.25 and e.Z > L * 0.15 then
				-- (one mesh carrying both sides' wheels, as on the M4A1: low, as wide as the tracks, no taller than the
				--  track's top run. Bug Audit A1, Dec 2026.)
				table.insert(both, p)
			elseif e.X <= pr.W * 1.8 and (c.X * sx - e.X / 2) > 0.15 and (c.Y - e.Y / 2) < botY + 0.45 and e.Z > L * 0.4 and e.Y < (pr.Top[math.floor(#pr.Top / 2)] - botY) * 1.6 then
				table.insert(side, p)
			end
		end
	end
	if #side > 0 then return side, side, "side" end
	if #both > 0 then return both, both, "both" end
	if #tm > 0 then return tm, {}, "tm" end
	return nil
end
-- the whole tank: scan both sides; returns { [track] = { Spec, Hide, Info } } (nothing written)
function G.Run(template)
	local root = template:FindFirstChild("Root")
	if not root then return nil, "no root" end
	local ok, wl = pcall(W.Find, template, root)
	local per = { [-1] = 0, [1] = 0 }
	if ok then for _, w in wl do per[root.CFrame:PointToObjectSpace(w.Part.Position).X < 0 and -1 or 1] += 1 end end
	local m = template:Clone(); m.Parent = workspace
	m:PivotTo(CFrame.new(8000, 500, 8000) * template:GetPivot().Rotation)
	local res = {}
	for _, t in m:GetChildren() do
		if t.Name == "Track" and t:GetAttribute("ProfTop") then
			local sx = t:GetAttribute("ProfX") < 0 and -1 or 1
			if per[sx] >= 3 then res[t.Name .. sx] = { Skip = "has wheels" } continue end
			local parts, hide, how = G.GearParts(m, t)
			if not parts then res[t.Name .. sx] = { Skip = "no gear parts" } continue end
			local sc = G.ScanSide(m, t, { Parts = parts })
			local a = G.Analyse(sc)
			-- the wheels' outer faces: average depth of the hits at the road wheel centres
			local ds, n = 0, 0
			for _, c in a.Road do
				local iz = math.floor((c.Z - sc.Z0) / sc.H + 0.5); local iy = math.floor((c.Y - sc.Y0) / sc.H + 0.5)
				local d = sc.Depth[iz * sc.NY + iy]
				if d then ds += d; n += 1 end
			end
			local hidePaths = {}
			for _, p in hide do table.insert(hidePaths, p:GetFullName():sub(#m:GetFullName() + 2)) end
			res[t.Name .. sx] = { A = a, How = how, Hide = hide, HideNames = hidePaths, Face = n > 0 and ds / n or nil, Sx = sx, Prof = sc.Prof }
		end
	end
	m:Destroy()
	return res
end
-- Hough search for the road wheels in a depth map (rays from just inside the track's outer edge, so skirts and
-- fenders don't block them): a wheel's rim shows as a ring of depth steps. Each road wheel sits on the track's
-- bottom run, so a wheel is just (z, r): the centre is at bottom + r. Returns peaks {Z, Y, R, S}
function G.Edges(sc)
	local NZ, NY = sc.NZ, sc.NY
	local E = {}
	for iz = 0, NZ - 2 do
		for iy = 0, NY - 2 do
			local k = iz * NY + iy
			local d = sc.Depth[k]
			local a, b = sc.Depth[k + NY], sc.Depth[k + 1]
			if d and ((a and math.abs(a - d) > 0.03) or (b and math.abs(b - d) > 0.03) or (not a) ~= (not d) or (not b) ~= (not d)) then E[k] = true end
		end
	end
	return E
end
function G.Hough(sc, E, bottomOf, rmin, rmax)
	local NY, H = sc.NY, sc.H
	local pr = sc.Prof
	local L = (#pr.Top - 1) * pr.Step
	local function has(z, y)
		local iz = math.floor((z - sc.Z0) / H + 0.5); local iy = math.floor((y - sc.Y0) / H + 0.5)
		if iz < 0 or iy < 0 or iz >= sc.NZ or iy >= NY then return false end
		for dz = -1, 1 do for dy = -1, 1 do if E[(iz + dz) * NY + iy + dy] then return true end end end
		return false
	end
	local res = {}
	local N = 28
	for r = rmin, rmax, 0.01 do
		for z = pr.Z0 + r, pr.Z0 + L - r, 0.02 do
			local cy = bottomOf(z) + r
			local cnt = 0
			for k = 0, N - 1 do
				local a = math.pi * (0.08 + 0.84 * k / (N - 1))       -- the upper arc (the bottom is in the track)
				if has(z + math.cos(a) * r, cy + math.sin(a) * r) then cnt += 1 end
			end
			table.insert(res, { Z = z, Y = cy, R = r, S = cnt / N })
		end
	end
	table.sort(res, function(a, b) return a.S > b.S end)
	return res
end
return G

--[[
	TunisiaRebuild — Tunisia (Kasserine, February 1943) as real desert country instead of a grid of grey roads.
	Keeps the gameplay skeleton: the 21 zone flags, their adjacency, the staging camp, exit gate and boundary.
	Rebuilds everything else:
	  terrain   smooth terrain with winding dirt tracks painted in, a dry wadi with fords, rocky djebels walling the
	            Kasserine pass, dune fields, shell craters, hills round the edge; dead flat round flags, tracks and houses
	  villages  whitewashed houses fronting the tracks at Sidi Bou Zid, Sbeitla, Thala, Fériana and Hadjeb el Aioun,
	            hamlets and koubbas elsewhere, Roman Sufetula (temples, colonnade, Diocletian's arch) at the ruins,
	            mud houses, garden walls and a palm grove at the oasis, a supply dump
	  cover     sandbag rifle pits and stone sangars round every flag (FirePoints), hedgehogs and wire in the pass
	  dressing  date palms, scrub, prickly-pear hedges, rocks and crags, wrecks, a telegraph line
	  bake      tank no-go volumes over buildings, the minimap building list
	R.Run() -> summary (yields; run it in a task.spawn and watch workspace.Areas.Tunisia's "Rebuild" attribute)
]]
local R = {}
local Tools = script.Parent
local Arch = require(Tools.Architect)
local AD = require(Tools.AreaDressing)
local B = require(Tools.AreaBuilder)
local P = AD.P

local ID = "Tunisia"
local O = Vector3.new(2400, 0, 0)
local GY, CELL = 4, 4
local M = Enum.Material
local X0, X1, Z0, Z1 = -248, 248, -300, 112
local NX, NZ = (X1 - X0) / CELL, (Z1 - Z0) / CELL
local YB = -8
local TOFF = 2      -- smooth terrain draws a full-voxel surface 2 studs above the voxel top: shift so flat ground sits at y = 4
local MAT = { Road = M.Limestone, Wadi = M.Salt, Rock = M.Sandstone, Sand = M.Sand }
local TCOL = {
	[M.Limestone] = Color3.fromRGB(146, 112, 76),   -- packed dirt tracks
	[M.Salt] = Color3.fromRGB(160, 146, 120),        -- wadi gravel
	[M.Sandstone] = Color3.fromRGB(172, 132, 92),    -- djebel rock
}

local function V2(x, z) return Vector2.new(x, z) end
local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
local function segD(p, a, b)
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (p - (a + ab * t)).Magnitude, t
end
local function cx(i) return X0 + (i - 0.5) * CELL end
local function cz(k) return Z0 + (k - 0.5) * CELL end

-- ---------- the plan ----------
local function zonesLocal()
	local src = game.ReplicatedStorage.Squads.Maps[ID]
	local cl = src:Clone(); cl.Parent = game.ServerStorage
	local data = require(cl)
	cl:Destroy()
	local Z = {}
	for i, z in data.Zones do Z[i] = V2(z.x - O.X, z.z) end
	return Z
end

-- dirt tracks: control points (local x, z) and width
local ROADS = {
	{ w = 12, main = true, pts = { { 0, 116 }, { 0, 92 }, { 0, 70 }, { -5, 40 }, { 0, 8 }, { 7, -28 }, { 2, -62 }, { 0, -96 }, { -7, -132 }, { 0, -168 }, { 6, -212 }, { 0, -258 }, { 0, -304 } } },
	{ w = 10, pts = { { 0, 70 }, { -28, 60 }, { -58, 44 }, { -96, 30 }, { -134, 24 }, { -170, 30 }, { -206, 36 }, { -240, 46 } } },
	{ w = 10, pts = { { 0, 70 }, { 28, 58 }, { 58, 44 }, { 96, 30 }, { 134, 24 }, { 170, 28 }, { 206, 36 }, { 240, 48 } } },
	{ w = 9, pts = { { 0, 8 }, { -32, -6 }, { -62, -30 }, { -50, -52 }, { -30, -68 }, { -12, -84 }, { 0, -96 } } },
	{ w = 9, pts = { { 0, 8 }, { 33, -8 }, { 62, -30 }, { 48, -50 }, { 30, -68 }, { 13, -85 }, { 0, -96 } } },
	{ w = 9, pts = { { -134, 24 }, { -142, -18 }, { -122, -70 }, { -128, -150 }, { -118, -205 }, { -112, -254 } } },
	{ w = 9, pts = { { 134, 24 }, { 140, -16 }, { 124, -74 }, { 128, -150 }, { 120, -206 }, { 112, -254 } } },
	{ w = 8, pts = { { -206, 36 }, { -216, -40 }, { -206, -128 }, { -162, -162 }, { -142, -212 }, { -112, -254 } } },
	{ w = 8, pts = { { 206, 36 }, { 214, -44 }, { 206, -128 }, { 164, -160 }, { 144, -212 }, { 112, -254 } } },
	{ w = 9, pts = { { 0, -168 }, { -54, -208 }, { -112, -254 } } },
	{ w = 9, pts = { { 0, -168 }, { 56, -210 }, { 112, -254 } } },
	{ w = 8, pts = { { -128, -150 }, { -64, -158 }, { 0, -168 } } },
	{ w = 8, pts = { { 128, -150 }, { 64, -160 }, { 0, -168 } } },
	{ w = 7, pts = { { -62, -30 }, { -100, -2 }, { -134, 24 } } },
	{ w = 7, pts = { { 62, -30 }, { 100, -4 }, { 134, 24 } } },
	{ w = 7, pts = { { -112, -254 }, { -60, -262 }, { 0, -258 }, { 62, -262 }, { 112, -254 } } },
}
-- the dry river bed, west to east, crossing the main track between Sidi Bou Zid and the Kasserine road
local WADI = { { -256, 82 }, { -200, 72 }, { -150, 62 }, { -100, 62 }, { -60, 68 }, { -28, 54 }, { 0, 38 }, { 30, 22 }, { 70, 8 }, { 110, 0 }, { 150, -8 }, { 200, -6 }, { 256, -2 } }
-- djebels: { "hill", x, z, r, h } | { "ridge", x1, z1, x2, z2, halfWidth, h }
local HILLS = {
	{ "ridge", -76, -102, -40, -132, 17, 14 },     -- Djebel Chambi's spur: west wall of the Kasserine pass
	{ "ridge", 76, -102, 40, -132, 17, 14 },       -- Djebel Semmama's spur: east wall
	{ "hill", -170, -54, 34, 16 },                 -- Djebel Ksaira
	{ "hill", 174, -58, 36, 17 },                  -- Djebel Lessouda
	{ "hill", -198, -224, 44, 22 },                -- Djebel Chambi
	{ "hill", 200, -220, 42, 20 },                 -- Djebel Semmama
	{ "ridge", -200, 96, -150, 100, 20, 10 },
	{ "ridge", 150, 100, 202, 94, 20, 10 },
	{ "hill", -86, -198, 20, 8 },
	{ "hill", 88, -196, 20, 8 },
	{ "hill", -98, 88, 18, 6 },
	{ "hill", 98, 86, 18, 6 },
	{ "hill", -40, -228, 16, 5 },
	{ "hill", 170, -100, 18, 7 },
}

local Plan = {}

-- Catmull-Rom through the control points, sampled every 2 studs, with a gentle meander
local function spline(pts, wob, seed)
	local P2 = {}
	for _, p in pts do table.insert(P2, V2(p[1], p[2])) end
	local out = {}
	local s = 0
	for i = 1, #P2 - 1 do
		local p0, p1, p2, p3 = P2[math.max(1, i - 1)], P2[i], P2[i + 1], P2[math.min(#P2, i + 2)]
		local n = math.max(2, math.ceil((p2 - p1).Magnitude / 2))
		for k = 0, n - 1 do
			local t = k / n
			local t2, t3 = t * t, t * t * t
			local p = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
			table.insert(out, p)
		end
	end
	table.insert(out, P2[#P2])
	local res = {}
	for k, p in out do
		local a, b = out[math.max(1, k - 1)], out[math.min(#out, k + 1)]
		local t = (b - a); t = t.Magnitude > 1e-4 and t.Unit or V2(0, 1)
		local n = V2(-t.Y, t.X)
		if k > 1 then s += (p - out[k - 1]).Magnitude end
		local endFade = math.min(1, k / 6, (#out - k) / 6)
		local off = wob * math.noise(s / 38, seed, 0.5) * endFade
		table.insert(res, { p = p + n * off, t = t, n = n, s = s })
	end
	return res
end

local function buildPlan()
	Plan.Z = zonesLocal()
	Plan.Roads = {}
	for ri, r in ROADS do
		local sm = spline(r.pts, r.main and 2.5 or 3.5, ri * 3.7)
		table.insert(Plan.Roads, { w = r.w, main = r.main, S = sm })
	end
	Plan.Wadi = spline(WADI, 6, 91.3)
	Plan.Build = {}
	Plan.Extra = {}
	Plan.Craters = {}
end

local function roadDist(p)
	local best, br = 1e9, nil
	for _, r in Plan.Roads do
		for k = 1, #r.S, 2 do
			local d = (r.S[k].p - p).Magnitude - r.w / 2
			if d < best then best, br = d, r end
		end
	end
	return best, br
end
local function wadiDist(p)
	local best = 1e9
	for k = 1, #Plan.Wadi, 2 do local d = (Plan.Wadi[k].p - p).Magnitude; if d < best then best = d end end
	return best
end
local function flagDist(p)
	local best, bi = 1e9, 0
	for i, z in Plan.Z do local d = (z - p).Magnitude; if d < best then best, bi = d, i end end
	return best, bi
end
local function hillRaw(x, z)
	local h = 0
	for _, f in HILLS do
		local d
		if f[1] == "hill" then
			d = math.sqrt((x - f[2]) ^ 2 + (z - f[3]) ^ 2) / f[4]
			if d < 1 then h = math.max(h, f[5] * (1 - d * d) ^ 2) end
		else
			local dd, t = segD(V2(x, z), V2(f[2], f[3]), V2(f[4], f[5]))
			d = dd / f[6]
			if d < 1 then h = math.max(h, f[7] * (0.85 + 0.15 * math.noise(t * 4, 2.7, 3.1)) * (1 - d * d) ^ 2) end
		end
	end
	return h
end
local function inField(p, m) return math.abs(p.X) < 246 - m and p.Y > -296 + m and p.Y < 104 - m and not (p.Y > 88 - m and math.abs(p.X) < 100) end

-- footprint corners of a plan building (house plus its yard behind)
local function corners(b)
	local fwd = V2(math.sin(b.yaw), math.cos(b.yaw))
	local right = V2(fwd.Y, -fwd.X)
	local back = b.yard and 7 or 0
	local c = {}
	for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
		local along = sz > 0 and b.sz / 2 or -(b.sz / 2 + back)
		table.insert(c, b.p + right * sx * b.sx / 2 + fwd * along)
	end end
	return c, (b.sz + back) / 2, fwd
end
local function rad(b) return 0.5 * math.sqrt(b.sx ^ 2 + (b.sz + (b.yard and 7 or 0)) ^ 2) end

local function fits(b, pad)
	pad = pad or 0
	local r = rad(b)
	local bx, bz = b.p.X, b.p.Y
	if math.abs(bx) > 246 - 26 - r or bz < -296 + 26 + r then return false end     -- clear of the edge hills
	if math.abs(bx) > 90 and bz > 112 - 30 - r then return false end
	if math.abs(bx) <= 100 and bz > 96 - r then return false end                  -- clear of the camp mouth
	if flagDist(b.p) < 15 + r then return false end
	for _, o in Plan.Build do if (o.p - b.p).Magnitude < r + rad(o) + 3.5 then return false end end
	for _, e in Plan.Extra do if (e.p - b.p).Magnitude < r + e.r then return false end end
	if hillRaw(b.p.X, b.p.Y) > 1.2 then return false end
	if wadiDist(b.p) < r + 8 then return false end
	if roadDist(b.p) < 2 then return false end
	local c = corners(b)
	for _, q in c do if roadDist(q) < 1.6 + pad then return false end end
	return true
end

local VILLAGES = {
	{ z = 2, r = 44, n = 11, koubba = true },
	{ z = 16, r = 40, n = 9, koubba = true },
	{ z = 14, r = 40, n = 10, koubba = true },
	{ z = 20, r = 40, n = 9, koubba = true },
	{ z = 21, r = 40, n = 9, koubba = true },
	{ z = 15, r = 32, n = 3 },
	{ z = 7, r = 32, n = 3 },
	{ z = 5, r = 30, n = 2 },
	{ z = 6, r = 30, n = 2, koubba = true },
	{ z = 11, r = 30, n = 2 },
	{ z = 13, r = 30, n = 2, koubba = true },
	{ z = 17, r = 34, n = 3 },
	{ z = 18, r = 30, n = 2 },
	{ z = 19, r = 30, n = 2 },
	{ z = 8, r = 26, n = 1, koubba = true },
	{ z = 3, r = 30, n = 2 },
	{ z = 10, r = 30, n = 2 },
}

local function planVillages(rng)
	local ruinsC = Plan.Z[12]
	table.insert(Plan.Extra, { p = Plan.Z[4], r = 14, what = "Oasis" })
	local rf = ruinsC + V2(0, -30)
	for k, dx in { -14, 0, 14 } do
		local b = { kind = "RomanRuin", p = rf + V2(dx, -2 - (k == 2 and 4 or 0)), yaw = 0, sx = 10, sz = 14 }
		table.insert(Plan.Build, b)
	end
	table.insert(Plan.Extra, { p = ruinsC + V2(22, 14), r = 10, what = "Colonnade" })
	local r3 = Plan.Roads[3]
	local best
	for _, s in r3.S do if s.p.X < ruinsC.X and (not best or math.abs((s.p - ruinsC).Magnitude - 24) < math.abs((best.p - ruinsC).Magnitude - 24)) then best = s end end
	Plan.Arch = best
	table.insert(Plan.Extra, { p = Plan.Z[9] + V2(14, 12), r = 14, what = "Dump" })

	for _, v in VILLAGES do
		local c = Plan.Z[v.z]
		local cand = {}
		for _, r in Plan.Roads do
			for k = 1, #r.S, 4 do
				local s = r.S[k]
				local d = (s.p - c).Magnitude
				if d < v.r and d > 12 then table.insert(cand, { s = s, w = r.w, d = d }) end
			end
		end
		for i = #cand, 2, -1 do local j = rng:NextInteger(1, i); cand[i], cand[j] = cand[j], cand[i] end
		local function try(kind, sx, sz, row)
			for _, cd in cand do
				for _, side in (rng:NextNumber() < 0.5 and { 1, -1 } or { -1, 1 }) do
					local depth = cd.w / 2 + 2.6 + sz / 2 + rng:NextNumber(0, 1.6) + row * (sz + 9)
					local p = cd.s.p + cd.s.n * side * depth
					local look = -cd.s.n * side
					local b = { kind = kind, p = p, yaw = math.atan2(look.X, look.Y), sx = sx, sz = sz, yard = kind == "WhiteHouse" and rng:NextNumber() < 0.45 }
					if fits(b) then table.insert(Plan.Build, b); return true end
					if b.yard then b.yard = false; if fits(b) then table.insert(Plan.Build, b); return true end end
				end
			end
			return false
		end
		task.wait()
		if v.koubba then try("Koubba", 7, 7, 0) end
		for _ = 1, v.n do
			local sx, sz = rng:NextInteger(9, 13), rng:NextInteger(8, 11)
			if not try("WhiteHouse", sx, sz, 0) then try("WhiteHouse", sx, sz, 1) end
		end
	end
	local oc = Plan.Z[4]
	local n = 0
	for _ = 1, 60 do
		if n >= 3 then break end
		local a = rng:NextNumber(0, math.pi * 2)
		local p = oc + V2(math.cos(a), math.sin(a)) * rng:NextNumber(20, 34)
		local look = (oc - p).Unit
		local b = { kind = "Mud", p = p, yaw = math.atan2(look.X, look.Y), sx = rng:NextInteger(8, 10), sz = rng:NextInteger(7, 9) }
		if fits(b) then table.insert(Plan.Build, b); n += 1 end
	end
end

local function planCraters(rng)
	local hot = { Plan.Z[10], Plan.Z[5], Plan.Z[15], Plan.Z[8], Plan.Z[9], Plan.Z[2] + V2(0, -30), Plan.Z[6], Plan.Z[7] }
	for _, c in hot do
		for _ = 1, 7 do
			local p = c + V2(rng:NextNumber(-38, 38), rng:NextNumber(-38, 38))
			local r = rng:NextNumber(4.5, 7)
			if inField(p, 20) and roadDist(p) > r + 2 and flagDist(p) > 16 + r then
				local ok = true
				for _, b in Plan.Build do if (b.p - p).Magnitude < rad(b) + r + 4 then ok = false end end
				for _, q in Plan.Craters do if (q.p - p).Magnitude < q.r + r + 2 then ok = false end end
				if ok then table.insert(Plan.Craters, { p = p, r = r }) end
			end
		end
	end
end
-- ---------- terrain ----------
local H, MATS, RD, WD, BD, RAISE
local function terrain()
	H, MATS, RD, WD, BD, RAISE = {}, {}, {}, {}, {}, {}
	for i = 1, NX do RD[i] = table.create(NZ, 1e9); WD[i] = table.create(NZ, 1e9); BD[i] = table.create(NZ, 1e9) end
	local function stampLine(S, field, half, reach)
		for _, s in S do
			local r = half + reach
			local i1, i2 = math.floor((s.p.X - r - X0) / CELL) + 1, math.ceil((s.p.X + r - X0) / CELL)
			local k1, k2 = math.floor((s.p.Y - r - Z0) / CELL) + 1, math.ceil((s.p.Y + r - Z0) / CELL)
			for i = math.max(1, i1), math.min(NX, i2) do
				local col = field[i]
				local dx = cx(i) - s.p.X
				for k = math.max(1, k1), math.min(NZ, k2) do
					local dz = cz(k) - s.p.Y
					local d = math.sqrt(dx * dx + dz * dz) - half
					if d < col[k] then col[k] = d end
				end
			end
		end
	end
	for _, r in Plan.Roads do stampLine(r.S, RD, r.w / 2, 26) end
	stampLine(Plan.Wadi, WD, 0, 34)
	task.wait()
	for _, b in Plan.Build do
		local c, _, fwd = corners(b)
		local ctr = (c[1] + c[2] + c[3] + c[4]) / 4
		local right = V2(fwd.Y, -fwd.X)
		local hx, hz = b.sx / 2, (b.sz + (b.yard and 7 or 0)) / 2
		local r = rad(b) + 14
		for i = math.max(1, math.floor((ctr.X - r - X0) / CELL)), math.min(NX, math.ceil((ctr.X + r - X0) / CELL)) do
			for k = math.max(1, math.floor((ctr.Y - r - Z0) / CELL)), math.min(NZ, math.ceil((ctr.Y + r - Z0) / CELL)) do
				local q = V2(cx(i), cz(k)) - ctr
				local ex = math.max(0, math.abs(q:Dot(right)) - hx)
				local ez = math.max(0, math.abs(q:Dot(fwd)) - hz)
				local d = math.sqrt(ex * ex + ez * ez)
				if d < BD[i][k] then BD[i][k] = d end
			end
		end
	end
	for _, e in Plan.Extra do
		for i = 1, NX do for k = 1, NZ do
			local d = (V2(cx(i), cz(k)) - e.p).Magnitude - e.r
			if d < BD[i][k] then BD[i][k] = d end
		end end
	end
	task.wait()
	local seed = 17.31
	local maxH = 0
	for i = 1, NX do
		H[i], MATS[i], RAISE[i] = table.create(NZ, 0), table.create(NZ, MAT.Sand), table.create(NZ, 0)
		for k = 1, NZ do
			local x, z = cx(i), cz(k)
			local p = V2(x, z)
			local fd = flagDist(p) - 15
			local de = math.min(x - (-248), 248 - x, z - (-298), (math.abs(x) > 96) and (112 - z) or 1e9)
			local edge = 14 * smooth(1 - de / 38) * (0.7 + 0.6 * (math.noise(x / 40, z / 40, seed + 4) + 0.5))
			if z < -250 then edge *= smooth((math.abs(x) - 16) / 22) end
			local hill = hillRaw(x, z)
			local crag = hill > 3 and (0.8 + 0.4 * (math.noise(x / 10, z / 10, seed) + 0.5)) or 1
			local patch = smooth((math.noise(x / 110, z / 110, seed + 7) + 0.05) / 0.3)
			local ph = (x * 0.78 + z * 0.62) / 26 + 0.9 * math.noise(x / 46, z / 46, seed + 2)
			local dune = 3.0 * patch * (0.5 + 0.5 * math.sin(ph * math.pi * 2)) ^ 3
			local roll = 1.5 * math.max(0, math.noise(x / 58, z / 58, seed + 5) + 0.15)
			local raised = math.max(edge, hill * crag) + dune + roll
			local cr = 0
			for _, c in Plan.Craters do
				local d = (p - c.p).Magnitude
				if d < c.r then cr += -1.7 * (1 - (d / c.r) ^ 2)
				elseif d < c.r * 1.5 then cr += 0.6 * (1 - (d - c.r) / (c.r * 0.5)) end
			end
			local wd = WD[i][k] + 2.5 * math.noise(x / 20, z / 20, seed + 9)
			local wadi = -4.2 * (1 - smooth((wd - 6) / 8))
			local rd, bd = RD[i][k], BD[i][k]
			local keep = smooth((rd - 2) / 12) * smooth(fd / 12) * smooth((bd - 1) / 10)
			local keepW = smooth(fd / 10) * smooth((bd - 3) / 8)
			local dc = math.sqrt(math.max(0, math.abs(x) - 94) ^ 2 + math.max(0, 100 - z) ^ 2)
			keep *= smooth(dc / 18); keepW *= smooth(dc / 18)
			raised *= keep
			local hgt = raised + cr * smooth((rd - 1) / 4) + wadi * keepW * (1 - smooth((edge - 3) / 6))
			H[i][k] = hgt
			RAISE[i][k] = raised
			if hgt > maxH then maxH = hgt end
		end
		if i % 16 == 0 then task.wait() end
	end
	for i = 1, NX do
		for k = 1, NZ do
			local x, z = cx(i), cz(k)
			local g = math.max(math.abs((H[math.min(NX, i + 1)][k] - H[math.max(1, i - 1)][k])), math.abs(H[i][math.min(NZ, k + 1)] - H[i][math.max(1, k - 1)])) / (2 * CELL)
			local n1 = math.noise(x / 14, z / 14, 3.3)
			local m = MAT.Sand
			if RD[i][k] < 0.8 * math.noise(x / 9, z / 9, 5.5) - 0.3 then m = MAT.Road
			elseif BD[i][k] < 2.5 + 2 * n1 then m = MAT.Road
			elseif H[i][k] < -1.4 then m = MAT.Wadi
			elseif g > 0.62 or (RAISE[i][k] > 7 and n1 > -0.15) then m = MAT.Rock
			elseif RAISE[i][k] < 1 and math.noise(x / 34, z / 34, 8.1) > 0.4 then m = MAT.Rock
			end
			MATS[i][k] = m
		end
	end
	local TER = workspace.Terrain
	for mat, c in TCOL do pcall(function() TER:SetMaterialColor(mat, c) end) end
	TER:FillBlock(CFrame.new(O + Vector3.new(0, 28, (Z0 + Z1) / 2)), Vector3.new(X1 - X0 + 8, 72, Z1 - Z0 + 12), M.Air)
	task.wait()
	local NY = math.ceil((GY + maxH + 3 - YB) / CELL)
	local mats, occ = {}, {}
	for i = 1, NX do
		local mi, oi = {}, {}
		for j = 1, NY do
			local mj, oj = table.create(NZ, M.Air), table.create(NZ, 0)
			local y0 = YB + (j - 1) * CELL
			for k = 1, NZ do
				local z, x = cz(k), cx(i)
				if not (z > 100 and math.abs(x) < 94) then
					local top = GY + H[i][k] - TOFF
					local o = math.clamp((top - y0) / CELL, 0, 1)
					if o > 0 then
						oj[k] = o
						mj[k] = (y0 + CELL < top - 6) and MAT.Sand or MATS[i][k]
					end
				end
			end
			mi[j], oi[j] = mj, oj
		end
		mats[i], occ[i] = mi, oi
	end
	local lo = O + Vector3.new(X0, YB, Z0)
	TER:WriteVoxels(Region3.new(lo, lo + Vector3.new(NX * CELL, NY * CELL, NZ * CELL)), CELL, mats, occ)
	return maxH
end

-- ---------- placing things on the ground ----------
local rpT = RaycastParams.new(); rpT.FilterType = Enum.RaycastFilterType.Include
local function ground(x, z)
	rpT.FilterDescendantsInstances = { workspace.Terrain }
	local h = workspace:Raycast(O + Vector3.new(x, 90, z), Vector3.new(0, -140, 0), rpT)
	if h then return h.Position.Y, h.Normal end
	return GY, Vector3.yAxis
end
local function at(x, z, yaw, sink)
	local y = ground(x, z)
	return CFrame.new(O + Vector3.new(x, y - (sink or 0), z)) * CFrame.Angles(0, yaw or 0, 0)
end
local function part(parent, name, size, cf, col, mat, shape, collide)
	local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf
	p.Color = col; p.Material = mat or M.SmoothPlastic
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = collide or false; p.CanTouch = false
	if not collide then p.CanQuery = false end
	p.Parent = parent
	return p
end
local function shade(c, k) return c:Lerp(Color3.new(0, 0, 0), k) end

local PALM
local function palm(F, x, z, rng, h)
	h = h or rng:NextNumber(12, 18)
	local m = Instance.new("Model"); m.Name = "Palm"
	local base = at(x, z, rng:NextNumber(0, math.pi * 2), 0.3)
	local trunk = part(m, "Trunk", Vector3.new(0.9, h, 0.9), base * CFrame.new(0, h / 2, 0), Color3.fromRGB(120, 98, 70), M.Wood, nil, true)
	trunk.Transparency = 1; trunk.CastShadow = false
	trunk.CanCollide = false; trunk.CanQuery = true   -- (every map tree's trunk: takes shells and sight lines, never blocks; TreeFell)
	local src = PALM
	if src then
		local t = src:Clone()
		t:ScaleTo(h / (src:GetAttribute("H") or 20))
		t:PivotTo(base * CFrame.Angles(rng:NextNumber(-0.06, 0.06), 0, rng:NextNumber(-0.06, 0.06)))
		for _, q in t:GetDescendants() do if q:IsA("BasePart") then q.Anchored = true; q.CanCollide = false; q.CanTouch = false; q.CanQuery = false; q.CastShadow = h > 13 end end
		t.Name = "Mesh"; t.Parent = m
		m:SetAttribute("Meshed", true)
	end
	m:SetAttribute("TBase", base.Position); m:SetAttribute("TH", h)
	m.Parent = F
	return m
end
local function shrub(F, x, z, rng, s)
	s = s or rng:NextNumber(1.2, 2.2)
	local m = Instance.new("Model"); m.Name = "Shrub"
	local base = at(x, z, 0, 0.2)
	-- (11 Dec 2026) a real low desert shrub model (Shrub7), never a cluster of balls
	do
		local Bocage = require(game.ReplicatedStorage.Squads.Bocage)
		Bocage.Plant(m, "Shrub7", (base * CFrame.new(0, -0.2, 0)).Position, s * rng:NextNumber(0.9, 1.3), rng:NextNumber(0, 6.28), 6, rng)
		m.Parent = F
		return
	end
	local col = Color3.fromRGB(104, 106, 64):Lerp(Color3.fromRGB(136, 128, 80), rng:NextNumber())
	for k = 1, rng:NextInteger(3, 5) do
		local q = s * rng:NextNumber(0.55, 0.95)
		part(m, "Leaf", Vector3.new(q * 1.5, q * 0.8, q * 1.4), base * CFrame.new(rng:NextNumber(-s * 0.6, s * 0.6), q * 0.3, rng:NextNumber(-s * 0.6, s * 0.6)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), shade(col, rng:NextNumber(0, 0.2)), M.Grass, Enum.PartType.Ball).CastShadow = false
	end
	m.Parent = F
end
local function cactus(F, x, z, rng)
	local m = Instance.new("Model"); m.Name = "PricklyPear"
	local base = at(x, z, rng:NextNumber(0, 6), 0.1)
	local col = Color3.fromRGB(84, 116, 66)
	-- (11 Dec 2026) a flat oval pad: a block with a sphere mesh. A Ball part this size drew a 0.22-stud dot. The real
	-- answer is a Blender prickly-pear mesh (listed as needed).
	local function pad(cf, s)
		local p = part(m, "Pad", Vector3.new(0.22, 1.5 * s, 1.15 * s), cf, shade(col, rng:NextNumber(0, 0.18)), M.SmoothPlastic)
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = p
		return p
	end
	for k = 1, rng:NextInteger(3, 5) do
		local a = rng:NextNumber(0, math.pi * 2)
		local c = base * CFrame.new(math.cos(a) * 0.5, 0.65, math.sin(a) * 0.5) * CFrame.Angles(0, a, rng:NextNumber(-0.3, 0.3))
		pad(c, rng:NextNumber(0.9, 1.2))
		local top = c * CFrame.new(0, 1.0, 0) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.4, 0.4)) * CFrame.new(0, 0.55, 0)
		pad(top, rng:NextNumber(0.75, 0.95))
		if rng:NextNumber() < 0.5 then pad(top * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, rng:NextNumber(-0.6, 0.6)) * CFrame.new(0, 0.4, 0), 0.7) end
	end
	for _, q in m:GetChildren() do q.CastShadow = false end
	m.Parent = F
end
local function tent(F, cf, rng)
	local m = Instance.new("Model"); m.Name = "Tent"
	local col = Color3.fromRGB(146, 134, 98):Lerp(Color3.fromRGB(120, 112, 84), rng:NextNumber())
	local L, W, Hh = 6, 4.4, 2.8
	for s = -1, 1, 2 do
		local w = Instance.new("WedgePart"); w.Name = "Canvas"; w.Anchored = true; w.Size = Vector3.new(L, Hh, W / 2); w.CFrame = cf * CFrame.new(0, Hh / 2, s * W / 4) * CFrame.Angles(0, s > 0 and math.pi or 0, 0); w.Color = col; w.Material = M.Fabric; w.CanTouch = false; w.Parent = m
	end
	part(m, "Ridge", Vector3.new(L + 0.4, 0.15, 0.15), cf * CFrame.new(0, Hh + 0.05, 0), Color3.fromRGB(90, 72, 50), M.Wood)
	m.Parent = F
end
local function firePoint(A, cf, face)
	local p = Instance.new("Part"); p.Name = "FirePoint"; p.Anchored = true; p.Size = Vector3.new(1, 0.2, 1)
	p.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0.1, 0), Vector3.new(face.X, cf.Y + 0.1, face.Z))
	p.Transparency = 1; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p:SetAttribute("Kind", "Barricade")
	p.Parent = A.FirePoints
end
local function sangar(F, cf, rng)
	local m = Instance.new("Model"); m.Name = "Sangar"
	local col = Color3.fromRGB(160, 128, 94)
	for k = 1, 7 do
		local c = cf * CFrame.Angles(0, (k - 4) * 0.33, 0) * CFrame.new(0, 0, -2.7)
		for row = 0, 1 do
			local s = rng:NextNumber(0.8, 1.2)
			part(m, "Stone", Vector3.new(1.3 * s, 0.6 * s, 0.9 * s), c * CFrame.new(rng:NextNumber(-0.2, 0.2), 0.3 + row * 0.55, 0) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.2, 0.2)), shade(col, rng:NextNumber(0, 0.25)), M.Slate)
		end
	end
	local b = part(m, "Blocker", Vector3.new(5.6, 1.1, 1.6), cf * CFrame.new(0, 0.55, -2.5), col, M.Slate, nil, true)
	b.Transparency = 1; b.CastShadow = false
	m.Parent = F
end

-- ---------- building it ----------
local function clear(A)
	for _, n in { "Buildings", "Dressing", "Barricades", "TankNoGo", "Props", "FirePoints", "TankWalls" } do
		local f = A:FindFirstChild(n)
		if f then for k, c in f:GetChildren() do c:Destroy(); if k % 200 == 0 then task.wait() end end end
	end
	for _, g in A.Ground:GetChildren() do
		-- (and the RoadLinks folder of road joints, which the old road came with - Fix15, 15 Dec 2026)
		if g.Name == "Road" or g.Name == "RoadLink" or g.Name == "RoadLinks" or g.Name == "Patch" or g.Name == "Crater" then g:Destroy()
		elseif g:IsA("BasePart") and g.Name ~= "CampGround" and g.Name ~= "CampRoad" then
			g.Transparency = 1; g.CastShadow = false; g.CanCollide = false; g.CanQuery = false   -- the terrain is the ground now (wadi and craters dip below the old slab)
		end
	end
	for _, b in A.Boundary:GetChildren() do
		if b:IsA("BasePart") and b.Position.Z < 140 then
			b.Size = Vector3.new(b.Size.X, 44, b.Size.Z); b.Position = Vector3.new(b.Position.X, 22, b.Position.Z); b.Transparency = 1; b.CastShadow = false
		end
	end
	A:SetAttribute("Topography", true)
end

local function place(A, rng)
	local ctx = { O = O, Buildings = A.Buildings, Props = A.Props, Barricades = A.Barricades, Ground = A.Ground, Theme = B.THEMES.Desert, Id = ID }
	local nb = 0
	for k, b in Plan.Build do
		local c = corners(b)
		local y = 1e9
		for _, q in c do y = math.min(y, (ground(q.X, q.Y))) end
		y = math.min(y, (ground(b.p.X, b.p.Y)))
		local base = CFrame.new(O + Vector3.new(b.p.X, y - 0.15, b.p.Y)) * CFrame.Angles(0, b.yaw + math.pi, 0)
		local m
		if b.kind == "Mud" then
			m = B.Building(ctx, b.p.X, b.p.Y, b.sx, b.sz, math.deg(b.yaw + math.pi), "Mud", { Name = "Mud_" .. k })
			if m then m:PivotTo(m:GetPivot() + Vector3.new(0, y - 0.15 - GY, 0)) end
		else
			m = Arch.Build(b.kind, base, b.sx, b.sz, rng)
			m.Name = b.kind .. "_" .. k
			m.Parent = A.Buildings
		end
		if b.yard and m then
			local wcol = Color3.fromRGB(226, 220, 204)
			local W = Instance.new("Model"); W.Name = "YardWall"
			local depth = 7
			local back = base * CFrame.new(0, 0, b.sz / 2 + depth)
			part(W, "Wall", Vector3.new(b.sx, 2.4, 0.6), back * CFrame.new(0, 1.2, 0), wcol, M.Plaster, nil, true)
			for s = -1, 1, 2 do
				part(W, "Wall", Vector3.new(0.6, 2.4, depth), base * CFrame.new(s * (b.sx / 2 - 0.3), 1.2, b.sz / 2 + depth / 2), wcol, M.Plaster, nil, true)
			end
			part(W, "Cap", Vector3.new(b.sx + 0.2, 0.2, 0.8), back * CFrame.new(0, 2.5, 0), shade(wcol, 0.1), M.Plaster)
			W.Parent = m
			if rng:NextNumber() < 0.6 then
				local yp = (base * CFrame.new(rng:NextNumber(-b.sx / 3, b.sx / 3), 0, b.sz / 2 + depth / 2)).Position - O
				palm(A.Dressing, yp.X, yp.Z, rng, rng:NextNumber(10, 14))
			end
		end
		nb += 1
		if k % 10 == 0 then task.wait() end
	end
	-- Sufetula colonnade and Diocletian's arch
	do
		local e
		for _, x in Plan.Extra do if x.what == "Colonnade" then e = x end end
		local stone = Color3.fromRGB(206, 186, 146)
		local m = Instance.new("Model"); m.Name = "Colonnade"
		local c0 = at(e.p.X, e.p.Y, 0.2, 0.1)
		part(m, "Stylobate", Vector3.new(22, 0.8, 5), c0 * CFrame.new(0, 0.4, 0), shade(stone, 0.1), M.Limestone, nil, true)
		for k = 0, 6 do
			local hgt = ({ 7.5, 7.5, 3.2, 7.5, 5.1, 7.5, 2.2 })[k + 1]
			local cc = c0 * CFrame.new(-9 + k * 3, 0.8, 0)
			part(m, "Column", Vector3.new(hgt, 1.15, 1.15), cc * CFrame.new(0, hgt / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), shade(stone, rng:NextNumber(0, 0.08)), M.Limestone, Enum.PartType.Cylinder, true)
			if hgt > 7 then part(m, "Capital", Vector3.new(1.6, 0.6, 1.6), cc * CFrame.new(0, hgt + 0.3, 0), stone, M.Limestone) end
		end
		part(m, "Entablature", Vector3.new(7.2, 1.0, 1.7), c0 * CFrame.new(-7.5, 0.8 + 7.5 + 1.1, 0), stone, M.Limestone, nil, true)
		for k = 1, 4 do part(m, "Drum", Vector3.new(1.6, 1.1, 1.1), c0 * CFrame.new(rng:NextNumber(-10, 10), 0.55, rng:NextNumber(3, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), shade(stone, 0.12), M.Limestone, Enum.PartType.Cylinder, true) end
		m.Parent = A.Buildings
		local s = Plan.Arch
		if s then
			local yaw = math.atan2(s.t.X, s.t.Y)
			local ac = at(s.p.X, s.p.Y, yaw, 0.1)
			local am = Instance.new("Model"); am.Name = "ArchOfDiocletian"
			for side = -1, 1, 2 do
				part(am, "Pier", Vector3.new(3.2, 10, 4.2), ac * CFrame.new(side * 8.6, 5, 0), stone, M.Limestone, nil, true)
				part(am, "Pilaster", Vector3.new(0.6, 9, 0.8), ac * CFrame.new(side * 8.6, 4.5, -2.4), shade(stone, 0.05), M.Limestone)
				part(am, "Pilaster", Vector3.new(0.6, 9, 0.8), ac * CFrame.new(side * 8.6, 4.5, 2.4), shade(stone, 0.05), M.Limestone)
			end
			part(am, "Attic", Vector3.new(20.4, 3.2, 4.4), ac * CFrame.new(0, 11.6, 0), stone, M.Limestone, nil, true)
			part(am, "Cornice", Vector3.new(21, 0.5, 5), ac * CFrame.new(0, 10.2, 0), shade(stone, 0.12), M.Limestone)
			for side = -1, 1, 2 do
				local w = Instance.new("WedgePart"); w.Name = "Spandrel"; w.Anchored = true; w.CanTouch = false
				w.Size = Vector3.new(4.2, 3.4, 3.4); w.CFrame = ac * CFrame.new(side * 5.3, 8.3, 0) * CFrame.Angles(0, side > 0 and -math.pi / 2 or math.pi / 2, 0) * CFrame.Angles(math.pi, 0, 0)
				w.Color = stone; w.Material = M.Limestone; w.Parent = am
				for _, f in { -1, 1 } do
					part(am, "Column", Vector3.new(8.6, 0.9, 0.9), ac * CFrame.new(side * 6.6, 4.3, f * 2.3) * CFrame.Angles(0, 0, math.rad(90)), stone:Lerp(Color3.new(1, 1, 1), 0.08), M.Limestone, Enum.PartType.Cylinder)
					part(am, "Capital", Vector3.new(1.3, 0.5, 1.3), ac * CFrame.new(side * 6.6, 8.85, f * 2.3), stone, M.Limestone)
					part(am, "Niche", Vector3.new(1.4, 2.6, 0.2), ac * CFrame.new(side * 9.2, 6.2, f * 2.12), shade(stone, 0.25), M.Limestone)
				end
			end
			for _, f in { -1, 1 } do part(am, "Inscription", Vector3.new(12, 1.4, 0.15), ac * CFrame.new(0, 11.8, f * 2.25), shade(stone, 0.12), M.Limestone) end
			am.Parent = A.Props
		end
	end
	-- oasis: palm grove, mud garden walls, a well
	do
		local oc = Plan.Z[4]
		local np = 0
		for _ = 1, 400 do
			if np >= 34 then break end
			local p = oc + V2(rng:NextNumber(-44, 44), rng:NextNumber(-40, 40))
			local d = (p - oc).Magnitude
			if d > 13 and d < 46 and roadDist(p) > 2.5 and wadiDist(p) > 5 then
				local ok = true
				for _, b in Plan.Build do if (b.p - p).Magnitude < rad(b) + 2 then ok = false end end
				if ok then palm(A.Dressing, p.X, p.Y, rng); np += 1 end
			end
		end
		local adobe = Color3.fromRGB(176, 140, 100)
		for k = 1, 5 do
			local a = k / 5 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local r = rng:NextNumber(26, 36)
			local p = oc + V2(math.cos(a), math.sin(a)) * r
			local len = rng:NextNumber(10, 16)
			local t = V2(-math.sin(a), math.cos(a))
			local ok = roadDist(p + t * len / 2) > 3 and roadDist(p - t * len / 2) > 3 and roadDist(p) > 3
			for _, b in Plan.Build do if (b.p - p).Magnitude < rad(b) + len / 2 + 1 then ok = false end end
			if ok then
				local cf = at(p.X, p.Y, math.atan2(t.X, t.Y), 0.3)
				part(A.Props, "MudWall", Vector3.new(0.9, 2.3, len), cf * CFrame.new(0, 1.15, 0), shade(adobe, rng:NextNumber(0, 0.1)), M.Sandstone, nil, true)
				part(A.Props, "MudWallCap", Vector3.new(1.1, 0.25, len + 0.2), cf * CFrame.new(0, 2.4, 0), shade(adobe, 0.15), M.Sandstone)
			end
		end
		for _ = 1, 30 do
			local p = oc + V2(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12))
			if (p - oc).Magnitude > 9 and roadDist(p) > 3 then
				local cf = at(p.X, p.Y, 0, 0.1)
				local mm = Instance.new("Model"); mm.Name = "Well"
				for k = 0, 9 do part(mm, "Stone", Vector3.new(0.9, 1.1, 0.7), cf * CFrame.Angles(0, k / 10 * math.pi * 2, 0) * CFrame.new(0, 0.55, -1.3), Color3.fromRGB(170, 150, 120), M.Slate, nil, true) end
				part(mm, "Post", Vector3.new(0.3, 4, 0.3), cf * CFrame.new(-1.8, 2, 0), Color3.fromRGB(96, 76, 52), M.Wood, nil, true)
				part(mm, "Sweep", Vector3.new(0.2, 0.2, 7), cf * CFrame.new(-1.8, 3.9, 0) * CFrame.Angles(math.rad(18), 0, 0), Color3.fromRGB(96, 76, 52), M.Wood)
				mm.Parent = A.Props
				break
			end
		end
	end
	-- supply dump
	do
		local e
		for _, x in Plan.Extra do if x.what == "Dump" then e = x end end
		local c = e.p
		for k = 0, 2 do tent(A.Props, at(c.X - 8 + k * 7, c.Y - 6, 0, 0), rng) end
		for _ = 1, 6 do local p = c + V2(rng:NextNumber(-10, 10), rng:NextNumber(0, 10)); P.Crates(A.Props, at(p.X, p.Y, rng:NextNumber(0, 6), 0), rng) end
		for _ = 1, 5 do local p = c + V2(rng:NextNumber(-11, 11), rng:NextNumber(-2, 11)); P.Drums(A.Props, at(p.X, p.Y, rng:NextNumber(0, 6), 0), rng) end
		for k = -1, 1 do P.Sandbags(A.Barricades, at(c.X + k * 6, c.Y + 13, math.pi, 0), rng) end
	end
	task.wait()
	-- cover round every flag: rifle pits on the open fronts, stone sangars in the djebels
	local STONY = { [6] = true, [11] = true, [13] = true, [17] = true, [18] = true, [19] = true, [8] = true, [10] = true }
	local camp = Plan.Z[1]
	local nf = 0
	for i, z in Plan.Z do
		if i ~= 1 then
			local toward = (camp - z); toward = toward.Magnitude > 1 and toward.Unit or V2(0, 1)
			local base = math.atan2(toward.X, toward.Y)
			local got = 0
			for _, a in { -1.05, -0.4, 0.4, 1.05, -1.6, 1.6, 0, 2.2, -2.2 } do
				if got >= 4 then break end
				for _ = 1, 4 do
					local r = rng:NextNumber(11, 20)
					local ang = base + a + rng:NextNumber(-0.15, 0.15)
					local p = z + V2(math.sin(ang), math.cos(ang)) * r
					local ok = roadDist(p) > 2.5 and wadiDist(p) > 7 and inField(p, 4)
					for _, b in Plan.Build do if (b.p - p).Magnitude < rad(b) + 3 then ok = false end end
					if ok then
						local face = z + toward * 70
						local dir = (face - p).Unit
						local yaw = math.atan2(-dir.X, -dir.Y)
						local cf = at(p.X, p.Y, yaw, 0.1)
						if STONY[i] then sangar(A.Barricades, cf, rng) else P.Sandbags(A.Barricades, cf, rng) end
						firePoint(A, cf, O + Vector3.new(face.X, 0, face.Y))
						got += 1; nf += 1
						break
					end
				end
			end
		end
	end
	task.wait()
	for _, zi in { 10, 15 } do
		local z = Plan.Z[zi]
		for k = 1, 6 do
			local p = z + V2(rng:NextNumber(-34, 34), rng:NextNumber(-20, 20))
			if roadDist(p) > 4 and flagDist(p) > 12 then
				if k % 2 == 0 then P.Hedgehogs(A.Barricades, at(p.X, p.Y, rng:NextNumber(0, 6), 0), rng) else P.Wire(A.Props, at(p.X, p.Y, rng:NextNumber(0, 6), 0), rng) end
			end
		end
	end
	return nb, nf
end

local function dress(A, rng)
	local F = A.Dressing
	local function open(p, pad)
		if not inField(p, 6) then return false end
		if flagDist(p) < 12 then return false end
		for _, b in Plan.Build do if (b.p - p).Magnitude < rad(b) + pad then return false end end
		for _, e in Plan.Extra do if (e.p - p).Magnitude < e.r then return false end end
		if roadDist(p) < pad then return false end
		return true
	end
	local np = 0
	for _, v in VILLAGES do
		if v.n >= 3 then
			local c = Plan.Z[v.z]
			local got = 0
			for _ = 1, 60 do
				if got >= math.ceil(v.n * 0.6) then break end
				local p = c + V2(rng:NextNumber(-v.r, v.r), rng:NextNumber(-v.r, v.r))
				if open(p, 3) then palm(F, p.X, p.Y, rng); got += 1; np += 1 end
			end
		end
	end
	for k = 1, #Plan.Wadi, 9 do
		local s = Plan.Wadi[k]
		for _ = 1, 2 do
			local p = s.p + s.n * (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(10, 16) + s.t * rng:NextNumber(-6, 6)
			if rng:NextNumber() < 0.55 and open(p, 3) then palm(F, p.X, p.Y, rng, rng:NextNumber(9, 15)); np += 1 end
		end
	end
	task.wait()
	local nc = 0
	for _, v in VILLAGES do
		if v.n >= 9 then
			local c = Plan.Z[v.z]
			for ri, r in Plan.Roads do
				for k = 2, #r.S, 2 do
					local s = r.S[k]
					local d = (s.p - c).Magnitude
					if d > 16 and d < v.r + 14 then
						local side = (math.noise(s.s / 40, ri, v.z) > 0) and 1 or -1
						local p = s.p + s.n * side * (r.w / 2 + 1.3)
						if math.noise(s.s / 22, v.z, ri) > 0.05 and open(p, 0.6) then cactus(F, p.X, p.Y, rng); nc += 1 end
					end
				end
			end
			task.wait()
		end
	end
	local ns, nr = 0, 0
	for it = 1, 2600 do
		local p = V2(rng:NextNumber(-236, 236), rng:NextNumber(-288, 96))
		local hr = hillRaw(p.X, p.Y)
		local roll = rng:NextNumber()
		if roll < 0.12 and open(p, 2.5) then
			if hr > 2 then P.Rock(F, at(p.X, p.Y, rng:NextNumber(0, 6), 0.5), rng, Color3.fromRGB(168, 132, 96)); nr += 1
			elseif roll < 0.065 then shrub(F, p.X, p.Y, rng); ns += 1
			elseif roll < 0.075 then P.Rock(F, at(p.X, p.Y, rng:NextNumber(0, 6), 0.4), rng, Color3.fromRGB(170, 140, 104)); nr += 1 end
		end
		if it % 300 == 0 then task.wait() end
	end
	local TER = workspace.Terrain
	local ncr = 0
	for _, f in HILLS do
		local n = math.floor((f[1] == "hill" and f[4] or 30) / 7)
		for _ = 1, n do
			local x, z
			if f[1] == "hill" then
				local a, d = rng:NextNumber(0, 6.28), rng:NextNumber(0, f[4] * 0.6)
				x, z = f[2] + math.cos(a) * d, f[3] + math.sin(a) * d
			else
				local t = rng:NextNumber()
				x, z = f[2] + (f[4] - f[2]) * t + rng:NextNumber(-6, 6), f[3] + (f[5] - f[3]) * t + rng:NextNumber(-6, 6)
			end
			local p = V2(x, z)
			if roadDist(p) > 10 and flagDist(p) > 26 and inField(p, 4) then
				local y = ground(x, z)
				local s = rng:NextNumber(4, 9)
				TER:FillBlock(CFrame.new(O + Vector3.new(x, y + s * 0.15, z)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)), Vector3.new(s * 1.4, s, s * 0.9), MAT.Rock)
				ncr += 1
			end
		end
	end
	task.wait()
	local main = Plan.Roads[1]
	local poles = {}
	local last = -99
	for _, s in main.S do
		if s.s - last >= 22 then
			last = s.s
			local p = s.p + s.n * (main.w / 2 + 4.5)
			if p.Y < 92 and open(p, 1) then
				local y = ground(p.X, p.Y)
				local cf = CFrame.new(O + Vector3.new(p.X, y - 0.3, p.Y)) * CFrame.Angles(0, math.atan2(s.n.X, s.n.Y), 0)
				part(F, "TelegraphPole", Vector3.new(0.32, 8.6, 0.32), cf * CFrame.new(0, 4.3, 0), Color3.fromRGB(84, 64, 44), M.Wood, nil, true)
				part(F, "Crossarm", Vector3.new(2.4, 0.18, 0.18), cf * CFrame.new(0, 8.1, 0), Color3.fromRGB(84, 64, 44), M.Wood)
				table.insert(poles, cf)
			else
				table.insert(poles, false)
			end
		end
	end
	local npole = 0
	for k = 1, #poles do
		local a, b = poles[k], poles[k + 1]
		if a then npole += 1 end
		if a and b then
			for _, dx in { -1, 1 } do
				local pa, pb = (a * CFrame.new(dx, 8.25, 0)).Position, (b * CFrame.new(dx, 8.25, 0)).Position
				local mid = (pa + pb) / 2 - Vector3.new(0, 0.35, 0)
				part(F, "Wire", Vector3.new(0.05, 0.05, (pb - pa).Magnitude), CFrame.lookAt(mid, pb - Vector3.new(0, 0.35, 0)), Color3.fromRGB(40, 40, 40), M.Metal).CastShadow = false
			end
		end
	end
	task.wait()
	local WRECKS = { { 10, "PzIIIL_Small" }, { 10, "M3Lee_Small" }, { 2, "M3Stuart_Small" }, { 15, "PzIVF2_Small" }, { 7, "M3Lee_Small" }, { 3, "M4A1_Small" }, { 9, "Valentine_Small" }, { 5, "PzIIIJ1_Small" } }
	local nw = 0
	for _, w in WRECKS do
		local c = Plan.Z[w[1]]
		for _ = 1, 40 do
			local p = c + V2(rng:NextNumber(-34, 34), rng:NextNumber(-34, 34))
			if open(p, 5) and flagDist(p) > 18 then
				P.Wreck(F, at(p.X, p.Y, rng:NextNumber(0, 6.28), 0.2), rng, w[2], nw < 3)
				nw += 1
				break
			end
		end
	end
	for _, b in Plan.Build do
		if b.kind == "WhiteHouse" and rng:NextNumber() < 0.35 then
			local _, _, fwd = corners(b)
			local right = V2(fwd.Y, -fwd.X)
			local p = b.p + right * (b.sx / 2 + 1.4) * (rng:NextNumber() < 0.5 and -1 or 1) + fwd * rng:NextNumber(-2, 2)
			if roadDist(p) > 1 then
				if rng:NextNumber() < 0.5 then P.Drums(F, at(p.X, p.Y, 0, 0), rng) else P.Crates(F, at(p.X, p.Y, rng:NextNumber(0, 6), 0), rng, Color3.fromRGB(130, 104, 70)) end
			end
		end
	end
	return string.format("palms %d, prickly pear %d, scrub %d, rocks %d, crags %d, poles %d, wrecks %d", np, nc, ns, nr, ncr, npole, nw)
end

local function bake(A)
	for _, b in A.Buildings:GetChildren() do
		if b:IsA("Model") then
			local cf, size = b:GetBoundingBox()
			local p = Instance.new("Part"); p.Name = "B_" .. b.Name; p.Anchored = true; p.CanCollide = false; p.CanQuery = true; p.CanTouch = false
			p.Transparency = 1; p.CFrame = cf; p.Size = Vector3.new(size.X + 5, math.max(12, size.Y), size.Z + 5)
			p.CollisionGroup = "NoGoVolume"
			local pm = Instance.new("PathfindingModifier"); pm.Label = "TankNoGo"; pm.Parent = p
			p.Parent = A.TankNoGo
		end
	end
	local mod = game.ReplicatedStorage.Squads.Maps[ID]
	local src = mod.Source
	local list = {}
	for _, b in A.Buildings:GetChildren() do
		if b:IsA("Model") then
			local cf, size = b:GetBoundingBox()
			local _, ry = cf:ToOrientation()
			table.insert(list, string.format('\t{%.1f,%.1f,%.1f,%.1f,%.3f,"%s"}', cf.X, cf.Z, size.X, size.Z, ry, b.Name))
		end
	end
	local i = src:find("Buildings = {", 1, true)
	src = src:sub(1, i - 1) .. "Buildings = {\n" .. table.concat(list, ",\n") .. "\n},\n}\n"
	src = src:gsub('{ id = "KasserinePass", name = "Sbeitla"', '{ id = "Sbeitla", name = "Sbeitla"')
	src = src:gsub('{ id = "SidiBouZid", name = "Faïd Pass East"', '{ id = "FaidPassEast", name = "Faïd Pass East"')
	mod.Source = src
	return #list
end

function R.Run()
	local A = workspace.Areas[ID]
	local rng = Random.new(1943)
	local function st(s) A:SetAttribute("Rebuild", s) end
	st("plan")
	PALM = game.ServerStorage.TreeLibrary.Palm:FindFirstChild("Palm1")
	buildPlan()
	planVillages(rng)
	planCraters(rng)
	st("clear"); clear(A)
	st("terrain"); local maxH = terrain()
	task.wait()
	st("place"); local nb, nf = place(A, rng)
	st("dress"); local d = dress(A, rng)
	st("bake"); local nl = bake(A)
	local s = string.format("buildings %d (minimap %d), fire points %d, peak %.1f; %s", nb, nl, nf, maxH, d)
	st("done: " .. s)
	return s
end
R.Plan = Plan
return R

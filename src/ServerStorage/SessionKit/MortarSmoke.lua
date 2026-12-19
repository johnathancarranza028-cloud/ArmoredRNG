local Kit = require(script.Parent.Kit)
--[[
	MortarSmoke - the free off-map mortar smoke call for AUTO's road crossing (First Fight round 5, owner 6 Dec 2026).
	SquadServer decides WHEN (6 s before the first-point hold ends, conditions in tryMortarCall); this module only
	plans and lays the screen. It never moves a tank.

	The zone's map data carries everything about the place (no numbers for a front live in code):
	  bound = { roadZ = {z0, z1}, screenZ = z, wind = {wx, wz}, from = {x, z}, look = "WP" | "Acid",
	            tubes = 6, rounds = 2, grow = 2, opaque = 20, fade = 10, rise = 1, cloudR = 7.5 }
	  (world coordinates, like `hold`; the road and the screen run along world X)

	M.Data(zd)                         -> D | nil          the zone's bound data with defaults
	M.Call(D, units, targetPos, zoneY) -> call            plans the impacts, adds the blocking clouds to Battle.Smoke
	                                                       (drifting with the wind), fires one Fx "MortarScreen" to
	                                                       every member. call.GoAt = os.clock() when the middle cloud
	                                                       is 70 % grown; call.FadeAt = when the middle section thins
	M.TopUp(call)                      -> nil             2 more bombs on the middle of the segment, about 10 s more
	                                                       opaque life there (once per call; the caller checks why)
	The client side is StarterPlayerScripts.MortarScreenFX (it builds the wall from the same plan: what blocks is
	what you see).

	Round 5e (owner, 6 Dec 2026): the same call laid on any line or set of points, for holds without `bound` data (the
	ford, zone 3) - between flank guns and the holders, or along the exposed stretch of AUTO's next route:
	M.AreaData(zones)                  -> D | nil          the area's mortar data: the first zone with a `bound` entry
	                                                       (look, tubes, rounds, wind, where the mortars stand)
	M.ScreenAt(D, points, zoneY)       -> call | nil      the points (any order) are chained into at most 3 lines
	                                                       (links of LINK studs or less, MAX_LEN in all); the same
	                                                       Tubes x Rounds bombs, ripples, timings and blocking clouds
	                                                       as Call, spread along the lines; every bomb is its own
	                                                       section (Cap, with the line's Yaw: the client turns its wall
	                                                       puff along the line). call: as Call's, plus Len, Lines, Shots
	M.ScreenLine(D, p0, p1, zoneY)     -> call | nil      ScreenAt on the straight line p0 - p1
	Who may call it, and how often, is SquadServer's (one mortar call per hold, this or the bound's).
]]
local Battle = require(script.Parent.Battle)
-- (weather, owner 10 Dec 2026: the screen's opaque hold x the weather's Smoke, in the plan itself - the blocking
--  clouds and the client's wall both come from it, so what blocks is what you see)
local WxOK, Wx = pcall(require, script.Parent.Weather)
local function smokeK() return WxOK and Wx.Now().Smoke or 1 end
local function wxD(D)
	local k = smokeK()
	if not D or k == 1 or D.Wx then return D end
	local d = table.clone(D)
	d.Opaque = math.max(4, D.Opaque * k); d.Wx = k
	return d
end

local M = {}
local SERIAL = 0
local LEAD = 1.0            -- s from the call to the first tube firing (the request going down the line)
local FLIGHT = { 6.2, 7.0 } -- s launch -> impact (real 15-40 s, shortened for the game: Historian, round 5)
local TUBE_GAP = { 0.25, 0.45 }  -- s between tubes within a ripple (a ragged ripple, not a salvo)
local RIPPLE_GAP = { 3.0, 4.0 }  -- s between ripples
local CLOUD_STEP = 6        -- studs between the server's blocking clouds along the screen (no sight notches)
local MAX_LEN = 80          -- the screen is never longer than this

local function num(v, d) return (typeof(v) == "number" and v == v) and v or d end
local function pair(t)
	if typeof(t) == "table" and typeof(t[1]) == "number" and typeof(t[2]) == "number" then return t[1], t[2] end
	return nil
end
local function rnd(r) return r[1] + math.random() * (r[2] - r[1]) end

function M.Data(zd)
	local b = zd and zd.bound
	if typeof(b) ~= "table" then return nil end
	local r0, r1 = pair(b.roadZ)
	local sz = num(b.screenZ, nil)
	if not r0 or not sz then return nil end
	local wx, wz = pair(b.wind)
	local fx, fz = pair(b.from)
	local D = {
		RoadZ0 = math.min(r0, r1), RoadZ1 = math.max(r0, r1), ScreenZ = sz,
		Wind = Vector3.new(wx or 0, 0, wz or 0),
		Look = b.look == "Acid" and "Acid" or "WP",
		Tubes = math.clamp(math.floor(num(b.tubes, 6)), 1, 8), Rounds = math.clamp(math.floor(num(b.rounds, 2)), 1, 4),
		Grow = math.max(0.5, num(b.grow, 2)), Opaque = math.max(4, num(b.opaque, 20)), Fade = math.max(2, num(b.fade, 10)),
		Rise = math.clamp(num(b.rise, 1), 0.2, 2), R = math.clamp(num(b.cloudR, 7.5), 4, 12),
		Y = num(zd.y, 4),
	}
	D.RoadMid = (D.RoadZ0 + D.RoadZ1) / 2
	-- (+1 / -1: the way from the road to the screen, i.e. toward the enemy)
	D.Sgn = D.ScreenZ < D.RoadMid and -1 or 1
	D.From = fx and Vector3.new(fx, D.Y, fz) or Vector3.new(0, D.Y, D.RoadMid - D.Sgn * 160)
	return D
end

-- ---------- where a bomb comes down ----------
-- The session's U group (like SquadServer's ground rays), and nothing that isn't real ground: no tanks or men, no
-- invisible volumes (the maps' TankNoGo boxes, our gun positions' KeepOut cylinders), no tree crowns or roofs
-- far above the line. (Smoke laid on an invisible part would hang in the air over nothing.)
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.CollisionGroup = Kit.U
local function baseExclude()
	local ex = {}
	for _, f in { workspace:FindFirstChild("Squads"), workspace:FindFirstChild("KeepOut_" .. Kit.UserId), workspace:FindFirstChild("ClientFX") } do table.insert(ex, f) end
	local a = Kit.AreaFolder()
	if a then
		for _, n in { "Zones", "TankNoGo", "Boundary", "Border", "RouteCost" } do local f = a:FindFirstChild(n); if f then table.insert(ex, f) end end
	end
	return ex
end
local function ground(x, z, y)
	local ex = baseExclude()
	for _ = 1, 6 do
		rp.FilterDescendantsInstances = ex
		local h = workspace:Raycast(Vector3.new(x, y + 40, z), Vector3.new(0, -80, 0), rp)
		if not h then break end
		local p = h.Instance
		local bad = not p:IsA("Terrain") and (p.Transparency >= 0.95 or not p.CanCollide or h.Position.Y > y + 12
			or Battle.UnitFromPart(p) ~= nil or Battle.SoldierFromPart(p) ~= nil)
		if not bad then return h.Position end
		table.insert(ex, p)
	end
	return Vector3.new(x, y, z)
end
M.Ground = ground

-- ---------- the call ----------
local function send(plan)
	pcall(Battle.Fx, "MortarScreen", plan)
end

-- one blocking cloud: centred a little above the ground so it covers a hull and its gun from both sides
local function cloud(D, at, t0, t1, now)
	local P = at + Vector3.new(0, D.R * 0.35, 0)
	return Battle.AddSmoke(P, D.R, math.max(1, t1 - t0), math.max(0, t0), D.Grow, D.Wind, D.Fade, true)
end

function M.Call(D, units, targetPos: Vector3, zoneY: number?)
	D = wxD(D)
	local now = os.clock()
	SERIAL += 1
	local y = zoneY or D.Y
	-- the segment: the crossing tanks' spread +-10, out to the target flag +-10 when the target is on the road, and
	-- out to where each tank's line to a target beyond the road meets the screen +-10 (Vienna Play: the platoon
	-- crossed at the west end of a screen laid only over the spots, heading for Deg off to the side)
	local minX, maxX, cx = math.huge, -math.huge, 0
	for _, u in units do minX = math.min(minX, u.Pos.X); maxX = math.max(maxX, u.Pos.X); cx += u.Pos.X end
	cx /= math.max(1, #units)
	local tx = targetPos.X
	local onRoad = math.abs(targetPos.Z - D.RoadMid) < 12
	local x0, x1 = minX - 10, maxX + 10
	local centre = (cx + tx) / 2
	if onRoad then
		x0 = math.min(x0, tx - 10); x1 = math.max(x1, tx + 10)
	else
		local sum, k = 0, 0
		for _, u in units do
			local dz = targetPos.Z - u.Pos.Z
			local f = math.abs(dz) > 1 and (D.ScreenZ - u.Pos.Z) / dz or -1
			if f > 0 and f <= 1 then
				local xc = u.Pos.X + (tx - u.Pos.X) * f
				x0 = math.min(x0, xc - 10); x1 = math.max(x1, xc + 10)
				sum += xc; k += 1
			end
		end
		if k > 0 then centre = sum / k end
	end
	if x1 - x0 > MAX_LEN then
		x0, x1 = centre - MAX_LEN / 2, centre + MAX_LEN / 2
	end
	local len = x1 - x0
	local xm = (x0 + x1) / 2

	-- the bombs: Tubes x Rounds. Road targets spend 3 on end caps (on the road, 20 short of the flag and past each end
	-- of the screen: the flag's own defenders look along the road, not across it)
	local total = D.Tubes * D.Rounds
	local caps = {}
	if onRoad then
		local dir = (tx >= cx) and 1 or -1
		table.insert(caps, tx - dir * 20)
		table.insert(caps, x0 - 8)
		table.insert(caps, x1 + 8)
	end
	local n = math.max(2, total - #caps)
	local slots = {}
	for i = 1, n do
		local x = x0 + (i - 0.5) * len / n + (math.random() - 0.5) * 2.4
		local z = D.ScreenZ + (math.random() - 0.5) * 3
		table.insert(slots, { I = i, X = x, Z = z })
	end
	-- firing order: the first ripple lays every R-th slot from the middle out (the middle first, so the crossing can
	-- start as early as possible), the later ripples fill the gaps, the caps come last
	local R = D.Rounds
	local m = math.floor(n / 2) + 1
	table.sort(slots, function(a, b)
		local ra, rb = (a.I - m) % R, (b.I - m) % R
		if ra ~= rb then return ra < rb end
		return math.abs(a.I - m) < math.abs(b.I - m)
	end)
	for _, x in caps do table.insert(slots, { X = x, Z = D.RoadMid + (math.random() - 0.5) * 3, Cap = true }) end

	local shots, sections = {}, {}
	-- sections of the line: about 20 studs each (one emitter each on the client)
	local nS = math.max(1, math.floor(len / 20 + 0.5))
	for s = 1, nS do sections[s] = { A = x0 + (s - 1) * len / nS, B = x0 + s * len / nS, Z = D.ScreenZ, First = math.huge, Last = 0, Ys = 0, N = 0 } end
	local t = LEAD
	for k, sl in slots do
		local ripple = (k - 1) // D.Tubes
		local tube = (k - 1) % D.Tubes
		if tube == 0 and ripple > 0 then t += rnd(RIPPLE_GAP) - (D.Tubes - 1) * 0.35 end
		if tube > 0 then t += rnd(TUBE_GAP) end
		local land = t + rnd(FLIGHT)
		local P = ground(sl.X, sl.Z, y)
		local shot = { L = t, T = land, P = P, Cap = sl.Cap or nil }
		if sl.Cap then
			table.insert(sections, { A = sl.X - 6, B = sl.X + 6, Z = P.Z, First = land, Last = land, Ys = P.Y, N = 1, Cap = true })
			shot.S = #sections
		else
			local s = math.clamp(math.floor((sl.X - x0) / len * nS) + 1, 1, nS)
			local sec = sections[s]
			sec.First = math.min(sec.First, land); sec.Last = math.max(sec.Last, land); sec.Ys += P.Y; sec.N += 1
			shot.S = s
		end
		table.insert(shots, shot)
	end
	-- each section holds Opaque s after its last bomb has grown, then thins: ragged, at its own moment
	for _, sec in sections do
		if sec.N == 0 then sec.First, sec.Last, sec.N = LEAD + FLIGHT[2], LEAD + FLIGHT[2], 1; sec.Ys = y end
		sec.Y = sec.Ys / sec.N
		sec.Stop = sec.Last + D.Grow + D.Opaque - math.random() * 0.35 * D.Fade
		sec.Ys, sec.N = nil, nil
	end

	-- the server's blocking clouds: every CLOUD_STEP studs along the line (r ~7.5: no gaps to see through), each
	-- starting when the nearest bomb lands, ending with its section
	local clouds = {}
	local mid, midD
	local nC = math.max(2, math.floor((len - 6) / CLOUD_STEP + 0.5) + 1)
	for c = 0, nC - 1 do
		local x = x0 + 3 + c * (len - 6) / (nC - 1)
		-- (the cloud starts when smoke first reaches x: from the earliest burst within reach, not just the nearest
		--  one - with 3 rounds the nearest was often a 3rd-ripple bomb, and the go came 7 s late; Vienna Play)
		local t0, best, bd
		for _, sh in shots do
			if not sh.Cap then
				local d = math.abs(sh.P.X - x)
				if not bd or d < bd then best, bd = sh, d end
				if d <= D.R * 1.2 then
					local at = sh.T + d / 12   -- (the smoke reaches a point between two bursts a moment later)
					if not t0 or at < t0 then t0 = at end
				end
			end
		end
		t0 = t0 or (best.T + bd / 12)
		local s = math.clamp(math.floor((x - x0) / len * nS) + 1, 1, nS)
		local at = ground(x, D.ScreenZ, y)
		local cl = cloud(D, at, t0, sections[s].Stop + D.Fade, now)
		table.insert(clouds, cl)
		if not midD or math.abs(x - xm) < midD then mid, midD = { T0 = t0, S = s, X = x, P = at }, math.abs(x - xm) end
	end
	for _, sh in shots do
		if sh.Cap then table.insert(clouds, cloud(D, sh.P, sh.T, sections[sh.S].Stop + D.Fade, now)) end
	end

	local plan = {
		Id = SERIAL, Look = D.Look, T0 = workspace:GetServerTimeNow(),
		Grow = D.Grow, Opaque = D.Opaque, Fade = D.Fade, Rise = D.Rise, R = D.R, Wind = D.Wind, From = D.From,
		Shots = shots, Sections = sections,
	}
	send(plan)
	return {
		D = D, Y = y, Now = now, X0 = x0, X1 = x1, Mid = mid.P, OnRoad = onRoad, Clouds = #clouds, Shots = #shots,
		GoAt = now + mid.T0 + 0.7 * D.Grow,
		FadeAt = now + sections[mid.S].Stop,
		Flight = (FLIGHT[1] + FLIGHT[2]) / 2,
	}
end

-- ---------- round 5e: a screen on any line ----------
local LINK = 20      -- studs: points this close are chained into one line
function M.AreaData(zones)
	for _, zd in zones or {} do
		local D = M.Data(zd)
		if D then return D end
	end
	return nil
end

local function flatV(p) return Vector3.new(p.X, 0, p.Z) end
function M.ScreenAt(D, points, zoneY: number?)
	if not D or typeof(points) ~= "table" then return nil end
	D = wxD(D)
	local now = os.clock()
	local y = zoneY or D.Y
	-- the points, flat, without near-duplicates
	local pool = {}
	for _, p in points do
		if typeof(p) == "Vector3" then
			local f, dup = flatV(p), false
			for _, q in pool do if (f - q).Magnitude < 4 then dup = true break end end
			if not dup then table.insert(pool, f) end
		end
	 end
	if #pool == 0 then return nil end
	-- chained into lines: each grows at whichever end has the nearest remaining point (LINK studs at most)
	local lines, total = {}, 0
	while #pool > 0 and #lines < 3 and total < MAX_LEN do
		local line = { table.remove(pool, 1) }
		local len = 0
		while #pool > 0 do
			local bi, bd, front
			for i, q in pool do
				local d1, d0 = (q - line[#line]).Magnitude, (q - line[1]).Magnitude
				if d1 <= LINK and (not bd or d1 < bd) then bi, bd, front = i, d1, false end
				if d0 <= LINK and (not bd or d0 < bd) then bi, bd, front = i, d0, true end
			end
			if not bi or total + len + bd > MAX_LEN then break end
			local q = table.remove(pool, bi)
			if front then table.insert(line, 1, q) else table.insert(line, q) end
			len += bd
		end
		-- (a lone point: a short stub across the wind)
		if #line == 1 then
			local w = flatV(D.Wind)
			local a = w.Magnitude > 0.01 and Vector3.new(-w.Unit.Z, 0, w.Unit.X) or Vector3.new(1, 0, 0)
			line = { line[1] - a * 5, line[1] + a * 5 }
			len = 10
		end
		total += len
		table.insert(lines, { P = line, Len = len })
	end
	-- the bombs: Tubes x Rounds, shared out by length (at least one a line), evenly along each
	local nB = D.Tubes * D.Rounds
	local slots, I = {}, 0
	for li, L in lines do
		local k = math.max(1, math.floor(nB * L.Len / math.max(1, total) + 0.5))
		if li == #lines then k = math.max(1, nB - #slots) end
		for j = 1, k do
			local at = (j - 0.5) / k * L.Len + (math.random() - 0.5) * 1.6
			local walked, pos, dir = 0, L.P[#L.P], (L.P[#L.P] - L.P[#L.P - 1]).Unit
			for s = 1, #L.P - 1 do
				local a, b = L.P[s], L.P[s + 1]
				local sl = (b - a).Magnitude
				if at <= walked + sl or s == #L.P - 1 then
					local f = sl > 0 and math.clamp((at - walked) / sl, 0, 1) or 0
					pos, dir = a:Lerp(b, f), sl > 0 and (b - a).Unit or dir
					break
				end
				walked += sl
			end
			I += 1
			local side = Vector3.new(-dir.Z, 0, dir.X)
			local p = pos + side * ((math.random() - 0.5) * 3)
			table.insert(slots, { I = I, X = p.X, Z = p.Z, Yaw = math.atan2(-dir.Z, dir.X), Line = li })
		end
	end
	-- firing order as Call: the first ripple lays every R-th bomb from the middle out, the later ones fill the gaps
	local R, n = D.Rounds, #slots
	local m = math.floor(n / 2) + 1
	table.sort(slots, function(a, b)
		local ra, rb = (a.I - m) % R, (b.I - m) % R
		if ra ~= rb then return ra < rb end
		return math.abs(a.I - m) < math.abs(b.I - m)
	end)
	local shots, sections = {}, {}
	local t = LEAD
	for k, sl in slots do
		local ripple = (k - 1) // D.Tubes
		local tube = (k - 1) % D.Tubes
		if tube == 0 and ripple > 0 then t += rnd(RIPPLE_GAP) - (D.Tubes - 1) * 0.35 end
		if tube > 0 then t += rnd(TUBE_GAP) end
		local land = t + rnd(FLIGHT)
		local P = ground(sl.X, sl.Z, y)
		-- (each bomb its own section: Cap keeps the client's along-X ground creep off it; Yaw turns its puff)
		table.insert(sections, { A = P.X - 4, B = P.X + 4, Z = P.Z, Y = P.Y, First = land, Last = land, Cap = true, Yaw = sl.Yaw,
			Stop = land + D.Grow + D.Opaque - math.random() * 0.35 * D.Fade })
		table.insert(shots, { L = t, T = land, P = P, S = #sections, I = sl.I, Line = sl.Line })
	end
	-- the blocking clouds: every CLOUD_STEP studs along each line, from the earliest burst within reach, ending with
	-- the nearest bomb's section
	local clouds = 0
	local mid, midI
	for li, L in lines do
		local nC = math.max(2, math.floor(L.Len / CLOUD_STEP + 0.5) + 1)
		for c = 0, nC - 1 do
			local at = c / (nC - 1) * L.Len
			local walked, x = 0, L.P[#L.P]
			for s = 1, #L.P - 1 do
				local a, b = L.P[s], L.P[s + 1]
				local sl = (b - a).Magnitude
				if at <= walked + sl or s == #L.P - 1 then x = a:Lerp(b, sl > 0 and math.clamp((at - walked) / sl, 0, 1) or 0) break end
				walked += sl
			end
			local t0, best, bd
			for _, sh in shots do
				if sh.Line == li then
					local d = (flatV(sh.P) - x).Magnitude
					if not bd or d < bd then best, bd = sh, d end
					if d <= D.R * 1.2 then
						local a2 = sh.T + d / 12
						if not t0 or a2 < t0 then t0 = a2 end
					end
				end
			end
			if best then
				t0 = t0 or (best.T + bd / 12)
				local g = ground(x.X, x.Z, y)
				cloud(D, g, t0, sections[best.S].Stop + D.Fade, now)
				clouds += 1
				-- (the go: when the middle of the first line has grown)
				if li == 1 and (not midI or math.abs(c - (nC - 1) / 2) < midI) then mid, midI = { T0 = t0, S = best.S, P = g }, math.abs(c - (nC - 1) / 2) end
			end
		end
	end
	if not mid then return nil end
	SERIAL += 1
	send({
		Id = SERIAL, Look = D.Look, T0 = workspace:GetServerTimeNow(), Line = true,
		Grow = D.Grow, Opaque = D.Opaque, Fade = D.Fade, Rise = D.Rise, R = D.R, Wind = D.Wind, From = D.From,
		Shots = shots, Sections = sections,
	})
	local first, last = lines[1].P[1], lines[1].P[#lines[1].P]
	return {
		D = D, Y = y, Now = now, Mid = mid.P, Clouds = clouds, Shots = #shots, Len = total, Lines = #lines,
		P0 = first, P1 = last,
		GoAt = now + mid.T0 + 0.7 * D.Grow,
		FadeAt = now + sections[mid.S].Stop,
		Flight = (FLIGHT[1] + FLIGHT[2]) / 2,
	}
end
function M.ScreenLine(D, p0: Vector3, p1: Vector3, zoneY: number?)
	local d = flatV(p1 - p0)
	if d.Magnitude < 1 then return M.ScreenAt(D, { p0 }, zoneY) end
	local n = math.max(1, math.ceil(math.min(d.Magnitude, MAX_LEN) / 6))
	local pts = {}
	for k = 0, n do table.insert(pts, p0 + d.Unit * math.min(d.Magnitude, MAX_LEN) * (k / n)) end
	return M.ScreenAt(D, pts, zoneY)
end

-- two more bombs on the middle of the segment (keeping a screen up with "moderate fire": the Historian's doctrine
-- note): about 10 s more opaque smoke where they land
function M.TopUp(call)
	if not call or call.ToppedUp then return end
	call.ToppedUp = true
	local D, now = call.D, os.clock()
	SERIAL += 1
	local mx = call.Mid.X
	local shots = {}
	local t = 0.6
	local last = 0
	for k, dx in { -3, 3 } do
		if k > 1 then t += rnd(TUBE_GAP) end
		local land = t + rnd(FLIGHT)
		last = math.max(last, land)
		table.insert(shots, { L = t, T = land, P = ground(mx + dx + (math.random() - 0.5) * 2, D.ScreenZ + (math.random() - 0.5) * 2, call.Y), S = 1 })
	end
	local hold = 10 * (D.Wx or 1)
	local stop = last + D.Grow + hold
	local sec = { A = mx - 9, B = mx + 9, Z = D.ScreenZ, First = shots[1].T, Last = last, Y = (shots[1].P.Y + shots[2].P.Y) / 2, Stop = stop }
	for _, dx in { -6, 0, 6 } do
		local at = ground(mx + dx, D.ScreenZ, call.Y)
		cloud(D, at, shots[1].T + math.abs(dx) / 12, stop + D.Fade, now)
	end
	send({
		Id = SERIAL, Look = D.Look, T0 = workspace:GetServerTimeNow(), TopUp = true,
		Grow = D.Grow, Opaque = hold, Fade = D.Fade, Rise = D.Rise, R = D.R, Wind = D.Wind, From = D.From,
		Shots = shots, Sections = { sec },
	})
end

return M

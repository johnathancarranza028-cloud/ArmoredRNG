--[[
	PathFollow: how a self-driving hull follows its route (pathfinding Phase 1/1b, 12 Dec 2026; spec
	"AI Pathfinding and Confidence 2026-12-12" section 3 Part 1). Used by the platoon (SquadServer.drive) and by the
	enemy, our support tanks and the ARV (EnemyArmor.drive). Server-wide; everything per tank lives on the unit table.

	Why: a route was string-pulled into long straight legs and driven corner to corner. The tank didn't slow before a
	corner (its braking looked only at the whole route left), turned only once 3 studs from it, overshot 6-13 studs into
	the outer wall of a street, crept round and accelerated again; it arrived at every slot facing whichever way the
	route ran and shuffled on the spot to turn. Now:

	At plan time
	  PF.LeadIn(from, pts, goal, yaw, o)  a point 5-7 studs behind a slot along its facing, so the hull drives in facing
	                                      the right way (generalises CraterUse.LeadIn); not when it comes from in front
	  PF.Prepare(from, pts, o)            corner pads (a corner next to a wall moved out until half the hull + 1 clears
	                                      it) and fillets (each corner an arc, R = clamp(0.4 x shorter leg, R_TURN, 8),
	                                      points every 2 studs, kept sharp where the arc isn't clear: tight streets)
	  PF.NewCorridor(g, goal, units, r) / PF.Group(u, from, goal, o, route)   (Phase 1b) one path-finder route for a zone
	                                      group; each tank drives its own lane beside it (single file where it is narrow)
	Every frame
	  PF.Advance(u, path) -> remain       drops the points the hull has passed (projection, not a 3-stud radius)
	  PF.Step(u, dt, path, remain, top, c) -> desired, err, steer, vt
	                                      pure pursuit at a carrot L = clamp(2 + 0.4 x speed, 3, 9) studs along the route;
	                                      speed capped by every corner ahead (v^2 = vc^2 + 2 A_DEC d, vc = sqrt(A_LAT R));
	                                      calm wall feelers (only under half the hull + 0.6, at most 25 deg, over 0.3 s)
	Switch: workspace attribute NavSmoothOff = true -> the old driving, exactly as before (A/B and kill switch).
	NavProbe (workspace attribute, Play only): <P|E|S>_Dist, _HeadDeg, _Weaves, _Stops, _MoveT, _SpdT per 0.25 s sample.
]]
local Steer = require(script.Parent:WaitForChild("Steer"))
local Nav = require(script.Parent:WaitForChild("TankNav"))
local PF = {}
PF.A_LAT = 6         -- studs/s^2 sideways in a curve: corner speed sqrt(A_LAT x R)
PF.A_DEC = 5         -- studs/s^2 braking into a corner (gentler than the 9 of a full stop)
PF.R_TURN = Steer.R_MIN
PF.R_MAX = 8
PF.ARC_STEP = 2
PF.LANE_SPAN = 2.2   -- (1b) studs between two hulls side by side
PF.FILE_GAP = 12     -- (1b) single file: studs nose to nose (support tanks' follow rows use 12 too)
local TAU = math.pi * 2
local function wrap(a) return (a + math.pi) % TAU - math.pi end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function yawOf(v) return math.atan2(-v.X, -v.Z) end
local UP = Vector3.yAxis

-- (on only where TankNav.SmoothOn says: not shipped on until it passes the Phase 1 bars - see TankNav.SMOOTH)
function PF.On() return Nav.SmoothOn() end

-- corner radius of each prepared point (path table -> { [point] = R }); points nobody prepared are judged by angle
local radii = setmetatable({}, { __mode = "k" })
local sharps = setmetatable({}, { __mode = "k" })   -- path table -> { [point] = true }: corners left sharp

local function halfOf(u)
	if u.PFHalf then return u.PFHalf end
	local hs = u.Model and u.Model:GetAttribute("HullSize")
	u.PFHalf = typeof(hs) == "Vector3" and hs.X / 2 or 2.3
	return u.PFHalf
end
PF.HalfOf = halfOf

-- ---------- plan time ----------
local function sideHit(p, dir, len, ray)
	local r = workspace:Raycast(p + Vector3.new(0, 1.6, 0), dir * len, ray)
	if r and math.abs(r.Normal.Y) < 0.5 then return r.Distance end
	return nil
end
-- (not o.Avoid: "Exposed" ground is a cost the path-finder has already paid along this route; refusing every curve
--  or lane that touches it left every Kursk corner sharp and every lane unused - first Play test, 12 Dec)
local function legOK(a, b, o, noClear)
	-- (a goal across the map - a route that failed falls back to a straight line - isn't a leg to curve or offset, and
	--  a shapecast over 1024 studs throws: it killed the plan thread at session start, first Play test 12 Dec)
	if flat(b - a).Magnitude > 200 then return false end
	if o.Clear and not noClear and not o.Clear(a, b) then return false end
	if Nav.CrossesRiver(a, b, 2) or Nav.CrossesLabel(a, b, "TankNoGo") then return false end
	if o.Blocked and o.Blocked(a, b) then return false end
	return true
end
-- a corner the path-finder put hard against a wall: pushed out until half the hull + 1 stud clears it
local function pad(a, b, c, o)
	local need = (o.Half or 2.3) + 1
	local d1, d2 = flat(b - a), flat(c - b)
	if d1.Magnitude < 0.1 or d2.Magnitude < 0.1 then return b end
	local h = d1.Unit + d2.Unit
	if h.Magnitude < 0.2 then return b end
	local side = h.Unit:Cross(UP)
	local dl, dr = sideHit(b, side, need, o.Ray), sideHit(b, -side, need, o.Ray)
	if (dl == nil) == (dr == nil) then return b end      -- (clear both sides, or a gap too narrow to centre in: leave it)
	local near = dl or dr
	local away = dl and -side or side
	local push = need - near
	local far = sideHit(b, away, need + push, o.Ray)
	if far then push = math.min(push, (far - near) / 2) end   -- (walls both sides: the middle)
	if push < 0.3 then return b end
	local q = b + away * push
	if o.Ground then q = o.Ground(q + Vector3.new(0, 2, 0)) or q end
	if math.abs(q.Y - b.Y) > 2 or not legOK(a, q, o) or not legOK(q, c, o) then return b end
	Nav.Count("Pads")
	return q
end

-- pts (not including from) -> the prepared route (and its corner radii)
-- o: Clear(a, b), Ground(p)?, Avoid?, Blocked?, Ray (RaycastParams for the pads), Half (hull half-width)
function PF.Prepare(from, pts, o)
	if not (PF.On() and pts and #pts > 0) then return pts end
	local P = { from }
	for _, p in pts do table.insert(P, p) end
	-- corner pads
	if o.Ray then for i = 2, #P - 1 do P[i] = pad(P[i - 1], P[i], P[i + 1], o) end end
	local R, SH = {}, {}
	local out = {}
	for i = 2, #P do
		local b = P[i]
		if i == #P then table.insert(out, b) break end
		local a, c = P[i - 1], P[i + 1]
		local va, vb = flat(b - a), flat(c - b)
		local la, lb = va.Magnitude, vb.Magnitude
		if la < 0.2 or lb < 0.2 then table.insert(out, b) continue end
		local da, db = va / la, vb / lb
		local th = math.acos(math.clamp(da:Dot(db), -1, 1))
		if th < math.rad(10) then table.insert(out, b) continue end
		local done = false
		if th < math.rad(150) then
			local tn = math.tan(th / 2)
			local r = math.clamp(0.4 * math.min(la, lb), PF.R_TURN, PF.R_MAX)
			local t = r * tn
			local tmax = 0.48 * math.min(la, lb)
			if t > tmax then t = tmax; r = t / tn end
			if r >= PF.R_TURN * 0.6 then
				local t1 = b - da * t + Vector3.new(0, (a.Y - b.Y) * t / la, 0)
				local t2 = b + db * t + Vector3.new(0, (c.Y - b.Y) * t / lb, 0)
				local inner = db - da * da:Dot(db)
				inner = inner.Magnitude > 1e-3 and inner.Unit or da:Cross(UP)
				local ctr = flat(t1) + inner * r
				local v1, v2 = flat(t1) - ctr, flat(t2) - ctr
				local sn = math.sin(th)
				local n = math.max(2, math.ceil(r * th / PF.ARC_STEP))
				local arc = { t1 }
				for k = 1, n - 1 do
					local f = k / n
					local q = ctr + (v1 * math.sin((1 - f) * th) + v2 * math.sin(f * th)) / sn
					table.insert(arc, Vector3.new(q.X, t1.Y + (t2.Y - t1.Y) * f, q.Z))
				end
				table.insert(arc, t2)
				local mid = arc[math.ceil(#arc / 2)]
				-- (only if the hull fits along the curve: a curve that cuts the inside of a street corner stays sharp)
				if legOK(t1, mid, o) and legOK(mid, t2, o) then
					for _, q in arc do table.insert(out, q); R[q] = r end
					done = true
					Nav.Count("Fillets")
				end
			end
		end
		if not done then table.insert(out, b); R[b] = PF.R_TURN; SH[b] = true; Nav.Count("SharpCorners") end
	end
	radii[out] = R
	sharps[out] = SH
	return out
end

-- arrive facing the slot's way: a lead-in point 5-7 studs behind it, unless the last leg already runs that way or
-- comes from in front (then the shuffle on the spot is the lesser evil). o: Ground(p), Open(p, yaw), Clear(a, b)
function PF.LeadIn(from, pts, goal, yaw, o)
	if not (PF.On() and yaw and pts and #pts > 0) then return pts end
	if flat(goal - from).Magnitude < 10 then return pts end
	local f = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local prev = #pts > 1 and pts[#pts - 1] or from
	local d = flat(goal - prev)
	if d.Magnitude < 0.5 then return pts end
	local dot = d.Unit:Dot(f)
	if dot > math.cos(math.rad(22)) or dot < -0.3 then return pts end
	for _, back in { 6, 7.5, 5 } do
		local q = goal - f * back
		local g = o.Ground(Vector3.new(q.X, goal.Y + 2, q.Z))
		if g and math.abs(g.Y - goal.Y) < 2 and flat(g - prev).Magnitude > 4 and o.Open(g, yaw) and legOK(prev, g, o) and legOK(g, goal, o) then
			local out = table.clone(pts)
			table.insert(out, #out, g)
			Nav.Count("LeadIns")
			return out
		end
	end
	return pts
end

-- ---------- Phase 1b: one corridor per zone group, a lane each ----------
-- The whole platoon used to plan its own route to the same flag: one path-finder call per tank, and all of them in
-- one lane, nose to tail. Now the tank nearest the group's middle plans the corridor; the others take lanes beside
-- it (0, -1, +1, front tanks first), merging into the corridor where a lane isn't clear (gaps, bridges, streets).
function PF.NewCorridor(g, goal, units, claimR)
	g.PFC = nil
	if not PF.On() then return end
	local list = {}
	for _, u in units do
		if not u.Destroyed and u.Pos and not u.Possessed and flat(u.Pos - goal).Magnitude >= claimR then table.insert(list, u) end
	end
	if #list < 2 then return end
	local mid = Vector3.zero
	for _, u in list do mid += u.Pos end
	mid /= #list
	local lead = list[1]
	for _, u in list do if flat(u.Pos - mid).Magnitude < flat(lead.Pos - mid).Magnitude then lead = u end end
	-- (each takes the lane on its own side of the platoon's line of advance, so no two routes cross; one in the middle
	--  follows the lead in single file)
	local f = flat(goal - mid)
	f = f.Magnitude > 0.1 and f.Unit or Vector3.new(0, 0, -1)
	local side = f:Cross(UP)
	local lanes = { [lead] = 0 }
	for _, u in list do
		if u ~= lead then
			local lat = flat(u.Pos - lead.Pos):Dot(side)
			lanes[u] = math.abs(lat) < 3 and 0 or (lat > 0 and 1 or -1)
		end
	end
	g.PFC = { Goal = goal, Lanes = lanes, Lead = lead, T = os.clock() }
end
-- the lane path for u beside corridor C, or nil (too far from it, or not clear: plan its own)
local function lanePath(C, u, from, o)
	local P = { C.From }
	for _, p in C.Pts do table.insert(P, p) end
	if #P < 2 then return nil end
	local bestD, bestK = math.huge, 1
	for k = 1, #P - 1 do
		local a, b = P[k], P[k + 1]
		local ab = flat(b - a)
		local l2 = ab:Dot(ab)
		local t = l2 > 1e-3 and math.clamp(flat(from - a):Dot(ab) / l2, 0, 1) or 0
		local d = flat(from - a:Lerp(b, t)).Magnitude
		if d < bestD then bestD, bestK = d, k end
	end
	if bestD > 30 then Nav.Count("LaneFar") return nil end
	local off = (C.Lanes[u] or 0) * ((o.Half or 2.3) * 2 + PF.LANE_SPAN)
	local out, prev, merged = {}, from, 0
	for k = bestK + 1, #P do
		local p = P[k]
		local dIn = flat(p - P[k - 1])
		local dOut = k < #P and flat(P[k + 1] - p) or dIn
		dIn = dIn.Magnitude > 0.05 and dIn.Unit or Vector3.zero
		dOut = dOut.Magnitude > 0.05 and dOut.Unit or dIn
		local s = dIn + dOut
		s = s.Magnitude > 0.1 and s.Unit:Cross(UP) or dIn:Cross(UP)
		local q = p
		if off ~= 0 then
			local g = o.Ground(p + s * off + Vector3.new(0, 2, 0))
			if g and math.abs(g.Y - p.Y) < 2.5 and o.Open(g) and legOK(prev, g, o, prev == from) then q = g else merged += 1 end
		end
		-- (the first leg starts inside the platoon's own parking: the hull check there met its mates, and every lane
		--  was refused - the drive's road courtesy deals with mates)
		-- (a corridor point after a corridor point is the lead's own route: not checked again - the hull check refused
		--  the Kursk camp gap the path-finder had found, and every lane fell back to its own route; 12 Dec)
		if q == p and prev ~= P[k - 1] and not legOK(prev, p, o, prev == from) then Nav.Count("LaneBlocked") return nil end
		table.insert(out, q)
		prev = q
	end
	if merged > 0 then Nav.Count("LaneMerges", merged) end
	return out
end
-- route(from, goal, o) is TankNav.Route. Returns what it returns.
function PF.Group(u, from, goal, o, route)
	local g = u.Group
	local C = g and g.PFC
	if not (PF.On() and C and not o.Urgent and C.Lanes[u] and flat(C.Goal - goal).Magnitude < 1.5) then return route(from, goal, o) end
	-- (the planner hasn't started within 0.3 s - its own goal didn't change, so it never re-planned: this one plans)
	local t0 = os.clock()
	while not C.Pts and not C.Failed and C.Lead ~= u do
		if not C.Busy and os.clock() - t0 > 0.3 then C.Lead = u break end
		if os.clock() - t0 > 6 or g.PFC ~= C then break end
		task.wait(0.1)
	end
	if C.Lead == u and not C.Pts then
		C.Busy = true
		local pts, partial = route(from, goal, o)
		C.Busy = false
		if pts and not partial then C.Pts, C.From = pts, from; Nav.Count("Corridors") else C.Failed = true end
		return pts, partial
	end
	local lp = C.Pts and lanePath(C, u, from, o)
	if lp then Nav.Count("LanePaths") return lp, false end
	return route(from, goal, o)
end

-- ---------- every frame ----------
-- drops the points behind the hull; -> distance left along the route
function PF.Advance(u, path)
	if not PF.On() then
		while #path > 1 and flat(path[1] - u.Pos).Magnitude < 3 do table.remove(path, 1) end
	else
		if u.PFPath ~= path then u.PFPath = path; u.PFPrev = u.Pos end
		while #path > 1 do
			local b = path[1]
			local db = flat(b - u.Pos).Magnitude
			local passed = db < 1.5
			if not passed and db < 14 then
				-- past the corner's bisector: on the far side of the line through b, square to the route there
				local n1, n2 = flat(b - (u.PFPrev or u.Pos)), flat(path[2] - b)
				local n = (n1.Magnitude > 0.05 and n1.Unit or Vector3.zero) + (n2.Magnitude > 0.05 and n2.Unit or Vector3.zero)
				passed = n.Magnitude > 0.05 and flat(u.Pos - b):Dot(n) > 0
			end
			if not passed then break end
			u.PFPrev = table.remove(path, 1)
		end
	end
	local remain = flat(path[1] - u.Pos).Magnitude
	for k = 1, #path - 1 do remain += flat(path[k + 1] - path[k]).Magnitude end
	return remain
end

-- the carrot: L studs along the route ahead of the hull's projection onto it
-- (never past a corner left sharp, or a sharp bend nobody prepared: the carrot would cut the inside of it, and the
--  path-finder's corners hug the walls by only half a hull - it waits at the corner until the hull is past it)
local function carrot(u, path, L)
	local a = u.PFPrev or u.Pos
	local ab = flat(path[1] - a)
	local lab = ab.Magnitude
	local need = L + (lab > 0.05 and math.clamp(flat(u.Pos - a):Dot(ab) / lab, 0, lab) or 0)
	local SH, R = sharps[path], radii[path]
	local p0 = a
	for k = 1, #path do
		local p1 = path[k]
		local l = flat(p1 - p0).Magnitude
		if need <= l then return p0:Lerp(p1, l > 1e-3 and need / l or 1) end
		if k < #path then
			local corner = SH and SH[p1]
			if not corner and not (R and R[p1]) then
				local d1, d2 = flat(p1 - p0), flat(path[k + 1] - p1)
				corner = d1.Magnitude > 0.1 and d2.Magnitude > 0.1 and d1.Unit:Dot(d2.Unit) < 0.87
			end
			if corner then return p1 end
		end
		need -= l
		p0 = p1
	end
	return path[#path]
end

-- the fastest speed that still slows to every corner ahead in time
local function cornerCap(u, path, top)
	local R = radii[path]
	local v = math.huge
	local d = flat(path[1] - u.Pos).Magnitude
	local horizon = top * top / (2 * PF.A_DEC) + 4
	local prev = u.PFPrev or u.Pos
	for k = 1, #path - 1 do
		if d > horizon then break end
		local p = path[k]
		local r = R and R[p]
		if not r then
			-- (a point nobody prepared - a side step round a parked hull, a detour: judged by its angle)
			local d1, d2 = flat(p - (k == 1 and prev or path[k - 1])), flat(path[k + 1] - p)
			if d1.Magnitude > 0.1 and d2.Magnitude > 0.1 and d1.Unit:Dot(d2.Unit) < 0.96 then r = PF.R_TURN + 1.5 end
		end
		if r then
			local vc = math.max(Steer.CREEP, math.sqrt(PF.A_LAT * r))
			v = math.min(v, math.sqrt(vc * vc + 2 * PF.A_DEC * math.max(d - 1, 0)))
		end
		d += flat(path[k + 1] - p).Magnitude
	end
	return v
end

-- NavProbe driving telemetry, every 0.25 s per hull
local function probe(u, dt, top, key)
	local s = u.PFProbe
	if not s then s = { T = 0, Yaw = u.Yaw, Pos = u.Pos, Sign = 0, StopT = 0 }; u.PFProbe = s end
	s.T += dt
	if s.T < 0.25 then return end
	local T = s.T
	s.T = 0
	local dy = wrap(u.Yaw - s.Yaw)
	s.Yaw = u.Yaw
	local moved = flat(u.Pos - s.Pos).Magnitude
	s.Pos = u.Pos
	if moved > 20 then return end   -- (a teleport, a respawn)
	Nav.Count(key .. "_Dist", moved)
	Nav.Count(key .. "_HeadDeg", math.deg(math.abs(dy)))
	local rate = dy / T
	if math.abs(rate) > math.rad(10) then
		local sg = rate > 0 and 1 or -1
		if s.Sign ~= 0 and sg ~= s.Sign then Nav.Count(key .. "_Weaves") end
		s.Sign = sg
	end
	local spd = math.abs(u.Speed or 0)
	if spd > 1 then
		Nav.Count(key .. "_MoveT", T); Nav.Count(key .. "_SpdT", T * math.min(1, spd / math.max(top, 0.1)))
		s.StopT = 0; s.Stopped = nil
	elseif not (u.HaltUntil and os.clock() < u.HaltUntil) then
		s.StopT += T
		if s.StopT >= 0.5 and not s.Stopped then
			s.Stopped = true; Nav.Count(key .. "_Stops")
			Nav.Log(string.format("stop %s at (%.0f, %.0f) yield %s laneBlock %s halt %s", key, u.Pos.X, u.Pos.Z,
				tostring(u.Yielding ~= nil), tostring(u.LaneBlocker ~= nil), tostring(u.HaltUntil ~= nil and os.clock() < u.HaltUntil)))
		end
	end
end

-- c: Brake, Turn (max yaw rate), FDeg (heading error that stops it), Floor (least speed factor), Feel (wall
-- feelers), Ray, SkipRev (skip an in-between point inside the turning circle), Key ("P" / "E" / "S" for NavProbe)
function PF.Step(u, dt, path, remain, top, c)
	local on = PF.On()
	local look = Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local tgt = path[1]
	if on then
		tgt = carrot(u, path, math.clamp(2 + 0.4 * math.abs(u.Speed or 0), 3, 9))
		-- (facing well away from the route - setting off, after a halt: a 3-stud carrot sat inside the turning circle,
		--  Steer.Approach chose to reverse, the mates parked behind blocked it and it wedged. Look 9 studs ahead to
		--  swing round forwards, as the old far waypoint did - first Kursk Play test, 12 Dec)
		if math.abs(wrap(yawOf(flat(tgt - u.Pos)) - u.Yaw)) > math.rad(45) then tgt = carrot(u, path, 9) end
	end
	local to = flat(tgt - u.Pos)
	local desired = yawOf(to)
	u.Shuffling = nil
	-- feel for walls beside the front half of the hull and steer away from them
	if c.Feel and remain > 5 then
		local right = look:Cross(UP)
		local push = 0
		local len = on and halfOf(u) + 0.6 or 3.4
		for _, side in { -1, 1 } do
			local r = workspace:Raycast(u.Pos + Vector3.new(0, 1.4, 0) + look * 2.5, right * side * len, c.Ray)
			if r and math.abs(r.Normal.Y) < 0.5 then push += side * (1 - r.Distance / len) end
		end
		if on then
			-- (calm: only when the wall is closer than half the hull + 0.6, at most 25 degrees, eased over 0.3 s -
			--  the old +-40 degrees with no damping weaved in 6-stud bocage gaps)
			u.PFPush = (u.PFPush or 0) + (push - (u.PFPush or 0)) * math.min(1, dt / 0.3)
			desired += math.clamp(u.PFPush, -1, 1) * math.rad(25)
		else
			desired += push * math.rad(40)
		end
	else
		u.PFPush = 0
	end
	local err = wrap(desired - u.Yaw)
	-- (backing off from a shooter: legs away from him are reversed, nose on him - berr = the tail's error)
	local steer, berr = Steer.Approach(u, wrap(yawOf(to) - u.Yaw), to.Magnitude, #path == 1, remain)
	if berr then err = berr end
	local f0 = u.SteerForce
	Steer.Track(u, dt, err)
	if u.SteerForce ~= f0 and u.SteerForce and workspace:GetAttribute("NavProbe") then
		-- (NavProbe: where and why each wedge happens)
		local ahead = workspace:Raycast(u.Pos + Vector3.new(0, 1.4, 0), look * 5, c.Ray)
		Nav.Log(string.format("wedge %s at (%.0f, %.0f) spd %.1f lastVt %.1f err %.0f pts %d carrot %.1f wall %s why %s", c.Key or "?",
			u.Pos.X, u.Pos.Z, u.Speed or 0, u.SteerLastVt or 0, math.deg(err), #path, to.Magnitude, ahead and ahead.Instance:GetFullName() or "-", tostring(u.NavWhy)))
	end
	u.Yaw += Steer.Turn(err, u.Speed, c.Turn, dt)
	local factor = math.clamp(1 - math.abs(err) / c.FDeg, c.Floor, 1)
	local vt = math.min(top * factor, math.sqrt(2 * c.Brake * math.max(remain - (u.HDSeat and 0.1 or 0.4), 0)))
	if on then vt = math.min(vt, cornerCap(u, path, top)) end
	-- no pivoting: an in-between point that has ended up inside the turning circle (beside the hull) isn't worth a
	-- reversing swing: skip on to the next one instead of shunting back and forth for it
	if c.SkipRev and steer == "rev" and #path > 1 and to.Magnitude < 7 then
		table.remove(path, 1); u.SteerRev = nil; steer = "fwd"
	end
	if steer == "back" then vt = Steer.BackSpeed(err, remain, top, c.Brake)
	elseif steer == "rev" then vt = -Steer.CREEP * 1.2
	elseif steer == "arrive" then vt = 0; u.Arrived = true; u.Path = nil
	elseif math.abs(err) > math.rad(8) then vt = math.max(vt, math.min(Steer.CREEP, top)) end
	if c.Key and workspace:GetAttribute("NavProbe") then probe(u, dt, top, c.Key) end
	return desired, err, steer, vt
end

return PF

--[[
	AutoRoute - AUTO's route check before it leaves a hold (owner, 6 Dec 2026, "Check the route too"; First Fight
	round 5e). SquadServer's hold loop decides WHEN (each hold's end, after any flank wait) and WHAT to do about it
	(smoke on the route, another point, or wait - all inside FLANK_WAIT_MAX); this module only looks.

	The route is the one the tanks will drive: TankNav.Route with SquadServer's own costs (the same call as a tank's
	plan()), from the holder nearest the next point to that point's flag. Samples every STEP studs along it, on the
	ground, from SKIP_START studs out (the held spot itself is the flank wait's business) to SKIP_END studs short of
	the flag (inside CAP_R it is the capture fight itself). A known enemy gun (AutoHold's rule: alive, spotted by our
	side, within FLANK_R of the sample) covers the route when it sees MIN_SEEN samples or more at hull height (hull
	centre or top: a ray from its eye with nothing in between, smoke across the line blocks). Our own tanks are left
	out of the rays (they move).

	M.Init(ctx)                               flat, groundAt, TC, routeOpts (SquadServer's TankNav options)
	M.Route(from, goal) -> points, found      the route (from first); a straight line if TankNav finds none
	M.Samples(route, goal) -> {Vector3}       (round 5f: at least MIN_SAMPLES on a short route - see Samples)
M.SampleInfo(samples) -> { Step, Len, SkipEnd, MinSeen, Dist }
M.PlatoonSpeed(sq) -> studs/s           (round 5g) the slowest live mobile tank's top speed x DRIVE_EFF
M.SmokeAt(a, b, t) -> bool               (round 5g) a cloud across a - b at time t (Battle.SmokeBlocks at t)
Exposure (round 5g): a line through smoke counts as seen unless the cloud still stands across it when the platoon
  would be at that sample (see DRIVE_EFF); ex.Screened / ex.ScreenedNames: guns kept off the route only by such smoke.
  ex.Speed: the speed used.
	M.Exposure(sq, samples, force?) -> ex    { N, Known, Revealed, Names = {..}, Guns = { {O, Seen = {i}} }, Exposed = { [i] = {gun pos} } }
	                                          force (a Studio test): blocked by the nearest live enemy if nothing is
	M.RouteScreen(samples, ex, goal?) -> {Vector3}   (goal: the next flag - round 5f, below) where a screen goes: SCREEN_OFF studs from each exposed sample toward the
	                                          guns that see it (and PAD samples either side, carried on along the route's
	                                          line past its first or last sample), in route order, MAX_LEN studs at most
	Round 5f (Director, 6 Dec 2026): the guns counted are the known ones (AutoHold's rule) AND every gun that has given
	itself away by firing this battle, looked for at the spot it last fired from (AutoHold.RevealedGuns). In round 5e
	every natural run logged "0 guns, go" and then lost tanks on that route to emplaced guns that had been firing for
	minutes but were never spotted. ex.Known / ex.Revealed: how many of each cover the route. RouteScreen's goal: a
	screen that runs to the last sample goes on beside the route to the flag itself.
	M.HolderScreen(list) -> {Vector3}         ... between flank guns and the holders they see (AutoHold.FlankGuns' list):
	                                          HOLDER_OFF studs out toward each gun, 5 studs either side of the line
Round 5h (Director, 7 Dec 2026):
  * per tank: Exposure judges each line once per tank that will drive the route ("riders"), at THAT tank's arrival
    time - its own top speed x SpeedMul x DRIVE_EFF, starting from its own spot (Lead: how much farther it is from
    the flag than the route's start, straight lines). A gun covers the route when it covers any rider; a line
    screened for a fast tank can be seen by a slow one that gets there after the cloud thins.
    M.GoTanks(sq) -> go, out             who drives out at "go": every live tank but those knocked out, repairing
                                          (hp < 0.3, or in camp under 0.85), in camp, immobile, on a manual order or
                                          driven by the player (out[u] = why)
    M.Riders(sq, info?, list?) -> riders  { U, Name, Speed, Lead } (list: those tanks; default GoTanks)
    M.TankName(u) "T34 #3"   M.TankSay(ex) "; per tank: ...; out: ..."   ex.Riders, ex.Out, ex.Speed (the slowest)
  * RouteScreen lays a screen on EACH side of the route when its guns sit on both sides and the two fit MortarSmoke's
    80 studs (full, or cut to the seen stretch +-1 sample); else on the side with more guns. ex.ScreenSay says which.
]]
local Battle = require(script.Parent.Battle)
local AutoHold = require(script.Parent.AutoHold)
local TankNav = require(game.ServerStorage.Combat.TankNav)

local M = {}
local C
M.STEP = 10          -- studs between route samples
M.MAX_SAMPLES = 36   -- (360 studs of route)
M.SKIP_START = 8
M.SKIP_END = 30
M.MIN_SEEN = 2       -- a gun covers the route when it sees this many samples (about 20 studs of it)
-- (round 5f, short bounds: see Samples)
M.MIN_SAMPLES = 6    -- every route gets this many samples when it is long enough for them
M.STEP_MIN = 4       -- the closest the samples come together on a short route
M.END_MIN = 12       -- how far SKIP_END shrinks on a short route (studs of route left to the flag)
M.MIN_SEEN_LEN = 11  -- a gun must see about this much of the route (and MIN_SEEN samples) to cover it: 2 samples at
                     -- STEP 6-10, 3 at STEP 4
local meta = setmetatable({}, { __mode = "k" })   -- samples list -> { Step, Len, SkipEnd, MinSeen, Dist }
-- (round 5g, smoke that thins first - Director, 7 Dec 2026: a line through smoke used to read "not seen", so a route
--  checked through the hold's own screen logged "0 guns, go" and the tanks drove out as it thinned. Now each gun's
--  line to a sample is judged at the moment the platoon would be there: START_T to get moving, the route so far at
--  the slowest live tank's top speed x DRIVE_EFF, and PASS_T to get by. A cloud that still stands across the line then
--  screens it; one that has thinned or blown off by then does not. Any cloud counts, whoever laid it: what matters
--  is whether it is still there. DRIVE_EFF 0.6: AUTO's tanks drive the route with turns, slopes and waypoint
--  slow-downs, and come out of their spots in reverse - and a slow guess only makes the check stricter.)
M.DRIVE_EFF = 0.6
M.START_T = 3        -- s from "go" to the platoon moving (orders, reversing out of the spots)
M.PASS_T = 3         -- s to drive by a sample (a hull and a half at 6 studs/s)
M.SPEED_MIN = 3      -- studs/s: never assume the platoon slower than this
M.SCREEN_OFF = 14    -- studs from the exposed stretch toward the guns
M.PAD = 2            -- samples either side of an exposed one the screen also covers
M.HOLDER_OFF = 16    -- studs from a held spot toward the gun that sees it
local MAX_LEN = 80   -- MortarSmoke's longest screen

function M.Init(ctx) C = ctx end
-- (step 3, 11 Dec 2026: the ground along the route - roads x1.25, soft ground by flotation - in each tank's speed)
local GroundSys = require(script.Parent.Ground)

local function nameOf(o) return o.Model and o.Model.Name or "gun" end

function M.Route(from: Vector3, goal: Vector3)
	local ok, pts = pcall(TankNav.Route, from, goal, C.routeOpts())
	if ok and typeof(pts) == "table" and #pts > 0 then
		local r = { from }
		for _, p in pts do table.insert(r, p) end
		return r, true
	end
	return { from, goal }, false
end

-- (round 5f, short bounds - Level Designer, Kursk natural run 1: "ford Psel Ford: next Railway Embankment, 0 guns",
--  then 3 tanks lost on that route. The route from the holder at (30,-96) to the flag is 50 studs: SKIP_START 8 and
--  SKIP_END 30 left 1 sample, and with MIN_SEEN 2 no gun could ever cover it; the deaths were 25-30 studs from the
--  flag, inside SKIP_END. Now SKIP_END shrinks on a short route (down to END_MIN) and the samples close up (down to
--  STEP_MIN) until the route has MIN_SAMPLES; a route under 24 studs still gets 2, at its thirds. Long routes
--  (SKIP_START + SKIP_END + 50 studs or more) are sampled as before. Measured along the route, not as the crow flies.)
function M.Samples(route, goal: Vector3)
	local out, dist = {}, {}
	local cum = { 0 }
	for k = 1, #route - 1 do cum[k + 1] = cum[k] + C.flat(route[k + 1] - route[k]).Magnitude end
	local L = cum[#route] or 0
	local want = M.STEP * (M.MIN_SAMPLES - 1)
	local skipEnd = math.clamp(L - M.SKIP_START - want, M.END_MIN, M.SKIP_END)
	local first, step = M.SKIP_START, M.STEP
	local span = L - M.SKIP_START - skipEnd
	if span < M.STEP_MIN then
		first, step, skipEnd = L / 3, L / 3, L / 3 - 0.01
	elseif span < want then
		step = math.max(M.STEP_MIN, span / (M.MIN_SAMPLES - 1))
	end
	if L >= 3 then
		local k, d = 1, first
		while d <= L - skipEnd + 0.01 and #out < M.MAX_SAMPLES do
			while k < #route - 1 and cum[k + 1] < d do k += 1 end
			local seg = cum[k + 1] - cum[k]
			local p = seg > 0 and route[k]:Lerp(route[k + 1], math.clamp((d - cum[k]) / seg, 0, 1)) or route[k]
			table.insert(out, C.groundAt(p.X, p.Z, p.Y + 2) or p)
			table.insert(dist, d)
			d += step
		end
	end
	meta[out] = { Step = step, Len = L, SkipEnd = math.max(skipEnd, 0), Dist = dist, Origin = route[1], Goal = goal, Pts = out,
		MinSeen = math.min(math.max(M.MIN_SEEN, math.ceil(M.MIN_SEEN_LEN / math.max(step, 1))), math.max(#out, 1)) }
	return out
end

-- how a list from Samples was taken: { Step, Len, SkipEnd, MinSeen } (defaults for any other list)
function M.SampleInfo(samples)
	return meta[samples] or { Step = M.STEP, Len = 0, SkipEnd = M.SKIP_END, MinSeen = M.MIN_SEEN }
end

-- the platoon's speed along a route (studs/s): the slowest live tank that can move, x DRIVE_EFF
function M.PlatoonSpeed(sq, info)
	local v
	for _, u in (sq and sq.Units) or {} do
		if not u.Destroyed and u.Model then
			local mul = 1
			local ok, m = pcall(function() return Battle.Modules.SpeedMul(u) * GroundSys.RouteMul(u, info and info.Pts) end)
			if ok and typeof(m) == "number" then mul = m end
			local s = (u.MaxSpeed or 13) * mul
			-- (a tank with a track off is left behind, not waited for)
			if s > 0.5 and (not v or s < v) then v = s end
		end
	end
	return math.max(M.SPEED_MIN, (v or 13) * M.DRIVE_EFF)
end
-- ---- round 5h: per tank ----
function M.TankName(u)
	local m = u and u.Model
	return string.format("%s #%s", m and (m:GetAttribute("Short") or m.Name) or "tank", tostring(u and u.Index or "?"))
end
function M.TankSpeed(u, info)
	local mul = 1
	local ok, m = pcall(function() return Battle.Modules.SpeedMul(u) * GroundSys.RouteMul(u, info and info.Pts) end)
	if ok and typeof(m) == "number" then mul = m end
	return (u.MaxSpeed or 13) * mul
end
-- who drives out when a hold says "go" (autoStep's "alive", less the tanks still in camp and the immobile ones)
function M.GoTanks(sq)
	local go, out, now = {}, {}, os.clock()
	for _, u in (sq and sq.Units) or {} do
		local why
		if u.Destroyed then why = "knocked out"
		elseif not (u.Model and u.Pos) then why = "not fielded"
		elseif u.Possessed then why = "player's"
		elseif u.AutoHoldUntil and now < u.AutoHoldUntil then why = "manual order"
		else
			local hp = C.hpOf and C.hpOf(u) or 1
			local camp = (u.Group and u.Group.Kind == "Camp") or u.State == "InCamp" or (C.inCamp and C.inCamp(u.Pos))
			local okI, imm = pcall(AutoHold.Immobile, u)
			if hp < 0.3 or (camp and hp < 0.85) then why = "repairing"
			elseif camp then why = "in camp"
			elseif (okI and imm) or M.TankSpeed(u) <= 0.5 then why = "immobile"
			elseif sq.LateTest and sq.LateTest[u] then why = "test" end
		end
		if why then out[u] = why else table.insert(go, u) end
	end
	return go, out
end
-- the riders of a route: each tank's own speed, and how much farther from the flag than the route's start it begins
function M.Riders(sq, info, list)
	local rs = {}
	local o, g = info and info.Origin, info and info.Goal
	for _, u in list or (M.GoTanks(sq)) do
		local lead = 0
		if o and g and u.Pos then lead = math.max(0, C.flat(u.Pos - g).Magnitude - C.flat(o - g).Magnitude) end
		table.insert(rs, { U = u, Name = M.TankName(u), Speed = math.max(M.SPEED_MIN, M.TankSpeed(u, info) * M.DRIVE_EFF), Lead = lead })
	end
	-- (nobody to go: the platoon as before - the slowest live tank from the route's start)
	if #rs == 0 then table.insert(rs, { Name = "platoon", Speed = M.PlatoonSpeed(sq, info), Lead = 0 }) end
	return rs
end
-- "; per tank: T34 #1 7.8/s 0, SU152 #3 3.0/s 2 (Pak 40); out: PzIVH #2 repairing"
function M.TankSay(ex)
	local t = {}
	for _, r in ex.Riders or {} do
		table.insert(t, string.format("%s %.1f/s%s %d%s", r.Name, r.Speed, (r.Lead or 0) >= 5 and string.format(" +%.0f", r.Lead) or "", r.N or 0,
			(r.N or 0) > 0 and (" (" .. AutoHold.NameList(r.Names, 3) .. ")") or ""))
	end
	local s = #t > 0 and ("; per tank: " .. table.concat(t, ", ")) or ""
	if ex.Out and #ex.Out > 0 then s ..= "; out: " .. table.concat(ex.Out, ", ") end
	return s
end
-- does a cloud stand across a - b at time t? (Battle.SmokeBlocks' own test, at t instead of now; reads Battle.Smoke only)
local function smokeAt(a: Vector3, b: Vector3, t: number)
	local ab = b - a
	local L2 = ab:Dot(ab)
	for _, c in Battle.Smoke do
		if t <= c.T1 then
			local r = Battle.SmokeRadius(c, t) * 0.85
			if r > 0.5 then
				local cp = Battle.SmokeCentre(c, t)
				local u = L2 > 1e-6 and math.clamp((cp - a):Dot(ab) / L2, 0, 1) or 0
				if (a + ab * u - cp).Magnitude < r then return true end
			end
		end
	end
	return false
end
M.SmokeAt = smokeAt
-- (round 5h: a gun's line to a point is "seen" (open when THAT tank gets there), "screened" (open ground, but a cloud
--  will still stand across it then) or nil (ground or buildings in the way); the rays are cast once per gun and point,
--  the smoke is judged per tank)
function M.Exposure(sq, samples, force, riders)
	local info = M.SampleInfo(samples)
	local ex = { N = 0, Known = 0, Revealed = 0, Names = {}, Guns = {}, Exposed = {},
		Samples = #samples, Len = info.Len, Step = info.Step, Screened = 0, ScreenedNames = {} }
	if not riders then
		local go, out = M.GoTanks(sq)
		riders = M.Riders(sq, info, go)
		ex.Out = {}
		for u, why in out do table.insert(ex.Out, M.TankName(u) .. " " .. why) end
		table.sort(ex.Out)
	end
	ex.Riders = riders
	for _, r in riders do r.N, r.Names = 0, {} end
	if #samples == 0 then return ex end
	local a, b = samples[1], samples[#samples]
	local mid = a:Lerp(b, 0.5)
	local reach = AutoHold.FLANK_R + C.flat(b - a).Magnitude / 2 + 10
	local rp = C.TC.SightParams()
	local base = rp.FilterDescendantsInstances
	local ours = {}
	for _, u in sq.Units do if u.Model then table.insert(ours, u.Model) end end
	local hullUp, topUp = Vector3.new(0, 1.6, 0), Vector3.new(0, 2.8, 0)
	local guns = AutoHold.EnemyGuns(sq, mid, false, reach)
	local have = {}
	for _, g in guns do have[g.O] = true end
	for _, g in AutoHold.RevealedGuns(mid, reach, have) do table.insert(guns, g) end
	-- (round 5g: when each tank would be at each sample - round 5h: its own speed, from its own spot)
	local now = os.clock()
	for _, r in riders do
		r.T = {}
		for i in samples do
			local d = info.Dist and info.Dist[i] or (M.SKIP_START + (i - 1) * info.Step)
			r.T[i] = now + M.START_T + ((r.Lead or 0) + d) / r.Speed + M.PASS_T
		end
		if not ex.Speed or r.Speed < ex.Speed then ex.Speed = r.Speed end
	end
	for _, g in guns do
		local o = g.O
		local eye = o.Pos + Vector3.new(0, o.EyeH or 2.5, 0)
		local list = table.clone(base)
		if o.Model then table.insert(list, o.Model) end
		for _, m in ours do table.insert(list, m) end
		local open = {}
		local function state(i, up, t)
			local key = up == topUp and -i or i
			local v = open[key]
			if v == nil then
				rp.FilterDescendantsInstances = list
				v = workspace:Raycast(eye, samples[i] + up - eye, rp) == nil
				open[key] = v
			end
			if not v then return nil end
			return smokeAt(eye, samples[i] + up, t) and "screened" or "seen"
		end
		local near = {}
		for i, s in samples do near[i] = C.flat(o.Pos - s).Magnitude <= AutoHold.FLANK_R end
		local union, covers, screened = {}, false, false
		for _, r in riders do
			local seen, scr = {}, 0
			for i = 1, #samples do
				if near[i] then
					local a = state(i, hullUp, r.T[i])
					if a ~= "seen" then
						local b = state(i, topUp, r.T[i])
						if b == "seen" or (b == "screened" and not a) then a = b end
					end
					if a == "seen" then table.insert(seen, i) elseif a == "screened" then scr += 1 end
				end
			end
			if #seen >= info.MinSeen then
				covers = true
				r.N += 1; table.insert(r.Names, nameOf(o))
				for _, i in seen do union[i] = true end
			elseif #seen + scr >= info.MinSeen then
				screened = true
			end
		end
		if covers then
			local seen = {}
			for i = 1, #samples do if union[i] then table.insert(seen, i) end end
			ex.N += 1
			if g.Revealed then ex.Revealed += 1 else ex.Known += 1 end
			table.insert(ex.Names, nameOf(o))
			table.insert(ex.Guns, { O = o, Seen = seen, Pos = o.Pos })
			for _, i in seen do ex.Exposed[i] = ex.Exposed[i] or {}; table.insert(ex.Exposed[i], o.Pos) end
		elseif screened then
			-- (would cover the route but for smoke that lasts until every tank is by)
			ex.Screened += 1
			table.insert(ex.ScreenedNames, nameOf(o))
		end
	end
	if force == "clear" or force == "both" then
		-- (Studio tests, round 5h: "clear" - the route reads clear whatever covers it; "both" - only the two test guns)
		ex.N, ex.Known, ex.Revealed, ex.Names, ex.Guns, ex.Exposed = 0, 0, 0, {}, {}, {}
		for _, r in riders do r.N, r.Names = 0, {} end
	end
	if force == "both" and #samples >= 2 then
		-- (Studio test, round 5h: two "guns", one each side of the first stretch, 50 studs out, in place of any real ones)
		local k = math.min(#samples, 5)
		local s = samples[math.max(1, k // 2)]
		local t = C.flat(samples[k] - samples[1])
		t = t.Magnitude > 0.5 and t.Unit or Vector3.new(1, 0, 0)
		local side = Vector3.new(-t.Z, 0, t.X)
		for sgn, nm in { [1] = "test gun L", [-1] = "test gun R" } do
			local gp = s + side * 50 * sgn
			local seen = {}
			for i = 1, k do table.insert(seen, i); ex.Exposed[i] = ex.Exposed[i] or {}; table.insert(ex.Exposed[i], gp) end
			ex.N += 1; ex.Known += 1
			table.insert(ex.Names, nm .. " (test)")
			table.insert(ex.Guns, { Seen = seen, Pos = gp })
			for _, r in riders do r.N += 1; table.insert(r.Names, nm .. " (test)") end
		end
	elseif force and ex.N == 0 then
		-- (Studio test: the nearest live enemy tank or gun "covers" the first stretch of the route)
		local best, bd
		for o in Battle.Tanks do
			if o.Side == "Axis" and not o.Destroyed and o.Pos then
				local d = C.flat(o.Pos - mid).Magnitude
				if not bd or d < bd then best, bd = o, d end
			end
		end
		local gp = best and best.Pos or (mid + Vector3.new(120, 0, -60))
		local seen = {}
		for i = 1, math.min(#samples, 5) do
			table.insert(seen, i)
			ex.Exposed[i] = { gp }
		end
		ex.N, ex.Known = 1, 1
		table.insert(ex.Names, (best and nameOf(best) or "test gun") .. " (test)")
		table.insert(ex.Guns, { O = best, Seen = seen, Pos = gp })
		for _, r in riders do r.N = 1; r.Names = { ex.Names[1] } end
	end
	return ex
end

function M.RouteScreen(samples, ex, goal)
	-- (each exposed sample padded by PAD samples either side: the screen covers the way into and out of what a gun
	--  sees - a glimpse of 2 samples got a 9-stud pillar of 12 bombs in the first Play)
	local function dirsOf(list)
		local dirs = {}
		for _, g in list do
			for _, i in g.Seen do
				local d = samples[i] and C.flat(g.Pos - samples[i])
				if d and d.Magnitude > 1 then dirs[i] = (dirs[i] or Vector3.zero) + d.Unit end
			end
		end
		for i, d in dirs do dirs[i] = d.Magnitude > 0.1 and d.Unit or nil end
		return dirs
	end
	-- (a short route - Psel Ford to the Railway Embankment flag is 53 studs, so only 2 samples between SKIP_START and
	--  SKIP_END - still got a 9-stud screen: the padding runs on past the sampled stretch along the route's line,
	--  back toward the holder and on toward the flag)
	local n = #samples
	-- (round 5f, short bounds: samples can be closer than STEP - the padding and the run-on keep their length in studs)
	local step = M.SampleInfo(samples).Step
	local pad = math.ceil(M.PAD * M.STEP / math.max(step, 1))
	-- (round 5f: past the last sample the line goes on toward the next flag - not along the last stretch's own line - and
	--  stops at the flag: the screen's far end used to sit 10 studs short and 14 aside, 17 studs from the flag, which
	--  left the last of the approach open. SKIP_END itself stays: inside CAP_R the capture looks after its own guns)
	local tail = goal and n >= 1 and C.flat(goal - samples[n]) or nil
	local tailLen = tail and tail.Magnitude or 0
	local function at(k)
		if samples[k] then return samples[k] end
		if k > n and tail and tailLen > 1 then
			return samples[n] + tail.Unit * math.min(step * (k - n), tailLen)
		end
		if n < 2 then return nil end
		if k < 1 then
			local d = C.flat(samples[1] - samples[2]); if d.Magnitude < 1 then return nil end
			return samples[1] + d.Unit * step * (1 - k)
		end
		local d = C.flat(samples[n] - samples[n - 1]); if d.Magnitude < 1 then return nil end
		return samples[n] + d.Unit * step * (k - n)
	end
	-- one side's screen: its points in route order, and their length (a lone point: MortarSmoke's 10-stud stub)
	local function lay(dirs, pad)
		local use, lo, hi = {}, 1, n
		for i, d in dirs do
			for k = i - pad, i + pad do
				if at(k) then use[k] = dirs[k] or use[k] or d; lo = math.min(lo, k); hi = math.max(hi, k) end
			end
		end
		-- (the screen reaches past the last sample: on to the flag, the same side of the route)
		if tail and tailLen > 1 and use[n + 1] then
			local last = n + math.ceil(tailLen / step)
			for k = n + 2, last do use[k] = use[k] or use[k - 1] end
			hi = math.max(hi, last)
		end
		local pts, len, last = {}, 0, nil
		for i = lo, hi do
			local d = use[i]
			if d then
				local p = at(i) + d * M.SCREEN_OFF
				local add = last and C.flat(p - last).Magnitude or 0
				if len + add > MAX_LEN then break end
				len += add
				table.insert(pts, p)
				last = p
			end
		end
		return pts, #pts == 1 and 10 or len
	end
	-- (round 5h, two-sided screens - Director, 7 Dec 2026: the screen used to go on the AVERAGED side of the guns that
	--  see each sample, so with guns both sides of the route one side stayed open. Now each gun is put on its side of the
	--  route (where it sees it from, by vote over the samples it sees) and each side gets its own screen when both fit
	--  MortarSmoke's MAX_LEN - full, or cut to the seen stretch +-1 sample; else the side with more guns (then more
	--  samples seen). The fuller side's screen comes first: MortarSmoke's go is timed on its first line.)
	local function tangent(i)
		local a, b = samples[math.max(1, i - 1)], samples[math.min(n, i + 1)]
		if a == b and goal then b = goal end
		local d = C.flat(b - a)
		return d.Magnitude > 0.5 and d.Unit or nil
	end
	local L, R = { Guns = {}, Seen = 0, Tag = "L" }, { Guns = {}, Seen = 0, Tag = "R" }
	for _, g in ex.Guns or {} do
		if g.Pos and g.Seen and #g.Seen > 0 then
			local vote = 0
			for _, i in g.Seen do
				local t = samples[i] and tangent(i)
				if t then
					local d = C.flat(g.Pos - samples[i])
					vote += (t.X * d.Z - t.Z * d.X) >= 0 and 1 or -1
				end
			end
			local S = vote >= 0 and L or R
			table.insert(S.Guns, g); S.Seen += #g.Seen
		end
	end
	local A, B = L, R
	if #B.Guns > #A.Guns or (#B.Guns == #A.Guns and B.Seen > A.Seen) then A, B = R, L end
	if #A.Guns == 0 then
		-- (no gun positions on the list: the old way, every gun that sees a sample averaged)
		local dirs = {}
		for i, gp in ex.Exposed or {} do
			local dir = Vector3.zero
			for _, g in gp do
				local d = C.flat(g - samples[i])
				if d.Magnitude > 1 then dir += d.Unit end
			end
			if dir.Magnitude > 0.1 then dirs[i] = dir.Unit end
		end
		ex.ScreenSay = "averaged"
		return (lay(dirs, pad))
	end
	local pa, la = lay(dirsOf(A.Guns), pad)
	if #B.Guns == 0 then
		ex.ScreenSay = string.format("one side (%d %s)", #A.Guns, A.Tag)
		return pa
	end
	local pb, lb = lay(dirsOf(B.Guns), pad)
	local cut = ""
	if la + lb > MAX_LEN then
		-- (round 5h Play 2: a 5-sample glimpse padded 2 either side is ~80 studs a side, so the two never fitted whole -
		--  the padding is cut a sample at a time, down to none - the stretch the guns actually see - and the most padding
		--  that lets both sides fit is used)
		local fit
		for pd = pad - 1, 0, -1 do
			local pa1, la1 = lay(dirsOf(A.Guns), pd)
			local pb1, lb1 = lay(dirsOf(B.Guns), pd)
			if la1 + lb1 <= MAX_LEN then fit = { pa1, la1, pb1, lb1, pd } break end
			if pd == 0 then
				ex.ScreenSay = string.format("one side (%d %s; the other side's %d over budget: %.0f + %.0f studs)", #A.Guns, A.Tag, #B.Guns, la1, lb1)
			end
		end
		if not fit then return pa end
		pa, la, pb, lb = fit[1], fit[2], fit[3], fit[4]
		cut = fit[5] > 0 and string.format(", padding cut to %d of %d samples", fit[5], pad) or ", cut to the seen stretch"
	end
	ex.ScreenSay = string.format("both sides (%d %s %.0f studs, %d %s %.0f studs%s)", #A.Guns, A.Tag, la, #B.Guns, B.Tag, lb, cut)
	local pts = table.clone(pa)
	for _, p in pb do table.insert(pts, p) end
	return pts
end

function M.HolderScreen(list)
	local pts = {}
	for _, g in list or {} do
		for _, u in g.Sees do
			if u.Pos and g.O and g.O.Pos then
				local d = C.flat(g.O.Pos - u.Pos)
				if d.Magnitude > M.HOLDER_OFF + 8 then
					d = d.Unit
					local side = Vector3.new(-d.Z, 0, d.X)
					local c = u.Pos + d * M.HOLDER_OFF
					table.insert(pts, c - side * 5)
					table.insert(pts, c + side * 5)
				end
			end
		end
	end
	return pts
end

return M

--[[
	TankNav — one route-finder for every vehicle that drives itself (your platoon, the recovery vehicle, the
	enemy armour). PathfindingService alone gives up far too easily for a hull: a goal a stud inside a prop, a
	start point wedged against a crate, a street a little narrower than the agent - and the tank was left
	driving in a straight line into a wall. Here, in order:
	  1. the route at three hull widths (wide, normal, squeezing)
	  2. the goal can't be stood on: the nearest open spot around it instead
	  3. the start is wedged: from the nearest open spot beside the hull (driven to first)
	  4. still nothing whole: the partial route the path-finder did find (gets it closer; the caller re-plans
	     from the end of it)
	  then string-pulling: from each point, jump to the farthest later point a hull can drive to in a straight
	  line, so the tank takes smooth long legs instead of zig-zagging between 5-stud waypoints.
	TankNav.Route(from, goal, o) -> points | nil, partial: boolean
	  o.Costs      PathfindingService costs table
	  o.Open(p)    -> bool: a hull can sit at p (nothing solid in a tank-sized box)
	  o.Ground(p)  -> Vector3?: the ground under / near p
	  o.Clear(a,b) -> bool: a hull can drive straight from a to b
	  o.Avoid      optional list of RouteCost labels (e.g. { "Exposed" }): no string-pulled short cut may enter
	               one of those volumes (the path-finder's own waypoints decide where the route goes in)
	  o.Blocked(a,b) optional -> bool: no string-pulled short cut may take this leg (SessionKit.CraterUse's
	               road blocks: a bombed road the path-finder pays to go round, G8, 11 Dec 2026)
	  o.Radii      optional agent radii, wide to narrow (N.HullRadii(model): never narrower than that hull; 12 Dec
	               2026). Left out: the old 3.2 / 2.4 / 1.8.
	Route-cost volumes (First Fight, 5 Dec 2026): Areas.<map>.RouteCost holds invisible boxes. One with a
	PathfindingModifier is open ground the platoon pays extra to cross (label "Exposed"); one named Sunken_*
	marks ground dug below the usual void height (the Kursk balka floor) that a hull may still drive on. One
	labelled "TankNoGo" (Ditch_Balka_*, 11 Dec 2026) is ground to stay out of: never a short cut into it, and the
	platoon and the enemy never park in it (N.InLabel). The Ditch_Balka_* boxes are also CanCollide (in the NoGoVolume group, so nothing
	physical, no ray and no overlap query meets them): the path-finder ignored their modifier over the terrain floor,
	but routes round a solid box. A hull already in the ditch leaves it first by N.DitchExit.
]]
local PFS = game:GetService("PathfindingService")
local N = {}
local RADII = { 3.2, 2.4, 1.8 }

-- NavProbe telemetry (pathfinding Phase 0, 12 Dec 2026): counters for the Tester's before / after runs. Nothing is
-- counted unless the workspace attribute NavProbe is on (set in Play only, never saved); each counter is then also
-- an attribute on ServerStorage._NavProbe (made in Play), which the Studio Server view reads without requiring this
-- module (a require from there would be a second copy with its own counters).
local probeF
function N.Count(key: string, n: number?)
	if not workspace:GetAttribute("NavProbe") then return end
	if not (probeF and probeF.Parent) then
		local SS = game:GetService("ServerStorage")
		probeF = SS:FindFirstChild("_NavProbe")
		if not probeF then probeF = Instance.new("Folder"); probeF.Name = "_NavProbe"; probeF.Parent = SS end
	end
	probeF:SetAttribute(key, (probeF:GetAttribute(key) or 0) + (n or 1))
end
-- a line in the Output, only while NavProbe is on (e.g. the ARV's route at a stall)
function N.Log(text: string)
	if workspace:GetAttribute("NavProbe") then print("[NavProbe] " .. text) end
end

local function flat(v) return Vector3.new(v.X, 0, v.Z) end

-- the river ice (TankNoGo volumes labelled TankRiver): the path-finder already never routes over it, but the
-- string-pulled short cuts, a goal set out on the ice and the hull's own steering could still put a tank on it
local riverCache, riverT = {}, 0
local function rivers()
	if os.clock() - riverT < 5 then return riverCache end
	riverT = os.clock()
	table.clear(riverCache)
	local A = workspace:FindFirstChild("Areas")
	if A then
		for _, a in A:GetChildren() do
			local ng = a:FindFirstChild("TankNoGo")
			if ng then
				for _, q in ng:GetChildren() do
					local m = q:IsA("BasePart") and q:FindFirstChildOfClass("PathfindingModifier")
					if m and m.Label == "TankRiver" then table.insert(riverCache, { CF = q.CFrame, HX = q.Size.X / 2, HZ = q.Size.Z / 2 }) end
				end
			end
		end
	end
	return riverCache
end
-- p on the river (margin = studs of extra clearance round the bank)
function N.InRiver(p, margin)
	local e = margin or 0
	for _, r in rivers() do
		local l = r.CF:PointToObjectSpace(p)
		if math.abs(l.X) < r.HX + e and math.abs(l.Z) < r.HZ + e then return true end
	end
	return false
end
function N.CrossesRiver(a, b, margin)
	if #rivers() == 0 then return false end
	local d = flat(b - a).Magnitude
	for k = 0, math.ceil(d / 2) do
		if N.InRiver(a:Lerp(b, k / math.max(1, math.ceil(d / 2))), margin) then return true end
	end
	return false
end

-- route-cost volumes (Areas.<map>.RouteCost), cached like the river ice
local costCache, costT = { Labels = {}, Sunken = {} }, 0
local function routeCost()
	if os.clock() - costT < 5 then return costCache end
	costT = os.clock()
	table.clear(costCache.Labels); table.clear(costCache.Sunken)
	local A = workspace:FindFirstChild("Areas")
	if A then
		for _, a in A:GetChildren() do
			local rc = a:FindFirstChild("RouteCost")
			if rc then
				for _, q in rc:GetChildren() do
					if q:IsA("BasePart") then
						local box = { CF = q.CFrame, HX = q.Size.X / 2, HY = q.Size.Y / 2, HZ = q.Size.Z / 2 }
						if q.Name:sub(1, 7) == "Sunken_" then table.insert(costCache.Sunken, box) end
						local m = q:FindFirstChildOfClass("PathfindingModifier")
						if m then
							costCache.Labels[m.Label] = costCache.Labels[m.Label] or {}
							table.insert(costCache.Labels[m.Label], box)
						end
					end
				end
			end
		end
	end
	return costCache
end
-- p (flat) inside a route-cost volume with this label
function N.InLabel(p, label, margin)
	local list = routeCost().Labels[label]
	if not list then return false end
	local e = margin or 0
	for _, r in list do
		local l = r.CF:PointToObjectSpace(p)
		if math.abs(l.X) < r.HX + e and math.abs(l.Z) < r.HZ + e then return true end
	end
	return false
end
-- the straight leg a -> b ENTERS a volume with this label: a leg that starts inside and only leaves isn't
-- entering, and a leg with both ends already inside one is fine
function N.CrossesLabel(a, b, label)
	local list = routeCost().Labels[label]
	if not list or #list == 0 then return false end
	local wasIn = N.InLabel(a, label)
	if wasIn and N.InLabel(b, label) then return false end
	local n = math.max(1, math.ceil(flat(b - a).Magnitude / 2))
	for k = 1, n do
		local isIn = N.InLabel(a:Lerp(b, k / n), label)
		if isIn and not wasIn then return true end
		wasIn = isIn
	end
	return false
end
-- p is on sunken ground (a Sunken_* volume, grown sideways by `side` studs to take in the gully's walls):
-- low, but not the void or the river ice
function N.InSunken(p, side)
	local e = side or 0
	for _, r in routeCost().Sunken do
		local l = r.CF:PointToObjectSpace(p)
		if math.abs(l.X) < r.HX + e and math.abs(l.Z) < r.HZ + e and math.abs(l.Y) < r.HY + 1 then return true end
	end
	return false
end
-- (a RouteCost volume labelled TankNoGo - the Kursk balka, an anti-tank ditch - is never entered by a short cut,
--  whatever the caller's Avoid list: the path-finder's cost 40 sent routes round it, then string-pulling cut
--  straight back across it and AUTO tanks rocked on its 30-degree walls. Tester fix 11 Dec 2026)
local function avoids(a, b, o)
	if N.CrossesLabel(a, b, "TankNoGo") then return true end
	if not o.Avoid then return false end
	for _, label in o.Avoid do if N.CrossesLabel(a, b, label) then return true end end
	return false
end

-- The agent sizes for a hull `half` studs half-wide (pathfinding Phase 0, P2 / P7, 12 Dec 2026): wide to narrow as
-- before, but never narrower than the hull's own half-width + 0.25. The 1.8 agent (3.6 studs wide) found routes
-- through gaps no hull fits - the Kursk balka strip, 5-6 studs, for the T-34-T's 5-stud hull - and the vehicle
-- wedged there on every retry. No half-width: the old three sizes.
function N.RadiiFor(half: number?)
	if not half then return RADII end
	local least = half + 0.25
	local out = {}
	for _, r in RADII do if r > least + 0.05 then table.insert(out, r) end end
	table.insert(out, least)
	return out
end
-- RadiiFor from a hull model's HullSize attribute (X = its width)
function N.HullRadii(model: Instance?)
	local hs = model and model:GetAttribute("HullSize")
	return N.RadiiFor(typeof(hs) == "Vector3" and hs.X / 2 or nil)
end

-- ---------- the planner queue (pathfinding Phase 1, P11, 12 Dec 2026) ----------
-- Every session on the server shares one nav mesh and one path-finder, and nothing limited it: a blocked gate had
-- support tanks re-planning 20-25 times a minute, each route up to 9 ComputeAsync calls. Now each call waits for a
-- token: at most N.RATE (8) a second and N.FLY (3) at once, server-wide (this module is shared by every session),
-- best priority first; and one tank plans at most every N.GAP (1.5) s. Options on o:
--   o.Prio    1 a player's order, 2 a re-plan after a block, 3 AUTO / the enemy / support (left out: 3)
--   o.Key     who is planning (the unit table): the 1.5 s gap is per key
--   o.Urgent  a block crosses its route: no 1.5 s gap
--   o.Stale() optional -> true when the plan is no longer wanted (a newer goal): dropped from the queue
--   o.Ses     the session (Kit.UserId): sessions take turns (round robin), at most N.FLY_SES (2) in flight each,
--             and priority only orders a session's own calls - one busy session can't starve the others
--             (Exploit Hunter, 12 Dec 2026). A call that waited 8 s goes anyway and still counts against the budget.
-- On with Phase 1's smooth driving (N.SmoothOn below); off, no queue and no gap, as before.
N.RATE, N.FLY, N.GAP, N.FLY_SES = 8, 3, 1.5, 2
-- Phase 1 (PathFollow's smooth driving, the group corridor and lanes, this queue) ships OFF until it passes the
-- Phase 1 bars: the first Kursk A/B (12 Dec 2026) had stops on the way 14-18 against 3 and wedges 4-6 against 0.
-- N.SMOOTH = true turns it on for everyone; in Studio the workspace attribute NavSmoothOn = true turns it on for a
-- test, and NavSmoothOff = true always wins (the kill switch). RouteLine does not depend on it.
N.SMOOTH = false
function N.SmoothOn()
	if workspace:GetAttribute("NavSmoothOff") then return false end
	return N.SMOOTH or workspace:GetAttribute("NavSmoothOn") == true
end
local Q = { Wait = {}, Fly = {}, Stamps = {}, Seq = 0, Last = setmetatable({}, { __mode = "k" }), Served = {} }
-- calls in flight (token -> { T = start, Ses }). A token older than 10 s is dropped: its thread was killed mid-compute
-- (a session that ended), and a lost token must not shrink the server's budget for good. -> all, this session's
local function flying(now, ses)
	local n, m = 0, 0
	for t, f in Q.Fly do
		if now - f.T > 10 then Q.Fly[t] = nil else n += 1; if f.Ses == ses then m += 1 end end
	end
	return n, m
end
-- the call whose turn it is: the session served longest ago among those with room, then its best priority, oldest
local function turn(now)
	local best, bestServed
	for _, w in Q.Wait do
		local _, mine = flying(now, w.Ses)
		if mine < N.FLY_SES then
			-- (a call with no session - CraterUse's road checks - queues as its own, behind those served before it came)
			local sv = Q.Served[w.Ses] or (w.Ses == w and w.T0) or 0
			if not best or sv < bestServed or (w.Ses == best.Ses and (w.P < best.P or (w.P == best.P and w.S < best.S))) then
				best, bestServed = w, sv
			end
		end
	end
	return best
end
function N.Max(key: string, v: number)
	if not workspace:GetAttribute("NavProbe") then return end
	N.Count(key, 0)
	if v > (probeF:GetAttribute(key) or 0) then probeF:SetAttribute(key, v) end
end
local function queueOn() return N.SmoothOn() end
-- -> go (false: stale, dropped), token (to give back after the call; nil with the queue off)
local function acquire(o)
	if not queueOn() then return true, nil end
	Q.Seq += 1
	local me = { P = (o and o.Prio) or 3, S = Q.Seq, T0 = os.clock() }
	local ses = (o and o.Ses) or me
	me.Ses = ses
	table.insert(Q.Wait, me)
	local t0 = os.clock()
	local stale = false
	while true do
		local now = os.clock()
		-- (a plan nobody wants any more leaves the queue at once, not when its turn comes)
		if o and o.Stale and o.Stale() then stale = true break end
		local st = Q.Stamps
		while #st > 0 and now - st[1] > 1 do table.remove(st, 1) end
		if turn(now) == me and flying(now) < N.FLY and #st < N.RATE then break end
		-- (8 s at most in the queue whatever happens: a lost token must never freeze every tank on the server)
		if now - t0 > 8 then N.Count("QEscapes") break end
		task.wait()
	end
	local k = table.find(Q.Wait, me); if k then table.remove(Q.Wait, k) end
	local waited = os.clock() - t0
	N.Count("QWaits"); N.Count("QWaitMs", waited * 1000); N.Max("QWaitMaxMs", waited * 1000)
	if waited > 1.5 then N.Count("QWaitOver1_5") end
	if stale then N.Count("QStale") return false, nil end
	local token = {}
	Q.Fly[token] = { T = os.clock(), Ses = ses }; table.insert(Q.Stamps, os.clock())
	if ses ~= me then Q.Served[ses] = os.clock() end
	N.Max("CompPerSecMax", #Q.Stamps)
	return true, token
end

local function compute(from, goal, o)
	local costs, radii = o.Costs, o.Radii
	local partial, fail
	for _, r in radii or RADII do
		local path = PFS:CreatePath({ AgentRadius = r, AgentHeight = 4.5, AgentCanJump = false, WaypointSpacing = 5, Costs = costs })
		local go, token = acquire(o)
		if not go then path:Destroy() return nil, false, "Stale" end
		local t0 = os.clock()
		local ok = pcall(function() path:ComputeAsync(from, goal) end)
		if token then Q.Fly[token] = nil end
		N.Count("Computes"); N.Count("ComputeMs", (os.clock() - t0) * 1000)
		local status = ok and path.Status
		local wps = (status == Enum.PathStatus.Success or (status == Enum.PathStatus.ClosestNoPath and not partial)) and path:GetWaypoints()
		-- (every Path is destroyed once read: none ever was - one to nine of them left behind per route)
		path:Destroy()
		if ok then
			if status == Enum.PathStatus.Success then
				local pts = {}
				for k, w in wps do if k > 1 then table.insert(pts, w.Position) end end
				return pts, false, status
			elseif wps and #wps > 1 then
				partial = {}
				for k, p in wps do if k > 1 then table.insert(partial, p.Position) end end
			end
			-- (a wide agent can fail at the start where a narrower one fits: keep trying, remember the reason)
			if not fail and status ~= Enum.PathStatus.ClosestNoPath then fail = status end
		end
	end
	if partial then return partial, true, Enum.PathStatus.ClosestNoPath end
	return nil, false, fail or Enum.PathStatus.NoPath
end

-- Stall memory (pathfinding Phase 0, P7 / P12; moved here from SquadServer.markBlocked, 12 Dec 2026): a place a
-- hull got wedged becomes a costly patch on the path-finder's map for 45 s, so the next route goes another way
-- instead of straight back into it. Used by the platoon, the enemy armour, our support tanks and the ARV.
--   label  per session ("TankBlocked_<uid>", cost 400 in that session's Costs): every session shares one nav mesh,
--          and the old server-wide "TankBlocked" label let one player's stuck marks bend another player's routes
--   parent the session's junk folder (Kit.Junk())
--   keep   the goal: never wall off where it is going
-- Returns how many times this spot has been marked (2 = the second stall here), 0 if it wasn't marked.
local MARK_LIFE = 45
function N.MarkStall(p: Vector3, label: string, parent: Instance, keep: Vector3?): number
	if keep and flat(keep - p).Magnitude < 7 then return 0 end
	local marks = parent:FindFirstChild("TankBlockMarks")
	if not marks then marks = Instance.new("Folder"); marks.Name = "TankBlockMarks"; marks.Parent = parent end
	local now = os.clock()
	for _, q in marks:GetChildren() do
		if q:GetAttribute("Label") == label and flat(q.Position - p).Magnitude < 2.5 then
			local n = (q:GetAttribute("N") or 1) + 1
			q:SetAttribute("T", now); q:SetAttribute("N", n)
			N.Count("MarksAgain")
			return n
		end
	end
	-- (CanQuery ON, like the maps' TankNoGo volumes: the path-finder leaves CanQuery-off parts out of its map.
	--  NoGoVolume keeps them out of Default rays.)
	local q = Instance.new("Part"); q.Name = "Blocked"; q.Anchored = true; q.CanCollide = false; q.CanQuery = true; q.CanTouch = false
	q.Transparency = 1; q.Size = Vector3.new(5, 6, 5); q.CFrame = CFrame.new(p + Vector3.new(0, 2, 0)); q.CollisionGroup = "NoGoVolume"
	local pm = Instance.new("PathfindingModifier"); pm.Label = label; pm.Parent = q
	q:SetAttribute("Label", label); q:SetAttribute("T", now); q:SetAttribute("N", 1)
	q.Parent = marks
	N.Count("Marks")
	-- (gone 45 s after the LAST stall there. It used to be checked once, 50 s after it was made: a mark a later
	--  stall had refreshed was never removed and stayed for the rest of the visit)
	task.spawn(function()
		while q.Parent do
			local left = MARK_LIFE - (os.clock() - (q:GetAttribute("T") or 0))
			if left <= 0 then q:Destroy() break end
			task.wait(left + 0.5)
		end
	end)
	return 1
end

-- the nearest spot within maxR of p where a hull fits (rings outward)
function N.NearestOpen(p, o, maxR)
	maxR = maxR or 14
	for ring = 1, math.floor(maxR / 2) do
		local r = ring * 2
		local n = 6 + ring * 3
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			local q = o.Ground(p + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			if q and math.abs(q.Y - p.Y) < 3 and o.Open(q) and not N.InRiver(q, 2) then return q end
		end
	end
	return nil
end

local function pull(from, pts, o)
	local out = {}
	local anchor, k = from, 1
	while k <= #pts do
		local best = k
		for j = #pts, k + 1, -1 do
			-- (o.Avoid: never a short cut into open ground the path-finder was paying to stay out of)
			if flat(pts[j] - anchor).Magnitude < 60 and not avoids(anchor, pts[j], o) and not (o.Blocked and o.Blocked(anchor, pts[j])) and o.Clear(anchor, pts[j]) and not N.CrossesRiver(anchor, pts[j], 2) then best = j break end
		end
		table.insert(out, pts[best])
		anchor = pts[best]; k = best + 1
	end
	return out
end

-- the way out of a TankNoGo ditch for a hull already in it (a player drove in and climbed out, a shove): the
-- path-finder can't start inside the solid ditch volume, so first drive straight to ground outside it - the
-- gentlest climb within 32 studs (the balka's ends), else the nearest
local TAN_EXIT = math.tan(math.rad(18))
function N.DitchExit(from, o)
	local best, bestS
	for ring = 1, 8 do
		local r = ring * 4
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			local q = o.Ground(from + Vector3.new(math.cos(a) * r, 6, math.sin(a) * r))
			if q and not N.InLabel(q, "TankNoGo", 2) and o.Open(q) then
				-- the steepest 2-stud rise along the straight drive out
				local steep, prev = 0, from
				for s = 1, r / 2 do
					local g = o.Ground(from:Lerp(q, s / (r / 2)) + Vector3.new(0, 6, 0))
					if g then steep = math.max(steep, (g.Y - prev.Y) / 2); prev = g end
				end
				local score = r + (steep > TAN_EXIT and 100 or 0)
				if not bestS or score < bestS then best, bestS = q, score end
			end
		end
	end
	return best
end

function N.Route(from, goal, o)
	N.Count("Routes")
	-- a goal out on the ice: the nearest open spot on the bank instead
	if N.InRiver(goal, 1) then
		local g2 = N.NearestOpen(goal, o, 24)
		if g2 then goal = g2 end
	end
	-- in a TankNoGo ditch: out of it first (N.DitchExit)
	local exitPre = N.InLabel(from, "TankNoGo") and N.DitchExit(from, o)
	if exitPre then from = exitPre end
	-- (the queue: one tank plans at most every N.GAP s unless a block crosses its route)
	if o.Key and queueOn() then
		local last = Q.Last[o.Key]
		local w = (not o.Urgent) and last and last + N.GAP - os.clock()
		if w and w > 0 then N.Count("QGapWaits"); task.wait(w) end
		if o.Stale and o.Stale() then N.Count("QStale") return nil, false end
		Q.Last[o.Key] = os.clock()
	end
	local pts, partial, status = compute(from, goal, o)
	if status == "Stale" then return nil, false end
	local pre, endAt = exitPre or nil, goal
	-- (the path-finder's points then start outside the ditch)
	-- the goal is inside something: aim for the nearest open spot round it
	if not pts and (status == Enum.PathStatus.FailFinishNotEmpty or status == Enum.PathStatus.NoPath) then
		local g2 = N.NearestOpen(goal, o, 16)
		if g2 then endAt = g2; pts, partial, status = compute(from, g2, o) end
	end
	-- the start is wedged: first a few studs out to open ground, then the route from there
	if not pts and not exitPre and status == Enum.PathStatus.FailStartNotEmpty then
		local s2 = N.NearestOpen(from, o, 10)
		if s2 then
			pre = s2
			pts, partial = compute(s2, endAt, o)
			if not pts and endAt == goal then
				local g2 = N.NearestOpen(goal, o, 16)
				if g2 then endAt = g2; pts, partial = compute(s2, g2, o) end
			end
		end
	end
	if not pts then
		N.Count("RouteFail")
		return pre and { pre } or nil, true
	end
	if partial then N.Count("RoutePartial") end
	if #pts == 0 then pts = { endAt } elseif not partial then pts[#pts] = endAt end
	if exitPre then
		-- (the climb out is always its own leg: no short cut back across the ditch floor)
		local out = pull(exitPre, pts, o)
		table.insert(out, 1, exitPre)
		return out, partial
	end
	if pre then table.insert(pts, 1, pre) end
	return pull(from, pts, o), partial
end

return N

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
]]
local PFS = game:GetService("PathfindingService")
local N = {}
local RADII = { 3.2, 2.4, 1.8 }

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

local function compute(from, goal, costs)
	local partial, fail
	for _, r in RADII do
		local path = PFS:CreatePath({ AgentRadius = r, AgentHeight = 4.5, AgentCanJump = false, WaypointSpacing = 5, Costs = costs })
		local ok = pcall(function() path:ComputeAsync(from, goal) end)
		if ok then
			if path.Status == Enum.PathStatus.Success then
				local pts = {}
				for k, w in path:GetWaypoints() do if k > 1 then table.insert(pts, w.Position) end end
				return pts, false, path.Status
			elseif path.Status == Enum.PathStatus.ClosestNoPath and not partial then
				local w = path:GetWaypoints()
				if #w > 1 then
					partial = {}
					for k, p in w do if k > 1 then table.insert(partial, p.Position) end end
				end
			end
			-- (a wide agent can fail at the start where a narrower one fits: keep trying, remember the reason)
			if not fail and path.Status ~= Enum.PathStatus.ClosestNoPath then fail = path.Status end
		end
	end
	if partial then return partial, true, Enum.PathStatus.ClosestNoPath end
	return nil, false, fail or Enum.PathStatus.NoPath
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
			if flat(pts[j] - anchor).Magnitude < 60 and o.Clear(anchor, pts[j]) and not N.CrossesRiver(anchor, pts[j], 2) then best = j break end
		end
		table.insert(out, pts[best])
		anchor = pts[best]; k = best + 1
	end
	return out
end

function N.Route(from, goal, o)
	-- a goal out on the ice: the nearest open spot on the bank instead
	if N.InRiver(goal, 1) then
		local g2 = N.NearestOpen(goal, o, 24)
		if g2 then goal = g2 end
	end
	local pts, partial, status = compute(from, goal, o.Costs)
	local pre, endAt = nil, goal
	-- the goal is inside something: aim for the nearest open spot round it
	if not pts and (status == Enum.PathStatus.FailFinishNotEmpty or status == Enum.PathStatus.NoPath) then
		local g2 = N.NearestOpen(goal, o, 16)
		if g2 then endAt = g2; pts, partial, status = compute(from, g2, o.Costs) end
	end
	-- the start is wedged: first a few studs out to open ground, then the route from there
	if not pts and status == Enum.PathStatus.FailStartNotEmpty then
		local s2 = N.NearestOpen(from, o, 10)
		if s2 then
			pre = s2
			pts, partial = compute(s2, endAt, o.Costs)
			if not pts and endAt == goal then
				local g2 = N.NearestOpen(goal, o, 16)
				if g2 then endAt = g2; pts, partial = compute(s2, g2, o.Costs) end
			end
		end
	end
	if not pts then
		return pre and { pre } or nil, true
	end
	if #pts == 0 then pts = { endAt } elseif not partial then pts[#pts] = endAt end
	if pre then table.insert(pts, 1, pre) end
	return pull(from, pts, o), partial
end

return N

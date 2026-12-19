--[[
	RouteLine (server, one per session; pathfinding Phase 1, 12 Dec 2026). Owner: "Yes build it but also make it a
	setting for people to turn off". Each tank of the platoon publishes the route it has just planned as its model
	attribute "Route"; StarterPlayerScripts.RouteLineClient draws it for the player's selected tanks (Style Guide
	"Route line"). No RemoteEvent: an attribute the client reads.

	Format "x,y,z;x,y,z;..."   at most 40 points, from where the tank was to its goal (the planned route, simplified)

	Only where the tanks will drive, never danger (owner, 13 Dec 2026: "No red on the route at all"). The red
	stretches, the guns that saw the route and their last-seen spots were removed from here and from the client,
	so no client is ever sent them (an exploiter can't read what isn't sent).
	Cost: each tank is written at most once per 0.5 s (the last plan is always written); the attribute is cleared
	when the tank arrives, is driven by the player, gets a new route or is knocked out.
]]
local Kit = require(script.Parent.Kit)
local M = {}
M.MAXP = 40         -- points sent
M.GAP = 0.5         -- s: least time between two writes for one tank
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local live = setmetatable({}, { __mode = "k" })   -- u -> { Pts, Path, Seq, NextPaint, Due }

-- write the attribute
local function paint(u, r)
	if not (u.Model and u.Model.Parent and r.Pts) then return end
	r.NextPaint = os.clock() + M.GAP; r.Due = nil
	local parts = {}
	for _, p in r.Pts do table.insert(parts, string.format("%.1f,%.1f,%.1f", p.X, p.Y, p.Z)) end
	u.Model:SetAttribute("Route", table.concat(parts, ";"))
end
-- write now, or at the end of the 0.5 s gap (then with the newest route: the last plan always shows)
local function schedule(u, r)
	local now = os.clock()
	if now >= (r.NextPaint or 0) then
		r.NextPaint = now + M.GAP
		local seq = r.Seq
		task.defer(function() if r.Seq == seq and r.Pts then paint(u, r) end end)
	elseif not r.Due then
		r.Due = true
		task.delay(r.NextPaint - now, function() if r.Due and r.Pts then paint(u, r) end end)
	end
end

-- at most MAXP points: drop the point that bends the line least, again and again (corners stay)
local function simplify(from, pts)
	local P = { from }
	for _, p in pts do if flat(p - P[#P]).Magnitude > 0.5 then table.insert(P, p) end end
	while #P > M.MAXP do
		local bestK, bestA = 2, math.huge
		for k = 2, #P - 1 do
			local a, b, c = flat(P[k - 1]), flat(P[k]), flat(P[k + 1])
			local area = math.abs((b - a):Cross(c - a).Y)
			if area < bestA then bestK, bestA = k, area end
		end
		table.remove(P, bestK)
	end
	return P
end

-- a new plan for u (wps: the points it will drive, not including where it is now)
function M.Publish(u, wps)
	if not (u.Model and u.Pos) then return end
	local r = live[u]
	if not r then r = {}; live[u] = r end
	r.Path = wps
	r.Seq = (r.Seq or 0) + 1
	if not wps or #wps == 0 then r.Pts = nil; r.Due = nil; u.Model:SetAttribute("Route", nil) return end
	r.Pts = simplify(u.Pos, wps)
	schedule(u, r)
end

-- arrived, taken over by the player, knocked out, or on another route: no line
task.spawn(function()
	while Kit.Alive() do
		task.wait(1)
		for u, r in live do
			if r.Pts and (u.Destroyed or u.Possessed or u.Arrived or u.Path ~= r.Path or not (u.Model and u.Model.Parent)) then
				r.Pts = nil; r.Due = nil; r.Seq = (r.Seq or 0) + 1
				if u.Model then u.Model:SetAttribute("Route", nil) end
			end
		end
	end
end)

return M

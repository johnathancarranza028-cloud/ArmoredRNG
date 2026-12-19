-- Unstick: the stuck watchdog's escalation for platoon tanks (13 Dec 2026, after the Berlin Phase 0 after-run).
-- SquadServer's 12 s watchdog (no closer to the goal in 12 s: "Stuck12s") calls U.Fire. Each firing at the same spot
-- (within 6 studs, under 40 s since the last) goes one step further:
--   1st: the old glide - an open spot within 8 studs on toward the next route point, touching no hull at all.
--   2nd: the search widens to 16 studs and may brush our own tanks (never a wreck, an enemy or a support vehicle).
--   3rd: also, for 8 s, the drive-through-friends rule applies while it is waiting in a lane or giving way
--        (u.UnForceUntil), it may squeeze past mates (never through a wall: no ghost), and a point behind it is reversed to at any distance
--        (u.RevAnyUntil, read by Steer.Approach).
--   4th on: if no spot is found, a short nudge (up to 6 studs) out along the clearest direction.
--   7th: it gives up - holds where it is (Final = here, Arrived) and the player is told "can't get there".
-- A firing that finds no spot fires again 4 s later instead of 12 (Stuck12s counts the 12 s ones, StuckRefire these),
-- so a pinned tank reaches the nudge in under 30 s.
-- Every glide is seen moving (4 studs/s, SquadServer's RescueTo): nothing is teleported. A glide never crosses a
-- building, the river ice, one of our gun pits (KeepOut), a step or wall too high to drive, or a wreck's collision.
-- Studio only: the workspace attribute NavUnstickOff keeps it at step 1 (the old watchdog), for A/B runs.
local RunService = game:GetService("RunService")
local Nav = require(script.Parent:WaitForChild("TankNav"))
local U = {}
local C   -- SquadServer's helpers (U.Init)
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function probe() return workspace:GetAttribute("NavProbe") end

function U.Init(ctx) C = ctx end

-- one of our own platoons' tanks (alive or knocked out): not a map wreck, an enemy or a support vehicle
local function mate(o) return o.Index ~= math.huge and not o.StaticHull and not o.Hard end
local function kind(o)
	if o.StaticHull then return "wreck" elseif o.Hard then return "convoy" elseif o.Index == math.huge then return "enemy" end
	return o.Destroyed and "matewreck" or "mate"
end
U.Kind = kind

-- NavProbe: why the last move was refused (kept on the unit for the wedge and stuck logs)
-- (with NavProbe on, the model shows it too - attribute NavWhy = "why@clock" - so a Studio test can read why a
--  tank stopped: v2520 batch)
function U.Why(u, why)
	if probe() then
		u.NavWhy = why
		if u.Model then u.Model:SetAttribute("NavWhy", string.format("%s@%.1f", why, os.clock())) end
	end
end

-- a straight glide a -> b: no building / ice / gun pit (SquadServer segmentClear), no step over 2.2 studs between
-- samples, nothing solid at hull height on the way (walls, wreck blockers; a part it already touches is not hit)
local function glideClear(a, b)
	if not C.SegClear(a, b) or Nav.CrossesLabel(a, b, "TankNoGo") then return false end
	-- (nor into a TankNoGo folder box - a bank, ditch or water - from outside: CrossesLabel sees only RouteCost labels,
	--  and a glide put Psel tanks inside RoadBank_K3, 14 Dec)
	if C.Bank and not C.Bank(a) then local d = flat(b - a); for k = 1, math.ceil(d.Magnitude / 1.5) do if C.Bank(a + d * math.min(1, k * 1.5 / d.Magnitude)) then return false end end end
	local d = flat(b - a)
	local n = math.max(1, math.ceil(d.Magnitude / 1.5))
	local y = a.Y
	for k = 1, n do
		local p = a + d * (k / n)
		local g = C.Ground(p.X, p.Z, y + 1)
		if not g or math.abs(g.Y - y) > 2.2 then return false end
		y = g.Y
	end
	if d.Magnitude > 0.5 and workspace:Spherecast(a + Vector3.new(0, 2.6, 0), 1.6, Vector3.new(d.X, b.Y - a.Y, d.Z), C.Ray) then return false end
	return true
end

-- fired by SquadServer's watchdog; returns a spot to glide to, or nil (SquadServer then plans again)
function U.Fire(u, tgt, now)
	local off = RunService:IsStudio() and workspace:GetAttribute("NavUnstickOff")
	if u.UnAt and flat(u.Pos - u.UnAt).Magnitude < 6 and now - (u.UnT or 0) < 40 then u.UnN = (u.UnN or 1) + 1 else u.UnN = 1; u.UnAt = u.Pos end
	u.UnT = now
	Nav.Count(u.UnFast and "StuckRefire" or "Stuck12s"); u.UnFast = nil
	local n = off and 1 or u.UnN
	local B = C.Blockers
	local brush = n >= 2
	local function hullAt(p, margin)
		for _, o in B do
			if o ~= u and o.Pos and not (brush and mate(o)) and C.Overlap(p, u.Yaw, o.Pos, o.Yaw, (o.Grow or 0) + (margin or 0.5), u, o) then return o end
		end
		return nil
	end
	-- NavProbe: what it is pressed against, and what held it
	if probe() then
		local near = {}
		for _, o in B do
			if o ~= u and o.Pos and C.Overlap(u.Pos, u.Yaw, o.Pos, o.Yaw, (o.Grow or 0) + 0.6, u, o) then table.insert(near, kind(o)) end
		end
		Nav.Log(string.format("stuck P%s at (%.0f, %.0f) n %d why %s lane %s yield %s halt %s touching [%s]", tostring(u.Index), u.Pos.X, u.Pos.Z, u.UnN,
			tostring(u.NavWhy), u.LaneBlocker and kind(u.LaneBlocker) or "-", u.Yielding and "y" or "-", (u.HaltUntil and now < u.HaltUntil) and "y" or "-", table.concat(near, ",")))
		u.NavWhy = nil
	end
	-- (the 7th firing at the same spot: give up - hold here and tell the player. Each firing can run ~2,000 queries;
	--  an unreachable point used to fire every 4 s for as long as the order stood - Exploit Hunter L1/L2, 13 Dec 2026)
	if n >= 7 and not off then
		Nav.Count("UnstickGiveUp")
		u.UnN = 0; u.UnAt = nil; u.NavBest = nil
		u.Path = nil; u.Final = u.Pos; u.Arrived = true
		local pl = u.Squad and u.Squad.Player
		if pl then pl:SetAttribute("TargetFeedback", string.format("Tank %s can't get there - holding where it is.", tostring(u.Index)) .. "|" .. tostring(now)) end
		return nil
	end
	if n >= 2 then Nav.Count("Unstick" .. math.min(n, 4)) end
	if n >= 3 then
		u.UnForceUntil = now + 8; u.RevAnyUntil = now + 8
		u.SqueezeUntil = now + 3   -- (no ghost: nothing passes through walls - Director, 13 Dec 2026)
	end
	local dir = flat(tgt - u.Pos)
	local spot
	if dir.Magnitude > 0.5 then
		local R = n >= 2 and 16 or 8
		local c = u.Pos + dir.Unit * math.min(8, dir.Magnitude)
		-- (every check inside the ring search: a spot that fails one doesn't end the search)
		spot = Nav.NearestOpen(c, {
			Open = function(p) return flat(p - u.Pos).Magnitude <= 16 and C.IsOpen(p, u.Yaw) and not C.NoGo(p) and not hullAt(p)
				and not hullAt((u.Pos + p) / 2) and glideClear(u.Pos, p) end,
			Ground = function(p) return C.Ground(p.X, p.Z, u.Pos.Y) end }, R)
	end
	-- last resort: a short nudge out along the clearest of 16 directions, onto ground no wreck / enemy covers
	if not spot and n >= 4 then
		local best, bd = nil, 1.4
		for k = 0, 15 do
			local a = k / 16 * math.pi * 2
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			for r = 6, 1.5, -1.5 do
				if r <= bd then break end
				local g = C.Ground(u.Pos.X + d.X * r, u.Pos.Z + d.Z * r, u.Pos.Y)
				if g and math.abs(g.Y - u.Pos.Y) < 2.2 and not C.NoGo(g) and not hullAt(g, 0) and glideClear(u.Pos, g) then best, bd = g, r break end
			end
		end
		spot = best
		if spot then Nav.Count("UnstickNudge") end
	end
	if not spot and not off then Nav.Count("UnstickNoSpot"); u.UnFast = true; u.NavBestT = now - 8 end
	-- (+-1 s, so pinned tanks don't all fire in the same frame - EH L2)
	u.NavBestT += math.random() * 2 - 1
	if probe() then Nav.Log(string.format("  -> %s", spot and string.format("glide %.1f studs (step %d)", flat(spot - u.Pos).Magnitude, n) or "no spot, replan")) end
	return spot
end

return U

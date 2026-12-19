local Kit = require(script.Parent.Kit)
--[[
	AutoLate - the late tanks' own route checks (First Fight round 5h, Director 7 Dec 2026).

	When a hold's route check says "go" (SquadServer routeStep; or the bound crosses: its tanks are the go), only the
	tanks that can go then are in it
	(AutoRoute.GoTanks: not knocked out, repairing, in camp, immobile, on a manual order or the player's). Every other
	tank of the platoon - and any tank that comes back later (a respawn, a repaired one, a go tank sent back to repair
	or knocked out since) - is LATE: the first time AUTO would send it toward that same next point (autoStep's `go`),
	it is held where it is and gets its own check, from its own position at its own speed:
	  route clear -> go;
	  covered -> the hold's mortar call if it is still unused (the same one-call-per-hold rule: lineSmoke), go when the
	    screen has grown and a second look finds the route clear, else wait;
	  no call left -> wait and look again every LOOK s;
	  always go at CAP s (SquadServer's FLANK_WAIT_MAX) from the start of its check.
	It ends when that point is ours, AUTO's target changes, AUTO goes off, a new hold starts, or LATE_MAX s pass.
	Telemetry (Kit.Folder): AutoLateRoute "late SU152 #3 (repairing): next <point>, n guns over m samples ...: names,
	choice: go | smoke (<sides>) | wait (...) | wait (smoke up, still covered) | go (smoke up) | go (cap)" and
	AutoLateRouteLog (the last 8, "<os.clock()> <line>" joined with " | ").

	M.Init(ctx)                    lineSmoke, owner(i), flagGoal(i), zname(i), autoOn(sq), cap, hpOf, flat
	M.Start(sq, h, target, go, out)   at a hold's go: the go tanks, and why the others are out
	M.Filter(sq, go, target) -> go    autoStep's `go` less the late tanks still checking (starts their checks)
	M.Stop(sq, why)
	M.Pending(sq) -> names            the late tanks still checking, for the status line
]]
local AutoRoute = require(script.Parent.AutoRoute)
local AutoHold = require(script.Parent.AutoHold)

local M = {}
local C
M.LATE_MAX = 240   -- s after the go that a late tank still gets its own check
M.LOOK = 2         -- s between looks
M.MOVED = 20       -- studs: a tank that has moved this far since its route was worked out gets a new one

function M.Init(ctx) C = ctx end

local function say(line)
	local F = Kit.Folder
	F:SetAttribute("AutoLateRoute", line)
	local log = string.split(F:GetAttribute("AutoLateRouteLog") or "", " | ")
	if log[1] == "" then table.remove(log, 1) end
	table.insert(log, string.format("%.0f %s", os.clock(), line))
	while #log > 8 do table.remove(log, 1) end
	F:SetAttribute("AutoLateRouteLog", table.concat(log, " | "))
end
M.Say = say

function M.Start(sq, h, target, go, out)
	local lr = { Target = target, T0 = os.clock(), Until = os.clock() + M.LATE_MAX, Go = {}, Why = {}, WhyAt = {}, Checks = {}, H = h }
	for _, u in go or {} do lr.Go[u] = true end
	-- (WhyAt: by platoon slot - a wreck comes back repaired or replaced as a new unit in the same slot)
	for u, why in out or {} do lr.Why[u] = why; if u.Index then lr.WhyAt[u.Index] = why end end
	sq.LateRoute = lr
	return lr
end

function M.Stop(sq, why)
	local lr = sq and sq.LateRoute
	if not lr then return end
	sq.LateRoute = nil
	sq.LateBlockTest = nil
	if why ~= "new hold" then sq.LateTest = nil end
	local n = 0
	for _, chk in lr.Checks do if not chk.Done then n += 1 end end
	if n > 0 then say(string.format("late checks ended (%s): %d tank(s) released", why, n)) end
end

-- one late tank's check (its own task)
local function run(sq, lr, u, chk)
	local goal = C.flagGoal(lr.Target)
	local tn = C.zname(lr.Target)
	local smp, from
	local function live() return sq.LateRoute == lr and not u.Destroyed and u.Pos ~= nil end
	local function line(ex, choice)
		local scr = ex.Screened or 0
		say(string.format("late %s (%s): next %s, %d guns over %d samples (%d studs; %d known, %d revealed; %d screened): %s%s%s, choice: %s",
			chk.Name, chk.Why, tn, ex.N, ex.Samples or 0, ex.Len or 0, ex.Known or 0, ex.Revealed or 0, scr,
			ex.N > 0 and table.concat(ex.Names, ", ") or "-", scr > 0 and (" (screened: " .. table.concat(ex.ScreenedNames, ", ") .. ")") or "",
			AutoRoute.TankSay(ex), choice))
	end
	local waited = false
	while live() do
		local now = os.clock()
		-- (a tank that can't drive - a track off again, no driver - waits; its cap counts from when it can)
		local okI, imm = pcall(AutoHold.Immobile, u)
		if okI and imm then chk.T0 = now; chk.GoAt = nil; task.wait(M.LOOK); continue end
		local capped = now - chk.T0 >= C.cap
		if not (chk.GoAt and now < chk.GoAt and not capped) then
			-- (the route from where the tank is now: worked out again if it has moved since - it yields)
			if not smp or (from and C.flat(u.Pos - from).Magnitude > M.MOVED) then
				from = u.Pos
				smp = AutoRoute.Samples(AutoRoute.Route(from, goal), goal)
				if not live() then break end
			end
			local info = AutoRoute.SampleInfo(smp)
			local ex = AutoRoute.Exposure(sq, smp, sq.LateBlockTest, AutoRoute.Riders(sq, info, { u }))
			if ex.N == 0 then
				line(ex, chk.Smoke and "go (smoke up)" or waited and "go (route clear now)" or "go")
				break
			end
			if capped then
				line(ex, chk.Smoke and "go (cap; smoke up)" or "go (cap)")
				break
			end
			if chk.GoAt then
				-- (round 5h, the look again at GoAt: the screen has grown and the route is still covered)
				chk.GoAt = nil
				line(ex, "wait (smoke up, still covered)")
				waited = true
			elseif not chk.Tried then
				chk.Tried = true
				local call, whyNot = C.lineSmoke(sq, lr.H, AutoRoute.RouteScreen(smp, ex, goal), "late route " .. chk.Name)
				if call then
					chk.Smoke = true
					chk.GoAt = math.min(call.GoAt, chk.T0 + C.cap)
					line(ex, "smoke (" .. tostring(ex.ScreenSay or "?") .. ")")
				else
					line(ex, "wait (no smoke: " .. tostring(whyNot) .. ")")
					waited = true
				end
			end
		end
		task.wait(M.LOOK)
	end
	chk.Done = true
end

local function startCheck(sq, lr, u)
	local chk = { T0 = os.clock(), Name = AutoRoute.TankName(u), Why = lr.Why[u] or (u.Index and lr.WhyAt[u.Index] and (lr.WhyAt[u.Index] .. ", back")) or "not in the go" }
	lr.Checks[u] = chk
	task.spawn(function()
		local ok, err = pcall(run, sq, lr, u, chk)
		if not ok then warn("[Auto] late route: " .. tostring(err)); chk.Done = true end
	end)
end

function M.Filter(sq, go, target)
	local lr = sq.LateRoute
	if not lr then return go end
	local now = os.clock()
	if now > lr.Until then M.Stop(sq, "time") return go end
	if target ~= lr.Target then M.Stop(sq, "target changed") return go end
	if C.owner(lr.Target) == "Allied" then M.Stop(sq, "point taken") return go end
	if not C.autoOn(sq) then M.Stop(sq, "AUTO off") return go end
	-- (a tank knocked out or sent back to repair since - a go tank, or a late one already let go - is late again:
	--  it gets a fresh check when it comes back)
	for _, u in sq.Units do
		if u.Destroyed or (C.hpOf(u) or 1) < 0.3 then
			local chk = lr.Checks[u]
			if lr.Go[u] or (chk and chk.Done) then
				lr.Go[u] = nil; lr.Checks[u] = nil
				lr.Why[u] = u.Destroyed and "knocked out" or "repairing"
				if u.Index then lr.WhyAt[u.Index] = lr.Why[u] end
			end
		end
	end
	local keep = {}
	for _, u in go do
		local chk = lr.Checks[u]
		if lr.Go[u] or (chk and chk.Done) then
			table.insert(keep, u)
		elseif not chk then
			-- (round 5h Play 1: an immobile tank - a track off - got its check while it couldn't drive and went at the cap
			--  unchecked. It is held until it can drive; its check starts then)
			local okI, imm = pcall(AutoHold.Immobile, u)
			if not (okI and imm) then startCheck(sq, lr, u) end
		end
	end
	return keep
end

function M.Pending(sq)
	local lr = sq and sq.LateRoute
	if not lr then return nil end
	local t = {}
	for _, chk in lr.Checks do if not chk.Done then table.insert(t, chk.Name) end end
	return #t > 0 and table.concat(t, ", ") or nil
end

return M

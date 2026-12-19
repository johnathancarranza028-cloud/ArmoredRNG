local Kit = require(script.Parent.Kit)
--[[
	Convoy — road manners for our self-driving vehicles that aren't platoon tanks: the OFFENSIVE support tanks
	and the mobile AA (EnemyArmor units marked u.Convoy = true). (Support-drive fix, 6 Dec 2026.) Enemy vehicles,
	the recovery ARV and the Advance event's tanks keep EnemyArmor's old rules (but count as hulls here).

	Before this they kept only a 5.8-stud circle off other hulls: a nose sank ~3 studs into the tank ahead, and
	two tanks meeting both stopped, reversed and tried again. The platoon (SquadServer.drive) already had lanes,
	giving way and pulling aside; this is the same manners for the support vehicles, which always give way to
	the platoon.

	C.Frame(units)                       once per Heartbeat: who is on the road (platoon + our support vehicles)
	C.Others                             that list
	C.IsPlatoon(o)
	C.Half(o) -> half, r                 two-circle footprint (platoon: SquadServer's 2.3 / 2.25; others from HullSize)
	C.Overlap(p1, y1, a, p2, y2, b, m)   footprints of a at (p1, y1) and b at (p2, y2) overlap (margin m)
	C.Lane(u, lk, vt, remain, now) -> vt, laneBlocker   brake for a hull in the lane ahead, match a leader, give
	                                     way; walking pace past crews and our infantry; a nose dip when it brakes
	                                     to give way
	C.HullStop(u, np, statics, units) -> blocker?   a move that pushes deeper into another hull or a gun position
	C.TurnStop(u, yaw0, statics, units) -> blocker?  a turn on the spot that swings the hull into another hull or a gun position
	C.MakeWay(u, now, findSpot, moveTo)  stopped, and a platoon tank (or a senior support vehicle) is waiting on it:
	                                     pull aside off its line
]]
local Battle = require(script.Parent.Battle)
local KeepOut = require(script.Parent.KeepOut)

local C = {}
local BRAKE = 9
local platoon = setmetatable({}, { __mode = "k" })
local others = {}
C.Others = others

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function lookOf(yaw) return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) end

function C.Frame(units)
	table.clear(others)
	for _, o in Battle.PlayerHulls or {} do
		if o.Pos and not o.Scrapped then platoon[o] = true; table.insert(others, o) end
	end
	for _, o in units do
		if o.Side == "Allied" and o.Pos and not o.Scrapped and not (o.Spec and o.Spec.Static) and o.Model and o.Model.Parent then
			table.insert(others, o)
		end
	end
end
function C.IsPlatoon(o) return platoon[o] == true end

function C.Half(o)
	if o and platoon[o] then return 2.3, 2.25 end
	if o and o.ConvoyHalf then return o.ConvoyHalf, o.ConvoyR end
	local hs = o and o.Model and o.Model:GetAttribute("HullSize")
	local len, wid = 9.1, 4.5
	if typeof(hs) == "Vector3" then len, wid = math.max(hs.Z, hs.X), math.min(hs.Z, hs.X) end
	local r = math.max(wid / 2, 1.8)
	local half = math.max(0, len / 2 - r)
	if o and o.Model then o.ConvoyHalf, o.ConvoyR = half, r end
	return half, r
end

function C.Overlap(p1, y1, a, p2, y2, b, margin)
	local h1, r1 = C.Half(a)
	local h2, r2 = C.Half(b)
	local f1, f2 = lookOf(y1) * h1, lookOf(y2) * h2
	local lim = r1 + r2 + (margin or 0)
	for _, x in { p1 + f1, p1 - f1 } do
		for _, y in { p2 + f2, p2 - f2 } do
			if flat(x - y).Magnitude < lim then return true end
		end
	end
	return false
end

function C.Lane(u, lk, vt, remain, now)
	local right = lk:Cross(Vector3.yAxis)
	local myHalf, myR = C.Half(u)
	local yieldTo, blocker
	for _, o in others do
		if o ~= u and o.Pos and not o.Destroyed then
			local d = flat(o.Pos - u.Pos)
			local fwd, lat = d:Dot(lk), math.abs(d:Dot(right))
			local olook = lookOf(o.Yaw or 0)
			local oHalf, oR = C.Half(o)
			local ospd = math.abs(o.Speed or 0)
			local lane = myR + oR + 0.4 + math.abs(olook:Dot(right)) * oHalf   -- a crossing hull is wider across our lane
			local beyond = ospd < 0.3 and remain < fwd - (myHalf + myR + oHalf + oR)
			if fwd > 0 and fwd < 22 and lat < lane and not beyond then
				local gap = fwd - (myHalf + myR + oHalf + oR)                -- nose to tail
				local same = ospd > 0.3 and olook:Dot(lk) > 0.5
				-- (a support tank keeps a longer interval than the platoon's 1.2 studs: 3)
				local allow = math.sqrt(2 * BRAKE * 0.6 * math.max(gap - 3, 0)) + (same and ospd * 0.9 or 0)
				vt = math.min(vt, allow)
				-- (a parked hull in our lane short of where we're going: the caller plans round it)
				if ospd < 0.3 and allow < 1 and remain > fwd + 3 then blocker = o end
			end
			-- give way: always to the platoon; among ourselves the higher number waits
			local outranks = platoon[o] or ((o.Index or math.huge) < (u.Index or math.huge))
			if outranks and ospd > 0.8 and fwd > -3 and d.Magnitude < 20 and now > (u.NoYieldUntil or 0) then
				local best = math.huge
				local mylook = lookOf(u.Yaw)
				for t = 0, 2.5, 0.25 do
					local p1 = u.Pos + mylook * math.max(u.Speed or 0, 2) * t
					local p2 = o.Pos + olook * (o.Speed or 0) * t
					best = math.min(best, flat(p1 - p2).Magnitude)
				end
				if best < myHalf + myR + oR + 2 then
					vt = math.min(vt, 0); yieldTo = o
					u.YieldSince = u.YieldSince or now
					-- (don't wait forever on one that's dithering: 6 s for the platoon, 4 s for a mate)
					if now - u.YieldSince > (platoon[o] and 6 or 4) then u.NoYieldUntil = now + 3; u.YieldSince = nil end
				end
			end
		end
	end
	if not yieldTo then u.YieldSince = nil end
	-- the driver stands on the brakes to let a platoon tank by: the hull pitches onto its nose and rocks back
	if yieldTo and not u.Yielding and (u.Speed or 0) > 1.5 then
		u.KickT0 = now; u.KickP = -0.035 * math.clamp((u.Speed or 0) / 6, 0.5, 1.4); u.KickR = 0
	end
	u.Yielding = yieldTo
	-- walking pace past a gun crew or our own men
	if vt > 0 then
		local cap = KeepOut.SlowCap(u.Pos)
		if cap then vt = math.min(vt, cap) end
	end
	return vt, blocker
end

function C.HullStop(u, np, staticHulls, allUnits)
	local function deeper(o)
		if o == u or not o.Pos or o.Scrapped or (o.Spec and o.Spec.Static) then return false end
		if not C.Overlap(np, u.Yaw, u, o.Pos, o.Yaw or 0, o, 0.2) then return false end
		-- (two of our support vehicles already locked together - a shove, a spawn, a blind reverse - would each
		--  refuse every move toward its route for good: the junior one (higher number) drives out through its mate)
		if o.Convoy and not platoon[o] and not o.Destroyed and (u.Index or math.huge) > (o.Index or math.huge)
			and C.Overlap(u.Pos, u.Yaw, u, o.Pos, o.Yaw or 0, o, -0.2) then return false end
		return flat(np - o.Pos).Magnitude <= flat(u.Pos - o.Pos).Magnitude + 1e-3
	end
	for _, o in others do if deeper(o) then return o end end
	-- (enemy tanks and every wreck, ours or theirs)
	for _, o in allUnits do if o.Side ~= "Allied" or o.Destroyed then if deeper(o) then return o end end end
	for _, o in staticHulls do if deeper(o) then return o end end
	local half, r = C.Half(u)
	local e = KeepOut.Blocks(np, u.Pos, u.Yaw, half, r)
	if e then return e.Hull end
	return nil
end

-- a turn on the spot swings the nose and tail: refuse one that swings either INTO another hull or one of our gun
-- positions (one that is already overlapping may turn any way it likes, so it can always get out)
function C.TurnStop(u, yaw0, staticHulls, allUnits)
	local function into(o)
		if o == u or not o.Pos or o.Scrapped or (o.Spec and o.Spec.Static) then return false end
		if flat(o.Pos - u.Pos).Magnitude > 16 then return false end
		return C.Overlap(u.Pos, u.Yaw, u, o.Pos, o.Yaw or 0, o, 0) and not C.Overlap(u.Pos, yaw0, u, o.Pos, o.Yaw or 0, o, 0)
	end
	for _, o in others do if into(o) then return o end end
	for _, o in allUnits do if (o.Side ~= "Allied" or o.Destroyed) and into(o) then return o end end
	for _, o in staticHulls do if into(o) then return o end end
	local half, r = C.Half(u)
	for _, e in KeepOut.List() do
		local lim = e.R + r
		local f1 = lookOf(u.Yaw) * half
		local f0 = lookOf(yaw0) * half
		local d1 = math.min(flat(u.Pos + f1 - e.Pos).Magnitude, flat(u.Pos - f1 - e.Pos).Magnitude)
		local d0 = math.min(flat(u.Pos + f0 - e.Pos).Magnitude, flat(u.Pos - f0 - e.Pos).Magnitude)
		if d1 < lim and d0 >= lim then return e.Hull end
	end
	return nil
end

function C.MakeWay(u, now, findSpot, moveTo)
	if (u.MakeWayUntil or 0) > now or now < (u.NextMakeWay or 0) then return end
	if math.abs(u.Speed or 0) > 0.3 then return end
	u.NextMakeWay = now + 0.5
	for _, a in others do
		-- who is waiting on us: a platoon tank (always), or one of our support vehicles that outranks us - two
		-- meeting nose to nose in a camp lane each waited on the other for good (the junior one pulls aside)
		local lb = a.LaneBlocker
		local waiting = lb and ((platoon[a] and lb.Proxy == u)
			or (not platoon[a] and lb == u and (a.Index or math.huge) < (u.Index or math.huge)))
		if waiting and not a.Destroyed and a.Pos then
			local alook = lookOf(a.Yaw)
			local aright = alook:Cross(Vector3.yAxis)
			local side = flat(u.Pos - a.Pos):Dot(aright) >= 0 and 1 or -1
			for _, try in { { side, 8 }, { side, 10.5 }, { -side, 8 }, { -side, 10.5 }, { side, 13 } } do
				local p = u.Pos + aright * try[1] * try[2] + alook * 1.5
				local spot = findSpot(u, p, u.Yaw, nil, 2.5)
				if spot and math.abs(flat(spot - a.Pos):Dot(aright)) > 6 then
					moveTo(u, spot, u.Yaw)
					u.MakeWayUntil = now + 9; u.MakeWayFor = a
					u.Model:SetAttribute("State", "Giving way")
					return true
				end
			end
		end
	end
	return false
end

return C

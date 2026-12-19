--[[
	SquadAuto - AUTO mode for the player's platoon: AUTO's holds (the first point, the ford), the bound under mortar
	smoke, the route check, capture from cover, autoStep, and the Studio hooks HoldTest / FlankTest.
	Moved out of SquadServer unchanged on 14 Dec 2026 (script size: SquadServer was at its 197.5 KB cap).
	SquadServer: endBound / clearHold (manual orders, leaving, a new battle), Rearm() on ZoneMap.Changed, and
	Init(C) once, where its AUTO block used to run. C holds SquadServer's own table and functions (the same
	objects, not copies): squads, setSlow, moveUnits, moveToPoint, flat, groundAt, inCamp, isOpen, routeOpts, zoneModel.
]]
local Kit = require(script.Parent.Kit)
local ZoneMap = require(script.Parent.ZoneMap)
local Battle = require(script.Parent.Battle)
local TC = require(script.Parent.TankCombat)
local MortarSmoke = require(script.Parent.MortarSmoke)
local AutoHold = require(script.Parent.AutoHold)
local AutoRoute = require(script.Parent.AutoRoute)
local AutoLate = require(script.Parent.AutoLate)
local RunService = game:GetService("RunService")
local M = {}

-- ---------------- AUTO's hold at its first point (First Fight round 3, owner 6 Dec 2026) ----------------
-- The first point AUTO takes in a battle (the zone it was taking flips to us while AUTO is on), the platoon holds it
-- AUTO_HOLD_FIRST seconds - regroup, repair, let smoke and support land - before AUTO picks its next objective.
-- Once per battle (a new session, or ZoneMap.Changed, re-arms it). Ends early on a manual move order (Order /
-- MoveTo / Return), AUTO switched off, or the point lost. Defending a threatened point still wins (autoStep).
-- The ford hold (round 5b), its flank wait, early end and telemetry (AutoHold*, AutoFlankWait): see Squad Commands.
-- Round 5e (owner, 6 Dec 2026): route check before leaving a hold (AutoRouteCheck), hit tank pulls back
-- (AutoPullBack), "holders lost", the ford's flank-wait smoke - see the vault's Squad Commands note.
local AUTO_HOLD_FIRST = 25
local AUTO_HOLD_FORD, FORD_EARLY = 20, 12
local FLANK_WAIT_MAX = 25
local ROUTE_ALT_T = 60   -- s: autoStep favours the point the route check picked instead (round 5e)
-- Round 5f (Director, 6 Dec 2026): revealed guns in the route check, alts before "go", the ford hold's refund
-- (AutoHoldRefund), "first point lost" rule - see Squad Commands.
local REFUND_T = 10
local TARGET_WINDOW = 10   -- s: a capture is AUTO's if the point was its target this recently (round 5h; sq.TargetLeft)
local firstHoldUsed, fordHoldUsed = false, false
local holdRan = false   -- (round 5f: some hold this battle has run its course - ended by its own rules, not cut off)
local HOLD_TELE = { first = { "AutoHoldUntil", "AutoHoldZone", "AutoHoldEndWhy" }, ford = { "AutoHold2Until", "AutoHold2Zone", "AutoHold2EndWhy" } }
-- The bound (round 5): when the hold ends by its timer, the tanks at its spots cross the road together under a free
-- mortar smoke screen called 6 s before the end (tryMortarCall below). sq.Bound = { Units, Target, Wait, GoAt, Call,
-- Sgn, ScreenZ, FarZ } while it runs. endBound: it's over (the rounds already fired still land: the server's clouds
-- are in Battle.Smoke and the client has the whole plan).
local function endBound(sq, why)
	local b = sq and sq.Bound
	if not b then return end
	sq.Bound = nil
	b.Over = true
	Kit.Folder:SetAttribute("AutoBoundEnd", os.clock())
	Kit.Folder:SetAttribute("AutoBoundEndWhy", why)
end
-- setStatus: put AUTO's status line back to a plain "holding <zone>" (its countdown stops) until AUTO's next step
-- byTimer: the hold ran its full time (a waiting bound then goes ahead; anything else that ends the hold - a manual
-- order, AUTO off, the point lost - cancels it)
-- why: AutoHoldEndWhy / AutoHold2EndWhy ("time", "all in place", "manual order", "AUTO off", "point lost", ...)
local function clearHold(sq, setStatus, byTimer, why)
	local h = sq and sq.Hold
	if not h then return end
	sq.Hold = nil
	sq.RouteBlockTest = nil
	sq.AltClearTest = nil
	local T = HOLD_TELE[h.Kind] or HOLD_TELE.first
	Kit.Folder:SetAttribute(T[1], nil)
	Kit.Folder:SetAttribute(T[2], nil)
	Kit.Folder:SetAttribute(T[3], why or "ended")
	-- (round 5f: a crossing lost straight away - no tank there yet, the enemy flipped it back - costs no hold)
	local held = os.clock() - (h.T0 or 0)
	if byTimer then holdRan = true
	elseif h.Kind == "ford" and (why == "ford lost" or why == "point lost") and held < REFUND_T and not holdRan then
		fordHoldUsed = false
		Kit.Folder:SetAttribute("AutoHoldRefund", string.format("%s lost after %.0f s: ford hold re-armed", h.Name or "?", held))
	end
	if not byTimer then endBound(sq, "hold ended early") end
	local p = sq.Player
	if setStatus and p and p.Parent and p:GetAttribute("AutoMode") then
		p:SetAttribute("AutoStatus", sq.Bound and "Smoke: mortars" or ("holding " .. h.Name))
	end
end
-- AUTO's status line while a hold runs (its own 1 s loop and autoStep both use it)
local function holdStatus(h)
	local w = h.Wait
	if w and w.Phase == "route" then
		return string.format("holding %s: %s", h.Name, w.GoAt and "smoke on the route" or w.Fire and "route under fire" or "checking route")
	end
	if w then return string.format("holding %s: flank guns (%d)%s", h.Name, w.Now, w.Smoke and ", smoke called" or "") end
	return string.format("holding %s (%d s)%s", h.Name, math.max(1, math.ceil(h.Until - os.clock())), h.Flank and ": flank guns" or "")
end
M.endBound, M.clearHold, M.holdStatus = endBound, clearHold, holdStatus
-- a new battle (SquadServer's ZoneMap.Changed): the holds are armed again; ranOnly: holdRan only
function M.Rearm(ranOnly)
	if not ranOnly then firstHoldUsed, fordHoldUsed = false, false end
	holdRan = false
end

-- ================= AUTO mode: the platoon commands itself =================
-- Every few seconds: tanks badly hurt go back to camp to repair; if a point we hold is contested or being
-- lost, the nearest third of the platoon (at least one tank) goes to hold it; everyone else takes the best
-- next point (one we can order onto: nearest to the platoon, fewest enemies seen there, already part-taken).
-- Orders stick until the point changes hands, so tanks aren't jerked about.
function M.Init(C)
	local squads, setSlow, moveUnits, moveToPoint, flat, groundAt = C.squads, C.setSlow, C.moveUnits, C.moveToPoint, C.flat, C.groundAt
	local inCamp, isOpen, routeOpts, zoneModel = C.inCamp, C.isOpen, C.routeOpts, C.zoneModel
	local AC = require(game.ReplicatedStorage.Squads.AutoConfig)
	local uid = tostring(Kit.UserId)
	local function zinfo(i)
		local m = zoneModel(i)
		if not m then return 0, false, 0 end
		return m:GetAttribute("Enemies_" .. uid) or 0, m:GetAttribute("Contested_" .. uid) == true, m:GetAttribute("Capture_" .. uid) or 0
	end
	-- who may use it: in the group, or owns the pass (both unset = everyone) - each party member for himself
	local function checkAuto(p)
		local ok = (AC.GroupId or 0) == 0 and (AC.GamePassId or 0) == 0
		if not ok and (AC.GroupId or 0) > 0 then local s, r = pcall(function() return p:IsInGroup(AC.GroupId) end); ok = s and r end
		if not ok and (AC.GamePassId or 0) > 0 then
			local s, r = pcall(function() return game:GetService("MarketplaceService"):UserOwnsGamePassAsync(p.UserId, AC.GamePassId) end)
			ok = s and r
		end
		p:SetAttribute("AutoAllowed", ok == true)
	end
	task.spawn(checkAuto, Kit.Player)
	Kit.Bind(Kit.MembersChanged.Event, function(p, joined) if joined then checkAuto(p) end end)
	-- a pass bought in-game unlocks it at once
	Kit.Bind(game:GetService("MarketplaceService").PromptGamePassPurchaseFinished, function(p, passId, bought)
		if Kit.IsMember(p) and bought and passId == AC.GamePassId then p:SetAttribute("AutoAllowed", true) end
	end)
	-- tanks lost attacking / holding zone i in the last `win` seconds
	local function lossesAt(sq, i, win)
		local list = sq.ZoneLoss and sq.ZoneLoss[i]
		if not list then return 0 end
		local t, n = os.clock(), 0
		for _, lt in list do if t - lt < (win or 150) then n += 1 end end
		return n
	end
	local OVERWATCH = { TD = true, SPG = true, Artillery = true }
	local function inZoneGroup(u, z) return u.Group and u.Group.Kind == "Zone" and u.Group.Zone == z end
	-- ---------- the bound: a free mortar smoke screen, then the platoon crosses the road together (round 5) ----------
	-- 6 s before the first-point hold ends (owner, 6 Dec 2026) AUTO calls the mortars if the zone has `bound` map data,
	-- AUTO has a target and enough tanks sit fit at their hold spots: min(3, fit tanks the squad fields), never fewer
	-- than 2 (parties field 2-3 each). They wait there until the later of the hold's end and the middle of the screen
	-- 70 % grown, then all go together at full speed; SPGs / TDs drop back to their slow overwatch once past the
	-- screen. AUTO's target is locked while it runs; it ends when everyone is across or 25 s after the go.
	-- Telemetry on Kit.Folder: AutoSmokeAt / X0 / X1 / Z / N / GoAt / Clouds / Target, AutoSmokeSkip (why not),
	-- AutoSmokeTopUp, AutoBoundGo, AutoBoundEnd, AutoBoundEndWhy (all os.clock()).
	local MORTAR_LEAD = 6
	local BOUND_MAX = 25
	local function hpOf(u) return (u.Health or 1) / math.max(1, u.MaxHealth or 1) end
	local function boundFit(u)
		if u.Destroyed or u.Possessed or not u.Pos then return false end
		if u.AutoHoldUntil and os.clock() < u.AutoHoldUntil then return false end
		return hpOf(u) >= 0.3
	end
	local function boundSay(sq, text)
		local p = sq.Player
		if not (p and p.Parent) then return end
		if p:GetAttribute("AutoMode") then p:SetAttribute("AutoStatus", text) end
		-- (the status line is hidden while he drives a tank himself: a feed line instead, the same words)
		if sq.Driven then pcall(function() game.ReplicatedStorage.Squads.SupplyFeed:FireClient(p, 0, text) end) end
	end
	AutoHold.Init({ flat = flat, groundAt = groundAt, inCamp = inCamp, moveToPoint = moveToPoint, moveUnits = moveUnits, isOpen = isOpen,
		setSlow = setSlow, zoneModel = zoneModel, uid = uid, hpOf = hpOf, TC = TC, isOpen = isOpen })
	AutoRoute.Init({ flat = flat, groundAt = groundAt, TC = TC, routeOpts = routeOpts, inCamp = inCamp, hpOf = hpOf })
	-- the centre of the platoon AUTO plans with: its fit tanks out of camp repair, not on a manual order (autoStep's
	-- "alive")
	local function fieldCentre(sq)
		local c, n, now = Vector3.zero, 0, os.clock()
		for _, u in sq.Units do
			if not u.Destroyed and u.Pos and not (u.AutoHoldUntil and now < u.AutoHoldUntil) then
				local hp = hpOf(u)
				if hp >= 0.3 and not (u.Group and u.Group.Kind == "Camp" and hp < 0.85) then c += u.Pos; n += 1 end
			end
		end
		return n > 0 and c / n or nil
		end
	-- the points AUTO may take next, best first: { {I = zone, S = score} } (autoStep takes the first; the route check
	-- looks at the rest when the first one's route is covered). Scored on distance from the platoon (c), enemies seen
	-- there, progress made, tanks lost there lately; the current target, the bound's and the route check's pick favoured
	local function nextTargets(sq, c)
		local list = {}
		local alt = sq.RouteAlt
		if alt and (os.clock() >= alt.Until or ZoneMap.Owner(alt.Target) == "Allied") then sq.RouteAlt = nil; alt = nil end
		for i = 1, ZoneMap.Count do
			local zd = ZoneMap.Data.Zones[i]
			if not zd.home and ZoneMap.Owner(i) ~= "Allied" and ZoneMap.CanOrder(i, "Allied") then
				local en, _, cap = zinfo(i)
				local lost = lossesAt(sq, i, 150)
				local s2 = -(ZoneMap.FlagPos(i) - c).Magnitude / 60 - en * 0.6 + cap * 2
				-- a meat grinder: try another way in
				s2 -= lost * 2.5 + (lost >= 3 and 6 or 0)
				if sq.AutoTarget == i and lost < 2 then s2 += 1.5 end
				-- (round 5: the bound's target is locked while the platoon crosses under the smoke)
				if sq.Bound and sq.Bound.Target == i then s2 += 6 end
				-- (round 5e: the route check's other point, its route clear when the first one's was covered)
				if alt and alt.Target == i then s2 += 6 end
				table.insert(list, { I = i, S = s2 })
			end
		end
		table.sort(list, function(a, b) return a.S > b.S or (a.S == b.S and a.I < b.I) end)
		return list
	end
	-- (round 5b: a tank that can't drive - a track, the transmission, a wrecked engine, no driver - is never "fit" for
	--  the bound or "at its spot": the Level Designer's Play 2 had immobilised T-34s counted)
	local immobile = AutoHold.Immobile
	local noteCaptures   -- (below: the trigger for both holds)
	local function boundGo(sq, b)
		if sq.Bound ~= b then return end
		b.Wait = false
		local p, tgt = sq.Player, b.Target
		if not (p and p.Parent and p:GetAttribute("AutoMode")) then endBound(sq, "AUTO off") return end
		if not (ZoneMap.Data.Zones[tgt] and ZoneMap.Owner(tgt) ~= "Allied" and ZoneMap.CanOrder(tgt, "Allied")) then endBound(sq, "target gone") return end
		local go = {}
		for _, u in b.Units do if boundFit(u) then table.insert(go, u) end end
		b.Units = go
		if #go == 0 then endBound(sq, "nobody fit") return end
		-- (everyone at full speed, the SPGs and tank destroyers too: nobody dawdles on the road)
		setSlow(go, false)
		moveUnits(sq, go, "Zone", tgt)
		sq.AttackOn = true
		b.GoT = os.clock()
		Kit.Folder:SetAttribute("AutoBoundGo", b.GoT)
		boundSay(sq, "Smoke: mortars - crossing")
		local tp = ZoneMap.FlagPos(tgt)
		task.spawn(function()
			while sq.Bound == b and os.clock() - b.GoT < BOUND_MAX and Kit.Alive() do
				task.wait(0.5)
				-- (the point is ours: the bound is over - Kursk Play 5 logged this as "all across" with nobody across)
				if ZoneMap.Owner(tgt) == "Allied" then b.Taken = true break end
				for k = #b.Units, 1, -1 do
					local u = b.Units[k]
					if not boundFit(u) or not inZoneGroup(u, tgt) then
						table.remove(b.Units, k)
					elseif (u.Pos.Z - b.ScreenZ) * b.Sgn > 4 or flat(u.Pos - tp).Magnitude < 20
						or (u.Arrived and not u.Path and not u.Planning and os.clock() - b.GoT > 2) then
						-- (across, at a flag on the road, or parked in its slot of the point - a road target's slots can sit on
						--  our side of the road, so "across" never comes and the top-up fired for nothing; Kursk Play 5)
						-- across (or at a flag on the road): an SPG / TD goes back to its slow advance, firing as it comes
						table.remove(b.Units, k)
						if u.Spec and OVERWATCH[u.Spec.Type or ""] then setSlow({ u }, true) end
					end
				end
				if #b.Units == 0 then break end
			end
			if sq.Bound == b then
				for _, u in b.Units do if not u.Destroyed and u.Spec and OVERWATCH[u.Spec.Type or ""] then setSlow({ u }, true) end end
				endBound(sq, b.Taken and "target taken" or #b.Units == 0 and "all in place" or "time")
				-- (round 5b: the crossing's target is ours - the ford hold starts now, not at AUTO's next step)
				if b.Taken then
					local ok, err = pcall(noteCaptures, sq)
					if not ok then warn("[Auto] ford hold: " .. tostring(err)) end
				end
			end
		end)
	end
	local function mortarSkip(why) Kit.Folder:SetAttribute("AutoSmokeSkip", why) return nil end
	local function tryMortarCall(sq, h)
		local zd = ZoneMap.Data.Zones[h.Zone]
		local D = MortarSmoke.Data(zd)
		if not D then return mortarSkip("no bound data") end
		-- (round 5e: one mortar call per hold - a line screen already laid for the flank wait or the route uses it up)
		if h.Smoked then return mortarSkip("smoke used (line)") end
		local p = sq.Player
		if not (p and p.Parent and p:GetAttribute("AutoMode") and p:GetAttribute("AutoAllowed")) then return mortarSkip("AUTO off") end
		local target = sq.AutoTarget
		if not (target and ZoneMap.Data.Zones[target] and ZoneMap.Owner(target) ~= "Allied" and ZoneMap.CanOrder(target, "Allied")) then return mortarSkip("no target") end
		if not (h.Spots and h.Claim) then return mortarSkip("no hold spots") end
		local fielded = 0
		-- ("fielded" = out on the field: a tank in camp - just respawned or repairing - isn't, or a fresh respawn would
		--  raise the bar to 3 when only 2 can ever be at the spots in time; Kursk Play 4)
		for _, u in sq.Units do
			if not u.Destroyed and hpOf(u) >= 0.3 and u.Pos and not inCamp(u.Pos) and not (u.Group and u.Group.Kind == "Camp") and not immobile(u) then fielded += 1 end
		end
		local need = math.max(2, math.min(3, fielded))
		-- ("at its spot" = within SPOT_NEAR studs: tanks park short of the exact spot when a mate, a bank or a tree is in
		--  the way - three Kursk Plays had a tank parked 7-9 studs off and the call skipped every time at 6 studs)
		local SPOT_NEAR = 12
		local units = {}
		for u, si in h.Claim do
			local s = h.Spots[si]
			if s and boundFit(u) and not immobile(u) and u.Group and u.Group.Point == s and flat(u.Pos - s).Magnitude <= SPOT_NEAR then table.insert(units, u) end
		end
		if #units < need then return mortarSkip(string.format("%d at spots (need %d)", #units, need)) end
		local call = MortarSmoke.Call(D, units, ZoneMap.FlagPos(target), zd.y)
		h.Smoked = call
		local b = { Units = units, Target = target, Wait = true, Call = call, GoAt = math.max(h.Until, call.GoAt),
			Sgn = D.Sgn, ScreenZ = D.ScreenZ, FarZ = D.Sgn < 0 and D.RoadZ0 or D.RoadZ1 }
		sq.Bound = b
		local F = Kit.Folder
		for _, k in { "AutoSmokeSkip", "AutoBoundGo", "AutoBoundEnd", "AutoBoundEndWhy", "AutoSmokeTopUp" } do F:SetAttribute(k, nil) end
		F:SetAttribute("AutoSmokeAt", call.Now); F:SetAttribute("AutoSmokeX0", call.X0); F:SetAttribute("AutoSmokeX1", call.X1)
		F:SetAttribute("AutoSmokeZ", D.ScreenZ); F:SetAttribute("AutoSmokeN", #units); F:SetAttribute("AutoSmokeGoAt", b.GoAt)
		F:SetAttribute("AutoSmokeClouds", call.Clouds); F:SetAttribute("AutoSmokeTarget", target)
		boundSay(sq, "Smoke: mortars")
		task.delay(math.max(0, b.GoAt - os.clock()), function()
			local ok, err = pcall(boundGo, sq, b)
			if not ok then warn("[Auto] bound go: " .. tostring(err)) end
		end)
		-- top-up (owner, 6 Dec 2026): 2 more bombs on the middle, fired so they land as the screen starts to thin, if a
		-- tank of the bound still hasn't reached the road's far edge. Once per call.
		task.delay(math.max(0, call.FadeAt - call.Flight - 0.6 - os.clock()), function()
			if sq.Bound ~= b then return end
			for _, u in b.Units do
				if not u.Destroyed and u.Pos and (u.Pos.Z - b.FarZ) * b.Sgn < 0 then
					local ok, err = pcall(MortarSmoke.TopUp, call)
					if not ok then warn("[Auto] smoke top-up: " .. tostring(err)) end
					Kit.Folder:SetAttribute("AutoSmokeTopUp", os.clock())
					break
				end
			end
		end)
		return b
	end
	-- round 5e: the same free mortar call laid on a line or a set of points (MortarSmoke.ScreenAt): between the flank
	-- guns and the holders during a flank wait, or along the exposed stretch of the next route. One mortar call per
	-- hold (this or the bound's: h.Smoked), only while AUTO is on and no bound is running; the area's own mortar data
	-- (look, tubes, rounds, wind, where the mortars stand) from its `bound` zone. -> call, or nil and why not
	local function lineSmoke(sq, h, points, why)
		if h.Smoked then return nil, "smoke used" end
		if sq.Bound then return nil, "bound smoke running" end
		local p = sq.Player
		if not (p and p.Parent and p:GetAttribute("AutoMode") and p:GetAttribute("AutoAllowed")) then return nil, "AUTO off" end
		local zd = ZoneMap.Data.Zones[h.Zone]
		local D = MortarSmoke.Data(zd) or MortarSmoke.AreaData(ZoneMap.Data.Zones)
		if not D then return nil, "no mortar data" end
		if #points == 0 then return nil, "no points" end
		local call = MortarSmoke.ScreenAt(D, points, zd.y)
		if not call then return nil, "no screen" end
		h.Smoked = call
		local F = Kit.Folder
		F:SetAttribute("AutoLineSmoke", string.format("%s %s: %d bombs, %d clouds, %.0f studs in %d line(s), (%.0f, %.0f) - (%.0f, %.0f)",
			why, h.Name, call.Shots, call.Clouds, call.Len, call.Lines, call.P0.X, call.P0.Z, call.P1.X, call.P1.Z))
		F:SetAttribute("AutoLineSmokeAt", call.Now)
		F:SetAttribute("AutoLineSmokeGoAt", call.GoAt)
		boundSay(sq, "Smoke: mortars")
		return call
	end
	AutoLate.Init({ lineSmoke = lineSmoke, owner = ZoneMap.Owner, cap = FLANK_WAIT_MAX, hpOf = hpOf, flat = flat,
		zname = function(t) return t and (ZoneMap.Data.Zones[t].name or ("zone " .. t)) or "none" end,
		flagGoal = function(t) local tp = ZoneMap.FlagPos(t); return groundAt(tp.X, tp.Z, tp.Y) or tp end,
		autoOn = function(sq) local p = sq.Player; return p and p.Parent and p:GetAttribute("AutoMode") and p:GetAttribute("AutoAllowed") end })
	-- a hold starts (see clearHold): telemetry, and a status line that counts down each second (AUTO's own step only
	-- runs every 4 s). kind "first": the battle's first AUTO capture, AUTO_HOLD_FIRST s, the mortar call; "ford": the
	-- first road crossing taken, AUTO_HOLD_FORD s, its early end, no smoke.
	local function startHold(sq, zone, kind)
		local zd = ZoneMap.Data.Zones[zone]
		local secs = kind == "ford" and AUTO_HOLD_FORD or AUTO_HOLD_FIRST
		local h = { Kind = kind, Zone = zone, T0 = os.clock(), Until = os.clock() + secs, Name = zd.name or "the point", Suffix = "",
			From = kind == "ford" and AutoHold.CrossingFrom(zone) or nil }
		-- (round 4: the zone's hold spots in cover, from the map data - `hold = { {x, z}, ... }` on the zone - on the
		--  ground; h.Claim = tank -> spot index; h.Counts: the spots inside CAP_R and the zone (round 5b rule A).
		--  No spots: the zone's own slots, as before)
		h.Spots, h.Counts = AutoHold.Spots(zone)
		if h.Spots then h.Claim = {} end
		AutoLate.Stop(sq, "new hold")
		sq.Hold = h
		local T = HOLD_TELE[kind]
		Kit.Folder:SetAttribute(T[1], h.Until)
		Kit.Folder:SetAttribute(T[2], zone)
		Kit.Folder:SetAttribute(T[3], nil)
		-- (round 5: the mortar smoke call, MORTAR_LEAD s before the end - a timer, not AUTO's 4 s step)
		if kind == "first" then
			task.delay(AUTO_HOLD_FIRST - MORTAR_LEAD, function()
				if sq.Hold ~= h or sq.Bound then return end
				local ok, err = pcall(tryMortarCall, sq, h)
				if not ok then warn("[Auto] mortar call: " .. tostring(err)) end
			end)
		end
		boundSay(sq, string.format("holding %s (%d s)", h.Name, secs))
		Kit.Folder:SetAttribute("AutoFlankWait", nil)
		-- (the hold waits for the flanks - see FLANK_WAIT_MAX: flankEnd ends it by its own rules, the bound goes ahead)
		local smokeHere = MortarSmoke.Data(zd) ~= nil
		local F = Kit.Folder
		-- every gun name seen while it waits (or "+n more")
		local function gunNames(w) return #w.Order > 0 and AutoHold.NameList(w.Order) or "-" end
		local function noteGuns(w, list)
			for _, g in list or {} do
				local nm = g.O and g.O.Model and g.O.Model.Name or "gun"
				if not w.Seen[nm] then w.Seen[nm] = true; table.insert(w.Order, nm) end
			end
		end
		local function waitSay(w)
			F:SetAttribute("AutoFlankWait", string.format("%s %s: %s %.0f s, %d guns now (most %d): %s", kind, h.Name,
				w.Phase == "route" and "route check" or "waiting", os.clock() - w.T0, w.Now, w.N, gunNames(w)))
		end
		local function flankEnd(why)
			local w = h.Wait
			F:SetAttribute("AutoFlankWait", string.format("%s %s: %s -> %s", kind, h.Name,
				w and w.Flanked and string.format("%.0f s, most %d guns at once, %d seen: %s", os.clock() - w.T0, w.N, #w.Order, gunNames(w)) or "0 s", why))
			clearHold(sq, true, true, why)
		end
		local function logLine(key, line, keep)
			F:SetAttribute(key, line)
			local log = string.split(F:GetAttribute(key .. "Log") or "", " | ")
			if log[1] == "" then table.remove(log, 1) end
			table.insert(log, string.format("%.0f %s", os.clock(), line))
			while #log > keep do table.remove(log, 1) end
			F:SetAttribute(key .. "Log", table.concat(log, " | "))
		end
		local function zname(t) return t and (ZoneMap.Data.Zones[t].name or ("zone " .. t)) or "none" end
		-- (round 5f, short bounds: the sample count and route length, so a real clear reads apart from an empty check)
		local function routeSay(t, ex, choice)
			if not ex then
				-- (no look was taken: bound smoke, holders lost, no point to take)
				logLine("AutoRouteCheck", string.format("%s %s: next %s, route not checked, choice: %s", kind, h.Name, zname(t), choice), 6)
				return
			end
			-- (round 5g: "n screened" - guns kept off the route only by smoke that lasts until the platoon is by)
			local scr = ex.Screened or 0
			-- (round 5h: "; per tank: <tank> <speed>/s [+lead] <guns> (names), ...; out: <tank> <why>, ...")
			logLine("AutoRouteCheck", string.format("%s %s: next %s, %d guns over %d samples (%d studs; %d known, %d revealed; %d screened): %s%s%s, choice: %s", kind, h.Name, zname(t),
				ex.N, ex.Samples or 0, ex.Len or 0, ex.Known or 0, ex.Revealed or 0, scr, ex.N > 0 and AutoHold.NameList(ex.Names) or "-",
				scr > 0 and (" (screened: " .. AutoHold.NameList(ex.ScreenedNames) .. ")") or "", AutoRoute.TankSay(ex), choice), 6)
		end
		-- ---- the route check (owner, 6 Dec 2026, "Check the route too"; see the round 5e note above) ----
		-- the route to point t, as sample points: from the holder nearest it (else the platoon's centre) to its flag
		local function routeTo(t)
			local tp, from, bd = ZoneMap.FlagPos(t), nil, nil
			for _, u in AutoHold.Holders(sq, h) do
				local d = flat(u.Pos - tp).Magnitude
				if not bd or d < bd then from, bd = u.Pos, d end
			end
			from = from or fieldCentre(sq)
			if not from then return nil end
			local goal = groundAt(tp.X, tp.Z, tp.Y) or tp
			return AutoRoute.Samples(AutoRoute.Route(from, goal), goal), goal
		end
		-- AUTO's next point (autoStep's own choice) and its route; the route is worked out once per point (it yields)
		local function getPlan(w)
			local c = fieldCentre(sq)
			local list = c and nextTargets(sq, c) or {}
			local t = list[1] and list[1].I
			if not t then return nil end
			if w.Plan and w.Plan.Target == t then w.Plan.List = list return w.Plan end
			local smp, goal = routeTo(t)
			w.Plan = { Target = t, List = list, Samples = smp or {}, Goal = goal, Alts = {} }
			return w.Plan
		end
		-- the other points' routes (the next 3 after the first), worked out once per point: false = no route
		local function altSamples(plan, alt)
			local smp = plan.Alts[alt]
			if smp == nil then smp = routeTo(alt) or false; plan.Alts[alt] = smp end
			return smp
		end
		-- (round 5f: worked out while the flank wait runs, so the look at the cap is rays only - a route yields, and
		--  autoStep's fallback ends a wait 3 s past the cap)
		local function prepRoutes(w)
			local plan = getPlan(w)
			if not plan or sq.Hold ~= h then return end
			for k = 2, math.min(#plan.List, 4) do
				altSamples(plan, plan.List[k].I)
				if sq.Hold ~= h then return end
			end
			w.Prepped = true
		end
		-- (round 5f: "routeblock" holds for the whole hold - the first route only, never the alts - until the hold ends)
		local function testBlock() return sq.RouteBlockTest end
		-- (round 5h: the tanks that can go now go; the others - in camp, repairing, knocked out, immobile - get their own
		--  route check when AUTO would send them to the same point: AutoLate)
		local function goOut(t, why)
			if t then
				local go, out = AutoRoute.GoTanks(sq)
				AutoLate.Start(sq, h, t, go, out)
			end
			flankEnd(why)
		end
		-- (the bound's crossing: the tanks crossing under its smoke are the go)
		local function boundOut()
			local _, out = AutoRoute.GoTanks(sq)
			AutoLate.Start(sq, h, sq.Bound.Target, sq.Bound.Units, out)
		end
		-- one look (every 2 s): true when the hold has ended
		local function routeStep(w, now)
			if now < (w.NextRoute or 0) then return false end
			w.NextRoute = now + 2
			local capped = now - w.T0 >= FLANK_WAIT_MAX
			if w.GoAt then
				-- (the screen on the route is growing: once it has - round 5h - look again, and go only if the route is clear
				--  for every tank; still covered: wait on (the looks below), never past the cap)
				local plan = w.Plan
				if not capped and now < w.GoAt then return false end
				w.GoAt = nil
				local ex = plan and AutoRoute.Exposure(sq, plan.Samples, testBlock())
				if ex and ex.N > 0 and not capped then
					w.Waited = true
					routeSay(plan.Target, ex, "wait (smoke up, still covered)")
					return false
				end
				if plan then routeSay(plan.Target, ex, capped and "go (cap; smoke up)" or "go (smoke up)") end
				goOut(plan and plan.Target, "route smoke")
				return true
			end
			local plan = getPlan(w)
			if sq.Hold ~= h then return true end
			if not plan then routeSay(nil, nil, "go (no point to take)"); flankEnd(w.Why) return true end
			local ex = AutoRoute.Exposure(sq, plan.Samples, testBlock())
			if ex.N == 0 then
				routeSay(plan.Target, ex, w.Fire and "go (route clear now)" or "go")
				goOut(plan.Target, w.Fire and "route clear" or w.Why)
				return true
			end
			w.Fire = true
			-- 1. a smoke screen along the exposed stretch, if this hold still has its mortar call
			if not capped then
				local call, whyNot = lineSmoke(sq, h, AutoRoute.RouteScreen(plan.Samples, ex, plan.Goal), "route")
				if call then
					w.GoAt = math.min(call.GoAt, w.T0 + FLANK_WAIT_MAX)
					routeSay(plan.Target, ex, "smoke (" .. tostring(ex.ScreenSay or "?") .. ")")
					return false
				end
				w.NoSmoke = whyNot
			end
			-- 2. the next-best point whose route is clear (round 5f: at the cap too - it comes before "go")
			local turned = {}
			for k = 2, math.min(#plan.List, 4) do
				local alt = plan.List[k].I
				local smp = altSamples(plan, alt)
				if sq.Hold ~= h then return true end
				-- (Studio test "altclear": every alt with a route reads as clear; the choice says "(test)")
				local forced = sq.AltClearTest == true and smp and #smp > 0
				local aex = smp and #smp > 0 and (forced and { N = 0, Samples = #smp } or AutoRoute.Exposure(sq, smp)) or nil
				if aex and aex.N == 0 then
					sq.RouteAlt = { Target = alt, Until = os.clock() + ROUTE_ALT_T }
					routeSay(plan.Target, ex, "alt " .. zname(alt) .. (forced and " (test)" or ""))
					goOut(alt, "route alt")
					return true
				end
				table.insert(turned, zname(alt) .. (aex and string.format(" %d guns over %d samples", aex.N, aex.Samples) or " no route"))
			end
			local alts = #turned > 0 and ("alts: " .. table.concat(turned, ", ")) or "no alts"
			-- 3. hold on (the holders keep shooting; a gun may die or lose sight) - never past the cap
			if capped then routeSay(plan.Target, ex, "go (cap; " .. alts .. ")"); goOut(plan.Target, "wait cap") return true end
			if not w.Waited then
				w.Waited = true
				routeSay(plan.Target, ex, "wait (" .. (w.NoSmoke and ("no smoke: " .. w.NoSmoke .. "; ") or "") .. alts .. ")")
			end
			return false
		end
		-- ---- hit tank pulls back (owner, 6 Dec 2026): a holder hit during the wait backs out of the shooter's sight ----
		local function pullBacks(w)
			h.HitSeen = h.HitSeen or {}
			local now = os.clock()
			local hit = {}
			for _, u in sq.Units do
				if not u.Destroyed and u.Pos and u.LastHit and u.LastHit > w.T0 and now - u.LastHit < 3 and u.LastHit ~= h.HitSeen[u]
					and not u.Possessed and not (u.AutoHoldUntil and now < u.AutoHoldUntil)
					and ((h.Claim and h.Claim[u]) or (h.Pulled and h.Pulled[u] and now < h.Pulled[u])
						or (not h.Claim and u.Group and u.Group.Kind == "Zone" and u.Group.Zone == zone)) then
					table.insert(hit, u)
				end
			end
			for _, u in hit do
				h.HitSeen[u] = u.LastHit
				local s = u.LastShooter
				local spos = typeof(s) == "table" and (s.Pos or (s.Root and s.Root.Position)) or nil
				if not spos and typeof(u.LastHitDir) == "Vector3" and u.LastHitDir.Magnitude > 0 then spos = u.Pos - u.LastHitDir.Unit * 80 end
				if spos then
					local ok, res = pcall(AutoHold.PullBack, sq, h, u, spos, typeof(s) == "table" and (s.Model or s.Char) or nil)
					logLine("AutoPullBack", string.format("%s hit by %s: %s", u.Model and u.Model.Name or "tank",
						typeof(s) == "table" and s.Model and s.Model.Name or "?",
						not ok and ("error " .. tostring(res)) or res == "immobile" and "immobile (left there)" or ("-> " .. res)), 4)
				end
			end
		end
		-- the holders for the flank wait: the tanks at their spots - or, none there, the hold's tanks on their way to one or
		-- pulled back (AutoHold.HoldTanks); empty only when the hold has no tank left ("holders lost")
		local function holdersNow()
			if h.NoHolders then return {} end
			local hs = AutoHold.Holders(sq, h)
			if #hs == 0 then hs = AutoHold.HoldTanks(sq, h) end
			return hs
		end
		task.spawn(function()
			local nextSmoke = 0
			while sq.Hold == h and Kit.Alive() do
				local p = sq.Player
				local now = os.clock()
				local left = h.Until - now
				if not p.Parent then clearHold(sq, nil, nil, "player left") break end
				if ZoneMap.Owner(zone) ~= "Allied" then clearHold(sq, nil, nil, kind == "ford" and "ford lost" or "point lost") break end
				-- (round 5f: only a first point that was ours during the hold and then lost - crossing without Kolkhoz ended
				--  the ford hold at once)
				if h.From then
					if ZoneMap.Owner(h.From) == "Allied" then h.FromHeld = true
					elseif h.FromHeld then clearHold(sq, nil, nil, "first point lost") break end
				end
				local w = h.Wait
				if not w then
					h.Flank = nil
					if left <= 0 or h.ForceWait then
						-- the full time: a smoke screen already called goes ahead; nobody at the spots - over; known guns see a
						-- holder - the flank wait; else the route check
						local forced = h.ForceWait; h.ForceWait = nil
						if sq.Bound and not forced then routeSay(sq.Bound.Target, nil, "bound smoke"); boundOut(); flankEnd("smoke") break end
						local holders = holdersNow()
						if #holders == 0 then routeSay(nil, nil, "skipped (holders lost)"); flankEnd("holders lost") break end
						local n, _, list = AutoHold.FlankGuns(sq, holders)
						if h.NoFlank then n, list = 0, {} end
						w = { T0 = now, N = n, Now = n, Seen = {}, Order = {}, Why = "time", Forced = forced,
							Phase = (n > 0 or forced) and "flank" or "route", Flanked = n > 0 or forced }
						noteGuns(w, list)
						if forced and n == 0 then w.Now, w.N = 1, 1; w.Seen.test = true; table.insert(w.Order, "test") end
						h.Wait = w
						F:SetAttribute(T[3], w.Phase == "flank" and "flank wait" or "route check")
						if w.Phase == "flank" then waitSay(w) end
					elseif kind == "ford" and now - h.T0 >= FORD_EARLY and AutoHold.AllInPlace(sq, h) then
						-- the early end, only while no known gun sees a held spot (then the route check)
						local holders = AutoHold.Holders(sq, h)
						local n = #holders > 0 and not h.NoFlank and AutoHold.FlankGuns(sq, holders) or 0
						if #holders > 0 and n == 0 then
							w = { T0 = now, N = 0, Now = 0, Seen = {}, Order = {}, Why = "all in place", Phase = "route" }
							h.Wait = w
							F:SetAttribute(T[3], "route check")
						else
							h.Flank = n
						end
					end
				end
				if w then
					pullBacks(w)
					if w.Phase == "flank" and not w.Prepped then
						local okR, errR = pcall(prepRoutes, w)
						if not okR then warn("[Auto] route prep: " .. tostring(errR)); w.Prepped = true end
						if sq.Hold ~= h then break end
					end
					if w.Phase == "flank" then
						-- the wait: smoke, the guns gone from sight, the holders lost, or the cap
						local holders = holdersNow()
						if #holders == 0 then routeSay(nil, nil, "skipped (holders lost)"); flankEnd("holders lost") break end
						local n, _, list = AutoHold.FlankGuns(sq, holders)
						if h.NoFlank then n, list = 0, {} end
						noteGuns(w, list)
						if w.Forced then n = math.max(n, 1) end
						local capped = now - w.T0 >= FLANK_WAIT_MAX
						if n > 0 and not capped and not sq.Bound and not h.Smoked and now >= nextSmoke then
							nextSmoke = now + 4
							if smokeHere then
								-- (the bound's own call, where the zone has `bound` data)
								local ok, err = pcall(tryMortarCall, sq, h)
								if not ok then warn("[Auto] mortar call (flank wait): " .. tostring(err)) end
							else
								-- (round 5e: no `bound` data - a screen between the guns and the holders, and along the first
								--  exposed stretch of the next route)
								local pts = AutoRoute.HolderScreen(list)
								local okP, plan = pcall(getPlan, w)
								if sq.Hold ~= h then break end
								if okP and plan then
									local ex = AutoRoute.Exposure(sq, plan.Samples)
									if ex.N > 0 then for _, q in AutoRoute.RouteScreen(plan.Samples, ex, plan.Goal) do table.insert(pts, q) end end
								end
								local okS, call, whyNot = pcall(lineSmoke, sq, h, pts, "flank")
								if okS and call then w.Smoke = true
								elseif not okS then warn("[Auto] line smoke (flank wait): " .. tostring(call))
								else F:SetAttribute("AutoSmokeSkip", "line (flank wait): " .. tostring(whyNot)) end
							end
						end
						if sq.Bound then routeSay(sq.Bound.Target, nil, "bound smoke"); boundOut(); flankEnd("smoke") break end
						if n == 0 then
							w.Phase = "route"; w.Why = w.Smoke and "smoke" or "flanks clear"; w.Now = 0
						elseif capped then
							w.Phase = "route"; w.Why = "wait cap"
						else
							w.Now = n; w.N = math.max(w.N, n)
						end
						waitSay(w)
					end
					if w.Phase == "route" then
						local ok, done = pcall(routeStep, w, now)
						if not ok then warn("[Auto] route check: " .. tostring(done)); if sq.Hold == h then flankEnd(w.Why) end break end
						if done or sq.Hold ~= h then break end
					end
				end
				if p:GetAttribute("AutoMode") then
					p:SetAttribute("AutoStatus", sq.Bound and ("Smoke: mortars" .. h.Suffix) or (holdStatus(h) .. h.Suffix))
				end
				task.wait(1)
			end
		end)
	end
	-- which points just became ours (since this squad's last look; the first look of a battle only notes what's held,
	-- so points restored from saved progress never count) - and the holds they start, or why not (AutoHoldSkip, the
	-- last 6 in AutoHoldSkipLog). Run before each AUTO step, and at once when a bound's target is taken.
	local function holdSkip(name, why)
		local F = Kit.Folder
		local line = string.format("%s: %s", name, why)
		F:SetAttribute("AutoHoldSkip", line)
		local log = string.split(F:GetAttribute("AutoHoldSkipLog") or "", " | ")
		if log[1] == "" then table.remove(log, 1) end
		table.insert(log, string.format("%.0f %s", os.clock(), line))
		while #log > 6 do table.remove(log, 1) end
		F:SetAttribute("AutoHoldSkipLog", table.concat(log, " | "))
	end
	local function onCapture(sq, i)
		local zd = ZoneMap.Data.Zones[i]
		local name = zd.name or ("zone " .. i)
		local crossing = AutoHold.CrossingFrom(i) ~= nil
		local fordSpots = crossing and AutoHold.Spots(i) ~= nil
		local p = sq.Player
		if not (p and p.Parent and p:GetAttribute("AutoMode") and p:GetAttribute("AutoAllowed")) then
			return holdSkip(name, (firstHoldUsed and not (fordSpots and not fordHoldUsed)) and "not first capture (manual)" or "manual (AUTO off)")
		end
		if ZoneMap.Cleared and ZoneMap.Cleared() then return holdSkip(name, "area cleared") end
		-- the first road crossing taken: the ford hold (it replaces a first-point hold still running)
		if fordSpots and not fordHoldUsed then
			if sq.Hold then clearHold(sq, nil, nil, "ford taken") end
			fordHoldUsed, firstHoldUsed = true, true
			startHold(sq, i, "ford")
			return
		end
		if not firstHoldUsed then
			-- (as since round 3: the first point AUTO itself was taking)
			if sq.HoldWatch ~= i then
				-- (round 5h: or AUTO's target at any time in the last TARGET_WINDOW s - Vienna: AUTO turned to Sarkeresztur
				--  at t13, Seregelyes fell at t14 and its hold was skipped. Measured when the capture is noticed, up to 4 s late)
				local left = sq.TargetLeft and sq.TargetLeft[i]
				if not (left and os.clock() - left <= TARGET_WINDOW) then return holdSkip(name, "not AUTO's target") end
				Kit.Folder:SetAttribute("AutoHoldTargetWindow", string.format("%s: AUTO's target until %.1f s ago (now %s)", name, os.clock() - left,
					sq.HoldWatch and ZoneMap.Data.Zones[sq.HoldWatch] and ZoneMap.Data.Zones[sq.HoldWatch].name or "none"))
			end
			if sq.Hold then return holdSkip(name, "a hold is running") end
			firstHoldUsed = true
			startHold(sq, i, "first")
			return
		end
		holdSkip(name, crossing and (fordSpots and "not first crossing" or "crossing without hold spots") or "not first capture")
	end
	noteCaptures = function(sq)
		local now = {}
		for i = 1, ZoneMap.Count do
			if not ZoneMap.Data.Zones[i].home and ZoneMap.Owner(i) == "Allied" then now[i] = true end
		end
		local seen = sq.OwnSeen
		sq.OwnSeen = now
		if not seen then return end
		for i in now do
			if not seen[i] then onCapture(sq, i) end
		end
	end
	-- ---------- capture from cover (owner, 6 Dec 2026) ----------
	-- How AUTO takes a point with hold spots (flag or cover, capWatch, COVER_STALL, AutoCapture* telemetry): see Squad Commands.
	local COVER_STALL = 12
	local function coverMove(sq, units, zone)
		local spots = AutoHold.Spots(zone)
		if not spots then return end
		local list = {}
		for _, u in units do
			local pt = u.Group and u.Group.Point
			if not (pt and table.find(spots, pt)) then table.insert(list, u) end
		end
		if #list > 0 then AutoHold.Cover(sq, list, zone) end
	end
	local function capSay(c, score, why)
		local F = Kit.Folder
		F:SetAttribute("AutoCaptureZone", c.Zone)
		F:SetAttribute("AutoCaptureMode", c.Mode)
		if score then F:SetAttribute("AutoCaptureThreat", score) end
		F:SetAttribute("AutoCaptureWhy", why)
	end
	local function capWatch(sq, c)
		local name = ZoneMap.Data.Zones[c.Zone].name or "a point"
		local noCount
		while sq.Cap == c and Kit.Alive() do
			task.wait(1)
			if sq.Cap ~= c or ZoneMap.Owner(c.Zone) == "Allied" or sq.AutoTarget ~= c.Zone then break end
			local mine = {}
			for _, u in sq.Units do if not u.Destroyed and u.Pos and inZoneGroup(u, c.Zone) then table.insert(mine, u) end end
			if c.Mode == "flag" then
				-- a tank on or near the flag hit: everyone there to the counting spots
				local fp, hit = ZoneMap.FlagPos(c.Zone), nil
				for _, u in mine do
					if not u.Group.Point and u.LastHit and os.clock() - u.LastHit < 1.5 and flat(u.Pos - fp).Magnitude <= AutoHold.FLAG_HIT_R then hit = u break end
				end
				if hit and not c.NoCover then
					c.Mode = "cover"
					capSay(c, nil, "hit on the flag: " .. (hit.Model and hit.Model.Name or "tank"))
					coverMove(sq, mine, c.Zone)
					boundSay(sq, "capturing from cover: " .. name)
				end
			else
				local parked = false
				for _, u in mine do if u.Group.Point and u.State == "Holding" then parked = true break end end
				if parked and not AutoHold.Counting(sq, c.Zone) then
					noCount = noCount or os.clock()
					if os.clock() - noCount >= COVER_STALL then
						c.Mode, c.NoCover = "flag", true
						capSay(c, nil, "spots not counting")
						moveUnits(sq, mine, "Zone", c.Zone)
						boundSay(sq, "capturing " .. name)
					end
				else
					noCount = nil
				end
			end
		end
	end
	-- the way AUTO takes `target` now: true = from cover (a zone without hold spots: always the flag)
	local function captureMode(sq, target)
		if not AutoHold.Spots(target) then return false end
		local c = sq.Cap
		if not (c and c.Zone == target) then
			c = { Zone = target, Mode = "flag" }
			sq.Cap = c
			task.spawn(function()
				local ok, err = pcall(capWatch, sq, c)
				if not ok then warn("[Auto] capture watch: " .. tostring(err)) end
				if sq.Cap == c then sq.Cap = nil end
			end)
		end
		local score, why = AutoHold.FlagThreat(sq, target)
		if c.Mode == "flag" and not c.NoCover and score >= AutoHold.EXPOSED_AT then c.Mode = "cover" end
		capSay(c, score, why)
		return c.Mode == "cover"
	end
	--[[ The platoon fights as a platoon:
	  • badly hurt tanks (< 30%) go back to repair; repaired / replacement tanks don't drive out alone
	  • a point we hold is defended only when enemies are actually on it (not just because its bar isn't full)
	  • the attack: the platoon gathers at a STAGING point (the point we hold nearest the target), and only
	    goes in once most of it is there - no more feeding tanks in one at a time. Reinforcements join a
	    running attack in pairs, or alone only if the attack is already strong
	  • targets are scored on distance, enemies seen there, progress already made - and the tanks we've lost
	    there lately: after two losses at a point it looks for another way in, after three it won't go back
	    for a while unless there's nothing else
	  • a mauled platoon (under half its tanks fit to fight) holds its ground and regroups before attacking
	  • tank destroyers and SPGs advance slowly behind the others, firing as they come (overwatch) ]]
	local function autoStep(sq)
		local p = sq.Player
		if not p:GetAttribute("AutoMode") or not p:GetAttribute("AutoAllowed") then return end
		if os.clock() < (sq.AutoPauseUntil or 0) then return end
		if ZoneMap.Cleared and ZoneMap.Cleared() then return end
		-- (the holds start in noteCaptures, run just before this step)
		local hold = sq.Hold
		-- (a fallback: the hold's own 1 s loop ends it by time, flank wait or smoke - FLANK_WAIT_MAX - and has 3 s' grace)
		local holdEnd = hold and (hold.Wait and hold.Wait.T0 + FLANK_WAIT_MAX or hold.Until) + 3
		if hold and (os.clock() >= holdEnd or ZoneMap.Owner(hold.Zone) ~= "Allied") then
			local mine = ZoneMap.Owner(hold.Zone) == "Allied"
			clearHold(sq, nil, mine, mine and (hold.Wait and "wait cap" or "time") or "point lost"); hold = nil
		end
		local alive, fielded = {}, 0
		local now = os.clock()
		for _, u in sq.Units do
			if not u.Destroyed then fielded += 1 end
			-- (a tank the player has just given an order to is left to carry it out)
			if not u.Destroyed and u.Pos and not (u.AutoHoldUntil and now < u.AutoHoldUntil) then
				local hp = (u.Health or 1) / math.max(1, u.MaxHealth or 1)
				if hp < 0.3 and not (u.Group and u.Group.Kind == "Camp") then
					setSlow({ u }, false); moveUnits(sq, { u }, "Camp")
				elseif hp >= 0.3 and not (u.Group and u.Group.Kind == "Camp" and hp < 0.85) then
					table.insert(alive, u)
				end
			end
		end
		-- (wrecks waiting on repair count toward the platoon: every wreck for "mauled", the pull-back and the
		--  meat-grinder hold, as before. Slice 2a, owner 5 Dec 2026: a platoon mauled only by wrecks that are far
		--  from repaired - none due within WAIT_FOR_WRECK - may still send a fresh pair at a point that isn't a meat
		--  grinder, instead of sitting in camp for a minute-long repair. SHIPPED OFF (owner, 5 Dec 2026: it did not
		--  raise kills); workspace CampAutoOn = true turns it on for tests; CampSliceOff / CampAutoOff = true always off)
		local campOld = workspace:GetAttribute("CampSliceOff") == true or workspace:GetAttribute("CampAutoOff") == true
			or workspace:GetAttribute("CampAutoOn") ~= true
		local WAIT_FOR_WRECK = 15
		local st = workspace:GetServerTimeNow()
		local slots, wrecksSoon, soonest = 0, 0, nil
		for _, u in sq.Units do
			slots += 1
			if u.Destroyed then
				fielded += 1
				local due = u.Model and u.Model:GetAttribute("RepairUntil")
				if not due or due - st <= WAIT_FOR_WRECK then wrecksSoon += 1 end
				if due and (not soonest or due < soonest) then soonest = due end
			end
		end
		local platoon = math.max(1, fielded, #alive)
		-- (the platoon as it will be within WAIT_FOR_WRECK: live tanks plus wrecks nearly repaired)
		local platoonSoon = math.max(1, #alive + wrecksSoon)
		-- (a fresh attack goes in at least as a pair - slice 2a - in a platoon of 3 or more; a 1-2 tank platoon
		--  sends what it has, as before)
		local PAIR = (not campOld and slots >= 3) and 2 or 1
		if #alive == 0 then return end
		local c = Vector3.zero
		for _, u in alive do c += u.Pos end
		c /= #alive
		-- our points under real threat (enemies on it, or contested)
		local threat, ts
		for i = 1, ZoneMap.Count do
			local zd = ZoneMap.Data.Zones[i]
			if not zd.home and ZoneMap.Owner(i) == "Allied" then
				local en, con = zinfo(i)
				if con or en > 0 then
					local s2 = en * 2 + (con and 3 or 0) - (ZoneMap.FlagPos(i) - c).Magnitude / 120
					if not ts or s2 > ts then threat, ts = i, s2 end
				end
			end
		end
		-- the next point to take (nextTargets: the route check makes the same choice)
		local best = nextTargets(sq, c)[1]
		local target = best and best.I
		-- staging: the point we hold nearest the target (or camp)
		local stage
		if target then
			local tp, bd = ZoneMap.FlagPos(target), nil
			for i = 1, ZoneMap.Count do
				if ZoneMap.Owner(i) == "Allied" and not (threat == i) then
					local d = (ZoneMap.FlagPos(i) - tp).Magnitude
					if not bd or d < bd then stage, bd = i, d end
				end
			end
		end
		-- mauled: hold and regroup (defend if needed, otherwise gather at staging)
		local mauled = #alive < math.ceil(platoon * 0.5) and platoon > 1
		if target and lossesAt(sq, target, 150) >= 3 and #alive < platoon then mauled = true end
		-- (slice 2a: mauled only because of wrecks far from repaired, and fewer than 2 losses at the target lately:
		--  not mauled - the pair minimum below still holds a lone tank back)
		if mauled and not campOld and target and lossesAt(sq, target, 150) < 2 then
			if not (#alive < math.ceil(platoonSoon * 0.5) and platoonSoon > 1) then mauled = false end
		end
		if sq.AutoTarget ~= target then sq.AttackOn = false end
		-- (round 5h: when each point stopped being AUTO's target - onCapture's TARGET_WINDOW)
		if sq.HoldWatch and sq.HoldWatch ~= target then sq.TargetLeft = sq.TargetLeft or {}; sq.TargetLeft[sq.HoldWatch] = os.clock() end
		sq.AutoTarget = target
		sq.HoldWatch = target
		-- defenders
		local defenders = {}
		-- (round 5b rule C: the point being held is defended from its hold spots - nobody is pulled onto its flag here;
		--  AutoHold.Step sends one on only if it drains with nobody counting)
		if threat and not (hold and hold.Spots and threat == hold.Zone) then
			local want = #alive == 1 and ((ts or 0) > 3 and 1 or 0) or math.max(1, math.floor(#alive / 3 + 0.5))
			if not target then want = #alive end
			local fp = ZoneMap.FlagPos(threat)
			local byDist = table.clone(alive)
			table.sort(byDist, function(x, y) return (x.Pos - fp).Magnitude < (y.Pos - fp).Magnitude end)
			for k = 1, want do if byDist[k] then defenders[byDist[k]] = true end end
		end
		-- (round 5: a tank sent to defend leaves the bound; the bound's tanks waiting for the smoke stay at their spots)
		local waiting = {}
		local bnd = sq.Bound
		if bnd then
			for k = #bnd.Units, 1, -1 do if defenders[bnd.Units[k]] then table.remove(bnd.Units, k) end end
			if #bnd.Units == 0 then endBound(sq, "defending"); bnd = nil
			elseif bnd.Wait then for _, u in bnd.Units do waiting[u] = true end end
		end
		local toDefend, engaged, reserve = {}, {}, {}
		for _, u in alive do
			if defenders[u] then
				if not inZoneGroup(u, threat) then table.insert(toDefend, u) end
			elseif target then
				if inZoneGroup(u, target) then table.insert(engaged, u) elseif not waiting[u] then table.insert(reserve, u) end
			end
		end
		-- (round 5b rule C: a point with hold spots is defended from the spot that best sees its enemies; one onto the
		--  flag only if it drains with nobody of ours counting there. Without spots: onto the point, as before)
		if #toDefend > 0 then AutoHold.Defend(sq, toDefend, threat) end
		if threat and AutoHold.Spots(threat) and not (hold and threat == hold.Zone) then
			local cands = {}
			for u in defenders do table.insert(cands, u) end
			local _, back = AutoHold.FlagCheck(sq, threat, cands)
			if back and defenders[back] then AutoHold.Defend(sq, { back }, threat) end
		end
		-- the attack
		local status
		if hold then
			-- a hold (the first point, or the ford): no new objective. Everyone not defending goes to the zone's hold
			-- spots in cover (one tank per spot, a counting one first; nobody on the flag - round 5b, SessionKit.AutoHold);
			-- a zone without spots: they gather on the point in its own slots. Repairs, respawns and defending go on as
			-- normal above
			sq.AttackOn = false
			if hold.Spots then
				-- (round 5b: rules A, C and D - SessionKit.AutoHold)
				local pool = {}
				for _, u in alive do if not defenders[u] then table.insert(pool, u) end end
				AutoHold.Step(sq, hold, pool, threat)
			end
			local toHold = {}
			for _, u in alive do
				if not hold.Spots and not defenders[u] and not inZoneGroup(u, hold.Zone) then table.insert(toHold, u) end
			end
			if #toHold > 0 then setSlow(toHold, false); moveUnits(sq, toHold, "Zone", hold.Zone) end
			hold.Suffix = threat and (" · defending " .. (ZoneMap.Data.Zones[threat].name or "a point")) or ""
			status = holdStatus(hold)
		elseif target then
			local attackers = #alive - #toDefend
			local need = math.max(1, math.ceil(attackers * 0.75))
			need = math.max(need, PAIR)
			local sp = stage and ZoneMap.FlagPos(stage)
			local stageHome = stage and ZoneMap.Data.Zones[stage] and ZoneMap.Data.Zones[stage].home
			-- who's mustered at the staging point (or already near the target)
			local ready, gathering = {}, {}
			local tp = ZoneMap.FlagPos(target)
			for _, u in reserve do
				local nearStage = sp and ((u.Pos - sp).Magnitude < 70 or (stageHome and (inCamp(u.Pos) or (u.Group and u.Group.Kind == "Camp") or u.State == "InCamp")))
				local nearTarget = (u.Pos - tp).Magnitude < 90
				if nearStage or nearTarget or not sp then table.insert(ready, u) else table.insert(gathering, u) end
			end
			local go = {}
			-- (slice 2a: too few for a pair and no attack running - a tank in camp waits there, not alone at a
			--  forward staging point, which is often the very point where the platoon is being killed)
			local pairWait = PAIR > 1 and #reserve < PAIR and #engaged == 0
			if mauled then
				-- hold: nobody new goes in; those already in pull back to the staging point if it's going badly
				if lossesAt(sq, target, 90) >= 2 and #engaged > 0 and stage then
					for _, u in engaged do table.insert(gathering, u) end
					engaged = {}
				end
				sq.AttackOn = false
				status = "regrouping"
			elseif #engaged > 0 then
				-- a running attack: reinforce in pairs, or alone if the attack is already strong
				if #ready >= 2 or (#ready >= 1 and #engaged >= 2) then go = ready end
				status = "taking " .. (ZoneMap.Data.Zones[target].name or "a point")
			elseif (sq.AttackOn or #ready >= need) and (campOld or #ready >= PAIR) then
				-- the platoon's mustered: everyone ready goes in together (slice 2a: at least a pair, unless the
				-- platoon is one tank - one fit tank alone waits in camp for the next one back)
				go = ready; sq.AttackOn = true
				status = "taking " .. (ZoneMap.Data.Zones[target].name or "a point")
			else
				-- still gathering: everyone (ready ones too) waits at the staging point
				for _, u in ready do table.insert(gathering, u) end
				if pairWait then
					status = string.format("%s next: waiting for a 2nd tank%s", ZoneMap.Data.Zones[target].name or "a point",
						soonest and string.format(" (one back in %d s)", math.max(0, math.ceil(soonest - st))) or "")
				else
					status = string.format("massing for %s (%d/%d)", ZoneMap.Data.Zones[target].name or "a point", #ready, need)
				end
			end
			-- (owner, 6 Dec 2026: a point with hold spots - from its counting spots in cover when its flag is exposed;
			--  captureMode above. The tanks already in on the flag move to free spots too)
			-- (round 5h: a tank that was not in the last hold's go gets its own route check before it leaves: AutoLate)
			if sq.LateRoute then go = AutoLate.Filter(sq, go, target) end
			local cover = (#go > 0 or #engaged > 0) and captureMode(sq, target)
			if #go > 0 then
				local slow, fast = {}, {}
				for _, u in go do if u.Spec and OVERWATCH[u.Spec.Type or ""] then table.insert(slow, u) else table.insert(fast, u) end end
				if #fast > 0 then setSlow(fast, false) end
				if #slow > 0 then setSlow(slow, true) end
				if cover then coverMove(sq, go, target) else moveUnits(sq, go, "Zone", target) end
			end
			if cover then
				coverMove(sq, engaged, target)
				local name = ZoneMap.Data.Zones[target].name or "a point"
				if status == "taking " .. name then status = "capturing from cover: " .. name end
			elseif sq.Cap and sq.Cap.Zone == target and sq.Cap.Mode == "flag" then
				-- (round 5e: a point with hold spots taken on its flag)
				local name = ZoneMap.Data.Zones[target].name or "a point"
				if status == "taking " .. name then status = "capturing " .. name end
			end
			-- the gathering ones head for staging (unless already there)
			local toStage = {}
			for _, u in gathering do
				-- (a tank following the player round camp is home already: sending it to the Camp group made it
				--  shuttle - updateSquad puts every InCamp tank back into Follow while the player is in camp)
				if stage and not (stageHome and u.Group and (u.Group.Kind == "Camp" or u.Group.Kind == "Follow")) and not inZoneGroup(u, stage)
					and not (pairWait and u.InSafe) then table.insert(toStage, u) end
			end
			if #toStage > 0 then
				setSlow(toStage, false)
				-- (the home point is the camp: they wait there)
				if stageHome then moveUnits(sq, toStage, "Camp") else moveUnits(sq, toStage, "Zone", stage) end
			end
		end
		local late = AutoLate.Pending(sq)
		if late and status then status ..= " · route check: " .. late end
		if sq.Bound then status = sq.Bound.Wait and "Smoke: mortars" or "Smoke: mortars - crossing" end
		p:SetAttribute("AutoStatus", (status or "holding") .. (threat and (" · defending " .. (ZoneMap.Data.Zones[threat].name or "a point")) or ""))
	end
	-- Studio tests only (round 5): Kit.Folder.HoldTest:Invoke(zone, kind) starts AUTO's hold (kind "first", the
	-- default, or "ford") on that zone for the session owner's platoon now, as if AUTO had just taken it (a battle
	-- whose first point was restored from progress never holds there). Nothing else changes; it does not exist in a
	-- live server.
	if RunService:IsStudio() then
		local bf = Instance.new("BindableFunction"); bf.Name = "HoldTest"; bf.Parent = Kit.Folder
		bf.OnInvoke = function(zone, kind)
			local sq = squads[Kit.Player]
			if not sq or typeof(zone) ~= "number" or not ZoneMap.Data.Zones[zone] then return "no squad / zone" end
			kind = kind == "ford" and "ford" or "first"
			clearHold(sq, nil, nil, "test"); endBound(sq, "test")
			firstHoldUsed = true
			if kind == "ford" then fordHoldUsed = true end
			startHold(sq, zone, kind)
			return kind .. " hold started on " .. tostring(ZoneMap.Data.Zones[zone].name)
		end
		-- (round 5e) Kit.Folder.FlankTest:Invoke(what, i), test hooks: "wait" (flank wait now), "hit", i (tank i hit by the
		--  nearest enemy), "routeblock"/"routeclear" (first route covered until the hold ends; alts never), "fired" (Axis units
		--  that fired), "altclear" (alts read clear), "guns" (guns within 400, * = fired lately), "track", i (tank i loses a
		--  track), "noholders", "noflank", "nosmoke" (hold sees none / smoke used), "state" (the hold's phase)
		local ft = Instance.new("BindableFunction"); ft.Name = "FlankTest"; ft.Parent = Kit.Folder
		-- (round 5h)
		--   "routeblock2" as routeblock, with two test guns, one each side of the first stretch (a two-sided screen)
		--   "late", i     tank i counts as out of the next hold's go ("test"): it gets its own late check
		--   "lateblock"   the late checks find their route covered (as routeblock) until they end
		--   "routeopen"   the running (or next) hold's first route reads clear (0 guns) until that hold ends
		--   "targetwin", i, ago   zone i stopped being AUTO's target `ago` s ago; then its capture is noted now
		--                (the battle's first-point hold re-armed): returns AutoHoldSkip / the hold started
		ft.OnInvoke = function(what, i, j)
			local sq = squads[Kit.Player]
			if not sq then return "no squad" end
			local h = sq.Hold
			if what == "routeblock2" then sq.RouteBlockTest = "both" return "route checks: first route blocked, both sides" end
			if what == "lateblock" then sq.LateBlockTest = true return "late checks: route blocked" end
			if what == "routeopen" then sq.RouteBlockTest = "clear" return "route checks: first route reads clear (test)" end
			if what == "late" then
				local u = typeof(i) == "number" and sq.Units[i]
				if not u then return "no tank " .. tostring(i) end
				sq.LateTest = sq.LateTest or {}; sq.LateTest[u] = true
				return AutoRoute.TankName(u) .. ": out of the next go (test)"
			end
			if what == "targetwin" then
				if typeof(i) ~= "number" or not ZoneMap.Data.Zones[i] then return "no zone" end
				sq.TargetLeft = sq.TargetLeft or {}; sq.TargetLeft[i] = os.clock() - (tonumber(j) or 3)
				if sq.HoldWatch == i then sq.HoldWatch = nil end
				if sq.Hold then clearHold(sq, nil, nil, "test") end
				firstHoldUsed = false
				Kit.Folder:SetAttribute("AutoHoldSkip", nil)
				onCapture(sq, i)
				return string.format("skip: %s | hold: %s | window: %s", tostring(Kit.Folder:GetAttribute("AutoHoldSkip")),
					sq.Hold and (sq.Hold.Kind .. " " .. sq.Hold.Name) or "none", tostring(Kit.Folder:GetAttribute("AutoHoldTargetWindow")))
			end
			if what == "routeblock" then sq.RouteBlockTest = true return "route checks: first route blocked" end
			if what == "routeclear" then sq.RouteBlockTest = nil return "route checks: not blocked" end
			if what == "altclear" then sq.AltClearTest = true return "route checks: alt routes read clear (test)" end
			if what == "fired" then
				-- (round 5g) "name@t(x,z)": t = os.clock() of its first shot (the Auto*Log stamps' clock), x,z = where it
				-- fired from, studs from the camp flag (Zone_1); " dead" once destroyed
				local camp
				pcall(function() camp = Battle.Area().Zones.Zone_1:GetPivot().Position end)
				camp = camp or Vector3.zero
				local list = {}
				for _, e in AutoHold.FiredList() do
					local d = (e.FirstPos or camp) - camp
					table.insert(list, string.format("%s@%.0f(%d,%d)%s", e.Name, e.First or 0, math.round(d.X), math.round(d.Z), e.Dead and " dead" or ""))
				end
				return string.format("fired %d: %s", #list, table.concat(list, ", "))
			end
			if what == "guns" then
				local c, n = Vector3.zero, 0
				for _, u in sq.Units do if not u.Destroyed and u.Pos then c += u.Pos; n += 1 end end
				if n == 0 then return "no tanks" end
				c /= n
				local kn, have, rv = {}, {}, {}
				for _, g in AutoHold.EnemyGuns(sq, c, false, 400) do have[g.O] = true; table.insert(kn, g.O.Model and g.O.Model.Name or "?") end
				for _, g in AutoHold.RevealedGuns(c, 400, have) do table.insert(rv, (g.Unit.Model and g.Unit.Model.Name or "?") .. (g.Recent and "*" or "")) end
				return string.format("known %d: %s | revealed %d: %s", #kn, table.concat(kn, ", "), #rv, table.concat(rv, ", "))
			end
			if what == "track" then
				local u = typeof(i) == "number" and sq.Units[i]
				if not u or u.Destroyed then return "no tank " .. tostring(i) end
				Battle.Modules.Damage(u, "Track")
				return string.format("%s: track off, immobile %s", u.Model and u.Model.Name or "tank", tostring(AutoHold.Immobile(u)))
			end
			if what == "hit" then
				local u = typeof(i) == "number" and sq.Units[i]
				if not u or u.Destroyed or not u.Pos then return "no tank " .. tostring(i) end
				local best, bd
				for o in Battle.Tanks do
					if o.Side == "Axis" and not o.Destroyed and o.Pos then
						local d = (o.Pos - u.Pos).Magnitude
						if not bd or d < bd then best, bd = o, d end
					end
				end
				if not best then return "no enemy alive" end
				u.LastHit = os.clock(); u.LastShooter = best; u.LastHitDir = (u.Pos - best.Pos).Unit
				return string.format("%s hit by %s (%.0f studs)", u.Model and u.Model.Name or "tank", best.Model and best.Model.Name or "?", bd)
			end
			if not h then return "no hold running" end
			if what == "wait" then h.ForceWait = true return "flank wait forced on " .. h.Name end
			if what == "noholders" then h.NoHolders = true return "holders hidden on " .. h.Name end
			if what == "noflank" then h.NoFlank = true return "flank guns hidden on " .. h.Name end
			if what == "nosmoke" then h.Smoked = h.Smoked or { Test = true } return "mortar call used up on " .. h.Name end
			local w = h.Wait
			return string.format("%s %s: left %.0f s, wait %s, phase %s, smoked %s, routeblock %s, altclear %s", h.Kind, h.Name, h.Until - os.clock(),
				w and string.format("%.0f s", os.clock() - w.T0) or "-", w and w.Phase or "-", tostring(h.Smoked ~= nil), tostring(sq.RouteBlockTest == true),
				tostring(sq.AltClearTest == true))
		end
	end
	task.spawn(function()
		while Kit.Alive() do
			task.wait(4)
			-- (every party member's platoon runs its own Auto)
			for _, sq in table.clone(squads) do
				local ok, err = pcall(noteCaptures, sq)
				if not ok then warn("[Auto] captures: " .. tostring(err)) end
				ok, err = pcall(autoStep, sq)
				if not ok then warn("[Auto] " .. tostring(err)) end
			end
		end
	end)
end
return M

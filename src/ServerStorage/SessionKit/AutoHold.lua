local Kit = require(script.Parent.Kit)
--[[
	AutoHold - WHERE AUTO's platoon parks while it holds a point it has just taken, and where defenders of a point with
	hold spots fight from (First Fight round 5b, Level Designer's plan, owner 6 Dec 2026).
	SquadServer decides WHEN a hold runs (startHold / clearHold / noteCaptures there: the battle's first AUTO capture,
	"first", 25 s; the first road crossing - Psel Ford / Sarkeresztur - "ford", 20 s). This module never starts or ends
	a hold.

	The zone's map data carries the spots: hold = { {x, z}, ... } (world coordinates, on the ground); a third number
	{x, z, len} is the longest hull (studs, HullSize.Z) that can get into that spot - round 5f: Kolkhoz's balka spot
	{3022, 62}, a trench 8-9 studs wide with ~33-degree banks, where a 12.8-stud SU-152 shuttled on the bank lip
	unable to turn down into it. Longer hulls never claim it (hold, cover, defence, pull-back). (That spot and the two
	on the balka's east wall were removed 11 Dec 2026 - Tester fix: the balka is a TankNoGo ditch now.)
	Bomb-crater spots (CraterUse G3) are offered per tank: fits() asks CraterUse.SeatOK whether THAT hull sits level
	in the bowl with its gun over the lip (Tester fix 11 Dec 2026).
	Rules:
	  A  nobody parks ON the flag (within FLAG_NEAR) or in the zone's own flag slots. At least one tank holds a spot
	     that COUNTS - inside ZoneServer's CAP_R of the flag and inside the zone's grid territory - so the point can't
	     drain: an Allied point drains only while an enemy is in its territory and none of our working tanks is inside
	     CAP_R and the territory (ZoneServer). Claims fill a counting spot first.
	  C  defenders of a point with hold spots go to the spot that best sees the enemies in that zone (rays). One tank
	     drives onto the flag only when no tank of ours counts there and the point is draining (Units_<uid> = -1 while
	     it's ours); it goes back to a spot once no enemy is left in the zone (FlagCheck).
	  D  a claimed tank that is mobile but making no progress ("Moving", under STUCK_D studs in STUCK_T s) gives its spot
	     up for the next free one. An immobilised tank (ImmobileUntil, a track / transmission / wrecked engine, no
	     driver: the same test as SquadServer's drive) gets no orders, is never counted fit or "at a spot", and is logged.
	Telemetry (Kit.Folder): AutoSpotStuck ("<tank>: immobile:<mods>" / "<tank>: spot N -> next (mobile, d studs)"),
	AutoFlagRun ("<tank> -> <zone>" while one is on the flag to stop a drain; cleared when it goes back).

	M.Init(ctx)                     SquadServer's helpers: flat, groundAt, inCamp, moveToPoint, moveUnits, setSlow,
	                                 zoneModel, uid, hpOf, TC
	M.Immobile(u) -> bool
	M.Spots(zone) -> spots, counts, lens, recs, faces  the zone's hold spots on the ground (Vector3s), which of them count, the
	                                 longest hull each takes, the crater rec of a G3 spot; nil if none
	M.CrossingFrom(zone) -> i?      the zone whose `bound` road this zone's flag sits on (the first point), or nil
	M.Step(sq, h, pool, threat)     the hold's orders for this AUTO step (pool: fit tanks not sent to defend elsewhere)
	M.AllInPlace(sq, h) -> bool     every fit fielded tank is at its claimed spot, none under 50 % hp (the ford hold's
	                                 early end)
	M.Defend(sq, units, zone)       sends defenders: to the best-seeing spots if the zone has them, else as before
	M.FlagCheck(sq, zone, cands)    rule C's one tank onto the flag (and back)
M.Holders(sq, h) -> {u}         the hold's tanks sitting at their claimed spots (no spots: its tanks in the zone)
M.FlankGuns(sq, holders) -> n, names, list   known enemy guns / tanks (FLANK_R) that see any of the holders; names:
                                 every name, or the first NAMES_MAX and "+n more"; list: { {O = gun, Sees = {holders}} }
                                 (no holders: 0 - the caller ends its wait "holders lost", round 5e)
M.PullBack(sq, h, u, spos, smodel) -> text   a holder hit during the wait backs out of the shooter's sight (below)
M.EnemyGuns / M.GunSees / M.NameList   shared with SessionKit.AutoRoute (the route check)
M.RevealedGuns(p, r, skip) -> list    guns that gave themselves away by firing (round 5f, below)
M.FlagThreat(sq, zone) -> score, why   how exposed a point's flag is (AUTO's capture from cover, below)
M.Cover(sq, units, zone)        sends tanks to the zone's free counting spots first, then its other spots
M.Counting(sq, zone) -> bool    a working tank of ours counts for the zone in ZoneServer (inside CAP_R and the zone)

Capture from cover (owner, 6 Dec 2026): in the runs two of four tanks were immobilised on the open first-point flag
while taking it. FlagThreat scores a flag 2 per known gun that sees it, 1 per "likely" one (unspotted, but its
muzzle flash seen in the last LIKELY_T s), 3 per hit on one of our tanks within FLAG_HIT_R of the flag in the last
HIT_T s; a line through smoke doesn't count. At EXPOSED_AT or more SquadServer takes the point from the counting
spots instead of the flag's own slots.

Flank guns (owner, 6 Dec 2026, "the hold waits for the flanks"): in the First Fight runs the holders were knocked
out 4-16 s after a hold ended by guns 96-122 studs off on the flanks (Kursk: the Olkhovatka Ridge Marder from the
east, the Oktyabrsky Pz III M from the west; Vienna: the Lepseny T-34-85 and the Lake Velence SU-76M). A gun "sees" a
point when a ray from its eye (Pos + EyeH) reaches it with nothing in between - SightParams' usual exclusions, plus
the gun's own model and our tank at that point - and no smoke cloud stands across the line (Battle.SmokeBlocks).
"Known" = alive, within FLANK_R, and spotted by our side this battle (its model's SpottedAt, set by TankCombat.Sense
when one of our crews spots it or sees its muzzle flash) or in one of our tanks' Known lists right now. KNOWN_ONLY =
false counts every live one (fog of war off).

Hit tank pulls back (owner, 6 Dec 2026, round 5e): during a flank wait or a route check, a holder that takes a hit
(u.LastHit) backs out of the shooter's line of sight (u.LastShooter): to the nearest free spot of the hold the shooter
can't see (hull centre and top), else BACK_OFF studs (x1, 1.6, 2.2; straight or 8 studs aside) behind the others,
away from the shooter, the first such point the shooter can't see (else the first open one). The spot it left is
avoided by every tank for PULL_T s; a tank that backed off gets no spot orders for PULL_T s. An immobile tank stays
where it is (the caller logs it). Telemetry is the caller's (SquadServer: AutoPullBack).

Guns that gave themselves away (Director, 6 Dec 2026, round 5f): the route check also counts every enemy gun or tank
that has fired this battle (its model's ShotT; every Axis shot is at our side) - at the spot it last fired from, as a
crew remembers a muzzle flash (emplaced guns don't move; a tank that has driven on since is looked for where it was).
A 1 s watch notes each new shot's position. Guns that have never fired and nobody has spotted stay unknown
(KNOWN_ONLY: no wall-hack). RevealedGuns -> { {O = {Pos = last firing spot, EyeH, Model}, Unit = gun, Revealed = true,
Recent = fired in the last REVEAL_RECENT s} }, leaving out the units in `skip` (the known ones, counted already).
Rule D's log also says when an immobilised tank drives again ("<tank>: mobile again", the crew's field repair).
]]
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local GroundSys = require(script.Parent.Ground)
local CraterUse = require(script.Parent.CraterUse)   -- G3: bomb craters near a held point are hull-down spots (11 Dec 2026)

local M = {}
local C
M.CAP_R = 30          -- ZoneServer's CAP_R (keep in step)
M.FLAG_NEAR = 12      -- "on the flag"
M.SPOT_NEAR = 12      -- "at its spot" (tanks park a little short when a mate, a bank or a tree is in the way)
M.SPOT_PARKED = 22    -- ...or parked ("Holding") this close: its slot was moved off the spot to open ground
local COUNT_R = 28.5  -- a spot counts if a tank parked near it is still inside CAP_R (Seregelyes's spot at 30.0 doesn't)
local STUCK_T, STUCK_D = 8, 3
local COUNT_BIAS = 15 -- studs: claims prefer a counting spot this much
local BACK_OFF = 14   -- a tank with no spot waits this far behind the nearest one, away from the flag
M.FLANK_R = 250       -- studs: enemy guns and tanks this close to the held spots (or the flag) count
M.KNOWN_ONLY = true   -- only guns our side knows of (see the header); false: every live one
M.EXPOSED_AT = 2      -- flag threat score from which AUTO captures from cover
M.FLAG_HIT_R = 14     -- studs: "on or near the flag" for hits (a 4-tank formation's slots sit about this close)
local HIT_T = 10      -- s: hits this recent make a flag exposed
local PULL_T = 15     -- s: a pulled-back tank's own back-off, and the spot it left avoided by all (round 5e)
M.NAMES_MAX = 4       -- gun names listed in telemetry before "+n more"

function M.Init(ctx)
	C = ctx
	M.WatchShots()   -- (round 5f: guns that gave themselves away - below)
end

function M.Immobile(u)
	return (u.ImmobileUntil and os.clock() < u.ImmobileUntil) or Battle.Modules.Immobile(u) or not Battle.Crew.Has(u, "D")
end
local function modsText(u)
	local t = {}
	for k in u.Mods or {} do table.insert(t, tostring(k)) end
	table.sort(t)
	if u.ImmobileUntil and os.clock() < u.ImmobileUntil then table.insert(t, "stunned") end
	if not Battle.Crew.Has(u, "D") then table.insert(t, "no driver") end
	return #t > 0 and table.concat(t, "+") or "?"
end
local function nameOf(u) return u.Model and u.Model.Name or "tank" end
local function say(k, v) Kit.Folder:SetAttribute(k, v) end

-- ---------- spots ----------
local cache = setmetatable({}, { __mode = "k" })
local FIXED = {}   -- "x,z" of a spot with a fixed facing -> that facing (map data `face`)
function M.Spots(zone)
	local zd = ZoneMap.Data.Zones[zone]
	if not zd then return nil end
	-- (DigIn Slice 2, 14 Dec 2026: the player's finished tank pits in the zone, built-up and dug, are fixed-facing
	--  spots too - Kit.DigInPits, the same records SquadServer's pits() drives in and out of. AUTO never builds one)
	local dyn = Kit.DigInPits
	local mine = {}
	if dyn then for _, k in dyn.List do if ZoneMap.ZoneAt(k.P) == zone then table.insert(mine, k) end end end
	local hasMap = typeof(zd.hold) == "table" and #zd.hold > 0
	if not hasMap and #mine == 0 then return nil end
	local dv = dyn and dyn.Ver or 0
	local c = cache[zd]
	if c and c[4] == GroundSys.Version and c[7] == dv then return c[1], c[2], c[3], c[5], c[6] end
	local fp = ZoneMap.FlagPos(zone)
	local spots, counts, lens, recs, faces = {}, {}, {}, {}, {}
	for _, s in (hasMap and zd.hold or {}) do
		if typeof(s) == "table" and typeof(s[1]) == "number" and typeof(s[2]) == "number" then
			local p = C.groundAt(s[1], s[2], zd.y) or Vector3.new(s[1], zd.y, s[2])
			table.insert(spots, p)
			table.insert(counts, C.flat(p - fp).Magnitude <= COUNT_R and ZoneMap.ZoneAt(p) == zone)
			table.insert(lens, typeof(s[3]) == "number" and s[3] or false)
			-- (a dug pit's fixed facing, `face = {dx, dz}`: the hull faces that way, not at the flag - Psel Ford tank pit, 14 Dec)
			if typeof(s.face) == "table" then faces[#spots] = Vector3.new(s.face[1], 0, s.face[2]).Unit; FIXED[string.format("%.1f,%.1f", p.X, p.Z)] = faces[#spots] end
		end
	end
	for _, k in mine do
		table.insert(spots, k.P)
		table.insert(counts, C.flat(k.P - fp).Magnitude <= COUNT_R)
		table.insert(lens, false)
		faces[#spots] = k.F; FIXED[string.format("%.1f,%.1f", k.P.X, k.P.Z)] = k.F
	end
	if #spots == 0 then return nil end
	-- (G3: free bomb craters in the zone near its flag are hull-down spots too - after the map's own, so those keep
	--  their indices; only enemy hulls and wrecks make one taken here, our own claims are this module's business)
	local mineU = {}
	for u in Battle.Tanks do if u.Side == "Allied" and not u.Destroyed then mineU[u] = true end end
	-- (AnyHull: whether a bowl suits a tank - level, gun over the lip - is checked per tank in fits(), CraterUse.SeatOK)
	for _, hd in (hasMap and CraterUse.HullDown(fp, COUNT_R + 30, { Zone = zone, Mine = mineU, Used = spots, AnyHull = true }) or {}) do
		-- (and room for a hull in it, facing the flag: a bowl dug against a house is no spot - SquadServer's findOpen
		--  then moved the tank onto the bowl's wall, nose down; Kursk, (2985, 98) by Izba_7, Tester 11 Dec 2026)
		local f = C.flat(fp - hd.Pos)
		local yaw = f.Magnitude > 4 and math.atan2(-f.X, -f.Z) or 0
		if C.isOpen and not C.isOpen(hd.Pos, yaw) then continue end
		table.insert(spots, hd.Pos)
		table.insert(counts, C.flat(hd.Pos - fp).Magnitude <= COUNT_R)
		table.insert(lens, hd.Len)
		recs[#spots] = hd.Rec
	end
	cache[zd] = { spots, counts, lens, GroundSys.Version, recs, faces, dv }
	return spots, counts, lens, recs, faces
end
-- can tank u get into spot si of zone (its hull no longer than the spot's len, if it has one)?
-- (a crater spot: only if this hull sits hull-down in it, level enough for its gun, gun over the lip - Tester fix
--  11 Dec 2026, a T-34 parked nose-down at -20 degrees in a 250 kg bowl)
local function fits(u, zone, si)
	local _, _, lens, recs, faces = M.Spots(zone)
	local L = lens and lens[si]
	if L and typeof(u.HullSize) == "Vector3" and u.HullSize.Z > L then return false end
	-- (a fixed-facing pit: its gun must traverse - no casemate SPG or TD, which would point at nothing but the pit's front)
	if faces and faces[si] and u.Casemate then return false end
	local rec = recs and recs[si]
	if rec then
		local h = CraterUse.HullOf(u)
		return h ~= nil and (CraterUse.SeatOK(rec, h))
	end
	return true
end
M.Fits = fits

-- the zone whose bound road (map data `bound.roadZ`) this zone's flag sits on: a road crossing's target
function M.CrossingFrom(zone)
	local zd = ZoneMap.Data.Zones[zone]
	if not zd or zd.home or zd.bound then return nil end
	for i = 1, ZoneMap.Count do
		local b = ZoneMap.Data.Zones[i].bound
		local r = typeof(b) == "table" and b.roadZ
		if typeof(r) == "table" and typeof(r[1]) == "number" and typeof(r[2]) == "number"
			and zd.z >= math.min(r[1], r[2]) - 1 and zd.z <= math.max(r[1], r[2]) + 1 then return i end
	end
	return nil
end

-- ---------- what ZoneServer sees ----------
-- a working tank of ours inside CAP_R and the zone's territory (the point can't drain)
local function counting(sq, zone)
	local fp = ZoneMap.FlagPos(zone)
	for _, u in sq.Units do
		if not u.Destroyed and u.Pos and u.State ~= "InCamp" and C.flat(u.Pos - fp).Magnitude <= M.CAP_R and ZoneMap.ZoneAt(u.Pos) == zone then return true end
	end
	return false
end
local function zattr(zone, k)
	local m = C.zoneModel(zone)
	return m and m:GetAttribute(k .. "_" .. C.uid)
end
local function draining(zone) return ZoneMap.Owner(zone) == "Allied" and zattr(zone, "Units") == -1 end
M.Counting = counting

-- enemies in a zone's territory (tanks, men), at most 8, for the defenders' rays
local function enemiesIn(zone)
	local out = {}
	for o in Battle.Tanks do
		if #out >= 8 then break end
		if o.Side == "Axis" and not o.Destroyed and o.Pos and ZoneMap.ZoneAt(o.Pos) == zone then table.insert(out, o.Pos + Vector3.new(0, 1.6, 0)) end
	end
	for s in Battle.Soldiers do
		if #out >= 8 then break end
		if not s.Dead and s.Root and s.Root.Parent and ZoneMap.ZoneAt(s.Root.Position) == zone then table.insert(out, s.Root.Position) end
	end
	return out
end
local function seenFrom(p, targets, rp)
	local eye, n = p + Vector3.new(0, 3.5, 0), 0
	for _, t in targets do
		local h = GroundSys.Cast(eye, t - eye, rp)
		if not h or (h.Position - t).Magnitude < 4 then n += 1 end
	end
	return n
end
-- the free spot of `zone` that best sees its enemies (a counting one first if as good), nearest to u on a tie
-- (countBias: what a counting spot is worth - 2 for defenders; Cover's 100 fills every counting spot first)
local function bestSpot(zone, u, taken, rp, targets, countBias)
	local spots, counts = M.Spots(zone)
	if not spots then return nil end
	local best, bs
	for si, s in spots do
		if not taken[si] and fits(u, zone, si) then
			local sc = seenFrom(s, targets, rp) * 3 + (counts[si] and countBias or 0) - C.flat(u.Pos - s).Magnitude / 40
			if not bs or sc > bs then best, bs = si, sc end
		end
	end
	return best
end
local function facingAt(s, zone)
	-- (a spot dug to face one way: that way)
	local fx = FIXED[string.format("%.1f,%.1f", s.X, s.Z)]
	if fx then return fx end
	-- hull toward a threatened point (from a spot, its flag), else north - the enemy side on both fronts (as round 4)
	local f = zone and C.flat(ZoneMap.FlagPos(zone) - s) or Vector3.zero
	return f.Magnitude > 4 and f.Unit or Vector3.new(0, 0, -1)
end
-- (or parked where its slot put it: a wreck or a mate on the spot moves the slot to open ground nearby - Kursk
--  Play 1, a KV-220 parked 18 studs off a spot with a wreck on it and the early end never came)
local function atSpot(u, s)
	if not (u.Group and u.Group.Point == s) then return false end
	local d = C.flat(u.Pos - s).Magnitude
	return d <= M.SPOT_NEAR or (u.State == "Holding" and d <= M.SPOT_PARKED)
end

-- ---------- rule C ----------
-- tanks to the free spots of a zone that has them (see Defend / Cover); fast: at full speed (Cover keeps an SPG's
-- slow overwatch)
local function place(sq, units, zone, countBias, fast)
	local spots = M.Spots(zone)
	local taken = {}
	for _, u in sq.Units do
		if not u.Destroyed and u.Group and u.Group.Kind == "Zone" and u.Group.Zone == zone and u.Group.Point then
			for si, s in spots do if u.Group.Point == s then taken[si] = true end end
		end
	end
	local rp, targets = C.TC.SightParams(), enemiesIn(zone)
	-- (a zone with a dug pit: casemates choose first, so a turreted tank is left for the pit - a T-34 took the open
	--  spot and the SU-76M, which can't use the pit, was sent behind with the pit empty: Psel Ford, Play 14 Dec)
	local _, _, _, _, faces = M.Spots(zone)
	if faces and next(faces) then local a, b = {}, {}; for _, u in units do table.insert(u.Casemate and a or b, u) end; table.move(b, 1, #b, #a + 1, a); units = a end
	for _, u in units do
		local si = bestSpot(zone, u, taken, rp, targets, countBias)
		if si then
			taken[si] = true
			if fast then C.setSlow({ u }, false) end
			C.moveToPoint(sq, { u }, zone, spots[si], facingAt(spots[si], zone))
		else
			-- (more tanks than spots: behind the nearest spot, never on the flag)
			M.BackOff(sq, u, zone, zone)
		end
	end
end
-- defenders of a zone with hold spots: each to the free spot that best sees the enemies there
function M.Defend(sq, units, zone)
	if not M.Spots(zone) then C.setSlow(units, false); C.moveUnits(sq, units, "Zone", zone) return end
	place(sq, units, zone, 2, true)
end
-- capturing from cover: each tank to a free counting spot (it takes the point from there), then to the zone's other
-- spots (fire positions); more tanks than spots wait behind the nearest one. Immobile tanks are left where they are.
function M.Cover(sq, units, zone)
	if not M.Spots(zone) then return end
	local list = {}
	for _, u in units do if not u.Destroyed and u.Pos and not u.Possessed and not M.Immobile(u) then table.insert(list, u) end end
	if #list > 0 then place(sq, list, zone, 100, false) end
end
-- a tank with no spot: BACK_OFF studs behind the nearest spot (south, away from the enemy on both fronts: the
-- spot's own tank and its cover stand between it and the guns. Kursk Play 1 sent one 14 studs "away from the flag",
-- out east into the open, where it was knocked out)
function M.BackOff(sq, u, zone, threat)
	local spots = M.Spots(zone)
	if not spots then return end
	-- (a point a hull fits on - isOpen: no ditch, wreck, bank, house or river - on level ground: straight back first,
	--  then back-left / back-right, half as far, then either side; none open: the same behind the next nearest spot;
	--  nowhere: it stays where it is. Kursk Set A, 13 Dec 2026: 14 studs south of (3038, 45) was the balka slope,
	--  of (3086, 60) the T-34 wreck)
	local order = table.clone(spots)
	table.sort(order, function(a, b) return C.flat(u.Pos - a).Magnitude < C.flat(u.Pos - b).Magnitude end)
	local q, face
	-- (the zone's own back-off point first, if the map gives one and no tank of ours is going there - Psel Ford)
	local zd, taken = ZoneMap.Data.Zones[zone], false
	local bo = zd and typeof(zd.backoff) == "table" and C.groundAt(zd.backoff[1], zd.backoff[2], (zd.y or 4) + 2)
	for _, o in sq.Units do if bo and o ~= u and o.Group and o.Group.Point and C.flat(o.Group.Point - bo).Magnitude < 4 then taken = true end end
	if bo and not taken and not C.inCamp(bo) then
		face = facingAt(bo, threat)
		if not C.isOpen or C.isOpen(bo, math.atan2(-face.X, -face.Z)) then q = bo end
	end
	for _, best in (q and {} or order) do
		face = facingAt(best, threat)
		local yaw = math.atan2(-face.X, -face.Z)
		-- (a pit - a spot with a fixed facing: never straight behind it, that is its ramp head and the lane its own
		--  tank reverses out by. A T-34 parked there and the KV-85 in the pit, backing out, met it, was turned round
		--  inside by the stuck rescue and left over the front bank: player pit, Kursk Play 14 Dec 2026. Beside it
		--  instead, clear of its banks, then beside and back)
		local fx = FIXED[string.format("%.1f,%.1f", best.X, best.Z)]
		local offs = { { 0, 1 }, { -0.7, 0.7 }, { 0.7, 0.7 }, { 0, 0.5 }, { -1, 0 }, { 1, 0 } }
		if fx then
			local r, b = Vector3.new(-fx.Z, 0, fx.X), -fx
			offs = {}
			for _, v in { r, -r, r + b * 0.5, -r + b * 0.5, r * 1.3, -r * 1.3 } do table.insert(offs, { v.X, v.Z }) end
		end
		for _, o in offs do
			local c = best + Vector3.new(o[1], 0, o[2]) * BACK_OFF
			local g = not C.inCamp(c) and C.groundAt(c.X, c.Z, best.Y + 2)
			if g and math.abs(g.Y - best.Y) < 2.5 and (not C.isOpen or C.isOpen(g, yaw)) then q = g break end
		end
		if q then break end
	end
	if not q or u.Group and u.Group.Point and (u.Group.Point - q).Magnitude < 1 then return end
	C.setSlow({ u }, false)
	C.moveToPoint(sq, { u }, zone, q, face)
end
-- the one tank onto the flag to stop a drain (cands: the tanks that may go, any order); returns the tank on its way
-- to / sitting on the flag, and the one that just came back off it (for the caller to send to a spot)
function M.FlagCheck(sq, zone, cands)
	sq.FlagRun = sq.FlagRun or {}
	local u = sq.FlagRun[zone]
	if u then
		if u.Destroyed or not u.Pos or ZoneMap.Owner(zone) ~= "Allied" or (zattr(zone, "Enemies") or 0) == 0 then
			sq.FlagRun[zone] = nil
			say("AutoFlagRun", nil)
			return nil, (not u.Destroyed) and u or nil
		end
		return u, nil
	end
	if not draining(zone) or counting(sq, zone) then return nil, nil end
	local fp, best, bd = ZoneMap.FlagPos(zone), nil, nil
	for _, c in cands do
		if not c.Destroyed and c.Pos and not c.Possessed and not M.Immobile(c) then
			local d = C.flat(c.Pos - fp).Magnitude
			if not bd or d < bd then best, bd = c, d end
		end
	end
	if not best then return nil, nil end
	sq.FlagRun[zone] = best
	C.setSlow({ best }, false)
	C.moveUnits(sq, { best }, "Zone", zone)
	say("AutoFlagRun", nameOf(best) .. " -> " .. tostring(ZoneMap.Data.Zones[zone].name))
	return best, nil
end

-- ---------- the hold's orders (rules A, C on the held point, D) ----------
function M.Step(sq, h, pool, threat)
	local spots, counts = h.Spots, h.Counts
	local claim = h.Claim
	h.Prog = h.Prog or {}; h.Bad = h.Bad or {}; h.Logged = h.Logged or {}
	local now = os.clock()
	local fit, used, still = {}, {}, {}
	h.Pulled = h.Pulled or {}; h.Avoid = h.Avoid or {}
	for _, u in pool do
		-- (round 5e: a tank pulled back out of a shooter's sight is left there for PULL_T s)
		if not u.Possessed and not (h.Pulled[u] and now < h.Pulled[u]) then
			if M.Immobile(u) then
				still[u] = true
				-- (rule D: left where it is; it keeps a spot it already sits at)
				local si = claim[u]
				if si and atSpot(u, spots[si]) then fit[u] = true
				elseif not h.Logged[u] then
					h.Logged[u] = true
					say("AutoSpotStuck", nameOf(u) .. ": immobile:" .. modsText(u))
				end
			else
				fit[u] = true
				-- (round 5f: the crew re-linked the track / fixed it - say so, so a later pull-back isn't read as a bug)
				if h.Logged[u] then say("AutoSpotStuck", nameOf(u) .. ": mobile again") end
				h.Logged[u] = nil
			end
		end
	end
	for u, si in claim do if not fit[u] then claim[u] = nil; h.Prog[u] = nil else used[si] = true end end
	-- (rule D: mobile, still "Moving" and no real progress toward its spot for STUCK_T s: the next free spot)
	for u, si in claim do
		if not still[u] then
			local s = spots[si]
			local d = C.flat(u.Pos - s).Magnitude
			local pr = h.Prog[u]
			if d <= M.SPOT_NEAR then h.Prog[u] = nil
			elseif not pr or pr.Si ~= si then h.Prog[u] = { Pos = u.Pos, T = now, Si = si }
			elseif C.flat(u.Pos - pr.Pos).Magnitude >= STUCK_D then pr.Pos, pr.T = u.Pos, now
			elseif now - pr.T >= STUCK_T and u.State == "Moving" then
				h.Bad[u] = h.Bad[u] or {}; h.Bad[u][si] = true
				claim[u] = nil; used[si] = nil; h.Prog[u] = nil
				say("AutoSpotStuck", string.format("%s: spot %d -> next (mobile, %.0f studs short)", nameOf(u), si, d))
			end
		end
	end
	-- (a dug pit first, to the nearest free tank that fits it: few do - no casemate, hull no longer than the pit - and
	--  by nearest pairs the one T-34 took an open spot and the pit stayed empty, Psel Ford Play 14 Dec)
	local _, _, _, _, faces = M.Spots(h.Zone)
	for si in faces or {} do
		if not used[si] then
			local bu, bd
			for u in fit do if not still[u] and not claim[u] and not ((h.Bad[u] and h.Bad[u][si]) or (h.Avoid[si] and now < h.Avoid[si]) or not fits(u, h.Zone, si)) then
				local d = C.flat(u.Pos - spots[si]).Magnitude; if not bd or d < bd then bu, bd = u, d end
			end end
			if bu then claim[bu] = si; used[si] = true end
		end
	end
	-- (rule A: at least one counting spot claimed - the nearest free tank, or the nearest claimed one moves over)
	local anyCount = false
	for _, si in claim do if counts[si] then anyCount = true end end
	-- (round 5e: a spot a holder was just shot off is avoided by everyone for PULL_T s)
	local function bad(u, si) return (h.Bad[u] and h.Bad[u][si]) or (h.Avoid[si] and now < h.Avoid[si]) or not fits(u, h.Zone, si) end
	if not anyCount then
		local bu, bsi, bd
		for u in fit do
			if not still[u] and not claim[u] then
				for si, s in spots do
					if counts[si] and not used[si] and not bad(u, si) then
						local d = C.flat(u.Pos - s).Magnitude
						if not bd or d < bd then bu, bsi, bd = u, si, d end
					end
				end
			end
		end
		if not bu then
			for u, osi in claim do
				if not still[u] then
					for si, s in spots do
						if counts[si] and not used[si] and not bad(u, si) then
							local d = C.flat(u.Pos - s).Magnitude
							if not bd or d < bd then bu, bsi, bd = u, si, d end
						end
					end
				end
			end
			if bu then used[claim[bu]] = nil end
		end
		if bu then claim[bu] = bsi; used[bsi] = true end
	end
	-- the rest: nearest pairs first, a counting spot preferred by COUNT_BIAS studs
	local pairs_ = {}
	for u in fit do
		if not still[u] and not claim[u] then
			for si, s in spots do
				if not used[si] and not bad(u, si) then table.insert(pairs_, { u, si, C.flat(u.Pos - s).Magnitude - (counts[si] and COUNT_BIAS or 0) }) end
			end
		end
	end
	table.sort(pairs_, function(x, y) return x[3] < y[3] end)
	for _, pr in pairs_ do
		if not claim[pr[1]] and not used[pr[2]] then claim[pr[1]] = pr[2]; used[pr[2]] = true end
	end
	-- rule C on the held point: one onto the flag only if it's draining and nobody counts
	local runner, back = M.FlagCheck(sq, h.Zone, pool)
	if back and claim[back] then
		local s = spots[claim[back]]
		C.moveToPoint(sq, { back }, h.Zone, s, facingAt(s, threat))
	end
	-- orders: each to its own spot, hull toward the flag it guards (a threatened point of ours elsewhere: that way)
	for u, si in claim do
		local s = spots[si]
		if u ~= runner and not still[u] and not (u.Group and u.Group.Point == s) then
			C.setSlow({ u }, false)
			C.moveToPoint(sq, { u }, h.Zone, s, facingAt(s, threat))
		end
	end
	-- (rule A: more tanks than spots - they wait behind the nearest spot, never on the flag or in its slots)
	for u in fit do
		if u ~= runner and not still[u] and not claim[u] then M.BackOff(sq, u, h.Zone, threat) end
	end
end

-- ---------- flank guns (owner, 6 Dec 2026) ----------
-- enemy guns / tanks alive within FLANK_R of p: { O = unit, Known = spotted by our side }. likelyToo: also unspotted
-- ones whose muzzle flash was seen in the last LIKELY_T s (Known = false); KNOWN_ONLY = false: every live one
local LIKELY_T = 20
local function enemyGuns(sq, p, likelyToo, r)
	local out, st = {}, workspace:GetServerTimeNow()
	for o in Battle.Tanks do
		if o.Side == "Axis" and not o.Destroyed and o.Pos and o.Model and not o.InSafe and C.flat(o.Pos - p).Magnitude <= (r or M.FLANK_R) then
			local known = o.Model:GetAttribute("SpottedAt") ~= nil
			if not known then
				for _, u in sq.Units do if u.Known and u.Known[o] then known = true break end end
			end
			local shot = o.Model:GetAttribute("ShotT")
			local likely = typeof(shot) == "number" and st - shot < LIKELY_T
			if known or (likelyToo and likely) or not M.KNOWN_ONLY then table.insert(out, { O = o, Known = known }) end
		end
	end
	return out
end
-- does gun o see the point t? (ours: our models at t, left out of the ray as the gun's own is) -> seen, smoked
local function eyeSees(eye, t, rp, base, ours, own)
	if Battle.SmokeBlocks(eye, t) then return false, true end
	local list = table.clone(base)
	if own then table.insert(list, own) end
	for _, m in ours do table.insert(list, m) end
	rp.FilterDescendantsInstances = list
	return workspace:Raycast(eye, t - eye, rp) == nil, false
end
local function gunSees(o, t, rp, base, ours)
	return eyeSees(o.Pos + Vector3.new(0, o.EyeH or 2.5, 0), t, rp, base, ours, o.Model)
end
M.EnemyGuns, M.GunSees = enemyGuns, gunSees
-- ---------- guns that gave themselves away (round 5f; see the header) ----------
M.REVEAL_RECENT = 30
local fired = setmetatable({}, { __mode = "k" })   -- gun -> { Pos = where it last fired, T = that shot's ShotT }
local firedLog = {}   -- (round 5g) { Name, First, FirstPos } per unit, in the order they first fired (plain values)
local firedRef = setmetatable({}, { __mode = "v" })   -- firedLog index -> the unit (while it exists)
local watching = false
local function watchShots()
	if watching then return end
	watching = true
	task.spawn(function()
		while Kit.Alive() do
			for o in Battle.Tanks do
				if o.Side == "Axis" and not o.Destroyed and o.Pos and o.Model then
					local shot = o.Model:GetAttribute("ShotT")
					if typeof(shot) == "number" then
						local f = fired[o]
						-- (round 5g, for the Studio "fired" hook: First = os.clock() when its first shot was seen, the
						--  clock the Auto* telemetry logs carry; FirstPos = where it fired from)
						if not f then
							fired[o] = { Pos = o.Pos, T = shot }
							table.insert(firedLog, { Name = o.Model.Name, First = os.clock(), FirstPos = o.Pos })
							firedRef[#firedLog] = o
						elseif f.T ~= shot then f.Pos, f.T = o.Pos, shot end
					end
				end
			end
			task.wait(1)
		end
	end)
end
M.WatchShots = watchShots
-- (round 5g, Studio tests) every Axis unit that has fired this battle, dead ones too, in the order they first fired:
-- { Name, First (os.clock), FirstPos, Unit (nil once gone), Dead, Pos / T (its last shot, while the unit exists) }
function M.FiredList()
	local out = {}
	for i, e in firedLog do
		local o = firedRef[i]
		local f = o and fired[o]
		table.insert(out, { Name = e.Name, First = e.First, FirstPos = e.FirstPos, Unit = o, Dead = not o or o.Destroyed == true,
			Pos = f and f.Pos, T = f and f.T })
	end
	return out
end
function M.RevealedGuns(p, r, skip)
	local out, st = {}, workspace:GetServerTimeNow()
	for o, f in fired do
		if o.Side == "Axis" and not o.Destroyed and o.Model and o.Model.Parent and not o.InSafe and not (skip and skip[o])
			and C.flat(f.Pos - p).Magnitude <= (r or M.FLANK_R) then
			table.insert(out, { O = { Pos = f.Pos, EyeH = o.EyeH, Model = o.Model }, Unit = o, Known = false, Revealed = true,
				Recent = st - f.T < M.REVEAL_RECENT })
		end
	end
	return out
end
-- "a, b, c" - or the first NAMES_MAX and "+n more"
function M.NameList(names, max)
	max = max or M.NAMES_MAX
	if #names <= max then return table.concat(names, ", ") end
	return table.concat(names, ", ", 1, max) .. string.format(", +%d more", #names - max)
end
-- the hold's tanks at their claimed spots (a zone without spots: its tanks in the zone's group)
function M.Holders(sq, h)
	local out = {}
	if h.Spots and h.Claim then
		for u, si in h.Claim do
			if not u.Destroyed and u.Pos and u.Model and atSpot(u, h.Spots[si]) then table.insert(out, u) end
		end
	else
		for _, u in sq.Units do
			if not u.Destroyed and u.Pos and u.Model and u.Group and u.Group.Kind == "Zone" and u.Group.Zone == h.Zone then table.insert(out, u) end
		end
	end
	return out
end
-- the hold's own tanks wherever they are (round 5e): claimed - at a spot or on the way to one (a pulled-back tank
-- driving to a new spot) - or backed off out of a shooter's sight. The flank wait's fallback when nobody sits at a
-- spot: empty only when the hold has no tank left ("holders lost")
function M.HoldTanks(sq, h)
	if not h.Claim then return M.Holders(sq, h) end
	local out, now = {}, os.clock()
	for u in h.Claim do if not u.Destroyed and u.Pos and u.Model then table.insert(out, u) end end
	for u, t in h.Pulled or {} do
		if now < t and not h.Claim[u] and not u.Destroyed and u.Pos and u.Model then table.insert(out, u) end
	end
	return out
end
-- known enemy guns that see any of the holders (hull centre or turret top): how many, and their names
function M.FlankGuns(sq, holders)
	-- (no holders: nothing to see - round 5e: the caller ends the wait "holders lost", never "flanks clear")
	if #holders == 0 then return 0, "", {} end
	local c = Vector3.zero
	for _, u in holders do c += u.Pos end
	c /= #holders
	local rp = C.TC.SightParams()
	local base = rp.FilterDescendantsInstances
	local n, names, list = 0, {}, {}
	for _, g in enemyGuns(sq, c, false) do
		local sees = {}
		for _, u in holders do
			local own = { u.Model }
			local top = u.Pos + Vector3.new(0, u.HullSize and u.HullSize.Y * 0.95 or 2.6, 0)
			if gunSees(g.O, u.Pos + Vector3.new(0, 1.6, 0), rp, base, own) or gunSees(g.O, top, rp, base, own) then
				table.insert(sees, u)
			end
		end
		if #sees > 0 then
			n += 1
			table.insert(names, nameOf(g.O))
			table.insert(list, { O = g.O, Sees = sees })
		end
	end
	return n, M.NameList(names), list
end

-- ---------- hit tank pulls back (owner, 6 Dec 2026, round 5e; see the header) ----------
-- u: a holder just hit; spos: the shooter's position (eye height added here); smodel: its model (left out of the
-- rays). Returns "spot n" | "back off" | "immobile".
-- (either way it backs off nose-on to the shooter: any leg of the route that runs away from him is driven in reverse -
--  Steer.SetBack, pathfinding Phase 0. It used to turn round and show him its side and rear.)
local Steer = require(game.ServerStorage.Combat.Steer)
local Nav = require(game.ServerStorage.Combat.TankNav)
-- (NavProbe: PullBacks counts these on their own - BackOffs also counts EnemyArmor's smoke retreats and relocations;
--  PullBackTurnRound and PullBackRearSec are this pull-back's share of Steer's turn-round and rear-shown counters)
local function faceShooter(u, spos)
	local f = C.flat(spos - u.Pos)
	if f.Magnitude > 1 then Steer.SetBack(u, math.atan2(-f.X, -f.Z)); u.RevSrc = "PullBack"; Nav.Count("PullBacks") end
end
function M.PullBack(sq, h, u, spos, smodel)
	h.Pulled = h.Pulled or {}; h.Avoid = h.Avoid or {}
	if M.Immobile(u) then return "immobile" end
	local now = os.clock()
	local eye = spos + Vector3.new(0, 2.5, 0)
	local rp = C.TC.SightParams()
	local base = rp.FilterDescendantsInstances
	local ours = {}
	for _, v in sq.Units do if v.Model then table.insert(ours, v.Model) end end
	local function seen(p)
		return eyeSees(eye, p + Vector3.new(0, 1.6, 0), rp, base, ours, smodel) or eyeSees(eye, p + Vector3.new(0, 2.8, 0), rp, base, ours, smodel)
	end
	local claim = h.Claim
	local old = claim and claim[u]
	if old then h.Avoid[old] = now + PULL_T end
	local spots = h.Spots
	if spots and claim then
		local taken = {}
		for v, si in claim do if v ~= u and not v.Destroyed then taken[si] = true end end
		local best, bd
		for si, s in spots do
			if not taken[si] and si ~= old and not (h.Avoid[si] and now < h.Avoid[si]) and fits(u, h.Zone, si) and not seen(s) then
				local d = C.flat(u.Pos - s).Magnitude
				if not bd or d < bd then best, bd = si, d end
			end
		end
		if best then
			claim[u] = best
			C.setSlow({ u }, false)
			C.moveToPoint(sq, { u }, h.Zone, spots[best], facingAt(spots[best], h.Zone))
			faceShooter(u, spos)
			return "spot " .. best
		end
	end
	-- behind the others, away from the shooter: the first point it can't see (else the first open one)
	local c, n = Vector3.zero, 0
	for v in claim or {} do if v ~= u and not v.Destroyed and v.Pos then c += v.Pos; n += 1 end end
	c = n > 0 and c / n or u.Pos
	local away = C.flat(c - spos)
	if away.Magnitude < 1 then away = C.flat(u.Pos - spos) end
	away = away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 0, 1)
	local side = Vector3.new(-away.Z, 0, away.X)
	local q, first
	for _, d in { BACK_OFF, BACK_OFF * 1.6, BACK_OFF * 2.2 } do
		for _, s in { 0, 1, -1 } do
			local p = c + away * d + side * (s * 8)
			local g = not C.inCamp(p) and C.groundAt(p.X, p.Z, c.Y + 2)
			if g and (not C.isOpen or C.isOpen(g)) then
				first = first or g
				if not seen(g) then q = g break end
			end
		end
		if q then break end
	end
	q = q or first or (c + away * BACK_OFF)
	if claim then claim[u] = nil end
	h.Pulled[u] = now + PULL_T
	C.setSlow({ u }, false)
	local f = C.flat(spos - q)
	C.moveToPoint(sq, { u }, h.Zone, q, f.Magnitude > 1 and f.Unit or nil)
	faceShooter(u, spos)
	return "back off"
end

-- how exposed a point's flag is (see the header): score, and the reason in words for telemetry
function M.FlagThreat(sq, zone)
	local fp = ZoneMap.FlagPos(zone)
	local t = (C.groundAt(fp.X, fp.Z, fp.Y) or fp) + Vector3.new(0, 2, 0)
	local ours = {}
	for _, u in sq.Units do if u.Model then table.insert(ours, u.Model) end end
	local rp = C.TC.SightParams()
	local base = rp.FilterDescendantsInstances
	local nk, nl, ns, nh = 0, 0, 0, 0
	for _, g in enemyGuns(sq, fp, true) do
		local seen, smoked = gunSees(g.O, t, rp, base, ours)
		if seen then
			if g.Known then nk += 1 else nl += 1 end
		elseif smoked then
			ns += 1
		end
	end
	local now = os.clock()
	for _, u in sq.Units do
		if u.LastHit and now - u.LastHit < HIT_T and u.Pos and C.flat(u.Pos - fp).Magnitude <= M.FLAG_HIT_R then nh += 1 end
	end
	local score = nk * 2 + nl + nh * 3
	return score, string.format("%d known + %d likely guns see the flag, %d smoked off, %d hits on it", nk, nl, ns, nh)
end

-- the ford hold's early end: every fit fielded tank at its claimed spot, and nobody out there under 50 % hp
function M.AllInPlace(sq, h)
	if not (h.Spots and h.Claim) then return false end
	local now, any = os.clock(), false
	for _, u in sq.Units do
		if not u.Destroyed and u.Pos and not C.inCamp(u.Pos) and not (u.Group and u.Group.Kind == "Camp") then
			if C.hpOf(u) < 0.5 then return false end
			if not u.Possessed and not M.Immobile(u) and not (u.AutoHoldUntil and now < u.AutoHoldUntil) then
				local si = h.Claim[u]
				if not (si and atSpot(u, h.Spots[si])) then return false end
				any = true
			end
		end
	end
	return any
end

return M

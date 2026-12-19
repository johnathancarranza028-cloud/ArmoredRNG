--[[
	CraterUse (session) - what the battle's craters are FOR: road and crater remodel step 3, G3 / G4 / G8 (Coder,
	11 Dec 2026). Owner-approved rules, the same for both sides, no difficulty change (Design Decisions 11 Dec).
	The craters themselves live in SessionKit.Ground (the grid, the profile, the rays); this module reads them.

	G4  Shell holes are infantry cover. A crater with R >= COVER_R (150 mm and up) gives 1-3 firing slots on its
	    forward wall (the side facing the enemy), at the radius where a man's eye is just over the lip: he fires
	    out over it and his body is below it. A hole too shallow for that puts him on the floor near the middle.
	    EnemyServer adds the slots to its cover spots (Axis men, facing our camp); Events' ringPoints hands them
	    to our infantry (facing the enemy). The server's ground slab is never cut, so a man is walked to the old
	    ground over his slot (slot.Walk) and then set down into the bowl and held there (Sink); Lift puts him back
	    on the old ground before he moves off. Every ray that decides who sees or hits him goes through
	    Ground.Cast (the lip shields what is under it; a shot or a burst from above still reaches him).
	G3  Bomb craters (250 kg and up, or R >= HD_R and D >= HD_D for a crater with no bomb weight) are hull-down
	    spots: a tank parked in the middle sits about 0.63 D down (Ground's blurred hull height), its hull under
	    the lip and its turret over it. At most HD_MAX of them count at a time (the newest). A crater is taken while
	    a tank (or a wreck) is in it or a tank's goal is in it. Used by SquadServer (zone slots snap into one
	    nearby), AutoHold (hold spots) and EnemyArmor (FindPosition). Turret and hull top stay hittable:
	    Ground.Cast, and TankCombat's aim picks a plate it can see (no immunity).
	G8  A bomb crater on a road (or a collapse heap spilled across one) closes it to tanks: an invisible box with
	    a PathfindingModifier "TankBlocked" (cost 400 in every tank route's Costs). GUARD: the box is first put
	    down as "RoadCut" and every route from our camp to each flag (and to the enemy's form-up point behind
	    the farthest one) is planned with RoadCut impassable (TankNav.Route); if any of them only goes through
	    the box, the block is refused (a route that fails without the box too is not counted). Never on a
	    BridgeDeck. The block goes when the crater does (the 150 cap, the battle's end) or the heap is cleared.
	    Accepted blocks are told to OnBlock listeners (SquadServer and EnemyArmor re-plan any tank whose route
	    crosses it); SegmentBlocked(a, b) keeps TankNav's string-pulled short cuts out of a block.
	Bowls (owner 11 Dec 2026, "tanks might avoid it"): every crater a tank would crawl through (D >= Ground.CRAWL_DEPTH,
	    150 mm and up; battle and map craters alike) gets an invisible box with a PathfindingModifier "CraterBowl"
	    (cost Ground.BOWL_COST through Ground.RouteCosts, the same for both sides): a route goes round when a short
	    detour exists and still crawls through when it doesn't - never a block, so never the last route cut. Not on a
	    G8 road block (its 400 rules). SegmentBlocked also keeps string-pulled short cuts out of a bowl's crawl zone
	    (unless the leg starts or ends in it: a hull-down seat, a tank already in it). A new bowl re-plans the tanks
	    whose route crosses it (OnBlock, once the path-finder has taken the box in). At most BOWL_MAX, oldest battle
	    bowl first; map craters stay.
	API
	  U.Slots(rec, facing) -> { {Pos, Walk, CF, Rec, CoverH} }    G4 slots of one crater for men facing `facing`
	  U.ShellHoles(centre, r, facing, side, coverR) -> slots      free G4 slots near centre (side's claim table);
	                                                              for "Allied", the player's foxholes within coverR
	                                                              (default r) come first, nearest first
	  U.AddCover(key, model, slots) / U.RemoveCover(key)          a finished foxhole arc's fixed slots (SessionKit.DigIn,
	                                                              Slice 2): { {Pos, Walk, Face, CoverH} }; removing it
	                                                              lifts the men in it out
	  U.Sink(s, slot) / U.Lift(s)                                 into / out of a slot (s.Sunk = slot)
	  U.Big(rec) -> bool                                          bomb-sized (G3 / G8)
	  U.HullDown(centre, r, opts) -> { {Pos, Rec, Len} }          free G3 spots (opts: Zone, Mine = set, Hull)
	  U.InHullDown(u) -> rec?                                     u is parked in a bomb crater's bowl
  U.HullOf(u) / U.SeatOK(rec, hull) -> hullDown, park         G3 seat check per hull (Tester fix 11 Dec 2026)
  U.SeatAt(p) -> rec? / U.OnBowlWall(p, hull) / U.LeadIn(from, pts, seat, yaw, ground, ok)
	  U.SegmentBlocked(a, b) -> bool / U.OnBlock(fn) / U.PathCrosses(block, from, pts)
	  U.RoadBlocked(a, b) -> bool                                 the G8 road blocks only (no bowls)
	  U.BowlCrossed(a, b) -> bool                                 a leg through a bowl's crawl zone
	  U.AddRubble(model)                                          Destruction: a collapse heap has settled
	  U.Stats                                                     counters (tests)
]]
local Kit = require(script.Parent.Kit)
local ZoneMap = require(script.Parent.ZoneMap)
local G = require(script.Parent.Ground)
local TankNav = require(game.ServerStorage.Combat.TankNav)
local CS = require(game.ReplicatedStorage.Squads.CraterShape)
local Battle

local U = {}
U.COVER_R = 1.5      -- G4: shell holes from 150 mm up
U.HD_KG = 250        -- G3 / G8: bombs from 250 kg up
U.HD_R, U.HD_D = 4.4, 2.5
U.HD_MAX = 12
U.ROOT_H = 1.75      -- a soldier's root over his feet
U.EYE = 2.4          -- his eye over his feet (EnemyServer eyeOf: root + 0.65)
U.COVER_MAX = 40     -- live G4 craters with slots (oldest dropped)
U.Stats = { Placed = 0, Refused = 0, Checks = 0, Log = {} }
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function note(t)
	table.insert(U.Stats.Log, t); if #U.Stats.Log > 12 then table.remove(U.Stats.Log, 1) end
	pcall(function() Kit.Folder:SetAttribute("RoadBlock", t) end)
end

function U.Big(rec)
	if rec.Kg then return rec.Kg >= U.HD_KG end
	return rec.R >= U.HD_R and rec.D >= U.HD_D
end

-- ---------- G4: shell holes ----------
-- the radius (in R) on the bowl wall where a man's eye is 0.25 over the lip crest; the middle for a shallow hole
local function slotR(rec)
	local want = rec.Lip + 0.25 - U.EYE
	for f = 0.25, 0.86, 0.05 do
		if CS.heightAt(f * rec.R, rec.R, rec.D) >= want then return f end
	end
	return 0.85
end
local SPREAD = { { 0 }, { -0.55, 0.55 }, { -0.85, 0, 0.85 } }
function U.Slots(rec, facing)
	local f = flat(facing or Vector3.new(0, 0, -1)); f = f.Magnitude > 0.01 and f.Unit or Vector3.new(0, 0, -1)
	local n = rec.R < 3 and 1 or (rec.R < 5 and 2 or 3)
	local r = slotR(rec) * rec.R
	local out = {}
	for _, a in SPREAD[n] do
		local d = (CFrame.Angles(0, a, 0) * CFrame.lookAt(Vector3.zero, f)).LookVector
		local x, z = rec.X + d.X * r, rec.Z + d.Z * r
		local y = rec.Y + G.DipAt(x, z, rec.Y)
		local pos = Vector3.new(x, y, z)
		table.insert(out, { Pos = pos, Walk = Vector3.new(x, rec.Y, z), CF = CFrame.lookAt(pos, pos + f), Rec = rec,
			CoverH = rec.Y + rec.Lip - y, Crater = true })
	end
	return out
end
local covers = {}           -- live craters with R >= COVER_R, oldest first
local claims = { Allied = {}, Axis = {} }   -- side -> { [rec] = { slots } } (the slots handed out, with .By)
-- the player's foxholes (DigIn Slice 2): key -> { slots } (Rec = { M = the site model }, Foxhole = true)
local fox = {}
function U.AddCover(key, model, list)
	local rec = { M = model, Foxhole = true }
	local slots = {}
	for _, o in list do
		local f = flat(o.Face or Vector3.new(0, 0, -1)); f = f.Magnitude > 0.01 and f.Unit or Vector3.new(0, 0, -1)
		table.insert(slots, { Pos = o.Pos, Walk = o.Walk, CF = CFrame.lookAt(o.Pos, o.Pos + f), Rec = rec, CoverH = o.CoverH or 2.15, Floor = o.Floor, Foxhole = true, Crater = true })
	end
	fox[key] = slots
end
function U.RemoveCover(key)
	local slots = fox[key]
	fox[key] = nil
	for _, s in slots or {} do
		local by = s.By
		if by and by.Sunk == s then U.Lift(by, true) end
		s.Want = nil
	end
end
function U.ShellHoles(centre, radius, facing, side, coverR)
	local tab = claims[side or "Allied"]
	local out = {}
	local function free(s) return not (s.By and not s.By.Dead and s.By.Sunk == s) and not (s.Want and s.Want.Gen == s.WantGen and not s.Want.Dead) end
	if (side or "Allied") == "Allied" and next(fox) then
		local fr, mine = coverR or radius, {}
		for _, slots in fox do
			for _, s in slots do
				if s.Rec.M.Parent and flat(s.Pos - centre).Magnitude < fr and free(s) then table.insert(mine, s) end
			end
		end
		table.sort(mine, function(a, b) return flat(a.Pos - centre).Magnitude < flat(b.Pos - centre).Magnitude end)
		for _, s in mine do table.insert(out, s) end
	end
	local n0 = #out
	local craters = {}
	for _, rec in covers do
		if rec.M.Parent and (flat(Vector3.new(rec.X, 0, rec.Z) - centre)).Magnitude < radius then
			local slots = tab[rec]
			if not slots then slots = U.Slots(rec, facing); tab[rec] = slots end
			for _, s in slots do
				if free(s) then table.insert(craters, s) end
			end
		end
	end
	table.sort(craters, function(a, b) return flat(a.Pos - centre).Magnitude < flat(b.Pos - centre).Magnitude end)
	for _, s in craters do table.insert(out, s) end
	return out, n0
end
-- (a man sent to a slot holds it while that order stands: s.Want / WantGen)
function U.Reserve(slot, s) slot.Want = s; slot.WantGen = s.Gen end
-- (foxholes, Animator's plan 15 Dec 2026: the man walks to the rear lip, slot.Walk; the server sets him at once at
--  his firing height - his soles on the hole's floor - and the client plays the climb-in clip from InT, its root
--  path starting at that lip. Out: OutT, the clip's length, then he is let go at the lip, facing the rear.
--  The clips: FoxIn 1.0 s / FoxDive 0.6 s (under fire), FoxOut 1.4 s / FoxRollOut 0.9 s)
U.FOX_IN, U.FOX_DIVE, U.FOX_OUT, U.FOX_ROLL = 1.0, 0.6, 1.4, 0.9
local FoxAI
local function foxAI() FoxAI = FoxAI or require(script.Parent.FoxholeAI); return FoxAI end
-- his root over his soles, measured once on the server's (unanimated, standing) rig
local function soleOf(s)
	if s.SoleH then return s.SoleH end
	local r, lo = s.Root, nil
	for _, q in s.Model:GetChildren() do
		if q:IsA("BasePart") and q.Name:find("Foot") then
			local c, h = q.CFrame, q.Size / 2
			local ey = math.abs(c.RightVector.Y) * h.X + math.abs(c.UpVector.Y) * h.Y + math.abs(c.LookVector.Y) * h.Z
			lo = math.min(lo or math.huge, q.Position.Y - ey)
		end
	end
	s.SoleH = lo and math.clamp(r.Position.Y - lo, 1, 3) or U.ROOT_H
	return s.SoleH
end
local FOX_ATTRS = { "Fox", "FoxFace", "FoxLip", "FoxFloor", "InT", "InKind", "OutT", "OutKind" }
function U.Sink(s, slot)
	local r = s.Root
	if s.Dead or not (r and r.Parent) or not slot.Rec.M.Parent then return false end
	local look = slot.CF.LookVector
	local at = slot.Pos + Vector3.new(0, U.ROOT_H, 0)
	local floor
	if slot.Foxhole then
		floor = slot.Floor or (slot.Pos.Y - 0.15)
		at = Vector3.new(slot.Pos.X, floor + soleOf(s), slot.Pos.Z)
	end
	r.AssemblyLinearVelocity = Vector3.zero
	r.CFrame = CFrame.lookAt(at, at + Vector3.new(look.X, 0, look.Z))
	r.Anchored = true
	s.Sunk = slot; slot.By = s
	if slot.Foxhole then
		local m = s.Model
		local dive = foxAI().UnderFire(s)
		m:SetAttribute("Fox", true)
		m:SetAttribute("FoxFace", Vector3.new(look.X, 0, look.Z).Unit)
		m:SetAttribute("FoxFloor", floor)
		m:SetAttribute("FoxLip", floor + (slot.CoverH or 2.15))
		m:SetAttribute("OutT", nil); m:SetAttribute("OutKind", nil)
		m:SetAttribute("InKind", dive and "Dive" or "Walk")
		m:SetAttribute("InT", workspace:GetServerTimeNow())
		s.FoxBusyUntil = os.clock() + (dive and U.FOX_DIVE or U.FOX_IN)
		-- (a dive ends ducked: FoxDive runs into FoxDuck)
		if dive then foxAI().Duck(s, "Fire", U.FOX_DIVE + 1.0) end
	end
	return true
end
-- instant: no climb-out (the site has gone, the battle is ending)
function U.Lift(s, instant)
	local slot = s.Sunk
	if not slot then
		-- a climb-out already under way: whoever asks waits for its end
		local w = (s.LiftEnd or 0) - os.clock()
		if w > 0 and not instant then task.wait(w) end
		return
	end
	local r = s.Root
	local alive = r and r.Parent and not s.Dead
	if slot.Foxhole and alive and not instant then
		local roll = foxAI().UnderFire(s)
		local len = roll and U.FOX_ROLL or U.FOX_OUT
		foxAI().Clear(s)
		s.FoxBusyUntil = os.clock() + len
		s.LiftEnd = os.clock() + len
		s.Model:SetAttribute("OutKind", roll and "Roll" or "Out")
		s.Model:SetAttribute("OutT", workspace:GetServerTimeNow())
		-- (out of the hole's cover from the moment he starts to climb)
		s.Sunk = nil
		if slot.By == s then slot.By = nil end
		task.wait(len)
		alive = r and r.Parent and not s.Dead
	else
		s.Sunk = nil
		if slot.By == s then slot.By = nil end
	end
	if slot.Foxhole then
		if s.Model then for _, k in FOX_ATTRS do s.Model:SetAttribute(k, nil) end end
		if instant and FoxAI then FoxAI.Clear(s) end
	end
	if alive then
		local w = slot.Walk + Vector3.new(0, U.ROOT_H + 0.1, 0)
		local back = slot.Foxhole and -flat(slot.CF.LookVector) or nil
		r.CFrame = back and back.Magnitude > 0.01 and CFrame.lookAt(w, w + back) or CFrame.new(w) * r.CFrame.Rotation
		r.Anchored = false
	end
end

-- ---------- G3: hull-down in bomb craters ----------
local bigs = {}             -- live bomb craters, oldest first (at most HD_MAX count)
local function hdPos(rec) return Vector3.new(rec.X, rec.Y + G.DipAt(rec.X, rec.Z, rec.Y, true), rec.Z) end
local function takenBy(rec, mine)
	Battle = Battle or require(script.Parent.Battle)
	local r2 = (rec.R * 0.8) ^ 2
	local function inside(p) if not p then return false end local dx, dz = p.X - rec.X, p.Z - rec.Z; return dx * dx + dz * dz < r2 end
	for u in Battle.Tanks do
		if u.Pos and not (mine and mine[u]) then
			if inside(u.Pos) then return u end
			if not u.Destroyed and (inside(u.Final) or inside(u.Goal)) then return u end
		end
	end
	return nil
end
-- free hull-down spots within `radius` of centre, nearest first
--   opts.Zone: only in this zone; opts.Mine: { [u] = true } whose own claims don't count; opts.Hull: HullSize
--   (the hull must fit the bowl: length <= 2 R, and the bowl at least 0.4 x its height deep); opts.Used: Vector3s
--   opts.Hulls: { U.HullOf(u) } - every one must sit hull-down in it (U.SeatOK); opts.AnyHull: skip that check
--   (AutoHold checks each tank itself); neither: the reference hull (U.REF_HULL)
function U.HullDown(centre, radius, opts)
	opts = opts or {}
	local out = {}
	for _, rec in bigs do
		local c = Vector3.new(rec.X, 0, rec.Z)
		local d = (c - flat(centre)).Magnitude
		-- (not a crater that cuts a road: the routes go round it, so no tank is sent to park in it either)
		if rec.M.Parent and not rec.RoadCut and d <= radius and (not opts.Zone or ZoneMap.ZoneAt(c) == opts.Zone) then
			local hs = opts.Hull
			local fits = not (typeof(hs) == "Vector3") or (hs.Z <= rec.R * 2 and rec.D >= 0.4 * hs.Y)
			local used = false
			for _, p in opts.Used or {} do if flat(p - c).Magnitude < rec.R then used = true break end end
			if fits and not opts.AnyHull then
				local hulls = opts.Hulls
				if not hulls or #hulls == 0 then hulls = { U.REF_HULL } end
				for _, h in hulls do if not U.SeatOK(rec, h) then fits = false break end end
			end
			if fits and not used and not takenBy(rec, opts.Mine) then
				table.insert(out, { Pos = hdPos(rec), Rec = rec, Len = rec.R * 2, D = d })
			end
		end
	end
	table.sort(out, function(a, b) return a.D < b.D end)
	return out
end
function U.InHullDown(u)
	if not u.Pos then return nil end
	for _, rec in bigs do
		local dx, dz = u.Pos.X - rec.X, u.Pos.Z - rec.Z
		if dx * dx + dz * dz < (rec.R * 0.5) ^ 2 and u.Pos.Y < rec.Y - 0.5 then return rec end
	end
	return nil
end

-- ---------- G3 seats: can THIS hull sit in THIS bowl? (Tester fix, 11 Dec 2026) ----------
-- Kursk, AUTO: a T-34 parked a stud short of a 250 kg bowl's middle sat at -20 degrees, gun in the dirt, then
-- backed out. The bowl's floor is a knife-edge: a stud off the middle is 10-25 degrees of pitch (HullRide on the
-- crater profile), and the old arrival stopped up to 1 stud short. So a bowl is only offered to a hull if, parked
-- in the middle (and SEAT_TOL short of or past it, on any heading), HullRide would sit it level enough for its gun
-- to bear (nose up no more than its gun depresses, nose down no more than SEAT_DOWN), its gun line clears the lip
-- by SEAT_CLR, its muzzle is out of the ground and at least a third of its hull front is under the lip. Deep
-- 500 kg+ bowls bury most guns and fail. The seat is the bowl's middle; SquadServer / EnemyArmor drive into it
-- facing out (LeadIn) and stop within 0.35 of it, and a seated hull doesn't shuffle.
local HullRide = require(game.ServerStorage.Combat.HullRide)
U.SEAT_TOL = 0.35
U.SEAT_DOWN = math.rad(10)
U.SEAT_CLR = 0.3
U.SEAT_ARRIVE = 0.35
-- a hull: its tracks (HullRide.Footprint), springs, gun trunnion over / ahead of the root, depression
local function hullKey(h)
	return string.format("%.1f/%.1f/%s/%.1f/%.1f/%.1f/%.0f", h.HalfW, h.Len, tostring(h.SName), h.GunH, h.GunF, h.Muzzle, math.deg(h.Depress))
end
U.REF_HULL = { HalfW = 1.9, Len = 6.9, S = HullRide.HULL.Leaf or HullRide.HULL.Torsion, SName = "Leaf", GunH = 2.9, GunF = 0.6,
	Muzzle = 4.4, RoofH = 2.0, Depress = math.rad(8) }
U.REF_HULL.Key = hullKey(U.REF_HULL)
-- (nil for a vehicle that can't use a seat: a casemate swings its hull to aim, a towed gun, a soft-skin)
function U.HullOf(u)
	if not u then return nil end
	if u.SeatHull ~= nil then return u.SeatHull or nil end
	local m = u.Model
	local root = m and (m:FindFirstChild("Root") or m.PrimaryPart)
	local sp = u.Spec or {}
	if not root or sp.Static or sp.Casemate or sp.Soft or u.Casemate or m:GetAttribute("Soft") then u.SeatHull = false return nil end
	local hw, len = HullRide.Footprint(m, root)
	local hs = m:GetAttribute("HullSize")
	if typeof(hs) ~= "Vector3" then hs = m:GetExtentsSize() end
	local gunH, gunF = hs.Y * 0.82, hs.Z * 0.15
	local mant = m:FindFirstChild("Mantlet", true)
	if mant and mant:IsA("BasePart") then
		local l = root.CFrame:PointToObjectSpace(mant.Position)
		gunH, gunF = l.Y, math.sqrt(l.X * l.X + l.Z * l.Z)
	end
	local susp = m:GetAttribute("Susp") or ""
	local dep = (typeof(u.GunMin) == "number" and u.GunMin < 0) and -u.GunMin or math.rad(8)
	local h = { HalfW = hw, Len = len, S = HullRide.HULL[susp] or HullRide.HULL.Torsion, SName = susp, GunH = gunH, GunF = gunF,
		Muzzle = math.max(hs.Z * 0.5, gunF + 1.5), RoofH = hs.Y * 0.55, Depress = dep }
	h.Key = hullKey(h)
	u.SeatHull = h
	return h
end
local seats = setmetatable({}, { __mode = "k" })     -- rec -> { [hull key] = { ok, parkOk } }
local ALONG = { 0.5, 0.25, 0, -0.25, -0.5 }
local function evalSeat(rec, H)
	local function ground(x, z) return rec.Y + G.DipAt(x, z, rec.Y) end
	local pMin, pMax, clr, muz, hidden = math.huge, -math.huge, math.huge, math.huge, 1
	for k = 0, 7 do
		local a = k * math.pi / 4
		local look = Vector3.new(math.cos(a), 0, math.sin(a))
		local right = look:Cross(Vector3.yAxis)
		for _, o in { -U.SEAT_TOL, 0, U.SEAT_TOL } do
			local cx, cz = rec.X + look.X * o, rec.Z + look.Z * o
			local y0 = rec.Y + G.DipAt(cx, cz, rec.Y, true)
			local pts, s = {}, 0
			for _, sx in { -1, 1 } do
				for _, f in ALONG do
					local px, pz = cx + right.X * sx * H.HalfW + look.X * f * H.Len, cz + right.Z * sx * H.HalfW + look.Z * f * H.Len
					local q = { math.clamp(ground(px, pz), y0 - 2.2, y0 + 2.2) - y0, f * H.Len, sx * H.HalfW }
					table.insert(pts, q); s += q[1]
				end
			end
			local b = { Y = s / #pts, VY = 0, P = 0, VP = 0, Ro = 0, VR = 0 }
			for _ = 1, 50 do HullRide.Body(b, 0.05, H.S, pts, nil, nil, 0) end
			local P = b.P
			pMin, pMax = math.min(pMin, P), math.max(pMax, P)
			local base = Vector3.new(cx, y0 + math.clamp(b.Y, -2, 2.5), cz)
			local up = Vector3.yAxis * math.cos(P) - look * math.sin(P)
			local fw = look * math.cos(P) + Vector3.yAxis * math.sin(P)
			local tr = base + up * H.GunH + fw * H.GunF
			for st = 0, rec.R * 1.8 + 1, 0.5 do
				local p = tr + look * st
				clr = math.min(clr, tr.Y - ground(p.X, p.Z))
			end
			local mz = tr + fw * (H.Muzzle - H.GunF)
			muz = math.min(muz, mz.Y - ground(mz.X, mz.Z))
			if o == 0 then
				local front = base + fw * (H.Len * 0.5)
				local roof = front + up * H.RoofH
				local crest = rec.Y + rec.Lip
				hidden = math.min(hidden, math.clamp((crest - front.Y) / math.max(roof.Y - front.Y, 0.1), 0, 1))
			end
		end
	end
	local level = pMin >= -U.SEAT_DOWN and pMax <= H.Depress + math.rad(1)
	local park = level and clr >= U.SEAT_CLR and muz >= 0.25
	return { park and hidden >= 0.3, park, pMin, pMax, clr, muz, hidden }
end
-- does hull h (U.HullOf) sit hull-down in rec's middle? (second value: can it at least park there, gun clear,
-- even if the bowl is too shallow to hide it)
function U.SeatOK(rec, h)
	h = h or U.REF_HULL
	local t = seats[rec]
	if not t then t = {}; seats[rec] = t end
	local r = t[h.Key]
	if not r then r = evalSeat(rec, h); t[h.Key] = r end
	return r[1], r[2], r
end
-- the bomb crater whose seat (middle) p is, else nil
function U.SeatAt(p)
	if not p then return nil end
	for _, rec in bigs do
		local dx, dz = p.X - rec.X, p.Z - rec.Z
		if rec.M.Parent and dx * dx + dz * dz < 0.36 then return rec end
	end
	return nil
end
-- a parking spot on a crater's wall (D >= 1.5), or in the middle of one a hull can't park in: findOpen skips
-- these (a slot moved off a taken seat used to land on the wall, nose down)
function U.OnBowlWall(p, h)
	local rec = G.InCrater(p.X, p.Z, 1.5)
	if not rec then return false end
	local dx, dz = p.X - rec.X, p.Z - rec.Z
	if dx * dx + dz * dz < 0.36 and rec.Lip then
		local _, park = U.SeatOK(rec, h)
		return not park
	end
	return true
end
-- a route ending in a seat comes into it facing `yaw` (the threat / objective): a lead-in point on the near rim,
-- behind the seat, unless the last leg already runs that way. ground(p) -> Vector3?, ok(p, yaw) -> bool
function U.LeadIn(from, pts, seat, yaw, ground, ok)
	local rec = U.SeatAt(seat)
	if not (rec and pts and #pts > 0 and yaw and from) then return pts end
	local f = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local c = Vector3.new(rec.X, 0, rec.Z)
	if flat(from - c).Magnitude < rec.R + 1 then return pts end
	local prev = #pts > 1 and pts[#pts - 1] or from
	local d = flat(seat - prev)
	if d.Magnitude > 0.1 and d.Unit:Dot(f) > math.cos(math.rad(20)) then return pts end
	for _, back in { rec.R + 4, rec.R + 6.5 } do
		local q = c - f * back
		local g = ground(Vector3.new(q.X, rec.Y + 3, q.Z))
		if g and math.abs(g.Y - rec.Y) < 2 and ok(g, yaw) and not U.RoadBlocked(g, seat) then
			local out = table.clone(pts)
			table.insert(out, #out, g)
			return out
		end
	end
	return pts
end

-- ---------- G8: blocked roads ----------
local ROAD = G.ROAD_NAMES
local function isRoad(inst)
	return inst and inst ~= workspace.Terrain and inst.Name ~= "BridgeDeck" and (ROAD[inst.Name] or inst:GetAttribute("Road")) and true or false
end
local function groundRp()
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	local gf = Kit.Map("Ground")
	rp.FilterDescendantsInstances = gf and { workspace.Terrain, gf } or { workspace.Terrain }
	return rp
end
local blocks = {}            -- key (crater rec / heap model) -> { Part, CF, HX, HZ, Key }
local blockList = {}
local blockFns = {}
function U.OnBlock(fn) table.insert(blockFns, fn) end
local function insideBlock(b, p, e)
	local l = b.CF:PointToObjectSpace(p)
	return math.abs(l.X) < b.HX + (e or 0) and math.abs(l.Z) < b.HZ + (e or 0)
end
-- the straight leg a -> b ENTERS a block (a leg that starts inside one and leaves isn't entering)
function U.RoadBlocked(a, b)
	if #blockList == 0 then return false end
	local n = math.max(1, math.ceil(flat(b - a).Magnitude / 2))
	for _, bl in blockList do
		local was = insideBlock(bl, a)
		for k = 1, n do
			local isIn = insideBlock(bl, a:Lerp(b, k / n))
			if isIn and not was then return true end
			was = isIn
		end
	end
	return false
end
-- ---------- crater bowls in the route costs ----------
U.BOWL_MAX = 80
U.BOWL_SETTLE = 1.5      -- the path-finder takes a new box in after a moment (over 1 s, measured 11 Dec 2026)
local bowls, bowlList = {}, {}
local pendingBowls, bowlFlush = {}, false
local function bowlR(rec) return math.max(rec.R * CS.BOWL_EDGE + 1.5, 2.5) end   -- the crawl zone and a track's width
local function costly(rec) return rec.D >= G.CRAWL_DEPTH end
local function removeBowl(rec)
	local o = bowls[rec]
	if not o then return end
	bowls[rec] = nil
	local i = table.find(bowlList, o); if i then table.remove(bowlList, i) end
	i = table.find(pendingBowls, o); if i then table.remove(pendingBowls, i) end
	if o.Part then o.Part:Destroy() end
end
local function addBowl(rec)
	if bowls[rec] or rec.RoadCut or not costly(rec) or not (rec.M and rec.M.Parent) then return end
	local junk = Kit.Junk()
	local f = junk:FindFirstChild("CraterBowls")
	if not f then f = Instance.new("Folder"); f.Name = "CraterBowls"; f.Parent = junk end
	local h = bowlR(rec)
	-- (as the road blocks: CanQuery on so the path-finder sees the modifier, the NoGoVolume group so no ray meets it)
	local q = Instance.new("Part"); q.Name = "CraterBowl"; q.Anchored = true; q.CanCollide = false; q.CanQuery = true; q.CanTouch = false
	q.Transparency = 1; q.CastShadow = false; q.CollisionGroup = "NoGoVolume"
	q.Size = Vector3.new(h * 2, 6, h * 2); q.CFrame = CFrame.new(rec.X, rec.Y + 2, rec.Z)
	local pm = Instance.new("PathfindingModifier"); pm.Label = "CraterBowl"; pm.Parent = q
	q.Parent = f
	local o = { Part = q, CF = CFrame.new(rec.X, rec.Y, rec.Z), HX = h, HZ = h, R = h, Rec = rec, Map = rec.M:GetAttribute("Map") == true }
	bowls[rec] = o; table.insert(bowlList, o)
	if #bowlList > U.BOWL_MAX then
		for _, old in bowlList do if not old.Map then removeBowl(old.Rec) break end end
	end
	-- (tanks already on their way re-plan round it, once, after the path-finder has the box)
	table.insert(pendingBowls, o)
	if bowlFlush then return end
	bowlFlush = true
	task.delay(U.BOWL_SETTLE, function()
		bowlFlush = false
		local list = pendingBowls; pendingBowls = {}
		if #list == 0 then return end
		local b = { Bowls = list, Name = #list .. " crater bowl(s)" }
		for _, fn in blockFns do task.spawn(fn, b) end
	end)
end
-- the straight leg a -> b passes through a bowl's crawl zone (a leg that starts or ends in one is going there or
-- leaving it: fine)
function U.BowlCrossed(a, b)
	if #bowlList == 0 then return false end
	local ax, az, bx, bz = a.X, a.Z, b.X, b.Z
	local dx, dz = bx - ax, bz - az
	local L2 = dx * dx + dz * dz
	local x0, x1, z0, z1 = math.min(ax, bx), math.max(ax, bx), math.min(az, bz), math.max(az, bz)
	local lo, hi = math.min(a.Y, b.Y), math.max(a.Y, b.Y)
	for _, o in bowlList do
		local rec, r = o.Rec, o.R
		local cx, cz = rec.X, rec.Z
		if cx > x0 - r and cx < x1 + r and cz > z0 - r and cz < z1 + r and rec.Y > lo - 8 and rec.Y < hi + 8 then
			local r2 = r * r
			local ia = (ax - cx) ^ 2 + (az - cz) ^ 2 < r2
			local ib = (bx - cx) ^ 2 + (bz - cz) ^ 2 < r2
			if not ia and not ib then
				local t = L2 > 1e-6 and math.clamp(((cx - ax) * dx + (cz - az) * dz) / L2, 0, 1) or 0
				if (ax + dx * t - cx) ^ 2 + (az + dz * t - cz) ^ 2 < r2 then return true end
			end
		end
	end
	return false
end
-- every tank route's short-cut test (TankNav o.Blocked, SquadServer's straight-line check): road blocks and bowls
function U.SegmentBlocked(a, b)
	return U.RoadBlocked(a, b) or U.BowlCrossed(a, b)
end
-- does a route (from, then pts) run into this block? (b.Bowls: a batch of new bowls - any of them, except one the
-- tank is already at: too late to go round)
function U.PathCrosses(b, from, pts)
	if not (from and pts) then return false end
	if b.Bowls then
		for _, o in b.Bowls do
			if o.Part and o.Part.Parent and flat(from - o.CF.Position).Magnitude > o.HX + 6 and U.PathCrosses(o, from, pts) then return true end
		end
		return false
	end
	local prev = from
	for _, p in pts do
		local n = math.max(1, math.ceil(flat(p - prev).Magnitude / 2))
		for k = 1, n do if insideBlock(b, prev:Lerp(p, k / n), 2.5) then return true end end
		prev = p
	end
	return false
end
local function removeBlock(key)
	local b = blocks[key]
	if not b then return end
	blocks[key] = nil
	if type(key) == "table" then key.RoadCut = nil end
	local i = table.find(blockList, b); if i then table.remove(blockList, i) end
	if b.Part then b.Part:Destroy() end
	note("unblocked " .. b.Name)
end
-- the guard's routes: our camp to every flag, and to the enemy's form-up point 45 studs behind the farthest
-- (Reinforcements.send's start when one point is left)
local function targets()
	local camp
	for i, z in ZoneMap.Data.Zones do if z.home then camp = ZoneMap.FlagPos(i) end end
	if not camp then return nil, {} end
	local list, far, fd = {}, nil, -1
	for i, z in ZoneMap.Data.Zones do
		if not z.home then
			local p = ZoneMap.FlagPos(i)
			table.insert(list, { P = p, Name = (z.name and z.name ~= "") and z.name or ("Zone " .. i) })
			local d = flat(p - camp).Magnitude
			if d > fd then far, fd = p, d end
		end
	end
	if far then
		local away = flat(far - camp); away = away.Magnitude > 1 and away.Unit or Vector3.new(0, 0, -1)
		table.insert(list, { P = far + away * 45, Name = "enemy form-up", Soft = true })
	end
	return camp, list
end
local function connected(from, to, cut, rp)
	local costs = G.RouteCosts({ TankNoGo = 40, TankRiver = math.huge, TankBlocked = 400, RoadCut = cut and math.huge or 1 })
	local pts, partial = TankNav.Route(from, to, {
		Costs = costs,
		Open = function() return true end,
		Ground = function(p) return (G.Probe(p.X, p.Z, p.Y + 3, 12, rp)) end,
		Clear = function() return false end,
	})
	U.Stats.Checks += 1
	return pts ~= nil and not partial and #pts > 0 and flat(pts[#pts] - to).Magnitude < 18
end
local queue, busy = {}, false
local function process(job)
	local junk = Kit.Junk()
	local f = junk:FindFirstChild("RoadBlocks")
	if not f then f = Instance.new("Folder"); f.Name = "RoadBlocks"; f.Parent = junk end
	-- (CanQuery ON, like the maps' TankNoGo volumes: the path-finder leaves a CanQuery-off part out of its map, so
	--  its modifier does nothing - found 11 Dec 2026. The NoGoVolume group keeps it out of every Default ray and
	--  overlap.)
	local q = Instance.new("Part"); q.Name = "RoadBlock"; q.Anchored = true; q.CanCollide = false; q.CanQuery = true; q.CanTouch = false
	q.Transparency = 1; q.CastShadow = false; q.CollisionGroup = "NoGoVolume"
	q.Size = Vector3.new(job.HX * 2, 6, job.HZ * 2); q.CFrame = job.CF + Vector3.new(0, 2, 0)
	local pm = Instance.new("PathfindingModifier"); pm.Label = "RoadCut"; pm.Parent = q
	q:SetAttribute("Why", job.Name)
	q.Parent = f
	local rp = groundRp()
	local camp, list = targets()
	-- (the path-finder's map takes the new box in after a moment - over 1 s, measured 11 Dec 2026 - so wait
	--  until a route from camp to the box's middle no longer gets inside it, 8 s at most)
	if camp then
		local mid = job.CF.Position
		local costs = G.RouteCosts({ TankNoGo = 40, TankRiver = math.huge, TankBlocked = 400, RoadCut = math.huge })
		for _ = 1, 8 do
			task.wait(1)
			if not job.Alive() then break end
			local pts = TankNav.Route(camp, mid, { Costs = costs, Open = function() return true end,
				Ground = function(p) return (G.Probe(p.X, p.Z, p.Y + 3, 12, rp)) end, Clear = function() return false end })
			U.Stats.Checks += 1
			local last = pts and pts[#pts]
			if not (last and insideBlock({ CF = job.CF, HX = job.HX, HZ = job.HZ }, last, -0.5)) then break end
		end
	else
		task.wait(1)
	end
	local why
	if camp then
		for _, t in list do
			if not job.Alive() then break end
			if not connected(camp, t.P, true, rp) and connected(camp, t.P, false, rp) then why = t.Name break end
		end
	end
	if not job.Alive() then q:Destroy() return end
	if why then
		q:Destroy()
		U.Stats.Refused += 1
		note(string.format("refused %s: the last route to %s", job.Name, why))
		-- (not closed: then it is a bowl that costs to cross, like any other)
		if type(job.Key) == "table" and job.Key.M then addBowl(job.Key) end
		return
	end
	pm.Label = "TankBlocked"
	local b = { Part = q, CF = job.CF, HX = job.HX, HZ = job.HZ, Key = job.Key, Name = job.Name }
	blocks[job.Key] = b; table.insert(blockList, b)
	if type(job.Key) == "table" then job.Key.RoadCut = true end
	U.Stats.Placed += 1
	note("blocked " .. job.Name)
	for _, fn in blockFns do task.spawn(fn, b) end
end
local function enqueue(job)
	table.insert(queue, job)
	if busy then return end
	busy = true
	task.spawn(function()
		while #queue > 0 do
			local j = table.remove(queue, 1)
			local ok, err = pcall(process, j)
			if not ok then warn("[CraterUse] road block: " .. tostring(err)) end
		end
		busy = false
	end)
end
local function craterOnRoad(rec)
	local rp = groundRp()
	local n = 0
	for _, o in { { 0, 0 }, { 0.6, 0 }, { -0.6, 0 }, { 0, 0.6 }, { 0, -0.6 } } do
		local h = workspace:Raycast(Vector3.new(rec.X + o[1] * rec.R, rec.Y + 3, rec.Z + o[2] * rec.R), Vector3.new(0, -6, 0), rp)
		if h and isRoad(h.Instance) then n += 1 end
	end
	return n >= 2
end
-- a collapse heap spilled over a road: the box covers the road ground that has rubble on it
function U.AddRubble(m)
	if not (m and m.Parent) or blocks[m] then return end
	local cf, size = m:GetBoundingBox()
	local rp = groundRp()
	local onRp = RaycastParams.new(); onRp.FilterType = Enum.RaycastFilterType.Include; onRp.FilterDescendantsInstances = { m }
	local top = cf.Position.Y + size.Y / 2 + 2
	local flatCF = CFrame.fromMatrix(Vector3.new(cf.X, 0, cf.Z), flat(cf.RightVector).Magnitude > 0.1 and flat(cf.RightVector).Unit or Vector3.xAxis, Vector3.yAxis)
	local lo, hi, n, y = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge), 0, 0
	local ex, ez = size.X / 2 + 2, size.Z / 2 + 2
	for lx = -ex, ex, 2.5 do
		for lz = -ez, ez, 2.5 do
			local w = flatCF:PointToWorldSpace(Vector3.new(lx, 0, lz))
			local g = workspace:Raycast(Vector3.new(w.X, top, w.Z), Vector3.new(0, -(size.Y + 30), 0), rp)
			if g and isRoad(g.Instance) and workspace:Raycast(Vector3.new(w.X, top, w.Z), Vector3.new(0, -(top - g.Position.Y + 0.5), 0), onRp) then
				n += 1; y += g.Position.Y
				lo = Vector3.new(math.min(lo.X, lx), 0, math.min(lo.Z, lz)); hi = Vector3.new(math.max(hi.X, lx), 0, math.max(hi.Z, lz))
			end
		end
	end
	if n < 2 then return end
	local mid = (lo + hi) / 2
	local c = flatCF:PointToWorldSpace(mid)
	enqueue({ Key = m, Name = string.format("rubble at (%.0f, %.0f)", c.X, c.Z), CF = flatCF.Rotation + Vector3.new(c.X, y / n, c.Z),
		HX = (hi.X - lo.X) / 2 + 1.5, HZ = (hi.Z - lo.Z) / 2 + 1.5, Alive = function() return m.Parent ~= nil end })
	m.Destroying:Once(function() removeBlock(m) end)
	m.AncestryChanged:Connect(function() if not m:IsDescendantOf(workspace) then removeBlock(m) end end)
end

-- ---------- the craters as they come and go ----------
G.OnCrater(function(rec, gone)
	if gone then
		local i = table.find(covers, rec); if i then table.remove(covers, i) end
		i = table.find(bigs, rec); if i then table.remove(bigs, i) end
		for _, tab in claims do tab[rec] = nil end
		removeBlock(rec)
		removeBowl(rec)
		return
	end
	local roadJob = false
	-- (a new hole cut into a bowl changes its floor: that bowl's seats are worked out again)
	for _, b in bigs do
		local dx, dz = b.X - rec.X, b.Z - rec.Z
		if dx * dx + dz * dz < (b.R + rec.R) ^ 2 then seats[b] = nil end
	end
	if rec.R >= U.COVER_R then
		table.insert(covers, rec)
		if #covers > U.COVER_MAX then local old = table.remove(covers, 1); for _, tab in claims do tab[old] = nil end end
	end
	if U.Big(rec) then
		table.insert(bigs, rec)
		if #bigs > U.HD_MAX then table.remove(bigs, 1) end
		if craterOnRoad(rec) then
			roadJob = true
			local h = rec.R * 1.0
			enqueue({ Key = rec, Name = string.format("bomb crater at (%.0f, %.0f)", rec.X, rec.Z), CF = CFrame.new(rec.X, rec.Y, rec.Z), HX = h, HZ = h,
				Alive = function() return rec.M.Parent ~= nil end })
		end
	end
	-- (a bowl that costs to cross; a road block's own job adds one only if the block is refused)
	if not roadJob then addBowl(rec) end
end)

-- Studio testing only: Kit.Folder.CraterTest:Invoke(action, ...)
--   ("Stats")  road blocks placed / refused, route checks, the last log lines, live blocks
--   ("HullDown", x, z, r)  free hull-down spots near (x, z)
--   ("Seats", x, z, r)  each bomb crater near (x, z) against the reference hull and each of our tanks (SeatOK)
--   ("Holes", x, z, r, side)  free shell-hole slots near (x, z)
--   ("Rubble", path)  run AddRubble on a model (its full name under workspace)
--   ("Route", ax, az, bx, bz, y)  TankNav.Route from a to b with the units' own block test (Blocked = SegmentBlocked):
--       its waypoints, whether any leg enters a live block, and the bowls its legs cross (y: ground height, default 4.2)
--   ("Bowls")  the live CraterBowl boxes
if game:GetService("RunService"):IsStudio() then
	local bf = Instance.new("BindableFunction"); bf.Name = "CraterTest"; bf.Parent = Kit.Folder
	bf.OnInvoke = function(action, a, b, c, d, e)
		if action == "Stats" then
			local t = {}
			for _, bl in blockList do table.insert(t, string.format("%s (%.1f x %.1f)", bl.Name, bl.HX * 2, bl.HZ * 2)) end
			return string.format("placed %d refused %d checks %d covers %d bigs %d\nlog: %s\nlive: %s", U.Stats.Placed, U.Stats.Refused, U.Stats.Checks, #covers, #bigs,
				table.concat(U.Stats.Log, " | "), table.concat(t, ", "))
		elseif action == "HullDown" then
			local t = {}
			for _, s in U.HullDown(Vector3.new(a, 0, b), c or 60) do table.insert(t, string.format("(%.1f,%.2f,%.1f) R %.2f D %.2f", s.Pos.X, s.Pos.Y, s.Pos.Z, s.Rec.R, s.Rec.D)) end
			return table.concat(t, "\n")
		elseif action == "Seats" then
			-- every bomb crater near (x, z) against each live tank's hull: pitch range, gun clearance, muzzle, hidden
			Battle = Battle or require(script.Parent.Battle)
			local t = {}
			for _, rec in bigs do
				if (Vector3.new(rec.X - a, 0, rec.Z - b)).Magnitude < (c or 60) then
					local list = { { "ref", U.REF_HULL } }
					for u in Battle.Tanks do if not u.Destroyed and u.Side == "Allied" then table.insert(list, { u.Model.Name, U.HullOf(u) }) end end
					for _, e in list do
						if e[2] then
							local ok, park, r = U.SeatOK(rec, e[2])
							table.insert(t, string.format("(%.0f,%.0f) R %.2f D %.2f %s: hd %s park %s P %.1f..%.1f clr %.2f muz %.2f hid %.2f", rec.X, rec.Z, rec.R, rec.D,
								e[1], tostring(ok), tostring(park), math.deg(r[3]), math.deg(r[4]), r[5], r[6], r[7]))
						else
							table.insert(t, e[1] .. ": no seat (casemate / soft)")
						end
					end
				end
			end
			return table.concat(t, "\n")
		elseif action == "Holes" then
			local t = {}
			for _, s in U.ShellHoles(Vector3.new(a, 0, b), c or 40, Vector3.new(0, 0, -1), d or "Allied") do
				table.insert(t, string.format("(%.1f,%.2f,%.1f) cover %.2f R %.2f", s.Pos.X, s.Pos.Y, s.Pos.Z, s.CoverH, s.Rec.R))
			end
			return table.concat(t, "\n")
		elseif action == "Rubble" then
			local m = workspace
			for part in string.gmatch(a, "[^%.]+") do m = m and m:FindFirstChild(part) end
			if not m then return "no model" end
			U.AddRubble(m)
			return "queued"
		elseif action == "Route" then
			local rp = groundRp()
			local y = tonumber(e) or 4.2
			local from, to = Vector3.new(a, y, b), Vector3.new(c, y, d)
			local pts, partial = TankNav.Route(from, to, {
				Costs = G.RouteCosts({ TankNoGo = 40, TankRiver = math.huge, TankBlocked = 400 }),
				Open = function() return true end,
				Ground = function(p) return (G.Probe(p.X, p.Z, p.Y + 3, 12, rp)) end,
				Clear = function() return false end,
				Blocked = U.SegmentBlocked,
			})
			if not pts then return "no route" end
			local t, prev, hits, through = {}, from, 0, 0
			for _, p in pts do
				table.insert(t, string.format("(%.0f,%.0f)", p.X, p.Z))
				if U.RoadBlocked(prev, p) then hits += 1 end
				if U.BowlCrossed(prev, p) then through += 1 end
				prev = p
			end
			return string.format("partial %s, legs into a block %d, legs through a bowl %d: %s", tostring(partial), hits, through, table.concat(t, " "))
		elseif action == "Bowls" then
			local t = {}
			for _, o in bowlList do table.insert(t, string.format("(%.0f,%.0f) R %.2f D %.2f half %.1f%s", o.Rec.X, o.Rec.Z, o.Rec.R, o.Rec.D, o.HX, o.Map and " map" or "")) end
			return #bowlList .. " bowls: " .. table.concat(t, ", ")
		end
		return "Stats | HullDown x z r | Seats x z r | Holes x z r side | Rubble path"
	end
end
return U

--[=[
	Tactics - how the platoon's AI-driven tanks fight (AUTO Tactics, slice 1, owner 5 Dec 2026).
	See the vault notes [[AUTO Tactics Proposal]] (Build plan) and [[Real Tank Tactics]] for the sources.

	  Short halt to fire: every army stopped to shoot ("the gun is normally fired at the halt"; US FM 17-30; Soviet
	  crews stopped "exactly for two seconds"). A tank on the move with a visible target its gun can hurt, gun
	  nearly reloaded and nearly laid, stops for Doctrine.HaltTime, fires from the halt (0.22 deg spread instead of
	  ~1.4 deg at speed, and the gun can settle inside TankCombat's 0.8 deg firing tolerance), then drives on.
	  SquadServer.drive holds the throttle at 0 while Tactics.Halting(u) says so.

	  Shoot what you can kill, and focus fire: one extra term on TankCombat's target score (TC.Sense).
	    + up to 60 for a target this gun can hurt from here (Armor.AimPoints odds, best AP round, halted spread)
	    - 90 / - 40 for one it can't (facing / shooting at us, or not)
	    + 25 x Doctrine.Focus per platoon mate already on it (at most 3), + 15 to finish a damaged one,
	    - 30 for one already burning out. Clamped to +150: the Seregelyes rule (+220 on the gun that just hit
	    us) stays the strongest term.

	  Platoon tanks only (u.Squad). Enemy armour is unchanged in slice 1 (Doctrine.EnemyPenCheck).
	  SHIPPED OFF (owner, 5 Dec 2026): it did not raise kills yet. Workspace attribute TacticsOn = true
	  turns it on for tests; TacticsOff = true always wins (kill switch). Flip ENABLED when a later slice pays off.
	No RemoteEvents; server only.
]=]
local Battle = require(script.Parent.Battle)
local Armor = Battle.Armor
local Catalog = require(game.ReplicatedStorage.Squads.TankCatalog)
local Doctrine = require(script.Parent.Doctrine)
local T = {}

local HURT_MIN, HURT_NONE = 0.15, 0.08      -- kill odds per shot: worth halting / not worth a round
local LAY_START = math.rad(8)               -- the turret finishes laying while the hull brakes
local HALT_RANGE = 150
local HALT_CALL_GAP, FOCUS_CALL_GAP = 10, 15
local SLOT_CLEAR = 25                       -- no halt this close to the end of the drive: get there, then fight
local TAIL_GAP = 22                         -- about two tank lengths: a mate this close behind would run into us
local SWING_MAX = math.rad(35)              -- a casemate halts and swings only for a target this near its nose

local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function yawOf(v: Vector3) return math.atan2(-v.X, -v.Z) end
local function isVehicle(c) return c.Hum == nil and c.Pos ~= nil end
local function gone(c) return c.Dead or c.Destroyed or (c.Root == nil and c.Pos == nil) end

local ENABLED = false -- owner, 5 Dec 2026: shipped switched off
function T.Off()
	if workspace:GetAttribute("TacticsOff") == true then return true end
	return not (ENABLED or workspace:GetAttribute("TacticsOn") == true)
end

-- the gun's anti-tank rounds as fired (AP / APHE / HEAT, and APCR while any is left)
local function apGuns(u)
	local apcr = (u.APCRLeft or 0) > 0
	local c = u.TacGuns
	if c and c.Base == u.BaseGun and c.APCR == apcr then return c.List end
	local list = {}
	if u.BaseGun then
		for _, sh in { "APHE", "AP", "HEAT" } do
			if u.Shells and table.find(u.Shells, sh) then table.insert(list, Catalog.ShellGun(u.BaseGun, sh)) end
		end
		if apcr and u.Shells and table.find(u.Shells, "APCR") then table.insert(list, Catalog.ShellGun(u.BaseGun, "APCR")) end
	end
	if #list == 0 and (u.Gun or u.BaseGun) then table.insert(list, u.Gun or u.BaseGun) end
	u.TacGuns = { Base = u.BaseGun, APCR = apcr, List = list }
	return list
end

-- odds that one round from here, at the halt, hits and gets through (the gunner's own aim-point maths)
function T.HurtOdds(u, c, now)
	if not isVehicle(c) or (c.Spec and c.Spec.Soft) or not c.ArmourData or not u.Pos then return 1 end
	u.TacHurt = u.TacHurt or setmetatable({}, { __mode = "k" })
	local e = u.TacHurt[c]
	if e and now - e.T < 1 then return e.P end
	local from = u.Pos + Vector3.new(0, u.EyeH or 2.5, 0)
	local d = (c.Pos - u.Pos).Magnitude
	local spread = 0.22 * (u.AimMul or 1)
	local best = 0
	for _, g in apGuns(u) do
		local ok, pts = pcall(Armor.AimPoints, c, from, g, d, spread)
		if ok and pts[1] then best = math.max(best, math.min(1, pts[1].PHit * pts[1].PPen)) end
	end
	u.TacHurt[c] = { T = now, P = best }
	return best
end

-- the extra term on TC.Sense's vehicle score
function T.TargetBonus(u, c, now, mates)
	if T.Off() or not isVehicle(c) then return 0 end
	local D = Doctrine.For(u)
	local b = 0
	if not (c.Spec and c.Spec.Soft) then
		local odds = T.HurtOdds(u, c, now)
		if odds >= HURT_MIN then
			b += 60 * math.min(1, odds / 0.6)
		elseif odds < HURT_NONE then
			local facing = c.Target == u or (u.Pos and math.abs(wrap(yawOf(u.Pos - c.Pos) - (c.Yaw or 0))) < math.rad(45))
			b -= facing and 90 or 40
		end
	end
	local n = 0
	for _, o in mates or {} do
		if o ~= u and not o.Destroyed and o.Target == c then n += 1 end
	end
	b += 25 * (D.Focus or 1) * math.min(n, 3)
	local mh = c.MaxHealth or 0
	if mh > 0 and (c.Health or mh) < mh * 0.7 then b += 15 end
	if c.BurnUntil and now < c.BurnUntil then b -= 30 end
	return math.clamp(b, -120, 150)
end

-- three or more of the platoon on one enemy: one callout, so the player sees the platoon working together
local function focusCheck(sq, u, now)
	if not sq or now < (sq.TacFocusChk or 0) then return end
	sq.TacFocusChk = now + 1
	local cnt, by = {}, {}
	for _, o in sq.Units or {} do
		local t = o.Target
		if not o.Destroyed and t and isVehicle(t) and not gone(t) and o.Visible and o.Visible[t] then
			cnt[t] = (cnt[t] or 0) + 1; by[t] = by[t] or o
		end
	end
	for t, n in cnt do
		if n >= 3 and sq.TacFocusOn ~= t and now > (sq.TacFocusCall or 0) then
			sq.TacFocusCall = now + FOCUS_CALL_GAP; sq.TacFocusOn = t
			sq.TacFocusN = (sq.TacFocusN or 0) + 1
			local o = by[t]
			local D = Doctrine.For(o)
			Battle.Text(o.Pos + Vector3.new(0, 5.5, 0), string.format(D.FocusCall, (t.Spec and t.Spec.Name) or "enemy tank"), Color3.fromRGB(255, 205, 120))
			break
		end
	end
end

local function endHalt(u, now, fired)
	u.NextHalt = now + (fired and 1 or 4)
	u.HaltUntil = nil; u.HaltStart = nil; u.HaltLostT = nil
	if u.Model and u.Model:GetAttribute("Halt") then u.Model:SetAttribute("Halt", nil) end
end

-- (returns false and the reason, which TacticsDebug shows on the model as TacDbg)
local function canStart(u, now)
	if not u.Squad or u.Possessed then return false, "a not AI" end
	-- (slow advance halts too: the SPGs and tank destroyers AUTO sends in at walking pace were half the platoon
	--  in the Kursk test, firing on the move and rarely getting the gun inside the 0.8 deg tolerance)
	if u.State ~= "Moving" or u.Arrived or not u.Path then return false, "c not moving" end
	if u.InSafe or u.RescueTo or u.MakingWay or (u.ReverseUntil and now < u.ReverseUntil) or (u.ShockUntil and now < u.ShockUntil) then return false, "d busy" end
	if math.abs(u.Speed or 0) < 0.5 then return false, "e stopped" end
	if now < (u.NextHalt or 0) then return false, "f just halted" end
	local s = u.Target
	if not s or gone(s) then return false, "g no target" end
	if not (u.Visible and u.Visible[s]) then return false, "h target not visible" end
	if not (isVehicle(s) or s.Role == "AT") then return false, "i infantry" end
	local sp = isVehicle(s) and s.Pos or (s.Root and s.Root.Position)
	if not sp or (sp - u.Pos).Magnitude > HALT_RANGE then return false, "j too far" end
	if (u.CannonReady or 0) - now > 0.8 then return false, "k reloading" end
	if u.BaseGun and u.BaseGun.Indirect and u.BaseGun.Indirect.NoDirect then return false, "l rockets" end
	if not Battle.Crew.Has(u, "G") or not Battle.Modules.CanFire(u) then return false, "m no gunner/gun" end
	if not u.LayErrT or now - u.LayErrT > 0.3 or (u.LayErr or 9) > LAY_START then return false, "n not laid" end
	-- (a casemate whose target is off its few degrees of traverse halts too, and swings the hull round in
	--  SquadServer.drive - only for a target within SWING_MAX of the nose)
	if u.OutOfArc and not (u.Casemate and u.WantHullYaw and math.abs(wrap(u.WantHullYaw - (u.Yaw or 0))) < SWING_MAX) then return false, "o out of arc" end
	if u.FriendBlockSince then return false, "p friend in way" end
	if isVehicle(s) and T.HurtOdds(u, s, now) < HURT_MIN then return false, "q can't hurt it" end
	-- (Critic, 5 Dec: guard rails)
	-- under fire from a gun we can't answer: keep moving, a standing tank is the easier shot
	for c in u.Visible do
		if c ~= s and c.Target == u and isVehicle(c) and not gone(c) and not (c.Spec and c.Spec.Soft) and T.HurtOdds(u, c, now) < HURT_NONE then
			return false, "r under fire, can't answer"
		end
	end
	-- nearly at the slot: drive the last few studs, the halt there comes free
	if u.Final and Vector3.new(u.Final.X - u.Pos.X, 0, u.Final.Z - u.Pos.Z).Magnitude < SLOT_CLEAR then return false, "s near the slot" end
	-- a moving mate right behind: stopping would block the column (the camp gate, a lane)
	local yaw = u.Yaw or 0
	local fwd = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	for _, o in u.Squad.Units or {} do
		if o ~= u and not o.Destroyed and o.Pos and not o.HaltUntil and math.abs(o.Speed or 0) > 1 then
			local rel = Vector3.new(o.Pos.X - u.Pos.X, 0, o.Pos.Z - u.Pos.Z)
			if rel.Magnitude < TAIL_GAP and rel:Dot(fwd) < 0 then return false, "t mate close behind" end
		end
	end
	return true, "z ok"
end

-- (TacticsDebug only: roughly why TankCombat's gun isn't firing right now, as TacFire on the model)
local function fireGate(u, now)
	local s = u.Target
	if u.InSafe then return "0 in camp" end
	if not s or gone(s) then return "1 no target" end
	if not (u.Visible and u.Visible[s]) then return "2 not visible" end
	if (u.CannonReady or 0) > now then return "3 reloading" end
	if u.OutOfArc then return "4 out of arc" end
	if u.FriendBlockSince then return "5 friend in way" end
	if u.MuzLOSOK == false then return "6 muzzle blocked" end
	if not Battle.Crew.Has(u, "G") or not Battle.Modules.CanFire(u) then return "7 no gunner/gun" end
	if (u.LayErr or 9) > math.rad(0.8) then return math.abs(u.Speed or 0) > 0.6 and "8 laying, moving" or "8 laying, halted" end
	return "9 laid and loaded"
end

-- called by SquadServer.drive every frame: true while the tank should hold its throttle at 0
function T.Halting(u, now, dt)
	if u.Squad and not u.Destroyed and not T.Off() then focusCheck(u.Squad, u, now) end
	if workspace:GetAttribute("TacticsDebug") and u.Model and not u.Destroyed and now > (u.TacFireT or 0) then
		u.TacFireT = now + 0.25
		u.Model:SetAttribute("TacFire", fireGate(u, now))
	end
	if u.HaltUntil then
		local s = u.Target
		local fired = u.LastShotAt ~= nil and u.LastShotAt >= (u.HaltStart or now)
		if s and not gone(s) and u.Visible and u.Visible[s] then u.HaltLostT = nil else u.HaltLostT = u.HaltLostT or now end
		if T.Off() or u.Possessed or u.Destroyed or u.Arrived or u.State ~= "Moving"
			or now >= u.HaltUntil or (fired and now > u.LastShotAt + 0.5)
			or (u.HaltLostT and now - u.HaltLostT > 0.6)
			or (u.ReverseUntil and now < u.ReverseUntil) or u.RescueTo or u.MakingWay then
			if fired then u.TacHalts = (u.TacHalts or 0) + 1 end
			endHalt(u, now, fired)
			return false
		end
		return true
	end
	if T.Off() then return false end
	local ok, why = canStart(u, now)
	if workspace:GetAttribute("TacticsDebug") and u.Model and now > (u.TacDbgT or 0) then
		u.TacDbgT = now + 0.25
		local s = u.Target
		u.Model:SetAttribute("TacDbg", string.format("%s|odds=%.2f|lay=%.1f", why, (s and s.Pos and isVehicle(s)) and T.HurtOdds(u, s, now) or -1, math.deg(u.LayErr or 0)))
	end
	if not ok then return false end
	local D = Doctrine.For(u)
	u.HaltStart = now
	-- (+1 s to brake; a casemate swinging its hull onto the target gets 2 s more)
	u.HaltUntil = now + (D.HaltTime or 2.5) + 1 + ((u.Casemate and u.OutOfArc) and 2 or 0)
	u.HaltLostT = nil
	if u.Model then u.Model:SetAttribute("Halt", true) end
	local sq = u.Squad
	if sq and now > (sq.TacHaltCall or 0) then
		sq.TacHaltCall = now + HALT_CALL_GAP
		Battle.Text(u.Pos + Vector3.new(0, 5, 0), string.format(D.HaltCall, u.Short or "Tank", u.Index or 0), Color3.fromRGB(200, 230, 255))
	end
	return true
end

return T

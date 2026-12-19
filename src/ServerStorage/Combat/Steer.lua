-- Steer: tracked-vehicle turning WITHOUT neutral steering.
-- A hull can only change heading while it is rolling: yaw rate = |speed| / turning radius.
-- Sharp turns are taken as a forward arc at creep speed; a point inside the turning circle
-- (or close behind) is reached with a reversing swing, like a three-point turn.
local S = {}
S.R_MIN = 2.6        -- tightest turning radius, studs: swinging round one braked track (a clutch/brake pivot), never a spin on the spot
S.CREEP = 2.4        -- speed held while swinging round a sharp corner
local TAU = math.pi * 2
local function wrap(a) return (a + math.pi) % TAU - math.pi end
S.wrap = wrap
local Nav = require(script.Parent:WaitForChild("TankNav"))   -- (NavProbe counters only)

-- Backing off from a threat (pathfinding Phase 0, P3): face = the heading that points the nose at the threat, nil
-- for an ordinary move. Set by whoever gives the move (EnemyArmor's smoke retreat and flank relocation, AutoHold's
-- pull-back); every new move clears it. NavProbe counts how often the hull still swings round (BackOffTurnRound)
-- and the seconds it shows its side or rear (BackOffRearSec) while it drives there.
function S.SetBack(u, face: number?)
	u.RevFace = face; u.BackLeg = nil; u.RevTurned = nil; u.RevSrc = nil
	if face then
		u.RevOff0 = math.abs(wrap((u.Yaw or 0) - face))
		Nav.Count("BackOffs")
	end
end

-- heading change allowed this frame for a hull moving at `speed`
function S.Turn(err, speed, maxRate, dt)
	local rate = math.min(maxRate, math.abs(speed) / S.R_MIN)
	return math.clamp(err, -rate * dt, rate * dt)
end

-- Heading toward a point `dist` away at heading error `err`.
-- Returns "rev" (back up while swinging), "arrive" (close enough to the last point), "fwd", or "back" with a
-- second value (see below).
-- Reverse legs (pathfinding Phase 0, P3, 12 Dec 2026): while backing off (u.RevFace, Steer.SetBack), a leg that
-- runs away from the threat - within 105 degrees of straight back, 125 once it is reversing - is driven tail
-- first, the nose staying on the threat. Approach then returns "back" and the TAIL's heading error; the caller
-- turns by that error and reverses at S.BackSpeed. (Before, only a point under 12 studs behind was reversed to:
-- the 16-stud smoke retreat turned the hull round at creep speed, side and rear to the shooter.)
local BACK_IN, BACK_OUT = math.rad(105), math.rad(125)
function S.Approach(u, err, dist, isLast, remain)
	if u.RevFace then
		local off = math.abs(wrap(u.Yaw + err - u.RevFace - math.pi))   -- the leg against straight away from the threat
		if off < (u.BackLeg and BACK_OUT or BACK_IN) then
			u.BackLeg = true; u.SteerRev = nil
			local terr = wrap(err + math.pi)
			if isLast and remain < (u.ArriveR or 2.4) and math.abs(terr) > math.rad(50) then return "arrive", terr end
			return "back", terr
		end
		u.BackLeg = nil
	end
	local a = math.abs(err)
	local circle = 2 * S.R_MIN * math.sin(math.min(a, math.pi / 2))   -- forward arcs can't reach points closer than this
	-- (u.ArriveR: a tighter stop for a crater seat, set by SquadServer / EnemyArmor - CraterUse G3 seats)
	if isLast and remain < (u.ArriveR or 2.4) and a > math.rad(50) then u.SteerRev = nil; return "arrive" end
	local now = os.clock()
	if u.SteerRev then
		local done = a < math.rad(38) or (a < math.rad(110) and dist > circle + 2.5) or now > u.SteerRev
		if done then u.SteerRev = nil; u.NoRevUntil = now + 1.5 else return "rev" end
	elseif now > (u.NoRevUntil or 0) and a > math.rad(25) and (dist < circle + 0.4 or (a > math.rad(125) and (dist < 12 or now < (u.RevAnyUntil or 0)))) then
		-- (u.RevAnyUntil: the stuck watchdog's 3rd try, Combat.Unstick - a point behind is reversed to at any distance)
		u.SteerRev = now + 4          -- give up on a swing that takes longer than this
		return "rev"
	end
	return "fwd"
end

-- Speed on a reverse leg (negative): the reverse gear, 0.32 of top speed as the player's own (SquadServer's
-- driven tank), braking into the last point, never under creep while the tail is still swinging onto the leg.
S.REV_GEAR = 0.32
function S.BackSpeed(err, remain, top, brake)
	local f = math.clamp(1 - math.abs(err) / math.rad(75), 0.1, 1)
	local v = math.min(top * S.REV_GEAR * f, math.sqrt(2 * brake * math.max(remain - 0.4, 0)))
	if math.abs(err) > math.rad(8) then v = math.max(v, math.min(S.CREEP, top)) end
	return -v
end

-- Parked, but the hull has to come round (casemate gun, angling the armour): shunt back and
-- forth a little while turning. Returns a speed to hold, or nil when the heading is good.
function S.Shuffle(u, want, now)
	local a = math.abs(wrap(want - u.Yaw))
	if a < (u.Shuffling and math.rad(3) or math.rad(12)) then
		-- (NavProbe, pathfinding Phase 1: how long each shuffle on the spot took; the bar is a median under 1 s)
		if u.Shuffling and u.Shuffling.T0 then
			local s = now - u.Shuffling.T0
			local k = (u.Side == "Axis" and "E" or u.Convoy and "S" or "P")
			Nav.Count(k .. "_ShuffleN"); Nav.Count(k .. "_ShuffleSec", s); if s > 1 then Nav.Count(k .. "_ShuffleOver1s") end
		end
		u.Shuffling = nil; return nil
	end
	local sh = u.Shuffling
	if not sh then sh = { Dir = 1, Until = now + 1.2, T0 = now }; u.Shuffling = sh end
	if now > sh.Until then sh.Dir = -sh.Dir; sh.Until = now + 1.2 end
	return sh.Dir * S.CREEP
end
-- Wedged: the tank asked to roll but went nowhere (nose against a wall/berm) while it still needs
-- to turn. Without a pivot it has to back off on the opposite gear while swinging, then try again.
-- Call once per frame while following a path, with the current heading error.
function S.Track(u, dt, err)
	local now = os.clock()
	local lv = u.SteerLastVt or 0
	if u.SteerLastPos and math.abs(lv) > 0.8 then
		local moved = Vector3.new(u.Pos.X - u.SteerLastPos.X, 0, u.Pos.Z - u.SteerLastPos.Z).Magnitude
		if moved < math.abs(lv) * dt * 0.15 then u.SteerBlockT = (u.SteerBlockT or 0) + dt else u.SteerBlockT = 0 end
	else
		u.SteerBlockT = 0
	end
	if (u.SteerBlockT or 0) > 0.6 and math.abs(err) > math.rad(12) then
		u.SteerBlockT = 0
		u.SteerRev = nil
		-- repeated wedging (boxed in by its own platoon in a tight parking spot): after two shunts,
		-- let it slip past friendly hulls; after three, past the obstacle too, as the old unstick logic does
		u.SteerTries = (now - (u.SteerTryT or 0) < 6) and (u.SteerTries or 0) + 1 or 1
		u.SteerTryT = now
		if u.SteerTries >= 3 then
			u.SqueezeUntil = now + 2.5; u.GhostUntil = now + 2.5; u.SteerTries = 0; u.SteerForce = nil
			Nav.Count("WedgeGhost"); Nav.Count((u.Side == "Axis" and "E" or u.Convoy and "S" or "P") .. "_WedgeGhost")
			return
		elseif u.SteerTries >= 2 then
			u.SqueezeUntil = now + 2.5
		end
		u.SteerForce = { Until = now + 1.6, Dir = lv > 0 and -1 or 1 }
		Nav.Count("Wedge"); Nav.Count((u.Side == "Axis" and "E" or u.Convoy and "S" or "P") .. "_Wedge")
	end
	if u.RevFace then
		local off = math.abs(wrap(u.Yaw - u.RevFace))
		if off > math.rad(90) then Nav.Count("BackOffRearSec", dt); if u.RevSrc then Nav.Count(u.RevSrc .. "RearSec", dt) end end
		-- (swung more than 45 degrees further off the threat than it started, and past 120: it turned round)
		if not u.RevTurned and off > math.rad(120) and off > (u.RevOff0 or 0) + math.rad(45) then u.RevTurned = true; Nav.Count("BackOffTurnRound"); if u.RevSrc then Nav.Count(u.RevSrc .. "TurnRound") end end
	end
	u.SteerLastPos = u.Pos
end
-- gear forced by S.Track (-1 back, 1 forward), or nil
function S.Forced(u)
	local f = u.SteerForce
	if f and os.clock() < f.Until then return f.Dir end
	u.SteerForce = nil
	return nil
end
return S

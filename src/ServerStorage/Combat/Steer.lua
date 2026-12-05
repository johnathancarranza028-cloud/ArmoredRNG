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

-- heading change allowed this frame for a hull moving at `speed`
function S.Turn(err, speed, maxRate, dt)
	local rate = math.min(maxRate, math.abs(speed) / S.R_MIN)
	return math.clamp(err, -rate * dt, rate * dt)
end

-- Heading toward a point `dist` away at heading error `err`.
-- Returns "rev" (back up while swinging), "arrive" (close enough to the last point), or "fwd".
function S.Approach(u, err, dist, isLast, remain)
	local a = math.abs(err)
	local circle = 2 * S.R_MIN * math.sin(math.min(a, math.pi / 2))   -- forward arcs can't reach points closer than this
	if isLast and remain < 2.4 and a > math.rad(50) then u.SteerRev = nil; return "arrive" end
	local now = os.clock()
	if u.SteerRev then
		local done = a < math.rad(38) or (a < math.rad(110) and dist > circle + 2.5) or now > u.SteerRev
		if done then u.SteerRev = nil; u.NoRevUntil = now + 1.5 else return "rev" end
	elseif now > (u.NoRevUntil or 0) and a > math.rad(25) and (dist < circle + 0.4 or (a > math.rad(125) and dist < 12)) then
		u.SteerRev = now + 4          -- give up on a swing that takes longer than this
		return "rev"
	end
	return "fwd"
end

-- Parked, but the hull has to come round (casemate gun, angling the armour): shunt back and
-- forth a little while turning. Returns a speed to hold, or nil when the heading is good.
function S.Shuffle(u, want, now)
	local a = math.abs(wrap(want - u.Yaw))
	if a < (u.Shuffling and math.rad(3) or math.rad(12)) then u.Shuffling = nil; return nil end
	local sh = u.Shuffling
	if not sh then sh = { Dir = 1, Until = now + 1.2 }; u.Shuffling = sh end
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
			return
		elseif u.SteerTries >= 2 then
			u.SqueezeUntil = now + 2.5
		end
		u.SteerForce = { Until = now + 1.6, Dir = lv > 0 and -1 or 1 }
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

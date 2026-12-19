--[[
	HullRide — how a tank's hull rides on its suspension, for every tracked vehicle in a battle (SquadServer, EnemyArmor)
	and on the suspension test course:
	  • the hull rests on its two tracks: the ground is felt under the front and back of each track, and the road
	    wheels swallow a bump up to their own travel before the hull has to rise (so a rock under one wheel moves
	    the wheel, not the tank; a log under the whole track lifts it)
	  • it pitches over crests and ditches and rolls on side slopes and one-sided bumps
	  • it sits back on its springs pulling away and dips its nose braking
	  • all of it sprung, with the stiffness and damping of the vehicle's real suspension (the template's "Susp"
	    attribute - TankFX uses the same names for the road wheels): a T-34 on Christie springs bobs and pitches,
	    a Panzer IV on leaf springs barely moves, a Tiger glides
	Step(u, dt, ground, look, speed) -> lift (studs, add to the hull's height), pitch, roll (radians, nose up / right up)
	  u       the unit table (keeps its ride state in u.Ride; u.Model, u.Pos are read)
	  ground  function(x, z, nearY) -> Vector3? (the caller's own ground probe and filter)
	  look    the hull's flat forward vector
	  speed   signed forward speed (studs/s)
  u.RideDip (optional, set by the session's Ground) function(x, z, y) -> small-crater profile (studs), crater R:
          the track jolt below (owner, 12 Dec 2026)
]]
local R = {}

-- K / C   the hull's pitch-and-roll spring and damping
-- Give    how much of a bump the road wheels take up before the hull rises (their upward travel)
-- Squat   how far it sits back pulling away / dives braking
-- (Give = the road wheels' upward travel to scale, as TankFX: WW2 suspensions had little - a bump much bigger
--  than a stone lifts and pitches the whole hull; the short, stiff ones - leaf, VVSS, coil - pitch the hardest)
-- (damped close to critical: a 25-ton hull on its springs settles after a bump in about one rock, it doesn't
--  bounce up and down on them like a toy - the lightly damped values had every tank pogoing over bumps)
R.HULL = {
	Christie = { K = 80, C = 14, Give = 0.19, Squat = 1.5 },
	Interleaved = { K = 115, C = 18, Give = 0.30, Squat = 0.9 },
	Torsion = { K = 115, C = 17, Give = 0.17, Squat = 1.1 },
	HVSS = { K = 125, C = 18.5, Give = 0.12, Squat = 1.0 },
	VVSS = { K = 150, C = 20, Give = 0.09, Squat = 0.9 },
	Leaf = { K = 170, C = 21.5, Give = 0.08, Squat = 0.7 },
	Bellcrank = { K = 130, C = 19, Give = 0.10, Squat = 1.0 },
	Coil = { K = 160, C = 21, Give = 0.08, Squat = 0.8 },
	Wheels = { K = 140, C = 19, Give = 0.2, Squat = 0.8 },     -- (trucks, armoured cars)
}
local SAMPLE_HZ = 15            -- the ground is probed this often (the springs run every step)
R.CLIMB = 6                     -- studs/s: how fast the bump stops can lift the hull onto something
R.G = 40                        -- gravity on the hull, studs/s² (9.8 m/s² at the game's scale)

--[[ the hull as a body on its four spring corners (front/back of each track), under gravity:
  • a spring can only PUSH the hull up off the ground - nothing pulls it down onto the ground but its own weight
    (the old target-chasing springs dragged the hull back to a "rest" height, which pulled it down hard after a
    bump and then threw it up again: the bounce)
  • each corner's spring is preloaded with the hull's weight, so on flat ground it sits exactly at ride height;
    when the ground falls away the springs extend by their droop, then the wheels leave the ground and the hull
    just falls - never faster than gravity - and lands on its springs, damped
  b       state {Y, VY, P, VP, Ro, VR} (Y = height offset, P = nose up, Ro = + side up)
  corners { {g, a, s}, ... } ground height under each corner, its along offset (+ front) and side offset
  d, w    the half spacing front-back and side-side (sets the hull's inertia so pitch and roll keep the
          vehicle's own spring rates) ]]
function R.Body(b, dt, S, pts, _, _, squat)
	-- pts: every point the tracks rest on (the road wheels): { ground, along, side }
	local G = R.G
	local n = #pts
	local Kh = S.K * 1.6
	local kc = Kh / n
	local cc = S.C * 1.4 / n * 1.15
	local sag = G / Kh
	local a2, s2, gm = 0, 0, 0
	for _, c in pts do a2 += c[2] * c[2]; s2 += c[3] * c[3]; gm += c[1] end
	gm /= n
	local Ip = kc * math.max(a2, 1e-3) / S.K
	local Ir = kc * math.max(s2, 1e-3) / (S.K * 1.2)
	local left = dt
	while left > 1e-5 do
		local h = math.min(left, 1 / 240); left -= h
		local fy, tp, tr, touch = 0, 0, 0, false
		for _, c in pts do
			local a, s = c[2], c[3]
			local x = c[1] - (b.Y + a * b.P + s * b.Ro) + sag
			if x > 0 then
				local f = kc * x - cc * (b.VY + a * b.VP + s * b.VR)
				if f > 0 then
					fy += f; tp += f * a; tr += f * s; touch = true
				end
			end
		end
		b.VY += (fy - G) * h
		b.VP += (tp / Ip + (touch and squat * S.K or 0)) * h
		b.VR += (tr / Ir) * h
		b.Y += b.VY * h
		b.P += b.VP * h
		b.Ro += b.VR * h
	end
	-- the bump stops: a road wheel can rise only its own travel (Give) above ride height; past that the hull
	-- itself is lifted at once - a log or a rubble heap under one end tips the hull up onto it, the track never
	-- runs through it
	-- (the hull is lifted no faster than a road wheel climbs the edge it's met - about a wheel's height in a
	--  tenth of a second - so a log edge passing under a wheel is a quick heave, not a jump; only a deep
	--  overlap is pushed out at once)
	local STOP = S.Give + 0.04
	local rise = R.CLIMB * dt
	for _ = 1, 4 do
		local worst, wc = 0, nil
		for _, c in pts do
			local pen = c[1] - (b.Y + c[2] * b.P + c[3] * b.Ro) - STOP
			if pen > worst then worst, wc = pen, c end
		end
		if not wc then break end
		worst = math.max(math.min(worst, rise), worst - 0.15)
		rise = math.max(0, rise - worst)
		if worst <= 1e-4 then break end
		-- (lift that point: part by raising the hull, part by tipping it about the far side)
		local ka = math.abs(wc[2]) > 0.05 and 0.3 or 0
		local ks = math.abs(wc[3]) > 0.05 and 0.2 or 0
		b.Y += worst * (1 - ka - ks)
		if ka > 0 then b.P += worst * ka / wc[2] end
		if ks > 0 then b.Ro += worst * ks / wc[3] end
		b.VY = math.max(b.VY, 0)
		if wc[2] * b.VP < 0 then b.VP = 0 end
		if wc[3] * b.VR < 0 then b.VR = 0 end
	end
	if b.Y < gm - 0.3 then b.Y = gm - 0.3; b.VY = math.max(b.VY, 0) end
	if math.abs(b.P) > 0.45 then b.P = math.clamp(b.P, -0.45, 0.45); b.VP = 0 end
	if math.abs(b.Ro) > 0.35 then b.Ro = math.clamp(b.Ro, -0.35, 0.35); b.VR = 0 end
	return b
end

-- the footprint: each track's centre line and how much of it is on the ground, from the model's Track boxes
-- (never the whole model - a long gun would stretch the tank)
function R.Footprint(m, root)
	local halfW, len
	if m and root then
		for _, t in m:GetChildren() do
			if t.Name == "Track" and t:IsA("BasePart") then
				local c = root.CFrame:PointToObjectSpace(t.Position)
				halfW = math.max(halfW or 0, math.abs(c.X))
				len = math.max(len or 0, t.Size.Z * 0.82)
			end
		end
	end
	if not (halfW and len and halfW > 0.3 and len > 1) then
		local ext = m and m:GetExtentsSize() or Vector3.new(4.5, 4, 9)
		halfW = ext.X * 0.36
		len = math.min(ext.Z, ext.X * 2.2) * 0.8
	end
	return halfW, len
end

local function init(u)
	local m = u.Model
	local root = m and (m:FindFirstChild("Root") or m.PrimaryPart)
	local halfW, len = R.Footprint(m, root)
	local kind = m and m:GetAttribute("Susp")
	if not kind and ((u.Spec and u.Spec.Soft) or (m and m:GetAttribute("Soft"))) then kind = "Wheels" end
	local rd = { HalfW = halfW, Len = len, S = R.HULL[kind or ""] or R.HULL.Torsion,
		Y = nil, VY = 0, P = 0, VP = 0, Ro = 0, VR = 0, Acc = 0, LastV = 0, NextSample = 0,
		WantY = nil, WantP = 0, WantR = 0 }
	u.Ride = rd
	return rd
end

-- one track: the ground under its road wheels, front to back
local ALONG = { 0.5, 0.25, 0, -0.25, -0.5 }
local function side(rd, ground, c, look, right, sx, y0, out)
	for _, f in ALONG do
		local p = c + right * (sx * rd.HalfW) + look * (f * rd.Len)
		local g = ground(p.X, p.Z, y0)
		-- (nothing there - an edge, a hole: the centre's height; and only as far as a tank can climb or drop -
		--  a rubble heap under one track tilts the whole hull up onto it)
		table.insert(out, { (g and math.clamp(g.Y, y0 - 2.2, y0 + 2.2) or y0) - y0, f * rd.Len, sx * rd.HalfW })
	end
end

local jolt     -- (the small-crater track jolt, below)
function R.Step(u, dt, ground, look, speed)
	local rd = u.Ride or init(u)
	if dt <= 0 then return (rd.Y or 0) + (rd.JY or 0), rd.P + (rd.JY and rd.JP or 0), rd.Ro + (rd.JY and rd.JR or 0) end
	local S = rd.S
	local y0 = u.Pos.Y
	-- (moved a long way at once - a respawn, a teleport: start over on the new ground)
	if rd.LastPos and (u.Pos - rd.LastPos).Magnitude > 8 then rd.Y = nil; rd.WantY = nil; rd.VY, rd.VP, rd.VR = 0, 0, 0 end
	rd.LastPos = u.Pos
	look = Vector3.new(look.X, 0, look.Z)
	look = look.Magnitude > 1e-3 and look.Unit or Vector3.new(0, 0, -1)
	local right = look:Cross(Vector3.yAxis)
	local now = os.clock()
	if now >= rd.NextSample or not rd.WantY then
		rd.NextSample = now + 1 / SAMPLE_HZ
		local c = Vector3.new(u.Pos.X, y0, u.Pos.Z)
		local pts = {}
		side(rd, ground, c, look, right, -1, y0, pts)
		side(rd, ground, c, look, right, 1, y0, pts)
		rd.Samp = pts
		if not rd.WantY then
			rd.Want = {}
			for i, q in pts do rd.Want[i] = { q[1], q[2], q[3] } end
			rd.WantY = 0
		end
	end
	-- (the ground is felt 15 times a second: eased between samples, so the springs aren't kicked by a step
	--  every sample - that stepping was a jitter on top of every bump)
	local ease = math.min(1, dt * 12)
	local sum = 0
	for i, q in rd.Samp do
		local w = rd.Want[i]
		w[1] += (q[1] - w[1]) * ease; w[2], w[3] = q[2], q[3]
		sum += w[1]
	end
	rd.WantY = sum / #rd.Samp
	-- forward acceleration, smoothed (+ = gaining speed forward)
	rd.Acc += ((math.clamp((speed - rd.LastV) / dt, -25, 25)) - rd.Acc) * math.min(1, dt * 8)
	rd.LastV = speed
	local squat = math.clamp(rd.Acc * 0.0075 * S.Squat, -0.07, 0.07)
	-- the hull on its road wheels, under gravity (sub-stepped inside Body)
	if not rd.Y then
		local fr, bk, rt, lt = 0, 0, 0, 0
		for _, q in rd.Want do
			if q[2] > 0 then fr += q[1] elseif q[2] < 0 then bk += q[1] end
			if q[3] > 0 then rt += q[1] else lt += q[1] end
		end
		rd.Y = rd.WantY
		rd.P = math.atan2((fr - bk) / 4, rd.Len * 0.375)
		rd.Ro = math.atan2((rt - lt) / 5, rd.HalfW * 2)
	end
	R.Body(rd, math.min(dt, 0.1), S, rd.Want, nil, nil, squat)
	local jy, jp, jr = jolt(u, rd, dt, look, right)
	return math.clamp(rd.Y + jy, -2, 2.5), rd.P + jp, rd.Ro + jr
end

-- after a teleport / respawn: settle straight onto the new ground, no spring-in
function R.Reset(u) u.Ride = nil end

--[[ the track jolt: small shell holes (owner, 12 Dec 2026: "a small nose-down tilt and bump as a track rolls
  through a small crater, so the player sees and feels it"; the x0.4 crawl stays for 150 mm and up, in Ground).
  A 75-150 mm hole is narrower than the track gauge and shorter than the track's ground contact, so the body above
  bridges it on its other road wheels and the hull hardly moves. What a crew felt is the end wheels: the leading
  road wheel drops into the hole on its arm and the track sags after it (the nose dips), the track climbs the
  far wall and the lip (a bump), the hole passes under the middle (bridged), then the rear wheel drops (the tail
  sinks: nose up) and climbs out (a last kick). Modelled as the front and rear road wheel of each track over the
  small-crater profile only (u.RideDip, Ground.SmallDip: bomb craters keep the plain ride), each drop limited to
  what a wheel and a sagging track can follow into a hole that size, the four points' plane as the target, on a
  stiff, part-damped spring (one small overshoot: weight and follow-through, no wobble). Added on top of Body.
  Measured in Play (Moscow, frozen snow, IS-1 at 7 studs/s, one track through the middle, jolt and body together):
  75 mm nose -1.5..+1.1 deg, 105 mm -2.7..+2.1, 150 mm -3.5 on the way in, +3.7 as the tail drops, a small lip
  kick each way; roll scaled to 0.6 of the plane after that run (it reached 6 deg on the 150 mm). ]]
R.JOLT = {
	Drop = 0.5,       -- the most a road wheel and its track sag into a hole (studs; a 150 mm hole and up)
	DropR = 1.8,      -- ...reached at this crater R; a narrower hole takes a wheel less far (down to 40%)
	Lip = 0.3,        -- the most a lip lifts a wheel past the body's own ride (the body feels the rest)
	At = 0.42,        -- the front / rear road wheel, in track lengths from the centre
	K = 170, C = 15,  -- the spring (about 2 Hz, damping 0.58 of critical)
	Roll = 0.6,       -- (a hull on four corners with one dropped mostly rests on the other three: less roll than
	                  --  the four points' plane; Play on Moscow, 12 Dec 2026: the full plane rolled 6 deg on a 150 mm)
}
function jolt(u, rd, dt, look, right)
	local fn, J = u.RideDip, R.JOLT
	local lf, lb, rf, rb = 0, 0, 0, 0
	if fn then
		local c, y = u.Pos, u.Pos.Y
		local function wheel(sx, f)
			local p = c + right * (sx * rd.HalfW) + look * (f * rd.Len)
			local h, cr = fn(p.X, p.Z, y)
			if h == 0 then return 0 end
			return math.clamp(h, -J.Drop * math.clamp(cr / J.DropR, 0.4, 1), J.Lip)
		end
		lf, lb = wheel(-1, J.At), wheel(-1, -J.At)
		rf, rb = wheel(1, J.At), wheel(1, -J.At)
	end
	local still = lf == 0 and lb == 0 and rf == 0 and rb == 0
	if still and not rd.JY then return 0, 0, 0 end
	-- the plane through the four wheels: heave, nose up, right side up
	local tY = (lf + lb + rf + rb) / 4
	local tP = ((lf + rf) - (lb + rb)) / 2 / math.max(2 * J.At * rd.Len, 1)
	local tR = ((rf + rb) - (lf + lb)) / 2 / math.max(2 * rd.HalfW, 1) * J.Roll
	if not rd.JY then rd.JY, rd.JVY, rd.JP, rd.JVP, rd.JR, rd.JVR = 0, 0, 0, 0, 0, 0 end
	local left = math.min(dt, 0.1)
	while left > 1e-5 do
		local h = math.min(left, 1 / 120); left -= h
		rd.JVY += ((tY - rd.JY) * J.K - rd.JVY * J.C) * h; rd.JY += rd.JVY * h
		rd.JVP += ((tP - rd.JP) * J.K - rd.JVP * J.C) * h; rd.JP += rd.JVP * h
		rd.JVR += ((tR - rd.JR) * J.K - rd.JVR * J.C) * h; rd.JR += rd.JVR * h
	end
	-- (settled back on flat ground: drop the state, so the common case costs nothing)
	if still and math.abs(rd.JY) + math.abs(rd.JP) + math.abs(rd.JR) + math.abs(rd.JVY) + math.abs(rd.JVP) + math.abs(rd.JVR) < 1e-4 then
		rd.JY = nil
		return 0, 0, 0
	end
	return rd.JY, rd.JP, rd.JR
end

return R

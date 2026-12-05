-- SoldierAnim — procedural, articulated animation for the mini German soldiers (R15), driven by "Pose":
--   Idle / Walk / Run   rifle at low ready or port arms, Panzerfaust carried on the shoulder
--   Aim                 rifle shouldered, cheek on the stock, aiming down the sights (staggered stance)
--   Prep                Panzerfaust: kneel, tuck the tube under the arm, sight up, head down to the sight
--   Cover / Peek        kneeling, ducked behind cover / half-risen and leaning out to look or shoot
--   Knocked / Dead      flat on the ground (knocked men get back up when the server says so)
-- Arms use 2-bone IK so both hands stay on the weapon in every pose.
local RunService = game:GetService("RunService")
-- the body (pelvis, trunk, head, legs) plays keyframed clips made in Blender (Squads.AnimClips via ClipPlayer):
-- feet planted through the stride, knees and hips solved by IK, falls keyed by hand - blended between stances
-- with eased weights so nothing snaps. The arms stay on the weapon by IK, as before.
local CP = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("ClipPlayer"))
local STANCES = { "Idle", "Aim", "Kneel", "Prone", "DeathBack", "DeathFront", "DeathSide" }
-- one-shot moves played over whatever he's doing, each started by a server timestamp attribute:
--   ThrowT  an anti-tank grenade thrown (wind-up, step in, throw, follow through - right hand off the rifle)
--   ShotT   (AT men) the Panzerfaust going off: the kick of the backblast through his body
--   HitT    wounded but still standing: he staggers back a step and recovers
local ONESHOT = { { attr = "ThrowT", clip = "Throw" }, { attr = "ShotT", clip = "FaustFire", at = true }, { attr = "HitT", clip = "Stagger" } }
local DEATH_CLIP = { Dead = "DeathBack", DeadFront = "DeathFront", DeadSide = "DeathSide" }
-- (the folder is looked up every frame: SessionView renames this player's Enemies_<id> to "Enemies", and a new
-- one replaces it on every area change - holding on to the first one left everyone frozen after a new front)
local A = CFrame.Angles
local PRONE_PITCH = 1.19
local state = {}

local JOINTS = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm", RightWrist = "RightHand",
	LeftShoulder = "LeftUpperArm", LeftElbow = "LeftLowerArm", LeftWrist = "LeftHand",
	RightHip = "RightUpperLeg", RightKnee = "RightLowerLeg", RightAnkle = "RightFoot",
	LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftAnkle = "LeftFoot",
}
-- body poses: drop (studs at scale 1), root pitch (- = lean forward), roll, waist pitch, neck pitch/roll,
-- hips/knees/ankles (+hip = thigh forward, -knee = shin back)
local BODY = {
	Idle    = { drop = 0, rp = 0, roll = 0, wp = -0.04, np = 0, nr = 0, hR = -0.05, kR = -0.05, aR = 0.05, hL = 0.08, kL = -0.05, aL = 0 },
	Walk    = { drop = 0.05, rp = -0.08, roll = 0, wp = -0.04, np = 0, nr = 0, hR = 0, kR = -0.1, aR = 0, hL = 0, kL = -0.1, aL = 0 },
	-- running under fire: crouched low, leaning into it, head up to see where he's going
	Run     = { drop = 0.16, rp = -0.38, roll = 0, wp = -0.12, np = 0.34, nr = 0, hR = 0.16, kR = -0.34, aR = 0.06, hL = 0.16, kL = -0.34, aL = 0.06 },
	Aim     = { drop = 0.05, rp = -0.04, roll = 0, wp = -0.06, np = -0.1, nr = 0.22, hR = -0.18, kR = -0.08, aR = 0.1, hL = 0.3, kL = -0.2, aL = 0 },
	-- behind cover: down on the right knee (rear thigh straight down, shin flat behind), left foot planted, back bent a little, head tucked
	Cover   = { drop = 0.9, rp = -0.2, roll = 0, wp = -0.22, np = -0.3, nr = 0, hR = 0.05, kR = -1.62, aR = 0.55, hL = 1.45, kL = -1.45, aL = 0.05 },
	-- peeking: half-risen on one knee, leaning out round the side of the cover, rifle up
	Peek    = { drop = 0.86, rp = -0.04, roll = 0, wp = 0.0, np = -0.05, nr = 0.24, hR = 0.08, kR = -1.6, aR = 0.55, hL = 1.4, kL = -1.42, aL = 0.05 },
	Prep    = { drop = 0.9, rp = -0.02, roll = 0, wp = 0.0, np = -0.28, nr = 0.12, hR = 0.05, kR = -1.62, aR = 0.55, hL = 1.45, kL = -1.45, aL = 0.05 },
	Prone   = { drop = 1.5, rp = -1.4, roll = 0, wp = 0.2, np = 0.8, nr = 0, hR = 0, kR = 0, aR = 0, hL = 0, kL = 0, aL = 0 },
	Knocked = { drop = 1.55, rp = 1.48, roll = 0.1, wp = 0.1, np = 0.3, nr = 0.4, hR = -1.3, kR = -0.3, aR = 0.3, hL = -1.5, kL = -0.1, aL = 0.3 },
	Dead    = { drop = 1.6, rp = -1.5, roll = -0.15, wp = -0.05, np = 0.4, nr = 0.6, hR = 1.4, kR = -0.2, aR = 0.4, hL = 1.55, kL = -0.4, aL = 0.4 },
	-- deaths: the knees go first, then he falls one of three ways
	Buckle    = { drop = 0.85, rp = -0.3, roll = 0.05, wp = 0.35, np = 0.55, nr = 0.2, hR = 0.95, kR = -1.7, aR = 0.5, hL = 0.7, kL = -1.45, aL = 0.4 },
	DeadFront = { drop = 1.55, rp = 1.42, roll = 0.18, wp = 0.12, np = -0.35, nr = 0.7, hR = -0.15, kR = -0.35, aR = 0.5, hL = 0.2, kL = -0.9, aL = 0.5 },
	DeadSide  = { drop = 1.5, rp = 0.05, roll = 1.45, wp = 0.25, np = 0.3, nr = -0.4, hR = 0.85, kR = -1.2, aR = 0.3, hL = 0.45, kL = -0.6, aL = 0.3 },
}
local DEATHS = { "Dead", "DeadFront", "DeadSide" }
-- weapon grip poses in the upper torso's space (scale 1); hands = which hands grab it
local RIFLE = {
	Low   = { cf = CFrame.new(0.35, -0.3, -0.75) * A(0, 0.75, 0) * A(-0.35, 0, 0) * A(0, 0, 0.25), R = true, L = true },
	Port  = { cf = CFrame.new(0.25, -0.05, -0.72) * A(0, 0.9, 0) * A(0.75, 0, 0) * A(0, 0, 0.3), R = true, L = true },
	ADS   = { cf = CFrame.new(0.45, 0.55, -0.62), R = true, L = true },
	Duck  = { cf = CFrame.new(0.25, -0.25, -0.7) * A(1.2, 0.35, 0), R = true, L = true },
	Drop  = { cf = CFrame.new(0.6, -0.6, -0.9) * A(-1.2, 0.4, 0), R = false, L = false },
	-- flat on the ground: the rifle out in front, level, both hands on it, ready to fire from there
	Prone = { cf = CFrame.new(0.3, 0.75, -0.55) * A(PRONE_PITCH, 0, 0), R = true, L = true },
	-- throwing: the rifle in the left hand alone, held low, while the right hand throws
	Throw = { cf = CFrame.new(-0.15, -0.35, -0.6) * A(-0.5, 0.9, 0.3), R = false, L = true },
}
local FAUST = {
	Carry = { cf = CFrame.new(0.7, 0.95, 0.35) * A(0.45, 0, 0), R = true, L = false },
	Ready = { cf = CFrame.new(0.82, 0.5, -0.15) * A(0.05, 0.04, 0), R = true, L = true },
	Duck  = { cf = CFrame.new(0.4, -0.2, -0.6) * A(1.0, 0.5, 0), R = true, L = true },
	Drop  = { cf = CFrame.new(0.9, -0.6, -0.9) * A(-1.3, 0.4, 0), R = false, L = false },
}
local function weaponPose(pose, at)
	if at then
		if pose == "Prep" or pose == "Aim" or pose == "Peek" then return FAUST.Ready end
		if pose == "Cover" then return FAUST.Duck end
		if pose == "Knocked" or pose == "Dead" then return FAUST.Drop end
		if pose == "Prone" then return FAUST.Duck end
		return FAUST.Carry
	end
	if pose == "Aim" or pose == "Peek" or pose == "Prep" then return RIFLE.ADS end
	if pose == "Run" then return RIFLE.Port end
	if pose == "Cover" then return RIFLE.Duck end
	if pose == "Knocked" or pose == "Dead" then return RIFLE.Drop end
	if pose == "Prone" then return RIFLE.Prone end
	return RIFLE.Low
end

local function setup(m)
	local j = {}
	for name, pn in JOINTS do
		local p = m:FindFirstChild(pn)
		local mo = p and p:FindFirstChild(name)
		if not (mo and mo:IsA("Motor6D")) then return nil end
		j[name] = mo
	end
	local ut = m:FindFirstChild("UpperTorso")
	j.Grip = ut and ut:FindFirstChild("WeaponGrip")
	if not j.Grip then return nil end
	local gp = j.Grip.Part1
	local st = { j = j, m = m, S = m:GetAttribute("RigScale") or 0.55, phase = math.random() * 6, seed = math.random() * 10,
		side = math.random() < 0.5 and -1 or 1, at = m:GetAttribute("Role") == "AT" and m:GetAttribute("ATWeapon") ~= "ATRifle",
		hand = { R = gp:FindFirstChild("HandR"), L = gp:FindFirstChild("HandL") } }
	for side, pre in { R = "Right", L = "Left" } do
		local sh, el, wr = j[pre .. "Shoulder"], j[pre .. "Elbow"], j[pre .. "Wrist"]
		st["L1" .. side] = (sh.C1.Position - el.C0.Position).Magnitude
		st["L2" .. side] = (el.C1.Position - wr.C0.Position).Magnitude + wr.C1.Position.Magnitude * 0.8
	end
	st.cur = table.clone(BODY.Idle)
	st.grip = weaponPose("Idle", st.at).cf
	return st
end

-- 2-bone IK: put the hand on `target` (world), elbow pulled toward `poleLocal` (upper-torso space)
local function arm(st, UT, side, target, poleLocal)
	local pre = side == "R" and "Right" or "Left"
	local sh, el, wr = st.j[pre .. "Shoulder"], st.j[pre .. "Elbow"], st.j[pre .. "Wrist"]
	local L1, L2 = st["L1" .. side], st["L2" .. side]
	local J = UT * sh.C0
	local S = J.Position
	local d = target - S
	local dist = math.clamp(d.Magnitude, 0.05, (L1 + L2) * 0.999)
	local u = d.Unit
	local pole = UT:VectorToWorldSpace(poleLocal)
	local v = pole - u * pole:Dot(u)
	v = v.Magnitude > 1e-3 and v.Unit or -UT.UpVector
	local a = math.acos(math.clamp((L1 * L1 + dist * dist - L2 * L2) / (2 * L1 * dist), -1, 1))
	local E = S + (u * math.cos(a) + v * math.sin(a)) * L1
	local y = -J:VectorToObjectSpace(E - S).Unit
	local w = J:VectorToObjectSpace(target - E)
	local zneg = w - y * w:Dot(y)
	zneg = zneg.Magnitude > 1e-3 and zneg.Unit or Vector3.new(0, 0, -1)
	local z = -zneg
	local x = y:Cross(z)
	local T1 = CFrame.fromMatrix(Vector3.zero, x, y)
	sh.Transform = T1
	local UA = J * T1 * sh.C1:Inverse()
	local J2 = UA * el.C0
	local t2 = J2:VectorToObjectSpace(target - J2.Position)
	el.Transform = A(math.clamp(math.atan2(-t2.Z, -t2.Y), 0, 2.7), 0, 0)
	wr.Transform = CFrame.identity
end
local function freeArm(st, side, swing, out)
	local pre = side == "R" and "Right" or "Left"
	local sgn = side == "R" and 1 or -1
	st.j[pre .. "Shoulder"].Transform = A(swing, 0, sgn * (out or 0.08))
	st.j[pre .. "Elbow"].Transform = A(0.25 + math.max(0, swing) * 0.6, 0, 0)
	st.j[pre .. "Wrist"].Transform = CFrame.identity
end

local last = os.clock()
-- LEVEL OF DETAIL: each man is re-posed every frame only when he's close and on screen; further off every 2nd or
-- 4th frame, off screen every 8th, a man lying dead (settled) every 30th - his joints simply hold their last pose
-- in between. (A crowd of 80 men a frame was costing several ms; this keeps the near ones perfectly smooth.)
local frameNo = 0
RunService.RenderStepped:Connect(function()
	local now = os.clock(); local frameDt = math.min(now - last, 0.1); last = now
	frameNo += 1
	local camera = workspace.CurrentCamera
	local camPos = camera.CFrame.Position
	local camLook = camera.CFrame.LookVector
	local cosHalf = math.cos(math.rad(camera.FieldOfView * 0.5 * 1.9))
	local enemies = workspace:FindFirstChild("Enemies")
	if not enemies then return end
	for _, m in enemies:GetChildren() do
		local hrp = m:FindFirstChild("HumanoidRootPart")
		if not hrp or (hrp.Position - camPos).Magnitude > 220 then continue end
		local st = state[m]
		if not st then
			st = setup(m)
			if not st then continue end
			state[m] = st
			m.Destroying:Connect(function() state[m] = nil end)
		end
		if not st.j.Root.Parent then state[m] = nil continue end
		local pose = m:GetAttribute("Pose") or "Idle"
		do
			local off = hrp.Position - camPos
			local d = off.Magnitude
			local onScreen = d < 8 or off.Unit:Dot(camLook) > cosHalf
			local every = 1
			if not onScreen then every = 8
			elseif d > 110 then every = 4
			elseif d > 55 then every = 2 end
			if pose == "Dead" and st.deadAt and now - st.deadAt > 2.5 then every = 30 end
			st.slot = st.slot or math.random(0, 29)
			if (frameNo + st.slot) % every ~= 0 and st.lastUp then continue end
		end
		local dt = math.min(now - (st.lastUp or (now - frameDt)), 0.25)
		st.lastUp = now
		local S = st.S
		local target = BODY[pose] or BODY.Idle
		-- ducking is a snap, coming up to look is careful
		local rate = 9
		if pose == "Cover" then rate = 13 elseif pose == "Peek" then rate = 5.5 elseif pose == "Knocked" then rate = 5 elseif pose == "Prone" then rate = 7 end
		-- each new peek leans out round the other side of the cover
		if pose == "Peek" and st.lastPose == "Cover" then st.side = -st.side end
		-- throwing himself flat / getting back up: played through, not just blended between the two poses
		if pose == "Prone" and st.lastPose and st.lastPose ~= "Prone" then st.loc = { clip = "GoProne", t0 = now }
		elseif st.lastPose == "Prone" and pose ~= "Prone" and pose ~= "Dead" and pose ~= "Knocked" then st.loc = { clip = "GetUp", t0 = now } end
		st.lastPose = pose
		-- death: buckle at the knees, then fall (back, face down or onto the side), with a small bounce on landing
		local deadT, thud = nil, 0
		if pose == "Dead" then
			if not st.deadAt then st.deadAt = now; st.deathVar = DEATHS[math.random(#DEATHS)]; st.side = math.random() < 0.5 and -1 or 1 end
			deadT = now - st.deadAt
			if deadT < 0.28 then target = BODY.Buckle; rate = 11
			else
				target = BODY[st.deathVar] or BODY.Dead; rate = 6.5
				if deadT > 0.55 and deadT < 0.95 then thud = math.sin((deadT - 0.55) / 0.4 * math.pi) * 0.08 end
			end
		else
			st.deadAt = nil
		end
		local k = math.min(1, dt * rate)
		-- the one-shot playing now (the latest started), and its weight: eased in fast, out over the last 0.2 s
		local os1, osT, osW = nil, 0, 0
		if not deadT and pose ~= "Knocked" then
			local sNow = workspace:GetServerTimeNow()
			for _, o in ONESHOT do
				if (o.at == nil or o.at == st.at) and CP.Has(o.clip) then
					local t0 = m:GetAttribute(o.attr)
					local e = t0 and sNow - t0
					local L = CP.Len(o.clip)
					if e and e >= 0 and e < L and (not os1 or e < osT) then os1, osT = o.clip, e end
				end
			end
			-- (a Panzerfaust kick only fits him kneeling with the tube; a stagger or a throw from flat on the ground doesn't happen)
			if os1 == "FaustFire" and not (pose == "Prep" or pose == "Cover" or pose == "Peek") then os1 = nil end
			if os1 and pose == "Prone" then os1 = nil end
			if st.loc and CP.Has(st.loc.clip) then
				local e = now - st.loc.t0
				if e < CP.Len(st.loc.clip) then os1, osT = st.loc.clip, e else st.loc = nil end
			end
			if os1 then osW = math.clamp(osT / 0.08, 0, 1) * math.clamp((CP.Len(os1) - osT) / 0.2, 0, 1) end
		end
		local throwing = os1 == "Throw" and osW > 0.3
		local wpPose = throwing and RIFLE.Throw or weaponPose(pose, st.at)
		st.grip = st.grip:Lerp(wpPose.cf, k)
		-- gait
		local vel = hrp.AssemblyLinearVelocity
		local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local moving = speed > 0.5 and pose ~= "Dead" and pose ~= "Knocked"
		-- leaning into turns (from how fast the heading is swinging) and a smoothed weight on the gait, so starting
		-- and stopping blend instead of snapping between standing and striding
		local look3 = hrp.CFrame.LookVector
		local hdg = math.atan2(-look3.X, -look3.Z)
		local dh = st.hdg and ((hdg - st.hdg + math.pi) % (2 * math.pi) - math.pi) or 0
		st.hdg = hdg
		st.turn = (st.turn or 0) + (math.clamp(dh / math.max(dt, 1e-3) * 0.06, -0.25, 0.25) - (st.turn or 0)) * math.min(1, dt * 5)
		st.gw = (st.gw or 0) + ((moving and 1 or 0) - (st.gw or 0)) * math.min(1, dt * 6)
		-- the gait: Run when running (or going fast), else Walk. Its cycle is paced by the ground he covers, within
		-- what legs can do (these men move faster than their size: the cadence is capped, the stride does the rest)
		local runGait = pose == "Run" or speed > 10
		st.rw = (st.rw or 0) + ((runGait and 1 or 0) - (st.rw or 0)) * math.min(1, dt * 5)
		-- running for cover under fire ("Run") he goes bent double, head down; otherwise an upright run
		local runClip = (pose == "Run" and CP.Has("CrouchRun")) and "CrouchRun" or "Run"
		local gclip = runGait and runClip or "Walk"
		local hz = math.clamp(speed / ((CP.Stride(gclip) or 2.7) * S), runGait and 1.3 or 0.85, runGait and 2.3 or 1.75)
		if moving then st.u = ((st.u or 0) + dt * hz) % 1 end
		st.phase = (st.u or 0) * math.pi * 2
		local sw = moving and math.sin(st.phase) or 0
		local breathe = math.sin(now * 1.9 + st.seed) * 0.015
		local look = 0
		if pose == "Idle" then look = math.sin(now * 0.3 + st.seed) * 0.3 end
		-- in cover: heavier breathing, and quick nervous glances left and right
		local peekShift = 0
		if pose == "Cover" then
			breathe = math.sin(now * 3.1 + st.seed) * 0.04
			local g = math.sin(now * 0.9 + st.seed * 2)
			look = (math.abs(g) > 0.75 and math.sign(g) or g * 0.3) * 0.6
		elseif pose == "Peek" then
			-- body slides out sideways past the edge of the cover
			peekShift = st.side * 0.32
		end
		local j = st.j
		st.shift = (st.shift or 0) + (peekShift - (st.shift or 0)) * math.min(1, dt * 6)
		-- THE STANCE: which clip the body is settling into (each one's weight eases in, the others ease out)
		local want = "Idle"
		if deadT then want = DEATH_CLIP[st.deathVar] or "DeathBack"
		elseif pose == "Knocked" then want = "DeathFront"
		elseif pose == "Prone" then want = CP.Has("Prone") and "Prone" or "DeathFront"
		elseif pose == "Cover" or pose == "Peek" or pose == "Prep" then want = "Kneel"
		elseif pose == "Aim" then want = "Aim" end
		if pose == "Knocked" then st.knockAt = st.knockAt or now else st.knockAt = nil end
		st.sw = st.sw or { Idle = 1 }
		local poses, weights = {}, {}
		st.clk = (st.clk or st.seed) + dt
		for _, n in STANCES do
			local w = (st.sw[n] or 0) + (((n == want) and 1 or 0) - (st.sw[n] or 0)) * k
			st.sw[n] = w
			if w > 1e-3 then
				-- (a fall plays once from the moment it began; the loops run on the man's own clock)
				local t = st.clk
				if n:sub(1, 5) == "Death" then t = (n == want and (deadT or (st.knockAt and now - st.knockAt))) or 9 end
				table.insert(poses, CP.Sample(n, t)); table.insert(weights, w)
			end
		end
		local body = CP.Mix(poses, weights)
		-- THE GAIT on top, while he's on his feet and moving: walk and run cross-faded, at the shared phase
		local gw = (deadT or pose == "Knocked" or pose == "Prone" or want == "Kneel") and 0 or st.gw
		if gw > 1e-3 then
			local gait = CP.Mix({ CP.SampleU("Walk", st.u or 0), CP.SampleU(runClip, st.u or 0) }, { 1 - st.rw, st.rw })
			body = CP.Mix({ body, gait }, { 1 - gw, gw })
		end
		-- the one-shot over the top
		if os1 and osW > 1e-3 then body = CP.Mix({ body, CP.Sample(os1, osT) }, { 1 - osW, osW }) end
		-- the man's own touches over the clip: peeking out round the cover (risen a little, leaning out), leaning
		-- into turns, looking about
		local rb = body.Root
		local peekW = pose == "Peek" and 1 or 0
		st.pk = (st.pk or 0) + (peekW - (st.pk or 0)) * math.min(1, dt * 5.5)
		local Troot = CFrame.new(rb.Position * S + Vector3.new(st.shift * S, 0.1 * S * st.pk, 0)) * rb.Rotation * A(0.06 * st.pk, 0, -st.turn - 0.22 * st.pk * st.side)
		body.Root = nil
		local Twaist = body.Waist * A(breathe, (pose == "Aim" and -0.12 or 0), st.turn * 0.4 + 0.1 * st.pk * st.side)
		body.Waist = nil
		body.Neck = body.Neck * A(0, look, 0)
		j.Root.Transform = Troot
		j.Waist.Transform = Twaist
		CP.Apply(j, body, S)
		-- weapon and hands
		local LT = hrp.CFrame * j.Root.C0 * Troot * j.Root.C1:Inverse()
		local UT = LT * j.Waist.C0 * Twaist * j.Waist.C1:Inverse()
		local G = st.grip - st.grip.Position + st.grip.Position * S
		local recoil = 0
		local rt = m:GetAttribute("ShotT")
		if rt then
			local e = workspace:GetServerTimeNow() - rt
			if e >= 0 and e < 0.4 then recoil = math.exp(-12 * e) * (st.at and 1.8 or 1) end
		end
		G = G * CFrame.new(0, 0, 0.18 * S * recoil) * A(0.25 * recoil, 0, 0)
		-- the weapon moves with the man: it bobs and swings with each stride, and in the aim it drifts with his
		-- breathing and heartbeat (a rifle is never perfectly still in someone's hands)
		if moving then
			local ga = (pose == "Run" and 1 or 0.55) * st.gw
			G = G * CFrame.new(math.sin(st.phase) * 0.035 * S * ga, math.abs(math.cos(st.phase)) * 0.05 * S * ga, 0) * A(math.sin(st.phase * 2) * 0.05 * ga, math.sin(st.phase) * 0.06 * ga, math.sin(st.phase) * 0.05 * ga)
		elseif pose == "Aim" or pose == "Peek" then
			local sx, sy = math.noise(now * 0.6, st.seed) * 0.02, math.noise(now * 0.5, st.seed + 9) * 0.015
			G = G * A(sy + breathe * 0.5, sx, 0)
		else
			G = G * CFrame.new(0, breathe * 0.6 * S, 0)
		end
		-- a bolt-action rifle: after the shot he works the bolt (rifle cants and drops off the cheek, right hand
		-- up, back, forward, down) before settling back into the aim
		local bolt = nil
		if rt and not st.at and (pose == "Aim" or pose == "Peek") then
			local e = workspace:GetServerTimeNow() - rt
			if e > 0.25 and e < 1.15 then bolt = (e - 0.25) / 0.9 end
		end
		if bolt then
			local dip = math.sin(bolt * math.pi)
			G = G * CFrame.new(0, -0.12 * S * dip, 0.05 * S * dip) * A(-0.08 * dip, 0, 0.35 * dip)
		end
		j.Grip.Transform = j.Grip.C0:Inverse() * G
		local gripW = UT * G
		if deadT or pose == "Knocked" then
			-- limp: the arms go as the fall clip flings them (already set above)
		else
			if wpPose.R and st.hand.R and bolt then
				-- the right hand on the bolt handle: up and back, then home again
				local pull = math.sin(math.clamp(bolt * 1.25, 0, 1) * math.pi)
				local at = gripW * (st.hand.R.Position + Vector3.new(0.05 * S, 0.12 * S * pull, 0.22 * S * pull))
				arm(st, UT, "R", at, Vector3.new(0.7, -1, 0.3))
			elseif wpPose.R and st.hand.R then arm(st, UT, "R", gripW * st.hand.R.Position, Vector3.new(0.6, -1, 0.3))
			elseif throwing then -- (the throwing arm as the clip has it)
			else freeArm(st, "R", -sw * 0.45, 0.1) end
			if wpPose.L and st.hand.L then arm(st, UT, "L", gripW * st.hand.L.Position, Vector3.new(-0.5, -1, 0.1))
			else freeArm(st, "L", sw * 0.45, 0.1) end
		end
	end
end)

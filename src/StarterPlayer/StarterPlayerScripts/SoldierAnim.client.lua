-- SoldierAnim — procedural, articulated animation for the mini German soldiers (R15), driven by "Pose":
--   Idle / Walk / Run   rifle at low ready or port arms, Panzerfaust carried on the shoulder
--   Aim                 rifle shouldered, cheek on the stock, aiming down the sights (staggered stance)
--   Prep                Panzerfaust: kneel, tuck the tube under the arm, sight up, head down to the sight
--   Cover / Peek        kneeling, ducked behind cover / half-risen and leaning out to look or shoot
--   Knocked / Dead      flat on the ground (knocked men get back up when the server says so)
-- Arms use 2-bone IK so both hands stay on the weapon in every pose.
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
-- the body (pelvis, trunk, head, legs) plays keyframed clips made in Blender (Squads.AnimClips via ClipPlayer):
-- feet planted through the stride, knees and hips solved by IK, falls keyed by hand - blended between stances
-- with eased weights so nothing snaps. The arms stay on the weapon by IK, as before.
local CP = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("ClipPlayer"))
-- (the weapon decides the shot: only a bolt-action rifle works its bolt between shots - Action "Bolt"; a Garand -
--  "Semi" - just kicks; an SMG - "Auto" - kicks once a round through the burst. Coder, 15 Dec 2026)
local IK = require(game.ReplicatedStorage.Squads:WaitForChild("InfantryKit"))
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
	-- an SMG fired tucked: the stock clamped under the right arm against the ribs, the gun level at chest height
	-- (the foxhole SMG clip's grip, keyed in Blender; Animator 15 Dec 2026)
	SMGTuck = { cf = CFrame.new(0.82, 0.39, -0.66) * CFrame.fromEulerAnglesYXZ(0.06, 0.16, 0.06), R = true, L = true },
}
local FAUST = {
	Carry = { cf = CFrame.new(0.7, 0.95, 0.35) * A(0.45, 0, 0), R = true, L = false },
	Ready = { cf = CFrame.new(0.82, 0.5, -0.15) * A(0.05, 0.04, 0), R = true, L = true },
	Duck  = { cf = CFrame.new(0.4, -0.2, -0.6) * A(1.0, 0.5, 0), R = true, L = true },
	Drop  = { cf = CFrame.new(0.9, -0.6, -0.9) * A(-1.3, 0.4, 0), R = false, L = false },
}
local function weaponPose(pose, at, auto)
	if auto and (pose == "Aim" or pose == "Peek" or pose == "Prep") then return RIFLE.SMGTuck end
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

-- (the reloads by weapon - see RELOADS v2 below; set before setup reads them)
local RL = {
	Mosin = { cap = 5, c = { "RlMosin", "RlMosinB" } },
	Kar98k = { cap = 5, c = { "RlKar98k", "RlKar98kB" } },
	Arisaka = { cap = 5, c = { "RlArisaka", "RlArisakaB" } },
	MAS36 = { cap = 5, c = { "RlMAS36", "RlMAS36B" } },
	LeeEnfield = { cap = 10, c = { "RlEnfield", "RlEnfieldB" } },
	PPSh41 = { cap = 71, c = { "RlPPSh", "RlPPShB" } },
	PPS43 = { cap = 35, c = { "RlPPS43", "RlPPS43B" } },
	ThompsonM1A1 = { cap = 30, c = { "RlThompson", "RlThompsonB" } },
	M3 = { cap = 30, c = { "RlM3", "RlM3B" } },
	StenMk2 = { cap = 32, c = { "RlStenMk2", "RlStenMk2B" } },
	StenMk5 = { cap = 32, c = { "RlStenMk5", "RlStenMk5B" } },
	MP40 = { cap = 32, c = { "RlMP40", "RlMP40B" } },
}
local RL_AT = { ["M1A1 Bazooka"] = "RlBazooka", ["Panzerfaust"] = "RlFaust", ["Panzerfaust (captured)"] = "RlFaust" }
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
		st["E" .. side] = el.C0.Position - sh.C1.Position
		st["L1" .. side] = (sh.C1.Position - el.C0.Position).Magnitude
		st["L2" .. side] = (el.C1.Position - wr.C0.Position).Magnitude + wr.C1.Position.Magnitude * 0.8
	end
	st.cur = table.clone(BODY.Idle)
	st.grip = weaponPose("Idle", st.at).cf
	local act = m:GetAttribute("Action")
	st.bolt, st.auto = act == "Bolt", act == "Auto"
	st.gap = IK.RoundGap(m:GetAttribute("GunKind"))
	st.semi = act == "Semi"
	st.garand = m:GetAttribute("GunKind") == "Garand"
	st.atr = m:GetAttribute("Role") == "AT" and m:GetAttribute("ATWeapon") == "ATRifle"
	st.clipP = st.garand and m:FindFirstChild("Clip", true) or nil
	st.lastShotT = m:GetAttribute("ShotT")
	-- his reload (bolt rifles and SMGs by GunKind, launchers by ATName; the Garand and the AT rifles keep theirs)
	st.rlKind = RL[m:GetAttribute("GunKind") or ""]
	st.rlAT = st.at and RL_AT[m:GetAttribute("ATName") or ""] or nil
	st.friendly = m:GetAttribute("Friendly") == true
	st.atShots = 0
	-- his own seed for the foxhole variants and their timing (the digits of his name if it has any, else a roll)
	st.vs = tonumber(((m.Name:gsub("%D", "")):sub(-6))) or math.random(0, 9999)
	st.shots = st.vs % 8
	-- (rounds already gone from the magazine he starts with, so a squad doesn't all reload together)
	st.rounds = st.rlKind and (st.vs % st.rlKind.cap) or 0
	return st
end
-- the kick of the last shot, e s after ShotT (an automatic: one smaller kick a round, Burst rounds gap s apart)
local function kickOf(st, m, e, life, scale)
	if e < 0 then return 0 end
	if not st.auto then return e < life and math.exp(-12 * e) * scale or 0 end
	local k = math.min((m:GetAttribute("Burst") or 1) - 1, math.floor(e / st.gap))
	local e2 = e - k * st.gap
	return e2 < life and math.exp(-16 * e2) * 0.6 * scale or 0
end

-- 2-bone IK: put the hand on `target` (world), elbow pulled toward `poleLocal` (upper-torso space).
-- (Exact for the R15 arm, Animator 15 Dec 2026: the shoulder joint sits at the upper arm's top inner corner - its
--  C1 is offset sideways - so the upper arm's bone runs from it at an angle, not straight down. The old solve took
--  it as straight down and left every hand about 0.29 studs off its grip. The elbow is a hinge about X.)
local COS_MAX = math.cos(2.7)
local function arm(st, UT, side, target, poleLocal)
	local pre = side == "R" and "Right" or "Left"
	local sh, el, wr = st.j[pre .. "Shoulder"], st.j[pre .. "Elbow"], st.j[pre .. "Wrist"]
	local L2, e = st["L2" .. side], st["E" .. side]
	local L1 = e.Magnitude
	local J = UT * sh.C0
	local tl = J:PointToObjectSpace(target)
	local dist = tl.Magnitude
	-- the elbow angle that puts the hand at the target's distance
	local c = math.abs(e.Y) > 1e-4 and (dist * dist - L1 * L1 - L2 * L2) / (-2 * e.Y * L2) or 1
	local th = math.acos(math.clamp(c, COS_MAX, 1))
	local h = e + Vector3.new(0, -L2 * math.cos(th), -L2 * math.sin(th))
	-- then the whole arm turned so the hand lies on the target, the elbow out toward the pole
	local ul = h.Unit
	local vl = e - ul * e:Dot(ul)
	vl = vl.Magnitude > 1e-5 and vl.Unit or Vector3.zAxis
	local uw = dist > 1e-4 and tl.Unit or -Vector3.yAxis
	local pole = J:VectorToObjectSpace(UT:VectorToWorldSpace(poleLocal))
	local vw = pole - uw * pole:Dot(uw)
	vw = vw.Magnitude > 1e-4 and vw.Unit or -Vector3.zAxis
	sh.Transform = CFrame.fromMatrix(Vector3.zero, uw, vw, uw:Cross(vw)) * CFrame.fromMatrix(Vector3.zero, ul, vl, ul:Cross(vl)):Inverse()
	el.Transform = A(th, 0, 0)
	wr.Transform = CFrame.identity
end
local function freeArm(st, side, swing, out)
	local pre = side == "R" and "Right" or "Left"
	local sgn = side == "R" and 1 or -1
	st.j[pre .. "Shoulder"].Transform = A(swing, 0, sgn * (out or 0.08))
	st.j[pre .. "Elbow"].Transform = A(0.25 + math.max(0, swing) * 0.6, 0, 0)
	st.j[pre .. "Wrist"].Transform = CFrame.identity
end

-- FOXHOLES (Animator, 15 Dec 2026). While the server has a man in a foxhole (his `Fox` attribute) the body plays the
-- hole's own clips instead of the stances above: FoxWatch (forearms on the parapet, scanning), FoxFire (standing to
-- the parapet, rifle resting on it), FoxDuck (curled on the floor, the whole head below the parapet) - eased between
-- by critically damped springs (down fast, up careful) - and the one-shots FoxIn / FoxDive (InKind Walk / Dive) and
-- FoxOut / FoxRollOut (OutKind Out / Roll), started by InT / OutT. The clips are keyed in the hole's frame (the root
-- is anchored at the hole's middle, soles on its floor), checked part by part against the Foxholes_Soviet liner.
-- The server snaps his root round to face a target; the body follows on a spring, so he turns, never pops.
-- v2 (Animator, 15 Dec 2026, owner: "accurate, with different unique animations for each"): the clips come from
-- Squads.FoxClips (keyed in Blender on this rig, see the Dig-in note) and each man moves in his own way -
--   watching: five idles (scanning; settling his helmet; checking the pouch; a word to the next hole; wiping the
--     sights), drifting from one to another every 7-15 s in his own order (an AT rifleman watches over his gun);
--   ducking: curled up, hunched on one knee hugging the rifle, or crouched with a hand on the helmet - a new one
--     each time he ducks;
--   firing: by his weapon - a bolt rifle (the bolt worked between shots), a Garand (no bolt; after the 8th round the
--     clip pings out and he thumbs in a fresh one), an SMG tucked under the arm (kicking through the burst), an AT
--     rifle on its bipod (a round fed into the breech after every shot);
--   climbing in (sit-and-slide, or step down), out (knee up, or rifle on the lip and mantle), rolling out under fire
--     (roll, or side vault), and dying in the hole (slumped onto the parapet, or fallen back against the rear wall).
-- The clips carry the rifle's pose (Grip) and how far each hand stays on it (IKR/IKL); with a hand on the weapon
-- the arm is solved here onto the real gun, so every rifle, SMG and AT rifle is held where its own grips are.
local FOX = {
	Watch = { "FoxWatchScan", "FoxWatchHelmet", "FoxWatchAmmo", "FoxWatchMate", "FoxWatchWipe" },
	Duck = { "FoxDuckCurl", "FoxDuckKneel", "FoxDuckHand" },
	In = { Walk = { "FoxIn", "FoxInStep" }, Dive = { "FoxDive" } },
	Out = { Out = { "FoxOut", "FoxOutMantle" }, Roll = { "FoxRollOut", "FoxRollOutVault" } },
	Death = { "FoxDeathSlump", "FoxDeathFall" },
}
local function pick(list, seed, n) return list[(math.floor(seed) + (n or 0)) % #list + 1] end
local function fireClip(st)
	if st.atr then return "FoxFireAT" elseif st.auto then return "FoxFireSMG" elseif st.semi then return "FoxFireSemi" end
	return "FoxFireBolt"
end
-- exact critically damped spring step (stable at any frame time): value x, velocity v, toward `to`, stiffness w
local function spring(x, v, to, w, dt)
	local x0 = x - to
	local c = v + w * x0
	local e = math.exp(-w * dt)
	return to + (x0 + c * dt) * e, (v - w * c * dt) * e
end
local function wrapA(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function yawOf(cf) local l = cf.LookVector; return math.atan2(-l.X, -l.Z) end
-- is he in a hole (or just climbed out, waiting for the server to set him down on the lip)?
local function foxActive(st, m, hrp, S)
	local F = st.fox
	if m:GetAttribute("Fox") then
		if F then return true end
		-- (only once his root has reached the hole: the attribute and the move can land a frame apart)
		local fl = m:GetAttribute("FoxFloor")
		return fl ~= nil and math.abs(hrp.Position.Y - fl - 1.755 * S / 0.55) < 0.6
	end
	-- climbed out: the last pose holds until his root has been moved to the lip (so the release can't pop)
	return F ~= nil and F.out ~= nil and (hrp.Position - F.hrpPos).Magnitude < 0.3 and os.clock() - F.seen < 1
end
local function foxLeave(st, S)
	local F = st.fox
	if not F then return end
	if F.G then st.grip = CFrame.new(F.G.Position / S) * F.G.Rotation end
	st.sw = { Idle = 1 }; st.hdg = nil; st.fox = nil
end
-- HAND-OVERS into and out of the hole. The server moves his root at once (to the hole's floor going in, to the
-- lip coming out), and the clips can't match the pose he had in the open exactly - so the last pose is grabbed,
-- held where it was in the world, and eased (smoothstep) into the new one: 0.2 s going in, 0.35 s coming out.
local function foxGrab(st, into)
	local T = into or {}
	for n, mo in st.j do T[n] = mo.Transform end
	return T
end
local function foxBlend(st, hrp, now)
	local B = st.fsnap
	if not B then return end
	local a = (now - B.t0) / B.dur
	if a >= 1 then st.fsnap = nil return end
	a = a * a * (3 - 2 * a)
	local jr = st.j.Root
	-- (the root's last pose, re-expressed from where the root was to where it is now: the body stays put)
	B.rootT = B.rootT or (jr.C0:Inverse() * hrp.CFrame:Inverse() * B.hcf * jr.C0 * B.T.Root)
	for n, T in B.T do
		local mo = st.j[n]
		if mo then mo.Transform = (n == "Root" and B.rootT or T):Lerp(mo.Transform, a) end
	end
end
-- (a clip that turns him round - the climbs out end facing the rear - is blended with the stance only after the
--  stance has been turned the same way round the vertical; slerping straight across a turn past 180 degrees
--  flips the body to the other side in a frame)
local function yawY(cf) local r = cf.RightVector; return math.atan2(-r.Z, r.X) end
-- an arm eased from where the IK put it toward the clip's own arm (a hand off the weapon)
local function lerpArm(st, pre, src, k)
	if k <= 1e-3 then return end
	for _, jn in { "Shoulder", "Elbow", "Wrist" } do
		local mo, cf = st.j[pre .. jn], src[pre .. jn]
		if cf then mo.Transform = mo.Transform:Lerp(cf, k) end
	end
end
-- RELOADS v2 (Animator, 15 Dec 2026): keyed in Blender on this rig (ArmoredRNG_planes/anims/rl_build.py), packed in
-- Squads.ReloadClips / ReloadClips2. Each clip owns the weapon by its own weight track G (0 = the stance's hold, 1 =
-- the clip's, in the upper torso's frame) and the arms by FK where the hands let go (IKR / IKL), so the hands meet the
-- gun exactly over any stance (aim, kneel, cover, foxhole fire or duck). The parts that move - magazine, drum, bolt,
-- cocking handle, crank, a new magazine, a stripper clip and its rounds, a rocket, the spare Panzerfaust - are
-- client-only anchored copies moved with BulkMoveTo (the real parts hidden for the clip); an empty one dropped is a
-- physics copy (near the camera only). When: the server's ReloadT if it sets one (and Mag / Rockets), else counted
-- here from ShotT and Burst against the magazine; a shot landing mid-reload fades it out over 0.25 s.
local camNow = Vector3.zero
local function propHome()
	return workspace.CurrentCamera
end
-- the weapon's own parts (welded to the WeaponGrip part), by name, with their place on it
local function gunParts(st)
	if st.gun then return st.gun end
	local gp = st.j.Grip.Part1
	local g, whole = {}, true
	for _, d in st.m:GetDescendants() do
		if d:IsA("BasePart") and d ~= gp then
			local w = d:FindFirstChildOfClass("WeldConstraint")
			if w and (w.Part0 == gp or w.Part1 == gp) then
				g[d.Name] = g[d.Name] or {}
				table.insert(g[d.Name], { p = d, off = gp.CFrame:ToObjectSpace(d.CFrame) })
			elseif w and not (w.Part0 and w.Part1) then
				whole = false
			end
		end
	end
	-- (a man just streamed in can have a weld whose parts haven't arrived yet: don't keep a list missing them -
	--  Animator 16 Dec: a spare Panzerfaust built in his first frame came without its tube)
	if whole then st.gun = g end
	return g
end
local function bare(c)
	for _, ch in c:GetChildren() do
		if not (ch:IsA("DataModelMesh") or ch:IsA("SurfaceAppearance") or ch:IsA("Decal")) then ch:Destroy() end
	end
	c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false; c.Massless = true
	return c
end
-- one prop's copies: { parts, offsets on the prop's frame, the real parts it stands in for }
local function propOf(st, d)
	local pr = { parts = {}, off = {}, hid = {} }
	local S = st.S
	if d.src then
		local gun = gunParts(st)
		for _, n in d.src do
			for _, g in gun[n] or {} do
				local c = bare(g.p:Clone())
				if d.new and n == "Warhead" then c.Transparency = 0 end
				c.LocalTransparencyModifier = 1
				table.insert(pr.parts, c); table.insert(pr.off, g.off)
				if not d.new then table.insert(pr.hid, g.p) end
			end
		end
	elseif d.make and CP.Make[d.make] then
		for _, e in CP.Make[d.make] do
			local c = Instance.new("Part")
			c.Shape = e.shape == "Cylinder" and Enum.PartType.Cylinder or Enum.PartType.Block
			c.Size = e.s * S; c.Color = e.col
			c.Material = Enum.Material[e.mat] or Enum.Material.Metal
			c.TopSurface = Enum.SurfaceType.Smooth; c.BottomSurface = Enum.SurfaceType.Smooth
			bare(c)
			c.LocalTransparencyModifier = 1
			table.insert(pr.parts, c); table.insert(pr.off, CFrame.new(e.p * S) * CFrame.fromEulerAnglesYXZ(e.r.X, e.r.Y, e.r.Z))
		end
	end
	return pr
end
local function rlEnd(st)
	local R = st.reload
	if not (R and R.props) then return end
	for _, pr in R.props do
		for _, c in pr.parts do c:Destroy() end
		for _, p in pr.hid do p.LocalTransparencyModifier = 0 end
	end
	R.props = nil
end
local function startReload(st, t0, c)
	if st.reload then rlEnd(st) end
	st.rlN = (st.rlN or 0) + 1
	if not c and st.rlKind then c = st.rlKind.c[1 + (st.vs + st.rlN) % #st.rlKind.c] end
	if not (c and CP.Has(c)) then return end
	st.reload = { c = c, t0 = t0, v2 = true, meta = CP.Meta(c), ev = {} }
end
-- the props this frame: each on the weapon (seated = the identity), in a hand, or thrown; drops become physics
local function rlProps(st, R, P, gripW)
	R.applied = true
	if not R.props then
		R.props = {}
		local home = propHome()
		for pn, d in R.meta.P or {} do
			local pr = propOf(st, d)
			for _, p in pr.hid do p.LocalTransparencyModifier = 1 end
			for _, c in pr.parts do c.Parent = home end
			R.props[pn] = pr
		end
	end
	local S = st.S
	local parts, cfs = {}, {}
	for pn, pr in R.props do
		local d = P[pn]
		local vis = d and (P["V" .. pn] or 0) > 0.5
		local base = d and gripW * CFrame.new(d.Position * S) * d.Rotation
		for i, c in pr.parts do
			c.LocalTransparencyModifier = vis and 0 or 1
			if base then table.insert(parts, c); table.insert(cfs, base * pr.off[i]) end
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	-- an empty magazine dropped, a spent tube thrown, a stripper clip flicked away: a physics copy (near only)
	for i, ev in R.meta.Ev or {} do
		if not R.ev[i] and (R.e or 0) >= ev[1] then
			R.ev[i] = true
			local pr = R.props[ev[3]]
			if pr and #pr.parts > 0 and (gripW.Position - camNow).Magnitude < 60 then
				local root
				local fold = Instance.new("Model"); fold.Name = "Dropped"
				for k, c in pr.parts do
					local f = c:Clone()
					f.LocalTransparencyModifier = 0; f.Anchored = false; f.Massless = false
					f.CanCollide = true; f.CanQuery = false; f.CanTouch = false
					f.Parent = fold
					if root then local w = Instance.new("WeldConstraint"); w.Part0 = root; w.Part1 = f; w.Parent = f else root = f end
				end
				fold.Parent = propHome()
				root.AssemblyLinearVelocity = gripW:VectorToWorldSpace(ev[4] * S)
				root.AssemblyAngularVelocity = root.CFrame:VectorToWorldSpace(ev[5])
				Debris:AddItem(fold, 4)
			end
		end
	end
end
-- the spare Panzerfaust slung on his back while he still has one (Animator's own idea): the first frame of his
-- reload clip says where it rides, so the reload draws it from exactly there
local function spareUpdate(st, UT)
	-- (Rockets counts the one in his hands: 2 = one on his back; after a shot with one left, it stays on his back
	--  until the reload draws it - st.draw)
	local r = st.rockets
	local show = st.rlAT == "RlFaust" and (st.friendly or st.draw or (r ~= nil and r >= 2) or (r == nil and st.atShots == 0))
		and (UT.Position - camNow).Magnitude < 120
		and not (st.reload and st.reload.c == "RlFaust" and st.reload.props)
	if not show then
		if st.spare then for _, c in st.spare.parts do c:Destroy() end; st.spare = nil end
		return
	end
	if not st.spare then
		-- (not in his first second: his weapon's welds may still be arriving, see gunParts)
		st.seenT = st.seenT or os.clock()
		if os.clock() - st.seenT < 1 then return end
		local meta = CP.Meta("RlFaust")
		local P0 = CP.Sample("RlFaust", 0)
		if not (meta and P0 and P0.Spare) then return end
		local pr = propOf(st, meta.P.Spare)
		for _, c in pr.parts do c.LocalTransparencyModifier = 0; c.Parent = propHome() end
		local S = st.S
		pr.rel = CFrame.new(P0.Grip.Position * S) * P0.Grip.Rotation * CFrame.new(P0.Spare.Position * S) * P0.Spare.Rotation
		st.spare = pr
	end
	local cfs = {}
	local base = UT * st.spare.rel
	for i in st.spare.parts do cfs[i] = base * st.spare.off[i] end
	workspace:BulkMoveTo(st.spare.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
-- RELOADS (one-shots over the firing pose, in or out of a hole): which, how far in, and its weight
local function reloadOf(st, sNow)
	local R = st.reload
	if not R or not CP.Has(R.c) then return nil end
	local e = sNow - R.t0
	local L = CP.Len(R.c)
	if e < 0 then return nil end
	local fa = R.abort and math.clamp(1 - (sNow - R.abort) / 0.25, 0, 1) or 1
	if e >= L or fa <= 0 then
		rlEnd(st); st.reload = nil
		if R.c == "RlFaust" then st.draw = nil end
		return nil
	end
	R.e = e
	return R.c, e, math.clamp(e / 0.12, 0, 1) * math.clamp((L - e) / 0.2, 0, 1) * fa
end
-- its grip as a change from the clip's first frame (so it rides on whatever firing pose he is in), at the rig's scale
local rl0 = {}
local function reloadGrip(c, P, w, S)
	local P0 = rl0[c] or CP.Sample(c, 0); rl0[c] = P0
	local d = P0.Grip:Inverse() * P.Grip
	d = CFrame.new(d.Position * S) * d.Rotation
	return CFrame.identity:Lerp(d, w), P0
end
-- his shots, counted as the server sets ShotT: a Garand's 8th round throws the empty clip out of the receiver with
-- its ping (the clip hidden in the rifle until his thumb pushes the new one home, a spinning clip thrown up and off
-- to the right when he is near the camera) and starts the clip reload; an AT rifle is fed a round after each shot
local function ejectClip(cp, S)
	local c = Instance.new("Part")
	c.Name = "SpentClip"
	c.Size = cp.Size; c.Color = cp.Color; c.Material = cp.Material
	c.CFrame = cp.CFrame
	c.CanCollide = true; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
	c.CustomPhysicalProperties = PhysicalProperties.new(7.8, 0.4, 0.3)
	c.AssemblyLinearVelocity = (cp.CFrame.UpVector * 16 + cp.CFrame.RightVector * 4 - cp.CFrame.LookVector * 2) * (S / 0.55)
	c.AssemblyAngularVelocity = cp.CFrame.RightVector * 30
	c.Parent = workspace
	Debris:AddItem(c, 3)
end
local function shotTrack(st, m, hrp, camPos)
	if st.clipBack and workspace:GetServerTimeNow() > st.clipBack then
		st.clipBack = nil
		if st.clipP then st.clipP.LocalTransparencyModifier = 0 end
	end
	local sNow = workspace:GetServerTimeNow()
	local R = st.reload
	if R and R.v2 and (sNow - R.t0 > CP.Len(R.c) or (R.abort and sNow - R.abort > 0.25)) then
		rlEnd(st); st.reload = nil
		if R.c == "RlFaust" then st.draw = nil end
	end
	if st.rlKind or st.rlAT then
		-- the server's word when it gives one: ReloadT = when his reload starts (it holds his fire till it ends)
		local rt = m:GetAttribute("ReloadT")
		-- (a man the server keeps a magazine or rocket count for is the server's from the start)
		if rt ~= nil or m:GetAttribute("Mag") ~= nil or m:GetAttribute("Rockets") ~= nil then st.rlServer = true end
		st.rockets = m:GetAttribute("Rockets")
		if rt and rt ~= st.lastRT then
			st.lastRT = rt
			if sNow - rt < 1 then startReload(st, rt, st.rlAT) end
		end
		-- (until then: a foxhole's reload duck is his reload)
		if not st.rlServer and st.rlKind and m:GetAttribute("DuckWhy") == "Reload" then
			local dt0 = m:GetAttribute("DuckT")
			if dt0 and dt0 ~= st.lastDuckRl then
				st.lastDuckRl = dt0; st.rounds = 0
				if not (st.reload and st.reload.v2) and sNow - dt0 < 1 then startReload(st, dt0 + 0.1) end
			end
		end
	end
	local t = m:GetAttribute("ShotT")
	if t == st.lastShotT then return end
	st.lastShotT = t
	if not t or m:GetAttribute("Pose") == "Dead" then return end
	-- a shot during a reload: the server didn't wait for it - the reload fades out
	R = st.reload
	if R and R.v2 and t > R.t0 + 0.05 and not R.abort then R.abort = sNow end
	if st.rlKind and not st.rlServer and sNow - t < 1 then
		local n = st.auto and (m:GetAttribute("Burst") or 1) or 1
		st.rounds += n
		if st.rounds >= st.rlKind.cap then
			st.rounds = 0
			-- (after the burst's last round / as the bolt would come back)
			startReload(st, t + (st.auto and (n * st.gap + 0.25) or 0.35))
		end
	elseif st.rlAT and sNow - t < 1 then
		st.atShots += 1
		-- a Panzerfaust man draws his second one only if he has it (2 a man; friendlies are kept supplied);
		-- a bazooka is reloaded after every rocket while there are rockets left
		local more = st.friendly or (st.rockets ~= nil and st.rockets > 0) or (st.rockets == nil and st.atShots % 2 == 1)
		if more then st.draw = true end
		if more and not st.rlServer then startReload(st, t + 0.6, st.rlAT) end
	end
	if st.garand then
		st.shots += 1
		if st.shots % 8 == 0 then
			st.reload = { c = "FoxReloadGarand", t0 = t + 0.25 }
			st.clipBack = t + 0.25 + 1.5
			local cp = st.clipP
			if cp and cp.Parent then
				cp.LocalTransparencyModifier = 1
				if (hrp.Position - camPos).Magnitude < 60 then ejectClip(cp, st.S) end
			end
		end
	elseif st.atr then
		st.reload = { c = "FoxReloadAT", t0 = t + 0.45 }
	end
end
local function foxUpdate(st, m, hrp, pose, now, dt, S)
	local j = st.j
	local ks = S / 0.55
	local sNow = workspace:GetServerTimeNow()
	local F = st.fox
	if not F then
		local w0 = st.atr and "FoxWatchAT" or pick(FOX.Watch, st.vs)
		F = { w = { [w0] = 1 }, v = { [w0] = 0 }, fy = yawOf(hrp.CFrame), fv = 0, clk = st.seed * 3, nd = st.vs % 3,
			watch = w0, wn = 0, wnext = now + 5 + st.vs % 9 }
		st.fox = F
	end
	if m:GetAttribute("Fox") then
		F.seen = os.clock(); F.hrpPos = hrp.Position
		F.fl = (m:GetAttribute("FoxFloor") or (hrp.Position.Y - 1.755 * ks)) - hrp.Position.Y
		F.lip = (m:GetAttribute("FoxLip") or (hrp.Position.Y + 0.395 * ks))
		local fc = m:GetAttribute("FoxFace")
		if typeof(fc) == "Vector3" and fc.Magnitude > 0.1 then F.face = math.atan2(-fc.X, -fc.Z) end
		local ok, ot = m:GetAttribute("OutKind"), m:GetAttribute("OutT")
		-- (his variant of the climb out: from his seed and the moment it began, the same every frame)
		if ok and ot and FOX.Out[ok] then F.out = { c = pick(FOX.Out[ok], st.vs, math.floor(ot)), t0 = ot } else F.out = nil end
	end
	local dead = pose == "Dead"
	local knocked = pose == "Knocked"
	local shotT = m:GetAttribute("ShotT")
	local ducking = knocked or m:GetAttribute("Duck") or pose == "Cover"
	local firing = pose == "Aim" or pose == "Prep" or pose == "Peek" or (shotT and sNow - shotT < 2.5)
	-- the watch drifts from one idle to the next now and then (every other one a plain scan)
	if not st.atr and now > F.wnext then
		F.wn += 1
		local nxt = (F.wn % 2 == 0) and "FoxWatchScan" or pick(FOX.Watch, st.vs * 7, F.wn)
		if nxt == F.watch then nxt = pick(FOX.Watch, st.vs * 7, F.wn + 1) end
		F.watch = nxt; F.wnext = now + 7 + (st.vs * 13 + F.wn * 5) % 9
	end
	-- each time he ducks, a duck of his own
	if ducking and not F.wasDuck then F.nd += 1; F.duck = pick(FOX.Duck, st.vs * 3, F.nd) end
	F.wasDuck = ducking
	local want = F.watch
	if ducking then want = F.duck or "FoxDuckCurl" elseif firing then want = fireClip(st) end
	if dead and not F.death then F.death = { c = pick(FOX.Death, st.vs, 0), t0 = now } end
	-- (ducking is a snap - 0.25 s; coming back up eases in and out over about half a second; one idle drifts
	--  into the next over a couple of seconds)
	local om = ducking and 17 or 9
	local wWatch = want:sub(1, 8) == "FoxWatch"
	if not F.w[want] then F.w[want] = 0; F.v[want] = 0 end
	local poses, weights = {}, {}
	F.clk += dt
	for n, x in F.w do
		local tw = n == want and 1 or 0
		local slow = wWatch and n:sub(1, 8) == "FoxWatch"
		local v
		x, v = spring(x, F.v[n], tw, slow and 3.5 or om, dt)
		if tw == 0 and x < 1e-3 then F.w[n] = nil; F.v[n] = nil
		else
			F.w[n], F.v[n] = x, v
			local w = math.clamp(x, 0, 1)
			if w > 1e-3 then table.insert(poses, CP.Sample(n, F.clk)); table.insert(weights, w) end
		end
	end
	if #poses == 0 then poses, weights = { CP.Sample(want, F.clk) }, { 1 } end
	local body = CP.Mix(poses, weights)
	-- dead: his fall plays once from where he was (eased in over 0.15 s), then holds
	if F.death and CP.Has(F.death.c) then
		local e = now - F.death.t0
		local dw = math.clamp(e / 0.15, 0, 1)
		body = CP.Mix({ body, CP.Sample(F.death.c, e) }, { 1 - dw, dw })
	end
	-- the climb in / out over the top (in: full weight from the first frame - it starts from where he stood - and
	-- handed to the stance over its last 0.25 s; out: taken from the stance over 0.25 s, then held to the release)
	local os1, osT, osW = nil, 0, 0
	if F.out then
		if CP.Has(F.out.c) then
			local e = sNow - F.out.t0
			if e >= 0 then os1, osT, osW = F.out.c, math.min(e, CP.Len(F.out.c)), math.clamp(e / 0.25, 0, 1) end
		end
	elseif not dead then
		local ik, it = m:GetAttribute("InKind"), m:GetAttribute("InT")
		local c = ik and it and FOX.In[ik] and pick(FOX.In[ik], st.vs, math.floor(it))
		if c and CP.Has(c) then
			local e = sNow - it
			local L = CP.Len(c)
			if e >= 0 and e < L then os1, osT, osW = c, e, math.clamp((L - e) / 0.25, 0, 1) end
		end
	end
	if os1 and osW > 1e-3 then
		local clip = CP.Sample(os1, osT)
		if F.out and osW < 1 then body.Root = CFrame.Angles(0, yawY(clip.Root) - yawY(body.Root), 0) * body.Root end
		body = CP.Mix({ body, clip }, { 1 - osW, osW })
	end
	-- turning: the body follows the root's heading on a spring (climbing out, it squares up to the hole first)
	local hy = yawOf(hrp.CFrame)
	local ty = (F.out and F.face) or hy
	local err
	err, F.fv = spring(wrapA(F.fy - ty), F.fv, 0, 10, dt)
	F.fy = ty + err
	local D = A(0, wrapA(F.fy - hy), 0)
	-- the weapon's kick goes into his shoulder (settled in well under a second); a reload over the firing pose
	local rec = 0
	if shotT and not dead then rec = kickOf(st, m, sNow - shotT, 0.5, st.at and 1.8 or 1) end
	local rl, rlT, rlW = nil, 0, 0
	local v2 = st.reload and st.reload.v2
	if not dead and not knocked and not os1 and (want:sub(1, 7) == "FoxFire" or (v2 and ducking)) then rl, rlT, rlW = reloadOf(st, sNow) end
	local rlP = rl and CP.Sample(rl, rlT)
	v2 = rlP and st.reload and st.reload.v2
	local rlD, rlP0 = CFrame.identity, nil
	if v2 then
		rlP0 = rl0[rl] or CP.Sample(rl, 0); rl0[rl] = rlP0
	elseif rlP then
		rlD, rlP0 = reloadGrip(rl, rlP, rlW, S)
	end
	if rlP then
		body.Neck = body.Neck * CFrame.identity:Lerp(rlP0.Neck:Inverse() * rlP.Neck, rlW)
		body.Waist = body.Waist * CFrame.identity:Lerp(rlP0.Waist:Inverse() * rlP.Waist, rlW)
	end
	local breathe = math.sin(now * 1.9 + st.seed) * 0.006
	local rb = body.Root
	body.Root = nil
	local Troot = D * CFrame.new(rb.Position * S) * rb.Rotation
	local Twaist = body.Waist * A(0.07 * rec + breathe, 0, 0)
	body.Waist = nil
	if knocked then
		-- wounded in the hole: he slumps over the rifle, head down
		F.slump = math.min(1, (F.slump or 0) + dt * 2)
		Twaist = Twaist * A(-0.25 * F.slump, 0, 0.2 * F.slump)
		body.Neck = body.Neck * A(-0.35 * F.slump, 0.3 * F.slump, 0)
	else
		F.slump = 0
	end
	j.Root.Transform = Troot
	j.Waist.Transform = Twaist
	CP.Apply(j, body, S)
	-- the weapon: where the clip holds it (in the upper torso's frame), or a Panzerfaust carried / readied
	local LT = hrp.CFrame * j.Root.C0 * Troot * j.Root.C1:Inverse()
	local UT = LT * j.Waist.C0 * Twaist * j.Waist.C1:Inverse()
	local function sc(cf) return CFrame.new(cf.Position * S) * cf.Rotation end
	local Gl
	if st.at then
		local fw = math.clamp(F.w[fireClip(st)] or 0, 0, 1)
		Gl = sc(FAUST.Duck.cf):Lerp(sc(FAUST.Ready.cf), fw)
		if os1 and osW > 1e-3 then Gl = Gl:Lerp(sc(FAUST.Carry.cf), osW) end
	elseif body.Grip then
		Gl = sc(body.Grip)
	else
		Gl = sc(RIFLE.Low.cf)
	end
	F.G = Gl
	local Gt = Gl * CFrame.new(0, 0, 0.18 * S * rec) * A((st.auto and 0.12 or 0.25) * rec, 0, 0) * rlD
	-- the bolt, worked between shots, as in the open (a bolt rifle only)
	local bolt = nil
	if shotT and st.bolt and not st.at and want == "FoxFireBolt" and not dead and not v2 then
		local e = sNow - shotT
		if e > 0.25 and e < 1.15 then bolt = (e - 0.25) / 0.9 end
	end
	if bolt then
		local dip = math.sin(bolt * math.pi)
		Gt = Gt * CFrame.new(0, -0.08 * S * dip, 0.05 * S * dip) * A(-0.05 * dip, 0, 0.3 * dip)
	end
	if v2 then Gt = Gt:Lerp(sc(rlP.Grip), (rlP.G or 0) * rlW) end
	j.Grip.Transform = j.Grip.C0:Inverse() * Gt
	local gripW = UT * Gt
	if v2 then rlProps(st, st.reload, rlP, gripW) end
	spareUpdate(st, UT)
	if knocked and F.slump > 0.5 then
		freeArm(st, "R", 0.3, 0.12); freeArm(st, "L", 0.3, 0.12)
		return
	end
	-- the hands: on the weapon by IK, eased to the clip's own arm where it lets go (climbing, gestures, dying)
	local wR, wL = body.IKR or 1, body.IKL or 1
	if rlP then wR = wR + ((rlP.IKR or 1) - wR) * rlW; wL = wL + ((rlP.IKL or 1) - wL) * rlW end
	if st.hand.R then
		if bolt then
			local pull = math.sin(math.clamp(bolt * 1.25, 0, 1) * math.pi)
			arm(st, UT, "R", gripW * (st.hand.R.Position + Vector3.new(0.05 * S, 0.12 * S * pull, 0.22 * S * pull)), Vector3.new(0.7, -1, 0.3))
		else
			arm(st, UT, "R", gripW * st.hand.R.Position, Vector3.new(0.6, -1, 0.3))
		end
		lerpArm(st, "Right", rlP or body, 1 - wR)
	end
	if st.hand.L then
		arm(st, UT, "L", gripW * st.hand.L.Position, Vector3.new(-0.5, -1, 0.1))
		lerpArm(st, "Left", rlP or body, 1 - wL)
	end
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
	camNow = camPos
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
			m.Destroying:Connect(function()
				rlEnd(st)
				if st.spare then for _, c in st.spare.parts do c:Destroy() end; st.spare = nil end
				state[m] = nil
			end)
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
		-- in a foxhole: the hole's own clips (foxUpdate above)
		shotTrack(st, m, hrp, camPos)
		if st.reload then st.reload.applied = false end
		local hcfPrev = st.hcf
		st.hcf = hrp.CFrame
		if foxActive(st, m, hrp, S) then
			if not st.fox and hcfPrev then st.fsnap = { T = foxGrab(st), hcf = hcfPrev, t0 = now, dur = 0.2 } end
			foxUpdate(st, m, hrp, pose, now, dt, S)
			foxBlend(st, hrp, now)
			st.foxT = foxGrab(st, st.foxT); st.foxH = hrp.CFrame
			if st.reload and st.reload.props and not st.reload.applied then rlEnd(st) end
			continue
		end
		if st.fox then
			foxLeave(st, S)
			if st.foxT then st.fsnap = { T = st.foxT, hcf = st.foxH, t0 = now, dur = 0.35 } end
			st.foxT = nil
		end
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
		local wpPose = throwing and RIFLE.Throw or weaponPose(pose, st.at, st.auto)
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
		-- a reload over that (a Garand's: over the aim only; the v2 reloads: any stance but flat, fallen or throwing)
		local rl, rlT, rlW = nil, 0, 0
		local v2 = st.reload and st.reload.v2
		if not deadT and pose ~= "Knocked" and pose ~= "Prone" and not throwing and not st.loc then
			if (st.garand and (pose == "Aim" or pose == "Peek")) or v2 then rl, rlT, rlW = reloadOf(st, workspace:GetServerTimeNow()) end
		end
		local rlP = rl and CP.Sample(rl, rlT)
		v2 = rlP and st.reload and st.reload.v2
		if v2 then
			local P0 = rl0[rl] or CP.Sample(rl, 0); rl0[rl] = P0
			body.Neck = body.Neck * CFrame.identity:Lerp(P0.Neck:Inverse() * rlP.Neck, rlW)
			body.Waist = body.Waist * CFrame.identity:Lerp(P0.Waist:Inverse() * rlP.Waist, rlW)
		end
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
		if rt then recoil = kickOf(st, m, workspace:GetServerTimeNow() - rt, 0.4, st.at and 1.8 or 1) end
		G = G * CFrame.new(0, 0, 0.18 * S * recoil) * A((st.auto and 0.12 or 0.25) * recoil, 0, 0)
		-- a Garand's clip reload, over the aim (the same clip as in a foxhole)
		if rlP and not v2 then G = G * (reloadGrip(rl, rlP, rlW, S)) end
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
		if rt and st.bolt and not st.at and (pose == "Aim" or pose == "Peek") and not v2 then
			local e = workspace:GetServerTimeNow() - rt
			if e > 0.25 and e < 1.15 then bolt = (e - 0.25) / 0.9 end
		end
		if bolt then
			local dip = math.sin(bolt * math.pi)
			G = G * CFrame.new(0, -0.12 * S * dip, 0.05 * S * dip) * A(-0.08 * dip, 0, 0.35 * dip)
		end
		-- (the v2 reload's own hold of the weapon, by its weight track)
		if v2 then G = G:Lerp(CFrame.new(rlP.Grip.Position * S) * rlP.Grip.Rotation, (rlP.G or 0) * rlW) end
		j.Grip.Transform = j.Grip.C0:Inverse() * G
		local gripW = UT * G
		if v2 then rlProps(st, st.reload, rlP, gripW) end
		spareUpdate(st, UT)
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
			if rlP then lerpArm(st, "Right", rlP, (1 - (rlP.IKR or 1)) * rlW); lerpArm(st, "Left", rlP, (1 - (rlP.IKL or 1)) * rlW) end
		end
		foxBlend(st, hrp, now)
		if st.reload and st.reload.props and not st.reload.applied then rlEnd(st) end
	end
end)

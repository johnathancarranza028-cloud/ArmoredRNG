--[[
	ClipPlayer - plays the keyframed soldier clips (Squads.AnimClips, made in Blender) on R15 joints.

	CP.Sample(name, t)        -> { [joint] = CFrame } at time t seconds (loops wrap, one-shots hold the end)
	CP.SampleU(name, u)       -> the same at a phase u (0..1) of a looping clip
	CP.Len(name)              -> the clip's length in seconds;  CP.Stride(name) -> studs per cycle at RigScale 1
	CP.Mix(poses, weights)    -> one pose blended from several (weights needn't add up to 1)
	CP.Apply(joints, pose, s) -> writes a pose to Motor6D.Transform (s = the rig's scale, for Root's translation)

	Joint names are the R15 Motor6D names (Root, Waist, Neck, RightShoulder ... LeftAnkle). Root carries the
	pelvis translation (studs at RigScale 1). Frames are interpolated with Catmull-Rom on the quaternions, so the
	motion between the baked frames is as smooth as the curves it was made from.
]]
local Clips = require(script.Parent:WaitForChild("AnimClips"))
local CP = {}
CP.Joints = { "Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle" }
local cache = {}
-- decode a clip once: per joint, an array of {x,y,z,w} (and Root's translations)
local function get(name)
	local c = cache[name]
	if c then return c end
	local src = Clips[name]
	if not src then return nil end
	c = { N = src.N, fps = src.fps, loop = src.loop, stride = src.stride, Q = {}, P = {} }
	for j, arr in src.J do
		-- (a joint that holds still through the whole clip is stored as a single frame)
		if #arr == 3 and src.N > 0 then
			local one = arr
			arr = table.create((src.N + 1) * 3)
			for i = 0, src.N do arr[i * 3 + 1], arr[i * 3 + 2], arr[i * 3 + 3] = one[1], one[2], one[3] end
		end
		if j == "RootP" then
			for i = 0, src.N do c.P[i] = Vector3.new(arr[i * 3 + 1], arr[i * 3 + 2], arr[i * 3 + 3]) end
		else
			-- flat per-component arrays, each frame put in the same hemisphere as the one before (so sampling needs
			-- no sign checks except across a loop's wrap)
			local X, Y, Z, W = {}, {}, {}, {}
			for i = 0, src.N do
				local x, y, z = arr[i * 3 + 1], arr[i * 3 + 2], arr[i * 3 + 3]
				local w = math.sqrt(math.max(0, 1 - x * x - y * y - z * z))
				if i > 0 and x * X[i - 1] + y * Y[i - 1] + z * Z[i - 1] + w * W[i - 1] < 0 then x, y, z, w = -x, -y, -z, -w end
				X[i], Y[i], Z[i], W[i] = x, y, z, w
			end
			c.Q[j] = { X, Y, Z, W }
		end
	end
	cache[name] = c
	return c
end
CP.Get = get
function CP.Len(name) local c = get(name); return c and c.N / c.fps or 0 end
function CP.Stride(name) local c = get(name); return c and c.stride end
function CP.Has(name) return Clips[name] ~= nil end

-- Catmull-Rom through four samples (quaternions kept in one hemisphere first)
local function cr(a, b, c, d, t)
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
end
local function idx(c, i)
	if c.loop then return i % c.N end
	return math.clamp(i, 0, c.N)
end
local function sampleF(c, f)
	local i1 = math.floor(f)
	local t = f - i1
	local i0, i2, i3 = idx(c, i1 - 1), idx(c, i1 + 1), idx(c, i1 + 2)
	i1 = idx(c, i1)
	-- (the Catmull-Rom weights for this t, once for every joint)
	local t2, t3 = t * t, t * t * t
	local wa = 0.5 * (-t + 2 * t2 - t3)
	local wb = 0.5 * (2 - 5 * t2 + 3 * t3)
	local wc = 0.5 * (t + 4 * t2 - 3 * t3)
	local wd = 0.5 * (-t2 + t3)
	local out = {}
	for j, q in c.Q do
		local X, Y, Z, W = q[1], q[2], q[3], q[4]
		local bx, by, bz, bw = X[i1], Y[i1], Z[i1], W[i1]
		local ax, ay, az, aw = X[i0], Y[i0], Z[i0], W[i0]
		local cx, cy, cz, cw = X[i2], Y[i2], Z[i2], W[i2]
		local dx, dy, dz, dw = X[i3], Y[i3], Z[i3], W[i3]
		-- (across a loop's wrap the stored hemispheres can differ: line them up with b)
		if ax * bx + ay * by + az * bz + aw * bw < 0 then ax, ay, az, aw = -ax, -ay, -az, -aw end
		if cx * bx + cy * by + cz * bz + cw * bw < 0 then cx, cy, cz, cw = -cx, -cy, -cz, -cw end
		if dx * bx + dy * by + dz * bz + dw * bw < 0 then dx, dy, dz, dw = -dx, -dy, -dz, -dw end
		local x = wa * ax + wb * bx + wc * cx + wd * dx
		local y = wa * ay + wb * by + wc * cy + wd * dy
		local z = wa * az + wb * bz + wc * cz + wd * dz
		local w = wa * aw + wb * bw + wc * cw + wd * dw
		local m = math.sqrt(x * x + y * y + z * z + w * w)
		if m < 1e-6 then m = 1; w = 1 end
		if j == "Root" then
			local P = c.P
			local p = P[i0] * wa + P[i1] * wb + P[i2] * wc + P[i3] * wd
			out[j] = CFrame.new(p.X, p.Y, p.Z, x / m, y / m, z / m, w / m)
		else
			out[j] = CFrame.new(0, 0, 0, x / m, y / m, z / m, w / m)
		end
	end
	return out
end
function CP.Sample(name, t)
	local c = get(name)
	if not c then return nil end
	local f = t * c.fps
	if c.loop then f = f % c.N else f = math.clamp(f, 0, c.N) end
	return sampleF(c, f)
end
function CP.SampleU(name, u)
	local c = get(name)
	if not c then return nil end
	return sampleF(c, (u % 1) * c.N)
end
-- blend: lerp each joint in turn toward the next pose by its share of the weight so far
function CP.Mix(poses, weights)
	local out, acc = nil, 0
	for i, p in poses do
		local w = weights[i] or 0
		if p and w > 1e-4 then
			acc += w
			if not out then out = table.clone(p)
			else
				local k = w / acc
				for j, cf in p do out[j] = out[j] and out[j]:Lerp(cf, k) or cf end
			end
		end
	end
	return out
end
-- the same pose under the short names the cutscene actors use (A.pose): RS/RE/LS/LE, RH/RK/LH/LK, Waist, Neck,
-- Root (its translation in studs at RigScale 1 - a cutscene man about 3 studs tall is RigScale ~0.55)
local SHORT = { Root = "Root", Waist = "Waist", Neck = "Neck", RightShoulder = "RS", RightElbow = "RE", RightWrist = "RW",
	LeftShoulder = "LS", LeftElbow = "LE", LeftWrist = "LW", RightHip = "RH", RightKnee = "RK", RightAnkle = "RA",
	LeftHip = "LH", LeftKnee = "LK", LeftAnkle = "LA" }
function CP.Actor(pose)
	local out = {}
	for j, cf in pose do out[SHORT[j] or j] = cf end
	return out
end
-- a cutscene man's legs and arms over his own pose: the gait's joints blended in by w (0..1), the pelvis lean
-- going onto Root when the rig has one. Returns the pelvis height offset (studs, for a man `h` studs tall).
function CP.Blend(P, gaitName, u, w, h, joints)
	if w <= 1e-3 then return 0 end
	local G = CP.Actor(CP.SampleU(gaitName, u))
	for _, jn in joints or { "RH", "RK", "LH", "LK", "RS", "RE", "LS", "LE" } do
		if G[jn] then P[jn] = (P[jn] or CFrame.identity):Lerp(G[jn], w) end
	end
	P.Root = (P.Root or CFrame.identity):Lerp(G.Root.Rotation, w)
	return G.Root.Position.Y * ((h or 3) / 3) * 0.55 * w
end
function CP.Apply(joints, pose, s)
	for j, cf in pose do
		local mo = joints[j]
		if mo then
			if j == "Root" then mo.Transform = cf - cf.Position + cf.Position * (s or 1) else mo.Transform = cf end
		end
	end
end
return CP

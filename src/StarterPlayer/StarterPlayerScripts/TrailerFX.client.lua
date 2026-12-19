--[[
	TrailerFX - a towed trailer follows its tank (client). Today only the Crocodile has one.
	TankRig hangs a template's `Trailer` on a Motor6D "TrailerHitch" (Root -> TrailerBody, at the tow hitch) and each
	tyre on a Motor6D "TrailerAxle" (TrailerBody -> TrailerWheel, rim / hub / bolts / lugs welded to the tyre). The
	server keeps the trailer straight behind the hull; here, every frame, for trailers near the camera:
	  - the axle trails the hitch: it is pulled, not pushed, so on a turn it swings out and follows round, and when
	    the tank backs up it eases back in line instead of jack-knifing;
	  - it rests on the ground: both tyres feel for it with a ray (solid ground only, never a bush or a soldier) and
	    the trailer pitches about the hitch and rolls so they sit on it - no tyre sunk into a slope or hanging in air;
	  - the tyres roll by the distance the axle moved (one motor per tyre: rim, hub and bolts turn with it).
	Limits keep its nose clear of the tank's tail: 28 degrees of swing either way, 35 of pitch, 17 of roll - and less
	swing when its tail rides more than 15 degrees high (down to 16 at 30), where the nose would meet the rear deck.
	(Dec 2026, fix batch 2. Before, the trailer was welded rigid to the hull: 1.84 studs into the ground or 1.50 in
	the air on the course ramp.)
]]
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local MAX_YAW, MAX_PITCH, MAX_ROLL = math.rad(28), math.rad(35), math.rad(17)
local FAR = 350                 -- (further away it stays straight behind, as the server has it)
local trailers = {}

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.IgnoreWater = true
rp.RespectCanCollide = true

local function add(hm)
	if trailers[hm] or not hm:IsA("Motor6D") or hm.Name ~= "TrailerHitch" then return end
	local root, body = hm.Part0, hm.Part1
	if not (root and body) then return end
	local axles = {}
	local sum, half = Vector3.zero, 0
	for _, d in body:GetChildren() do
		if d:IsA("Motor6D") and d.Name == "TrailerAxle" and d.Part1 then
			-- (the tyre's centre in the hitch's own frame: body = hitch * C1^-1)
			local p = (hm.C1:Inverse() * d.C0).Position
			table.insert(axles, { M = d, C0 = d.C0, R = d:GetAttribute("R") or d.Part1.Size.Y / 2, Ang = 0, P = p })
			sum += p
			half = math.max(half, math.abs(p.X))
		end
	end
	if #axles == 0 then return end
	local v0 = sum / #axles
	trailers[hm] = { M = hm, C0 = hm.C0, Root = root, Model = root.Parent, Axles = axles, V0 = v0, Len = v0.Magnitude,
		LenH = Vector2.new(v0.X, v0.Z).Magnitude, Half = math.max(half, 0.3), Tilt = math.atan2(v0.Y, v0.Z) }
end

local function ground(x, z, top)
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -14, 0), rp)
	return hit and hit.Position.Y or nil
end

local function step(t, camPos)
	local hm = t.M
	if not hm.Parent or not t.Root.Parent or not t.Model or not t.Model:IsDescendantOf(workspace) then
		trailers[hm] = nil
		return
	end
	local hullH = t.Root.CFrame * t.C0                 -- the hitch, the hull's way round
	local H = hullH.Position
	if (H - camPos).Magnitude > FAR then
		if t.A then hm.C0 = t.C0; t.A = nil; t.LastHull = nil end
		return
	end
	-- (standing still - a parked tank, a wreck - it's already where it should be: no rays, no writes, but a look
	--  every half second in case the ground under it changed)
	local now = os.clock()
	if t.A and t.LastHull and t.LastHull:FuzzyEq(hullH, 1e-4) and now < (t.Check or 0) then return end
	t.LastHull = hullH
	t.Check = now + 0.4 + math.random() * 0.2
	local v0 = t.V0
	local restA = hullH:PointToWorldSpace(v0)
	local A = t.A or restA
	-- straight behind the hull, horizontally
	local hb = Vector3.new(-hullH.LookVector.X, 0, -hullH.LookVector.Z)
	if hb.Magnitude < 1e-3 then hb = Vector3.new(hullH.UpVector.X, 0, hullH.UpVector.Z) end
	hb = hb.Unit
	-- pulled after the hitch: the axle stays where it was and the drawbar turns toward it
	local d = Vector3.new(A.X - H.X, 0, A.Z - H.Z)
	local du = d.Magnitude > 1e-3 and d.Unit or hb
	-- (backing up: the hitch moves toward the axle - ease back in line rather than fold up)
	if t.H then
		local mv = Vector3.new(H.X - t.H.X, 0, H.Z - t.H.Z)
		local back = mv:Dot(du)
		if back > 0 then du = du:Lerp(hb, math.clamp(back * 0.6, 0, 1)); du = du.Magnitude > 1e-3 and du.Unit or hb end
	end
	local yaw = math.atan2(hb:Cross(du).Y, hb:Dot(du))
	if math.abs(yaw) > MAX_YAW then
		du = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(yaw, -MAX_YAW, MAX_YAW)):VectorToWorldSpace(hb)
	end
	local A2 = H + du * t.LenH
	-- feel the ground under each tyre
	local fwd = -du
	local right = fwd:Cross(Vector3.yAxis).Unit
	-- (each tyre rests on whatever is highest under its tread - felt at seven points front to back - so it rides up
	--  onto a log or a kerb instead of sinking into it)
	local top = math.max(H.Y, A2.Y) + 4
	local gl, gr
	for _, a in t.Axles do
		local w = A2 + right * a.P.X
		local R = a.R
		local need
		for k = -3, 3 do
			local dx = k * 0.3 * R
			local p = w + fwd * dx
			local g = ground(p.X, p.Z, top)
			if g then
				local c = g + math.sqrt(R * R - dx * dx)
				if not need or c > need then need = c end
			end
		end
		if a.P.X > 0 then gr = need else gl = need end
	end
	local axleY
	if gl and gr then axleY = (gl + gr) / 2
	elseif gl or gr then axleY = gl or gr
	else axleY = restA.Y end
	local roll = 0
	if gl and gr then roll = math.asin(math.clamp((gr - gl) / (2 * t.Half), -1, 1)) end
	-- the rigid trailer: hitch -> axle at its own length, tilted as it was built, rolled onto both tyres
	-- (the axle at its own distance from the hitch, at the height the ground wants)
	local dy = math.clamp(axleY - H.Y, -t.Len * 0.9, t.Len * 0.9)
	local dir = (du * math.sqrt(t.Len * t.Len - dy * dy) + Vector3.new(0, dy, 0)).Unit
	local F1 = CFrame.lookAt(H, H - dir)
	local T = F1 * CFrame.Angles(t.Tilt, 0, 0) * CFrame.Angles(0, 0, roll)
	local rel = hullH:ToObjectSpace(T)
	local rx, ry, rz = rel:ToEulerAnglesYXZ()
	rx = math.clamp(rx, -MAX_PITCH, MAX_PITCH)
	local yawLim = MAX_YAW
	if rx < -math.rad(15) then yawLim = math.max(math.rad(16), MAX_YAW - 0.8 * (-rx - math.rad(15))) end
	rel = CFrame.fromEulerAnglesYXZ(rx, math.clamp(ry, -yawLim, yawLim), math.clamp(rz, -MAX_ROLL, MAX_ROLL))
	hm.C0 = t.C0 * rel
	local newA = (hullH * rel):PointToWorldSpace(v0)
	-- roll the tyres by how far the axle went (forward = toward the hitch)
	if t.A then
		local f = Vector3.new(H.X - newA.X, 0, H.Z - newA.Z)
		f = f.Magnitude > 1e-3 and f.Unit or fwd
		local dist = math.clamp((newA - t.A):Dot(f), -3, 3)
		for _, a in t.Axles do
			a.Ang = (a.Ang - dist / a.R) % (math.pi * 2)
			a.M.C0 = a.C0 * CFrame.Angles(a.Ang, 0, 0)
		end
	end
	t.A = newA
	t.H = H
end

-- (TankRig tags each hitch: found by the tag, not by listening to every instance added to the workspace - a
--  battle adds thousands a minute, and each one ran this check. Perf3, 10 Dec 2026)
for _, d in CollectionService:GetTagged("TrailerHitch") do task.defer(add, d) end
CollectionService:GetInstanceAddedSignal("TrailerHitch"):Connect(function(d) task.defer(add, d) end)

-- (a render-step binding, not PreRender: a tank that the server moves has its replicated pose applied after the
--  PreRender event but before the bound steps, so on PreRender the trailer was posed on last frame's hull - up to
--  0.35 studs off over bumps)
local lastFilter = 0
RunService:BindToRenderStep("TrailerFX", Enum.RenderPriority.Camera.Value - 1, function()
	if not next(trailers) then return end
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	-- (the rays' filter, refreshed twice a second rather than built every frame)
	local now = os.clock()
	if now - lastFilter > 0.5 then
		lastFilter = now
		local ex = {}
		local sq = workspace:FindFirstChild("Squads"); if sq then table.insert(ex, sq) end
		local ch = Players.LocalPlayer and Players.LocalPlayer.Character; if ch then table.insert(ex, ch) end
		for _, t in trailers do if t.Model then table.insert(ex, t.Model) end end
		rp.FilterDescendantsInstances = ex
	end
	for _, t in trailers do step(t, camPos) end
end)

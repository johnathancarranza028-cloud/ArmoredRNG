--[[
	AACrewClient - the crews of every anti-aircraft gun (the emplacements, ours and the enemy's, and the self-
	propelled AA), drawn and animated here on each client; the server only knows the gun.
	  * the layer stands behind the mount, hands on the handles and his eye at the sight - he goes round with the
	    mount as it traverses and leans back with it as it elevates; a shudder through him while it's firing
	  * the loader stands at its side with the next clip / round ready, watching the sky; when the gun needs
	    feeding (AAReload from the server - every round, for the heavy 76 / 88) he goes down to the box for
	    a clip, up over the gun and slams it into the feed (the Blender clips AAGunner / AAReady / AALoad)
	  * gun knocked out (Destroyed): both go down
	The men are real soldiers of the gun's side (Squads.CrewSoldiers, the CrewFaction attribute), standing on
	whatever is under them - the ground in a gun pit, the deck or bed of a vehicle.
]]
local RunService = game:GetService("RunService")
local CS = game:GetService("CollectionService")
local Players = game:GetService("Players")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local SOLDIERS = SQ:WaitForChild("CrewSoldiers")
local CP = require(SQ:WaitForChild("ClipPlayer"))
local cam = workspace.CurrentCamera
local folder = Instance.new("Folder"); folder.Name = "AACrews"; folder.Parent = workspace
local FALLBACK = { UK = "US", Hungary = "Germany", Italy = "Germany", Finland = "Germany", Romania = "Germany" }
local HEAVY = { AA_YaG10 = true, AA_Sdkfz8_Flak18 = true }
local ALL = { "Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle" }
local LOAD_LEN = CP.Len("AALoad")
-- the men are sized to the gun: its model length against the real thing's (metres), a man 1.75 m tall (the
-- soldier figure is 3.19 studs to the hip-root at rig scale 1... 3.2 studs tall as the infantry are drawn)
local REAL_LEN = { AA_Light_Japan = 3.1, AAGun = 5.0, EnemyAA = 5.0, AA_Light_US = 3.6, AA_Light_Germany = 3.2, AA_Heavy_Germany = 5.8, AA_Heavy_USSR = 4.3, AA_GAZ_4M = 5.3, AA_GAZ_DShK = 5.3, AA_GAZ_72K = 5.3, AA_ZIS12 = 6.1, AA_YaG10 = 8.6,
	AA_US = 6.5, AA_US_M13 = 6.5, AA_US_M15 = 6.5, AA_Germany = 6.85, AA_Sdkfz62 = 6.3, AA_Ostwind = 5.9, AA_Wirbelwind = 5.9,
	AA_Sdkfz8_Flak18 = 7.35, AA_JP_Type98 = 5.4, AA_JP_Type2 = 5.4, AA_JP_Type96 = 5.4, AA_JP_TaSe = 4.1, AA_JP_SoKi = 4.1 }
-- the height of the elevation trunnions above the ground on the real gun (metres): the surest measure of a
-- gun's size, whatever its carriage looks like
local TRUNNION = { AA_Light_Japan = 1.25, AA_Light_US = 1.45, AA_Light_Germany = 1.15, AA_Heavy_Germany = 1.75, AA_Heavy_USSR = 1.9, AAGun = 1.45, EnemyAA = 1.45 }
local SIDE_LAYER = { AA_Heavy_Germany = true, AA_Heavy_USSR = true }
-- guns whose layer SITS, on the mount itself (he turns with it): the M45 quad .50 gunner sits inside the turret
-- between the two pairs of guns behind the armour shield; the 3.7 cm Flak 37 layer sits on his seat alongside
-- the cradle on its left. Pos: the seat, in the turning mount's frame (-Z = the barrels); LoaderX: the loader's
-- side when the layer's seat takes the left
local SEATED = {
	AA_Light_US = { Gunner = Vector3.new(0, 0.38, 0.62) },
	AA_Light_Germany = { Gunner = Vector3.new(-1.22, 0.42, 0.15), LoaderRight = true },
	-- the Type 96 triple: the traverse layer in the left seat at his handwheel (the elevation layer's seat on the
	-- right is taken by the loader's side - he stands there with the next magazines)
	AA_Light_Japan = { Gunner = Vector3.new(-1.12, 0.46, 0.5), LoaderRight = true },
}
local function crewScale(m)
	local tid = m:GetAttribute("TankId") or m.Name
	local root = m:FindFirstChild("Root")
	local yj = root and root:FindFirstChild("AAYawJoint")
	local pj = yj and yj.Part1 and yj.Part1:FindFirstChild("AAPitchJoint")
	if TRUNNION[tid] and pj and m:GetAttribute("Type") ~= "SPAA" then
		local trun = (yj.Part1.CFrame * pj.C0).Position
		local h = trun.Y - root.Position.Y
		if h > 0.3 then return math.clamp((h / TRUNNION[tid]) * 1.75 / 3.2, 0.45, 1.2) end
	end
	local real = REAL_LEN[m:GetAttribute("TankId") or ""] or REAL_LEN[m.Name]
	if not real then return 1 end
	local root = m:FindFirstChild("Root") or m.PrimaryPart
	local _, size = m:GetBoundingBox()
	local len = size.Z
	if root then
		-- (the length along the vehicle / gun, whichever way it is turned)
		local cf = root.CFrame
		local lo, hi = math.huge, -math.huge
		for _, q in m:GetDescendants() do
			if q:IsA("BasePart") and not q:GetAttribute("AAMount") and q.Parent and q.Parent.Name ~= "Pit" then
				local z = cf:PointToObjectSpace(q.Position).Z
				lo = math.min(lo, z - q.Size.Magnitude * 0.3); hi = math.max(hi, z + q.Size.Magnitude * 0.3)
			end
		end
		if hi > lo then len = hi - lo end
	end
	return math.clamp((len / real) * 1.75 / 3.2, 0.55, 1.1)
end
local FAR = 300

local function A(x, y, z) return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0)) end
local function makeMan(fac, role, k)
	local tpl = SOLDIERS:FindFirstChild(fac or "") or SOLDIERS:FindFirstChild(FALLBACK[fac] or "") or SOLDIERS:FindFirstChild("Germany")
	local m = tpl:Clone()
	m.Name = role
	if k and math.abs(k - 1) > 0.02 then m:ScaleTo(m:GetScale() * k) end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then hum.EvaluateStateMachine = false end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = false; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true end
	end
	m.HumanoidRootPart.Anchored = true
	-- the loader's next clip of rounds, in his hands
	if role == "Loader" then
		local rh = m:FindFirstChild("RightHand")
		if rh then
			local s = m:GetScale() / 0.55
			local clip = Instance.new("Part"); clip.Name = "Clip"; clip.Size = Vector3.new(0.9, 0.28, 0.22) * s
			clip.Color = Color3.fromRGB(176, 140, 64); clip.Material = Enum.Material.Metal
			clip.CanCollide = false; clip.CanQuery = false; clip.CanTouch = false; clip.Massless = true; clip.Anchored = false
			local w = Instance.new("Weld"); w.Part0 = rh; w.Part1 = clip; w.C0 = CFrame.new(-0.42 * s, 0.02, -0.12 * s); w.Parent = clip
			clip.Parent = m
		end
	end
	local J = {}
	for _, d in m:GetDescendants() do if d:IsA("Motor6D") then J[d.Name] = d end end
	return m, J
end
local function pose(J, p, s)
	for _, jn in ALL do
		local j = J[jn]
		if j then
			local cf = p[jn]
			if not cf then j.Transform = CFrame.identity
			elseif jn == "Root" then j.Transform = cf.Rotation + cf.Position * s
			else j.Transform = cf end
		end
	end
end

local guns = {}   -- model -> state
local function drop(m)
	local st = guns[m]
	if not st then return end
	for _, man in st.Men do man.M:Destroy() end
	guns[m] = nil
end
local function attach(m)
	if guns[m] or not m:IsA("Model") then return end
	local fac = m:GetAttribute("CrewFaction")
	if not fac then
		-- (the server sets it right after tagging: as soon as it arrives)
		if not m:GetAttribute("_crewWait") then
			local c; c = m:GetAttributeChangedSignal("CrewFaction"):Connect(function() c:Disconnect(); attach(m) end)
		end
		return
	end
	local yaw, pitch = m:FindFirstChild("AAYaw", true), m:FindFirstChild("AAPitch", true)
	if not (yaw and pitch) then return end
	local st = { Model = m, Yaw = yaw, Pitch = pitch, Men = {}, Heavy = HEAVY[m:GetAttribute("TankId") or ""] == true,
		Vehicle = m:GetAttribute("Type") == "SPAA" and m:FindFirstChild("Root") ~= nil, Root = m:FindFirstChild("Root"),
		Shot = m:GetAttribute("AAShot"), ShotAt = -99, LoadAt = -99 }
	-- what the men stand on: on a vehicle its deck / bed (anything but the mount itself, which turns); at an
	-- emplacement the ground (never up on the carriage or the sandbags)
	local ex = { folder }
	if m:GetAttribute("Type") == "SPAA" then
		for _, q in m:GetDescendants() do if q:IsA("BasePart") and q:GetAttribute("AAMount") then table.insert(ex, q) end end
	else
		table.insert(ex, m)
	end
	st.Ex = ex
	local k = crewScale(m)
	-- (an emplacement: each man's place worked out from the mount itself, in the turning mount's own frame
	--  (-Z = the barrels) - the layer just clear of the breech behind it, the loader clear of its left side -
	--  so nobody stands inside the gun or pressed up against the other man)
	if not st.Vehicle then
		local ycf = yaw.CFrame
		local root = m:FindFirstChild("Root")
		local gy = root and root.Position.Y or (ycf.Position.Y - 1)
		local tall = ycf.Position.Y - gy
		local lo, hi = Vector3.one * 1e9, -Vector3.one * 1e9
		for _, q in m:GetDescendants() do
			-- the mount, and anything of the carriage standing up at a man's height (the pedestal, the
			-- breech, the seats) - not the outriggers / cruciform arms lying on the ground, nor the pit
			if q:IsA("BasePart") and q.Transparency < 1 and not (q.Parent and q.Parent.Name == "Pit") then
				local top = q.Position.Y + q.Size.Magnitude * 0.35
				local near = (Vector3.new(q.Position.X, 0, q.Position.Z) - Vector3.new(ycf.Position.X, 0, ycf.Position.Z)).Magnitude < 4.5 * math.max(tall, 1)
				if q:GetAttribute("AAMount") or (near and top > gy + tall * 0.55) then
					for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
						local c = ycf:PointToObjectSpace((q.CFrame * CFrame.new(q.Size.X / 2 * sx, 0, q.Size.Z / 2 * sz)).Position)
						lo = lo:Min(c); hi = hi:Max(c)
					end end
				end
			end
		end
		if hi.X > lo.X then
			local half = 0.45 * k     -- (half a man's depth at this scale: the figure is ~0.9 studs deep at k = 1)
			local tid = m:GetAttribute("TankId") or m.Name
			if SIDE_LAYER[tid] then
				-- heavy flak: the layer at the left of the cradle at his handwheels, the loader at the breech
				-- (behind it, a little to the right, ready to ram the next round)
				st.Off = {
					Gunner = Vector3.new(lo.X - half - 0.1, 0, math.clamp(hi.Z * 0.2, 0, 1)),
					Loader = Vector3.new(math.clamp(hi.X * 0.35, 0.3, 1.2), 0, hi.Z + half + 0.15),
				}
			else
				-- light AA: the layer behind the breech at the sights, the loader at the left with the clips
				st.Off = {
					Gunner = Vector3.new(0, 0, math.max(hi.Z, 0.5) + half + 0.1),
					Loader = Vector3.new(lo.X - half - 0.25, 0, math.clamp(hi.Z * 0.3, 0, 1)),
				}
			end
			local seat = SEATED[tid]
			if seat then
				st.Seat = { Gunner = seat.Gunner }
				if seat.LoaderRight then st.Off.Loader = Vector3.new(hi.X + half + 0.25, 0, math.clamp(hi.Z * 0.3, 0, 1)) end
			end
		end
	end
	for _, role in { "Gunner", "Loader" } do
		local man, J = makeMan(fac, role, k)
		man.Parent = folder
		table.insert(st.Men, { M = man, J = J, Role = role, S = man:GetScale(), Phase = math.random() * 3, Foot = nil, NextRay = 0 })
	end
	guns[m] = st
	m:GetAttributeChangedSignal("AAShot"):Connect(function()
		st.ShotAt = os.clock()
		-- (the heavy guns: every round is loaded by hand)
		if st.Heavy and os.clock() - st.LoadAt > LOAD_LEN * 0.8 then st.LoadAt = os.clock() + 0.25 end
	end)
	m:GetAttributeChangedSignal("AAReload"):Connect(function()
		if os.clock() - st.LoadAt > LOAD_LEN * 0.8 then st.LoadAt = os.clock() end
	end)
	m.AncestryChanged:Connect(function(_, parent) if not parent then drop(m) end end)
end
for _, m in CS:GetTagged("AAMount") do task.defer(attach, m) end
CS:GetInstanceAddedSignal("AAMount"):Connect(function(m) task.defer(attach, m) end)
-- (a destroyed gun loses its tag but keeps its crew, lying where they fell, until the wreck goes)

local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
local function footAt(st, p)
	local ex = table.clone(st.Ex)
	for _, pl in Players:GetPlayers() do if pl.Character then table.insert(ex, pl.Character) end end
	local f = workspace:FindFirstChild("SupportFX"); if f then table.insert(ex, f) end
	rp.FilterDescendantsInstances = ex
	rp.RespectCanCollide = false
	local h = workspace:Raycast(p + Vector3.new(0, 2.6, 0), Vector3.new(0, -9, 0), rp)
	return h and h.Position.Y
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local cp = cam.CFrame.Position
	for m, st in guns do
		if not m.Parent then drop(m); continue end
		local shown = m:IsDescendantOf(workspace)
		for _, man in st.Men do
			local want = shown and folder or nil
			if man.M.Parent ~= want then man.M.Parent = want end
		end
		if not shown then continue end
		local dead = m:GetAttribute("Destroyed") == true
		local pv = st.Yaw.Position
		local far = (pv - cp).Magnitude > FAR
		if dead and st.DeadDone then continue end
		-- the gun's bearing (the barrel, flattened) and elevation
		local look = st.Pitch.CFrame.LookVector
		local fwd = Vector3.new(look.X, 0, look.Z)
		if fwd.Magnitude < 0.05 then fwd = st.LastFwd or Vector3.new(0, 0, -1) end
		fwd = fwd.Unit; st.LastFwd = fwd
		local right = fwd:Cross(Vector3.yAxis)
		local elev = math.clamp(math.asin(math.clamp(look.Y, -1, 1)), 0, 1.4)
		local firing = now - st.ShotAt < 0.18
		for _, man in st.Men do
			local s = man.S
			local spot, face
			if st.Off then
				local ycf = st.Yaw.CFrame
				local yr = Vector3.new(ycf.RightVector.X, 0, ycf.RightVector.Z)
				yr = yr.Magnitude > 0.05 and yr.Unit or -right
				local yb = yr:Cross(Vector3.yAxis)   -- (the mount's +Z, flattened: back from the barrels)
				local o = st.Off[man.Role]
				spot = pv + yr * o.X + yb * o.Z
				-- (the layer faces along the barrels; a loader at the side faces the gun, one at the breech faces forward)
				face = (man.Role == "Gunner" or o.X > -0.01) and -yb or yr
			elseif man.Role == "Gunner" then
				spot = pv - fwd * (1.25 * s / 0.55); face = fwd
			elseif st.Vehicle then
				-- (on a vehicle the loader keeps his place on the deck - behind the mount, off to one side - and doesn't
				--  go round with it, which would carry him out over the side)
				local rc = st.Root.CFrame
				local vf = Vector3.new(rc.LookVector.X, 0, rc.LookVector.Z).Unit
				spot = pv - vf * (1.75 * s / 0.55) + vf:Cross(Vector3.yAxis) * (0.6 * s / 0.55); face = vf
			else
				spot = pv - right * (1.75 * s / 0.55) + fwd * 0.15; face = right
			end
			-- the deck / ground under him (looked for a few times a second; a moving vehicle carries him meanwhile)
			if not far and (now >= man.NextRay or not man.Foot) then
				man.NextRay = now + 0.25
				local y = footAt(st, spot)
				man.Foot = (y and (y - pv.Y)) or man.Foot or -2
			end
			local feet = Vector3.new(spot.X, pv.Y + (man.Foot or -2), spot.Z)
			local hrpCF = CFrame.lookAt(feet, feet + face) * CFrame.new(0, 3.19 * s, 0)
			local seatPos = st.Seat and st.Seat[man.Role]
			if seatPos then
				local ycf = st.Yaw.CFrame
				local wp = ycf:PointToWorldSpace(seatPos)
				local f2 = Vector3.new(-ycf.LookVector.X, 0, -ycf.LookVector.Z)
				f2 = f2.Magnitude > 0.05 and -f2.Unit or face
				-- (the pelvis on the seat: the root sits a little above the seat's surface)
				hrpCF = CFrame.lookAt(wp, wp + f2) * CFrame.new(0, 0.55 * s, 0)
			end
			if dead then
				-- knocked down beside the gun: a death fall, then left lying
				man.DeadAt = man.DeadAt or now
				local t = now - man.DeadAt
				man.M.HumanoidRootPart.CFrame = hrpCF
				pose(man.J, CP.Sample(man.Role == "Gunner" and "DeathBack" or "DeathSide", t), s)
				local c = man.M:FindFirstChild("Clip"); if c then c.LocalTransparencyModifier = 1 end
				if t > 2 then st.DeadDone = true end
				continue
			end
			man.M.HumanoidRootPart.CFrame = hrpCF
			if far then continue end
			if man.Role == "Gunner" then
				local p = CP.Sample("AAGunner", now + man.Phase)
				pose(man.J, p, s)
				-- (leaning back with the gun as it elevates, arms up with the handles)
				local J = man.J
				if J.Waist then J.Waist.Transform = J.Waist.Transform * CFrame.Angles(elev * 0.38, 0, 0) end
				if J.Neck then J.Neck.Transform = J.Neck.Transform * CFrame.Angles(elev * 0.3, 0, 0) end
				for _, n in { "RightShoulder", "LeftShoulder" } do
					if J[n] then J[n].Transform = J[n].Transform * CFrame.Angles(elev * 0.5, 0, 0) end
				end
				if st.Seat and st.Seat.Gunner then
					local J = man.J
					for _, n in { "RightHip", "LeftHip" } do if J[n] then J[n].Transform = CFrame.Angles(math.rad(88), 0, math.rad(n == "RightHip" and -6 or 6)) end end
					for _, n in { "RightKnee", "LeftKnee" } do if J[n] then J[n].Transform = CFrame.Angles(math.rad(-84), 0, 0) end end
					for _, n in { "RightAnkle", "LeftAnkle" } do if J[n] then J[n].Transform = CFrame.Angles(math.rad(-4), 0, 0) end end
					if J.Root then J.Root.Transform = CFrame.identity end
				end
				-- the mount hammering away under his hands: the jolt goes into his arms and shoulders (not his hips)
				if firing then
					local kick = CFrame.Angles(math.rad(1.5 + math.random() * 2.5), 0, 0)
					for _, n in { "RightShoulder", "LeftShoulder" } do
						if J[n] then J[n].Transform = J[n].Transform * kick end
					end
					if J.Neck then J.Neck.Transform = J.Neck.Transform * CFrame.Angles(math.rad(math.random() * 1.2), 0, 0) end
				end
			else
				local since = now - st.LoadAt
				local c = man.M:FindFirstChild("Clip")
				if since >= 0 and since < LOAD_LEN then
					local u = since / LOAD_LEN
					pose(man.J, CP.Sample("AALoad", since), s)
					-- (the clip goes into the feed as he slams it down; he takes the next from the box)
					if c then c.LocalTransparencyModifier = (u > 0.55 and u < 0.9) and 1 or 0 end
				else
					pose(man.J, CP.Sample("AAReady", now + man.Phase), s)
					if c then c.LocalTransparencyModifier = 0 end
				end
			end
		end
	end
end)

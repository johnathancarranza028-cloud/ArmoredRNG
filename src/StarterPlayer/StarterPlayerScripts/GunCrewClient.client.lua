--[[
	GunCrewClient — the crew that serves the 8.8 cm Flak (drawn on each client; the server only knows the gun).
	  • four men on the gun platform, riding round with it as it traverses:
	      layer (elevation, left of the breech), layer (traverse, right), the loader behind the breech with a
	      round in his arms, and the gun commander off to the side with his binoculars up
	  • idle: breathing, the commander sweeping the horizon, the layers working their handwheels as the gun moves
	  • each shot (ShotT): everyone flinches from the blast, the loader steps up and rams the next round home,
	    swings back for another, and the layers settle back on their wheels
	  • gun knocked out (Destroyed): the crew are thrown down beside it
	The figures are posed through their own joints (Motor6D.Transform), so nothing here costs the server.
]]
local RunService = game:GetService("RunService")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local TEMPLATE = SQ:WaitForChild("GunCrew")
local folder = Instance.new("Folder"); folder.Name = "GunCrews"; folder.Parent = workspace

-- where each man stands, in the gun's frame (studs at the 88's size: x right, z toward the rear), facing (yaw)
local CREW = {
	Flak88 = {
		{ Role = "LayerE", At = Vector3.new(-1.25, 0, 0.9), Yaw = 0 },
		{ Role = "LayerT", At = Vector3.new(1.25, 0, 0.9), Yaw = 0 },
		{ Role = "Loader", At = Vector3.new(0, 0, 3.6), Yaw = 0 },
		{ Role = "Commander", At = Vector3.new(-3.6, 0, 2.2), Yaw = math.rad(-12) },
	},
}
local HIP = 1.76                -- the figure's root above its feet

local function joint(model, part, name)
	local p = model:FindFirstChild(part)
	return p and p:FindFirstChild(name)
end
local function makeMan(role)
	local m = TEMPLATE:Clone()
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.EvaluateStateMachine = false
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		local an = hum:FindFirstChildOfClass("Animator"); if an then an:Destroy() end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Anchored = false; d.Massless = true end
	end
	m.HumanoidRootPart.Anchored = true
	m.Name = role
	-- the loader carries an 88 round
	if role == "Loader" then
		local rh = m:FindFirstChild("RightHand")
		if rh then
			local shell = Instance.new("Part"); shell.Name = "Round"; shell.Size = Vector3.new(0.22, 0.22, 1.35)
			shell.Color = Color3.fromRGB(181, 146, 72); shell.Material = Enum.Material.Metal
			shell.CanCollide = false; shell.CanQuery = false; shell.Massless = true
			local tip = Instance.new("SpecialMesh"); tip.MeshType = Enum.MeshType.Cylinder; tip.Scale = Vector3.new(1, 1, 1)
			shell.Shape = Enum.PartType.Cylinder; shell.Size = Vector3.new(1.35, 0.24, 0.24)
			local w = Instance.new("Weld"); w.Part0 = rh; w.Part1 = shell; w.C0 = CFrame.new(-0.25, -0.1, -0.2) * CFrame.Angles(0, math.rad(90), 0)
			w.Parent = shell; shell.Parent = m
		end
	end
	local J = {
		Root = joint(m, "LowerTorso", "Root"), Waist = joint(m, "UpperTorso", "Waist"), Neck = joint(m, "Head", "Neck"),
		RS = joint(m, "RightUpperArm", "RightShoulder"), LS = joint(m, "LeftUpperArm", "LeftShoulder"),
		RE = joint(m, "RightLowerArm", "RightElbow"), LE = joint(m, "LeftLowerArm", "LeftElbow"),
		RH = joint(m, "RightUpperLeg", "RightHip"), LH = joint(m, "LeftUpperLeg", "LeftHip"),
		RK = joint(m, "RightLowerLeg", "RightKnee"), LK = joint(m, "LeftLowerLeg", "LeftKnee"),
	}
	return m, J
end
local function A(x, y, z) return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0)) end
local function set(j, cf) if j then j.Transform = cf end end
-- the loader's drill and the kneeling legs are keyframed clips (Squads.AnimClips, made in Blender: Ram88, Kneel)
local CP = require(SQ:WaitForChild("ClipPlayer"))
local function play(J, pose, s, only)
	for jn, cf in CP.Actor(pose) do
		if not only or only[jn] then
			if jn == "Root" then cf = cf - cf.Position + cf.Position * s end
			set(J[jn], cf)
		end
	end
end
local LEGS = { RH = true, RK = true, LH = true, LK = true, Root = true }

local guns = {}       -- model -> state
local function attach(model)
	if guns[model] then return end
	local layout = CREW[model:GetAttribute("TankId") or ""]
	local root = model:FindFirstChild("Root")
	if not layout or not root then return end
	local scale = model:GetScale()
	local st = { Model = model, Root = root, Men = {}, Shot = model:GetAttribute("ShotT"), ShotAt = -99, Dead = false, Scale = scale }
	local cf, size = model:GetBoundingBox()
	st.Foot = root.Position.Y - (cf.Position.Y - size.Y / 2)
	for _, c in layout do
		local m, J = makeMan(c.Role)
		m.Parent = folder
		table.insert(st.Men, { M = m, J = J, C = c, Phase = math.random() * 6, FallDir = math.random() < 0.5 and -1 or 1 })
	end
	guns[model] = st
	model.AncestryChanged:Connect(function(_, parent)
		if parent then return end
		for _, man in st.Men do man.M:Destroy() end
		guns[model] = nil
	end)
end
local function scan(c)
	if c:IsA("Model") and c:GetAttribute("TankId") and CREW[c:GetAttribute("TankId")] then task.defer(attach, c) end
end
local squads = workspace:WaitForChild("Squads")
for _, d in squads:GetDescendants() do scan(d) end
squads.DescendantAdded:Connect(scan)

-- the gun's frame on the ground: position under the turret, facing where the barrel points (flattened)
local function gunFrame(st)
	local model = st.Model
	local tb = model:FindFirstChild("TurretBase", true)
	local barrel = model:FindFirstChild("Barrel", true)
	local origin = (tb or st.Root).Position
	local fwd = barrel and barrel.CFrame.LookVector or st.Root.CFrame.LookVector
	fwd = Vector3.new(fwd.X, 0, fwd.Z)
	if fwd.Magnitude < 0.1 then fwd = Vector3.new(0, 0, -1) end
	local ground = st.Root.Position.Y - st.Foot
	return CFrame.lookAt(Vector3.new(origin.X, ground, origin.Z), Vector3.new(origin.X, ground, origin.Z) + fwd.Unit)
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local cam = workspace.CurrentCamera
	for model, st in guns do
		if not model.Parent then continue end
		-- far away: don't bother posing
		local far = cam and (cam.CFrame.Position - st.Root.Position).Magnitude > 260
		local shot = model:GetAttribute("ShotT")
		if shot and shot ~= st.Shot then st.Shot = shot; st.ShotAt = now end
		local dead = model:GetAttribute("Destroyed") == true
		if dead and not st.Dead then st.Dead = true; st.DeadAt = now end
		local frame = gunFrame(st)
		local k = st.Scale / 0.8                       -- positions were laid out at the 88's (80%) size
		local ts = now - st.ShotAt                     -- time since the last shot
		local flinch = ts < 0.6 and math.sin(math.min(ts / 0.6, 1) * math.pi) or 0
		for _, man in st.Men do
			local c, J = man.C, man.J
			local at = frame * CFrame.new(c.At * k) * CFrame.Angles(0, c.Yaw, 0)
			local rootCF = at * CFrame.new(0, HIP, 0)
			if st.Dead then
				-- thrown down beside the gun, and they stay down
				local f = math.clamp((now - st.DeadAt) / 0.5, 0, 1)
				rootCF = at * CFrame.new(man.FallDir * f * 1.2, HIP * (1 - f) + 0.45 * f, f * 0.6) * A(-85 * f, 0, man.FallDir * 20 * f)
				man.M.HumanoidRootPart.CFrame = rootCF
				continue
			end
			man.M.HumanoidRootPart.CFrame = rootCF
			if far then continue end
			local br = math.sin(now * 1.6 + man.Phase) * 1.5      -- breathing
			-- everyone: a flinch from the blast (head down, shoulders up)
			local duck = flinch * 18
			set(J.Neck, A(-duck * 0.8 + br * 0.3, 0, 0))
			if c.Role == "LayerE" or c.Role == "LayerT" then
				-- seated low at the wheels (on the platform), hands on the handwheel, cranking as the gun moves
				local crank = now * 4 + man.Phase
				set(J.Root, CFrame.new(0, -0.55, 0) * A(-8 - duck * 0.3, 0, 0))
				set(J.Waist, A(-14 + br, c.Role == "LayerE" and 25 or -25, 0))
				set(J.RH, A(70, 0, 0)); set(J.LH, A(70, 0, 0)); set(J.RK, A(-75, 0, 0)); set(J.LK, A(-75, 0, 0))
				set(J.RS, A(60 + math.sin(crank) * 18, 0, math.cos(crank) * 8))
				set(J.LS, A(60 - math.sin(crank) * 18, 0, -math.cos(crank) * 8))
				set(J.RE, A(30, 0, 0)); set(J.LE, A(30, 0, 0))
			elseif c.Role == "Loader" then
				-- the loading cycle: after a shot he steps in (0.6 s), rams the round home (1.2 s), steps back with
				-- his arms empty (1.8 s), takes the next round from behind (to 3.6 s), and waits ready
				-- the drill (3.6 s): steps up to the breech with the round, rams it home, steps back empty, turns to
				-- take the next round from behind and stands ready - his feet stepping where the body goes
				play(J, CP.Sample("Ram88", math.min(ts, 3.6)), 0.55 * k)
				local round = man.M:FindFirstChild("Round")
				if round then round.Transparency = (ts > 1.2 and ts < 2.6) and 1 or 0 end
				if J.Waist then J.Waist.Transform = J.Waist.Transform * A(br, 0, 0) end
			elseif c.Role == "Commander" then
				-- kneeling, binoculars up, slowly sweeping; he drops them for a moment when the gun fires
				local sweep = math.sin(now * 0.35 + man.Phase) * 28
				local glasses = 1 - flinch
				set(J.Waist, A(4 + br - duck * 0.4, sweep * 0.6, 0))
				set(J.Neck, A(-duck * 0.8, sweep * 0.4, 0))
				play(J, CP.Sample("Kneel", now + man.Phase), 0.55 * k, LEGS)
				set(J.RS, A(110 * glasses + 10, 0, 22 * glasses)); set(J.LS, A(110 * glasses + 10, 0, -22 * glasses))
				set(J.RE, A(70 * glasses, 0, 0)); set(J.LE, A(70 * glasses, 0, 0))
			end
		end
	end
end)

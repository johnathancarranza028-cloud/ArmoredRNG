--[[
	TankAudio — every vehicle on the field sounds and lights like one (yours, other players', the enemy's):
	  Engine   : a diesel/petrol idle loop that revs up with speed and kicks harder while accelerating;
	             heavies run deeper, lights higher
	  Tracks   : link clatter that grows with speed
	  Squeal   : the track squeal when the hull pivots or brakes hard
	  Lights   : two headlight beams + glowing lamps when the server says the crew has them on (night driving)
	Speed / turn rate are measured here from the model's own movement. Only vehicles within 260 studs play.
]]
local RunService = game:GetService("RunService")
local squads = workspace:WaitForChild("Squads")
local ENGINE = "rbxassetid://8213083943"     -- medium tank engine idle loop (fallback)
-- each vehicle's own engine (Soviet V-2 diesel, Maybach petrol, Continental radial, ...): SoundProfiles
local SP = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("SoundProfiles"))
local TRACKS = "rbxassetid://135855037438124" -- tank tracks moving loop
local SQUEAL = "rbxassetid://91084341797700"  -- tracks skidding / squealing
local HEAR = 260
local tanks = {}   -- model -> state

-- the Settings sound-effects slider (MenuClient puts it on PlayerGui.Garage as "Volume")
-- (and its "Tank engines & tracks" slider - AudioMix)
local AudioMix = require(game.ReplicatedStorage.Squads:WaitForChild("AudioMix"))
local function master() return AudioMix.Get("Engines") end
local function mkSound(parent, id, vol)
	local s = Instance.new("Sound"); s.SoundId = id; s.Looped = true; s.Volume = 0; s:SetAttribute("BaseVol", 0); s.RollOffMode = Enum.RollOffMode.InverseTapered
	s:SetAttribute("SndCat", "Engines"); s:SetAttribute("SndSelf", true)
	s.RollOffMinDistance = 10; s.RollOffMaxDistance = HEAR; s.Parent = parent
	return s
end
-- where the vehicle's own headlamps are (root space): parts named like lamps if the model has them, otherwise
-- the front of the hull felt for with rays at lamp height either side (the model's bounding box includes the
-- gun barrel, so a lamp put at its front edge floated in the air ahead of the tank)
local function findLamps(st)
	if st.LampPos then return st.LampPos end
	local m, root = st.Model, st.Root
	local turret = m:FindFirstChild("Turret")
	local named, hull = {}, {}
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") and q ~= root and q.Transparency < 0.95 and not (turret and q:IsDescendantOf(turret)) then
			local n = q.Name:lower()
			if n:find("headl") or n:find("lamp") then table.insert(named, root.CFrame:PointToObjectSpace(q.Position)) end
			local anc = q:FindFirstAncestorWhichIsA("Model")
			if q.Name ~= "TrackBand" and q.Name ~= "Link" and not (anc and (anc.Name:find("^Camo") or anc.Name == "TrackLinks")) then table.insert(hull, q) end
		end
	end
	local out = {}
	if #named >= 2 then
		table.sort(named, function(a, b) return a.Z < b.Z end)
		local l, r
		for _, p in named do
			if p.X < 0 and not l then l = p elseif p.X >= 0 and not r then r = p end
		end
		if l and r then out = { l + Vector3.new(0, 0, -0.08), r + Vector3.new(0, 0, -0.08) } end
	end
	if #out == 0 then
		local hs = m:GetAttribute("HullSize") or st.Size
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = hull
		for _, sx in { -1, 1 } do
			local best
			for _, xf in { 0.36, 0.3, 0.24 } do
				for yf = 0.28, 0.62, 0.04 do
					local from = root.CFrame:PointToWorldSpace(Vector3.new(sx * hs.X * xf, hs.Y * yf, -hs.Z * 0.5 - 3))
					local hit = workspace:Raycast(from, root.CFrame:VectorToWorldSpace(Vector3.new(0, 0, hs.Z + 3)), rp)
					if hit then
						local l = root.CFrame:PointToObjectSpace(hit.Position)
						-- the frontmost point up at lamp height (higher is better: lamps sit on the fenders / upper glacis)
						local score = -l.Z + l.Y * 0.35
						if not best or score > best[2] then best = { l, score } end
					end
				end
			end
			table.insert(out, best and (best[1] + Vector3.new(0, 0.06, -0.06)) or Vector3.new(sx * hs.X * 0.3, hs.Y * 0.42, -hs.Z * 0.42))
		end
	end
	st.LampPos = out
	return out
end
local function lamps(st, on)
	if on == st.LightsOn then return end
	st.LightsOn = on
	if not on then
		for _, x in st.LightParts or {} do x:Destroy() end
		st.LightParts = nil
		return
	end
	local root = st.Root
	st.LightParts = {}
	for _, lp in findLamps(st) do
		local a = Instance.new("Attachment"); a.Name = "Headlamp"
		a.Position = lp
		a.Parent = root
		-- blackout headlamps: a narrow, dim beam (the hooded wartime lamp), dimmer still on snow, which throws it back
		local ar = game.Players.LocalPlayer:GetAttribute("Area")
		local snow = ar == "Moscow" or ar == "Bastogne" or ar == "Bulge"   -- (Leningrad: September 1941, no snow)
		local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Range = 34; sl.Angle = 36; sl.Brightness = snow and 0.7 or 1.4
		sl.Color = Color3.fromRGB(255, 232, 190); sl.Shadows = false; sl.Parent = a
		local glow = Instance.new("PointLight"); glow.Range = 3; glow.Brightness = 1; glow.Color = sl.Color; glow.Parent = a
		-- the lamp itself glowing in the dark (seen from far off)
		local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromScale(0.9, 0.9); bb.LightInfluence = 0; bb.AlwaysOnTop = false; bb.Adornee = a
		bb.Parent = a
		local img = Instance.new("ImageLabel"); img.BackgroundTransparency = 1; img.Size = UDim2.fromScale(1, 1)
		img.Image = "rbxasset://textures/particles/sparkles_main.dds"; img.ImageColor3 = sl.Color; img.Parent = bb
		table.insert(st.LightParts, a)
	end
end
local function add(m)
	if tanks[m] or not m:IsA("Model") then return end
	local root = m:FindFirstChild("Root")
	-- (recovery vehicles have no turret but very much have an engine)
	if not root or not (m:FindFirstChild("Turret") or m:GetAttribute("Recovery")) then return end
	if m:GetAttribute("Static") or m:GetAttribute("Type") == "AT" then return end         -- towed guns have no engine
	local _, size = m:GetBoundingBox()
	local vtype = m:GetAttribute("Type")
	local heavy = vtype == "Heavy"
	local wheeled = vtype == "Truck" or m:GetAttribute("TankId") == "BM13"
	local engId, engPitch, engVol, drive = SP.EngineFor(m:GetAttribute("TankId"), vtype)
	local st = {
		Model = m, Root = root, Size = size, Last = root.Position, LastYaw = select(2, root.CFrame:ToEulerAnglesYXZ()),
		Speed = 0, Turn = 0, Acc = 0,
		-- each vehicle's own engine and a slight per-vehicle variation so a column doesn't drone in unison
		Base = (engPitch or 1) * (0.96 + math.random() * 0.08), EngVol = engVol or 1,
		-- track clatter: heavier tanks have slower, deeper link noise; lorries have none
		TrackPitch = heavy and 0.82 or (vtype == "Light" and 1.12 or 1), Wheeled = wheeled,
		Engine = mkSound(root, engId or ENGINE), Tracks = mkSound(root, TRACKS), Squeal = mkSound(root, SQUEAL),
	}
	st.Engine.TimePosition = math.random() * 5
	-- the engine under load (a second recording, faded in as it gets moving) where the family has one
	if drive then
		st.Drive = mkSound(root, drive[1]); st.DriveVol = drive[2] or 0.5; st.DrivePitch = drive[3] or 1
		st.Drive.TimePosition = math.random() * 20
	end
	tanks[m] = st
	m:GetAttributeChangedSignal("Lights"):Connect(function() lamps(st, m:GetAttribute("Lights") == true) end)
	lamps(st, m:GetAttribute("Lights") == true)
	m.Destroying:Connect(function() lamps(st, false); tanks[m] = nil end)
end
local function watchFolder(f)
	for _, m in f:GetChildren() do task.defer(add, m) end
	f.ChildAdded:Connect(function(m) task.defer(add, m) end)
end
for _, f in squads:GetChildren() do watchFolder(f) end
squads.ChildAdded:Connect(watchFolder)

local function setPlaying(s, on) if on and not s.IsPlaying then s:Play() elseif not on and s.IsPlaying then s:Stop() end end
RunService.Heartbeat:Connect(function(dt)
	if dt <= 0 then return end
	local cam = workspace.CurrentCamera.CFrame.Position
	for m, st in tanks do
		local root = st.Root
		if not root.Parent or not m.Parent then tanks[m] = nil; continue end
		local pos = root.Position
		-- (well out of earshot: nothing to work out - just keep its place so it starts smoothly when it comes near)
		if (pos - cam).Magnitude > HEAR + 40 then
			if st.Engine.IsPlaying then setPlaying(st.Engine, false); setPlaying(st.Tracks, false); setPlaying(st.Squeal, false); if st.Drive then setPlaying(st.Drive, false) end end
			st.Last = pos; st.LastYaw = select(2, root.CFrame:ToEulerAnglesYXZ()); st.Speed = 0; st.Acc = 0
			continue
		end
		local _, yaw = root.CFrame:ToEulerAnglesYXZ()
		local v = ((pos - st.Last) * Vector3.new(1, 0, 1)).Magnitude / dt
		local dy = math.abs((yaw - st.LastYaw + math.pi) % (2 * math.pi) - math.pi) / dt
		st.Last, st.LastYaw = pos, yaw
		local k = math.min(1, dt * 4)
		local prev = st.Speed
		st.Speed += (math.min(v, 30) - st.Speed) * k
		st.Turn += (math.min(dy, 2) - st.Turn) * k
		st.Acc += (((st.Speed - prev) / dt) - st.Acc) * k
		local dead = m:GetAttribute("Destroyed") or m:GetAttribute("State") == "Destroyed"
		local near = (pos - cam).Magnitude < HEAR and not dead
		setPlaying(st.Engine, near); setPlaying(st.Tracks, near); setPlaying(st.Squeal, near)
		if st.Drive then setPlaying(st.Drive, near) end
		if near then
			local mv = master()
			local f = math.clamp(st.Speed / 14, 0, 1)
			local accel = math.clamp(st.Acc / 6, 0, 1)
			-- engine: idle burble when stopped, revs and roars with speed, an extra bark when pulling away
			st.Engine.PlaybackSpeed = st.Base * (0.82 + f * 0.45 + accel * 0.18)
			st.Engine.Volume = (0.32 + f * 0.35 + accel * 0.25) * mv * st.EngVol
			if st.Drive then
				-- crossfade: the idle recording gives way to the driving one as it picks up speed / pulls hard
				local load = math.clamp(f * 1.3 + accel * 0.6, 0, 1)
				st.Engine.Volume *= 1 - load * 0.6
				st.Drive.PlaybackSpeed = st.Base * st.DrivePitch * (0.86 + f * 0.3 + accel * 0.12)
				st.Drive.Volume = load * (0.5 + f * 0.5) * st.DriveVol * mv * st.EngVol
			end
			-- tracks: clatter that grows with speed (nothing when parked; nothing at all on a lorry)
			st.Tracks.PlaybackSpeed = (0.75 + f * 0.5) * st.TrackPitch
			st.Tracks.Volume = st.Wheeled and 0 or math.clamp((st.Speed - 0.4) / 8, 0, 1) * 0.55 * mv
			-- squeal: pivoting on the spot, steering hard, or braking from speed
			local sq = math.clamp((st.Turn - 0.25) / 0.6, 0, 1) * 0.45 + math.clamp((-st.Acc - 4) / 8, 0, 1) * 0.35
			st.Squeal.Volume = st.Wheeled and 0 or sq * mv
			st.Squeal.PlaybackSpeed = 0.9 + f * 0.2
		end
	end
end)

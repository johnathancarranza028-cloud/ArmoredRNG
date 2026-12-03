-- AntennaSway: whip antennas on vehicles bend and spring back like real ones - they lean back when the tank
-- speeds up, forward when it brakes, out to the side on turns, and keep a light wobble while it runs.
-- The server hangs each antenna segment on a Motor6D ("AntennaJoint", WheelRig.RigAntennas); here the joints
-- are turned a little more toward the tip, so the whip curves.
local RunService = game:GetService("RunService")
local squads = workspace:WaitForChild("Squads")
local cam = workspace.CurrentCamera
local list = {}          -- [antenna model] = state
local function track(a)
	if list[a] or not a:IsA("Model") then return end
	local m = a.Parent and a.Parent.Parent
	local root = m and m:FindFirstChild("Root")
	if not root then return end
	list[a] = { Root = root, Joints = {}, Count = -1, Bx = 0, Bz = 0, Vx = 0, Vz = 0, Phase = math.random() * 10 }
end
local function scan(inst)
	for _, d in inst:GetDescendants() do
		if d:IsA("Folder") and d.Name == "Antennas" then for _, a in d:GetChildren() do track(a) end end
	end
end
scan(squads)
squads.DescendantAdded:Connect(function(d)
	if d:IsA("Folder") and d.Name == "Antennas" then task.defer(function() for _, a in d:GetChildren() do track(a) end end)
	elseif d.Parent and d.Parent.Name == "Antennas" then task.defer(track, d) end
end)
local K, C, GAIN = 55, 5, 0.05      -- spring, damping, how hard acceleration throws it
RunService.RenderStepped:Connect(function(dt)
	dt = math.clamp(dt, 1/240, 1/20)
	local camPos = cam.CFrame.Position
	for a, s in list do
		local root = s.Root
		if not a.Parent or not root.Parent then list[a] = nil continue end
		-- (joints and segments stream in after the model: pick them up as they arrive)
		local nd = #a:GetDescendants()
		if nd ~= s.Count then
			s.Count = nd; s.Joints = {}
			for _, j in a:GetDescendants() do if j:IsA("Motor6D") and j.Name == "AntennaJoint" then s.Joints[j:GetAttribute("Index") or 0] = j end end
			local n = 0
			for k in s.Joints do n = math.max(n, k) end
			s.N = math.max(1, n - 1)          -- (the last joint holds the tip ball)
		end
		local rc = root.CFrame
		if (rc.Position - camPos).Magnitude > 220 then s.Last = nil continue end
		local vel = s.Last and (rc.Position - s.Last) / dt or Vector3.zero
		local acc = s.LastVel and (vel - s.LastVel) / dt or Vector3.zero
		s.Last = rc.Position; s.LastVel = vel
		local la = rc:VectorToObjectSpace(acc)
		local lv = rc:VectorToObjectSpace(vel)
		local yawRate = s.LastLook and s.LastLook:Cross(rc.LookVector).Y / dt or 0
		s.LastLook = rc.LookVector
		local moving = math.min(1, vel.Magnitude / 6)
		s.Phase += dt * (7 + 6 * moving)
		-- target bend (radians at the tip): trails behind the acceleration, swings out in a turn, buzzes a little
		local fz = la.Z * GAIN + math.sin(s.Phase) * (0.01 + 0.035 * moving)
		local fx = -la.X * GAIN + yawRate * lv.Z * 0.02 + math.sin(s.Phase * 1.7 + 1) * (0.008 + 0.025 * moving)
		s.Vx += (K * (fx - s.Bx) - C * s.Vx) * dt; s.Bx += s.Vx * dt
		s.Vz += (K * (fz - s.Bz) - C * s.Vz) * dt; s.Bz += s.Vz * dt
		s.Bx = math.clamp(s.Bx, -0.7, 0.7); s.Bz = math.clamp(s.Bz, -0.7, 0.7)
		local N = s.N
		local prevF = 0
		for k = 1, N do
			local j = s.Joints[k]
			local f = (k / N) ^ 1.6
			local inc = f - prevF; prevF = f
			-- (segment frame: X along the whip, Y across the hull, Z fore-aft)
			if j then j.Transform = CFrame.Angles(0, -s.Bz * inc, -s.Bx * inc) end
		end
	end
end)

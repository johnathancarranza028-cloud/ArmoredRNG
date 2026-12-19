-- GarrisonIdle — enemy mini-men in buildings slowly turn their heads to scan the street (client-side, cosmetic).
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local buildings = workspace:WaitForChild("Areas"):WaitForChild("Leningrad"):WaitForChild("Buildings")
local men = {}
local function scan()
	table.clear(men)
	for _, b in buildings:GetChildren() do
		local g = b:FindFirstChild("Garrison")
		if g then
			for _, m in g:GetChildren() do
				local head, helm, brim = m:FindFirstChild("Head"), m:FindFirstChild("Helmet"), m:FindFirstChild("HelmetBrim")
				if head and helm and brim then
					table.insert(men, { head = head, parts = { head, helm, brim }, base = { head.CFrame, helm.CFrame, brim.CFrame },
						yaw = 0, target = 0, hold = os.clock() + math.random() * 4 })
				end
			end
		end
	end
end
scan()
buildings.DescendantAdded:Connect(function(d) if d.Name == "Grenadier" then task.defer(scan) end end)
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.05 then return end
	local step = acc; acc = 0
	local cam = workspace.CurrentCamera
	local now = os.clock()
	for _, a in men do
		if a.head.Parent and (a.head.Position - cam.CFrame.Position).Magnitude < 180 then
			if now > a.hold and math.abs(a.yaw - a.target) < 0.01 then
				a.target = math.rad(math.random(-45, 45)); a.hold = now + 1.5 + math.random() * 3.5
			end
			a.yaw += math.clamp(a.target - a.yaw, -math.rad(50) * step, math.rad(50) * step)
			local pivot = a.base[1].Position
			local rot = CFrame.new(pivot) * CFrame.Angles(0, a.yaw, 0) * CFrame.new(-pivot)
			for i, p in a.parts do p.CFrame = rot * a.base[i] end
		end
	end
end)
